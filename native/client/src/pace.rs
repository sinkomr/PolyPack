//! How long to search a problem with the GPU alone, and how many problems at once. Both depend on
//! the machine, so the first start measures it: the seconds of a batch of runs for problems of each
//! kind and of several sizes, and how many problems at once keep the GPU busy. A problem then gets
//! the time of so many batches (`batches`). What was measured is kept in the state directory
//! (gpu.json) for as long as the GPU and the client's version are the same.

use crate::gpu::{Hardener, PROBE_SECONDS};
use polypack_flat::shapes::Problem;
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::sync::Mutex;
use std::time::{Duration, Instant};

/// The problems measured: some sizes of every kind the GPU has a shader for.
const MEASURED: [&str; 27] = [
    "flat/7/9/20", "flat/17/42/60", "flat/17/42/150", "flat/55/75/300", "flat/40/30/500",
    "balls/ballinball/10", "balls/ballincub/40", "balls/ballinico/100",
    "polyhedra/cubincub/5", "polyhedra/j35incub/20", "polyhedra/dodinoct/60", "polyhedra/j35incub/200",
    "curved/-0.1/5/9/10", "curved/-0.01/12/20/60", "curved/0.0001/22/5/250", "curved/-0.0001/9/30/500",
    "sphere/5/12", "sphere/7/45", "sphere/20/100",
    "torus/sq/5/10", "torus/hex/7/60", "torus/free/19/250", "torus/sq/9/500",
    "ndim/4/simplex/cube/12", "ndim/4/ball/ball/20", "ndim/7/ortho/ball/9",
    "surface/cuboctahedron/nofold/5/60",
];
/// Problems at once that are tried, and the seconds each number is tried for.
const AT_ONCE: [usize; 3] = [1, 2, 4];
const MOST_AT_ONCE: usize = 8;
const TRY_SECONDS: f64 = 3.0;
/// More problems at once have to give this much more to be worth their threads.
const WORTH: f64 = 1.05;
const LEAST_SECONDS: f64 = 5.0;
const MOST_SECONDS: f64 = 240.0;

/// Batches a problem of a kind is worth. [CALC] Flat problems have taken the lead they can take after
/// about five, on 6,000 problems of the site (docs/GPU.md); the others end level with or ahead of the
/// CPU's search after these.
fn batches(kind: &str) -> f64 {
    match kind {
        "flat" => 5.0,
        "surface" => 14.0,
        "polyhedra" => 10.0,
        _ => 8.0,
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct Pace {
    /// The client's version and the GPU's name.
    made_by: String,
    pub parallel: usize,
    /// Seconds of a batch by problem.
    batch: BTreeMap<String, f64>,
}

/// The parts of an id that say how much work its problems are: the kind (a polytope's dimension
/// counts as one) and the number of pieces.
fn size(id: &str) -> (String, f64) {
    let mut parts = id.split('/');
    let kind = parts.next().unwrap_or("");
    let kind = if kind == "ndim" {
        let d = parts.next().unwrap_or("4");
        // balls run in the shader of the three-dimensional ones
        if parts.next() == Some("ball") { "balls".to_string() } else { format!("{kind}/{d}") }
    } else if kind == "balls" && !parts.next().unwrap_or("").starts_with("ballin") {
        // solids in a ball
        "polyhedra".to_string()
    } else {
        kind.to_string()
    };
    (kind, id.rsplit('/').next().and_then(|p| p.parse().ok()).unwrap_or(1.0))
}

impl Pace {
    fn maker(gpu: &dyn Hardener) -> String {
        format!("{} {}", env!("CARGO_PKG_VERSION"), gpu.name())
    }

    /// What a former start measured, when it was this client on this GPU.
    /// Kinds it did not measure are no use to a client that draws them.
    pub fn read(v: &Value, gpu: &dyn Hardener, flat_only: bool) -> Option<Pace> {
        let made_by = v.get("made_by")?.as_str()?.to_string();
        let batch: BTreeMap<String, f64> = v.get("batch")?.as_object()?.iter().filter_map(|(k, s)| Some((k.clone(), s.as_f64().filter(|s| *s > 0.0)?))).collect();
        let parallel = v.get("parallel")?.as_u64()? as usize;
        let whole = batch.keys().any(|k| k.starts_with("flat/")) && (flat_only || batch.keys().any(|k| !k.starts_with("flat/")));
        (made_by == Self::maker(gpu) && parallel > 0 && whole).then_some(Pace { made_by, parallel, batch })
    }

    pub fn json(&self) -> Value {
        json!({ "made_by": self.made_by, "parallel": self.parallel, "batch": self.batch })
    }

    /// Measure the machine: about a minute, less when only flat problems are drawn.
    pub fn measure(gpu: &dyn Hardener, flat_only: bool, threads: usize, stop: &dyn Fn() -> bool) -> Option<Pace> {
        let mut batch = BTreeMap::new();
        for id in MEASURED.iter().filter(|id| !flat_only || id.starts_with("flat/")) {
            if stop() {
                return None;
            }
            if let Some(s) = gpu.probe(id, 1) {
                batch.insert(id.to_string(), s);
            }
        }
        let (mut parallel, mut most) = (1, 0.0);
        for n in AT_ONCE.into_iter().filter(|n| *n <= threads) {
            // the work done, in seconds of the GPU alone: every number of threads gets the same mix
            let done = Mutex::new(0.0);
            let t = Instant::now();
            let end = t + Duration::from_secs_f64(TRY_SECONDS);
            std::thread::scope(|s| {
                for k in 0..n {
                    let (done, batch) = (&done, &batch);
                    s.spawn(move || {
                        for i in k.. {
                            let id = MEASURED[1 + i % 3];
                            let Some(work) = batch.get(id) else { break };
                            if Instant::now() >= end || gpu.probe(id, i as u32).is_none() {
                                break;
                            }
                            *done.lock().unwrap() += work;
                        }
                    });
                }
            });
            let rate = done.into_inner().unwrap() / t.elapsed().as_secs_f64();
            if rate > most * WORTH {
                (parallel, most) = (n, rate);
            }
        }
        // [CALC] these batches keep a GPU busy that searches leave waiting: their ends are polished, and
        // the server asked, in between. Where two of them do on an RX 6800, four searches at once
        // took a quarter more leads an hour than two, and eight no more than four.
        let parallel = (parallel * 2).clamp(4, MOST_AT_ONCE).min(threads.max(1));
        // a GPU lost on the way has measured nothing worth keeping
        (!batch.is_empty() && !stop() && gpu.takes(&Problem::new(7, 9, 20))).then_some(Pace { made_by: Self::maker(gpu), parallel, batch })
    }

    /// The seconds to search a problem for, `parallel` of them taking turns at the GPU.
    pub fn seconds(&self, id: &str, parallel: usize) -> f64 {
        let (kind, p) = size(id);
        let same = |k: &str| {
            let of = size(k).0;
            of == kind || (kind.starts_with("ndim") && of.starts_with("ndim"))
        };
        // the measured problem most like it: of the nearest dimension, then the nearest number of pieces
        let dimension = |k: &str| k.strip_prefix("ndim/").and_then(|k| k.split('/').next()).and_then(|d| d.parse::<f64>().ok()).unwrap_or(0.0);
        let far = |k: &str| (dimension(k) - dimension(id)).abs() * 10.0 + (size(k).1.max(1.0) / p.max(1.0)).ln().abs();
        let batch = self.batch.iter().filter(|b| same(b.0)).min_by(|a, b| far(a.0).total_cmp(&far(b.0))).map_or(PROBE_SECONDS, |b| *b.1);
        (batches(kind.split('/').next().unwrap_or("")) * batch * parallel as f64).clamp(LEAST_SECONDS, MOST_SECONDS)
    }

    /// What was found, for the log.
    pub fn describe(&self, parallel: usize) -> String {
        let mut kinds: Vec<String> = Vec::new();
        for id in self.batch.keys() {
            let kind = id.split('/').next().unwrap_or("").to_string();
            if !kinds.contains(&kind) {
                kinds.push(kind);
            }
        }
        let span = |kind: &String| {
            let all: Vec<f64> = self.batch.keys().filter(|k| k.starts_with(kind.as_str())).map(|k| self.seconds(k, parallel)).collect();
            format!("{kind} {:.0} to {:.0} s", all.iter().cloned().fold(f64::INFINITY, f64::min), all.iter().cloned().fold(0.0, f64::max))
        };
        format!("{parallel} problem(s) at once; {}", kinds.iter().map(span).collect::<Vec<_>>().join(", "))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_problem_gets_the_time_of_the_one_most_like_it() {
        let batch = [("flat/7/9/20", 0.5), ("flat/40/30/500", 2.0), ("ndim/4/simplex/cube/12", 1.0), ("ndim/10/cube/ball/5", 6.0)];
        let pace = Pace { made_by: "x".into(), parallel: 4, batch: batch.iter().map(|b| (b.0.to_string(), b.1)).collect() };
        assert_eq!(pace.seconds("flat/3/3/30", 4), 10.0);
        assert_eq!(pace.seconds("flat/3/3/400", 4), 40.0);
        assert_eq!(pace.seconds("flat/3/3/30", 1), LEAST_SECONDS);
        assert_eq!(pace.seconds("ndim/9/cube/cube/12", 4), 192.0);
        assert_eq!(pace.seconds("ndim/4/cube/cube/5", 4), 32.0);
        // a kind that could not be measured is taken to be slow
        assert_eq!(pace.seconds("sphere/5/12", 1), 8.0 * PROBE_SECONDS);
    }
}
