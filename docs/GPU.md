# Searching on a GPU

`polypack-native` can search Flat problems, and most of the other kinds, on a GPU as well as on the CPU. The GPU runs soft-to-rigid hardening ([methods/harden.md](methods/harden.md), after Yohei Nakajima) on thousands of independent starts at once; the CPU checks, scores and refines what comes out. It is off by default, in the build and in the options.

Labels: [EST] established, with its source; [CALC] measured or computed here; [SPEC] a judgement or expectation not yet measured.

## Use

```sh
cd native
cargo build --release -p polypack-native --features gpu
./target/release/polypack-native --gpu auto --gpu-only --cores 4 --name "your name"
```

`--gpu auto` takes the machine's first GPU, a discrete one before an integrated one; `--gpu "RX 6800"` takes the first device whose name contains that text. The client stops with a message when the device cannot be opened. With `--gpu-only` none of the CPU's search methods runs: the CPU only prepares the GPU's starts and legalises, polishes and checks its ends, which leaves it almost free: `--cores 4` is plenty for the four problems it then searches at once. `--dimensions all` adds the other kinds (below).

**The time of a problem** depends on the GPU, on the kind of problem and on its size. The first start with `--gpu-only` measures the machine for about a minute: the seconds of a batch of runs for some problems of each kind, and how many batches at once keep the GPU busy. From then on a problem gets the time of a fixed number of batches, and as many problems are searched at once as were found worth it. It is kept in the state directory (`gpu.json`) until the GPU or the client's version changes; `--calibrate` measures again, and `--minutes-per-problem` and `--parallel-problems` each take precedence over what was measured for them. A problem the GPU cannot search is then left without a result. It needs a Vulkan 1.1 driver and nothing else: no SDK and no shader compiler.

The downloads of the release `native` have no GPU support: the static Linux builds cannot load the system's Vulkan driver. [CALC] It was developed and measured on Linux with an AMD Radeon RX 6800 (Mesa RADV). [SPEC] Windows and other vendors' GPUs should work; macOS needs MoltenVK's portability extension, which the client does not ask for.

## How it works

- **Batches.** One batch is about 262,000 pieces, for example 7,083 runs of 37 pieces, each of `harden`'s 11,500 steps. The shader (`native/gpu/src/harden.wgsl`) follows `native/flat/src/methods/harden.rs` term for term in single precision, and is built for each problem's N, M and P.
- **Nothing from the GPU is trusted.** A batch's ends are only proposals. The best by size are legalised by `harden`'s own rule and the best 3 of those polished, both in double precision on the CPU, and they pass the same strict check as every other result before they are offered.
- **In the engine.** A GPU job takes one of the problem's lanes (two when one problem is searched at a time), because its starts and ends are the CPU's work; the CPU's own methods keep the others, and always at least one. A problem with a single lane therefore runs two threads, of which the GPU's mostly waits. All share the best packing. The GPU has its own arms, chosen by the engine's usual sampling, which stand in for the CPU's `harden` arms: `gpu-shake` and `gpu-refine`, which follow the rigid path from the best packing, then `gpu-harden` and `gpu-rigid` from random starts. A level doubles the steps instead of the seconds. An arm from random starts that ends more than 5% behind the best is given up for that problem.
- **From a packing.** The runs of a `gpu-refine` batch differ only in their noise, whose strength is drawn for each batch. Those of a `gpu-shake` batch (`native/gpu/src/moves.rs`) each begin with a move of the kinds `basin_hopping` makes: a few pieces kicked, a region shaken loose or turned as a block, a piece put somewhere else, or one side of a line slid along it. The container is then made 0.01% to 1% smaller and keeps that size until the settling phase, as in `shrink_repair`, so the run has to remove the overlaps before it may grow again.
- **The desktop stays usable.** Work goes to the GPU's compute-only queue where it has one, at the lowest priority, in pieces of about 25 ms, between which a stop or a pause is answered. A pause holds a Flat job where it is; one of the other kinds ends with the best it has.
- **Several problems at once** take turns at the GPU, in the order they asked. So do several clients of one user, through a locked file in `$XDG_RUNTIME_DIR` or the temporary directory (`native/gpu/src/queue.rs`): batches that ran at the same time foiled the estimate of when they would end, and with four clients about half of the searches ended early.

A slower GPU hardens fewer starts at once, as many as end in a quarter of the time left. One that fails is reported; when it fails for good, or ends no run in its time, its lanes and the `harden` arms go back to the CPU. With `--gpu-only` a search ends only after three such batches in a row, since another program may have kept the GPU busy. Problems it cannot hold (more pieces than a workgroup of the device may have, 1,024 on the RX 6800) are searched on the CPU alone.

## The other kinds

With `--dimensions` the GPU also searches these; each has a shader of its own on the same dynamics:

| Kind | On the GPU | How |
|---|---|---|
| balls; ndim with balls | all | `balls.wgsl`: any dimension from 3 to 10, in a ball or a polytope given by its facets; starts from random places and from cuts of dense lattices |
| polyhedra; solids in a ball | all | `solids.wgsl`: solids a little rounded, whose distance GJK finds; long or flat ones have most others within reach and take several times longer |
| ndim with polytopes | all but the largest | `polytopes.wgsl`: rotation matrices, and the least norm of the vertices' differences; ends finished by an exact first contact in double precision |
| curved | all | `curved.wgsl`: one set of formulas for every curvature, on isometries that multiply like quaternions |
| sphere | all from 3 pieces | `curved.wgsl` with the sphere's radius as the size |
| torus | all | `torus.wgsl`: the plane's geometry with translates in place of walls; a free lattice's basis moves too |
| surface, without folds | solids with regular faces | each kind of face is a flat problem; the client finds how many pieces each holds (`gpu_faces.rs`) |
| surface, with folds | no | the CPU's search, started from the packing without folds |
| boundary | no | the CPU's search |

As with Flat, the GPU only proposes: the kind's own search or its validator, in double precision, polishes and checks what comes out, and the entry names that search as its method. With `--gpu-only`, problems of the last two rows and of solids with irregular faces are passed over.

[CALC] From nothing, the GPU alone (one or two lanes) against 15 threads of the CPU, on problems chosen at random or by hand, one seed each, 2026-12-24 and 25:

| Kind | Seconds, GPU / CPU | Better | Level | Worse | Differences |
|---|---:|---:|---:|---:|---|
| balls, in 3 to 10 dimensions | 5 / 20 | 4 | 9 | 3 | -0.8% to +0.001% |
| polyhedra, solids in a ball | 15 / 30 | 9 | 1 | 2 | -11.7% to +0.04% |
| polytopes, in 4 to 9 dimensions | 30 / 30 | 6 | 0 | 2 | -8.6% to +1.3% |
| curved | 12 / 24 | 6 | 2 | 0 | -19.3% to 0 |
| sphere | 10 / 20 | 6 | 1 | 0 | -18.8% to 0 |
| torus, up to 60 pieces | 10 / 20 | 3 | 5 | 0 | -9.9% to 0 |
| torus, 60 to 500 pieces, with neighbour lists | 10 / 20 | 8 | 0 | 0 | -80% to -7% |
| surface without folds, Platonic | 10 / 20 | 0 | 5 | 0 | 0 |
| surface without folds, other solids | 12 / 20 | 5 | 0 | 0 | -13.7% to -1.7% |

Results are "level" within 1e-8 relative. Polytopes in 7 dimensions and more take seconds a batch and need a minute or more.

## What an entry records

A packing found by the GPU and finished by `polish` is submitted as `polish` with that polish's seed and budget. As with every job that starts from a packing, the entry does not say where the start came from, so it cannot be replayed from its provenance alone.

## Measurements

[CALC] All on a Ryzen 7 5700X3D (8 cores, 16 threads) and a Radeon RX 6800, 2026-12-23.

**Speed of the runs alone.** Full-length `harden` runs per second, without `harden`'s scoring every 32 steps on either side (`cargo run --release -p polypack-gpu --example batch -- N M P 5`):

| N/M/P | CPU, 16 threads | GPU | Times |
|---|---:|---:|---:|
| 4/4/11 | 351 | 41,725 | 119 |
| 3/6/20 | 189 | 21,518 | 114 |
| 5/5/30 | 125 | 16,755 | 134 |
| 4/4/37 | 99 | 11,636 | 118 |
| 0/4/50 | 184 | 21,895 | 119 |
| 7/0/50 | 80 | 10,249 | 127 |
| 0/0/281 | 36 | 1,190 | 33 |
| 4/4/281 | 17 | 941 | 56 |
| 55/75/281 | 7.2 | 946 | 131 |

The scores of the runs are distributed alike on both: the medians of the first six problems differ by 0.02% at most, but for 3/6/20 (0.5%). Part of the gain on many-sided pieces is a better algorithm, not the GPU: the shader finds the nearest features of two pieces in constant time, the CPU's code by trying every pair.

**Speed of the search.** The gain of the whole engine is much smaller, because `harden` is one of its methods, and the others, which refine the best, stay on the CPU. One problem at a time on all cores (15 lanes on the CPU alone, 14 beside the GPU), one seed each, so a hint rather than a measurement. Three problems of middling size, 8 s with the GPU against 80 s without:

| N/M/P | GPU, 8 s | CPU, 80 s | The GPU's search reached the CPU's score after |
|---|---:|---:|---:|
| 4/4/37 | 6.598623 | 6.598625 | 1.6 s |
| 3/6/20 | 1.975972 | 1.976491 | 2.3 s |
| 7/0/50 | 17.023066 | 17.025083 | 1.4 s |

Problems drawn at random as the client draws them, 12.5 s with the GPU against 12.5 s and 150 s without (50 s and 10 minutes for each of four problems searched at once):

| N/M/P | GPU, 12.5 s | CPU, 12.5 s | CPU, 150 s | GPU against CPU, 150 s |
|---|---:|---:|---:|---:|
| 15/30/459 | 11.523239 | 11.571692 | 11.529598 | -0.055% |
| 17/42/258 | 7.066865 | 7.085107 | 7.083721 | -0.238% |
| 55/75/281 | 13.442051 | 13.453671 | 13.450923 | -0.066% |
| 58/32/2 | 3.625293 | 3.625293 | 3.625293 | 0 |
| 67/84/441 | 18.169925 | 18.201046 | 18.165381 | +0.025% |
| 78/81/285 | 17.732335 | 17.749319 | not run | |
| 95/100/252 | 16.468506 | 16.478914 | 16.465739 | +0.017% |
| 98/100/301 | 18.492720 | 18.499214 | 18.492503 | +0.001% |

In a twelfth of the time the search with the GPU ends about where the CPU's does: better on 3 of 7, worse on 3 by at most 0.025%, the same on 1.

**In use.** [CALC] Two clients side by side against the public site for 30 minutes on 2026-12-23, each drawing its own problems at random and starting from the leader's packing: one with `--gpu-only --cores 4 --minutes-per-problem 1`, one on the CPU alone with `--cores 14` and the default 10 minutes. The first searched 143 problems and took the lead in 134, for 13 minutes of CPU time; the second searched 16 and took the lead in 15, for 6.9 hours of it. The time limits differ, and most leaders had seen little search, so this measures how fast new leads are found, not how good the packings are.

**Time per problem.** [CALC] The GPU alone (`--gpu-only`), four problems at once, on problems drawn at random from the public site and started from their leaders' packings, 2026-12-23 and 24, before `gpu-shake`:

| Limit | Problems | Took the lead | Leads per hour |
|---|---:|---:|---:|
| 8 s (dry run) | 170 | 73% | 1,860 |
| 15 s (dry run) | 87 | 90% | 1,165 |
| 15 s | 530 | 85% | 1,165 |
| 15 s | 3,624 | 90% | 1,219 |
| 36 s | 2,607 | 88% | 437 |

A batch of a problem of 250 pieces takes about half a second there, so 15 s for each of four problems are about seven batches. With the measured times, about five batches each, dry runs of 170 s took the lead in 97, 94 and 93% of the problems with 2, 4 and 8 of them at once, which is 1,376, 1,705 and 1,673 leads an hour. This holds while most leaders have seen little search. Up to 20 pieces the lead was taken in 24 to 40% of the problems only, and a problem without a leader needs longer: from nothing, 250 pieces and more took 16 to 32 s of the whole GPU to end within 1% of the best found.

**What `gpu-shake` adds.** [CALC] The same 40 problems for both versions, 2026-12-24, one at a time with `--gpu-only`; 4 s alone is about 15 s with four at once. The gain is on the packing started from, in the mean:

| Started from | Time | Without | With | With it better / worse |
|---|---:|---:|---:|---:|
| the site's leaders | 4 s | 0.381% | 0.411% | 31 / 5 |
| the site's leaders | 9 s | 0.415% | 0.455% | 30 / 5 |
| packings a GPU had improved before | 4 s | 0.007% (19 of 40) | 0.046% (36 of 40) | 36 / 0 |

**What was tried and left out.** [CALC] The ideas of the other methods as GPU runs, from packings `gpu-refine` had stopped improving, for the same GPU time on 28 problems of 20 to 440 pieces. Mean gain: `gpu-refine` 0.0035%, the moves alone 0.021%, the moves in the smaller container 0.025%, hard-particle Monte Carlo as in `asc` 0.0015%, softening from the circumscribed disk as in `morph` below 0.0001%. On 10 such problems the CPU's `asc`, `basin_hopping`, `shrink_repair` and `morph`, with 15 threads for 60 s each, found an improvement above 0.01% in 3.

## Tests

`cargo test --release -p polypack-gpu` compares the Flat shader with `harden`'s double-precision steps on 19 problems, without noise, where both must go the same way from the same start, and the other kinds' shaders with packings that are known exactly. Without a GPU it says so and passes; `POLYPACK_GPU=llvmpipe` runs it on Mesa's software renderer.
