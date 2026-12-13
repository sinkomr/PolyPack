/**
 * Write a batch of SMT-LIB queries to proofs/disks/z3/<name>.smt2 and run z3 on the file.
 *
 * The file declares the common part once (declarations, definitions), then runs each query as
 * (push) (assert ...) (check-sat-using qfnra-nlsat) (pop). The explicit tactic makes z3 use its
 * complete nonlinear real arithmetic procedure (nlsat) for every query; a plain (check-sat) after
 * push would select an incremental solver that is far slower on these problems. z3 prints one answer
 * per query. The files are kept as certificates: `z3 <file>` re-runs them without TypeScript, and
 * every answer must be `unsat`.
 */

import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

export const Z3_DIR = join(dirname(fileURLToPath(import.meta.url)), "..", "z3");

export interface Query {
  assert: string;
  comment: string;
}

export function runZ3Batch(name: string, header: string[], queries: Query[], comment: string[]): string[] {
  mkdirSync(Z3_DIR, { recursive: true });
  const lines = [...comment.map((c) => `; ${c}`), ...header];
  for (const q of queries) lines.push(`; ${q.comment}`, "(push)", `(assert ${q.assert})`, "(check-sat-using qfnra-nlsat)", "(pop)");
  lines.push("");
  const file = join(Z3_DIR, `${name}.smt2`);
  writeFileSync(file, lines.join("\n"));
  const out = execFileSync("z3", ["-T:900", file], { encoding: "utf8" }).trim().split(/\s+/);
  if (out.length !== queries.length) throw new Error(`z3 gave ${out.length} answers for ${queries.length} queries`);
  return out;
}
