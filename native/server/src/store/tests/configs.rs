//! apps/server/test/space-config.test.ts, the cases of the store: packed configurations on write
//! and read, the write-ahead log's cap, and the configurations' migration after the pieces one.
use rusqlite::Connection;

use super::sqlite_store::run_ticks;
use super::*;
use crate::store::sqlite_store::JOURNAL_SIZE_LIMIT;

/// A configuration as the server writes them: a scale and pieces of `width` numbers each.
fn config(pieces: usize, width: usize, seed: &mut u32) -> String {
    let mut random = || {
        *seed = seed.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        f64::from(*seed) / 2f64.powi(32)
    };
    let s = 1.0 + random() * 9.0;
    let rows: Vec<Vec<f64>> = (0..pieces).map(|_| (0..width).map(|_| (random() - 0.5) * 8.0).collect()).collect();
    serde_json::json!({ "s": s, "pieces": rows }).to_string()
}

fn entry(problem: &str, score: f64, text: &str) -> NewSpaceEntry {
    NewSpaceEntry {
        space: problem.split('/').next().unwrap().to_string(),
        problem: problem.to_string(),
        score,
        name: "ann".to_string(),
        agent_note: String::new(),
        software: None,
        method: None,
        seed: None,
        config: text.to_string(),
        created_at: "2026-12-02T00:00:00.000Z".to_string(),
    }
}

/// The form each space entry's configuration has on disk, in the order of the ids.
fn config_forms(path: &str) -> Vec<String> {
    let db = Connection::open(path).unwrap();
    let mut st = db.prepare("SELECT typeof(config) FROM space_entries ORDER BY id").unwrap();
    st.query_map([], |r| r.get::<_, String>(0)).unwrap().map(|r| r.unwrap()).collect()
}

/// A database as servers before 2026-12-02 left it: space entries whose configurations are text.
fn older_database(dir: &TempDir, texts: &[String], pieces_pending: bool) -> String {
    let path = dir.file("db.sqlite");
    drop(open(&path));
    let db = Connection::open(&path).unwrap();
    for (i, text) in texts.iter().enumerate() {
        db.execute(
            "INSERT INTO space_entries (space, problem, score, name, agent_note, software, method, seed, created_at, config)
             VALUES ('polyhedra', ?1, 1, 'ann', '', NULL, NULL, NULL, 't', ?2)",
            rusqlite::params![format!("polyhedra/cubincub/{}", i + 1), text],
        )
        .unwrap();
    }
    db.execute("DELETE FROM meta WHERE key = 'configs_packed'", []).unwrap();
    if pieces_pending {
        db.execute("DELETE FROM meta WHERE key = 'pieces_packed'", []).unwrap();
    }
    path
}

#[test]
fn configurations_are_written_packed_and_read_back_as_given() {
    let dir = TempDir::new("configs");
    let path = dir.file("db.sqlite");
    let store = open(&path);
    assert!(store.configs_migrated().unwrap());
    let mut seed = 7;
    let text = config(80, 7, &mut seed);
    let id = store.space_submit(&entry("polyhedra/cubincub/80", 3.0, &text)).unwrap().id;
    let small = store.space_submit(&entry("polyhedra/cubincub/1", 1.0, "{}")).unwrap().id;
    assert_eq!(config_forms(&path), ["blob", "text"]);
    assert_eq!(store.space_get(id).unwrap().unwrap().config, text);
    assert_eq!(store.space_get(small).unwrap().unwrap().config, "{}");
    let limit = store.pragma("journal_size_limit").unwrap();
    assert_eq!(limit, JOURNAL_SIZE_LIMIT as f64);
}

#[test]
fn the_migration_packs_text_configurations_in_steps_and_keeps_where_it_stopped() {
    let dir = TempDir::new("configs");
    let mut seed = 7;
    let texts = [config(30, 7, &mut seed), "{}".to_string(), config(3, 7, &mut seed), config(100, 7, &mut seed), config(10, 7, &mut seed)];
    let path = older_database(&dir, &texts, false);
    let store = open(&path);
    assert!(!store.configs_migrated().unwrap());
    assert!(store.migrate_configs(0.0).is_err());
    let first = store.migrate_configs(2.0).unwrap();
    assert_eq!((first.done, first.cursor, first.rows, first.converted, first.unreadable, first.deleted), (false, 2.0, 2.0, 1.0, 1.0, 0.0));
    assert!(first.bytes_after < first.bytes_before);
    assert_eq!(config_forms(&path), ["blob", "text", "text", "text", "text"]);
    let again = open(&path);
    let second = again.migrate_configs(10.0).unwrap();
    assert_eq!((second.done, second.cursor, second.rows, second.converted), (false, 5.0, 3.0, 3.0));
    let last = again.migrate_configs(10.0).unwrap();
    assert!(last.done && last.rows == 0.0);
    assert!(again.configs_migrated().unwrap());
    assert_eq!(config_forms(&path), ["blob", "text", "blob", "blob", "blob"]);
    for (i, text) in texts.iter().enumerate() {
        assert_eq!(&again.space_get(i as f64 + 1.0).unwrap().unwrap().config, text);
    }
}

#[test]
fn the_configurations_migration_runs_after_the_pieces_one_with_its_own_lines() {
    let dir = TempDir::new("configs");
    let mut seed = 7;
    let path = older_database(&dir, &[config(30, 7, &mut seed), config(40, 7, &mut seed), "{}".to_string()], true);
    let store = open(&path);
    let mut log: Vec<String> = Vec::new();
    let mut run = store
        .start_pieces_migration(MigrationOptions { batch: 2.0, pause_ms: 0.0, log_every_ms: None }, &mut |m| log.push(m.to_string()))
        .unwrap();
    run_ticks(&store, &mut run, &mut log, usize::MAX);
    assert!(run.finished());
    assert_eq!(log.len(), 4, "{log:?}");
    assert_eq!(log[0], "[pieces] migration starting after row 0 of 0: 2 rows every 0 ms");
    assert!(log[1].starts_with("[pieces] migration complete: 0 converted (0.0 MB to 0.0 MB), 0 deleted, 0 left as text; 0 rows in "), "{}", log[1]);
    assert_eq!(log[2], "[configs] migration starting after row 0 of 3: 2 rows every 0 ms");
    assert!(log[3].starts_with("[configs] migration complete: 2 converted (0.0 MB to 0.0 MB), 0 deleted, 1 left as text; 3 rows in "), "{}", log[3]);
    assert!(store.pieces_migrated().unwrap() && store.configs_migrated().unwrap());
    // nothing left: no line
    let other = open(&path);
    let mut quiet: Vec<String> = Vec::new();
    let mut run = other
        .start_pieces_migration(MigrationOptions { batch: 2.0, pause_ms: 0.0, log_every_ms: None }, &mut |m| quiet.push(m.to_string()))
        .unwrap();
    assert!(run.first_delay_ms().is_none());
    run_ticks(&other, &mut run, &mut quiet, usize::MAX);
    assert!(quiet.is_empty(), "{quiet:?}");
}

#[test]
fn the_configurations_migration_runs_alone_when_the_pieces_are_done_and_not_when_switched_off() {
    let dir = TempDir::new("configs");
    let mut seed = 7;
    let path = older_database(&dir, &[config(30, 7, &mut seed)], false);
    let store = open(&path);
    let mut off: Vec<String> = Vec::new();
    let run = store
        .start_pieces_migration(MigrationOptions { batch: 0.0, pause_ms: 0.0, log_every_ms: None }, &mut |m| off.push(m.to_string()))
        .unwrap();
    assert!(run.first_delay_ms().is_none() && off.is_empty());
    assert!(!store.configs_migrated().unwrap());
    let mut log: Vec<String> = Vec::new();
    let mut run = store
        .start_pieces_migration(MigrationOptions { batch: 5.0, pause_ms: 0.0, log_every_ms: None }, &mut |m| log.push(m.to_string()))
        .unwrap();
    run_ticks(&store, &mut run, &mut log, usize::MAX);
    let heads: Vec<&str> = log.iter().map(|l| &l[..30]).collect();
    assert_eq!(heads, ["[configs] migration starting a", "[configs] migration complete: "]);
    assert_eq!(config_forms(&path), ["blob"]);
}
