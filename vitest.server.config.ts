import { defineConfig } from "vitest/config";

// The tests that need the built Rust server (native/target/release/polypack-server): the backup stream
// of its `backup-dump` rebuilt by deploy/fly/backup-rebuild.mjs. Build it first:
// `cargo build --release -p polypack-server` in native/. CI runs this in the `rust` job.
export default defineConfig({
  test: {
    include: ["scripts/test/backup-stream.test.ts"],
    exclude: ["**/node_modules/**"],
    testTimeout: 180000,
  },
});
