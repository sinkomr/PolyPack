//! Regular polygons or disks on a flat torus, of a given shape or of any (torus.wgsl).

use crate::{moves, shader, vk, Gpu};
use polypack_flat::rng::{mix_seed, Rng};
use polypack_flat::shapes::{bounding_radius, piece_area, piece_inradius, Pose, Problem};
use std::f64::consts::PI;

const SOURCE: &str = include_str!("torus.wgsl");
const PIECES_AT_ONCE: usize = 1 << 17;
const STEPS: [u32; 3] = [2500, 7500, 1500];
const PRESSURE: f64 = 0.16;
const NOISE: f64 = 8.0;

/// A lattice's basis b1 = (x, 0), b2 = (y, z), as (x, y, z).
pub type Basis = [f64; 3];

/// Where a batch's runs start.
#[derive(Clone, Copy, Debug)]
pub enum TorusStart<'a> {
    Random,
    From(&'a [Pose], Basis),
    Shaken(&'a [Pose], Basis),
}

impl Gpu {
    pub fn torus_replicas(&self, p: usize) -> Option<usize> {
        let shape = shader::layout(p, &self.limits)?;
        Some(((PIECES_AT_ONCE / p) / shape.replicas).max(1) * shape.replicas)
    }

    /// The ends of a batch of p pieces on the torus of the basis `shape` times its size, or of any
    /// basis: the basis and the poses, the smallest cell first, overlaps not yet removed.
    #[allow(clippy::too_many_arguments)]
    pub fn pack_torus(&self, n: u32, p: usize, shape: Option<Basis>, start: TorusStart, noise: f64, long: f64, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<Vec<(Basis, Vec<Pose>)>, String> {
        let layout = shader::layout(p, &self.limits).ok_or("the problem has too many pieces for this GPU")?;
        let replicas = self.torus_replicas(p).unwrap_or(layout.replicas);
        let stride = 6 * p + 6;
        let mut rng = Rng::new(seed);
        let (from, shaken) = match start {
            TorusStart::Random => (None, false),
            TorusStart::From(x, b) => (Some((x, b)), false),
            TorusStart::Shaken(x, b) => (Some((x, b)), true),
        };
        let side = (3.2 * p as f64 * PI * piece_inradius(n).powi(2)).sqrt();
        let mut state = vec![0f32; replicas * stride];
        for r in state.chunks_exact_mut(stride) {
            let mut b = match (shape, from) {
                (_, Some((_, b))) => b,
                (Some(s), None) => s.map(|v| v * side / (s[0] * s[2]).sqrt()),
                (None, None) => {
                    let (x, lean) = (side * 0.7 * 2f64.powf(rng.next()), rng.next() - 0.5);
                    [x, lean * x, side * side / x]
                }
            };
            let mut x: Vec<Pose> = match from {
                Some((x, _)) => x.to_vec(),
                None => (0..p)
                    .map(|_| {
                        let (s, t) = (rng.next(), rng.next());
                        Pose::new(s * b[0] + t * b[1], t * b[2], if n == 0 { 0.0 } else { 2.0 * PI * rng.next() })
                    })
                    .collect(),
            };
            let shares = |q: &Pose, b: &Basis| [(q.x - q.y / b[2] * b[1]) / b[0], q.y / b[2], q.theta];
            let before = b;
            if shaken {
                let f = moves::shake(n, &mut x, &mut rng);
                b = b.map(|v| v * f);
            }
            for (to, q) in r.chunks_exact_mut(6).zip(&x) {
                to.iter_mut().zip(shares(q, &before)).for_each(|(t, v)| *t = v as f32);
            }
            (0..3).for_each(|k| r[6 * p + k] = b[k] as f32);
        }
        let [compress, morph, settle] = STEPS.map(|n| (n as f64 * long) as u32);
        let compress = if from.is_some() { 0 } else { compress };
        let hold = if shaken { morph } else { 0 };
        let length = 2.0 * piece_inradius(n);
        // every contact shares the pressure here, not only those at walls
        let crowd = 1f64.max((p as f64 / 10.0).sqrt());
        let push = |first: u32, count: u32| {
            vk::push_words(&[first, count, compress, morph, settle, mix_seed(seed, 0x6770_7500), ((PRESSURE * length * crowd) as f32).to_bits(), ((NOISE * length * noise) as f32).to_bits(), hold])
        };
        let few = (p as f64 * piece_area(n)).sqrt() < 4.5 * bounding_radius(n);
        // the widest reach is two pieces and the skin; a free cell can be narrower one way
        let wide = (p as f64 * piece_area(n)).sqrt() * if shape.is_some() { 0.86 } else { 0.55 } > 2.0 * (2.0 * bounding_radius(n) + 1.5 * bounding_radius(n));
        let s = shape.unwrap_or([1.0, 0.0, 1.0]);
        // the plane's constants, with a container that is not used
        let mut constants = shader::constants(&Problem { n, m: 4, p }, from.is_some(), layout);
        constants.push_str(&format!("const FREE = {};\nconst FEW = {few};\nconst WIDE = {wide};\nconst SHAPE = vec3f({:?}, {:?}, {:?});\n", shape.is_none(), s[0] as f32, s[1] as f32, s[2] as f32));
        let (shared, _) = shader::SOURCE.split_once("@compute").ok_or("harden.wgsl has no entry point")?;
        let ended = self.run_shader("torus", &constants, &format!("{shared}{SOURCE}"), &mut state, (replicas / layout.replicas) as u32, compress + morph + settle, seconds, &push, stop)?;
        let mut ends: Vec<(Basis, Vec<Pose>)> = state[..ended as usize * layout.replicas * stride]
            .chunks_exact(stride)
            .filter(|r| r.iter().all(|v| v.is_finite() && v.abs() < 1e6))
            // a cell smaller than its pieces, or a slanted one whose further translates were not seen
            .filter(|r| (r[6 * p] * r[6 * p + 2]) as f64 > 0.99 * p as f64 * piece_area(n) && r[6 * p + 1].abs() < 0.8 * r[6 * p])
            .map(|r| {
                let b = [r[6 * p] as f64, r[6 * p + 1] as f64, r[6 * p + 2] as f64];
                let pose = |q: &[f32]| {
                    let (s, t) = ((q[0] as f64).rem_euclid(1.0), (q[1] as f64).rem_euclid(1.0));
                    Pose::new(s * b[0] + t * b[1], t * b[2], q[2] as f64)
                };
                (b, r[..6 * p].chunks_exact(6).map(pose).collect())
            })
            .collect();
        ends.sort_by(|a, b| (a.0[0] * a.0[2]).total_cmp(&(b.0[0] * b.0[2])));
        Ok(ends)
    }
}
