/**
 * The unit change of 2026-10-27 (disk and ball pieces of diameter 1, circle and ball containers
 * scored by their diameter), as the TypeScript server defined it for its database: the factors of a
 * 2D problem and the rewrite of a space problem's entries. The change is long done, and these are
 * kept, word for word from apps/server/src/units-migration.ts as it was when that server was
 * retired, as the fixed reference that the clients' own copies (apps/web/src/board-units.ts,
 * apps/web/src/tighter/units.ts, apps/volunteer/src/units.ts) are tested against. The Rust server's
 * port (native/server/src/store/units_migration.rs) was checked against the same code.
 */
import { isSpaceName, parseSpaceId, type SpaceName } from "@polypack/spaces";

/** Factors for a 2D problem (a length factor for the pieces, a factor for the score), or null when unaffected. */
export function planarFactors(N: number, M: number): { len: number; score: number } | null {
  if (N === 0) return { len: 0.5, score: M === 0 ? 1 : 0.5 };
  if (M === 0) return { len: 1, score: 2 };
  return null;
}

interface SpacePlan {
  /** Factor of the score (and of the config's score field). */
  score: number;
  /** Rewrites the config in place; `f` is `score` and `len` the length factor. */
  apply: (cfg: Record<string, unknown>) => void;
  label: string;
}
/** An entry that is moved aside instead of converted. */
const ARCHIVED = "archive" as const;

function scaleNumber(o: Record<string, unknown>, key: string, f: number): void {
  if (typeof o[key] === "number") o[key] = (o[key] as number) * f;
}
function scaleList(list: unknown, f: number, ...indices: number[]): void {
  if (!Array.isArray(list)) return;
  for (const i of indices) if (typeof list[i] === "number") list[i] = (list[i] as number) * f;
}
function eachPiece(cfg: Record<string, unknown>, key: string, fn: (p: Record<string, unknown>) => void): void {
  const list = cfg[key];
  if (Array.isArray(list))
    for (const p of list) if (typeof p === "object" && p !== null) fn(p as Record<string, unknown>);
}

/** What the unit change does to the entries of one space problem; null when it leaves them alone. */
export function spacePlan(space: string, id: string): SpacePlan | typeof ARCHIVED | null {
  if (!isSpaceName(space)) return null;
  const parsed = parseSpaceId(space as SpaceName, id);
  if (typeof parsed === "string") return null;
  const f = parsed.fields as Record<string, string | number>;
  switch (space) {
    case "surface":
      if (f.N !== 0) return null;
      return {
        score: 0.5,
        label: "surface disks",
        apply: (c) => {
          scaleNumber(c, "s", 0.5);
          eachPiece(c, "pieces", (p) => {
            scaleNumber(p, "x", 0.5);
            scaleNumber(p, "y", 0.5);
          });
        },
      };
    case "sphere":
      if (f.N !== 0) return null;
      return { score: 0.5, label: "sphere disks", apply: (c) => scaleNumber(c, "rho", 0.5) };
    case "torus":
      if (f.N !== 0) return null;
      return {
        score: 0.5,
        label: "torus disks",
        apply: (c) => {
          const l = c.lattice;
          if (typeof l === "object" && l !== null) {
            const lat = l as Record<string, unknown>;
            scaleNumber(lat, "L", 0.5);
            scaleList(lat.b1, 0.5, 0, 1);
            scaleList(lat.b2, 0.5, 0, 1);
          }
          if (Array.isArray(c.poses)) for (const p of c.poses) scaleList(p, 0.5, 0, 1);
        },
      };
    case "boundary":
      if (f.piece !== "ball") return null;
      return {
        score: 0.5,
        label: "boundary balls",
        apply: (c) => {
          scaleNumber(c, "s", 0.5);
          eachPiece(c, "pieces", (p) => {
            if (Array.isArray(p.u)) p.u = p.u.map((v) => (typeof v === "number" ? v * 0.5 : v));
          });
        },
      };
    case "balls": {
      const ballPiece = f.piece === "ball";
      const ballBox = f.container === "ball";
      if (ballPiece)
        return {
          score: ballBox ? 1 : 0.5,
          label: ballBox ? "balls in a ball" : "balls in a solid",
          apply: (c) => {
            scaleNumber(c, "s", ballBox ? 1 : 0.5);
            if (Array.isArray(c.pieces)) for (const p of c.pieces) scaleList(p, 0.5, 0, 1, 2);
          },
        };
      if (ballBox) return { score: 2, label: "solids in a ball", apply: (c) => scaleNumber(c, "s", 2) };
      return null;
    }
    case "curved": {
      const N = f.N as number;
      const M = f.M as number;
      const K = f.K as number;
      if (N === 0 && K !== 0) return ARCHIVED;
      if (N === 0) {
        const size = M === 0 ? 1 : 0.5;
        return {
          score: size,
          label: "flat disks",
          apply: (c) => {
            scaleNumber(c, "size", size);
            eachPiece(c, "pieces", (p) => {
              scaleNumber(p, "x", 0.5);
              scaleNumber(p, "y", 0.5);
            });
          },
        };
      }
      if (M === 0) return { score: 2, label: "curved polygons in a disk", apply: (c) => scaleNumber(c, "size", 2) };
      return null;
    }
    case "polyhedra":
      return null;
  }
  return null;
}

