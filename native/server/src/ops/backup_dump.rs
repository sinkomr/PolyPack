//! `polypack-server backup-dump` (it replaces deploy/fly/backup-dump.cjs, now removed): streams a
//! copy of a SQLite database to stdout, gzipped, without writing anything to disk and without
//! holding a long read. deploy/fly/backup-to-mac.sh runs it on the server over `fly ssh`, and
//! deploy/fly/backup-rebuild.mjs turns the stream back into a database on the Mac.
//!
//! A read transaction keeps SQLite's write-ahead log from being emptied for as long as it lasts, so
//! one read of the whole database lets the log grow by everything the server writes meanwhile.
//! Here no read lasts longer than one chunk:
//!   1. The tables whose ids are never reused (AUTOINCREMENT: the entries) are read in rowid order,
//!      a chunk of rows per read, with the server writing in between.
//!   2. One last read transaction takes, for each of those tables, the rows added since its last
//!      chunk and the rowids it holds now, and every other table whole.
//! The rebuild drops the rows that step 1 read and that were deleted before step 2. What it leaves
//! is the database as it was at step 2, with one exception: a row of a chunked table that was
//! changed in place (not replaced) after its chunk was read is as it was when read. The server
//! replaces entries and counts in the other tables; only a moderator's edit, a verification
//! decision or a start-up migration changes an entry in place.
//!
//! Why that is exact: an AUTOINCREMENT rowid is larger than every earlier one, so a row added
//! after a chunk was read lies beyond that chunk and is read later, and a row present at step 2
//! was either read by an earlier chunk or lies beyond the last one.
//!
//! The stream is newline-delimited JSON, in this order:
//!   {"format":"polypack-dump","version":2,"created_at":...,"schema":[...]}   the sqlite_master entries
//!   {"table":name,"columns":[...]}, then one JSON array per row             a table may come twice
//!   {"present":name,"rowids":[...]}                                         step 2, in several lines
//!   {"sequence":[[table, seq], ...]}                                        AUTOINCREMENT counters
//!   {"end":true,"as_of":...,"rows":{table: count, ...}}                      absent if the stream broke
//!
//! Values must come back exactly as stored, so plain JSON numbers mean integers. Reals that JSON
//! would blur are wrapped in {"$r": ...}: integral ones (1.0 vs 1), -0 and the infinities. Integers
//! outside +-(2^53 - 1) become {"$i": "..."} and BLOBs {"$b": base64}. Numbers are written as
//! JavaScript writes them, so the stream is byte for byte the one the script wrote.
//!
//! Settings: POLYPACK_DB (default /data/polypack.sqlite), POLYPACK_DUMP_LEVEL (gzip level 0-9,
//! default 1, so that compression costs the shared CPU little) and POLYPACK_DUMP_CHUNK (rows per
//! read, default 1000). For tests only, POLYPACK_DUMP_HANDSHAKE=1 makes the dump write
//! "chunk <table>" to stderr after each chunk and wait for a line on stdin, so that a test can
//! write to the database between two chunks, outside any read.

use std::collections::{HashMap, HashSet};
use std::io::{BufRead, Write};

use flate2::write::GzEncoder;
use flate2::Compression;
use rusqlite::types::ValueRef;
use rusqlite::{params, Connection, Statement};

use super::{fail, js_number, open, Outcome};

/// Rowids per {"present"} line.
const PRESENT_PER_LINE: usize = 10000;
/// Lines go to the compressor 64 KiB at a time.
const FLUSH_AT: usize = 65536;
/// 2^53 - 1, the largest integer a JSON reader that uses doubles holds exactly.
const MAX_SAFE: i64 = 9007199254740991;

/// What a dump read and how: the row counts of step 2, the chunks of step 1, and the seconds the
/// last read transaction was open.
pub struct Report {
    pub rows: Vec<(String, u64)>,
    pub chunks: u64,
    pub last_read_s: f64,
}

/// A line's text as JSON, a string quoted as JSON.stringify quotes it.
fn quoted(s: &str) -> String {
    serde_json::to_string(s).expect("a string is written")
}

fn base64(bytes: &[u8]) -> String {
    const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for group in bytes.chunks(3) {
        let n = (group[0] as u32) << 16 | (*group.get(1).unwrap_or(&0) as u32) << 8 | *group.get(2).unwrap_or(&0) as u32;
        for i in 0..4 {
            if i <= group.len() {
                out.push(ALPHABET[(n >> (18 - 6 * i) & 63) as usize] as char);
            } else {
                out.push('=');
            }
        }
    }
    out
}

/// enc() of the script: the JSON text of one stored value.
fn enc(out: &mut String, v: ValueRef<'_>) {
    match v {
        ValueRef::Null => out.push_str("null"),
        ValueRef::Integer(i) => {
            if i.unsigned_abs() <= MAX_SAFE as u64 {
                out.push_str(&i.to_string());
            } else {
                out.push_str(&format!("{{\"$i\":\"{i}\"}}"));
            }
        }
        ValueRef::Real(x) => {
            if !x.is_finite() {
                out.push_str(&format!("{{\"$r\":\"{}\"}}", js_number(x)));
            } else if x == 0.0 && x.is_sign_negative() {
                out.push_str("{\"$r\":\"-0\"}");
            } else if x.fract() == 0.0 {
                out.push_str(&format!("{{\"$r\":{}}}", js_number(x)));
            } else {
                out.push_str(&js_number(x));
            }
        }
        // node:sqlite hands text over as a JavaScript string; bytes that are not UTF-8 become U+FFFD
        ValueRef::Text(t) => out.push_str(&quoted(&String::from_utf8_lossy(t))),
        ValueRef::Blob(b) => {
            out.push_str("{\"$b\":\"");
            out.push_str(&base64(b));
            out.push_str("\"}");
        }
    }
}

fn quote_name(name: &str) -> String {
    format!("\"{}\"", name.replace('"', "\"\""))
}

/// The lines of the stream, handed to the compressor in blocks.
struct Lines<W: Write> {
    text: String,
    gz: GzEncoder<W>,
}

impl<W: Write> Lines<W> {
    fn flush(&mut self) -> Result<(), String> {
        if !self.text.is_empty() {
            self.gz.write_all(self.text.as_bytes()).map_err(fail)?;
            self.text.clear();
        }
        Ok(())
    }

    /// A row's line, built by `f` into the buffer, which may fail reading the row.
    fn put_row(&mut self, f: impl FnOnce(&mut String) -> rusqlite::Result<()>) -> Result<(), String> {
        let mark = self.text.len();
        if let Err(e) = f(&mut self.text) {
            self.text.truncate(mark);
            return Err(fail(e));
        }
        self.text.push('\n');
        if self.text.len() >= FLUSH_AT {
            self.flush()?;
        }
        Ok(())
    }

    /// The line, as built by `f` into the buffer, and its newline.
    fn put(&mut self, f: impl FnOnce(&mut String)) -> Result<(), String> {
        f(&mut self.text);
        self.text.push('\n');
        if self.text.len() >= FLUSH_AT {
            self.flush()?;
        }
        Ok(())
    }
}

#[derive(PartialEq)]
struct SchemaEntry {
    kind: String,
    name: String,
    tbl_name: String,
    sql: String,
}

fn read_schema(db: &Connection) -> Result<Vec<SchemaEntry>, String> {
    let mut s = db
        .prepare("SELECT type, name, tbl_name, sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'")
        .map_err(fail)?;
    let rows = s
        .query_map([], |r| Ok(SchemaEntry { kind: r.get(0)?, name: r.get(1)?, tbl_name: r.get(2)?, sql: r.get(3)? }))
        .map_err(fail)?;
    rows.collect::<Result<_, _>>().map_err(fail)
}

fn read_sequence(db: &Connection) -> Result<Vec<(String, i64)>, String> {
    let has: bool = db
        .query_row("SELECT 1 FROM sqlite_master WHERE name = 'sqlite_sequence'", [], |_| Ok(()))
        .map(|_| true)
        .or_else(|e| if e == rusqlite::Error::QueryReturnedNoRows { Ok(false) } else { Err(e) })
        .map_err(fail)?;
    if !has {
        return Ok(Vec::new());
    }
    let mut s = db.prepare("SELECT name, seq FROM sqlite_sequence").map_err(fail)?;
    let rows = s.query_map([], |r| Ok((r.get(0)?, r.get(1)?))).map_err(fail)?;
    rows.collect::<Result<_, _>>().map_err(fail)
}

fn columns_of(db: &Connection, name: &str) -> Result<Vec<String>, String> {
    let mut s = db.prepare(&format!("PRAGMA table_info({})", quote_name(name))).map_err(fail)?;
    let rows = s.query_map([], |r| r.get::<_, String>(1)).map_err(fail)?;
    rows.collect::<Result<_, _>>().map_err(fail)
}

/// For each of the table's columns, its place among the columns of a `SELECT *` (the last one of
/// that name, as a JavaScript row object has it).
fn places(statement: &Statement<'_>, columns: &[String]) -> Result<Vec<usize>, String> {
    let mut by_name: HashMap<&str, usize> = HashMap::new();
    for (i, n) in statement.column_names().into_iter().enumerate() {
        by_name.insert(n, i);
    }
    columns
        .iter()
        .map(|c| by_name.get(c.as_str()).copied().ok_or_else(|| format!("no column {c} in the rows read")))
        .collect()
}

fn row_line(out: &mut String, row: &rusqlite::Row<'_>, places: &[usize]) -> rusqlite::Result<()> {
    out.push('[');
    for (i, &p) in places.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        enc(out, row.get_ref(p)?);
    }
    out.push(']');
    Ok(())
}

fn table_line(out: &mut String, name: &str, columns: &[String]) {
    let list: Vec<String> = columns.iter().map(|c| quoted(c)).collect();
    out.push_str(&format!("{{\"table\":{},\"columns\":[{}]}}", quoted(name), list.join(",")));
}

/// Writes the dump of the database at `path` to `out`. `between(table)` is called after each
/// chunk, outside any read (the tests write there).
pub fn dump<W: Write>(
    path: &str,
    out: W,
    level: u32,
    chunk: i64,
    between: &mut dyn FnMut(&str) -> Result<(), String>,
) -> Result<Report, String> {
    let db = open(path, true)?;
    let mut lines = Lines { text: String::new(), gz: GzEncoder::new(out, Compression::new(level)) };

    let schema = read_schema(&db)?;
    let created_at = crate::clock::Clock::new().iso_now();
    lines.put(|t| {
        let entries: Vec<String> = schema
            .iter()
            .map(|e| {
                format!(
                    "{{\"type\":{},\"name\":{},\"tbl_name\":{},\"sql\":{}}}",
                    quoted(&e.kind),
                    quoted(&e.name),
                    quoted(&e.tbl_name),
                    quoted(&e.sql)
                )
            })
            .collect();
        t.push_str(&format!(
            "{{\"format\":\"polypack-dump\",\"version\":2,\"created_at\":\"{created_at}\",\"schema\":[{}]}}",
            entries.join(",")
        ));
    })?;
    let tables: Vec<&str> = schema.iter().filter(|s| s.kind == "table").map(|s| s.name.as_str()).collect();
    // a table has a counter in sqlite_sequence once an AUTOINCREMENT id was given out in it
    let counters: HashSet<String> = read_sequence(&db)?.into_iter().map(|(n, _)| n).collect();
    let chunked: Vec<&str> = tables.iter().copied().filter(|t| counters.contains(*t)).collect();

    // Step 1. Each query below is one read transaction of its own: it ends when its rows are all
    // read, before they are sent.
    let mut last: HashMap<&str, i64> = HashMap::new();
    let mut chunks = 0u64;
    for &name in &chunked {
        let columns = columns_of(&db, name)?;
        lines.put(|t| table_line(t, name, &columns))?;
        let from = format!("SELECT rowid AS \"_dump_rowid\", * FROM {}", quote_name(name));
        let mut first = db.prepare(&format!("{from} ORDER BY rowid LIMIT ?")).map_err(fail)?;
        let mut next = db.prepare(&format!("{from} WHERE rowid > ? ORDER BY rowid LIMIT ?")).map_err(fail)?;
        let first_places = places(&first, &columns)?;
        let next_places = places(&next, &columns)?;
        loop {
            let (statement, at) = match last.get(name) {
                Some(_) => (&mut next, &next_places),
                None => (&mut first, &first_places),
            };
            let mut rows = match last.get(name) {
                Some(&after) => statement.query(params![after, chunk]),
                None => statement.query(params![chunk]),
            }
            .map_err(fail)?;
            // the chunk is read whole (a thousand rows) and the statement stepped to its end, so the
            // read has ended when the rows are sent
            let mut text: Vec<String> = Vec::new();
            let mut taken = 0i64;
            let mut newest = None;
            while let Some(row) = rows.next().map_err(fail)? {
                let mut line = String::new();
                row_line(&mut line, row, at).map_err(fail)?;
                text.push(line);
                newest = Some(row.get::<_, i64>(0).map_err(fail)?);
                taken += 1;
            }
            drop(rows);
            for line in text {
                lines.put(|t| t.push_str(&line))?;
            }
            if let Some(n) = newest {
                last.insert(name, n);
            }
            chunks += 1;
            between(name)?;
            if taken < chunk {
                break;
            }
        }
    }

    // Step 2. One read transaction, which begins at its first read.
    let began = std::time::Instant::now();
    db.execute_batch("BEGIN").map_err(fail)?;
    if read_schema(&db)? != schema {
        return Err("the schema changed during the dump".into());
    }
    let mut counts: Vec<(String, u64)> = Vec::new();
    for &name in &tables {
        let columns = columns_of(&db, name)?;
        lines.put(|t| table_line(t, name, &columns))?;
        let is_chunked = chunked.contains(&name);
        let tail = if is_chunked { last.get(name).copied() } else { None };
        let sql = format!("SELECT * FROM {} {} ORDER BY rowid", quote_name(name), if tail.is_some() { "WHERE rowid > ?" } else { "" });
        let mut select = db.prepare(&sql).map_err(fail)?;
        let at = places(&select, &columns)?;
        let mut n = 0u64;
        {
            let mut rows = match tail {
                Some(after) => select.query(params![after]),
                None => select.query([]),
            }
            .map_err(fail)?;
            while let Some(row) = rows.next().map_err(fail)? {
                // the row is written into the buffer as it is read: nothing is held but the buffer
                lines.put_row(|t| row_line(t, row, &at))?;
                n += 1;
            }
        }
        if !is_chunked {
            counts.push((name.to_string(), n));
            continue;
        }
        // no ORDER BY: SQLite may then read the rowids from the table's smallest index
        let mut ids = db.prepare(&format!("SELECT rowid AS r FROM {}", quote_name(name))).map_err(fail)?;
        let mut rowids: Vec<String> = Vec::new();
        let mut rows = ids.query([]).map_err(fail)?;
        n = 0;
        let present = |lines: &mut Lines<W>, rowids: &[String]| {
            lines.put(|t| t.push_str(&format!("{{\"present\":{},\"rowids\":[{}]}}", quoted(name), rowids.join(","))))
        };
        while let Some(row) = rows.next().map_err(fail)? {
            let mut s = String::new();
            enc(&mut s, row.get_ref(0).map_err(fail)?);
            rowids.push(s);
            n += 1;
            if rowids.len() == PRESENT_PER_LINE {
                present(&mut lines, &rowids)?;
                rowids.clear();
            }
        }
        present(&mut lines, &rowids)?;
        counts.push((name.to_string(), n));
    }
    let sequence: Vec<String> =
        read_sequence(&db)?.iter().map(|(n, s)| format!("[{},{}]", quoted(n), s)).collect();
    lines.put(|t| t.push_str(&format!("{{\"sequence\":[{}]}}", sequence.join(","))))?;
    db.execute_batch("COMMIT").map_err(fail)?;
    let last_read_s = began.elapsed().as_nanos() as f64 / 1e9;
    drop(db);
    let as_of = crate::clock::Clock::new().iso_now();
    let rows: Vec<String> = counts.iter().map(|(n, c)| format!("{}:{}", quoted(n), c)).collect();
    lines.put(|t| t.push_str(&format!("{{\"end\":true,\"as_of\":\"{as_of}\",\"rows\":{{{}}}}}", rows.join(","))))?;
    lines.flush()?;
    lines.gz.finish().map_err(fail)?.flush().map_err(fail)?;
    Ok(Report { rows: counts, chunks, last_read_s })
}

/// `Number(text)` of a setting: blank is 0, anything that is no number is NaN.
fn number(text: &str) -> f64 {
    let t = text.trim();
    if t.is_empty() {
        0.0
    } else {
        t.parse().unwrap_or(f64::NAN)
    }
}

pub fn run(_args: &[String]) -> Outcome {
    let path = std::env::var("POLYPACK_DB").ok().filter(|s| !s.is_empty()).unwrap_or_else(|| "/data/polypack.sqlite".into());
    let level = std::env::var("POLYPACK_DUMP_LEVEL").map_or(1.0, |s| number(&s));
    if !(0.0..=9.0).contains(&level) || level.fract() != 0.0 {
        eprintln!("dump failed: the gzip level {level} is not an integer from 0 to 9");
        return Ok(1);
    }
    let chunk = std::env::var("POLYPACK_DUMP_CHUNK").map_or(1000.0, |s| number(&s)).floor();
    let chunk = if chunk == 0.0 || chunk.is_nan() { 1000.0 } else { chunk }.max(1.0) as i64;
    let handshake = std::env::var("POLYPACK_DUMP_HANDSHAKE").is_ok_and(|v| v == "1");
    let stdout = std::io::stdout().lock();
    let mut between = |table: &str| -> Result<(), String> {
        if handshake {
            eprintln!("chunk {table}");
            let mut line = String::new();
            std::io::stdin().lock().read_line(&mut line).map_err(fail)?;
        }
        Ok(())
    };
    match dump(&path, std::io::BufWriter::new(stdout), level as u32, chunk, &mut between) {
        Ok(r) => {
            let rows: Vec<String> = r.rows.iter().map(|(n, c)| format!("{}:{}", quoted(n), c)).collect();
            eprintln!("dumped {{{}}}; chunks read: {}; the last read was open for {:.1} s", rows.join(","), r.chunks, r.last_read_s);
            Ok(0)
        }
        Err(e) => {
            eprintln!("dump failed: {e}");
            Ok(1)
        }
    }
}
