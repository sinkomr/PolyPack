//! The moves that tell the runs of a shaken batch apart: those of `basin_hopping`, which change how
//! a packing is put together where noise only stirs it, and the smaller container of
//! `shrink_repair`. The overlaps they leave are what the run removes.

use polypack_flat::rng::Rng;
use polypack_flat::shapes::{bounding_radius, Pose};
use std::f64::consts::PI;

/// The container shrinks by a share between these, drawn log-uniformly.
const SQUEEZE: (f64, f64) = (1e-4, 1e-2);

fn below(rng: &mut Rng, n: usize) -> usize {
    ((rng.next() * n as f64) as usize).min(n - 1)
}

/// Change the arrangement (about the origin) by one random move; the factor its centres and its
/// container shrink by.
pub fn shake(n: u32, pieces: &mut [Pose], rng: &mut Rng) -> f64 {
    let p = pieces.len();
    let r = bounding_radius(n);
    // circles do not turn
    let turning = if n == 0 { 0.0 } else { 1.0 };
    let o = pieces[below(rng, p)];
    match below(rng, 5) {
        // a few pieces are kicked
        0 => {
            let by = r * 0.1 * 30f64.powf(rng.next());
            for _ in 0..1 + below(rng, (p / 4).clamp(1, 12)) {
                nudge(&mut pieces[below(rng, p)], by, turning, rng);
            }
        }
        // a region is shaken loose
        1 => {
            let reach = r * (2.0 + 4.0 * rng.next());
            let by = r * 0.1 * 10f64.powf(rng.next());
            for q in pieces.iter_mut().filter(|q| (q.x - o.x).hypot(q.y - o.y) < reach) {
                nudge(q, by, 0.5 * turning, rng);
            }
        }
        // a region is turned as a block
        2 => {
            let reach = r * (2.1 + 4.0 * rng.next());
            let angle = 0.6 * rng.signed();
            let (s, c) = angle.sin_cos();
            for q in pieces.iter_mut().filter(|q| (q.x - o.x).hypot(q.y - o.y) < reach) {
                let (dx, dy) = (q.x - o.x, q.y - o.y);
                *q = Pose::new(o.x + c * dx - s * dy, o.y + s * dx + c * dy, q.theta + turning * angle);
            }
        }
        // a piece is put beside another, whether there is room or not
        3 => {
            let angle = 2.0 * PI * rng.next();
            pieces[below(rng, p)] = Pose::new(o.x + 1.2 * r * angle.cos(), o.y + 1.2 * r * angle.sin(), turning * 2.0 * PI * rng.next());
        }
        // all pieces on one side of a line slide along it
        _ => {
            let (s, c) = (2.0 * PI * rng.next()).sin_cos();
            let by = 2.0 * r * rng.signed();
            for q in pieces.iter_mut().filter(|q| (q.y - o.y) * c - (q.x - o.x) * s > 0.0) {
                q.x += by * c;
                q.y += by * s;
            }
        }
    }
    1.0 - SQUEEZE.0 * (SQUEEZE.1 / SQUEEZE.0).powf(rng.next())
}

fn nudge(q: &mut Pose, by: f64, turn: f64, rng: &mut Rng) {
    *q = Pose::new(q.x + by * rng.signed(), q.y + by * rng.signed(), q.theta + turn * rng.signed());
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_move_changes_the_arrangement_and_shrinks_a_little() {
        let mut rng = Rng::new(3);
        for (n, p) in [(0, 1), (0, 30), (3, 2), (4, 37), (100, 9)] {
            let start: Vec<Pose> = (0..p).map(|i| Pose::new((i % 6) as f64, (i / 6) as f64, 0.0)).collect();
            let mut same = 0;
            for _ in 0..500 {
                let mut q = start.clone();
                let f = shake(n, &mut q, &mut rng);
                assert!((0.99..1.0).contains(&f));
                assert!(q.iter().all(|a| a.x.is_finite() && a.y.is_finite() && (n != 0 || a.theta == 0.0)));
                same += usize::from(q == start);
            }
            assert!(same < 250, "{n} {p}: {same} moves changed nothing");
        }
    }
}
