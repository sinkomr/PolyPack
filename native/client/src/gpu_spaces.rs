//! The kinds of `--dimensions` on the GPU (docs/GPU.md, "The other kinds"): balls in a ball or a
//! solid, in 3 to 10 dimensions. The GPU proposes packings by the thousand; the kind's own search,
//! which starts from the best of them with a short budget, polishes and checks them.

use crate::space_engine::{mix_seed, SpaceSearcher, Stream};
use polypack_gpu::balls::{BallRun, BallStart, Room};
use polypack_gpu::solids::{SolidRun, SolidStart, Solids};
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
const POLISH_SECONDS: f64 = 1.0;
/// Of a job's time left, a batch may take this much: the rest is for polishing its ends.
const BATCH_SHARE: f64 = 0.6;
const LEAST_SECONDS: f64 = 0.8;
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

/// A problem the GPU has a shader for. A packing is a flat list of the pieces' numbers, as many for
/// each as in the kind's configurations.
enum Shapes {
    Balls(Room),
    Solids(Solids),
}

/// Where a batch starts.
enum From<'a> {
    Random,
    Lattices,
    Packing(&'a [f64], f64),
    Shaken(&'a [f64]),
}

impl Shapes {
    /// The problem of an id, and its number of pieces; None when no shader takes it.
    fn of(id: &str) -> Option<(Shapes, usize)> {
        balls_of(id).map(|(room, p)| (Shapes::Balls(room), p)).or_else(|| solids_of(id).map(|(s, p)| (Shapes::Solids(s), p)))
    }

    fn width(&self) -> usize {
        match self {
            Shapes::Balls(room) => room.d,
            Shapes::Solids(_) => 7,
        }
    }

    /// How far (relative) polishing brings an end below the size it has.
    fn slack(&self) -> f64 {
        match self {
            Shapes::Balls(_) => 1e-3,
            Shapes::Solids(_) => 0.03,
        }
    }

    fn fits(&self, gpu: &Gpu, p: usize) -> bool {
        match self {
            Shapes::Balls(room) => gpu.ball_replicas(room, p).is_some(),
            Shapes::Solids(s) => gpu.solid_replicas(s, p).is_some(),
        }
    }

    /// The best ends of a batch, smallest first, by the size they will have as nearly as is known.
    fn batch(&self, gpu: &Gpu, p: usize, from: From, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<(usize, Vec<(f64, Vec<f64>)>), String> {
        let noise = match from {
            From::Packing(_, noise) => noise,
            From::Random => 1.0,
            _ => 0.04,
        };
        match self {
            Shapes::Balls(room) => {
                let (start, long) = match from {
                    From::Random => (BallStart::Random, 1.0),
                    From::Lattices => (BallStart::Lattices, 0.5),
                    From::Packing(x, _) => (BallStart::From(x), 1.0),
                    From::Shaken(x) => (BallStart::Shaken(x), 1.0),
                };
                let ends = gpu.pack_balls(room, p, &BallRun { start, noise, long }, seed, seconds, stop)?;
                Ok((ends.len(), ends.iter().take(LEGALISED).filter_map(|e| room.legalise(&e.1)).collect()))
            }
            Shapes::Solids(s) => {
                let poses = |x: &[f64]| x.chunks_exact(7).map(|q| std::array::from_fn(|k| q[k])).collect::<Vec<[f64; 7]>>();
                let packing = match from {
                    From::Packing(x, _) | From::Shaken(x) => poses(x),
                    _ => Vec::new(),
                };
                let start = match from {
                    From::Packing(..) => SolidStart::From(&packing),
                    From::Shaken(_) => SolidStart::Shaken(&packing),
                    _ => SolidStart::Random,
                };
                let ends = gpu.pack_solids(s, p, &SolidRun { start, noise, long: 0.5 }, seed, seconds, stop)?;
                let runs = ends.len();
                Ok((runs, ends.into_iter().take(LEGALISED).map(|e| (e.0, e.1.concat())).collect()))
            }
        }
    }
}

/// The solids, container and number of pieces of a problem of polyhedra, or of solids in a ball.
fn solids_of(id: &str) -> Option<(Solids, usize)> {
    let (piece, container, p) = if let Some(b) = polypack_balls::auto::parse_id(id) {
        (b.problem.piece.clone(), None, b.p)
    } else {
        let h = polypack_polyhedra::auto::parse_id(id)?;
        let problem = polypack_polyhedra::problems::get_problem(&h.code)?;
        (problem.piece, Some(problem.container), h.p)
    };
    let s = polypack_polyhedra::get_solid(&piece).ok()?;
    let facets = match container {
        None => None,
        Some(c) => {
            let c = polypack_polyhedra::get_solid(&c).ok()?;
            Some(c.n.chunks_exact(3).zip(&c.offsets).map(|(n, b)| ([n[0], n[1], n[2]], *b)).collect())
        }
    };
    Some((Solids { vertices: s.v.chunks_exact(3).map(|v| [v[0], v[1], v[2]]).collect(), inradius: s.inradius, facets }, p))
}

fn numbers(config: &Value, width: usize, p: usize) -> Option<Vec<f64>> {
    let list = config.get("pieces")?.as_array().filter(|l| l.len() == p)?;
    let x: Vec<f64> = list.iter().filter_map(|q| q.as_array()).flatten().filter_map(Value::as_f64).collect();
    (x.len() == width * p).then_some(x)
}

impl GpuSpaces {
    fn run(&self, space: &str, job: &AutoJob, shapes: &Shapes, p: usize) -> Result<AutoResult, String> {
        let stop = || job.should_stop();
        let left = || job.deadline.saturating_duration_since(Instant::now()).as_secs_f64();
        let mut random = Stream::new(mix_seed(job.seed, 0x67_7075));
        let mut best = AutoResult { config: None, score: None, evaluations: 0, stopped: "time".into(), method: String::new() };
        let mut from = job.start.and_then(|c| numbers(c, shapes.width(), p));
        let fresh = from.is_none();
        let mut score = f64::INFINITY;
        for k in 0.. {
            // what is left at the end is too short for a batch and its polish
            if stop() || (k > 0 && left() < LEAST_SECONDS) {
                break;
            }
            let seed = mix_seed(job.seed, k);
            // from a packing, most batches shake it and some only stir it; which noise helps differs
            let start = match &from {
                _ if fresh && k == 0 => From::Lattices,
                _ if fresh && k == 1 => From::Random,
                None => From::Random,
                Some(x) if random.next() < 0.75 => From::Shaken(x),
                Some(x) => From::Packing(x, 0.03 * 12f64.powf(random.next())),
            };
            let (runs, mut legal) = shapes.batch(&self.gpu, p, start, seed, &|| BATCH_SHARE * left(), &stop)?;
            best.evaluations += runs as u64;
            legal.sort_by(|a, b| a.0.total_cmp(&b.0));
            legal.dedup_by(|next, kept| next.0 - kept.0 <= 1e-7 * kept.0);
            // what ends far behind the best will not pass it by polishing
            legal.retain(|l| l.0 <= score * (1.0 + shapes.slack()));
            legal.truncate(POLISHED);
            let polish = |start: &Value, evaluations: u64| {
                let deadline = Instant::now() + Duration::from_secs_f64(POLISH_SECONDS.min(left().max(0.1)));
                self.inner.search(space, &AutoJob { id: job.id, start: Some(start), seed, max_evals: Some(evaluations), deadline, stop: job.stop })
            };
            let next = AtomicUsize::new(0);
            let some = || {
                let mut done = Vec::new();
                while let Some((size, x)) = legal.get(next.fetch_add(1, Ordering::Relaxed)) {
                    done.push(polish(&json!({ "s": size, "pieces": x.chunks_exact(shapes.width()).collect::<Vec<_>>() }), POLISH_EVALUATIONS));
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
                        from = numbers(&c, shapes.width(), p).or(from.take());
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
    fn job_share(&self, id: &str) -> Option<f64> {
        // a batch and its polish need seconds, not the second a job starts with
        matches!(Shapes::of(id), Some((Shapes::Solids(_), _))).then_some(0.45)
    }

    fn search(&self, space: &str, job: &AutoJob) -> Result<AutoResult, String> {
        let place = Place(&self.running);
        let before = self.running.fetch_add(1, Ordering::Relaxed);
        if (before < AT_ONCE || self.only) && !self.gpu.lost() {
            if let Some((shapes, p)) = Shapes::of(job.id).filter(|(s, p)| s.fits(&self.gpu, *p)) {
                let r = self.run(space, job, &shapes, p);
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
