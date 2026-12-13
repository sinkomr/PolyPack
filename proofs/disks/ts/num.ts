/**
 * Checker B, numeric layer: interval arithmetic on a fixed binary grid, written independently of
 * checker A (proofs/disks/python).
 *
 * An interval is a pair of BigInts [L, H] standing for [L / 2^P, H / 2^P]. Every operation rounds
 * its lower end down and its upper end up, so the true value always lies inside. Rational constants
 * enter through `fromRat`. Floating point is used only to steer searches, never for a claim.
 */

export const P = 160n; // grid 2^-160
const ONE = 1n << P;

/** floor(a / b) for BigInts, b > 0 or b < 0. */
export function fdiv(a: bigint, b: bigint): bigint {
  if (b < 0n) {
    a = -a;
    b = -b;
  }
  const q = a / b;
  return a % b !== 0n && a < 0n ? q - 1n : q;
}

/** ceil(a / b). */
export function cdiv(a: bigint, b: bigint): bigint {
  return -fdiv(-a, b);
}

export function isqrt(n: bigint): bigint {
  if (n < 0n) throw new Error("isqrt of a negative number");
  if (n < 2n) return n;
  let x = BigInt(Math.floor(Math.sqrt(Number(n))));
  // Newton iterations from a float start, then exact correction
  for (;;) {
    const y = (x + n / x) >> 1n;
    if (y >= x - 1n && y <= x + 1n) {
      x = y;
      break;
    }
    x = y;
  }
  while (x * x > n) x -= 1n;
  while ((x + 1n) * (x + 1n) <= n) x += 1n;
  return x;
}

export class I {
  constructor(
    readonly L: bigint,
    readonly H: bigint,
  ) {
    if (L > H) throw new Error("empty interval");
  }
  static fromRat(n: bigint, d: bigint = 1n): I {
    return new I(fdiv(n * ONE, d), cdiv(n * ONE, d));
  }
  static ratRange(n1: bigint, d1: bigint, n2: bigint, d2: bigint): I {
    return new I(fdiv(n1 * ONE, d1), cdiv(n2 * ONE, d2));
  }
  static int(k: number | bigint): I {
    const b = BigInt(k);
    return new I(b * ONE, b * ONE);
  }
  add(o: I): I {
    return new I(this.L + o.L, this.H + o.H);
  }
  sub(o: I): I {
    return new I(this.L - o.H, this.H - o.L);
  }
  neg(): I {
    return new I(-this.H, -this.L);
  }
  mul(o: I): I {
    const p = [this.L * o.L, this.L * o.H, this.H * o.L, this.H * o.H];
    let lo = p[0],
      hi = p[0];
    for (const x of p) {
      if (x < lo) lo = x;
      if (x > hi) hi = x;
    }
    return new I(fdiv(lo, ONE), cdiv(hi, ONE));
  }
  scale(k: bigint): I {
    return k >= 0n ? new I(this.L * k, this.H * k) : new I(this.H * k, this.L * k);
  }
  divInt(k: bigint): I {
    if (k <= 0n) throw new Error("divInt by a nonpositive integer");
    return new I(fdiv(this.L, k), cdiv(this.H, k));
  }
  sq(): I {
    if (this.L >= 0n) return new I(fdiv(this.L * this.L, ONE), cdiv(this.H * this.H, ONE));
    if (this.H <= 0n) return new I(fdiv(this.H * this.H, ONE), cdiv(this.L * this.L, ONE));
    const m = -this.L > this.H ? this.L * this.L : this.H * this.H;
    return new I(0n, cdiv(m, ONE));
  }
  inv(): I {
    if (this.L <= 0n && this.H >= 0n) throw new Error("inverse of an interval containing 0");
    return new I(fdiv(ONE * ONE, this.H), cdiv(ONE * ONE, this.L));
  }
  div(o: I): I {
    return this.mul(o.inv());
  }
  /** sqrt of the nonnegative part. */
  sqrt(): I {
    if (this.H < 0n) throw new Error("sqrt of a negative interval");
    const lo = this.L > 0n ? isqrt(this.L * ONE) : 0n;
    let hi = isqrt(this.H * ONE);
    if (hi * hi < this.H * ONE) hi += 1n;
    return new I(lo, hi);
  }
  meet(o: I): I | null {
    const lo = this.L > o.L ? this.L : o.L;
    const hi = this.H < o.H ? this.H : o.H;
    return lo <= hi ? new I(lo, hi) : null;
  }
  pos(): boolean {
    return this.L > 0n;
  }
  negative(): boolean {
    return this.H < 0n;
  }
  /** Certified: this <= o everywhere. */
  le(o: I): boolean {
    return this.H <= o.L;
  }
  width(): bigint {
    return this.H - this.L;
  }
  lo(): number {
    return Number(this.L) / Number(ONE);
  }
  hi(): number {
    return Number(this.H) / Number(ONE);
  }
  toString(): string {
    return `[${this.lo()}, ${this.hi()}]`;
  }
  /**
   * The value rounded to `digits` places (half up), certified by the enclosure: x -> floor(10^d x + 1/2)
   * is nondecreasing, so if both ends round to the same integer, so does every value in between.
   * If they differ, the enclosure straddles a rounding boundary and no digits are claimed.
   */
  decimal(digits: number): string {
    const ten = 10n ** BigInt(digits);
    const rnd = (x: bigint) => fdiv(2n * x * ten + ONE, 2n * ONE); // floor(10^d x / 2^P + 1/2)
    const n = rnd(this.L);
    if (rnd(this.H) !== n) throw new Error("enclosure straddles a rounding boundary; refine it");
    const neg = n < 0n;
    const s = (neg ? -n : n).toString().padStart(digits + 1, "0");
    return (neg ? "-" : "") + s.slice(0, s.length - digits) + "." + s.slice(s.length - digits);
  }
}

export const ZERO = I.int(0);

/** Exact rational arctan(1/n) partial sum with alternating-series bounds, as an interval. */
function atanInv(n: bigint, terms: number): I {
  // sum_{k<terms} (-1)^k / ((2k+1) n^(2k+1)), error below the first omitted term, with its sign
  let num = 0n,
    den = 1n;
  for (let k = 0; k < terms; k++) {
    const kk = BigInt(k);
    const d = (2n * kk + 1n) * n ** (2n * kk + 1n);
    num = num * d + (k % 2 === 0 ? den : -den);
    den = den * d;
  }
  const kk = BigInt(terms);
  const nd = (2n * kk + 1n) * n ** (2n * kk + 1n);
  // next term magnitude 1/nd with sign (-1)^terms
  if (terms % 2 === 0) return I.ratRange(num, den, num * nd + den, den * nd);
  return I.ratRange(num * nd - den, den * nd, num, den);
}

let piCache: I | null = null;
/** pi = 4 (arctan(1/2) + arctan(1/3)) (Euler). */
export function pi(): I {
  if (!piCache) piCache = atanInv(2n, 140).add(atanInv(3n, 110)).scale(4n);
  return piCache;
}

/** Taylor sum of cos (start = 0) or sin (start = 1) for 0 <= x <= 4, with the Lagrange remainder. */
function taylor(x: I, start: number): I {
  if (x.L < 0n || x.H > 4n * ONE) throw new Error("taylor argument out of range");
  let term = I.int(1);
  for (let k = 1; k <= start; k++) term = term.mul(x).divInt(BigInt(k));
  let total = ZERO;
  let n = start;
  let sign = 1;
  const eps = 1n; // one grid unit
  for (;;) {
    total = sign > 0 ? total.add(term) : total.sub(term);
    term = term.mul(x).mul(x).divInt(BigInt((n + 1) * (n + 2)));
    n += 2;
    sign = -sign;
    if (term.H <= eps) return total.add(new I(-term.H - 1n, term.H + 1n));
  }
}

/** cos(2 pi a / b) and sin(2 pi a / b), any integers a, b > 0. */
export function cosTurn(a: number, b: number): I {
  let j = ((a % b) + b) % b;
  if (2 * j > b) j = b - j; // cos is even
  // x = 2 pi j / b in [0, pi]; use cos(x) = -cos(pi - x) above pi/2
  if (4 * j <= b) return taylor(pi().scale(BigInt(2 * j)).divInt(BigInt(b)), 0);
  return taylor(pi().scale(BigInt(b - 2 * j)).divInt(BigInt(b)), 0).neg();
}

export function sinTurn(a: number, b: number): I {
  // sin(2 pi a/b) = cos(2 pi (b - 4a) / (4b))
  return cosTurn(b - 4 * a, 4 * b);
}
