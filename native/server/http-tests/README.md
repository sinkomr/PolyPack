# The TypeScript server's tests, run against the Rust server

This folder holds the tests of `apps/server/test` (the TypeScript server that the Rust server in `native/server`
replaced), carried over so that their assertions do not disappear with `apps/server`. Each test that can be asked
over HTTP starts the release build of `polypack-server` (`test-support/rust-server.ts`: `createApp` returns
`{ request, url, control, stop }`, the shape of Hono's `app.request`) and sends it the same requests, with the
same assertions. A test that needs the server's insides is a Rust test; a test that pinned something the Rust
server already pins elsewhere is named in the table below, with the place; a test of machinery that only the
TypeScript server had is dropped, with the reason. The table is complete: every `it(...)` of `apps/server/test`
(339 cases; an `it.each` or a loop over the files of `data/corpus` is one row) is in it.

## Running

```
cd native && cargo build --release -p polypack-server
npm run test:server
```

`vitest.server.config.ts` includes `native/server/http-tests/**/*.test.ts` (and the other tests that start the
server). The folder alone: `npx vitest run --config vitest.server.config.ts native/server/http-tests`; about 80 s
on an eight-core Mac, the files running side by side, and about a second for each server started. Type check:
`npx tsc -p native/server/http-tests`. The Rust tests that were added for cases that HTTP cannot reach:
`cd native && cargo test -p polypack-server --release`.

## What is here

| file | what it is |
| --- | --- |
| `*.test.ts` | the tests of `apps/server/test` of the same name, over HTTP |
| `support.ts` | a database the test fills before the server opens it (`seeded`, `Prefilled`, `insertRow`, `insertSpaceRow`), the administrator's routes (`adminPost`) |
| `spaces-root.ts` | a `spacesRoot` for the server whose `data/` is the repository's except for one space's records file, which the test changes (the TypeScript tests built a `SpacesIndex` with a weaker research record, say) |
| `units.ts` | `withUnits`, as in `apps/server/test/units.ts` |

Where a TypeScript test called the store (`store.insert`, `store.spaceSubmit`) before the app existed, the rows go
into the database file with `node:sqlite` while no server has it open: the server makes the schema (first start),
stops, the test writes its rows (tallies dropped, so that the server counts them again), and the server starts
again on the file, as it does for a database of an older version. Where a test read the store afterwards, it reads
the routes (or the file, for `holder_peaks`). The ids of such rows are 1, 2, ... in the order of the inserts.

`test-support/rust-server.ts` was extended with: `spacesRoot`, `holdersChunk`, `holderChunk`, `unitsGate`,
`clockOffsetMs`, `loopDelayMs`, `statsFlushMs` (options of the server's options file), `submitKey` (SUBMIT_KEY),
`testOptions` and `env` (any further field or variable), and `control({ clockOffsetMs, loopDelayMs, flushStats })`
for `POST /__test/control`.

## What differs from the TypeScript tests, and why

The assertions are the TypeScript ones except where the list below says so. Every difference is of the test's
setting, not of the server's answers.

- **Catalogues.** The TypeScript tests gave the server their own `SpacesIndex` (a research record made weaker, a
  catalogue without a domain). The Rust server reads `data/<space>/records.json` of a `spacesRoot`, so each such
  test writes the changed records file (`spaces-root.ts`). The torus then has its own domain: `spaces-no-record`
  states the domain's area bound (`sqrt(pi/2)`, label "area bound") for torus/sq/0/2 and for every other id of the
  domain, where the test's stub domain knew a bound for that one id only and ended at P = 49 (so `torus/sq/0/501`
  is the id outside the domain, and the same in `spaces.test.ts`). The Rust server's own `torus/sq/0/2` is the
  proven optimum, so `spaces.test.ts` opens it as the TypeScript test did.
- **Clock.** The server's clock is the system clock plus an offset (`/__test/control`); it runs on after it is
  set. A test that stopped the clock at a second (`computed_at` of `/api/holder`) compares with the hour it set,
  and sets times 5 s past the age it means to cross.
- **Event-loop probes and hooks.** A test that measured the longest gap of the event loop, read the slices of a
  check from the `onCheck` hook, counted the calls of a wrapped store or of `JSON.stringify`, or let a mocked store
  call wait for a gate is not carried over as it was: the Rust server has no event loop to hold. The HTTP part of
  each such test is kept; the rest is a row marked B, C or D below, and the cases that nothing pins are listed under
  "Not pinned".
- **Compression.** The HTTP client unpacks a gzip body itself and always asks for gzip unless told otherwise, so a
  test that gunzipped, or that read the answer of a client with no Accept-Encoding, asks with `identity` or reads
  `content-length`.
- **Sine and cosine.** `load.test.ts` ("match the reference on fuzzed boards") compares the score bit for bit with
  the one the geometry package computes. The Rust server computes sine and cosine as Node 24 on Linux does
  (`native/PORTING.md`, "What the same means"); on a Mac, Node differs in their last digits, which boards at
  offsets of 1e5 magnify to about 1e-10. The comparison is bit for bit where `process.platform` is `linux` and to
  1e-9 relative elsewhere (the only departure that PORTING.md names as intended).
- **Overload and limits.** `limits.overloadDelayMs` is 250 as in the TypeScript default where a test asks for the
  503 (the test harness otherwise sets `OVERLOAD_DELAY_MS=0`); the delay itself is `loopDelayMs`.

## Not pinned

Cases of the TypeScript tests whose subject is a race that was staged with a mocked store call, and for which the
Rust server has code but no test (rows marked D with "NOT PINNED" below): a leader overtaken while a snapshot file
is generated (pair and space), and a submission or an administrator's change arriving between two pages of one
`/api/holder` answer (three tests). Staging them needs a hook between two reads of one request; the Rust store
has a statement tracer (`db().set_tracer`), but it runs inside the store's lock, so it cannot let another request
in at that point.

## Counts

| file | A over HTTP | B already covered | C ported to Rust | D dropped | cases |
| --- | ---: | ---: | ---: | ---: | ---: |
| `api.test.ts` | 75 | 12 | 4 | 9 | 100 |
| `events.test.ts` | 7 | 0 | 0 | 0 | 7 |
| `holder-perf.test.ts` | 1 | 0 | 0 | 0 | 1 |
| `holders-dimensions.test.ts` | 6 | 3 | 0 | 0 | 9 |
| `leaders.test.ts` | 7 | 1 | 0 | 0 | 8 |
| `load.test.ts` | 10 | 2 | 0 | 1 | 13 |
| `name-filter.test.ts` | 0 | 3 | 0 | 0 | 3 |
| `pieces.test.ts` | 0 | 13 | 0 | 0 | 13 |
| `snapshot.test.ts` | 21 | 2 | 3 | 4 | 30 |
| `space-config.test.ts` | 0 | 8 | 0 | 0 | 8 |
| `spaces-boundary-containers.test.ts` | 9 | 0 | 0 | 0 | 9 |
| `spaces-boundary-ncube.test.ts` | 11 | 0 | 0 | 0 | 11 |
| `spaces-boundary-nd.test.ts` | 9 | 0 | 0 | 0 | 9 |
| `spaces-boundary-solids.test.ts` | 6 | 0 | 0 | 0 | 6 |
| `spaces-boundary.test.ts` | 9 | 0 | 0 | 0 | 9 |
| `spaces-ndim.test.ts` | 6 | 1 | 0 | 0 | 7 |
| `spaces-no-record.test.ts` | 6 | 0 | 0 | 0 | 6 |
| `spaces.test.ts` | 54 | 3 | 0 | 0 | 57 |
| `sqlite-store.test.ts` | 0 | 15 | 0 | 0 | 15 |
| `storage-diet.review.test.ts` | 0 | 3 | 0 | 0 | 3 |
| `units-gate.test.ts` | 9 | 0 | 0 | 0 | 9 |
| `units-migration.test.ts` | 0 | 6 | 0 | 0 | 6 |
| **all** | 246 | 72 | 7 | 14 | 339 |

## Every test

"Where" says where the test lives now (A: a test of this folder, by its file; B: the Rust test or the serverdiff scenario that pins the same; C: the Rust test written for it; D: why it is dropped).

| file | test | outcome | where |
| --- | --- | :-: | --- |
| `api.test.ts` | POST /api/submit > accepts a valid packing and stores the server-computed score | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | POST /api/submit > scores the container at the phi sent and does not look for a better one | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | POST /api/submit > rejects overlaps, wrong counts and malformed bodies with reasons | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | POST /api/submit > caps the payload size | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | POST /api/submit > sanitizes names and notes | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | POST /api/submit > rate-limits by address, not by name | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the submit key > has the address's limits five times over by default | B | `native/server/tests/app.rs::the_submit_key_has_the_addresss_limits_five_times_over (added)`; constants of limits.rs |
| `api.test.ts` | the submit key > counts against the key's limit instead of the address's | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the submit key > is one limit for every address that sends it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the submit key > refuses a key that is not the server's and counts it against the address | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the submit key > refuses every key on a server that has none | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the submit key > has its own verification budget | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | how a submission was found > stores the method and its settings, and returns them only with the full entry | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | how a submission was found > records an edited optimizer result, one's own software and a hand-made entry | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | how a submission was found > records the client that ran a PolyPack optimizer | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | how a submission was found > accepts the legacy agent field unchanged and ignores it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | how a submission was found > accepts every registered method with its default parameters | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | how a submission was found > refuses wrong values with a reason and stores nothing | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api > serves the documentation page | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api > lists exactly the registered search methods | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | leaderboard > keeps and shows only the best entry, and counts every submission | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | leaderboard > sends a live event when a problem gets a new leader | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | leaderboard > keeps the earliest of equally good entries as the leader | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | leaderboard > measures a new entry against the leader alone, since nothing else is kept | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | store: the leader per problem > applies the tie rule to every P, with and without pending entries | C | `native/server/src/store/tests/api_store.rs::applies_the_tie_rule_to_every_p_with_and_without_pending_entries`; added |
| `api.test.ts` | store: the leader per problem > lists the leaders in pages that join up to the listing of all of them | C | `native/server/src/store/tests/api_store.rs::lists_the_leaders_in_pages_that_join_up_to_the_listing_of_all_of_them`; added |
| `api.test.ts` | store: the leader per problem > keeps the leader alone, also when it is not first by score | C | `native/server/src/store/tests/api_store.rs::keeps_the_leader_alone_also_when_it_is_not_first_by_score`; added |
| `api.test.ts` | store: the leader per problem > prunes a database written before pruning existed, keeping its counts | A | `native/server/http-tests/api.test.ts`; "a database of an older version": the old database is written with node:sqlite and opened by the server |
| `api.test.ts` | store: the leader per problem > adds the found-with columns to a database created before them; old rows read back as not recorded | A | `native/server/http-tests/api.test.ts`; "a database of an older version" |
| `api.test.ts` | problems with a proven optimum > closes proven records and tilings, and nothing else | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | problems with a proven optimum > refuses submissions with 409 and stores nothing | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | problems with a proven optimum > leaves unrefereed proofs, best-known values and problems without a record open | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | problems with a proven optimum > no longer lists entries that were stored before the problem was closed | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | submissions that beat the literature > are accepted as pending, logged, strictly re-verified and reviewable | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | submissions that beat the literature > lets the admin correct an entry's name, note and provenance, never its packing | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | submissions that beat the literature > lets the admin remove an ordinary entry, which no review applies to | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | only the leader is kept > leaves a problem that loses its only entry to its published value, in every listing | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | only the leader is kept > keeps the best reviewed entry behind a pending leader, which leads again when the claim is rejected | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | only the leader is kept > keeps the confirmed claim alone | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | only the leader is kept > keeps one claim at a time, the leading one, with the reviewed entry behind it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | only the leader is kept > follows the tie rule in what it keeps | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > prefers a verified site entry only when it is at least as good as the published value | B | `native/server/tests/app.rs::shares_and_sources`; atlasSource |
| `api.test.ts` | GET /api/atlas > draws a pending entry only when nothing else can be drawn | B | `native/server/tests/app.rs::shares_and_sources`; atlasSource |
| `api.test.ts` | GET /api/atlas > returns the single best drawable packing per P | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > marks pending entries and never shows rejected ones | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > never lets a pending entry stand in for a verified one | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > keeps the records listing current although answers are cached | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > bounds the range and the payload | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > caps the ids of one store lookup | C | `native/server/src/store/tests/api_store.rs::caps_the_ids_of_one_store_lookup`; added |
| `api.test.ts` | GET /api/atlas > compresses the coordinates for clients that accept it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/atlas > is documented | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders > counts the leader of every open problem by its exact name | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders > follows every change although answers are kept | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders > is documented, as current | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > lists a name whose only lead was taken, at zero with its peak, after those that lead | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > never lowers a peak when records fall, and raises it when records exceed it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > keeps a name that leads only pending claims as before, and counts its peak when they are confirmed | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > keeps the peaks across a restart, and lists a name at zero after it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > starts the peak of a name at the records it has when the peaks begin, and stores it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > takes peaks known from earlier lists from an administrator, raising and never lowering them | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > follows an administrator's removal and edit that move leaders | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holders: peaks > goes on when a peak cannot be stored, and stores it with the next one | B | `native/server/tests/app.rs::a_failing_store_loses_no_peak_and_no_count` |
| `api.test.ts` | GET /api/holders: peaks > lists the names at zero again after counts that were started over | B | `native/server/tests/app.rs::a_failing_store_loses_no_peak_and_no_count` |
| `api.test.ts` | GET /api/holders: the counts kept > equals the count of all leaders at once after every few changes | B | `native/server/tests/app.rs::the_kept_counts_equal_a_count_of_all_leaders_after_any_walk`; the walk of seeds, with the first count begun at different steps; the first of its two chunk sizes steps by 3 |
| `api.test.ts` | GET /api/holders: the counts kept > reads no table again once the counts are built, however entries keep changing | B | `native/server/tests/app.rs::kept_answers_read_no_table_again` |
| `api.test.ts` | GET /api/holders: the counts kept > keeps the answer until the counts change | D | counted the calls of JSON.stringify to see that an answer was built once; the behaviour (answers follow every change, are kept otherwise) is the A test "follows every change although answers are kept" and native/server/tests/app.rs::kept_answers_read_no_table_again |
| `api.test.ts` | GET /api/holders: the counts kept > builds in steps that let the event loop in between, and requests that arrive meanwhile share them | B | `native/server/tests/app.rs::changes_during_the_first_count_are_counted_once`; its comment names this test: builds in steps, requests that arrive meanwhile share them |
| `api.test.ts` | GET /api/holders: the counts kept > counts a change made during the build once, where the build has been, is, and has yet to go | B | `native/server/tests/app.rs::changes_during_the_first_count_are_counted_once` |
| `api.test.ts` | GET /api/holders: the counts kept > counts changes that arrive together while a store over a network is read | D | a store that answers after a network round trip (a Proxy that waits a turn of the event loop); the Rust store is a local SQLite behind a mutex |
| `api.test.ts` | GET /api/holders: the counts kept > counts again from the start after a change it could not follow | B | `native/server/tests/app.rs::a_failing_store_loses_no_peak_and_no_count` |
| `api.test.ts` | GET /api/holders: the counts kept > gives a leader's share of its name's counts | B | `native/server/tests/app.rs::shares_and_sources` |
| `api.test.ts` | GET /api/holder > gives what a name leads by pair of shapes, with the totals of its row in /api/holders | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > does not give a problem to a name that has an entry in it but does not lead it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > matches the name exactly, whatever its characters | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > answers an unknown name with zeros, and refuses a missing, empty or too long one | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > is documented, with its age | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > compresses a long answer for clients that accept it | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > the answers that are kept > are given as they were made for 15 minutes, whatever is submitted meanwhile, then made again once | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > the answers that are kept > are given when another name has taken a lead, until they are older than 15 minutes | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > the answers that are kept > are made again once in 15 minutes for a name that submits all the time | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > the answers that are kept > are forgotten at once, for every name, when an administrator reviews, edits or removes an entry | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > the answers that are kept > are made once for the requests that arrive while they are made | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/holder > the answers that are kept > are 32 at most, the ones asked longest ago going first | B | `native/server/tests/app.rs::a_holders_answer_is_kept_for_fifteen_minutes`; its last part: 32 names at most, the one asked longest ago going first |
| `api.test.ts` | GET /api/holder > the answers that are kept > are given as they were made when a submission came while one was made | D | a submission arriving between two pages of one /api/holder answer, made by a mocked store call. NOT PINNED: the Rust answer is made in pages with the store free between them (pool::blocking), and no test interleaves a submission with them |
| `api.test.ts` | GET /api/holder > the answers that are kept > when an administrator's change comes while one is made > do not keep the answer being made | D | an administrator's removal arriving between two pages of one /api/holder answer (mocked store call). NOT PINNED, see "are given as they were made when a submission came while one was made" |
| `api.test.ts` | GET /api/holder > the answers that are kept > when an administrator's change comes while one is made > are not waited for by a request that comes after the change | D | same as the one before. NOT PINNED |
| `api.test.ts` | GET /api/holder > the answers that are kept > let the event loop in between pages | D | the TypeScript event loop is let in between pages; the Rust server answers on threads of its own |
| `api.test.ts` | GET /api/holder > the answers that are kept > equal the rows of /api/holders after a random walk of submissions and changes | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the API page > documents the snapshot and invites volunteers, with a link to their page | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | the volunteer work list > was removed: GET /api/targets is not a route | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | client and server agree on the corpus > <each file of data/corpus: 10 cases> | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/records/pairs > lists the pairs with a published value or a listed entry, and follows new entries | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/records/pairs > reads the store once, however many entries arrive after | A | `native/server/http-tests/api.test.ts`; without the count of the store's `pairs` calls, which is native/server/tests/app.rs::kept_answers_read_no_table_again |
| `api.test.ts` | GET /api/records/pairs > is told of a pair that had nothing by its first entry | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/records/pairs > reads the store again only where an entry can leave the listing | A | `native/server/http-tests/api.test.ts`; without the count of the store's `pairs` calls, which is native/server/tests/app.rs::kept_answers_read_no_table_again |
| `api.test.ts` | GET /api/records/pairs > keeps a pair whose entry was removed while another stays | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/records/pairs > gives the answer the route gave when every request read the store | A | `native/server/http-tests/api.test.ts` |
| `api.test.ts` | GET /api/records/pairs > lets requests that arrive during a reading share it | D | a store whose `pairs` read waits for a gate (a mocked call); in Rust `record_pairs` (app.rs) holds the app's state for the whole reading, so no change can overlap it (its comment says so) |
| `api.test.ts` | GET /api/records/pairs > does not lose an entry added during a reading | D | same: an entry cannot be added while `record_pairs` holds the state |
| `api.test.ts` | GET /api/records/pairs > does not keep a pair removed during a reading | D | same: an entry cannot be removed while `record_pairs` holds the state |
| `events.test.ts` | the keys a live-update stream follows > are N/M/P or N/M/*, written back in one form, at most MAX_EVENT_KEYS | A | `native/server/http-tests/events.test.ts` |
| `events.test.ts` | the keys a live-update stream follows > are refused with 400 when they are not such a list | A | `native/server/http-tests/events.test.ts` |
| `events.test.ts` | the keys a live-update stream follows > are what a client asks for: the most important problems, then pairs followed whole | A | `native/server/http-tests/events.test.ts` |
| `events.test.ts` | live updates > reach only the streams that follow the problem, once each | A | `native/server/http-tests/events.test.ts` |
| `events.test.ts` | live updates > follow a client that changes what it follows, and leave nothing behind when it goes | A | `native/server/http-tests/events.test.ts` |
| `events.test.ts` | live updates > resume with the same keys when a stream reconnects | A | `native/server/http-tests/events.test.ts` |
| `events.test.ts` | live updates > send each of many streams exactly the changes of its own problems | A | `native/server/http-tests/events.test.ts` |
| `holder-perf.test.ts` | GET /api/holder for a name that leads 30,000 problems > makes the page in small steps: total time and the longest gap of the event loop | A | `native/server/http-tests/holder-perf.test.ts`; the longest-gap probe of the event loop is dropped (the Rust server answers on threads of its own); the page, its agreement with /api/holders and a total time are kept |
| `holders-dimensions.test.ts` | problemDimension > places every kind of problem in its Dimension, by the ids of the records pages | A | `native/server/http-tests/holders-dimensions.test.ts`; pure helper of @polypack/geometry, run as before |
| `holders-dimensions.test.ts` | problemDimension > orders the Dimensions by the pieces' dimension, in before on | A | `native/server/http-tests/holders-dimensions.test.ts`; pure helper of @polypack/geometry, run as before |
| `holders-dimensions.test.ts` | spaceHolderShare > is a record below the research record, beating it; otherwise a site best only | B | `native/server/tests/app.rs::shares_and_sources`; "gives a leader's share of its name's counts" is the same share rule |
| `holders-dimensions.test.ts` | spaceHolderShare > is a record without beating anything where there is no research record | B | `native/server/tests/app.rs::shares_and_sources` |
| `holders-dimensions.test.ts` | spaceHolderShare > is nothing for a closed problem or one outside the catalogue | B | `native/server/tests/app.rs::shares_and_sources` |
| `holders-dimensions.test.ts` | GET /api/holders over every Dimension > counts the leaders of every Dimension under their names, with the records by Dimension | A | `native/server/http-tests/holders-dimensions.test.ts` |
| `holders-dimensions.test.ts` | GET /api/holders over every Dimension > moves a record with each submission, rename and removal of a space entry, and raises the peak | A | `native/server/http-tests/holders-dimensions.test.ts` |
| `holders-dimensions.test.ts` | GET /api/holders over every Dimension > counts a space submission made while the counts are built once (after ${ticks} turns of the event loop) | A | `native/server/http-tests/holders-dimensions.test.ts`; the turns of the event loop are milliseconds of waiting; the five rows are one test |
| `holders-dimensions.test.ts` | GET /api/holders over every Dimension > lists a problem of a space whose id its catalogue does not know for no one | A | `native/server/http-tests/holders-dimensions.test.ts` |
| `leaders.test.ts` | GET /api/leaders > answers polygon and space keys mixed, with no leader as null | A | `native/server/http-tests/leaders.test.ts` |
| `leaders.test.ts` | GET /api/leaders > shows a research record with id null, as the game reads it | A | `native/server/http-tests/leaders.test.ts` |
| `leaders.test.ts` | GET /api/leaders > lists unknown and malformed keys without failing, and answers duplicates once | A | `native/server/http-tests/leaders.test.ts` |
| `leaders.test.ts` | GET /api/leaders > takes 200 keys and refuses 201, an empty or repeated list and other parameters | A | `native/server/http-tests/leaders.test.ts` |
| `leaders.test.ts` | GET /api/leaders > refuses an over-long URL | A | `native/server/http-tests/leaders.test.ts` |
| `leaders.test.ts` | GET /api/leaders > is compressed for clients that accept it | A | `native/server/http-tests/leaders.test.ts` |
| `leaders.test.ts` | GET /api/leaders > lists space keys as unknown on a server without spaces | B | `native/server/tests/spaces.rs::a_server_with_no_space_loaded_and_one_without_spaces`; a server built without spaces, in process; the Rust binary always loads them |
| `leaders.test.ts` | GET /api/leaders against the per-problem endpoints and the game's reading > agrees on ties, pending leaders, removals, edits, records, closed problems and disk and circle problems | A | `native/server/http-tests/leaders.test.ts` |
| `load.test.ts` | refusals of invalid boards > are word for word what they were for every invalid board of the corpus | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | refusals of invalid boards > are word for word what they were for a board with every piece at one point, and come at once | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | refusals of invalid boards > match the reference on fuzzed boards; valid boards are scored at the phi sent, never better than before | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | valid boards > are verified quickly even with the largest hull a valid board can have | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | addresses > count IPv6 addresses by their /64 and IPv4 addresses as they are | B | `native/server/src/limits.rs::tests::address_keys`; the /64 rule itself; its use by the rate limit is the A test "are rate limited by their /64" |
| `load.test.ts` | addresses > are rate limited by their /64 | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | the verification budget > refills continuously and lets a key wait for its balance | B | `native/server/src/limits.rs::tests::time_budget_refills`; the budget itself; its use over HTTP is "refuses an address that used it up, with Retry-After, and no other address" |
| `load.test.ts` | the verification budget > refuses an address that used it up, with Retry-After, and no other address | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | overload > refuses submissions with 503 and Retry-After while the event loop lags | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | overload > never refuses with the limit at 0 | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | overload > is seen by the loop delay monitor, also before its delayed tick has run | D | the TypeScript event-loop delay monitor (LoopDelay); the Rust server measures how long a submission waits for a worker (native/PORTING.md, "Overload"); the refusal itself is the A test "refuses submissions with 503" and native/server/tests/app.rs::submissions_are_refused_while_verifications_wait_for_a_worker |
| `load.test.ts` | the log > has a line per submission with its status, time and problem, never a name or an address | A | `native/server/http-tests/load.test.ts` |
| `load.test.ts` | the log > has a line a minute with the counts and verification times, and none for an idle minute | A | `native/server/http-tests/load.test.ts`; the minute's line is asked for with POST /__test/control; the counts of LoadStats are also native/server/src/load.rs::tests::a_line_per_submission_and_a_line_a_minute |
| `name-filter.test.ts` | nameFilter > refuses the words in their disguises | B | `native/server/src/name_filter.rs::tests::refuses_the_words_in_their_disguises`; same words |
| `name-filter.test.ts` | nameFilter > knows the removed names by their hash | B | `native/server/src/name_filter.rs::tests::knows_the_removed_names_by_their_hash`; same names and hash |
| `name-filter.test.ts` | SqliteStore removed names > names their entries Anonymous and forgets their peaks when it opens, once | B | `native/server/src/store/tests/sqlite_store.rs::removed_names_leave_the_site_when_the_store_opens` |
| `pieces.test.ts` | binary pieces > round-trips every double exactly, -0 included, in 24 bytes per piece | B | `native/server/src/store/tests/pieces.rs::round_trips_every_double_exactly_minus_zero_included_in_24_bytes_per_piece` |
| `pieces.test.ts` | binary pieces > round-trips arbitrary finite doubles within the coordinate limit and beyond | B | `native/server/src/store/tests/pieces.rs::round_trips_arbitrary_finite_doubles_within_the_coordinate_limit_and_beyond` |
| `pieces.test.ts` | binary pieces > is little-endian whatever the machine | B | `native/server/src/store/tests/pieces.rs::is_little_endian_whatever_the_machine` |
| `pieces.test.ts` | binary pieces > reads a buffer at any offset, as a driver may hand it over | B | `native/server/src/store/tests/pieces.rs::reads_a_buffer_at_any_offset_as_a_driver_may_hand_it_over` |
| `pieces.test.ts` | binary pieces > reads both stored forms | B | `native/server/src/store/tests/pieces.rs::reads_both_stored_forms` |
| `pieces.test.ts` | binary pieces > converts the older JSON text only when it is exactly a list of poses | B | `native/server/src/store/tests/pieces.rs::converts_the_older_json_text_only_when_it_is_exactly_a_list_of_poses` |
| `pieces.test.ts` | the store keeps pieces exactly > returns what was stored, -0 and the coordinate limit included | B | `native/server/src/store/tests/pieces.rs::returns_what_was_stored_minus_zero_and_the_coordinate_limit_included` |
| `pieces.test.ts` | packed pieces > comes back bit for bit, for every count of pieces, and is told from triples by its length alone | B | `native/server/src/store/tests/pieces.rs::comes_back_bit_for_bit_for_every_count_of_pieces_and_is_told_from_triples_by_its_length_alone` |
| `pieces.test.ts` | packed pieces > packs a lattice to a small part and leaves a few scattered pieces as triples | B | `native/server/src/store/tests/pieces.rs::packs_a_lattice_to_a_small_part_and_leaves_a_few_scattered_pieces_as_triples` |
| `pieces.test.ts` | packed pieces > reads triples as triples whatever their first bytes are | B | `native/server/src/store/tests/pieces.rs::reads_triples_as_triples_whatever_their_first_bytes_are` |
| `pieces.test.ts` | packed pieces > reads a value packed in November 2026 | B | `native/server/src/store/tests/pieces.rs::reads_a_value_packed_in_november_2026` |
| `pieces.test.ts` | packed pieces > refuses what is neither triples nor a packed value | B | `native/server/src/store/tests/fixtures.rs::packs_and_unpacks_pieces_as_the_typescript`; the refused values (14 or more hand-made ones) with the TypeScript's messages |
| `pieces.test.ts` | unpacking a database for an older server > counts what is packed, then rewrites it as the same triples and clears the migration's progress | B | `native/server/tests/ops.rs::pieces_unpack_counts_then_rewrites_the_same_triples` (the script became `polypack-server pieces-unpack`) |
| `snapshot.test.ts` | the records snapshot > is a manifest of format 3, with each file's counts and fingerprint but no bytes or hash, and nothing else on disk | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the records snapshot > does not reuse a manifest of format 2 or 1 | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the records snapshot > keeps the entry, and its as_of, of a pair whose leaders are unchanged, and renews the others | B | `native/server/tests/app.rs::a_build_keeps_what_is_unchanged_in_every_pair_and_space (added) and ::the_snapshot_is_a_manifest_and_files_made_on_request`; kept/changed/dropped counts, as_of and fingerprint kept or renewed, a rename changing the fingerprint |
| `snapshot.test.ts` | the records snapshot > marks the manifest unfinished while it runs, with the last build's completed_at, and complete at the end | C | `native/server/tests/app.rs::a_build_marks_the_manifest_unfinished_and_reads_no_entry`; added; the manifest is read by the store's statement tracer while the build runs |
| `snapshot.test.ts` | the records snapshot > reads no entry and writes no file while it builds | C | `native/server/tests/app.rs::a_build_marks_the_manifest_unfinished_and_reads_no_entry`; added; no statement touches the pieces column, and only manifest.json is on disk |
| `snapshot.test.ts` | the records snapshot > deletes the files an older server stored, and what an interrupted build left, once it has built | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the records snapshot > cleans a directory a batch at a time, keeping the manifest, and lets the event loop in between | D | cleanSnapshotDir in batches that let the event loop in; the Rust server cleans on a thread of its own. The cleaning itself (what is deleted, what is kept, the log line) is the A test "deletes the files an older server stored ..." and golden scenario `snapshot` |
| `snapshot.test.ts` | the spaces in the snapshot > place entries on problems of a space's domain without a record, after the records | A | `native/server/http-tests/snapshot.test.ts`; "the spaces in the snapshot, placed": polyhedra problems of the domain without a record, through the file of the space |
| `snapshot.test.ts` | the spaces in the snapshot > are listed apart with their counts and fingerprint, one entry per space with an open leader | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the spaces in the snapshot > keep the entry of a space whose leaders are unchanged, and renew the others | C | `native/server/tests/app.rs::a_build_keeps_what_is_unchanged_in_every_pair_and_space`; added |
| `snapshot.test.ts` | the spaces in the snapshot > refuse a manifest whose `spaces` is not a list: nothing is served from it, and the next build replaces it | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot > serves the manifest, and answers 404 before the first build and on a server that builds none | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > generates the file from the leaders, line for line, with the headers the route has always sent | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > does not send a stored file, whatever the directory holds | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > answers 404 for any name the manifest does not list | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > shows a leader that changed after the manifest was built, and says so in the fingerprint | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > writes the fingerprint of the entries it wrote when a leader was overtaken while it read | D | a leader overtaken between the two reads of one generate call, by a wrapped store. In the Rust server the file is generated by generate_pair in one blocking job; a change between its reads is covered only by the code (snapshot.rs: "an entry overtaken since the leaders were read has been deleted: its problem's new leader is taken instead"), not by a test. NOT PINNED |
| `snapshot.test.ts` | GET /api/snapshot/{file} > generates the file of a space, with its entries' configurations as stored | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > takes the new leader of a space problem overtaken while it read | D | same, for a space problem (generate_space). NOT PINNED |
| `snapshot.test.ts` | GET /api/snapshot/{file} > answers HEAD without generating anything, and counts it for no limit | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > limits the files one address may fetch an hour, counting the files it generates and not the 404s | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | GET /api/snapshot/{file} > lets the mirror's first run through: every pair file and a second run's, sequentially, within an hour | A | `native/server/http-tests/snapshot.test.ts`; 300 files in a row from one address are served (the limit is the server's default) |
| `snapshot.test.ts` | GET /api/snapshot/{file} > generates at most two files at once and the others in order of arrival, without failing any | B | native/tools/serverdiff golden scenario `snapshot` (the burst of six files at once); the answers; that at most two are generated at once, in order of arrival, is tokio's semaphore (snapshot.rs: SnapshotSource.gate) and has no test of its own |
| `snapshot.test.ts` | a Gate > passes a place to the first waiting when a job ends, also a job that fails | D | Gate, the TypeScript counting semaphore; the Rust server uses tokio's (fair, first come first served) |
| `snapshot.test.ts` | generating a large pair > lets the event loop in often: no gap longer than 30 ms while a full pair of 500 records is generated | A | `native/server/http-tests/snapshot.test.ts`; "generating a large pair": the 500 records and 125,250 pieces, the file and a total time; the event-loop gap probe is dropped |
| `snapshot.test.ts` | the nightly schedule > deletes the stored files at startup, before any build, and keeps the manifest | A | `native/server/http-tests/snapshot.test.ts`; "does not build at startup when the last build is recent, and keeps the manifest while deleting stored files" |
| `snapshot.test.ts` | the nightly schedule > builds soon after startup when there is no snapshot | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the nightly schedule > builds soon after startup when the stored snapshot is of format 2 | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the nightly schedule > builds soon after startup when the last build was cut short | A | `native/server/http-tests/snapshot.test.ts` |
| `snapshot.test.ts` | the nightly schedule > does not build at startup when the last build is recent | A | `native/server/http-tests/snapshot.test.ts` |
| `space-config.test.ts` | packed configurations > come back character for character, and stay text where packing would not shorten them | B | `native/server/src/store/tests/fixtures.rs::packs_and_reads_configs_as_the_typescript`; texts packed or kept as text, read back character for character |
| `space-config.test.ts` | packed configurations > refuses a value cut short, changed, or followed by other bytes | B | `native/server/src/store/tests/fixtures.rs::packs_and_reads_configs_as_the_typescript`; the refused values (cut short, changed, followed by other bytes), with the TypeScript's messages |
| `space-config.test.ts` | packed configurations > are written packed and read back as they were given; a new database has nothing to migrate | B | `native/server/src/store/tests/configs.rs::configurations_are_written_packed_and_read_back_as_given` |
| `space-config.test.ts` | packed configurations > cap the write-ahead log | B | `native/server/src/store/tests/configs.rs::configurations_are_written_packed_and_read_back_as_given`; the journal_size_limit assertion; also fixtures.rs::the_connection_has_the_settings_of_the_typescript_store |
| `space-config.test.ts` | the configurations' migration > packs the text ones in steps, keeps where it stopped, and leaves what packing does not shorten | B | `native/server/src/store/tests/configs.rs::the_migration_packs_text_configurations_in_steps_and_keeps_where_it_stopped` |
| `space-config.test.ts` | the configurations' migration > runs after the pieces migration, in the same run and with its own lines in the log | B | `native/server/src/store/tests/configs.rs::the_configurations_migration_runs_after_the_pieces_one_with_its_own_lines` |
| `space-config.test.ts` | the configurations' migration > runs alone when the pieces are done, and not at all when switched off | B | `native/server/src/store/tests/configs.rs::the_configurations_migration_runs_alone_when_the_pieces_are_done_and_not_when_switched_off` |
| `space-config.test.ts` | unpacking the configurations for an older server > counts what is packed, then rewrites it as the same text and clears the migration's progress | B | `native/server/tests/ops.rs::configs_unpack_counts_then_rewrites_the_same_text` and `db_space_reports_how_the_file_is_used` (the scripts became `polypack-server configs-unpack` and `db-space`) |
| `spaces-boundary-containers.test.ts` | the boundary domain on the server > is listed with 5,536 problems (816 on the 4-polytopes, 4,288 on the d-cubes, 432 on the d-simplexes, d-orthoplexes and d-demicubes), 32 of them with records, and its dependent fields | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | the boundary domain on the server > answers a problem without a record with its bound and no configuration | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | the boundary domain on the server > has no problem for a solid on a d-cube, an unwritten P or a P above the container's largest | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | POST /api/spaces/submit: balls on the other containers > keeps the first valid entry of a problem without a record, then only one that is better | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | POST /api/spaces/submit: balls on the other containers > accepts a certified test packing of every container | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | POST /api/spaces/submit: balls on the other containers > refuses shrunk packings, a bound violation, a bad cell, a rotated ball and a wrong number of pieces | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | POST /api/spaces/submit: balls on the other containers > needs tolerance 1e-11 of an entry on a problem without a record | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | the heavy-check classification > queues balls on the 120-cell from P = 5 and on the 24-cell from P = 22, and nothing else | A | `native/server/http-tests/spaces-boundary-containers.test.ts` |
| `spaces-boundary-containers.test.ts` | the heavy-check classification > checks a P = 6 packing on the 120-cell through the queue and charges its work | A | `native/server/http-tests/spaces-boundary-containers.test.ts`; the work charged to the budget is shown as a second submission refused with 429 (limits.verifyMsPerMinute) |
| `spaces-boundary-ncube.test.ts` | the d-cube domain on the server > is listed among the boundary problems with its containers, pieces and P ranges | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | the d-cube domain on the server > answers a problem without a record with its bound and no configuration | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | the d-cube domain on the server > has no problem for an unwritten P, a P above the container's largest, an unknown container or piece | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | POST /api/spaces/submit: the d-cubes > accepts every certified test packing (42), strictly valid at the 1e-11 a problem without a record needs | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | POST /api/spaces/submit: the d-cubes > keeps the first valid entry of a problem without a record, then only one that is better | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | POST /api/spaces/submit: the d-cubes > refuses shrunk packings, a bound violation, a bad cell, a rotation and a wrong number of pieces | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | POST /api/spaces/submit: the d-cubes > needs tolerance 1e-11 of an entry on a problem without a record | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | POST /api/spaces/submit: the d-cubes > accepts a tiling by cubes at the largest P of the 5-cube and the 6-cube | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | the heavy-check classification and the caps > queues balls by their estimated cost: 0.3 to 1.5 ms per ball, 0.02 ms per cube | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-ncube.test.ts` | the heavy-check classification and the caps > checks 400 balls on the 10-cube through the queue and charges the work | A | `native/server/http-tests/spaces-boundary-ncube.test.ts`; the work charged to the budget is shown as a second submission refused with 429 (limits.verifyMsPerMinute) |
| `spaces-boundary-ncube.test.ts` | the heavy-check classification and the caps > refuses a crowd that overlaps everywhere at once, within the work cap and the 20 reasons | A | `native/server/http-tests/spaces-boundary-ncube.test.ts` |
| `spaces-boundary-nd.test.ts` | the simplex, orthoplex and demicube domain on the server > is listed among the boundary problems: 18 containers, balls only, P = 1 to 24 | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | the simplex, orthoplex and demicube domain on the server > answers a problem without a record with its exact bound and no configuration | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | the simplex, orthoplex and demicube domain on the server > has no problem for an unwritten P, a P above 24, cubes or an unknown container | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | POST /api/spaces/submit: the simplex, orthoplex and demicube > accepts every certified test packing (72), strictly valid at the 1e-11 a problem without a record needs | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | POST /api/spaces/submit: the simplex, orthoplex and demicube > keeps the first valid entry of a problem without a record, then only one that is better | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | POST /api/spaces/submit: the simplex, orthoplex and demicube > refuses shrunk packings, a bound violation, a bad cell, a rotation, a wrong number of pieces and cubes | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | POST /api/spaces/submit: the simplex, orthoplex and demicube > needs tolerance 1e-11 of an entry on a problem without a record | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | the heavy-check classification and the cap on the work > queues the checks of 50 ms or more by their estimated cost: the 6-demicube from P = 3, the 7-demicube from P = 2, the 8-demicube always, the 10-demicube from P = 10 | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-nd.test.ts` | the heavy-check classification and the cap on the work > refuses a crowd that overlaps everywhere at once, within the work cap and the 20 reasons | A | `native/server/http-tests/spaces-boundary-nd.test.ts` |
| `spaces-boundary-solids.test.ts` | the solids in the boundary domain > lists 816 problems on the 4-polytopes (the d-cubes 4,288, the d-simplexes, d-orthoplexes and d-demicubes 432), 32 with records, and their pieces by container | A | `native/server/http-tests/spaces-boundary-solids.test.ts` |
| `spaces-boundary-solids.test.ts` | the solids in the boundary domain > answers a solid's problem with its bound, no record and no configuration, and a rotated cube is a problem of the 24-cell | A | `native/server/http-tests/spaces-boundary-solids.test.ts` |
| `spaces-boundary-solids.test.ts` | POST /api/spaces/submit: solids > accepts every certified test packing, with its rotations, as the first entry, and keeps only a better one after | A | `native/server/http-tests/spaces-boundary-solids.test.ts` |
| `spaces-boundary-solids.test.ts` | POST /api/spaces/submit: solids > refuses a shrunk packing (an edge through a solid, or an overlap), a bound violation, a bad rotation, a rotated ball and a wrong number of pieces | A | `native/server/http-tests/spaces-boundary-solids.test.ts` |
| `spaces-boundary-solids.test.ts` | POST /api/spaces/submit: solids > needs tolerance 1e-11 of an entry on a problem without a record | A | `native/server/http-tests/spaces-boundary-solids.test.ts` |
| `spaces-boundary-solids.test.ts` | the heavy-check classification of solids > prices a piece by its container and queues a check of 50 ms or more | A | `native/server/http-tests/spaces-boundary-solids.test.ts` |
| `spaces-boundary.test.ts` | the boundary space in the listing and its records > is listed last, with its title, viewer, notes, conventions and 5,536 problems | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | the boundary space in the listing and its records > lists every problem with its research record, bound and nofold extras, and no configurations | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | GET /api/spaces/boundary/problems/<id> > answers a problem with its certified configuration and the space's conventions | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | GET /api/spaces/boundary/problems/<id> > answers 400 for an id not in its one form and 404 for a P outside the catalogue | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | POST /api/spaces/submit for boundary problems > answers the research record's own configuration as valid but not kept | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | POST /api/spaces/submit for boundary problems > answers 422 with reasons for an invalid packing, a wrong number of pieces or an edge below the bound | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | POST /api/spaces/submit for boundary problems > answers 400 for malformed configurations, ids that are not of the catalogue and the wrong space | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | POST /api/spaces/submit for boundary problems > keeps an entry that beats the research record, as sent, and serves it from the problem and its share link | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-boundary.test.ts` | the API page > documents the boundary space, its extras and its work limits | A | `native/server/http-tests/spaces-boundary.test.ts` |
| `spaces-ndim.test.ts` | the nD in nD space on the server > is listed with its domain, its records and its conventions | A | `native/server/http-tests/spaces-ndim.test.ts` |
| `spaces-ndim.test.ts` | the nD in nD space on the server > answers an imported record with its configuration, and a problem without a record with its bound | A | `native/server/http-tests/spaces-ndim.test.ts` |
| `spaces-ndim.test.ts` | the nD in nD space on the server > keeps the first valid entry of a problem without a record, in every dimension, and checks it strictly | A | `native/server/http-tests/spaces-ndim.test.ts` |
| `spaces-ndim.test.ts` | the nD in nD space on the server > rejects an invalid packing with reasons (422), malformed input (400), a size below the bound, and a wrong P | A | `native/server/http-tests/spaces-ndim.test.ts` |
| `spaces-ndim.test.ts` | the nD in nD space on the server > keeps a record only when an entry is below it by more than a relative 1e-6 | A | `native/server/http-tests/spaces-ndim.test.ts` |
| `spaces-ndim.test.ts` | the nD in nD space on the server > runs the checks in slices, a heavy one (large container) through the queue | A | `native/server/http-tests/spaces-ndim.test.ts`; without the slices of the check (onCheck hook) |
| `spaces-ndim.test.ts` | the nD in nD space on the server > refuses a heavy check with 503 once the queue is full | B | `native/server/src/spaces.rs::the_heavy_checks_wait_their_turn_and_the_ninth_is_refused` (the queue is one state for every family; the test holds the turn, so nothing depends on how long a check takes); over HTTP it depended on sixteen quick checks overlapping |
| `spaces-no-record.test.ts` | a problem without a research record > is counted in its domain, left out of the listing of records, and answered with its bound | A | `native/server/http-tests/spaces-no-record.test.ts`; the torus has its own domain (P to 500, an area bound for every id): the test's domain stub is replaced by the real one, see the report |
| `spaces-no-record.test.ts` | a problem without a research record > is listed with its site entry by /site-only, a page at a time, and not before it has one | A | `native/server/http-tests/spaces-no-record.test.ts` |
| `spaces-no-record.test.ts` | a problem without a research record > keeps the first valid entry, then only better ones, and refuses one valid only within the tolerance | A | `native/server/http-tests/spaces-no-record.test.ts` |
| `spaces-no-record.test.ts` | a problem without a research record > takes an entry for any problem of its domain, as a random draw offers it | A | `native/server/http-tests/spaces-no-record.test.ts` |
| `spaces-no-record.test.ts` | a balls entry > is strictly checked, the first valid one kept, then only better ones | A | `native/server/http-tests/spaces-no-record.test.ts` |
| `spaces-no-record.test.ts` | a balls entry > of Platonic solids is checked by their faces | A | `native/server/http-tests/spaces-no-record.test.ts` |
| `spaces.test.ts` | GET /api/spaces > lists the eight spaces with their catalogues and the curvature sweeps | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces > shows the curvature sweeps only when a space is loaded | B | `native/server/tests/spaces.rs::a_server_with_no_space_loaded_and_one_without_spaces`; a server built with no space loaded, in process; the Rust binary loads the repository's spaces |
| `spaces.test.ts` | GET /api/spaces > is absent from a server without spaces, and every other route is unchanged | B | `native/server/tests/spaces.rs::a_server_with_no_space_loaded_and_one_without_spaces`; a server built without spaces, in process |
| `spaces.test.ts` | GET /api/spaces/:space/records > lists every problem with its research record and no configurations | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces/:space/records > answers 404 for an unknown space and compresses for clients that accept it | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces/:space/records > is compressed once and kept with its gzip bytes, served plain to clients that do not accept gzip | A | `native/server/http-tests/spaces.test.ts`; the TypeScript test counted the calls of its gzip function; here the same bytes are served each time, and a listing is made again only after an entry of its space (its generated_at) |
| `spaces.test.ts` | GET /api/spaces/:space/records > reads Accept-Encoding as clients write it | A | `native/server/http-tests/spaces.test.ts`; acceptsGzip is shown by the content-encoding of an answer; a request with no Accept-Encoding at all cannot be sent by the HTTP client |
| `spaces.test.ts` | GET /api/spaces/:space/records > is kept until an entry of its space changes | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces/:space/problems/<id> > answers one problem with both configurations; the id is the rest of the path | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces/:space/problems/<id> > shows the leading site entry's configuration | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces/:space/problems/<id> > answers 400 for an id not of the space's form and 404 for one not in the catalogue | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > accepts a valid configuration at the size it states and keeps it when it beats the best value | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > stores a free torus in a reduced, right-handed basis: the same lattice, poses and score | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > stores the configuration with its known fields only | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > refuses closed problems with 409 before looking at the packing, and stores nothing | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > answers 422 with reasons for an invalid packing, a wrong count or a size below the bound | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > answers 400 for malformed bodies | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > caps the body size | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > keeps an entry only when it beats the problem's best value by more than the tie tolerance | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > keeps the earliest of equally good entries and only the leader | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > answers a torus entry that is no better than the best without checking it, and keeps the earliest | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > checks a torus entry that beats the best in full, and refuses an invalid one | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > keeps an entry that beats the research record, says so and logs it | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > does not let a record be beaten by the float tolerance alone (strict check at 1e-11) | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > counts a change of leader in the minute's load line | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > reads a chunked body only up to the limit, on this route and on /api/submit | A | `native/server/http-tests/spaces.test.ts`; the TypeScript test also counted how much of the body the server had pulled; over a socket only the answer can be checked (413, its reasons) |
| `spaces.test.ts` | POST /api/spaces/submit > shares the rate limit with /api/submit | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > shares the submit key's limit with /api/submit | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > shares the verification time budget with /api/submit | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > is refused while the server is overloaded | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit > writes the load line of each submission | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: boundary records are beaten by the tie tolerance > does not keep an entry 1e-12 below a boundary record, and keeps one 2e-9 below | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: torus (2D on 3D) up to 500 pieces > accepts the lattice start of torus/%s/%i/500 without a record, in short slices | A | `native/server/http-tests/spaces.test.ts`; 4 cases (it.each); the slices of the check, read from the onCheck hook, are not observable in the Rust server (native/PORTING.md, "The heavy checks of the spaces") |
| `spaces.test.ts` | POST /api/spaces/submit: torus (2D on 3D) up to 500 pieces > checks a skewed basis at the translate limit of 500 disks in short slices | A | `native/server/http-tests/spaces.test.ts`; without the slices of the check (onCheck hook) |
| `spaces.test.ts` | POST /api/spaces/submit: torus (2D on 3D) up to 500 pieces > refuses P = 501 and an overlap at P = 500 | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > accepts %s/500 without a record in short slices | A | `native/server/http-tests/spaces.test.ts`; 5 cases (it.each); without the slices of the check (onCheck hook) |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > takes %s, a pair without a record, as a problem of the domain | A | `native/server/http-tests/spaces.test.ts`; 6 cases (it.each) |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > checks an entry that could be kept, and refuses an overlapping or protruding one, with reasons | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > answers an entry that cannot be kept without checking it: the research record posted back | A | `native/server/http-tests/spaces.test.ts`; without the constant SPACES_CHECKED_ONLY_IF_KEPT, which has no counterpart to read |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > keeps an entry only below the research record by more than a relative 1e-6, then by the tie rule | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > refuses malformed configurations, a P above the catalogue's and oversized bodies | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > checks P = 100: an overlap is refused, 100 cubes in a row below a record of 101 are kept | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > checks 100 of the largest solids in short slices of work, one heavy check at a time | A | `native/server/http-tests/spaces.test.ts`; without the slices of the check (onCheck hook) |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > checks one entry at a time per address, and the heavy checks one at a time | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > refuses a malformed heavy body before the heavy queue and the address's one check | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | POST /api/spaces/submit: polyhedra (3D in 3D) > serves a research configuration kept apart, read on demand, the same as its file | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | range-domain submissions > serves new problems without records and keeps a first valid entry with its lower bound | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | range-domain submissions > includes reduced-basis storage rechecks of 100 free-torus pieces in the sliced check | A | `native/server/http-tests/spaces.test.ts`; without the slices of the check (onCheck hook) |
| `spaces.test.ts` | range-domain submissions > shares the heavy queue across all three spaces, including many-sided sphere pairs at small P | B | `native/server/src/spaces.rs::the_heavy_checks_wait_their_turn_and_the_ninth_is_refused` (the test holds the turn, so nothing depends on how long a check takes; the queue is one state for every family) and the golden scenario `spaces-heavy`; over HTTP the eleven quick checks did not always overlap on CI |
| `spaces.test.ts` | the spaces' work list > was removed: GET /api/spaces/targets is not a route | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | admin routes for space entries > need the token | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | admin routes for space entries > remove an entry, which leaves the research record alone on its problem | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | admin routes for space entries > edit an entry's name and note, never its configuration | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | GET /api/spaces/entries/:id > answers 404 for unknown and malformed ids | A | `native/server/http-tests/spaces.test.ts` |
| `spaces.test.ts` | the space entries table > is added to an existing database without touching its other tables | A | `native/server/http-tests/spaces.test.ts`; the old database is written with node:sqlite and opened by the server |
| `spaces.test.ts` | the space entries table > applies the tie rule to every problem when listing leaders | A | `native/server/http-tests/spaces.test.ts`; entries written into the table with node:sqlite, the listing read through the routes |
| `spaces.test.ts` | the API page > documents the spaces, their endpoints and what certified means | A | `native/server/http-tests/spaces.test.ts` |
| `sqlite-store.test.ts` | SqliteStore query plans > finds leaders, prunes, ranks and lists from the covering index | B | `native/server/src/store/tests/sqlite_store.rs::finds_leaders_prunes_ranks_and_lists_from_the_covering_index` |
| `sqlite-store.test.ts` | SqliteStore query plans > walks the table by id for the pieces migration, without reading the pieces of rows it skips | B | `native/server/src/store/tests/sqlite_store.rs::walks_the_table_by_id_for_the_pieces_migration_without_reading_the_pieces_of_rows_it_skips` |
| `sqlite-store.test.ts` | SqliteStore query plans > replaces the narrower index of an older database | B | `native/server/src/store/tests/sqlite_store.rs::replaces_the_narrower_index_of_an_older_database` |
| `sqlite-store.test.ts` | pieces as BLOBs, and the migration of older rows > reads JSON text and BLOBs side by side, before and during the migration | B | `native/server/src/store/tests/sqlite_store.rs::reads_json_text_and_blobs_side_by_side_before_and_during_the_migration` |
| `sqlite-store.test.ts` | pieces as BLOBs, and the migration of older rows > converts and deletes in small steps, survives an interruption and resumes where it stopped | B | `native/server/src/store/tests/sqlite_store.rs::converts_and_deletes_in_small_steps_survives_an_interruption_and_resumes_where_it_stopped` |
| `sqlite-store.test.ts` | pieces as BLOBs, and the migration of older rows > runs in the background with a pause between steps, logs sparingly, and can be stopped | B | `native/server/src/store/tests/sqlite_store.rs::runs_in_the_background_with_a_pause_between_steps_logs_sparingly_and_can_be_stopped` |
| `sqlite-store.test.ts` | pieces as BLOBs, and the migration of older rows > keeps the leader alone, and the best reviewed entry behind a pending one until it is reviewed | B | `native/server/src/store/tests/sqlite_store.rs::keeps_the_leader_alone_and_the_best_reviewed_entry_behind_a_pending_one_until_it_is_reviewed` |
| `sqlite-store.test.ts` | pieces as BLOBs, and the migration of older rows > packs the triples and the JSON text of a database of October 2026, and leaves what packing does not shorten | B | `native/server/src/store/tests/sqlite_store.rs::packs_the_triples_and_the_json_text_of_a_database_of_october_2026_and_leaves_what_packing_does_not_shorten` |
| `sqlite-store.test.ts` | pieces as BLOBs, and the migration of older rows > marks a new database as migrated, since it never held JSON text | B | `native/server/src/store/tests/sqlite_store.rs::marks_a_new_database_as_migrated_since_it_never_held_json_text` |
| `sqlite-store.test.ts` | a submission > is stored, counted, ranked and pruned in one transaction, one commit | B | `native/server/src/store/tests/sqlite_store.rs::is_stored_counted_ranked_and_pruned_in_one_transaction_one_commit` |
| `sqlite-store.test.ts` | a submission > leaves nothing behind when it fails part way | B | `native/server/src/store/tests/sqlite_store.rs::leaves_nothing_behind_when_it_fails_part_way` |
| `sqlite-store.test.ts` | the problems of a name > lists each problem with an entry of exactly that name once, in order of (N, M, P) | B | `native/server/src/store/tests/sqlite_store.rs::lists_each_problem_with_an_entry_of_exactly_that_name_once_in_order_of_n_m_p` |
| `sqlite-store.test.ts` | the problems of a name > reads a page at a time, after the problem given | B | `native/server/src/store/tests/sqlite_store.rs::reads_a_page_at_a_time_after_the_problem_given` |
| `sqlite-store.test.ts` | the problems of a name > leaves out rejected entries, which older databases still hold | B | `native/server/src/store/tests/sqlite_store.rs::leaves_out_rejected_entries_which_older_databases_still_hold` |
| `sqlite-store.test.ts` | the problems of a name > is answered from the index of names alone, which a database without it gains on opening | B | `native/server/src/store/tests/sqlite_store.rs::is_answered_from_the_index_of_names_alone_which_a_database_without_it_gains_on_opening` |
| `storage-diet.review.test.ts` | review: the keep rule on every live path > matches the reference model after every operation, never changes a leader by pruning, and keeps the fallback | B | `native/server/src/store/tests/storage_diet.rs::matches_the_reference_model_after_every_operation_never_changes_a_leader_by_pruning_and_keeps_the_fallback` |
| `storage-diet.review.test.ts` | review: the migration interleaved with live operations > ends with every row a BLOB equal to its old JSON, and every problem kept by the rule | B | `native/server/src/store/tests/storage_diet.rs::ends_with_every_row_a_blob_equal_to_its_old_json_and_every_problem_kept_by_the_rule` |
| `storage-diet.review.test.ts` | review: stored pieces that cannot be decoded > answers a malformed BLOB with an error status rather than a crash of the process | B | `native/server/src/store/tests/storage_diet.rs::answers_a_malformed_blob_with_an_error_rather_than_a_crash_of_the_process` |
| `units-gate.test.ts` | the units gate > says conventions version 2 and the units in GET /api/problems | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | the units gate > answers 426 with an explanation to a disk packing without units, and stores nothing | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | the units gate > accepts it with units, scoring the circle by its diameter, and refuses another value with 400 | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | the units gate > also asks for units for a circle container of polygons, and not for polygons in polygons | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | the units gate > asks for units on the spaces' disk and ball problems only | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | the units gate > can be switched off | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | old volunteer clients > reads the version from the User-Agent | A | `native/server/http-tests/units-gate.test.ts`; the version table is shown as 426 or 200 from a route; the functions are also native/server/src/units_gate.rs::tests::volunteer_versions and ::old_volunteers |
| `units-gate.test.ts` | old volunteer clients > before 0.3.0 get 426 from every route but the API page, health and the snapshot, with the way to upgrade | A | `native/server/http-tests/units-gate.test.ts` |
| `units-gate.test.ts` | old volunteer clients > are not hindered once they are 0.3.0, and nor are other clients | A | `native/server/http-tests/units-gate.test.ts` |
| `units-migration.test.ts` | the unit change's conversion of the database > has the exact factors of each class | B | `native/server/src/store/tests/units_migration.rs::has_the_exact_factors_of_each_class` |
| `units-migration.test.ts` | the unit change's conversion of the database > converts a database at start-up, exactly, in one transaction that marks the epoch | B | `native/server/src/store/tests/units_migration.rs::converts_a_database_at_start_up_exactly_in_one_transaction_that_marks_the_epoch` |
| `units-migration.test.ts` | the unit change's conversion of the database > runs once: a second start and a second call change nothing | B | `native/server/src/store/tests/units_migration.rs::runs_once_a_second_start_and_a_second_call_change_nothing` |
| `units-migration.test.ts` | the unit change's conversion of the database > reverses exactly: every row, bit for bit, and the archived entries come back | B | `native/server/src/store/tests/units_migration.rs::reverses_exactly_every_row_bit_for_bit_and_the_archived_entries_come_back` |
| `units-migration.test.ts` | the unit change's conversion of the database > rolls back whole when the conversion fails midway, leaving the old units and no marker | B | `native/server/src/store/tests/units_migration.rs::rolls_back_whole_when_the_conversion_fails_midway_leaving_the_old_units_and_no_marker` |
| `units-migration.test.ts` | the unit change's conversion of the database > marks a new database as converted and leaves it alone | B | `native/server/src/store/tests/units_migration.rs::marks_a_new_database_as_converted_and_leaves_it_alone` |
