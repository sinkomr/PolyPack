/**
 * What the ported tests share: a database a test fills with rows before the Rust server opens it
 * (where the TypeScript tests called the store's `insert` and `spaceSubmit`), and the
 * administrator's routes.
 *
 * The rows go into the database file while no server has it open: the server creates the schema
 * (first start), stops, the test writes its rows with node:sqlite, and the server starts again on
 * the file and brings the rows to its current form, as it does for a database of an older version
 * (the tallies are counted again; polygon entries' pieces and spaces' configurations are packed in
 * the background).
 */
import { DatabaseSync } from "node:sqlite";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { SqliteStore, createApp } from "../../../test-support/rust-server";

/** A polygon entry as the store's insert took it (the columns of the submissions table). */
export interface Row {
  N: number;
  M: number;
  P: number;
  score: number;
  name: string;
  agent_note?: string;
  found_with?: string | null;
  method?: string | null;
  method_params?: unknown;
  seed?: number | null;
  budget?: string | null;
  software?: string | null;
  /** The pieces as JSON text; "[]" by default (a database of an older version keeps them so). */
  pieces?: string;
  container_phi?: number;
  created_at?: string;
  verification?: "none" | "pending" | "confirmed" | "rejected";
  literature_value?: number | null;
  strict_check?: unknown;
}

/** An entry of a space as the store's spaceSubmit took it. */
export interface SpaceRow {
  space: string;
  problem: string;
  score: number;
  name: string;
  agent_note?: string;
  software?: string | null;
  method?: string | null;
  seed?: number | null;
  config?: string;
  created_at?: string;
}

export function insertRow(db: DatabaseSync, e: Row): number {
  const r = db
    .prepare(
      `INSERT INTO submissions (n, m, p, score, name, agent_note, pieces, container_phi, created_at, verification,
        literature_value, strict_check, found_with, method, method_params, seed, budget, software)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
    .run(
      e.N,
      e.M,
      e.P,
      e.score,
      e.name,
      e.agent_note ?? "",
      e.pieces ?? "[]",
      e.container_phi ?? 0,
      e.created_at ?? "2026-10-12T00:00:00.000Z",
      e.verification ?? "none",
      e.literature_value ?? null,
      e.strict_check === undefined || e.strict_check === null ? null : JSON.stringify(e.strict_check),
      e.found_with === undefined ? "hand" : e.found_with,
      e.method ?? null,
      e.method_params === undefined || e.method_params === null ? null : JSON.stringify(e.method_params),
      e.seed ?? null,
      e.budget ?? null,
      e.software ?? null,
    );
  return Number(r.lastInsertRowid);
}

export function insertSpaceRow(db: DatabaseSync, e: SpaceRow): number {
  const r = db
    .prepare(
      `INSERT INTO space_entries (space, problem, score, name, agent_note, software, method, seed, created_at, config)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
    .run(
      e.space,
      e.problem,
      e.score,
      e.name,
      e.agent_note ?? "",
      e.software ?? null,
      e.method ?? null,
      e.seed ?? null,
      e.created_at ?? "2026-10-12T00:00:00.000Z",
      e.config ?? "{}",
    );
  return Number(r.lastInsertRowid);
}

/** A new database file in a directory of its own. */
export function databaseFile(name = "polypack.db"): string {
  return join(mkdtempSync(join(tmpdir(), "polypack-http-test-")), name);
}

/**
 * A database file the Rust server has made and `fill` has written to while the server was stopped.
 * `fill` gets the open database; the tallies are dropped afterwards so that the server counts them
 * again from the rows when it opens the file.
 */
export async function seeded(fill: (db: DatabaseSync) => void, file = databaseFile()): Promise<SqliteStore> {
  const first = createApp({ records: [], store: new SqliteStore(file) });
  await first.url();
  await first.stop();
  const db = new DatabaseSync(file);
  try {
    fill(db);
    db.exec("DROP TABLE IF EXISTS tallies");
  } finally {
    db.close();
  }
  return new SqliteStore(file);
}

/** A request to one of the administrator's routes. */
export const adminPost = (
  app: { request(path: string, init?: RequestInit): Promise<Response> },
  path: string,
  body: unknown,
  token = "secret",
) =>
  app.request(path, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  });

/** An entry as the TypeScript store's insert took it (what the ported tests still build). */
export interface StoreEntry {
  N: number;
  M: number;
  P: number;
  score: number;
  name: string;
  agent_note: string;
  found_with: string | null;
  method: string | null;
  method_params: unknown;
  seed: number | null;
  budget: unknown;
  software: string | null;
  pieces: unknown[];
  container_phi: number;
  created_at: string;
  verification: "none" | "pending" | "confirmed" | "rejected";
  literature_value: number | null;
  strict_check: unknown;
}

/**
 * Entries to be in the database when a server opens it: `insert` takes what the TypeScript store's insert took and
 * returns the id the row will have (the rows are numbered from 1, as the first rows of a new table are).
 */
export class Prefilled {
  readonly file = databaseFile();
  readonly rows: Row[] = [];
  async insert(e: StoreEntry): Promise<number> {
    this.rows.push({
      ...e,
      pieces: JSON.stringify(e.pieces),
      budget: e.budget === null ? null : JSON.stringify(e.budget),
    });
    return this.rows.length;
  }
}

type Options = Omit<NonNullable<Parameters<typeof createApp>[0]>, "store"> & { store?: SqliteStore | Prefilled };

/**
 * createApp, taking a Prefilled store as well: the server starts on a database holding its rows. The returned
 * object answers once the database is ready; like createApp's, it can be used at once.
 */
export function createFilledApp(options: Options = {}): ReturnType<typeof createApp> {
  const { store, ...rest } = options;
  if (!(store instanceof Prefilled)) return createApp({ ...rest, store });
  const ready = seeded((db) => {
    db.exec("BEGIN");
    for (const row of store.rows) insertRow(db, row);
    db.exec("COMMIT");
  }, store.file).then((s) => createApp({ ...rest, store: s }));
  ready.catch(() => {});
  return {
    request: async (path, init) => (await ready).request(path, init),
    url: async () => (await ready).url(),
    control: async (body) => (await ready).control(body),
    stop: async () => (await ready).stop(),
  };
}
