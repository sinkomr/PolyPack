// Bundles a scratch entry with shrink_repair's repair state replaced by the compiled-backend copy.
//   node scratch/native/bundle.mjs <entry.ts> <out.mjs> [inline-wasm-file]
import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { build } from "esbuild";

const here = dirname(fileURLToPath(import.meta.url));
const [entry, outfile, inline] = process.argv.slice(2);
const swap = {
  name: "swap-repair",
  setup(b) {
    b.onResolve({ filter: /^\.\/shrink_repair\/repair$/ }, (args) =>
      args.importer.endsWith("methods/shrink_repair.ts") ? { path: resolve(here, "ts/repair-compiled.ts") } : undefined,
    );
  },
};
await build({
  entryPoints: [resolve(entry)],
  bundle: true,
  platform: "node",
  format: "esm",
  target: "node22",
  outfile: resolve(outfile),
  plugins: [swap],
  define: inline ? { __SR_WASM_BASE64: JSON.stringify(readFileSync(inline).toString("base64")) } : {},
  logLevel: "warning",
});
