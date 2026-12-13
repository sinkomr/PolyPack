/**
 * Checker B for docs/proofs/disks-two.md (written independently of checker A, proofs/disks/python).
 *
 *   npx tsx proofs/disks/ts/check-two.ts
 *
 * For M = 3..MAX_M, in the site's frame (container centred at 0, horizontal bottom edge), with
 * g = 2 cos(2 pi / 4M) and every quantity an element of Q(g):
 *   s2 = T + iD, T = tan(pi/M) = sp / cp, iD = 1/D_M = sp (M even) or 2 sin(pi/(2M)) (M odd);
 *   the inner polygon Q has side s2 - T = iD (Lemma 3), so circumradius RQ = iD / (2 sp);
 *   the container has inradius rc = s2 / (2T) = (sp + iD cp) / (2 sp);
 *   the centres are RQ u_0 and RQ u_m (m = floor(M/2)), u_j the unit vector at angle
 *   theta_j = -pi/2 + pi/M + 2 pi j/M; the outward wall normals are n_w at angle -pi/2 + 2 pi w/M.
 * Conditions, multiplied by the positive number 2 sp (resp. 4 sp^2):
 *   distance:  iD^2 |u_0 - u_m|^2 - 4 sp^2 = 0;
 *   wall w:    iD (u_j . n_w - cp) <= 0   (from RQ u_j . n_w + 1/2 <= rc).
 * Each condition is decided twice: exactly in TypeScript (Q(g) arithmetic, zero test by reduction
 * modulo Psi_N, signs by interval enclosure), and by z3 on the same expression written as an
 * unreduced term in g, so that z3 must use Psi_N(g) = 0 itself (file proofs/disks/z3/two-M<M>.smt2,
 * one query per condition, every answer unsat).
 * Interval arithmetic also checks Lemma 4's chord inequality and prints s2(M).
 * The circle (problem 0/0/2): the centres (-1/2, 0), (1/2, 0) in the disc of radius 1 about 0 are
 * checked with BigInt rationals (|c1 - c2|^2 = 1 and |c|^2 <= 1/4, i.e. |c| + 1/2 <= 1).
 */

import { cosTurn, sinTurn } from "./num.ts";
import { Gen, Rat, E, pscale } from "./poly.ts";
import { runZ3Batch, type Query } from "./z3run.ts";

const MAX_M = 24;
let failures = 0;
function check(ok: boolean, msg: string) {
  if (!ok) {
    failures++;
    console.log("FAIL:", msg);
  }
}

function twoDisks(M: number): string {
  const N = 4 * M;
  const G = new Gen(N);
  const defs: string[] = [];
  const sp = E.leaf(G, G.sin(1, 2 * M)).named("sp", defs);
  const cp = E.leaf(G, G.cos(1, 2 * M)).named("cp", defs);
  const iD = (M % 2 === 0 ? sp : E.leaf(G, pscale(G.sin(1, 4 * M), new Rat(2n)))).named("iD", defs);
  check(G.sign(sp.p) > 0 && G.sign(cp.p) > 0, `M=${M}: sin and cos of pi/M are positive`);
  const m = Math.floor(M / 2);
  const ux = (j: number) => E.leaf(G, G.cos(4 * j + 2 - M, 4 * M));
  const uy = (j: number) => E.leaf(G, G.sin(4 * j + 2 - M, 4 * M));
  const conds: { e: E; rel: "=" | "<="; what: string }[] = [];
  const dx = ux(0).sub(ux(m)),
    dy = uy(0).sub(uy(m));
  const dist2 = dx.mul(dx).add(dy.mul(dy));
  conds.push({ e: iD.mul(iD).mul(dist2).sub(E.num(G, 4).mul(sp).mul(sp)), rel: "=", what: "centres at distance 1" });
  for (const j of [0, m])
    for (let w = 0; w < M; w++) {
      const dot = ux(j).mul(E.leaf(G, G.cos(4 * w - M, 4 * M))).add(uy(j).mul(E.leaf(G, G.sin(4 * w - M, 4 * M))));
      conds.push({ e: iD.mul(dot.sub(cp)), rel: "<=", what: `centre ${j === 0 ? 0 : 1} inside wall ${w}` });
    }
  let touching = 0;
  const queries: Query[] = [];
  conds.forEach((c) => {
    const sg = G.sign(c.e.p);
    check(c.rel === "=" ? sg === 0 : sg <= 0, `M=${M}: ${c.what} (exact)`);
    if (c.rel === "<=" && sg === 0) touching++;
    queries.push({ assert: `(not (${c.rel} ${c.e.s} 0))`, comment: c.what });
  });
  const answers = runZ3Batch(`two-M${String(M).padStart(2, "0")}`, [...G.header(), ...defs], queries, [
    `Two disks in the regular ${M}-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).`,
    `g = 2 cos(2 pi / ${N}); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.`,
  ]);
  answers.forEach((a, i) => check(a === "unsat", `M=${M}: z3 answered ${a} for ${conds[i].what}`));
  check(touching >= 4, `M=${M}: the disks touch ${touching} walls, expected at least 2 each`);
  // Lemma 4: chord_j = sin(pi j/M)/sin(pi/M) is largest at j = floor(M/2), strictly below it for j < m
  const sj = (j: number) => sinTurn(j, 2 * M);
  for (let j = 1; j < m; j++) check(sj(j).H < sj(m).L, `M=${M}: chord ${j} not below chord ${m}`);
  const tan = sinTurn(1, 2 * M).div(cosTurn(1, 2 * M));
  const s2 = tan.add(M % 2 === 0 ? sinTurn(1, 2 * M) : sinTurn(1, 4 * M).scale(2n));
  return `${s2.decimal(30)}  ${conds.length} conditions, exact and z3 (unsat); walls touched: ${touching}`;
}

function circle(): string {
  // Disc container of diameter 2 (radius 1, centre 0); disks of radius 1/2 centred at (-1/2, 0), (1/2, 0).
  const half = new Rat(1n, 2n);
  const c1 = [half.mul(new Rat(-1n)), new Rat(0n)],
    c2 = [half, new Rat(0n)];
  const dx = c2[0].sub(c1[0]),
    dy = c2[1].sub(c1[1]);
  check(dx.mul(dx).add(dy.mul(dy)).sub(new Rat(1n)).isZero(), "circle: centre distance is not 1");
  for (const c of [c1, c2]) {
    // B(c, 1/2) lies in B(0, 1) iff |c| <= 1/2 iff |c|^2 <= 1/4 (both sides nonnegative)
    const slack = new Rat(1n, 4n).sub(c[0].mul(c[0]).add(c[1].mul(c[1])));
    check(slack.n >= 0n, "circle: a disk leaves the container");
  }
  return "diameter 2: centres (-1/2, 0), (1/2, 0) at distance 1, both disks inside (BigInt rationals)";
}

console.log(`circle  ${circle()}`);
console.log("  M  s2(M)");
for (let M = 3; M <= MAX_M; M++) console.log(`${String(M).padStart(3)}  ${twoDisks(M)}`);
if (failures) {
  console.log(`${failures} FAILURES`);
  process.exit(1);
}
console.log(`all checks passed for M = 3..${MAX_M} and the circle`);
