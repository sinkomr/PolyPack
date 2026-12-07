// The groups of tests that `npm test` leaves out, shared by the test configurations, CI and
// scripts/tighter-files.mjs.

/**
 * Tighter's own tests (the game is finished and frozen): its unit tests and its browser tests. CI
 * runs them only when a change touches one of Tighter's files (scripts/tighter-files.mjs);
 * `npm run test:tighter` and `POLYPACK_E2E_TIGHTER=only npm run e2e` run them by hand.
 */
export const TIGHTER_TESTS = ["apps/web/test/tighter-*.test.ts"];
export const TIGHTER_SPECS = ["e2e/tighter*.spec.ts"];

/**
 * Tighter's tests were written against the TypeScript server's modules, by relative path, and are
 * not edited (Tighter is frozen). These names lead them to the same rules in test-support/: the
 * server's rules checked against the Rust server, the units change's fixed factors, and the Rust
 * server itself behind createApp.
 */
export const TIGHTER_ALIASES = [
  { find: "../../server/src/limits", replacement: "test-support/server-rules.ts" },
  { find: "../../server/src/units-migration", replacement: "test-support/units-migration.ts" },
  { find: "../../server/src/app", replacement: "test-support/rust-server.ts" },
  { find: "../../server/src/sqlite-store", replacement: "test-support/rust-server.ts" },
];

/**
 * Tests that start the Rust server (the release build), run with `npm run test:server` after
 * building it: the server's own tests over HTTP (native/server/http-tests, carried over from the
 * retired TypeScript server's tests) and the clients' tests that send it boards.
 */
export const SERVER_TESTS = [
  "native/server/http-tests/**/*.test.ts",
  "apps/web/test/submit-paths.test.ts",
  "packages/solver/test/review.test.ts",
  "scripts/test/backup-stream.test.ts",
];
