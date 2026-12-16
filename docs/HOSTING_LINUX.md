# Hosting PolyPack at home on Linux

For a rented server, see [DEPLOY_FLY.md](DEPLOY_FLY.md); for a Mac that stays on macOS, [HOSTING.md](HOSTING.md). This page sets PolyPack up on a Linux machine at home, kept apart from the rest of the home network, and says how to move the live site to it from Fly.io ([Moving the site from Fly.io](#moving-the-site-from-flyio)).

Statements here are marked where they are not plain description: **[CALC]** is a calculation from figures given beside it, **[SPEC]** is a judgement or something not tried on the machine in question. Everything in `deploy/linux/` was run on Linux with Docker (CI runs it on every change: `deploy/linux/smoke.sh`, `deploy/linux/firewall-test.sh`); none of it has run on an iMac yet, and the steps of "The machine" below are [SPEC] until they have.

## The design

```
visitor ── HTTPS ──> Cloudflare ══ tunnel (outgoing from home) ══> cloudflared ──> polypack-server ──> /data/polypack.sqlite
                                                                   └──── two containers on one machine ────┘
```

| Choice | Why |
|---|---|
| **Cloudflare Tunnel** in front | The machine connects out to Cloudflare and nothing connects in: no port is opened on the router, and the home address appears in no DNS record. Cloudflare ends the HTTPS, absorbs floods and caches the website's files. It is free; it needs a domain name whose DNS Cloudflare manages (about $10 a year for a `.com` at Cloudflare Registrar). The alternatives: Tailscale Funnel (no domain, an address under `ts.net`, no cache, limited bandwidth), a small rented proxy (costs what the move is meant to save), a forwarded port (shows the home address and opens the router; not considered). |
| **The image CI builds**, in Docker | It is the image that CI has built and tried (`Dockerfile`, job `image`), so the machine at home needs no Rust and no Node and builds nothing. Docker also gives the confinement below with a few lines of `compose.yaml`. |
| **The machine pulls** its updates | CI publishes the image to GitHub's registry from `main` once the tests pass; a timer on the machine asks the registry every five minutes. Nothing outside holds a credential for the machine, and GitHub cannot reach it. |
| **Three layers** between the site and the home network | (1) The server's container has no route to anywhere but the tunnel's container. (2) The host firewall lets the machine and its containers start no connection to a private address. (3) The router keeps the machine on a network of its own. A break-in through the site has to get out of a container without root, capabilities or a writable file system to meet (2), and become root on the machine to get past (2); (3) holds even then. |

## What it costs, and what it saves

**Electricity** [CALC]: a machine drawing P watts all year uses P × 8.766 kWh. In dollars a year:

| draw | 15 ¢/kWh | 25 ¢/kWh | 40 ¢/kWh | 55 ¢/kWh |
|---|---|---|---|---|
| 10 W | 13 | 22 | 35 | 48 |
| 20 W | 26 | 44 | 70 | 96 |
| 40 W | 53 | 88 | 140 | 193 |
| 60 W | 79 | 131 | 210 | 289 |
| 80 W | 105 | 175 | 281 | 386 |

A 27-inch iMac of 2014 idles at about 70 to 80 W with its display on (Apple's published figures, quoted from memory and not checked for this page) and at perhaps 35 to 50 W with the display off [SPEC]. The site's load is light for a desktop processor, so the idle figure is the one that counts. Measure it at the wall with a plug-in meter before trusting any row of the table; the result is linear in both inputs, so the table interpolates.

**Fly.io** [CALC, from the settings in `fly.toml` and list prices quoted from memory, so check them against a bill]: a `shared-cpu-2x` machine with 2 GB at about $11 a month, a 60 GB volume at $0.15 per GB and month ($9), and about 300 GB of outbound data a month at $0.02 per GB ($6): about $26 a month, $320 a year. The part that grows is the volume: the database went from 9 GB on 2026-11-08 to 35 GB on 2026-12-02 (see DEPLOY_FLY.md), about 1 GB a day, before its configurations were packed. At that pace each month adds about $5 to the monthly bill, and a 1 TB disk at home lasts for years. So the saving is modest today (at 40 ¢/kWh and 45 W the electricity is $158 a year, about $150 less than Fly.io once the domain is paid) and grows with the database. A small fanless PC drawing 8 W would cost about $28 a year at the same rate; if the iMac measures above about 50 W, such a machine, at $150 to $200, pays for itself within two years at that rate [CALC].

**What home hosting gives up**: the site is down when the home's power or internet is. The volunteer clients retry reads for some minutes and give a result up after three refused submissions, so an outage of hours loses the results found during it, not the records already stored. Outbound data, about 55 to 75 GB a week in November 2026, counts against a home connection's data cap where there is one; it averages about 1 Mbit/s, which any uplink carries [CALC].

## The machine

These steps are for the iMac this page was written for (27-inch, 2014, 32 GB, a 3 TB Fusion Drive), and are **[SPEC]: not yet done on it**. Correct this section when they have been.

**Where the database goes matters more than anything else here.** A Fusion Drive is a 128 GB flash blade and a 3 TB disk at 7,200 rpm that macOS presents as one volume. Linux does not use the pairing: a partition made for it (Disk Utility, or Boot Camp Assistant's way) lies on the spinning disk. The database is one 35 GB file read at random places, and the server keeps SQLite's own cache at 2 MB, so it leans on the system's file cache:

- With 32 GB of memory nearly the whole file stays cached once it has been read, and a cached read costs no seek. A read that is not cached costs one seek, about 10 ms, so after a start a page that needs a few thousand of them (a holder's page, a snapshot file) takes tens of seconds until the cache is warm [CALC]. Reading the file once (`cat /srv/polypack/data/polypack.sqlite > /dev/null`, about 4 minutes at 150 MB/s) warms it.
- Every stored entry is one synchronous write to the write-ahead log (`synchronous = FULL`), about one turn of the disk, 8 ms: at most about 100 entries a second [CALC]. The site stored about 1.6 a second on average in November 2026, so there is room, but less than on flash by a factor of a hundred.
- The disk is twelve years old and is the part most likely to fail.

**Recommended: an external SSD** (1 TB on USB 3, about $70) holding Linux and the database, with the 1 TB partition on the internal disk used for the backups. The database is then on flash, the backups are on a second disk, and macOS and its Fusion Drive are not repartitioned for the system that has to boot. Hosting everything on the internal partition works, with the limits above; nothing in `deploy/linux/` depends on which it is.

**Installing.** Debian 13 from a USB stick (hold Option at the chime to choose it), a minimal install with the SSH server and no desktop. Use Ethernet: the iMac's Broadcom Wi-Fi needs a driver Debian does not install, and a wired port is what routers isolate best. Then:

```sh
sudo apt install docker.io docker-compose nftables git unattended-upgrades smartmontools
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
sudo docker compose version
```

The last line must print a version 2.20 or later, and `sudo docker version` an engine 25 or later (`compose.yaml` uses a health check's `start_interval`). The package names are Debian 13's as remembered [SPEC]; on Ubuntu the plugin is `docker-compose-v2`, and Docker's own repository (<https://docs.docker.com/engine/install/debian/>) has both under `docker-ce` and `docker-compose-plugin`.

Things to settle on the machine itself, each to be confirmed by trying it:

| What | How [SPEC] |
|---|---|
| Linux starts by itself | Hold Option once and choose the EFI disk with Control held to make it the default, or set it from macOS (System Settings, Startup Disk does not list Linux; `bless` does). |
| It starts again after a power cut | `sudo setpci -s 00:1f.0 0xa4.b=0` at every boot (a systemd unit), the chipset's "power on after power loss" bit on Intel Macs. Confirm by pulling the plug. |
| The display is off | `consoleblank=60` on the kernel command line (`GRUB_CMDLINE_LINUX` in `/etc/default/grub`, then `sudo update-grub`). |
| The disks are watched | `smartd` from smartmontools, mailing or logging on a failing attribute. |
| Security updates install themselves | `sudo dpkg-reconfigure unattended-upgrades`. |
| SSH takes keys only | `PasswordAuthentication no` in `/etc/ssh/sshd_config.d/`, after your key is in `~/.ssh/authorized_keys`. |

Do not add your user to the `docker` group: membership is root by another name. Use `sudo docker`.

## Keeping it apart from the home network

**On the router (the layer that holds against root on the machine).** Put the machine on a network the router keeps from the others: a VLAN or "IoT"/"guest" network that covers a wired port, with the router's rule that the isolated network may not open connections to the main one. Where the router cannot do that, a second router does: the home's own devices behind the second one, the server on the first, so that the second router's firewall stands between them. SSH from the home network to the server stays possible in both arrangements, since the home network may open connections to the isolated one.

**On the machine.** `install.sh` installs `deploy/linux/firewall.nft` (nftables, a table of its own beside Docker's rules):

- In: nothing new but SSH from private addresses, and ping. The site arrives through the tunnel's outgoing connection.
- Out, from the machine and from its containers: no new connection to a private, link-local, carrier-NAT, multicast or broadcast address, except DNS and DHCP at the router (and any resolver on a private address that the machine was given). The internet stays reachable.
- Nothing new is forwarded from the home network to a container.
- IPv6 is switched off on the machine (`/etc/sysctl.d/90-polypack.conf`): the home network's own IPv6 addresses change with the provider's prefix, and no fixed list of them can be filtered. The tunnel works over IPv4.

`deploy/linux/firewall-test.sh` builds a small network in namespaces (a router, another machine at home, the server, a container behind it) and checks seventeen connections with and without the rules. Check the real thing once from the server: `curl -m 5 http://<another machine at home>` must fail and `curl -m 5 https://one.one.one.one` must answer; `sudo nft list table inet polypack_guard` shows counters on the rules that refused.

**In the containers** (`deploy/linux/compose.yaml`). The server runs as uid 10001 with no capabilities, on a read-only file system; it can write only below `/data`. Its only network is an internal one shared with `cloudflared`, with no route out; no container publishes a port. So the header `cf-connecting-ip`, by which the server tells visitors apart for its rate limits, can be set by nobody but the tunnel.

## Installing PolyPack

```sh
git clone https://github.com/sinkomr/PolyPack.git
cd PolyPack
sudo deploy/linux/install.sh
```

It makes `/srv/polypack` and installs the systemd units; run it again after a `git pull` to bring a change of these files to the machine.

| In `/srv/polypack` | |
|---|---|
| `compose.yaml` | The two containers. |
| `polypack.env` | The server's secrets: `ADMIN_TOKEN` (made at random; the password of `/admin.html`), optionally `SUBMIT_KEY` and `MAINTENANCE`. Mode 600. |
| `cloudflared.env` | `TUNNEL_TOKEN`. Mode 600. |
| `.env` | Optional settings: `POLYPACK_IMAGE`, `POLYPACK_BACKUP_DIR`, `POLYPACK_BACKUP_KEEP`, `POLYPACK_HEALTH_WAIT`. |
| `data/` | `polypack.sqlite`, the snapshot's manifest, SQLite's temporary files. Owned by uid 10001. |
| `backups/` | The nightly backups. |
| `bin/` | `update.sh`, `backup.sh`, `restore.sh`. |
| `firewall.nft` | The firewall, with the machine's interface and router filled in. |

| systemd unit | |
|---|---|
| `polypack-firewall.service` | Loads the firewall before the network comes up. |
| `polypack-update.timer` | Two minutes after boot and every five minutes: starts what is not running, pulls the image, replaces the server when there is a new one. |
| `polypack-backup.timer` | Every night at 04:10. |

The server's other settings (HOSTING.md lists them) go in `polypack.env`. `HOST`, `PORT`, `DATABASE_PATH`, `CLIENT_IP_HEADER` and `SNAPSHOT_DIR` are set by the image and `compose.yaml`; leave them.

The package of the image must be public for the machine to pull it without signing in: after CI's first `publish` run, open the package `polypack` on the repository's page (Packages), then Package settings, Change visibility, Public. It holds only what the public repository builds.

## The tunnel

1. Add the domain to a Cloudflare account (or buy it at Cloudflare Registrar).
2. In the Zero Trust dashboard: Networks, Tunnels, Create a tunnel, type Cloudflared. Copy the token it shows (the long string after `--token`).
3. Put it in `/srv/polypack/cloudflared.env` as `TUNNEL_TOKEN=...` and run `sudo deploy/linux/install.sh` again (or `sudo systemctl start polypack-update.service`). The tunnel shows as healthy in the dashboard.
4. In the tunnel's Public Hostname tab, add the hostname with the service `http://polypack:8080`.

Settings on Cloudflare's side that matter to PolyPack:

| Setting | Value | Why |
|---|---|---|
| Bot Fight Mode (Security, Bots) | off | The volunteer clients and scripts are not browsers; a challenge page stops them. |
| Caching | the defaults | The server marks what may be cached. Cloudflare caches the website's scripts and styles, and the snapshot's `.json.gz` files for the five minutes the server allows. API answers are not cached. |
| Always Use HTTPS | on | |

Limits of the free plan that the site stays within: a request body of 100 MB (the server takes far less), and 100 seconds for an answer to begin (live updates send a line every 20 s; the slowest ordinary answers take seconds).

## Updating

A merge to `main` runs the tests, and the job `publish` of `.github/workflows/ci.yml` pushes `ghcr.io/sinkomr/polypack:main` and the same image under its commit. Within five minutes `update.sh` pulls it and replaces the server, which is down for the seconds the exchange takes.

If the new server does not answer its health check within `POLYPACK_HEALTH_WAIT` seconds (300), `update.sh` starts the earlier image again, notes the new one in `/srv/polypack/.rejected` so that it is not tried again, and fails, which `systemctl status polypack-update.service` shows. The next image published is tried as usual. A server that starts, changes the database's format and then fails is the case this cannot undo; the format changes so far are listed in DEPLOY_FLY.md with their ways back.

```sh
sudo systemctl start polypack-update.service
journalctl -u polypack-update.service -n 30
sudo docker inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' polypack-polypack-1
```

The first updates now, the second shows what the last runs did, the third names the commit that runs. To stay on one build, set `POLYPACK_IMAGE=ghcr.io/sinkomr/polypack:<commit>` in `/srv/polypack/.env`; remove the line to follow `main` again.

## Backups

**Every night** `backup.sh` runs `polypack-server backup-dump` beside the running server (see "Looking after it" in DEPLOY_FLY.md for how it reads) and keeps its gzipped stream in `/srv/polypack/backups/polypack-<time>.ndjson.gz`, once the stream is whole and ends with the dump's end marker. It keeps the newest two (`POLYPACK_BACKUP_KEEP`) and stops rather than leave less than 5 GB free. `latest.ndjson.gz` names the newest. Set `POLYPACK_BACKUP_DIR` to a folder on another disk where there is one.

**A copy elsewhere.** A backup on the machine does not outlive the machine. `deploy/fly/backup-to-mac.sh`, which copied the database from Fly.io every Sunday, fetches it from the home server instead when `POLYPACK_BACKUP_SSH` names it; the rest is unchanged (it rebuilds the database on the Mac, checks it, keeps it compressed, on a network share if set, and refreshes the records release). The connection goes from the Mac to the server, the direction the isolation allows.

On the server, an account that can do one thing, read the newest backup:

```sh
sudo adduser --disabled-password --gecos "" --ingroup polypack-backup polypack-fetch
sudo install -d -o polypack-fetch -g polypack-backup -m 700 /home/polypack-fetch/.ssh
sudo nano /home/polypack-fetch/.ssh/authorized_keys
```

with one line in that file, the Mac's public key behind the restriction:

```
command="cat /srv/polypack/backups/latest.ndjson.gz",restrict ssh-ed25519 AAAA... polypack backup
```

On the Mac, a key without a passphrase for this purpose alone (`ssh-keygen -t ed25519 -f ~/.ssh/polypack-backup -N ""`, and a `Host` entry in `~/.ssh/config` that names the server, the user `polypack-fetch` and this key), then:

```sh
POLYPACK_BACKUP_SSH=polypack-fetch@<server> ./deploy/fly/backup-to-mac.sh install
```

with the other settings (`POLYPACK_BACKUP_DIR`, `POLYPACK_BACKUP_SHARE`) as before.

**Restoring.**

```sh
sudo /srv/polypack/bin/restore.sh /srv/polypack/backups/latest.ndjson.gz
sudo /srv/polypack/bin/restore.sh --yes /srv/polypack/backups/latest.ndjson.gz
```

The first rebuilds the backup into a database, checks it (the dump's row counts, SQLite's `quick_check`) and changes nothing; the second also puts it in place, stopping the server for the exchange. The database that was served stays in `data/` as `polypack.sqlite.replaced-<time>` (with its `-wal` file, which belongs to it) until you remove it; `restore.sh --yes` takes that file too, to go back. It also takes a database file from elsewhere, plain or gzipped: one of the Mac's copies, or the file that comes from Fly.io in the move below. The rebuild runs in a Node container without a network (`node:24-slim`, pulled when first needed).

## Looking after it

```sh
sudo docker compose --project-directory /srv/polypack ps
sudo docker compose --project-directory /srv/polypack logs --tail 50 polypack
sudo docker compose --project-directory /srv/polypack logs --follow polypack
sudo docker compose --project-directory /srv/polypack logs --tail 20 cloudflared
sudo docker compose --project-directory /srv/polypack exec polypack /app/polypack-server db-space
sudo docker compose --project-directory /srv/polypack restart polypack
systemctl list-timers 'polypack-*'
journalctl -u polypack-backup.service -n 20
```

The operator's tools of DEPLOY_FLY.md (`db-space`, `db-space --vacuum`, `pieces-unpack`, `configs-unpack`) run as in the fifth line, where that page says `fly ssh console -C`. `.github/workflows/uptime.yml` asks the public address every 15 minutes.

**Read-only.** `MAINTENANCE=1` in `polypack.env` (on Fly.io: `fly secrets set MAINTENANCE=1`), then a restart, makes the site read-only: pages and reads of the API are answered as usual; submissions and the admin's changes are answered 503 with `Retry-After` (900 s, or `MAINTENANCE_RETRY_S`); the background migrations do not run and nothing else writes to the database. At that start the server also empties the write-ahead log into the database file and says so in its log (`[maintenance] the write-ahead log is empty: the database file alone is the whole database`). In that state, and only in it, `polypack.sqlite` can be copied as a plain file. At any other time the last writes are in `polypack.sqlite-wal`, also after the server has been stopped, and a copy of the one file without the other is not the database. A volunteer client sends a refused submission again three times, each after the `Retry-After`, so a result found during a pause of up to 45 minutes is still delivered; in a longer one it is dropped.

## Moving the site from Fly.io

The order below keeps every step reversible until the last, and puts the work that does not need the site to stop before the part that does.

### 1. The name first

The site's address is in every volunteer client (`DEFAULT_BASE` in `native/client/src/options.rs` and `apps/volunteer/src/options.ts`), on the volunteer page, in the scripts' defaults and in three workflows. `polypack.fly.dev` belongs to Fly.io and cannot point anywhere else. So the site takes its own name while it is still on Fly.io:

1. Add the domain to Fly.io (`fly certs add <name>`, then the DNS record it asks for, in Cloudflare as "DNS only"). The site answers on both names.
2. Change the address in the repository to the new name, and release the clients. From then on new downloads and updated clients use the new name, which moves with the site.
3. Leave `polypack.fly.dev` answering for as long as old clients are worth keeping. After the move it can only redirect (a small machine that answers 308 to the new name). Browsers and the Node client follow such a redirect; whether the native client (`ureq` 2) sends a submission again after one is **not known and has to be tried before relying on it** [SPEC]. The server's own gate (`VOLUNTEER_MIN_VERSION`, answer 426 with the address of the volunteer page) is the other way to move the remaining clients.

### 2. A rehearsal

With the home machine installed and its tunnel healthy, give the tunnel a second hostname for trials (`home.<name>`). Take one of the Mac's weekly copies, bring it to the server and put it in place:

```sh
scp polypack-2026-12-13-0400.sqlite.gz <you>@<server>:/tmp/
sudo /srv/polypack/bin/restore.sh --yes /tmp/polypack-2026-12-13-0400.sqlite.gz
```

Then try the site at the trial hostname: the records pages, a holder's page (the slowest read), a submission from the board, `/admin.html` with the home machine's token, a volunteer client with `--server https://home.<name>`, `/api/snapshot`, a nightly backup and a restore of it, a restart of the machine, the plug pulled. Note how long the restore and a cold holder's page take: they are the figures the cutover's timing rests on. Submissions made to the trial site are thrown away by the cutover.

### 3. The cutover

Needs the server with `MAINTENANCE` deployed on Fly.io, and a quiet hour. On the Mac, with `fly` signed in:

```sh
fly secrets set MAINTENANCE=1 -a polypack
fly logs -a polypack --no-tail | grep maintenance
fly ssh console -a polypack -C "ls -l /data"
fly ssh console -a polypack -C "sha256sum /data/polypack.sqlite"
```

The log must say that the write-ahead log is empty, and `polypack.sqlite-wal` must have length 0. Keep the checksum. Then copy the file through the Mac to the server, where a folder for it was made first (`sudo install -d -o <you> /srv/polypack/incoming`):

```sh
fly ssh console -q -a polypack -C "cat /data/polypack.sqlite" | ssh <you>@<server> "cat > /srv/polypack/incoming/polypack.sqlite"
fly ssh console -a polypack -C "sha256sum /data/polypack.sqlite"
ssh <you>@<server> sha256sum /srv/polypack/incoming/polypack.sqlite
```

All three checksums must be the same: the first two say that nothing changed on Fly.io while the copy ran, the third that the copy is whole. The time is the file's size over the speed of `fly ssh`, which this page does not know [CALC]:

| speed | 35 GB takes |
|---|---|
| 5 MB/s | 117 min |
| 10 MB/s | 58 min |
| 20 MB/s | 29 min |
| 50 MB/s | 12 min |

The weekly backup's log line "streamed … in … s" gives a lower bound for that speed. Past 45 minutes volunteers' results found meanwhile are dropped (see "Read-only"); `fly secrets set MAINTENANCE_RETRY_S=1200` beforehand stretches that to an hour. Then, on the server:

```sh
sudo /srv/polypack/bin/restore.sh --yes /srv/polypack/incoming/polypack.sqlite
```

which checks the file before it replaces the trial database (it needs room for the file twice more: 105 GB in all for 35 GB). Try the trial hostname once more. Then switch the name: in the tunnel's Public Hostname tab add the site's name with the service `http://polypack:8080`, which replaces the DNS record that pointed to Fly.io. The site is served from home and takes entries again.

**The way back**, for as long as Fly.io's machine and volume exist: point the DNS record at Fly.io again and `fly secrets unset MAINTENANCE`. Entries made at home since the switch are then not on Fly.io. So decide within a day or two, and leave Fly.io read-only meanwhile rather than writable.

### 4. Afterwards

- The repository: remove the job `deploy` from `ci.yml` and `fly.toml`'s part in the documentation, point `uptime.yml` and `trim.yml` at the new name (they follow from step 1), and switch the Mac's weekly backup to `POLYPACK_BACKUP_SSH`.
- Fly.io: once the home site has run for a week and a backup of it has been restored somewhere as a trial, scale the app down to the redirect, or remove it (`fly apps destroy` deletes the volume: take a last copy first).
- The records release is refreshed from the Mac's weekly copy as before.
