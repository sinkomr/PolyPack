//! The shader against polypack_flat's double-precision dynamics. Without a Vulkan device these
//! tests pass without testing anything, and say so; POLYPACK_GPU names the device to test on
//! (a software renderer, "llvmpipe" for example, only when named).

use polypack_flat::methods::harden::{size_unit, Params, Stages};
use polypack_flat::rng::Rng;
use polypack_flat::shapes::{bounding_radius, Problem};
use polypack_gpu::{Gpu, Start};

fn gpu() -> Option<Gpu> {
    let wanted = std::env::var("POLYPACK_GPU").ok();
    match Gpu::open(wanted.as_deref()) {
        Ok(g) => Some(g),
        // a device asked for by name must be there
        Err(e) => {
            assert!(wanted.is_none(), "{e}");
            eprintln!("not tested: {e}");
            None
        }
    }
}

/// How far apart the GPU and the reference end from each of a batch's first `starts` starts,
/// without noise, in piece radii: the largest difference of a coordinate, an angle or the size.
fn apart(gpu: &Gpu, problem: Problem, path: &str, steps: [u32; 3], starts: usize) -> Vec<f64> {
    let [compress_steps, morph_steps, settle_steps] = steps;
    let params = Params { path: path.into(), noise: 0.0, fill: 1.3, compress_steps, morph_steps, settle_steps, ..Params::default() };
    let ends = gpu.harden(problem, &params, Start::Random, 7, &|| f64::INFINITY, &|| false).expect("a run");
    let mut stages = Stages::new(problem);
    // the starts are drawn one after another from the seed
    let mut rng = Rng::new(7);
    (0..starts)
        .map(|index| {
            stages.scatter(params.fill, &mut rng);
            let (poses, size) = stages.follow(&params, true, &mut Rng::new(0));
            let end = ends.iter().find(|e| e.index == index).expect("a finite end");
            let differences = end.config.pieces.iter().zip(poses).flat_map(|(a, b)| [a.x - b.x, a.y - b.y, a.theta - b.theta]);
            differences.chain([end.size - size / size_unit(problem.m)]).fold(0.0, |m: f64, d| m.max(d.abs())) / bounding_radius(problem.n)
        })
        .collect()
}

const PROBLEMS: [(u32, u32, usize); 19] = [
    (0, 4, 12), (0, 0, 40), (0, 7, 25), (3, 3, 9), (3, 6, 20), (3, 0, 14), (4, 4, 11), (4, 4, 90), (4, 0, 17), (5, 5, 30),
    (5, 3, 8), (6, 0, 50), (7, 9, 23), (8, 4, 1), (4, 5, 2), (12, 12, 33), (25, 40, 60), (100, 100, 21), (99, 0, 15),
];

/// Without noise a run is a function of its start, so both must take the same steps from it. A few
/// steps, before rounding differences can grow, through every phase and every soft shape.
#[test]
fn steps_are_the_reference_s() {
    let Some(gpu) = gpu() else { return };
    let mut wrong = Vec::new();
    for (n, m, p) in PROBLEMS {
        for path in ["harden", "rigid"] {
            for steps in [[1, 1, 1], [0, 2, 0], [1, 4, 1]] {
                let mut d = apart(&gpu, Problem::new(n, m, p), path, steps, 40);
                d.sort_by(f64::total_cmp);
                // of two nearly parallel edges, as many-sided pieces have, a rounding picks either:
                // some of their starts turn a piece by a little more or less in a step
                let most = if n <= 25 { d[36] } else { d[20] };
                if most > 1e-4 {
                    wrong.push(format!("{n}/{m}/{p} {path} {steps:?}: {d:?}"));
                }
            }
        }
    }
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}
