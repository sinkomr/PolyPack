/**
 * Negative tests for check.ts: each certificate passes as given, and fails after each of these
 * perturbations (so that a PASS is not vacuous):
 *   - the size lowered by 10^-9 (the pieces touch the walls, so some vertex leaves the container);
 *   - a touching piece moved by 10^-9 towards its neighbour (the two interiors overlap);
 *   - the claimed bound changed by 10^-9;
 *   - one piece turned by pi/4 (d = 2) or pi/6 (d = 3) where that changes the piece.
 *
 * Usage: npx tsx proofs/tight-bounds/check/selftest.ts CERT.json ...
 */
import { readFileSync } from "node:fs";
import { Cert, checkCertObject } from "./check";
import { Field, Rat } from "./quadratic";

function str(q: { a: Rat; b: Rat }): [string, string] {
  return [q.a.toString(), q.b.toString()];
}

let ok = true;
const expect = (label: string, got: boolean, want: boolean) => {
  const good = got === want;
  console.log(`  ${good ? "ok  " : "BAD "} ${label}: ${got ? "pass" : "fail"} (expected ${want ? "pass" : "fail"})`);
  ok &&= good;
};

for (const path of process.argv.slice(2)) {
  const base: Cert = JSON.parse(readFileSync(path, "utf8"));
  const F = new Field(base.field.sqrt);
  const eps = F.el(new Rat(1n, 1000000000n));
  const copy = (): Cert => JSON.parse(JSON.stringify(base));
  console.log(path);
  expect("as given", checkCertObject(copy(), path, true), true);

  const smaller = copy();
  smaller.size = str(F.parse(base.size).sub(eps));
  expect("size - 1e-9", checkCertObject(smaller, path, true), false);

  if (base.bound) {
    const b = copy();
    b.bound!.disk = str(F.parse(base.bound!.disk).add(eps));
    expect("bound disk + 1e-9", checkCertObject(b, path, true), false);
  }

  // move piece 0 towards piece 1 by 1e-9 in each coordinate direction that brings them closer
  if (base.pieces.length >= 2) {
    const m = copy();
    const x0 = F.parse(base.pieces[0].x);
    const y0 = F.parse(base.pieces[0].y);
    const x1 = F.parse(base.pieces[1].x);
    const y1 = F.parse(base.pieces[1].y);
    const sx = x1.cmp(x0);
    const sy = y1.cmp(y0);
    m.pieces[0].x = str(sx > 0 ? x0.add(eps) : sx < 0 ? x0.sub(eps) : x0);
    m.pieces[0].y = str(sy > 0 ? y0.add(eps) : sy < 0 ? y0.sub(eps) : y0);
    expect("piece 0 moved 1e-9 towards piece 1", checkCertObject(m, path, true), false);
  }

  if (base.problem.N > 0 && base.pieces[0].theta_over_pi !== undefined) {
    const t = copy();
    if (base.problem.N === 8 && base.field.sqrt === 2) {
      // Every exact turn of an octagon in Q(sqrt 2) is by a multiple of pi/4, a symmetry of the piece;
      // turn the container by pi/4 instead, which puts the pieces' corners against its walls.
      t.container.phi_over_pi = Rat.parse(base.container.phi_over_pi).add(new Rat(1n, 4n)).toString();
      expect("container turned by pi/4", checkCertObject(t, path, true), false);
    } else {
      const step = base.field.sqrt === 2 ? new Rat(1n, 4n) : new Rat(1n, 6n);
      t.pieces[0].theta_over_pi = Rat.parse(base.pieces[0].theta_over_pi!).add(step).toString();
      expect(`piece 0 turned by ${step} pi`, checkCertObject(t, path, true), false);
    }
  }
}
console.log(ok ? "selftest: all as expected" : "selftest: UNEXPECTED RESULT");
process.exit(ok ? 0 : 1);
