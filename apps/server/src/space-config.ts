import { constants, crc32, zstdCompressSync, zstdDecompressSync } from "node:zlib";
import { frameLength } from "./pieces";

/**
 * How the `config` column of space_entries stores a configuration: the JSON text the server made of
 * it, which the API, the live updates and the snapshot embed as it is. SQLite keeps a BLOB exactly as
 * given, also in a column declared TEXT, so two forms live side by side in the column:
 *  - TEXT, the JSON itself: every entry written before 2026-12-02, and any whose packed form would
 *    not be shorter (a small configuration);
 *  - BLOB, the packed form (written since 2026-12-02, see packConfig): the UTF-8 bytes of the same
 *    text compressed without loss, to about 39 % on 191 entries of every space sampled on 2026-12-02
 *    [CALC] (from 24 % on 4D boundaries to 49 % on tori; 36 % on 3D in 3D, which holds most of the
 *    bytes). Turning the numbers into doubles first gave 32 %, not worth a second encoding of every
 *    space's configuration.
 * Both are read and give back the same text, character for character. Existing rows are packed by
 * scripts/configs-pack.mjs, which also undoes it for a server from before this form (docs/DEPLOY_FLY.md).
 */

/** The packed form: this tag byte, the length of the text in UTF-8 bytes and their CRC-32 (little-endian Uint32s), one zstd frame. */
const PACKED = 1;
/** Bytes of a packed value before its frame. */
const PACKED_HEAD = 9;
/** zstd's own default, as for pieces (pieces.ts). */
const ZSTD_LEVEL = 3;
/** The most a packed value may unpack to, so that a damaged row cannot ask for the memory of the machine. */
const UNPACKED_LIMIT = 1 << 24;

/** A surrogate that is not half of a pair (with the u flag, a pair is one code point and does not match). */
const LONE_SURROGATE = /\p{Surrogate}/u;
const utf8 = new TextEncoder();
const strictUtf8 = new TextDecoder("utf-8", { fatal: true });

/**
 * The value to store for a configuration's JSON text: the packed form when that is shorter, and the
 * text itself when it is not. A text that UTF-8 cannot hold as it is (a lone surrogate, which the
 * server's JSON never has) is stored as text too, so that what is read back is always what was given.
 */
export function packConfig(text: string): string | Uint8Array {
  if (LONE_SURROGATE.test(text)) return text;
  const bytes = utf8.encode(text);
  if (bytes.length === 0 || bytes.length > UNPACKED_LIMIT) return text;
  const frame = zstdCompressSync(bytes, { params: { [constants.ZSTD_c_compressionLevel]: ZSTD_LEVEL } });
  const length = PACKED_HEAD + frame.length;
  if (length >= bytes.length) return text;
  const packed = new Uint8Array(length);
  const view = new DataView(packed.buffer);
  packed[0] = PACKED;
  view.setUint32(1, bytes.length, true);
  view.setUint32(5, crc32(bytes), true);
  packed.set(frame, PACKED_HEAD);
  return packed;
}

/**
 * The text of a packed value. It is read only when it is exactly that: the tag, then one whole zstd
 * frame and nothing else, which unpacks to the length and the CRC-32 written and to valid UTF-8. A
 * value cut short or damaged on disk is refused instead of read as another configuration, by the same
 * rule as packed pieces (pieces.ts: unpackPieces).
 */
export function unpackConfig(bytes: Uint8Array): string {
  const refuse = () => new RangeError(`a stored configuration of ${bytes.length} bytes cannot be unpacked`);
  if (bytes.length <= PACKED_HEAD || bytes[0] !== PACKED) throw refuse();
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.length);
  const length = view.getUint32(1, true);
  if (length === 0 || length > UNPACKED_LIMIT) throw refuse();
  const frame = bytes.subarray(PACKED_HEAD);
  if (frameLength(frame) !== frame.length) throw refuse();
  let text: Uint8Array;
  try {
    // one byte more than expected is allowed out, so that a frame holding more is seen below
    text = zstdDecompressSync(frame, { maxOutputLength: length + 1 });
  } catch {
    throw refuse();
  }
  if (text.length !== length || crc32(text) !== view.getUint32(5, true)) throw refuse();
  try {
    return strictUtf8.decode(text);
  } catch {
    throw refuse();
  }
}

/** The JSON text held by a `config` value in either form. */
export function readConfig(value: unknown): string {
  if (typeof value === "string") return value;
  if (value instanceof Uint8Array) return unpackConfig(value);
  throw new TypeError(`unexpected stored configuration of type ${typeof value}`);
}
