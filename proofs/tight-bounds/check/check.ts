/**
 * Exact checker for packing certificates (first checker: TypeScript, BigInt rationals in Q(sqrt d)).
 *
 * Usage: npx tsx proofs/tight-bounds/check/check.ts CERT.json [CERT.json ...]
 *
 * A certificate gives a packing in PolyPack's conventions (PROMPT.md section 2) with every coordinate
 * an element a + b sqrt d of one real quadratic field, written [a, b] with rational strings, and every
 * angle a rational multiple of pi, written as the multiple ("1/8" means pi/8):
 *
 *   { "problem": {"N", "M", "P"}, "field": {"sqrt": d}, "size": [a, b],
 *     "container": {"cx": [a, b], "cy": [a, b], "phi_over_pi": "q"},
 *     "pieces": [{"x": [a, b], "y": [a, b], "theta_over_pi": "q"}, ...],
 *     "bound": {"cot_n": N, "disk": [a, b]}  (optional: the lower bound cot(pi/N) * D) }
 *
 * N, M in {0, 3, 4, 6, 8, 12}: 0 is a disk of diameter 1 (N) or a circle of diameter `size` (M).
 *
 * Vertices are computed exactly from the pose with the identity (Lemma V of the proof page)
 *
 *   R_n e(alpha) = (r_n + i/2) e(alpha - pi/n),   R_n = 1/(2 sin(pi/n)), r_n = cot(pi/n)/2,
 *
 * so piece vertex k is (x, y) + (r_N + i/2) e(theta + pi/2 - pi/N + 2 pi k/N), and container vertex k
 * is (cx, cy) + size (r_M + i/2) e(phi - pi/2 + 2 pi k/M). The unit vectors e(q pi) are exact in the
 * field when q is a multiple of 1/2, of 1/4 (d = 2) or of 1/6 (d = 3); anything else is rejected.
 *
 * Checks (all exact):
 *   - P pieces;
 *   - containment: every piece vertex (polygon pieces) lies in the closed container; a disk's centre
 *     is at distance >= 1/2 inside every edge line (polygon container) or within (size - 1)/2 of the
 *     centre (circle container); a polygon piece's vertices within size/2 of the centre (circle);
 *   - disjoint interiors: polygons by a separating axis among the edge normals of the two pieces
 *     (max over one piece <= min over the other), except that a pair whose centres are at least
 *     2 R_N apart is accepted without it (each piece lies in the closed disk of radius R_N about its
 *     centre and its interior in the open disk, and (2 R_N)^2 = 1 + cot^2(pi/N)); disks by centre
 *     distance >= 1;
 *   - the bound, if given: cot(pi/N) * D equals the size exactly.
 * It prints the touching pairs and wall contacts, and exits with status 1 on any failure.
 */
import { readFileSync } from "node:fs";
import { Field, Pt, Q, Rat, add, cmul, cross, dot, sub } from "./quadratic";

const SUPPORTED = [0, 3, 4, 6, 8, 12];

/** cot(pi/n) in the field, for the n the field supports. Each value is proved on the page (Lemma T). */
function cot(F: Field, n: number): Q {
  const d = Number(F.d);
  if (n === 4) return F.one();
  if (n === 8 && d === 2) return F.el(1, 1); // 1 + sqrt 2
  if (n === 3 && d === 3) return F.el(0, "1/3"); // 1/sqrt 3
  if (n === 6 && d === 3) return F.el(0, 1); // sqrt 3
  if (n === 12 && d === 3) return F.el(2, 1); // 2 + sqrt 3
  throw new Error(`cot(pi/${n}) is not available in Q(sqrt ${d})`);
}

/** e(q pi) = (cos q pi, sin q pi), exactly. */
function unit(F: Field, q: Rat): Pt {
  const d = Number(F.d);
  // reduce q modulo 2
  const two = Rat.of(2);
  let r = new Rat(((q.n % (2n * q.d)) + 2n * q.d) % (2n * q.d), q.d);
  if (r.cmp(two) >= 0) r = r.sub(two);
  const table: [Rat, Q, Q][] = [];
  const h = F.el(0, "1/2"); // sqrt(d)/2
  const push = (num: number, den: number, c: Q, s: Q) => table.push([new Rat(BigInt(num), BigInt(den)), c, s]);
  // multiples of pi/2
  push(0, 1, F.one(), F.zero());
  push(1, 2, F.zero(), F.one());
  push(1, 1, F.one().neg(), F.zero());
  push(3, 2, F.zero(), F.one().neg());
  if (d === 2) {
    push(1, 4, h, h);
    push(3, 4, h.neg(), h);
    push(5, 4, h.neg(), h.neg());
    push(7, 4, h, h.neg());
  }
  if (d === 3) {
    const half = F.el("1/2");
    // h = sqrt 3 / 2
    const sixths: [number, Q, Q][] = [
      [1, h, half],
      [2, half, h],
      [4, half.neg(), h],
      [5, h.neg(), half],
      [7, h.neg(), half.neg()],
      [8, half.neg(), h.neg()],
      [10, half, h.neg()],
      [11, h, half.neg()],
    ];
    for (const [k, c, s] of sixths) push(k, 6, c, s);
  }
  for (const [a, c, s] of table) if (a.cmp(r) === 0) return { x: c, y: s };
  throw new Error(`e(${q} pi) is not exact in Q(sqrt ${d})`);
}

export interface Cert {
  problem: { N: number; M: number; P: number };
  field: { sqrt: number };
  size: [string, string];
  container: { cx: [string, string]; cy: [string, string]; phi_over_pi: string };
  pieces: { x: [string, string]; y: [string, string]; theta_over_pi?: string }[];
  bound?: { cot_n: number; disk: [string, string] };
  claim?: string;
}

export function checkCert(path: string): boolean {
  return checkCertObject(JSON.parse(readFileSync(path, "utf8")), path);
}

/** Check one certificate; prints a report and returns true when every check passes. */
export function checkCertObject(c: Cert, path: string, quiet = false): boolean {
  const { N, M, P } = c.problem;
  const F = new Field(c.field.sqrt);
  const fails: string[] = [];
  const log = (s: string) => {
    if (!quiet) console.log(s);
  };
  const say = (s: string) => log(`  ${s}`);
  log(`${path}: ${N}/${M}/${P} in Q(sqrt ${c.field.sqrt})`);
  if (!SUPPORTED.includes(N) || !SUPPORTED.includes(M)) throw new Error("unsupported N or M");
  if (c.pieces.length !== P) fails.push(`expected ${P} pieces, found ${c.pieces.length}`);
  const S = F.parse(c.size);
  if (S.sign() <= 0) fails.push("size must be positive");
  const centre: Pt = { x: F.parse(c.container.cx), y: F.parse(c.container.cy) };
  const half = F.el("1/2");
  const iHalf = (r: Q): Pt => ({ x: r, y: half }); // r + i/2

  // container vertices, counter-clockwise
  let cont: Pt[] = [];
  if (M > 0) {
    const phi = Rat.parse(c.container.phi_over_pi);
    const base = iHalf(cot(F, M).scale(new Rat(1n, 2n)));
    for (let k = 0; k < M; k++) {
      const ang = phi.sub(new Rat(1n, 2n)).add(new Rat(BigInt(2 * k), BigInt(M)));
      const v = cmul(base, unit(F, ang));
      cont.push(add(centre, { x: v.x.mul(S), y: v.y.mul(S) }));
    }
  }

  // pieces
  const centres: Pt[] = c.pieces.map((p) => ({ x: F.parse(p.x), y: F.parse(p.y) }));
  const polys: Pt[][] = [];
  if (N > 0) {
    const base = iHalf(cot(F, N).scale(new Rat(1n, 2n)));
    c.pieces.forEach((p, i) => {
      if (p.theta_over_pi === undefined) throw new Error(`piece ${i} has no theta`);
      const th = Rat.parse(p.theta_over_pi);
      const vs: Pt[] = [];
      for (let k = 0; k < N; k++) {
        const ang = th.add(new Rat(1n, 2n)).sub(new Rat(1n, BigInt(N))).add(new Rat(BigInt(2 * k), BigInt(N)));
        vs.push(add(centres[i], cmul(base, unit(F, ang))));
      }
      polys.push(vs);
    });
  }

  // containment
  const wall: string[] = [];
  if (M > 0) {
    for (let i = 0; i < P; i++) {
      for (let k = 0; k < M; k++) {
        const a = cont[k];
        const b = cont[(k + 1) % M];
        const e = sub(b, a);
        if (N > 0) {
          let touch = false;
          for (const v of polys[i]) {
            const s = cross(e, sub(v, a)).sign();
            if (s < 0) fails.push(`piece ${i} vertex outside edge ${k}`);
            if (s === 0) touch = true;
          }
          if (touch) wall.push(`${i}|${k}`);
        } else {
          const cr = cross(e, sub(centres[i], a));
          // distance cr/|e| >= 1/2  <=>  cr >= 0 and cr^2 >= |e|^2 / 4
          const lhs = cr.mul(cr);
          const rhs = dot(e, e).scale(new Rat(1n, 4n));
          if (cr.sign() < 0 || lhs.cmp(rhs) < 0) fails.push(`disk ${i} crosses edge ${k}`);
          else if (lhs.cmp(rhs) === 0) wall.push(`${i}|${k}`);
        }
      }
    }
  } else {
    // circle container of diameter S about the centre
    for (let i = 0; i < P; i++) {
      if (N > 0) {
        const lim = S.mul(S).scale(new Rat(1n, 4n));
        let touch = false;
        for (const v of polys[i]) {
          const dv = sub(v, centre);
          const s = dot(dv, dv).cmp(lim);
          if (s > 0) fails.push(`piece ${i} vertex outside the circle`);
          if (s === 0) touch = true;
        }
        if (touch) wall.push(`${i}|circle`);
      } else {
        const r = S.sub(F.one()).scale(new Rat(1n, 2n));
        if (r.sign() < 0) fails.push("circle smaller than a disk");
        const dv = sub(centres[i], centre);
        const s = dot(dv, dv).cmp(r.mul(r));
        if (s > 0) fails.push(`disk ${i} outside the circle`);
        if (s === 0) wall.push(`${i}|circle`);
      }
    }
  }

  // disjoint interiors
  const touching: string[] = [];
  // (2 R_N)^2 = 1 / sin^2(pi/N) = 1 + cot^2(pi/N): centres at least this far apart have disjoint
  // open circumdisks, hence pieces with disjoint interiors (they may still share a vertex, which is
  // then not listed among the touching pairs).
  const farSq = N > 0 ? cot(F, N).mul(cot(F, N)).add(F.one()) : F.one();
  let far = 0;
  for (let i = 0; i < P; i++)
    for (let j = i + 1; j < P; j++) {
      if (N === 0) {
        const dv = sub(centres[i], centres[j]);
        const s = dot(dv, dv).cmp(F.one());
        if (s < 0) fails.push(`disks ${i}, ${j} overlap`);
        if (s === 0) touching.push(`${i}-${j}`);
        continue;
      }
      const dc = sub(centres[i], centres[j]);
      if (dot(dc, dc).cmp(farSq) >= 0) {
        far++;
        continue;
      }
      // Separating axis theorem for convex polygons: the closed pieces are disjoint if and only if
      // some edge normal separates them strictly. Interiors are disjoint if some edge normal
      // separates them weakly (max over one <= min over the other). They touch (share a boundary
      // point) if the interiors are disjoint and no edge normal separates them strictly.
      const A = polys[i];
      const B = polys[j];
      let weak = false;
      let strict = false;
      for (const [X, Y] of [
        [A, B],
        [B, A],
      ] as const) {
        for (let k = 0; k < N; k++) {
          const e = sub(X[(k + 1) % N], X[k]);
          const n: Pt = { x: e.y, y: e.x.neg() }; // outward normal of a counter-clockwise polygon
          let maxX = dot(n, X[0]);
          for (const v of X) if (dot(n, v).cmp(maxX) > 0) maxX = dot(n, v);
          let minY = dot(n, Y[0]);
          for (const v of Y) if (dot(n, v).cmp(minY) < 0) minY = dot(n, v);
          const s = maxX.cmp(minY);
          if (s <= 0) weak = true;
          if (s < 0) strict = true;
        }
      }
      if (!weak) fails.push(`pieces ${i}, ${j}: no separating edge normal`);
      else if (!strict) touching.push(`${i}-${j}`);
    }

  say(`size = ${S}  (~${S.approx().toPrecision(16)})`);
  say(`touching pairs (${touching.length}): ${touching.join(" ")}`);
  if (far) say(`pairs at centre distance >= 2 R_${N}, disjoint by their circumdisks: ${far}`);
  say(`wall contacts (${wall.length}): ${wall.join(" ")}`);
  if (c.bound) {
    const b = cot(F, c.bound.cot_n).mul(F.parse(c.bound.disk));
    if (!b.eq(S)) fails.push(`bound cot(pi/${c.bound.cot_n}) * D = ${b} differs from the size ${S}`);
    else say(`bound: cot(pi/${c.bound.cot_n}) * (${F.parse(c.bound.disk)}) = ${b} = size`);
  }
  if (fails.length) {
    for (const f of fails) log(`  FAIL ${f}`);
    return false;
  }
  log(`  PASS: a valid packing of ${P} pieces in a container of size ${S}`);
  return true;
}

if (process.argv[1] && /check\.ts$/.test(process.argv[1])) {
  const files = process.argv.slice(2);
  if (!files.length) {
    console.error("usage: npx tsx proofs/tight-bounds/check/check.ts CERT.json ...");
    process.exit(2);
  }
  let ok = true;
  for (const f of files) ok = checkCert(f) && ok;
  process.exit(ok ? 0 : 1);
}
