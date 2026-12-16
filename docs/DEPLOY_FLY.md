# Deploying PolyPack on Fly.io

PolyPack is one process (the Rust server, see "The server" below) that serves the built website and the API and keeps its data in one SQLite file. On [Fly.io](https://fly.io) it runs as a single small machine with a 1 GB volume for the database. The repository's `Dockerfile` and `fly.toml` describe that set-up; no Docker is needed on your own computer, because Fly builds the image.

Fly.io has no free tier and asks for a payment card. See <https://fly.io/docs/about/pricing/> for current prices of a `shared-cpu-2x` machine with 2 GB (the size `fly.toml` sets since 2026-11-19; it had 1 GB from 2026-10-31, until the server was killed for want of memory, and was a `shared-cpu-1x` with 512 MB before) and of volume storage.

## First deployment

Create an account at <https://fly.io> and add a card. Then, on a Mac with [Homebrew](https://brew.sh):

```sh
brew install flyctl
fly auth login
```

From the repository folder, register the app. Fly asks for a name, which must be unique across Fly and becomes the address `https://<name>.fly.dev`, and for a region. Decline any offer to add a database or to change the settings.

```sh
fly launch --copy-config --no-deploy
```

Create the admin password before the site is reachable. The second line shows it once: save it in a password manager. It is the password for `/admin.html`.

```sh
TOKEN=$(openssl rand -hex 32)
echo $TOKEN
fly secrets set ADMIN_TOKEN=$TOKEN
```

Deploy. The first deployment also creates the volume.

```sh
fly deploy
fly status
fly open
```

## Settings

| Where | Setting | Meaning |
|---|---|---|
| `fly.toml` | `app`, `primary_region` | Chosen at `fly launch`. |
| `fly.toml` | `CLIENT_IP_HEADER = "fly-client-ip"` | Rate limits apply to each visitor's address, as reported by Fly's proxy. |
| `fly.toml` | `[mounts]` | The volume holding `/data/polypack.sqlite`. It survives deployments and restarts. |
| `fly.toml` | `SNAPSHOT_DIR = "/data/snapshot"` | Where the server keeps the records snapshot's manifest (see below); it stores no other file there. |
| `fly.toml` | `[[vm]]` | Machine size. |
| secret | `ADMIN_TOKEN` | Admin password. Without one the admin page is switched off. |
| secret | `MAINTENANCE` | Optional. `fly secrets set MAINTENANCE=1` makes the site read-only (submissions and the admin's changes answered 503, nothing written to the database), which is the state in which the database file can be copied as a file; `fly secrets unset MAINTENANCE` ends it. See "Read-only" and "Moving the site from Fly.io" in [HOSTING_LINUX.md](HOSTING_LINUX.md). |
| secret | `SUBMIT_KEY` | Optional. A key of at least 32 characters for a submitter who needs more than an address's limits: submissions that carry it in the `X-Submit-Key` header count against 600 a minute and 20 s of verification a minute, for all its holders together. Without one, every submission with that header is refused (401). Create it like the admin password, with `openssl rand -hex 32`. |

Keep exactly one machine. The database is a single file on one volume, so a second machine would have its own, separate leaderboard:

```sh
fly scale count 1
```

## Updating

Every push to `main` runs the tests (`.github/workflows/ci.yml`); when they all pass, the same workflow deploys to Fly. It needs a repository secret `FLY_API_TOKEN` holding a deploy token for the app:

```sh
fly tokens create deploy -a <name> | gh secret set FLY_API_TOKEN
```

To deploy by hand instead:

```sh
fly deploy
```

`.github/workflows/uptime.yml` asks the site every 15 minutes whether it is healthy; GitHub reports a failed run by its usual notification. GitHub pauses scheduled workflows in a repository that has had no activity for 60 days.

## Moderation

`/admin.html`, with the admin token, lists entries that claim to beat a published value for review, and can remove any entry by its number.

## Records snapshot

Every night at 11:00 UTC (`SNAPSHOT_HOUR`) the server writes the snapshot's manifest, `/data/snapshot/manifest.json`, and nothing else on the volume: for each shape pair and each space with open problems, the file's name, its records and pieces, when its leaders were read (`as_of`) and a fingerprint of them. It serves the manifest at `/api/snapshot`. Each file named in it, one gzipped JSON file per shape pair and one per space for the other dimensions (`space-{space}.json.gz`, the site entries with their configurations), is **generated from the database when it is downloaded** at `/api/snapshot/{file}`, from the leaders at that moment (which may be newer than the manifest), and is not stored. Every Sunday, after the Mac's backup, the GitHub release `records` is refreshed from that copy of the database (`scripts/mirror-snapshot.ts`, see [The records release](#the-records-release)); the release is where to download everything at once. The format is on the API page.

Until 2026-11-07 (format 2) the server stored the files, 3.3 GB of gzipped coordinates next to a 6.9 GB database, growing by about a third of all new data, and filled the volume. Now the build reads only the leaders of each pair and space (no entry and no coordinates, one pair at a time, yielding to requests in between), so it takes seconds, and the manifest says when it has finished (`completed_at` equal to `generated_at`); the mirror waits for that. A file whose leaders are unchanged keeps its fingerprint and `as_of`, which is how the mirror skips it (it stores the `x-snapshot-fingerprint` header of the bytes it downloaded). **On start-up and after each build the server deletes every `*.json.gz` and `*.tmp` file in `SNAPSHOT_DIR`**, a hundred at a time, and logs how many files and bytes: the first start after the change frees the old files at once. When the manifest is missing, unfinished (a deploy cut the build short), of another format or more than a day old, the build starts 5 minutes after the server starts; until then `/api/snapshot` answers 404 for a manifest of format 2.

A download generates its file: it reads the leaders of the pair, then their entries about 1,000 pieces at a time, letting the event loop in after each step, and gzips them in zlib's own threads. A full pair (P from 1 to 500, 125,250 pieces) took about 0.45 s and made a 3.4 MB file, with a longest event-loop gap of 10 to 15 ms (measured 2026-11-07 on a Linux sandbox with the TypeScript server, `apps/server/test/snapshot.test.ts`) [CALC]. At most two files are generated at once, the others wait in order, and one address may fetch 20,000 files an hour (`SNAPSHOT_FILES_PER_HOUR`; the mirror's first run fetches at most 9,801 pairs and the space files, one at a time), and HEAD generates nothing. The mirror fetches every pair of each piece shape in which a fingerprint changed, since a piece shape is one file in the release.

## Looking after it

```sh
fly logs
fly status
fly volumes list
fly volumes snapshots list <volume id>
```

The server logs one line per submission, with its status, problem and time, in all and for the geometry check (`[submit] 200 4/4/11 1.32 ms, verification 0.87 ms`; never a name or an address). In every minute with a submission or an open live-update stream it adds one line with the counts by status, the percentiles of verification time, the leader changes, the open streams and the longest event-loop delay (`[load] last minute: …`). `fly logs | grep '\[load\]'` follows the load.

Each address may cause 4 s of verification a minute (`VERIFY_MS_PER_MINUTE` in `native/server/src/limits.rs`); IPv6 addresses count by their /64. While the event loop lags by more than 250 ms, submissions are answered 503 with `Retry-After`. The setting `OVERLOAD_DELAY_MS` changes that threshold, and `0` switches the refusal off.

Fly takes a daily snapshot of the volume and keeps it for a few days; see <https://fly.io/docs/volumes/snapshots/>. The volume lives on one server, so the snapshots are the only copy on Fly.

For a copy of your own, `deploy/fly/backup-to-mac.sh` streams the database to a Mac, or through it to a network share, and keeps it gzip-compressed, only the newest by default (four until 2026-11-15, when a backup reached 11 GB, then two until 2026-12-02, when the database reached 35 GB and two copies no longer fitted on the Mac). On the server, `polypack-server backup-dump` reads the database and sends it gzipped over `fly ssh`; nothing is written to the server's disk. It reads the entries a thousand rows at a time while the server goes on writing, then in one short read the rows added meanwhile, the list of rows that still exist and the small tables. No read lasts long, so the write-ahead log is emptied as usual during the backup (one read of the whole database took hours and let the log grow by everything written meanwhile). The copy is the database as it was when the dump ended, except that an entry changed in place during the dump (a moderator's edit or a verification decision, not a new leader) may be as it was before the change. On the Mac, `backup-rebuild.mjs` rebuilds the database from the stream, refuses a stream that was cut short or whose row counts differ from the dump's own, and checks the result before it is kept:

```sh
./deploy/fly/backup-to-mac.sh
./deploy/fly/backup-to-mac.sh install
```

The first takes a backup now; the second runs it every Sunday at 04:00 through launchd (a run missed while the Mac sleeps happens on wake). The schedule runs a copy of the backup scripts, which `install` puts in `~/Library/Application Support/PolyPack/backup`, so it does not depend on the branch the checkout is on; run `install` again after the scripts change. Backups go to `~/GitHub/PolyPack-backups/database` unless `POLYPACK_BACKUP_DIR` says otherwise, and the log to `~/Library/Logs/polypack-backup.log`. `install` records the settings it was run with (`POLYPACK_BACKUP_DIR`, `POLYPACK_BACKUP_SHARE`, `POLYPACK_BACKUP_KEEP`, `POLYPACK_MIRROR`, `POLYPACK_BACKUP_FLOOR_GB`, `POLYPACK_APP`) for the scheduled runs.

**On a network share** (since 2026-12-02, when a copy no longer fitted on the Mac beside the work): connect to the share once in the Finder (Go > Connect to Server) with its password saved in the keychain, then install with the folder on the share and the share's address, for example

```
POLYPACK_BACKUP_DIR=/Volumes/Backups/PolyPack-backups/database POLYPACK_BACKUP_SHARE=smb://nas.local/Backups ./deploy/fly/backup-to-mac.sh install
```

A run mounts the share when it is not mounted (the Finder's own mounting, with the keychain's password; it gives up after two minutes and keeps nothing). The stream and the compressed copy are written to the share; the rebuilt database, which is checked and from which the records release is refreshed, stays on the Mac's disk, because SQLite is not safe on a network share. So the Mac needs room for the database alone and the share for the stream or the copy, whichever is larger.

macOS does not let a script that launchd starts write to a network volume, so the job runs through a small app of its own, `PolyPack Backup.app` beside the installed script, which may once it is allowed. `install` makes the app and has it try a write on the share at once: macOS then asks whether "PolyPack Backup" may access files on a network volume; allow it (it is listed afterwards under System Settings, Privacy & Security, Files & Folders). If the write fails, `install` says so and stops. The app is kept as it is when installing again, since a changed app would have to be allowed again.

**Free space.** After each backup the sizes of the stream, the database and the copy are written to `.last-sizes` beside the backups. A run that does not have room for as much again, with `POLYPACK_BACKUP_FLOOR_GB` (5) to spare on each disk, stops before streaming; during the run, a step that would leave less than that free is stopped. Either way nothing is kept, and the older copies stay. Reading the whole database, at low CPU priority, took 3.6 hours for 1.8 million entries on 2026-11-08 and draws on the machine's CPU allowance for that long; the last line of the log says how many chunks were read and how long the last read was open. Copying the file directly (`fly ssh sftp get /data/polypack.sqlite`) while the server writes can give an inconsistent file, and even from a stopped server the file lacks the last writes, which stay in `polypack.sqlite-wal`; only a read-only site's file is whole (`MAINTENANCE`, above).

To restore from such a backup: `gunzip` it, upload it with `fly ssh sftp shell` (`put polypack-….sqlite /data/restore.sqlite`), then in `fly ssh console` replace the database and its journal, and restart. Entries submitted between the replacement and the restart are lost. The upload needs free space on the volume as large as the backup; if the volume is too full, move the broken database off it first.

```sh
mv /data/restore.sqlite /data/polypack.sqlite && rm -f /data/polypack.sqlite-wal /data/polypack.sqlite-shm
fly machine restart
```

The first line runs on the server (in `fly ssh console`), the second on your Mac.

## The records release

The GitHub release `records` holds the whole snapshot, one gzipped file per piece shape (`n-{N}.json.gz`) and per space, and a `manifest.json` with their fingerprints. Until 2026-11-14 the workflow `.github/workflows/records.yml` refreshed it every night from the site. Since every piece shape then changed every day, each run fetched every file, about 3 GB of the site's outbound data a night (the hourly `fly_edge_data_out` of `iad`, where GitHub's runners are, about 18 of the site's 73 GB in the week to 2026-11-15), and stopped at its 90-minute limit after 47 of the 99 piece shapes. Its progress is written only at the end, so every night began again with the same files, and the others stayed as they were on 2026-11-07. The workflow is now run by hand only.

Now the Mac refreshes it every week from its backup, which reaches the Mac over Fly's private network: `backup-to-mac.sh`, once the copy is kept, runs `deploy/fly/mirror-from-backup.sh` on the unzipped copy. That starts the Rust server on the copy, listening on `127.0.0.1` only (port `POLYPACK_MIRROR_PORT`, 18788) and without the site's secrets, waits for the snapshot manifest it builds 5 minutes after it starts, and runs `scripts/mirror-snapshot.ts` against it (`POLYPACK_SOURCE`). The files are generated by the site's own code, and the release notes give the time the dump ended (`as_of` of `backup-rebuild.mjs`) and name the site, not the Mac. A failed refresh is logged and leaves the backup as it is; `POLYPACK_MIRROR=0` skips it.

`backup-to-mac.sh install` builds the server with `cargo` and puts it, the `data/` files the deployed image holds (the Dockerfile's `COPY data/…` lines) and `mirror-snapshot.ts` in `mirror/` beside the scheduled scripts. Without `cargo` the backup is scheduled as before, without the refresh. Run `install` again after a change to the server or to `data/`, or the release is generated by the older build. The upload uses `gh`, signed in on the Mac with write access to the repository. To refresh the release by hand from a copy, from a checkout with the server built (`cargo build --release -p polypack-server` in `native/`):

```sh
./deploy/fly/mirror-from-backup.sh /path/to/copy.sqlite
```

The server writes to the copy it runs on, so give it one that is not kept.

## The unit change (2026-10-27)

This was done once, in October 2026, and is kept as the record of how. `scripts/units-migrate.ts`, named below, ran the TypeScript server's conversion and was removed with that server in December 2026 (`git log -- scripts/units-migrate.ts` finds it); the Rust server still converts an old database at start-up.

Disk and ball pieces now have diameter 1 (they had radius 1), and circle and ball containers are scored by their diameter (they were scored by their radius). Every stored entry of an affected problem is the old one scaled by a power of two, so the conversion is exact and reversible. The classes and factors are listed at the top of `native/server/src/store/units_migration.rs`; in short, 2D disks in a polygon halve score and pieces, disks in a circle keep their score and halve their pieces, polygons in a circle double their score, and the spaces' disk and ball entries convert the same way (curved disks at K other than 0 have no equivalent and are set aside in `space_entries_units_archive`, which the reverse restores).

The server converts by itself at start-up: one `BEGIN IMMEDIATE` transaction, before it listens, that rewrites the scores, pieces, `literature_value`, `strict_check.certifiedSize` and the spaces' `config` of the affected rows and sets `meta.units_epoch = 2` in the same transaction. A crash leaves all old or all new, a second start does nothing, and a new database starts at 2. Leaders and ranks are read from the rows, so they are consistent as soon as it commits. The log says `units: converted to diameter units in N ms` with the counts. On the 1.3 GB backup of 2026-10-27 (182,480 rows, 18,548 of them affected) it took about 0.8 s [CALC].

Before deploying:

1. Take a backup (`./deploy/fly/backup-to-mac.sh`), and avoid the nightly jobs (trim at 10:30 UTC, the records mirror).
2. Dry-run the conversion on a copy of the volume file, never on the live file: `npx tsx scripts/units-migrate.ts --dry-run <copy>`. It converts inside a transaction, checks row counts, that every leader keeps its id, that the real validators accept every converted 2D row (and a sample of the spaces' entries) with the stored score, that a second run changes nothing and that the reverse restores every row bit for bit, prints five entries before and after, and rolls back.
3. Deploy the image that holds the converted `data/*` (the server reads `data/records.json` at start-up, so data and database must switch together).
4. Rebuild the snapshot (format 2, every file written again, `units: "diameter"` in the manifest) and run `scripts/mirror-snapshot.ts` once; it reads a format 1 or 2 release manifest and uploads every changed file.
5. Smoke tests: `GET /api` says `conventions.version` 2; a disk submission without `"units": "diameter"` answers 426; a request with `User-Agent: polypack-volunteer/0.1.x` to a disk problem answers 426.

Rollback: redeploy the previous image and run `npx tsx scripts/units-migrate.ts --reverse <database file>` with the server stopped (it sets `units_epoch` to 1), or restore the backup if no new entry was accepted. Entries made after the conversion at curved K other than 0 for disks (new problems in the new units) go to the archive with epoch 2 and return if the conversion is run again.

## Database size

Since 2026-10-18 the server keeps the database small in two ways:

- **Only the leader of each problem is kept.** Every other entry is deleted as soon as it is overtaken, row and name included. The one exception is a leader that awaits review: the best entry that is not pending is kept behind it, so that rejecting the claim gives the problem its previous record back. A rejected or removed entry is deleted.
- **Pieces are stored as binary.** Each piece takes 24 bytes (three 8-byte numbers) instead of about 74 bytes of JSON text, and comes back exactly as it was sent.

Since 2026-11-14 the binary pieces are also compressed, without loss; see [Packed pieces](#packed-pieces-2026-11-14) below.

### The migration of existing rows

Rows written before this version are converted in the background by the server itself, so nothing needs to be run by hand. Every second the server takes the next 100 rows by id. It deletes the rows their problem no longer keeps, converts the pieces of the rest, and records how far it got. It does this in one short transaction, and the requests in between are served as usual. After a restart or a deployment it carries on where it stopped. The log shows one line when it starts, one a minute while it runs, and one when it is complete:

```sh
fly logs | grep '\[pieces\]'
```

Two settings (as `fly secrets set` or in `[env]` of `fly.toml`) change its pace: `PIECES_MIGRATION_BATCH`, the rows per step (100; `0` switches it off), and `PIECES_MIGRATION_PAUSE_MS`, the pause between steps (1000). On a synthetic database with three entries per problem, a step of 100 rows took 16 ms (median; 37 ms at most) on an Apple Silicon Mac [CALC]. On Fly's shared CPU it is slower, by an amount not yet measured. A dry run on a copy of the live database of 2026-10-18 (212,394 rows over 179,010 problems) took about 2,116 steps, 24 ms each (median; 92 ms at most), 52 s of work on a Mac, so about 36 minutes at the default pause [CALC]. It kept every problem's leader with the same id and score and its pieces bit for bit, and deleted 33,385 rows [CALC].

Take a backup (`./deploy/fly/backup-to-mac.sh`) before deploying this version. **There is no way back to an older version afterwards**: older versions read pieces only as JSON text, and the deleted rows are gone. To go back, restore that backup; entries submitted since are then lost.

### How much it frees

(Measured with `scripts/measure-storage.ts`, which used the TypeScript server's store and was removed with it in December 2026.)

On a synthetic copy (`npx tsx scripts/measure-storage.ts --problems 3000`: 9,000 rows, three entries per problem, P from 50 to 500, 74.5 bytes of JSON per piece) [CALC]:

| | rows | in use | per original row |
|---|---|---|---|
| before | 9,000 | 193.7 MB | 21.5 kB |
| after the migration | 3,028 | 24.8 MB | 2.75 kB (12.8%) |
| after VACUUM | 3,028 | 23.5 MB (file) | |

What remains is about 24 bytes per piece of each leader, plus about 1.5 kB per row for the other columns and the index. The live database held about 1.19 entries per problem, not three: in the dry run on its copy of 2026-10-18, the pages in use fell from 4,392 MB to 1,408 MB (pieces from 3,310 MB to 1,073 MB), and VACUUM then gave a 1,309 MB file in 21.5 s on a Mac [CALC]. `db-space` below reports the real figures.

### Checking and reclaiming the space

SQLite reuses the pages freed by deleted and shrunk rows for new ones, so after the migration the file stops growing until that free space is used up. It shrinks only if an operator runs `VACUUM`; the server never does. To see how the file is used:

```sh
fly ssh console -C "/app/polypack-server db-space"
```

It prints JSON and changes nothing. `page_count × page_size` is the file, `freelist_count × page_size` the free part (`free_in_file_mb`), `in_use_mb` the rest, `disk_free_mb` the room left on the volume, and `migration` how far the migration is (`done`, and `cursor` against `last_id`).

The weekly backup streams the database and needs no room on the volume, and it reads in chunks, so the write-ahead log is emptied while it runs. The migration changes entries in place, which a backup taken meanwhile may miss (see the backup above), so take the backup before or after the migration, not during it.

To give the free pages back to the volume, optionally and once the migration is complete:

```sh
fly ssh console -C "/app/polypack-server db-space --vacuum"
```

It refuses to start before the migrations (of the pieces and, since 2026-12-02, of the configurations) are complete, or with less free disk than about twice the pages in use (a temporary copy next to the database, and the write-ahead log). While it runs, the site keeps answering, but submissions fail with HTTP 500 (the database is busy). `scripts/batch-search.ts` tries a failed submission again for about two minutes, and running the same command again sends what is still missing. Run it at a quiet time, and not while a backup runs. On the synthetic copy it took a fraction of a second; on the live volume it will take longer, by an amount not yet measured. Its output gives the figures before and after. Take a new backup afterwards.

## Packed pieces (2026-11-14)

The pieces of an entry are stored compressed ("packed") when that is shorter: the x, y and angle values are grouped (every x, then every y, then every angle) and compressed with zstd at level 3. Every number comes back bit for bit, and nothing that reads the site changes: the API, the live updates and the snapshot are made from the unpacked numbers. `native/server/src/store/pieces.rs` describes the stored form; both servers wrote the same bytes.

**What it saves** [CALC]. On a copy of the live database of 2026-11-08 (1,807,576 entries), converted by the Rust server on a Mac:

| | before | after |
|---|---|---|
| pieces | 6,733 MB | 3,777 MB (56.1%) |
| entries packed | | 1,221,935; the other 585,641 (mostly under 100 pieces, 8% of the bytes) are no shorter packed and stay as they were |
| free for reuse in the 9,133 MB file | 0 | 2,022 MB |

The conversion took 171.5 s of work, and afterwards every entry held the same numbers as before, read back by the TypeScript. How well an entry packs depends on its numbers: lattice-like arrangements pack to about 27%, arrangements with no repeated value to about 75%. The file does not shrink by itself; SQLite reuses the freed pages for new entries, so the file stops growing until they are used up (see [Checking and reclaiming the space](#checking-and-reclaiming-the-space)).

**The migration.** New entries are packed as they arrive. Existing ones are converted by the same background migration as in 2026-10 (see [The migration of existing rows](#the-migration-of-existing-rows)): 100 rows a second by default, in short transactions, resumed after a restart, with `[pieces]` lines in the log and the same two settings, `PIECES_MIGRATION_BATCH` and `PIECES_MIGRATION_PAUSE_MS`. Its progress is kept under new names (`pieces_packed_cursor` and `pieces_packed` in the `meta` table), so it starts from the first row on the first start of this version. At the default pace 3 million rows take about 9 hours [CALC]. `db-space` reports how far it is.

**Deploying it.** Take a backup first (`./deploy/fly/backup-to-mac.sh`). To watch new entries being packed for a while before the old ones are converted, deploy with the migration switched off and switch it on later:

```sh
fly secrets set PIECES_MIGRATION_BATCH=0
fly secrets unset PIECES_MIGRATION_BATCH
```

**Going back.** A server from before this version answers 500 for every packed entry, so the entries must be unpacked before or right after such a server is deployed again. `pieces-unpack` does that; without `--write` it only counts:

```sh
fly ssh console -C "/app/polypack-server pieces-unpack --write"
```

It needs the room that packing saved, so check `disk_free_mb` of `db-space` first. The older server's image does not have the tool, so run it from the current image before deploying the older server, with the migration switched off (`fly secrets set PIECES_MIGRATION_BATCH=0`, so that the current server does not pack the entries again behind it), and deploy the older server right after; entries submitted in between are packed, so count again (without `--write`) before the older server goes up and run it again if some are.

**Damage.** A packed value carries the length and the CRC-32 of the numbers it holds. One that is cut short or changed on disk is refused (the routes that read the entry answer 500) instead of being read as other pieces.

## Packed configurations (2026-12-02)

On 2026-12-02 the volume (then 40 GB) was full: a 35 GB database and a 4 GB write-ahead log. The polygon entries were packed already (above), but the configurations of the space entries were still stored as JSON text, about 33 kB per 3D-in-3D entry. The volume was extended to 60 GB (`fly volumes extend`, without a restart), and two changes followed.

**Configurations packed.** The `config` of a space entry is now stored compressed when that is shorter: the UTF-8 bytes of the same JSON text in one zstd frame at level 3, behind a tag byte, their length and their CRC-32 (`native/server/src/store/space_config.rs`; both servers wrote the same bytes). It reads back as the same text, character for character, so nothing that reads the site changes. On 191 entries sampled from every space on 2026-12-02 the packed form is 38.7% of the text [CALC]: 35.6% for 3D in 3D, which holds most of the bytes, 24% to 49% for the others. Turning the numbers into doubles before compressing gave 32.3%, not worth a second encoding of every space's configuration. A small configuration that packing would not shorten stays text.

**The migration.** New entries are packed as they arrive. Existing ones are packed by the same background run as the pieces, right after them: `[configs]` lines in the log, the same pace and the same two settings (`PIECES_MIGRATION_BATCH`, 0 switching both off, and `PIECES_MIGRATION_PAUSE_MS`), its progress under `configs_packed_cursor` and `configs_packed` in the `meta` table, and `configs_migration` in the report of `db-space`. It runs inside the server because the server does not wait for another writer (its `busy_timeout` is 0): a separate script packing rows while the site runs would make submissions fail. Pages freed by the shorter rows are reused for new entries, so the file stops growing until they are used up; `--vacuum` gives them back to the disk once both migrations are complete (see [Checking and reclaiming the space](#checking-and-reclaiming-the-space)).

**The write-ahead log capped.** SQLite empties the log at each checkpoint but keeps the file at its largest size; a long read had let it reach 4 GB. Both servers now set `PRAGMA journal_size_limit` to 64 MiB, so the file is cut back to that size once a checkpoint has emptied it.

**Going back.** A server from before this version cannot read a packed configuration (its routes answer 500 for such an entry), so the configurations must be unpacked before or right after such a server is deployed again. `configs-unpack` does that; without `--write` it only counts:

```sh
fly ssh console -C "/app/polypack-server configs-unpack --write"
```

It needs the room that packing saved, so check `disk_free_mb` of `db-space` first, and run it as described for the pieces above (from the current image, with the migration switched off, just before the older server is deployed). The units conversion of 2026-10-27 and its rollback tools read configurations as text only; unpack them first before running those tools again.

## The server

The deployed server is `native/server`, written in Rust; its geometry checks run on every core. It replaced a server written in TypeScript (`apps/server`, retired in December 2026), with the same routes, answers, database and log lines: `native/PORTING.md` says what "the same" meant and lists the few differences that were meant. `Dockerfile` builds its image, which holds no Node: the operator's tools are subcommands of the server's binary (above).

CI holds the server to the answers the TypeScript server gave: `native/tools/serverdiff` replays its scenarios against the Rust server and fails on any difference from the recorded transcripts (job `rust`), and the TypeScript server's own tests run against it (`native/server/http-tests`). A change of behaviour that is meant is recorded anew (`native/tools/serverdiff/README.md`, "Golden files"). CI also builds the image and tries it before a deploy (`deploy/fly/image-smoke.sh`, job `image`).

After a deployment, `fly logs` shows eight `[spaces]` lines (one per family's catalogue), then `PolyPack server on http://localhost:8080 (...)`, and `https://polypack.fly.dev/api/health` answers `{"ok":true}`.

To go back to an earlier release, `fly releases --image` lists the earlier images, and `fly deploy --image <one of them>` starts one without building. The next merge to `main` deploys `Dockerfile` again. A release from before 2026-12-02 cannot read packed configurations, and one from before 2026-11-14 cannot read packed pieces: unpack them first (above).

For the operator: the server must start in `/app` (the image sets it); it uses one thread per core for the checks, so the minute's `[load]` line reports, in the words "event loop delay up to N ms", the longest wait of a submission for a free core; submissions are refused with 503 only when every core is busy; and on a deploy it finishes the answers under way before it stops, for at most two seconds.

## Your own domain

```sh
fly certs add polypack.example.com
```

Fly then shows the DNS records to create at your domain's registrar.

## Removing it

```sh
fly apps destroy <name>
```

This deletes the machine and the volume, including the database.
