import {
  AtlasResponse,
  AtlasTile,
  Holder,
  HolderPair,
  HolderResponse,
  HolderRow,
  HoldersResponse,
  LeaderboardEntry,
  LeaderboardEvent,
  LiteratureRecord,
  MAX_EVENT_KEYS,
  MAX_PIECES,
  MAX_SIDES,
  ProblemInfo,
  SubmitResponse,
  TOL,
  areaLowerBound,
  flatLowerBound,
  beatsLiterature,
  closedToSubmissions,
  dimensionRank,
  evaluate,
  isShapeCode,
  parseConfig,
  MAX_SOFTWARE_LENGTH,
  parseProvenance,
  problemDimension,
  reachesLiterature,
  strictVerify,
} from "@polypack/geometry";
import { Context, Hono } from "hono";
import { compress } from "hono/compress";
import { streamSSE } from "hono/streaming";
import { SOLVER_METHODS, docsPage } from "./docs";
import {
  MAX_BODY_BYTES,
  MAX_NAME_LENGTH,
  MAX_NOTE_LENGTH,
  MAX_REPORTED_OVERLAPS,
  OVERLOAD_DELAY_MS,
  KEYED_SUBMISSIONS_PER_MINUTE,
  KEYED_VERIFY_MS_PER_MINUTE,
  OVERLOAD_RETRY_S,
  RateLimiter,
  SNAPSHOT_FILES_PER_HOUR,
  SUBMISSIONS_PER_MINUTE,
  SUBMIT_KEY_HEADER,
  SubmitLimits,
  VERIFY_MS_PER_MINUTE,
  addressKey,
  constantTimeEqual,
  readBodyWithin,
  sanitizeText,
} from "./limits";
import { LoadStats } from "./load";
import { NAME_REFUSED, nameFilter } from "./name-filter";
import {
  CONVENTIONS_VERSION,
  UNITS_MISSING_MESSAGE,
  UPGRADE_MESSAGE,
  isOldVolunteer,
  oldClientMayRead,
  planarAffected,
} from "./units-gate";
import type { SnapshotSource } from "./snapshot";
import { registerLeadersRoute } from "./leaders";
import { SpacesOptions, registerSpaceRoutes } from "./spaces";
import { EntryEdit, GET_MANY_LIMIT, ProblemLeader, SpaceLeader, Store, StoredSubmission } from "./store";
import {
  SpaceProblemEntry,
  acceptsSubmissions,
  isSpaceName,
  parseSpaceId,
  problemOf as spaceProblemOf,
} from "@polypack/spaces";

/** Names a submission may give as its `method`: the registered search methods. */
const METHOD_NAMES = SOLVER_METHODS.map(([name]) => name);

export interface AppOptions {
  store: Store;
  records: LiteratureRecord[];
  /** Admin routes are disabled when this is empty. */
  adminToken?: string;
  /**
   * A submission that carries this key in the X-Submit-Key header counts against the key's limits
   * (`perKey`, `keyVerifyMsPerMinute`) instead of its address's; one that carries another key, or any
   * key while this is empty, is refused (401).
   */
  submitKey?: string;
  /** Address used for rate limiting; IPv6 addresses are limited by their /64 (see addressKey). */
  clientIp?: (c: Context) => string;
  /** Called for submissions that beat the literature. */
  log?: (msg: string) => void;
  /**
   * `perIp` submissions per `windowMs` from one address, and `verifyMsPerMinute` milliseconds of
   * verification a minute; `perKey` and `keyVerifyMsPerMinute` the same with the submit key;
   * `overloadDelayMs` is the event-loop delay above which submissions are refused (0: never);
   * `snapshotFilesPerHour` snapshot files from one address.
   */
  limits?: {
    perIp?: number;
    windowMs?: number;
    verifyMsPerMinute?: number;
    perKey?: number;
    keyVerifyMsPerMinute?: number;
    overloadDelayMs?: number;
    snapshotFilesPerHour?: number;
  };
  /** The current event-loop delay in ms (see LoopDelay); without it submissions are never refused as overload. */
  loopDelay?: () => number;
  /** Receives a line per submission and the counts for a line a minute (see LoadStats). */
  stats?: LoadStats;
  /** Problems per step of the first count of /api/holders; HOLDERS_CHUNK by default (tests use fewer). */
  holdersChunk?: number;
  /** Problems per step of an answer of /api/holder; HOLDER_CHUNK by default (tests use fewer). */
  holderChunk?: number;
  /** The time in milliseconds since the epoch, for the age of the answers of /api/holder; `Date.now` by default. */
  clock?: () => number;
  /**
   * Whether a submission to a problem with disk or ball pieces or a circle or ball container must carry
   * `"units": "diameter"` (426 without it). On by default; the gate stays until its sunset date.
   */
  unitsGate?: boolean;
  /** The nightly records snapshot; without it /api/snapshot answers 404. */
  snapshots?: SnapshotSource;
  /**
   * The spaces (surface, curved, sphere, torus, polyhedra): their catalogues and the store of their site
   * entries. Without it the /api/spaces routes answer 404.
   */
  spaces?: SpacesOptions;
}

const CONVENTIONS = {
  version: CONVENTIONS_VERSION,
  units:
    "polygon pieces have side length 1; disk (circle) pieces have diameter 1 (radius 1/2); angles in radians; " +
    'a submission to a problem with disk or ball pieces or a circle or ball container carries "units": "diameter"',
  piece_pose:
    "N-gon vertex k = (x, y) + R (cos(theta + pi/2 + 2 pi k / N), sin(theta + pi/2 + 2 pi k / N)), R = 1 / (2 sin(pi / N)); circles ignore theta",
  container:
    "regular M-gon vertex k = (cx, cy) + s / (2 sin(pi / M)) (cos(phi - pi/2 + pi/M + 2 pi k / M), sin(...)); circle given by centre and size (its diameter)",
  score: "container side length s (polygon) or diameter (circle); smaller is better",
  shapes: `N and M are 0 for a circle or an integer from 3 to ${MAX_SIDES}; P is from 1 to ${MAX_PIECES}`,
  validity: `pieces may touch; two pieces overlap when their separation is below -${TOL}`,
  scoring:
    "the server scores the container at the container_phi sent (0 when it is missing) and does not search for a better orientation: turn the container to its best orientation before submitting",
};

/** Most values of P that one /api/atlas request may cover. */
export const ATLAS_MAX_SPAN = 100;
/** Most bytes of /api/records answers the server keeps in memory. */
export const RECORDS_CACHE_BYTES = 64 * 1024 * 1024;
/** Most pieces one /api/atlas response carries; the rest of the range is reached through `next`. */
export const ATLAS_MAX_PIECES = 6000;
/**
 * Problems whose leaders one step of the first count of /api/holders reads: under a millisecond of
 * work, and some tens on the throttled CPU of the live server. The event loop is let in between steps.
 */
export const HOLDERS_CHUNK = 250;
/** Rows one POST /api/admin/holder-peaks takes at most. */
export const MAX_PEAK_ROWS = 10_000;
/**
 * Problems one step of GET /api/holder reads: a page of the problems that have an entry of the name and the
 * leaders of those problems, a few milliseconds of work, with the event loop let in between steps.
 */
export const HOLDER_CHUNK = GET_MANY_LIMIT;
/** Names whose answers GET /api/holder keeps; the ones asked least recently go first. */
export const HOLDER_CACHE_NAMES = 32;
/**
 * How old an answer of GET /api/holder may be and still be given as it is. A submission does not change it before
 * then, so that a name that submits all day has its answer made once in this long, not for every view.
 */
export const HOLDER_MAX_AGE_MS = 15 * 60_000;

/** What the leader of one problem adds to the counts of its name on /api/holders, and the Dimension its record counts in. */
export interface HolderShare {
  name: string;
  records: number;
  beat_published: number;
  site_bests: number;
  pending: number;
  /** The problem's Dimension (problemDimension). */
  dimension: string;
}

/**
 * What the leader `e` of a polygon problem adds to the counts of its name on /api/holders, given the
 * problem's published record (if any); null when the problem is closed, which counts for no one.
 */
export function holderShare(e: ProblemLeader, lit: LiteratureRecord | undefined): HolderShare | null {
  if (closedToSubmissions(lit)) return null;
  // a share carries no peak: peaks belong to the names, not to one lead
  const share: HolderShare = {
    name: e.name,
    records: 0,
    beat_published: 0,
    site_bests: 1,
    pending: 0,
    dimension: "2-in-2",
  };
  // until a claim is reviewed, the published value it claims to beat is still the record
  if (e.verification === "pending") share.pending = 1;
  else if (!lit || reachesLiterature(e.score, lit)) {
    share.records = 1;
    if (lit && beatsLiterature(e.score, lit)) share.beat_published = 1;
  }
  return share;
}

/**
 * What the leader `l` of a space problem adds to the counts of its name on /api/holders, given the problem as its
 * catalogue has it (problemOf); null when the problem is closed or not of the catalogue, which counts for no one. The
 * entry is the record when it is below the research record or the problem has none (a research record of 0 or less
 * is none), as GET /api/leaders decides who leads; below a research record, it beats the published value.
 */
export function spaceHolderShare(l: SpaceLeader, p: SpaceProblemEntry | null): HolderShare | null {
  if (!p || !acceptsSubmissions(p)) return null;
  const dimension = problemDimension(l.space, l.problem);
  if (dimension === null) return null;
  const cert = p.certified?.score ?? null;
  const published = cert !== null && cert > 0 ? cert : null;
  const record = published === null || l.score < published;
  return {
    name: l.name,
    records: record ? 1 : 0,
    beat_published: record && published !== null ? 1 : 0,
    site_bests: 1,
    pending: 0,
    dimension,
  };
}

/** The records of a row by Dimension, in the order of dimensionRank, as GET /api/holders lists them. */
const orderedDimensions = (dimensions: Record<string, number>): Record<string, number> =>
  Object.fromEntries(Object.entries(dimensions).sort(([a], [b]) => dimensionRank(a) - dimensionRank(b)));

/**
 * Which packing the atlas draws for one P.
 *  - "verified": the best site entry that is not awaiting review, when it is at least as good as
 *    the published value, to the precision the source prints (never finer than 1e-9, so that a
 *    re-derived optimum such as 3.0000000000000004 still counts as matching 3);
 *  - "literature": otherwise the published coordinates;
 *  - "verified" again: a verified entry that is worse than a published value without coordinates
 *    is still the best packing that can be drawn;
 *  - "pending": an entry that claims to beat the published value and has not been reviewed is
 *    drawn only when nothing else can be, and the answer marks it as pending.
 */
export function atlasSource(
  verified: { score: number } | undefined,
  lit: LiteratureRecord | undefined,
  pending?: { score: number },
): "verified" | "literature" | "pending" | null {
  if (verified && (!lit || reachesLiterature(verified.score, lit))) return "verified";
  if (lit?.pieces) return "literature";
  if (verified) return "verified";
  return pending ? "pending" : null;
}

/**
 * The keys of GET /api/events?keys=...: comma-separated "N/M/P" (one problem) or "N/M/*" (every P
 * of a pair), at most MAX_EVENT_KEYS, written back in one form ("04/4/11" is "4/4/11"); an empty
 * list follows nothing. A message when the text is not such a list.
 */
export function parseEventKeys(text: string): string[] | string {
  const keys = new Set<string>();
  for (const part of text === "" ? [] : text.split(",")) {
    const m = /^(\d{1,3})\/(\d{1,3})\/(\d{1,3}|\*)$/.exec(part);
    const N = Number(m?.[1]);
    const M = Number(m?.[2]);
    const P = m?.[3] === "*" ? "*" : Number(m?.[3]);
    if (!isShapeCode(N) || !isShapeCode(M) || (P !== "*" && !(P >= 1 && P <= MAX_PIECES)))
      return `keys must be N/M/P or N/M/*, separated by commas, with N and M 0 or 3 to ${MAX_SIDES} and P 1 to ${MAX_PIECES}; "${part.slice(0, 20)}" is not`;
    keys.add(`${N}/${M}/${P}`);
  }
  if (keys.size > MAX_EVENT_KEYS) return `at most ${MAX_EVENT_KEYS} keys`;
  return [...keys];
}

/** A query value that is a plain decimal integer; anything else (empty, "0x10", "1e2", "1.5") is NaN. */
function decimalInteger(text: string | undefined): number {
  return text !== undefined && /^\d{1,9}$/.test(text) ? Number(text) : NaN;
}

/** The HTTP API. Host-neutral: everything it needs comes in through the options. */
export function createApp(opts: AppOptions): Hono {
  const { store } = opts;
  const unitsGate = opts.unitsGate !== false;
  const app = new Hono();
  // Volunteer clients older than VOLUNTEER_MIN_VERSION are told to update (426) before anything else: 0.2.x read the work
  // lists that are gone, and 0.1.x would read new-unit leaders as old ones and send old-unit packings that pass as valid but
  // poor. The API page, the health check and the snapshot stay open.
  app.use("/api/*", async (c, next) => {
    if (isOldVolunteer(c.req.header("user-agent")) && !oldClientMayRead(c.req.method, c.req.path))
      return c.json(
        { error: UPGRADE_MESSAGE, reasons: [UPGRADE_MESSAGE], conventions_version: CONVENTIONS_VERSION },
        426,
      );
    await next();
  });
  const windowMs = opts.limits?.windowMs ?? 60_000;
  const submitLimits = new SubmitLimits(opts.submitKey, {
    perIp: opts.limits?.perIp ?? SUBMISSIONS_PER_MINUTE,
    windowMs,
    verifyMsPerMinute: opts.limits?.verifyMsPerMinute ?? VERIFY_MS_PER_MINUTE,
    perKey: opts.limits?.perKey ?? KEYED_SUBMISSIONS_PER_MINUTE,
    keyVerifyMsPerMinute: opts.limits?.keyVerifyMsPerMinute ?? KEYED_VERIFY_MS_PER_MINUTE,
  });
  const snapshotLimit = new RateLimiter(opts.limits?.snapshotFilesPerHour ?? SNAPSHOT_FILES_PER_HOUR, 3_600_000);
  const overloadDelayMs = opts.limits?.overloadDelayMs ?? OVERLOAD_DELAY_MS;
  const loopDelay = opts.loopDelay ?? (() => 0);
  const clientIp = opts.clientIp ?? (() => "unknown");
  const log = opts.log ?? ((msg: string) => console.log(msg));

  const literature = new Map<string, LiteratureRecord>();
  for (const r of opts.records) literature.set(`${r.N}/${r.M}/${r.P}`, r);

  /**
   * Closed problems take no submissions and show no site entries: their published optimum stands.
   * Entries stored before a problem was closed stay in the database and keep their share links.
   */
  const closed = (N: number, M: number, P: number) => closedToSubmissions(literature.get(`${N}/${M}/${P}`));

  // Live updates go to the streams that follow the problem, by "N/M/P" or "N/M/*", and to those that
  // follow every problem, so that each change costs a write per interested stream only.
  type Listener = (e: LeaderboardEvent) => void;
  const followAll = new Set<Listener>();
  const followers = new Map<string, Set<Listener>>();
  const follow = (fn: Listener, keys: string[] | null) => {
    if (!keys) return void followAll.add(fn);
    for (const k of keys) {
      const set = followers.get(k);
      if (set) set.add(fn);
      else followers.set(k, new Set([fn]));
    }
  };
  const unfollow = (fn: Listener, keys: string[] | null) => {
    if (!keys) return void followAll.delete(fn);
    for (const k of keys) {
      const set = followers.get(k);
      set?.delete(fn);
      if (set?.size === 0) followers.delete(k);
    }
  };
  const announce = (e: LeaderboardEvent) => {
    for (const fn of followAll) fn(e);
    const one = followers.get(`${e.N}/${e.M}/${e.P}`);
    const pair = followers.get(`${e.N}/${e.M}/*`);
    for (const fn of one ?? []) fn(e);
    for (const fn of pair ?? []) if (!one?.has(fn)) fn(e);
  };

  /** Reads N, M, P from the path; null when out of range. */
  const problemOf = (c: Context): { N: number; M: number; P: number } | null => {
    const N = Number(c.req.param("N"));
    const M = Number(c.req.param("M"));
    const P = Number(c.req.param("P"));
    if (!isShapeCode(N) || !isShapeCode(M) || !Number.isInteger(P) || P < 1 || P > MAX_PIECES) return null;
    return { N, M, P };
  };
  const badProblem = (c: Context) =>
    c.json(
      { error: `N and M must be 0 or an integer from 3 to ${MAX_SIDES}; P an integer from 1 to ${MAX_PIECES}` },
      400,
    );

  app.get("/api", (c) =>
    c.html(
      docsPage({
        atlasMaxSpan: ATLAS_MAX_SPAN,
        atlasMaxPieces: ATLAS_MAX_PIECES,
        holderCacheNames: HOLDER_CACHE_NAMES,
        holderMaxAgeMs: HOLDER_MAX_AGE_MS,
      }),
    ),
  );
  app.get("/api/health", (c) => c.json({ ok: true }));

  app.get("/api/problems/:N/:M/:P", async (c) => {
    const p = problemOf(c);
    if (!p) return badProblem(c);
    const open = !closed(p.N, p.M, p.P);
    const lb = flatLowerBound(p.N, p.M, p.P);
    const body: ProblemInfo = {
      ...p,
      conventions: CONVENTIONS,
      area_bound: areaLowerBound(p.N, p.M, p.P),
      lower_bound: lb.value,
      lower_bound_rule: lb.rule,
      lower_bound_label: lb.label,
      literature: literature.get(`${p.N}/${p.M}/${p.P}`) ?? null,
      site_best: open ? await store.leader(p.N, p.M, p.P) : null,
      accepts_submissions: open,
    };
    return c.json(body);
  });

  app.get("/api/leaderboard/:N/:M/:P", async (c) => {
    const p = problemOf(c);
    if (!p) return badProblem(c);
    const open = !closed(p.N, p.M, p.P);
    const [leader, total] = await Promise.all([open ? store.leader(p.N, p.M, p.P) : null, store.count(p.N, p.M, p.P)]);
    // `entries` is a list for clients written when several rows were shown; it holds the leader only
    return c.json({ ...p, entries: leader ? [leader] : [], total, accepts_submissions: open });
  });

  // The listing of one (N, M) runs a query over every entry of the pair, and SQLite blocks the
  // process while it does, so answers are kept until an entry of that pair changes. A new entry
  // clears its own pair; an administrator's change, rare, clears all. The bytes kept are bounded.
  const recordsCache = new Map<string, string>();
  let recordsCacheBytes = 0;
  const forgetRecords = (key?: string) => {
    if (key === undefined) {
      recordsCache.clear();
      recordsCacheBytes = 0;
      return;
    }
    const old = recordsCache.get(key);
    if (old !== undefined) recordsCacheBytes -= old.length;
    recordsCache.delete(key);
  };
  const keepRecords = (key: string, body: string) => {
    forgetRecords(key);
    // the oldest answers go first
    for (const [k] of recordsCache) {
      if (recordsCacheBytes + body.length <= RECORDS_CACHE_BYTES) break;
      forgetRecords(k);
    }
    if (body.length > RECORDS_CACHE_BYTES) return;
    recordsCache.set(key, body);
    recordsCacheBytes += body.length;
  };

  app.get("/api/records", async (c) => {
    const N = Number(c.req.query("N"));
    const M = Number(c.req.query("M"));
    if (!isShapeCode(N) || !isShapeCode(M)) return c.json({ error: "query parameters N and M are required" }, 400);
    const key = `${N}/${M}`;
    const cached = recordsCache.get(key);
    if (cached !== undefined) return c.body(cached, 200, { "content-type": "application/json" });
    // coordinates are left out of the listing; /api/problems/{N}/{M}/{P} has them
    const lit = opts.records
      .filter((r) => r.N === N && r.M === M)
      .sort((a, b) => a.P - b.P)
      .map(({ pieces, ...rest }) => ({ ...rest, has_coordinates: !!pieces }));
    const site = (await store.bestPerP(N, M)).filter((e) => !closed(N, M, e.P));
    // Where the best entry of a P still awaits review, the best reviewed one is listed as well, so
    // that a page never has to present an unverified claim as the smallest known value.
    const awaiting = new Set(site.filter((e) => e.verification === "pending").map((e) => e.P));
    const site_verified = awaiting.size ? (await store.bestPerP(N, M, true)).filter((e) => awaiting.has(e.P)) : [];
    const body = JSON.stringify({ N, M, literature: lit, site, site_verified });
    keepRecords(key, body);
    return c.body(body, 200, { "content-type": "application/json" });
  });

  // Which pairs of shapes have anything to show: a published value or a listed entry. The records page
  // marks them in its menus and asks on every load, while entries arrive every second, so reading the
  // pairs from the store for each answer scanned every entry again and again, and held the live server
  // for about 53 s. The pairs with a listed entry are kept in memory instead. The first request reads
  // them once with store.pairs() (not at start-up: createApp cannot wait for the store, and the
  // server would open its port late); a new entry adds its pair; only a change that may take the last
  // entry out of a pair makes the next request read them again. See entriesChanged for who calls what.
  const published = new Map<string, number>();
  for (const r of opts.records) published.set(`${r.N}/${r.M}`, (published.get(`${r.N}/${r.M}`) ?? 0) + 1);
  /** The "N/M" of every pair with a listed entry; null before the first request and after a change that may have emptied a pair. */
  let sitePairs: Set<string> | null = null;
  /** The answer for sitePairs, built when asked for and again after the set changes. */
  let pairsBody: string | null = null;
  let pairsReading: Promise<string> | null = null;
  /** Counts the changes that may have emptied a pair, so that a reading one of them overlapped is done again. */
  let pairsShrunk = 0;
  /** While the store is read: the pairs of entries added since it began, which the reading may lack. */
  let pairsAdded: Set<string> | null = null;
  const pairsAnswer = (sites: Set<string>): string => {
    const keys = new Set([...published.keys(), ...sites]);
    const pairs = [...keys]
      .map((k) => k.split("/").map(Number) as [number, number])
      .sort((a, b) => a[0] - b[0] || a[1] - b[1])
      .map(([N, M]) => ({ N, M, published: published.get(`${N}/${M}`) ?? 0, site: sites.has(`${N}/${M}`) }));
    return JSON.stringify({ pairs });
  };
  /** An entry was stored in the pair `key` ("N/M"): the pair has a listed entry from now on. */
  const pairAdded = (key: string) => {
    pairsAdded?.add(key);
    if (sitePairs && !sitePairs.has(key)) {
      sitePairs.add(key);
      pairsBody = null;
    }
  };
  /** An entry was deleted, and with it perhaps the last of its pair: the next request reads the pairs again. */
  const pairsMayHaveShrunk = () => {
    pairsShrunk++;
    sitePairs = null;
    pairsBody = null;
  };
  // With a store that answers asynchronously, requests that arrive during a reading share it.
  const readPairs = (): Promise<string> => {
    pairsReading ??= (async () => {
      for (;;) {
        const shrunk = pairsShrunk;
        const added = (pairsAdded = new Set<string>());
        const sites = new Set((await store.pairs()).map(({ N, M }) => `${N}/${M}`));
        // an entry deleted while this was read may still be in it
        if (shrunk !== pairsShrunk) continue;
        for (const key of added) sites.add(key);
        sitePairs = sites;
        return (pairsBody = pairsAnswer(sites));
      }
    })().finally(() => {
      pairsReading = null;
      pairsAdded = null;
    });
    return pairsReading;
  };

  app.use("/api/records/pairs", compress());
  app.get("/api/records/pairs", async (c) => {
    const body = sitePairs === null ? await readPairs() : (pairsBody ??= pairsAnswer(sitePairs));
    return c.body(body, 200, { "content-type": "application/json" });
  });

  // Who holds how many records: the leader of every open problem, in every Dimension, counted by the exact name it
  // was submitted with. Counting every leader held the live server for about 20 s with 290,000 problems
  // (its CPU is throttled to a sixteenth of a core), and it was done again after every restart and
  // every 15 minutes. So the counts are kept. The first request builds them, HOLDERS_CHUNK problems at
  // a time with the event loop let in between, and from then on each change of an entry moves its
  // problem's share (holderShare) from the old leader to the new one. No request reads the table again.
  //
  // The invariant, whenever no page of the build and no change is in progress (they take turns, see
  // inTurn): the counts are the sum of holderShare over the leaders of the polygon problems up to the cursor
  // `upTo`, in the order of (N, M, P), and over the leaders of all of them once `flatDone`; then, the same with
  // spaceHolderShare over the leaders of the space problems up to `spaceUpTo`, in the order of (space, problem), and
  // over all of them once `done`. So a change to a problem up to its cursor moves its share, the old leader out and
  // the new one in, and a change to a problem beyond it does nothing: the page that gets there reads the problem as
  // it is then. That is why a change during the build is neither lost in the part counted nor counted twice in the
  // part to come. A change of a space entry takes its turn through spaceChange, which the space routes are given.
  //
  // Peaks (Holder.peak) come on top of that. A name that has held a record is never dropped: its row stays at
  // zero when it leads nothing. `peaks` holds the highest `records` known for each name and is never lowered,
  // not even by the reset of an error (noCounts). They are raised only once the counts are done, in the same
  // turn as the change of the leader that raised them, and stored one upsert per raised name
  // (Store.raiseHolderPeaks). The turn that finishes the build loads the stored peaks, lists every name in them,
  // and writes the peaks the counts have raised, so a restart or a rebuild loses no row and no peak.
  interface Problem {
    N: number;
    M: number;
    P: number;
  }
  interface SpaceProblem {
    space: string;
    problem: string;
  }
  interface HolderCounts {
    byName: Map<string, HolderRow>;
    /** The last polygon problem counted, in the order the store lists them; null before the first page. */
    upTo: Problem | null;
    /** True once the last page of polygon problems is counted. */
    flatDone: boolean;
    /** The last space problem counted, in the order the store lists them; null before the first page of them. */
    spaceUpTo: SpaceProblem | null;
    /** True once the last page is counted, of the space problems too. */
    done: boolean;
  }
  const noCounts = (): HolderCounts => ({
    byName: new Map(),
    upTo: null,
    flatDone: false,
    spaceUpTo: null,
    done: false,
  });
  const spaceStore = opts.spaces?.store;
  const spaceIndex = opts.spaces?.index;
  let counts = noCounts();
  /** The most records known for each name that has held one; only ever raised. Valid for the answer once `counts.done`. */
  const peaks = new Map<string, number>();
  /** The answer for `counts` once they are done; null after any change of them. */
  let holdersBody: string | null = null;
  /** The build in progress; requests that arrive during it share it. */
  let building: Promise<void> | null = null;

  // The pages of the build and the changes of entries take turns, one at a time and in the order they
  // began. With a store that answers asynchronously, that is what keeps a page from reading a problem
  // between a change's reading of its leader and the change itself.
  let turn: Promise<unknown> = Promise.resolve();
  const inTurn = <T>(step: () => Promise<T>): Promise<T> => {
    const mine = turn.then(step);
    turn = mine.catch(() => {});
    return mine;
  };

  /** A row with no lead, and the peak `peak`. */
  const zeroRow = (name: string, peak: number): HolderRow => ({
    name,
    records: 0,
    beat_published: 0,
    site_bests: 0,
    pending: 0,
    peak,
    dimensions: {},
  });
  /** Adds (`sign` 1) or takes out (-1) one leader's share. */
  const countShare = (share: HolderShare, sign: 1 | -1) => {
    let h = counts.byName.get(share.name);
    if (!h) counts.byName.set(share.name, (h = zeroRow(share.name, peaks.get(share.name) ?? 0)));
    h.records += sign * share.records;
    h.beat_published += sign * share.beat_published;
    h.site_bests += sign * share.site_bests;
    h.pending += sign * share.pending;
    if (share.records) {
      const left = (h.dimensions[share.dimension] ?? 0) + sign * share.records;
      if (left) h.dimensions[share.dimension] = left;
      else delete h.dimensions[share.dimension];
    }
    // a name that leads no open problem is listed only if it has held a record
    if (h.site_bests === 0 && h.peak === 0) counts.byName.delete(share.name);
  };

  /** Peaks raised in memory that the store has not taken yet, by name. */
  const unsaved = new Map<string, number>();
  /**
   * Persists raised peaks, with any that an earlier failure left unsaved. A failure is logged and does not fail
   * the change that raised them: the peaks stand in memory, and the next raise writes them again.
   */
  const savePeaks = async (rows: { name: string; peak: number }[]): Promise<void> => {
    for (const r of rows) unsaved.set(r.name, Math.max(r.peak, unsaved.get(r.name) ?? 0));
    if (unsaved.size === 0) return;
    const batch = [...unsaved].map(([name, peak]) => ({ name, peak }));
    try {
      await store.raiseHolderPeaks(batch);
      for (const r of batch) if (unsaved.get(r.name) === r.peak) unsaved.delete(r.name);
    } catch (e) {
      log(`[holders] could not store ${batch.length} peak(s): ${e instanceof Error ? e.message : String(e)}`);
    }
  };
  /** Raises the peak of `name` to its records, if they are more; returns the row to store, or null. */
  const raisePeak = (name: string): { name: string; peak: number } | null => {
    const h = counts.byName.get(name);
    if (!h || h.records <= h.peak) return null;
    h.peak = h.records;
    peaks.set(name, h.records);
    return { name, peak: h.records };
  };
  /**
   * Called in the turn that counts the last page: lists every name with a stored (or remembered) peak, at zero
   * if it leads nothing, and sets each peak to the most of the stored one and the records. Raised ones are stored.
   */
  const finishPeaks = async (): Promise<void> => {
    const stored = new Map<string, number>();
    try {
      for (const r of await store.holderPeaks()) stored.set(r.name, r.peak);
    } catch (e) {
      log(`[holders] could not read the stored peaks: ${e instanceof Error ? e.message : String(e)}`);
    }
    for (const [name, peak] of stored) if (peak > (peaks.get(name) ?? 0)) peaks.set(name, peak);
    for (const [name, peak] of peaks) if (!counts.byName.has(name)) counts.byName.set(name, zeroRow(name, peak));
    const raised: { name: string; peak: number }[] = [];
    for (const h of counts.byName.values()) {
      h.peak = Math.max(h.peak, peaks.get(h.name) ?? 0, h.records);
      if (h.peak > 0) peaks.set(h.name, h.peak);
      if (h.peak > (stored.get(h.name) ?? 0)) raised.push({ name: h.name, peak: h.peak });
    }
    holdersBody = null;
    await savePeaks(raised);
  };
  const shareOf = (e: ProblemLeader) => holderShare(e, literature.get(`${e.N}/${e.M}/${e.P}`));
  /** The share of a space problem's leader, with the problem as its catalogue has it. */
  const spaceShareOf = (l: SpaceLeader): HolderShare | null => {
    const cat = isSpaceName(l.space) ? spaceIndex?.[l.space] : undefined;
    if (!cat || !isSpaceName(l.space)) return null;
    const parsed = parseSpaceId(l.space, l.problem);
    return spaceHolderShare(l, typeof parsed === "string" ? null : spaceProblemOf(cat, parsed));
  };

  /** Whether the counts include problem `p` (the build has passed it, or is done): see the invariant. */
  const counted = (p: Problem): boolean =>
    counts.flatDone ||
    (counts.upTo !== null && (p.N - counts.upTo.N || p.M - counts.upTo.M || p.P - counts.upTo.P) <= 0);
  /** The same for a space problem, in the order of (space, problem). */
  const spaceCounted = (s: SpaceProblem): boolean => {
    if (counts.done) return true;
    const at = counts.spaceUpTo;
    if (at === null) return false;
    return s.space < at.space || (s.space === at.space && s.problem <= at.problem);
  };
  /** True when a share leaves the counts as they are: the same name, counted the same way. */
  const sameShare = (out: HolderShare, into: HolderShare) =>
    out.name === into.name &&
    out.records === into.records &&
    out.beat_published === into.beat_published &&
    out.pending === into.pending &&
    out.dimension === into.dimension;

  /**
   * The leader of problem `p` was `old` and is `now` (either may be none): moves its share, if the
   * counts include the problem, and raises the peak of the name that gained, stored before it returns. Only in
   * a turn.
   */
  const leaderMoved = async (p: Problem, old: ProblemLeader | null, now: ProblemLeader | null): Promise<void> => {
    if (!counted(p)) return;
    const out = old && shareOf(old);
    const into = now && shareOf(now);
    if (!out && !into) return;
    await sharesMoved(out, into);
  };
  /** Moves a share from `out` to `into` (either may be none), and raises the peak of the name that gained. Only in a turn. */
  const sharesMoved = async (out: HolderShare | null, into: HolderShare | null): Promise<void> => {
    if (!out && !into) return;
    // the same share (a better score of the same name, say) leaves the counts and the answer as they are
    if (out && into && sameShare(out, into)) return;
    if (out) countShare(out, -1);
    if (into) countShare(into, 1);
    holdersBody = null;
    // before the build is done the stored peaks are not yet merged in: finishPeaks sees the records then
    const raised = into && counts.done ? raisePeak(into.name) : null;
    if (raised) await savePeaks([raised]);
  };

  /**
   * Runs a change of the entries of one space problem in a turn, and moves the problem's share from its leader read
   * before the change to the one read after it. `locate` names the problem (null: none, the change is only run); it
   * runs in the turn, before the change. An error resets the counts, as one of changeEntry does. The space routes
   * call it for every change of an entry: a submission, a removal, an edit.
   */
  const spaceChange = <T>(locate: () => Promise<SpaceProblem | null>, change: () => Promise<T>): Promise<T> =>
    inTurn(async () => {
      // nothing of the spaces is counted yet
      if (!spaceStore || (!counts.done && counts.spaceUpTo === null)) return change();
      try {
        const at = await locate();
        if (!at || !spaceCounted(at)) return await change();
        const old = await spaceStore.spaceLeader(at.space, at.problem);
        const result = await change();
        const now = await spaceStore.spaceLeader(at.space, at.problem);
        await sharesMoved(old && spaceShareOf(old), now && spaceShareOf(now));
        return result;
      } catch (e) {
        // the change may be done and its share not moved: count again from the start
        counts = noCounts();
        holdersBody = null;
        throw e;
      }
    });

  /**
   * Runs an administrator's `change` to the listed entry `id` in a turn, and moves the share of the
   * entry's problem from the leader read before the change to the one read after it. `moves` is false
   * for a change that cannot move a leader or a name (a note, provenance). Whatever the change, the answers of
   * /api/holder are all forgotten once it is made, however it ends.
   */
  const changeEntry = (id: number, moves: boolean, change: () => Promise<boolean>): Promise<boolean> =>
    inTurn(async () => {
      // nothing is counted yet, or nothing counted can change
      if (!moves || (!counts.flatDone && counts.upTo === null)) return change().finally(holderClear);
      try {
        const entry = await store.get(id);
        const p = entry && { N: entry.N, M: entry.M, P: entry.P };
        if (!p || !counted(p)) return await change();
        const [old] = await store.leadersOf([p]);
        const ok = await change();
        if (ok) await leaderMoved(p, old ?? null, (await store.leadersOf([p]))[0] ?? null);
        return ok;
      } catch (e) {
        // the change may be half done, or a leader unread: count again from the start
        counts = noCounts();
        holdersBody = null;
        throw e;
      } finally {
        holderClear();
      }
    });

  // The first request counts every problem: a page of them in a turn, then a turn of the event loop. The polygon
  // problems first, then those of the spaces.
  const holdersChunk = opts.holdersChunk ?? HOLDERS_CHUNK;
  const flatPage = async () => {
    const page = await store.leadersAfter(counts.upTo, holdersChunk);
    for (const e of page) {
      const share = shareOf(e);
      if (share) countShare(share, 1);
    }
    const last = page[page.length - 1];
    if (page.length < holdersChunk || !last) counts.flatDone = true;
    else counts.upTo = { N: last.N, M: last.M, P: last.P };
  };
  const spacePage = async () => {
    const page = spaceStore ? await spaceStore.spaceLeadersAfter(counts.spaceUpTo, holdersChunk) : [];
    for (const l of page) {
      const share = spaceShareOf(l);
      if (share) countShare(share, 1);
    }
    const last = page[page.length - 1];
    if (page.length < holdersChunk || !last) {
      counts.done = true;
      await finishPeaks();
    } else counts.spaceUpTo = { space: last.space, problem: last.problem };
  };
  const buildCounts = (): Promise<void> => {
    building ??= (async () => {
      while (!counts.done) {
        await inTurn(() => (counts.flatDone ? spacePage() : flatPage()));
        if (!counts.done) await new Promise<void>((resolve) => setImmediate(resolve));
      }
    })().finally(() => {
      building = null;
    });
    return building;
  };

  const holdersAnswer = (): string => {
    const list = [...counts.byName.values()]
      .sort(
        (a, b) =>
          b.records - a.records || b.site_bests - a.site_bests || (a.name < b.name ? -1 : a.name > b.name ? 1 : 0),
      )
      .map((h) => ({ ...h, dimensions: orderedDimensions(h.dimensions) }));
    return JSON.stringify({ holders: list } satisfies HoldersResponse);
  };

  /**
   * Called after any entry was added, reviewed, removed or edited; `key` is its "N/M". The pairs with a
   * listed entry (/api/records/pairs) are not told by this: the caller tells them with pairAdded or,
   * where an entry may have left the listing, pairsMayHaveShrunk. Nor are the holders' counts: the
   * caller changes the entry in a turn (inTurn, changeEntry) that moves them.
   */
  const entriesChanged = (key?: string) => {
    forgetRecords(key);
  };

  app.get("/api/holders", async (c) => {
    while (!counts.done) await buildCounts();
    return c.body((holdersBody ??= holdersAnswer()), 200, { "content-type": "application/json" });
  });

  // The page of one name: what it leads, by pair of shapes. The problems with an entry of the name are read a
  // page at a time through submissions_name, and the leaders of that page (leadersOf) say which of them the name
  // leads: "has an entry" is not "leads", since a better or an earlier entry of another name may lead, or a near
  // tie. Each page is a turn, like the pages of the first count of /api/holders, and the event loop is let in
  // between, so that a name with tens of thousands of leads never holds the server for long. A lead is
  // classified by holderShare, as /api/holders does, so the totals are that name's row there.
  //
  // Answers are kept for the HOLDER_CACHE_NAMES names asked most recently, and made at most once at a time per
  // name: a request that arrives while the answer is being made waits for it. A kept answer is given as it is for
  // HOLDER_MAX_AGE_MS, whatever is submitted meanwhile (it says when it was made: `computed_at`), then made again.
  // An administrator's change forgets every answer, those being made included (they are not kept, and no request
  // that comes after the change waits for them), so that a moderation shows at once.
  interface HolderKept {
    body: string;
    /** When the answer was begun, by `clock`. */
    at: number;
  }
  interface HolderRun {
    promise: Promise<string>;
    /** False once an administrator's change came: the answer is given to those waiting, and not kept. */
    keep: boolean;
  }
  const clock = opts.clock ?? Date.now;
  const holderChunk = Math.min(opts.holderChunk ?? HOLDER_CHUNK, GET_MANY_LIMIT);
  /** Least recently asked first. */
  const holderKept = new Map<string, HolderKept>();
  const holderRuns = new Map<string, HolderRun>();

  /** An administrator changed an entry: every answer is out of date, and none that is being made may be kept. */
  const holderClear = () => {
    holderKept.clear();
    for (const run of holderRuns.values()) run.keep = false;
    holderRuns.clear();
  };

  const holderAnswer = async (name: string, run: HolderRun, began: number): Promise<string> => {
    const total: Holder = { name, records: 0, beat_published: 0, site_bests: 0, pending: 0, peak: 0 };
    const byPair = new Map<string, HolderPair>();
    let after: Problem | null = null;
    let done = false;
    while (!done) {
      done = await inTurn(async () => {
        const page = await store.problemsNamed(name, after, holderChunk);
        for (const e of await store.leadersOf(page)) {
          const share = e.name === name ? shareOf(e) : null;
          if (!share) continue;
          const key = `${e.N}/${e.M}`;
          let pair = byPair.get(key);
          if (!pair) byPair.set(key, (pair = { N: e.N, M: e.M, P: [], records: 0, beat_published: 0, pending: 0 }));
          // the page is in order of (N, M, P)
          pair.P.push(e.P);
          for (const part of [pair, total] as const) {
            part.records += share.records;
            part.beat_published += share.beat_published;
            part.pending += share.pending;
          }
          total.site_bests += share.site_bests;
        }
        const last = page[page.length - 1];
        if (page.length < holderChunk || !last) return true;
        after = last;
        return false;
      });
      if (!done) await new Promise<void>((resolve) => setImmediate(resolve));
    }
    // the peak is the name's in the counts, once they are done (0 while unknown)
    if (counts.done) total.peak = Math.max(counts.byName.get(name)?.peak ?? 0, peaks.get(name) ?? 0);
    const pairs = [...byPair.values()].sort((a, b) => b.P.length - a.P.length || a.N - b.N || a.M - b.M);
    const body = JSON.stringify({
      ...total,
      computed_at: new Date(began).toISOString(),
      pairs,
    } satisfies HolderResponse);
    if (run.keep) {
      holderKept.delete(name);
      holderKept.set(name, { body, at: began });
      for (const [oldest] of holderKept) {
        if (holderKept.size <= HOLDER_CACHE_NAMES) break;
        holderKept.delete(oldest);
      }
    }
    return body;
  };

  const holderBody = (name: string): Promise<string> | string => {
    const kept = holderKept.get(name);
    if (kept && clock() - kept.at < HOLDER_MAX_AGE_MS) {
      // asked just now
      holderKept.delete(name);
      holderKept.set(name, kept);
      return kept.body;
    }
    let run = holderRuns.get(name);
    if (!run) {
      const mine: HolderRun = { promise: Promise.resolve(""), keep: true };
      mine.promise = holderAnswer(name, mine, clock()).finally(() => {
        if (holderRuns.get(name) === mine) holderRuns.delete(name);
      });
      holderRuns.set(name, (run = mine));
    }
    return run.promise;
  };

  app.use("/api/holder", compress());
  app.get("/api/holder", async (c) => {
    // the name is free text: it is a query parameter, not a path segment, since it may contain "/"
    const name = c.req.query("name");
    if (!name) return c.json({ error: "query parameter name is required" }, 400);
    if (name.length > MAX_NAME_LENGTH)
      return c.json({ error: `a name has at most ${MAX_NAME_LENGTH} characters` }, 400);
    return c.body(await holderBody(name), 200, { "content-type": "application/json" });
  });

  // The drawings of the records page: for each P in [from, to], the one best packing that can be
  // drawn. Bounded twice: the range by ATLAS_MAX_SPAN and the payload by ATLAS_MAX_PIECES.
  // Coordinates are long, repetitive numbers, so the answer is compressed for clients that accept it.
  app.use("/api/atlas", compress());
  app.get("/api/atlas", async (c) => {
    // strict parsing: Number("") is 0, which would silently mean "circle"
    const N = decimalInteger(c.req.query("N"));
    const M = decimalInteger(c.req.query("M"));
    if (!isShapeCode(N) || !isShapeCode(M)) return c.json({ error: "query parameters N and M are required" }, 400);
    const fromText = c.req.query("from");
    const toText = c.req.query("to");
    const from = fromText === undefined ? 1 : decimalInteger(fromText);
    const to = toText === undefined ? Math.min(from + ATLAS_MAX_SPAN - 1, MAX_PIECES) : decimalInteger(toText);
    if (
      !Number.isInteger(from) ||
      !Number.isInteger(to) ||
      from < 1 ||
      to > MAX_PIECES ||
      from > to ||
      to - from >= ATLAS_MAX_SPAN
    ) {
      return c.json(
        {
          error: `from and to must be integers with 1 <= from <= to <= ${MAX_PIECES}, covering at most ${ATLAS_MAX_SPAN} values of P`,
        },
        400,
      );
    }
    // bestPerP lists only entries that are not rejected; the second call also leaves out pending ones
    type Best = LeaderboardEntry & { P: number };
    // entries of closed problems are never drawn: the published packing is
    const inRange = (list: Best[]) =>
      new Map(list.filter((e) => e.P >= from && e.P <= to && !closed(N, M, e.P)).map((e) => [e.P, e]));
    const best = inRange(await store.bestPerP(N, M));
    const awaiting = [...best.values()].some((e) => e.verification === "pending");
    const verified = awaiting ? inRange(await store.bestPerP(N, M, true)) : best;

    const plan: { P: number; entry?: LeaderboardEntry; lit?: LiteratureRecord }[] = [];
    let next: number | null = null;
    let budget = 0;
    for (let P = from; P <= to; P++) {
      const lit = literature.get(`${N}/${M}/${P}`);
      const top = best.get(P);
      const pending = top?.verification === "pending" ? top : undefined;
      const reviewed = verified.get(P);
      const source = atlasSource(reviewed, lit, pending);
      if (!source) continue;
      const count = source === "literature" ? lit!.pieces!.length : P;
      // the first drawing is always sent, so a request always makes progress
      if (plan.length && budget + count > ATLAS_MAX_PIECES) {
        next = P;
        break;
      }
      budget += count;
      plan.push(source === "literature" ? { P, lit } : { P, entry: source === "verified" ? reviewed : pending, lit });
    }
    const stored = new Map<number, StoredSubmission>();
    for (const s of await store.getMany(plan.flatMap((t) => (t.entry ? [t.entry.id] : [])))) stored.set(s.id, s);

    const tiles: AtlasTile[] = [];
    for (const { P, entry, lit } of plan) {
      const sub = entry ? stored.get(entry.id) : undefined;
      // a submission rejected or deleted between the two queries is never shown
      if (sub && sub.verification !== "rejected" && sub.N === N && sub.M === M && sub.P === P) {
        tiles.push({
          P,
          source: "site",
          score: sub.score,
          pieces: sub.pieces,
          container_phi: sub.container_phi,
          id: sub.id,
          verification: sub.verification,
          found_with: sub.found_with,
        });
      } else if (lit?.pieces) {
        tiles.push({
          P,
          source: "literature",
          score: lit.value,
          pieces: lit.pieces,
          container_phi: lit.container_phi ?? 0,
        });
      }
    }
    const body: AtlasResponse = { N, M, from, to, next, tiles };
    return c.json(body);
  });

  // 404 also for an entry deleted when it was overtaken: only the leader of a problem is kept
  // (see KEEP_PER_PROBLEM)
  app.get("/api/submissions/:id", async (c) => {
    const id = Number(c.req.param("id"));
    const s = Number.isInteger(id) ? await store.get(id) : null;
    if (!s || s.verification === "rejected") return c.json({ error: "no such submission" }, 404);
    const { strict_check: _strict, literature_value: _lit, ...rest } = s;
    return c.json(rest);
  });

  app.post("/api/submit", async (c) => {
    const started = performance.now();
    // what the log line says about this submission, filled in as the body is read
    let problem: string | null = null;
    let verifyMs: number | null = null;
    const answer = (
      body: SubmitResponse,
      status: 200 | 400 | 401 | 409 | 413 | 422 | 426 | 429 | 503,
      retryAfter?: number,
    ) => {
      opts.stats?.submission({ status, ms: performance.now() - started, verifyMs, problem });
      return c.json(body, status, retryAfter === undefined ? {} : { "retry-after": String(retryAfter) });
    };
    const reject = (status: 400 | 401 | 409 | 413 | 422 | 426 | 429 | 503, reasons: string[], retryAfter?: number) =>
      answer(
        {
          valid: false,
          reasons,
          score: null,
          rank: null,
          leader: false,
          leader_score: null,
          id: null,
          container: null,
          pending_verification: false,
          strict_check: null,
        },
        status,
        retryAfter,
      );
    // While the event loop lags, work is queuing: submissions, the costly requests, are refused
    // until it catches up.
    if (overloadDelayMs > 0 && loopDelay() > overloadDelayMs)
      return reject(503, ["the server is busy; try again in a few seconds"], OVERLOAD_RETRY_S);
    const submitter = submitLimits.of(addressKey(clientIp(c)), c.req.header(SUBMIT_KEY_HEADER));
    if (!submitter) return reject(401, ["the submit key is not this server's"]);
    if (!submitter.count.allow(submitter.key))
      return reject(429, [`too many submissions ${submitter.from}; wait a minute`]);
    const wait = submitter.budget.wait(submitter.key);
    if (wait > 0) return reject(429, [`too much verification work ${submitter.from}; wait ${wait} s`], wait);
    if (Number(c.req.header("content-length") ?? 0) > MAX_BODY_BYTES) return reject(413, ["request body too large"]);
    // read no further than the limit: a chunked body has no Content-Length to check first
    const text = await readBodyWithin(c);
    if (text === null) return reject(413, ["request body too large"]);
    let json: unknown;
    try {
      json = JSON.parse(text);
    } catch {
      return reject(400, ["body is not valid JSON"]);
    }
    const parsed = parseConfig(json);
    // how the packing was found is read from the same body, and its errors are reported alongside
    const found =
      typeof json === "object" && json !== null && !Array.isArray(json)
        ? parseProvenance(json as Record<string, unknown>, METHOD_NAMES)
        : null;
    if (!parsed.ok || !found?.ok)
      return reject(400, [...(parsed.ok ? [] : parsed.errors), ...(found && !found.ok ? found.errors : [])]);
    const config = parsed.config;
    const provenance = found.provenance;
    problem = `${config.N}/${config.M}/${config.P}`;
    // Disk pieces and circle containers changed units on 2026-10-27; a body without the confirmation is from a client that
    // may still work in the old ones, which would be scored without error as a valid but poor packing.
    if (unitsGate && planarAffected(config.N, config.M)) {
      const units = (json as Record<string, unknown>).units;
      if (units === undefined) return reject(426, [UNITS_MISSING_MESSAGE]);
      if (units !== "diameter") return reject(400, ['units must be "diameter" (the only unit system of this API)']);
    }
    const lit = literature.get(problem);
    // decided before the packing is looked at: nothing can improve on a proven optimum
    if (closedToSubmissions(lit))
      return reject(409, [`this problem is closed: its optimum ${lit!.display} is proven (${lit!.source_name})`]);
    const name = sanitizeText(config.name ?? "", MAX_NAME_LENGTH);
    if (!name) return reject(400, ["name is required"]);
    if (nameFilter().refuses(name)) return reject(400, [NAME_REFUSED]);

    // The score is always recomputed here: the smallest container at the container_phi sent (0
    // when none was). The server does not search for a better orientation; clients turn their
    // boards before sending (decided 2026-10-21, see CONVENTIONS.scoring). Any container or score
    // fields in the body were already dropped by parseConfig. The time it takes is charged to the
    // address, or to the submit key.
    const verifyStart = performance.now();
    const result = evaluate(config, { maxOverlaps: MAX_REPORTED_OVERLAPS, stopWhenInvalid: true });
    const container = result.valid ? result.container : null;
    const beats = !!container && !!lit && beatsLiterature(container.size, lit);
    const strict = container && beats ? strictVerify(config.N, config.pieces, container) : null;
    verifyMs = performance.now() - verifyStart;
    submitter.budget.charge(submitter.key, verifyMs);
    if (!container) return reject(422, result.reasons);
    const score = container.size;

    // the insert, the leader and rank it gives, and the prune, in one transaction
    const problemKey = { N: config.N, M: config.M, P: config.P };
    const { id, before, leader, position, kept } = await inTurn(async () => {
      const stored = await store.submit({
        ...problemKey,
        score,
        name,
        agent_note: sanitizeText(config.agent_note ?? "", MAX_NOTE_LENGTH),
        ...provenance,
        software: provenance.software === null ? null : sanitizeText(provenance.software, MAX_SOFTWARE_LENGTH) || null,
        pieces: config.pieces,
        container_phi: container.phi,
        created_at: new Date().toISOString(),
        verification: beats ? "pending" : "none",
        literature_value: beats ? lit!.value : null,
        strict_check: strict,
      });
      // The holders' counts move from the leader before to the leader after, as the transaction read
      // them (a prune does not change the leader). That leader is the entry's, or an earlier one.
      const asLeader = (e: LeaderboardEntry | null): ProblemLeader | null =>
        e && { ...problemKey, id: e.id, name: e.name, score: e.score, verification: e.verification };
      await leaderMoved(problemKey, asLeader(stored.before), asLeader(stored.leader));
      return stored;
    });
    // The leader is the earliest entry among the equally good ones, so an entry that only ties the
    // smallest score is not rank 1 although nothing is strictly ahead of it.
    const leads = leader?.id === id;
    const rank = leads ? 1 : Math.max(2, position);
    // A problem keeps only its leader (and, behind a pending leader, the record it displaced): the
    // entry may already have been deleted (`kept` is false). After the insert and the prune, so that
    // no answer computed in between is kept:
    const pair = `${config.N}/${config.M}`;
    entriesChanged(pair);
    // the pair has a listed entry now; if the prune deleted this one at once, the leader that stays is in the same pair
    pairAdded(pair);
    if (beats) {
      log(
        `[review] submission ${id} by "${name}" for N=${config.N} M=${config.M} P=${config.P}: ` +
          `score ${score} is below the published ${lit!.value} (${lit!.status}); ` +
          `shrink test ${strict!.ok ? "passed" : "FAILED"}, certified ${strict!.certifiedSize}`,
      );
    }
    // Viewers hear of a change of leader only. That is nearly always this entry; in a chain of
    // near ties it can be an earlier one that the new smallest score brought within the tolerance.
    if (leader && leader.id !== before?.id) {
      const event: LeaderboardEvent = {
        N: config.N,
        M: config.M,
        P: config.P,
        id: leader.id,
        score: leader.score,
        rank: 1,
        name: leader.name,
      };
      opts.stats?.leaderChanged();
      announce(event);
    }
    const body: SubmitResponse = {
      valid: true,
      reasons: [],
      score,
      rank,
      leader: leads,
      leader_score: leader?.score ?? null,
      id: kept ? id : null,
      container,
      pending_verification: beats,
      strict_check: strict,
    };
    return answer(body, 200);
  });

  // Live updates: one "leaderboard" event whenever a problem the stream follows gets a new leader.
  // `keys` lists the problems; without it the stream follows every problem. A client that follows
  // other problems opens a new stream; an EventSource that reconnects asks for the same keys.
  app.get("/api/events", (c) => {
    const text = c.req.query("keys");
    const keys = text === undefined ? null : parseEventKeys(text);
    if (typeof keys === "string") return c.json({ error: keys }, 400);
    return streamSSE(c, async (stream) => {
      const queue: LeaderboardEvent[] = [];
      let wake: (() => void) | null = null;
      const listener = (e: LeaderboardEvent) => {
        queue.push(e);
        wake?.();
      };
      follow(listener, keys);
      opts.stats?.stream(1, keys);
      let open = true;
      const close = () => {
        if (!open) return;
        open = false;
        unfollow(listener, keys);
        opts.stats?.stream(-1, keys);
      };
      stream.onAbort(() => {
        close();
        wake?.();
      });
      try {
        await stream.writeSSE({ event: "hello", data: JSON.stringify(keys ? { keys } : { all: true }) });
        while (!stream.aborted) {
          while (queue.length) await stream.writeSSE({ event: "leaderboard", data: JSON.stringify(queue.shift()) });
          // wake on the next event, or after 20 s to send a keep-alive comment
          await new Promise<void>((resolve) => {
            const timer = setTimeout(resolve, 20_000);
            wake = () => {
              clearTimeout(timer);
              resolve();
            };
          });
          wake = null;
          if (!queue.length && !stream.aborted) await stream.writeSSE({ event: "ping", data: "{}" });
        }
      } finally {
        // also when a write fails on a connection that is gone
        close();
      }
    });
  });

  const admin = (c: Context): Response | null => {
    if (!opts.adminToken) return c.json({ error: "admin access is not configured" }, 503);
    const given = (c.req.header("authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!constantTimeEqual(given, opts.adminToken)) return c.json({ error: "unauthorized" }, 401);
    return null;
  };

  app.get("/api/admin/pending", async (c) => admin(c) ?? c.json({ pending: await store.pending() }));

  app.post("/api/admin/review", async (c) => {
    const denied = admin(c);
    if (denied) return denied;
    const body = (await c.req.json().catch(() => null)) as { id?: unknown; decision?: unknown } | null;
    if (!body || !Number.isInteger(body.id) || (body.decision !== "confirmed" && body.decision !== "rejected")) {
      return c.json({ error: 'body must be {"id": number, "decision": "confirmed" | "rejected"}' }, 400);
    }
    const id = body.id as number;
    const decision = body.decision;
    // a confirmed claim becomes a record and a rejected one is deleted: the problem's leader may change
    const ok = await changeEntry(id, true, () => store.review(id, decision));
    if (ok) entriesChanged();
    // a confirmed entry stays listed; a rejected one is deleted, and its pair may have no entry left
    if (ok && body.decision === "rejected") pairsMayHaveShrunk();
    if (ok) log(`[review] submission ${body.id} marked ${body.decision}`);
    return ok ? c.json({ ok: true }) : c.json({ error: "no such pending submission" }, 404);
  });

  // Moderation: unlike a review, this applies to any listed entry, not only to those awaiting one.
  app.post("/api/admin/remove", async (c) => {
    const denied = admin(c);
    if (denied) return denied;
    const body = (await c.req.json().catch(() => null)) as { id?: unknown } | null;
    if (!body || !Number.isInteger(body.id)) return c.json({ error: 'body must be {"id": number}' }, 400);
    const id = body.id as number;
    const ok = await changeEntry(id, true, () => store.remove(id));
    if (ok) entriesChanged();
    if (ok) pairsMayHaveShrunk();
    if (ok) log(`[review] submission ${body.id} removed`);
    return ok ? c.json({ ok: true }) : c.json({ error: "no such listed submission" }, 404);
  });

  // Corrects an entry's name, note or provenance; the packing and its score never change.
  app.post("/api/admin/edit", async (c) => {
    const denied = admin(c);
    if (denied) return denied;
    const body = (await c.req.json().catch(() => null)) as Record<string, unknown> | null;
    if (!body || !Number.isInteger(body.id)) return c.json({ error: "body must be an object with a numeric id" }, 400);
    const errors: string[] = [];
    const changes: EntryEdit = {};
    if (body.name !== undefined) {
      const name = typeof body.name === "string" ? sanitizeText(body.name, MAX_NAME_LENGTH) : "";
      if (!name) errors.push("name must be a non-empty string");
      else changes.name = name;
    }
    if (body.agent_note !== undefined) {
      if (typeof body.agent_note !== "string") errors.push("agent_note must be a string");
      else changes.agent_note = sanitizeText(body.agent_note, MAX_NOTE_LENGTH);
    }
    const touched = ["found_with", "method", "method_params", "seed", "budget", "software"].some((k) => k in body);
    if (touched) {
      // all six are replaced together, so found_with must be given rather than default to "hand"
      if (body.found_with === undefined) errors.push("found_with is required when provenance is changed");
      else {
        const parsed = parseProvenance(body, METHOD_NAMES);
        if (!parsed.ok) errors.push(...parsed.errors);
        else
          changes.provenance = {
            ...parsed.provenance,
            software:
              parsed.provenance.software === null
                ? null
                : sanitizeText(parsed.provenance.software, MAX_SOFTWARE_LENGTH) || null,
          };
      }
    }
    if (errors.length) return c.json({ error: errors.join("; ") }, 400);
    const id = body.id as number;
    // only a new name can change the holders' counts: the entry stays the problem's leader, or not
    const ok = await changeEntry(id, changes.name !== undefined, () => store.edit(id, changes));
    // name, note and provenance only: the entry stays in its pair, so the pairs are not touched
    if (ok) entriesChanged();
    if (ok) log(`[review] submission ${body.id} edited: ${Object.keys(changes).join(", ") || "nothing"}`);
    return ok ? c.json({ ok: true }) : c.json({ error: "no such listed submission" }, 404);
  });

  // Peaks known from before they were counted (lists of holders saved earlier): raises each name's peak, never
  // lowers one, and lists a name that leads nothing at zero. Names are taken as given, so they must already be
  // in the form a submission stores.
  app.post("/api/admin/holder-peaks", async (c) => {
    const denied = admin(c);
    if (denied) return denied;
    const body = (await c.req.json().catch(() => null)) as { peaks?: unknown } | null;
    const rows = body && Array.isArray(body.peaks) ? (body.peaks as { name?: unknown; peak?: unknown }[]) : null;
    if (!rows || rows.length === 0 || rows.length > MAX_PEAK_ROWS)
      return c.json(
        { error: `body must be {"peaks": [{"name": string, "peak": number}, ...]} with 1 to ${MAX_PEAK_ROWS} rows` },
        400,
      );
    const given = new Map<string, number>();
    for (const r of rows) {
      const name = typeof r?.name === "string" ? r.name : "";
      if (!name || sanitizeText(name, MAX_NAME_LENGTH) !== name || !Number.isInteger(r.peak) || (r.peak as number) < 1)
        return c.json({ error: `bad row ${JSON.stringify(r)}: a name as stored and a positive integer peak` }, 400);
      given.set(name, Math.max(r.peak as number, given.get(name) ?? 0));
    }
    const raised = await inTurn(async () => {
      const up = [...given].filter(([name, peak]) => peak > (peaks.get(name) ?? 0));
      // stored first: a failure leaves memory as it was, and the request fails
      await store.raiseHolderPeaks(up.map(([name, peak]) => ({ name, peak })));
      for (const [name, peak] of up) {
        peaks.set(name, peak);
        // before the counts are done, finishPeaks lists the name from `peaks`
        if (!counts.done) continue;
        const h = counts.byName.get(name);
        if (h) h.peak = Math.max(h.peak, peak);
        else counts.byName.set(name, zeroRow(name, peak));
      }
      if (up.length) holdersBody = null;
      return up.length;
    });
    log(`[holders] ${raised} of ${given.size} peak(s) raised by an administrator`);
    return c.json({ ok: true, raised });
  });

  // The records snapshot (snapshot.ts): the manifest, built every night, then each file of it, generated from the
  // database when it is asked for: one gzipped file per shape pair or space.
  app.get("/api/snapshot", (c) => {
    const manifest = opts.snapshots?.manifest() ?? null;
    if (!manifest)
      return c.json(
        { error: opts.snapshots ? "no snapshot has been built yet" : "this server builds no snapshots" },
        404,
      );
    c.header("cache-control", "no-cache");
    return c.json(manifest);
  });
  app.get("/api/snapshot/:file", async (c) => {
    const name = c.req.param("file");
    const snapshots = opts.snapshots;
    if (!snapshots?.has(name)) return c.json({ error: "no such snapshot file" }, 404);
    const headers = {
      "content-type": "application/gzip",
      "content-disposition": `attachment; filename="${name}"`,
      "cache-control": "public, max-age=300",
    };
    // A HEAD request runs this handler too and drops the body; the file is generated for GET only.
    if (c.req.method === "HEAD") return c.body(null, 200, headers);
    if (!snapshotLimit.allow(addressKey(clientIp(c)))) {
      c.header("retry-after", "60");
      return c.json({ error: "too many snapshot files from this address; try again later" }, 429);
    }
    const file = await snapshots.generate(name);
    if (!file) return c.json({ error: "no such snapshot file" }, 404);
    // a view of the generated bytes, not a copy of them
    const bytes = new Uint8Array(file.body.buffer as ArrayBuffer, file.body.byteOffset, file.body.length);
    return c.body(bytes, 200, {
      ...headers,
      "content-length": String(file.body.length),
      // the fingerprint of the leaders written, which can be newer than the manifest's
      etag: `W/"${file.fingerprint}"`,
      "x-snapshot-fingerprint": file.fingerprint,
      "x-snapshot-records": String(file.records),
    });
  });

  // The spaces share the submission limits of /api/submit: one count and one verification budget per address
  // (or for the submit key).
  if (opts.spaces)
    registerSpaceRoutes(app, {
      spaces: opts.spaces,
      submitLimits,
      overloaded: () => overloadDelayMs > 0 && loopDelay() > overloadDelayMs,
      clientIp,
      log,
      stats: opts.stats,
      admin,
      unitsGate,
      spaceChange,
    });

  // Who leads, for many problems at once (Tighter's rent checks); after the spaces, whose catalogues it reads.
  registerLeadersRoute(app, { store, spaceStore: opts.spaces?.store, spaces: opts.spaces?.index, closed });

  app.all("/api/*", (c) => c.json({ error: "not found" }, 404));

  return app;
}
