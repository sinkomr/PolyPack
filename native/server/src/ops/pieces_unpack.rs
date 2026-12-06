//! `polypack-server pieces-unpack [database] [--write]` (it replaces apps/server/scripts/pieces-unpack.mjs, now removed):
//! the way back from packed pieces. It rewrites every packed entry as the Float64 triples that
//! servers before 2026-11-14 read, so that such a server can be deployed again (see
//! docs/DEPLOY_FLY.md). Without `--write` it only counts what is packed.
//!
//! The database defaults to DATABASE_PATH, then /data/polypack.sqlite. Run it with --write only
//! when the older server is the one deployed: the current server packs every new entry, and its
//! migration would pack the old ones again. The progress of that migration is cleared here, so a
//! later deployment of the current server starts it from the first row.
//!
//! The packed form is the one of store/pieces.rs, which does the unpacking. A value that does not
//! unpack to its length and CRC-32 is left as it is and counted as unreadable (exit status 1).

use rusqlite::{params, Connection};

use super::{database_and_flag, fail, open, require_file, Outcome};
use crate::store::pieces::{unpack_pieces, PIECE_BYTES};

/// What the two unpack tools count, printed as one JSON line.
#[derive(Default)]
pub(super) struct Total {
    pub rows: u64,
    pub packed: u64,
    pub unpacked: u64,
    pub unreadable: u64,
    pub bytes_before: u64,
    pub bytes_after: u64,
}

impl Total {
    pub(super) fn json(&self) -> String {
        format!(
            "{{\"rows\":{},\"packed\":{},\"unpacked\":{},\"unreadable\":{},\"bytes_before\":{},\"bytes_after\":{}}}",
            self.rows, self.packed, self.unpacked, self.unreadable, self.bytes_before, self.bytes_after
        )
    }
}

/// Rows per page, and per transaction with --write.
pub(super) const PAGE: i64 = 500;

pub fn run(args: &[String]) -> Outcome {
    let (path, write) = database_and_flag(args, "--write");
    if let Err(status) = require_file(&path) {
        return Ok(status);
    }
    let db = open(&path, !write)?;
    let total = unpack_all(&db, write)?;
    println!("{}", total.json());
    Ok(i32::from(total.unreadable > 0))
}

/// The tool on an open connection, which tests use too.
pub(super) fn unpack_all(db: &Connection, write: bool) -> Result<Total, String> {
    let mut total = Total::default();
    // typeof() and octet_length() are answered from the row's header, so this reads no pieces
    let mut page = db
        .prepare(&format!(
            "SELECT id, octet_length(pieces) AS bytes FROM submissions
             WHERE id > ? AND typeof(pieces) = 'blob' ORDER BY id LIMIT {PAGE}"
        ))
        .map_err(fail)?;
    let mut read = db.prepare("SELECT pieces FROM submissions WHERE id = ?").map_err(fail)?;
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
            // triples already
            if bytes % PIECE_BYTES as i64 == 0 {
                continue;
            }
            total.packed += 1;
            if !write {
                continue;
            }
            let held: Vec<u8> = read.query_row(params![id], |r| r.get(0)).map_err(fail)?;
            match unpack_pieces(&held) {
                Ok(triples) => {
                    db.execute("UPDATE submissions SET pieces = ? WHERE id = ?", params![&triples[..], id])
                        .map_err(fail)?;
                    total.unpacked += 1;
                    total.bytes_before += bytes as u64;
                    total.bytes_after += triples.len() as u64;
                }
                Err(_) => total.unreadable += 1,
            }
        }
        if write {
            db.execute_batch("COMMIT").map_err(fail)?;
        }
    }
    if write {
        db.execute_batch("DELETE FROM meta WHERE key IN ('pieces_packed', 'pieces_packed_cursor')").map_err(fail)?;
    }
    Ok(total)
}
