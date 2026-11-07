// End-to-end: shrink_repair on fixed evaluation budgets, every backend in one process, the
// backends interleaved round by round so that load from other processes falls on all of them.
// Reports wall and process CPU time medians, and a hash of the best packing (equal hashes across
// backends mean bitwise-equal trajectories).
import { createHash } from "node:crypto";
import { run } from "@polypack/solver";

const cells = (process.env.CELLS ?? "4,4,40;3,3,60;6,6,100;0,0,80;7,0,40;0,4,150")
  .split(";")
  .map((c) => c.split(",").map(Number));
const evals = Number(process.env.EVALS ?? 150);
const reps = Number(process.env.REPS ?? 5);
const method = process.env.METHOD ?? "shrink_repair";
const backends = (process.env.BACKENDS ?? "js,c-scalar,c-simd,rust,native").split(",");
const median = (a: number[]) => [...a].sort((x, y) => x - y)[a.length >> 1];
for (const [N, M, P] of cells) {
  const wall: Record<string, number[]> = {};
  const cpu: Record<string, number[]> = {};
  const info: Record<string, Record<string, unknown>> = {};
  for (let rep = 0; rep < reps; rep++) {
    // rotate the order each round
    for (let k = 0; k < backends.length; k++) {
      const b = backends[(k + rep) % backends.length];
      (globalThis as Record<string, unknown>).__SR_BACKEND = b;
      const c0 = process.cpuUsage();
      const t = performance.now();
      const r = await run({ N, M, P }, { method, seed: 1, budget: { evals, time_s: 300 }, finalPolish: false });
      const ms = performance.now() - t;
      const c = process.cpuUsage(c0);
      (wall[b] ??= []).push(ms);
      (cpu[b] ??= []).push((c.user + c.system) / 1000);
      const hash = createHash("sha256").update(JSON.stringify(r.best?.pieces ?? null)).digest("hex").slice(0, 12);
      info[b] = { score: r.score, evals: r.evaluations, hash };
    }
  }
  const js = { wall: median(wall.js), cpu: median(cpu.js) };
  for (const b of backends) {
    const w = median(wall[b]);
    const c = median(cpu[b]);
    console.log(
      JSON.stringify({
        cell: [N, M, P],
        backend: b,
        ...info[b],
        sameAsJs: info[b].hash === info.js.hash,
        wallMs: Math.round(w),
        cpuMs: Math.round(c),
        speedupWall: +(js.wall / w).toFixed(2),
        speedupCpu: +(js.cpu / c).toFixed(2),
      }),
    );
  }
}
