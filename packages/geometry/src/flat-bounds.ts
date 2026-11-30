import { PROVEN_BOUNDS } from "./proven-bounds";
import { areaLowerBound } from "./shapes";

export type FlatBoundRule = "area" | "proven" | "groemer" | "inscribed disk" | "fewer pieces";

export interface FlatBound {
  value: number;
  rule: FlatBoundRule;
  label: string;
}

/** Slack that keeps the closed-form solutions below the exact tight cases despite rounding. */
const SLACK = 1 - 1e-12;

/**
 * The largest lowered proven value of (N, M, P') over P' <= P (or P' < P when `strict`), with its P'.
 * [EST] A container that holds P pieces holds any fewer, so the value is a bound for P.
 */
function provenUpTo(N: number, M: number, P: number, strict: boolean): { value: number; P: number } | null {
  const list = PROVEN_BOUNDS[`${N}/${M}`];
  if (!list) return null;
  let best: { value: number; P: number } | null = null;
  for (const [Q, v] of list) {
    if (Q > P || (strict && Q === P)) break;
    if (!best || v > best.value) best = { value: v, P: Q };
  }
  return best;
}

/**
 * Groemer-Oler bound for P disks of diameter 1 in a circle (M = 0) or a regular M-gon, as a container
 * side (diameter for the circle).
 * [EST] A compact convex set holding n points at pairwise distance >= 1 has n <= 2 A / sqrt(3) + L / 2 + 1
 * (Groemer 1960; Oler 1961). The centres lie in the container shrunk by 1/2, so the smallest shrunk
 * body that satisfies it for n = P gives the bound. It is a quadratic in the inner size.
 */
export function groemerOlerBound(M: number, P: number): number {
  const n1 = P - 1;
  if (M === 0) {
    // A = pi r^2, L = 2 pi r, r = (s - 1) / 2
    const alpha = (2 * Math.PI) / Math.sqrt(3);
    const beta = Math.PI;
    const r = (2 * n1) / (beta + Math.sqrt(beta * beta + 4 * alpha * n1));
    return (2 * r + 1) * SLACK;
  }
  // inner regular M-gon of apothem a: A = M t a^2, L = 2 M t a, t = tan(pi / M)
  const t = Math.tan(Math.PI / M);
  const alpha = (2 * M * t) / Math.sqrt(3);
  const beta = M * t;
  const a = (2 * n1) / (beta + Math.sqrt(beta * beta + 4 * alpha * n1));
  return 2 * t * (a + 0.5) * SLACK;
}

function containerName(M: number): string {
  return M === 0 ? "a circle" : M === 3 ? "a triangle" : M === 4 ? "a square" : `a ${M}-gon`;
}

/** The disk lower bound D(M, P) for P disks of diameter 1, with the rule that gives it. */
function diskBound(M: number, P: number): { value: number; text: string } {
  let best = { value: areaLowerBound(0, M, P), text: "area" };
  const g = groemerOlerBound(M, P);
  if (g > best.value) best = { value: g, text: "Groemer–Oler" };
  const p = provenUpTo(0, M, P, false);
  if (p && p.value > best.value) best = { value: p.value, text: p.P === P ? "proven" : `proven for ${p.P}` };
  return best;
}

/**
 * Lower bound on the container size (side, or diameter for a circle) of the flat problem (N, M, P):
 * the largest of five rules, each rigorous.
 *  1. area: P pieces fill at most the container.
 *  2. proven: a published proven value for the same problem, lowered by half a unit of its last digit.
 *  3. Groemer-Oler (disks): see groemerOlerBound.
 *  4. inscribed disk (polygons): the inscribed disks of side-1 N-gons have diameter cot(pi/N), are disjoint
 *     and lie in the container, so s >= cot(pi/N) * D(M, P) with D the disk bound.
 *  5. fewer pieces: the lowered proven value for any P' < P.
 */
export function flatLowerBound(N: number, M: number, P: number): FlatBound {
  let best: FlatBound = {
    value: areaLowerBound(N, M, P),
    rule: "area",
    label: "area: the pieces would fill the container exactly",
  };
  const consider = (value: number, rule: FlatBoundRule, label: string) => {
    if (value > best.value) best = { value, rule, label };
  };
  const exact = PROVEN_BOUNDS[`${N}/${M}`]?.find(([Q]) => Q === P);
  if (exact) consider(exact[1], "proven", `proven optimum for ${P} ${N === 0 ? "disk" : "piece"}${P === 1 ? "" : "s"}`);
  if (N === 0) consider(groemerOlerBound(M, P), "groemer", `Groemer–Oler inequality for ${P} disks`);
  else {
    const k = 1 / Math.tan(Math.PI / N);
    const d = diskBound(M, P);
    consider(
      k * d.value,
      "inscribed disk",
      `inscribed disks: ${k.toFixed(6)} × disk bound for ${P} in ${containerName(M)} (${d.text})`,
    );
  }
  const fewer = provenUpTo(N, M, P, true);
  if (fewer)
    consider(
      fewer.value,
      "fewer pieces",
      `proven optimum for ${fewer.P} ${N === 0 ? "disk" : "piece"}${fewer.P === 1 ? "" : "s"}, which fit in no less`,
    );
  return best;
}
