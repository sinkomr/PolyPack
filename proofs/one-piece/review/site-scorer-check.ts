/**
 * Floating-point cross-check with PolyPack's own geometry code (guidance only):
 * feed the PolyPack pose of each claimed optimum (review_results.json, computed by
 * review_check.py) to packages/geometry's enclose() at container_phi = 0, and
 * compare the score it gives with the claimed exact value.
 *
 * Usage: npx tsx proofs/one-piece/review/site-scorer-check.ts
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { enclose } from "../../../packages/geometry/src/index";

const HERE = dirname(fileURLToPath(import.meta.url));
const res = JSON.parse(readFileSync(join(HERE, "review_results.json"), "utf8")) as Record<
  string,
  { lo: string; x: number; y: number; theta: number }
>;
let worst = 0;
for (const [key, r] of Object.entries(res)) {
  const [N, M] = key.split("/").map(Number);
  const c = enclose(N, [{ x: r.x, y: r.y, theta: r.theta }], M, 0);
  const claimed = Number(r.lo);
  const d = c.size - claimed;
  worst = Math.max(worst, Math.abs(d));
  console.log(`${key}: site scorer ${c.size.toPrecision(17)} at centre (${c.cx.toExponential(2)}, ${c.cy.toExponential(2)}); claimed ${claimed.toPrecision(17)}; diff ${d.toExponential(2)}`);
}
console.log(`largest |diff| ${worst.toExponential(2)}`);
