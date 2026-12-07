import { defineConfig } from "vitest/config";

// `npm test` skips the search-quality benchmarks (*.quality.test.ts, minutes of real optimization);
// `npm run test:quality` runs only those, with vitest.quality.config.ts. The backup stream test needs the
// built Rust server, so `npm run test:server` runs it, with vitest.server.config.ts.
export default defineConfig({
  test: {
    include: ["packages/**/test/**/*.test.ts", "apps/**/test/**/*.test.ts", "scripts/test/**/*.test.ts"],
    exclude: ["**/node_modules/**", "**/*.quality.test.ts", "scripts/test/backup-stream.test.ts"],
    testTimeout: 180000,
  },
});
