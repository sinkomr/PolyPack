import { execFileSync } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { DatabaseSync } from "node:sqlite";
import { describe, expect, it } from "vitest";
import { packConfig, readConfig, unpackConfig } from "../src/space-config";
import { JOURNAL_SIZE_LIMIT, SqliteStore } from "../src/sqlite-store";
import type { NewSpaceEntry } from "../src/store";

let seed = 7;
const random = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
/** A configuration as the server writes them: a scale and pieces of `width` numbers each. */
const config = (pieces: number, width = 7) =>
  JSON.stringify({ s: 1 + random() * 9, pieces: Array.from({ length: pieces }, () => Array.from({ length: width }, () => (random() - 0.5) * 8)) });
const entry = (problem: string, score: number, text: string): NewSpaceEntry => ({
  space: problem.split("/")[0]!,
  problem,
  score,
  name: "ann",
  agent_note: "",
  software: null,
  method: null,
  seed: null,
  config: text,
  created_at: "2026-12-02T00:00:00.000Z",
});
const tempDb = () => join(mkdtempSync(join(tmpdir(), "configs-")), "db.sqlite");
/** The form each space entry's configuration has on disk, by id. */
function forms(path: string): Record<number, string> {
  const db = new DatabaseSync(path, { readOnly: true });
  const rows = db.prepare("SELECT id, typeof(config) AS kind FROM space_entries ORDER BY id").all();
  db.close();
  return Object.fromEntries(rows.map((r) => [r.id as number, r.kind as string]));
}

describe("packed configurations", () => {
  it("come back character for character, and stay text where packing would not shorten them", () => {
    for (const text of [config(1), config(5, 3), config(60), config(500), config(200, 4), JSON.stringify({ note: "é😀".repeat(50) })]) {
      const stored = packConfig(text);
      expect(stored).toBeInstanceOf(Uint8Array);
      expect((stored as Uint8Array).length).toBeLessThan(Buffer.byteLength(text));
      expect(readConfig(stored)).toBe(text);
    }
    for (const text of ["", "{}", '{"s":1}', "\ud800".repeat(100)]) expect(packConfig(text)).toBe(text);
    expect(readConfig('{"s":1}')).toBe('{"s":1}');
  });

  it("refuses a value cut short, changed, or followed by other bytes", () => {
    const good = packConfig(config(40)) as Uint8Array;
    const flip = (at: number) => Uint8Array.from(good, (b, i) => (i === at ? b ^ 1 : b));
    for (const bad of [good.subarray(0, good.length - 1), good.subarray(0, 9), flip(5), flip(good.length - 3), flip(0), Buffer.concat([good, Buffer.from([0])])])
      expect(() => unpackConfig(bad)).toThrow(`a stored configuration of ${bad.length} bytes cannot be unpacked`);
    expect(() => readConfig(1)).toThrow(TypeError);
  });

  it("are written packed and read back as they were given; a new database has nothing to migrate", async () => {
    const path = tempDb();
    const store = new SqliteStore(path);
    expect(store.configsMigrated()).toBe(true);
    const text = config(80);
    const { id } = await store.spaceSubmit(entry("polyhedra/cubincub/80", 3, text));
    expect(forms(path)[id]).toBe("blob");
    expect((await store.spaceGet(id))!.config).toBe(text);
    const small = await store.spaceSubmit(entry("polyhedra/cubincub/1", 1, "{}"));
    expect(forms(path)[small.id]).toBe("text");
    expect((await store.spaceGet(small.id))!.config).toBe("{}");
  });

  it("cap the write-ahead log", () => {
    const store = new SqliteStore(tempDb());
    const db = (store as unknown as { db: DatabaseSync }).db;
    expect(Object.values(db.prepare("PRAGMA journal_size_limit").get()!)[0]).toBe(JOURNAL_SIZE_LIMIT);
  });
});

describe("the configurations' migration", () => {
  /** A database as servers before 2026-12-02 left it: space entries whose configurations are text. */
  function olderDatabase(texts: string[]): string {
    const path = tempDb();
    new SqliteStore(path);
    const db = new DatabaseSync(path);
    const insert = db.prepare(
      `INSERT INTO space_entries (space, problem, score, name, agent_note, software, method, seed, created_at, config)
       VALUES ('polyhedra', ?, 1, 'ann', '', NULL, NULL, NULL, 't', ?)`,
    );
    texts.forEach((text, i) => insert.run(`polyhedra/cubincub/${i + 1}`, text));
    db.exec("DELETE FROM meta WHERE key = 'configs_packed'");
    db.close();
    return path;
  }

  it("packs the text ones in steps, keeps where it stopped, and leaves what packing does not shorten", async () => {
    const texts = [config(30), "{}", config(3), config(100), config(10)];
    const path = olderDatabase(texts);
    const store = new SqliteStore(path);
    expect(store.configsMigrated()).toBe(false);
    expect(() => store.migrateConfigs(0)).toThrow(RangeError);
    const first = store.migrateConfigs(2);
    expect(first).toMatchObject({ done: false, cursor: 2, rows: 2, converted: 1, unreadable: 1, deleted: 0 });
    expect(first.bytesAfter).toBeLessThan(first.bytesBefore);
    expect(Object.values(forms(path))).toEqual(["blob", "text", "text", "text", "text"]);
    // a new store goes on after the stored cursor
    const again = new SqliteStore(path);
    expect(again.migrateConfigs(10)).toMatchObject({ done: false, cursor: 5, rows: 3, converted: 3 });
    expect(again.migrateConfigs(10)).toMatchObject({ done: true, rows: 0 });
    expect(again.configsMigrated()).toBe(true);
    expect(Object.values(forms(path))).toEqual(["blob", "text", "blob", "blob", "blob"]);
    for (let id = 1; id <= texts.length; id++) expect((await again.spaceGet(id))!.config).toBe(texts[id - 1]);
  });

  it("runs after the pieces migration, in the same run and with its own lines in the log", async () => {
    const path = olderDatabase([config(30), config(40), "{}"]);
    const db = new DatabaseSync(path);
    db.exec("DELETE FROM meta WHERE key = 'pieces_packed'");
    db.close();
    const log: string[] = [];
    const store = new SqliteStore(path);
    await store.startPiecesMigration({ batch: 2, pauseMs: 0, log: (m) => log.push(m) }).finished;
    expect(log).toHaveLength(4);
    expect(log[0]).toBe("[pieces] migration starting after row 0 of 0: 2 rows every 0 ms");
    expect(log[1]).toMatch(/^\[pieces\] migration complete: 0 converted \(0\.0 MB to 0\.0 MB\), 0 deleted, 0 left as text; 0 rows in \d+\.\d s of work\. /);
    expect(log[2]).toBe("[configs] migration starting after row 0 of 3: 2 rows every 0 ms");
    expect(log[3]).toMatch(/^\[configs\] migration complete: 2 converted \(0\.0 MB to 0\.0 MB\), 0 deleted, 1 left as text; 3 rows in \d+\.\d s of work\. /);
    expect(store.piecesMigrated() && store.configsMigrated()).toBe(true);
    // nothing left: no line
    const quiet: string[] = [];
    await new SqliteStore(path).startPiecesMigration({ batch: 2, pauseMs: 0, log: (m) => quiet.push(m) }).finished;
    expect(quiet).toEqual([]);
  });

  it("runs alone when the pieces are done, and not at all when switched off", async () => {
    const path = olderDatabase([config(30)]);
    const off: string[] = [];
    await new SqliteStore(path).startPiecesMigration({ batch: 0, pauseMs: 0, log: (m) => off.push(m) }).finished;
    expect(off).toEqual([]);
    expect(new SqliteStore(path).configsMigrated()).toBe(false);
    const log: string[] = [];
    await new SqliteStore(path).startPiecesMigration({ batch: 5, pauseMs: 0, log: (m) => log.push(m) }).finished;
    expect(log.map((l) => l.slice(0, 30))).toEqual(["[configs] migration starting a", "[configs] migration complete: "]);
    expect(Object.values(forms(path))).toEqual(["blob"]);
  });
});

// apps/server/scripts/configs-unpack.mjs, the way back to a server that reads only text; db-space.mjs reports the progress
describe("unpacking the configurations for an older server", () => {
  it("counts what is packed, then rewrites it as the same text and clears the migration's progress", async () => {
    const path = tempDb();
    const store = new SqliteStore(path);
    const texts = [config(60), "{}", config(300), JSON.stringify({ note: "é😀".repeat(50) })];
    for (const [i, text] of texts.entries()) await store.spaceSubmit(entry(`polyhedra/cubincub/${i + 1}`, 1, text));
    expect(Object.values(forms(path))).toEqual(["blob", "text", "blob", "blob"]);
    const node = (name: string, ...args: string[]) =>
      JSON.parse(execFileSync(process.execPath, ["--no-warnings", resolve(__dirname, `../scripts/${name}`), path, ...args]).toString());
    expect(node("db-space.mjs")).toMatchObject({ space_entries: 4, configs_migration: { done: true, last_id: 4 } });
    expect(node("configs-unpack.mjs")).toMatchObject({ rows: 3, packed: 3, unpacked: 0 });
    expect(Object.values(forms(path))).toEqual(["blob", "text", "blob", "blob"]);
    const done = node("configs-unpack.mjs", "--write");
    expect(done).toMatchObject({ rows: 3, packed: 3, unpacked: 3, unreadable: 0 });
    expect(done.bytes_after).toBe(Buffer.byteLength(texts[0]!) + Buffer.byteLength(texts[2]!) + Buffer.byteLength(texts[3]!));
    expect(Object.values(forms(path))).toEqual(["text", "text", "text", "text"]);
    const db = new DatabaseSync(path, { readOnly: true });
    expect((db.prepare("SELECT config FROM space_entries ORDER BY id").all() as { config: string }[]).map((r) => r.config)).toEqual(texts);
    db.close();
    expect(node("configs-unpack.mjs")).toMatchObject({ rows: 0, packed: 0 });
    expect(node("db-space.mjs")).toMatchObject({ configs_migration: { done: false, cursor: null } });
    // the current server packs them again from the first row
    const again = new SqliteStore(path);
    expect(again.configsMigrated()).toBe(false);
    await again.startPiecesMigration({ batch: 10, pauseMs: 0, log: () => {} }).finished;
    expect(Object.values(forms(path))).toEqual(["blob", "text", "blob", "blob"]);
  });
});
