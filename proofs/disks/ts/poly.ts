/**
 * Checker B, algebraic layer: rational polynomials in one generator g = 2 cos(2 pi / N), printed as
 * SMT-LIB for z3. Every real number of the proofs (coordinates, sines and cosines of multiples of
 * pi/M and pi/6) is a polynomial in g with rational coefficients, because
 *   2 cos(2 pi j / N) = V_j(g),  V_0 = 2, V_1 = g, V_{j+1} = g V_j - V_{j-1}  (Vieta-Lucas),
 * and sin(2 pi j / N) = cos(2 pi (N/4 - j) / N) when 4 | N. Polynomials are reduced modulo
 * Psi_N, the polynomial with Phi_N(z) = z^(phi/2) Psi_N(z + 1/z), which vanishes at g.
 * z3 is then told Psi_N(g) = 0 and lo < g < hi with an interval that isolates 2 cos(2 pi / N)
 * among the roots of Psi_N (checked here with the interval layer).
 */

import { I, cosTurn } from "./num.ts";

function gcd(a: bigint, b: bigint): bigint {
  if (a < 0n) a = -a;
  if (b < 0n) b = -b;
  while (b) [a, b] = [b, a % b];
  return a;
}

export class Rat {
  readonly n: bigint;
  readonly d: bigint;
  constructor(n: bigint, d: bigint = 1n) {
    if (d === 0n) throw new Error("zero denominator");
    if (d < 0n) {
      n = -n;
      d = -d;
    }
    const g = gcd(n, d) || 1n;
    this.n = n / g;
    this.d = d / g;
  }
  add(o: Rat) {
    return new Rat(this.n * o.d + o.n * this.d, this.d * o.d);
  }
  sub(o: Rat) {
    return new Rat(this.n * o.d - o.n * this.d, this.d * o.d);
  }
  mul(o: Rat) {
    return new Rat(this.n * o.n, this.d * o.d);
  }
  div(o: Rat) {
    return new Rat(this.n * o.d, this.d * o.n);
  }
  isZero() {
    return this.n === 0n;
  }
  smt(): string {
    const a = this.n < 0n ? -this.n : this.n;
    const body = this.d === 1n ? `${a}` : `(/ ${a} ${this.d})`;
    return this.n < 0n ? `(- ${body})` : body;
  }
}

export const R0 = new Rat(0n);
export const R1 = new Rat(1n);

/** Polynomial in g, coefficients low to high. */
export type Poly = Rat[];

export function trim(p: Poly): Poly {
  const q = p.slice();
  while (q.length && q[q.length - 1].isZero()) q.pop();
  return q;
}
export function padd(a: Poly, b: Poly): Poly {
  const n = Math.max(a.length, b.length);
  const r: Poly = [];
  for (let i = 0; i < n; i++) r.push((a[i] ?? R0).add(b[i] ?? R0));
  return trim(r);
}
export function pscale(a: Poly, k: Rat): Poly {
  return trim(a.map((x) => x.mul(k)));
}
export function psub(a: Poly, b: Poly): Poly {
  return padd(a, pscale(b, new Rat(-1n)));
}
export function pmul(a: Poly, b: Poly): Poly {
  if (!a.length || !b.length) return [];
  const r: Poly = new Array(a.length + b.length - 1).fill(R0);
  for (let i = 0; i < a.length; i++)
    for (let j = 0; j < b.length; j++) r[i + j] = r[i + j].add(a[i].mul(b[j]));
  return trim(r);
}
export function pconst(q: Rat | number): Poly {
  const r = typeof q === "number" ? new Rat(BigInt(q)) : q;
  return trim([r]);
}

function intPolyDiv(num: bigint[], den: bigint[]): bigint[] {
  const a = num.slice();
  const out: bigint[] = new Array(a.length - den.length + 1).fill(0n);
  for (let k = out.length - 1; k >= 0; k--) {
    const q = a[k + den.length - 1];
    out[k] = q;
    for (let j = 0; j < den.length; j++) a[k + j] -= q * den[j];
  }
  if (a.some((x) => x !== 0n)) throw new Error("inexact cyclotomic division");
  return out;
}

const cycCache = new Map<number, bigint[]>();
export function cyclotomic(m: number): bigint[] {
  const c = cycCache.get(m);
  if (c) return c;
  let p: bigint[] = [-1n, ...new Array(m - 1).fill(0n), 1n];
  for (let d = 1; d < m; d++) if (m % d === 0) p = intPolyDiv(p, cyclotomic(d));
  cycCache.set(m, p);
  return p;
}

/** Vieta-Lucas V_j(g) = 2 cos(j theta) when g = 2 cos(theta), unreduced. */
function vieta(j: number): Poly {
  let a: Poly = pconst(2),
    b: Poly = [R0, R1];
  if (j === 0) return a;
  for (let k = 1; k < j; k++) [a, b] = [b, psub(pmul([R0, R1], b), a)];
  return b;
}

export class Gen {
  readonly N: number;
  readonly psi: Poly; // monic integer polynomial with root g
  readonly g: I; // enclosure of g = 2 cos(2 pi / N)
  readonly lo: Rat;
  readonly hi: Rat;
  private cache = new Map<number, Poly>();

  constructor(N: number) {
    if (N % 4 !== 0) throw new Error("N must be a multiple of 4");
    this.N = N;
    const phi = cyclotomic(N);
    const h = (phi.length - 1) / 2;
    let psi: Poly = pconst(new Rat(phi[h]));
    for (let m = 1; m <= h; m++) psi = padd(psi, pscale(vieta(m), new Rat(phi[h + m])));
    this.psi = psi;
    // isolating interval: every root of Psi_N is 2 cos(2 pi j / N) with gcd(j, N) = 1, 1 <= j < N/2
    this.g = cosTurn(1, N).scale(2n);
    const unit = 1n << 40n;
    const lo = new Rat(BigInt(Math.floor(this.g.lo() * Number(unit))) - 4n, unit);
    const hi = new Rat(BigInt(Math.ceil(this.g.hi() * Number(unit))) + 4n, unit);
    this.lo = lo;
    this.hi = hi;
    const loI = I.fromRat(lo.n, lo.d),
      hiI = I.fromRat(hi.n, hi.d);
    if (!(loI.H < this.g.L && this.g.H < hiI.L)) throw new Error("g not inside its isolating interval");
    for (let j = 2; 2 * j < N; j++) {
      if (Number(gcd(BigInt(j), BigInt(N))) !== 1) continue;
      const r = cosTurn(j, N).scale(2n);
      if (!(r.H < loI.L || r.L > hiI.H)) throw new Error(`root j=${j} inside the isolating interval`);
    }
  }

  reduce(p: Poly): Poly {
    let a = trim(p.slice());
    const n = this.psi.length - 1;
    const lead = this.psi[n];
    while (a.length - 1 >= n) {
      const c = a[a.length - 1].div(lead);
      const k = a.length - 1 - n;
      const sub: Poly = new Array(k).fill(R0).concat(this.psi.map((x) => x.mul(c)));
      a = psub(a, sub);
    }
    return a;
  }

  mul(a: Poly, b: Poly): Poly {
    return this.reduce(pmul(a, b));
  }

  /** 2 cos(2 pi j / N) reduced. */
  twoCos(j: number): Poly {
    let k = ((j % this.N) + this.N) % this.N;
    if (2 * k > this.N) k = this.N - k;
    const c = this.cache.get(k);
    if (c) return c;
    let a: Poly = pconst(2),
      b: Poly = [R0, R1];
    let out: Poly;
    if (k === 0) out = a;
    else {
      for (let m = 1; m < k; m++) [a, b] = [b, this.reduce(psub(pmul([R0, R1], b), a))];
      out = b;
    }
    this.cache.set(k, out);
    return out;
  }

  /** cos(2 pi num / den); den must divide N * num. */
  cos(num: number, den: number): Poly {
    const j = (num * this.N) / den;
    if (!Number.isInteger(j)) throw new Error(`${num}/${den} turn not available for N = ${this.N}`);
    return pscale(this.twoCos(j), new Rat(1n, 2n));
  }

  sin(num: number, den: number): Poly {
    const j = (num * this.N) / den;
    if (!Number.isInteger(j)) throw new Error(`${num}/${den} turn not available for N = ${this.N}`);
    return pscale(this.twoCos(this.N / 4 - j), new Rat(1n, 2n));
  }

  smt(p: Poly, v = "g"): string {
    const terms: string[] = [];
    p.forEach((c, i) => {
      if (c.isZero()) return;
      if (i === 0) terms.push(c.smt());
      else terms.push(`(* ${c.smt()} ${new Array(i).fill(v).join(" ")})`);
    });
    if (!terms.length) return "0";
    return terms.length === 1 ? terms[0] : `(+ ${terms.join(" ")})`;
  }

  /** SMT-LIB header declaring g. */
  header(): string[] {
    return [
      "(set-logic QF_NRA)",
      "(declare-fun g () Real)",
      `(assert (= 0 ${this.smt(this.psi)}))`,
      `(assert (and (< ${this.lo.smt()} g) (< g ${this.hi.smt()})))`,
    ];
  }

  /** Inverse of a nonzero element modulo Psi_N (extended Euclid over Q; Psi_N is irreducible). */
  inv(a: Poly): Poly {
    let r0: Poly = this.psi.slice(),
      r1: Poly = this.reduce(a);
    let s0: Poly = [],
      s1: Poly = [R1];
    if (!r1.length) throw new Error("inverse of 0");
    while (r1.length > 1) {
      // polynomial division r0 = q r1 + rem
      let rem = r0.slice();
      let q: Poly = [];
      while (rem.length >= r1.length) {
        const c = rem[rem.length - 1].div(r1[r1.length - 1]);
        const k = rem.length - r1.length;
        const term: Poly = new Array(k).fill(R0).concat([c]);
        q = padd(q, term);
        rem = psub(rem, pmul(term, r1));
      }
      [r0, r1] = [r1, rem];
      [s0, s1] = [s1, psub(s0, pmul(q, s1))];
      if (!r1.length) throw new Error("not invertible");
    }
    return this.reduce(pscale(s1, R1.div(r1[0])));
  }

  div(a: Poly, b: Poly): Poly {
    return this.mul(a, this.inv(b));
  }

  /** Exact zero test of an element of Q(g) (sufficient: Psi_N(g) = 0). */
  isZero(a: Poly): boolean {
    return this.reduce(a).length === 0;
  }

  /** Sign of an element: exact 0, otherwise certified by the enclosure. */
  sign(a: Poly): number {
    if (this.isZero(a)) return 0;
    const v = this.eval(this.reduce(a));
    if (v.L > 0n) return 1;
    if (v.H < 0n) return -1;
    throw new Error("sign undecided at this precision");
  }

  /** Interval value of a polynomial at g. */
  eval(p: Poly): I {
    let acc = I.int(0);
    for (let i = p.length - 1; i >= 0; i--) acc = acc.mul(this.g).add(I.fromRat(p[i].n, p[i].d));
    return acc;
  }
}

/**
 * An element of Q(g) carried twice: its reduced polynomial (for checker B's own exact decisions) and an
 * unreduced SMT-LIB term built from the same operations (for z3). The term contains no reduction
 * modulo Psi_N, so z3 has to use Psi_N(g) = 0 itself to confirm an identity: its answer is an
 * independent check, not a replay of the reduction. Named subterms are emitted as define-fun.
 */
export class E {
  constructor(
    readonly G: Gen,
    readonly p: Poly,
    readonly s: string,
  ) {}
  static leaf(G: Gen, p: Poly): E {
    return new E(G, G.reduce(p), G.smt(p));
  }
  static num(G: Gen, r: Rat | number): E {
    const q = typeof r === "number" ? new Rat(BigInt(r)) : r;
    return new E(G, pconst(q), q.smt());
  }
  add(o: E): E {
    return new E(this.G, padd(this.p, o.p), `(+ ${this.s} ${o.s})`);
  }
  sub(o: E): E {
    return new E(this.G, psub(this.p, o.p), `(- ${this.s} ${o.s})`);
  }
  mul(o: E): E {
    return new E(this.G, this.G.mul(this.p, o.p), `(* ${this.s} ${o.s})`);
  }
  /** Register this term as `name` in defs and return the named version. */
  named(name: string, defs: string[]): E {
    defs.push(`(define-fun ${name} () Real ${this.s})`);
    return new E(this.G, this.p, name);
  }
}
