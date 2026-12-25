//! polypack-native: the native PolyPack volunteer client for flat problems.
//!
//!   polypack-native [options]       the volunteer client (see --help)
//!   polypack-native bench [...]     one problem's search without a server, as JSON

mod answers;
mod engine;
mod format;
mod gpu;
#[cfg(all(feature = "gpu", feature = "real-search"))]
mod gpu_faces;
#[cfg(all(feature = "gpu", feature = "real-search"))]
mod gpu_spaces;
mod http;
mod memory;
mod options;
mod pace;
mod pick;
mod platform;
#[cfg_attr(not(feature = "real-search"), allow(dead_code))]
mod real_search;
mod space_api;
mod space_engine;
mod space_search;
mod state;
mod target;
mod volunteer;

use engine::{search, InlineRunner, Runner, SearchInput, ThreadRunner};
use memory::Memory;
use options::{help_text, parse_options, Machine, Parsed};
use polypack_flat::clock::{thread_cpu_seconds, ClockKind};
use polypack_flat::shapes::{area_lower_bound, Problem};
use polypack_flat::validate::server_check;
use polypack_flat::Control;
use serde_json::json;
use std::time::Instant;

fn machine() -> Machine {
    Machine { available_parallelism: platform::available_parallelism(), home: platform::home_dir() }
}

/// The packing of a file of the state directory's `best`, as a search's start.
fn known_of_file(path: &str, problem: &Problem) -> Result<engine::Known, String> {
    let text = std::fs::read_to_string(path).map_err(|e| e.to_string())?;
    let v: serde_json::Value = serde_json::from_str(&text).map_err(|e| e.to_string())?;
    let config = &v["config"];
    let pieces = answers::read_pieces(&config["pieces"], problem.p).ok_or("no pieces of this problem")?;
    let phi = config["container_phi"].as_f64().unwrap_or(0.0);
    let score = v["score"].as_f64().ok_or("no score")?;
    Ok(engine::Known { config: polypack_flat::shapes::Config { n: problem.n, m: problem.m, pieces, phi }, score })
}

/// `bench --id SPACE/...`: the same for a problem of the other kinds, whose searches only the clock
/// ends; --from takes a file with `{"config": .., "score": ..}`.
fn bench_space(id: &str, seconds: f64, seed: u32, lanes: usize, device: Option<String>, gpu_only: bool, from: Option<String>) -> i32 {
    let space = id.split('/').next().unwrap_or("");
    let run = || -> Result<(), String> {
        let mut searcher = real_search::searcher()?;
        if let Some(d) = &device {
            searcher = gpu::open(d)?.spaces(searcher, gpu_only, platform::available_parallelism(), false);
        }
        let known = match &from {
            None => None,
            Some(f) => {
                let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(f).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
                Some(space_engine::Known { config: v["config"].clone(), score: v["score"].as_f64().ok_or("no score")?, source: "site" })
            }
        };
        let t = Instant::now();
        let now = || t.elapsed().as_secs_f64();
        let check = |_: &serde_json::Value, s: f64| Ok(s);
        let input = space_engine::SpaceSearchInput { space, id, known: known.as_ref(), bound: None, max_seconds: seconds, lanes, seed, now: &now, check: &check, low_priority: false };
        let mut trace = Vec::new();
        let out = space_engine::search_space_problem(&input, searcher.as_ref(), &Control::new(), &mut |r, b| {
            trace.push(json!([(t.elapsed().as_secs_f64() * 100.0).round() / 100.0, r.kind, r.score, b.map(|b| b.score), r.reason]));
        });
        println!("{}", json!({ "id": id, "score": out.best.as_ref().map(|b| b.score), "stopped": out.stopped, "jobs": out.jobs, "evaluations": out.evaluations, "engine_seconds": now(), "trace": trace, "config": out.best.map(|b| b.config) }));
        Ok(())
    };
    match run() {
        Ok(()) => 0,
        Err(e) => {
            eprintln!("bench: {e}");
            1
        }
    }
}

/// `bench --N n --M m --P p [--seconds S] [--seed K] [--lanes L] [--clock cpu|wall] [--gpu auto|NAME] [--gpu-only]
/// [--from FILE]`: the engine on one problem, from scratch or from the packing of a FILE like those
/// in the state directory's `best`, as the volunteer client runs it, without a server.
/// With one lane and the CPU clock the jobs run on the calling thread, whose CPU time is the
/// engine's clock (a fair measure on a loaded machine). With a GPU the clock is the wall's.
fn bench(args: &[String]) -> i32 {
    let mut n = None;
    let mut m = None;
    let mut p = None;
    let mut seconds = 60.0;
    let mut seed = 1u32;
    let mut lanes = 1usize;
    let mut cpu = true;
    let mut device = None;
    let mut gpu_only = false;
    let mut from = None;
    let mut id: Option<String> = None;
    let mut i = 0;
    while i < args.len() {
        if args[i] == "--gpu-only" {
            gpu_only = true;
            i += 1;
            continue;
        }
        let v = args.get(i + 1).cloned().unwrap_or_default();
        match args[i].as_str() {
            "--N" => n = v.parse::<u32>().ok(),
            "--M" => m = v.parse::<u32>().ok(),
            "--P" => p = v.parse::<usize>().ok(),
            "--seconds" => seconds = v.parse().unwrap_or(60.0),
            "--seed" => seed = v.parse().unwrap_or(1),
            "--lanes" => lanes = v.parse().unwrap_or(1),
            "--clock" => cpu = v == "cpu",
            "--gpu" => device = Some(v),
            "--from" => from = Some(v),
            "--id" => id = Some(v),
            other => {
                eprintln!("bench: unknown option {other}");
                return 2;
            }
        }
        i += 2;
    }
    if gpu_only && device.is_none() {
        eprintln!("bench: --gpu-only needs --gpu");
        return 2;
    }
    if let Some(id) = id {
        return bench_space(&id, seconds, seed, lanes, device, gpu_only, from);
    }
    let (Some(n), Some(m), Some(p)) = (n, m, p) else {
        eprintln!("bench needs --N, --M and --P");
        return 2;
    };
    let problem = Problem::new(n, m, p);
    let gpu = match device.map(|d| gpu::open(&d)).transpose() {
        Ok(g) => g.filter(|g| g.takes(&problem)),
        Err(e) => {
            eprintln!("bench: {e}");
            return 1;
        }
    };
    if gpu_only && gpu.is_none() {
        eprintln!("bench: --gpu-only needs --gpu, and a problem the GPU can hold");
        return 2;
    }
    let known = match from.map(|f| known_of_file(&f, &problem)).transpose() {
        Ok(k) => k,
        Err(e) => {
            eprintln!("bench: --from: {e}");
            return 1;
        }
    };
    let control = Control::new();
    let clock_kind = if cpu && lanes == 1 && gpu.is_none() { ClockKind::ThreadCpu } else { ClockKind::Wall };
    let wall0 = Instant::now();
    let cpu0 = thread_cpu_seconds();
    let now = move || match clock_kind {
        ClockKind::ThreadCpu => thread_cpu_seconds() - cpu0,
        ClockKind::Wall => wall0.elapsed().as_secs_f64(),
    };
    let mut trace: Vec<serde_json::Value> = Vec::new();
    let mut on_result = |r: &engine::JobResult, best: Option<&engine::Candidate>| {
        trace.push(json!({
            "t": now(),
            "method": r.job.method.name(),
            "kind": r.job.kind,
            "gpu": r.job.gpu,
            "time_s": r.job.time_s,
            "evaluations": r.evaluations,
            "score": r.score,
            "strict": r.strict,
            "best": best.map(|b| b.score),
        }));
    };
    let memory_now = || Memory::empty();
    let mut inline;
    let mut threaded;
    let runner: &mut dyn Runner = if lanes == 1 && gpu.is_none() {
        inline = InlineRunner::new(control.clone(), clock_kind);
        &mut inline
    } else {
        threaded = ThreadRunner::new(control.clone(), clock_kind, false, gpu.clone());
        &mut threaded
    };
    let outcome = search(
        SearchInput {
            problem,
            known,
            area_bound: area_lower_bound(n, m, p),
            max_seconds: seconds,
            lanes,
            gpu_lanes: gpu::lanes(gpu.as_ref(), &problem, 1),
            gpu_only,
            seed,
            memory: Memory::empty(),
            now: &now,
            control: control.clone(),
            on_result: &mut on_result,
            memory_now: &memory_now,
        },
        runner,
    );
    let engine_seconds = now();
    let check = outcome.best.as_ref().map(|b| server_check(&b.config, p));
    println!(
        "{}",
        json!({
            "N": n, "M": m, "P": p, "seed": seed, "seconds": seconds, "lanes": lanes, "gpu": gpu.as_ref().map(|g| g.name()),
            "clock": if clock_kind == ClockKind::ThreadCpu { "cpu" } else { "wall" },
            "score": outcome.best.as_ref().map(|b| b.score),
            "method": outcome.best.as_ref().map(|b| b.job.method.name()),
            "jobs": outcome.jobs,
            "evaluations": outcome.evaluations,
            "engine_seconds": engine_seconds,
            "wall_seconds": wall0.elapsed().as_secs_f64(),
            "evaluations_per_second": outcome.evaluations as f64 / engine_seconds.max(1e-9),
            "stopped": outcome.stopped.as_str(),
            "check_valid": check.as_ref().map(|c| c.valid),
            "check_strict": check.as_ref().map(|c| c.strict),
            "trace": trace,
        })
    );
    0
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.first().map(|a| a.as_str()) == Some("bench") {
        std::process::exit(bench(&args[1..]));
    }
    let own_window = platform::console_is_own();
    if own_window && args.is_empty() {
        println!(
            "polypack-native runs in a window of its own. Without --name it searches but submits nothing.\n\
             To search under your name, start it from PowerShell instead: see https://polypack.fly.dev/volunteer.html (Windows).\n"
        );
    }
    let m = machine();
    let code = match parse_options(&args, &m) {
        Err(e) => {
            eprintln!("polypack-native: {}\nRun it with --help to see the options.", e.0);
            2
        }
        Ok(Parsed::Help) => {
            print!("{}", help_text(&m));
            0
        }
        Ok(Parsed::Version) => {
            println!("{}", env!("CARGO_PKG_VERSION"));
            0
        }
        Ok(Parsed::Run(o)) => volunteer::run(o),
    };
    if own_window {
        // Windows closes a window it opened for the client as soon as the client ends: keep it open to be read
        println!("\nPress Enter to close this window.");
        let _ = std::io::stdin().read_line(&mut String::new());
    }
    std::process::exit(code);
}
