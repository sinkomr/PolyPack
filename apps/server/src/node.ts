import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { getConnInfo } from "@hono/node-server/conninfo";
import { serve } from "@hono/node-server";
import { serveStatic } from "@hono/node-server/serve-static";
import { compress } from "hono/compress";
import { LiteratureRecord, closedToSubmissions } from "@polypack/geometry";
import { loadSpacesIndex } from "@polypack/spaces/load";
import { createApp } from "./app";
import { MIN_SUBMIT_KEY_LENGTH, OVERLOAD_DELAY_MS } from "./limits";
import { LoadStats, LoopDelay } from "./load";
import { scheduleSnapshots, snapshotSource, snapshotSpaces } from "./snapshot";
import { SqliteStore } from "./sqlite-store";

// Node entry point: local development and any always-on host.
const root = resolve(import.meta.dirname, "../../..");
const port = Number(process.env.PORT ?? 8787);
const databasePath = process.env.DATABASE_PATH ?? resolve(root, "polypack.sqlite");
// HOST=127.0.0.1 keeps the server off the network when a tunnel or proxy on the same machine fronts it.
const hostname = process.env.HOST || undefined;
const trustProxy = process.env.TRUST_PROXY === "1";
// A header that the proxy in front sets itself to the visitor's address and that a visitor cannot
// forge: "fly-client-ip" on Fly.io, "cf-connecting-ip" behind Cloudflare. Preferred over TRUST_PROXY,
// because proxies append to x-forwarded-for and so leave its first entry in the visitor's hands.
const clientIpHeader = process.env.CLIENT_IP_HEADER?.toLowerCase() || undefined;
// The placeholder from .env.example must never work as a real token: without one, admin routes answer 503.
const adminToken = process.env.ADMIN_TOKEN === "change-me" ? undefined : process.env.ADMIN_TOKEN || undefined;
if (process.env.ADMIN_TOKEN === "change-me")
  console.warn("ADMIN_TOKEN is still the placeholder; admin access is disabled");
// The submit key (see SUBMIT_KEY_HEADER): a short one is not used, since a guess could find it.
const submitKeyText = process.env.SUBMIT_KEY?.trim() || undefined;
const submitKey = submitKeyText && submitKeyText.length >= MIN_SUBMIT_KEY_LENGTH ? submitKeyText : undefined;
if (submitKeyText && !submitKey)
  console.warn(`SUBMIT_KEY has fewer than ${MIN_SUBMIT_KEY_LENGTH} characters; submissions with a key are refused`);

const records: LiteratureRecord[] = JSON.parse(readFileSync(resolve(root, "data/records.json"), "utf8")).records;
// The research records of the spaces (data/<space>/records.json), each read once into a compact
// catalogue (about 6 MB of heap for the five, the boundary one 55 kB); a missing file leaves its
// space out.
const spaces = loadSpacesIndex(root, (msg) => console.log(msg));

/** A non-negative integer setting; the default when it is unset or not such a number. */
function wholeNumber(name: string, fallback: number): number {
  const text = process.env[name];
  if (text === undefined || text === "") return fallback;
  if (/^\d{1,9}$/.test(text)) return Number(text);
  console.warn(`${name}=${text} is not a whole number; using ${fallback}`);
  return fallback;
}

const store = new SqliteStore(databasePath, { log: (msg) => console.log(msg) });
// Rewrites the pieces of older rows in small steps while the site runs, then the configurations of
// older space entries (see docs/DEPLOY_FLY.md). Each step is one short transaction, so requests wait
// at most for one step. PIECES_MIGRATION_BATCH=0 switches both off.
store.startPiecesMigration({
  batch: wholeNumber("PIECES_MIGRATION_BATCH", 100),
  pauseMs: wholeNumber("PIECES_MIGRATION_PAUSE_MS", 1000),
  log: (msg) => console.log(msg),
});

// The records snapshot (snapshot.ts): a manifest built into SNAPSHOT_DIR at SNAPSHOT_HOUR (UTC, 11 by
// default: after the nightly trim-down job) and served at /api/snapshot; each file of it is generated
// from the database when it is asked for, and none is stored (files an older server stored in
// SNAPSHOT_DIR are deleted at startup). Off without SNAPSHOT_DIR.
const snapshotDir = process.env.SNAPSHOT_DIR || undefined;
const literature = new Map(records.map((r) => [`${r.N}/${r.M}/${r.P}`, r]));
const snapshotClosed = (N: number, M: number, P: number) => closedToSubmissions(literature.get(`${N}/${M}/${P}`));
// the spaces' site entries, one file per space, for their open problems
const snapshotSpaceEntries = snapshotSpaces(spaces, store);
const snapshotHour = wholeNumber("SNAPSHOT_HOUR", 11);
if (snapshotDir)
  scheduleSnapshots({
    store,
    dir: snapshotDir,
    closed: snapshotClosed,
    spaces: snapshotSpaceEntries,
    hourUtc: snapshotHour < 24 ? snapshotHour : 11,
    log: (msg) => console.log(msg),
  });

// One log line per submission and one a minute with the counts and verification times, so that
// the load in production can be read from the log.
const delay = new LoopDelay();
const stats = new LoadStats((line) => console.log(line));
setInterval(() => stats.flush(delay.takePeak()), 60_000).unref();

const app = createApp({
  store,
  records,
  adminToken,
  submitKey,
  // 0 never refuses submissions as overload; the end-to-end tests set it, since a test machine
  // under load delays the event loop without the server being overloaded
  limits: { overloadDelayMs: wholeNumber("OVERLOAD_DELAY_MS", OVERLOAD_DELAY_MS) },
  loopDelay: () => delay.ms(),
  stats,
  snapshots: snapshotDir
    ? snapshotSource({ dir: snapshotDir, store, closed: snapshotClosed, spaces: snapshotSpaceEntries })
    : undefined,
  spaces: { index: spaces, store },
  // Behind a proxy the socket address is the proxy's, so a header set by the proxy is used instead.
  // Only set CLIENT_IP_HEADER or TRUST_PROXY when a proxy that sets the header is really in front.
  clientIp: (c) =>
    (clientIpHeader && c.req.header(clientIpHeader)?.trim()) ||
    (trustProxy && c.req.header("x-forwarded-for")?.split(",")[0].trim()) ||
    getConnInfo(c).remote.address ||
    "unknown",
});

// In production the built web app is served by the same process.
const dist = resolve(root, "apps/web/dist");
if (existsSync(dist)) {
  // the spaces' standalone viewers carry their data inline (the sweep viewer is about 4 MB)
  app.use("/spaces/*", compress());
  // The game's space runs share memory with their worker (SharedArrayBuffer), which a page gets only
  // when it is cross-origin isolated, and an isolated page loads its worker's script, and in Safari
  // every module that worker imports, only when they are served with the same embedder policy. This
  // page alone is isolated: it loads nothing from other origins. The built assets all carry the
  // embedder policy, which changes nothing for the other pages that load them.
  app.use("/tighter.html", async (c, next) => {
    c.header("Cross-Origin-Opener-Policy", "same-origin");
    c.header("Cross-Origin-Embedder-Policy", "require-corp");
    await next();
  });
  app.use("/assets/*", async (c, next) => {
    c.header("Cross-Origin-Embedder-Policy", "require-corp");
    await next();
  });
  // The downloads (the volunteer client) are saved, not shown: a link opened in a new tab or in an
  // app's built-in browser, which ignores the link's download attribute, would otherwise display the
  // client's 3 MB of JavaScript as a page.
  app.use("/downloads/*", async (c, next) => {
    c.header("Content-Disposition", "attachment");
    await next();
  });
  app.use("/*", serveStatic({ root: dist }));
}

const server = serve({ fetch: app.fetch, port, hostname }, () => {
  console.log(
    `PolyPack server on http://localhost:${port} (database ${databasePath}, ${records.length} literature records)`,
  );
});

// A host stops the process with a signal at every deploy and restart. Open live-update streams
// would keep it alive until the host kills it, so exit at once; SQLite has committed every write.
for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.on(signal, () => {
    server.close();
    process.exit(0);
  });
}
