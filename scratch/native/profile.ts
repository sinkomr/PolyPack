// Runs flat-2D methods on fixed time budgets; used with --cpu-prof to find hot kernels.
import { run } from "@polypack/solver";

const cells = (process.env.CELLS ?? "4,4,40;3,3,60;6,6,100;0,0,80;7,0,40")
  .split(";")
  .map((c) => c.split(",").map(Number));
const methods = (process.env.METHODS ?? "harden,shrink_repair,asc,basin_hopping").split(",");
const secs = Number(process.env.SECS ?? 3);
for (const [N, M, P] of cells)
  for (const method of methods) {
    const t = performance.now();
    const r = await run({ N, M, P }, { method, seed: 1, budget: { time_s: secs }, finalPolish: false });
    const ms = performance.now() - t;
    console.log(
      JSON.stringify({
        cell: [N, M, P],
        method,
        score: r.score,
        evals: r.evaluations,
        ms: Math.round(ms),
        evalsPerS: +((r.evaluations / ms) * 1000).toFixed(1),
      }),
    );
  }
