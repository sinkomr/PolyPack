/**
 * Floating-point cross-check of the family packings with the site's own geometry (not part of any
 * proof). Reads the packings written by `families.py --poses FILE` (polygon centres cot(pi/N) c_i,
 * angles from condition (a)), scores each with `evaluate` at container angle 0 and with auto-orientation,
 * runs `strictVerify` (the shrink test), and compares the score with cot(pi/N) D.
 *
 * Usage: npx tsx proofs/tight-bounds/families/site_check.ts POSES.json
 */
import { readFileSync } from "node:fs";
import { evaluate, strictVerify } from "../../../packages/geometry/src/index";

interface Packing {
  family: string;
  N: number;
  M: number;
  P: number;
  size: number;
  pieces: { x: number; y: number; theta: number }[];
}

const list: Packing[] = JSON.parse(readFileSync(process.argv[2], "utf8"));
let bad = 0;
let worst = 0;
for (const p of list) {
  const ev = evaluate({ N: p.N, M: p.M, P: p.P, pieces: p.pieces, container_phi: 0 });
  const rel = ev.score === null ? Infinity : (ev.score - p.size) / p.size;
  const sv = ev.container ? strictVerify(p.N, p.pieces, ev.container) : { ok: false };
  worst = Math.max(worst, Math.abs(rel));
  if (!ev.valid || Math.abs(rel) > 1e-12 || !sv.ok) {
    bad++;
    console.log(`PROBLEM ${p.family} N=${p.N}: valid=${ev.valid} rel=${rel} strict=${sv.ok} ${ev.reasons.join("; ")}`);
  }
}
console.log(`${list.length} packings: ${list.length - bad} valid with score cot(pi/N) D (largest relative difference ${worst.toExponential(2)}), ${bad} problems`);
process.exit(bad ? 1 : 0);
