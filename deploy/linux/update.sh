#!/usr/bin/env bash
# Keeps PolyPack running on this machine and up to date (docs/HOSTING_LINUX.md). A systemd timer
# runs it two minutes after boot and every five minutes (polypack-update.timer); run by hand, it
# does the same at once.
#
# It pulls the server's image, which CI publishes from main once the tests have passed, and starts
# what is not running. A new image replaces the running one only if its server then answers its
# health check: one that does not within POLYPACK_HEALTH_WAIT seconds (300) is put aside, the
# image that ran before is started again, and this script fails, so that systemd shows it. An
# image put aside is not tried again; the next one published is.
#
# Nothing reaches this machine to deploy: it asks the registry itself.
#
# Settings, in /srv/polypack/.env (all optional): POLYPACK_IMAGE (the image to run; a digest pins
# one, see the documentation), POLYPACK_HEALTH_WAIT, CLOUDFLARED_TAG.
set -euo pipefail

ROOT="${POLYPACK_ROOT:-/srv/polypack}"
cd "$ROOT"
# one run at a time, and never during a restore (restore.sh takes the same lock)
exec 9> "$ROOT/.lock"
flock -n 9 || { echo "another update, or a restore, is running"; exit 0; }

set -a
[ -f "$ROOT/.env" ] && . "$ROOT/.env"
set +a
IMAGE="${POLYPACK_IMAGE:-ghcr.io/sinkomr/polypack:main}"
WAIT="${POLYPACK_HEALTH_WAIT:-300}"

compose() { docker compose --project-directory "$ROOT" "$@"; }
container() { compose ps -q polypack 2> /dev/null | head -n 1; }
# the image (by its id) of the server's container, or nothing when there is none
running_image() {
  local c
  c="$(container)"
  [ -z "$c" ] || docker inspect --format '{{.Image}}' "$c"
}
image_id() { docker image inspect --format '{{.Id}}' "$1" 2> /dev/null || true; }
health() {
  local c
  c="$(container)"
  [ -n "$c" ] && docker inspect --format '{{.State.Health.Status}}' "$c" 2> /dev/null || echo none
}
wait_healthy() {
  local waited=0
  until [ "$(health)" = healthy ]; do
    [ "$waited" -lt "$WAIT" ] || return 1
    sleep 2
    waited=$((waited + 2))
  done
}

# Without the tunnel's token only the server is started, reachable from this machine alone.
services=(polypack)
if grep -Eq '^TUNNEL_TOKEN=.+' "$ROOT/cloudflared.env" 2> /dev/null; then
  services+=(cloudflared)
else
  echo "cloudflared.env holds no TUNNEL_TOKEN yet: the tunnel is not started"
fi

before="$(running_image)"
# A registry that cannot be reached is no reason to stop what runs.
compose pull --quiet polypack || echo "the image could not be pulled; keeping the one here"
# the tunnel's image once a day at most
if [ "${#services[@]}" = 2 ] && [ -z "$(find "$ROOT/.cloudflared-pulled" -mmin -1440 2> /dev/null)" ]; then
  compose pull --quiet cloudflared && touch "$ROOT/.cloudflared-pulled" || echo "the tunnel's image could not be pulled"
fi

target="$(image_id "$IMAGE")"
[ -n "$target" ] || { echo "no image $IMAGE here, and none could be pulled"; exit 1; }
use="$IMAGE"
if [ "$target" = "$(cat "$ROOT/.rejected" 2> /dev/null)" ] && [ -n "$before" ] && [ "$before" != "$target" ]; then
  # the published image failed its health check here before: stay with the one that runs
  use="$before"
fi

POLYPACK_IMAGE="$use" compose up --detach --remove-orphans --quiet-pull "${services[@]}"
now="$(running_image)"
if wait_healthy; then
  if [ "$now" != "$before" ]; then
    # the commit it was built from, where the image says (CI's label)
    revision="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$now" 2> /dev/null || true)"
    echo "running ${revision:-an image without a revision} ($now)"
    rm -f "$ROOT/.rejected"
    # images no container uses, a week after they were made
    docker image prune --force --filter until=168h > /dev/null || true
  fi
  exit 0
fi

echo "the server did not answer its health check within $WAIT s; its last lines:" >&2
compose logs --no-log-prefix --tail 30 polypack >&2 || true
if [ -n "$before" ] && [ "$now" != "$before" ]; then
  echo "$now" > "$ROOT/.rejected"
  echo "putting $now aside and starting $before again" >&2
  POLYPACK_IMAGE="$before" compose up --detach --quiet-pull polypack
  wait_healthy && echo "the earlier image runs again" >&2 || echo "the earlier image does not answer either" >&2
fi
exit 1
