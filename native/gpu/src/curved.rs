//! Regular polygons or disks in a regular polygon or a disk at constant curvature (curved.wgsl).

use crate::{moves, vk, Gpu};
use polypack_flat::rng::{mix_seed, Rng};
use polypack_flat::shapes::Pose;
use std::f64::consts::PI;

const SOURCE: &str = include_str!("curved.wgsl");
const ON_SPHERE: &str = "
// the sphere of radius r, and the pieces on it
fn on_sphere(r: f32) {
    set_curvature(1.0 / r);
    if N == 0u { R1 = 0.5; I1 = 0.5; } else {
        R1 = asn(sn(0.5) / sin(0.5 * STEP));
        I1 = asn(sn(0.5) / cs(0.5) / tan(0.5 * STEP));
    }
    CSR = cs(R1); SNR = sn(R1); CSI = cs(I1); SNI = sn(I1);
}
";
const PIECES_AT_ONCE: usize = 1 << 16;
/// With more pieces than this each keeps a list of the others near it.
const LISTS_FROM: usize = 40;
const GROUP: usize = 128;
const STEPS: [u32; 3] = [2500, 7500, 1500];
const PRESSURE: f64 = 0.16;
const NOISE: f64 = 8.0;

/// The problem's lengths, along geodesics. The container's size is `apothem`: a polygon's, or a
/// disk's radius.
#[derive(Clone, Copy, Debug)]
pub struct Curved {
    pub curvature: f64,
    pub n: u32,
    pub m: u32,
    pub circumradius: f64,
    pub inradius: f64,
    /// The apothem no container reaches (a hemisphere's, an ideal polygon's); infinite if there is none.
    pub most: f64,
}

/// Runs on a whole sphere: poses are unit quaternions (w, x, y, z), which take the piece about the
/// north pole, its first vertex along y, to its place.
#[derive(Clone, Copy, Debug)]
pub enum SphereStart<'a> {
    Random,
    From(&'a [[f64; 4]], f64),
    Shaken(&'a [[f64; 4]], f64),
}

/// The numbers of `Curved` on the sphere of radius r, for regular n-gons of side 1 or disks.
fn on_sphere(n: u32, r: f64) -> (f64, f64) {
    if n == 0 {
        return (0.5, 0.5);
    }
    let (t, h) = (PI / n as f64, 0.5 / r);
    (r * (h.sin() / t.sin()).min(1.0).asin(), r * (h.tan() / t.tan()).min(1.0).asin())
}

/// Poses are the kind's: the centre in exponential coordinates, and the angle there.
#[derive(Clone, Copy, Debug)]
pub enum CurvedStart<'a> {
    Random,
    From(&'a [Pose], f64),
    Shaken(&'a [Pose], f64),
}

#[derive(Clone, Copy, Debug)]
pub struct CurvedRun<'a> {
    pub start: CurvedStart<'a>,
    /// 1 is the default run's.
    pub noise: f64,
    pub long: f64,
}

fn sn(k: f64, x: f64) -> f64 {
    let t = k * x * x;
    if t.abs() < 1e-6 {
        x * (1.0 - t / 6.0)
    } else if k > 0.0 {
        (k.sqrt() * x).sin() / k.sqrt()
    } else {
        ((-k).sqrt() * x).sinh() / (-k).sqrt()
    }
}

fn cs(k: f64, x: f64) -> f64 {
    let t = k * x * x;
    if t >= 0.0 { t.sqrt().cos() } else { (-t).sqrt().cosh() }
}

fn asn(k: f64, y: f64) -> f64 {
    let t = k * y * y;
    if t.abs() < 1e-6 {
        y * (1.0 + t / 6.0)
    } else if k > 0.0 {
        (k.sqrt() * y).clamp(-1.0, 1.0).asin() / k.sqrt()
    } else {
        ((-k).sqrt() * y).asinh() / (-k).sqrt()
    }
}

/// A pose as the shader's isometry, and back.
fn place(k: f64, q: &Pose) -> [f64; 4] {
    let d = q.x.hypot(q.y);
    let (s, c) = (if d > 0.0 { sn(k, d / 2.0) / d } else { 0.5 }, cs(k, d / 2.0));
    let (t, u) = (q.theta / 2.0).sin_cos();
    [c * u, s * (u * q.x + t * q.y), s * (u * q.y - t * q.x), c * t]
}

fn pose(k: f64, g: &[f64; 4]) -> Pose {
    let c = g[0].hypot(g[3]);
    let (x, y) = ((g[0] * g[1] - g[3] * g[2]) / c, (g[0] * g[2] + g[3] * g[1]) / c);
    let s = x.hypot(y);
    let f = if s > 1e-12 { 2.0 * asn(k, s) / s } else { 2.0 };
    Pose::new(f * x, f * y, 2.0 * g[3].atan2(g[0]))
}

impl Gpu {
    fn curved_group(&self, p: usize) -> Option<usize> {
        let most = self.limits.invocations as usize;
        if p == 0 || p > most {
            return None;
        }
        let waste = |g: usize| (g * p).next_multiple_of(vk::SUBGROUP as usize) as f64 / (g * p) as f64;
        let g = (1..=GROUP.min(most) / p).min_by(|&a, &b| waste(a).total_cmp(&waste(b))).unwrap_or(1);
        (32 * g * p + 24 * g + if p > LISTS_FROM { 64 * g * p } else { 4 } <= self.limits.workgroup_memory as usize).then_some(g)
    }

    pub fn curved_replicas(&self, p: usize) -> Option<usize> {
        let group = self.curved_group(p)?;
        Some(((PIECES_AT_ONCE / p) / group).max(1) * group)
    }

    /// The ends of a batch: apothem and poses, smallest first, overlaps not yet removed.
    pub fn pack_curved(&self, s: &Curved, p: usize, run: &CurvedRun, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<(f64, Vec<Pose>)>, String> {
        let k = s.curvature;
        let group = self.curved_group(p).ok_or("the problem is too large for this GPU")?;
        let replicas = self.curved_replicas(p).unwrap_or(group);
        let stride = 7 * p + 2;
        let mut rng = Rng::new(seed);
        let most = 0.995 * s.most;
        // random starts: a disk of a few times the pieces' inscribed disks' area, where there is room
        let vs = |x: f64| 2.0 * sn(k, x / 2.0).powi(2);
        let area = 4.0 * p as f64 * vs(s.inradius);
        let wide = if k > 0.0 && area >= 0.9 / k { 0.9 * PI / (2.0 * k.sqrt()) } else { 2.0 * asn(k, (area / 2.0).sqrt()) }.min(most);
        let (from, shaken) = match run.start {
            CurvedStart::Random => (None, false),
            CurvedStart::From(x, size) => (Some((x, size)), false),
            CurvedStart::Shaken(x, size) => (Some((x, size)), true),
        };
        let mut state = vec![0f32; replicas * stride];
        let mut x: Vec<Pose> = Vec::with_capacity(p);
        for r in state.chunks_exact_mut(stride) {
            let mut size = (wide + s.inradius).min(most);
            x.clear();
            match from {
                Some((poses, from)) => {
                    x.extend_from_slice(poses);
                    size = from;
                    if shaken {
                        let f = moves::shake(s.n, &mut x, &mut rng);
                        x.iter_mut().for_each(|q| (q.x, q.y) = (q.x * f, q.y * f));
                        size *= f;
                    }
                }
                None => x.extend((0..p).map(|_| {
                    let d = 2.0 * asn(k, (rng.next() * vs(wide) / 2.0).sqrt());
                    let (t, u) = (2.0 * PI * rng.next()).sin_cos();
                    Pose::new(d * u, d * t, if s.n == 0 { 0.0 } else { 2.0 * PI * rng.next() })
                })),
            }
            for (to, q) in r.chunks_exact_mut(7).zip(&x) {
                to.iter_mut().zip(place(k, q)).for_each(|(t, v)| *t = v as f32);
            }
            r[7 * p] = size as f32;
        }
        let lists = p > LISTS_FROM;
        let [compress, morph, settle] = STEPS.map(|n| (n as f64 * run.long) as u32);
        let compress = if from.is_some() { 0 } else { compress };
        let hold = if shaken { morph } else { 0 };
        let length = 2.0 * s.inradius;
        let crowd = 1f64.max(p as f64 / CROWD);
        let push = |first: u32, count: u32| {
            vk::push_words(&[first, count, compress, morph, settle, mix_seed(seed, 0x6770_7500), ((PRESSURE * length * crowd) as f32).to_bits(), ((NOISE * length * run.noise) as f32).to_bits(), hold])
        };
        let constants = format!(
            "const WHOLE = false;\nconst CURV: f32 = {:?};\nconst ROOT: f32 = {:?};\nconst N = {}u;\nconst M = {}u;\nconst P = {p}u;\nconst LISTS = {lists};\nconst K = 32u;\nconst G = {group}u;\nconst R1: f32 = {:?};\nconst I1: f32 = {:?};\nconst CSR: f32 = {:?};\nconst SNR: f32 = {:?};\nconst CSI: f32 = {:?};\nconst SNI: f32 = {:?};\nconst TMOST: f32 = {:?};\nconst CAP: f32 = {:?};\nconst SIZE_RATE: f32 = 0.02;\n",
            k as f32, k.abs().sqrt() as f32, s.n, s.m, s.circumradius as f32, s.inradius as f32, cs(k, s.circumradius) as f32, sn(k, s.circumradius) as f32, cs(k, s.inradius) as f32, sn(k, s.inradius) as f32,
            most.min(1e6) as f32, (0.05 * 2f64.sqrt() * s.circumradius) as f32
        );
        let ended = self.run_shader("curved", &constants, &format!("{SOURCE}fn on_sphere(r: f32) {{}}\n"), &mut state, (replicas / group) as u32, compress + morph + settle, seconds, &push, stop)?;
        let mut ends: Vec<(f64, Vec<Pose>)> = state[..ended as usize * group * stride]
            .chunks_exact(stride)
            .filter(|r| r.iter().all(|v| v.is_finite() && v.abs() < 1e6))
            .map(|r| (r[7 * p] as f64, r[..7 * p].chunks_exact(7).map(|q| pose(k, &std::array::from_fn(|c| q[c] as f64))).collect()))
            .collect();
        ends.sort_by(|a, b| a.0.total_cmp(&b.0));
        Ok(ends)
    }
}

impl Gpu {
    /// Runs of p regular n-gons of side 1, or disks of diameter 1 (n = 0), on a whole sphere: the
    /// spheres' radii and the poses, smallest first, overlaps not yet removed.
    #[allow(clippy::too_many_arguments)]
    pub fn pack_sphere(&self, n: u32, p: usize, start: SphereStart, noise: f64, long: f64, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<(f64, Vec<[f64; 4]>)>, String> {
        let group = self.curved_group(p).ok_or("the problem is too large for this GPU")?;
        let replicas = self.curved_replicas(p).unwrap_or(group);
        let stride = 7 * p + 2;
        let mut rng = Rng::new(seed);
        // no polygon exists on a sphere of n / (2 pi)
        let least = if n == 0 { 1.0 / PI } else { 1.002 * n as f64 / (2.0 * PI) };
        let (from, shaken) = match start {
            SphereStart::Random => (None, false),
            SphereStart::From(x, r) => (Some((x, r)), false),
            SphereStart::Shaken(x, r) => (Some((x, r)), true),
        };
        let (big, small) = on_sphere(n, 1e3);
        let wide = (1.1 * least).max(small * (p as f64).sqrt());
        let mut state = vec![0f32; replicas * stride];
        let mut x: Vec<[f64; 4]> = Vec::with_capacity(p);
        for r in state.chunks_exact_mut(stride) {
            let mut size = wide;
            x.clear();
            match from {
                None => x.extend((0..p).map(|_| any_turn(&mut rng))),
                Some((poses, r)) => {
                    x.extend_from_slice(poses);
                    size = r;
                    if shaken {
                        size *= shake_sphere(&mut x, big / r, &mut rng);
                    }
                }
            }
            for (to, q) in r.chunks_exact_mut(7).zip(&x) {
                // T(D, dir) takes the pole towards dir: a turn by D / r about (-dir.y, dir.x)
                let g = [q[0], q[2] * size, -q[1] * size, q[3]];
                to.iter_mut().zip(g).for_each(|(t, v)| *t = v as f32);
            }
            r[7 * p] = size as f32;
        }
        let lists = p > LISTS_FROM;
        let [compress, morph, settle] = STEPS.map(|n| (n as f64 * long) as u32);
        let compress = if from.is_some() { 0 } else { compress };
        let hold = if shaken { morph } else { 0 };
        let length = 2.0 * small;
        let crowd = 1f64.max(p as f64 / CROWD_SPHERE);
        let push = |first: u32, count: u32| {
            vk::push_words(&[first, count, compress, morph, settle, mix_seed(seed, 0x6770_7500), ((PRESSURE * length * crowd) as f32).to_bits(), ((NOISE * length * noise) as f32).to_bits(), hold])
        };
        let constants = format!(
            "const WHOLE = true;\nvar<private> CURV: f32;\nvar<private> ROOT: f32;\nvar<private> R1: f32;\nvar<private> I1: f32;\nvar<private> CSR: f32;\nvar<private> SNR: f32;\nvar<private> CSI: f32;\nvar<private> SNI: f32;\nfn set_curvature(root: f32) {{ ROOT = root; CURV = root * root; }}\nconst N = {n}u;\nconst M = 0u;\nconst P = {p}u;\nconst LISTS = {lists};\nconst K = 32u;\nconst G = {group}u;\nconst TMOST: f32 = {:?};\nconst CAP: f32 = {:?};\nconst SIZE_RATE: f32 = {:?};\n",
            least as f32, (0.05 * 2f64.sqrt() * big) as f32, (0.02 / (p as f64 / 50.0).max(1.0)) as f32
        );
        let ended = self.run_shader("sphere", &constants, &format!("{SOURCE}{ON_SPHERE}"), &mut state, (replicas / group) as u32, compress + morph + settle, seconds, &push, stop)?;
        let mut ends: Vec<(f64, Vec<[f64; 4]>)> = state[..ended as usize * group * stride]
            .chunks_exact(stride)
            .filter(|r| r.iter().all(|v| v.is_finite() && v.abs() < 1e6))
            .map(|r| {
                let size = r[7 * p] as f64;
                let turn = |q: &[f32]| {
                    let g = [q[0] as f64, -q[2] as f64 / size, q[1] as f64 / size, q[3] as f64];
                    let l = g.iter().map(|v| v * v).sum::<f64>().sqrt();
                    g.map(|v| v / l)
                };
                (size, r[..7 * p].chunks_exact(7).map(turn).collect())
            })
            .collect();
        ends.sort_by(|a, b| a.0.total_cmp(&b.0));
        Ok(ends)
    }
}

const CROWD_SPHERE: f64 = 10.0;

fn normal(rng: &mut Rng) -> f64 {
    (-2.0 * (1.0 - rng.next()).max(1e-300).ln()).sqrt() * (2.0 * PI * rng.next()).cos()
}

fn any_turn(rng: &mut Rng) -> [f64; 4] {
    let q = [normal(rng), normal(rng), normal(rng), normal(rng)];
    let l = q.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-9);
    q.map(|v| v / l)
}

fn after(p: [f64; 4], q: [f64; 4]) -> [f64; 4] {
    [
        p[0] * q[0] - p[1] * q[1] - p[2] * q[2] - p[3] * q[3],
        p[0] * q[1] + p[1] * q[0] + p[2] * q[3] - p[3] * q[2],
        p[0] * q[2] - p[1] * q[3] + p[2] * q[0] + p[3] * q[1],
        p[0] * q[3] + p[1] * q[2] - p[2] * q[1] + p[3] * q[0],
    ]
}

/// One random move of pieces of angular circumradius `big` on the sphere (moves.rs has the
/// plane's); the factor the sphere shrinks by.
fn shake_sphere(x: &mut [[f64; 4]], big: f64, rng: &mut Rng) -> f64 {
    let p = x.len();
    let below = |rng: &mut Rng, n: usize| ((rng.next() * n as f64) as usize).min(n - 1);
    let centre = |q: &[f64; 4]| [2.0 * (q[1] * q[3] + q[0] * q[2]), 2.0 * (q[2] * q[3] - q[0] * q[1]), 1.0 - 2.0 * (q[1] * q[1] + q[2] * q[2])];
    let about = |axis: [f64; 3], angle: f64| {
        let l = axis.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-9);
        let (s, c) = (angle / 2.0).sin_cos();
        [c, s * axis[0] / l, s * axis[1] / l, s * axis[2] / l]
    };
    let any = |rng: &mut Rng| [normal(rng), normal(rng), normal(rng)];
    let o = centre(&x[below(rng, p)]);
    let near = |q: &[f64; 4], reach: f64| centre(q).iter().zip(o).map(|(a, b)| a * b).sum::<f64>() > reach.min(PI).cos();
    let nudge = |q: &mut [f64; 4], by: f64, turn: f64, rng: &mut Rng| {
        *q = after(about(any(rng), by * rng.next()), *q);
        *q = after(*q, about([0.0, 0.0, 1.0], turn * rng.signed()));
    };
    match below(rng, 5) {
        0 => {
            let by = big * 0.15 * 20f64.powf(rng.next());
            for _ in 0..1 + below(rng, (p / 4).clamp(1, 12)) {
                nudge(&mut x[below(rng, p)], by, 1.0, rng);
            }
        }
        1 => {
            let (reach, by) = (big * (2.0 + 4.0 * rng.next()), big * 0.15 * 8f64.powf(rng.next()));
            x.iter_mut().filter(|q| near(q, reach)).for_each(|q| nudge(q, by, 0.5, rng));
        }
        2 => {
            let (reach, t) = (big * (2.1 + 4.0 * rng.next()), about(o, 0.8 * rng.signed()));
            x.iter_mut().filter(|q| near(q, reach)).for_each(|q| *q = after(t, *q));
        }
        3 => x[below(rng, p)] = any_turn(rng),
        // one side of a great circle turns against the other
        _ => {
            let axis = any(rng);
            let t = about(axis, 2.0 * big * rng.signed());
            x.iter_mut().filter(|q| centre(q).iter().zip(axis).map(|(a, b)| a * b).sum::<f64>() > 0.0).for_each(|q| *q = after(t, *q));
        }
    }
    1.0 - 1e-4 * 100f64.powf(rng.next())
}

/// The pressure is shared by the pieces at the walls: it grows with the pieces beyond this many.
const CROWD: f64 = 50.0;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_pose_survives_the_round_trip() {
        for k in [-1.0, -1e-6, 0.0, 1e-3, 1.0] {
            for q in [Pose::new(0.0, 0.0, 1.0), Pose::new(0.7, -0.4, 2.5), Pose::new(-1.1, 0.2, -3.0)] {
                let r = pose(k, &place(k, &q));
                assert!((r.x - q.x).abs() + (r.y - q.y).abs() + (r.theta - q.theta).abs() < 1e-9, "{k} {q:?} {r:?}");
            }
        }
    }
}
