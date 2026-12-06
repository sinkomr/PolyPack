//! `polypack-server db-space [database] [--vacuum]` (it replaces apps/server/scripts/db-space.mjs, now removed): how the
//! database file is used, as JSON, and on request VACUUM, which gives free pages back to the disk.
//!
//! SQLite reuses free pages for new rows, so the file stops growing once rows are deleted, but it
//! shrinks only by VACUUM. VACUUM rewrites the pages in use while the server keeps running: reads
//! go on, but writes (submissions) fail until it is done, and it needs free disk for two copies of
//! the pages in use (a temporary copy, kept next to the database, and the write-ahead log).

use std::path::Path;
use std::time::Instant;

use rusqlite::types::ValueRef;
use rusqlite::Connection;
use serde_json::{json, Map, Value};

use super::{database_and_flag, fail, js_number, open, require_file, Outcome};

/// A JSON number: an integer when the double holds one, as JavaScript writes it (serde_json would
/// write `3.0`).
fn number(x: f64) -> Value {
    if x.fract() == 0.0 && x.abs() < 9007199254740992.0 {
        Value::from(x as i64)
    } else {
        // the report's fractions are tenths of a megabyte, which both writers print alike
        serde_json::Number::from_f64(x).map_or(Value::Null, Value::Number)
    }
}

/// Math.round(bytes / 1e5) / 10, as megabytes with one decimal. (Math.round rounds halves up.)
fn mb(bytes: f64) -> Value {
    number((bytes / 1e5).round() / 10.0)
}

/// The first column of the first row of `sql`, as node:sqlite hands it over (null for no row).
fn one(db: &Connection, sql: &str) -> Result<Value, String> {
    let mut statement = db.prepare(sql).map_err(fail)?;
    let mut rows = statement.query([]).map_err(fail)?;
    let Some(row) = rows.next().map_err(fail)? else {
        return Ok(Value::Null);
    };
    Ok(match row.get_ref(0).map_err(fail)? {
        ValueRef::Null => Value::Null,
        ValueRef::Integer(i) => number(i as f64),
        ValueRef::Real(f) => number(f),
        ValueRef::Text(t) => Value::String(String::from_utf8_lossy(t).into_owned()),
        // a Uint8Array in JSON: an object of its indexes
        ValueRef::Blob(b) => Value::Object(b.iter().enumerate().map(|(i, v)| (i.to_string(), Value::from(*v))).collect()),
    })
}

fn truthy(v: &Value) -> bool {
    match v {
        Value::Null => false,
        Value::Bool(b) => *b,
        Value::Number(n) => n.as_f64().is_some_and(|x| x != 0.0),
        Value::String(s) => !s.is_empty(),
        _ => true,
    }
}

/// Free bytes for an ordinary user on the disk that holds `dir`, as statfs gives them.
fn disk_free_bytes(dir: &Path) -> Result<f64, String> {
    let c = std::ffi::CString::new(dir.to_string_lossy().as_bytes()).map_err(fail)?;
    // SAFETY: statfs fills the struct it is given, and the path is a NUL-terminated string.
    let mut st: libc::statfs = unsafe { std::mem::zeroed() };
    if unsafe { libc::statfs(c.as_ptr(), &mut st) } != 0 {
        return Err(format!("statfs {}: {}", dir.display(), std::io::Error::last_os_error()));
    }
    Ok(st.f_bavail as f64 * st.f_bsize as f64)
}

fn report(db: &Connection, path: &str) -> Result<Map<String, Value>, String> {
    let page_size = one(db, "PRAGMA page_size")?;
    let pages = one(db, "PRAGMA page_count")?;
    let free = one(db, "PRAGMA freelist_count")?;
    let f = |v: &Value| v.as_f64().unwrap_or(0.0);
    let has_meta = truthy(&one(db, "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name = 'meta'")?);
    let meta = |key: &str| -> Result<Value, String> {
        if has_meta {
            one(db, &format!("SELECT value FROM meta WHERE key = '{key}'"))
        } else {
            Ok(Value::Null)
        }
    };
    let has_spaces = truthy(&one(db, "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name = 'space_entries'")?);
    let dir = match Path::new(path).parent() {
        Some(p) if !p.as_os_str().is_empty() => p,
        Some(_) => Path::new("."),
        None => Path::new("/"),
    };
    let disk = disk_free_bytes(dir)?;
    let size = |p: &str| std::fs::metadata(p).map(|m| m.len() as f64).map_err(fail);
    let wal = format!("{path}-wal");
    let is_one = |v: &Value| v.as_f64() == Some(1.0);
    let mut out = Map::new();
    out.insert("file_mb".into(), mb(size(path)?));
    out.insert("wal_mb".into(), if Path::new(&wal).exists() { mb(size(&wal)?) } else { number(0.0) });
    out.insert("page_size".into(), page_size.clone());
    out.insert("page_count".into(), pages.clone());
    out.insert("freelist_count".into(), free.clone());
    out.insert("in_use_mb".into(), mb((f(&pages) - f(&free)) * f(&page_size)));
    out.insert("free_in_file_mb".into(), mb(f(&free) * f(&page_size)));
    out.insert("disk_free_mb".into(), mb(disk));
    out.insert("rows".into(), one(db, "SELECT COUNT(*) FROM submissions")?);
    // the migration to packed pieces (the keys without "packed" are those of its first version)
    out.insert(
        "migration".into(),
        json!({
            "done": is_one(&meta("pieces_packed")?),
            "cursor": meta("pieces_packed_cursor")?,
            "last_id": one(db, "SELECT MAX(id) FROM submissions")?,
        }),
    );
    out.insert("space_entries".into(), if has_spaces { one(db, "SELECT COUNT(*) FROM space_entries")? } else { number(0.0) });
    // the migration to packed configurations of the space entries, after the pieces one (a database
    // from before the spaces has none to pack)
    out.insert(
        "configs_migration".into(),
        json!({
            "done": !has_spaces || is_one(&meta("configs_packed")?),
            "cursor": meta("configs_packed_cursor")?,
            "last_id": if has_spaces { one(db, "SELECT MAX(id) FROM space_entries")? } else { Value::Null },
        }),
    );
    Ok(out)
}

fn pretty(v: &Value) -> String {
    serde_json::to_string_pretty(v).expect("a JSON value is written")
}

pub fn run(args: &[String]) -> Outcome {
    let (path, vacuum) = database_and_flag(args, "--vacuum");
    if let Err(status) = require_file(&path) {
        return Ok(status);
    }
    // SQLite puts VACUUM's temporary copy in SQLITE_TMPDIR, which it reads once, when the first
    // database is opened: next to the database, on the disk whose free space is checked below
    if vacuum {
        let dir = Path::new(&path).parent().filter(|p| !p.as_os_str().is_empty()).unwrap_or(Path::new("."));
        // nothing else has started yet, so no other thread reads the environment meanwhile
        std::env::set_var("SQLITE_TMPDIR", dir);
    }
    let db = open(&path, !vacuum)?;
    let before = report(&db, &path)?;
    if !vacuum {
        println!("{}", pretty(&Value::Object(before)));
        return Ok(0);
    }
    let flag = |section: &str, key: &str| before[section][key].clone();
    if !truthy(&flag("migration", "done")) {
        eprintln!("the pieces migration has not finished yet (see the server log); VACUUM afterwards");
        return Ok(1);
    }
    if !truthy(&flag("configs_migration", "done")) {
        eprintln!("the configurations' migration has not finished yet (see the server log); VACUUM afterwards");
        return Ok(1);
    }
    let in_use = before["in_use_mb"].as_f64().unwrap_or(0.0);
    let disk_free = before["disk_free_mb"].as_f64().unwrap_or(0.0);
    let needed = 2.1 * in_use;
    if disk_free < needed {
        eprintln!("VACUUM needs about {} MB free on the disk; there are {}", js_number(needed), js_number(disk_free));
        return Ok(1);
    }
    let started = Instant::now();
    db.execute_batch("VACUUM").map_err(fail)?;
    // copies the rewritten pages from the log into the file, which is cut to its new size
    db.execute_batch("PRAGMA wal_checkpoint(TRUNCATE)").map_err(fail)?;
    // whole milliseconds, as Date.now() differences are
    let seconds = started.elapsed().as_millis() as f64 / 1000.0;
    let after = report(&db, &path)?;
    let mut all = Map::new();
    all.insert("seconds".into(), number(seconds));
    all.insert("before".into(), Value::Object(before));
    all.insert("after".into(), Value::Object(after));
    println!("{}", pretty(&Value::Object(all)));
    Ok(0)
}
