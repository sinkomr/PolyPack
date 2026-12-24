//! The kinds of `--dimensions` on the GPU (docs/GPU.md, "The other kinds"): balls in a ball or a
//! solid, in 3 to 10 dimensions. The GPU proposes packings by the thousand; the kind's own search,
//! which starts from the best of them with a short budget, polishes and checks them.

use crate::space_engine::{mix_seed, SpaceSearcher, Stream};
use polypack_gpu::balls::{BallRun, BallStart, Room};
use polypack_gpu::Gpu;
use polypack_spaceauto::{AutoJob, AutoResult};
use serde_json::{json, Value};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;
use std::time::{Duration, Instant};

/// Of a batch's ends, by the size the GPU gives, so many are legalised and ranked.
const LEGALISED: usize = 256;
/// The best of those that the kind's own search polishes, and its budget for one.
const POLISHED: usize = 12;
const POLISH_EVALUATIONS: u64 = 10_000;
/// The best of a batch is polished further when it is the best so far.
const DEEP_EVALUATIONS: u64 = 60_000;
/// A polish ends after so many seconds, whatever its budget: in many dimensions one is slow.
const POLISH_SECONDS: f64 = 0.4;
/// Threads that polish.
const POLISHERS: usize = 3;
/// Jobs on the GPU at once: one runs there while the other's ends are polished.
const AT_ONCE: usize = 2;

pub struct GpuSpaces {
    pub gpu: Arc<Gpu>,
    pub inner: Arc<dyn SpaceSearcher>,
    /// No job of the CPU's own search runs where the GPU can.
    pub only: bool,
    pub running: AtomicUsize,
}

/// The container and the number of balls of a problem of balls; None for any other problem.
fn balls_of(id: &str) -> Option<(Room, usize)> {
    if let Some(b) = polypack_balls::auto::parse_id(id) {
        if b.problem.piece != "ball" {
            return None;
        }
        let c = polypack_balls::container::container_of_problem(b.problem).ok()?;
        return Some((Room { d: 3, facets: c.map(|c| (c.n().to_vec(), c.b().to_vec())) }, b.p));
    }
    let n = polypack_ndim::auto::parse_id(id)?;
    if n.piece != "ball" {
        return None;
    }
    let d = n.d as usize;
    if n.container == "ball" {
        return Some((Room { d, facets: None }, n.p as usize));
    }
    let c = polypack_ndim::polytope::load_polytope(&format!("{d}:{}", n.container)).ok()?;
    Some((Room { d, facets: Some((c.n.clone(), c.b.clone())) }, n.p as usize))
}

fn centres(config: &Value, d: usize, p: usize) -> Option<Vec<f64>> {
    let list = config.get("pieces")?.as_array().filter(|l| l.len() == p)?;
    let x: Vec<f64> = list.iter().filter_map(|q| q.as_array()).flatten().filter_map(Value::as_f64).collect();
    (x.len() == d * p).then_some(x)
}

impl GpuSpaces {
    fn balls(&self, space: &str, job: &AutoJob, room: &Room, p: usize) -> Result<AutoResult, String> {
        let stop = || job.should_stop();
        let left = || job.deadline.saturating_duration_since(Instant::now()).as_secs_f64();
        let mut random = Stream::new(mix_seed(job.seed, 0x67_7075));
        let mut best = AutoResult { config: None, score: None, evaluations: 0, stopped: "time".into(), method: String::new() };
        let mut from = job.start.and_then(|c| centres(c, room.d, p));
        let fresh = from.is_none();
        let mut score = f64::INFINITY;
        for k in 0.. {
            if stop() {
                break;
            }
            let seed = mix_seed(job.seed, k);
            // from a packing, most batches shake it and some only stir it; which noise helps differs
            let run = match &from {
                _ if fresh && k == 0 => BallRun { start: BallStart::Lattices, noise: 0.03, long: 0.5 },
                _ if fresh && k == 1 => BallRun { start: BallStart::Random, noise: 1.0, long: 1.0 },
                None => BallRun { start: BallStart::Random, noise: 1.0, long: 1.0 },
                Some(x) if random.next() < 0.75 => BallRun { start: BallStart::Shaken(x), noise: 0.04, long: 1.0 },
                Some(x) => BallRun { start: BallStart::From(x), noise: 0.03 * 12f64.powf(random.next()), long: 1.0 },
            };
            let ends = self.gpu.pack_balls(room, p, &run, seed, &left, &stop)?;
            best.evaluations += ends.len() as u64;
            let mut legal: Vec<(f64, Vec<f64>)> = ends.iter().take(LEGALISED).filter_map(|e| room.legalise(&e.1)).collect();
            legal.sort_by(|a, b| a.0.total_cmp(&b.0));
            legal.dedup_by(|next, kept| next.0 - kept.0 <= 1e-7 * kept.0);
            // what ends far behind the best will not pass it by polishing
            legal.retain(|l| l.0 <= score * (1.0 + 1e-3));
            legal.truncate(POLISHED);
            let polish = |start: &Value, evaluations: u64| {
                let deadline = Instant::now() + Duration::from_secs_f64(POLISH_SECONDS.min(left().max(0.1)));
                self.inner.search(space, &AutoJob { id: job.id, start: Some(start), seed, max_evals: Some(evaluations), deadline, stop: job.stop })
            };
            let next = AtomicUsize::new(0);
            let some = || {
                let mut done = Vec::new();
                while let Some((size, x)) = legal.get(next.fetch_add(1, Ordering::Relaxed)) {
                    done.push(polish(&json!({ "s": size, "pieces": x.chunks_exact(room.d).collect::<Vec<_>>() }), POLISH_EVALUATIONS));
                }
                done
            };
            let done: Vec<_> = std::thread::scope(|s| {
                let threads: Vec<_> = (0..POLISHERS).map(|_| s.spawn(some)).collect();
                threads.into_iter().flat_map(|t| t.join().unwrap_or_default()).collect()
            });
            let mut keep = |r: AutoResult, best: &mut AutoResult| {
                let mut better = false;
                best.evaluations += r.evaluations;
                best.method = r.method;
                if let (Some(c), Some(s)) = (r.config, r.score) {
                    if s < score {
                        score = s;
                        better = true;
                        from = centres(&c, room.d, p).or(from.take());
                        (best.config, best.score) = (Some(c), Some(s));
                    }
                }
                better
            };
            let mut better = false;
            for r in done {
                better |= keep(r?, &mut best);
            }
            if better {
                if let Some(c) = best.config.clone() {
                    keep(polish(&c, DEEP_EVALUATIONS)?, &mut best);
                }
            }
        }
        if job.stop.load(Ordering::Relaxed) {
            best.stopped = "stop".into();
        }
        Ok(best)
    }
}

/// A place among the jobs on the GPU, given back when dropped.
struct Place<'a>(&'a AtomicUsize);

impl Drop for Place<'_> {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::Relaxed);
    }
}

impl SpaceSearcher for GpuSpaces {
    fn search(&self, space: &str, job: &AutoJob) -> Result<AutoResult, String> {
        let place = Place(&self.running);
        let before = self.running.fetch_add(1, Ordering::Relaxed);
        if (before < AT_ONCE || self.only) && !self.gpu.lost() {
            if let Some((room, p)) = balls_of(job.id).filter(|(room, p)| self.gpu.ball_replicas(room, *p).is_some()) {
                let r = self.balls(space, job, &room, p);
                match r {
                    Err(why) => crate::volunteer::log(&format!("The GPU failed: {why}")),
                    r => return r,
                }
            }
        }
        drop(place);
        self.inner.search(space, job)
    }
}
