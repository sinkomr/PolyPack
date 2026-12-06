//! `polypack-server configs-unpack [database] [--write]` (it replaces apps/server/scripts/configs-unpack.mjs, now removed):
//! the way back from packed configurations. It rewrites the configuration of every space entry
//! that is packed as the JSON text that servers before 2026-12-02 read, so that such a server can
//! be deployed again (see docs/DEPLOY_FLY.md). Without `--write` it only counts what is packed.
//!
//! The database defaults to DATABASE_PATH, then /data/polypack.sqlite. Run it with --write only
//! when the older server is the one deployed: the current server packs every new entry, and its
//! migration would pack the old ones again. The progress of that migration is cleared here, so a
//! later deployment of the current server starts it from the first row.
//!
//! The packed form is the one of store/space_config.rs, which does the unpacking. A value that
//! does not unpack to its length, CRC-32 and valid UTF-8 is left as it is and counted as
//! unreadable. As in the script it replaces, that does not change the exit status (0).

use rusqlite::{params, Connection};

use super::pieces_unpack::{Total, PAGE};
use super::{database_and_flag, fail, open, require_file, Outcome};
use crate::store::space_config::unpack_config;

pub fn run(args: &[String]) -> Outcome {
    let (path, write) = database_and_flag(args, "--write");
    if let Err(status) = require_file(&path) {
        return Ok(status);
    }
    let db = open(&path, !write)?;
    let total = unpack_all(&db, write)?;
    println!("{}", total.json());
    Ok(0)
}

pub(super) fn unpack_all(db: &Connection, write: bool) -> Result<Total, String> {
    let mut total = Total::default();
    // typeof() and octet_length() are answered from the row's header, so this reads no configuration
    let mut page = db
        .prepare(&format!(
            "SELECT id, octet_length(config) AS bytes FROM space_entries
             WHERE id > ? AND typeof(config) = 'blob' ORDER BY id LIMIT {PAGE}"
        ))
        .map_err(fail)?;
    let mut read = db.prepare("SELECT config FROM space_entries WHERE id = ?").map_err(fail)?;
    let mut cursor = 0i64;
    loop {
        let rows: Vec<(i64, i64)> = page
            .query_map(params![cursor], |r| Ok((r.get(0)?, r.get(1)?)))
            .map_err(fail)?
            .collect::<Result<_, _>>()
            .map_err(fail)?;
        if rows.is_empty() {
            break;
        }
        if write {
            db.execute_batch("BEGIN IMMEDIATE").map_err(fail)?;
        }
        for (id, bytes) in rows {
            cursor = id;
            total.rows += 1;
            total.packed += 1;
            if !write {
                continue;
            }
            let held: Vec<u8> = read.query_row(params![id], |r| r.get(0)).map_err(fail)?;
            match unpack_config(&held) {
                Ok(text) => {
                    db.execute("UPDATE space_entries SET config = ? WHERE id = ?", params![text, id]).map_err(fail)?;
                    total.unpacked += 1;
                    total.bytes_before += bytes as u64;
                    total.bytes_after += text.len() as u64;
                }
                Err(_) => total.unreadable += 1,
            }
        }
        if write {
            db.execute_batch("COMMIT").map_err(fail)?;
        }
    }
    if write {
        db.execute_batch("DELETE FROM meta WHERE key IN ('configs_packed', 'configs_packed_cursor')").map_err(fail)?;
    }
    Ok(total)
}
