import { resolve } from "node:path";
import { HolderRow, HoldersResponse, dimensionRank, problemDimension } from "@polypack/geometry";
import { SpaceName, SpaceProblemEntry, acceptsSubmissions, parseSpaceId, problemOf } from "@polypack/spaces";
import { loadSpacesIndex } from "@polypack/spaces/load";
import { afterAll, afterEach, beforeAll, describe, expect, it } from "vitest";
import { SqliteStore, createApp } from "../../../test-support/rust-server";
import { readRecords, spacesRootWith } from "./spaces-root";
import { Row, SpaceRow, adminPost, databaseFile, insertRow, insertSpaceRow, seeded } from "./support";
import { withUnits } from "./units";

// The record holders' counts over every Dimension: the polygon problems of 2D in 2D and the problems of the spaces.

const root = resolve(__dirname, "../../..");
const index = loadSpacesIndex(root);
const L2 = Math.SQRT2;

/** Two disks of diameter 1 on the square torus of side L2 k: valid for k >= 1, with the score L2 k. */
const twoDisks = (k = 1) => ({
  lattice: { L: L2 * k },
  poses: [
    [0, 0, 0],
    [(Math.SQRT2 / 2) * k, (Math.SQRT2 / 2) * k, 0],
  ],
});
/** A spaces root with torus/sq/0/2 open and its research record made much worse (3), so that entries beat it. */
const testRoot: string = (() => {
  const file = readRecords("torus");
  for (const r of file.records)
    if (r.problem === "torus/sq/0/2")
      Object.assign(r, {
        status: "best_known",
        bound: { value: L2, label: "a test bound" },
        score_cert: 3,
        display: "3.000000",
        configuration: twoDisks(3 / L2),
      });
  return spacesRootWith("torus", file);
})();
/** The same catalogues as the server reads them, for choosing problems (the torus record is the weakened one). */
const testIndex = loadSpacesIndex(testRoot);
const TORUS = "torus/sq/0/2";

/** The first problem of a space's catalogue that takes entries and has a positive research record. */
const open = (space: SpaceName): SpaceProblemEntry =>
  index[space]!.problems.find((p) => acceptsSubmissions(p) && (p.certified?.score ?? 0) > 0)!;
/** A problem of a space's catalogue that takes no entries. */
const closed = (space: SpaceName): SpaceProblemEntry => testIndex[space]!.problems.find((p) => !acceptsSubmissions(p))!;

const flat = (P: number, name: string): Row => ({
  N: 4,
  M: 4,
  P,
  score: 10,
  name,
  created_at: "2026-11-20T00:00:00.000Z",
});
const spaceRow = (space: string, problem: string, score: number, name: string): SpaceRow => ({
  space,
  problem,
  score,
  name,
  created_at: "2026-11-20T00:00:00.000Z",
});

let file: string;
let app: ReturnType<typeof createApp>;
/** Starts the server on a database that `fill` has written to (the TypeScript tests inserted into the store of an app). */
async function begin(fill?: (db: import("node:sqlite").DatabaseSync) => void, chunk?: number) {
  await app?.stop();
  file = databaseFile();
  if (fill) await seeded(fill, file);
  return makeApp(chunk);
}
const makeApp = (chunk?: number) =>
  (app = createApp({
    store: new SqliteStore(file),
    records: [],
    adminToken: "secret",
    clientIp: () => "1.1.1.1",
    spacesRoot: testRoot,
    holdersChunk: chunk,
  }));
afterEach(() => app?.stop());

const holders = async (): Promise<HolderRow[]> =>
  ((await (await app.request("/api/holders")).json()) as HoldersResponse).holders;
const row = (rows: HolderRow[], name: string) => rows.find((h) => h.name === name);
const admin = (path: string, body: unknown) => adminPost(app, path, body);
const submitTorus = async (name: string, k = 1) =>
  (await (
    await app.request("/api/spaces/submit", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(withUnits({ space: "torus", id: TORUS, config: twoDisks(k), name })),
    })
  ).json()) as { valid: boolean; leader: boolean; id: number | null };
/** The answer without the peaks, which depend on the history of the counts. */
const withoutPeaks = (rows: HolderRow[]) => rows.filter((h) => h.site_bests > 0).map(({ peak: _peak, ...h }) => h);
/** What a server started now counts: the leaders of every problem, read anew. */
const fresh = async () => {
  const kept = app;
  makeApp();
  const rows = await holders();
  await app.stop();
  app = kept;
  return withoutPeaks(rows);
};

describe("problemDimension", () => {
  it("places every kind of problem in its Dimension, by the ids of the records pages", () => {
    expect(problemDimension(null, "")).toBe("2-in-2");
    expect(problemDimension("curved", "curved/-1/0/0/12")).toBe("2-in-2");
    for (const space of ["surface", "sphere", "torus"]) expect(problemDimension(space, `${space}/x/1`)).toBe("2-on-3");
    for (const space of ["polyhedra", "balls"]) expect(problemDimension(space, `${space}/x/1`)).toBe("3-in-3");
    for (const p of ["tesseract", "5cell", "16cell", "24cell", "120cell", "600cell"])
      expect(problemDimension("boundary", `boundary/${p}/ball/9`)).toBe("3-on-4");
    expect(problemDimension("boundary", "boundary/5cube/ball/9")).toBe("4-on-5");
    expect(problemDimension("boundary", "boundary/10orthoplex/ball/3")).toBe("9-on-10");
    expect(problemDimension("ndim", "ndim/4/cube/ball/3")).toBe("4-in-4");
    expect(problemDimension("ndim", "ndim/10/cube/cube/12")).toBe("10-in-10");
    expect(problemDimension("ndim", "ndim/x/cube/cube/12")).toBeNull();
    expect(problemDimension("nowhere", "nowhere/1")).toBeNull();
  });

  it("orders the Dimensions by the pieces' dimension, in before on", () => {
    const ids = ["10-in-10", "3-on-4", "2-on-3", "9-on-10", "4-in-4", "2-in-2", "3-in-3"];
    expect([...ids].sort((a, b) => dimensionRank(a) - dimensionRank(b))).toEqual([
      "2-in-2",
      "2-on-3",
      "3-in-3",
      "3-on-4",
      "4-in-4",
      "9-on-10",
      "10-in-10",
    ]);
  });
});

describe("GET /api/holders over every Dimension", () => {
  // the app of each test is started by begin()
  it("counts the leaders of every Dimension under their names, with the records by Dimension", async () => {
    const sphere = open("sphere");
    const polyhedra = open("polyhedra");
    // the balls have no research records: a problem of their domain
    const parsedBalls = parseSpaceId("balls", "balls/ballinball/13");
    const balls = typeof parsedBalls === "string" ? null : problemOf(index.balls!, parsedBalls);
    expect(balls?.status).toBe("no_record");
    const boundary = open("boundary");
    const ndim = open("ndim");
    const curved = open("curved");
    const pending: [string, SpaceProblemEntry, number, string][] = [
      ["sphere", sphere, 0.5, "ann"],
      ["torus", testIndex.torus!.byId.get(TORUS)!, 0.5, "ann"],
      // worse than the research record: a site best, not a record
      ["polyhedra", polyhedra, 2, "bob"],
      ["balls", { ...balls!, certified: { score: 8, display: "8", status: "best_known" as const } }, 0.5, "bob"],
      ["boundary", boundary, 0.5, "cat"],
      ["ndim", ndim, 0.5, "cat"],
      ["curved", curved, 0.5, "cat"],
    ];
    // a closed problem counts for no one
    const shut = closed("torus");
    await begin((db) => {
      for (const [i, name] of ["ann", "ann", "bob"].entries()) insertRow(db, flat(i + 1, name));
      for (const [space, p, factor, name] of pending)
        insertSpaceRow(db, spaceRow(space, p.id, p.certified!.score * factor, name));
      insertSpaceRow(db, spaceRow("torus", shut.id, 1, "dan"));
    });

    const rows = await holders();
    expect(rows.map((h) => h.name)).toEqual(["ann", "cat", "bob"]);
    expect(row(rows, "ann")).toEqual({
      name: "ann",
      records: 4,
      beat_published: 2,
      site_bests: 4,
      pending: 0,
      peak: 4,
      dimensions: { "2-in-2": 2, "2-on-3": 2 },
    });
    expect(row(rows, "bob")).toEqual({
      name: "bob",
      records: 2,
      beat_published: 0,
      site_bests: 3,
      pending: 0,
      peak: 2,
      dimensions: { "2-in-2": 1, "3-in-3": 1 },
    });
    const ndimD = Number(ndim.id.split("/")[1]);
    expect(row(rows, "cat")).toEqual({
      name: "cat",
      records: 3,
      beat_published: 3,
      site_bests: 3,
      pending: 0,
      peak: 3,
      // in the order of the Dimensions, whatever the order of the entries
      dimensions: Object.fromEntries(
        [
          ["2-in-2", 1],
          [problemDimension("boundary", boundary.id)!, 1],
          [`${ndimD}-in-${ndimD}`, 1],
        ].sort(([a], [b]) => dimensionRank(a as string) - dimensionRank(b as string)),
      ),
    });
    expect(Object.keys(row(rows, "cat")!.dimensions)[0]).toBe("2-in-2");
    // the per-name page still counts the polygon problems only
    const page = (await (await app.request("/api/holder?name=ann")).json()) as { records: number; peak: number };
    expect(page.records).toBe(2);
    expect(page.peak).toBe(4);
  });

  it("moves a record with each submission, rename and removal of a space entry, and raises the peak", async () => {
    await begin((db) => insertRow(db, flat(1, "ann")));
    expect(withoutPeaks(await holders())).toEqual([
      { name: "ann", records: 1, beat_published: 0, site_bests: 1, pending: 0, dimensions: { "2-in-2": 1 } },
    ]);
    const first = await submitTorus("ann", 1.5);
    expect(first.leader).toBe(true);
    let rows = await holders();
    expect(row(rows, "ann")).toMatchObject({
      records: 2,
      beat_published: 1,
      peak: 2,
      dimensions: { "2-in-2": 1, "2-on-3": 1 },
    });
    expect(withoutPeaks(rows)).toEqual(await fresh());

    // a better entry of another name takes the lead
    const better = await submitTorus("bob", 1.2);
    expect(better.leader).toBe(true);
    rows = await holders();
    expect(row(rows, "ann")).toMatchObject({ records: 1, peak: 2, dimensions: { "2-in-2": 1 } });
    expect(row(rows, "bob")).toMatchObject({ records: 1, beat_published: 1, dimensions: { "2-on-3": 1 } });
    expect(withoutPeaks(rows)).toEqual(await fresh());

    // renamed by an administrator: the record goes with the new name
    expect((await admin("/api/admin/spaces/edit", { id: better.id, name: "cat" })).status).toBe(200);
    rows = await holders();
    expect(row(rows, "cat")).toMatchObject({ records: 1, dimensions: { "2-on-3": 1 } });
    // bob held a record, so it stays listed at zero
    expect(row(rows, "bob")).toMatchObject({ records: 0, site_bests: 0, peak: 1, dimensions: {} });
    expect(withoutPeaks(rows)).toEqual(await fresh());
    // a new note moves nothing
    expect((await admin("/api/admin/spaces/edit", { id: better.id, agent_note: "x" })).status).toBe(200);
    expect(withoutPeaks(await holders())).toEqual(await fresh());

    // removed: the problem has no entry left (only its leader was kept)
    expect((await admin("/api/admin/spaces/remove", { id: better.id })).status).toBe(200);
    rows = await holders();
    expect(row(rows, "cat")).toMatchObject({ records: 0, site_bests: 0, peak: 1 });
    expect(withoutPeaks(rows)).toEqual(await fresh());
  });

  for (const ticks of [0, 1, 3, 10, 40])
    it(`counts a space submission made while the counts are built once (after ${ticks} turns of the event loop)`, async () => {
      await begin((db) => {
        for (let P = 1; P <= 6; P++) insertRow(db, flat(P, P % 2 ? "ann" : "bob"));
        for (const p of index
          .sphere!.problems.filter((q) => acceptsSubmissions(q) && (q.certified?.score ?? 0) > 0)
          .slice(0, 4))
          insertSpaceRow(db, spaceRow("sphere", p.id, p.certified!.score / 2, "cat"));
        insertSpaceRow(db, spaceRow("torus", TORUS, 2, "ann"));
      }, 1);
      const building = holders();
      // the TypeScript test let the event loop turn `ticks` times; here the server runs on its own
      // threads, so the submission follows after that many milliseconds
      await new Promise<void>((done) => setTimeout(done, ticks));
      expect((await submitTorus("dan")).leader).toBe(true);
      await building;
      const rows = await holders();
      expect(row(rows, "dan")).toMatchObject({ records: 1, dimensions: { "2-on-3": 1 } });
      expect(withoutPeaks(rows)).toEqual(await fresh());
    });

  it("lists a problem of a space whose id its catalogue does not know for no one", async () => {
    await begin((db) => {
      insertSpaceRow(db, spaceRow("sphere", "sphere/9/99999", 1, "ann"));
      insertSpaceRow(db, spaceRow("nowhere", "nowhere/1", 1, "ann"));
    });
    expect(await holders()).toEqual([]);
    const parsed = parseSpaceId("sphere", "sphere/9/99999");
    expect(typeof parsed === "string" || problemOf(index.sphere!, parsed) === null).toBe(true);
  });
});
