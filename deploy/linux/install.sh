#!/usr/bin/env bash
# Sets up a Linux machine to serve PolyPack from home (docs/HOSTING_LINUX.md). Run it as root from
# a checkout of the repository; safe to run again, which is also how a change to these files is
# brought to the machine (git pull, then this).
#
#   sudo deploy/linux/install.sh
#
# It needs Docker with its compose plugin, and nftables. It makes /srv/polypack:
#   compose.yaml      the server and the tunnel
#   polypack.env      the server's secrets; made once, with a random ADMIN_TOKEN
#   cloudflared.env   the tunnel's token, which you put in
#   .env              optional settings of the scripts
#   data/             the database, owned by the server's user (uid 10001)
#   backups/          the nightly backups
#   bin/              update.sh, backup.sh, restore.sh and what they use
#   firewall.nft      the host firewall, with this machine's interface and router filled in
# and installs the systemd units: the firewall at boot, a timer that starts PolyPack and keeps its
# image up to date, and the nightly backup. IPv6 is switched off, since the firewall filters IPv4.
#
# Settings: POLYPACK_ROOT (/srv/polypack), POLYPACK_LAN_IF and POLYPACK_LAN_SERVICES (the interface
# to the home network and the addresses of its DNS and DHCP servers, comma-separated; found from
# the default route and the resolver when not given), POLYPACK_FIREWALL=0 (no firewall, IPv6 left
# as it is), POLYPACK_SYSTEM=0 (only /srv/polypack: no firewall, no systemd unit, nothing started).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${POLYPACK_ROOT:-/srv/polypack}"
SYSTEM="${POLYPACK_SYSTEM:-1}"
FIREWALL="${POLYPACK_FIREWALL:-1}"
[ "$SYSTEM" = 1 ] || FIREWALL=0

[ "$(id -u)" = 0 ] || { echo "run it as root: sudo $0" >&2; exit 1; }
docker compose version > /dev/null 2>&1 || { echo "Docker with its compose plugin is needed (see the documentation, \"Docker\")" >&2; exit 1; }
if [ "$SYSTEM" = 1 ] && [ "$ROOT" != /srv/polypack ]; then
  echo "the systemd units name /srv/polypack: leave POLYPACK_ROOT unset, or set POLYPACK_SYSTEM=0" >&2
  exit 1
fi

install -d -m 755 "$ROOT" "$ROOT/bin"
# the database's folder belongs to the server's user, and nobody else reads it
install -d -o 10001 -g 10001 -m 750 "$ROOT/data"
# where SQLite puts the temporary files of large sorts (SQLITE_TMPDIR in compose.yaml)
install -d -o 10001 -g 10001 -m 700 "$ROOT/data/tmp"
# The backups: root writes them. With the system's part, the group polypack-backup may read them,
# which is how another machine fetches the newest (see "A copy elsewhere"); the folder hands its
# group to the files made in it.
[ -d "$ROOT/backups" ] || install -d -m 750 "$ROOT/backups"
if [ "$SYSTEM" = 1 ]; then
  getent group polypack-backup > /dev/null || groupadd --system polypack-backup
  chgrp polypack-backup "$ROOT/backups"
  chmod 2750 "$ROOT/backups"
fi
install -m 644 "$HERE/compose.yaml" "$ROOT/compose.yaml"
install -m 755 "$HERE/update.sh" "$HERE/backup.sh" "$HERE/restore.sh" "$ROOT/bin/"
install -m 644 "$HERE/db-check.mjs" "$HERE/../fly/backup-rebuild.mjs" "$ROOT/bin/"

random_hex() { head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
if [ ! -f "$ROOT/polypack.env" ]; then
  (umask 077 && cat > "$ROOT/polypack.env" <<SETTINGS
# The server's secrets (compose.yaml gives them to the server's container). Never commit this file.
# The password of /admin.html:
ADMIN_TOKEN=$(random_hex)
# Optional: a key of at least 32 characters that lifts the submission limits of whoever sends it
# (docs/DEPLOY_FLY.md, "Settings").
#SUBMIT_KEY=
# 1: the site is read-only, as while its database is copied to another machine.
#MAINTENANCE=1
SETTINGS
  )
  echo "wrote $ROOT/polypack.env with a new random ADMIN_TOKEN (sudo grep ADMIN_TOKEN $ROOT/polypack.env)"
fi
if [ ! -f "$ROOT/cloudflared.env" ]; then
  (umask 077 && cat > "$ROOT/cloudflared.env" <<'SETTINGS'
# The token of the Cloudflare Tunnel (Zero Trust dashboard, Networks, Tunnels, your tunnel).
# Whoever holds it can serve your hostname: never commit this file.
TUNNEL_TOKEN=
SETTINGS
  )
  echo "wrote $ROOT/cloudflared.env: put the tunnel's token in it"
fi
if [ ! -f "$ROOT/.env" ]; then
  cat > "$ROOT/.env" <<'SETTINGS'
# Optional settings of compose.yaml and of the scripts in bin/ (docs/HOSTING_LINUX.md).
# The image to run. To stay on one build, name it by its digest: ghcr.io/sinkomr/polypack@sha256:...
#POLYPACK_IMAGE=ghcr.io/sinkomr/polypack:main
# Where the backups go; a disk other than the database's is better.
#POLYPACK_BACKUP_DIR=/srv/polypack/backups
#POLYPACK_BACKUP_KEEP=2
SETTINGS
fi
chmod 600 "$ROOT/polypack.env" "$ROOT/cloudflared.env"

if [ "$FIREWALL" = 1 ]; then
  command -v nft > /dev/null || { echo "nftables is needed for the firewall (apt install nftables), or set POLYPACK_FIREWALL=0" >&2; exit 1; }
  lan_if="${POLYPACK_LAN_IF:-$(ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }')}"
  gateway="$(ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "via") { print $(i + 1); exit } }')"
  if [ -n "${POLYPACK_LAN_SERVICES:-}" ]; then
    services="$POLYPACK_LAN_SERVICES"
  else
    # the router, and the resolvers this machine was given that are on a private network
    resolv=/etc/resolv.conf
    [ ! -f /run/systemd/resolve/resolv.conf ] || resolv=/run/systemd/resolve/resolv.conf
    services="$( (echo "$gateway"; awk '$1 == "nameserver" { print $2 }' "$resolv") |
      grep -E '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.)' | sort -u | paste -sd, -)"
  fi
  [ -n "$lan_if" ] && [ -n "$services" ] ||
    { echo "the interface to the home network or its router could not be found: set POLYPACK_LAN_IF and POLYPACK_LAN_SERVICES" >&2; exit 1; }
  echo "$lan_if" | grep -Eq '^[A-Za-z0-9_.-]+$' && echo "$services" | grep -Eq '^[0-9., ]+$' ||
    { echo "not an interface name and a list of IPv4 addresses: $lan_if, $services" >&2; exit 1; }
  sed -e "s/@LAN_IF@/$lan_if/" -e "s/@LAN_SERVICES@/$services/" "$HERE/firewall.nft" > "$ROOT/firewall.nft.new"
  nft -c -f "$ROOT/firewall.nft.new" || { rm -f "$ROOT/firewall.nft.new"; echo "the firewall's rules were refused; nothing changed" >&2; exit 1; }
  mv "$ROOT/firewall.nft.new" "$ROOT/firewall.nft"
  chmod 644 "$ROOT/firewall.nft"
  cat > /etc/sysctl.d/90-polypack.conf <<'SETTINGS'
# PolyPack's host firewall filters IPv4 only (/srv/polypack/firewall.nft), so IPv6 is off.
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
SETTINGS
  sysctl -q -p /etc/sysctl.d/90-polypack.conf
  echo "firewall: interface $lan_if, home network services $services"
fi

if [ "$SYSTEM" = 1 ]; then
  install -m 644 "$HERE"/systemd/polypack-update.service "$HERE"/systemd/polypack-update.timer \
    "$HERE"/systemd/polypack-backup.service "$HERE"/systemd/polypack-backup.timer /etc/systemd/system/
  if [ "$FIREWALL" = 1 ]; then
    install -m 644 "$HERE/systemd/polypack-firewall.service" /etc/systemd/system/
  fi
  systemctl daemon-reload
  if [ "$FIREWALL" = 1 ]; then
    systemctl enable polypack-firewall.service
    systemctl reload-or-restart polypack-firewall.service
  fi
  systemctl enable --now polypack-update.timer polypack-backup.timer
  # now, rather than at the timer's next turn
  systemctl start polypack-update.service || echo "PolyPack did not start; see: journalctl -u polypack-update.service" >&2
fi

if ! grep -Eq '^TUNNEL_TOKEN=.+' "$ROOT/cloudflared.env"; then
  echo "Next: put the tunnel's token in $ROOT/cloudflared.env, then run $0 again (docs/HOSTING_LINUX.md, \"The tunnel\")."
fi
echo "installed in $ROOT"
