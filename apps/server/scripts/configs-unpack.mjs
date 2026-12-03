// The way back from packed configurations: rewrites the configuration of every space entry that is
// packed as the JSON text that servers before 2026-12-02 read, so that such a server can be deployed
// again (see docs/DEPLOY_FLY.md). Plain JavaScript, so that it runs with `node` alone inside the
// deployed image.
//
//   node apps/server/scripts/configs-unpack.mjs [database]           count what is packed; reads only
//   node apps/server/scripts/configs-unpack.mjs [database] --write   unpack, 500 rows per transaction
//
// The database defaults to DATABASE_PATH, then /data/polypack.sqlite. Run it with --write only when
// the older server is the one deployed: the current server packs every new entry, and its migration
// would pack the old ones again. The progress of that migration is cleared here, so a later
// deployment of the current server starts it from the first row.
//
// The packed form is the one of apps/server/src/space-config.ts: a tag (1), the length of the text
// in UTF-8 bytes and their CRC-32, and one zstd frame of those bytes. A value that does not unpack
// to that length, CRC-32 and valid UTF-8 is left as it is and counted as unreadable.
import { existsSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { crc32, zstdDecompressSync } from "node:zlib";

const args = process.argv.slice(2);
const write = args.includes("--write");
const path = args.find((a) => !a.startsWith("--")) ?? process.env.DATABASE_PATH ?? "/data/polypack.sqlite";
if (!existsSync(path)) {
  console.error(`no database at ${path}`);
  process.exit(1);
}

const strictUtf8 = new TextDecoder("utf-8", { fatal: true });

/** The text of a packed value, or null when it is not one. */
function unpack(bytes) {
  if (bytes.length <= 9 || bytes[0] !== 1) return null;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.length);
  const length = view.getUint32(1, true);
  if (length === 0 || length > 1 << 24) return null;
  let text;
  try {
    text = zstdDecompressSync(bytes.subarray(9), { maxOutputLength: length + 1 });
  } catch {
    return null;
  }
  if (text.length !== length || crc32(text) !== view.getUint32(5, true)) return null;
  try {
    return strictUtf8.decode(text);
  } catch {
    return null;
  }
}

const db = new DatabaseSync(path, { readOnly: !write });
// wait for the server's own short transactions rather than fail at once
db.exec("PRAGMA busy_timeout = 30000");
const total = { rows: 0, packed: 0, unpacked: 0, unreadable: 0, bytes_before: 0, bytes_after: 0 };
// typeof() and octet_length() are answered from the row's header, so this reads no configuration
const page = db.prepare(
  `SELECT id, octet_length(config) AS bytes FROM space_entries
   WHERE id > ? AND typeof(config) = 'blob' ORDER BY id LIMIT 500`,
);
const read = db.prepare("SELECT config FROM space_entries WHERE id = ?");
const update = write ? db.prepare("UPDATE space_entries SET config = ? WHERE id = ?") : null;
for (let cursor = 0; ; ) {
  const rows = page.all(cursor);
  if (!rows.length) break;
  if (write) db.exec("BEGIN IMMEDIATE");
  for (const r of rows) {
    cursor = r.id;
    total.rows++;
    total.packed++;
    if (!write) continue;
    const held = read.get(r.id)?.config;
    const text = held instanceof Uint8Array ? unpack(held) : null;
    if (text === null) {
      total.unreadable++;
      continue;
    }
    update.run(text, r.id);
    total.unpacked++;
    total.bytes_before += r.bytes;
    total.bytes_after += Buffer.byteLength(text);
  }
  if (write) db.exec("COMMIT");
}
if (write) db.exec("DELETE FROM meta WHERE key IN ('configs_packed', 'configs_packed_cursor')");
console.log(JSON.stringify(total));
