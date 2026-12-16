// Checks that a file is a sound PolyPack database, without changing it: SQLite's quick_check, and
// the number of entries. restore.sh runs it before it puts a database in place.
//   node db-check.mjs polypack.sqlite
// Prints {"check":"ok","submissions":n,"space_entries":n} and exits 0, or says what is wrong and
// exits 1.
import { DatabaseSync } from "node:sqlite";

const [path] = process.argv.slice(2);
if (!path) {
  console.error("usage: node db-check.mjs polypack.sqlite");
  process.exit(2);
}
try {
  const db = new DatabaseSync(path, { readOnly: true });
  const one = (sql, ...params) => Object.values(db.prepare(sql).get(...params))[0];
  const count = (table) =>
    one("SELECT COUNT(*) FROM sqlite_master WHERE type = ? AND name = ?", "table", table) > 0
      ? Number(one(`SELECT COUNT(*) FROM "${table}"`))
      : null;
  const report = { check: one("PRAGMA quick_check"), submissions: count("submissions"), space_entries: count("space_entries") };
  db.close();
  console.log(JSON.stringify(report));
  process.exit(report.check === "ok" && report.submissions !== null ? 0 : 1);
} catch (e) {
  console.error(`not a readable database: ${e.message}`);
  process.exit(1);
}
