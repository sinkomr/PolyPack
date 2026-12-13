/**
 * Floating-point cross-check with the site's own geometry (not part of any proof): each certificate's
 * packing, rounded to doubles, is scored by `evaluate` (the single scoring routine of client and
 * server) and checked by `strictVerify` (the shrink test for submissions that beat a record) and
 * `findOverlaps`-style separations via `pieceSeparation`.
 *
 * Usage: npx tsx proofs/tight-bounds/check/site_eval.ts CERT.json ...
 */
import { readFileSync } from "node:fs";
import { evaluate, pieceSeparation, strictVerify } from "../../../packages/geometry/src/index";

const val = (x: [string, string], d: number): number => {
  const r = (s: string) => {
    const [n, q] = s.split("/");
    return Number(n) / (q ? Number(q) : 1);
  };
  return r(x[0]) + r(x[1]) * Math.sqrt(d);
};

let ok = true;
for (const path of process.argv.slice(2)) {
  const c = JSON.parse(readFileSync(path, "utf8"));
  const d = c.field.sqrt;
  const { N, M, P } = c.problem;
  const pieces = c.pieces.map((p: { x: [string, string]; y: [string, string]; theta_over_pi?: string }) => ({
    x: val(p.x, d),
    y: val(p.y, d),
    theta: p.theta_over_pi ? (() => { const [n, q] = p.theta_over_pi!.split("/"); return (Number(n) / (q ? Number(q) : 1)) * Math.PI; })() : 0,
  }));
  const phi = (() => { const [n, q] = c.container.phi_over_pi.split("/"); return (Number(n) / (q ? Number(q) : 1)) * Math.PI; })();
  const size = val(c.size, d);
  const ev = evaluate({ N, M, P, pieces, container_phi: phi });
  const rel = ev.score === null ? NaN : (ev.score - size) / size;
  const sv = ev.container ? strictVerify(N, pieces, ev.container) : null;
  let minSep = Infinity;
  for (let i = 0; i < P; i++) for (let j = i + 1; j < P; j++) minSep = Math.min(minSep, pieceSeparation(N, pieces[i], pieces[j]).sep);
  const good = ev.valid && Math.abs(rel) < 1e-12 && !!sv?.ok;
  ok &&= good;
  console.log(
    `${path}: evaluate valid=${ev.valid} score=${ev.score} (exact ${size}, relative ${rel.toExponential(2)}); ` +
      `strictVerify ok=${sv?.ok}; smallest pair separation ${minSep.toExponential(2)}  ${good ? "OK" : "PROBLEM"}`,
  );
}
process.exit(ok ? 0 : 1);
