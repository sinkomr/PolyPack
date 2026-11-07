// Kernel benchmark and agreement check of the repair objective, per backend, on overlapping
// random states (pieces at 0.85 of the container area, so pairs and walls conflict).
//   node out/kbench.mjs   (BACKENDS=js,c-scalar,c-simd,rust,native  CELLS=...)
import { containerArea, pieceArea } from "@polypack/geometry";
import { Kernel } from "../../../packages/solver/src/methods/shrink_repair/kernel";
import { RepairState } from "./repair-compiled";

type AnyState = RepairState & Record<string, any>;
const settings = { globalSamples: 40, localSamples: 20, weightGrowth: 2, weightDecay: 0.9 };
const cells = (process.env.CELLS ?? "4,4,20;4,4,60;3,3,150;6,6,100;7,0,40;0,0,80;0,4,150")
  .split(";")
  .map((c) => c.split(",").map(Number));
const backends = (process.env.BACKENDS ?? "js,c-scalar,c-simd,rust,native").split(",");
const target = Number(process.env.MS ?? 300);

function rng(seed: number) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function makeState(backend: string, N: number, M: number, P: number, seed: number): AnyState {
  (globalThis as Record<string, unknown>).__SR_BACKEND = backend;
  const s = new RepairState({ N, M, P }, settings) as AnyState;
  const size = Math.sqrt((P * pieceArea(N)) / (0.85 * containerArea(M, 1)));
  s.setSize(size);
  const random = rng(seed);
  const poses = Array.from({ length: P }, () => {
    const p = { x: 0, y: 0, theta: 0 };
    s.sampleCentre(random, p);
    p.theta = N === 0 ? 0 : 2 * Math.PI * random();
    return p;
  });
  s.load(poses);
  // Non-uniform weights, as after some guided-local-search rounds.
  for (let k = 0; k < 3; k++) {
    s.evaluate();
    s.updateWeights();
  }
  return s;
}

function time(fn: () => void): number {
  for (let k = 0; k < 50; k++) fn();
  let reps = 1;
  for (;;) {
    const t = performance.now();
    for (let k = 0; k < reps; k++) fn();
    const ms = performance.now() - t;
    if (ms > target / 5) {
      const samples: number[] = [];
      for (let r = 0; r < 5; r++) {
        const t2 = performance.now();
        for (let k = 0; k < reps; k++) fn();
        samples.push(((performance.now() - t2) * 1e3) / reps);
      }
      samples.sort((a, b) => a - b);
      return samples[2];
    }
    reps *= 2;
  }
}

const bits = (a: number, b: number) => Object.is(a, b) || (a === b && a !== 0);
for (const [N, M, P] of cells) {
  // Agreement: 20 states x (evaluate with and without gradient, 200 piece losses and gradients).
  const mismatch: Record<string, number> = {};
  const maxRel: Record<string, number> = {};
  for (const b of backends.filter((x) => x !== "js")) {
    let bad = 0;
    let rel = 0;
    const note = (x: number, y: number) => {
      if (!bits(x, y)) {
        bad++;
        rel = Math.max(rel, Math.abs(x - y) / Math.max(1e-300, Math.abs(x), Math.abs(y)));
      }
    };
    for (let seed = 1; seed <= 20; seed++) {
      const js = makeState("js", N, M, P, seed);
      const cs = makeState(b, N, M, P, seed);
      const g1 = new Float64Array(3 * P);
      const g2 = new Float64Array(3 * P);
      note(js.evaluate(g1), cs.evaluate(g2));
      note(js.raw, cs.raw);
      note(js.maxDepth, cs.maxDepth);
      for (let k = 0; k < 3 * P; k++) note(g1[k], g2[k]);
      note(js.evaluate(), cs.evaluate());
      const random = rng(1000 + seed);
      for (let k = 0; k < 200; k++) {
        const i = Math.floor(random() * P);
        const pose = { x: 0, y: 0, theta: 0 };
        js.sampleCentre(random, pose);
        pose.theta = N === 0 ? 0 : 7 * random() - 1;
        js.kernel.normals(pose.theta, js.candidateAxes);
        cs.kernel.normals(pose.theta, cs.candidateAxes);
        note(js.pieceLoss(i, pose, js.candidateAxes, Infinity), cs.pieceLoss(i, pose, cs.candidateAxes, Infinity));
        note(js.pieceGradient(i, pose, js.candidateAxes), cs.pieceGradient(i, pose, cs.candidateAxes));
        for (let c = 0; c < 3; c++) note(js.pieceGrad[c], cs.pieceGrad[c]);
      }
      note(js.work, cs.work);
    }
    mismatch[b] = bad;
    maxRel[b] = rel;
  }

  // Timing, one state per backend.
  const rows: Record<string, Record<string, number>> = {};
  for (const b of backends) {
    const s = makeState(b, N, M, P, 7);
    const g = new Float64Array(3 * P);
    s.evaluate(g);
    const pairs = s.pairCount as number;
    const random = rng(99);
    const cands = Array.from({ length: 256 }, () => {
      const p = { x: 0, y: 0, theta: 0 };
      s.sampleCentre(random, p);
      p.theta = N === 0 ? 0 : 2 * Math.PI * random();
      return { i: Math.floor(random() * P), p };
    });
    let ci = 0;
    const row: Record<string, number> = { pairs };
    row.evalGrad = time(() => s.evaluate(g));
    row.evalOnly = time(() => s.evaluate());
    row.pieceLoss = time(() => {
      const c = cands[ci++ & 255];
      s.kernel.normals(c.p.theta, s.candidateAxes);
      s.pieceLoss(c.i, c.p, s.candidateAxes, Infinity);
    });
    // Per-pair boundary: the pair loop of evaluate(gradient) in JavaScript, with one call per pair.
    const kernel: Kernel = s.kernel;
    const be = s.backend;
    const I = s.pairI as Int32Array;
    const J = s.pairJ as Int32Array;
    const poses = s.poses;
    const axes = s.axes as Float64Array[];
    const f = s.fv as Float64Array;
    const pw = s.pairWeight as Float64Array;
    if (b === "js" || be?.pair) {
      row.perPairLoop = time(() => {
        g.fill(0);
        let value = 0;
        for (let k = 0; k < pairs; k++) {
          const i = I[k];
          const j = J[k];
          const a = poses[i];
          const q = poses[j];
          let d: number, ax: number, ay: number, at: number, bx: number, by: number, bt: number;
          if (be) {
            d = be.pair!(s.ctx, a.x, a.y, a.theta, axes[i].byteOffset, q.x, q.y, q.theta, axes[j].byteOffset);
            if (!(d > 0)) continue;
            ax = f[16]; ay = f[17]; at = f[18]; bx = f[19]; by = f[20]; bt = f[21];
          } else {
            d = kernel.depthGradient(a.x, a.y, a.theta, axes[i], q.x, q.y, q.theta, axes[j]);
            if (!(d > 0)) continue;
            ax = kernel.ax; ay = kernel.ay; at = kernel.at; bx = kernel.bx; by = kernel.by; bt = kernel.bt;
          }
          const w = pw[i * P + j];
          value += w * d * d;
          const h = 2 * w * d;
          g[3 * i] += h * ax; g[3 * i + 1] += h * ay; g[3 * i + 2] += h * at;
          g[3 * j] += h * bx; g[3 * j + 1] += h * by; g[3 * j + 2] += h * bt;
        }
        return value;
      });
    }
    rows[b] = row;
  }
  const base = rows.js;
  for (const b of backends) {
    const r = rows[b];
    const sp = (k: string) => (r[k] && base[k] ? +(base[k] / r[k]).toFixed(2) : null);
    console.log(
      JSON.stringify({
        cell: [N, M, P],
        backend: b,
        pairs: r.pairs,
        usEvalGrad: +r.evalGrad.toFixed(2),
        usEvalOnly: +r.evalOnly.toFixed(2),
        usPieceLoss: +r.pieceLoss.toFixed(3),
        usPerPairLoop: r.perPairLoop ? +r.perPairLoop.toFixed(2) : null,
        speedup: { evalGrad: sp("evalGrad"), evalOnly: sp("evalOnly"), pieceLoss: sp("pieceLoss"), perPairLoop: sp("perPairLoop") },
        mismatches: b === "js" ? null : mismatch[b],
        maxRelDiff: b === "js" ? null : maxRel[b],
      }),
    );
  }
}
