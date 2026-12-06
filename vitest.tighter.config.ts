import { resolve } from "node:path";
import { defineConfig } from "vitest/config";
import { TIGHTER_ALIASES, TIGHTER_TESTS } from "./test-support/groups.mjs";

// Tighter's unit tests (test-support/groups.mjs), `npm run test:tighter`. One of them starts the
// Rust server: build it first with `cargo build --release -p polypack-server` in native/.
export default defineConfig({
  resolve: {
    alias: TIGHTER_ALIASES.map(({ find, replacement }) => ({ find, replacement: resolve(import.meta.dirname, replacement) })),
  },
  test: {
    include: TIGHTER_TESTS,
    testTimeout: 180000,
  },
});
