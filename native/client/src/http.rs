//! The client's side of the PolyPack HTTP API (apps/volunteer/src/http.ts).
//!
//! - Every request has a 30 s timeout and an answer of at most 16 MB, except the target list
//!   (GET /api/holder), which may take LARGE_TIMEOUT_S and be up to MAX_LARGE_ANSWER_BYTES: a holder
//!   of millions of records has an answer of tens of MB, and the server may take half a minute to build it.
//! - A 429 is retried after a 65 s wait (or the seconds of its Retry-After, which the server sends
//!   when the limit is verification time), at most three times.
//! - A 503 on a POST means the server was too busy to look at it and stored nothing (the API
//!   documentation's promise): it is sent again after its Retry-After, at most three times.
//! - A GET is also retried after network failures, timeouts and 5xx answers, with exponential
//!   backoff (2 s doubling to 60 s), and gives up after 10 failed attempts.
//! - A POST is never sent again blindly: after a failure the server may have stored it. `submit`
//!   reads the problem first and sends again only when the packing is not there (at most three
//!   POSTs in all).
//! - Submissions are paced at the server's limit per address, 120 a minute, over a sliding window
//!   one second longer than the server's; with the submit key (--key-file), at the key's limit,
//!   600 a minute. The key goes with every POST in the X-Submit-Key header, and never with a GET.

use serde_json::Value;
use std::collections::VecDeque;
use std::io::Read;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

pub const RATE_LIMIT_WAIT_MS: u64 = 65_000;
pub const RATE_LIMIT_RETRIES: u32 = 3;
pub const MAX_BACKOFF_MS: u64 = 60_000;
pub const SUBMISSIONS_PER_MINUTE: usize = 120;
/// The server's limit for submissions that carry its submit key (all holders of the key together).
pub const KEYED_SUBMISSIONS_PER_MINUTE: usize = 600;
pub const SUBMIT_KEY_HEADER: &str = "x-submit-key";
/// The server ignores a shorter SUBMIT_KEY, so a shorter key in the file cannot be the server's.
pub const MIN_SUBMIT_KEY_LENGTH: usize = 32;
pub const SUBMISSION_WINDOW_MS: u64 = 61_000;
pub const MAX_ANSWER_BYTES: u64 = 16 * 1024 * 1024;
/// The largest answer of a large GET (`get_large`: the target list).
pub const MAX_LARGE_ANSWER_BYTES: u64 = 512 * 1024 * 1024;
/// The timeout of a large GET, in seconds.
pub const LARGE_TIMEOUT_S: u64 = 300;
pub const MAX_SUBMIT_ATTEMPTS: u32 = 3;
pub const MAX_FAILURES: u32 = 10;
pub const TIMEOUT_S: u64 = 30;

#[derive(Clone, Debug)]
pub struct Answer {
    pub status: u16,
    /// The parsed JSON, or the text as a JSON string when it is not JSON.
    pub body: Value,
}

/// One request's result: an answer below 500 (with its Retry-After seconds), a 503 (the server is
/// busy and, as the API documents, examined and stored nothing), or a failure and whether the
/// request went out.
enum Attempt {
    Answer(Answer, Option<u64>),
    Busy { why: String, retry_after: Option<u64> },
    Failed { why: String, sent: bool },
}

/// Seconds to wait from a Retry-After header (a number of seconds; dates are not used).
fn retry_after(resp: &ureq::Response) -> Option<u64> {
    resp.header("retry-after").and_then(|v| v.trim().parse::<u64>().ok()).map(|s| s.min(3600))
}

/// Sleeps `ms`, waking early (false) when `stop` is set.
pub fn sleep_unless(stop: &AtomicBool, ms: u64) -> bool {
    let end = Instant::now() + Duration::from_millis(ms);
    loop {
        if stop.load(Ordering::Relaxed) {
            return false;
        }
        let now = Instant::now();
        if now >= end {
            return true;
        }
        std::thread::sleep((end - now).min(Duration::from_millis(100)));
    }
}

/// Keeps submissions at or below `limit` per window, sliding; `block` holds every submission back.
pub struct Pacer {
    sent: VecDeque<Instant>,
    blocked_until: Option<Instant>,
    limit: usize,
    window: Duration,
}

impl Pacer {
    pub fn new(limit: usize, window_ms: u64) -> Self {
        Pacer { sent: VecDeque::new(), blocked_until: None, limit, window: Duration::from_millis(window_ms) }
    }

    /// Milliseconds to wait before the next submission may go.
    pub fn delay(&mut self, now: Instant) -> u64 {
        while let Some(&t) = self.sent.front() {
            if t + self.window <= now {
                self.sent.pop_front();
            } else {
                break;
            }
        }
        let mut d = self.blocked_until.map_or(0, |b| b.saturating_duration_since(now).as_millis() as u64);
        if self.sent.len() >= self.limit {
            let t = self.sent[self.sent.len() - self.limit];
            d = d.max((t + self.window).saturating_duration_since(now).as_millis() as u64);
        }
        d
    }

    pub fn block(&mut self, ms: u64) {
        let until = Instant::now() + Duration::from_millis(ms);
        self.blocked_until = Some(self.blocked_until.map_or(until, |b| b.max(until)));
    }
}

/// How one submission went.
#[derive(Clone, Debug)]
pub struct SubmitOutcome {
    pub answer: Option<Answer>,
    /// POST requests actually made.
    pub requests: u32,
    #[allow(dead_code)]
    pub without_software: bool,
    pub failure: Option<String>,
    pub check: Option<SubmitCheck>,
}

/// What a re-read of the problem says after a POST without a clear answer: "ours" (stored as the
/// leader under our name and score), "beaten" (another leader is at least as good), "closed", or
/// "absent" (not stored; sending again may still lead).
#[derive(Clone, Debug, PartialEq)]
pub enum SubmitCheck {
    Ours { id: i64, score: f64 },
    Beaten { leader: f64 },
    Closed,
    Absent,
}

pub const SOFTWARE_REFUSAL: &str = "software needs found_with \"external\"";

/// `text` as JavaScript's encodeURIComponent writes it: UTF-8, every byte but the unreserved ones
/// percent-encoded.
pub fn encode_component(text: &str) -> String {
    let mut out = String::new();
    for b in text.bytes() {
        if b.is_ascii_alphanumeric() || b"-_.!~*'()".contains(&b) {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

pub fn is_software_refusal(status: u16, body: &Value) -> bool {
    status == 400 && body.get("reasons").and_then(|r| r.as_array()).map_or(false, |r| r.iter().any(|x| x.as_str() == Some(SOFTWARE_REFUSAL)))
}

/// The submit key from `path`: the file's text without the whitespace around it, which must be at
/// least MIN_SUBMIT_KEY_LENGTH characters with nothing but visible ASCII.
pub fn read_submit_key(path: &std::path::Path) -> Result<String, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("cannot read the submit key file {}: {e}", path.display()))?;
    let key = text.trim();
    if key.len() < MIN_SUBMIT_KEY_LENGTH {
        return Err(format!("the submit key in {} is shorter than {MIN_SUBMIT_KEY_LENGTH} characters", path.display()));
    }
    if !key.bytes().all(|b| b.is_ascii_graphic()) {
        return Err(format!("the submit key in {} has characters other than visible ASCII", path.display()));
    }
    Ok(key.to_string())
}

pub struct Api {
    pub base: String,
    http: ureq::Agent,
    pacer: Arc<Mutex<Pacer>>,
    /// Set to stop: no new request starts and every wait ends.
    stop: Arc<AtomicBool>,
    log: Arc<dyn Fn(&str) + Send + Sync>,
    upgrade: Arc<Mutex<Option<String>>>,
    on_upgrade: Arc<dyn Fn(&str) + Send + Sync>,
    /// Sent with every POST (see SUBMIT_KEY_HEADER).
    submit_key: Option<Arc<str>>,
    /// Called when the server refuses the submit key (401 to a POST).
    on_key_refused: Arc<dyn Fn(&str) + Send + Sync>,
}

impl Clone for Api {
    fn clone(&self) -> Self {
        Api {
            base: self.base.clone(),
            http: self.http.clone(),
            pacer: self.pacer.clone(),
            stop: self.stop.clone(),
            log: self.log.clone(),
            upgrade: self.upgrade.clone(),
            on_upgrade: self.on_upgrade.clone(),
            submit_key: self.submit_key.clone(),
            on_key_refused: self.on_key_refused.clone(),
        }
    }
}

impl Api {
    pub fn new(
        base: &str,
        user_agent: &str,
        stop: Arc<AtomicBool>,
        pacer: Arc<Mutex<Pacer>>,
        log: Arc<dyn Fn(&str) + Send + Sync>,
        on_upgrade: Arc<dyn Fn(&str) + Send + Sync>,
    ) -> Self {
        let http = ureq::AgentBuilder::new().timeout(Duration::from_secs(TIMEOUT_S)).user_agent(user_agent).build();
        Api {
            base: base.trim_end_matches('/').to_string(),
            http,
            pacer,
            stop,
            log,
            upgrade: Arc::new(Mutex::new(None)),
            on_upgrade,
            submit_key: None,
            on_key_refused: Arc::new(|_: &str| {}),
        }
    }

    /// The same, sending `key` with every POST; `on_refused` is called when the server refuses it.
    pub fn with_submit_key(mut self, key: Option<String>, on_refused: Arc<dyn Fn(&str) + Send + Sync>) -> Self {
        self.submit_key = key.map(Arc::from);
        self.on_key_refused = on_refused;
        self
    }

    fn stopped(&self) -> bool {
        self.stop.load(Ordering::Relaxed)
    }

    fn read_body(resp: ureq::Response, max_bytes: u64) -> Result<String, String> {
        let too_large = || format!("the answer is larger than {} MB", max_bytes / (1024 * 1024));
        if let Some(len) = resp.header("content-length").and_then(|v| v.parse::<u64>().ok()) {
            if len > max_bytes {
                return Err(too_large());
            }
        }
        let mut buf = Vec::new();
        resp.into_reader().take(max_bytes + 1).read_to_end(&mut buf).map_err(|e| e.to_string())?;
        if buf.len() as u64 > max_bytes {
            return Err(too_large());
        }
        Ok(String::from_utf8_lossy(&buf).to_string())
    }

    /// One request, never retried here.
    fn attempt(&self, method: &str, path: &str, body: Option<&Value>) -> Attempt {
        self.attempt_sized(method, path, body, false)
    }

    /// One request; `large`: the large GET's size limit and timeout.
    fn attempt_sized(&self, method: &str, path: &str, body: Option<&Value>, large: bool) -> Attempt {
        if self.stopped() {
            return Attempt::Failed { why: "the client is stopping".into(), sent: false };
        }
        let url = format!("{}{}", self.base, path);
        let req = if method == "GET" { self.http.get(&url) } else { self.http.post(&url) };
        let req = req.set("accept", "application/json");
        let req = if large { req.timeout(Duration::from_secs(LARGE_TIMEOUT_S)) } else { req };
        let req = match (&self.submit_key, method) {
            (Some(key), "POST") => req.set(SUBMIT_KEY_HEADER, key),
            _ => req,
        };
        let result = match body {
            Some(b) => req.set("content-type", "application/json").send_string(&b.to_string()),
            None => req.call(),
        };
        let resp = match result {
            Ok(r) => r,
            Err(ureq::Error::Status(_, r)) => r,
            Err(ureq::Error::Transport(t)) => {
                return Attempt::Failed { why: format!("{method} {path} failed: {t}"), sent: true };
            }
        };
        let status = resp.status();
        let retry = retry_after(&resp);
        let text = match Self::read_body(resp, if large { MAX_LARGE_ANSWER_BYTES } else { MAX_ANSWER_BYTES }) {
            Ok(t) => t,
            Err(e) => return Attempt::Failed { why: format!("{method} {path} failed: {e}"), sent: true },
        };
        if status == 503 {
            return Attempt::Busy { why: format!("HTTP 503 (server busy) from {method} {path}"), retry_after: retry };
        }
        if status >= 500 {
            return Attempt::Failed { why: format!("HTTP {status} from {method} {path}"), sent: true };
        }
        let parsed = serde_json::from_str::<Value>(&text).unwrap_or(Value::String(text));
        if status == 426 {
            let mut up = self.upgrade.lock().unwrap();
            if up.is_none() {
                let said = parsed.get("error").and_then(|e| e.as_str()).unwrap_or("the server requires a newer client").to_string();
                *up = Some(said.clone());
                drop(up);
                (self.on_upgrade)(&said);
            }
        }
        if status == 401 && method == "POST" && self.submit_key.is_some() {
            let said = parsed.get("reasons").and_then(|r| r.get(0)).and_then(|r| r.as_str()).unwrap_or("unauthorized").to_string();
            (self.on_key_refused)(&said);
        }
        Attempt::Answer(Answer { status, body: parsed }, retry)
    }

    /// A GET, retried as described above. The answer (any status below 500, or the 429 that
    /// remains after three waits), or None when every attempt failed or the client is stopping.
    pub fn get(&self, path: &str) -> Option<Answer> {
        self.get_sized(path, false)
    }

    /// A GET whose answer may be large (up to MAX_LARGE_ANSWER_BYTES, LARGE_TIMEOUT_S), retried as `get` is.
    pub fn get_large(&self, path: &str) -> Option<Answer> {
        self.get_sized(path, true)
    }

    fn get_sized(&self, path: &str, large: bool) -> Option<Answer> {
        let mut failures = 0u32;
        let mut limited = 0u32;
        loop {
            if self.stopped() {
                return None;
            }
            match self.attempt_sized("GET", path, None, large) {
                Attempt::Answer(a, retry) => {
                    if a.status != 429 || limited >= RATE_LIMIT_RETRIES {
                        return Some(a);
                    }
                    limited += 1;
                    let wait = retry.map_or(RATE_LIMIT_WAIT_MS, |s| (1000 * s).max(1000));
                    (self.log)(&format!("HTTP 429 (rate limit) from GET {path}: waiting {} s (retry {limited} of {RATE_LIMIT_RETRIES})", wait / 1000));
                    if !sleep_unless(&self.stop, wait) {
                        return None;
                    }
                }
                Attempt::Busy { why, .. } | Attempt::Failed { why, .. } => {
                    if self.stopped() {
                        return None;
                    }
                    failures += 1;
                    if failures >= MAX_FAILURES {
                        (self.log)(&format!("{why}; giving up after {failures} attempts"));
                        return None;
                    }
                    let wait = MAX_BACKOFF_MS.min(2000 * 2u64.pow(failures - 1));
                    (self.log)(&format!("{why}; retrying in {} s", wait / 1000));
                    if !sleep_unless(&self.stop, wait) {
                        return None;
                    }
                }
            }
        }
    }

    /// Waits for the pacer; false when the client stops first.
    fn acquire(&self) -> bool {
        loop {
            let d = {
                let mut p = self.pacer.lock().unwrap();
                let now = Instant::now();
                let d = p.delay(now);
                if d == 0 {
                    p.sent.push_back(now);
                }
                d
            };
            if d == 0 {
                return true;
            }
            if !sleep_unless(&self.stop, d) {
                return false;
            }
        }
    }

    /// One POST through the pacer. A 429 means nothing was stored: it is sent again after 65 s,
    /// at most three times, and every submission waits with it.
    fn post(&self, path: &str, body: &Value) -> (Option<Answer>, Option<String>, u32) {
        let mut limited = 0;
        let mut requests = 0;
        loop {
            if !self.acquire() {
                return (None, Some("the client is stopping".into()), requests);
            }
            match self.attempt("POST", path, Some(body)) {
                Attempt::Failed { why, sent } => return (None, Some(why), requests + if sent { 1 } else { 0 }),
                // a busy server stored nothing: sending again is safe once its Retry-After has passed
                Attempt::Busy { why, retry_after } => {
                    requests += 1;
                    if limited >= RATE_LIMIT_RETRIES {
                        return (None, Some(why), requests);
                    }
                    limited += 1;
                    let wait = 1000 * retry_after.unwrap_or(5).max(1);
                    (self.log)(&format!("{why}: nothing was stored; sending again in {} s (retry {limited} of {RATE_LIMIT_RETRIES})", wait / 1000));
                    self.pacer.lock().unwrap().block(wait);
                }
                Attempt::Answer(a, retry) => {
                    requests += 1;
                    if a.status != 429 || limited >= RATE_LIMIT_RETRIES {
                        return (Some(a), None, requests);
                    }
                    limited += 1;
                    // the verification-time limit says how long in Retry-After; the count limit does not
                    let wait = retry.map_or(RATE_LIMIT_WAIT_MS, |s| (1000 * s).max(1000));
                    (self.log)(&format!("HTTP 429 (rate limit) from POST {path}: waiting {} s (retry {limited} of {RATE_LIMIT_RETRIES})", wait / 1000));
                    self.pacer.lock().unwrap().block(wait);
                }
            }
        }
    }

    pub fn problem(&self, n: u32, m: u32, p: usize) -> Option<Answer> {
        self.get(&format!("/api/problems/{n}/{m}/{p}"))
    }

    pub fn entry(&self, id: i64) -> Option<Answer> {
        self.get(&format!("/api/submissions/{id}"))
    }

    /// GET /api/leaderboard/N/M/P: the leader, `total` (accepted submissions, never decreasing)
    /// and whether the problem is open.
    pub fn leaderboard(&self, n: u32, m: u32, p: usize) -> Option<Answer> {
        self.get(&format!("/api/leaderboard/{n}/{m}/{p}"))
    }

    /// GET /api/holder?name=: the flat problems `name` leads (target mode).
    pub fn holder(&self, name: &str) -> Option<Answer> {
        self.get_large(&format!("/api/holder?name={}", encode_component(name)))
    }

    /// POST /api/submit. A server that refuses `software` with found_with "optimizer" (exactly that
    /// 400) gets the body once more without it. After a POST without an answer, `check` reads the
    /// problem, and the POST is sent again, after a backoff, only when the packing is not there.
    pub fn submit(&self, body: &Value, check: &dyn Fn() -> Option<SubmitCheck>) -> SubmitOutcome {
        self.submit_to("/api/submit", body, check)
    }

    /// GET /api/spaces/:space/problems/<id>: the id has been through `parse_space_id`, so it
    /// needs no escaping.
    pub fn space_problem(&self, space: &str, id: &str) -> Option<Answer> {
        self.get(&format!("/api/spaces/{space}/problems/{id}"))
    }

    /// `submit` to `path` (POST /api/spaces/submit for the spaces).
    pub fn submit_to(&self, path: &str, body: &Value, check: &dyn Fn() -> Option<SubmitCheck>) -> SubmitOutcome {
        // The server checks one entry from an address at a time and answers 429 to the next one while it
        // does: the threads of this client send theirs one after another instead of racing for it.
        static ONE_AT_A_TIME: std::sync::Mutex<()> = std::sync::Mutex::new(());
        let _turn = ONE_AT_A_TIME.lock().unwrap_or_else(|e| e.into_inner());
        let mut current = body.clone();
        let mut without_software = false;
        let mut requests = 0;
        let mut checked: Option<SubmitCheck> = None;
        let mut attempt = 1;
        loop {
            let (answer, failure, made) = self.post(path, &current);
            requests += made;
            if let Some(a) = answer {
                if without_software || current.get("software").is_none() || !is_software_refusal(a.status, &a.body) {
                    return SubmitOutcome { answer: Some(a), requests, without_software, failure: None, check: None };
                }
                (self.log)("the server does not take \"software\" with optimizer entries yet: sending again without it");
                if let Some(o) = current.as_object_mut() {
                    o.remove("software");
                }
                without_software = true;
                continue;
            }
            let outcome = |checked: Option<SubmitCheck>| SubmitOutcome { answer: None, requests, without_software, failure: failure.clone(), check: checked };
            // nothing went out, or the client is stopping and can no longer read the problem
            if made == 0 || self.stopped() {
                return outcome(checked);
            }
            (self.log)(&format!("{}: the server may have stored the packing; reading the problem before sending it again", failure.clone().unwrap_or_default()));
            checked = check();
            if checked != Some(SubmitCheck::Absent) || attempt >= MAX_SUBMIT_ATTEMPTS {
                return outcome(checked);
            }
            attempt += 1;
            let wait = MAX_BACKOFF_MS.min(2000 * 2u64.pow(attempt - 2));
            (self.log)(&format!("It was not stored: sending it again in {} s (attempt {attempt} of {MAX_SUBMIT_ATTEMPTS})", wait / 1000));
            if !sleep_unless(&self.stop, wait) {
                return outcome(checked);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn submit_keys() {
        let dir = std::env::temp_dir().join(format!("polypack-key-test-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let file = dir.join("key");
        std::fs::write(&file, format!("  {}\n", "a1".repeat(16))).unwrap();
        assert_eq!(read_submit_key(&file).unwrap(), "a1".repeat(16));
        std::fs::write(&file, "a".repeat(31)).unwrap();
        assert!(read_submit_key(&file).unwrap_err().contains("shorter than 32"));
        std::fs::write(&file, format!("{} {}", "a".repeat(20), "b".repeat(20))).unwrap();
        assert!(read_submit_key(&file).unwrap_err().contains("visible ASCII"));
        assert!(read_submit_key(&dir.join("missing")).unwrap_err().contains("cannot read"));
        std::fs::remove_file(&file).unwrap();
        std::fs::remove_dir(&dir).unwrap();
    }

    #[test]
    fn pacer_limits() {
        let mut p = Pacer::new(2, 1000);
        let t = Instant::now();
        assert_eq!(p.delay(t), 0);
        p.sent.push_back(t);
        p.sent.push_back(t);
        assert!(p.delay(t) > 900);
        assert_eq!(p.delay(t + Duration::from_millis(1001)), 0);
    }

    #[test]
    fn encodes_names() {
        assert_eq!(encode_component("jg-claude"), "jg-claude");
        assert_eq!(encode_component("Michael Sinko"), "Michael%20Sinko");
        assert_eq!(encode_component("a/b&c=d?é"), "a%2Fb%26c%3Dd%3F%C3%A9");
    }

    #[test]
    fn software_refusal() {
        let body = serde_json::json!({"reasons": [SOFTWARE_REFUSAL]});
        assert!(is_software_refusal(400, &body));
        assert!(!is_software_refusal(422, &body));
    }
}
