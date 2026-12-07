/**
 * The records snapshot over HTTP: the manifest the server builds at startup (the nightly hour comes later),
 * the files it generates from the leaders on request, and the limits on fetching them. The entries are in
 * the database before the server starts (support.ts); SNAPSHOT_DIR names the directory of the manifest.
 *
 * The TypeScript test also called the snapshot module directly (buildSnapshot, snapshotSource, Gate, cleanSnapshotDir,
 * scheduleSnapshots) with a store it could wrap; those cases are in README.md with where they live now.
 */
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { gunzipSync } from "node:zlib";
import { hasRecord, parseSpaceId, problemOf } from "@polypack/spaces";
import { loadSpacesIndex } from "@polypack/spaces/load";
import { afterEach, describe, expect, it } from "vitest";
import { createApp } from "../../../test-support/rust-server";
import { Row, SpaceRow, adminPost, insertRow, insertSpaceRow, seeded } from "./support";

const SNAPSHOT_FORMAT = 3;
const index = loadSpacesIndex(join(import.meta.dirname, "../../.."));
const freshDir = () => mkdtempSync(join(tmpdir(), "polypack-snapshot-"));
/** The closed problem of these tests: 4 squares in a square (a published value that is proven). */
const published = [
  {
    N: 4,
    M: 4,
    P: 4,
    value: 4,
    display: "4.00",
    display_precision: 2,
    status: "proven",
    source_name: "test",
    source_url: "https://example.invalid",
    accessed: "2026-10-07",
    conversion_note: "none",
  },
];
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const until = async (check: () => boolean | Promise<boolean>, ms = 15000) => {
  for (const t0 = Date.now(); !(await check()); await sleep(25)) if (Date.now() - t0 > ms) throw new Error("timed out");
};

interface Entry extends Row {
  id?: number;
}
/** A leader of a pair: awkward doubles in the pieces, which must come back bit for bit. */
function entry(N: number, M: number, P: number, score: number, name = "Ada"): Entry {
  return {
    N,
    M,
    P,
    score,
    name,
    agent_note: "a note",
    found_with: "optimizer",
    method: "harden",
    seed: 1,
    budget: '{"time_s":1}',
    pieces: JSON.stringify(poses(P)),
    container_phi: 0.1 + 0.2,
    created_at: "2026-10-23T00:00:00Z",
  };
}
const poses = (P: number) =>
  Array.from({ length: P }, (_, i) => ({ x: i + 0.1 + 1e-17 * i, y: -1 / 3, theta: Math.PI / (i + 7) }));

function spaceEntry(problem: string, score: number, name = "Ada"): SpaceRow {
  return {
    space: problem.split("/")[0]!,
    problem,
    score,
    name,
    agent_note: "a note",
    software: "polypack-volunteer 1.0",
    method: "boundary compression search",
    seed: 3,
    // awkward doubles: they must come back bit for bit
    config: JSON.stringify({ s: score, pieces: [{ cell: 0, u: [0.1 + 0.2, -1 / 3, 1e-17] }] }),
    created_at: "2026-10-25T00:00:00Z",
  };
}

/** What a pair's file holds for the leaders `rows`, as the format says. */
function expectedPair(N: number, M: number, rows: Entry[]): string {
  const lines = rows.map((s) =>
    JSON.stringify({
      P: s.P,
      score: s.score,
      id: s.id,
      name: s.name,
      found_with: s.found_with,
      verification: s.verification ?? "none",
      created_at: s.created_at,
      container_phi: s.container_phi,
      pieces: poses(s.P).map((p) => [p.x, p.y, p.theta]),
    }),
  );
  return `{"format":${SNAPSHOT_FORMAT},"N":${N},"M":${M},"records":[${lines.length ? "\n" : ""}${lines.join(",\n")}\n]}\n`;
}

/** The fingerprint of the leaders `rows` as the format defines it. */
function expectedFingerprint(rows: Entry[]): string {
  const h = createHash("sha256").update(`format ${SNAPSHOT_FORMAT}\n`);
  for (const s of rows) h.update(JSON.stringify([s.P, s.id, s.name, s.found_with, s.verification ?? "none"]) + "\n");
  return h.digest("hex");
}

interface Manifest {
  format: number;
  units: string;
  generated_at: string;
  completed_at?: string;
  records: number;
  pieces: number;
  files: { N: number; M: number; file: string; records: number; pieces: number; as_of: string; fingerprint: string }[];
  spaces?: { space: string; file: string; records: number; pieces: number; as_of: string; fingerprint: string }[];
}

const apps: ReturnType<typeof createApp>[] = [];
afterEach(async () => {
  for (const a of apps.splice(0)) await a.stop();
});

/** A server with a snapshot directory, over a database that `fill` has written to. */
async function serve(
  fill: (db: import("node:sqlite").DatabaseSync) => void,
  options: Partial<Parameters<typeof createApp>[0]> & { dir?: string; startDelayMs?: number } = {},
) {
  const dir = options.dir ?? freshDir();
  const store = await seeded(fill);
  const { dir: _dir, startDelayMs, ...rest } = options;
  const app = createApp({
    store,
    records: published,
    ...rest,
    env: { SNAPSHOT_DIR: dir, ...rest.env },
    testOptions: { snapshotStartDelayMs: startDelayMs ?? 50, ...rest.testOptions },
  });
  apps.push(app);
  return { app, dir, store };
}

/** Waits until the manifest the server serves is complete (the build at startup is over), and returns it. */
async function built(app: ReturnType<typeof createApp>): Promise<Manifest> {
  let m: Manifest | null = null;
  await until(async () => {
    const r = await app.request("/api/snapshot");
    if (r.status !== 200) return false;
    const body = (await r.json()) as Manifest;
    if (body.completed_at === undefined || body.completed_at < body.generated_at) return false;
    m = body;
    return true;
  });
  return m!;
}
const manifestOf = (dir: string): Manifest | null =>
  existsSync(join(dir, "manifest.json")) ? JSON.parse(readFileSync(join(dir, "manifest.json"), "utf8")) : null;

async function download(app: ReturnType<typeof createApp>, name: string, ip?: string) {
  const r = await app.request(`/api/snapshot/${name}`, ip ? { headers: { "x-test-client-ip": ip } } : undefined);
  const body = Buffer.from(await r.arrayBuffer());
  return { r, body, text: r.status === 200 ? gunzipSync(body).toString("utf8") : "" };
}

/** The three pairs of the files' tests: leaders at P = 2 and 3 of 4/4, one of 0/3, a rival and a closed problem left out. */
function pairs(db: import("node:sqlite").DatabaseSync) {
  const ids = { p2: entry(4, 4, 2, 2.5), p3: entry(4, 4, 3, 3), circle: entry(0, 3, 3, 4.1) };
  for (const e of [ids.p2, ids.p3, ids.circle]) e.id = insertRow(db, e);
  insertRow(db, entry(4, 4, 2, 2.6, "Bob")); // not the leader
  insertRow(db, entry(4, 4, 4, 2)); // closed: left out
  return ids;
}

describe("the records snapshot", () => {
  it("is a manifest of format 3, with each file's counts and fingerprint but no bytes or hash, and nothing else on disk", async () => {
    let a!: Entry;
    let b!: Entry;
    const { app, dir } = await serve((db) => {
      a = entry(4, 4, 2, 2.5);
      a.id = insertRow(db, a);
      insertRow(db, entry(4, 4, 2, 2.6, "Bob")); // not the leader
      insertRow(db, entry(4, 4, 4, 2)); // closed: left out
      b = entry(0, 3, 3, 4.1);
      b.id = insertRow(db, b);
    });
    const m = await built(app);
    expect(m).toMatchObject({ format: 3, units: "diameter", records: 2, pieces: 5, spaces: [] });
    expect(m.files).toEqual([
      {
        N: 0,
        M: 3,
        file: "0-3.json.gz",
        records: 1,
        pieces: 3,
        as_of: expect.any(String),
        fingerprint: expectedFingerprint([b]),
      },
      {
        N: 4,
        M: 4,
        file: "4-4.json.gz",
        records: 1,
        pieces: 2,
        as_of: expect.any(String),
        fingerprint: expectedFingerprint([a]),
      },
    ]);
    expect(Object.keys(m.files[0])).not.toContain("bytes");
    expect(Object.keys(m.files[0])).not.toContain("sha256");
    expect(manifestOf(dir)).toEqual(m);
    // no file but the manifest
    expect(readdirSync(dir)).toEqual(["manifest.json"]);
  });

  it("does not reuse a manifest of format 2 or 1", async () => {
    for (const format of [2, 1]) {
      const dir = freshDir();
      // a manifest as an older server left it, with as_of times it must not keep
      const old = {
        format,
        units: "diameter",
        generated_at: new Date().toISOString(),
        completed_at: new Date().toISOString(),
        records: 2,
        pieces: 5,
        files: [
          {
            N: 0,
            M: 3,
            file: "0-3.json.gz",
            records: 1,
            pieces: 3,
            as_of: "2020-01-01T00:00:00.000Z",
            fingerprint: "x",
          },
          {
            N: 4,
            M: 4,
            file: "4-4.json.gz",
            records: 1,
            pieces: 2,
            as_of: "2020-01-01T00:00:00.000Z",
            fingerprint: "y",
          },
        ],
      };
      writeFileSync(join(dir, "manifest.json"), JSON.stringify(old));
      const { app } = await serve(
        (db) => {
          insertRow(db, entry(0, 0, 2, 3));
          insertRow(db, entry(4, 4, 2, 2.5));
        },
        { dir },
      );
      const m = await until(async () => manifestOf(dir)?.format === 3).then(() => manifestOf(dir)!);
      await built(app);
      expect(m).toMatchObject({ format: 3, units: "diameter" });
      expect(manifestOf(dir)!.files.map((f) => f.file)).toEqual(["0-0.json.gz", "4-4.json.gz"]);
      expect(manifestOf(dir)!.files.map((f) => f.as_of)).not.toContain("2020-01-01T00:00:00.000Z");
    }
  });

  it("deletes the files an older server stored, and what an interrupted build left, once it has built", async () => {
    const dir = freshDir();
    writeFileSync(join(dir, "4-4.json.gz"), "stored".repeat(100));
    writeFileSync(join(dir, "7-7.json.gz"), "an orphan");
    writeFileSync(join(dir, "space-sphere.json.gz"), "a space");
    writeFileSync(join(dir, ".4-4.json.gz.tmp"), "left over");
    mkdirSync(join(dir, "kept.json.gz"));
    const log: string[] = [];
    const { app } = await serve((db) => insertRow(db, entry(4, 4, 2, 2.5)), { dir, log: (l) => log.push(l) });
    await built(app);
    expect(readdirSync(dir).sort()).toEqual(["kept.json.gz", "manifest.json"]);
    expect(log).toContain("[snapshot] 4 stored file(s) removed, 625 bytes freed");
  });
});

describe("the spaces in the snapshot", () => {
  it("are listed apart with their counts and fingerprint, one entry per space with an open leader", async () => {
    const { app, dir } = await serve((db) => {
      insertRow(db, entry(4, 4, 2, 2.5));
      insertSpaceRow(db, spaceEntry("boundary/tesseract/cube/12", 1.24));
      insertSpaceRow(db, spaceEntry("boundary/tesseract/ball/9", 2.1));
      insertSpaceRow(db, spaceEntry("boundary/tesseract/ball/9", 2.2, "Bob")); // not the leader
      insertSpaceRow(db, spaceEntry("sphere/4/12", 3.1));
      insertSpaceRow(db, spaceEntry("sphere/0/2", 1)); // closed: left out
      insertSpaceRow(db, spaceEntry("boundary/tesseract/ball/99", 5)); // not in the catalogue: left out
    });
    const m = await built(app);
    // the pairs alone in `files` and in the totals
    expect(m.files.map((f) => f.file)).toEqual(["4-4.json.gz"]);
    expect([m.records, m.pieces]).toEqual([1, 2]);
    // in the order of the spaces
    expect(m.spaces!.map((f) => [f.space, f.file, f.records, f.pieces])).toEqual([
      ["sphere", "space-sphere.json.gz", 1, 12],
      ["boundary", "space-boundary.json.gz", 2, 21],
    ]);
    for (const f of m.spaces!)
      expect(Object.keys(f).sort()).toEqual(["as_of", "file", "fingerprint", "pieces", "records", "space"]);
    expect(readdirSync(dir)).toEqual(["manifest.json"]);
  });

  it("refuse a manifest whose `spaces` is not a list: nothing is served from it, and the next build replaces it", async () => {
    const dir = freshDir();
    writeFileSync(
      join(dir, "manifest.json"),
      JSON.stringify({
        format: 3,
        units: "diameter",
        generated_at: "2031-03-09T05:00:01.000Z",
        completed_at: "2031-03-09T05:00:01.000Z",
        records: 0,
        pieces: 0,
        files: [],
        spaces: {},
      }),
    );
    const { app } = await serve((db) => insertSpaceRow(db, spaceEntry("sphere/4/12", 3.1)), { dir, startDelayMs: 600 });
    // before the build nothing is served from the manifest
    expect((await app.request("/api/snapshot")).status).toBe(404);
    expect((await app.request("/api/snapshot/space-sphere.json.gz")).status).toBe(404);
    const m = await built(app);
    expect(m.spaces!.map((f) => f.file)).toEqual(["space-sphere.json.gz"]);
  });
});

describe("the spaces in the snapshot, placed", () => {
  it("place entries on problems of a space's domain without a record, after the records", async () => {
    // two problems of the polyhedra's domain that have no research record (P of one below the other's), and
    // two ids outside the domain: P above 500, and a shape that does not exist
    const open: string[] = [];
    for (const shape of ["kttinpkd", "cubincub"])
      for (let P = 2; P <= 500 && open.length < 2; P++) {
        const id = `polyhedra/${shape}/${P}`;
        const parsed = parseSpaceId("polyhedra", id);
        const p = typeof parsed === "string" ? null : problemOf(index.polyhedra!, parsed);
        if (p && !hasRecord(p)) {
          open.push(id);
          break;
        }
      }
    expect(open).toHaveLength(2);
    const [low, high] = open.sort((a, b) => Number(a.split("/")[2]) - Number(b.split("/")[2])) as [string, string];
    let ids: number[] = [];
    const { app } = await serve((db) => {
      ids = [
        insertSpaceRow(db, spaceEntry(high, 5)),
        insertSpaceRow(db, spaceEntry(low, 4)),
        insertSpaceRow(db, spaceEntry("polyhedra/kttinpkd/501", 3)),
        insertSpaceRow(db, spaceEntry("polyhedra/kttinxyz/7", 3)),
      ];
    });
    const m = await built(app);
    const polyhedra = m.spaces!.find((f) => f.space === "polyhedra")!;
    expect(polyhedra).toMatchObject({ records: 2, pieces: Number(low.split("/")[2]) + Number(high.split("/")[2]) });
    const { text } = await download(app, "space-polyhedra.json.gz");
    // in the order of the domain's P, after the problems that have records
    expect(JSON.parse(text).records.map((r: { id: number }) => r.id)).toEqual([ids[1], ids[0]]);
  });
});

describe("generating a large pair", () => {
  it("generates a full pair of 500 records: the counts of the manifest, the file, and a time", async () => {
    // P from 1 to 500, as many records as a pair can hold (125,250 pieces), with coordinates that do not compress away
    let seed = 12345;
    const random = () => ((seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296) * 20 - 10;
    const { app } = await serve(
      (db) => {
        db.exec("BEGIN");
        for (let P = 1; P <= 500; P++)
          insertRow(db, {
            N: 4,
            M: 4,
            P: P,
            score: 1 + P,
            name: "Ada",
            found_with: "optimizer",
            method: "harden",
            seed: 1,
            budget: '{"time_s":1}',
            pieces: JSON.stringify(Array.from({ length: P }, () => ({ x: random(), y: random(), theta: random() }))),
            container_phi: 0.1,
            created_at: "2026-10-23T00:00:00Z",
          });
        db.exec("COMMIT");
      },
      { records: [] },
    );
    const m = await built(app);
    expect(m.files[0]).toMatchObject({ records: 500, pieces: 125_250 });
    await download(app, "4-4.json.gz"); // warm up the code paths, then measure
    const started = performance.now();
    const { r, body, text } = await download(app, "4-4.json.gz");
    const took = performance.now() - started;
    console.log(
      `[snapshot] full pair, 500 records and 125,250 pieces: ${took.toFixed(0)} ms to generate ${(body.length / 1e6).toFixed(2)} MB gzipped (${(text.length / 1e6).toFixed(1)} MB of JSON)`,
    );
    expect(r.headers.get("x-snapshot-records")).toBe("500");
    expect(JSON.parse(text).records).toHaveLength(500);
    expect(took).toBeLessThan(10_000);
  }, 120_000);
});

describe("GET /api/snapshot", () => {
  it("serves the manifest, and answers 404 before the first build and on a server that builds none", async () => {
    const { app, dir } = await serve((db) => insertRow(db, entry(4, 4, 2, 2.5)), { startDelayMs: 1200 });
    let r = await app.request("/api/snapshot");
    expect(r.status).toBe(404);
    expect(await r.json()).toEqual({ error: "no snapshot has been built yet" });
    expect((await app.request("/api/snapshot/4-4.json.gz")).status).toBe(404);

    const m = await built(app);
    r = await app.request("/api/snapshot");
    expect(r.status).toBe(200);
    expect(r.headers.get("cache-control")).toBe("no-cache");
    expect(await r.json()).toEqual(manifestOf(dir));
    expect(m.records).toBe(1);

    // a server without SNAPSHOT_DIR
    const none = createApp({ records: published });
    apps.push(none);
    r = await none.request("/api/snapshot");
    expect(r.status).toBe(404);
    expect(await r.json()).toEqual({ error: "this server builds no snapshots" });
    expect((await none.request("/api/snapshot/4-4.json.gz")).status).toBe(404);
  });
});

describe("GET /api/snapshot/{file}", () => {
  async function setup(extra: Parameters<typeof serve>[1] = {}) {
    let ids!: ReturnType<typeof pairs>;
    const s = await serve((db) => {
      ids = pairs(db);
    }, extra);
    const m = await built(s.app);
    return { ...s, ids, m };
  }

  it("generates the file from the leaders, line for line, with the headers the route has always sent", async () => {
    const { app, dir, ids, m } = await setup();
    const { r, body, text } = await download(app, "4-4.json.gz");
    expect(r.status).toBe(200);
    expect(r.headers.get("content-type")).toBe("application/gzip");
    expect(r.headers.get("content-disposition")).toBe('attachment; filename="4-4.json.gz"');
    expect(r.headers.get("cache-control")).toBe("public, max-age=300");
    expect(r.headers.get("content-length")).toBe(String(body.length));
    expect(text).toBe(expectedPair(4, 4, [ids.p2, ids.p3]));
    // one record per line
    expect(text.split("\n")).toHaveLength(5);
    const doc = JSON.parse(text);
    expect(doc).toMatchObject({ format: 3, N: 4, M: 4 });
    expect(doc.records[0].pieces[1][0]).toBe(1 + 0.1 + 1e-17); // full precision survives
    // the fingerprint of what was written is the manifest's, since nothing changed
    expect(r.headers.get("x-snapshot-fingerprint")).toBe(m.files[1].fingerprint);
    expect(r.headers.get("x-snapshot-fingerprint")).toBe(expectedFingerprint([ids.p2, ids.p3]));
    expect(r.headers.get("x-snapshot-records")).toBe("2");
    expect((await download(app, "0-3.json.gz")).text).toBe(expectedPair(0, 3, [ids.circle]));
    // nothing was stored by the request
    expect(readdirSync(dir)).toEqual(["manifest.json"]);
  });

  it("does not send a stored file, whatever the directory holds", async () => {
    const { app, dir, ids } = await setup();
    writeFileSync(join(dir, "4-4.json.gz"), "stale bytes");
    expect((await download(app, "4-4.json.gz")).text).toBe(expectedPair(4, 4, [ids.p2, ids.p3]));
  });

  it("answers 404 for any name the manifest does not list", async () => {
    const { app, dir } = await setup();
    writeFileSync(join(dir, "space-torus.json.gz"), "not listed");
    for (const name of [
      "9-9.json.gz",
      "4-5.json.gz",
      "space-torus.json.gz",
      "space-sphere.json.gz", // no entry in this store: not in the manifest
      "space-Sphere.json.gz",
      "space-.json.gz",
      "manifest.json",
      "4-4.json",
      "04-4.json.gz",
      "..%2F4-4.json.gz",
      "space-..%2Fmanifest.json.gz",
    ]) {
      const res = await app.request(`/api/snapshot/${name}`);
      expect(res.status, name).toBe(404);
      expect(await res.json()).toEqual({ error: "no such snapshot file" });
    }
    // a pair that came after the manifest, by a submission of two pentagons in a pentagon
    const board = {
      N: 5,
      M: 5,
      P: 2,
      pieces: [0, 1].map((x) => ({ x: x * 2, y: 0, theta: 0 })),
      container_phi: 0,
      name: "Neu",
      units: "diameter",
    };
    const r = await app.request("/api/submit", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(board),
    });
    expect(r.status).toBe(200);
    writeFileSync(join(dir, "6-6.json.gz"), "not listed");
    expect((await app.request("/api/snapshot/5-5.json.gz")).status).toBe(404);
    expect((await app.request("/api/snapshot/6-6.json.gz")).status).toBe(404);
  });

  it("shows a leader that changed after the manifest was built, and says so in the fingerprint", async () => {
    const { app, ids, m } = await setup({ adminToken: "secret" });
    const built = m.files[1];
    // a better leader for P = 2, by a submission of the board kind the server accepts, and a rename by the administrator
    const squares = (P: number, gap: number) => ({
      N: 4,
      M: 4,
      P,
      pieces: Array.from({ length: P }, (_, i) => ({ x: i * gap, y: 0, theta: Math.PI / 4 })),
      container_phi: 0,
      name: "Cy",
      units: "diameter",
    });
    const post = async (body: unknown) =>
      (
        await app.request("/api/submit", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify(body),
        })
      ).json() as Promise<{ leader: boolean; id: number; score: number }>;
    const better = await post(squares(2, 1.3));
    expect(better.leader).toBe(true);
    const p5 = await post(squares(5, 1.4));
    expect(p5.leader).toBe(true);
    expect((await adminPost(app, "/api/admin/edit", { id: ids.p3.id, name: "Di" })).status).toBe(200);
    const { r, text } = await download(app, "4-4.json.gz");
    expect(r.status).toBe(200);
    const doc = JSON.parse(text);
    expect(doc.records.map((x: { P: number }) => x.P)).toEqual([2, 3, 5]);
    expect(doc.records.map((x: { name: string }) => x.name)).toEqual(["Cy", "Di", "Cy"]);
    expect(doc.records.map((x: { id: number }) => x.id)).toEqual([better.id, ids.p3.id, p5.id]);
    expect(r.headers.get("x-snapshot-records")).toBe("3");
    const leaders = doc.records as { P: number; id: number; name: string; found_with: string; verification: string }[];
    const fingerprint = createHash("sha256")
      .update(`format ${SNAPSHOT_FORMAT}\n`)
      .update(leaders.map((l) => JSON.stringify([l.P, l.id, l.name, l.found_with, l.verification]) + "\n").join(""))
      .digest("hex");
    expect(r.headers.get("x-snapshot-fingerprint")).toBe(fingerprint);
    expect(r.headers.get("x-snapshot-fingerprint")).not.toBe(built.fingerprint);
    // the manifest still lists the file, with the old counts, until the next build
    const again = (await (await app.request("/api/snapshot")).json()) as Manifest;
    expect(again.files[1]).toEqual(built);
  });

  it("generates the file of a space, with its entries' configurations as stored", async () => {
    let ids!: { cube: number; ball: number; sphere: number };
    const { app, dir } = await serve((db) => {
      insertRow(db, entry(4, 4, 2, 2.5));
      ids = {
        cube: insertSpaceRow(db, spaceEntry("boundary/tesseract/cube/12", 1.24)),
        ball: insertSpaceRow(db, spaceEntry("boundary/tesseract/ball/9", 2.1)),
        sphere: 0,
      };
      insertSpaceRow(db, spaceEntry("boundary/tesseract/ball/9", 2.2, "Bob")); // not the leader
      ids.sphere = insertSpaceRow(db, spaceEntry("sphere/4/12", 3.1));
      insertSpaceRow(db, spaceEntry("sphere/0/2", 1)); // closed: left out
    });
    const m = await built(app);
    const { r, text } = await download(app, "space-boundary.json.gz");
    expect(r.status).toBe(200);
    expect(r.headers.get("content-type")).toBe("application/gzip");
    const doc = JSON.parse(text);
    expect(doc).toMatchObject({ format: 3, space: "boundary" });
    // in catalogue order: balls before cubes, one record per line
    expect(doc.records.map((x: { id: number }) => x.id)).toEqual([ids.ball, ids.cube]);
    expect(text.split("\n")).toHaveLength(5);
    const cubeConfig = spaceEntry("boundary/tesseract/cube/12", 1.24).config!;
    expect(doc.records[1]).toEqual({
      problem: "boundary/tesseract/cube/12",
      P: 12,
      score: 1.24,
      id: ids.cube,
      name: "Ada",
      software: "polypack-volunteer 1.0",
      method: "boundary compression search",
      created_at: "2026-10-25T00:00:00Z",
      config: JSON.parse(cubeConfig),
    });
    expect(text).toContain(`"config":${cubeConfig}}`);
    expect(Object.keys(doc.records[1])).toEqual([
      "problem",
      "P",
      "score",
      "id",
      "name",
      "software",
      "method",
      "created_at",
      "config",
    ]);
    expect(doc.records[1].config.pieces[0].u).toEqual([0.1 + 0.2, -1 / 3, 1e-17]);
    expect(r.headers.get("x-snapshot-fingerprint")).toBe(m.spaces!.find((f) => f.space === "boundary")!.fingerprint);
    expect(r.headers.get("x-snapshot-records")).toBe("2");
    expect((await download(app, "space-sphere.json.gz")).text).toContain(`"id":${ids.sphere}`);
    expect(readdirSync(dir)).toEqual(["manifest.json"]);
  });

  it("answers HEAD without generating anything, and counts it for no limit", async () => {
    const { app } = await setup({ limits: { snapshotFilesPerHour: 1 } });
    for (let i = 0; i < 5; i++) {
      const head = await app.request("/api/snapshot/4-4.json.gz", { method: "HEAD" });
      expect(head.status).toBe(200);
      expect(head.headers.get("content-type")).toBe("application/gzip");
    }
    expect((await app.request("/api/snapshot/9-9.json.gz", { method: "HEAD" })).status).toBe(404);
    // the one file an hour is still there to fetch: the five HEADs counted for nothing
    expect((await app.request("/api/snapshot/4-4.json.gz")).status).toBe(200);
    expect((await app.request("/api/snapshot/4-4.json.gz")).status).toBe(429);
  });

  it("limits the files one address may fetch an hour, counting the files it generates and not the 404s", async () => {
    const { app } = await setup({ limits: { snapshotFilesPerHour: 3 } });
    const get = (name: string, ip?: string) =>
      app.request(`/api/snapshot/${name}`, ip ? { headers: { "x-test-client-ip": ip } } : undefined);
    for (let i = 0; i < 3; i++) expect((await get("4-4.json.gz", "1.1.1.1")).status).toBe(200);
    for (let i = 0; i < 5; i++) expect((await get("9-9.json.gz", "1.1.1.1")).status).toBe(404);
    const over = await get("0-3.json.gz", "1.1.1.1");
    expect(over.status).toBe(429);
    expect(over.headers.get("retry-after")).toBe("60");
    // the manifest and other addresses are not held back
    expect((await app.request("/api/snapshot", { headers: { "x-test-client-ip": "1.1.1.1" } })).status).toBe(200);
    expect((await get("0-3.json.gz", "2.2.2.2")).status).toBe(200);
  });

  it("lets the mirror's first run through: every pair file and a second run's, sequentially, within an hour", async () => {
    // 99 piece shapes of 99 container shapes: 9,801 pairs, and the spaces (the limit is the server's default)
    const { app } = await setup();
    for (let i = 0; i < 300; i++) expect((await app.request("/api/snapshot/0-3.json.gz")).status).toBe(200);
  });
});

describe("the nightly schedule", () => {
  it("builds soon after startup when there is no snapshot", async () => {
    const { app, dir } = await serve((db) => insertRow(db, entry(4, 4, 2, 2.5)));
    await built(app);
    expect(manifestOf(dir)!.completed_at).toBeDefined();
  });

  it("builds soon after startup when the stored snapshot is of format 2, and deletes what it stored", async () => {
    const dir = freshDir();
    const old = {
      format: 2,
      units: "diameter",
      generated_at: new Date().toISOString(),
      completed_at: new Date().toISOString(),
      records: 1,
      pieces: 2,
      files: [
        { N: 4, M: 4, file: "4-4.json.gz", records: 1, pieces: 2, as_of: new Date().toISOString(), fingerprint: "x" },
      ],
    };
    writeFileSync(join(dir, "manifest.json"), JSON.stringify(old));
    writeFileSync(join(dir, "4-4.json.gz"), "stored by format 2");
    const { app } = await serve((db) => insertRow(db, entry(4, 4, 2, 2.5)), { dir });
    await built(app);
    expect(manifestOf(dir)!.format).toBe(3);
    expect(readdirSync(dir)).toEqual(["manifest.json"]);
  });

  it("builds soon after startup when the last build was cut short", async () => {
    const dir = freshDir();
    // as a build leaves it when it is cut short: generated_at after completed_at
    const now = Date.now();
    const cut = {
      format: 3,
      units: "diameter",
      generated_at: new Date(now + 60_000).toISOString(),
      completed_at: new Date(now - 3_600_000).toISOString(),
      records: 0,
      pieces: 0,
      files: [],
      spaces: [],
    };
    writeFileSync(join(dir, "manifest.json"), JSON.stringify(cut));
    const { app } = await serve((db) => insertRow(db, entry(4, 4, 2, 2.5)), { dir });
    const m = await built(app);
    expect(m.files.map((f) => f.file)).toEqual(["4-4.json.gz"]);
  });

  it("does not build at startup when the last build is recent, and keeps the manifest while deleting stored files", async () => {
    const dir = freshDir();
    const at = new Date(Date.now() - 60_000).toISOString();
    const recent = {
      format: 3,
      units: "diameter",
      generated_at: at,
      completed_at: at,
      records: 0,
      pieces: 0,
      files: [],
      spaces: [],
    };
    writeFileSync(join(dir, "manifest.json"), JSON.stringify(recent));
    writeFileSync(join(dir, "4-4.json.gz"), "stored");
    writeFileSync(join(dir, "space-sphere.json.gz"), "stored");
    writeFileSync(join(dir, ".4-4.json.gz.tmp"), "left over");
    const log: string[] = [];
    const { app } = await serve((db) => insertRow(db, entry(4, 4, 2, 2.5)), { dir, log: (l) => log.push(l) });
    await sleep(1500);
    // the stored files are deleted at startup, before any build; the manifest stays, and no build follows
    expect(readdirSync(dir)).toEqual(["manifest.json"]);
    expect(manifestOf(dir)).toEqual(recent);
    expect(log.filter((l) => l.startsWith("[snapshot]"))).toEqual([
      "[snapshot] 3 stored file(s) removed, 21 bytes freed",
    ]);
    expect(((await (await app.request("/api/snapshot")).json()) as Manifest).generated_at).toBe(at);
  });
});
