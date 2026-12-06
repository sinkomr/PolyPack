import { defineConfig } from "vitest/config";
import { SERVER_TESTS, TIGHTER_TESTS } from "./test-support/groups.mjs";

// `npm test` skips the search-quality benchmarks (*.quality.test.ts, minutes of real optimization),
// which `npm run test:quality` runs (vitest.quality.config.ts); the tests that start the Rust server,
// which `npm run test:server` runs once it is built (vitest.server.config.ts); and Tighter's tests,
// which `npm run test:tighter` runs (vitest.tighter.config.ts; test-support/groups.mjs says why).
export default defineConfig({
  test: {
    include: [
      "packages/**/test/**/*.test.ts",
      "apps/**/test/**/*.test.ts",
      "scripts/test/**/*.test.ts",
      "test-support/**/*.test.ts",
    ],
    exclude: ["**/node_modules/**", "**/*.quality.test.ts", ...SERVER_TESTS, ...TIGHTER_TESTS],
    testTimeout: 180000,
  },
});
