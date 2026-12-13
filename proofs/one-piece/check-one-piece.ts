/**
 * Exact checker 2 (TypeScript, BigInt only) for docs/proofs/one-piece.md.
 *
 * Written independently of check_one_piece.py, with a different formulation:
 *  - points of the plane are elements of the cyclotomic field Q(zeta_n) read as
 *    complex numbers (zeta = e^(2 pi i/n), n = 4 L, L = lcm(N, M));
 *  - the container is built from PolyPack's vertex formula and its sides are
 *    the segments between consecutive vertices; the outward normal of side j
 *    (from vertex j-1 to vertex j) is -i (W_j - W_{j-1}); the piece is built
 *    from PolyPack's pose formula;
 *  - the certificate weights are cross products of the side normals;
 *  - containment is tested by the sign of cross(W_j - W_{j-1}, Q - W_{j-1}) for
 *    every container side and every piece vertex Q;
 *  - Phi_n is computed by the Mobius product formula;
 *  - signs of real field elements are decided by evaluating the polynomial in
 *    zeta with complex interval arithmetic (fixed-point BigInt intervals with
 *    outward rounding; pi from pi/4 = atan(1/2) + atan(1/3); cos and sin of
 *    2 pi/n from their alternating Taylor series).
 *
 * It establishes, for every case of certificates.json (after checking that the
 * certificate is well formed: integer indices in range, theta_star 0 or 1):
 *  (C1) the weights lambda_i > 0 and sum lambda_i nu_{j_i} = 0;
 *  (C2) G(theta*) > 0 and G(theta_o) > G(theta*), G(theta) = sum lambda_i <v_{k_i}(theta), nu_{j_i}>;
 *  (C3) the placement defined by the pins lies in the closed container of
 *       circumradius r* = G(theta*) / (kappa sum lambda), touching exactly at the
 *       listed tight pairs (side, vertex);
 * and prints the score s* = r* |W_1 - W_0| / |v_1 - v_0| to 30 decimals.
 *
 * Usage: npx tsx proofs/one-piece/check-one-piece.ts [certificates.json]
 * Exit status 0 iff every check passes.
 */
import { readFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));

function fail(msg: string): never {
  throw new Error(msg);
}

// ---------------------------------------------------------------------------
// BigInt helpers
// ---------------------------------------------------------------------------
const abs = (x: bigint) => (x < 0n ? -x : x);
function gcdBig(a: bigint, b: bigint): bigint {
  a = abs(a);
  b = abs(b);
  while (b) [a, b] = [b, a % b];
  return a;
}
const floorDiv = (a: bigint, b: bigint) => {
  // b > 0
  const q = a / b;
  return a % b !== 0n && a < 0n ? q - 1n : q;
};
const ceilDiv = (a: bigint, b: bigint) => -floorDiv(-a, b);

// ---------------------------------------------------------------------------
// Cyclotomic polynomial by the Mobius product formula
// ---------------------------------------------------------------------------
function mobius(n: number): number {
  let m = n;
  let res = 1;
  for (let p = 2; p * p <= m; p++) {
    if (m % p === 0) {
      m /= p;
      if (m % p === 0) return 0;
      res = -res;
    }
  }
  if (m > 1) res = -res;
  return res;
}
function polyMul(a: bigint[], b: bigint[]): bigint[] {
  const out = new Array<bigint>(a.length + b.length - 1).fill(0n);
  for (let i = 0; i < a.length; i++) if (a[i]) for (let j = 0; j < b.length; j++) out[i + j] += a[i] * b[j];
  return out;
}
function polyDivExact(a: bigint[], b: bigint[]): bigint[] {
  // b monic up to sign of leading coefficient 1 or -1
  const r = a.slice();
  const db = b.length - 1;
  const lead = b[db];
  if (lead !== 1n && lead !== -1n) fail("divisor not monic");
  const q = new Array<bigint>(r.length - db).fill(0n);
  for (let i = r.length - 1; i >= db; i--) {
    const c = r[i] * lead; // divide by +-1
    if (c) {
      q[i - db] = c;
      for (let k = 0; k <= db; k++) r[i - db + k] -= c * b[k];
    }
  }
  if (r.some((x) => x !== 0n)) fail("cyclotomic division not exact");
  return q;
}
function cyclotomicMobius(n: number): bigint[] {
  let num: bigint[] = [1n];
  let den: bigint[] = [1n];
  for (let d = 1; d <= n; d++) {
    if (n % d) continue;
    const mu = mobius(n / d);
    if (mu === 0) continue;
    const f = new Array<bigint>(d + 1).fill(0n);
    f[0] = -1n;
    f[d] = 1n; // x^d - 1
    if (mu === 1) num = polyMul(num, f);
    else den = polyMul(den, f);
  }
  return polyDivExact(num, den);
}

// ---------------------------------------------------------------------------
// Field Q(zeta_n), elements c / d with c an integer vector of length D
// ---------------------------------------------------------------------------
interface El {
  c: bigint[];
  d: bigint;
}
class Cyclo {
  readonly n: number;
  readonly D: number;
  readonly phi: bigint[];
  constructor(n: number) {
    this.n = n;
    this.phi = cyclotomicMobius(n);
    this.D = this.phi.length - 1;
    if (this.phi[this.D] !== 1n) fail("Phi_n not monic");
  }
  /** reduce a vector indexed by exponents (any length) modulo zeta^n = 1 and Phi_n */
  private reduce(v: bigint[], d: bigint): El {
    const n = this.n;
    const w = new Array<bigint>(n).fill(0n);
    for (let e = 0; e < v.length; e++) if (v[e]) w[e % n] += v[e];
    const D = this.D;
    for (let e = n - 1; e >= D; e--) {
      const c = w[e];
      if (!c) continue;
      for (let i = 0; i <= D; i++) w[e - D + i] -= c * this.phi[i];
    }
    return this.normal(w.slice(0, D), d);
  }
  private normal(c: bigint[], d: bigint): El {
    if (d < 0n) {
      c = c.map((x) => -x);
      d = -d;
    }
    let g = d;
    for (const x of c) {
      if (g === 1n) break;
      if (x) g = gcdBig(g, x);
    }
    return g === 1n ? { c, d } : { c: c.map((x) => x / g), d: d / g };
  }
  zetaPow(e: number, coef = 1n, d = 1n): El {
    const v = new Array<bigint>(this.n).fill(0n);
    v[((e % this.n) + this.n) % this.n] = coef;
    return this.reduce(v, d);
  }
  int(k: bigint): El {
    return this.zetaPow(0, k);
  }
  add(x: El, y: El): El {
    return this.normal(
      x.c.map((a, i) => a * y.d + y.c[i] * x.d),
      x.d * y.d,
    );
  }
  sub(x: El, y: El): El {
    return this.add(x, { c: y.c.map((a) => -a), d: y.d });
  }
  mul(x: El, y: El): El {
    const D = this.D;
    const v = new Array<bigint>(2 * D - 1).fill(0n);
    for (let i = 0; i < D; i++) if (x.c[i]) for (let j = 0; j < D; j++) if (y.c[j]) v[i + j] += x.c[i] * y.c[j];
    return this.reduce(v, x.d * y.d);
  }
  scale(x: El, k: bigint): El {
    return this.normal(
      x.c.map((a) => a * k),
      x.d,
    );
  }
  conj(x: El): El {
    const v = new Array<bigint>(this.n).fill(0n);
    for (let e = 0; e < this.D; e++) if (x.c[e]) v[(this.n - e) % this.n] += x.c[e];
    return this.reduce(v, x.d);
  }
  isZero(x: El): boolean {
    return x.c.every((a) => a === 0n);
  }
  eq(x: El, y: El): boolean {
    return this.isZero(this.sub(x, y));
  }
  /** i = zeta^(n/4) */
  get I(): El {
    return this.zetaPow(this.n / 4);
  }
  re(z: El): El {
    return this.scale2(this.add(z, this.conj(z)));
  }
  im(z: El): El {
    // (z - conj z) / (2i) = (z - conj z) * (-i) / 2, -i = zeta^(3n/4)
    return this.scale2(this.mul(this.sub(z, this.conj(z)), this.zetaPow((3 * this.n) / 4)));
  }
  private scale2(x: El): El {
    return this.normal(x.c, x.d * 2n);
  }
  dot(a: El, b: El): El {
    return this.re(this.mul(this.conj(a), b));
  }
  cross(a: El, b: El): El {
    return this.im(this.mul(this.conj(a), b));
  }
}

// ---------------------------------------------------------------------------
// Fixed-point interval arithmetic: [lo, hi] * 2^-p, outward rounding
// ---------------------------------------------------------------------------
interface Iv {
  lo: bigint;
  hi: bigint;
}
class IA {
  constructor(readonly p: bigint) {}
  get one(): bigint {
    return 1n << this.p;
  }
  fromRatio(a: bigint, b: bigint): Iv {
    // a/b, b > 0
    return { lo: floorDiv(a << this.p, b), hi: ceilDiv(a << this.p, b) };
  }
  add(x: Iv, y: Iv): Iv {
    return { lo: x.lo + y.lo, hi: x.hi + y.hi };
  }
  neg(x: Iv): Iv {
    return { lo: -x.hi, hi: -x.lo };
  }
  sub(x: Iv, y: Iv): Iv {
    return this.add(x, this.neg(y));
  }
  mul(x: Iv, y: Iv): Iv {
    const ps = [x.lo * y.lo, x.lo * y.hi, x.hi * y.lo, x.hi * y.hi];
    let mn = ps[0];
    let mx = ps[0];
    for (const v of ps) {
      if (v < mn) mn = v;
      if (v > mx) mx = v;
    }
    const s = 1n << this.p;
    return { lo: floorDiv(mn, s), hi: ceilDiv(mx, s) };
  }
  mulInt(x: Iv, k: bigint): Iv {
    return k >= 0n ? { lo: x.lo * k, hi: x.hi * k } : { lo: x.hi * k, hi: x.lo * k };
  }
  hull(x: Iv, y: Iv): Iv {
    return { lo: x.lo < y.lo ? x.lo : y.lo, hi: x.hi > y.hi ? x.hi : y.hi };
  }
  div(x: Iv, y: Iv): Iv {
    if (y.lo <= 0n) fail("interval division by a non-positive interval");
    const s = 1n << this.p;
    const cands = [
      [x.lo, y.lo],
      [x.lo, y.hi],
      [x.hi, y.lo],
      [x.hi, y.hi],
    ];
    let lo: bigint | null = null;
    let hi: bigint | null = null;
    for (const [a, b] of cands) {
      const l = floorDiv(a * s, b);
      const h = ceilDiv(a * s, b);
      if (lo === null || l < lo) lo = l;
      if (hi === null || h > hi) hi = h;
    }
    return { lo: lo!, hi: hi! };
  }
  sqrt(x: Iv): Iv {
    // sqrt of x * 2^-p: isqrt(x << p) gives the 2^-p fixed point
    if (x.lo < 0n) fail("sqrt of a negative interval");
    const isqrt = (v: bigint) => {
      if (v < 2n) return v;
      // Newton's method from a power of two above the root
      let r = 1n << BigInt(Math.ceil(v.toString(2).length / 2));
      while (true) {
        const nr = (r + v / r) >> 1n;
        if (nr >= r) break;
        r = nr;
      }
      while (r * r > v) r--;
      while ((r + 1n) * (r + 1n) <= v) r++;
      return r;
    };
    const lo = isqrt(x.lo << this.p);
    let hi = isqrt(x.hi << this.p);
    if (hi * hi < x.hi << this.p) hi += 1n;
    return { lo, hi };
  }
}

/** pi/4 = atan(1/2) + atan(1/3); atan(1/q) = sum (-1)^k / ((2k+1) q^(2k+1)), alternating and decreasing */
function piInterval(ia: IA): Iv {
  const atanInv = (q: bigint): Iv => {
    let acc: Iv = { lo: 0n, hi: 0n };
    let prev: Iv | null = null;
    for (let k = 0n; ; k++) {
      const den = (2n * k + 1n) * q ** (2n * k + 1n);
      const t = ia.fromRatio(1n, den);
      const next = k % 2n === 0n ? ia.add(acc, t) : ia.sub(acc, t);
      if (prev !== null && t.hi < 4n) {
        // the value lies between consecutive partial sums
        return ia.hull(acc, next);
      }
      prev = acc;
      acc = next;
    }
  };
  const s = ia.add(atanInv(2n), atanInv(3n));
  return ia.mulInt(s, 4n);
}

/** cos and sin of y in [ylo, yhi] subset (0, 1): alternating Taylor series bracket; cos decreasing, sin increasing */
function cosSin(ia: IA, y: Iv): { c: Iv; s: Iv } {
  if (y.lo <= 0n || y.hi >= ia.one) fail("angle outside (0, 1)");
  const series = (yv: bigint, start: number): [bigint, bigint] => {
    // partial sums S_0, S_1, ... of sum_k (-1)^k y^(2k+start)/(2k+start)! at the point yv, each
    // enclosed by interval arithmetic. For 0 < y < 1 the terms decrease, so the even-indexed partial
    // sums are upper bounds and the odd-indexed ones lower bounds of the series.
    const yi: Iv = { lo: yv, hi: yv };
    let term: Iv = start === 0 ? { lo: ia.one, hi: ia.one } : yi;
    let acc: Iv = { lo: 0n, hi: 0n };
    const sums: Iv[] = [];
    for (let k = 0; ; k++) {
      acc = k % 2 === 0 ? ia.add(acc, term) : ia.sub(acc, term);
      sums.push(acc);
      if (k >= 2 && term.hi < 2n) break;
      const a = BigInt(2 * k + start + 1);
      const b = BigInt(2 * k + start + 2);
      term = ia.div(ia.mul(ia.mul(term, yi), yi), ia.fromRatio(a * b, 1n));
    }
    const last = sums.length - 1;
    const up = last % 2 === 0 ? sums[last] : sums[last - 1];
    const low = last % 2 === 1 ? sums[last] : sums[last - 1];
    return [low.lo, up.hi];
  };
  const [cLow] = series(y.hi, 0); // cos(y) >= cos(yhi) >= lower partial sum at yhi
  const [, cUp] = series(y.lo, 0); // cos(y) <= cos(ylo) <= upper partial sum at ylo
  const [sLow] = series(y.lo, 1);
  const [, sUp] = series(y.hi, 1);
  return { c: { lo: cLow, hi: cUp }, s: { lo: sLow, hi: sUp } };
}

interface CIv {
  re: Iv;
  im: Iv;
}
class Evaluator {
  readonly ia: IA;
  readonly pows: CIv[];
  constructor(
    readonly F: Cyclo,
    readonly bits: number,
  ) {
    const ia = new IA(BigInt(bits));
    this.ia = ia;
    const pi = piInterval(ia);
    // y = 2 pi / n
    const y: Iv = ia.div(ia.mulInt(pi, 2n), ia.fromRatio(BigInt(F.n), 1n));
    const { c, s } = cosSin(ia, y);
    const z: CIv = { re: c, im: s };
    const pows: CIv[] = [{ re: { lo: ia.one, hi: ia.one }, im: { lo: 0n, hi: 0n } }];
    for (let e = 1; e < F.D; e++) {
      const a = pows[e - 1];
      pows.push({
        re: ia.sub(ia.mul(a.re, z.re), ia.mul(a.im, z.im)),
        im: ia.add(ia.mul(a.re, z.im), ia.mul(a.im, z.re)),
      });
    }
    this.pows = pows;
  }
  /** enclosure of x (as a complex number), before division by x.d */
  evalNum(x: El): CIv {
    const ia = this.ia;
    let re: Iv = { lo: 0n, hi: 0n };
    let im: Iv = { lo: 0n, hi: 0n };
    for (let e = 0; e < this.F.D; e++) {
      const k = x.c[e];
      if (!k) continue;
      re = ia.add(re, ia.mulInt(this.pows[e].re, k));
      im = ia.add(im, ia.mulInt(this.pows[e].im, k));
    }
    return { re, im };
  }
  value(x: El): Iv {
    const v = this.evalNum(x);
    return this.ia.div(v.re, this.ia.fromRatio(x.d, 1n));
  }
}

class Signer {
  private evs = new Map<number, Evaluator>();
  constructor(readonly F: Cyclo) {}
  ev(bits: number): Evaluator {
    let e = this.evs.get(bits);
    if (!e) {
      e = new Evaluator(this.F, bits);
      this.evs.set(bits, e);
    }
    return e;
  }
  /** exact sign of a real field element */
  sign(x: El): number {
    if (!this.F.eq(x, this.F.conj(x))) fail("element is not real");
    if (this.F.isZero(x)) return 0;
    for (let bits = 160; bits <= 5120; bits *= 2) {
      const v = this.ev(bits).evalNum(x);
      if (v.im.lo > 0n || v.im.hi < 0n) fail("imaginary part of a real element does not contain 0");
      if (v.re.lo > 0n) return 1;
      if (v.re.hi < 0n) return -1;
    }
    fail("sign undecided");
  }
}

function toDecimal(ia: IA, x: Iv, digits: number): [string, string] {
  const f = (v: bigint, up: boolean) => {
    const scaled = v * 10n ** BigInt(digits);
    const q = up ? ceilDiv(scaled, ia.one) : floorDiv(scaled, ia.one);
    const s = (q < 0n ? -q : q).toString().padStart(digits + 1, "0");
    return (q < 0n ? "-" : "") + s.slice(0, s.length - digits) + "." + s.slice(s.length - digits);
  };
  return [f(x.lo, false), f(x.hi, true)];
}

// ---------------------------------------------------------------------------
// Closed forms of the inradius rho* printed on the page (listed pairs): rho* = num/den.
// In this file's formulation rho* = r* cos(pi/M) = G(theta*) cos(pi/M) / (kappa sum lambda).
// ---------------------------------------------------------------------------
type Ex = { F: Cyclo; v: El };
type Tools = {
  c: (a: number, b: number) => Ex;
  s: (a: number, b: number) => Ex;
  k: (q: number) => Ex;
  add: (...xs: Ex[]) => Ex;
  sub: (x: Ex, y: Ex) => Ex;
  mul: (...xs: Ex[]) => Ex;
};
const CLOSED_RHO: Record<string, (t: Tools) => [Ex, Ex]> = {
  "3/7": ({ c, add, mul }) => [mul(c(1, 7), add(c(1, 21), c(2, 7))), add(c(1, 7), c(2, 7))],
  "4/7": ({ c, s, k, add, sub, mul }) => [mul(c(1, 7), c(1, 28)), mul(add(k(1), s(1, 14)), sub(c(1, 14), s(1, 14)))],
  "5/7": ({ c, add, mul }) => [add(mul(c(3, 7), c(3, 35)), mul(c(2, 7), c(1, 35))), add(c(3, 7), c(2, 7))],
  "6/7": ({ c, add, mul }) => [add(mul(c(3, 7), c(5, 42)), mul(c(2, 7), c(1, 14))), add(c(3, 7), c(2, 7))],
  "7/3": ({ c, k, add, mul }) => [add(c(1, 7), mul(k(2), c(1, 21))), k(3)],
  "7/4": ({ c, k, mul }) => [mul(c(1, 14), c(1, 28)), k(1)],
  "7/5": ({ c, add, mul }) => [add(mul(c(2, 5), c(3, 35)), mul(c(1, 5), c(1, 35))), add(c(2, 5), c(1, 5))],
  "7/6": ({ c, k, mul }) => [mul(c(1, 14), c(1, 42)), k(1)],
  "8/3": ({ c, k, add, mul }) => [add(c(1, 8), mul(k(2), c(1, 24))), k(3)],
  "7/8": ({ c, k, mul }) => [mul(c(1, 14), c(1, 56)), k(1)],
  "8/7": ({ c, add, mul }) => [add(mul(c(3, 7), c(5, 56)), mul(c(2, 7), c(3, 56))), add(c(3, 7), c(2, 7))],
};
function tools(F: Cyclo, L: number): Tools {
  // angle pi a/b = (2L a/b) units of w = 2 pi/n; cos x = (z^x + z^-x)/2 and sin x = Im z^x
  const units = (a: number, b: number) => {
    const x = (2 * L * a) / b;
    if (!Number.isInteger(x)) fail("closed-form angle not in the field");
    return x;
  };
  const wrap = (v: El): Ex => ({ F, v });
  return {
    c: (a, b) => wrap(F.re(F.zetaPow(units(a, b)))),
    s: (a, b) => wrap(F.im(F.zetaPow(units(a, b)))),
    k: (q) => wrap(F.int(BigInt(q))),
    add: (...xs) => wrap(xs.slice(1).reduce((acc, x) => F.add(acc, x.v), xs[0].v)),
    sub: (x, y) => wrap(F.sub(x.v, y.v)),
    mul: (...xs) => wrap(xs.slice(1).reduce((acc, x) => F.mul(acc, x.v), xs[0].v)),
  };
}

// ---------------------------------------------------------------------------
// One case
// ---------------------------------------------------------------------------
interface Case {
  N: number;
  M: number;
  L: number;
  theta_star: 0 | 1;
  support: number[];
  vertices: number[];
  pins: [number, number][];
  tight: [number, number][];
  role: string;
}

const gcdNum = (a: number, b: number): number => (b ? gcdNum(b, a % b) : a);

/** Shape of a certificate: integer fields in range, theta_star an end of [0, pi/L]. */
function validateCase(cs: Case): void {
  const isInt = (x: unknown): x is number => typeof x === "number" && Number.isInteger(x);
  const { N, M } = cs;
  if (!isInt(N) || !isInt(M) || N < 3 || M < 3 || N === M) fail("N, M must be integers >= 3, N != M");
  if (!isInt(cs.L)) fail("L must be an integer");
  if (cs.theta_star !== 0 && cs.theta_star !== 1) fail("theta_star must be 0 (theta* = 0) or 1 (theta* = pi/L)");
  if (!Array.isArray(cs.support) || !Array.isArray(cs.vertices)) fail("support and vertices must be arrays");
  if (cs.support.length !== cs.vertices.length) fail("support and vertices differ in length");
  if (!cs.support.every((j) => isInt(j) && j >= 0 && j < M)) fail("a support side index is out of range");
  if (!cs.vertices.every((k) => isInt(k) && k >= 0 && k < N)) fail("a support vertex index is out of range");
  for (let i = 1; i < cs.support.length; i++)
    if (!(cs.support[i - 1] < cs.support[i])) fail("support sides must be strictly increasing");
  const pairOk = (p: unknown) =>
    Array.isArray(p) && p.length === 2 && isInt(p[0]) && isInt(p[1]) && p[0] >= 0 && p[0] < M && p[1] >= 0 && p[1] < N;
  if (!Array.isArray(cs.pins) || cs.pins.length !== 2 || !cs.pins.every(pairOk))
    fail("pins must be two (side, vertex) pairs in range");
  if (!Array.isArray(cs.tight) || !cs.tight.every(pairOk)) fail("tight contacts must be (side, vertex) pairs in range");
}

function checkCase(cs: Case): { key: string; lo: string; hi: string; tight: number; closed: boolean } {
  validateCase(cs);
  const { N, M, L } = cs;
  if (L !== (N * M) / gcdNum(N, M)) fail("L is not lcm(N, M)");
  const n = 4 * L;
  const F = new Cyclo(n);
  const sg = new Signer(F);
  // angles in units of w = 2 pi/n = pi/(2L): pi/2 = L, pi/M = 2L/M, 2 pi k/M = 4Lk/M
  const W = (k: number) => F.zetaPow(-L + (2 * L) / M + (4 * L * k) / M); // PolyPack container vertex, unit circumradius
  const v = (q: number, k: number) => F.zetaPow(q + L + (4 * L * k) / N); // PolyPack piece vertex, unit circumradius
  const minusI = F.zetaPow(3 * L);
  const nu = (j: number) => F.mul(minusI, F.sub(W(((j % M) + M) % M), W((((j - 1) % M) + M) % M)));
  // kappa_j = <W_j, nu_j>: the side line is <x, nu_j> = r kappa for the container of circumradius r
  const kappa = F.dot(W(0), nu(0));
  for (let j = 0; j < M; j++) {
    if (!F.eq(F.dot(W(j), nu(j)), kappa) || !F.eq(F.dot(W((j + M - 1) % M), nu(j)), kappa))
      fail("side line constant differs");
  }
  if (sg.sign(kappa) !== 1) fail("kappa not positive");
  const qStar = 2 * cs.theta_star;
  const qOther = 2 - qStar;

  // (C1)
  const js = cs.support;
  const ks = cs.vertices;
  let lam: El[];
  if (js.length === 3) {
    const [a, b, c] = js.map(nu);
    lam = [F.cross(b, c), F.cross(c, a), F.cross(a, b)];
    for (const l of lam) if (sg.sign(l) !== 1) fail("weight not positive");
  } else if (js.length === 2) {
    if (!F.isZero(F.add(nu(js[0]), nu(js[1])))) fail("pair not antipodal");
    lam = [F.int(1n), F.int(1n)];
  } else fail("support size");
  let bal = F.int(0n);
  js.forEach((j, i) => (bal = F.add(bal, F.mul(lam[i], nu(j)))));
  if (!F.isZero(bal)) fail("weights not balanced");
  // (C2)
  const G = (q: number) => {
    let s = F.int(0n);
    js.forEach((j, i) => (s = F.add(s, F.mul(lam[i], F.dot(v(q, ks[i]), nu(j))))));
    return s;
  };
  let Sl = F.int(0n);
  for (const l of lam) Sl = F.add(Sl, l);
  const Gs = G(qStar);
  const Go = G(qOther);
  if (sg.sign(Sl) !== 1) fail("weight sum not positive");
  if (sg.sign(Gs) !== 1) fail("G(theta*) not positive");
  if (sg.sign(F.sub(Go, Gs)) !== 1) fail("G(other endpoint) not larger");
  // (C3) placement from the pins: <t + v_k, nu_j> = r* kappa = Gs / Sl for both pins
  const [[j1, k1], [j2, k2]] = cs.pins;
  const a = nu(j1);
  const c = nu(j2);
  const crossAC = F.cross(a, c);
  if (sg.sign(crossAC) === 0) fail("pins have parallel normals");
  const beta1 = F.sub(Gs, F.mul(Sl, F.dot(v(qStar, k1), a)));
  const beta2 = F.sub(Gs, F.mul(Sl, F.dot(v(qStar, k2), c)));
  const tau = F.mul(F.I, F.sub(F.mul(beta2, a), F.mul(beta1, c))); // = Sl * crossAC * t
  const X = F.mul(Sl, crossAC);
  // scaled by Lambda = X kappa (real, non-zero): container vertices crossAC * Gs * W_k, piece kappa*tau + X*kappa*v_k
  const Wc = (k: number) => F.mul(F.mul(crossAC, Gs), W(((k % M) + M) % M));
  const Q = (k: number) => F.add(F.mul(kappa, tau), F.mul(F.mul(X, kappa), v(qStar, k)));
  const zeros: [number, number][] = [];
  for (let j = 0; j < M; j++) {
    const A = Wc(j - 1);
    const B = Wc(j);
    for (let k = 0; k < N; k++) {
      const cr = F.cross(F.sub(B, A), F.sub(Q(k), A));
      const s = sg.sign(cr);
      if (s < 0) fail(`vertex ${k} outside side ${j}`);
      if (s === 0) zeros.push([j, k]);
    }
  }
  const norm = (l: [number, number][]) =>
    l
      .map((p) => p.join(","))
      .sort()
      .join(";");
  if (norm(zeros) !== norm(cs.tight)) fail(`tight set differs: ${JSON.stringify(zeros)}`);
  // check the pin translation really satisfies the pins (sanity of the algebra)
  for (const [j, k] of cs.pins) {
    const lhs = F.dot(F.add(tau, F.mul(X, v(qStar, k))), nu(j)); // X <t + v_k, nu_j>
    if (!F.eq(lhs, F.mul(crossAC, Gs))) fail("pin equation fails");
  }
  // closed form of rho* on the page: num * kappa * Sl = den * Gs * cos(pi/M)
  let closed = false;
  const form = CLOSED_RHO[`${N}/${M}`];
  if (form) {
    const [num, den] = form(tools(F, L));
    if (sg.sign(den.v) === 0) fail("closed form has a zero denominator");
    const cosPiM = F.re(F.zetaPow((2 * L) / M));
    if (!F.eq(F.mul(num.v, F.mul(kappa, Sl)), F.mul(den.v, F.mul(Gs, cosPiM))))
      fail("closed form of rho* differs");
    closed = true;
  }
  // score: s*^2 = Gs^2 |W1-W0|^2 / (kappa^2 Sl^2 |v1-v0|^2)
  const side2 = F.dot(F.sub(W(1), W(0)), F.sub(W(1), W(0)));
  const pside2 = F.dot(F.sub(v(0, 1), v(0, 0)), F.sub(v(0, 1), v(0, 0)));
  const num = F.mul(F.mul(Gs, Gs), side2);
  const den = F.mul(F.mul(F.mul(kappa, kappa), F.mul(Sl, Sl)), pside2);
  const ev = sg.ev(640);
  const ia = ev.ia;
  const s2 = ia.div(ev.value(num), ev.value(den));
  const s = ia.sqrt(s2);
  const [lo, hi] = toDecimal(ia, s, 30);
  return { key: `${N}/${M}`, lo, hi, tight: zeros.length, closed };
}

// ---------------------------------------------------------------------------
function main() {
  const certPath = process.argv[2] ?? join(HERE, "certificates.json");
  const doc = JSON.parse(readFileSync(certPath, "utf8"));
  if (doc.format !== "polypack-one-piece-certificates/1") fail("unknown certificate format");
  const py = join(HERE, "results.json");
  const pyRes: Record<string, { score_lower_30: string; score_upper_30: string }> = {};
  if (existsSync(py)) {
    for (const r of JSON.parse(readFileSync(py, "utf8")).results) pyRes[`${r.N}/${r.M}`] = r;
  }
  let count = 0;
  let agreed = 0;
  for (const cs of doc.cases as Case[]) {
    const t0 = Date.now();
    const r = checkCase(cs);
    let cmp = "";
    const p = pyRes[r.key];
    if (p) {
      // the two enclosures must overlap (both are rigorous); compare as integers scaled by 10^30
      const scaled = (d: string) => {
        const [ip, fp = ""] = d.split(".");
        return BigInt(ip + fp.padEnd(30, "0").slice(0, 30));
      };
      const ok = !(scaled(r.hi) < scaled(p.score_lower_30) || scaled(p.score_upper_30) < scaled(r.lo));
      if (!ok) fail(`${r.key}: disagrees with results.json`);
      cmp = "; agrees with check_one_piece.py";
      agreed++;
    }
    const cf = r.closed ? "; closed form of rho* verified" : "";
    console.log(`${r.key}: OK  s* in [${r.lo}, ${r.hi}], ${r.tight} tight${cf}${cmp} (${Date.now() - t0} ms)`);
    count++;
  }
  console.log(`all ${count} cases verified (${agreed} compared with results.json)`);
}

try {
  main();
} catch (e) {
  console.error("FAILED:", (e as Error).message);
  process.exit(1);
}
