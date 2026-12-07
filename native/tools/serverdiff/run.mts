// The differential harness in one command (README.md). The reference's answers are kept in files
// (README.md, "Golden files"): the TypeScript server's, recorded before it was retired.
//
//   node --import tsx native/tools/serverdiff/run.mts --golden native/tools/serverdiff/golden \
//        --out DIR --cand native/target/release/polypack-server
//        replays the golden scenarios against the candidate and compares its transcripts with the
//        golden ones; exits 0 only when nothing differs
//   run.mts --golden DIR --record --ref COMMAND --out DIR [--gzip]
//        writes DIR from the server COMMAND starts (after a reviewed change of behaviour)
//   run.mts --golden DIR --check-scenarios
//        the generators must produce exactly the scenarios in DIR
//   run.mts --out DIR --ref COMMAND --cand COMMAND
//        writes the scenarios, replays each against two servers and compares them
//
//   --only REGEX       scenarios whose name matches; --skip REGEX leaves some out
//   --quick            without the scenarios that wait a minute or more
//   --bulk N           real entries replayed by each bulk scenario (default 1500)
//   --jobs J           scenarios run at once (default 4)
//   --list             prints the inventory of scenarios and stops
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { basename, join, resolve } from "node:path";
import { gunzipSync, gzipSync } from "node:zlib";
import { Comparison, compareTranscripts, describe } from "./lib/compare.mts";
import { RunResult, runScenario } from "./lib/runner.mts";
import type { Scenario } from "./scenarios/dsl.mts";

function args(): Record<string, string | true> {
  const out: Record<string, string | true> = {};
  const a = process.argv.slice(2);
  for (let i = 0; i < a.length; i++) {
    if (!a[i]!.startsWith("--")) throw new Error(`unexpected argument ${a[i]}`);
    const key = a[i]!.slice(2);
    const flag = ["quick", "list", "record", "check-scenarios", "gzip"].includes(key);
    out[key] = flag ? true : (a[++i] ?? "");
  }
  return out;
}

const opt = args();
const golden = typeof opt.golden === "string" && opt.golden ? resolve(opt.golden) : "";
const record = Boolean(opt.record);
const checkScenarios = Boolean(opt["check-scenarios"]);
const outDir = typeof opt.out === "string" ? resolve(opt.out) : "";
if (!outDir && !opt.list && !checkScenarios) {
  console.error("--out DIR is required (a scratch directory; never the repository)");
  process.exit(2);
}
if ((record || checkScenarios) && !golden) {
  console.error("--record and --check-scenarios need --golden DIR");
  process.exit(2);
}
// in golden mode the reference is not run: the committed transcripts stand for it
const ref = typeof opt.ref === "string" ? opt.ref : "";
const cand = typeof opt.cand === "string" ? opt.cand : "";
if (!ref && !opt.list && !checkScenarios && (record || !golden)) {
  console.error(record ? "--record needs --ref COMMAND: the server whose answers are recorded" : "give --golden DIR, or --ref COMMAND");
  process.exit(2);
}
if (!cand && !opt.list && !checkScenarios && !record) {
  console.error("give --cand COMMAND");
  process.exit(2);
}
const bulk = typeof opt.bulk === "string" ? Number(opt.bulk) : 1500;
const jobs = typeof opt.jobs === "string" ? Number(opt.jobs) : 4;
const only = typeof opt.only === "string" ? new RegExp(opt.only) : null;
const skip = typeof opt.skip === "string" ? new RegExp(opt.skip) : null;

/** A scenario of the golden directory: only what the replay needs. */
interface GoldenScenario {
  header: { scenario: string; about?: string };
  steps: { length: number };
  area: string;
  slow: boolean;
  toJsonl(): string;
}
/** Reads a file that may be stored gzipped: `path` or `path.gz`. */
function readStored(path: string): string {
  return existsSync(path) ? readFileSync(path, "utf8") : gunzipSync(readFileSync(`${path}.gz`)).toString("utf8");
}
const storedExists = (path: string) => existsSync(path) || existsSync(`${path}.gz`);
/** The slow scenarios are known only to the generators; the golden files name the one that waits two minutes. */
const SLOW_GOLDEN = new Set(["minute"]);

// The scenarios the golden mode replays are the committed files, read as text; their generators
// (and so the data files and packages they read) are not loaded.
function goldenScenarios(): GoldenScenario[] {
  const dir = join(golden, "scenarios");
  const names = readdirSync(dir)
    .filter((f) => /\.jsonl(\.gz)?$/.test(f))
    .map((f) => f.replace(/\.gz$/, "").replace(/\.jsonl$/, ""));
  const areas = JSON.parse(readStored(join(golden, "areas.json"))) as Record<string, string>;
  return [...new Set(names)].sort().map((name) => {
    const text = readStored(join(dir, `${name}.jsonl`));
    const lines = text.split("\n").filter((l) => l.trim() !== "");
    const header = JSON.parse(lines[0]!) as { scenario: string; about?: string };
    return { header, steps: { length: lines.length - 1 }, area: areas[name] ?? "golden", slow: SLOW_GOLDEN.has(name), toJsonl: () => text };
  });
}
async function generatedScenarios(): Promise<Scenario[]> {
  const { buildScenarios } = await import("./scenarios/index.mts");
  return buildScenarios({ bulk, cacheDir: outDir && !checkScenarios ? join(outDir, "cache") : "" });
}

if (checkScenarios) {
  // The committed scenarios and the generators must agree exactly, or the goldens answer questions
  // that the code no longer asks. The generators are run as CI runs them (default --bulk, no snapshots).
  const made = await generatedScenarios();
  const kept = new Map(goldenScenarios().map((s) => [s.header.scenario, s.toJsonl()]));
  let bad = 0;
  for (const s of made) {
    const text = kept.get(s.header.scenario);
    if (text === undefined) console.log(`MISSING in ${golden}: ${s.header.scenario}`), bad++;
    else if (text !== s.toJsonl()) console.log(`CHANGED ${s.header.scenario}: the generator no longer produces the committed scenario`), bad++;
    kept.delete(s.header.scenario);
  }
  for (const name of kept.keys()) console.log(`STALE in ${golden}: ${name} has no generator`), bad++;
  console.log(bad ? `${bad} scenarios differ from the committed ones` : `${made.length} scenarios identical to the committed ones`);
  process.exit(bad ? 1 : 0);
}

const all: (Scenario | GoldenScenario)[] = golden && !record ? goldenScenarios() : await generatedScenarios();
const chosen = all.filter(
  (s) => (!only || only.test(s.header.scenario)) && (!skip || !skip.test(s.header.scenario)) && !(opt.quick && s.slow),
);

// the inventory
const byArea = new Map<string, { scenarios: number; steps: number }>();
for (const s of chosen) {
  const a = byArea.get(s.area) ?? { scenarios: 0, steps: 0 };
  a.scenarios++;
  a.steps += s.steps.length;
  byArea.set(s.area, a);
}
console.log(`${chosen.length} scenarios, ${chosen.reduce((n, s) => n + s.steps.length, 0)} steps`);
for (const [area, a] of byArea) console.log(`  ${area.padEnd(22)} ${String(a.scenarios).padStart(3)} scenarios ${String(a.steps).padStart(6)} steps`);
if (opt.list) {
  for (const s of chosen) console.log(`${s.header.scenario.padEnd(34)} ${String(s.steps.length).padStart(6)}  ${s.header.about ?? ""}`);
  process.exit(0);
}

mkdirSync(join(outDir, "scenarios"), { recursive: true });
for (const s of chosen) writeFileSync(join(outDir, "scenarios", `${s.header.scenario}.jsonl`), s.toJsonl());

const sideB = "b";
const goldenMode = Boolean(golden) && !record;
// The reference's transcript of a scenario: its own run's, or in golden mode the committed file
// (unpacked into the scratch directory when it is stored gzipped).
function transcript(side: string, name: string): string {
  if (side === "a" && goldenMode) {
    const stored = join(golden, "transcripts", `${name}.transcript.jsonl`);
    if (!storedExists(stored)) throw new Error(`no golden transcript for ${name} in ${golden}/transcripts`);
    const unpacked = join(outDir, "golden-ref", `${name}.transcript.jsonl`);
    mkdirSync(join(outDir, "golden-ref"), { recursive: true });
    writeFileSync(unpacked, readStored(stored));
    return unpacked;
  }
  return join(outDir, side, `${name}.transcript.jsonl`);
}

interface Row {
  scenario: string;
  a?: RunResult;
  b?: RunResult;
  comparison?: Comparison;
  error?: string;
}
const rows: Row[] = [];
let next = 0;
const started = performance.now();
async function worker(): Promise<void> {
  for (;;) {
    const s = chosen[next++];
    if (!s) return;
    const name = s.header.scenario;
    const row: Row = { scenario: name };
    rows.push(row);
    const scenarioFile = join(outDir, "scenarios", `${name}.jsonl`);
    try {
      if (!goldenMode)
        row.a = await runScenario({
          command: ref,
          scenarioFile,
          workDir: join(outDir, "work", "a", name),
          transcriptFile: transcript("a", name),
          extraEnv: {},
        });
      // recording: the server named by --ref is the only one that runs
      if (record) {
        console.log(`recorded ${name.padEnd(34)} ${row.a ? `${(row.a.ms / 1000).toFixed(1)} s` : ""}`);
        continue;
      }
      row.b = await runScenario({
        command: cand,
        scenarioFile,
        workDir: join(outDir, "work", sideB, name),
        transcriptFile: transcript(sideB, name),
        extraEnv: {},
      });
      row.comparison = compareTranscripts(transcript("a", name), transcript(sideB, name));
    } catch (e) {
      row.error = e instanceof Error ? (e.stack ?? e.message) : String(e);
    }
    const c = row.comparison;
    console.log(
      `${row.error ? "ERROR" : c!.differing ? "DIFF " : c!.close ? "close" : "same "} ${name.padEnd(34)} ` +
        (c ? `${String(c.records).padStart(6)} records ${String(c.identical).padStart(6)} identical ${String(c.close).padStart(4)} close ${String(c.differing).padStart(4)} different` : "") +
        `  ${(((row.a?.ms ?? 0) + (row.b?.ms ?? 0)) / 1000).toFixed(1)} s`,
    );
  }
}
await Promise.all(Array.from({ length: Math.max(1, jobs) }, worker));

if (record) {
  // Writes the golden directory from this run: the scenarios exactly as the generators emit them, the
  // transcripts of the server named by --ref, and the area of each scenario for the inventory. A run
  // with an error or a warning is not recorded, since it would freeze a broken reference.
  const failed = rows.filter((r) => r.error || r.a?.warnings.length);
  for (const r of failed) console.log(`NOT RECORDED ${r.scenario}: ${r.error ?? r.a!.warnings[0]!.split("\n")[0]}`);
  if (failed.length) process.exit(1);
  if (!opt.only && !opt.skip && !opt.quick) {
    // a full recording replaces the directory's files, so that no scenario of an earlier recording stays behind
    for (const sub of ["scenarios", "transcripts"])
      if (existsSync(join(golden, sub))) for (const f of readdirSync(join(golden, sub))) rmSync(join(golden, sub, f));
  }
  mkdirSync(join(golden, "scenarios"), { recursive: true });
  mkdirSync(join(golden, "transcripts"), { recursive: true });
  const put = (path: string, text: string) => (opt.gzip ? writeFileSync(`${path}.gz`, gzipSync(text, { level: 9 })) : writeFileSync(path, text));
  const areasFile = join(golden, "areas.json");
  const areas: Record<string, string> = existsSync(areasFile) ? JSON.parse(readStored(areasFile)) : {};
  for (const s of chosen) {
    const name = s.header.scenario;
    // a stale copy in the other form would be read in preference
    for (const stale of [join(golden, "scenarios", `${name}.jsonl`), join(golden, "transcripts", `${name}.transcript.jsonl`)])
      for (const p of [stale, `${stale}.gz`]) if (existsSync(p)) rmSync(p);
    put(join(golden, "scenarios", `${name}.jsonl`), s.toJsonl());
    put(join(golden, "transcripts", `${name}.transcript.jsonl`), readFileSync(transcript("a", name), "utf8"));
    areas[name] = s.area;
  }
  writeFileSync(areasFile, JSON.stringify(Object.fromEntries(Object.entries(areas).sort()), null, 1) + "\n");
  console.log(`\nrecorded ${chosen.length} scenarios into ${golden}`);
  process.exit(0);
}

rows.sort((x, y) => (x.scenario < y.scenario ? -1 : 1));
let bad = 0;
const total = { records: 0, identical: 0, close: 0, differing: 0, closeNumbers: 0, maxRelative: 0 };
console.log("");
for (const r of rows) {
  for (const side of ["a", "b"] as const)
    for (const [k, w] of (r[side]?.warnings ?? []).entries()) {
      if (k < 4) console.log(`warning (${side === "a" ? "reference" : "candidate"}, ${r.scenario}): ${w.split("\n")[0]!.slice(0, 260)}`);
      else if (k === 4) console.log(`warning (${side === "a" ? "reference" : "candidate"}, ${r.scenario}): ... and ${r[side]!.warnings.length - 4} more`);
    }
  if (r.error) {
    bad++;
    console.log(`ERROR ${r.scenario}: ${r.error}`);
    continue;
  }
  const c = r.comparison!;
  total.records += c.records;
  total.identical += c.identical;
  total.close += c.close;
  total.differing += c.differing;
  total.closeNumbers += c.closeNumbers;
  total.maxRelative = Math.max(total.maxRelative, c.maxRelative);
  if (c.differing) {
    bad++;
    console.log(describe(c, 12));
  }
}
console.log(
  `\n${rows.length} scenarios in ${((performance.now() - started) / 1000).toFixed(0)} s: ${rows.length - bad} without a difference, ${bad} with differences or errors.\n` +
    `${total.records} records: ${total.identical} identical, ${total.close} equal up to the last digits of ${total.closeNumbers} numbers ` +
    `(largest relative difference ${total.maxRelative.toExponential(1)}), ${total.differing} different.`,
);
writeFileSync(
  join(outDir, `report-${sideB}.json`),
  JSON.stringify({ ref: goldenMode ? `golden ${basename(golden)}` : ref, cand, total, scenarios: rows.map((r) => ({ scenario: r.scenario, error: r.error ?? null, warningsA: r.a?.warnings ?? [], warningsB: r.b?.warnings ?? [], comparison: r.comparison ? { ...r.comparison, differences: r.comparison.differences.slice(0, 50) } : null })) }, null, 1),
);
process.exit(bad ? 1 : 0);
