//! Balls of diameter 1 in a ball or a convex polytope of any dimension: `harden`'s dynamics for
//! pieces without angles (balls.wgsl). Three dimensions and more; the plane's circles are Flat's.

use crate::{vk, Gpu};
use polypack_flat::rng::{mix_seed, Rng};

const SOURCE: &str = include_str!("balls.wgsl");
/// Balls moved at once, over all replicas.
const BALLS_AT_ONCE: usize = 1 << 18;
const GROUP: usize = 128;
/// Pressure and noise, in ball diameters, and the phases' steps: `harden`'s defaults.
const PRESSURE: f64 = 0.16;
const NOISE: f64 = 8.0;
const STEPS: [u32; 3] = [2500, 7500, 1500];

/// The container at size 1, about the origin.
#[derive(Clone, Debug)]
pub struct Room {
    pub d: usize,
    /// Unit outward normals (row by row) and offsets of its facets; None: a ball of diameter 1.
    pub facets: Option<(Vec<f64>, Vec<f64>)>,
}

impl Room {
    /// The size variable per unit of size, a mean offset of the facets, and the inradius.
    fn units(&self) -> (f64, f64) {
        self.facets.as_ref().map_or((0.5, 0.5), |(_, b)| {
            ((b.iter().map(|b| b * b).sum::<f64>() / b.len() as f64).sqrt(), b.iter().cloned().fold(f64::INFINITY, f64::min))
        })
    }

    /// The least size that holds these balls' centres.
    pub fn size_of(&self, x: &[f64]) -> f64 {
        x.chunks_exact(self.d)
            .map(|c| match &self.facets {
                None => 2.0 * (c.iter().map(|v| v * v).sum::<f64>().sqrt() + 0.5),
                Some((n, b)) => n.chunks_exact(self.d).zip(b).map(|(n, b)| (n.iter().zip(c).map(|(n, c)| n * c).sum::<f64>() + 0.5) / b).fold(0.0, f64::max),
            })
            .fold(0.0, f64::max)
    }

    /// The balls moved apart until none overlap, by scaling their centres, and the size they need.
    pub fn legalise(&self, x: &[f64]) -> Option<(f64, Vec<f64>)> {
        let mut least = f64::INFINITY;
        for (i, a) in x.chunks_exact(self.d).enumerate() {
            for b in x.chunks_exact(self.d).skip(i + 1) {
                least = least.min(a.iter().zip(b).map(|(a, b)| (a - b) * (a - b)).sum());
            }
        }
        if !(least > 1e-6) {
            return None;
        }
        let f = if least.is_finite() { (1.0 + 1e-12) / least.sqrt() } else { 1.0 };
        let y: Vec<f64> = x.iter().map(|v| v * f).collect();
        Some((self.size_of(&y), y))
    }
}

/// Where the runs of a batch start.
#[derive(Clone, Copy, Debug)]
pub enum BallStart<'a> {
    Random,
    /// Cuts of dense lattices, turned and shifted.
    Lattices,
    /// All from these centres.
    From(&'a [f64]),
    /// From these centres, each after a move of its own, in a smaller container.
    Shaken(&'a [f64]),
}

/// What a batch of runs does.
#[derive(Clone, Copy, Debug)]
pub struct BallRun<'a> {
    pub start: BallStart<'a>,
    /// The noise, 1 being the default run's.
    pub noise: f64,
    /// Every phase this many times as long.
    pub long: f64,
}

impl Gpu {
    pub fn ball_replicas(&self, room: &Room, p: usize) -> Option<usize> {
        let group = self.ball_group(room, p)?;
        let bytes = 4 * (2 * room.d * p + 2) as u64;
        let most = (self.limits.buffer_bytes / bytes).min(self.limits.workgroups as u64 * group as u64) as usize;
        Some(((BALLS_AT_ONCE / p).min(most) / group).max(1) * group)
    }

    fn ball_group(&self, room: &Room, p: usize) -> Option<usize> {
        let most = self.limits.invocations as usize;
        if p == 0 || p > most {
            return None;
        }
        let waste = |g: usize| (g * p).next_multiple_of(vk::SUBGROUP as usize) as f64 / (g * p) as f64;
        let g = (1..=GROUP.min(most) / p).min_by(|&a, &b| waste(a).total_cmp(&waste(b))).unwrap_or(1);
        (4 * (2 * g * p * room.d + 3 * g) <= self.limits.workgroup_memory as usize).then_some(g)
    }

    /// The ends of a batch of runs: size and centres, smallest first, overlaps not yet removed.
    pub fn pack_balls(&self, room: &Room, p: usize, run: &BallRun, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<(f64, Vec<f64>)>, String> {
        let d = room.d;
        let group = self.ball_group(room, p).ok_or("the problem is too large for this GPU")?;
        let replicas = self.ball_replicas(room, p).unwrap_or(group);
        let (unit, inner) = room.units();
        let facets = room.facets.as_ref().map_or(0, |f| f.1.len());
        let head = facets * (d + 1);
        let stride = 2 * d * p + 2;
        let mut state = vec![0f32; head + replicas * stride];
        if let Some((n, b)) = &room.facets {
            for (to, (n, b)) in state.chunks_exact_mut(d + 1).zip(n.chunks_exact(d).zip(b)) {
                to.iter_mut().zip(n.iter().chain([b])).for_each(|(t, v)| *t = *v as f32);
            }
        }
        let mut rng = Rng::new(seed);
        let (from, shaken) = match run.start {
            BallStart::From(x) => (Some(x), false),
            BallStart::Shaken(x) => (Some(x), true),
            _ => (None, false),
        };
        let from = from.map(|x| (x, room.size_of(x) * unit));
        let cuts = if matches!(run.start, BallStart::Lattices) { lattice_cuts(room, p, CUTS.min(replicas), &mut rng) } else { Vec::new() };
        // random starts: a ball that holds the balls at a tenth of its volume, inside the container
        let wide = 0.5 * (p as f64 * 10.0).powf(1.0 / d as f64) + 0.5;
        let mut x = vec![0.0; d * p];
        for (k, r) in state[head..].chunks_exact_mut(stride).enumerate() {
            let mut size = (wide + 0.5) * unit / inner;
            match from {
                Some((c, s)) => {
                    x.copy_from_slice(c);
                    size = s;
                    if shaken {
                        size *= shake(d, &mut x, &mut rng);
                    }
                }
                None if !cuts.is_empty() => {
                    let cut = &cuts[k % cuts.len()];
                    x.copy_from_slice(&cut.1);
                    size = cut.0 * unit;
                }
                None => {
                    for c in x.chunks_exact_mut(d) {
                        let mut length = 0.0f64;
                        c.iter_mut().for_each(|v| {
                            *v = normal(&mut rng);
                            length += *v * *v;
                        });
                        let f = wide * rng.next().powf(1.0 / d as f64) / length.sqrt().max(1e-9);
                        c.iter_mut().for_each(|v| *v *= f);
                    }
                }
            }
            for (to, c) in r.chunks_exact_mut(2 * d).zip(x.chunks_exact(d)) {
                to.iter_mut().zip(c).for_each(|(t, v)| *t = *v as f32);
            }
            r[2 * d * p] = size as f32;
        }

        let [compress, morph, settle] = STEPS.map(|s| (s as f64 * run.long) as u32);
        let compress = if from.is_some() || !cuts.is_empty() { 0 } else { compress };
        let hold = if shaken { morph } else { 0 };
        // the pressure is shared by the balls at the walls, D walls each in a corner
        let crowd = 1f64.max((p * d) as f64 / 15.0);
        let push = |first: u32, count: u32| {
            vk::push_words(&[first, count, compress, morph, settle, mix_seed(seed, 0x6770_7500), ((PRESSURE * crowd) as f32).to_bits(), ((NOISE * run.noise) as f32).to_bits(), hold])
        };
        // a ball in a crowd touches the container's size more often: keep the size's descent stable
        let size_rate = 0.02 / (p as f64 / 50.0).max(1.0);
        let constants = format!(
            "const D = {d}u;\nconst P = {p}u;\nconst G = {group}u;\nconst F = {facets}u;\nconst UNIT: f32 = {:?};\nconst INNER: f32 = {:?};\nconst SIZE_RATE: f32 = {:?};\n",
            unit as f32, (inner / unit) as f32, size_rate as f32
        );
        let ended = self.run_shader("balls", &constants, SOURCE, &mut state, (replicas / group) as u32, compress + morph + settle, seconds, &push, stop)?;
        let mut ends: Vec<(f64, Vec<f64>)> = state[head..head + ended as usize * group * stride]
            .chunks_exact(stride)
            .filter(|r| r.iter().all(|v| v.is_finite() && v.abs() < 1e5))
            .map(|r| (r[2 * d * p] as f64 / unit, r[..2 * d * p].chunks_exact(2 * d).flat_map(|c| c[..d].iter().map(|v| *v as f64)).collect()))
            .collect();
        ends.sort_by(|a, b| a.0.total_cmp(&b.0));
        Ok(ends)
    }
}

/// Different cuts in one batch; runs from the same cut differ in their noise.
const CUTS: usize = 768;
/// Products of numbers the cuts of one batch may take, about half a second of one core.
const CUT_WORK: usize = 500_000_000;
const FEWEST_CUTS: usize = 8;

/// Up to `count` cuts of `p` balls from dense lattices about random points, as sizes and centres: the
/// points the container reaches first.
fn lattice_cuts(room: &Room, p: usize, count: usize, rng: &mut Rng) -> Vec<(f64, Vec<f64>)> {
    let d = room.d;
    // D_d (the face-centred cubic lattice in three dimensions, the densest known in four and five),
    // Z^d, and with the half-integer coset D_8's E_8 and its likes
    let mut lattices = vec![points(d, 2, p), points(d, 1, p)];
    if d >= 7 {
        let mut e = lattices[0].clone();
        let h = 0.5 / 2f64.sqrt();
        // the glue vectors with an even number of minus signs
        for signs in 0..1usize << d {
            if signs.count_ones() % 2 == 0 && d == 8 {
                e.push((0..d).map(|k| if signs >> k & 1 == 1 { -h } else { h }).collect());
            }
        }
        if d == 8 {
            lattices.push(e);
        }
    }
    if d == 3 {
        lattices.push(hexagonal());
    }
    // a container of ten dimensions may have a thousand facets, each to be held against every point
    let work = lattices[0].len() * d * room.facets.as_ref().map_or(1, |f| f.1.len());
    (0..count.min((CUT_WORK / work).max(FEWEST_CUTS)))
        .filter_map(|n| {
            let points = &lattices[if n % 4 == 3 { 1 } else if n % 2 == 1 && lattices.len() > 2 { 2 } else { 0 }];
            let turn = if n % 5 < 2 { None } else { Some(rotation(d, rng)) };
            let shift: Vec<f64> = (0..d).map(|_| 0.5 * rng.signed()).collect();
            let mut cut: Vec<(f64, Vec<f64>)> = points
                .iter()
                .map(|q| {
                    let c: Vec<f64> = match &turn {
                        None => q.iter().zip(&shift).map(|(a, b)| a + b).collect(),
                        Some(r) => r.iter().zip(&shift).map(|(row, s)| row.iter().zip(q).map(|(a, b)| a * b).sum::<f64>() + s).collect(),
                    };
                    (room.size_of(&c) + 1e-9 * rng.next(), c)
                })
                .collect();
            if cut.len() < p {
                return None;
            }
            cut.sort_by(|a, b| a.0.total_cmp(&b.0));
            cut.truncate(p);
            Some((cut[p - 1].0, cut.into_iter().flat_map(|c| c.1).collect()))
        })
        .collect()
}

/// Integer points nearest the origin (coordinate sum even when `parity` is 2), scaled to a least
/// distance of 1: enough of them for cuts of `p` about any point near it.
fn points(d: usize, parity: i32, p: usize) -> Vec<Vec<f64>> {
    fn grow(d: usize, left: i32, sum: i32, parity: i32, v: &mut Vec<i32>, out: &mut Vec<Vec<i32>>) {
        if v.len() == d {
            if sum % parity == 0 {
                out.push(v.clone());
            }
            return;
        }
        let most = (left as f64).sqrt() as i32;
        for c in -most..=most {
            v.push(c);
            grow(d, left - c * c, sum + c, parity, v, out);
            v.pop();
        }
    }
    let scale = 1.0 / (parity as f64).sqrt();
    let mut norm = 2;
    loop {
        let mut out = Vec::new();
        grow(d, norm, 0, parity, &mut Vec::new(), &mut out);
        if out.len() >= 5 * p || out.len() > 4000 {
            return out.into_iter().map(|v| v.into_iter().map(|c| c as f64 * scale).collect()).collect();
        }
        norm += 1;
    }
}

/// The hexagonal close packing.
fn hexagonal() -> Vec<Vec<f64>> {
    let (h, w) = ((2f64 / 3.0).sqrt(), 3f64.sqrt() / 2.0);
    let mut out = Vec::new();
    for c in -4i32..=4 {
        let (a, b) = if c % 2 == 0 { (0.0, 0.0) } else { (0.5, w / 3.0) };
        for j in -5i32..=5 {
            for i in -7i32..=7 {
                let q = vec![i as f64 + 0.5 * (j.rem_euclid(2)) as f64 + a, j as f64 * w + b, c as f64 * h];
                if q.iter().map(|v| v * v).sum::<f64>() < 16.0 {
                    out.push(q);
                }
            }
        }
    }
    out
}

/// A random rotation (or reflection), row by row.
fn rotation(d: usize, rng: &mut Rng) -> Vec<Vec<f64>> {
    let mut rows: Vec<Vec<f64>> = Vec::with_capacity(d);
    while rows.len() < d {
        let mut v = direction(d, rng);
        for r in &rows {
            let along: f64 = v.iter().zip(r).map(|(a, b)| a * b).sum();
            v.iter_mut().zip(r).for_each(|(a, b)| *a -= along * b);
        }
        let l = v.iter().map(|a| a * a).sum::<f64>().sqrt();
        if l > 1e-3 {
            v.iter_mut().for_each(|a| *a /= l);
            rows.push(v);
        }
    }
    rows
}

fn normal(rng: &mut Rng) -> f64 {
    (-2.0 * (1.0 - rng.next()).max(1e-300).ln()).sqrt() * (2.0 * std::f64::consts::PI * rng.next()).cos()
}

fn direction(d: usize, rng: &mut Rng) -> Vec<f64> {
    let v: Vec<f64> = (0..d).map(|_| normal(rng)).collect();
    let l = v.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-9);
    v.iter().map(|x| x / l).collect()
}

/// One random move (moves.rs has the plane's); the factor the centres and the container shrink by.
fn shake(d: usize, x: &mut [f64], rng: &mut Rng) -> f64 {
    let p = x.len() / d;
    let below = |rng: &mut Rng, n: usize| ((rng.next() * n as f64) as usize).min(n - 1);
    let o: Vec<f64> = x[d * below(rng, p)..][..d].to_vec();
    let near = |c: &[f64], reach: f64| c.iter().zip(&o).map(|(a, b)| (a - b) * (a - b)).sum::<f64>() < reach * reach;
    match below(rng, 5) {
        0 => {
            let by = 0.05 * 30f64.powf(rng.next());
            for _ in 0..1 + below(rng, (p / 4).clamp(1, 12)) {
                let i = below(rng, p);
                x[d * i..][..d].iter_mut().for_each(|v| *v += by * rng.signed());
            }
        }
        1 => {
            let (reach, by) = (1.0 + 2.0 * rng.next(), 0.05 * 10f64.powf(rng.next()));
            for c in x.chunks_exact_mut(d).filter(|c| near(c, reach)) {
                c.iter_mut().for_each(|v| *v += by * rng.signed());
            }
        }
        // a region turned in a plane of two random axes
        2 => {
            let reach = 1.05 + 2.0 * rng.next();
            let (a, b) = (below(rng, d), below(rng, d - 1));
            let b = if b >= a { b + 1 } else { b };
            let (s, k) = (std::f64::consts::PI * rng.signed()).sin_cos();
            for c in x.chunks_exact_mut(d).filter(|c| near(c, reach)) {
                let (u, v) = (c[a] - o[a], c[b] - o[b]);
                c[a] = o[a] + k * u - s * v;
                c[b] = o[b] + s * u + k * v;
            }
        }
        3 => {
            let u = direction(d, rng);
            let i = below(rng, p);
            x[d * i..][..d].iter_mut().zip(o.iter().zip(&u)).for_each(|(v, (o, u))| *v = o + 0.6 * u);
        }
        _ => {
            let (n, u) = (direction(d, rng), direction(d, rng));
            let by = rng.signed();
            for c in x.chunks_exact_mut(d) {
                if c.iter().zip(&o).zip(&n).map(|((c, o), n)| (c - o) * n).sum::<f64>() > 0.0 {
                    let along: f64 = u.iter().zip(&n).map(|(u, n)| u * n).sum();
                    c.iter_mut().zip(u.iter().zip(&n)).for_each(|(v, (u, n))| *v += by * (u - along * n));
                }
            }
        }
    }
    let f = 1.0 - 1e-4 * 100f64.powf(rng.next());
    x.iter_mut().for_each(|v| *v *= f);
    f
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cube(d: usize) -> Room {
        let normals = (0..2 * d).flat_map(|f| (0..d).map(move |k| if k == f / 2 { 1.0 - 2.0 * (f % 2) as f64 } else { 0.0 })).collect();
        Room { d, facets: Some((normals, vec![0.5; 2 * d])) }
    }

    #[test]
    fn a_size_holds_the_balls_and_legalising_parts_them() {
        assert_eq!(cube(4).size_of(&[0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0]), 3.0);
        assert_eq!(Room { d: 3, facets: None }.size_of(&[0.0, 3.0, 4.0]), 11.0);
        let (size, x) = cube(3).legalise(&[0.25, 0.0, 0.0, -0.25, 0.0, 0.0]).unwrap();
        assert!((size - 2.0).abs() < 1e-9 && x[0] - x[3] >= 1.0);
        assert!(cube(3).legalise(&[0.0; 6]).is_none());
    }

    #[test]
    fn cuts_and_moves_are_arrangements() {
        let mut rng = Rng::new(9);
        for (d, p) in [(3, 50), (4, 30), (8, 16), (10, 20)] {
            let room = cube(d);
            let cuts = lattice_cuts(&room, p, 12, &mut rng);
            assert_eq!(cuts.len(), 12);
            for (size, x) in cuts {
                assert_eq!(x.len(), d * p);
                // lattice points do not overlap: legalising has nothing to move
                assert!((room.legalise(&x).unwrap().0 / size - 1.0).abs() < 1e-6, "{d} {p}");
                let mut y = x.clone();
                let f = shake(d, &mut y, &mut rng);
                assert!((0.99..1.0).contains(&f) && y != x && y.iter().all(|v| v.is_finite()));
            }
        }
    }
}
