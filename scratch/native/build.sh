#!/bin/bash
# Builds the compiled kernels: C -> wasm (scalar and SIMD128), Rust -> wasm, C native addon.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/out"
mkdir -p "$out"
export PATH="/opt/homebrew/opt/lld/bin:$HOME/.cargo/bin:$PATH"

for variant in scalar simd; do
  extra=""
  [ "$variant" = simd ] && extra="-msimd128"
  clang --target=wasm32 -O3 -ffp-contract=off -nostdlib -fno-builtin-fmod $extra \
    -Wl,--no-entry -Wl,--strip-all -Wl,--initial-memory=131072 -Wl,--export=__heap_base \
    -o "$out/repair-c-$variant.wasm" "$here/c/repair.c"
done

# Native addon: N-API glue plus the same kernel, against Node's own headers.
node_include="$(dirname "$(dirname "$(command -v node)")")/include/node"
clang -O3 -ffp-contract=off -shared -fPIC -undefined dynamic_lookup -I"$node_include" \
  -o "$out/repair-native.node" "$here/c/addon.c" "$here/c/repair.c"

# Native addon with the whole-objective evaluation in Fortran (gfortran), the rest in C.
gfortran -O3 -ffp-contract=off -fPIC -c -J "$out" -o "$out/repair-f.o" "$here/fortran/repair.f90"
gfortran_lib="$(dirname "$(gfortran -print-file-name=libgfortran.dylib)")"
clang -O3 -ffp-contract=off -shared -fPIC -undefined dynamic_lookup -DFORTRAN_EVAL -I"$node_include" \
  -o "$out/repair-native-f.node" "$here/c/addon.c" "$here/c/repair.c" "$out/repair-f.o" \
  -L"$gfortran_lib" -lgfortran -Wl,-rpath,"$gfortran_lib"

if [ -d "$here/rust" ]; then
  (cd "$here/rust" && cargo build --release --target wasm32-unknown-unknown -q)
  cp "$here/rust/target/wasm32-unknown-unknown/release/repair_rs.wasm" "$out/repair-rust.wasm"
fi
ls -l "$out"/*.wasm "$out"/*.node
