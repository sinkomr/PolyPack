//! The operator's subcommands of `polypack-server` (src/ops): each is run as the binary, on
//! databases made here with plain SQL and the store's own packing. The scripts they replace
//! (apps/server/scripts/*.mjs, deploy/fly/backup-dump.cjs) were checked against them byte for byte
//! when they were ported; scripts/test/backup-stream.test.ts rebuilds a dump with
//! deploy/fly/backup-rebuild.mjs.

use std::io::{Read, Write};
use std::path::PathBuf;
use std::process::{Command, Output, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};

use flate2::read::GzDecoder;
use polypack_server::ops::backup_dump;
use polypack_server::store::pieces::{pack_pieces, unpack_pieces};
use polypack_server::store::space_config::pack_config;
use polypack_server::store::db::JsVal;
use rusqlite::{params, Connection};
use serde_json::{json, Value};

/// A database file of its own in the system's temp directory, removed with the value.
struct Temp(PathBuf);

impl Temp {
    fn new(label: &str) -> Temp {
        static N: AtomicUsize = AtomicUsize::new(0);
        let n = N.fetch_add(1, Ordering::SeqCst);
        Temp(std::env::temp_dir().join(format!("polypack-ops-{}-{label}-{n}.sqlite", std::process::id())))
    }
    fn path(&self) -> &str {
        self.0.to_str().expect("a path of text")
    }
    fn open(&self) -> Connection {
        Connection::open(&self.0).expect("the database opens")
    }
}

impl Drop for Temp {
    fn drop(&mut self) {
        for suffix in ["", "-wal", "-shm"] {
            let _ = std::fs::remove_file(format!("{}{suffix}", self.0.display()));
        }
    }
}

fn polypack(args: &[&str], envs: &[(&str, &str)]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_polypack-server"))
        .args(args)
        .env_remove("DATABASE_PATH")
        .env_remove("POLYPACK_DB")
        .envs(envs.iter().copied())
        .output()
        .expect("the binary runs")
}

fn text(bytes: &[u8]) -> String {
    String::from_utf8(bytes.to_vec()).expect("text")
}

fn gunzip(bytes: &[u8]) -> String {
    let mut out = String::new();
    GzDecoder::new(bytes).read_to_string(&mut out).expect("gzip");
    out
}

/// The tables the tools read, as the store creates them (only the columns the tools touch, plus a
/// few the report counts).
fn store_tables(db: &Connection) {
    db.execute_batch(
        "CREATE TABLE submissions (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, pieces);
         CREATE TABLE space_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, config);
         CREATE TABLE meta (key TEXT PRIMARY KEY, value);",
    )
    .expect("tables");
}

/// A lattice of `count` poses (x, y, theta triples) with a little noise per `k`, as little-endian doubles.
fn triples(count: usize, k: usize) -> Vec<u8> {
    let mut out = Vec::new();
    for i in 0..count {
        for v in [(i % 9) as f64 * (1.0 + k as f64 * 1e-9), (i / 9) as f64 / 3.0, 0.0] {
            out.extend_from_slice(&v.to_le_bytes());
        }
    }
    out
}

/// A packing whose stored form has tag 2 (a zero byte at the end, so that its length is not a
/// multiple of 24 by the frame's length alone), found by trying sizes.
fn tag_two() -> Vec<u8> {
    (20..400)
        .map(|n| triples(n, 3))
        .find(|t| pack_pieces(t.clone()).map_or(false, |p| p[0] == 2 && p.len() % 24 != 0 && p.len() < t.len()))
        .expect("some size packs with tag 2")
}

#[test]
fn an_unknown_subcommand_is_a_usage_error() {
    let out = polypack(&["backup"], &[]);
    assert_eq!(out.status.code(), Some(2));
    assert!(text(&out.stderr).contains("unknown subcommand \"backup\""));
    assert!(text(&out.stderr).contains("usage: polypack-server"));
    assert!(out.stdout.is_empty());
}

#[test]
fn a_missing_database_is_reported_by_each_tool() {
    for sub in ["db-space", "pieces-unpack", "configs-unpack"] {
        let out = polypack(&[sub, "/nonexistent/polypack.sqlite"], &[]);
        assert_eq!(out.status.code(), Some(1), "{sub}");
        assert_eq!(text(&out.stderr), "no database at /nonexistent/polypack.sqlite\n", "{sub}");
        // the default is DATABASE_PATH
        let out = polypack(&[sub], &[("DATABASE_PATH", "/nonexistent/other.sqlite")]);
        assert_eq!(text(&out.stderr), "no database at /nonexistent/other.sqlite\n", "{sub}");
    }
    // and without either, the volume's file
    let out = polypack(&["db-space"], &[]);
    assert_eq!(text(&out.stderr), "no database at /data/polypack.sqlite\n");
}

#[test]
fn db_space_reports_how_the_file_is_used() {
    let t = Temp::new("space");
    let db = t.open();
    store_tables(&db);
    db.execute_batch("INSERT INTO submissions (pieces) VALUES (x'00'), (x'00'); INSERT INTO meta VALUES ('pieces_packed_cursor', 2)").unwrap();
    drop(db);
    let out = polypack(&["db-space", t.path()], &[]);
    assert_eq!(out.status.code(), Some(0));
    let report: Value = serde_json::from_str(&text(&out.stdout)).unwrap();
    // the layout of JSON.stringify(report, null, 2)
    assert!(text(&out.stdout).starts_with("{\n  \"file_mb\": "));
    assert_eq!(report["rows"], json!(2));
    assert_eq!(report["wal_mb"], json!(0));
    assert_eq!(report["page_size"], json!(4096));
    assert_eq!(report["space_entries"], json!(0));
    assert_eq!(report["migration"], json!({ "done": false, "cursor": 2, "last_id": 2 }));
    assert_eq!(report["configs_migration"], json!({ "done": false, "cursor": null, "last_id": null }));
    assert!(report["disk_free_mb"].as_f64().unwrap() > 0.0);
    // the keys, in order
    let keys: Vec<&str> = report.as_object().unwrap().keys().map(String::as_str).collect();
    assert_eq!(
        keys,
        ["file_mb", "wal_mb", "page_size", "page_count", "freelist_count", "in_use_mb", "free_in_file_mb", "disk_free_mb", "rows", "migration", "space_entries", "configs_migration"]
    );
}

#[test]
fn db_space_vacuum_waits_for_the_migrations_and_then_gives_pages_back() {
    let t = Temp::new("vacuum");
    let db = t.open();
    store_tables(&db);
    db.execute_batch("INSERT INTO submissions (pieces) VALUES (x'00')").unwrap();
    drop(db);
    let out = polypack(&["db-space", t.path(), "--vacuum"], &[]);
    assert_eq!(out.status.code(), Some(1));
    assert_eq!(text(&out.stderr), "the pieces migration has not finished yet (see the server log); VACUUM afterwards\n");
    assert!(out.stdout.is_empty());

    let db = t.open();
    db.execute_batch("INSERT INTO meta VALUES ('pieces_packed', 1)").unwrap();
    drop(db);
    let out = polypack(&["db-space", t.path(), "--vacuum"], &[]);
    assert_eq!(text(&out.stderr), "the configurations' migration has not finished yet (see the server log); VACUUM afterwards\n");
    assert_eq!(out.status.code(), Some(1));

    // a database from before the spaces has no configurations to pack
    let db = t.open();
    db.execute_batch("DROP TABLE space_entries; CREATE TABLE filler (v); DROP TABLE filler").unwrap();
    db.execute_batch("CREATE TABLE big (v)").unwrap();
    let blob = vec![7u8; 100_000];
    for _ in 0..30 {
        db.execute("INSERT INTO big VALUES (?)", params![blob]).unwrap();
    }
    db.execute_batch("DROP TABLE big").unwrap();
    drop(db);
    let out = polypack(&["db-space", t.path(), "--vacuum"], &[]);
    assert_eq!(out.status.code(), Some(0), "{}", text(&out.stderr));
    let report: Value = serde_json::from_str(&text(&out.stdout)).unwrap();
    assert!(report["seconds"].as_f64().unwrap() >= 0.0);
    assert!(report["before"]["freelist_count"].as_i64().unwrap() > 700);
    assert_eq!(report["after"]["freelist_count"], json!(0));
    assert!(report["after"]["file_mb"].as_f64().unwrap() < report["before"]["file_mb"].as_f64().unwrap());
    assert_eq!(report["after"]["configs_migration"]["done"], json!(true));
}

fn pieces_database() -> (Temp, Vec<Vec<u8>>) {
    let t = Temp::new("pieces");
    let db = t.open();
    store_tables(&db);
    let held = vec![triples(60, 1), triples(400, 2), tag_two(), triples(1, 0)];
    let mut ids = Vec::new();
    for h in &held {
        db.execute("INSERT INTO submissions (pieces) VALUES (?)", params![pack_pieces(h.clone()).unwrap()]).unwrap();
        ids.push(db.last_insert_rowid());
    }
    // the oldest form, text, is neither counted nor touched
    db.execute("INSERT INTO submissions (pieces) VALUES ('[]')", []).unwrap();
    db.execute_batch("INSERT INTO meta VALUES ('pieces_packed', 1), ('pieces_packed_cursor', 5), ('other', 1)").unwrap();
    (t, held)
}

fn stored_pieces(db: &Connection) -> Vec<Value> {
    let mut s = db.prepare("SELECT typeof(pieces), pieces FROM submissions ORDER BY id").unwrap();
    s.query_map([], |r| {
        Ok(match r.get::<_, String>(0)?.as_str() {
            "blob" => json!(r.get::<_, Vec<u8>>(1)?),
            _ => json!(r.get::<_, String>(1)?),
        })
    })
    .unwrap()
    .map(Result::unwrap)
    .collect()
}

#[test]
fn pieces_unpack_counts_then_rewrites_the_same_triples() {
    let (t, held) = pieces_database();
    let tags: Vec<u8> = {
        let db = t.open();
        let mut s = db.prepare("SELECT pieces FROM submissions WHERE typeof(pieces) = 'blob' ORDER BY id").unwrap();
        s.query_map([], |r| r.get::<_, Vec<u8>>(0)).unwrap().map(|b| b.unwrap()[0]).collect()
    };
    // both tags are among the rows: 1, 1, 2, and triples (a single piece does not shrink)
    assert!(tags.contains(&2));
    let before = stored_pieces(&t.open());

    let out = polypack(&["pieces-unpack", t.path()], &[]);
    assert_eq!(out.status.code(), Some(0));
    assert_eq!(text(&out.stdout), "{\"rows\":4,\"packed\":3,\"unpacked\":0,\"unreadable\":0,\"bytes_before\":0,\"bytes_after\":0}\n");
    assert_eq!(stored_pieces(&t.open()), before, "reads only");

    let packed_bytes: usize = {
        let db = t.open();
        db.query_row("SELECT SUM(length(pieces)) FROM submissions WHERE typeof(pieces) = 'blob' AND length(pieces) % 24 != 0", [], |r| r.get::<_, i64>(0)).unwrap() as usize
    };
    let triple_bytes: usize = held[0].len() + held[1].len() + held[2].len();
    let out = polypack(&["pieces-unpack", t.path(), "--write"], &[]);
    assert_eq!(out.status.code(), Some(0), "{}", text(&out.stderr));
    assert_eq!(
        text(&out.stdout),
        format!("{{\"rows\":4,\"packed\":3,\"unpacked\":3,\"unreadable\":0,\"bytes_before\":{packed_bytes},\"bytes_after\":{triple_bytes}}}\n")
    );
    let db = t.open();
    let after = stored_pieces(&db);
    for (i, h) in held.iter().enumerate() {
        assert_eq!(after[i], json!(h), "row {}", i + 1);
    }
    assert_eq!(after[4], json!("[]"));
    // the progress is cleared, and nothing else of meta
    let keys: Vec<String> = db.prepare("SELECT key FROM meta").unwrap().query_map([], |r| r.get(0)).unwrap().map(Result::unwrap).collect();
    assert_eq!(keys, ["other"]);
    drop(db);
    let again = polypack(&["pieces-unpack", t.path()], &[]);
    assert_eq!(text(&again.stdout), "{\"rows\":4,\"packed\":0,\"unpacked\":0,\"unreadable\":0,\"bytes_before\":0,\"bytes_after\":0}\n");
}

#[test]
fn pieces_unpack_leaves_a_damaged_value_alone_and_exits_with_1() {
    let (t, held) = pieces_database();
    let db = t.open();
    // a wrong CRC-32, and a value that is not packed at all (an unknown tag, length not a multiple of 24)
    let mut crc = pack_pieces(held[0].clone()).unwrap();
    crc[5] ^= 0xff;
    db.execute("INSERT INTO submissions (pieces) VALUES (?)", params![crc.clone()]).unwrap();
    db.execute("INSERT INTO submissions (pieces) VALUES (x'090102')", []).unwrap();
    drop(db);
    // DATABASE_PATH is the default
    let out = polypack(&["pieces-unpack", "--write"], &[("DATABASE_PATH", t.path())]);
    assert_eq!(out.status.code(), Some(1));
    assert!(text(&out.stdout).contains("\"packed\":5,\"unpacked\":3,\"unreadable\":2"), "{}", text(&out.stdout));
    let db = t.open();
    let after = stored_pieces(&db);
    assert_eq!(after[5], json!(crc));
    assert_eq!(after[6], json!([9, 1, 2]));
    // the progress is cleared all the same, as in the script
    assert_eq!(db.query_row("SELECT COUNT(*) FROM meta", [], |r| r.get::<_, i64>(0)).unwrap(), 1);
}

#[test]
fn pieces_unpack_works_in_pages_of_500_rows() {
    let t = Temp::new("many");
    let db = t.open();
    store_tables(&db);
    let packed = pack_pieces(triples(60, 1)).unwrap();
    db.execute_batch("BEGIN").unwrap();
    for _ in 0..1203 {
        db.execute("INSERT INTO submissions (pieces) VALUES (?)", params![packed]).unwrap();
    }
    db.execute_batch("COMMIT").unwrap();
    drop(db);
    let out = polypack(&["pieces-unpack", t.path(), "--write"], &[]);
    assert!(text(&out.stdout).starts_with("{\"rows\":1203,\"packed\":1203,\"unpacked\":1203,\"unreadable\":0,"), "{}", text(&out.stdout));
    let db = t.open();
    let bad: i64 = db.query_row("SELECT COUNT(*) FROM submissions WHERE length(pieces) != 1440", [], |r| r.get(0)).unwrap();
    assert_eq!(bad, 0);
    // the packed form is what the store reads back
    assert_eq!(unpack_pieces(&triples(60, 1)).unwrap().len(), 1440);
}

fn configs_database() -> (Temp, Vec<String>) {
    let t = Temp::new("configs");
    let db = t.open();
    store_tables(&db);
    let long: String = format!("{{\"s\":1,\"pieces\":[{}]}}", (0..300).map(|i| format!("[{}.25,{},0]", i, i * 7)).collect::<Vec<_>>().join(","));
    let texts = vec![long.clone(), "{}".to_string(), format!("{{\"note\":\"{}\"}}", "é😀".repeat(60)), long.replace("0.25", "0.5")];
    for tx in &texts {
        match pack_config(tx).unwrap() {
            JsVal::Blob(b) => db.execute("INSERT INTO space_entries (config) VALUES (?)", params![b]).unwrap(),
            JsVal::Text(s) => db.execute("INSERT INTO space_entries (config) VALUES (?)", params![s]).unwrap(),
            _ => unreachable!(),
        };
    }
    db.execute_batch("INSERT INTO meta VALUES ('configs_packed', 1), ('configs_packed_cursor', 4), ('other', 1)").unwrap();
    (t, texts)
}

#[test]
fn configs_unpack_counts_then_rewrites_the_same_text() {
    let (t, texts) = configs_database();
    let forms = |db: &Connection| -> Vec<String> {
        db.prepare("SELECT typeof(config) FROM space_entries ORDER BY id").unwrap().query_map([], |r| r.get(0)).unwrap().map(Result::unwrap).collect()
    };
    assert_eq!(forms(&t.open()), ["blob", "text", "blob", "blob"]);
    let out = polypack(&["configs-unpack", t.path()], &[]);
    assert_eq!(text(&out.stdout), "{\"rows\":3,\"packed\":3,\"unpacked\":0,\"unreadable\":0,\"bytes_before\":0,\"bytes_after\":0}\n");
    assert_eq!(forms(&t.open()), ["blob", "text", "blob", "blob"]);

    let after_bytes = texts[0].len() + texts[2].len() + texts[3].len();
    let out = polypack(&["configs-unpack", t.path(), "--write"], &[]);
    assert_eq!(out.status.code(), Some(0));
    let done: Value = serde_json::from_str(&text(&out.stdout)).unwrap();
    assert_eq!((done["rows"].clone(), done["packed"].clone(), done["unpacked"].clone(), done["unreadable"].clone()), (json!(3), json!(3), json!(3), json!(0)));
    assert_eq!(done["bytes_after"], json!(after_bytes));
    assert!(done["bytes_before"].as_u64().unwrap() < after_bytes as u64);
    let db = t.open();
    assert_eq!(forms(&db), ["text", "text", "text", "text"]);
    let stored: Vec<String> = db.prepare("SELECT config FROM space_entries ORDER BY id").unwrap().query_map([], |r| r.get(0)).unwrap().map(Result::unwrap).collect();
    assert_eq!(stored, texts);
    let keys: Vec<String> = db.prepare("SELECT key FROM meta").unwrap().query_map([], |r| r.get(0)).unwrap().map(Result::unwrap).collect();
    assert_eq!(keys, ["other"]);
    drop(db);
    let again = polypack(&["configs-unpack", t.path()], &[]);
    assert!(text(&again.stdout).starts_with("{\"rows\":0,\"packed\":0,"));
}

#[test]
fn configs_unpack_counts_a_damaged_value_as_unreadable_and_still_exits_with_0() {
    let (t, _) = configs_database();
    let db = t.open();
    let mut bad: Vec<u8> = db.query_row("SELECT config FROM space_entries WHERE id = 1", [], |r| r.get(0)).unwrap();
    bad[6] ^= 0xff;
    db.execute("INSERT INTO space_entries (config) VALUES (?)", params![bad.clone()]).unwrap();
    drop(db);
    let out = polypack(&["configs-unpack", t.path(), "--write"], &[]);
    assert_eq!(out.status.code(), Some(0));
    assert!(text(&out.stdout).contains("\"packed\":4,\"unpacked\":3,\"unreadable\":1"), "{}", text(&out.stdout));
    let stored: Vec<u8> = t.open().query_row("SELECT config FROM space_entries WHERE id = 5", [], |r| r.get(0)).unwrap();
    assert_eq!(stored, bad);
}

#[test]
fn the_tools_leave_an_empty_database_alone() {
    let t = Temp::new("empty");
    let db = t.open();
    store_tables(&db);
    drop(db);
    let none = "{\"rows\":0,\"packed\":0,\"unpacked\":0,\"unreadable\":0,\"bytes_before\":0,\"bytes_after\":0}\n";
    for sub in ["pieces-unpack", "configs-unpack"] {
        for flag in [None, Some("--write")] {
            let mut args = vec![sub, t.path()];
            args.extend(flag);
            let out = polypack(&args, &[]);
            assert_eq!((out.status.code(), text(&out.stdout)), (Some(0), none.to_string()), "{sub} {flag:?}");
        }
    }
    let report: Value = serde_json::from_str(&text(&polypack(&["db-space", t.path()], &[]).stdout)).unwrap();
    assert_eq!(report["rows"], json!(0));
    assert_eq!(report["migration"]["last_id"], json!(null));
}

/// The lines of a dump of `path` (the first, whose time is the dump's own, and the last included).
fn dump_lines(path: &str, envs: &[(&str, &str)]) -> Vec<String> {
    let mut all = vec![("POLYPACK_DB", path)];
    all.extend(envs.iter().copied());
    let out = polypack(&["backup-dump"], &all);
    assert_eq!(out.status.code(), Some(0), "{}", text(&out.stderr));
    assert!(text(&out.stderr).starts_with("dumped {"), "{}", text(&out.stderr));
    gunzip(&out.stdout).lines().map(str::to_string).collect()
}

#[test]
fn backup_dump_writes_every_kind_of_value_as_the_script_did() {
    let t = Temp::new("dump");
    let db = t.open();
    db.execute_batch(
        "CREATE TABLE items (id INTEGER PRIMARY KEY AUTOINCREMENT, v, score REAL, note TEXT, data BLOB);
         CREATE INDEX items_score ON items (score, id);
         CREATE TABLE pairs (a INTEGER NOT NULL, b INTEGER NOT NULL, v, PRIMARY KEY (a, b));
         CREATE TABLE \"we\"\"ird\" (id INTEGER PRIMARY KEY AUTOINCREMENT, v);",
    )
    .unwrap();
    let put = |v: rusqlite::types::Value, score: rusqlite::types::Value, note: Option<&str>, data: Option<Vec<u8>>| {
        db.execute("INSERT INTO items (v, score, note, data) VALUES (?, ?, ?, ?)", params![v, score, note, data]).unwrap();
    };
    use rusqlite::types::Value as V;
    put(V::Real(1.0), V::Real(2.0000000000000004), Some("plain"), Some(vec![0, 1, 2, 3]));
    put(V::Real(-0.0), V::Real(-0.0), Some("négatif ∅ 🧩 \u{2028} \u{1}\u{1f}\u{7f} \"q\" \\ /"), Some(vec![]));
    put(V::Integer(9007199254740993), V::Real(1e308), None, None);
    put(V::Integer(-9007199254740991), V::Real(1e21), Some("x"), Some(vec![0, 10, 13, 255]));
    put(V::Integer(9007199254740991), V::Real(1e-7), Some(""), Some(vec![1]));
    put(V::Integer(i64::MIN), V::Real(0.000001), Some("a\tb\nc\r"), Some(vec![1, 2]));
    put(V::Text("text".into()), V::Real(f64::INFINITY), None, Some(vec![1, 2, 3, 4]));
    put(V::Null, V::Real(f64::NEG_INFINITY), None, None);
    put(V::Real(5e-324), V::Real(0.1), None, None);
    put(V::Integer(42), V::Real(0.5), Some("deleted"), None);
    db.execute_batch("DELETE FROM items WHERE id = 10").unwrap();
    for i in 0..30 {
        db.execute("INSERT INTO pairs VALUES (?, ?, ?)", params![i % 4, i, i as f64 / 7.0]).unwrap();
    }
    drop(db);
    let lines = dump_lines(t.path(), &[("POLYPACK_DUMP_CHUNK", "4")]);
    let head: Value = serde_json::from_str(&lines[0]).unwrap();
    assert_eq!(head["format"], json!("polypack-dump"));
    assert_eq!(head["version"], json!(2));
    assert!(head["created_at"].as_str().unwrap().ends_with('Z'));
    assert_eq!(head["schema"].as_array().unwrap().len(), 4);
    assert_eq!(head["schema"][0]["tbl_name"], json!("items"));
    assert_eq!(lines[0].split(",\"schema\":").next().unwrap().len(), "{\"format\":\"polypack-dump\",\"version\":2,\"created_at\":\"2026-12-05T00:00:00.000Z\"".len());
    // step 1: items in chunks of 4 (9 rows, so 3 chunks), then step 2 for the rest
    let body = &lines[1..];
    // (the REAL column turns -0.0 into 0.0 when it stores it; the untyped column `v` keeps -0)
    let expect = [
        "{\"table\":\"items\",\"columns\":[\"id\",\"v\",\"score\",\"note\",\"data\"]}",
        "[1,{\"$r\":1},2.0000000000000004,\"plain\",{\"$b\":\"AAECAw==\"}]",
        "[2,{\"$r\":\"-0\"},{\"$r\":0},\"négatif ∅ 🧩 \u{2028} \\u0001\\u001f\u{7f} \\\"q\\\" \\\\ /\",{\"$b\":\"\"}]",
        "[3,{\"$i\":\"9007199254740993\"},{\"$r\":1e+308},null,null]",
        "[4,-9007199254740991,{\"$r\":1e+21},\"x\",{\"$b\":\"AAoN/w==\"}]",
        "[5,9007199254740991,1e-7,\"\",{\"$b\":\"AQ==\"}]",
        "[6,{\"$i\":\"-9223372036854775808\"},0.000001,\"a\\tb\\nc\\r\",{\"$b\":\"AQI=\"}]",
        "[7,\"text\",{\"$r\":\"Infinity\"},null,{\"$b\":\"AQIDBA==\"}]",
        "[8,null,{\"$r\":\"-Infinity\"},null,null]",
        "[9,5e-324,0.1,null,null]",
    ];
    assert_eq!(&body[..expect.len()], &expect);
    // 9 live rows were read in three chunks; the table comes again for step 2 with no rows (the
    // last chunk was short), and its present line lists the nine
    assert_eq!(body[expect.len()], expect[0]);
    let present = body.iter().position(|l| l.starts_with("{\"present\":\"items\"")).unwrap();
    // in the order SQLite reads them from the smallest index, which is the score's here
    let listed: Value = serde_json::from_str(&body[present]).unwrap();
    let mut ids: Vec<i64> = listed["rowids"].as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect();
    ids.sort();
    assert_eq!(ids, (1..=9).collect::<Vec<i64>>());
    assert!(body.contains(&"{\"table\":\"pairs\",\"columns\":[\"a\",\"b\",\"v\"]}".to_string()));
    assert_eq!(body.iter().filter(|l| l.starts_with('[')).count(), 9 + 30);
    // the table that has no rows has no counter, so it is read whole, and its quote is doubled
    assert!(body.contains(&"{\"table\":\"we\\\"ird\",\"columns\":[\"id\",\"v\"]}".to_string()));
    // the counter of items: 10 ids were given out
    let seq = &body[body.len() - 2];
    assert_eq!(seq, "{\"sequence\":[[\"items\",10]]}");
    let end: Value = serde_json::from_str(body.last().unwrap()).unwrap();
    assert_eq!(end["end"], json!(true));
    assert_eq!(end["rows"], json!({ "items": 9, "pairs": 30, "we\"ird": 0 }));
}

#[test]
fn backup_dump_of_a_database_without_tables_is_a_head_and_an_end() {
    let t = Temp::new("bare");
    drop(t.open());
    let lines = dump_lines(t.path(), &[]);
    assert_eq!(lines.len(), 3);
    assert!(lines[0].ends_with("\"schema\":[]}"));
    assert_eq!(lines[1], "{\"sequence\":[]}");
    assert!(lines[2].starts_with("{\"end\":true,\"as_of\":\"") && lines[2].ends_with("\"rows\":{}}"));
}

#[test]
fn backup_dump_sends_the_rowids_in_lines_of_10000() {
    let t = Temp::new("present");
    let db = t.open();
    db.execute_batch("CREATE TABLE e (id INTEGER PRIMARY KEY AUTOINCREMENT, v); BEGIN").unwrap();
    for _ in 0..20000 {
        db.execute("INSERT INTO e (v) VALUES (1)", []).unwrap();
    }
    db.execute_batch("COMMIT").unwrap();
    drop(db);
    let lines = dump_lines(t.path(), &[]);
    let present: Vec<&String> = lines.iter().filter(|l| l.starts_with("{\"present\"")).collect();
    // two full lines, and the empty remainder the script also wrote
    assert_eq!(present.len(), 3);
    assert!(present[0].starts_with("{\"present\":\"e\",\"rowids\":[1,2,3,"));
    assert!(present[1].ends_with(",20000]}"));
    assert_eq!(present[2], "{\"present\":\"e\",\"rowids\":[]}");
}

#[test]
fn backup_dump_refuses_a_missing_database_and_a_bad_level() {
    let out = polypack(&["backup-dump"], &[("POLYPACK_DB", "/nonexistent/polypack.sqlite")]);
    assert_eq!(out.status.code(), Some(1));
    assert!(text(&out.stderr).starts_with("dump failed: "), "{}", text(&out.stderr));
    let t = Temp::new("level");
    drop(t.open());
    let out = polypack(&["backup-dump"], &[("POLYPACK_DB", t.path()), ("POLYPACK_DUMP_LEVEL", "12")]);
    assert_eq!(out.status.code(), Some(1));
}

/// A read transaction that stays open keeps the log from being emptied: between two chunks the
/// dump holds none, and the copy has what was written meanwhile (as the old script's test did).
#[test]
fn backup_dump_holds_no_read_between_chunks() {
    let t = Temp::new("live");
    let db = t.open();
    db.query_row("PRAGMA journal_mode = WAL", [], |_| Ok(())).unwrap();
    db.execute_batch(
        "CREATE TABLE entries (id INTEGER PRIMARY KEY AUTOINCREMENT, problem INTEGER NOT NULL, v);
         CREATE INDEX entries_problem ON entries (problem, id);
         CREATE TABLE counts (problem INTEGER PRIMARY KEY, v INTEGER NOT NULL);",
    )
    .unwrap();
    // as the server stores a new leader: the new row, the count, and the problem's other rows gone, in one commit
    let submit = |db: &Connection, problem: i64, v: i64| {
        db.execute_batch("BEGIN IMMEDIATE").unwrap();
        db.execute("INSERT INTO entries (problem, v) VALUES (?, ?)", params![problem, v]).unwrap();
        let id = db.last_insert_rowid();
        db.execute("INSERT INTO counts VALUES (?, 1) ON CONFLICT (problem) DO UPDATE SET v = v + 1", params![problem]).unwrap();
        db.execute("DELETE FROM entries WHERE problem = ? AND id != ?", params![problem, id]).unwrap();
        db.execute_batch("COMMIT").unwrap();
    };
    for problem in 0..200 {
        submit(&db, problem, problem);
    }
    let mut step = 0;
    let mut chunks = 0;
    let mut out = Vec::new();
    let report = backup_dump::dump(t.path(), &mut out, 1, 16, &mut |table| {
        if table != "entries" {
            return Ok(());
        }
        chunks += 1;
        submit(&db, (step * 37) % 200, 1000 + step);
        submit(&db, 199 - ((step * 53) % 200), 2000 + step);
        submit(&db, 200 + step, 3000 + step);
        step += 1;
        // a checkpoint that empties the log is refused (busy = 1) while any read transaction is open
        let busy: i64 = db.query_row("PRAGMA wal_checkpoint(TRUNCATE)", [], |r| r.get(0)).unwrap();
        assert_eq!(busy, 0, "a read stayed open after chunk {chunks}");
        Ok(())
    })
    .unwrap();
    assert!(chunks > 10);
    assert_eq!(report.chunks, chunks as u64);
    // the entries the dump ends with: one per problem, the problems that came meanwhile included
    let counted = report.rows.iter().find(|(n, _)| n == "entries").unwrap().1;
    let now: i64 = db.query_row("SELECT COUNT(*) FROM entries", [], |r| r.get(0)).unwrap();
    assert_eq!(counted as i64, now);
    let lines = gunzip(&out);
    let rows = lines.lines().filter(|l| l.starts_with('[')).count();
    // rows read by a chunk and replaced afterwards are in the stream too, for the rebuild to drop
    assert!(rows > now as usize + 5, "{rows} rows for {now} entries");
}

/// The test hook of backup-dump (POLYPACK_DUMP_HANDSHAKE): the binary asks, on stderr, for a line
/// on stdin after each chunk, so that a test (scripts/test/backup-stream.test.ts) can write between two.
#[test]
fn backup_dump_waits_for_a_line_after_each_chunk_when_asked_to() {
    let t = Temp::new("handshake");
    let db = t.open();
    db.execute_batch("CREATE TABLE e (id INTEGER PRIMARY KEY AUTOINCREMENT, v); INSERT INTO e (v) VALUES (1), (2), (3)").unwrap();
    drop(db);
    let mut child = Command::new(env!("CARGO_BIN_EXE_polypack-server"))
        .arg("backup-dump")
        .env("POLYPACK_DB", t.path())
        .env("POLYPACK_DUMP_CHUNK", "2")
        .env("POLYPACK_DUMP_HANDSHAKE", "1")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let mut stdin = child.stdin.take().unwrap();
    // two chunks (2 rows, then 1): two answers are enough, and the dump ends
    stdin.write_all(b"\n\n").unwrap();
    drop(stdin);
    let out = child.wait_with_output().unwrap();
    assert_eq!(out.status.code(), Some(0));
    let err = text(&out.stderr);
    assert_eq!(err.matches("chunk e\n").count(), 2, "{err}");
    assert!(err.contains("chunks read: 2;"));
}
