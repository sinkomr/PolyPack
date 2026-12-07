// Writes what the Rust server's API page takes from @polypack/spaces (the spaces' titles, summaries,
// conventions and limits) to native/server/data/spaces_docs.json, so that they are not retyped:
// the stand-in the Rust server uses until native/spaces is ported, and the values that port's own
// constants must equal. The page's own texts are native/server/data/docs.json, edited by hand.
//
//   node --import tsx native/tools/spaces-docs.mts           writes the file
//   node --import tsx native/tools/spaces-docs.mts --check   fails when the file is out of date
import { readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import {
  BOUNDARY_MAX_CHAINS,
  BOUNDARY_MAX_S,
  POLYHEDRA_MAX_QUATERNION,
  SPACE_BOUND_SLACK,
  SPACE_EXHIBITS,
  SPACE_INFO,
  SPACE_MAX_COORD,
  SPACE_MAX_P,
  SPACE_MAX_SIZE,
  SPACE_MIN_QUATERNION_NORM,
  SPACE_NAMES,
  SPACE_RECORD_MARGIN,
  SPACE_STRICT_NO_RECORD_REASON,
  SPACE_STRICT_REASON,
  SPACE_STRICT_TOL,
  SPACE_TOL,
  SURFACE_MAX_CHAINS,
  TORUS_MAX_TRANSLATES,
} from "@polypack/spaces";

const root = resolve(import.meta.dirname, "../..");
const spaces =
  JSON.stringify(
    {
      source: "@polypack/spaces (native/tools/spaces-docs.mts)",
      names: SPACE_NAMES,
      info: SPACE_NAMES.map((name) => {
        const i = SPACE_INFO[name];
        return { name, viewer: i.viewer, title: i.title, summary: i.summary, problem_id: i.problem_id, conventions: Object.entries(i.conventions), score: i.score, docs: i.docs };
      }),
      exhibits: SPACE_EXHIBITS.map((e) => ({ viewer: e.viewer, title: e.title, summary: e.summary, docs: e.docs })),
      max_p: SPACE_NAMES.map((name) => [name, SPACE_MAX_P[name]]),
      bound_slack: SPACE_BOUND_SLACK,
      min_quaternion_norm: SPACE_MIN_QUATERNION_NORM,
      strict_no_record_reason: SPACE_STRICT_NO_RECORD_REASON,
      strict_reason: SPACE_STRICT_REASON,
      strict_tol: SPACE_STRICT_TOL,
      max_coord: SPACE_MAX_COORD,
      max_size: SPACE_MAX_SIZE,
      polyhedra_max_quaternion: POLYHEDRA_MAX_QUATERNION,
      record_margin_polyhedra: SPACE_RECORD_MARGIN.polyhedra,
      tol: SPACE_TOL,
      surface_max_chains: SURFACE_MAX_CHAINS,
      torus_max_translates: TORUS_MAX_TRANSLATES,
      boundary_max_chains: BOUNDARY_MAX_CHAINS,
      boundary_max_s: BOUNDARY_MAX_S,
    },
    null,
    1,
  ) + "\n";

const files: [string, string][] = [[resolve(root, "native/server/data/spaces_docs.json"), spaces]];
if (process.argv.includes("--check")) {
  let stale = 0;
  for (const [path, text] of files) {
    let have = "";
    try {
      have = readFileSync(path, "utf8");
    } catch {
      // missing
    }
    if (have !== text) {
      stale++;
      console.error(`${path} is out of date: run node --import tsx native/tools/spaces-docs.mts`);
    }
  }
  process.exit(stale ? 1 : 0);
}
for (const [path, text] of files) {
  writeFileSync(path, text);
  console.log(`${path}: ${text.length} bytes`);
}
