/**
 * Checker 2 for the two-piece proofs (TypeScript, BigInt only, no imports
 * outside Node's standard library). Written separately from checker 1
 * (python/), with different algorithms at each step:
 *
 *  - pi from Stormer's formula 24 atan(1/8) + 8 atan(1/57) + 4 atan(1/239)
 *    (checker 1 uses Machin's);
 *  - cos and sin of an interval by the second-order mean-value form around
 *    the midpoint (checker 1 uses monotonicity between critical points);
 *  - the support function of a piece as the maximum over its vertices of
 *    R_N cos(angle to the vertex) (checker 1 reduces to the nearest vertex);
 *  - exact arithmetic in Q(zeta_n) as the group ring Q[x]/(x^n - 1), with
 *    Phi_n from the Moebius product, zero tests by reduction mod Phi_n, and
 *    inverses by the norm (product of the Galois conjugates) instead of
 *    linear algebra.
 *
 * It reads the certificate files written by checker 1
 * (certificates/lemma7-N-M.json), re-checks every entry and the coverage of
 * [0, 1/M] for all nine candidate pairs, the exact values at the tight
 * directions, and the constructions of the upper bounds: the corner packings
 * and, for 4/5/2, the domino (in the frame of the squares page, Section 3,
 * with the pentagon given by its five vertices and containment tested by
 * cross products along its boundary). For each packing it also checks the
 * exact contact pattern the page states (vertex-side contacts, vertices on
 * the separating line, common vertices).
 *
 * Run from the repository root:  npx tsx proofs/two-pieces/ts/checker2.ts
 */
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

// ------------------------------------------------------------- rationals
type Q = { n: bigint; d: bigint };
const babs = (a: bigint) => (a < 0n ? -a : a);
function gcd(a: bigint, b: bigint): bigint {
  a = babs(a);
  b = babs(b);
  while (b) [a, b] = [b, a % b];
  return a;
}
function mk(n: bigint, d: bigint = 1n): Q {
  if (d === 0n) throw new Error("zero denominator");
  if (d < 0n) [n, d] = [-n, -d];
  const g = gcd(n, d) || 1n;
  return { n: n / g, d: d / g };
}
const qi = (n: number | bigint, d: number | bigint = 1) => mk(BigInt(n), BigInt(d));
const qadd = (a: Q, b: Q) => mk(a.n * b.d + b.n * a.d, a.d * b.d);
const qsub = (a: Q, b: Q) => mk(a.n * b.d - b.n * a.d, a.d * b.d);
const qmul = (a: Q, b: Q) => mk(a.n * b.n, a.d * b.d);
const qdiv = (a: Q, b: Q) => mk(a.n * b.d, a.d * b.n);
const qneg = (a: Q): Q => ({ n: -a.n, d: a.d });
const qcmp = (a: Q, b: Q) => {
  const x = a.n * b.d - b.n * a.d;
  return x > 0n ? 1 : x < 0n ? -1 : 0;
};
const qeq = (a: Q, b: Q) => a.n === b.n && a.d === b.d;
const qmin = (a: Q, b: Q) => (qcmp(a, b) <= 0 ? a : b);
const qmax = (a: Q, b: Q) => (qcmp(a, b) >= 0 ? a : b);
function qfloor(a: Q): bigint {
  const f = a.n / a.d;
  return a.n < 0n && f * a.d !== a.n ? f - 1n : f;
}
function qparse(s: string): Q {
  const [a, b] = s.split("/");
  return mk(BigInt(a), b === undefined ? 1n : BigInt(b));
}
const qnum = (a: Q) => Number(a.n * 10n ** 18n / a.d) / 1e18;

// ------------------------------------- intervals: dyadic, rounded outward
// An interval is [lo / 2^S, hi / 2^S] with integers lo <= hi. Sums are exact;
// products and quotients round lo down and hi up, so every result contains
// the exact range.
const S = 200n;
const ONE = 1n << S;
type Iv = { lo: bigint; hi: bigint };
function floorDiv(a: bigint, b: bigint): bigint {
  if (b < 0n) [a, b] = [-a, -b];
  const q = a / b;
  return a < 0n && q * b !== a ? q - 1n : q;
}
const ceilDiv = (a: bigint, b: bigint) => -floorDiv(-a, b);
const bmin = (a: bigint, b: bigint) => (a < b ? a : b);
const bmax = (a: bigint, b: bigint) => (a > b ? a : b);
function fq(q: Q): Iv {
  return { lo: floorDiv(q.n << S, q.d), hi: ceilDiv(q.n << S, q.d) };
}
const iv = (lo: Q, hi: Q = lo): Iv => {
  if (qcmp(lo, hi) > 0) throw new Error("empty interval");
  return { lo: fq(lo).lo, hi: fq(hi).hi };
};
const iq = (a: Q) => fq(a);
const iadd = (a: Iv, b: Iv): Iv => ({ lo: a.lo + b.lo, hi: a.hi + b.hi });
const isub = (a: Iv, b: Iv): Iv => ({ lo: a.lo - b.hi, hi: a.hi - b.lo });
const ineg = (a: Iv): Iv => ({ lo: -a.hi, hi: -a.lo });
function imul(a: Iv, b: Iv): Iv {
  const p = [a.lo * b.lo, a.lo * b.hi, a.hi * b.lo, a.hi * b.hi];
  const mn = p.reduce(bmin);
  const mx = p.reduce(bmax);
  return { lo: mn >> S, hi: -((-mx) >> S) };
}
function idiv(a: Iv, b: Iv): Iv {
  if (b.lo <= 0n && b.hi >= 0n) throw new Error("division by interval containing 0");
  const xs = [a.lo, a.hi];
  const ys = [b.lo, b.hi];
  let lo: bigint | null = null;
  let hi: bigint | null = null;
  for (const x of xs)
    for (const y of ys) {
      const f = floorDiv(x << S, y);
      const c = ceilDiv(x << S, y);
      lo = lo === null ? f : bmin(lo, f);
      hi = hi === null ? c : bmax(hi, c);
    }
  return { lo: lo!, hi: hi! };
}
const idivInt = (a: Iv, k: bigint): Iv => ({ lo: floorDiv(a.lo, k), hi: ceilDiv(a.hi, k) });
const iscale = (a: Iv, c: Q) => imul(a, fq(c));
const ivNum = (x: bigint) => Number((x * 10n ** 15n) >> S) / 1e15;

// ------------------------------------------------------------------- pi
function atanInv(m: bigint, terms: number): [Q, Q] {
  // alternating series with decreasing terms: consecutive partial sums bracket
  let s = qi(0);
  let prev = s;
  for (let k = 0; k < terms; k++) {
    prev = s;
    const t = mk(1n, BigInt(2 * k + 1) * m ** BigInt(2 * k + 1));
    s = k % 2 === 0 ? qadd(s, t) : qsub(s, t);
  }
  return [qmin(s, prev), qmax(s, prev)];
}
const PI: Iv = (() => {
  // Stormer: pi = 24 atan(1/8) + 8 atan(1/57) + 4 atan(1/239)
  const a = atanInv(8n, 40);
  const b = atanInv(57n, 25);
  const c = atanInv(239n, 20);
  const lo = qadd(qadd(qmul(qi(24), a[0]), qmul(qi(8), b[0])), qmul(qi(4), c[0]));
  const hi = qadd(qadd(qmul(qi(24), a[1]), qmul(qi(8), b[1])), qmul(qi(4), c[1]));
  return iv(lo, hi);
})();

// ------------------------------------------------------ cos and sin
function taylorPoint(m: bigint, wantSin: boolean): Iv {
  // cos or sin at the point m / 2^S: the Taylor polynomial in rounded
  // interval arithmetic, plus the Lagrange bound |x|^k/k! for the first
  // omitted degree k (the magnitude of the next term)
  const x: Iv = { lo: m, hi: m };
  const xx = imul(x, x);
  let term: Iv = wantSin ? x : { lo: ONE, hi: ONE };
  let s: Iv = { lo: 0n, hi: 0n };
  let k = wantSin ? 1n : 0n;
  for (let i = 0; i < 70; i++) {
    s = iadd(s, term);
    term = ineg(idivInt(imul(term, xx), (k + 1n) * (k + 2n)));
    k += 2n;
  }
  const err = bmax(babs(term.lo), babs(term.hi)) + 1n;
  return { lo: s.lo - err, hi: s.hi + err };
}
const clamp1 = (a: Iv): Iv => ({ lo: bmax(a.lo, -ONE), hi: bmin(a.hi, ONE) });
function trigI(x: Iv, wantSin: boolean): Iv {
  // f(x) in f(m) + f'(m)[-r, r] + [-r^2/2, r^2/2], since |f''| <= 1
  const m = (x.lo + x.hi) >> 1n;
  const r = bmax(x.hi - m, m - x.lo);
  const f = taylorPoint(m, wantSin);
  const fp = wantSin ? taylorPoint(m, false) : ineg(taylorPoint(m, true));
  const lin = imul(fp, { lo: -r, hi: r });
  const r2 = -((-(r * r)) >> (S + 1n));
  return clamp1(iadd(iadd(f, lin), { lo: -r2, hi: r2 }));
}
// argument in units of pi; reduce by an exact even integer first
function reducePi(a: Iv): Iv {
  const k = floorDiv(a.lo + ONE, 2n * ONE);
  return { lo: a.lo - 2n * k * ONE, hi: a.hi - 2n * k * ONE };
}
const cosPi = (a: Iv) => trigI(imul(PI, reducePi(a)), false);
const sinPi = (a: Iv) => trigI(imul(PI, reducePi(a)), true);

// ===================================================== exact: Q(zeta_n)
// elements: arrays of n rationals, coefficients of zeta^k in Q[x]/(x^n-1)
function mobius(m: number): number {
  let r = 1;
  for (let p = 2; p * p <= m; p++) {
    if (m % p === 0) {
      m /= p;
      if (m % p === 0) return 0;
      r = -r;
    }
  }
  if (m > 1) r = -r;
  return r;
}
function polyMulZ(a: bigint[], b: bigint[]): bigint[] {
  const o = new Array<bigint>(a.length + b.length - 1).fill(0n);
  for (let i = 0; i < a.length; i++) for (let j = 0; j < b.length; j++) o[i + j] += a[i] * b[j];
  return o;
}
function polyDivZ(a: bigint[], b: bigint[]): bigint[] {
  a = a.slice();
  const q = new Array<bigint>(a.length - b.length + 1).fill(0n);
  for (let i = q.length - 1; i >= 0; i--) {
    const c = a[i + b.length - 1] / b[b.length - 1];
    if (c * b[b.length - 1] !== a[i + b.length - 1]) throw new Error("inexact");
    q[i] = c;
    for (let j = 0; j < b.length; j++) a[i + j] -= c * b[j];
  }
  if (a.some((x) => x !== 0n)) throw new Error("nonzero remainder");
  return q;
}
function cyclo(n: number): bigint[] {
  // Phi_n = prod_{d | n} (x^d - 1)^{mu(n/d)}
  let num: bigint[] = [1n];
  const den: bigint[][] = [];
  for (let d = 1; d <= n; d++) {
    if (n % d) continue;
    const mu = mobius(n / d);
    const f = new Array<bigint>(d + 1).fill(0n);
    f[0] = -1n;
    f[d] = 1n;
    if (mu === 1) num = polyMulZ(num, f);
    else if (mu === -1) den.push(f);
  }
  for (const f of den) num = polyDivZ(num, f);
  if (n > 1 && (num[0] !== 1n || num[num.length - 1] !== 1n)) throw new Error("Phi_n not monic with constant 1");
  return num;
}

class Cyc {
  n: number;
  phi: bigint[];
  deg: number;
  units: number[];
  reCos: Iv[];
  constructor(n: number) {
    this.n = n;
    this.phi = cyclo(n);
    this.deg = this.phi.length - 1;
    this.units = [];
    for (let j = 1; j < n; j++) if (gcd(BigInt(j), BigInt(n)) === 1n) this.units.push(j);
    if (this.units.length !== this.deg) throw new Error("phi(n) mismatch");
    this.reCos = [];
    for (let k = 0; k < n; k++) this.reCos.push(cosPi(iq(qi(2 * k, n))));
  }
  zero(): Q[] {
    return new Array<Q>(this.n).fill(qi(0));
  }
  c(v: Q | number): Q[] {
    const z = this.zero();
    z[0] = typeof v === "number" ? qi(v) : v;
    return z;
  }
  zeta(k: number): Q[] {
    const z = this.zero();
    z[(((k % this.n) + this.n) % this.n)] = qi(1);
    return z;
  }
  add(a: Q[], b: Q[]) {
    return a.map((x, i) => qadd(x, b[i]));
  }
  sub(a: Q[], b: Q[]) {
    return a.map((x, i) => qsub(x, b[i]));
  }
  scale(a: Q[], c: Q) {
    return a.map((x) => qmul(x, c));
  }
  mul(a: Q[], b: Q[]): Q[] {
    const n = this.n;
    const o = this.zero();
    for (let i = 0; i < n; i++) {
      if (a[i].n === 0n) continue;
      for (let j = 0; j < n; j++) {
        if (b[j].n === 0n) continue;
        const k = (i + j) % n;
        o[k] = qadd(o[k], qmul(a[i], b[j]));
      }
    }
    return o;
  }
  // remainder modulo Phi_n (monic): the canonical form
  reduce(a: Q[]): Q[] {
    const r = a.slice();
    const d = this.deg;
    for (let k = this.n - 1; k >= d; k--) {
      const c = r[k];
      if (c.n === 0n) continue;
      r[k] = qi(0);
      for (let j = 0; j < d; j++) r[k - d + j] = qsub(r[k - d + j], qmul(c, mk(this.phi[j])));
    }
    return r;
  }
  isZero(a: Q[]) {
    return this.reduce(a).every((x) => x.n === 0n);
  }
  galois(a: Q[], j: number): Q[] {
    const o = this.zero();
    for (let k = 0; k < this.n; k++) {
      if (a[k].n === 0n) continue;
      const t = (k * j) % this.n;
      o[t] = qadd(o[t], a[k]);
    }
    return o;
  }
  inv(a: Q[]): Q[] {
    // a^-1 = prod_{j != 1} sigma_j(a) / N(a), N(a) = prod_j sigma_j(a) in Q
    let p = this.c(1);
    for (const j of this.units) if (j !== 1) p = this.reduce(this.mul(p, this.galois(a, j)));
    const nrm = this.reduce(this.mul(p, a));
    for (let k = 1; k < this.n; k++) if (nrm[k].n !== 0n) throw new Error("norm not rational");
    if (nrm[0].n === 0n) throw new Error("inverse of zero");
    return this.scale(p, qdiv(qi(1), nrm[0]));
  }
  div(a: Q[], b: Q[]) {
    return this.reduce(this.mul(a, this.inv(b)));
  }
  conj(a: Q[]) {
    return this.galois(a, this.n - 1);
  }
  cosPi(q: Q): Q[] {
    // cos(pi q) = (zeta^k + zeta^-k)/2, k = q n / 2
    const k = qmul(q, qi(this.n, 2));
    if (k.d !== 1n) throw new Error("angle not in the field");
    const kk = Number(k.n);
    return this.scale(this.add(this.zeta(kk), this.zeta(-kk)), qi(1, 2));
  }
  sinPi(q: Q): Q[] {
    // sin(pi q) = cos(pi (1/2 - q))
    return this.cosPi(qsub(qi(1, 2), q));
  }
  value(a: Q[]): Iv {
    let s = iq(qi(0));
    for (let k = 0; k < this.n; k++) if (a[k].n !== 0n) s = iadd(s, imul(this.reCos[k], iq(a[k])));
    return s;
  }
  sign(a: Q[]): number {
    if (!this.isZero(this.sub(a, this.conj(a)))) throw new Error("not real");
    if (this.isZero(a)) return 0;
    const v = this.value(a);
    if (v.lo > 0n) return 1;
    if (v.hi < 0n) return -1;
    throw new Error("sign undecided");
  }
}

// ============================================================ problems
// claims: what the page states about a packing at s*, checked exactly
// (contacts = number of (vertex, container side) incidences; onLine =
// numbers of vertices of A and of B on the separating line; common = number
// of vertices common to A and B)
type Claim = { contacts?: number; onLine?: [number, number]; common?: number };
type Spec = {
  N: number;
  M: number;
  n: number;
  sstar: (K: Cyc) => Q[];
  corners: [string, string, Q][];
  cert?: string;
  domino?: boolean;
  claims?: Record<string, Claim>;
};
const tanX = (K: Cyc, q: Q) => K.div(K.sinPi(q), K.cosPi(q));
const sqrt3X = (K: Cyc) => K.scale(K.cosPi(qi(1, 6)), qi(2));
const SPECS: Record<string, Spec> = {
  "4/5/2": {
    N: 4, M: 5, n: 40, cert: "lemma7-4-5.json", corners: [["e", "e", qi(0)]], domino: true,
    claims: { domino: { contacts: 4, onLine: [2, 2], common: 2 } },
    // (4 + tan 36) tan 18
    sstar: (K) => K.reduce(K.mul(K.add(tanX(K, qi(1, 5)), K.c(4)), tanX(K, qi(1, 10)))),
  },
  "5/6/2": {
    N: 5, M: 6, n: 60, corners: [["e", "e", qi(0)]],
    claims: { ee: { contacts: 4, onLine: [2, 2], common: 2 } },
    sstar: (K) => K.reduce(K.add(K.sinPi(qi(1, 5)), K.sinPi(qi(2, 5)))),
  },
  "6/5/2": {
    N: 6, M: 5, n: 60, cert: "lemma7-6-5.json", corners: [["e", "e", qi(1, 10)]],
    claims: { ee: { contacts: 4, onLine: [2, 2], common: 2 } },
    // 4 sqrt3 sin 18 + tan 18
    sstar: (K) => K.reduce(K.add(K.scale(K.mul(sqrt3X(K), K.sinPi(qi(1, 10))), qi(4)), tanX(K, qi(1, 10)))),
  },
  "7/6/2": {
    N: 7, M: 6, n: 84, cert: "lemma7-7-6.json", corners: [["e", "e", qi(1, 42)]],
    claims: { ee: { contacts: 6, onLine: [2, 2], common: 0 } },
    sstar: (K) => {
      const cot7 = K.div(K.cosPi(qi(1, 7)), K.sinPi(qi(1, 7)));
      const a = K.add(K.cosPi(qi(2, 21)), K.mul(cot7, K.sinPi(qi(4, 21))));
      const inner = K.add(K.scale(cot7, qi(1, 2)), K.div(a, sqrt3X(K)));
      return K.div(inner, K.cosPi(qi(1, 42)));
    },
  },
};

const CANDS = ["e", "+", "-"];

class Prob {
  N: number;
  M: number;
  K: Cyc;
  sX: Q[];
  sI: Iv;
  RN: Iv;
  RM: Iv;
  s2M: Iv;
  RNx: Q[];
  RMx: Q[];
  s2Minv: Q[];
  constructor(sp: Spec) {
    this.N = sp.N;
    this.M = sp.M;
    this.K = new Cyc(sp.n);
    this.sX = sp.sstar(this.K);
    if (sShift) this.sX = this.K.add(this.sX, this.K.c(qparse(sShift)));
    if (this.K.sign(this.sX) !== 1) throw new Error("s* not positive");
    this.sI = this.K.value(this.sX);
    this.RN = idiv(iq(qi(1)), iscale(sinPi(iq(qi(1, this.N))), qi(2)));
    this.RM = idiv(iq(qi(1)), iscale(sinPi(iq(qi(1, this.M))), qi(2)));
    this.s2M = sinPi(iq(qi(2, this.M)));
    this.RNx = this.K.inv(this.K.scale(this.K.sinPi(qi(1, this.N)), qi(2)));
    this.RMx = this.K.inv(this.K.scale(this.K.sinPi(qi(1, this.M)), qi(2)));
    this.s2Minv = this.K.inv(this.K.sinPi(qi(2, this.M)));
  }
  // direction psi_X(gamma) = a + b gamma (units of pi)
  dir(X: string): [Q, number] {
    if (X === "e") return [qi(-1, 2), 1];
    if (X === "+") return [qsub(qi(1, 2), qi(1, this.M)), 0];
    return [qadd(qi(1, 2), qi(1, this.M)), 0];
  }
  gam(tau: Q): [Q, Q] {
    return this.M % 2 === 1 ? [tau, qsub(tau, qi(1, this.M))] : [tau, tau];
  }
  // vertex k of a piece with a face normal at angle 0: 1/N + 2k/N
  vert(k: number): Q {
    return qi(2 * k + 1, this.N);
  }
  // h for beta in [blo, bhi] (relative to face normal 0): max over vertices
  hI(blo: Q, bhi: Q): Iv {
    let best: Iv | null = null;
    for (let k = 0; k < this.N; k++) {
      const v = this.vert(k);
      const c = imul(this.RN, cosPi(iv(qsub(blo, v), qsub(bhi, v))));
      best = best === null ? c : { lo: bmax(best.lo, c.lo), hi: bmax(best.hi, c.hi) };
    }
    return best!;
  }
  // the vertex nearest to every beta in [blo, bhi], or -1
  activeVertex(blo: Q, bhi: Q): [number, Q] {
    const w = qi(1, this.N);
    for (let k = 0; k < this.N; k++) {
      const v = this.vert(k);
      // shift by an even integer so that blo - v lies in [-1, 1)
      const t = qsub(blo, v);
      const sh = mk(2n * qfloor(qdiv(qadd(t, qi(1)), qi(2))));
      const a = qsub(t, sh);
      const b = qsub(qsub(bhi, v), sh);
      if (qcmp(a, qneg(w)) >= 0 && qcmp(b, w) <= 0) return [k, qadd(v, sh)];
    }
    return [-1, qi(0)];
  }
  terms(X: string, glo: Q, ghi: Q) {
    // for i in e, +, -: beta interval, slope b, lambda interval and derivatives
    const [ax, bx] = this.dir(X);
    const out = [];
    for (const i of CANDS) {
      const [ai, bi] = this.dir(i);
      const b = bi - bx;
      const a = qsub(ai, ax);
      const x = qadd(a, qmul(qi(b), glo));
      const y = qadd(a, qmul(qi(b), ghi));
      const g = iv(glo, ghi);
      let lam: Iv, dlam: Iv, d2lam: Iv;
      if (i === "e") {
        lam = iq(qi(1));
        dlam = iq(qi(0));
        d2lam = iq(qi(0));
      } else {
        const sg = i === "+" ? -1 : 1;
        const arg = iadd(iq(qi(1, this.M)), iscale(g, qi(sg)));
        lam = idiv(sinPi(arg), this.s2M);
        dlam = iscale(idiv(imul(PI, cosPi(arg)), this.s2M), qi(sg));
        d2lam = ineg(imul(imul(PI, PI), lam));
      }
      out.push({ blo: qmin(x, y), bhi: qmax(x, y), b, lam, dlam, d2lam });
    }
    return out;
  }
  G(X: string, glo: Q, ghi: Q): Iv {
    let s = iq(qi(0));
    for (const t of this.terms(X, glo, ghi)) s = iadd(s, imul(t.lam, this.hI(t.blo, t.bhi)));
    return s;
  }
  // derivatives of order 1 or 2, on one branch only (else null)
  dG(X: string, glo: Q, ghi: Q, order: number): Iv | null {
    let s = iq(qi(0));
    for (const t of this.terms(X, glo, ghi)) {
      const [k, v] = this.activeVertex(t.blo, t.bhi);
      if (k < 0) return null;
      const arg = iv(qsub(t.blo, v), qsub(t.bhi, v));
      const h = imul(this.RN, cosPi(arg));
      const dh = iscale(ineg(imul(imul(PI, this.RN), sinPi(arg))), qi(t.b));
      const d2h = iscale(ineg(imul(imul(imul(PI, PI), this.RN), cosPi(arg))), qi(t.b * t.b));
      if (order === 1) s = iadd(s, iadd(imul(t.dlam, h), imul(t.lam, dh)));
      else s = iadd(s, iadd(iadd(imul(t.d2lam, h), iscale(imul(t.dlam, dh), qi(2))), imul(t.lam, d2h)));
    }
    return s;
  }
  W(tlo: Q, thi: Q, order: number): Iv {
    // derivatives of s* R_M (cos(pi g2) + cos(pi g1)) in tau
    const [a2, a1] = this.gam(tlo);
    const [b2, b1] = this.gam(thi);
    const g2 = iv(a2, b2);
    const g1 = iv(a1, b1);
    const k = imul(this.sI, this.RM);
    if (order === 0) return imul(k, iadd(cosPi(g2), cosPi(g1)));
    if (order === 1) return ineg(imul(imul(k, PI), iadd(sinPi(g2), sinPi(g1))));
    return ineg(imul(imul(k, imul(PI, PI)), iadd(cosPi(g2), cosPi(g1))));
  }
  T(X: string, Y: string, tlo: Q, thi: Q, order: number): Iv | null {
    const [a2, a1] = this.gam(tlo);
    const [b2, b1] = this.gam(thi);
    let gx: Iv | null, gy: Iv | null;
    if (order === 0) {
      gx = this.G(X, a2, b2);
      gy = this.G(Y, a1, b1);
    } else {
      gx = this.dG(X, a2, b2, order);
      gy = this.dG(Y, a1, b1, order);
    }
    if (gx === null || gy === null) return null;
    return isub(iadd(gx, gy), this.W(tlo, thi, order));
  }
  Slow(tlo: Q, thi: Q): bigint {
    const [a2, a1] = this.gam(tlo);
    const [b2, b1] = this.gam(thi);
    const m2 = CANDS.map((X) => this.G(X, a2, b2).lo).reduce(bmin);
    const m1 = CANDS.map((Y) => this.G(Y, a1, b1).lo).reduce(bmin);
    return m2 + m1 - this.W(tlo, thi, 0).hi;
  }
  // ------------------------------------------------------------- exact
  hX(beta: Q, wantDeriv: boolean): Q[] {
    // exact h (or h'/(pi b)) at a direction beta: the nearest vertex is the
    // one with the largest cosine; found by exact rational distance
    const K = this.K;
    const RN = this.RNx;
    let bestD: Q | null = null;
    for (let k = 0; k < this.N; k++) {
      const t = qsub(beta, this.vert(k));
      const a = qsub(t, mk(2n * qfloor(qdiv(qadd(t, qi(1)), qi(2)))));
      if (bestD === null || qcmp(mk(babs(a.n), a.d), mk(babs(bestD.n), bestD.d)) < 0) bestD = a;
    }
    const f = wantDeriv ? K.scale(K.sinPi(bestD!), qi(-1)) : K.cosPi(bestD!);
    return K.reduce(K.mul(RN, f));
  }
  GX(X: string, g: Q, deriv: boolean): Q[] {
    const K = this.K;
    const [ax, bx] = this.dir(X);
    let s = K.c(0);
    const s2Mi = this.s2Minv;
    for (const i of CANDS) {
      const [ai, bi] = this.dir(i);
      const b = bi - bx;
      const beta = qadd(qsub(ai, ax), qmul(qi(b), g));
      let lam: Q[], dlam: Q[];
      if (i === "e") {
        lam = K.c(1);
        dlam = K.c(0);
      } else {
        const sg = i === "+" ? -1 : 1;
        const arg = qadd(qi(1, this.M), qmul(qi(sg), g));
        lam = K.reduce(K.mul(K.sinPi(arg), s2Mi));
        dlam = K.scale(K.reduce(K.mul(K.cosPi(arg), s2Mi)), qi(sg));
      }
      if (!deriv) s = K.add(s, K.reduce(K.mul(lam, this.hX(beta, false))));
      else {
        const dh = K.scale(this.hX(beta, true), qi(b));
        s = K.add(s, K.reduce(K.add(K.mul(dlam, this.hX(beta, false)), K.mul(lam, dh))));
      }
    }
    return s;
  }
  TX(X: string, Y: string, tau: Q, deriv: boolean): Q[] {
    // T (or T'/pi) exactly
    const K = this.K;
    const [g2, g1] = this.gam(tau);
    const RM = this.RMx;
    const w = deriv
      ? K.scale(K.add(K.sinPi(g2), K.sinPi(g1)), qi(-1))
      : K.add(K.cosPi(g2), K.cosPi(g1));
    const W = K.reduce(K.mul(K.mul(this.sX, RM), w));
    return K.sub(K.add(this.GX(X, g2, deriv), this.GX(Y, g1, deriv)), W);
  }
  kink(X: string, Y: string, tau: Q): boolean {
    const [g2, g1] = this.gam(tau);
    for (const [Z, g] of [[X, g2], [Y, g1]] as [string, Q][]) {
      const [az, bz] = this.dir(Z);
      for (const i of CANDS) {
        const [ai, bi] = this.dir(i);
        if (bi - bz === 0) continue;
        const beta = qadd(qsub(ai, az), qmul(qi(bi - bz), g));
        // a kink: beta is a face normal 2k/N
        const t = qdiv(beta, qi(2, this.N));
        if (t.d === 1n) return true;
      }
    }
    return false;
  }
}

// ======================================================== certificates
function checkCert(P: Prob, cert: any) {
  if (cert.N !== P.N || cert.M !== P.M) throw new Error("wrong problem");
  const top = qi(1, P.M);
  if (!qeq(qparse(cert.tau_range[0]), qi(0)) || !qeq(qparse(cert.tau_range[1]), top)) throw new Error("range");
  const zero = new Map<string, Set<string>>();
  const second = new Map<string, Set<string>>();
  for (const an of cert.anchors) {
    const ts = qparse(an.tau);
    const z = new Set<string>();
    for (const X of CANDS)
      for (const Y of CANDS) {
        const sg = P.K.sign(P.TX(X, Y, ts, false));
        if (sg < 0) throw new Error("negative at anchor");
        if (sg === 0) z.add(X + Y);
      }
    const claimed = new Set<string>(an.zero_pairs);
    if (z.size !== claimed.size || [...z].some((k) => !claimed.has(k))) throw new Error("zero pairs differ");
    zero.set(an.tau, z);
    const so = new Set<string>(an.second_order_pairs ?? []);
    for (const k of so) {
      if (!z.has(k)) throw new Error("second-order pair not zero");
      if (P.kink(k[0], k[1], ts)) throw new Error("kink at a second-order anchor");
      if (!P.K.isZero(P.TX(k[0], k[1], ts, true))) throw new Error("T' not zero");
    }
    second.set(an.tau, so);
  }
  const cover = new Map<string, [Q, Q][]>();
  const chains = new Map<string, [Q, Q][]>();
  for (const X of CANDS) for (const Y of CANDS) cover.set(X + Y, []);
  const count: Record<string, number> = { S: 0, T: 0, dT: 0, d2T: 0 };
  for (const e of cert.entries) {
    const a = qparse(e.lo);
    const b = qparse(e.hi);
    if (qcmp(qi(0), a) > 0 || qcmp(a, b) >= 0 || qcmp(b, top) > 0) throw new Error("bad interval");
    count[e.kind]++;
    if (e.kind === "S") {
      if (P.Slow(a, b) <= 0n) throw new Error(`S fails on [${e.lo}, ${e.hi}]`);
      for (const k of cover.keys()) cover.get(k)!.push([a, b]);
    } else if (e.kind === "T") {
      const t = P.T(e.pair[0], e.pair[1], a, b, 0)!;
      if (t.lo <= 0n) throw new Error("T fails");
      cover.get(e.pair)!.push([a, b]);
    } else if (e.kind === "dT") {
      if (!zero.get(e.anchor)?.has(e.pair)) throw new Error("dT pair not zero at anchor");
      const d = P.T(e.pair[0], e.pair[1], a, b, 1);
      if (d === null) throw new Error("dT: not one branch");
      if (e.side > 0 ? d.lo <= 0n : d.hi >= 0n) throw new Error("dT sign fails");
      const key = `${e.pair}|${e.anchor}|${e.side}`;
      if (!chains.has(key)) chains.set(key, []);
      chains.get(key)!.push([a, b]);
    } else if (e.kind === "d2T") {
      if (!second.get(e.anchor)?.has(e.pair)) throw new Error("d2T pair not second order");
      const d = P.T(e.pair[0], e.pair[1], a, b, 2);
      if (d === null || d.lo <= 0n) throw new Error("d2T fails");
      const key = `${e.pair}|${e.anchor}|0`;
      if (!chains.has(key)) chains.set(key, []);
      chains.get(key)!.push([a, b]);
    } else throw new Error("unknown kind");
  }
  for (const [key, ivs] of chains) {
    const [pair, anc, sideS] = key.split("|");
    const ts = qparse(anc);
    const side = Number(sideS);
    ivs.sort((x, y) => qcmp(x[0], y[0]));
    for (let i = 1; i < ivs.length; i++) {
      if (!qeq(ivs[i - 1][1], ivs[i][0])) throw new Error("chain gap");
      if (side === 0 && P.kink(pair[0], pair[1], ivs[i][0])) throw new Error("kink in second-order chain");
    }
    const lo = ivs[0][0];
    const hi = ivs[ivs.length - 1][1];
    if (side > 0 && !qeq(lo, ts)) throw new Error("chain not at anchor");
    if (side < 0 && !qeq(hi, ts)) throw new Error("chain not at anchor");
    if (side === 0 && (qcmp(lo, ts) > 0 || qcmp(ts, hi) > 0)) throw new Error("chain misses anchor");
    cover.get(pair)!.push([lo, hi]);
  }
  for (const [pair, ivs] of cover) {
    ivs.sort((x, y) => qcmp(x[0], y[0]));
    let cur = qi(0);
    for (const [a, b] of ivs) {
      if (qcmp(a, cur) > 0) throw new Error(`pair ${pair}: gap at ${qnum(cur)}`);
      cur = qmax(cur, b);
    }
    if (!qeq(cur, top)) throw new Error(`pair ${pair}: not covered`);
  }
  return { entries: cert.entries.length, ...count, anchors: cert.anchors.map((a: any) => `${a.tau}: ${a.zero_pairs.join(",")}`) };
}

// ======================================================= constructions
type P2 = [Q[], Q[]];
function constructionCheck(P: Prob, X: string, Y: string, tau: Q) {
  const K = P.K;
  const N = P.N;
  const M = P.M;
  const s = P.sX;
  const RM = P.RMx;
  const RN = P.RNx;
  const e = (q: Q): P2 => [K.cosPi(q), K.sinPi(q)];
  const dot = (a: P2, b: P2) => K.reduce(K.add(K.mul(a[0], b[0]), K.mul(a[1], b[1])));
  const vertsOf = (c: P2, phi: Q): P2[] => {
    const out: P2[] = [];
    for (let k = 0; k < N; k++) {
      const d = e(qadd(phi, qi(2 * k + 1, N)));
      out.push([K.reduce(K.add(c[0], K.mul(RN, d[0]))), K.reduce(K.add(c[1], K.mul(RN, d[1])))]);
    }
    return out;
  };
  const maxOf = (xs: Q[][]) => xs.reduce((m, x) => (K.sign(K.sub(x, m)) > 0 ? x : m));
  const minOf = (xs: Q[][]) => xs.reduce((m, x) => (K.sign(K.sub(x, m)) < 0 ? x : m));
  // piece in the apex corner (corner at s R_M e(1/2)) touching both edges,
  // orientation phi, then the picture turned by omega (a symmetry)
  const corner = (phi: Q, omega: Q): [P2, Q] => {
    const apex: P2 = [K.c(0), K.reduce(K.mul(s, RM))];
    const np = e(qsub(qi(1, 2), qi(1, M)));
    const nm = e(qadd(qi(1, 2), qi(1, M)));
    const zero: P2 = [K.c(0), K.c(0)];
    const vs0 = vertsOf(zero, phi);
    const hp = maxOf(vs0.map((v) => dot(v, np)));
    const hm = maxOf(vs0.map((v) => dot(v, nm)));
    const b1 = K.sub(dot(np, apex), hp);
    const b2 = K.sub(dot(nm, apex), hm);
    const det = K.reduce(K.sub(K.mul(np[0], nm[1]), K.mul(np[1], nm[0])));
    const cx = K.div(K.sub(K.mul(b1, nm[1]), K.mul(np[1], b2)), det);
    const cy = K.div(K.sub(K.mul(np[0], b2), K.mul(b1, nm[0])), det);
    const co = K.cosPi(omega);
    const si = K.sinPi(omega);
    const c: P2 = [K.reduce(K.sub(K.mul(cx, co), K.mul(cy, si))), K.reduce(K.add(K.mul(cx, si), K.mul(cy, co)))];
    return [c, qadd(phi, omega)];
  };
  const [g2, g1] = P.gam(tau);
  const psi = (Z: string, g: Q) => {
    const [a, b] = P.dir(Z);
    return qadd(a, qmul(qi(b), g));
  };
  const omega = M % 2 === 0 ? qi(1) : qsub(qi(1), qi(1, M));
  const top = corner(psi(X, g2), qi(0));
  const bot = corner(psi(Y, g1), qneg(omega));
  const rM = K.reduce(K.mul(K.mul(RM, K.cosPi(qi(1, M))), s));
  let contacts = 0;
  for (const [c, phi] of [bot, top]) {
    for (const v of vertsOf(c, phi)) {
      for (let j = 0; j < M; j++) {
        const m = e(qadd(qadd(qi(1, 2), qi(1, M)), qi(2 * j, M)));
        const sg = K.sign(K.sub(rM, dot(m, v)));
        if (sg < 0) throw new Error("vertex outside the container");
        if (sg === 0) contacts++;
      }
    }
  }
  const u = e(qadd(qi(1, 2), tau));
  const vA = vertsOf(bot[0], bot[1]);
  const vB = vertsOf(top[0], top[1]);
  const amax = maxOf(vA.map((v) => dot(u, v)));
  const bmin = minOf(vB.map((v) => dot(u, v)));
  const gap = K.sign(K.sub(bmin, amax));
  if (gap < 0) throw new Error("pieces not separated");
  // vertices on the line u.x = amax (= bmin when the pieces touch), and the
  // vertices common to both pieces (both coordinates equal, exactly)
  const onA = vA.filter((v) => K.isZero(K.sub(dot(u, v), amax))).length;
  const onB = vB.filter((v) => K.isZero(K.sub(dot(u, v), bmin))).length;
  let common = 0;
  for (const a of vA) for (const b of vB) if (K.isZero(K.sub(a[0], b[0])) && K.isZero(K.sub(a[1], b[1]))) common++;
  return {
    pair: X + Y,
    tau: `${tau.n}/${tau.d}`,
    vertexContactsWithEdges: contacts,
    piecesTouch: gap === 0,
    verticesOnLine: [onA, onB] as [number, number],
    commonVertices: common,
  };
}

// The domino of the squares page, Section 3, checked in that section's frame
// (base on the x-axis, axis of symmetry on the y-axis): the pentagon is given
// by the five vertices listed on the page, consecutive vertices are checked
// to differ by s e(72k deg) (so they are the vertices, in counterclockwise
// order, of the regular pentagon of side s), and a point q is in the closed
// pentagon iff cross(b - a, q - a) >= 0 for every side a -> b. The squares
// are [-1/2, 1/2] x [0, 1] and [-1/2, 1/2] x [1, 2].
function dominoCheck(P: Prob) {
  const K = P.K;
  const s = P.sX;
  if (P.N !== 4 || P.M !== 5) throw new Error("the domino is for 4/5/2");
  const c72 = K.cosPi(qi(2, 5));
  const s72 = K.sinPi(qi(2, 5));
  const s36 = K.sinPi(qi(1, 5));
  const H = K.reduce(K.mul(s, K.add(s72, s36)));
  const xs = K.reduce(K.mul(s, K.add(K.c(qi(1, 2)), c72)));
  const ys = K.reduce(K.mul(s, s72));
  const hs = K.scale(s, qi(1, 2));
  const neg = (a: Q[]) => K.scale(a, qi(-1));
  const V: P2[] = [[neg(hs), K.c(0)], [hs, K.c(0)], [xs, ys], [K.c(0), H], [neg(xs), ys]];
  for (let k = 0; k < 5; k++) {
    const a = V[k];
    const b = V[(k + 1) % 5];
    const dx = K.sub(b[0], a[0]);
    const dy = K.sub(b[1], a[1]);
    const wx = K.reduce(K.mul(s, K.cosPi(qi(2 * k, 5))));
    const wy = K.reduce(K.mul(s, K.sinPi(qi(2 * k, 5))));
    if (!K.isZero(K.sub(dx, wx)) || !K.isZero(K.sub(dy, wy))) throw new Error(`domino: side ${k} is not s e(${72 * k} deg)`);
  }
  const pt = (x: Q, y: Q): P2 => [K.c(x), K.c(y)];
  const h = qi(1, 2);
  const sqA: P2[] = [pt(qneg(h), qi(0)), pt(h, qi(0)), pt(h, qi(1)), pt(qneg(h), qi(1))];
  const sqB: P2[] = [pt(qneg(h), qi(1)), pt(h, qi(1)), pt(h, qi(2)), pt(qneg(h), qi(2))];
  let contacts = 0;
  for (const q of [...sqA, ...sqB]) {
    for (let k = 0; k < 5; k++) {
      const a = V[k];
      const b = V[(k + 1) % 5];
      const cr = K.reduce(K.sub(K.mul(K.sub(b[0], a[0]), K.sub(q[1], a[1])), K.mul(K.sub(b[1], a[1]), K.sub(q[0], a[0]))));
      const sg = K.sign(cr);
      if (sg < 0) throw new Error("domino: a corner is outside the pentagon");
      if (sg === 0) contacts++;
    }
  }
  // separation by the line y = 1: max y over A <= min y over B (rationals)
  const ymaxA = sqA.map((q) => q[1][0]).reduce(qmax);
  const yminB = sqB.map((q) => q[1][0]).reduce(qmin);
  if (qcmp(ymaxA, yminB) > 0) throw new Error("domino: squares not separated");
  const onA = sqA.filter((q) => qeq(q[1][0], ymaxA)).length;
  const onB = sqB.filter((q) => qeq(q[1][0], yminB)).length;
  let common = 0;
  for (const a of sqA) for (const b of sqB) if (qeq(a[0][0], b[0][0]) && qeq(a[1][0], b[1][0])) common++;
  return {
    pair: "domino",
    frame: "base on the x-axis",
    vertexContactsWithEdges: contacts,
    piecesTouch: qeq(ymaxA, yminB),
    verticesOnLine: [onA, onB] as [number, number],
    commonVertices: common,
  };
}

type ConsReport = { pair: string; vertexContactsWithEdges: number; piecesTouch: boolean; verticesOnLine: [number, number]; commonVertices: number };
function checkClaim(nm: string, r: ConsReport, c: Claim) {
  const where = `${nm} ${r.pair}`;
  if (c.contacts !== undefined && r.vertexContactsWithEdges !== c.contacts)
    throw new Error(`${where}: ${r.vertexContactsWithEdges} contacts, page says ${c.contacts}`);
  if (c.onLine !== undefined) {
    if (!r.piecesTouch) throw new Error(`${where}: the pieces do not touch`);
    if (r.verticesOnLine[0] !== c.onLine[0] || r.verticesOnLine[1] !== c.onLine[1])
      throw new Error(`${where}: vertices on the line ${r.verticesOnLine}, page says ${c.onLine}`);
  }
  if (c.common !== undefined && r.commonVertices !== c.common)
    throw new Error(`${where}: ${r.commonVertices} common vertices, page says ${c.common}`);
}

// ====================================== closed forms printed on the pages
function identities(nm: string, P: Prob): number {
  const K = P.K;
  const s = P.sX;
  const eq = (a: Q[], b: Q[], what: string) => {
    if (!K.isZero(K.sub(a, b))) throw new Error("identity fails: " + what);
  };
  const sqrt5 = () => K.sub(K.scale(K.cosPi(qi(1, 5)), qi(4)), K.c(1));
  const tan18 = () => tanX(K, qi(1, 10));
  if (nm === "4/5/2") {
    eq(s, K.add(K.scale(tan18(), qi(4)), K.sub(sqrt5(), K.c(2))), "4 tan 18 + sqrt5 - 2");
    // 4 tan 18 = 4 sqrt(1 - 2/sqrt5): sqrt5 > 0 with square 5, tan 18 > 0, and
    // sqrt5 tan^2 18 = sqrt5 - 2
    eq(K.reduce(K.mul(sqrt5(), sqrt5())), K.c(5), "sqrt5^2 = 5");
    if (K.sign(sqrt5()) !== 1 || K.sign(tan18()) !== 1) throw new Error("identity fails: signs of sqrt5, tan 18");
    eq(K.reduce(K.mul(sqrt5(), K.mul(tan18(), tan18()))), K.sub(sqrt5(), K.c(2)), "tan^2 18 = 1 - 2/sqrt5");
    const h = K.reduce(K.mul(s, K.add(K.sinPi(qi(1, 5)), K.sinPi(qi(2, 5)))));
    eq(h, K.add(K.c(2), K.scale(tanX(K, qi(1, 5)), qi(1, 2))), "height 2 + tan(36)/2");
    const w = K.reduce(K.mul(K.mul(s, P.RMx), K.add(K.c(1), K.cosPi(qi(1, 5)))));
    eq(w, K.add(P.GX("e", qi(0), false), P.GX("e", qi(-1, 5), false)), "s* R_5 (1 + cos 36) = G_e(0) + G_e(-36)");
    return 6;
  }
  if (nm === "5/6/2") {
    eq(s, K.reduce(K.add(P.RNx, K.mul(P.RNx, K.cosPi(qi(1, 5))))), "R_5 + r_5");
    eq(K.reduce(K.scale(K.mul(s, tan18()), qi(2))), K.c(1), "cot(18)/2");
    return 2;
  }
  if (nm === "6/5/2") {
    eq(s, K.add(K.reduce(K.mul(sqrt3X(K), K.sub(sqrt5(), K.c(1)))), tan18()), "sqrt3 (sqrt5 - 1) + tan 18");
    // g* = sqrt3/2 + (sin 18 cos 24 + sin 54 cos 12)/sin 72 = G_e(18) = G_e(-18),
    // and s* = (2 sin 36 / cos 18) g* = 4 sin 18 g*
    const num = K.add(K.mul(K.sinPi(qi(1, 10)), K.cosPi(qi(2, 15))), K.mul(K.sinPi(qi(3, 10)), K.cosPi(qi(1, 15))));
    const g = K.add(K.scale(sqrt3X(K), qi(1, 2)), K.div(K.reduce(num), K.sinPi(qi(2, 5))));
    eq(g, P.GX("e", qi(1, 10), false), "g* = G_e(18)");
    eq(g, P.GX("e", qi(-1, 10), false), "g* = G_e(-18)");
    eq(s, K.div(K.reduce(K.mul(K.scale(K.sinPi(qi(1, 5)), qi(2)), g)), K.cosPi(qi(1, 10))), "s* = (2 sin 36 / cos 18) g*");
    eq(s, K.reduce(K.mul(K.scale(K.sinPi(qi(1, 10)), qi(4)), g)), "s* = 4 sin 18 g*");
    return 5;
  }
  if (nm === "7/6/2") {
    eq(K.reduce(K.mul(s, K.cosPi(qi(1, 42)))), P.GX("e", qi(1, 42), false), "s* cos(pi/42) = G_e(pi/42)");
    eq(P.GX("e", qi(1, 42), false), P.GX("-", qi(1, 42), false), "G_e(pi/42) = G_-(pi/42)");
    return 2;
  }
  return 0;
}

// ================================================================ main
const here = dirname(fileURLToPath(import.meta.url));
// test hooks (used only by python/test_mutations.py): another certificate
// directory, a rational shift of s*, and the domino alone, to show that wrong
// inputs fail
const certDir = process.env.TWO_PIECES_CERT_DIR ?? join(here, "..", "certificates");
const sShift = process.env.TWO_PIECES_S_SHIFT;
// TWO_PIECES_DOMINO_ONLY: check only the domino of 4/5/2 (so that a test can
// show that this check alone rejects a shifted s*)
const dominoOnly = !!process.env.TWO_PIECES_DOMINO_ONLY;
if (process.env.TWO_PIECES_CERT_DIR || sShift || dominoOnly) console.log("TEST MODE: inputs altered on purpose");
const want = process.argv.slice(2).filter((a) => a in SPECS);
const names = want.length ? want : Object.keys(SPECS);
for (const nm of names) {
  const t0 = Date.now();
  const sp = SPECS[nm];
  const P = new Prob(sp);
  const out: any = { problem: nm, s_star: ivNum(P.sI.lo).toFixed(13) };
  if (dominoOnly) {
    if (!sp.domino) continue;
    out.constructions = [dominoCheck(P)];
    console.log(JSON.stringify(out));
    continue;
  }
  const cons: ConsReport[] = sp.corners.map(([X, Y, t]) => constructionCheck(P, X, Y, t));
  if (sp.domino) cons.push(dominoCheck(P));
  // with a shifted s* (test mode) the identities and the exact contact
  // pattern (which holds only at s* itself) would fail first; they are
  // skipped there, except for 5/6/2, so that the other checks must fail
  const pageClaims = !sShift || nm === "5/6/2";
  out.constructions = cons.map((r) => {
    const c = sp.claims?.[r.pair];
    if (pageClaims && c) checkClaim(nm, r, c);
    return { ...r, pageClaimsChecked: pageClaims && c !== undefined };
  });
  if (pageClaims) out.identities = identities(nm, P);
  if (sp.cert) {
    const cert = JSON.parse(readFileSync(join(certDir, sp.cert), "utf8"));
    out.lemma7 = checkCert(P, cert);
  }
  out.seconds = (Date.now() - t0) / 1000;
  console.log(JSON.stringify(out));
}
console.log("CHECKER 2: ALL CHECKS PASSED: " + names.join(", "));
