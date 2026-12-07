/**
 * Sanity check, not part of any proof: the constructed packings
 * (certificates/packings.json, written by checker 1 with --search) are
 * scored by the site's own floating-point geometry: `evaluate` (validity
 * and container size, with auto-orientation) and `strictVerify` (the shrink
 * test used for submissions that beat a published value).
 *
 * Run from the repository root:  npx tsx proofs/two-pieces/ts/site_check.ts
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { evaluate, strictVerify } from "../../../packages/geometry/src/index";

const here = dirname(fileURLToPath(import.meta.url));
const data = JSON.parse(readFileSync(join(here, "..", "certificates", "packings.json"), "utf8"));
let bad = 0;
for (const [name, rec] of Object.entries<any>(data)) {
  for (const pk of rec.packings) {
    const config = { N: rec.N, M: rec.M, P: 2, pieces: pk.pieces, container_phi: rec.container_phi };
    const ev = evaluate(config as any, { autoOrient: true });
    const sv = ev.container ? strictVerify(rec.N, pk.pieces, ev.container) : null;
    const s = Number(rec.s_star);
    const rel = ev.score === null ? NaN : (ev.score - s) / s;
    const line = {
      problem: name,
      packing: pk.name,
      valid: ev.valid,
      score: ev.score,
      s_star: s,
      relative_difference: rel,
      strictVerify: sv ? sv.ok : null,
      certifiedSize: sv ? sv.certifiedSize : null,
    };
    console.log(JSON.stringify(line));
    if (!ev.valid || !(Math.abs(rel) < 1e-12) || !(sv && sv.ok)) bad++;
  }
}
console.log(bad ? `SITE CHECK: ${bad} packing(s) not accepted` : "SITE CHECK: all packings valid, scores equal s* to 1e-12, shrink test passed");
