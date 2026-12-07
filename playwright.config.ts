import { defineConfig, devices } from "@playwright/test";
const production = process.env.POLYPACK_E2E_PRODUCTION === "1";
// The server is the Rust server (native/server), built beforehand with
// `cargo build --release -p polypack-server` in native/.
//
// Tighter's tests (e2e/tighter*.spec.ts, test-support/groups.mjs) run with the others unless
// POLYPACK_E2E_TIGHTER says otherwise: "skip" leaves them out, "only" runs them alone. CI runs them
// only when a change touches Tighter's files (scripts/tighter-files.mjs).
const tighterMode = process.env.POLYPACK_E2E_TIGHTER ?? "all";
if (!["all", "skip", "only"].includes(tighterMode)) throw new Error(`POLYPACK_E2E_TIGHTER=${tighterMode}: use skip or only`);
const TIGHTER = /[\\/]tighter[^\\/]*\.spec\.ts$/;
const NOT_TIGHTER = /[\\/](?!tighter)[^\\/]*\.spec\.ts$/;
const MOBILE = /mobile/;
/** A project's tests: those its own pattern takes, narrowed by POLYPACK_E2E_TIGHTER. */
const select = (own: { testMatch?: RegExp; testIgnore?: RegExp }) => ({
  ...(own.testMatch ? { testMatch: own.testMatch } : tighterMode === "only" ? { testMatch: TIGHTER } : {}),
  testIgnore: [
    ...(own.testIgnore ? [own.testIgnore] : []),
    ...(tighterMode === "skip" ? [TIGHTER] : tighterMode === "only" ? [NOT_TIGHTER] : []),
  ],
});

// The end-to-end tests run against their own server (in-memory database) and web dev server,
// on ports that do not clash with `npm run dev`.
export default defineConfig({
  testDir: "e2e",
  timeout: 60_000,
  fullyParallel: false,
  workers: 1,
  reporter: [["list"]],
  use: { baseURL: "http://localhost:5174" },
  projects: [
    { name: "desktop", use: { ...devices["Desktop Chrome"] }, ...select({ testIgnore: MOBILE }) },
    { name: "phone", use: { ...devices["Pixel 7"] }, ...select({ testMatch: MOBILE }) },
  ],
  webServer: [
    {
      command: "native/target/release/polypack-server",
      env: {
        PORT: "8788",
        DATABASE_PATH: ":memory:",
        ADMIN_TOKEN: "e2e-token",
        OVERLOAD_DELAY_MS: "0",
      },
      url: "http://localhost:8788/api/health",
      reuseExistingServer: false,
    },
    {
      command: production
        ? "npx vite preview apps/web --port 5174 --strictPort"
        : "npx vite apps/web --port 5174 --strictPort",
      env: { POLYPACK_API: "http://localhost:8788" },
      url: "http://localhost:5174",
      reuseExistingServer: false,
    },
  ],
});
