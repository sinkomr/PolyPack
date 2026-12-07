/**
 * Exact arithmetic in a real quadratic field Q(sqrt d), d a positive non-square integer, with BigInt
 * rationals. An element is a + b sqrt d with a, b rational. Comparisons are exact.
 *
 * sign(a + b sqrt d): if a and b have the same sign (or one is 0) that sign; otherwise compare
 * a^2 with d b^2, which is exact in Q.
 */

export class Rat {
  readonly n: bigint;
  readonly d: bigint;
  constructor(n: bigint, d: bigint = 1n) {
    if (d === 0n) throw new Error("zero denominator");
    if (d < 0n) {
      n = -n;
      d = -d;
    }
    const g = gcd(n < 0n ? -n : n, d);
    this.n = g === 0n ? 0n : n / g;
    this.d = g === 0n ? 1n : d / g;
  }
  static parse(s: string): Rat {
    const t = s.trim();
    const m = /^(-?\d+)(?:\/(\d+))?$/.exec(t);
    if (!m) throw new Error(`not a rational: ${s}`);
    return new Rat(BigInt(m[1]), m[2] ? BigInt(m[2]) : 1n);
  }
  static of(n: number | bigint): Rat {
    return new Rat(BigInt(n));
  }
  add(o: Rat): Rat {
    return new Rat(this.n * o.d + o.n * this.d, this.d * o.d);
  }
  sub(o: Rat): Rat {
    return new Rat(this.n * o.d - o.n * this.d, this.d * o.d);
  }
  mul(o: Rat): Rat {
    return new Rat(this.n * o.n, this.d * o.d);
  }
  div(o: Rat): Rat {
    if (o.n === 0n) throw new Error("division by zero");
    return new Rat(this.n * o.d, this.d * o.n);
  }
  neg(): Rat {
    return new Rat(-this.n, this.d);
  }
  sign(): number {
    return this.n > 0n ? 1 : this.n < 0n ? -1 : 0;
  }
  isZero(): boolean {
    return this.n === 0n;
  }
  cmp(o: Rat): number {
    return this.sub(o).sign();
  }
  toString(): string {
    return this.d === 1n ? `${this.n}` : `${this.n}/${this.d}`;
  }
  toNumber(): number {
    return Number(this.n) / Number(this.d);
  }
}

function gcd(a: bigint, b: bigint): bigint {
  while (b !== 0n) [a, b] = [b, a % b];
  return a;
}

export class Field {
  readonly d: bigint;
  constructor(d: number) {
    if (!Number.isInteger(d) || d < 2) throw new Error("d must be an integer >= 2");
    const r = Math.round(Math.sqrt(d));
    if (r * r === d) throw new Error("d must not be a square");
    this.d = BigInt(d);
  }
  el(a: Rat | string | number, b: Rat | string | number = 0): Q {
    const ra = a instanceof Rat ? a : typeof a === "string" ? Rat.parse(a) : Rat.of(a);
    const rb = b instanceof Rat ? b : typeof b === "string" ? Rat.parse(b) : Rat.of(b);
    return new Q(this, ra, rb);
  }
  /** Parse [a, b] meaning a + b sqrt d. */
  parse(x: [string, string]): Q {
    if (!Array.isArray(x) || x.length !== 2) throw new Error(`expected [a, b], got ${JSON.stringify(x)}`);
    return this.el(x[0], x[1]);
  }
  zero(): Q {
    return this.el(0);
  }
  one(): Q {
    return this.el(1);
  }
  sqrt(): Q {
    return this.el(0, 1);
  }
}

export class Q {
  constructor(
    readonly F: Field,
    readonly a: Rat,
    readonly b: Rat,
  ) {}
  private same(o: Q): void {
    if (o.F.d !== this.F.d) throw new Error("mixed fields");
  }
  add(o: Q): Q {
    this.same(o);
    return new Q(this.F, this.a.add(o.a), this.b.add(o.b));
  }
  sub(o: Q): Q {
    this.same(o);
    return new Q(this.F, this.a.sub(o.a), this.b.sub(o.b));
  }
  neg(): Q {
    return new Q(this.F, this.a.neg(), this.b.neg());
  }
  mul(o: Q): Q {
    this.same(o);
    const d = new Rat(this.F.d);
    return new Q(this.F, this.a.mul(o.a).add(d.mul(this.b).mul(o.b)), this.a.mul(o.b).add(this.b.mul(o.a)));
  }
  scale(r: Rat | number): Q {
    const q = r instanceof Rat ? r : Rat.of(r);
    return new Q(this.F, this.a.mul(q), this.b.mul(q));
  }
  /** a - b sqrt d */
  conj(): Q {
    return new Q(this.F, this.a, this.b.neg());
  }
  /** (a + b sqrt d)(a - b sqrt d) = a^2 - d b^2, a rational. */
  norm(): Rat {
    return this.a.mul(this.a).sub(new Rat(this.F.d).mul(this.b).mul(this.b));
  }
  div(o: Q): Q {
    this.same(o);
    const n = o.norm();
    if (n.isZero()) throw new Error("division by zero");
    const c = this.mul(o.conj());
    return new Q(this.F, c.a.div(n), c.b.div(n));
  }
  sign(): number {
    const sa = this.a.sign();
    const sb = this.b.sign();
    if (sb === 0) return sa;
    if (sa === 0) return sb;
    if (sa === sb) return sa;
    // opposite signs: compare a^2 with d b^2
    const c = this.a.mul(this.a).cmp(new Rat(this.F.d).mul(this.b).mul(this.b));
    return c === 0 ? 0 : c > 0 ? sa : sb;
  }
  isZero(): boolean {
    return this.a.isZero() && this.b.isZero();
  }
  cmp(o: Q): number {
    return this.sub(o).sign();
  }
  eq(o: Q): boolean {
    return this.sub(o).isZero();
  }
  toString(): string {
    if (this.b.isZero()) return this.a.toString();
    const s = this.F.d;
    return `${this.a} + (${this.b})√${s}`;
  }
  /** A floating-point approximation, for display only. */
  approx(): number {
    return this.a.toNumber() + this.b.toNumber() * Math.sqrt(Number(this.F.d));
  }
}

/** A point of the plane with coordinates in the field. */
export interface Pt {
  x: Q;
  y: Q;
}

export const sub = (p: Pt, q: Pt): Pt => ({ x: p.x.sub(q.x), y: p.y.sub(q.y) });
export const add = (p: Pt, q: Pt): Pt => ({ x: p.x.add(q.x), y: p.y.add(q.y) });
export const dot = (p: Pt, q: Pt): Q => p.x.mul(q.x).add(p.y.mul(q.y));
export const cross = (p: Pt, q: Pt): Q => p.x.mul(q.y).sub(p.y.mul(q.x));
/** Multiplication of points as complex numbers. */
export const cmul = (p: Pt, q: Pt): Pt => ({ x: p.x.mul(q.x).sub(p.y.mul(q.y)), y: p.x.mul(q.y).add(p.y.mul(q.x)) });
