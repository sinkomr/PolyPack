#!/bin/bash
# End-to-end shrink_repair runs for every backend, one after another (no concurrent load).
here="$(cd "$(dirname "$0")" && pwd)"
node "$here/bundle.mjs" "$here/ts/e2e.ts" "$here/out/e2e.mjs"
for b in ${BACKENDS:-js c-scalar c-simd rust native}; do
  SR_BACKEND=$b SR_OUT="$here/out" node "$here/out/e2e.mjs"
done
