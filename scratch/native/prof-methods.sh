#!/bin/bash
# Self-time profile of each flat-2D method separately (BUNDLE, TAG and SR_BACKEND optional).
here="$(cd "$(dirname "$0")" && pwd)"
bundle="${BUNDLE:-$here/out/profile.mjs}"
for m in ${METHODS_LIST:-harden shrink_repair asc basin_hopping}; do
  dir="$here/out/prof-$m${TAG:-}-$(date +%s)"
  METHODS=$m SECS=${SECS:-3} CELLS="${CELLS:-4,4,40;6,6,100;0,0,80;7,0,40}" \
    node --cpu-prof --cpu-prof-dir="$dir" "$bundle" >/dev/null
  echo "== $m ${TAG:-}"
  node "$here/topself.mjs" "$dir"/*.cpuprofile ${TOP:-14}
done
