//! One GPU batch of a problem: its speed, and the scores its runs end at once legalised. With
//! CPU_SECONDS, also the same runs on every CPU thread, in double precision, for that long.
//!
//!   cargo run --release -p polypack-gpu --example batch -- N M P [CPU_SECONDS] [PATH] [SEED]
//!
//! POLYPACK_GPU names the device; the default is the first GPU.

use polypack_flat::enclose::enclose;
use polypack_flat::methods::harden::{Params, Stages};
use polypack_flat::rng::{mix_seed, Rng};
use polypack_flat::shapes::{Config, Problem};
use polypack_gpu::{Gpu, Start};
use std::time::Instant;

fn score(stages: &mut Stages, config: &Config) -> Option<f64> {
    let legal = stages.legalise(config)?;
    Some(enclose(legal.n, &legal.pieces, legal.m, 0.0).size)
}

fn report(what: &str, runs: usize, seconds: f64, mut scores: Vec<f64>) {
    scores.sort_by(f64::total_cmp);
    let at = |q: f64| scores[((scores.len() - 1) as f64 * q) as usize];
    println!(
        "{what}: {runs} runs in {seconds:.2} s, {:.1} runs/s; best {:.6}, 1% {:.6}, 10% {:.6}, median {:.6}, 90% {:.6}",
        runs as f64 / seconds, at(0.0), at(0.01), at(0.1), at(0.5), at(0.9)
    );
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let number = |i: usize| args.get(i).and_then(|s| s.parse::<u32>().ok());
    let (Some(n), Some(m), Some(p)) = (number(0), number(1), number(2)) else {
        eprintln!("batch N M P [CPU_SECONDS] [PATH] [SEED]");
        std::process::exit(2);
    };
    let problem = Problem::new(n, m, p as usize);
    let params = Params { path: args.get(4).cloned().unwrap_or("harden".into()), ..Params::default() };
    let seed = number(5).unwrap_or(1);
    let gpu = Gpu::open(std::env::var("POLYPACK_GPU").ok().as_deref()).unwrap_or_else(|e| {
        eprintln!("{e}");
        std::process::exit(1);
    });
    let run = |seed: u32| gpu.harden(problem, &params, Start::Random, seed, &|| f64::INFINITY, &|| false).expect("a run");
    // the first batch also builds the shader
    run(seed.wrapping_add(1));
    let t = Instant::now();
    let ends = run(seed);
    let seconds = t.elapsed().as_secs_f64();
    let mut stages = Stages::new(problem);
    println!("{} on {}", problem.label(), gpu.name());
    report("  GPU", gpu.replicas(&problem).unwrap(), seconds, ends.iter().filter_map(|e| score(&mut stages, &e.config)).collect());

    let limit = number(3).unwrap_or(0) as f64;
    if limit == 0.0 {
        return;
    }
    let threads = std::thread::available_parallelism().map_or(1, |k| k.get());
    let t = Instant::now();
    let scores: Vec<Vec<f64>> = std::thread::scope(|s| {
        let lanes: Vec<_> = (0..threads as u32)
            .map(|lane| {
                let (params, t) = (&params, &t);
                s.spawn(move || {
                    let mut stages = Stages::new(problem);
                    let mut rng = Rng::new(mix_seed(seed, lane));
                    let mut scores = Vec::new();
                    while t.elapsed().as_secs_f64() < limit {
                        stages.scatter(params.fill, &mut rng);
                        let pieces = stages.follow(params, true, &mut rng).0.to_vec();
                        scores.extend(score(&mut stages, &Config { n, m, pieces, phi: 0.0 }));
                    }
                    scores
                })
            })
            .collect();
        lanes.into_iter().map(|l| l.join().unwrap()).collect()
    });
    let seconds = t.elapsed().as_secs_f64();
    let scores = scores.concat();
    report(&format!("  CPU, {threads} threads"), scores.len(), seconds, scores);
}
