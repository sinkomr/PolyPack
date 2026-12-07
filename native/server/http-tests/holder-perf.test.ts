import { HolderResponse, HolderRow } from "@polypack/geometry";
import { describe, expect, it } from "vitest";
import { createApp } from "../../../test-support/rust-server";
import { Row, insertRow, seeded } from "./support";

/**
 * A name that leads 30,000 problems must not hold the server while its page is made: GET /api/holder reads the
 * problems a page at a time. The test makes the page of such a name from a database on disk, as the server would,
 * and measures the whole request. The TypeScript test also measured the longest stretch in which the event loop
 * ran nothing else; the Rust server answers on threads of its own, so that probe has no counterpart. What is
 * kept is the page itself, its agreement with /api/holders, the answer kept for the next request and a time for
 * the whole request.
 */
describe("GET /api/holder for a name that leads 30,000 problems", () => {
  const PAIRS = 100;
  const PER_PAIR = 300;
  // the packings stay empty: the rows are in the form of an older database, which the server packs in the background
  const entry = (N: number, M: number, P: number, score: number, name: string): Row => ({
    N,
    M,
    P,
    score,
    name,
    found_with: "optimizer",
    method: "asc",
    seed: 7,
    created_at: "2026-10-21T00:00:00.000Z",
  });

  it("makes the page: total time and agreement with the counts", async () => {
    // "big" leads PAIRS x PER_PAIR problems; "rival" has an entry behind each of the first 10,000 (so that the rows
    // of the name are mixed with others'), and leads 20,000 problems of other pairs
    const seeding = performance.now();
    const store = await seeded((db) => {
      // one transaction, or each of the 60,000 inserts waits for the disk
      db.exec("BEGIN");
      for (let a = 0; a < PAIRS; a++)
        for (let P = 1; P <= PER_PAIR; P++) {
          const N = 3 + (a % 10);
          const M = 3 + Math.floor(a / 10);
          insertRow(db, entry(N, M, P, 1, "big"));
          if (a < 34) insertRow(db, entry(N, M, P, 2, "rival"));
        }
      for (let a = 0; a < 67; a++)
        for (let P = 1; P <= PER_PAIR; P++) insertRow(db, entry(20 + (a % 10), 3 + Math.floor(a / 10), P, 1, "rival"));
      db.exec("COMMIT");
    });
    console.log(`seeded in ${(performance.now() - seeding).toFixed(0)} ms`);

    const app = createApp({ store, records: [], adminToken: "secret" });
    try {
      // the way a browser asks (the HTTP client unpacks the gzip itself)
      const ask = async (name: string) => {
        const t = performance.now();
        const r = await app.request(`/api/holder?name=${encodeURIComponent(name)}`, {
          headers: { "accept-encoding": "gzip" },
        });
        expect(r.status).toBe(200);
        const body = (await r.json()) as HolderResponse;
        return { body, totalMs: performance.now() - t };
      };

      // the first request of a process pays for everything it runs for the first time, whatever it asks
      expect((await ask("nobody")).body.site_bests).toBe(0);

      const made = await ask("big");
      const { body } = made;
      expect(body.name).toBe("big");
      expect(body.site_bests).toBe(PAIRS * PER_PAIR);
      expect(body.records).toBe(PAIRS * PER_PAIR);
      expect(body.pairs).toHaveLength(PAIRS);
      expect(body.pairs.every((p) => p.P.length === PER_PAIR)).toBe(true);

      // the page agrees with the row of /api/holders, which the server counts its own way
      const holders = await (await app.request("/api/holders")).json();
      const row = (holders as { holders: HolderRow[] }).holders.find((h) => h.name === "big");
      expect(row).toEqual({
        name: "big",
        records: 30_000,
        beat_published: 0,
        site_bests: 30_000,
        pending: 0,
        peak: 30_000,
        dimensions: { "2-in-2": 30_000 },
      });

      const kept = await ask("big");
      expect(kept.body).toEqual(body);

      console.log(
        `GET /api/holder?name=big, ${body.site_bests} problems in ${body.pairs.length} pairs: ` +
          `made in ${made.totalMs.toFixed(0)} ms, kept: ${kept.totalMs.toFixed(1)} ms`,
      );
      expect(made.totalMs).toBeLessThan(10_000);
    } finally {
      await app.stop();
    }
  });
});
