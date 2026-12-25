//! The GPU as one more place where jobs run (--gpu): it hardens thousands of starts at a time
//! (polypack-gpu), and the best of their ends are legalised and polished here, in double
//! precision, before the engine sees them. The build needs the `gpu` feature.

use crate::engine::{policy, Job, JobResult};
use crate::space_engine::SpaceSearcher;
use polypack_flat::clock::ClockKind;
use polypack_flat::enclose::enclose_fast;
use polypack_flat::methods::harden::{Params, Stages};
use polypack_flat::rng::mix_seed;
use polypack_flat::shapes::{Config, Problem};
use polypack_flat::{run, Budget, Control, Method, RunOptions};
use serde_json::Value;
use std::cell::Cell;
use std::sync::Arc;
use std::time::{Duration, Instant};

/// Hardens a batch of starts at once.
pub trait Hardener: Spaces + Send + Sync {
    fn name(&self) -> &str;
    fn takes(&self, problem: &Problem) -> bool;
    /// The seconds a batch of runs from nothing takes on a problem ("flat/N/M/P", or the id of another
    /// kind's), its turn at the GPU waited for; None when it cannot run.
    fn probe(&self, id: &str, seed: u32) -> Option<f64>;
    /// Whether a problem of another kind has a search on the GPU.
    fn takes_space(&self, id: &str) -> bool;
    /// The ends of a batch, smallest container first and not yet legalised: from random starts, or
    /// all from `start`, each after a move of its own when `shake` asks for it; as many as the GPU
    /// can bring to an end in `seconds`, asked when their turn has come. Empty when that is none,
    /// or when `stop` ended it.
    #[allow(clippy::too_many_arguments)]
    fn harden(&self, problem: Problem, params: &Params, start: Option<&Config>, shake: bool, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<Config>, String>;
}

/// The longest a batch is measured for: on a slow GPU it has fewer runs then, as in a search.
pub const PROBE_SECONDS: f64 = 8.0;

/// Whether this GPU, given the kinds' own searches, has a search of its own for some of them.
pub trait Spaces {
    /// `only`: no job of the CPU's own search runs where the GPU can; `cores` and `low_priority` are for
    /// the threads that polish what the GPU found.
    fn spaces(&self, inner: Arc<dyn SpaceSearcher>, only: bool, cores: usize, low_priority: bool) -> Arc<dyn SpaceSearcher>;
}

/// Of a batch's ends, by the size the GPU gives, one in this many is legalised and scored (and at
/// least `LEGALISED`): the order by size is nearly the order by score.
const LEGALISED_SHARE: usize = 8;
const LEGALISED: usize = 512;
/// The best of the scored ends that are polished: polish changes their order.
const POLISHED: usize = 3;
/// Scores closer than this (relative) are taken for the same arrangement and polished once.
const SAME: f64 = 1e-6;
/// Budget of one polish. [CALC] A run ends within about 1e-6 of its polished score, and the first
/// 30 evaluations gain most of that; the engine's other jobs refine the best further.
const POLISH_EVALUATIONS: u64 = 40;
const POLISH_SECONDS: f64 = 5.0;
const POLISH_LEAST_SECONDS: f64 = 0.2;

/// Termination of a job that shows the GPU to be of no use to its search: it was lost.
pub const NO_GPU: &str = "no-gpu";
/// Termination of a job no run of which ended in its time: the GPU is too slow, or others kept it busy.
pub const TOO_SLOW: &str = "too-slow";

/// The lanes a search gives to GPU jobs. A search on its own has two, so that the GPU works on one
/// while the ends of the other are polished; several searches do that for each other.
pub fn lanes(gpu: Option<&Arc<dyn Hardener>>, problem: &Problem, parallel_problems: usize) -> usize {
    match gpu {
        Some(g) if g.takes(problem) => if parallel_problems == 1 { 2 } else { 1 },
        _ => 0,
    }
}

/// Run a job on the GPU. The result names the polish that made it, with the seed and the budget of
/// that polish: like every job from a start, it does not say where the start came from.
pub fn run_gpu_job(job: Job, gpu: &dyn Hardener, control: &Control) -> JobResult {
    let begun = Instant::now();
    let paused = Cell::new(Duration::ZERO);
    let left = || job.time_s - (begun.elapsed() - paused.get()).as_secs_f64();
    let stop = || {
        let t = Instant::now();
        while control.paused() && !control.aborted() {
            std::thread::sleep(Duration::from_millis(50));
        }
        paused.set(paused.get() + t.elapsed());
        control.aborted() || left() <= 0.0
    };
    let mut result = JobResult {
        score: None,
        valid: false,
        strict: false,
        best: None,
        params: Value::Null,
        evaluations: 0,
        wall_time: 0.0,
        termination: "completed".into(),
        job: job.clone(),
    };
    let params: Params = match &job.params {
        Value::Null => Params::default(),
        given => serde_json::from_value(given.clone()).expect("the engine's own parameters"),
    };
    let ends = match gpu.harden(job.problem, &params, job.start.as_ref(), job.shake, job.seed, &|| (policy::GPU_MOST * job.time_s).min(left()), &stop) {
        Ok(ends) => ends,
        Err(why) => {
            crate::volunteer::log(&format!("The GPU failed: {why}"));
            result.termination = if gpu.takes(&job.problem) { "error" } else { NO_GPU }.into();
            return result;
        }
    };
    if ends.is_empty() {
        result.termination = if control.aborted() { "aborted" } else { TOO_SLOW }.into();
        return result;
    }
    let mut stages = Stages::new(job.problem);
    let mut legal: Vec<(f64, Config)> = Vec::new();
    for end in ends.iter().take(LEGALISED.max(ends.len() / LEGALISED_SHARE)) {
        // the best few are taken in any case: they are what the batch was for
        if control.aborted() || (legal.len() >= POLISHED && stop()) {
            break;
        }
        if let Some(c) = stages.legalise(end) {
            result.evaluations += 1;
            legal.push((enclose_fast(c.n, &c.pieces, c.m, 0.0).size, c));
        }
    }
    legal.sort_by(|a, b| a.0.total_cmp(&b.0));
    legal.dedup_by(|next, kept| next.0 - kept.0 <= SAME * kept.0);
    for (k, (_, start)) in legal.into_iter().take(POLISHED).enumerate() {
        if k > 0 && stop() {
            break;
        }
        let polish = Job {
            method: Method::Polish,
            params: Value::Null,
            seed: mix_seed(job.seed, k as u32),
            time_s: left().clamp(POLISH_LEAST_SECONDS, POLISH_SECONDS),
            evals: Some(POLISH_EVALUATIONS),
            start: Some(start),
            final_polish: false,
            kind: "polish",
            ..job.clone()
        };
        let r = run(
            job.problem,
            RunOptions {
                method: polish.method,
                params: Value::Null,
                start: polish.start.clone(),
                budget: Budget { evals: polish.evals, time_s: Some(polish.time_s) },
                seed: polish.seed,
                final_polish: false,
                control,
                clock: ClockKind::Wall,
            },
        );
        result.evaluations += r.evaluations;
        let better = match (r.score, result.score) {
            (Some(new), Some(old)) => (r.strict && !result.strict) || (r.strict == result.strict && new < old),
            (new, _) => new.is_some(),
        };
        if r.valid && better {
            (result.score, result.valid, result.strict, result.best) = (r.score, true, r.strict, r.best);
            (result.params, result.job) = (r.params, polish);
        }
    }
    result.wall_time = begun.elapsed().as_secs_f64();
    if control.aborted() {
        result.termination = "aborted".into();
    }
    result
}

/// Open the GPU --gpu names: "auto" for the machine's first one, else a part of its name.
#[cfg(feature = "gpu")]
pub fn open(which: &str) -> Result<Arc<dyn Hardener>, String> {
    struct Vulkan(Arc<polypack_gpu::Gpu>);
    impl Spaces for Vulkan {
        fn spaces(&self, inner: Arc<dyn SpaceSearcher>, only: bool, cores: usize, low_priority: bool) -> Arc<dyn SpaceSearcher> {
            #[cfg(feature = "real-search")]
            return Arc::new(crate::gpu_spaces::GpuSpaces { gpu: self.0.clone(), inner, only, running: Default::default(), crew: crate::gpu_spaces::Crew::new(cores, low_priority) });
            #[cfg(not(feature = "real-search"))]
            {
                let _ = (only, cores, low_priority);
                inner
            }
        }
    }
    impl Hardener for Vulkan {
        fn name(&self) -> &str {
            self.0.name()
        }
        fn takes(&self, problem: &Problem) -> bool {
            !self.0.lost() && self.0.replicas(problem).is_some()
        }
        fn probe(&self, id: &str, seed: u32) -> Option<f64> {
            let t = Instant::now();
            if let Some(flat) = id.strip_prefix("flat/") {
                let q: Vec<u32> = flat.split('/').filter_map(|x| x.parse().ok()).collect();
                let problem = Problem::new(*q.first()?, *q.get(1)?, *q.get(2)? as usize);
                let ends = self.0.harden(problem, &Params::default(), polypack_gpu::Start::Random, seed, &|| PROBE_SECONDS, &|| false).ok()?;
                return (!ends.is_empty()).then(|| t.elapsed().as_secs_f64());
            }
            #[cfg(feature = "real-search")]
            return crate::gpu_spaces::probe(&self.0, id, seed);
            #[cfg(not(feature = "real-search"))]
            None
        }
        fn takes_space(&self, id: &str) -> bool {
            #[cfg(feature = "real-search")]
            return !self.0.lost() && crate::gpu_spaces::takes(&self.0, id);
            #[cfg(not(feature = "real-search"))]
            {
                let _ = id;
                false
            }
        }
        fn harden(&self, problem: Problem, params: &Params, start: Option<&Config>, shake: bool, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<Config>, String> {
            use polypack_gpu::Start;
            let start = match start {
                None => Start::Random,
                Some(c) if shake => Start::Shaken(c),
                Some(c) => Start::From(c),
            };
            let ends = self.0.harden(problem, params, start, seed, seconds, stop)?;
            Ok(ends.into_iter().map(|e| e.config).collect())
        }
    }
    if which.is_empty() {
        return Err("no device named".into());
    }
    let wanted = if which.eq_ignore_ascii_case("auto") { None } else { Some(which) };
    Ok(Arc::new(Vulkan(Arc::new(polypack_gpu::Gpu::open(wanted)?))))
}

#[cfg(not(feature = "gpu"))]
pub fn open(_which: &str) -> Result<Arc<dyn Hardener>, String> {
    Err("this build has no GPU support; build it with: cargo build --release -p polypack-native --features gpu".into())
}
