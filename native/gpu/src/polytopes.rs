//! Equal polytopes in a polytope or a ball, in 4 to 10 dimensions (polytopes.wgsl): solids.rs with a
//! rotation matrix for each piece.

use crate::{vk, Gpu};
use polypack_flat::rng::{mix_seed, Rng};
use std::f64::consts::PI;

const SOURCE: &str = include_str!("polytopes.wgsl");
const PIECES_AT_ONCE: usize = 1 << 13;
const GROUP: usize = 128;
const STEPS: [u32; 3] = [2500, 7500, 1500];
const PRESSURE: f64 = 0.16;
/// The softness kept to the end (solids.rs).
const LEAST: f64 = 0.02;

/// The vertices of the piece about its centre, which are all as far from it.
#[derive(Clone, Debug)]
pub enum Shape {
    /// Row by row.
    Vertices(Vec<f64>),
    /// All sign changes of (c, .., c).
    Cube(f64),
    /// The axes' points at distance c.
    Cross(f64),
    /// The sign changes of (c, .., c) with an even number of minus signs.
    Demicube(f64),
}

#[derive(Clone, Debug)]
pub struct Polytopes {
    pub d: usize,
    pub shape: Shape,
    pub inradius: f64,
    pub circumradius: f64,
    /// Unit normals row by row and offsets of the container at size 1; None: the ball of diameter 1.
    pub facets: Option<(Vec<f64>, Vec<f64>)>,
}

/// Where a batch's runs start; a packing is, piece by piece, a centre and a rotation matrix row by row.
#[derive(Clone, Copy, Debug)]
pub enum PolytopeStart<'a> {
    Random,
    From(&'a [f64]),
    Shaken(&'a [f64]),
    /// Each run from the next of these packings, with their sizes, to be polished: the softness goes
    /// down to a hundredth.
    Each(&'a [(f64, Vec<f64>)]),
}

#[derive(Clone, Copy, Debug)]
pub struct PolytopeRun<'a> {
    pub start: PolytopeStart<'a>,
    /// The size of the container of the packing to start from.
    pub size: f64,
    pub noise: f64,
    pub long: f64,
}

fn normal(rng: &mut Rng) -> f64 {
    (-2.0 * (1.0 - rng.next()).max(1e-300).ln()).sqrt() * (2.0 * PI * rng.next()).cos()
}

fn dot(a: &[f64], b: &[f64]) -> f64 {
    a.iter().zip(b).map(|(a, b)| a * b).sum()
}

/// The rows made orthonormal one after another, and turned the right way round.
pub fn orthonormal(d: usize, m: &mut [f64]) {
    for i in 0..d {
        for _ in 0..2 {
            for j in 0..i {
                let along = dot(&m[d * i..][..d], &m[d * j..][..d]);
                (0..d).for_each(|k| m[d * i + k] -= along * m[d * j + k]);
            }
        }
        let l = dot(&m[d * i..][..d], &m[d * i..][..d]).sqrt().max(1e-300);
        (0..d).for_each(|k| m[d * i + k] /= l);
    }
    // the determinant's sign, by elimination
    let mut a = m.to_vec();
    let mut sign = 1.0;
    for i in 0..d {
        let p = (i..d).max_by(|&x, &y| a[d * x + i].abs().total_cmp(&a[d * y + i].abs())).unwrap_or(i);
        if p != i {
            (0..d).for_each(|k| a.swap(d * i + k, d * p + k));
            sign = -sign;
        }
        sign *= a[d * i + i].signum();
        for r in i + 1..d {
            let f = a[d * r + i] / a[d * i + i];
            (i..d).for_each(|k| a[d * r + k] -= f * a[d * i + k]);
        }
    }
    if sign < 0.0 {
        m[d * (d - 1)..].iter_mut().for_each(|v| *v = -*v);
    }
}

fn any_turn(d: usize, rng: &mut Rng) -> Vec<f64> {
    let mut m: Vec<f64> = (0..d * d).map(|_| normal(rng)).collect();
    orthonormal(d, &mut m);
    m
}

fn direction(d: usize, rng: &mut Rng) -> Vec<f64> {
    let v: Vec<f64> = (0..d).map(|_| normal(rng)).collect();
    let l = dot(&v, &v).sqrt().max(1e-9);
    v.iter().map(|x| x / l).collect()
}

impl Polytopes {
    fn units(&self) -> (f64, f64) {
        self.facets.as_ref().map_or((0.5, 0.5), |(_, b)| ((dot(b, b) / b.len() as f64).sqrt(), b.iter().cloned().fold(f64::INFINITY, f64::min)))
    }
}

impl Gpu {
    fn polytope_group(&self, s: &Polytopes, p: usize) -> Option<usize> {
        let most = self.limits.invocations as usize;
        if p == 0 || p > most {
            return None;
        }
        let table = if let Shape::Vertices(v) = &s.shape { v.len() } else { 1 };
        let fits = |g: usize| 4 * (2 * g * p * (s.d + s.d * s.d) + table + 3 * g) <= self.limits.workgroup_memory as usize;
        let waste = |g: usize| (g * p).next_multiple_of(vk::SUBGROUP as usize) as f64 / (g * p) as f64;
        (1..=(GROUP.min(most) / p).max(1)).filter(|&g| fits(g)).min_by(|&a, &b| waste(a).total_cmp(&waste(b)))
    }

    pub fn polytope_replicas(&self, s: &Polytopes, p: usize) -> Option<usize> {
        let group = self.polytope_group(s, p)?;
        Some(((PIECES_AT_ONCE / p) / group).max(1) * group)
    }

    /// The ends of a batch: size and packing, smallest first; see `Gpu::pack_solids`. The matrices are
    /// orthonormal.
    pub fn pack_polytopes(&self, s: &Polytopes, p: usize, run: &PolytopeRun, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<(f64, Vec<f64>)>, String> {
        let d = s.d;
        let group = self.polytope_group(s, p).ok_or("the problem is too large for this GPU")?;
        let replicas = self.polytope_replicas(s, p).unwrap_or(group);
        let (unit, inner) = s.units();
        let scale = 0.5 / s.inradius;
        let circ = s.circumradius * scale;
        let (kind, corner, table): (u32, f64, &[f64]) = match &s.shape {
            Shape::Vertices(v) => (0, 0.0, v),
            Shape::Cube(c) => (1, *c, &[]),
            Shape::Cross(c) => (2, *c, &[]),
            Shape::Demicube(c) => (3, *c, &[]),
        };
        let facets = s.facets.as_ref().map_or(0, |f| f.1.len());
        let head = table.len() + facets * (d + 1);
        let piece = 2 * d + 2 * d * d;
        let stride = piece * p + 2 + p * p * d;
        let width = d + d * d;
        let mut state = vec![0f32; head + replicas * stride];
        state.iter_mut().zip(table).for_each(|(t, v)| *t = (v * scale) as f32);
        if let Some((n, b)) = &s.facets {
            for (to, (n, b)) in state[table.len()..].chunks_exact_mut(d + 1).zip(n.chunks_exact(d).zip(b)) {
                to.iter_mut().zip(n.iter().chain([b])).for_each(|(t, v)| *t = *v as f32);
            }
        }
        let mut rng = Rng::new(seed);
        let (from, shaken) = match run.start {
            PolytopeStart::Random => (None, false),
            PolytopeStart::From(x) => (Some(x), false),
            PolytopeStart::Shaken(x) => (Some(x), true),
            PolytopeStart::Each(all) => (all.first().map(|x| &x.1[..]), false),
        };
        let wide = 0.5 * (p as f64 * 10.0).powf(1.0 / d as f64) + 0.5;
        let mut x = vec![0.0; p * width];
        for (k, r) in state[head..].chunks_exact_mut(stride).enumerate() {
            let mut size = (wide + 0.5) * unit / inner;
            if let Some(from) = from {
                let mut start = run.size;
                if let PolytopeStart::Each(all) = run.start {
                    let one = &all[k % all.len()];
                    start = one.0;
                    x.copy_from_slice(&one.1);
                } else {
                    x.copy_from_slice(from);
                }
                x.chunks_exact_mut(width).for_each(|q| q[..d].iter_mut().for_each(|v| *v *= scale));
                size = start * unit * scale;
                if shaken {
                    size *= shake(d, circ, &mut x, &mut rng);
                }
            } else {
                for q in x.chunks_exact_mut(width) {
                    let far = wide * rng.next().powf(1.0 / d as f64);
                    q[..d].iter_mut().zip(direction(d, &mut rng)).for_each(|(v, u)| *v = far * u);
                    q[d..].copy_from_slice(&any_turn(d, &mut rng));
                }
            }
            for (to, q) in r.chunks_exact_mut(piece).zip(x.chunks_exact(width)) {
                (0..d).for_each(|k| to[k] = q[k] as f32);
                (0..d * d).for_each(|k| to[2 * d + k] = q[d + k] as f32);
            }
            r[piece * p] = size as f32;
        }
        let [compress, morph, settle] = STEPS.map(|n| (n as f64 * run.long) as u32);
        let compress = if from.is_some() { 0 } else { compress };
        let hold = if shaken { morph } else { 0 };
        let least = if matches!(run.start, PolytopeStart::Each(_)) { LEAST / 100.0 } else { LEAST };
        let crowd = 1f64.max((p * d) as f64 / 6.0);
        let push = |first: u32, count: u32| {
            vk::push_words(&[first, count, compress, morph, settle, mix_seed(seed, 0x6770_7500), ((PRESSURE * crowd) as f32).to_bits(), (run.noise as f32).to_bits(), hold, (least as f32).to_bits()])
        };
        let constants = format!(
            "const D = {d}u;\nconst P = {p}u;\nconst G = {group}u;\nconst NV = {}u;\nconst SHAPE = {kind}u;\nconst CORNER: f32 = {:?};\nconst F = {facets}u;\nconst CIRC: f32 = {:?};\nconst UNIT: f32 = {:?};\nconst INNER: f32 = {:?};\nconst SIZE_RATE: f32 = 0.02;\nconst LEAST: f32 = {:?};\n",
            table.len() / d, (corner * scale) as f32, circ as f32, unit as f32, (inner / unit) as f32, LEAST as f32
        );
        let ended = self.run_shader("polytopes", &constants, SOURCE, &mut state, (replicas / group) as u32, compress + morph + settle, seconds, &push, stop)?;
        let mut ends: Vec<(f64, Vec<f64>)> = state[head..head + ended as usize * group * stride]
            .chunks_exact(stride)
            .filter(|r| r[..piece * p + 1].iter().all(|v| v.is_finite() && v.abs() < 1e5))
            .map(|r| {
                let mut x = Vec::with_capacity(p * width);
                for q in r[..piece * p].chunks_exact(piece) {
                    x.extend(q[..d].iter().map(|v| *v as f64 / scale));
                    let mut m: Vec<f64> = q[2 * d..2 * d + d * d].iter().map(|v| *v as f64).collect();
                    orthonormal(d, &mut m);
                    x.extend(m);
                }
                (r[piece * p] as f64 / unit / scale, x)
            })
            .collect();
        ends.sort_by(|a, b| a.0.total_cmp(&b.0));
        Ok(ends)
    }
}

impl Polytopes {
    /// The vertex furthest along u of a piece turned by m.
    fn furthest(&self, m: &[f64], u: &[f64]) -> Vec<f64> {
        let d = self.d;
        let w: Vec<f64> = (0..d).map(|c| (0..d).map(|r| m[r * d + c] * u[r]).sum()).collect();
        let sign = |x: f64, c: f64| if x < 0.0 { -c } else { c };
        let v: Vec<f64> = match &self.shape {
            Shape::Vertices(v) => v.chunks_exact(d).max_by(|a, b| dot(a, &w).total_cmp(&dot(b, &w))).unwrap_or(v).to_vec(),
            Shape::Cube(c) => w.iter().map(|x| sign(*x, *c)).collect(),
            Shape::Cross(c) => {
                let best = (0..d).max_by(|&a, &b| w[a].abs().total_cmp(&w[b].abs())).unwrap_or(0);
                (0..d).map(|k| if k == best { sign(w[k], *c) } else { 0.0 }).collect()
            }
            Shape::Demicube(c) => {
                let mut v: Vec<f64> = w.iter().map(|x| sign(*x, *c)).collect();
                if v.iter().filter(|x| **x < 0.0).count() % 2 == 1 {
                    let least = (0..d).min_by(|&a, &b| w[a].abs().total_cmp(&w[b].abs())).unwrap_or(0);
                    v[least] = -v[least];
                }
                v
            }
        };
        (0..d).map(|r| dot(&m[r * d..][..d], &v)).collect()
    }

    /// How far apart two pieces have to be along u.
    fn reach(&self, a: &[f64], b: &[f64], u: &[f64]) -> f64 {
        let back: Vec<f64> = u.iter().map(|v| -v).collect();
        dot(&self.furthest(a, u), u) + dot(&self.furthest(b, &back), &back)
    }

    /// The direction between the nearest points of two pieces that are apart, b's centre at t from a's.
    fn between(&self, a: &[f64], b: &[f64], t: &[f64], first: &[f64]) -> Vec<f64> {
        let d = self.d;
        let mut points: Vec<(f64, Vec<f64>)> = Vec::new();
        let mut v: Vec<f64> = Vec::new();
        let mut u = first.to_vec();
        for _ in 0..60 {
            let back: Vec<f64> = u.iter().map(|v| -v).collect();
            let (p, q) = (self.furthest(a, &u), self.furthest(b, &back));
            let w: Vec<f64> = (0..d).map(|k| t[k] + q[k] - p[k]).collect();
            if v.is_empty() {
                v = w.clone();
                points.push((1.0, w));
            } else {
                if dot(&v, &v).sqrt() - dot(&w, &u) < 1e-13 {
                    break;
                }
                points.retain(|p| p.0 > 0.0);
                points.push((0.0, w));
                for _ in 0..400 {
                    let h: Vec<f64> = points.iter().map(|p| dot(&p.1, &v)).collect();
                    let low = (0..h.len()).min_by(|&i, &j| h[i].total_cmp(&h[j])).unwrap_or(0);
                    let high = (0..h.len()).filter(|&i| points[i].0 > 0.0).max_by(|&i, &j| h[i].total_cmp(&h[j])).unwrap_or(0);
                    if h[high] - h[low] < 1e-15 {
                        break;
                    }
                    let e: Vec<f64> = points[low].1.iter().zip(&points[high].1).map(|(a, b)| a - b).collect();
                    let by = ((h[high] - h[low]) / dot(&e, &e).max(1e-300)).min(points[high].0);
                    points[high].0 -= by;
                    points[low].0 += by;
                    v.iter_mut().zip(&e).for_each(|(v, e)| *v += by * e);
                }
            }
            let l = dot(&v, &v).sqrt();
            if l < 1e-11 {
                break;
            }
            u = v.iter().map(|v| v / l).collect();
        }
        u
    }

    /// The least factor for the distance t of two pieces at which an axis separates them, found from
    /// above: every factor on the way has its axis, so that the last is one too.
    fn apart(&self, a: &[f64], b: &[f64], t: &[f64]) -> f64 {
        let l = dot(t, t).sqrt();
        let mut u: Vec<f64> = t.iter().map(|v| v / l).collect();
        let mut f = self.reach(a, b, &u) / l;
        for _ in 0..40 {
            let at: Vec<f64> = t.iter().map(|v| v * f).collect();
            u = self.between(a, b, &at, &u);
            let along = dot(t, &u);
            if along <= 0.0 {
                break;
            }
            let next = self.reach(a, b, &u) / along;
            if next >= f * (1.0 - 1e-14) {
                break;
            }
            f = next;
        }
        f
    }

    /// The packing with its centres scaled until the pieces touch, and the size it needs.
    pub fn legalise(&self, x: &[f64]) -> Option<(f64, Vec<f64>)> {
        let d = self.d;
        let width = d + d * d;
        let pieces: Vec<&[f64]> = x.chunks_exact(width).collect();
        let mut f = 0.0f64;
        for (i, a) in pieces.iter().enumerate() {
            for b in &pieces[i + 1..] {
                let t: Vec<f64> = (0..d).map(|k| b[k] - a[k]).collect();
                let l = dot(&t, &t).sqrt();
                if l < 1e-6 {
                    return None;
                }
                // apart already by more than their circumscribed balls, whatever the others need
                if f * l < 2.0 * self.circumradius {
                    f = f.max(self.apart(&a[d..], &b[d..], &t));
                }
            }
        }
        let f = if f > 0.0 { f * (1.0 + 1e-12) } else { 1.0 };
        let mut y = x.to_vec();
        y.chunks_exact_mut(width).for_each(|q| q[..d].iter_mut().for_each(|v| *v *= f));
        let mut size = 0.0f64;
        for q in y.chunks_exact(width) {
            match &self.facets {
                Some((n, b)) => n.chunks_exact(d).zip(b).for_each(|(n, b)| size = size.max((dot(n, &q[..d]) + dot(n, &self.furthest(&q[d..], n))) / b)),
                // the vertices are all as far from the centre, so the furthest out lies along it
                None => {
                    let l = dot(&q[..d], &q[..d]).sqrt();
                    let u: Vec<f64> = q[..d].iter().map(|v| if l > 0.0 { v / l } else { 0.0 }).collect();
                    let v = self.furthest(&q[d..], &u);
                    let r: f64 = v.iter().zip(&q[..d]).map(|(a, b)| (a + b) * (a + b)).sum();
                    size = size.max(2.0 * r.sqrt());
                }
            }
        }
        Some((size * (1.0 + 1e-12), y))
    }
}

/// One random move (moves.rs has the plane's) in the shader's lengths; the factor the centres and
/// the container shrink by.
fn shake(d: usize, circ: f64, x: &mut [f64], rng: &mut Rng) -> f64 {
    let width = d + d * d;
    let p = x.len() / width;
    let below = |rng: &mut Rng, n: usize| ((rng.next() * n as f64) as usize).min(n - 1);
    // the turn by an angle in the plane of the axes a and b, of a matrix or a vector (one column)
    let plane = |m: &mut [f64], a: usize, b: usize, angle: f64| {
        let columns = m.len() / d;
        let (s, c) = angle.sin_cos();
        for k in 0..columns {
            let (u, v) = (m[a * columns + k], m[b * columns + k]);
            m[a * columns + k] = c * u - s * v;
            m[b * columns + k] = s * u + c * v;
        }
    };
    let two = |rng: &mut Rng| {
        let (a, b) = (below(rng, d), below(rng, d - 1));
        (a, if b >= a { b + 1 } else { b })
    };
    let nudge = |q: &mut [f64], by: f64, turn: f64, rng: &mut Rng| {
        q[..d].iter_mut().for_each(|v| *v += by * rng.signed());
        for _ in 0..d {
            let (a, b) = two(rng);
            plane(&mut q[d..], a, b, turn * rng.signed());
        }
    };
    let o: Vec<f64> = x[width * below(rng, p)..][..d].to_vec();
    let away = |q: &[f64]| q[..d].iter().zip(&o).map(|(a, b)| (a - b) * (a - b)).sum::<f64>().sqrt();
    match below(rng, 5) {
        0 => {
            let by = circ * 0.1 * 20f64.powf(rng.next());
            for _ in 0..1 + below(rng, (p / 4).clamp(1, 8)) {
                let i = below(rng, p);
                nudge(&mut x[width * i..][..width], by, 0.8, rng);
            }
        }
        1 => {
            let (reach, by) = (circ * (2.0 + 2.0 * rng.next()), circ * 0.1 * 8f64.powf(rng.next()));
            x.chunks_exact_mut(width).filter(|q| away(q) < reach).for_each(|q| nudge(q, by, 0.3, rng));
        }
        2 => {
            let reach = circ * (2.1 + 2.0 * rng.next());
            let ((a, b), angle) = (two(rng), rng.signed());
            for q in x.chunks_exact_mut(width).filter(|q| away(q) < reach) {
                q[..d].iter_mut().zip(&o).for_each(|(v, o)| *v -= o);
                plane(&mut q[..d], a, b, angle);
                q[..d].iter_mut().zip(&o).for_each(|(v, o)| *v += o);
                plane(&mut q[d..], a, b, angle);
            }
        }
        3 => {
            let (u, m) = (direction(d, rng), any_turn(d, rng));
            let q = &mut x[width * below(rng, p)..][..width];
            (0..d).for_each(|k| q[k] = o[k] + 1.1 * circ * u[k]);
            q[d..].copy_from_slice(&m);
        }
        _ => {
            let (n, u) = (direction(d, rng), direction(d, rng));
            let (by, along) = (circ * rng.signed(), dot(&n, &u));
            for q in x.chunks_exact_mut(width) {
                if q[..d].iter().zip(&o).zip(&n).map(|((q, o), n)| (q - o) * n).sum::<f64>() > 0.0 {
                    (0..d).for_each(|k| q[k] += by * (u[k] - along * n[k]));
                }
            }
        }
    }
    let f = 1.0 - 1e-4 * 100f64.powf(rng.next());
    x.chunks_exact_mut(width).for_each(|q| q[..d].iter_mut().for_each(|v| *v *= f));
    f
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn legalising_finds_the_first_contact() {
        let turn = |d: usize| (0..d * d).map(|k| f64::from(u8::from(k % (d + 1) == 0)));
        let cubes = Polytopes { d: 4, shape: Shape::Cube(0.5), inradius: 0.5, circumradius: 1.0, facets: None };
        // faces met along an axis, then corner to corner
        for (t, f) in [([0.5, 0.1, 0.0, 0.0], 2.0), ([0.5, 0.5, 0.5, 0.5], 2.0), ([3.0, 0.0, 1.0, 0.0], 1.0 / 3.0)] {
            let mut x: Vec<f64> = [0.0; 4].into_iter().chain(turn(4)).chain(t).chain(turn(4)).collect();
            assert!((cubes.legalise(&x).unwrap().1[20] / t[0] - f).abs() < 1e-9, "{t:?}");
            // turned pieces are never closer than their inscribed balls allow
            let mut rng = Rng::new(1);
            x[24..].copy_from_slice(&any_turn(4, &mut rng));
            let y = cubes.legalise(&x).unwrap().1;
            assert!(dot(&y[20..24], &y[20..24]) >= 1.0 - 1e-9);
        }
    }

    #[test]
    fn matrices_stay_rotations() {
        let mut rng = Rng::new(6);
        for d in [4, 7, 10] {
            let width = d + d * d;
            let mut x = vec![0.0; 12 * width];
            for q in x.chunks_exact_mut(width) {
                q[..d].iter_mut().for_each(|v| *v = rng.signed());
                q[d..].copy_from_slice(&any_turn(d, &mut rng));
            }
            for _ in 0..40 {
                shake(d, 1.0, &mut x, &mut rng);
            }
            for q in x.chunks_exact(width) {
                for i in 0..d {
                    for j in 0..d {
                        let is = dot(&q[d + d * i..][..d], &q[d + d * j..][..d]);
                        assert!((is - f64::from(u8::from(i == j))).abs() < 1e-9, "{d} {i} {j}: {is}");
                    }
                }
            }
        }
    }
}
