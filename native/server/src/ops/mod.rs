//! The operator's tools, as subcommands of `polypack-server` (the deployed image holds no Node, so
//! they are not scripts any more): `db-space`, `pieces-unpack`, `configs-unpack` and `backup-dump`.
//! `main.rs` runs one before the server starts when the first argument names it. Each reads or
//! changes the database file directly, beside the running server, as the scripts they replace did
//! (apps/server/scripts/*.mjs and deploy/fly/backup-dump.cjs, now removed): same arguments, same output, same
//! exit codes. docs/DEPLOY_FLY.md says when to use which.

use std::path::Path;

use rusqlite::{Connection, OpenFlags};

pub mod backup_dump;
pub mod configs_unpack;
pub mod db_space;
pub mod pieces_unpack;

const USAGE: &str = "usage: polypack-server [db-space [database] [--vacuum] | pieces-unpack [database] [--write] | \
configs-unpack [database] [--write] | backup-dump]\n  with no argument: the server\n";

/// Runs the subcommand named by `args` (the arguments after the program's name) and returns the
/// process's exit status, or None when `args` is empty and the server is to start. An unknown
/// subcommand is a usage error (2).
pub fn run(args: &[String]) -> Option<i32> {
    let (name, rest) = args.split_first()?;
    let result = match name.as_str() {
        "db-space" => db_space::run(rest),
        "pieces-unpack" => pieces_unpack::run(rest),
        "configs-unpack" => configs_unpack::run(rest),
        "backup-dump" => backup_dump::run(rest),
        _ => {
            eprint!("unknown subcommand {name:?}\n{USAGE}");
            return Some(2);
        }
    };
    Some(match result {
        Ok(status) => status,
        // what an uncaught exception of the scripts was: the message on stderr, status 1
        Err(message) => {
            eprintln!("{message}");
            1
        }
    })
}

/// The tools' failures are messages for the operator.
pub type Outcome = Result<i32, String>;

pub(crate) fn fail<E: std::fmt::Display>(e: E) -> String {
    e.to_string()
}

/// The arguments of the three tools that take a database: `--flag` (as `flag`) switches a mode on,
/// the first other word not starting with `--` is the database, else DATABASE_PATH (even when set
/// to the empty string), else the volume's file on the deployed machine.
pub(crate) fn database_and_flag(args: &[String], flag: &str) -> (String, bool) {
    let on = args.iter().any(|a| a == flag);
    let path = args
        .iter()
        .find(|a| !a.starts_with("--"))
        .cloned()
        .or_else(|| std::env::var("DATABASE_PATH").ok())
        .unwrap_or_else(|| "/data/polypack.sqlite".to_string());
    (path, on)
}

/// What the scripts print and exit with when the file is not there.
pub(crate) fn require_file(path: &str) -> Result<(), i32> {
    if Path::new(path).exists() {
        Ok(())
    } else {
        eprintln!("no database at {path}");
        Err(1)
    }
}

/// `new DatabaseSync(path, { readOnly })` and `PRAGMA busy_timeout = 30000`: wait for the server's
/// own short transactions rather than fail at once. The journal mode is left as the file has it.
pub(crate) fn open(path: &str, read_only: bool) -> Result<Connection, String> {
    let flags = if read_only {
        OpenFlags::SQLITE_OPEN_READ_ONLY
    } else {
        OpenFlags::SQLITE_OPEN_READ_WRITE | OpenFlags::SQLITE_OPEN_CREATE
    } | OpenFlags::SQLITE_OPEN_URI
        | OpenFlags::SQLITE_OPEN_NO_MUTEX;
    let conn = Connection::open_with_flags(path, flags).map_err(fail)?;
    conn.busy_timeout(std::time::Duration::from_millis(30000)).map_err(fail)?;
    Ok(conn)
}

/// A JSON number as JavaScript writes it, for an integral or fractional double.
pub(crate) fn js_number(x: f64) -> String {
    polypack_js::fmt::num(x)
}
