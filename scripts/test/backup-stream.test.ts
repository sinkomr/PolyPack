import { execFileSync, spawn, spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { DatabaseSync } from "node:sqlite";
import { gunzipSync, gzipSync } from "node:zlib";
import { afterAll, beforeAll, describe, expect, it } from "vitest";

// `polypack-server backup-dump` (native/server/src/ops/backup_dump.rs) streams a database;
// deploy/fly/backup-rebuild.mjs rebuilds it. The test needs the release binary, so it is not part of
// `npm test`: `npm run test:server` runs it (vitest.server.config.ts), after the build of CI's `rust` job.
const server = resolve(__dirname, "../../native/target/release/polypack-server");
const rebuild = resolve(__dirname, "../../deploy/fly/backup-rebuild.mjs");

let dir = "";
let src = "";
let stream: Buffer;
afterAll(() => dir && rmSync(dir, { recursive: true, force: true }));

/** The dump of `path`, as the server's binary writes it (gzipped NDJSON). */
function dumpOf(path: string, env: Record<string, string> = {}) {
  return execFileSync(server, ["backup-dump"], { env: { ...process.env, POLYPACK_DB: path, ...env }, maxBuffer: 1 << 28 });
}

function everything(path: string) {
  const db = new DatabaseSync(path, { readOnly: true });
  const tables = db
    .prepare("SELECT name, sql FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name")
    .all() as { name: string; sql: string }[];
  const out: Record<string, unknown> = {
    schema: db.prepare("SELECT type, name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' ORDER BY name").all(),
    sequence: db.prepare("SELECT name, seq FROM sqlite_sequence ORDER BY name").all(),
  };
  for (const t of tables) {
    const s = db.prepare(`SELECT rowid AS _r, *, typeof(v) AS _t FROM "${t.name}" ORDER BY rowid`);
    s.setReadBigInts(true);
    out[t.name] = s.all();
  }
  db.close();
  return out;
}

const PAIRS = 1000;

function sample(path: string) {
  const db = new DatabaseSync(path);
  db.exec(`
    CREATE TABLE items (id INTEGER PRIMARY KEY AUTOINCREMENT, v, score REAL, note TEXT, data BLOB);
    CREATE INDEX items_score ON items (score, id);
    CREATE TABLE pairs (a INTEGER NOT NULL, b INTEGER NOT NULL, v, PRIMARY KEY (a, b));
  `);
  const put = db.prepare("INSERT INTO items (v, score, note, data) VALUES (?, ?, ?, ?)");
  const f64 = new Uint8Array(new Float64Array([-0, 1e6, Math.PI, -1e-300]).buffer);
  put.run(1.0, 2.0000000000000004, "plain", f64);
  put.run(-0, -0, "négatif ∅ 🧩", new Uint8Array(0));
  put.run(9007199254740993n, 1e308, null, null);
  put.run("text", Infinity, '{"x":1}', new Uint8Array([0, 10, 13, 255]));
  put.run(null, -Infinity, "", null);
  put.run(42n, 0.1, "the last row, deleted below", null);
  db.exec("DELETE FROM items WHERE id = 6");
  const pair = db.prepare("INSERT INTO pairs VALUES (?, ?, ?)");
  // one transaction (a commit per row is what made this slow). A thousand rows of long values give a stream of
  // well over 64 KiB, so that both the compressed file and the decompressed lines reach the rebuild in many chunks
  db.exec("BEGIN");
  for (let i = 0; i < PAIRS; i++)
    pair.run(i % 97, i, i % 3 ? i / 7 : `r${i}-${((i * 2654435761) >>> 0).toString(36).repeat(30)}`);
  db.exec("COMMIT");
  db.close();
}

describe("streaming backup", () => {
  beforeAll(() => {
    // a missing binary is a failure, not a skipped test: the dump is what the backups depend on
    if (!existsSync(server)) throw new Error(`${server} is missing: run \`cargo build --release -p polypack-server\` in native/ first`);
    dir = mkdtempSync(join(tmpdir(), "polypack-backup-"));
    src = join(dir, "src.sqlite");
    sample(src);
    stream = dumpOf(src);
    writeFileSync(join(dir, "dump.gz"), stream);
  });

  it("rebuilds a database exactly, values, types, schema and AUTOINCREMENT counters included", () => {
    // the stream crosses several chunks of the readers (16 KiB of gunzip output), and the 97 keys of `a` repeat
    expect(gunzipSync(stream).length).toBeGreaterThan(4 * 16384);
    const out = join(dir, "out.sqlite");
    const report = JSON.parse(execFileSync(process.execPath, [rebuild, join(dir, "dump.gz"), out]).toString());
    expect(report).toEqual({ rows: { items: 5, pairs: PAIRS }, superseded: 0, check: "ok", as_of: expect.any(String) });
    // when the dump ended, as its end line says
    expect(report.as_of).toBe(JSON.parse(gunzipSync(stream).toString().trimEnd().split("\n").at(-1)!).as_of);
    expect(everything(out)).toEqual(everything(src));
    // AUTOINCREMENT goes on from the deleted row 6, as it would on the server
    const db = new DatabaseSync(out);
    db.prepare("INSERT INTO items (v) VALUES (1)").run();
    expect(db.prepare("SELECT MAX(id) AS id FROM items").get()).toEqual({ id: 7 });
    db.close();
  });

  it("refuses a stream that was cut short and leaves no database behind", () => {
    // whole gzip members cut at a line boundary: decompress, drop the end marker, recompress
    const lines = gunzipSync(stream).toString().trimEnd().split("\n");
    writeFileSync(join(dir, "short.gz"), gzipSync(lines.slice(0, -1).join("\n") + "\n"));
    writeFileSync(join(dir, "torn.gz"), stream.subarray(0, Math.floor(stream.length / 2)));
    for (const name of ["short.gz", "torn.gz"]) {
      const out = join(dir, `${name}.sqlite`);
      const r = spawnSync(process.execPath, [rebuild, join(dir, name), out]);
      expect(r.status, name).not.toBe(0);
      expect(existsSync(out), name).toBe(false);
    }
    expect(readFileSync(join(dir, "src.sqlite")).length).toBeGreaterThan(0);
  });

  it("dumps the same rows each time, as the settings of the dump leave them", () => {
    // the first line and the last carry the dump's own times; the rows between are the database's
    const rows = (gz: Buffer) => gunzipSync(gz).toString().split("\n").slice(1, -2);
    expect(rows(dumpOf(src))).toEqual(rows(stream));
    // a chunk of one row and the slowest gzip level change how it is read and compressed, not what it holds
    expect(rows(dumpOf(src, { POLYPACK_DUMP_CHUNK: "1", POLYPACK_DUMP_LEVEL: "9" }))).toEqual(rows(stream));
  });
});

// The entries are read a chunk at a time with the server writing in between; the copy must be the database as it
// was at the end, and no read may stay open between two chunks (that is what let the write-ahead log grow).
describe("streaming backup of a database that is written to meanwhile", () => {
  /**
   * Runs the binary's dump with POLYPACK_DUMP_HANDSHAKE, which makes it write "chunk <table>" to stderr after each
   * chunk and wait for a line on stdin: `between` runs then, outside any read, as the server's own writes would.
   */
  function dumpWhileWriting(path: string, file: string, chunk: number, between: (table: string) => void) {
    return new Promise<{ chunks: number }>((resolveRun, reject) => {
      const child = spawn(server, ["backup-dump"], {
        env: { ...process.env, POLYPACK_DB: path, POLYPACK_DUMP_CHUNK: String(chunk), POLYPACK_DUMP_HANDSHAKE: "1" },
        stdio: ["pipe", "pipe", "pipe"],
      });
      const parts: Buffer[] = [];
      child.stdout.on("data", (d: Buffer) => parts.push(d));
      let err = "";
      let answered = 0;
      child.stderr.on("data", (d: Buffer) => {
        err += d.toString();
        // whole lines only: the last piece after the final newline may be half a line
        const asked = err.split("\n").slice(0, -1).filter((line) => line.startsWith("chunk "));
        while (answered < asked.length) {
          try {
            between(asked[answered]!.slice("chunk ".length));
          } catch (e) {
            child.kill();
            reject(e);
            return;
          }
          answered++;
          child.stdin.write("\n");
        }
      });
      child.on("error", reject);
      child.on("close", (code) => {
        if (code !== 0) return reject(new Error(`the dump ended with ${code}: ${err}`));
        writeFileSync(file, Buffer.concat(parts));
        resolveRun({ chunks: Number(/chunks read: (\d+);/.exec(err)![1]) });
      });
    });
  }

  it("leaves no read open between chunks and rebuilds the database as it was at the end", async () => {
    const live = join(dir, "live.sqlite");
    const db = new DatabaseSync(live);
    db.exec(`
      PRAGMA journal_mode = WAL;
      CREATE TABLE entries (id INTEGER PRIMARY KEY AUTOINCREMENT, problem INTEGER NOT NULL, v, data BLOB);
      CREATE INDEX entries_problem ON entries (problem, id);
      CREATE TABLE notes (id INTEGER PRIMARY KEY AUTOINCREMENT, v);
      CREATE TABLE counts (problem INTEGER PRIMARY KEY, v INTEGER NOT NULL);
    `);
    const add = db.prepare("INSERT INTO entries (problem, v, data) VALUES (?, ?, ?)");
    const count = db.prepare("INSERT INTO counts VALUES (?, 1) ON CONFLICT (problem) DO UPDATE SET v = v + 1");
    // as the server stores a new leader: the new row, the count, and the problem's other rows gone, in one commit
    const submit = (problem: number, v: number) => {
      db.exec("BEGIN IMMEDIATE");
      const id = add.run(problem, v, new Uint8Array(new Float64Array([v, -0, problem]).buffer)).lastInsertRowid;
      count.run(problem);
      db.prepare("DELETE FROM entries WHERE problem = ? AND id != ?").run(problem, id);
      db.exec("COMMIT");
    };
    for (let problem = 0; problem < 200; problem++) submit(problem, problem / 3);
    db.exec("INSERT INTO notes (v) VALUES ('first')");

    let chunks = 0;
    let step = 0;
    const blocked: number[] = [];
    const { chunks: counted } = await dumpWhileWriting(live, join(dir, "live.gz"), 16, (table) => {
      if (table !== "entries") return;
      chunks++;
      // leaders replaced behind the chunks already read and ahead of them, problems that are new, an entry
      // removed outright on each side, and a table that is read whole
      submit((step * 37) % 200, 1000 + step);
      submit(199 - ((step * 53) % 200), 2000 + step);
      submit(200 + step, 3000 + step);
      if (step === 2) db.exec("DELETE FROM entries WHERE problem IN (1, 198)");
      if (step === 3) db.exec("INSERT INTO notes (v) VALUES ('added during the dump')");
      step++;
      // a checkpoint that empties the log is refused while any read transaction is open
      blocked.push(Number((db.prepare("PRAGMA wal_checkpoint(TRUNCATE)").get() as { busy: number | bigint }).busy));
    });
    // the row counts the dump's end line gives
    const rows = JSON.parse(gunzipSync(readFileSync(join(dir, "live.gz"))).toString().trimEnd().split("\n").at(-1)!).rows;
    expect(chunks).toBeGreaterThan(10);
    // the chunks of `entries`, and the one of `notes`
    expect(counted).toBe(chunks + 1);
    expect(blocked.every((busy) => busy === 0)).toBe(true);
    db.exec("PRAGMA wal_checkpoint(TRUNCATE)");
    db.close();

    const copy = join(dir, "live-copy.sqlite");
    const report = JSON.parse(execFileSync(process.execPath, [rebuild, join(dir, "live.gz"), copy]).toString());
    expect(report.check).toBe("ok");
    expect(report.rows).toEqual(rows);
    // rows that a chunk read and a later submission replaced reached the stream and were dropped again
    expect(report.superseded).toBeGreaterThan(5);
    expect(everything(copy)).toEqual(everything(live));
    const check = new DatabaseSync(copy, { readOnly: true });
    expect(check.prepare("SELECT COUNT(*) AS c, COUNT(DISTINCT problem) AS p FROM entries").get()).toEqual({
      c: rows.entries,
      p: rows.entries,
    });
    check.close();
  });

  it("refuses a stream whose chunks miss a row the table held at the end", () => {
    // the same stream with one row of the chunks taken out: the rowids listed at the end no longer all arrive
    const lines = gunzipSync(readFileSync(join(dir, "live.gz")))
      .toString()
      .trimEnd()
      .split("\n");
    const at = lines.findIndex((line) => line.startsWith("[")) + 3;
    writeFileSync(join(dir, "missing.gz"), gzipSync([...lines.slice(0, at), ...lines.slice(at + 1)].join("\n") + "\n"));
    const out = join(dir, "missing.sqlite");
    const r = spawnSync(process.execPath, [rebuild, join(dir, "missing.gz"), out]);
    expect(r.status).not.toBe(0);
    expect(r.stderr.toString()).toMatch(/rows it held at the end/);
    expect(existsSync(out)).toBe(false);
  });
});
