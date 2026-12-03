#!/bin/zsh
# Copies the live PolyPack database from Fly.io to this Mac, compressed, keeping only the newest copy.
# backup-dump.cjs runs on the server and streams the database straight over `fly ssh`, the entries
# a chunk of rows per read while the server goes on writing, so nothing is written to the server's
# disk and no read lasts long enough to let the write-ahead log grow there. backup-rebuild.mjs
# turns the stream back into a database here, as it was when the dump ended, which is checked
# before it is kept. Then the GitHub release "records" is refreshed from that copy
# (mirror-from-backup.sh), when `install` has put what it needs beside this script.
#   backup-to-mac.sh            take a backup now
#   backup-to-mac.sh install    run it every Sunday at 04:00 (launchd; a missed run happens on wake)
#   backup-to-mac.sh uninstall  stop the schedule
# The schedule runs a copy of the backup scripts, made by `install`, so that it does not depend on
# which branch this checkout is on that Sunday. `install` also builds the server (cargo) and copies
# it, with the data/ files it reads and the mirror script, into mirror/ there. Run `install` again
# after a change here, to the server, or to data/.
# Settings, all optional: POLYPACK_APP (polypack), POLYPACK_BACKUP_DIR, POLYPACK_BACKUP_KEEP (1),
# POLYPACK_BACKUP_SCRIPTS (where `install` keeps the copy), POLYPACK_MIRROR (0: no release refresh).
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.fly/bin:/usr/bin:/bin:/usr/sbin:/sbin"

APP="${POLYPACK_APP:-polypack}"
DEST="${POLYPACK_BACKUP_DIR:-$HOME/GitHub/PolyPack-backups/database}"
KEEP="${POLYPACK_BACKUP_KEEP:-1}"
HERE="${0:A:h}"
LABEL=com.polypack.backup
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/polypack-backup.log"
SCRIPTS="${POLYPACK_BACKUP_SCRIPTS:-$HOME/Library/Application Support/PolyPack/backup}"

case "${1:-}" in
install)
  mkdir -p "${PLIST:h}" "${LOG:h}" "$SCRIPTS"
  if [[ "$HERE" != "${SCRIPTS:A}" ]]; then
    cp "$HERE/backup-to-mac.sh" "$HERE/backup-dump.cjs" "$HERE/backup-rebuild.mjs" "$HERE/mirror-from-backup.sh" "$SCRIPTS/"
    # For the records release: the server built from this checkout, the data/ files the deployed
    # image holds (the Dockerfile's list), and the mirror script.
    repo="${HERE:h:h}"
    PATH="$HOME/.cargo/bin:$PATH"
    if command -v cargo > /dev/null && (cd "$repo/native" && cargo build --release --locked -q -p polypack-server); then
      rm -rf "$SCRIPTS/mirror"
      mkdir -p "$SCRIPTS/mirror"
      cp "$repo/native/target/release/polypack-server" "$repo/scripts/mirror-snapshot.ts" "$SCRIPTS/mirror/"
      (cd "$repo" && rsync -aR $(awk '$1 == "COPY" && $2 ~ /^data\// { print $2 }' Dockerfile | sort -u) "$SCRIPTS/mirror/")
      print "The records release will be refreshed after each backup (mirror-from-backup.sh)."
    else
      rm -rf "$SCRIPTS/mirror"
      print "The server could not be built here (cargo), so the records release will not be refreshed."
    fi
  fi
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$SCRIPTS/backup-to-mac.sh</string></array>
  <key>StartCalendarInterval</key><dict><key>Weekday</key><integer>0</integer><key>Hour</key><integer>4</integer><key>Minute</key><integer>0</integer></dict>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)/$LABEL" 2> /dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$PLIST"
  print "Scheduled: every Sunday at 04:00 into $DEST (log: $LOG), running the copy in $SCRIPTS."
  exit 0
  ;;
uninstall)
  launchctl bootout "gui/$(id -u)/$LABEL" 2> /dev/null || true
  rm -f "$PLIST" "$SCRIPTS/backup-to-mac.sh" "$SCRIPTS/backup-dump.cjs" "$SCRIPTS/backup-rebuild.mjs" "$SCRIPTS/mirror-from-backup.sh"
  rm -rf "$SCRIPTS/mirror"
  print "Schedule removed. Backups already taken stay in $DEST."
  exit 0
  ;;
"") ;;
*)
  sed -n '2,11p' "$0"
  exit 2
  ;;
esac

print "$(date '+%Y-%m-%d %H:%M:%S') backup of $APP starting"
mkdir -p "$DEST"
work=$(mktemp -d "${TMPDIR:-/tmp}/polypack-backup.XXXXXX")
trap 'rm -rf "$work"' EXIT

# On the server, at low CPU priority: the dump script arrives base64-encoded on the command line
# (so that no quoting survives the trip, and without its comment lines, to keep the command short)
# and its gzipped stream comes back on stdout.
started=$SECONDS
script=$(grep -v '^[[:space:]]*//' "$HERE/backup-dump.cjs" | base64 | tr -d '\n')
fly ssh console -q -a "$APP" -C "sh -c 'echo $script | base64 -d | nice -n 10 node --no-warnings -'" \
  > "$work/dump.ndjson.gz" 2> "$work/dump.err" ||
  { print -u2 "The dump failed: $(tail -3 "$work/dump.err")"; exit 1; }
print "streamed $(du -h "$work/dump.ndjson.gz" | cut -f1) in $((SECONDS - started)) s: $(tail -1 "$work/dump.err")"

# Here: rebuild the database from the stream (which checks every table's row count against the
# dump's own and runs quick_check), then check it again with the sqlite3 tool.
report=$(node "$HERE/backup-rebuild.mjs" "$work/dump.ndjson.gz" "$work/polypack.sqlite") ||
  { print -u2 "The stream could not be rebuilt into a database; nothing kept."; exit 1; }
check=$(sqlite3 "$work/polypack.sqlite" 'PRAGMA quick_check')
entries=$(sqlite3 "$work/polypack.sqlite" 'SELECT COUNT(*) FROM submissions')
[[ "$check" == ok && "$report" == *"\"submissions\":$entries"[,}]* ]] ||
  { print -u2 "The rebuilt copy does not match ($check, $entries entries; $report); nothing kept."; exit 1; }
rm -f "$work/dump.ndjson.gz"

name="polypack-$(date +%Y-%m-%d-%H%M).sqlite.gz"
gzip -6 -c "$work/polypack.sqlite" > "$work/$name"
mv "$work/$name" "$DEST/$name"
print "kept $DEST/$name ($(du -h "$DEST/$name" | cut -f1), $entries entries)"

# The newest $KEEP stay here (removed only after the new one is kept); Time Machine keeps older ones as long as it keeps anything.
ls -1t "$DEST"/polypack-*.sqlite.gz | tail -n +$((KEEP + 1)) | while read -r old; do
  rm -f "$old"
  print "removed old $old"
done

# The records release, from the copy this backup kept (gzipped above, so the server's writes to
# the unzipped one change nothing kept). Its failure leaves the backup as it is.
if [[ "${POLYPACK_MIRROR:-1}" != 0 && -x "$HERE/mirror/polypack-server" ]]; then
  as_of=$(node -e 'process.stdout.write(String(JSON.parse(process.argv[1]).as_of ?? ""))' "$report")
  print "$(date '+%Y-%m-%d %H:%M:%S') refreshing the records release from this copy (as of ${as_of:-unknown})"
  if caffeinate -i "$HERE/mirror-from-backup.sh" "$work/polypack.sqlite" "$as_of"; then
    print "$(date '+%Y-%m-%d %H:%M:%S') records release refreshed"
  else
    print -u2 "$(date '+%Y-%m-%d %H:%M:%S') the records release was not refreshed; the backup is kept"
  fi
fi
