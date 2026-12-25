//! Soft-to-rigid hardening (polypack_flat's `harden`) on a GPU: thousands of independent runs of
//! one flat problem at a time, through Vulkan compute.
//!
//! The GPU works in single precision and only proposes arrangements. Nothing it returns is taken
//! as valid: each arrangement is legalised, scored and polished by polypack_flat, in double
//! precision and with the server's rule, as an arrangement from any other start.
//!
//! See docs/GPU.md for the design and the measurements.

pub mod balls;
pub mod curved;
pub mod polytopes;
pub mod solids;
pub mod torus;
mod moves;
mod queue;
mod shader;
mod vk;

use polypack_flat::methods::harden::{Params, Stages};
use polypack_flat::rng::{mix_seed, Rng};
use polypack_flat::shapes::{piece_inradius, Config, Pose, Problem};
use std::collections::VecDeque;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Condvar, Mutex, PoisonError};
use std::time::Duration;

/// Pieces moved at once, over all replicas: enough to keep a large GPU's lanes filled.
const PIECES_AT_ONCE: usize = 1 << 18;
/// Pipelines kept for problems seen lately.
const PIPELINES: usize = 16;

/// A shader and the constants it was specialised with.
type Key = (&'static str, String);

struct Inner {
    device: vk::Device,
    pipelines: Vec<(Key, ash::vk::Pipeline)>,
}

/// An open GPU. Runs from several threads take turns, in the order they asked.
pub struct Gpu {
    turns: Turns,
    /// The same queue between this machine's processes.
    machine: queue::Machine,
    inner: Mutex<Inner>,
    name: String,
    limits: vk::Limits,
    lost: AtomicBool,
}

/// A queue at the GPU. A mutex alone would let a thread whose runs follow each other closely keep
/// the others waiting for as long as it likes.
#[derive(Default)]
struct Turns {
    /// The next number to give out, and the numbers waiting; the first of them has its turn.
    state: Mutex<(u64, VecDeque<u64>)>,
    moved: Condvar,
}

struct Turn<'a>(&'a Turns, u64);

impl Turns {
    /// None when `stop` answered true before the turn came.
    fn wait(&self, stop: &dyn Fn() -> bool) -> Option<Turn<'_>> {
        let mut s = self.state.lock().unwrap_or_else(PoisonError::into_inner);
        let turn = Turn(self, s.0);
        s.0 += 1;
        s.1.push_back(turn.1);
        while s.1.front() != Some(&turn.1) {
            s = self.moved.wait_timeout(s, Duration::from_millis(50)).unwrap_or_else(PoisonError::into_inner).0;
            // `stop` may take its time (a pause): the queue is not locked meanwhile
            drop(s);
            if stop() {
                return None;
            }
            s = self.state.lock().unwrap_or_else(PoisonError::into_inner);
        }
        Some(turn)
    }
}

impl Drop for Turn<'_> {
    fn drop(&mut self) {
        self.0.state.lock().unwrap_or_else(PoisonError::into_inner).1.retain(|&n| n != self.1);
        self.0.moved.notify_all();
    }
}

/// Where a batch's runs start.
#[derive(Clone, Copy, Debug)]
pub enum Start<'a> {
    Random,
    /// All from one arrangement, told apart by their noise.
    From(&'a Config),
    /// From one arrangement, each changed by a move of its own (moves.rs) and pressed into a
    /// smaller container, which keeps its size until the settling phase.
    Shaken(&'a Config),
}

/// The end of one replica: true shapes in the moving container's frame, overlaps not yet removed.
#[derive(Clone, Debug)]
pub struct Replica {
    /// Which of the batch's starts it came from.
    pub index: usize,
    /// The container's size when the run ended; the legalised arrangement's is near it.
    pub size: f64,
    pub config: Config,
}

impl Gpu {
    /// Open the machine's first GPU, or the first device whose name contains `wanted`.
    pub fn open(wanted: Option<&str>) -> Result<Gpu, String> {
        let device = vk::Device::open(wanted)?;
        Ok(Gpu { turns: Turns::default(), machine: queue::Machine::open(&device.name), name: device.name.clone(), limits: device.limits, lost: AtomicBool::new(false), inner: Mutex::new(Inner { device, pipelines: Vec::new() }) })
    }

    pub fn name(&self) -> &str {
        &self.name
    }

    /// Replicas in one run of a problem; None when the device cannot run it.
    pub fn replicas(&self, problem: &Problem) -> Option<usize> {
        let shape = shader::layout(problem.p, &self.limits)?;
        let bytes = 4 * (6 * problem.p + 2) as u64;
        let most = (self.limits.buffer_bytes / bytes).min(self.limits.workgroups as u64 * shape.replicas as u64) as usize;
        let groups = (PIECES_AT_ONCE / problem.p).min(most) / shape.replicas;
        Some(groups.max(1) * shape.replicas)
    }

    /// Whether the device was lost: every run fails from then on.
    pub fn lost(&self) -> bool {
        self.lost.load(Ordering::Relaxed)
    }

    /// Harden `replicas(problem)` starts. The path must be "harden" or "rigid". A device too slow
    /// to end them all in `seconds` (asked when the GPU is free for this batch) leaves some out.
    /// The ends come back smallest container first, without those left out or diverged; none when
    /// `stop` answered true before the end, or when not even one workgroup's runs fit the time.
    pub fn harden(&self, problem: Problem, params: &Params, start: Start, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<Replica>, String> {
        params.check()?;
        let rigid = match params.path.as_str() {
            "harden" => false,
            "rigid" => true,
            other => return Err(format!("the GPU does not follow the path {other}")),
        };
        if !rigid && params.tau0 != 1.0 {
            return Err("the GPU hardens from tau0 = 1 only".into());
        }
        let shape = shader::layout(problem.p, &self.limits).ok_or("the problem has too many pieces for this GPU")?;
        let replicas = self.replicas(&problem).ok_or("the problem has too many pieces for this GPU")?;
        let p = problem.p;
        let stride = 6 * p + 2;
        let mut state = vec![0f32; replicas * stride];
        let mut stages = Stages::new(problem);
        let mut rng = Rng::new(seed);
        let from = match start {
            Start::Random => None,
            Start::From(c) | Start::Shaken(c) => Some(c),
        };
        let shaken = matches!(start, Start::Shaken(_));
        let adopted = from.map(|s| {
            let (poses, size) = stages.adopt(s);
            (poses.to_vec(), size)
        });
        for r in state.chunks_exact_mut(stride) {
            let (poses, size) = match &adopted {
                Some((poses, size)) => (&poses[..], *size),
                None => stages.scatter(params.fill, &mut rng),
            };
            for (to, q) in r.chunks_exact_mut(6).zip(poses) {
                to[..3].copy_from_slice(&[q.x as f32, q.y as f32, q.theta as f32]);
            }
            r[6 * p] = size as f32;
            if shaken {
                let mut pieces = poses.to_vec();
                let f = moves::shake(problem.n, &mut pieces, &mut rng);
                for (to, q) in r.chunks_exact_mut(6).zip(&pieces) {
                    to[..3].copy_from_slice(&[(q.x * f) as f32, (q.y * f) as f32, q.theta as f32]);
                }
                r[6 * p] = (size * f) as f32;
            }
        }

        // a supplied arrangement is not compressed first
        let compress = if from.is_some() { 0 } else { params.compress_steps };
        let steps = compress + params.morph_steps + params.settle_steps;
        let length = 2.0 * piece_inradius(problem.n);
        let push = |first: u32, count: u32| {
            vk::push_words(&[
                first,
                count,
                compress,
                params.morph_steps,
                params.settle_steps,
                mix_seed(seed, 0x6770_7500),
                ((params.pressure * length) as f32).to_bits(),
                ((params.noise * length) as f32).to_bits(),
                if shaken { compress + params.morph_steps } else { 0 },
            ])
        };
        let constants = shader::constants(&problem, rigid, shape);
        let ended = self.run_shader("harden", &constants, shader::SOURCE, &mut state, (replicas / shape.replicas) as u32, steps, seconds, &push, stop)?;
        state.truncate(ended as usize * shape.replicas * stride);
        let unit = polypack_flat::methods::harden::size_unit(problem.m);
        let mut ends: Vec<Replica> = state
            .chunks_exact(stride)
            .enumerate()
            .filter(|(_, r)| r.iter().all(|v| v.is_finite() && v.abs() < 1e5))
            .map(|(index, r)| Replica {
                index,
                size: r[6 * p] as f64 / unit,
                config: Config {
                    n: problem.n,
                    m: problem.m,
                    pieces: r[..6 * p].chunks_exact(6).map(|q| Pose::new(q[0] as f64, q[1] as f64, q[2] as f64)).collect(),
                    phi: 0.0,
                },
            })
            .collect();
        ends.sort_by(|a, b| a.size.total_cmp(&b.size));
        Ok(ends)
    }

    /// Wait for a turn at the GPU, then run the shader made of `constants` and `source` over `state`
    /// (vk::Device::run): the workgroups that ended, 0 when `stop` said so.
    #[allow(clippy::too_many_arguments)]
    fn run_shader(
        &self,
        name: &'static str,
        constants: &str,
        source: &str,
        state: &mut [f32],
        workgroups: u32,
        steps: u32,
        seconds: &dyn Fn() -> f64,
        push: &dyn Fn(u32, u32) -> [u8; vk::PUSH_BYTES],
        stop: &dyn Fn() -> bool,
    ) -> Result<u32, String> {
        let Some(_turn) = self.turns.wait(stop) else { return Ok(0) };
        let Some(_machine) = self.machine.wait(stop) else { return Ok(0) };
        let mut inner = self.inner.lock().map_err(|_| {
            // a run panicked: what it left behind is unknown
            self.lost.store(true, Ordering::Relaxed);
            "the GPU failed earlier"
        })?;
        let ended = inner
            .pipeline((name, constants.to_string()), source)
            .and_then(|pipeline| inner.device.run(pipeline, state, workgroups, steps, seconds(), push, stop));
        self.lost.store(inner.device.lost.get(), Ordering::Relaxed);
        ended
    }
}

impl Inner {
    /// The pipeline of a shader, built when it is not among those kept.
    fn pipeline(&mut self, key: Key, source: &str) -> Result<ash::vk::Pipeline, String> {
        if let Some(i) = self.pipelines.iter().position(|(k, _)| *k == key) {
            let kept = self.pipelines.remove(i);
            self.pipelines.push(kept);
        } else {
            let spirv = shader::compile(&format!("{}{source}", key.1))?;
            let made = self.device.pipeline(&spirv)?;
            if self.pipelines.len() == PIPELINES {
                let (_, old) = self.pipelines.remove(0);
                self.device.destroy_pipeline(old);
            }
            self.pipelines.push((key, made));
        }
        Ok(self.pipelines[self.pipelines.len() - 1].1)
    }
}

impl Drop for Inner {
    fn drop(&mut self) {
        for (_, p) in self.pipelines.drain(..) {
            self.device.destroy_pipeline(p);
        }
    }
}
