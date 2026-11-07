// Compiled backends of the repair objective (c/repair.c, rust/src/lib.rs). The backend is chosen
// by globalThis.__SR_BACKEND or the SR_BACKEND environment variable: js (the TypeScript kernel),
// c-scalar, c-simd, rust (WebAssembly) or native (N-API addon). Bundles that inline the module
// set __SR_WASM_BASE64 instead of reading files.
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { join, resolve } from "node:path";

declare const __SR_WASM_BASE64: string | undefined;

export interface Backend {
  name: string;
  /** Allocates bytes for one state; returns the byte offset and a fresh view of the memory. */
  open(bytes: number): { at: number; buffer: ArrayBuffer };
  evaluate(at: number, gradient: number): number;
  pieceLoss(at: number, i: number, x: number, y: number, t: number, axesAt: number, cutoff: number): number;
  pieceGradient(at: number, i: number, x: number, y: number, t: number, axesAt: number): number;
  /** One pair's depth and derivatives (WebAssembly only), for the per-pair call benchmark. */
  pair?(at: number, xa: number, ya: number, ta: number, ua: number, xb: number, yb: number, tb: number, ub: number): number;
}

const outDir = resolve(process.env.SR_OUT ?? join(process.cwd(), "scratch/native/out"));
const modules = new Map<string, WebAssembly.Module>();

function wasmModule(name: string): WebAssembly.Module {
  let m = modules.get(name);
  if (!m) {
    const bytes =
      typeof __SR_WASM_BASE64 === "string"
        ? Buffer.from(__SR_WASM_BASE64, "base64")
        : readFileSync(join(outDir, `repair-${name}.wasm`));
    m = new WebAssembly.Module(bytes);
    modules.set(name, m);
  }
  return m;
}

function wasmBackend(name: string): Backend {
  const module = wasmModule(name);
  // One instance (one linear memory) per state.
  const instance = new WebAssembly.Instance(module, {
    Math: { cos: Math.cos, sin: Math.sin, atan2: Math.atan2 },
  });
  const e = instance.exports as Record<string, Function> & { memory: WebAssembly.Memory };
  return {
    name,
    open(bytes) {
      const at = e.sr_alloc(bytes) as number;
      if (!at) throw new Error("wasm allocation failed");
      return { at, buffer: e.memory.buffer as ArrayBuffer };
    },
    evaluate: e.sr_evaluate as Backend["evaluate"],
    pieceLoss: e.sr_piece_loss as Backend["pieceLoss"],
    pieceGradient: e.sr_piece_gradient as Backend["pieceGradient"],
    pair: e.sr_pair as Backend["pair"],
  };
}

function nativeBackend(name: string): Backend {
  const addon = createRequire(import.meta.url)(join(outDir, `repair-${name}.node`));
  return {
    name,
    open(bytes) {
      // Offset 16 keeps 0 free as in WebAssembly; addresses are relative to the buffer.
      const buffer = new ArrayBuffer(bytes + 32);
      addon.init(buffer);
      return { at: 16, buffer };
    },
    evaluate: addon.sr_evaluate,
    pieceLoss: addon.sr_piece_loss,
    pieceGradient: addon.sr_piece_gradient,
  };
}

export function backendName(): string {
  return (
    ((globalThis as Record<string, unknown>).__SR_BACKEND as string | undefined) ?? process.env.SR_BACKEND ?? "js"
  );
}

/** A fresh backend for one state, or undefined for the TypeScript kernel. */
export function openBackend(): Backend | undefined {
  const name = backendName();
  if (name === "js") return undefined;
  if (name.startsWith("native")) return nativeBackend(name);
  return wasmBackend(name);
}
