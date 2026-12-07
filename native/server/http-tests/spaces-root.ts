/**
 * A repository root for the Rust server's `spacesRoot` option whose data/ is the repository's own
 * except for one space's records file, which a test changes. The other files are linked, not copied.
 */
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const REPO = resolve(import.meta.dirname, "../../..");

/** The records file of a space, as the repository has it. */
export function readRecords(space: string): { records: any[]; [key: string]: unknown } {
  return JSON.parse(readFileSync(join(REPO, "data", space, "records.json"), "utf8"));
}

/** A spacesRoot in which data/<space>/records.json is `file` and everything else of data/ is the repository's. */
export function spacesRootWith(space: string, file: unknown): string {
  const root = mkdtempSync(join(tmpdir(), "polypack-spaces-root-"));
  const data = join(root, "data");
  mkdirSync(join(data, space), { recursive: true });
  for (const name of readdirSync(join(REPO, "data")))
    if (name !== space) symlinkSync(join(REPO, "data", name), join(data, name));
  for (const name of readdirSync(join(REPO, "data", space)))
    if (name !== "records.json") symlinkSync(join(REPO, "data", space, name), join(data, space, name));
  writeFileSync(join(data, space, "records.json"), JSON.stringify(file));
  return root;
}
