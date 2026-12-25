//! Balls and solids on the GPU against known packings. Like dynamics.rs, it says so and passes without one.

use polypack_gpu::balls::{BallRun, BallStart, Room};
use polypack_gpu::curved::{Curved, CurvedRun, CurvedStart, SphereStart};
use polypack_gpu::polytopes::{PolytopeRun, PolytopeStart, Polytopes, Shape};
use polypack_gpu::solids::{SolidRun, SolidStart, Solids};
use polypack_gpu::torus::TorusStart;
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

    let corner = |k: usize| std::array::from_fn(|a| 0.5 - (k >> a & 1) as f64);
    let walls = (0..6).map(|f| (std::array::from_fn(|a| if a == f / 2 { 1.0 - 2.0 * (f % 2) as f64 } else { 0.0 }), 0.5)).collect();
    // two cubes in a ball; eight in a cube
    for (facets, p, size) in [(None, 2, 6f64.sqrt()), (Some(walls), 8, 2.0)] {
        let cubes = Solids { vertices: (0..8).map(corner).collect(), inradius: 0.5, facets };
        let run = SolidRun { start: SolidStart::Random, noise: 1.0, long: 0.5 };
        let ends = gpu.pack_solids(&cubes, p, &run, 5, &|| 30.0, &|| false).unwrap();
        let best = ends.iter().take(64).map(|e| cubes.size_of(&e.1)).fold(f64::INFINITY, f64::min);
        // the cubes' corners were a little round
        assert!((best / size - 1.0).abs() < 0.01, "{p} cubes: {best}, not {size}");
    }

    // two tesseracts side by side in the plane of their axes
    let tesseracts = Polytopes { d: 4, shape: Shape::Cube(0.5), inradius: 0.5, circumradius: 1.0, facets: Some(cube4()) };
    let run = PolytopeRun { start: PolytopeStart::Random, size: 0.0, noise: 1.0, long: 0.5 };
    let ends = gpu.pack_polytopes(&tesseracts, 2, &run, 5, &|| 30.0, &|| false).unwrap();
    let best = ends.iter().take(16).filter_map(|e| tesseracts.legalise(&e.1)).map(|l| l.0).fold(f64::INFINITY, f64::min);
    assert!(best < 2.0 + 1e-3 && best > 1.7, "2 tesseracts: {best}");

    // six triangles about a point fill a hexagon in the plane; at curvature -1 they need the disk of
    // diameter 2 just as well, and four at curvature 1 a triangle of side 1.882764
    for (curvature, m, p, circumradius, inradius, most, apothem) in
        [(-1.0, 0, 6, 0.570_263, 0.263_669, f64::INFINITY, 1.0), (1.0, 3, 4, 0.586_704, 0.320_922, std::f64::consts::FRAC_PI_2, 0.0)]
    {
        let s = Curved { curvature, n: 3, m, circumradius, inradius, most };
        let run = CurvedRun { start: CurvedStart::Random, noise: 1.0, long: 0.5 };
        let ends = gpu.pack_curved(&s, p, &run, 5, &|| 30.0, &|| false).unwrap();
        // the apothem h of a triangle of side a: sin h = tan(a / 2) / tan 60
        let size = if m == 0 { apothem } else { ((1.882_764f64 / 2.0).tan() / 3f64.sqrt()).asin() };
        assert!((ends[0].0 / size - 1.0).abs() < 1e-3, "curvature {curvature}: {}, not {size}", ends[0].0);
    }

    let ends = gpu.pack_sphere(3, 8, SphereStart::Random, 1.0, 0.5, 5, &|| 30.0, &|| false).unwrap();
    // eight are the octahedron's: their side is a quarter of a great circle
    let size = 2.0 / std::f64::consts::PI;
    assert!((ends[0].0 / size - 1.0).abs() < 1e-3, "8 triangles on a sphere: {}, not {size}", ends[0].0);

    // five squares tile the square torus of side sqrt 5
    let ends = gpu.pack_torus(4, 5, Some([1.0, 0.0, 1.0]), TorusStart::Random, 1.0, 0.5, 5, &|| 30.0, &|| false).unwrap();
    assert!((ends[0].0[0] / 5f64.sqrt() - 1.0).abs() < 1e-3, "5 squares on a torus: {:?}", ends[0].0);
}

fn cube4() -> (Vec<f64>, Vec<f64>) {
    ((0..8).flat_map(|f| (0..4).map(move |k| if k == f / 2 { 1.0 - 2.0 * (f % 2) as f64 } else { 0.0 })).collect(), vec![0.5; 8])
}
