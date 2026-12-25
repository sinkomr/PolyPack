//! Surfaces of solids with regular faces, on the GPU: without folds each face is a flat problem of
//! its own, and what is left is how many pieces each kind of face holds. With folds allowed, that
//! packing is a start for the kind's own search.

use crate::space_engine::{mix_seed, SpaceSearcher};
use polypack_flat::clock::ClockKind;
use polypack_flat::enclose::{auto_orient, enclose};
use polypack_flat::methods::harden::{Params, Stages};
use polypack_flat::shapes::{container_inradius, piece_area, piece_inradius, Config, Pose, Problem};
use polypack_flat::{run, Budget, Control, Method, RunOptions};
use polypack_gpu::{Gpu, Start};
use polypack_spaceauto::{AutoJob, AutoResult};
use polypack_surface::parts::SurfacePose;
use polypack_surface::solids::{get_solid, is_solid_name, Solid};
use polypack_surface::validate::{validate_nofold, SurfaceConfig, ValidateOptions};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Instant;

/// Of a job with folds, the share spent without them.
const FLAT_SHARE: f64 = 0.35;
/// The densest a face not tried yet is taken to be packed: a hope, so that no better share of the
/// pieces among the faces goes untried. It falls through a search, to the second, so that it ends
/// with faces that were tried.
const HOPED_DENSITY: (f64, f64) = (0.92, 0.4);

pub struct Faces {
    solid: &'static Solid,
    folds: bool,
    n: u32,
    p: usize,
    /// Sides of a face, and the faces that have them.
    kinds: Vec<(u32, Vec<usize>)>,
}

/// The problem of an id, when its solid's faces are regular polygons but not all alike (those that
/// are, are Face in gpu_spaces.rs), or when it allows folds.
pub fn of(id: &str) -> Option<Faces> {
    let parts: Vec<&str> = id.split('/').collect();
    let [_, name, mode @ ("fold" | "nofold"), n, p] = parts[..] else { return None };
    if parts[0] != "surface" || !is_solid_name(name) {
        return None;
    }
    let (solid, folds) = (get_solid(name).ok()?, mode == "fold");
    if !solid.regular.iter().all(|r| *r) || (solid.uniform && !folds) {
        return None;
    }
    let mut kinds: Vec<(u32, Vec<usize>)> = Vec::new();
    for (f, &m) in solid.sides.iter().enumerate() {
        match kinds.iter_mut().find(|k| k.0 == m as u32) {
            Some(k) => k.1.push(f),
            None => kinds.push((m as u32, vec![f])),
        }
    }
    Some(Faces { solid, folds, n: n.parse().ok()?, p: p.parse().ok().filter(|p| (1..=100).contains(p))?, kinds })
}

/// The best packing known of k pieces in a face of m sides, in the face's frame, and its side.
type Table = HashMap<(u32, usize), (f64, Config)>;

/// Keep a face's packing, moved to the face's frame, when it is the smallest of as many pieces.
fn keep(table: &mut Table, c: Config) -> bool {
    let (m, k) = (c.m, c.pieces.len());
    let (a, b) = (enclose(c.n, &c.pieces, m, c.phi), auto_orient(c.n, &c.pieces, m, c.phi));
    let at = if b.size < a.size { b } else { a };
    if table.get(&(m, k)).is_some_and(|t| at.size >= t.0 * (1.0 - 1e-9)) {
        return false;
    }
    let (s, co) = (-at.phi).sin_cos();
    let pieces = c.pieces.iter().map(|q| (q.x - at.cx, q.y - at.cy, q.theta)).map(|(x, y, t)| Pose::new(co * x - s * y, s * x + co * y, t - at.phi)).collect();
    table.insert((m, k), (at.size, Config { n: c.n, m, pieces, phi: 0.0 }));
    true
}

impl Faces {
    /// The side of a face of m sides that holds k pieces: the best known, or what is hoped for.
    fn side(&self, table: &Table, hope: f64, m: u32, k: usize) -> f64 {
        match table.get(&(m, k)) {
            _ if k == 0 => 0.0,
            Some(t) => t.0,
            None => {
                let r = container_inradius(m);
                // a regular face of side 1 has the area m r / 2
                let hoped = (k as f64 * piece_area(self.n) / (hope * m as f64 * r / 2.0)).sqrt().max(piece_inradius(self.n) / r);
                // nor does it take less than a packing of fewer pieces does
                let fewer = (1..k).rev().find_map(|j| table.get(&(m, j))).map_or(0.0, |t| t.0 * 0.999);
                hoped.max(fewer)
            }
        }
    }

    /// The least side at which the faces hold all pieces, and the pieces in each kind of face.
    fn share(&self, table: &Table, hope: f64) -> (f64, Vec<usize>) {
        let mut held = vec![0usize; self.kinds.len()];
        let mut side = 0.0f64;
        while self.kinds.iter().zip(&held).map(|(k, h)| k.1.len() * h).sum::<usize>() < self.p {
            let next = |i: usize| self.side(table, hope, self.kinds[i].0, held[i] + 1);
            let i = (0..held.len()).min_by(|&a, &b| next(a).total_cmp(&next(b))).unwrap_or(0);
            side = side.max(next(i));
            held[i] += 1;
        }
        (side, held)
    }

    /// One batch for k pieces in a face of m sides, its best end polished; true when it is new or better.
    #[allow(clippy::too_many_arguments)]
    fn batch(&self, gpu: &Gpu, table: &mut Table, m: u32, k: usize, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool, runs: &mut u64) -> Result<bool, String> {
        let problem = Problem::new(self.n, m, k);
        let known = table.get(&(m, k)).map(|t| t.1.clone());
        // a packing is shaken three times in four; else, and at first, a new one
        let start = known.as_ref().filter(|_| seed % 4 != 0).map_or(Start::Random, Start::Shaken);
        let warm = matches!(start, Start::Shaken(_));
        let params = Params { path: if warm { "rigid" } else { "harden" }.into(), noise: if warm { 0.3 } else { 8.0 }, ..Params::default() };
        let ends = gpu.harden(problem, &params, start, seed, seconds, stop)?;
        *runs += ends.len() as u64;
        let mut stages = Stages::new(problem);
        let mut legal: Vec<(f64, Config)> = ends.iter().take(256).filter_map(|e| stages.legalise(&e.config)).map(|c| (enclose(c.n, &c.pieces, c.m, 0.0).size, c)).collect();
        legal.sort_by(|a, b| a.0.total_cmp(&b.0));
        legal.dedup_by(|next, kept| next.0 - kept.0 <= 1e-6 * kept.0);
        let control = Control::new();
        let mut better = false;
        for (_, c) in legal.into_iter().take(3) {
            let r = run(
                problem,
                RunOptions { method: Method::Polish, params: Value::Null, start: Some(c), budget: Budget { evals: Some(400), time_s: Some(1.0) }, seed, final_polish: false, control: &control, clock: ClockKind::Wall },
            );
            let Some(c) = r.best.filter(|_| r.valid && r.strict) else { continue };
            better |= keep(table, c);
        }
        Ok(better)
    }

    /// The faces of a packing of the kind, as packings to start from.
    fn faces_of(&self, start: Option<&Value>) -> Table {
        let mut table = Table::new();
        let mut faces: HashMap<usize, Vec<Pose>> = HashMap::new();
        for q in start.and_then(|c| c.get("pieces")).and_then(Value::as_array).filter(|_| !self.folds).into_iter().flatten() {
            let number = |k: &str| q.get(k).and_then(Value::as_f64).filter(|v| v.is_finite());
            let (Some(f), Some(x), Some(y), Some(t)) = (number("face"), number("x"), number("y"), number("theta")) else { return Table::new() };
            faces.entry(f as usize).or_default().push(Pose::new(x, y, t));
        }
        for (f, pieces) in faces {
            if let Some(&m) = self.solid.sides.get(f) {
                keep(&mut table, Config { n: self.n, m: m as u32, pieces, phi: 0.0 });
            }
        }
        table
    }

    /// The configuration of a share whose packings are all known; None when the check refuses it.
    fn config(&self, table: &Table, side: f64, held: &[usize]) -> Option<Value> {
        let s = side * (1.0 + 1e-12);
        let mut pieces = Vec::with_capacity(self.p);
        for ((m, faces), &k) in self.kinds.iter().zip(held).filter(|(_, k)| **k > 0) {
            let packed = &table.get(&(*m, k))?.1;
            for &f in faces {
                pieces.extend(packed.pieces.iter().map(|q| SurfacePose { face: f as f64, x: q.x, y: q.y, theta: q.theta }));
            }
        }
        pieces.truncate(self.p);
        let c = SurfaceConfig { solid: self.solid.name.clone(), n: self.n as f64, s, pieces };
        validate_nofold(&c, &ValidateOptions { max_errors: 20, ..ValidateOptions::default() }).ok.then(|| {
            json!({ "s": s, "pieces": c.pieces.iter().map(|q| json!({ "face": q.face, "x": q.x, "y": q.y, "theta": q.theta })).collect::<Vec<_>>() })
        })
    }

    pub fn folds(&self) -> bool {
        self.folds
    }

    /// One batch for a face of the first kind, with its share of the pieces.
    pub fn probe(&self, gpu: &Gpu, seed: u32) -> Option<()> {
        let k = self.p.div_ceil(self.solid.f);
        let mut runs = 0;
        self.batch(gpu, &mut Table::new(), self.kinds[0].0, k, seed, &|| crate::gpu::PROBE_SECONDS, &|| false, &mut runs).ok()?;
        (runs > 0).then_some(())
    }

    pub fn search(&self, gpu: &Gpu, inner: &dyn SpaceSearcher, space: &str, job: &AutoJob, paused: &AtomicBool) -> Result<AutoResult, String> {
        let left = || job.deadline.saturating_duration_since(Instant::now()).as_secs_f64();
        let kept = if self.folds { (1.0 - FLAT_SHARE) * left() } else { 0.0 };
        let here = || (left() - kept).max(0.0);
        let stop = || job.should_stop() || here() <= 0.0 || paused.load(Ordering::Relaxed);
        let length = here().max(1e-3);
        let mut table = self.faces_of(job.start);
        let mut best = AutoResult { config: None, score: None, evaluations: 0, stopped: "time".into(), method: "surface nofold search".into() };
        for k in 0.. {
            if stop() {
                break;
            }
            let hope = HOPED_DENSITY.1 + (HOPED_DENSITY.0 - HOPED_DENSITY.1) * (2.0 * here() / length).min(1.0);
            let (side, held) = self.share(&table, hope);
            let used = || self.kinds.iter().zip(&held).map(|(kind, h)| (kind.0, *h)).filter(|u| u.1 > 0);
            // a face not tried yet, or the one that keeps the solid as large as it is
            let next = used().find(|u| !table.contains_key(u)).or_else(|| used().max_by(|a, b| self.side(&table, hope, a.0, a.1).total_cmp(&self.side(&table, hope, b.0, b.1))));
            if used().all(|u| table.contains_key(&u)) && best.score.map_or(true, |s| side < s * (1.0 - 1e-10)) {
                if let Some(c) = self.config(&table, side, &held) {
                    (best.config, best.score) = (Some(c), Some(side * (1.0 + 1e-12)));
                }
            }
            let Some((m, held)) = next else { break };
            let before = best.evaluations;
            if let Err(why) = self.batch(gpu, &mut table, m, held, mix_seed(job.seed, k), &here, &stop, &mut best.evaluations) {
                if best.evaluations == 0 && !self.folds {
                    return Err(why);
                }
                crate::volunteer::log(&format!("The GPU failed: {why}"));
                break;
            }
            if best.evaluations == before && !stop() {
                // too slow for the time there is: the CPU has all of it when no run has ended
                if before == 0 && !self.folds {
                    return inner.search(space, job);
                }
                break;
            }
        }
        let (side, held) = self.share(&table, HOPED_DENSITY.1);
        if best.score.map_or(true, |s| side < s * (1.0 - 1e-10)) {
            if let Some(c) = self.config(&table, side, &held) {
                (best.config, best.score) = (Some(c), Some(side * (1.0 + 1e-12)));
            }
        }
        if self.folds && !paused.load(Ordering::Relaxed) {
            // the smaller of this and the start given
            let given = job.start.and_then(|c| c.get("s")).and_then(Value::as_f64);
            let mine = best.score.filter(|s| given.map_or(true, |g| *s < g)).and(best.config.clone());
            let start = mine.as_ref().or(job.start);
            let r = inner.search(space, &AutoJob { id: job.id, start, seed: job.seed, max_evals: None, deadline: job.deadline, stop: job.stop })?;
            best.evaluations += r.evaluations;
            if r.score.is_some_and(|s| best.score.map_or(true, |b| s < b)) || best.score.is_none() {
                (best.config, best.score, best.method) = (r.config, r.score, r.method);
            }
        }
        if job.stop.load(Ordering::Relaxed) {
            best.stopped = "stop".into();
        }
        Ok(best)
    }
}
