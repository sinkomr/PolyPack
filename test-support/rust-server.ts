/**
 * The Rust server (native/server) started for a test, behind the shape of the TypeScript server's
 * `createApp(options).request(path, init)` that the older tests were written against, so that they
 * test the server that is deployed. Each createApp starts its own server process on a free port,
 * with its own database (in memory unless a SqliteStore names a file); the process ends with the
 * test file. It needs the release build: `cargo build --release -p polypack-server` in native/.
 *
 * The options are the TypeScript server's, mapped onto the Rust server's test options file
 * (native/tools/serverdiff/README.md, "The options file"): `records` (the published records; by
 * default data/records.json), `limits`, `adminToken`, `clientIp` (sent in a header the server is
 * told to trust) and `log` (each line the server writes). Spaces are always the repository's.
 */
import { type ChildProcess, spawn } from "node:child_process";
import { existsSync, mkdtempSync, writeFileSync } from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { createInterface } from "node:readline";
import { afterAll } from "vitest";

const ROOT = resolve(import.meta.dirname, "..");
export const RUST_SERVER = resolve(ROOT, "native/target/release/polypack-server");
const CLIENT_IP_HEADER = "x-test-client-ip";

/** Where the server keeps its entries: ":memory:" or a file. */
export class SqliteStore {
  constructor(readonly path = ":memory:") {}
}

export interface AppOptions {
  store?: SqliteStore;
  records?: unknown[];
  adminToken?: string;
  clientIp?: () => string;
  limits?: Record<string, number>;
  log?: (line: string) => void;
  /** The submit key (the server's SUBMIT_KEY: at least 32 characters). */
  submitKey?: string;
  /** A directory whose data/<space>/ files are the spaces' records and configurations (default: the repository's). */
  spacesRoot?: string;
  /** Problems per step of the first count of /api/holders, and per step of an answer of /api/holder. */
  holdersChunk?: number;
  holderChunk?: number;
  /** false: no submission is asked for "units": "diameter". */
  unitsGate?: boolean;
  /** The test clock's offset at startup, in milliseconds (see TestServer.control for changing it later). */
  clockOffsetMs?: number;
  /** A number: the overload check reads it as the event-loop delay (default 0: never overloaded); null: the measured delay. */
  loopDelayMs?: number | null;
  /** How often the server writes its load line by itself (default 0: never by itself). */
  statsFlushMs?: number;
  /** Further fields of the server's options file (native/tools/serverdiff/README.md, "The options file"). */
  testOptions?: Record<string, unknown>;
  /** Further environment variables of the server (SUBMIT_KEY, SNAPSHOT_DIR, SNAPSHOT_HOUR, PIECES_MIGRATION_BATCH, ...). */
  env?: Record<string, string>;
  /** Options of the TypeScript server that the Rust server takes from the repository instead (spaces). */
  [ignored: string]: unknown;
}

export interface TestServer {
  /** Sends a request to the server, as Hono's app.request did: a path, and the fetch options. */
  request(path: string, init?: RequestInit): Promise<Response>;
  /** The server's address, once it answers. */
  url(): Promise<string>;
  /** POST /__test/control: { clockOffsetMs?, loopDelayMs?, flushStats? } (native/tools/serverdiff/README.md, "The clock"). */
  control(body: { clockOffsetMs?: number; loopDelayMs?: number | null; flushStats?: boolean }): Promise<void>;
  stop(): Promise<void>;
}

const running = new Set<ChildProcess>();
const stopAll = () => {
  for (const child of running) child.kill("SIGTERM");
  running.clear();
};
afterAll(stopAll);
process.once("exit", stopAll);

function freePort(): Promise<number> {
  return new Promise((done, fail) => {
    const s = createServer();
    s.once("error", fail);
    s.listen(0, "127.0.0.1", () => {
      const address = s.address();
      s.close(() => (typeof address === "object" && address ? done(address.port) : fail(new Error("no port"))));
    });
  });
}

async function start(options: AppOptions): Promise<{ url: string; child: ChildProcess }> {
  if (!existsSync(RUST_SERVER))
    throw new Error(`${RUST_SERVER} is missing: build it with \`cargo build --release -p polypack-server\` in native/`);
  const dir = mkdtempSync(join(tmpdir(), "polypack-test-server-"));
  const testOptions: Record<string, unknown> = { staticDir: null, loopDelayMs: 0, statsFlushMs: 0 };
  if (options.records) {
    const recordsFile = join(dir, "records.json");
    writeFileSync(recordsFile, JSON.stringify({ records: options.records }));
    testOptions.recordsFile = recordsFile;
  }
  if (options.limits) testOptions.limits = options.limits;
  if (options.spacesRoot) testOptions.spacesRoot = options.spacesRoot;
  for (const key of [
    "holdersChunk",
    "holderChunk",
    "unitsGate",
    "clockOffsetMs",
    "loopDelayMs",
    "statsFlushMs",
  ] as const)
    if (options[key] !== undefined) testOptions[key] = options[key];
  Object.assign(testOptions, options.testOptions);
  const optionsFile = join(dir, "options.json");
  writeFileSync(optionsFile, JSON.stringify(testOptions));
  const port = await freePort();
  const env: Record<string, string> = {
    PATH: process.env.PATH ?? "",
    HOME: process.env.HOME ?? "",
    PORT: String(port),
    HOST: "127.0.0.1",
    DATABASE_PATH: options.store?.path ?? ":memory:",
    POLYPACK_TEST_OPTIONS: optionsFile,
    CLIENT_IP_HEADER,
    OVERLOAD_DELAY_MS: "0",
    ...options.env,
  };
  if (options.adminToken) env.ADMIN_TOKEN = options.adminToken;
  if (options.submitKey) env.SUBMIT_KEY = options.submitKey;
  const child = spawn(RUST_SERVER, [], { cwd: ROOT, env, stdio: ["ignore", "pipe", "pipe"] });
  running.add(child);
  let stderr = "";
  child.stderr?.on("data", (d) => (stderr += d));
  const lines = createInterface({ input: child.stdout! });
  lines.on("line", (line) => options.log?.(line));
  let exited = false;
  child.once("exit", () => {
    exited = true;
    running.delete(child);
  });
  const url = `http://127.0.0.1:${port}`;
  // ready when /api/health answers, as the e2e tests and the differential harness wait for it
  for (const deadline = Date.now() + 60_000; Date.now() < deadline;) {
    if (exited) throw new Error(`the Rust server stopped while starting:\n${stderr}`);
    const ok = await fetch(`${url}/api/health`).then(
      (r) => r.ok,
      () => false,
    );
    if (ok) return { url, child };
    await new Promise((r) => setTimeout(r, 40));
  }
  child.kill("SIGTERM");
  throw new Error(`the Rust server did not answer within 60 s:\n${stderr}`);
}

export function createApp(options: AppOptions = {}): TestServer {
  const started = start(options);
  // a server that fails to start fails the first request; keep the rejection from going unhandled before that
  started.catch(() => {});
  return {
    async request(path, init = {}) {
      const { url } = await started;
      const headers = new Headers(init.headers);
      if (!headers.has(CLIENT_IP_HEADER)) headers.set(CLIENT_IP_HEADER, options.clientIp?.() ?? "127.0.0.1");
      return fetch(new URL(path, url), { ...init, headers });
    },
    async url() {
      return (await started).url;
    },
    async control(body) {
      const { url } = await started;
      const r = await fetch(new URL("/__test/control", url), { method: "POST", body: JSON.stringify(body) });
      if (r.status !== 200) throw new Error(`/__test/control answered ${r.status}: ${await r.text()}`);
    },
    async stop() {
      const { child } = await started;
      if (child.exitCode !== null) return;
      const exited = new Promise((r) => child.once("exit", r));
      child.kill("SIGTERM");
      await exited;
    },
  };
}
