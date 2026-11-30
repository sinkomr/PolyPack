import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { areaLowerBound, flatLowerBound, groemerOlerBound } from "../src";
import { PROVEN_BOUNDS } from "../src/proven-bounds";

interface Rec {
  N: number;
  M: number;
  P: number;
  value: number;
  display_precision: number;
  status: string;
}
const { records } = JSON.parse(readFileSync(new URL("../../../data/records.json", import.meta.url), "utf8")) as {
  records: Rec[];
};

describe("proven table", () => {
  it("matches data/records.json (rerun scripts/build-proven-bounds.ts when this fails)", () => {
    const expected: Record<string, [number, number][]> = {};
    for (const r of records) {
      if (r.status !== "proven" && r.status !== "trivial_tiling") continue;
      (expected[`${r.N}/${r.M}`] ??= []).push([r.P, r.value - 0.5 * 10 ** -r.display_precision]);
    }
    for (const l of Object.values(expected)) l.sort((a, b) => a[0] - b[0]);
    expect(PROVEN_BOUNDS).toEqual(expected);
  });
});

describe("soundness", () => {
  it("stays at or below every record, allowing one unit of its last published digit", () => {
    for (const r of records) {
      const b = flatLowerBound(r.N, r.M, r.P).value;
      // sources truncate or round tight values; 15 records differ from the exact optimum by less than a unit
      expect(b).toBeLessThanOrEqual(r.value * (1 + 1e-8) + 10 ** -r.display_precision);
    }
  });
  it("is at least the area bound", () => {
    for (const r of records)
      expect(flatLowerBound(r.N, r.M, r.P).value).toBeGreaterThanOrEqual(areaLowerBound(r.N, r.M, r.P));
  });
});

describe("Groemer-Oler", () => {
  it("is tight for k(k+1)/2 disks in a triangle", () => {
    for (let k = 1; k <= 30; k++) expect(groemerOlerBound(3, (k * (k + 1)) / 2)).toBeCloseTo(k - 1 + Math.sqrt(3), 9);
    for (const r of records.filter((r) => r.N === 0 && r.M === 3 && r.status === "proven")) {
      const k = (Math.sqrt(8 * r.P + 1) - 1) / 2;
      if (Number.isInteger(k)) expect(flatLowerBound(0, 3, r.P).value).toBeCloseTo(k - 1 + Math.sqrt(3), 9);
    }
  });
  it("matches the spot values", () => {
    expect(groemerOlerBound(4, 30)).toBeCloseTo(5.2197, 4);
    expect(groemerOlerBound(0, 30)).toBeCloseTo(5.8547, 4);
  });
  it("is the single disk's container for P = 1", () => {
    expect(groemerOlerBound(0, 1)).toBeCloseTo(1, 10);
    expect(groemerOlerBound(4, 1)).toBeCloseTo(1, 10);
  });
});

describe("rules", () => {
  it("inscribed disks of 10 octagons in a square", () => {
    const b = flatLowerBound(8, 4, 10);
    expect(b.value).toBeCloseTo(8.1449, 4);
    expect(b.rule).toBe("inscribed disk");
    expect(b.label).toContain("inscribed disks: 2.414214 × disk bound for 10 in a square");
  });
  it("fewer pieces: 11 squares in a square", () => {
    const rec = records.find((r) => r.N === 4 && r.M === 4 && r.P === 10)!;
    if (rec.status === "proven" || rec.status === "trivial_tiling") {
      expect(flatLowerBound(4, 4, 11).value).toBeGreaterThanOrEqual(3 + 1 / Math.SQRT2 - 1e-9);
    } else {
      expect(flatLowerBound(4, 4, 11).value).toBeLessThan(3 + 1 / Math.SQRT2);
    }
  });
  it("names the rule", () => {
    expect(flatLowerBound(4, 4, 5)).toMatchObject({ rule: "proven", label: "proven optimum for 5 pieces" });
    expect(flatLowerBound(24, 30, 3).rule).toBe("inscribed disk");
    expect(flatLowerBound(0, 3, 15).rule).toBe("groemer");
    expect(flatLowerBound(4, 4, 7).rule).toBe("proven");
    const rules = new Set<string>();
    for (const [N, M] of [
      [0, 0],
      [0, 4],
      [3, 3],
      [4, 4],
      [8, 4],
      [5, 0],
    ])
      for (let P = 1; P <= 200; P++) rules.add(flatLowerBound(N, M, P).rule);
    expect(rules.has("fewer pieces")).toBe(true);
    expect(rules.has("area")).toBe(true);
  });
  it("never decreases in P and works at the site's limits", () => {
    for (const [N, M] of [
      [0, 0],
      [0, 3],
      [0, 4],
      [0, 100],
      [3, 3],
      [4, 4],
      [5, 6],
      [8, 4],
      [100, 100],
      [100, 0],
      [20, 20],
    ]) {
      let prev = 0;
      for (let P = 1; P <= 200; P++) {
        const b = flatLowerBound(N, M, P);
        expect(Number.isFinite(b.value)).toBe(true);
        expect(b.value).toBeGreaterThanOrEqual(prev - 1e-12);
        prev = b.value;
      }
    }
    expect(flatLowerBound(100, 100, 500).value).toBeGreaterThan(0);
  });
});
