//! The server's rules that the clients copy, written to tests/fixtures/client-rules.json for the
//! tests of the TypeScript side: the web site, Tighter and the JS volunteer client keep their own
//! copies of the name rules, the submission rate and the method length, and test them against
//! test-support/server-rules.ts, which test-support/server-rules.test.ts checks against this file.
//! So a change here that a client does not follow fails a test on both sides of the file.
//!
//! When a rule changes on purpose, rewrite the file with
//!   UPDATE_CLIENT_RULES=1 cargo test -p polypack-server --test client_rules
//! and change the clients' copies to match.

use polypack_server::limits::{sanitize_text, RateLimiter, MAX_NAME_LENGTH, MAX_NOTE_LENGTH, SUBMISSIONS_PER_MINUTE};
use polypack_server::spaces::SPACE_METHOD_LENGTH;
use serde_json::{json, Value};

/// Names and notes that take every branch of sanitize_text: control characters, the invisible
/// marks, angle brackets, every kind of white space JavaScript's \s knows, composition (NFC), the
/// cut at the length in UTF-16 units (one that falls inside a surrogate pair too), and the trims
/// before and after the cut.
fn samples() -> Vec<(String, usize)> {
    let name = MAX_NAME_LENGTH;
    let mut s: Vec<(String, usize)> = [
        "Ada",
        "  Ada   Lovelace  ",
        "<b>bold</b> & <i>",
        "tab\there\nnew\rline\u{b}\u{c}",
        "\u{0}\u{1f}\u{7f}\u{80}\u{9f}x",
        "zero\u{200b}width\u{200c}\u{200d}\u{200e}\u{200f}marks",
        "bidi\u{202a}\u{202b}\u{202c}\u{202d}\u{202e}\u{2066}\u{2067}\u{2068}\u{2069}end",
        "e\u{301}cole, A\u{30a}ngstr\u{f6}m",
        "nbsp\u{a0}line\u{2028}para\u{2029}ideo\u{3000}bom\u{feff}ogham\u{1680}en\u{2002}thin\u{2009}",
        "Łukasz Żółć",
        "日本語の名前",
        "🧩 Puzzler",
        "Robert'); DROP TABLE entries;--",
        "",
        "   ",
        "\u{200b}\u{200b}",
    ]
    .iter()
    .map(|t| (t.to_string(), name))
    .collect();
    s.push(("a".repeat(name + 10), name));
    s.push((format!("{} y", "x".repeat(name - 1)), name));
    s.push((format!("{}  tail", "x".repeat(name - 2)), name));
    s.push((format!("  {}", "x".repeat(name)), name));
    s.push((format!("{}😀", "a".repeat(name - 1)), name));
    s.push((format!("{}😀", "a".repeat(name - 2)), name));
    s.push(("abcdefgh".to_string(), 5));
    s.push(("ab   cdefgh".to_string(), 5));
    s.push((format!("note {}", "word ".repeat(60)), MAX_NOTE_LENGTH));
    s
}

/// One key at the limit, over it, at the end of its window and after it; another key beside it.
fn rate_steps() -> (f64, f64, Vec<(&'static str, f64)>) {
    let steps = vec![("a", 0.0), ("a", 1.0), ("a", 2.0), ("b", 2.0), ("a", 3.0), ("a", 999.0), ("a", 1000.0), ("a", 1001.0), ("b", 1001.0), ("b", 2002.0)];
    (3.0, 1000.0, steps)
}

fn rules() -> Value {
    let sanitize: Vec<Value> = samples().into_iter().map(|(raw, max)| json!({ "raw": raw, "max": max, "out": sanitize_text(&raw, max) })).collect();
    let (max, window_ms, steps) = rate_steps();
    let mut limiter = RateLimiter::new(max, window_ms);
    let rate: Vec<Value> = steps.into_iter().map(|(key, t)| json!({ "key": key, "t": t, "allowed": limiter.allow(key, t) })).collect();
    json!({
        "source": "native/server/tests/client_rules.rs",
        "max_name_length": MAX_NAME_LENGTH,
        "max_note_length": MAX_NOTE_LENGTH,
        "submissions_per_minute": SUBMISSIONS_PER_MINUTE,
        "space_method_length": SPACE_METHOD_LENGTH,
        "sanitize": sanitize,
        "rate_limiter": { "max": max, "window_ms": window_ms, "steps": rate },
    })
}

/// The JSON text with every character outside printable ASCII written as a \u escape (in UTF-16
/// units, as JSON has them), so that the invisible marks of the samples can be read in the file.
fn ascii_json(v: &Value) -> String {
    let pretty = serde_json::to_string_pretty(v).expect("the rules are JSON");
    let mut out = String::with_capacity(pretty.len());
    for c in pretty.chars() {
        if (' '..='~').contains(&c) || c == '\n' {
            out.push(c);
        } else {
            let mut units = [0u16; 2];
            for u in c.encode_utf16(&mut units) {
                out.push_str(&format!("\\u{:04x}", u));
            }
        }
    }
    out + "\n"
}

#[test]
fn client_rules_file_is_current() {
    let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/client-rules.json");
    let text = ascii_json(&rules());
    if std::env::var("UPDATE_CLIENT_RULES").as_deref() == Ok("1") {
        std::fs::write(&path, &text).expect("the file can be written");
        return;
    }
    let committed = std::fs::read_to_string(&path).unwrap_or_default();
    assert!(
        committed == text,
        "tests/fixtures/client-rules.json is not what the server's rules give; if the change is meant, rewrite it with UPDATE_CLIENT_RULES=1 (see the top of this file) and change the clients to match"
    );
}
