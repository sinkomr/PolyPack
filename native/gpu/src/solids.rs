//! Equal convex solids in a convex solid or a ball: the soft-to-rigid dynamics of
//! polyhedra/src/sim.rs, for thousands of runs at once (solids.wgsl).

use crate::{vk, Gpu};
use polypack_flat::rng::{mix_seed, Rng};
use std::f64::consts::PI;

const SOURCE: &str = include_str!("solids.wgsl");
const PIECES_AT_ONCE: usize = 1 << 14;
const GROUP: usize = 128;
const NEIGHBOURS: usize = 40;
const STEPS: [u32; 3] = [2500, 7500, 1500];
const PRESSURE: f64 = 0.16;
/// The softness kept to the end: the pieces are that much rounder than the solids, in units of
/// their inscribed balls' diameter.
const LEAST: f64 = 0.02;

/// A piece's place: its centre and its unit quaternion (w, x, y, z).
pub type Pose = [f64; 7];

/// The problem: the piece's vertices about its centre and its inradius; the container at size 1,
/// about the origin, as unit normals and offsets, or None for the ball of diameter 1.
#[derive(Clone, Debug)]
pub struct Solids {
    pub vertices: Vec<[f64; 3]>,
    pub inradius: f64,
    pub facets: Option<Vec<([f64; 3], f64)>>,
}

/// Where the runs of a batch start.
#[derive(Clone, Copy, Debug)]
pub enum SolidStart<'a> {
    /// Balls at random places, which harden into the solids.
    Random,
    /// All from this packing.
    From(&'a [Pose]),
    /// From this packing, each after a move of its own, in a smaller container.
    Shaken(&'a [Pose]),
}

#[derive(Clone, Copy, Debug)]
pub struct SolidRun<'a> {
    pub start: SolidStart<'a>,
    pub noise: f64,
    pub long: f64,
}

fn turn(q: &[f64], v: [f64; 3]) -> [f64; 3] {
    let (w, u) = (q[0], [q[1], q[2], q[3]]);
    let cross = |a: [f64; 3], b: [f64; 3]| [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
    let t = cross(u, v).map(|x| 2.0 * x);
    let s = cross(u, t);
    [v[0] + w * t[0] + s[0], v[1] + w * t[1] + s[1], v[2] + w * t[2] + s[2]]
}

/// The turn by the vector `t` after `q`.
fn turned(q: [f64; 4], t: [f64; 3]) -> [f64; 4] {
    let a = (t[0] * t[0] + t[1] * t[1] + t[2] * t[2]).sqrt();
    let s = if a < 1e-12 { 0.5 } else { (a / 2.0).sin() / a };
    let (w, x, y, z) = ((a / 2.0).cos(), s * t[0], s * t[1], s * t[2]);
    let r = [
        w * q[0] - x * q[1] - y * q[2] - z * q[3],
        w * q[1] + x * q[0] + y * q[3] - z * q[2],
        w * q[2] - x * q[3] + y * q[0] + z * q[1],
        w * q[3] + x * q[2] - y * q[1] + z * q[0],
    ];
    let l = r.iter().map(|v| v * v).sum::<f64>().sqrt();
    r.map(|v| v / l)
}

fn normal(rng: &mut Rng) -> f64 {
    (-2.0 * (1.0 - rng.next()).max(1e-300).ln()).sqrt() * (2.0 * PI * rng.next()).cos()
}

fn any_turn(rng: &mut Rng) -> [f64; 4] {
    let q = [normal(rng), normal(rng), normal(rng), normal(rng)];
    let l = q.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-9);
    q.map(|v| v / l)
}

impl Solids {
    /// Lengths of the shader per length of the problem: the piece's inradius is 1/2 there.
    fn scale(&self) -> f64 {
        0.5 / self.inradius
    }

    fn circumradius(&self) -> f64 {
        self.vertices.iter().map(|v| v.iter().map(|x| x * x).sum::<f64>().sqrt()).fold(0.0, f64::max)
    }

    fn units(&self) -> (f64, f64) {
        self.facets.as_ref().map_or((0.5, 0.5), |f| ((f.iter().map(|f| f.1 * f.1).sum::<f64>() / f.len() as f64).sqrt(), f.iter().map(|f| f.1).fold(f64::INFINITY, f64::min)))
    }

    /// The least size that holds the pieces, overlapping or not.
    pub fn size_of(&self, poses: &[Pose]) -> f64 {
        let mut size = 0.0f64;
        for q in poses {
            for &v in &self.vertices {
                let t = turn(&q[3..], v);
                let x = [q[0] + t[0], q[1] + t[1], q[2] + t[2]];
                match &self.facets {
                    None => size = size.max(2.0 * (x[0] * x[0] + x[1] * x[1] + x[2] * x[2]).sqrt()),
                    Some(f) => f.iter().for_each(|(n, b)| size = size.max((n[0] * x[0] + n[1] * x[1] + n[2] * x[2]) / b)),
                }
            }
        }
        size
    }
}

impl Gpu {
    fn solid_layout(&self, s: &Solids, p: usize) -> Option<usize> {
        let most = self.limits.invocations as usize;
        if p == 0 || p > most {
            return None;
        }
        let waste = |g: usize| (g * p).next_multiple_of(vk::SUBGROUP as usize) as f64 / (g * p) as f64;
        let g = (1..=GROUP.min(most) / p).min_by(|&a, &b| waste(a).total_cmp(&waste(b))).unwrap_or(1);
        let facets = s.facets.as_ref().map_or(1, |f| f.len());
        (64 * g * p + 16 * (s.vertices.len() + 3 + facets) + 12 * g <= self.limits.workgroup_memory as usize).then_some(g)
    }

    pub fn solid_replicas(&self, s: &Solids, p: usize) -> Option<usize> {
        let group = self.solid_layout(s, p)?;
        let bytes = 4 * (13 * p + 2 + p * p) as u64;
        let most = (self.limits.buffer_bytes.min(1 << 28) / bytes).min(self.limits.workgroups as u64 * group as u64) as usize;
        Some(((PIECES_AT_ONCE / p).min(most) / group).max(1) * group)
    }

    /// The ends of a batch: size and poses, smallest first. The pieces were a little rounder than
    /// the solids, whose corners may overlap; quaternions are unit.
    pub fn pack_solids(&self, s: &Solids, p: usize, run: &SolidRun, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<(f64, Vec<Pose>)>, String> {
        let group = self.solid_layout(s, p).ok_or("the problem is too large for this GPU")?;
        let replicas = self.solid_replicas(s, p).unwrap_or(group);
        let (unit, inner) = s.units();
        let scale = s.scale();
        let circ = s.circumradius() * scale;
        let (nv, facets) = (s.vertices.len(), s.facets.as_ref().map_or(0, |f| f.len()));
        let head = 4 * (nv + facets);
        let stride = 13 * p + 2 + p * p;
        let mut state = vec![0f32; head + replicas * stride];
        for (to, v) in state.chunks_exact_mut(4).zip(&s.vertices) {
            (0..3).for_each(|k| to[k] = (v[k] * scale) as f32);
        }
        for (to, (n, b)) in state[4 * nv..].chunks_exact_mut(4).zip(s.facets.iter().flatten()) {
            (0..3).for_each(|k| to[k] = n[k] as f32);
            to[3] = (b / unit) as f32;
        }
        let mut rng = Rng::new(seed);
        let (from, shaken) = match run.start {
            SolidStart::Random => (None, false),
            SolidStart::From(x) => (Some(x), false),
            SolidStart::Shaken(x) => (Some(x), true),
        };
        let from: Option<(Vec<Pose>, f64)> = from.map(|x| (x.iter().map(|q| [q[0] * scale, q[1] * scale, q[2] * scale, q[3], q[4], q[5], q[6]]).collect(), s.size_of(x) * unit * scale));
        let wide = 0.5 * (p as f64 * 10.0).cbrt() + 0.5;
        for r in state[head..].chunks_exact_mut(stride) {
            let (poses, size) = match &from {
                Some((x, size)) => {
                    let mut x = x.clone();
                    let f = if shaken { shake(circ, &mut x, &mut rng) } else { 1.0 };
                    (x, size * f)
                }
                None => {
                    let any = |rng: &mut Rng| {
                        let d = [normal(rng), normal(rng), normal(rng)];
                        let f = wide * rng.next().cbrt() / d.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-9);
                        let q = any_turn(rng);
                        [d[0] * f, d[1] * f, d[2] * f, q[0], q[1], q[2], q[3]]
                    };
                    ((0..p).map(|_| any(&mut rng)).collect(), (wide + 0.5) * unit / inner)
                }
            };
            for (to, q) in r.chunks_exact_mut(13).zip(&poses) {
                // the shader's quaternion ends with its real part
                for (k, v) in [q[0], q[1], q[2], q[4], q[5], q[6], q[3]].into_iter().enumerate() {
                    to[k] = v as f32;
                }
            }
            r[13 * p] = size as f32;
        }
        let [compress, morph, settle] = STEPS.map(|n| (n as f64 * run.long) as u32);
        let compress = if from.is_some() { 0 } else { compress };
        let hold = if shaken { morph } else { 0 };
        let crowd = 1f64.max(p as f64 / 1.5);
        let push = |first: u32, count: u32| {
            vk::push_words(&[first, count, compress, morph, settle, mix_seed(seed, 0x6770_7500), ((PRESSURE * crowd) as f32).to_bits(), (run.noise as f32).to_bits(), hold, 0])
        };
        let size_rate = 0.02 / (p as f64 / 50.0).max(1.0);
        let constants = format!(
            "const P = {p}u;\nconst G = {group}u;\nconst NV = {nv}u;\nconst F = {facets}u;\nconst K = {}u;\nconst CIRC: f32 = {:?};\nconst UNIT: f32 = {:?};\nconst INNER: f32 = {:?};\nconst SIZE_RATE: f32 = {:?};\nconst LEAST: f32 = {:?};\n",
            NEIGHBOURS.min(p), circ as f32, unit as f32, (inner / unit) as f32, size_rate as f32, LEAST as f32
        );
        let ended = self.run_shader("solids", &constants, SOURCE, &mut state, (replicas / group) as u32, compress + morph + settle, seconds, &push, stop)?;
        let mut ends: Vec<(f64, Vec<Pose>)> = state[head..head + ended as usize * group * stride]
            .chunks_exact(stride)
            .filter(|r| r[..13 * p + 1].iter().all(|v| v.is_finite() && v.abs() < 1e5))
            .map(|r| {
                let poses = r[..13 * p]
                    .chunks_exact(13)
                    .map(|q| {
                        let l = q[3..7].iter().map(|v| (*v as f64).powi(2)).sum::<f64>().sqrt();
                        [q[0] as f64 / scale, q[1] as f64 / scale, q[2] as f64 / scale, q[6] as f64 / l, q[3] as f64 / l, q[4] as f64 / l, q[5] as f64 / l]
                    })
                    .collect();
                (r[13 * p] as f64 / unit / scale, poses)
            })
            .collect();
        ends.sort_by(|a, b| a.0.total_cmp(&b.0));
        Ok(ends)
    }
}

/// One random move (moves.rs has the plane's), in the shader's lengths; the factor the centres and
/// the container shrink by.
fn shake(circ: f64, x: &mut [Pose], rng: &mut Rng) -> f64 {
    let p = x.len();
    let below = |rng: &mut Rng, n: usize| ((rng.next() * n as f64) as usize).min(n - 1);
    let nudge = |q: &mut Pose, by: f64, turn: f64, rng: &mut Rng| {
        (0..3).for_each(|k| q[k] += by * rng.signed());
        let t = [turn * rng.signed(), turn * rng.signed(), turn * rng.signed()];
        let n = turned([q[3], q[4], q[5], q[6]], t);
        q[3..].copy_from_slice(&n);
    };
    let o = x[below(rng, p)];
    let away = move |q: &Pose| ((q[0] - o[0]).powi(2) + (q[1] - o[1]).powi(2) + (q[2] - o[2]).powi(2)).sqrt();
    match below(rng, 5) {
        0 => {
            let by = circ * 0.1 * 30f64.powf(rng.next());
            for _ in 0..1 + below(rng, (p / 4).clamp(1, 12)) {
                nudge(&mut x[below(rng, p)], by, 1.0, rng);
            }
        }
        1 => {
            let (reach, by) = (circ * (2.0 + 4.0 * rng.next()), circ * 0.1 * 10f64.powf(rng.next()));
            x.iter_mut().filter(|q| away(q) < reach).for_each(|q| nudge(q, by, 0.5, rng));
        }
        // a region turned as a block
        2 => {
            let reach = circ * (2.1 + 4.0 * rng.next());
            let t = [rng.signed(), rng.signed(), rng.signed()];
            let r = turned([1.0, 0.0, 0.0, 0.0], t);
            for q in x.iter_mut().filter(|q| away(q) < reach) {
                let d = turn(&r, [q[0] - o[0], q[1] - o[1], q[2] - o[2]]);
                (0..3).for_each(|k| q[k] = o[k] + d[k]);
                let n = turned([q[3], q[4], q[5], q[6]], t);
                q[3..].copy_from_slice(&n);
            }
        }
        3 => {
            let (d, q) = ([normal(rng), normal(rng), normal(rng)], any_turn(rng));
            let f = 1.1 * circ / d.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-9);
            x[below(rng, p)] = [o[0] + f * d[0], o[1] + f * d[1], o[2] + f * d[2], q[0], q[1], q[2], q[3]];
        }
        // the pieces beyond a plane slid along it
        _ => {
            let r = any_turn(rng);
            let (n, u) = (turn(&r, [1.0, 0.0, 0.0]), turn(&r, [0.0, 1.0, 0.0]));
            let by = 2.0 * circ * rng.signed();
            for q in x.iter_mut().filter(|q| (0..3).map(|k| (q[k] - o[k]) * n[k]).sum::<f64>() > 0.0) {
                (0..3).for_each(|k| q[k] += by * u[k]);
            }
        }
    }
    let f = 1.0 - 1e-4 * 100f64.powf(rng.next());
    x.iter_mut().for_each(|q| (0..3).for_each(|k| q[k] *= f));
    f
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn moves_keep_the_quaternions_unit() {
        let mut rng = Rng::new(4);
        let start: Vec<Pose> = (0..20).map(|i| [(i % 3) as f64, (i / 3 % 3) as f64, (i / 9) as f64, 1.0, 0.0, 0.0, 0.0]).collect();
        for _ in 0..200 {
            let mut x = start.clone();
            let f = shake(0.87, &mut x, &mut rng);
            assert!((0.99..1.0).contains(&f) && x != start);
            assert!(x.iter().all(|q| (q[3..].iter().map(|v| v * v).sum::<f64>() - 1.0).abs() < 1e-9 && q.iter().all(|v| v.is_finite())));
        }
    }
}
