#!/usr/bin/env bash
# Tries deploy/linux on this machine's Docker, with an image that is already built (CI: the one
# deploy/fly/image-smoke.sh built; job `image`). Run as root, since the database's folder
# belongs to the server's user.
#
#   sudo deploy/linux/smoke.sh polypack:smoke
#
# It installs into a temporary folder (install.sh without the system's part: no firewall, no
# systemd unit), with a stand-in where the tunnel is: a container on the same two networks, through
# which the requests go as they would from Cloudflare. Then it checks that
#   - update.sh starts the server, which answers its health check;
#   - the server runs as its own user, on a read-only file system, with no way out of its network
#     and no port on this machine;
#   - an entry sent through the stand-in is stored;
#   - backup.sh keeps a finished stream, and restore.sh puts it back: an entry made after the
#     backup is gone, and the database it replaced, put back in turn, has it again;
#   - an image whose server never answers is put aside and the earlier one runs again, and the
#     next good image is taken;
#   - MAINTENANCE=1 makes the site read-only, with nothing left in the write-ahead log.
# POLYPACK_NODE_IMAGE names the Node image of restore.sh and of the stand-in (node:24-slim).
set -euo pipefail

image="${1:?usage: smoke.sh IMAGE}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ "$(id -u)" = 0 ] || { echo "run it as root" >&2; exit 1; }
docker image inspect "$image" > /dev/null || { echo "no image $image here: build it first" >&2; exit 1; }

POLYPACK_ROOT="$(mktemp -d)"
export POLYPACK_ROOT
export COMPOSE_PROJECT_NAME="polypack-smoke-$$"
export COMPOSE_FILE="$POLYPACK_ROOT/compose.yaml:$POLYPACK_ROOT/compose.smoke.yaml"
export POLYPACK_NODE_IMAGE="${POLYPACK_NODE_IMAGE:-node:24-slim}"
root="$POLYPACK_ROOT"
bad="polypack-smoke-bad:$$"
again="polypack-smoke-again:$$"
compose() { docker compose --project-directory "$root" "$@"; }

cleanup() {
  compose down --volumes --timeout 5 > /dev/null 2>&1 || true
  docker image rm -f "$bad" "$again" > /dev/null 2>&1 || true
  rm -rf "$root"
}
trap cleanup EXIT
fail() {
  echo "FAILED: $1" >&2
  compose logs --no-log-prefix --tail 40 polypack >&2 || true
  exit 1
}
step() { echo "--- $1"; }

POLYPACK_SYSTEM=0 "$HERE/install.sh" > /dev/null
cat > "$root/compose.smoke.yaml" <<SMOKE
# the tunnel's stand-in: on the tunnel's networks, and nothing of Cloudflare
services:
  cloudflared:
    image: $POLYPACK_NODE_IMAGE
    entrypoint: ["sleep", "infinity"]
    command: []
    user: "65532:65532"
networks:
  outside:
    driver_opts:
      com.docker.network.bridge.name: pp-smoke-$$
SMOKE
echo "TUNNEL_TOKEN=smoke" > "$root/cloudflared.env"
settings() { printf 'POLYPACK_IMAGE=%s\nPOLYPACK_HEALTH_WAIT=%s\n' "$1" "$2" > "$root/.env"; }
settings "$image" 90

# a request as the tunnel makes it: METHOD PATH [BODY]; prints the status, then the answer
through() {
  compose exec -T cloudflared node -e '
    const [method, path, body] = process.argv.slice(1);
    fetch("http://polypack:8080" + path, { method, body, headers: { "content-type": "application/json", "cf-connecting-ip": "203.0.113.9" } })
      .then(async (r) => console.log(r.status + " " + (r.headers.get("retry-after") ?? "-") + " " + (await r.text()).slice(0, 300)))
      .catch((e) => { console.log("0 - " + e.message); });' "$@"
}
# P unit squares two apart on a row of four: a valid entry of squares in a square
entry() {
  local pieces="" i
  for ((i = 0; i < $1; i++)); do pieces+="${pieces:+,}{\"x\":$((i % 4 * 2)),\"y\":$((i / 4 * 2)),\"theta\":0}"; done
  echo "{\"N\":4,\"M\":4,\"P\":$1,\"name\":\"linux smoke test\",\"pieces\":[$pieces]}"
}
server() { compose ps -q polypack | head -n 1; }

step "update.sh starts the server"
"$root/bin/update.sh" || fail "update.sh did not bring the server up"
[ "$(docker inspect --format '{{.State.Health.Status}}' "$(server)")" = healthy ] || fail "the server is not healthy"
good="$(docker inspect --format '{{.Image}}' "$(server)")"

step "the server's confinement"
[ "$(compose exec -T polypack id -u)" = 10001 ] || fail "the server does not run as uid 10001"
compose exec -T polypack sh -c 'touch /app/written 2> /dev/null' && fail "the server's file system is writable outside /data"
compose exec -T polypack sh -c 'touch /data/written && rm /data/written' || fail "the server cannot write in /data"
compose exec -T polypack sh -c 'touch "$SQLITE_TMPDIR/written" && rm "$SQLITE_TMPDIR/written" && touch /tmp/written' || fail "SQLite has no folder for its temporary files"
compose exec -T polypack /app/polypack-server db-space > /dev/null || fail "db-space does not run beside the server"
compose exec -T polypack timeout 5 bash -c 'exec 3<>/dev/tcp/1.1.1.1/443' 2> /dev/null && fail "the server's container has a way out of its network"
[ -z "$(docker port "$(server)")" ] || fail "the server has a port on this machine"
[ "$(stat -c %a "$root/polypack.env")" = 600 ] || fail "polypack.env is readable by others"

step "an entry through the tunnel's stand-in"
case "$(through GET /api/health)" in '200 - {"ok":true}') ;; *) fail "the stand-in does not reach /api/health" ;; esac
through GET / | grep -qi '<!doctype html' || fail "/ is not the website"
case "$(through POST /api/submit "$(entry 11)")" in '200 - {"valid":true,'*'"leader":true,'*'"id":1,'*) ;; *) fail "the entry was not taken: $(through POST /api/submit "$(entry 11)")" ;; esac

step "backup.sh, then restore.sh"
"$root/bin/backup.sh" > "$root/backup.out" 2>&1 || fail "backup.sh failed: $(cat "$root/backup.out")"
[ -s "$root/backups/latest.ndjson.gz" ] || fail "there is no latest backup"
case "$(through POST /api/submit "$(entry 12)")" in '200 - {"valid":true,'*'"id":2,'*) ;; *) fail "the second entry was not taken" ;; esac
"$root/bin/restore.sh" "$root/backups/latest.ndjson.gz" > "$root/restore.out" 2>&1 || fail "restore.sh refused the backup: $(cat "$root/restore.out")"
grep -q '^Nothing changed' "$root/restore.out" || fail "restore.sh without --yes changed something"
case "$(through GET /api/submissions/2)" in 200*) ;; *) fail "the second entry went without --yes" ;; esac
"$root/bin/restore.sh" --yes "$root/backups/latest.ndjson.gz" > "$root/restore.out" 2>&1 || fail "restore.sh --yes failed: $(cat "$root/restore.out")"
case "$(through GET /api/submissions/1)" in '200 - {"id":1,'*'"name":"linux smoke test"'*) ;; *) fail "the first entry is not in the restored database" ;; esac
case "$(through GET /api/submissions/2)" in 404*) ;; *) fail "the entry made after the backup is in the restored database" ;; esac
replaced=""
for f in "$root"/data/polypack.sqlite.replaced-*; do
  case "$f" in *-wal | *-shm) ;; *) replaced="$f" ;; esac
done
"$root/bin/restore.sh" --yes "$replaced" > "$root/restore.out" 2>&1 || fail "restore.sh --yes of the replaced database failed: $(cat "$root/restore.out")"
case "$(through GET /api/submissions/2)" in 200*) ;; *) fail "the replaced database, put back, lacks its last entry" ;; esac
# a file that is no database is refused, and nothing changes
echo "not a database" > "$root/junk.sqlite"
"$root/bin/restore.sh" --yes "$root/junk.sqlite" > "$root/restore.out" 2>&1 && fail "restore.sh took a file that is no database"
case "$(through GET /api/submissions/2)" in 200*) ;; *) fail "a refused restore changed the database" ;; esac

step "an image whose server never answers is put aside"
printf 'FROM %s\nCMD ["sleep", "infinity"]\n' "$image" | docker build -q -t "$bad" - > /dev/null
settings "$bad" 15
"$root/bin/update.sh" > "$root/update.out" 2>&1 && fail "update.sh accepted an image whose server never answers"
[ "$(docker inspect --format '{{.Image}}' "$(server)")" = "$good" ] || fail "the earlier image does not run again: $(cat "$root/update.out")"
[ "$(docker inspect --format '{{.State.Health.Status}}' "$(server)")" = healthy ] || fail "the earlier image is not healthy again"
[ "$(cat "$root/.rejected")" = "$(docker image inspect --format '{{.Id}}' "$bad")" ] || fail "the image was not noted as put aside"
kept="$(server)"
"$root/bin/update.sh" > "$root/update.out" 2>&1 || fail "update.sh fails while an image is put aside: $(cat "$root/update.out")"
[ "$(server)" = "$kept" ] || fail "the server was restarted for an image that is put aside"
case "$(through GET /api/submissions/2)" in 200*) ;; *) fail "the database did not come through the failed update" ;; esac
# the next image published is taken
printf 'FROM %s\nLABEL org.opencontainers.image.revision=smoke-again\n' "$image" | docker build -q -t "$again" - > /dev/null
settings "$again" 90
"$root/bin/update.sh" > "$root/update.out" 2>&1 || fail "update.sh did not take the next image: $(cat "$root/update.out")"
grep -q '^running smoke-again ' "$root/update.out" || fail "update.sh does not say which revision runs: $(cat "$root/update.out")"
[ ! -e "$root/.rejected" ] || fail "an image is still noted as put aside"

step "MAINTENANCE=1"
echo "MAINTENANCE=1" >> "$root/polypack.env"
"$root/bin/update.sh" > "$root/update.out" 2>&1 || fail "update.sh failed with MAINTENANCE=1: $(cat "$root/update.out")"
case "$(through POST /api/submit "$(entry 12)")" in '503 900 {"valid":false,"reasons":["the site is read-only'*) ;; *) fail "a read-only site took an entry: $(through POST /api/submit "$(entry 12)")" ;; esac
case "$(through GET /api/submissions/2)" in 200*) ;; *) fail "a read-only site does not answer reads" ;; esac
[ ! -s "$root/data/polypack.sqlite-wal" ] || fail "the write-ahead log is not empty on a read-only site"
compose logs --no-log-prefix polypack | grep -q '^\[maintenance\] the write-ahead log is empty' || fail "the log does not say that the write-ahead log is empty"
sed -i '/^MAINTENANCE=1$/d' "$root/polypack.env"
"$root/bin/update.sh" > "$root/update.out" 2>&1 || fail "update.sh failed after MAINTENANCE was removed: $(cat "$root/update.out")"
case "$(through POST /api/submit "$(entry 12)")" in '200 - {"valid":true,'*) ;; *) fail "the site did not take entries again" ;; esac

echo "linux smoke test passed"
