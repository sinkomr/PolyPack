/**
 * Checker B for docs/proofs/disks-three.md (written independently of checker A, proofs/disks/python).
 *
 *   npx tsx proofs/disks/ts/check-three.ts          (M = 4, 5, 7, 8, 10, 11, ..., 20: Theorem 1)
 *   npx tsx proofs/disks/ts/check-three.ts 7        (one M)
 *
 * Frame: the site's frame for the unit-side M-gon K: vertex w_j at angle -pi/2 + pi/M + 2 pi j/M,
 * circumradius 1/(2 sin(pi/M)); edge e_j = [w_j, w_{j+1}] with unit direction t_j. The half edge of
 * Lemma 8 is the right half of the bottom edge: p = (x, -r), 0 <= x <= 1/2 (r the inradius), so
 * x = 1/2 is the vertex w_0. Exact numbers live in Q(g), g = 2 cos(2 pi / N), N = lcm(4M, 12)
 * (poly.ts); interval numbers on the grid 2^-160 (num.ts).
 *
 * It checks, for each M:
 *  1. d = sin(k pi/M) sin((k+1) pi/M) / (sin(pi/M) sin((2k+1) pi/M - pi/3)), k = floor(M/3), d > 1.
 *  2. The packing: with Q the inner polygon of side 1/d (container side s3 = tan(pi/M) + 1/d), the
 *     centres A = vertex 0 of Q, A + e(theta_0 + 150 deg), A + e(theta_0 + 210 deg) (pairwise distance
 *     1 by construction) give disks inside the container: every condition exact in Q(g) and by z3.
 *  3. Lemma 8, by its own enumeration of tight points: the M equilateral triangles of side d with a
 *     vertex at a vertex of K, apex axis through the centre (images of the triangle of item 2 under
 *     the symmetries of K), and every vertex of such a triangle that lies on the half edge. For each
 *     such point p and the other two vertices q, q', every edge containing q (resp. q') gives a branch
 *     (j, s): q = w_j + nu t_j with nu = b_j(x) + s sqrt(b_j(x)^2 - c_j(x)), where
 *     b_j(x) = (p - w_j).t_j and c_j(x) = |p - w_j|^2 - d^2. A local lemma (exact facts at the tight
 *     point, decided in Q(g) and by z3, plus interval signs of derivatives) covers a small interval
 *     around each tight point; bisection with interval arithmetic covers everything else, for every
 *     pair of branches.
 *  4. Controls: bisection must fail through a tight point and with d^2 lowered by 1e-6 (relative).
 */

import { I, sinTurn, P as PREC } from "./num.ts";
import { Gen, Rat, E } from "./poly.ts";
import { runZ3Batch, type Query } from "./z3run.ts";

let failures = 0;
function check(ok: boolean, msg: string): boolean {
  if (!ok) {
    failures++;
    console.log("FAIL:", msg);
  }
  return ok;
}

const ONE = 1n << PREC;
/** z3 re-decides the exact facts when g's polynomial has at most this degree (M <= 14); above it z3 is slow. */
const Z3_MAX_DEGREE = 24;
type V = [E, E];
type VI = [I, I];

function gcdn(a: number, b: number): number {
  while (b) [a, b] = [b, a % b];
  return a;
}

class Setup {
  M: number;
  k: number;
  N: number;
  G: Gen;
  defs: string[] = []; // define-fun lines for z3
  w: V[] = [];
  t: V[] = [];
  r: E;
  d: E;
  d2: E;
  sp: E;
  cp: E;
  wI: VI[] = [];
  tI: VI[] = [];
  rI: I;
  d2I: I;
  queries: Query[] = [];

  constructor(M: number) {
    this.M = M;
    this.k = Math.floor(M / 3);
    this.N = (4 * M * 12) / gcdn(4 * M, 12);
    const G = (this.G = new Gen(this.N));
    const D = this.defs;
    this.sp = E.leaf(G, G.sin(1, 2 * M)).named("sp", D);
    this.cp = E.leaf(G, G.cos(1, 2 * M)).named("cp", D);
    const R = this.inv(E.num(G, 2).mul(this.sp), "R", "R = 1/(2 sin(pi/M)), the circumradius");
    for (let j = 0; j < M; j++) {
      const x = R.mul(E.leaf(G, G.cos(4 * j + 2 - M, 4 * M))).named(`wx${j}`, D);
      const y = R.mul(E.leaf(G, G.sin(4 * j + 2 - M, 4 * M))).named(`wy${j}`, D);
      this.w.push([x, y]);
    }
    for (let j = 0; j < M; j++) {
      const a = this.w[j],
        b = this.w[(j + 1) % M];
      this.t.push([b[0].sub(a[0]).named(`tx${j}`, D), b[1].sub(a[1]).named(`ty${j}`, D)]);
      this.exact(this.dot(this.t[j], this.t[j]).sub(E.num(G, 1)), "=", `edge ${j} has length 1`);
    }
    this.r = R.mul(this.cp).named("r", D);
    this.exact(this.w[0][1].add(this.r), "=", "vertex w_0 has y = -r");
    this.exact(this.w[0][0].mul(E.num(G, 2)).sub(E.num(G, 1)), "=", "vertex w_0 has x = 1/2");
    const k = this.k;
    const num = E.leaf(G, G.sin(k, 2 * M)).mul(E.leaf(G, G.sin(k + 1, 2 * M)));
    const den = this.sp.mul(E.leaf(G, G.sin(3 * (2 * k + 1) - M, 6 * M)));
    this.exact(den, ">", "denominator of d is positive");
    this.d = num.mul(this.inv(den, "invden", "inverse of the denominator of d")).named("d", D);
    this.d2 = this.d.mul(this.d).named("d2", D);
    this.exact(this.d.sub(E.num(G, 1)), ">", "d > 1");
    this.wI = this.w.map((v) => [G.eval(v[0].p), G.eval(v[1].p)] as VI);
    this.tI = this.t.map((v) => [G.eval(v[0].p), G.eval(v[1].p)] as VI);
    this.rI = G.eval(this.r.p);
    this.d2I = G.eval(this.d2.p);
    // the interval d also from trigonometry directly, as a cross-check of the field computation
    const dTrig = sinTurn(k, 2 * M).mul(sinTurn(k + 1, 2 * M)).div(sinTurn(1, 2 * M).mul(sinTurn(3 * (2 * k + 1) - M, 6 * M)));
    const dI = G.eval(this.d.p);
    check(!(dTrig.H < dI.L || dI.H < dTrig.L), `M=${M}: d from Q(g) and from trigonometry disagree`);
  }

  dot(a: V, b: V): E {
    return a[0].mul(b[0]).add(a[1].mul(b[1]));
  }
  cross(a: V, b: V): E {
    return a[0].mul(b[1]).sub(a[1].mul(b[0]));
  }
  sub(a: V, b: V): V {
    return [a[0].sub(b[0]), a[1].sub(b[1])];
  }
  add(a: V, b: V): V {
    return [a[0].add(b[0]), a[1].add(b[1])];
  }
  scale(a: V, s: E): V {
    return [a[0].mul(s), a[1].mul(s)];
  }
  e(u: number): V {
    return [E.leaf(this.G, this.G.cos(u, 12 * this.M)), E.leaf(this.G, this.G.sin(u, 12 * this.M))];
  }

  /**
   * The inverse of x as a new leaf of the z3 terms (the reduced polynomial computed here), together with
   * the fact x * inverse - 1 = 0 for z3 to confirm; the terms themselves contain no division.
   */
  inv(x: E, name: string, what: string): E {
    const y = E.leaf(this.G, this.G.inv(x.p)).named(name, this.defs);
    this.exact(x.mul(y).sub(E.num(this.G, 1)), "=", what);
    return y;
  }

  /** Decide a relation of an element of Q(g) with 0 exactly, and queue the unreduced term for z3. */
  exact(x: E, rel: "=" | ">" | "<" | ">=" | "<=", what: string): number {
    const sg = this.G.sign(x.p);
    const ok = rel === "=" ? sg === 0 : rel === ">" ? sg > 0 : rel === "<" ? sg < 0 : rel === ">=" ? sg >= 0 : sg <= 0;
    check(ok, `M=${this.M}: ${what} (exact)`);
    this.queries.push({ assert: `(not (${rel} ${x.s} 0))`, comment: what });
    return sg;
  }

  runZ3(): void {
    const deg = this.G.psi.length - 1;
    if (deg > Z3_MAX_DEGREE) {
      console.log(`  z3: skipped (g has degree ${deg} > ${Z3_MAX_DEGREE}; the ${this.queries.length} exact facts were decided in Q(g) above)`);
      return;
    }
    const ans = runZ3Batch(`three-M${this.M}`, [...this.G.header(), ...this.defs], this.queries, [
      `Three disks in the regular ${this.M}-gon (docs/proofs/disks-three.md): exact facts used by checker B.`,
      `g = 2 cos(2 pi / ${this.N}); every query is a fact, negated, as an unreduced term in g. Expected: unsat for all.`,
    ]);
    ans.forEach((a, i) => check(a === "unsat", `M=${this.M}: z3 answered ${a} for: ${this.queries[i].comment}`));
    console.log(`  z3: ${ans.length} exact facts, all unsat (proofs/disks/z3/three-M${this.M}.smt2)`);
  }
}

// ---------------------------------------------------------------------------------------------
// The packing (upper bound)
// ---------------------------------------------------------------------------------------------

function packing(S: Setup): void {
  const { G, M } = S;
  const D = S.defs;
  const T = S.sp.mul(S.inv(S.cp, "invcp", "inverse of cos(pi/M)")).named("T", D); // tan(pi/M)
  const t = S.inv(S.d, "tQ", "tQ = 1/d, the side of the inner polygon Q");
  const s3 = T.add(t).named("s3", D);
  const rc = s3.mul(S.inv(E.num(G, 2).mul(T), "inv2T", "inverse of 2 tan(pi/M)")).named("rc", D); // container inradius
  const RQ = t.mul(S.inv(E.num(G, 2).mul(S.sp), "inv2sp", "inverse of 2 sin(pi/M)")).named("RQ", D);
  // angles in units of 1/(12M) turn: theta_0 = 3(2 - M); +150 deg = +5M; +210 deg = +7M
  const th0 = 3 * (2 - M);
  const A = S.scale(S.e(th0), RQ);
  const X = S.add(A, S.e(th0 + 5 * M));
  const Y = S.add(A, S.e(th0 + 7 * M));
  const C = [A, X, Y];
  for (let i = 0; i < 3; i++)
    for (let j = i + 1; j < 3; j++) {
      const dv = S.sub(C[i], C[j]);
      S.exact(S.dot(dv, dv).sub(E.num(G, 1)), "=", `packing: centres ${i}, ${j} at distance 1`);
    }
  const touches = [0, 0, 0];
  C.forEach((c, i) => {
    for (let w = 0; w < M; w++) {
      const n = S.e(3 * (4 * w - M)); // -pi/2 + 2 pi w / M
      const slack = S.dot(c, n).add(E.num(G, new Rat(1n, 2n))).sub(rc);
      if (S.exact(slack, "<=", `packing: disk ${i} inside wall ${w}`) === 0) touches[i]++;
    }
  });
  const dec = (x: E) => G.eval(x.p).decimal(20);
  console.log(`  s3 = tan(pi/M) + 1/d = ${G.eval(s3.p).decimal(30)}`);
  C.forEach((c, i) => console.log(`    centre ${i}: (${dec(c[0])}, ${dec(c[1])}), touches ${touches[i]} wall(s)`));
  check(touches.every((x) => x >= 1), `M=${M}: every disk touches a wall`);
}

// ---------------------------------------------------------------------------------------------
// Lemma 8
// ---------------------------------------------------------------------------------------------

type Branch = [number, number]; // (edge j, sign s)

class Lemma {
  S: Setup;
  d2I: I;
  constructor(S: Setup, d2I?: I) {
    this.S = S;
    this.d2I = d2I ?? S.d2I;
  }

  /** nu interval, q interval, disc interval on x interval X; null if no point with nu in [0, 1]. */
  branch(br: Branch, X: I, clip = true): { nu: I; q: VI; disc: I; b: I; ex: I } | null {
    const [j, s] = br;
    const w = this.S.wI[j],
      t = this.S.tI[j];
    const ex = X.sub(w[0]);
    const ey = this.S.rI.neg().sub(w[1]);
    const b = ex.mul(t[0]).add(ey.mul(t[1]));
    const c = ex.sq().add(ey.sq()).sub(this.d2I);
    const disc = b.sq().sub(c);
    if (disc.H < 0n) return null;
    const root = disc.sqrt();
    let nu = s > 0 ? b.add(root) : b.sub(root);
    if (clip) {
      const m = nu.meet(new I(0n, ONE));
      if (!m) return null;
      nu = m;
    }
    return { nu, q: [w[0].add(nu.mul(t[0])), w[1].add(nu.mul(t[1]))], disc, b, ex };
  }

  h(a: Branch, b: Branch, X: I): I | null {
    const A = this.branch(a, X);
    if (!A) return null;
    const B = this.branch(b, X);
    if (!B) return null;
    return A.q[0].sub(B.q[0]).sq().add(A.q[1].sub(B.q[1]).sq());
  }

  /** derivatives (nu_a', nu_b', h') on X of the unclipped smooth branches. */
  deriv(a: Branch, b: Branch, X: I): { da: I; db: I; dh: I } {
    const parts = [a, b].map((br) => {
      const B = this.branch(br, X, false);
      if (!B || B.disc.L <= 0n) throw new Error("branch not smooth on the local interval");
      const t = this.S.tI[br[0]];
      // b' = t_x, c' = 2 ex, disc' = 2 b b' - c', nu' = b' + s disc' / (2 sqrt(disc))
      const dDisc = B.b.mul(t[0]).scale(2n).sub(B.ex.scale(2n));
      const corr = dDisc.div(B.disc.sqrt().scale(2n));
      const dnu = br[1] > 0 ? t[0].add(corr) : t[0].sub(corr);
      return { dnu, q: B.q, t };
    });
    const [pa, pb] = parts;
    const dh = pa.q[0]
      .sub(pb.q[0])
      .mul(pa.dnu.mul(pa.t[0]).sub(pb.dnu.mul(pb.t[0])))
      .add(pa.q[1].sub(pb.q[1]).mul(pa.dnu.mul(pa.t[1]).sub(pb.dnu.mul(pb.t[1]))))
      .scale(2n);
    return { da: parts[0].dnu, db: parts[1].dnu, dh };
  }

  bisect(a: Branch, b: Branch, lo: bigint, hi: bigint, maxDepth = 44): { ok: boolean; n: number; gap: I | null; at?: [bigint, bigint] } {
    const stack: [bigint, bigint, number][] = [[lo, hi, 0]];
    let n = 0;
    let gap: I | null = null;
    while (stack.length) {
      const [l0, l1, depth] = stack.pop()!;
      n++;
      const h = this.h(a, b, new I(l0, l1));
      if (!h) continue;
      if (h.H <= this.d2I.L) {
        const g = new I(this.d2I.L - h.H, this.d2I.L - h.H);
        if (!gap || g.L < gap.L) gap = g;
        continue;
      }
      if (depth >= maxDepth) return { ok: false, n, gap, at: [l0, l1] };
      const mid = (l0 + l1) >> 1n;
      stack.push([l0, mid, depth + 1], [mid, l1, depth + 1]);
    }
    return { ok: true, n, gap };
  }
}

interface Tight {
  x0: E;
  pair: [Branch, Branch];
  nu: [E, E];
}

/** Exact enumeration of the tight configurations on the half edge. */
function tightPoints(S: Setup): Tight[] {
  const { G, M } = S;
  const out: Tight[] = [];
  const half = new Rat(1n, 2n);
  for (let a = 0; a < M; a++) {
    const th = 3 * (4 * a + 2 - M); // angle of w_a in units of 1/(12M) turn
    const A = S.w[a];
    const X = S.add(A, S.scale(S.e(th + 5 * M), S.d));
    const Y = S.add(A, S.scale(S.e(th + 7 * M), S.d));
    const tri = [A, X, Y];
    for (let i = 0; i < 3; i++) {
      const p = tri[i];
      // on the half edge: y = -r and 0 <= x <= 1/2
      if (!G.isZero(p[1].add(S.r).p)) continue;
      if (G.sign(p[0].p) < 0 || G.sign(p[0].sub(E.num(G, half)).p) > 0) continue;
      S.exact(p[1].add(S.r), "=", `tight point: p = vertex ${i} of the triangle at w_${a} lies on the bottom edge`);
      const others = tri.filter((_, m) => m !== i);
      const qa = others[0],
        qb = others[1];
      const brA = edgeBranches(S, p, qa),
        brB = edgeBranches(S, p, qb);
      const d1 = S.sub(p, qa),
        d2 = S.sub(p, qb),
        d3 = S.sub(qa, qb);
      S.exact(S.dot(d1, d1).sub(S.d2), "=", `tight point: |p - q|^2 = d^2`);
      S.exact(S.dot(d2, d2).sub(S.d2), "=", `tight point: |p - q'|^2 = d^2`);
      S.exact(S.dot(d3, d3).sub(S.d2), "=", `tight point: |q - q'|^2 = d^2 (h = d^2 at the tight point)`);
      for (const [ba, nua] of brA) for (const [bb, nub] of brB) out.push({ x0: p[0], pair: [ba, bb], nu: [nua, nub] });
    }
  }
  return out;
}

/** The branches (edge, sign) through the point q of the boundary, seen from p, with q's parameter. */
function edgeBranches(S: Setup, p: V, q: V): [Branch, E][] {
  const { G, M } = S;
  const res: [Branch, E][] = [];
  for (let j = 0; j < M; j++) {
    const rel = S.sub(q, S.w[j]);
    const cr = S.cross(rel, S.t[j]);
    if (!G.isZero(cr.p)) continue;
    const nu = S.dot(rel, S.t[j]);
    if (G.sign(nu.p) < 0 || G.sign(nu.sub(E.num(G, 1)).p) > 0) continue;
    S.exact(cr, "=", `tight point: q on the line of edge ${j}`);
    S.exact(nu, ">=", `tight point: parameter of q on edge ${j} is >= 0`);
    S.exact(nu.sub(E.num(G, 1)), "<=", `tight point: parameter of q on edge ${j} is <= 1`);
    const bj = S.dot(S.sub(p, S.w[j]), S.t[j]);
    // q = w_j + nu t_j is the root nu = b_j + s sqrt(disc) with s = sign(nu - b_j)
    const diff = nu.sub(bj);
    const sg = G.sign(diff.p);
    S.exact(diff, sg > 0 ? ">" : "<", `tight point: branch sign on edge ${j} is ${sg}`);
    res.push([[j, sg], nu]);
  }
  return res;
}

function localLemma(L: Lemma, T: Tight, eps: bigint): [bigint, bigint, string] | null {
  const S = L.S;
  const x0 = S.G.eval(T.x0.p);
  const half = ONE / 2n;
  const atHalf = S.G.isZero(T.x0.sub(E.num(S.G, new Rat(1n, 2n))).p);
  const atZero = S.G.isZero(T.x0.p);
  let lo: bigint, hi: bigint;
  if (atHalf) {
    lo = half - eps;
    hi = half;
  } else if (atZero) {
    lo = 0n;
    hi = eps;
  } else {
    lo = x0.L - eps;
    hi = x0.H + eps;
  }
  if (lo < 0n || hi > half) return null;
  const X = new I(lo, hi);
  let D;
  try {
    D = L.deriv(T.pair[0], T.pair[1], X);
  } catch {
    return null;
  }
  if (atHalf) {
    // one-sided at the vertex end x = 1/2: h' > 0 on [1/2 - eps, 1/2] gives h(x) <= h(1/2) = d^2
    return D.dh.L > 0n ? [lo, hi, "h' > 0 up to the vertex end x = 1/2"] : null;
  }
  if (atZero) return D.dh.H < 0n ? [lo, hi, "h' < 0 from the midpoint x = 0"] : null;
  // interior: one of the two points is a vertex of K (nu = 0 or 1)
  const isVertex = (nu: E) => S.G.isZero(nu.p) || S.G.isZero(nu.sub(E.num(S.G, 1)).p);
  let dv: I, at: number;
  if (isVertex(T.nu[0])) {
    dv = D.da;
    at = S.G.isZero(T.nu[0].p) ? 0 : 1;
  } else if (isVertex(T.nu[1])) {
    dv = D.db;
    at = S.G.isZero(T.nu[1].p) ? 0 : 1;
  } else return null;
  const sh = D.dh.L > 0n ? 1 : D.dh.H < 0n ? -1 : 0;
  const sm = dv.L > 0n ? 1 : dv.H < 0n ? -1 : 0;
  if (!sh || !sm) return null;
  // where h exceeds d^2 (the side sign(x - x0) = sh) the vertex parameter must leave [0, 1]
  const need = at === 1 ? sh : -sh;
  if (sm !== need) return null;
  return [lo, hi, `h' ${sh > 0 ? ">" : "<"} 0, nu' ${sm > 0 ? ">" : "<"} 0 at the vertex end nu = ${at}`];
}

function key(a: Branch, b: Branch): string {
  const s = [a, b].map((x) => `${x[0]}:${x[1]}`).sort();
  return s.join("|");
}

function lemmaI(S: Setup): void {
  const L = new Lemma(S);
  const tights = tightPoints(S);
  const local = new Map<string, [bigint, bigint][]>();
  for (const T of tights) {
    let res: [bigint, bigint, string] | null = null;
    for (let e = ONE >> 9n; !res && e > ONE >> 22n; e >>= 2n) res = localLemma(L, T, e);
    const kk = key(T.pair[0], T.pair[1]);
    if (!check(res !== null, `M=${S.M}: local lemma failed for ${kk}`)) continue;
    const [lo, hi, why] = res!;
    local.set(kk, [...(local.get(kk) ?? []), [lo, hi]]);
    console.log(
      `  tight point x0 = ${S.G.eval(T.x0.p).decimal(12)}, branches ${kk}: local lemma on [${new I(lo, lo).lo().toFixed(6)}, ${new I(hi, hi).lo().toFixed(6)}], ${why}`,
    );
  }
  const labels: Branch[] = [];
  for (let j = 0; j < S.M; j++) for (const s of [-1, 1]) labels.push([j, s]);
  let total = 0;
  let worst: I | null = null;
  const half = ONE / 2n;
  for (let i = 0; i < labels.length; i++)
    for (let m = i; m < labels.length; m++) {
      const a = labels[i],
        b = labels[m];
      let pieces: [bigint, bigint][] = [[0n, half]];
      for (const [lo, hi] of local.get(key(a, b)) ?? []) {
        const next: [bigint, bigint][] = [];
        for (const [u, v] of pieces) {
          if (hi <= u || lo >= v) {
            next.push([u, v]);
            continue;
          }
          if (u < lo) next.push([u, lo]);
          if (hi < v) next.push([hi, v]);
        }
        pieces = next;
      }
      for (const [u, v] of pieces) {
        const r = L.bisect(a, b, u, v);
        total += r.n;
        check(r.ok, `M=${S.M}: bisection failed for ${key(a, b)} near ${r.at ? new I(r.at[0], r.at[1]) : ""}`);
        if (r.gap && (!worst || r.gap.L < worst.L)) worst = r.gap;
      }
    }
  console.log(`  Lemma 8: ${tights.length} tight branch pairs, ${total} intervals; smallest certified gap d^2 - h = ${worst?.lo().toExponential(3)}`);
  // controls
  const T0 = tights[0];
  const c1 = L.bisect(T0.pair[0], T0.pair[1], 0n, half, 30);
  check(!c1.ok, `M=${S.M}: control 1 (through a tight point) unexpectedly succeeded`);
  const low = new Lemma(S, new I(S.d2I.L - S.d2I.L / 1000000n, S.d2I.L - S.d2I.L / 1000000n));
  let failed = 0;
  for (let i = 0; i < labels.length; i++)
    for (let m = i; m < labels.length; m++) if (!low.bisect(labels[i], labels[m], 0n, half, 30).ok) failed++;
  check(failed > 0, `M=${S.M}: control 2 (d^2 lowered) unexpectedly succeeded`);
  console.log(`  controls: bisection through a tight point fails; with d^2 lowered by 1e-6 it fails for ${failed} branch pair(s) (as both must)`);
}

const Ms = process.argv.slice(2).map(Number);
for (const M of Ms.length ? Ms : [4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20]) {
  console.log(`M=${M}`);
  const S = new Setup(M);
  console.log(`  d = ${S.G.eval(S.d.p).decimal(30)}`);
  packing(S);
  lemmaI(S);
  S.runZ3();
}
if (failures) {
  console.log(`${failures} FAILURES`);
  process.exit(1);
}
console.log("all checks passed");
