// shrink_repair in W worker_threads at once (as Pack@Home's pool runs jobs), each on the same
// cell and evaluation budget with its own seed; prints the median job time and aggregate rate.
import { Worker, isMainThread, parentPort, workerData } from "node:worker_threads";
import { fileURLToPath } from "node:url";
import { run } from "@polypack/solver";

if (isMainThread) {
  const [N, M, P] = (process.env.CELL ?? "4,4,40").split(",").map(Number);
  const evals = Number(process.env.EVALS ?? 150);
  const W = Number(process.env.W ?? 8);
  const t0 = performance.now();
  const results = await Promise.all(
    Array.from(
      { length: W },
      (_, k) =>
        new Promise<{ ms: number; evals: number }>((resolve, reject) => {
          const w = new Worker(fileURLToPath(import.meta.url), {
            workerData: { N, M, P, evals, seed: k + 1, backend: process.env.SR_BACKEND ?? "js" },
          });
          w.once("message", resolve);
          w.once("error", reject);
        }),
    ),
  );
  const wall = performance.now() - t0;
  const ms = results.map((r) => r.ms).sort((a, b) => a - b);
  const total = results.reduce((s, r) => s + r.evals, 0);
  console.log(
    JSON.stringify({
      backend: process.env.SR_BACKEND ?? "js",
      cell: [N, M, P],
      W,
      jobMsMedian: Math.round(ms[ms.length >> 1]),
      wallMs: Math.round(wall),
      evalsPerS: +((total / wall) * 1000).toFixed(1),
    }),
  );
} else {
  const { N, M, P, evals, seed, backend } = workerData;
  (globalThis as Record<string, unknown>).__SR_BACKEND = backend;
  const t = performance.now();
  const r = await run({ N, M, P }, { method: "shrink_repair", seed, budget: { evals, time_s: 300 }, finalPolish: false });
  parentPort!.postMessage({ ms: performance.now() - t, evals: r.evaluations });
}
