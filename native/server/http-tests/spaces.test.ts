import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { DatabaseSync } from "node:sqlite";
import { gunzipSync } from "node:zlib";
import { SCORE_TIE } from "@polypack/geometry";
import {
  SPACE_BOUND_SLACK,
  TORUS_MAX_TRANSLATES,
  SPACE_NAMES,
  SURFACE_CATALAN,
  SURFACE_ARCHIMEDEAN,
  SPACE_RECORD_MARGIN,
  SPACE_STRICT_REASON,
  SpaceName,
  SpaceProblemResponse,
  SpaceRecordsResponse,
  SpaceSubmitResponse,
  SpacesIndex,
  SpacesResponse,
  acceptsSubmissions,
  type ParsedSpaceId,
  parseSpaceId,
  problemOf,
  validateSpaceSubmission,
} from "@polypack/spaces";
import { loadSpacesIndex, readEntryConfigSync } from "@polypack/spaces/load";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { SqliteStore, createApp } from "../../../test-support/rust-server";
import { getProblem, latticeStart } from "@polypack/polyhedra";
import { maxImageCandidates, torusLatticeStart } from "@polypack/torus";
import { readRecords, spacesRootWith } from "./spaces-root";
import { adminPost, databaseFile, insertRow, insertSpaceRow, seeded } from "./support";
import { withUnits } from "./units";

// the server's limits and constants that the tests state (native/server/src: limits.rs, spaces.rs)
const MAX_BODY_BYTES = 256 * 1024;
const SPACE_HEAVY_CHECK_P = 30;
const SPACE_HEAVY_CHECKS_WAITING = 8;

const root = resolve(__dirname, "../../..");
const index = loadSpacesIndex(root);

// two disks of diameter 1 on the square torus touch at the side sqrt 2
const L2 = Math.SQRT2;
/** Two disks of diameter 1 on the square torus: touching at k = 1, scaled up (valid, worse) for k > 1. */
const twoDisks = (k = 1) => ({
  lattice: { L: L2 * k },
  poses: [
    [0, 0, 0],
    [(Math.SQRT2 / 2) * k, (Math.SQRT2 / 2) * k, 0],
  ],
});

/**
 * The catalogues of a test: the repository's, with one space's records file changed. `root` is the
 * spaces root the server is given (undefined: the repository's own), `index` what the test reads the
 * same catalogues from.
 */
interface Variant {
  root: string | undefined;
  index: SpacesIndex;
}
const repo: Variant = { root: undefined, index };
function variant(space: string, file: unknown): Variant {
  const root = spacesRootWith(space, file);
  return { root, index: loadSpacesIndex(root) };
}

/**
 * Torus records of which torus/sq/0/2 is far worse than it really is, so that site entries can beat it
 * (the TypeScript test gave the torus only this record and torus/sq/0/1; the Rust server's torus has its
 * own domain, so the records file here is the repository's with these two records replaced).
 */
function weakTorusIndex(): Variant {
  const file = readRecords("torus");
  const weak = [
    {
      problem: "torus/sq/0/2",
      family: "sq",
      N: 0,
      P: 2,
      score_cert: 3,
      display: "3.000000",
      status: "best_known",
      configuration: twoDisks(3 / L2),
      bound: { value: L2, label: "a test bound" },
    },
    {
      problem: "torus/sq/0/1",
      family: "sq",
      N: 0,
      P: 1,
      score_cert: 2.000000000002,
      display: "2.000001",
      status: "best_known",
      configuration: { lattice: { L: 2 }, poses: [[0, 0, 0]] },
      bound: { value: 2, label: "one disk" },
    },
  ];
  file.records = [
    ...file.records.filter((r: { problem: string }) => !weak.some((w) => w.problem === r.problem)),
    ...weak,
  ];
  return variant("torus", file);
}

/**
 * Catalogues whose sphere/3/6 research record is three times larger than it really is, so that site entries can
 * beat it. The sphere is a space whose checks are always run: its "valid, not kept" answers are the generic ones.
 */
function weakSphereIndex(): Variant {
  const file = readRecords("sphere");
  const r = file.records.find((x: { id: string }) => x.id === "sphere/3/6");
  Object.assign(r, {
    status: "best_known",
    score_cert: r.score_cert * 3,
    display: "weak",
    config: { ...r.config, rho: r.config.rho * 3 },
  });
  return variant("sphere", file);
}
/** The sphere/3/6 record's pieces on a sphere k times its radius: valid, with the score rho0 k. */
const SPHERE_RHO0 = index.sphere!.byId.get("sphere/3/6")!.certified!.score;
const sphereEntry = (k = 1, extra: object = {}) => ({
  space: "sphere",
  id: "sphere/3/6",
  config: { rho: SPHERE_RHO0 * k, pieces: JSON.parse(index.sphere!.byId.get("sphere/3/6")!.config!).pieces },
  name: "ann",
  ...extra,
});

/**
 * The real catalogues with torus/sq/0/2 open: its research record is proven optimal (Brandt et al.
 * 2019), so the real catalogue closes it. `change` alters that record further.
 */
function openedIndex(change: object = {}): Variant {
  const file = readRecords("torus");
  for (const r of file.records)
    if (r.problem === "torus/sq/0/2")
      // the bound is the optimum in the diameter units (two disks of diameter 1 on the square torus: sqrt 2)
      // (the record's certified size is the optimum plus 2.8e-12, halved exactly as the data was)
      Object.assign(
        r,
        {
          status: "best_known",
          bound: { value: L2, label: "a test bound" },
          score_float: 2.82842712474619 / 2,
          score_cert: 2.8284271247490187 / 2,
        },
        change,
      );
  return variant("torus", file);
}
/**
 * The real catalogues, but with torus/sq/0/2 open and its research record made much worse (size 3,
 * against the optimum sqrt 2), so that site entries can beat it: an entry is kept only when it does.
 */
const testIndex = openedIndex({ score_cert: 3, display: "3.000000", configuration: twoDisks(3 / L2) });

let app: ReturnType<typeof createApp>;
let logs: string[];
let lines: string[];
let ip = "1.1.1.1";

/** Starts a server on an empty database, over the catalogues of `spaces`; the one before it is stopped. */
function makeApp(extra: Partial<Parameters<typeof createApp>[0]> = {}, spaces: Variant = testIndex) {
  void app?.stop();
  logs = [];
  lines = [];
  app = createApp({
    records: [],
    adminToken: "secret",
    clientIp: () => ip,
    // the lines of startup and of each submission are not what the tests read here
    log: (m) =>
      /^(\[spaces\] \w+: a domain|PolyPack server on|\[submit\]|\[load\])/.test(m) ? lines.push(m) : logs.push(m),
    spacesRoot: spaces.root,
    ...extra,
  });
}
afterEach(() => app.stop());

/** The entries the site holds for the spaces, as the listings show them (the TypeScript test read the store). */
async function spaceLeaders(...spaces: SpaceName[]): Promise<unknown[]> {
  const out: unknown[] = [];
  for (const space of spaces.length ? spaces : SPACE_NAMES) {
    const records = ((await get(`/api/spaces/${space}/records`)).body as SpaceRecordsResponse).problems;
    const siteOnly = (await get(`/api/spaces/${space}/site-only`)).body.problems as typeof records;
    out.push(...[...records, ...siteOnly].filter((p) => p.site_best).map((p) => ({ problem: p.id, ...p.site_best })));
  }
  return out;
}

/** A record's configuration shrunk by the factor f about the origin, sizes included (sphere: rho only). */
function shrunk(space: SpaceName, c: any, f: number): any {
  switch (space) {
    case "surface":
      return { s: c.s * f, pieces: c.pieces.map((q: any) => ({ ...q, x: q.x * f, y: q.y * f })) };
    case "curved":
      return { size: c.size * f, pieces: c.pieces.map((q: any) => ({ ...q, x: q.x * f, y: q.y * f })) };
    case "sphere":
      return { rho: c.rho * f, pieces: c.pieces };
    case "torus": {
      const L = c.lattice;
      const lattice =
        "L" in L ? { L: L.L * f } : { b1: L.b1.map((x: number) => x * f), b2: L.b2.map((x: number) => x * f) };
      return { lattice, poses: c.poses.map(([x, y, t]: number[]) => [x * f, y * f, t]) };
    }
    case "boundary":
      return { s: c.s * f, pieces: c.pieces.map((q: any) => ({ ...q, u: q.u.map((x: number) => x * f) })) };
  }
}

beforeEach(() => {
  ip = "1.1.1.1";
  makeApp();
});

async function submit(body: unknown): Promise<{ status: number; body: SpaceSubmitResponse }> {
  const r = await app.request("/api/spaces/submit", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: typeof body === "string" ? body : JSON.stringify(withUnits(body)),
  });
  return { status: r.status, body: (await r.json()) as SpaceSubmitResponse };
}
const get = async (path: string, headers?: Record<string, string>) => {
  const r = await app.request(path, { headers });
  return { status: r.status, body: (await r.json()) as any, headers: r.headers };
};
const admin = (path: string, body: unknown, token = "secret") =>
  app.request(path, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  });
const torusEntry = (k = 1, extra: object = {}) => ({
  space: "torus",
  id: "torus/sq/0/2",
  config: twoDisks(k),
  name: "ann",
  ...extra,
});

describe("GET /api/spaces", () => {
  it("lists the eight spaces with their catalogues and the curvature sweeps", async () => {
    makeApp({}, repo);
    const { status, body } = await get("/api/spaces");
    expect(status).toBe(200);
    const r = body as SpacesResponse;
    // surface: the problems of its domain, 2038 of them with a record
    expect(r.spaces.find((s) => s.space === "surface")!.records).toBe(2038);
    expect(r.spaces.map((s) => [s.space, s.problems])).toEqual([
      ["surface", 2791800],
      ["curved", 26830100],
      ["sphere", 9900],
      ["torus", 148500],
      ["boundary", 816 + 2 * (160 + 384 + 4 * 400) + 18 * 24],
      ["polyhedra", 17263404],
      ["balls", 36927],
      ["ndim", 6131],
    ]);
    for (const s of r.spaces) {
      // the balls space has no standalone viewer: its problems are drawn on the board
      expect(s.viewer).toBe(
        s.space === "ndim" || s.space === "balls" ? `/#space=${s.space}` : `/spaces/${s.space}.html`,
      );
      expect(s.docs).toMatch(/^https:\/\/github\.com\/sinkomr\/PolyPack\/blob\/main\/docs\/spaces\/\w+\.md$/);
      expect(s.conventions.configuration).toBeTruthy();
    }
    expect(r.exhibits).toEqual([
      expect.objectContaining({
        name: "sweep",
        viewer: "/spaces/sweep.html",
        docs: "https://github.com/sinkomr/PolyPack/blob/main/docs/spaces/CURVED_SWEEP.md",
      }),
    ]);
  });
});

describe("GET /api/spaces/:space/records", () => {
  it("lists every problem with its research record and no configurations", async () => {
    const { status, body } = await get("/api/spaces/curved/records");
    expect(status).toBe(200);
    const r = body as SpaceRecordsResponse;
    expect(r.space).toBe("curved");
    // 334 before the unit change: its 52 radius-1 disk records are archived, not served
    expect(r.problems.length).toBe(282);
    expect(JSON.stringify(r)).not.toMatch(/_config|"pieces"|"poses"/);
    const infeasible = r.problems.find((p) => p.id === "curved/1/5/0/2")!;
    expect(infeasible).toMatchObject({
      status: "infeasible",
      certified: null,
      accepts_submissions: false,
      best_score: null,
    });
    expect(infeasible.closed_reason).toMatch(/^no packing exists/);
    // curved disks (N = 0) at K = +-1 have no record since the unit change: new open problems, in the domain
    expect(r.problems.some((p) => p.id === "curved/1/0/0/2" || p.id === "curved/-1/0/0/2")).toBe(false);
    const open = r.problems.find((p) => p.id === "curved/-1/3/4/7")!;
    expect(open).toMatchObject({
      status: "best_known",
      accepts_submissions: true,
      closed_reason: null,
      site_best: null,
    });
    expect(open.best_score).toBe(open.certified!.score);
    expect(open.fields).toEqual({ K: -1, N: 3, M: 4, P: 7 });
  });

  it("answers 404 for an unknown space and compresses for clients that accept it", async () => {
    expect((await get("/api/spaces/plane/records")).status).toBe(404);
    const r = await app.request("/api/spaces/surface/records", { headers: { "accept-encoding": "gzip" } });
    expect(r.status).toBe(200);
    expect(r.headers.get("content-encoding")).toBe("gzip");
  });

  it("is compressed once and kept with its gzip bytes, served plain to clients that do not accept gzip", async () => {
    // the TypeScript test counted the calls of the server's gzip function; here the same bytes of the
    // listing come back every time, and a listing is kept until an entry of its own space changes it
    // (its generated_at is the time it was made)
    const zipped = async (path: string) => {
      const r = await app.request(path, { headers: { "accept-encoding": "gzip, deflate, br" } });
      expect(r.headers.get("content-encoding")).toBe("gzip");
      expect(r.headers.get("vary")).toBe("Accept-Encoding");
      return r.text();
    };
    const plain = async (path: string, accept: string) => {
      const r = await app.request(path, { headers: { "accept-encoding": accept } });
      expect(r.headers.get("content-encoding")).toBeNull();
      return r.text();
    };
    const a = await zipped("/api/spaces/surface/records");
    const b = await zipped("/api/spaces/surface/records");
    expect(b).toBe(a);
    // (a request with no Accept-Encoding at all cannot be sent by the HTTP client, which adds its own)
    expect(await plain("/api/spaces/surface/records", "identity")).toBe(a);
    expect(await plain("/api/spaces/surface/records", "gzip;q=0")).toBe(a);
    // an entry of the surface space would clear its listing; a torus entry clears the torus listing only
    const torusBefore = JSON.parse(await zipped("/api/spaces/torus/records")) as SpaceRecordsResponse;
    await new Promise((r) => setTimeout(r, 20));
    expect((await submit(torusEntry())).body.leader).toBe(true);
    expect(await zipped("/api/spaces/surface/records")).toBe(a);
    const torus = JSON.parse(await zipped("/api/spaces/torus/records")) as SpaceRecordsResponse;
    expect(torus.problems.find((p) => p.id === "torus/sq/0/2")!.site_best!.score).toBe(L2);
    expect(torus.generated_at).not.toBe(torusBefore.generated_at);
  });

  it("reads Accept-Encoding as clients write it", async () => {
    // the TypeScript test called acceptsGzip; over HTTP the same table shows as the content-encoding of an answer
    const encoded = async (h: string | undefined) =>
      (
        await app.request("/api/spaces/sphere/records", { headers: h === undefined ? {} : { "accept-encoding": h } })
      ).headers.get("content-encoding") === "gzip";
    for (const h of ["gzip", "GZIP", "deflate, gzip;q=0.5", "*", "br;q=1, *;q=0.1", "x-gzip"])
      expect(await encoded(h), h).toBe(true);
    for (const h of ["", "identity", "deflate", "gzip;q=0", "*;q=0", "br, gzip;q=0"])
      expect(await encoded(h), String(h)).toBe(false);
  });

  it("is kept until an entry of its space changes", async () => {
    const before = (await get("/api/spaces/torus/records")).body as SpaceRecordsResponse;
    const again = (await get("/api/spaces/torus/records")).body as SpaceRecordsResponse;
    expect(again.generated_at).toBe(before.generated_at);
    await get("/api/spaces/sphere/records");
    const r = await submit(torusEntry());
    expect(r.body.leader).toBe(true);
    const after = (await get("/api/spaces/torus/records")).body as SpaceRecordsResponse;
    const p = after.problems.find((q) => q.id === "torus/sq/0/2")!;
    expect(p.site_best).toMatchObject({ id: r.body.id, score: L2, name: "ann" });
    expect(p.best_score).toBe(L2);
  });
});

describe("GET /api/spaces/:space/problems/<id>", () => {
  it("answers one problem with both configurations; the id is the rest of the path", async () => {
    const { status, body } = await get("/api/spaces/curved/problems/curved/-1/3/4/7");
    expect(status).toBe(200);
    const r = body as SpaceProblemResponse;
    expect(r.id).toBe("curved/-1/3/4/7");
    expect(r.conventions.pose).toMatch(/geodesic distance/);
    expect(r.certified_config).toEqual(JSON.parse(index.curved!.byId.get("curved/-1/3/4/7")!.config!));
    expect(r.site_config).toBeNull();
    const k = (await get("/api/spaces/curved/problems/curved/-1e-06/4/4/5")).body as SpaceProblemResponse;
    expect(k.fields).toEqual({ K: -1e-6, N: 4, M: 4, P: 5 });
    expect((await get("/api/spaces/curved/problems/curved/1/0/0/2")).body.certified_config).toBeNull();
  });

  it("shows the leading site entry's configuration", async () => {
    const r = await submit(torusEntry(1.05));
    const p = (await get("/api/spaces/torus/problems/torus/sq/0/2")).body as SpaceProblemResponse;
    expect(p.site_best!.id).toBe(r.body.id);
    expect(p.site_config).toEqual(twoDisks(1.05));
    expect(p.best_score).toBe(L2 * 1.05);
  });

  it("answers 400 for an id not of the space's form and 404 for one not in the catalogue", async () => {
    expect((await get("/api/spaces/torus/problems/sphere/0/2")).status).toBe(400);
    expect((await get("/api/spaces/torus/problems/torus/sq/00/2")).status).toBe(400);
    expect((await get("/api/spaces/curved/problems/curved/1.0/0/0/2")).body.error).toMatch(/written 1/);
    // (the torus's domain goes to P = 500 now; the TypeScript test's catalogue ended at 100)
    expect((await get("/api/spaces/torus/problems/torus/sq/0/501")).status).toBe(404);
    expect((await get("/api/spaces/cone/problems/cone/1")).status).toBe(404);
    expect((await get("/api/spaces/torus/problems/%E0%A4%A")).status).toBe(400);
  });
});

describe("POST /api/spaces/submit", () => {
  it("accepts a valid configuration at the size it states and keeps it when it beats the best value", async () => {
    const r = await submit(
      torusEntry(1, { software: "test 1.0", method: "by hand", seed: 3, agent_note: "<b>note</b>" }),
    );
    expect(r.status).toBe(200);
    expect(r.body).toEqual({
      valid: true,
      reasons: [],
      score: L2,
      leader: true,
      best_score: L2,
      id: r.body.id,
      beats_certified: true,
    });
    const e = await get(`/api/spaces/entries/${r.body.id}`);
    expect(e.status).toBe(200);
    expect(e.body).toEqual({
      id: r.body.id,
      space: "torus",
      problem: "torus/sq/0/2",
      score: L2,
      name: "ann",
      agent_note: "b note /b",
      software: "test 1.0",
      method: "by hand",
      seed: 3,
      created_at: e.body.created_at,
      config: twoDisks(),
    });
  });

  it("stores a free torus in a reduced, right-handed basis: the same lattice, poses and score", async () => {
    const file = readRecords("torus");
    file.records = [
      ...file.records.filter((r: { problem: string }) => r.problem !== "torus/free/0/2"),
      {
        problem: "torus/free/0/2",
        family: "free",
        N: 0,
        P: 2,
        score_cert: 3,
        display: "3.000000",
        status: "best_known",
        configuration: {
          lattice: { b1: [3, 0], b2: [0, 3] },
          poses: [
            [0, 0, 0],
            [1.5, 1.5, 0],
          ],
        },
        bound: { value: 1.25, label: "a test bound" },
      },
    ];
    makeApp({}, variant("torus", file));
    const poses = [
      [0, 0, 0],
      [Math.SQRT2 / 2, Math.SQRT2 / 2, 0],
    ];
    // the square lattice of side sqrt 2, written as b2 + 100 b1 and left-handed
    const sent = { lattice: { b1: [L2, 0], b2: [-100 * L2, -L2] }, poses };
    const r = await submit({ space: "torus", id: "torus/free/0/2", config: sent, name: "ann" });
    expect(r.status).toBe(200);
    expect(r.body.leader).toBe(true);
    expect(r.body.score).toBeCloseTo(L2, 12);
    const e = (await get(`/api/spaces/entries/${r.body.id}`)).body;
    const { b1, b2 } = e.config.lattice;
    expect(b1[0] * b2[1] - b1[1] * b2[0]).toBeGreaterThan(0);
    expect(Math.hypot(...b1)).toBeCloseTo(L2, 12);
    expect(Math.hypot(...b2)).toBeCloseTo(L2, 12);
    expect(e.config.poses).toEqual(poses);
    expect(e.score).toBe(r.body.score);
    const p = (await get("/api/spaces/torus/problems/torus/free/0/2")).body as SpaceProblemResponse;
    expect(p.site_config).toEqual(e.config);
    const v = validateSpaceSubmission("torus", "torus/free/0/2", e.config, { bound: 1.25, certified: 3 });
    expect(v.valid).toBe(true);
    expect(Math.abs(v.score! - r.body.score!)).toBeLessThanOrEqual(1e-12 * L2);
  });

  it("stores the configuration with its known fields only", async () => {
    const config = { ...twoDisks(), extra: "x".repeat(100), score: 0.1 };
    const r = await submit({ ...torusEntry(), config, container: { size: 0.1 } });
    expect(r.body.score).toBe(L2);
    expect((await get(`/api/spaces/entries/${r.body.id}`)).body.config).toEqual(twoDisks());
  });

  it("refuses closed problems with 409 before looking at the packing, and stores nothing", async () => {
    const proven = await submit({ space: "sphere", id: "sphere/0/2", config: { rho: 1, pieces: [] }, name: "x" });
    expect(proven.status).toBe(409);
    expect(proven.body.reasons[0]).toMatch(/^this problem is closed: its optimum 0\.318310 is proven \(R\. A\. Rankin/);
    const infeasible = await submit({ space: "curved", id: "curved/1/5/0/2", config: "anything", name: "x" });
    expect(infeasible.status).toBe(409);
    expect(infeasible.body.reasons[0]).toMatch(/no packing exists/);
    expect(await spaceLeaders("sphere", "curved")).toEqual([]);
  });

  it("answers 422 with reasons for an invalid packing, a wrong count or a size below the bound", async () => {
    const overlap = await submit({
      ...torusEntry(),
      config: {
        lattice: { L: L2 },
        poses: [
          [0, 0, 0],
          [0.7, 0.7, 0],
        ],
      },
    });
    expect(overlap.status).toBe(422);
    expect(overlap.body.reasons[0]).toMatch(/pieces 0 and 1 overlap/);
    expect(overlap.body).toMatchObject({ valid: false, score: null, id: null, leader: false });
    const count = await submit({ ...torusEntry(), config: { lattice: { L: L2 }, poses: [[0, 0, 0]] } });
    expect(count.status).toBe(422);
    expect(count.body.reasons[0]).toMatch(/expected 2 pieces/);
    const small = await submit({
      space: "torus",
      id: "torus/sq/0/1",
      config: { lattice: { L: 0.9 }, poses: [[0, 0, 0]] },
      name: "a",
    });
    expect(small.status).toBe(422);
    expect(small.body.reasons[0]).toMatch(/below the lower bound/);
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
  });

  it("answers 400 for malformed bodies", async () => {
    const cases: [unknown, RegExp][] = [
      ["{nope", /not valid JSON/],
      [[1, 2], /must be an object/],
      [{ ...torusEntry(), space: "plane" }, /space must be one of surface, curved, sphere, torus/],
      [{ ...torusEntry(), id: "torus/sq/0/02" }, /not a torus problem id/],
      [{ ...torusEntry(), id: "torus/sq/0/501" }, /not in the torus catalogue/],
      [{ ...torusEntry(), name: "  " }, /name is required/],
      [{ ...torusEntry(), name: 5 }, /name is required/],
      [{ ...torusEntry(), seed: -1 }, /seed must be a non-negative integer/],
      [{ ...torusEntry(), seed: 1.5 }, /seed must be a non-negative integer/],
      [{ ...torusEntry(), software: "x".repeat(81) }, /software must be at most 80 characters/],
      [{ ...torusEntry(), method: 7 }, /method must be a string/],
      [{ ...torusEntry(), agent_note: {} }, /agent_note must be a string/],
      [{ ...torusEntry(), config: undefined }, /config is required/],
      [
        {
          ...torusEntry(),
          config: {
            lattice: { L: L2 },
            poses: [
              [0, 0, 0],
              [1, "1", 0],
            ],
          },
        },
        /poses\[1\]\[1\] must be a finite number/,
      ],
      [
        {
          ...torusEntry(),
          config: {
            lattice: { L: 1e300 },
            poses: [
              [0, 0, 0],
              [1, 1, 0],
            ],
          },
        },
        /at most 1000000/,
      ],
      [
        {
          ...torusEntry(),
          config: {
            lattice: { L: L2 },
            poses: [
              [0, 0, 0],
              [1e5, 1, 0],
            ],
          },
        },
        /at most 10000/,
      ],
    ];
    for (const [body, reason] of cases) {
      const r = await submit(body);
      expect(r.status, JSON.stringify(body).slice(0, 80)).toBe(400);
      expect(r.body.reasons.join("; ")).toMatch(reason);
    }
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
  });

  it("caps the body size", async () => {
    const big = { ...torusEntry(), agent_note: "x".repeat(300 * 1024) };
    const r = await submit(big);
    expect(r.status).toBe(413);
    expect(r.body.reasons).toEqual(["request body too large"]);
  });

  it("keeps an entry only when it beats the problem's best value by more than the tie tolerance", async () => {
    const opened = openedIndex();
    makeApp({}, opened);
    // an entry that only ties the research record is valid and not kept (on a space whose entries are always checked)
    const cert = index.sphere!.byId.get("sphere/3/6")!.certified!.score;
    const tie = await submit(sphereEntry(1));
    expect(tie.body).toEqual({
      valid: true,
      reasons: [],
      score: cert,
      leader: false,
      best_score: cert,
      id: null,
      beats_certified: false,
    });
    // the torus answers the same entry without checking it
    const torusCert = opened.index.torus!.byId.get("torus/sq/0/2")!.certified!.score;
    const torusTie = await submit(torusEntry());
    expect(torusTie.status).toBe(200);
    expect(torusTie.body).toMatchObject({
      valid: false,
      score: L2,
      leader: false,
      best_score: torusCert,
      id: null,
      beats_certified: false,
      checked: false,
    });
    expect(torusTie.body.reasons[0]).toMatch(/^not checked: a size of .* cannot be kept/);
    // a poor entry is valid and not kept, whatever its name
    const sphere = index.sphere!.byId.get("sphere/3/6")!;
    const poor = await submit({
      space: "sphere",
      id: sphere.id,
      config: { rho: 999999, pieces: JSON.parse(sphere.config!).pieces },
      name: "Spam Corp",
    });
    expect(poor.body).toMatchObject({ valid: true, leader: false, id: null, best_score: sphere.certified!.score });
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
    const listing = (await get("/api/spaces/sphere/records")).body as SpaceRecordsResponse;
    expect(listing.problems.every((p) => p.site_best === null)).toBe(true);
  });

  it("keeps the earliest of equally good entries and only the leader", async () => {
    makeApp({}, weakSphereIndex());
    const a = await submit(sphereEntry(1.001));
    expect(a.body.leader).toBe(true);
    // equal, and better only within the tie tolerance: not kept
    const b = await submit(sphereEntry(1.001, { name: "bob" }));
    expect(b.body).toMatchObject({ valid: true, leader: false, id: null });
    const c = await submit(sphereEntry(1.001 * (1 - SCORE_TIE / 2), { name: "cy" }));
    expect(c.body).toMatchObject({ valid: true, leader: false, id: null });
    expect(c.body.best_score).toBe(SPHERE_RHO0 * 1.001);
    expect((await get(`/api/spaces/entries/${a.body.id}`)).status).toBe(200);
    // better by more than the tolerance: the new leader; the old one is deleted
    const d = await submit(sphereEntry(1.0001, { name: "dee" }));
    expect(d.body).toMatchObject({ leader: true, id: expect.any(Number), best_score: SPHERE_RHO0 * 1.0001 });
    expect((await get(`/api/spaces/entries/${a.body.id}`)).status).toBe(404);
    expect(await spaceLeaders("sphere")).toEqual([
      expect.objectContaining({ id: d.body.id, name: "dee", problem: "sphere/3/6" }),
    ]);
    // worse: valid, not kept
    const e = await submit(sphereEntry(1.01, { name: "eve" }));
    expect(e.body).toMatchObject({ valid: true, leader: false, id: null, best_score: SPHERE_RHO0 * 1.0001 });
    const listing = (await get("/api/spaces/sphere/records")).body as SpaceRecordsResponse;
    expect(listing.problems.find((p) => p.id === "sphere/3/6")!.site_best!.name).toBe("dee");
  });

  it("answers a torus entry that is no better than the best without checking it, and keeps the earliest", async () => {
    makeApp({}, testIndex);
    const a = await submit(torusEntry(1.001));
    expect(a.body.leader).toBe(true);
    const notKept = async (k: number, name: string, best: number) => {
      const r = await submit(torusEntry(k, { name }));
      expect(r.status).toBe(200);
      expect(r.body).toMatchObject({
        valid: false,
        score: L2 * k,
        leader: false,
        best_score: best,
        id: null,
        beats_certified: false,
        checked: false,
      });
      expect(r.body.reasons[0]).toMatch(/^not checked: a size of .* cannot be kept/);
    };
    // equal, better only within the tie tolerance, and worse
    await notKept(1.001, "bob", L2 * 1.001);
    await notKept(1.001 * (1 - SCORE_TIE / 2), "cy", L2 * 1.001);
    await notKept(1.01, "eve", L2 * 1.001);
    expect((await get(`/api/spaces/entries/${a.body.id}`)).status).toBe(200);
    // better by more than the tolerance: checked and kept, and the old leader is deleted
    const d = await submit(torusEntry(1.0001, { name: "dee" }));
    expect(d.body).toMatchObject({ valid: true, leader: true, id: expect.any(Number), best_score: L2 * 1.0001 });
    expect(d.body.checked).toBeUndefined();
    expect((await get(`/api/spaces/entries/${a.body.id}`)).status).toBe(404);
    expect(await spaceLeaders("torus")).toEqual([
      expect.objectContaining({ id: d.body.id, name: "dee", problem: "torus/sq/0/2" }),
    ]);
  });

  it("checks a torus entry that beats the best in full, and refuses an invalid one", async () => {
    makeApp({}, testIndex);
    // beats the research record (3) but overlaps: two disks of diameter 1 less than 1 apart on the torus of side sqrt 2
    const overlapping = {
      lattice: { L: L2 },
      poses: [
        [0, 0, 0],
        [1, 1, 0],
      ],
    };
    const bad = await submit(torusEntry(1, { config: overlapping }));
    expect(bad.status).toBe(422);
    expect(bad.body).toMatchObject({ valid: false, leader: false, id: null });
    expect(bad.body.checked).toBeUndefined();
    expect(bad.body.reasons[0]).toMatch(/overlap/);
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
    // the same with a site leader to beat
    expect((await submit(torusEntry(1.01))).body).toMatchObject({ valid: true, leader: true });
    const worseBad = await submit(torusEntry(1, { config: overlapping, name: "bob" }));
    expect(worseBad.status).toBe(422);
    expect(worseBad.body.checked).toBeUndefined();
    const good = await submit(torusEntry(1.001, { name: "cy" }));
    expect(good.body).toMatchObject({ valid: true, leader: true, beats_certified: true });
    expect(good.body.checked).toBeUndefined();
    expect(await spaceLeaders("torus")).toEqual([expect.objectContaining({ name: "cy" })]);
  });

  it("keeps an entry that beats the research record, says so and logs it", async () => {
    makeApp({}, weakSphereIndex());
    const weak = SPHERE_RHO0 * 3;
    const r = await submit(sphereEntry(1.01));
    expect(r.body).toMatchObject({ valid: true, leader: true, beats_certified: true, best_score: SPHERE_RHO0 * 1.01 });
    expect(
      logs.some((l) =>
        /^\[spaces\] entry \d+ by "ann" leads sphere\/3\/6: score .* below the certified [\d.]+ \(best_known\)/.test(l),
      ),
    ).toBe(true);
    // a worse entry does not lead; best_score stays the site leader's
    const worse = await submit(sphereEntry(1.02));
    expect(worse.body).toMatchObject({ leader: false, beats_certified: true, best_score: SPHERE_RHO0 * 1.01 });
    // within the tie tolerance of the record it does not beat it, and is not kept
    makeApp({}, weakSphereIndex());
    const tie = await submit(sphereEntry(3 * (1 - SCORE_TIE / 2)));
    expect(tie.body).toMatchObject({ valid: true, leader: false, id: null, beats_certified: false, best_score: weak });
    expect(tie.body.score).toBeLessThan(weak);
    expect(logs).toEqual([]);
    // the torus answers such entries without a check, and keeps one that beats the record
    makeApp({}, weakTorusIndex());
    const kept = await submit(torusEntry(1.01));
    expect(kept.body).toMatchObject({ valid: true, leader: true, beats_certified: true, best_score: L2 * 1.01 });
    const torusWorse = await submit(torusEntry(1.02));
    expect(torusWorse.body).toMatchObject({
      valid: false,
      leader: false,
      id: null,
      best_score: L2 * 1.01,
      checked: false,
    });
    makeApp({}, weakTorusIndex());
    const torusTie = await submit(torusEntry((3 / L2) * (1 - SCORE_TIE / 2)));
    expect(torusTie.body).toMatchObject({
      valid: false,
      leader: false,
      id: null,
      beats_certified: false,
      best_score: 3,
      checked: false,
    });
    expect(torusTie.body.score).toBeLessThan(3);
  });

  it("does not let a record be beaten by the float tolerance alone (strict check at 1e-11)", async () => {
    makeApp({}, repo);
    // the research record's own configuration shrunk by 1.05e-9: valid at the touching tolerance,
    // and smaller than the record by more than the tie tolerance, but its pieces overlap
    for (const id of [
      "torus/sq/3/2",
      "sphere/3/5",
      "curved/-1/3/0/2",
      "surface/tetrahedron/fold/3/5",
      "boundary/tesseract/cube/4",
    ]) {
      const space = id.split("/")[0] as SpaceName;
      const p = (await get(`/api/spaces/${space}/problems/${id}`)).body as SpaceProblemResponse;
      const copy = shrunk(space, p.certified_config, 1 - 1.05e-9);
      expect(validateSpaceSubmission(space, id, copy, { bound: p.bound!.value }).valid, id).toBe(true);
      const r = await submit({ space, id, config: copy, name: "copycat" });
      expect(r.status, id).toBe(422);
      expect(r.body.reasons[0]).toBe(SPACE_STRICT_REASON);
      expect(r.body).toMatchObject({ valid: false, beats_certified: false, id: null });
      const after = (await get(`/api/spaces/${space}/problems/${id}`)).body as SpaceProblemResponse;
      expect(after.best_score).toBe(p.certified!.score);
      expect(after.site_best).toBeNull();
    }
    expect(logs).toEqual([]);
    // a record with real slack (about 1e-8 here) can be beaten by a hair, legitimately
    const p = (await get("/api/spaces/torus/problems/torus/sq/8/16")).body as SpaceProblemResponse;
    const better = await submit({
      space: "torus",
      id: p.id,
      config: shrunk("torus", p.certified_config, 1 - 1.05e-9),
      name: "polisher",
    });
    expect(better.body).toMatchObject({ valid: true, leader: true, beats_certified: true });
  });

  it("counts a change of leader in the minute's load line", async () => {
    // the TypeScript test gave the server a counter; here the minute's line is asked for (POST /__test/control)
    const changes = async () => {
      lines.length = 0;
      await app.control({ flushStats: true });
      await new Promise((r) => setTimeout(r, 100));
      const line = lines.find((l) => l.startsWith("[load]"));
      return Number(/; (\d+) leader changes?;/.exec(line ?? "")?.[1] ?? 0);
    };
    await submit(torusEntry(1.02));
    expect(await changes()).toBe(1);
    await submit(torusEntry(1.03));
    await submit(torusEntry(1.02));
    expect(await changes()).toBe(0);
    await submit(torusEntry(1.01));
    expect(await changes()).toBe(1);
  });

  it("reads a chunked body only up to the limit, on this route and on /api/submit", async () => {
    const chunk = new TextEncoder().encode(" ".repeat(16384));
    for (const path of ["/api/spaces/submit", "/api/submit"]) {
      let sent = 0;
      const body = new ReadableStream<Uint8Array>({
        pull(controller) {
          if (sent >= 8 * 1024 * 1024) return controller.close();
          sent += chunk.length;
          controller.enqueue(chunk);
        },
      });
      const r = await app.request(path, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body,
        duplex: "half",
      } as RequestInit);
      expect(r.status, path).toBe(413);
      expect(((await r.json()) as { reasons: string[] }).reasons).toEqual(["request body too large"]);
      // (the TypeScript test also counted how much of the body the server had pulled: over a socket the client
      // writes ahead of what the server reads, so only the answer is checked here; the server's reading is
      // pinned by the body-limit steps of the serverdiff scenario flat-submit)
    }
    // a chunked body within the limit is read as usual
    const text = new TextEncoder().encode(JSON.stringify(withUnits(torusEntry())));
    const parts = [text.slice(0, 40), text.slice(40)];
    const body = new ReadableStream<Uint8Array>({
      pull(controller) {
        const part = parts.shift();
        if (part) controller.enqueue(part);
        else controller.close();
      },
    });
    const r = await app.request("/api/spaces/submit", { method: "POST", body, duplex: "half" } as RequestInit);
    expect(r.status).toBe(200);
    expect(((await r.json()) as SpaceSubmitResponse).leader).toBe(true);
  });

  it("shares the rate limit with /api/submit", async () => {
    makeApp({ limits: { perIp: 3 } });
    const polygon = {
      N: 4,
      M: 4,
      P: 2,
      pieces: [
        { x: 0, y: 0, theta: Math.PI / 4 },
        { x: 1, y: 0, theta: Math.PI / 4 },
      ],
      name: "ann",
    };
    const post = (path: string, body: unknown) =>
      app.request(path, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(body),
      });
    expect((await post("/api/submit", polygon)).status).toBe(200);
    expect((await submit(torusEntry())).status).toBe(200);
    expect((await post("/api/submit", polygon)).status).toBe(200);
    const fourth = await submit(torusEntry());
    expect(fourth.status).toBe(429);
    expect(fourth.body.reasons[0]).toMatch(/too many submissions/);
    expect((await post("/api/submit", polygon)).status).toBe(429);
    ip = "2.2.2.2";
    expect((await submit(torusEntry())).status).toBe(200);
  });

  it("shares the submit key's limit with /api/submit", async () => {
    const KEY = "k".repeat(32);
    makeApp({ submitKey: KEY, limits: { perIp: 1, perKey: 3 } });
    const polygon = {
      N: 4,
      M: 4,
      P: 2,
      pieces: [
        { x: 0, y: 0, theta: Math.PI / 4 },
        { x: 1, y: 0, theta: Math.PI / 4 },
      ],
      name: "ann",
    };
    const post = (path: string, body: unknown, key?: string) =>
      app.request(path, {
        method: "POST",
        headers: { "content-type": "application/json", ...(key === undefined ? {} : { "x-submit-key": key }) },
        body: JSON.stringify(withUnits(body)),
      });
    expect((await post("/api/submit", polygon, KEY)).status).toBe(200);
    expect((await post("/api/spaces/submit", torusEntry(), KEY)).status).toBe(200);
    expect((await post("/api/submit", polygon, KEY)).status).toBe(200);
    const fourth = await post("/api/spaces/submit", torusEntry(), KEY);
    expect(fourth.status).toBe(429);
    expect(((await fourth.json()) as SpaceSubmitResponse).reasons[0]).toMatch(/with this submit key/);
    // a wrong key is refused and uses the address's one
    expect((await post("/api/spaces/submit", torusEntry(), "x".repeat(32))).status).toBe(401);
    expect((await submit(torusEntry())).status).toBe(429);
    ip = "2.2.2.2";
    expect((await submit(torusEntry())).status).toBe(200);
  });

  it("shares the verification time budget with /api/submit", async () => {
    // a budget so small that any one check uses it up
    makeApp({ limits: { verifyMsPerMinute: 1e-6 } });
    const polygon = {
      N: 4,
      M: 4,
      P: 2,
      pieces: [
        { x: 0, y: 0, theta: Math.PI / 4 },
        { x: 1, y: 0, theta: Math.PI / 4 },
      ],
      name: "ann",
    };
    expect((await submit(torusEntry())).status).toBe(200);
    const r = await app.request("/api/submit", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(polygon),
    });
    expect(r.status).toBe(429);
    expect(((await r.json()) as { reasons: string[] }).reasons[0]).toMatch(/too much verification work/);
    const s = await submit(torusEntry());
    expect(s.status).toBe(429);
    expect(s.body.reasons[0]).toMatch(/too much verification work/);
    // the other way round
    makeApp({ limits: { verifyMsPerMinute: 1e-6 } });
    expect(
      (
        await app.request("/api/submit", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify(polygon),
        })
      ).status,
    ).toBe(200);
    expect((await submit(torusEntry())).status).toBe(429);
  });

  it("is refused while the server is overloaded", async () => {
    makeApp({ limits: { overloadDelayMs: 100 }, loopDelayMs: 500 });
    const r = await submit(torusEntry());
    expect(r.status).toBe(503);
    expect(r.body.reasons[0]).toMatch(/busy/);
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
  });

  it("writes the load line of each submission", async () => {
    await submit(torusEntry());
    await submit({ space: "sphere", id: "sphere/0/2", config: {}, name: "x" });
    const submitted = lines.filter((l) => l.startsWith("[submit]"));
    expect(submitted[0]).toMatch(/^\[submit\] 200 torus\/sq\/0\/2 .* verification /);
    expect(submitted[1]).toMatch(/^\[submit\] 409 sphere\/0\/2 /);
  });
});

describe("POST /api/spaces/submit: boundary records are beaten by the tie tolerance", () => {
  /** The real catalogues, with a boundary research record certified at its configuration's s times `f`. */
  function boundaryIndex(id: string, f: number): Variant {
    const file = readRecords("boundary");
    const rec = file.records.find((r: { id: string }) => r.id === id);
    const cert = rec.config.s * f;
    const records = [{ ...rec, score_cert: cert, score_float: cert, display: cert.toFixed(6) }];
    return variant("boundary", { ...file, records });
  }

  it("does not keep an entry 1e-12 below a boundary record, and keeps one 2e-9 below", async () => {
    const id = "boundary/tesseract/cube/4";
    const config = JSON.parse(index.boundary!.byId.get(id)!.config!);
    const entry = { space: "boundary", id, config, name: "ann" };
    // the record's own configuration, 1e-12 below the record: a tie
    makeApp({}, boundaryIndex(id, 1 + 1e-12));
    const tie = await submit(entry);
    expect(tie.status).toBe(200);
    expect(tie.body).toMatchObject({ valid: true, leader: false, id: null, beats_certified: false });
    // 2e-9 below: kept, after the strict check
    makeApp({}, boundaryIndex(id, 1 / (1 - 2e-9)));
    const kept = await submit(entry);
    expect(kept.body).toMatchObject({ valid: true, leader: true, beats_certified: true });
    expect(kept.body.id).not.toBeNull();
  });
});

describe("POST /api/spaces/submit: torus (2D on 3D) up to 500 pieces", () => {
  const fullPrecision = (config: { lattice: unknown; poses: number[][] }) =>
    `{"lattice":${JSON.stringify(config.lattice)},"poses":[${config.poses.map((q) => `[${q.map((v) => v.toExponential(16)).join(",")}]`).join(",")}]}`;
  const configOf = (family: "sq" | "hex" | "free", N: number, P: number) => {
    const k = torusLatticeStart({ family, N, P });
    const lattice =
      family === "free"
        ? { b1: [...k.lattice.b1], b2: [...k.lattice.b2] }
        : { L: Math.hypot(k.lattice.b1[0], k.lattice.b1[1]) };
    return { lattice, poses: k.poses.map((q) => [q.x, q.y, q.theta]) };
  };

  it.each([
    ["sq", 0],
    ["hex", 6],
    ["free", 100],
    ["free", 3],
  ] as const)("accepts the lattice start of torus/%s/%i/500 without a record, in short slices", async (family, N) => {
    const id = `torus/${family}/${N}/500`;
    makeApp({}, repo);
    const p = (await get(`/api/spaces/torus/problems/${id}`)).body as SpaceProblemResponse;
    expect(p).toMatchObject({ status: "no_record", certified: null, certified_config: null, best_score: null });
    const body = `{"space":"torus","id":"${id}","name":"ann","units":"diameter","config":${fullPrecision(configOf(family, N, 500))}}`;
    expect(Buffer.byteLength(body)).toBeGreaterThan(30000);
    expect(Buffer.byteLength(body)).toBeLessThan(MAX_BODY_BYTES);
    const r = await app.request("/api/spaces/submit", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body,
    });
    expect(r.status).toBe(200);
    expect(await r.json()).toMatchObject({ valid: true, leader: true, beats_certified: false });
    // the TypeScript test also read the slices of the check from its onCheck hook: the Rust server has none
    // (native/PORTING.md, "The heavy checks of the spaces")
  });

  it("checks a skewed basis at the translate limit of 500 disks in short slices", async () => {
    const id = "torus/free/0/500";
    const base = configOf("free", 0, 500);
    const { b1, b2 } = base.lattice as { b1: number[]; b2: number[] };
    // the unreduced basis (b1, b2 + m b1) with the most candidates per pair that the server allows
    const translates = (m: number) =>
      maxImageCandidates({ b1: [b1[0], b1[1]], b2: [b2[0] + m * b1[0], b2[1] + m * b1[1]] }, 1 + 2e-7);
    let lo = 0;
    let hi = 1e5;
    while (hi - lo > 1) {
      const mid = Math.floor((lo + hi) / 2);
      if (translates(mid) <= TORUS_MAX_TRANSLATES) lo = mid;
      else hi = mid;
    }
    const config = { lattice: { b1, b2: [b2[0] + lo * b1[0], b2[1] + lo * b1[1]] }, poses: base.poses };
    makeApp({}, repo);
    // a leader 1% larger, so that the skewed entries (the same area, a smaller size) can be kept and are checked
    const larger = {
      lattice: { b1: b1.map((v) => v * 1.01), b2: b2.map((v) => v * 1.01) },
      poses: base.poses.map(([x, y, t]) => [x * 1.01, y * 1.01, t]),
    };
    expect((await submit({ space: "torus", id, name: "cy", config: larger })).body).toMatchObject({
      valid: true,
      leader: true,
    });
    // one translate more is refused before any pair is checked
    const more = { lattice: { b1, b2: [b2[0] + (lo + 1) * b1[0], b2[1] + (lo + 1) * b1[1]] }, poses: base.poses };
    const refused = await submit({ space: "torus", id, name: "bob", config: more });
    expect(refused.status).toBe(422);
    expect(refused.body.reasons[0]).toMatch(/too skewed/);
    const r = await submit({ space: "torus", id, name: "ann", config });
    expect(r.status).toBe(200);
    expect(r.body).toMatchObject({ valid: true, leader: true });
    expect(r.body.checked).toBeUndefined();
    // with that leader in place the same two skewed entries cannot be kept: answered quickly, without a check
    for (const [name, skewed] of [
      ["dee", { lattice: config.lattice, poses: base.poses }],
      ["eve", more],
    ] as const) {
      const t0 = performance.now();
      const answered = await submit({ space: "torus", id, name, config: skewed });
      expect(performance.now() - t0).toBeLessThan(50);
      expect(answered.status).toBe(200);
      expect(answered.body).toMatchObject({ valid: false, leader: false, id: null, checked: false });
      expect(answered.body.reasons[0]).toMatch(/^not checked: a size of .* cannot be kept/);
    }
  }, 30000);

  it("refuses P = 501 and an overlap at P = 500", async () => {
    makeApp({}, repo);
    const big = await submit({ space: "torus", id: "torus/sq/0/501", name: "ann", config: configOf("sq", 0, 500) });
    expect(big.status).toBe(400);
    const squeezed = configOf("sq", 0, 500);
    squeezed.poses[1] = [...squeezed.poses[0]];
    const over = await submit({ space: "torus", id: "torus/sq/0/500", name: "ann", config: squeezed });
    expect(over.status).toBe(422);
    expect(over.body.reasons[0]).toMatch(/overlap/);
  });
});

describe("POST /api/spaces/submit: polyhedra (3D in 3D)", () => {
  it.each(["cubincub", "tetintet", "tidintid", "dtcindtc", "pr12l3incub"])(
    "accepts %s/500 without a record in short slices",
    async (code) => {
      const id = `polyhedra/${code}/500`;
      const config = latticeStart(getProblem(code)!, 500);
      makeApp({}, repo);
      const p = (await get(`/api/spaces/polyhedra/problems/${id}`)).body as SpaceProblemResponse;
      expect(p).toMatchObject({ status: "no_record", certified: null, certified_config: null, best_score: null });
      // Full-precision numeric spelling models a large entry, including all seven numbers per pose.
      const rawConfig = `{"s":${config.s.toExponential(16)},"pieces":[${config.pieces.map((pose) => `[${pose.map((v) => v.toExponential(16)).join(",")}]`).join(",")}]}`;
      const body = `{"space":"polyhedra","id":"${id}","name":"ann","config":${rawConfig}}`;
      expect(Buffer.byteLength(body)).toBeGreaterThan(70000);
      expect(Buffer.byteLength(body)).toBeLessThan(MAX_BODY_BYTES);
      const r = await app.request("/api/spaces/submit", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body,
      });
      expect(r.status).toBe(200);
      expect(await r.json()).toMatchObject({ valid: true, leader: true, beats_certified: false });
      // the slices of the check (tidintid, dtcindtc) were read from the server's onCheck hook; the Rust server has none
    },
  );

  it.each(["kttinpkd", "pr12l3intet", "bp12inap4", "j92inj44", "j06incub", "cubinj01"])(
    "takes %s, a pair without a record, as a problem of the domain",
    async (code) => {
      const id = `polyhedra/${code}/7`;
      makeApp({}, repo);
      const p = (await get(`/api/spaces/polyhedra/problems/${id}`)).body as SpaceProblemResponse;
      expect(p).toMatchObject({ id, status: "no_record", certified: null, certified_config: null, best_score: null });
      expect(p.bound!.label).toBe("volume bound; [CALC]");
      const config = latticeStart(getProblem(code)!, 7);
      const r = await submit({ space: "polyhedra", id, config, name: "ann" });
      expect(r.status).toBe(200);
      expect(r.body).toMatchObject({ valid: true, leader: true, beats_certified: false });
      // below the volume bound: refused
      const low = await submit({ space: "polyhedra", id, config: { ...config, s: p.bound!.value * 0.9 }, name: "ann" });
      expect(low.status).toBe(422);
      // a code that is no pair is no problem
      expect((await get("/api/spaces/polyhedra/problems/polyhedra/kttinxyz/7")).status).toBe(400);
      // the domain tells the board its two menus, not 34,596 codes
      const listing = (await get("/api/spaces")).body as {
        spaces: { space: string; domain?: { fields: { key: string }[]; problems: number } }[];
      };
      const d = listing.spaces.find((x) => x.space === "polyhedra")!.domain!;
      expect(d.fields.map((f) => f.key)).toEqual(["piece", "container", "P"]);
      expect(d.problems).toBe(186 * 186 * 499);
    },
  );

  /** Two unit cubes side by side along x, `gap` apart (negative: overlapping), in a cube of edge s. */
  const cubes = (s: number, gap = 0) => ({
    s,
    pieces: [
      [-0.5 - gap / 2, 0, 0, 1, 0, 0, 0],
      [0.5 + gap / 2, 0, 0, 1, 0, 0, 0],
    ],
  });
  const entry = (config: unknown, id = "polyhedra/cubincub/2") => ({ space: "polyhedra", id, config, name: "ann" });
  /** The real catalogues, with one polyhedra record replaced: certified at `cert` with configuration `config`. */
  function replaced(id: string, cert: number, config: { s: number; pieces: number[][] }): Variant {
    const p = index.polyhedra!.byId.get(id)!;
    const file = {
      generated: "test",
      records: index.polyhedra!.problems.map((q) => {
        const fields = q.fields as { code: string; piece: string; container: string };
        const base = { id: q.id, code: fields.code, piece: fields.piece, container: fields.container, P: q.P };
        const family = "platonic";
        if (q.id !== p.id) {
          // the others keep their place in the files of configurations
          return {
            ...base,
            family,
            score_float: q.certified!.score,
            score_cert: q.certified!.score,
            display: q.certified!.display,
            status: q.status,
            config_at: q.configAt,
            bound: { value: q.bound!.value, kind: "volume" },
          };
        }
        return {
          ...base,
          family,
          score_float: cert,
          score_cert: cert,
          display: cert.toFixed(6),
          status: "best_known",
          config,
          bound: { value: q.bound!.value, kind: "volume" },
        };
      }),
    };
    return variant("polyhedra", file);
  }
  /** The real catalogues, with polyhedra/cubincub/2's research record made worse: certified at `cert`. */
  const polyhedraIndex = (cert: number) => replaced("polyhedra/cubincub/2", cert, cubes(cert, cert - 2));
  /** P unit cubes in a row along x, `gap` apart, in a cube of edge s. */
  const row = (P: number, s: number, gap = 0) => ({
    s,
    pieces: Array.from({ length: P }, (_, i) => [(i - (P - 1) / 2) * (1 + gap), 0, 0, 1, 0, 0, 0]),
  });

  it("checks an entry that could be kept, and refuses an overlapping or protruding one, with reasons", async () => {
    makeApp({}, polyhedraIndex(2.1));
    const over = await submit(entry(cubes(2, -1e-6)));
    expect(over.status).toBe(422);
    expect(over.body.reasons[0]).toMatch(/pieces 0 and 1 overlap by/);
    const out = await submit(entry(cubes(2 - 2e-6)));
    expect(out.status).toBe(422);
    expect(out.body.reasons[0]).toMatch(/sticks out of the container/);
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
    // two touching cubes in a cube of edge 2, below the record of 2.1: valid and kept
    const touching = await submit(entry(cubes(2)));
    expect(touching.status).toBe(200);
    expect(touching.body).toMatchObject({
      valid: true,
      reasons: [],
      score: 2,
      leader: true,
      best_score: 2,
      beats_certified: true,
    });
  });

  it("answers an entry that cannot be kept without checking it: the research record posted back", async () => {
    makeApp({}, repo);
    const id = "polyhedra/tidintid/100";
    const p = (await get(`/api/spaces/polyhedra/problems/${id}`)).body as SpaceProblemResponse;
    const t0 = performance.now();
    const r = await submit(entry(p.certified_config, id));
    expect(performance.now() - t0).toBeLessThan(50);
    expect(r.status).toBe(200);
    expect(r.body).toMatchObject({
      valid: false,
      score: p.certified!.score,
      leader: false,
      best_score: p.certified!.score,
      id: null,
      beats_certified: false,
      checked: false,
    });
    expect(r.body.reasons[0]).toMatch(/^not checked: a size of .* cannot be kept/);
    // an overlap at an unkeepable size is not looked at either; malformed input is still refused
    expect((await submit(entry(cubes(2.5, -0.5)))).body).toMatchObject({ checked: false });
    expect((await submit(entry({ s: 2, pieces: [[0, 0, 0, 1, 0, 0]] }))).status).toBe(400);
    // the other kinds keep answering "valid, not kept" for such an entry (the sphere, in "keeps an entry only when it beats ...")
  });

  it("keeps an entry only below the research record by more than a relative 1e-6, then by the tie rule", async () => {
    makeApp({}, polyhedraIndex(2.00001));
    // 5e-7 below the record: not kept, and so not checked
    const near = await submit(entry(cubes(2.000009, 0.000009)));
    expect(near.body).toMatchObject({
      valid: false,
      checked: false,
      leader: false,
      id: null,
      beats_certified: false,
      best_score: 2.00001,
    });
    // 4.25e-6 below: kept, and it beats the record
    const kept = await submit(entry(cubes(2.0000015, 0.0000015)));
    expect(kept.body).toMatchObject({ valid: true, leader: true, beats_certified: true, best_score: 2.0000015 });
    expect(kept.body.id).not.toBeNull();
    expect(logs.some((l) => l.includes("leads polyhedra/cubincub/2"))).toBe(true);
    // against the site leader, the tie tolerance: 5e-10 below is a tie, 5e-8 below is kept
    const tieS = 2.0000015 * (1 - 5e-10);
    const tie = await submit(entry(cubes(tieS, tieS - 2)));
    expect(tie.body).toMatchObject({ valid: false, checked: false, leader: false, id: null, best_score: 2.0000015 });
    const better = await submit(entry(cubes(2.0000014, 0.0000014)));
    expect(better.body).toMatchObject({ valid: true, leader: true, beats_certified: true });
    const listing = (await get("/api/spaces/polyhedra/records")).body as SpaceRecordsResponse;
    const p = listing.problems.find((x) => x.id === "polyhedra/cubincub/2")!;
    expect(p.site_best?.score).toBe(2.0000014);
    expect(p.best_score).toBe(2.0000014);
  });

  it("refuses malformed configurations, a P above the catalogue's and oversized bodies", async () => {
    makeApp({}, repo);
    const bad = async (config: unknown, id?: string) => (await submit(entry(config, id))).status;
    expect(
      await bad({
        s: 2,
        pieces: [
          [-0.5, 0, 0, 1e101, 0, 0, 0],
          [0.5, 0, 0, 1, 0, 0, 0],
        ],
      }),
    ).toBe(400);
    expect(
      await bad({
        s: 2,
        pieces: [
          [-0.5, 0, 0, 1, 0, 0],
          [0.5, 0, 0, 1, 0, 0, 0],
        ],
      }),
    ).toBe(400);
    expect(await bad({ s: "2", pieces: cubes(2).pieces })).toBe(400);
    expect(
      await bad({
        s: 2,
        pieces: [
          [-0.5, 0, 0, 0, 0, 0, 0],
          [0.5, 0, 0, 1, 0, 0, 0],
        ],
      }),
    ).toBe(400);
    // a wrong count is an invalid packing, not a malformed body
    expect(await bad({ s: 3, pieces: cubes(3).pieces }, "polyhedra/cubincub/3")).toBe(422);
    const big = await submit(entry(row(501, 600), "polyhedra/cubincub/501"));
    expect(big.status).toBe(400);
    expect(big.body.reasons[0]).toMatch(/is not in the polyhedra catalogue/);
    const huge = await submit({ ...entry(cubes(2)), agent_note: "x".repeat(300 * 1024) });
    expect(huge.status).toBe(413);
    expect(await spaceLeaders("sphere", "torus", "polyhedra")).toEqual([]);
  });

  it("checks P = 100: an overlap is refused, 100 cubes in a row below a record of 101 are kept", async () => {
    const id = "polyhedra/cubincub/100";
    makeApp({}, replaced(id, 101, row(100, 101, 0.01)));
    const over = await submit(entry(row(100, 100, -1e-6), id));
    expect(over.status).toBe(422);
    expect(over.body.reasons[0]).toMatch(/overlap by/);
    const ok = await submit(entry(row(100, 100), id));
    expect(ok.status).toBe(200);
    expect(ok.body).toMatchObject({ valid: true, score: 100, leader: true, beats_certified: true });
  });

  it("checks 100 of the largest solids in short slices of work, one heavy check at a time", async () => {
    // the record of polyhedra/tidintid/100, below a record made 0.1 % worse: checked at the touching
    // tolerance and again at the strict one, then kept
    const id = "polyhedra/tidintid/100";
    const real = index.polyhedra!.byId.get(id)!;
    const config = JSON.parse(readEntryConfigSync(root, index.polyhedra!, real)!);
    makeApp({}, replaced(id, real.certified!.score * 1.001, { ...config, s: real.certified!.score * 1.001 }));
    const r = await submit(entry(config, id));
    expect(r.body).toMatchObject({ valid: true, leader: true, beats_certified: true });
    // the TypeScript test also read the slices of the two checks from its onCheck hook: the Rust server has none
  });

  it("checks one entry at a time per address, and the heavy checks one at a time", async () => {
    const id = "polyhedra/tidintid/500";
    const config = latticeStart(getProblem("tidintid")!, 500);
    // No record: a complete near-pair scan is required, then the duplicate is refused.
    const forged = { ...config, pieces: [...config.pieces.slice(0, 499), [...config.pieces[0]]] };
    makeApp({}, repo);
    const from = async (address: string) => {
      const r = await app.request("/api/spaces/submit", {
        method: "POST",
        headers: { "content-type": "application/json", "x-test-client-ip": address },
        body: JSON.stringify(entry(forged, id)),
      });
      return { status: r.status, body: (await r.json()) as SpaceSubmitResponse };
    };
    // eight at once from one address: one is checked, the others are told to wait
    const one = await Promise.all(Array.from({ length: 8 }, () => from("3.3.3.3")));
    expect(one.map((a) => a.status).sort()).toEqual([422, 429, 429, 429, 429, 429, 429, 429]);
    expect(one.find((a) => a.status === 429)!.body.reasons[0]).toMatch(/still being checked/);
    // eight addresses at once: all are checked, in turn
    const many = await Promise.all(Array.from({ length: 8 }, (_, k) => from(`2.2.2.${k}`)));
    expect(many.map((a) => a.status)).toEqual(Array(8).fill(422));
  }, 30000);

  it("refuses a malformed heavy body before the heavy queue and the address's one check", async () => {
    const id = "polyhedra/tidintid/500";
    const config = latticeStart(getProblem("tidintid")!, 500);
    makeApp({ clientIp: () => "4.4.4.4" }, repo);
    const post = async (cfg: unknown) => {
      const r = await app.request("/api/spaces/submit", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(entry(cfg, id)),
      });
      return r.status;
    };
    const bad = [
      { ...config, s: "big" },
      { ...config, pieces: [...config.pieces.slice(0, 499), [NaN, 0, 0, 1, 0, 0, 0]] },
      { ...config, pieces: config.pieces.slice(0, 10) },
      "nope",
    ];
    // all at once from one address: none is told to wait (none took the address's slot), none reached the check
    const statuses = await Promise.all(bad.map(post));
    expect(statuses.every((s) => s === 400 || s === 422)).toBe(true);
  });

  it("serves a research configuration kept apart, read on demand, the same as its file", async () => {
    makeApp({}, repo);
    const id = "polyhedra/phcinphc/100";
    const entryOf = index.polyhedra!.byId.get(id)!;
    expect(entryOf.config).toBeNull();
    expect(entryOf.configApart).toBe(true);
    const r = await get(`/api/spaces/polyhedra/problems/${id}`);
    expect(r.status).toBe(200);
    const body = r.body as SpaceProblemResponse;
    const [offset, length] = entryOf.configAt!;
    const file = readFileSync(resolve(root, "data/polyhedra/configs/phcinphc.jsonl"));
    expect(body.certified_config).toEqual(JSON.parse(file.subarray(offset, offset + length).toString("utf8")).config);
    expect((body.certified_config as { pieces: unknown[] }).pieces).toHaveLength(100);
    // and again, from the cache
    expect(((await get(`/api/spaces/polyhedra/problems/${id}`)).body as SpaceProblemResponse).certified_config).toEqual(
      body.certified_config,
    );
  });
});

describe("range-domain submissions", () => {
  it("serves new problems without records and keeps a first valid entry with its lower bound", async () => {
    makeApp({}, repo);
    const cases = [
      { space: "curved", id: "curved/-1e-06/100/0/1", config: { size: 40, pieces: [{ x: 0, y: 0, theta: 0 }] } },
      { space: "sphere", id: "sphere/100/1", config: { rho: 100, pieces: [{ q: [1, 0, 0, 0] }] } },
      { space: "torus", id: "torus/hex/100/1", config: { lattice: { L: 100 }, poses: [[0, 0, 0]] } },
    ];
    for (const c of cases) {
      const p = await get(`/api/spaces/${c.space}/problems/${c.id}`);
      expect(p.body).toMatchObject({
        status: "no_record",
        certified: null,
        certified_config: null,
        accepts_submissions: true,
      });
      expect(p.body.bound.value).toBeGreaterThan(0);
      const r = await submit({ ...c, name: "new shape" });
      expect(r.status, JSON.stringify(r.body)).toBe(200);
      expect(r.body).toMatchObject({ valid: true, leader: true, beats_certified: false });
    }
  });
  it("includes reduced-basis storage rechecks of 100 free-torus pieces in the sliced check", async () => {
    makeApp({}, repo);
    const step = 1 / Math.tan(Math.PI / 100) + 1e-7,
      L = 10 * step;
    const id = "torus/free/100/100";
    const config = {
      lattice: { b1: [L, 0], b2: [0, -L] },
      poses: Array.from({ length: 100 }, (_, i) => [
        step * ((i % 10) - 4.5),
        step * (Math.floor(i / 10) - 4.5),
        Math.PI / 100,
      ]),
    };
    const r = await submit({ space: "torus", id, config, name: "large torus" });
    expect(r.status, JSON.stringify(r.body)).toBe(200);
    const stored = (await get(`/api/spaces/torus/problems/${id}`)).body.site_config.lattice;
    expect(stored.b1[0] * stored.b2[1] - stored.b1[1] * stored.b2[0]).toBeGreaterThan(0);
  });
  it("shares the heavy queue across all three spaces, including many-sided sphere pairs at small P", async () => {
    makeApp({}, repo);
    const cases = Array.from({ length: 11 }, (_, i) => {
      if (i % 3 === 0) {
        const P = i === 0 ? 100 : 2;
        return {
          space: "sphere",
          id: `sphere/100/${P}`,
          config: { rho: 100, pieces: Array.from({ length: P }, () => ({ q: [1, 0, 0, 0] })) },
        };
      }
      if (i % 3 === 1)
        return {
          space: "curved",
          id: "curved/-1e-06/100/0/100",
          config: { size: 1000, pieces: Array.from({ length: 100 }, () => ({ x: 0, y: 0, theta: 0 })) },
        };
      return {
        space: "torus",
        id: "torus/sq/100/100",
        config: { lattice: { L: 1000 }, poses: Array.from({ length: 100 }, () => [0, 0, 0]) },
      };
    });
    const results = await Promise.all(
      cases.map(async (c, i) => {
        const r = await app.request("/api/spaces/submit", {
          method: "POST",
          headers: { "content-type": "application/json", "x-test-client-ip": `7.7.7.${i}` },
          body: JSON.stringify({ ...c, name: "overlap", units: "diameter" }),
        });
        return r.status;
      }),
    );
    expect(results.filter((s) => s === 503)).toHaveLength(2);
    expect(results.filter((s) => s === 422)).toHaveLength(9);
  });
});

describe("the spaces' work list", () => {
  it("was removed: GET /api/spaces/targets is not a route", async () => {
    makeApp();
    expect((await app.request("/api/spaces/targets")).status).toBe(404);
  });
});

describe("admin routes for space entries", () => {
  it("need the token", async () => {
    const r = await submit(torusEntry());
    expect((await admin("/api/admin/spaces/remove", { id: r.body.id }, "wrong")).status).toBe(401);
    expect((await admin("/api/admin/spaces/edit", { id: r.body.id, name: "x" }, "wrong")).status).toBe(401);
    makeApp({ adminToken: undefined });
    expect((await admin("/api/admin/spaces/remove", { id: 1 })).status).toBe(503);
  });

  it("remove an entry, which leaves the research record alone on its problem", async () => {
    const r = await submit(torusEntry());
    await get("/api/spaces/torus/records");
    const res = await admin("/api/admin/spaces/remove", { id: r.body.id });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true });
    expect(logs).toContain(`[spaces] entry ${r.body.id} (torus/sq/0/2) removed`);
    expect((await get(`/api/spaces/entries/${r.body.id}`)).status).toBe(404);
    const listing = (await get("/api/spaces/torus/records")).body as SpaceRecordsResponse;
    expect(listing.problems.find((p) => p.id === "torus/sq/0/2")!.site_best).toBeNull();
    expect((await admin("/api/admin/spaces/remove", { id: r.body.id })).status).toBe(404);
    expect((await admin("/api/admin/spaces/remove", { id: "1" })).status).toBe(400);
  });

  it("edit an entry's name and note, never its configuration", async () => {
    const r = await submit(torusEntry());
    await get("/api/spaces/torus/records");
    const res = await admin("/api/admin/spaces/edit", {
      id: r.body.id,
      name: "Ann <B>",
      agent_note: "fixed",
      config: { lattice: { L: 1 } },
    });
    expect(res.status).toBe(200);
    const e = (await get(`/api/spaces/entries/${r.body.id}`)).body;
    expect(e).toMatchObject({ name: "Ann B", agent_note: "fixed", config: twoDisks() });
    const listing = (await get("/api/spaces/torus/records")).body as SpaceRecordsResponse;
    expect(listing.problems.find((p) => p.id === "torus/sq/0/2")!.site_best!.name).toBe("Ann B");
    expect(logs.some((l) => l === `[spaces] entry ${r.body.id} (torus/sq/0/2) edited: name, agent_note`)).toBe(true);
    expect((await admin("/api/admin/spaces/edit", { id: r.body.id, name: " " })).status).toBe(400);
    expect((await admin("/api/admin/spaces/edit", { id: r.body.id, agent_note: 3 })).status).toBe(400);
    expect((await admin("/api/admin/spaces/edit", { id: 999, name: "x" })).status).toBe(404);
    expect((await admin("/api/admin/spaces/edit", { name: "x" })).status).toBe(400);
  });
});

describe("GET /api/spaces/entries/:id", () => {
  it("answers 404 for unknown and malformed ids", async () => {
    expect((await get("/api/spaces/entries/1")).status).toBe(404);
    expect((await get("/api/spaces/entries/abc")).status).toBe(404);
    expect((await get("/api/spaces/entries/1.5")).status).toBe(404);
  });
});

describe("the space entries table", () => {
  it("is added to an existing database without touching its other tables", async () => {
    const file = databaseFile("old.sqlite");
    // a database of the polygon entries as the server made it before the spaces: one entry, and no space_entries
    const store = await seeded((db) => {
      insertRow(db, {
        N: 4,
        M: 4,
        P: 1,
        score: 1,
        name: "old",
        created_at: "2026-10-01T00:00:00.000Z",
        pieces: JSON.stringify([{ x: 0, y: 0, theta: Math.PI / 4 }]),
        found_with: "hand",
      });
      db.exec("DROP TABLE space_entries");
    }, file);
    const schema = () => {
      const db = new DatabaseSync(file);
      try {
        return db.prepare("SELECT name, sql FROM sqlite_master WHERE name NOT LIKE 'space%' ORDER BY name").all();
      } finally {
        db.close();
      }
    };
    const schemaBefore = schema();
    app = createApp({ store, records: [], clientIp: () => ip, spacesRoot: testIndex.root });
    expect(
      ((await (await app.request("/api/problems/4/4/1")).json()) as { site_best: { name: string } }).site_best.name,
    ).toBe("old");
    expect((await submit({ ...torusEntry(), name: "new" })).body.leader).toBe(true);
    await app.stop();
    // the server adds tables of its own when it opens the file (the tallies were dropped with the seeding), but changes none that was there
    expect(schema()).toEqual(expect.arrayContaining(schemaBefore));
    // and opened again, the entries are still there
    app = createApp({ store: new SqliteStore(file), records: [], clientIp: () => ip, spacesRoot: testIndex.root });
    expect(((await get("/api/spaces/torus/problems/torus/sq/0/2")).body as SpaceProblemResponse).site_best!.name).toBe(
      "new",
    );
  });

  it("applies the tie rule to every problem when listing leaders", async () => {
    // entries written straight into the table, as the TypeScript test did through the store: no prune has run
    const store = await seeded((db) => {
      const add = (problem: string, score: number, name: string) =>
        insertSpaceRow(db, { space: "sphere", problem, score, name, created_at: "t" });
      add("sphere/4/5", 2, "a");
      add("sphere/4/5", 2 * (1 - SCORE_TIE / 2), "b");
      add("sphere/4/6", 3, "c");
      add("sphere/4/6", 2.5, "d");
    });
    app = createApp({ store, records: [], clientIp: () => ip });
    // the site's leader of each problem, whether or not it beats the research record (what the store's spaceBest listed)
    expect(
      (await spaceLeaders("sphere")).map((l) => [(l as { problem: string }).problem, (l as { name: string }).name]),
    ).toEqual([
      ["sphere/4/5", "a"],
      ["sphere/4/6", "d"],
    ]);
    expect(await spaceLeaders("torus")).toEqual([]);
    expect(await spaceLeaders("sphere")).toHaveLength(2);
  });
});

describe("the API page", () => {
  it("documents the spaces, their endpoints and what certified means", async () => {
    const html = await (await app.request("/api")).text();
    for (const part of [
      'id="spaces"',
      "GET /api/spaces</code>",
      "GET /api/spaces/{space}/problems</code> (also <code>/records</code>)",
      "GET /api/spaces/{space}/problems/{id}",
      'id="spaces-no-record"',
      "the volunteer client draws its problems from them",
      "POST /api/spaces/submit",
      "GET /api/spaces/entries/{id}",
      "POST /api/admin/spaces/remove",
      "Research records and site entries",
      "never merged",
      "shared with <code>/api/submit</code>",
      "/spaces/surface.html",
      "/spaces/sweep.html",
      "https://github.com/sinkomr/PolyPack/blob/main/docs/spaces/TORUS.md",
      'id="spaces-kept"',
      "<code>score &lt; best_score · (1 − 1e-9)</code>",
      'id="spaces-strict"',
      "overlaps of at most 1e-11 instead of 1e-9",
      SPACE_STRICT_REASON,
      "nofold",
      "a quaternion's norm is at least 1e-6",
      '<pre tabindex="0">',
      "surface/&lt;solid&gt;/&lt;mode&gt;/&lt;N&gt;/&lt;P&gt;",
      // the site's words: kinds filed under dimensions, which the API calls spaces
      '<a href="/dimensions.html">Dimensions</a>',
      "The API calls a dimension's kinds <em>spaces</em>",
      "2D on 3D",
    ])
      expect(html).toContain(part);
    expect(html).not.toContain("/spaces.html");
    // the work list is gone, and the page says so
    expect(html).not.toContain("GET /api/spaces/targets?");
    expect(html).toContain('id="no-work-list"');
  });
});
