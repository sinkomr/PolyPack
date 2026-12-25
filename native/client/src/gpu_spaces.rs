//! The kinds of `--dimensions` on the GPU (docs/GPU.md, "The other kinds"): balls in a ball or a
//! solid, in 3 to 10 dimensions. The GPU proposes packings by the thousand; the kind's own search,
//! which starts from the best of them with a short budget, polishes and checks them.

use crate::gpu::PROBE_SECONDS;
use crate::space_engine::{mix_seed, SpaceSearcher, Stream};
use polypack_gpu::balls::{BallRun, BallStart, Room};
use polypack_flat::shapes::Pose;
use polypack_flat::methods::harden::{Params, Stages};
use polypack_flat::shapes::Config;
use polypack_gpu::curved::{Curved, CurvedRun, CurvedStart, SphereStart};
use polypack_gpu::torus::{Basis, TorusStart};
use polypack_surface::nofold_planar::{self as nofold, NofoldProblem};
use polypack_gpu::polytopes::{PolytopeRun, PolytopeStart, Polytopes, Shape};
use polypack_gpu::solids::{SolidRun, SolidStart, Solids};
use polypack_gpu::Gpu;
use polypack_spaceauto::{AutoJob, AutoResult};
use serde_json::{json, Value};
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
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
/// Of a job's time, what the polishing of one batch may take before it starts no more.
const POLISH_SHARE: f64 = 0.06;
/// Threads that polish the ends of one batch, at most.
const POLISHERS: usize = 3;
/// Jobs on the GPU at once: one runs there while the other's ends are polished.
const AT_ONCE: usize = 2;

pub struct GpuSpaces {
    pub gpu: Arc<Gpu>,
    pub inner: Arc<dyn SpaceSearcher>,
    /// No job of the CPU's own search runs where the GPU can.
    pub only: bool,
    pub running: AtomicUsize,
    pub crew: Crew,
}

/// Threads that finish what the GPU found, on every problem together no more than the cores the
/// client was given (but one for each batch).
pub struct Crew {
    cores: usize,
    low_priority: bool,
    busy: AtomicUsize,
}

impl Crew {
    pub fn new(cores: usize, low_priority: bool) -> Crew {
        Crew { cores, low_priority, busy: AtomicUsize::new(0) }
    }

    /// What `work` returns on up to `POLISHERS` threads; nothing of one that panics.
    fn run<T: Send>(&self, work: &(dyn Fn() -> Vec<T> + Sync)) -> Vec<T> {
        std::thread::scope(|s| {
            let mut threads = Vec::new();
            for k in 0..POLISHERS {
                let one = Place(&self.busy);
                if self.busy.fetch_add(1, Ordering::Relaxed) >= self.cores && k > 0 {
                    break;
                }
                threads.push(s.spawn(move || {
                    let _one = one;
                    if self.low_priority {
                        crate::platform::lower_thread_priority();
                    }
                    work()
                }));
            }
            threads.into_iter().flat_map(|t| t.join().unwrap_or_default()).collect()
        })
    }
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

/// A problem the GPU has a shader for. A packing is a flat list of the pieces' numbers: a ball's
/// centre; a solid's centre and quaternion; a polytope's centre and rotation matrix.
enum Shapes {
    Balls(Room),
    Solids(Solids),
    Polytopes(Polytopes),
    Curved(Curved),
    /// n-gons on a whole sphere; quaternions.
    Sphere(u32),
    /// n-gons on a torus, of the shape given or of any; the basis (gpu::torus), then poses.
    Torus(u32, Option<Basis>),
    /// Nothing across an edge of a Platonic solid: the fullest face's packing, in the plane.
    Face(NofoldProblem),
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
            .or_else(|| polytopes_of(id).map(|(s, p)| (Shapes::Polytopes(s), p)))
            .or_else(|| curved_of(id).map(|(s, p)| (Shapes::Curved(s), p)))
            .or_else(|| polypack_sphere::auto::parse_id(id).filter(|q| q.1 > 2).map(|(n, p)| (Shapes::Sphere(n as u32), p)))
            .or_else(|| torus_of(id))
            .or_else(|| nofold::parse_problem(id).ok().map(|f| (f.p, f)).map(|(p, f)| (Shapes::Face(f), p)))
    }

    fn width(&self) -> usize {
        match self {
            Shapes::Balls(room) => room.d,
            Shapes::Solids(_) => 7,
            Shapes::Polytopes(s) => s.d + s.d * s.d,
            Shapes::Curved(_) | Shapes::Face(_) | Shapes::Torus(..) => 3,
            Shapes::Sphere(_) => 4,
        }
    }

    /// The packing of a configuration of the kind.
    fn read(&self, config: &Value, p: usize) -> Option<Vec<f64>> {
        if let Shapes::Sphere(_) = self {
            let c = polypack_sphere::auto::read_config(config, p)?;
            return Some(c.pieces.iter().flat_map(|q| {
                let l = q.q.iter().map(|v| v * v).sum::<f64>().sqrt().max(1e-300);
                q.q.iter().map(move |v| v / l)
            }).collect());
        }
        if let Shapes::Torus(_, shape) = self {
            return read_torus(config, *shape, p);
        }
        if let Shapes::Face(f) = self {
            let start = nofold::read_space_config(f, config)?;
            let (face, _) = nofold::face_problem(f, Some(&start)).known?;
            return Some(face.pieces.iter().flat_map(|q| [q.x, q.y, q.theta]).collect());
        }
        if let Shapes::Curved(_) = self {
            let list = config.get("pieces")?.as_array().filter(|l| l.len() == p)?;
            return list.iter().flat_map(|q| ["x", "y", "theta"].map(|k| q.get(k).and_then(Value::as_f64))).collect();
        }
        let Shapes::Polytopes(s) = self else { return numbers(config, self.width(), p) };
        let list = config.get("pieces")?.as_array().filter(|l| l.len() == p)?;
        let mut x = Vec::with_capacity(p * self.width());
        for q in list {
            let Ok(polypack_ndim::Pose::Read(q)) = polypack_ndim::pose::read_pose_value(s.d, q, false) else { return None };
            x.extend(q.t);
            x.extend(q.r?);
        }
        Some(x)
    }

    /// The kind's configuration of a packing; None when a piece's rotation has no form there.
    fn write(&self, size: f64, x: &[f64]) -> Option<Value> {
        if let Shapes::Sphere(_) = self {
            let pieces: Vec<Value> = x.chunks_exact(4).map(|q| json!({ "q": q })).collect();
            return Some(json!({ "rho": size, "pieces": pieces }));
        }
        if let Shapes::Torus(_, shape) = self {
            let (b, x) = x.split_at(3);
            let lattice = if shape.is_some() { json!({ "L": b[0] }) } else { json!({ "b1": [b[0], 0.0], "b2": [b[1], b[2]] }) };
            return Some(json!({ "lattice": lattice, "poses": x.chunks_exact(3).collect::<Vec<_>>() }));
        }
        if let Shapes::Face(f) = self {
            let pieces = x.chunks_exact(3).map(|q| Pose::new(q[0], q[1], q[2])).collect();
            return nofold::surface_from_face(f, &Config { n: f.n, m: f.m, pieces, phi: 0.0 }).map(|c| c.to_json());
        }
        if let Shapes::Curved(_) = self {
            let pieces: Vec<Value> = x.chunks_exact(3).map(|q| json!({ "x": q[0], "y": q[1], "theta": q[2] })).collect();
            return Some(json!({ "size": size, "pieces": pieces }));
        }
        let pieces = x.chunks_exact(self.width());
        let pieces: Vec<Vec<f64>> = match self {
            Shapes::Polytopes(s) => pieces.map(|q| polypack_ndim::pose::pose_of_matrix(&q[..s.d], &q[s.d..], s.d).ok()).collect::<Option<_>>()?,
            _ => pieces.map(<[f64]>::to_vec).collect(),
        };
        Some(json!({ "s": size, "pieces": pieces }))
    }

    /// A budget in the evaluations of the kind's search: at constant curvature one is a whole descent.
    fn effort(&self, evaluations: u64) -> u64 {
        match self {
            Shapes::Curved(_) => 1 + evaluations / 20_000,
            _ => evaluations,
        }
    }

    /// How far (relative) polishing brings an end below the size it has.
    fn slack(&self) -> f64 {
        match self {
            Shapes::Balls(_) => 1e-3,
            _ => 0.03,
        }
    }

    fn fits(&self, gpu: &Gpu, p: usize) -> bool {
        match self {
            Shapes::Balls(room) => gpu.ball_replicas(room, p).is_some(),
            Shapes::Solids(s) => gpu.solid_replicas(s, p).is_some(),
            Shapes::Polytopes(s) => gpu.polytope_replicas(s, p).is_some(),
            Shapes::Curved(_) | Shapes::Sphere(_) => gpu.curved_replicas(p).is_some(),
            Shapes::Torus(..) => gpu.torus_replicas(p).is_some(),
            Shapes::Face(f) => gpu.replicas(&nofold::face_problem(f, None).problem).is_some(),
        }
    }

    /// The best ends of a batch, smallest first, by the size they will have as nearly as is known.
    /// `size` is that of the packing to start from.
    #[allow(clippy::too_many_arguments)]
    fn batch(&self, gpu: &Gpu, crew: &Crew, p: usize, from: From, size: f64, seed: u32, seconds: &dyn Fn() -> f64, stop: &dyn Fn() -> bool) -> Result<(usize, Vec<(f64, Vec<f64>)>), String> {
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
            Shapes::Sphere(n) => {
                let turns = |x: &[f64]| x.chunks_exact(4).map(|q| [q[0], q[1], q[2], q[3]]).collect::<Vec<_>>();
                let packing = match from {
                    From::Packing(x, _) | From::Shaken(x) => turns(x),
                    _ => Vec::new(),
                };
                let start = match from {
                    From::Packing(..) => SphereStart::From(&packing, size),
                    From::Shaken(_) => SphereStart::Shaken(&packing, size),
                    _ => SphereStart::Random,
                };
                let ends = gpu.pack_sphere(*n, p, start, noise, 1.0, seed, seconds, stop)?;
                Ok((ends.len(), ends.iter().take(LEGALISED).map(|e| (e.0, e.1.concat())).collect()))
            }
            Shapes::Torus(n, shape) => {
                let split = |x: &[f64]| (x[3..].chunks_exact(3).map(|q| Pose::new(q[0], q[1], q[2])).collect::<Vec<_>>(), [x[0], x[1], x[2]]);
                let (packing, basis) = match from {
                    From::Packing(x, _) | From::Shaken(x) => split(x),
                    _ => (Vec::new(), [1.0, 0.0, 1.0]),
                };
                let start = match from {
                    From::Packing(..) => TorusStart::From(&packing, basis),
                    From::Shaken(_) => TorusStart::Shaken(&packing, basis),
                    _ => TorusStart::Random,
                };
                let ends = gpu.pack_torus(*n, p, *shape, start, noise, 1.0, seed, seconds, stop)?;
                let flat = |(b, x): &(Basis, Vec<Pose>)| {
                    let size = if shape.is_some() { b[0] } else { (b[0] * b[2]).sqrt() };
                    (size, b.iter().copied().chain(x.iter().flat_map(|q| [q.x, q.y, q.theta])).collect())
                };
                Ok((ends.len(), ends.iter().take(LEGALISED).map(flat).collect()))
            }
            Shapes::Face(f) => {
                let face = nofold::face_problem(f, None).problem;
                let packing = |x: &[f64]| Config { n: face.n, m: face.m, pieces: x.chunks_exact(3).map(|q| Pose::new(q[0], q[1], q[2])).collect(), phi: 0.0 };
                let held = match from {
                    From::Packing(x, _) | From::Shaken(x) => Some(packing(x)),
                    _ => None,
                };
                // a start's fullest face may hold more than the least number: that is its problem then
                let problem = held.as_ref().map_or(face, |c| polypack_flat::shapes::Problem { p: c.pieces.len(), ..face });
                let start = match (&held, &from) {
                    (Some(c), From::Shaken(_)) => polypack_gpu::Start::Shaken(c),
                    (Some(c), _) => polypack_gpu::Start::From(c),
                    _ => polypack_gpu::Start::Random,
                };
                let params = Params { path: if held.is_some() { "rigid" } else { "harden" }.into(), noise: 8.0 * noise, ..Params::default() };
                let ends = gpu.harden(problem, &params, start, seed, seconds, stop)?;
                let mut stages = Stages::new(problem);
                let legal = ends.iter().take(LEGALISED).filter_map(|e| stages.legalise(&e.config)).map(|c| {
                    let size = polypack_flat::enclose::enclose_fast(c.n, &c.pieces, c.m, 0.0).size;
                    (size, c.pieces.iter().flat_map(|q| [q.x, q.y, q.theta]).collect())
                });
                Ok((ends.len(), legal.collect()))
            }
            Shapes::Curved(s) => {
                use polypack_curved::shapes::{apothem_from_side, side_from_apothem};
                let poses = |x: &[f64]| x.chunks_exact(3).map(|q| Pose::new(q[0], q[1], q[2])).collect::<Vec<_>>();
                let apothem = apothem_from_side(s.m, s.curvature, size);
                let packing = match from {
                    From::Packing(x, _) | From::Shaken(x) => poses(x),
                    _ => Vec::new(),
                };
                let start = match from {
                    From::Packing(..) => CurvedStart::From(&packing, apothem),
                    From::Shaken(_) => CurvedStart::Shaken(&packing, apothem),
                    _ => CurvedStart::Random,
                };
                let ends = gpu.pack_curved(s, p, &CurvedRun { start, noise, long: 1.0 }, seed, seconds, stop)?;
                let flat = |e: &(f64, Vec<Pose>)| (side_from_apothem(s.m, s.curvature, e.0), e.1.iter().flat_map(|q| [q.x, q.y, q.theta]).collect());
                Ok((ends.len(), ends.iter().take(LEGALISED).map(flat).collect()))
            }
            Shapes::Polytopes(s) => {
                let start = match from {
                    From::Packing(x, _) => PolytopeStart::From(x),
                    From::Shaken(x) => PolytopeStart::Shaken(x),
                    _ => PolytopeStart::Random,
                };
                // a step takes about the cube of the dimension
                let long = 0.5 * (5.0 / s.d as f64).min(1.0).powi(2);
                let mut ends = gpu.pack_polytopes(s, p, &PolytopeRun { start, size, noise, long }, seed, seconds, stop)?;
                let runs = ends.len();
                ends.truncate(2 * POLISHED);
                let next = AtomicUsize::new(0);
                let some = || std::iter::from_fn(|| ends.get(next.fetch_add(1, Ordering::Relaxed))).filter_map(|e| s.legalise(&e.1)).collect::<Vec<_>>();
                Ok((runs, crew.run(&some)))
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

/// A problem of polytopes in 4 to 10 dimensions.
fn polytopes_of(id: &str) -> Option<(Polytopes, usize)> {
    let n = polypack_ndim::auto::parse_id(id)?;
    let d = n.d as usize;
    let load = |name: &str| polypack_ndim::polytope::load_polytope(&format!("{d}:{name}")).ok();
    let piece = load(&n.piece)?;
    let c = piece.v.iter().fold(0.0f64, |m, v| m.max(v.abs()));
    let even = |v: &[f64]| v.iter().filter(|x| **x < 0.0).count() % 2 == 0;
    let shape = match n.piece.as_str() {
        "cube" => Shape::Cube(c),
        "ortho" => Shape::Cross(c),
        "demi" if piece.v.chunks_exact(d).all(even) => Shape::Demicube(c),
        _ => Shape::Vertices(piece.v.clone()),
    };
    let facets = if n.container == "ball" { None } else { load(&n.container).map(|c| Some((c.n.clone(), c.b.clone())))? };
    Some((Polytopes { d, shape, inradius: piece.inradius, circumradius: piece.circumradius, facets }, n.p as usize))
}

/// A problem on a flat torus.
fn torus_of(id: &str) -> Option<(Shapes, usize)> {
    use polypack_torus::TorusFamily;
    let t = polypack_torus::auto::parse_id(id)?;
    let shape = match t.family {
        TorusFamily::Sq => Some([1.0, 0.0, 1.0]),
        TorusFamily::Hex => Some([1.0, 0.5, 0.75f64.sqrt()]),
        TorusFamily::Free => None,
    };
    Some((Shapes::Torus(t.n as u32, shape), t.p))
}

/// A torus's configuration as basis and poses; a free basis is reduced and turned to have b1 along x.
fn read_torus(config: &Value, shape: Option<Basis>, p: usize) -> Option<Vec<f64>> {
    let lattice = config.get("lattice")?;
    let poses = config.get("poses")?.as_array().filter(|l| l.len() == p)?;
    let two = |v: &Value| Some([v.get(0)?.as_f64()?, v.get(1)?.as_f64()?]);
    let (basis, turn) = match shape {
        Some(s) => (s.map(|v| v * lattice.get("L").and_then(Value::as_f64).unwrap_or(f64::NAN)), 0.0f64),
        None => {
            let (mut a, mut b) = (two(lattice.get("b1")?)?, two(lattice.get("b2")?)?);
            let dot = |a: [f64; 2], b: [f64; 2]| a[0] * b[0] + a[1] * b[1];
            for _ in 0..100 {
                if dot(a, a) > dot(b, b) {
                    (a, b) = (b, a);
                }
                let k = (dot(a, b) / dot(a, a)).round();
                if k == 0.0 || !k.is_finite() {
                    break;
                }
                b = [b[0] - k * a[0], b[1] - k * a[1]];
            }
            if a[0] * b[1] - a[1] * b[0] < 0.0 {
                b = [-b[0], -b[1]];
            }
            let l = dot(a, a).sqrt();
            ([l, dot(a, b) / l, (a[0] * b[1] - a[1] * b[0]) / l], -a[1].atan2(a[0]))
        }
    };
    let (s, c) = turn.sin_cos();
    let mut x = basis.to_vec();
    for q in poses {
        let (u, v, t) = (q.get(0)?.as_f64()?, q.get(1)?.as_f64()?, q.get(2)?.as_f64()?);
        x.extend([c * u - s * v, s * u + c * v, t + turn]);
    }
    x.iter().all(|v| v.is_finite()).then_some(x)
}

/// A problem at constant curvature.
fn curved_of(id: &str) -> Option<(Curved, usize)> {
    let c = polypack_curved::auto::parse_id(id)?;
    let g = polypack_curved::shapes::piece_geometry(c.n, c.k)?;
    let most = polypack_curved::shapes::max_apothem(c.m, c.k);
    Some((Curved { curvature: c.k, n: c.n, m: c.m, circumradius: g.r, inradius: g.rho, most }, c.p as usize))
}

fn numbers(config: &Value, width: usize, p: usize) -> Option<Vec<f64>> {
    let list = config.get("pieces")?.as_array().filter(|l| l.len() == p)?;
    let x: Vec<f64> = list.iter().filter_map(|q| q.as_array()).flatten().filter_map(Value::as_f64).collect();
    (x.len() == width * p).then_some(x)
}

/// Whether the GPU has a search for a problem. Pieces folded over a solid's edges are searched by the
/// CPU, though from a packing the GPU made.
pub fn takes(gpu: &Gpu, id: &str) -> bool {
    crate::gpu_faces::of(id).is_some_and(|f| !f.folds()) || Shapes::of(id).is_some_and(|(s, p)| s.fits(gpu, p))
}

/// The seconds of a batch from nothing (`Hardener::probe`).
pub fn probe(gpu: &Gpu, id: &str, seed: u32) -> Option<f64> {
    let t = Instant::now();
    if let Some(f) = crate::gpu_faces::of(id) {
        f.probe(gpu, seed)?;
    } else {
        let (shapes, p) = Shapes::of(id)?;
        let (runs, _) = shapes.batch(gpu, &Crew::new(POLISHERS, true), p, From::Random, 1.0, seed, &|| PROBE_SECONDS, &|| false).ok()?;
        if runs == 0 {
            return None;
        }
    }
    Some(t.elapsed().as_secs_f64())
}

impl GpuSpaces {
    /// The share of a problem's time that a job on the GPU needs.
    fn share(&self, id: &str) -> Option<f64> {
        // a batch and its polish need seconds, not the second a job starts with
        if crate::gpu_faces::of(id).is_some() {
            return Some(0.95);
        }
        match Shapes::of(id)?.0 {
            Shapes::Balls(_) => Some(0.25),
            Shapes::Solids(_) => Some(0.45),
            Shapes::Polytopes(_) => Some(0.95),
            Shapes::Curved(_) | Shapes::Sphere(_) | Shapes::Face(_) | Shapes::Torus(..) => Some(0.45),
        }
    }

    fn run(&self, space: &str, job: &AutoJob, shapes: &Shapes, p: usize, paused: &AtomicBool) -> Result<AutoResult, String> {
        let stop = || job.should_stop() || paused.load(Ordering::Relaxed);
        let left = || job.deadline.saturating_duration_since(Instant::now()).as_secs_f64();
        let mut random = Stream::new(mix_seed(job.seed, 0x67_7075));
        let mut best = AutoResult { config: None, score: None, evaluations: 0, stopped: "time".into(), method: String::new() };
        let mut from = job.start.and_then(|c| shapes.read(c, p));
        let mut size = job.start.and_then(|c| ["s", "size", "rho"].iter().find_map(|k| c.get(*k))).and_then(Value::as_f64).unwrap_or(1.0);
        let fresh = from.is_none();
        if let (Shapes::Torus(_, shape), Some(x)) = (shapes, &from) {
            size = if shape.is_some() { x[0] } else { (x[0] * x[2]).sqrt() };
        }
        // only what beats the packing given takes its place
        let mut score = if from.is_some() { size } else { f64::INFINITY };
        let length = left();
        for k in 0.. {
            let seed = mix_seed(job.seed, k);
            if stop() {
                break;
            }
            if let (Shapes::Polytopes(_), Some(c), true) = (shapes, &best.config, left() < 0.25 * length) {
                let last = AutoJob { id: job.id, start: Some(c), seed, max_evals: None, deadline: job.deadline, stop: job.stop };
                // that search can panic (two faces of different sizes in contact): the GPU's result stands
                if let Ok(Ok(r)) = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| self.inner.search(space, &last))) {
                    best.evaluations += r.evaluations;
                    if r.score.is_some_and(|s| s < score) {
                        (best.config, best.score, best.method) = (r.config, r.score, r.method);
                    }
                }
                break;
            }
            // what is left at the end is too short for a batch and its polish
            if k > 0 && left() < LEAST_SECONDS {
                break;
            }
            // from a packing, most batches shake it and some only stir it; which noise helps differs
            let start = match &from {
                _ if fresh && k == 0 && matches!(shapes, Shapes::Balls(_)) => From::Lattices,
                _ if fresh && k < 2 => From::Random,
                None => From::Random,
                Some(x) if random.next() < 0.75 => From::Shaken(x),
                Some(x) => From::Packing(x, 0.03 * 12f64.powf(random.next())),
            };
            let (runs, mut legal) = match shapes.batch(&self.gpu, &self.crew, p, start, size, seed, &|| BATCH_SHARE * left(), &stop) {
                Err(why) if best.config.is_some() => {
                    crate::volunteer::log(&format!("The GPU failed: {why}"));
                    break;
                }
                r => r?,
            };
            best.evaluations += runs as u64;
            if k == 0 && runs == 0 && !stop() {
                // too slow for the time there is: the CPU has the rest of it
                return self.inner.search(space, job);
            }
            legal.sort_by(|a, b| a.0.total_cmp(&b.0));
            legal.dedup_by(|next, kept| next.0 - kept.0 <= 1e-7 * kept.0);
            // what ends far behind the best will not pass it by polishing
            legal.retain(|l| l.0 <= score * (1.0 + shapes.slack()));
            legal.truncate(POLISHED);
            let polish = |start: &Value, evaluations: u64| {
                let deadline = Instant::now() + Duration::from_secs_f64(POLISH_SECONDS.min(left().max(0.1)));
                self.inner.search(space, &AutoJob { id: job.id, start: Some(start), seed, max_evals: Some(evaluations), deadline, stop: job.stop })
            };
            if let Shapes::Polytopes(_) = shapes {
                // the kind's own search takes too long to polish one of these: they are finished as they
                // are, and it gets the end of the job for the best
                let id = polypack_ndim::auto::parse_id(job.id).ok_or("not an ndim problem")?;
                for (found, x) in &legal {
                    if *found >= score {
                        break;
                    }
                    let Some(config) = shapes.write(*found, x) else { continue };
                    let Some(c) = polypack_ndim::auto::read_config(&id, &config) else { continue };
                    let v = polypack_ndim::auto::check_config(&id, &c);
                    if let (true, Some(s)) = (v.valid, v.score) {
                        score = s;
                        size = s;
                        from = Some(x.clone());
                        (best.config, best.score) = (Some(config), Some(s));
                        best.method = polypack_ndim::auto::METHOD.into();
                        break;
                    }
                }
                continue;
            }
            let next = AtomicUsize::new(0);
            let begun = Instant::now();
            let some = || {
                let mut done = Vec::new();
                while let Some((size, x)) = legal.get(next.fetch_add(1, Ordering::Relaxed)) {
                    // the best few in any case; the others while they do not hold up the next batch
                    if !done.is_empty() && begun.elapsed().as_secs_f64() > POLISH_SHARE * length {
                        break;
                    }
                    if let Some(start) = shapes.write(*size, x) {
                        done.push(polish(&start, shapes.effort(POLISH_EVALUATIONS)));
                    }
                }
                done
            };
            let done = self.crew.run(&some);
            let mut keep = |r: AutoResult, best: &mut AutoResult| {
                let mut better = false;
                best.evaluations += r.evaluations;
                best.method = r.method;
                if let (Some(c), Some(s)) = (r.config, r.score) {
                    if s < score {
                        score = s;
                        better = true;
                        from = shapes.read(&c, p).or(from.take());
                        size = s;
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
                    keep(polish(&c, shapes.effort(DEEP_EVALUATIONS))?, &mut best);
                }
            }
        }
        if job.stop.load(Ordering::Relaxed) {
            best.stopped = "stop".into();
        }
        Ok(best)
    }
}

/// A place among the jobs on the GPU (`keep_place`) or in the crew, given back when dropped.
struct Place<'a>(&'a AtomicUsize);

impl Drop for Place<'_> {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::Relaxed);
    }
}

impl SpaceSearcher for GpuSpaces {
    fn keep_place(&self, id: &str) -> Option<f64> {
        if self.gpu.lost() || !(takes(&self.gpu, id) || crate::gpu_faces::of(id).is_some()) {
            return None;
        }
        let most = if self.only { usize::MAX } else { AT_ONCE };
        #[allow(deprecated)] // its new name, try_update, is not in older compilers
        self.running.fetch_update(Ordering::Relaxed, Ordering::Relaxed, |n| (n < most).then_some(n + 1)).ok()?;
        Some(self.share(id).unwrap_or(0.0))
    }

    fn search(&self, space: &str, job: &AutoJob) -> Result<AutoResult, String> {
        self.inner.search(space, job)
    }

    fn search_in_place(&self, space: &str, job: &AutoJob, paused: &AtomicBool) -> Result<AutoResult, String> {
        let place = Place(&self.running);
        if !self.gpu.lost() {
            if let Some(faces) = crate::gpu_faces::of(job.id) {
                match faces.search(&self.gpu, self.inner.as_ref(), space, job, paused) {
                    Err(why) => crate::volunteer::log(&format!("The GPU failed: {why}")),
                    r => return r,
                }
            }
            if let Some((shapes, p)) = Shapes::of(job.id).filter(|(s, p)| s.fits(&self.gpu, *p)) {
                let r = self.run(space, job, &shapes, p, paused);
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
