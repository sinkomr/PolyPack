// The files that make up Tighter, so that CI runs Tighter's tests only when a change touches one
// of them (the game is finished and frozen; test-support/groups.mjs).
//
//   node scripts/tighter-files.mjs                    every such file, one per line
//   node scripts/tighter-files.mjs --changed A B      "true" when the change from commit A to B
//                                                     touches one of them (and lists those on
//                                                     stderr), "false" when it touches none
//
// Tighter's files are everything its page is built from (apps/web/tighter.html, its script and
// styles, its worker, and every module they import, in apps/web and in the workspace packages),
// everything its tests import, and the files that build or run those: the package manifests and
// lock file (any change of a library), the Vite, Vitest and Playwright configurations, the test
// groups and stand-ins, CI, and this script. The imports are followed with esbuild, as a bundler
// would; a library from npm is not followed (package-lock.json stands for all of them).
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, relative, resolve } from "node:path";
import { build } from "esbuild";
import { TIGHTER_ALIASES, TIGHTER_SPECS, TIGHTER_TESTS } from "../test-support/groups.mjs";

const ROOT = resolve(import.meta.dirname, "..");
const rel = (p) => relative(ROOT, p).split("\\").join("/");

/** Files matched by one of the groups' patterns (a `*` within one file name). */
function matching(patterns) {
  const out = [];
  for (const pattern of patterns) {
    const dir = dirname(pattern);
    const re = new RegExp(`^${pattern.slice(dir.length + 1).replace(/[.+^${}()|[\]\\]/g, "\\$&").replace(/\*/g, "[^/]*")}$`);
    for (const name of execFileSync("git", ["ls-files", dir], { cwd: ROOT, encoding: "utf8" }).split("\n"))
      if (name && dirname(name) === dir && re.test(name.slice(dir.length + 1))) out.push(name);
  }
  return out;
}

/** The tracked files at a path: the file itself, or every file in the folder. */
function tracked(path) {
  return execFileSync("git", ["ls-files", "--", path], { cwd: ROOT, encoding: "utf8" }).split("\n").filter(Boolean);
}

const FIXED = [
  "apps/web/tighter.html",
  "apps/web/vite.config.ts",
  "apps/web/package.json",
  "package.json",
  "package-lock.json",
  "tsconfig.base.json",
  "vitest.tighter.config.ts",
  "playwright.config.ts",
  "test-support/groups.mjs",
  "test-support/server-rules.ts",
  "test-support/units-migration.ts",
  "test-support/rust-server.ts",
  "native/server/tests/fixtures/client-rules.json",
  "scripts/tighter-files.mjs",
  ".github/workflows/ci.yml",
];

/** The page's own entries: what tighter.html loads from /src (its script and its styles). */
function pageEntries() {
  const html = readFileSync(resolve(ROOT, "apps/web/tighter.html"), "utf8");
  return [...html.matchAll(/(?:src|href)="\/(src\/[^"]+)"/g)].map((m) => `apps/web/${m[1]}`);
}

/**
 * A file named relative to a module, `new URL("./x.ts", import.meta.url)`: a worker the page starts
 * (another entry, whose imports are followed too), or a file or folder a test reads (taken whole).
 */
const BESIDE = /new\s+URL\(\s*["'](\.{1,2}\/[^"']+)["']\s*,\s*import\.meta\.url\s*\)/g;
const MODULE = /\.(ts|mts|js|mjs)$/;

const aliases = new Map(TIGHTER_ALIASES.map(({ find, replacement }) => [find, resolve(ROOT, replacement)]));
const follow = {
  name: "tighter-files",
  setup(b) {
    b.onResolve({ filter: /.*/ }, (args) => {
      if (args.kind === "entry-point") return undefined;
      if (aliases.has(args.path)) return { path: aliases.get(args.path) };
      // node's own modules and libraries from npm (package-lock.json stands for them); the
      // workspace packages (@polypack/*) are followed into packages/
      if (args.path.startsWith("node:")) return { external: true };
      if (/^[@a-z]/i.test(args.path) && !args.path.startsWith("@polypack/")) return { external: true };
      // a path from the site's root (public files, as in CSS url(/...)) is served, not built
      if (args.path.startsWith("/") && !existsSync(args.path)) return { external: true };
      return undefined;
    });
  },
};

async function inputs(entries) {
  const result = await build({
    absWorkingDir: ROOT,
    entryPoints: entries,
    bundle: true,
    write: false,
    metafile: true,
    outdir: "out",
    platform: "neutral",
    format: "esm",
    logLevel: "silent",
    loader: { ".svg": "file", ".png": "file", ".woff2": "file", ".woff": "file", ".json": "json" },
    plugins: [follow],
  });
  return Object.keys(result.metafile.inputs).filter((p) => !p.includes(":"));
}

export async function tighterFiles() {
  const entries = new Set([...pageEntries(), ...matching(TIGHTER_TESTS), ...matching(TIGHTER_SPECS)]);
  const files = new Set();
  // follow the imports, then the workers the files found start, until no new worker turns up
  for (let pending = [...entries]; pending.length > 0; ) {
    for (const f of await inputs(pending)) files.add(f);
    pending = [];
    for (const f of [...files]) {
      if (!MODULE.test(f)) continue;
      for (const m of readFileSync(resolve(ROOT, f), "utf8").matchAll(BESIDE)) {
        const named = rel(resolve(ROOT, dirname(f), m[1]));
        if (MODULE.test(named)) {
          if (!entries.has(named)) {
            entries.add(named);
            pending.push(named);
          }
        } else for (const g of tracked(named)) files.add(g);
      }
    }
  }
  for (const f of FIXED) files.add(f);
  return [...files].sort();
}

const args = process.argv.slice(2);
if (args[0] === "--changed") {
  const [base, head] = args.slice(1);
  if (!base || !head) throw new Error("usage: node scripts/tighter-files.mjs --changed BASE HEAD");
  const ours = new Set(await tighterFiles());
  const changed = execFileSync("git", ["diff", "--name-only", base, head], { cwd: ROOT, encoding: "utf8" })
    .split("\n")
    .filter(Boolean);
  const touched = changed.filter((f) => ours.has(f));
  for (const f of touched) console.error(`touches Tighter: ${f}`);
  console.log(touched.length > 0 ? "true" : "false");
} else if (args.length === 0) {
  for (const f of await tighterFiles()) console.log(f);
} else {
  console.error("usage: node scripts/tighter-files.mjs [--changed BASE HEAD]");
  process.exit(2);
}
