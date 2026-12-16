#!/bin/zsh
# Copies the live PolyPack database from Fly.io to this Mac or a network share, compressed, keeping
# only the newest copy.
# `polypack-server backup-dump` runs on the server and streams the database straight over
# `fly ssh`, the entries a chunk of rows per read while the server goes on writing, so nothing is
# written to the server's disk and no read lasts long enough to let the write-ahead log grow there.
# backup-rebuild.mjs turns the stream back into a database here, as it was when the dump ended,
# which is checked before it is kept. Then the GitHub release "records" is refreshed from that copy
# (mirror-from-backup.sh), when `install` has put what it needs beside this script.
#   backup-to-mac.sh            take a backup now
#   backup-to-mac.sh install    run it every Sunday at 04:00 (launchd; a missed run happens on wake)
#   backup-to-mac.sh uninstall  stop the schedule
# The schedule runs a copy of the backup scripts, made by `install`, so that it does not depend on
# which branch this checkout is on that Sunday. `install` also builds the server (cargo) and copies
# it, with the data/ files it reads and the mirror script, into mirror/ there. Run `install` again
# after a change here, to the server, or to data/.
# From a machine at home instead of Fly.io (docs/HOSTING_LINUX.md, "A copy elsewhere"):
# POLYPACK_BACKUP_SSH names it as ssh does (user@host). The stream is then the one its own nightly
# backup kept (POLYPACK_BACKUP_REMOTE, /srv/polypack/backups/latest.ndjson.gz), fetched over ssh
# with a key that needs no passphrase; everything after that is the same.
# Settings, all optional: POLYPACK_APP (polypack), POLYPACK_BACKUP_DIR, POLYPACK_BACKUP_SHARE,
# POLYPACK_BACKUP_KEEP (1), POLYPACK_BACKUP_SCRIPTS (where `install` keeps the copy), POLYPACK_MIRROR
# (0: no release refresh), POLYPACK_BACKUP_FLOOR_GB (5). `install` records those set when it runs.
# On a network share: POLYPACK_BACKUP_DIR under /Volumes/<share>, and POLYPACK_BACKUP_SHARE the
# share's address (smb://host/share), with its password saved in the keychain (connect once in the
# Finder). The share is mounted when it is not, and the stream and the kept copy are written there;
# only the rebuilt database, which is checked and from which the release is refreshed, is on this
# Mac's disk, as SQLite is not safe on a network share. A step that would leave less than
# POLYPACK_BACKUP_FLOOR_GB free on either disk is stopped, and nothing is kept.
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.fly/bin:/usr/bin:/bin:/usr/sbin:/sbin"

APP="${POLYPACK_APP:-polypack}"
DEST="${POLYPACK_BACKUP_DIR:-$HOME/GitHub/PolyPack-backups/database}"
KEEP="${POLYPACK_BACKUP_KEEP:-1}"
SHARE="${POLYPACK_BACKUP_SHARE:-}"
SSH_FROM="${POLYPACK_BACKUP_SSH:-}"
REMOTE="${POLYPACK_BACKUP_REMOTE:-/srv/polypack/backups/latest.ndjson.gz}"
FLOOR_KB=$(( ${POLYPACK_BACKUP_FLOOR_GB:-5} * 1024 * 1024 ))
HERE="${0:A:h}"
LABEL=com.polypack.backup
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/polypack-backup.log"
SCRIPTS="${POLYPACK_BACKUP_SCRIPTS:-$HOME/Library/Application Support/PolyPack/backup}"

mounted() { mount | grep -qF " on $1 (" }

# The backups' folder, on a share mounted first when DEST is under /Volumes/<share>. The Finder's
# own mounting (osascript) takes the password from the keychain; it is given up after two minutes
# rather than left waiting for a password dialog nobody answers.
reach_dest() {
  if [[ "$DEST" == /Volumes/?* ]]; then
    local vol="/Volumes/${${DEST#/Volumes/}%%/*}" pid i
    if ! mounted "$vol"; then
      [[ -n "$SHARE" ]] || { print -u2 "$vol is not mounted, and POLYPACK_BACKUP_SHARE does not say how to mount it."; return 1; }
      osascript -e "mount volume \"$SHARE\"" > /dev/null 2>&1 &
      pid=$!
      for i in {1..60}; do kill -0 $pid 2> /dev/null || break; sleep 2; done
      kill $pid 2> /dev/null || true
      wait $pid 2> /dev/null || true
      mounted "$vol" || { print -u2 "$SHARE could not be mounted at $vol (is the NAS reachable, with its password in the keychain?)"; return 1; }
    fi
  fi
  mkdir -p "$DEST"
}

free_kb() { df -Pk "$1" | awk 'NR == 2 { print $4 }' }

# Runs a command (its output redirected by the caller) while a watcher stops it when a disk in
# $guard_dirs would be left with less than FLOOR_KB free.
guarded() {
  local pid watcher d rc=0
  "$@" &
  pid=$!
  {
    while kill -0 $pid 2> /dev/null; do
      for d in $guard_dirs; do
        if (( $(free_kb "$d") < FLOOR_KB )); then
          print -u2 "Stopped: less than ${POLYPACK_BACKUP_FLOOR_GB:-5} GB left free at $d; nothing kept."
          kill $pid 2> /dev/null
          exit 0
        fi
      done
      sleep 5
    done
  } &
  watcher=$!
  wait $pid || rc=$?
  kill $watcher 2> /dev/null || true
  wait $watcher 2> /dev/null || true
  return $rc
}

case "${1:-}" in
install)
  mkdir -p "${PLIST:h}" "${LOG:h}" "$SCRIPTS"
  reach_dest
  if [[ "$HERE" != "${SCRIPTS:A}" ]]; then
    cp "$HERE/backup-to-mac.sh" "$HERE/backup-rebuild.mjs" "$HERE/mirror-from-backup.sh" "$SCRIPTS/"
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
  # launchd starts the job through a small app of its own, "PolyPack Backup.app", which runs
  # launch.sh: macOS does not let a script that launchd starts write to a network volume, but it
  # lets an app do so once allowed (it asks the first time; System Settings, Privacy & Security,
  # Files & Folders, Network Volumes). The app is made once and then kept as it is, since a changed
  # app would have to be allowed again; launch.sh, which it runs, is written anew each time.
  launcher="$SCRIPTS/PolyPack Backup.app"
  if [[ ! -d "$launcher" ]]; then
    osacompile -o "$launcher" -e "do shell script \"exec /bin/zsh \" & quoted form of \"$SCRIPTS/launch.sh\""
    /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string org.polypack.backup" -c "Add :LSUIElement bool true" "$launcher/Contents/Info.plist"
    codesign --force -s - "$launcher" 2> /dev/null
  fi
  # On a share, the app tries a write there now, so that macOS asks while someone is at the Mac
  # rather than at 04:00.
  if [[ "$DEST" == /Volumes/?* ]]; then
    rm -f "$SCRIPTS/.write-check"
    print -r -- "#!/bin/zsh
print ok > ${(q)DEST}/.write-check && rm ${(q)DEST}/.write-check && print ok > ${(q)SCRIPTS}/.write-check" > "$SCRIPTS/launch.sh"
    open -W "$launcher"
    if [[ -f "$SCRIPTS/.write-check" ]]; then
      rm -f "$SCRIPTS/.write-check"
    else
      print -u2 "PolyPack Backup could not write to $DEST. Allow it in System Settings, Privacy & Security, Files & Folders (Network Volumes), then run install again."
      exit 1
    fi
  fi
  print -r -- "#!/bin/zsh
# Started by \"PolyPack Backup.app\" (backup-to-mac.sh install), which launchd starts every Sunday at 04:00.
exec /bin/zsh ${(q)SCRIPTS}/backup-to-mac.sh >> ${(q)LOG} 2>&1" > "$SCRIPTS/launch.sh"
  # The settings given to `install`, for the scheduled runs
  envs=""
  for v in POLYPACK_APP POLYPACK_BACKUP_DIR POLYPACK_BACKUP_SHARE POLYPACK_BACKUP_KEEP POLYPACK_MIRROR POLYPACK_BACKUP_FLOOR_GB POLYPACK_BACKUP_SSH POLYPACK_BACKUP_REMOTE; do
    [[ -n "${(P)v:-}" ]] || continue
    val="${(P)v}"; val="${val//&/&amp;}"; val="${val//</&lt;}"; val="${val//>/&gt;}"
    envs+="<key>$v</key><string>$val</string>"
  done
  [[ -z "$envs" ]] || envs="<key>EnvironmentVariables</key><dict>$envs</dict>"
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$launcher/Contents/MacOS/applet</string></array>
  <key>StartCalendarInterval</key><dict><key>Weekday</key><integer>0</integer><key>Hour</key><integer>4</integer><key>Minute</key><integer>0</integer></dict>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
  $envs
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
  rm -f "$PLIST" "$SCRIPTS/backup-to-mac.sh" "$SCRIPTS/backup-rebuild.mjs" "$SCRIPTS/mirror-from-backup.sh" "$SCRIPTS/launch.sh"
  rm -rf "$SCRIPTS/mirror" "$SCRIPTS/PolyPack Backup.app"
  print "Schedule removed. Backups already taken stay in $DEST."
  exit 0
  ;;
"") ;;
*)
  sed -n '2,12p' "$0"
  exit 2
  ;;
esac

print "$(date '+%Y-%m-%d %H:%M:%S') backup of ${SSH_FROM:-$APP} starting"
reach_dest
# The rebuilt database here, the stream and the compressed copy beside the backups (the same disk
# unless the backups are on a share).
work=$(mktemp -d "${TMPDIR:-/tmp}/polypack-backup.XXXXXX")
incoming=""
trap 'rm -rf "$work" ${incoming:+"$incoming"}' EXIT
# (a folder left by a run that was killed is removed a day later)
find "$DEST" -maxdepth 1 -name '.incoming.*' -mtime +1 -exec rm -rf {} +
incoming=$(mktemp -d "$DEST/.incoming.XXXXXX")
guard_dirs=("$work" "$DEST")

# Before the hours of streaming: room for the sizes of the last run, recorded beside the backups
# (the stream, the rebuilt database, the compressed copy, in kB), when there was one.
if [[ -r "$DEST/.last-sizes" ]]; then
  read -r last_dump last_db last_gz < "$DEST/.last-sizes"
  here=$(free_kb "$work") there=$(free_kb "$DEST")
  if [[ "$(df -P "$work" | awk 'NR == 2 { print $1 }')" == "$(df -P "$DEST" | awk 'NR == 2 { print $1 }')" ]]; then
    need_here=$(( last_dump + last_db > last_db + last_gz ? last_dump + last_db : last_db + last_gz )) need_there=0
  else
    need_here=$last_db need_there=$(( last_dump > last_gz ? last_dump : last_gz ))
  fi
  (( here - need_here >= FLOOR_KB && there - need_there >= FLOOR_KB )) ||
    { print -u2 "Not enough room for a copy as large as the last one: $((here / 1048576)) GB free here for $((need_here / 1048576)) GB, $((there / 1048576)) GB at $DEST for $((need_there / 1048576)) GB, each with ${POLYPACK_BACKUP_FLOOR_GB:-5} GB to spare."; exit 1; }
fi

started=$SECONDS
dump="$incoming/dump.ndjson.gz"
if [[ -n "$SSH_FROM" ]]; then
  # From a machine at home: the stream that its nightly backup made with the same `backup-dump` and
  # kept (deploy/linux/backup.sh). BatchMode: a key that would ask for a passphrase fails at once
  # rather than wait for an answer nobody gives at 04:00.
  guarded ssh -o BatchMode=yes -o ConnectTimeout=30 "$SSH_FROM" "cat ${(q)REMOTE}" \
    > "$dump" 2> "$work/dump.err" ||
    { print -u2 "The backup could not be fetched from $SSH_FROM: $(tail -3 "$work/dump.err")"; exit 1; }
  print "fetched $(du -h "$dump" | cut -f1) from $SSH_FROM in $((SECONDS - started)) s"
else
  # On the server, at low CPU priority: the deployed binary's `backup-dump` subcommand, whose
  # gzipped stream comes back on stdout.
  guarded fly ssh console -q -a "$APP" -C "nice -n 10 /app/polypack-server backup-dump" \
    > "$dump" 2> "$work/dump.err" ||
    { print -u2 "The dump failed: $(tail -3 "$work/dump.err")"; exit 1; }
  print "streamed $(du -h "$dump" | cut -f1) in $((SECONDS - started)) s: $(tail -1 "$work/dump.err")"
fi

# Here: rebuild the database from the stream (which checks every table's row count against the
# dump's own and runs quick_check), then check it again with the sqlite3 tool.
guarded node "$HERE/backup-rebuild.mjs" "$dump" "$work/polypack.sqlite" > "$work/report" ||
  { print -u2 "The stream could not be rebuilt into a database; nothing kept."; exit 1; }
report=$(< "$work/report")
check=$(sqlite3 "$work/polypack.sqlite" 'PRAGMA quick_check')
entries=$(sqlite3 "$work/polypack.sqlite" 'SELECT COUNT(*) FROM submissions')
[[ "$check" == ok && "$report" == *"\"submissions\":$entries"[,}]* ]] ||
  { print -u2 "The rebuilt copy does not match ($check, $entries entries; $report); nothing kept."; exit 1; }
sizes="$(du -k "$dump" | cut -f1) $(du -k "$work/polypack.sqlite" | cut -f1)"
rm -f "$dump"

name="polypack-$(date +%Y-%m-%d-%H%M).sqlite.gz"
guarded gzip -6 -c "$work/polypack.sqlite" > "$incoming/$name" ||
  { print -u2 "The copy could not be compressed; nothing kept."; exit 1; }
print "$sizes $(du -k "$incoming/$name" | cut -f1)" > "$incoming/sizes"
mv "$incoming/$name" "$DEST/$name"
mv "$incoming/sizes" "$DEST/.last-sizes"
print "kept $DEST/$name ($(du -h "$DEST/$name" | cut -f1), $entries entries)"

# The newest $KEEP stay (removed only after the new one is kept). On this Mac, Time Machine keeps
# older ones as long as it keeps anything; on a share, only the share's own snapshots do.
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
