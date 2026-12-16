#!/usr/bin/env bash
# A backup of the PolyPack database on the machine that serves it (docs/HOSTING_LINUX.md). A
# systemd timer runs it every night (polypack-backup.timer); run by hand, it takes one now.
#
# `polypack-server backup-dump` reads the database beside the running server, a chunk of rows per
# read, and writes a gzipped stream (native/server/src/ops/backup_dump.rs). The stream is kept as it
# is, once gzip has read it to its end and its last line is the dump's end marker, which a stream
# that was cut short does not have. restore.sh turns one back into a database.
#
# The newest is also reachable as latest.ndjson.gz, which another machine can fetch (see "A copy
# elsewhere" in the documentation): a backup on the disk that holds the database does not outlive
# that disk.
#
# Settings, in /srv/polypack/.env (all optional): POLYPACK_BACKUP_DIR (/srv/polypack/backups; another
# disk is better), POLYPACK_BACKUP_KEEP (2), POLYPACK_BACKUP_FLOOR_GB (5: a run that would leave
# less free there is not started, or is stopped, and keeps nothing).
set -euo pipefail

ROOT="${POLYPACK_ROOT:-/srv/polypack}"
set -a
[ -f "$ROOT/.env" ] && . "$ROOT/.env"
set +a
DEST="${POLYPACK_BACKUP_DIR:-$ROOT/backups}"
KEEP="${POLYPACK_BACKUP_KEEP:-2}"
FLOOR_KB=$((${POLYPACK_BACKUP_FLOOR_GB:-5} * 1024 * 1024))

compose() { docker compose --project-directory "$ROOT" "$@"; }
free_kb() { df -Pk "$DEST" | awk 'NR == 2 { print $4 }'; }
say() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }

mkdir -p "$DEST"
exec 8> "$DEST/.lock"
flock -n 8 || { echo "another backup is running"; exit 0; }
# what a run that was killed left behind
rm -rf "$DEST"/.incoming.*
incoming="$(mktemp -d "$DEST/.incoming.XXXXXX")"
trap 'rm -rf "$incoming"' EXIT

# room for a stream as large as the last one, with the floor to spare
last_kb=0
newest="$(ls -1t "$DEST"/polypack-*.ndjson.gz 2> /dev/null | head -n 1 || true)"
[ -z "$newest" ] || last_kb="$(du -k "$newest" | cut -f1)"
if [ $(($(free_kb) - last_kb)) -lt "$FLOOR_KB" ]; then
  echo "not enough room at $DEST: $(($(free_kb) / 1048576)) GB free, the last backup took $((last_kb / 1048576)) GB, and ${POLYPACK_BACKUP_FLOOR_GB:-5} GB are to stay free" >&2
  exit 1
fi

say "backup starting"
started=$SECONDS
dump="$incoming/dump.ndjson.gz"
# at low priority, beside the running server; the dump's own summary comes on stderr
compose exec -T polypack nice -n 10 /app/polypack-server backup-dump > "$dump" 2> "$incoming/err" &
pid=$!
while kill -0 "$pid" 2> /dev/null; do
  if [ "$(free_kb)" -lt "$FLOOR_KB" ]; then
    kill "$pid" 2> /dev/null || true
    echo "stopped: less than ${POLYPACK_BACKUP_FLOOR_GB:-5} GB left free at $DEST; nothing kept" >&2
    exit 1
  fi
  sleep 5
done
wait "$pid" || { echo "the dump failed: $(tail -n 3 "$incoming/err")" >&2; exit 1; }

# whole (gzip reads it to its end) and finished (the last line is the end marker)
end="$(gzip -dc "$dump" | tail -n 1)" || { echo "the stream is not whole; nothing kept" >&2; exit 1; }
case "$end" in
  '{"end":true,'*) ;;
  *) echo "the stream stops before its end marker; nothing kept" >&2; exit 1 ;;
esac

name="polypack-$(date +%Y-%m-%d-%H%M).ndjson.gz"
mv "$dump" "$DEST/$name"
ln -sfn "$name" "$DEST/latest.ndjson.gz"
# readable by the account that fetches it from another machine, and by nobody else
chmod 640 "$DEST/$name"
say "kept $DEST/$name ($(du -h "$DEST/$name" | cut -f1), $((SECONDS - started)) s): $(tail -n 1 "$incoming/err")"
say "its end marker: $(printf '%s' "$end" | cut -c1-300)"

ls -1t "$DEST"/polypack-*.ndjson.gz | tail -n +$((KEEP + 1)) | while read -r old; do
  rm -f "$old"
  say "removed old $old"
done
