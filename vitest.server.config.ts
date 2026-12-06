import { defineConfig } from "vitest/config";
import { SERVER_TESTS } from "./test-support/groups.mjs";

// The tests that start the Rust server (test-support/rust-server.ts): build it first with
// `cargo build --release -p polypack-server` in native/, then `npm run test:server`.
export default defineConfig({
  test: {
    include: SERVER_TESTS,
    testTimeout: 180000,
  },
});
