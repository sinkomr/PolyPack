//! Balls on the GPU against known packings. Like dynamics.rs, it says so and passes without one.

use polypack_gpu::balls::{BallRun, BallStart, Room};
use polypack_gpu::Gpu;

#[test]
fn known_packings_are_found() {
    let wanted = std::env::var("POLYPACK_GPU").ok();
    let gpu = match Gpu::open(wanted.as_deref()) {
        Ok(g) => g,
        Err(e) => {
            assert!(wanted.is_none(), "{e}");
            return eprintln!("not tested: {e}");
        }
    };
    let cube = Room { d: 3, facets: Some((vec![1., 0., 0., -1., 0., 0., 0., 1., 0., 0., -1., 0., 0., 0., 1., 0., 0., -1.], vec![0.5; 6])) };
    // twelve about one; a cube of eight; in four dimensions the 16-cell
    for (room, p, size) in [(Room { d: 3, facets: None }, 13, 3.0), (cube, 8, 2.0), (Room { d: 4, facets: None }, 8, 1.0 + 2f64.sqrt())] {
        let run = BallRun { start: BallStart::Random, noise: 1.0, long: 0.5 };
        // the software renderer has time for a few of the runs only
        let ends = gpu.pack_balls(&room, p, &run, 5, &|| 20.0, &|| false).unwrap();
        let best = ends.iter().take(64).filter_map(|e| room.legalise(&e.1)).map(|l| l.0).fold(f64::INFINITY, f64::min);
        assert!((best - size).abs() < 2e-4, "{p} balls in {} dimensions: {best}, not {size}", room.d);
    }
}
