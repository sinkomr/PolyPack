#!/usr/bin/env bash
# Puts a database in place of the one PolyPack serves on this machine (docs/HOSTING_LINUX.md):
#
#   restore.sh FILE          check FILE and say what would happen; nothing is changed
#   restore.sh --yes FILE    replace the database with it
#
# FILE is a backup made here (polypack-….ndjson.gz, the stream of `polypack-server backup-dump`), a
# gzipped database (….sqlite.gz, as deploy/fly/backup-to-mac.sh keeps them), or a database file
# under any other name: the copy that comes from Fly.io when the site moves, or a database this
# script replaced earlier. A database file's write-ahead log (FILE-wal), when it has one, is taken
# with it: a server that was stopped leaves its last writes there.
#
# A stream is rebuilt into a database by deploy/fly/backup-rebuild.mjs, which refuses one that was
# cut short or whose row counts differ from the dump's own, and checks the result. It runs in a
# Node container without a network (the image node:24-slim is pulled for it), so this machine needs
# no Node. Either way the result is checked before anything is replaced (db-check.mjs: SQLite's
# quick_check and the number of entries).
#
# The server is stopped for the exchange only. The database it served is kept beside the new one as
# polypack.sqlite.replaced-<time>; remove it once the new one has proven itself. Entries made
# after FILE was written are not in it.
set -euo pipefail

ROOT="${POLYPACK_ROOT:-/srv/polypack}"
set -a
[ -f "$ROOT/.env" ] && . "$ROOT/.env"
set +a
DATA="${POLYPACK_DATA:-$ROOT/data}"
case "$DATA" in /*) ;; *) DATA="$ROOT/$DATA" ;; esac
NODE_IMAGE="${POLYPACK_NODE_IMAGE:-node:24-slim}"
WAIT="${POLYPACK_HEALTH_WAIT:-300}"

go=0
if [ "${1:-}" = --yes ]; then
  go=1
  shift
fi
file="${1:-}"
[ -n "$file" ] && [ -f "$file" ] || { sed -n '2,8p' "$0"; exit 2; }
file="$(realpath "$file")"

compose() { docker compose --project-directory "$ROOT" "$@"; }
# Node with no network, no capabilities and nothing of this machine but the folders named. It writes
# into the work folder, which is root's until the new database is handed to the server's user.
node_run() { docker run --rm -i --network none --user 0:0 --read-only --cap-drop ALL --security-opt no-new-privileges "$@"; }

work="$DATA/.restore"
rm -rf "$work"
install -d -m 700 "$work"
trap 'rm -rf "$work"' EXIT
new="$work/polypack.sqlite"

# a guess at the room the database takes: a stream or a gzipped file grows when unpacked
need_kb="$(du -k "$file" | cut -f1)"
case "$file" in *.gz) need_kb=$((need_kb * 4)) ;; esac
free_kb="$(df -Pk "$DATA" | awk 'NR == 2 { print $4 }')"
[ "$free_kb" -gt "$need_kb" ] || { echo "not enough room in $DATA: $((free_kb / 1048576)) GB free, about $((need_kb / 1048576)) GB needed" >&2; exit 1; }

case "$file" in
  *.ndjson.gz)
    echo "rebuilding a database from the stream $file"
    # the stream goes in on standard input, read here, where any file can be read
    node_run -v "$ROOT/bin/backup-rebuild.mjs:/in/backup-rebuild.mjs:ro" -v "$work:/out" \
      "$NODE_IMAGE" node /in/backup-rebuild.mjs /dev/stdin /out/polypack.sqlite < "$file"
    ;;
  *.gz)
    echo "unpacking $file"
    gzip -dc "$file" > "$new"
    ;;
  *)
    echo "copying $file"
    cp --reflink=auto "$file" "$new"
    if [ -s "$file-wal" ]; then
      echo "and its write-ahead log $file-wal"
      cp --reflink=auto "$file-wal" "$new-wal"
    fi
    ;;
esac

# The check opens the file read-only and reads all of it.
report="$(node_run -v "$work:/out" -v "$ROOT/bin/db-check.mjs:/in/db-check.mjs:ro" "$NODE_IMAGE" node /in/db-check.mjs /out/polypack.sqlite)" ||
  { echo "it is not a sound PolyPack database (${report:-no report}); nothing changed" >&2; exit 1; }
echo "the new database: $report"
# what the check leaves beside a database in write-ahead mode; a log that holds writes stays
rm -f "$new-shm"
[ -s "$new-wal" ] || rm -f "$new-wal"
chown 10001:10001 "$new"*
chmod 640 "$new"*

if [ "$go" != 1 ]; then
  echo "Nothing changed. To put it in place of $DATA/polypack.sqlite: $0 --yes $file"
  exit 0
fi

# not while an update runs (update.sh takes the same lock), and no update meanwhile
exec 9> "$ROOT/.lock"
flock -w 600 9 || { echo "an update has been running for ten minutes; nothing changed" >&2; exit 1; }

stamp="$(date +%Y-%m-%d-%H%M%S)"
compose stop polypack
if [ -f "$DATA/polypack.sqlite" ]; then
  mv "$DATA/polypack.sqlite" "$DATA/polypack.sqlite.replaced-$stamp"
  # its write-ahead log belongs to it: together they are the database as it was
  for ext in wal shm; do
    [ ! -f "$DATA/polypack.sqlite-$ext" ] || mv "$DATA/polypack.sqlite-$ext" "$DATA/polypack.sqlite.replaced-$stamp-$ext"
  done
  echo "the database that was served is kept as $DATA/polypack.sqlite.replaced-$stamp"
fi
mv "$new" "$DATA/polypack.sqlite"
[ ! -f "$new-wal" ] || mv "$new-wal" "$DATA/polypack.sqlite-wal"
compose up --detach --quiet-pull polypack

waited=0
until [ "$(docker inspect --format '{{.State.Health.Status}}' "$(compose ps -q polypack | head -n 1)" 2> /dev/null)" = healthy ]; do
  if [ "$waited" -ge "$WAIT" ]; then
    echo "the server does not answer its health check on the new database; its last lines:" >&2
    compose logs --no-log-prefix --tail 30 polypack >&2 || true
    exit 1
  fi
  sleep 2
  waited=$((waited + 2))
done
echo "the server answers on the new database"
