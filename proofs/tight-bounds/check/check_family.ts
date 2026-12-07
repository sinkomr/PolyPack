/**
 * Exact check of the family packings of Theorems 3 and 6 (docs/proofs/tight-bounds.md, Section 7).
 *
 * Usage: npx tsx proofs/tight-bounds/check/check_family.ts CERTS.json
 *
 * CERTS.json is written by `families.py --certificates CERTS.json`: one certificate in the format of
 * check.ts for (i) every disk configuration of the page (N = 0, container side D) and (ii) every polygon
 * packing that Lemma 6 builds from it whose vertices are exact in the configuration's quadratic field
 * (N = 6 and 12 in Q(sqrt 3), N = 8 in Q(sqrt 2), by Lemma V). For each certificate this script runs
 * check.ts's exact checker (containment, disjoint interiors, and cot(pi/N) D = side for N > 0) and two
 * negative tests that must fail: the side lowered by 10^-9, and the closest pair of pieces brought
 * closer by moving one of them by 10^-9 times the difference of the centres.
 *
 * Point (ii) checks the polygon packings exactly without using the proof of Lemma 6; point (i) is a
 * second exact check of the disk configurations, independent of families.py's own checks.
 */
import { readFileSync } from "node:fs";
import { Cert, checkCertObject } from "./check";
import { Field, Q, Rat, dot, sub } from "./quadratic";

interface Entry {
  family: string;
  group: string;
  N: number;
  M: number;
  P: number;
  cert: Cert;
}

const str = (q: Q): [string, string] => [q.a.toString(), q.b.toString()];

const list: Entry[] = JSON.parse(readFileSync(process.argv[2], "utf8"));
let bad = 0;
let polys = 0;
let disks = 0;
for (const e of list) {
  const c = e.cert;
  const F = new Field(c.field.sqrt);
  const eps = F.el(new Rat(1n, 1000000000n));
  const label = `${e.family} N=${e.N} M=${e.M} P=${e.P}`;
  const copy = (): Cert => JSON.parse(JSON.stringify(c));

  const pass = checkCertObject(copy(), label, true);

  const smaller = copy();
  smaller.size = str(F.parse(c.size).sub(eps));
  const failSmaller = !checkCertObject(smaller, label, true);

  // closest pair (i, j): move piece i by eps (c_j - c_i)
  const cs = c.pieces.map((p) => ({ x: F.parse(p.x), y: F.parse(p.y) }));
  let best: [number, number] | null = null;
  let bestD: Q | null = null;
  for (let i = 0; i < cs.length; i++)
    for (let j = i + 1; j < cs.length; j++) {
      const dv = sub(cs[j], cs[i]);
      const d2 = dot(dv, dv);
      if (bestD === null || d2.cmp(bestD) < 0) {
        bestD = d2;
        best = [i, j];
      }
    }
  let failMoved = true;
  if (best) {
    const [i, j] = best;
    const dv = sub(cs[j], cs[i]);
    const moved = copy();
    moved.pieces[i].x = str(cs[i].x.add(dv.x.mul(eps)));
    moved.pieces[i].y = str(cs[i].y.add(dv.y.mul(eps)));
    failMoved = !checkCertObject(moved, label, true);
  }
  const ok = pass && failSmaller && failMoved;
  if (!ok) bad++;
  if (e.N === 0) disks++;
  else polys++;
  console.log(
    `${ok ? "ok  " : "BAD "} ${label} in Q(sqrt ${c.field.sqrt}): ${pass ? "PASS" : "FAIL"}; side - 1e-9 ${failSmaller ? "rejected" : "ACCEPTED"}; closest pair moved ${failMoved ? "rejected" : "ACCEPTED"}`,
  );
}
console.log(
  `${list.length} certificates (${disks} disk configurations, ${polys} polygon packings): ${list.length - bad} as expected, ${bad} not`,
);
process.exit(bad ? 1 : 0);
