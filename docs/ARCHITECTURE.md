# PolyPack architecture

Labels used throughout the documentation: **[EST]** established with a source, **[CALC]** computed or derived here, **[SPEC]** speculation.

"Phase 1" in these documents means the board, records, server and shared geometry, including the configuration format they exchange; "Phase 2" means the automated search in `packages/solver`.

## Stack

| Layer | Choice | Why |
|---|---|---|
| Language | TypeScript in the browser and the packages; Rust in the server (`native/`) | The TypeScript geometry runs in the browser and the JS volunteer client. The server's Rust ports of it are held to the TypeScript bit for bit (`native/PORTING.md`), so client and server scores cannot drift. |
| Shared geometry | `packages/geometry`, pure TypeScript, no DOM or Node APIs | Runs unchanged in the browser, in Node and in a Cloudflare Worker. Pure functions, ready for the optimizers in `packages/solver`. |
| Frontend | Vite + plain TypeScript + Canvas 2D (`apps/web`) | No UI framework to learn or upgrade. Canvas keeps dragging smooth at P = 100. |
| Backend | Rust (`native/server`, axum) | Ported from the first server, in TypeScript (Hono), which was retired in December 2026: the geometry checks run on every core. |
| Database | SQLite (bundled with the server) | One file on a disk volume at Fly.io, or on the hosting Mac. |
| Live updates | Server-sent events, with 10 s polling as fallback | SSE needs no extra library. Polling covers hosts where a long-lived connection is not available. |
| Tests | Vitest + fast-check (unit, property), Playwright (end to end) | |
| CI | GitHub Actions, typecheck and tests on every push | |

Repo layout: npm workspaces. `packages/geometry` is consumed as TypeScript source by both apps; there is no build step for it.

## Hosting

Fly.io is set up: see [DEPLOY_FLY.md](DEPLOY_FLY.md). An always-on Mac behind a tunnel is the alternative: see [HOSTING.md](HOSTING.md); for a Linux machine at home, in containers and kept apart from the home network, see [HOSTING_LINUX.md](HOSTING_LINUX.md). The comparison below was read from the providers' documentation on 2026-10-07.

| Option | Monthly cost | What it needs | Fit |
|---|---|---|---|
| Fly.io: one small machine with a 1 GB volume | [EST] $2.19 (shared-cpu-1x, 256 MB, running all month) + $0.15 per GB of volume, so about $2.34. No free tier; card required. Source: https://docs.fly.io/about/pricing | Fly.io account with a card, the repository's `Dockerfile` and `fly.toml`. | Runs the tested Node server unchanged: SQLite on the volume, server-sent events, no CPU limit. |
| Cloudflare Workers + D1 | [EST] $0 on the free plan: 100,000 requests per day, 10 ms CPU per request, D1 with 5 GB and 100,000 rows written per day. Paid plan from $5. Sources: https://developers.cloudflare.com/workers/platform/pricing/ and https://developers.cloudflare.com/workers/platform/limits/ | Cloudflare account (no card), plus new code: a D1 store, a Worker entry and a wrangler config. | Live updates fall back to 10 s polling unless a Durable Object is added. [CALC] Scoring a submission took 0.1 to 2 ms on an Apple Silicon Mac for M up to 20, but about 120 ms for M = 100, while the server searched container orientations itself. Since 2026-10-21 it scores at the orientation sent with the exact shortcuts below: 0.4 ms on average over Tighter's 153 frontier boards and 1.5 ms for the largest valid hull measured (500 100-gons on a ring), within the free CPU limit. |
| Render free web service | [EST] $0, but it spins down after 15 minutes without traffic and has no persistent disk. Source: https://render.com/docs/free . Paid prices were not checked. | Render account, plus a hosted Postgres and a Postgres store to keep the leaderboard. | Poor: the leaderboard would not persist without extra services. |
| GitHub Pages | $0 | [EST] On GitHub Free the repository must be public. Source: https://docs.github.com/en/pages/getting-started-with-github-pages/creating-a-github-pages-site | Static files only, so no submissions, leaderboard or live updates. Not enough by itself. |

## Conventions

These are fixed. Every computation, stored record and API payload uses them. They are implemented in `packages/geometry/src/shapes.ts`.

**Problem.** A problem is (N, M, P): P congruent pieces with N sides in a container with M sides. N = 0 denotes circle pieces and M = 0 a circle container; otherwise N and M are at least 3. P is a positive integer.

**Units.** Polygon pieces have side length 1. Circle pieces (disks) have diameter 1, that is radius 1/2 (`DISK_RADIUS = 0.5` in `packages/geometry`). Angles are radians internally, in storage and in the API; the UI shows degrees.

**Piece pose** (x, y, θ). For an N-gon the circumradius is R = 1 / (2 sin(π/N)), and vertex k = 0..N−1 is at

    (x, y) + R·(cos(θ + π/2 + 2πk/N), sin(θ + π/2 + 2πk/N))

So at θ = 0 the piece has a vertex pointing straight up (+y). A circle piece ignores θ.

**Container.** A regular M-gon with centre (cx, cy), orientation φ and side length s. Vertex k = 0..M−1 is at

    (cx, cy) + (s / (2 sin(π/M)))·(cos(φ − π/2 + π/M + 2πk/M), sin(φ − π/2 + π/M + 2πk/M))

So at φ = 0 the container has a horizontal bottom edge. A circle container is given by its centre and radius r; its score is its diameter 2r.

**Score.** The container side length s for a polygon container; the diameter 2r for a circle container. Smaller is better. Scores are stored at full double precision and displayed with six decimals.

**Validity.** Pieces may touch, but their interiors must not overlap. Every piece lies inside the closed container. The server's validation is authoritative.

**Literature values.** Published sources differ (radius or diameter, side or circumradius). Every imported value is converted to these conventions and the conversion note is stored with the record; see [RECORDS.md](RECORDS.md).

### Units

[EST] On 2026-10-27 the unit of circle pieces changed. Before, a circle piece had radius 1 and a circle container was scored by its radius. Now **a disk has diameter 1** (radius 1/2), **a ball has diameter 1**, and **a circle or ball container is scored by its diameter**. Polygon pieces keep side 1; polygon and polyhedral containers keep their side, edge or scale; angles are unchanged. Statuses, citations and `proven` flags were carried over unchanged.

How the stored scores moved ([CALC], exact in binary floating point, since every factor is a power of 2; coordinates of disks halve in every case):

| Problem | Old score | New score | Factor |
|---|---|---|---|
| Circles in a polygon (N = 0, M >= 3) | container side s | s / 2 | 1/2 |
| Circles in a circle (N = 0, M = 0) | container radius rho | container diameter, the same number rho | 1 |
| Polygons in a circle (N >= 3, M = 0) | container radius | container diameter | 2 |
| Polygons in a polygon; polyhedra | unchanged | unchanged | 1 |
| Balls in a ball | container radius | container diameter | 1 (no research records; entries and code only) |
| Curved, disk pieces (N = 0) | K = -1, 0, 1 | archived; K = +-1 disk problems are open again, see [CURVED.md](spaces/CURVED.md) | |

Why: the container's diameter in disk diameters is the number Packomania lists as the "ratio" for circles in a circle and is Friedman's r for them (a container radius measured in circle radii), so a circle container's score now equals the published value, and the conversions in [RECORDS.md](RECORDS.md) lose their factor of 2. A disk of diameter 1 is also the same kind of "unit piece" as a polygon of side 1.

Some code keeps radius 1 inside and converts exactly at its public edge (lengths times 2 on entry, times 1/2 on exit): the kernels of `packages/surface`, `curved`, `sphere`, `torus`, `boundary` and `balls`, and the certifiers under `python/`. Their documentation says which unit a statement uses. The API, the storage and the records are always in the units above, and a request that carries disk or ball data must say `units: "diameter"`.

## Geometry model

- **Pieces are fixed in world coordinates; the container rotates.** The container orientation φ is part of the configuration. Rotating the whole arrangement by −φ is equivalent, but storing φ keeps piece coordinates stable while the user searches over orientations.
- **Tolerance.** `TOL = 1e-9` in piece units (side 1 for polygons, diameter 1 for disks). Two pieces overlap when their separation is below −TOL. Separation in [−TOL, TOL] counts as touching and is valid.
- **Overlap test.** Separating-axis theorem. For regular polygons the support function is known in closed form, so a pair costs O(N), not O(N²). A vertex-array SAT is kept as the reference and cross-tested. **[CALC]** For pieces of 12 sides or more, the overlap search (`pairSeparation`, since 2026-10-21) evaluates the axes outward from the line of centres and stops once a bound shows that no axis left can reach the best gap: about 2 axes instead of 2N for pieces near contact, 0.8 µs per pair instead of 1.3 µs at N = 12 and 11.6 µs at N = 100. It returns the same double as the full test (the argument is in the code; 10⁷ fuzzed pairs agree).
- **Broad phase.** Uniform grid with cell size 2R (R = circumradius, or 1/2 for circles); only neighbouring cells are tested.
- **Enclosing M-gon at fixed φ [CALC].** Minimise the apothem a over (cx, cy, a) subject to hⱼ ≤ a + c·uⱼ. Solved exactly through the dual: a* is the maximum of Σλⱼhⱼ over antipodal pairs of normals and over triples of normals that positively span the plane, with λ fixed by the normals alone. No feasibility checks are needed, and for equally spaced normals the weights are a sine table. Then s = 2a·tan(π/M). The supports hⱼ are the largest projections of the hull of all N·P vertices. At one orientation (`enclose`, since 2026-10-21) they come from the vertices of the few pieces whose centre is within R − r of the highest along each normal, which gives the same doubles whenever the largest projection beats the second by 64 ε C (C bounding the coordinates; the proof is in `candidateSupports`); otherwise, as when a piece's edge lies along a container side exactly, the hull is built as before.
- **Enclosing circle.** Welzl's algorithm on the convex hull of the piece vertices. Circle pieces are congruent, so the answer is the enclosing circle of the centres plus 1/2 (its diameter is the score).
- **Auto-orient.** s(φ) has period 2π/M. Dense uniform sample over one period, then golden-section refinement around the best local minima. The current φ and φ = 0 are always candidates, so the result is never worse than either. This is a search, not a proof of the global minimum over φ.
- **Strict verification.** Shrink every piece by (1 − ε) about its centre, require strictly positive separation and strict containment, and report s / (1 − ε).

## Scoring rule

The server recomputes everything from the submitted poses. It scores the smallest container at the submitted `container_phi` (0 when it is missing) and does not search for a better orientation (decided 2026-10-21). Clients turn the container to its best orientation before they submit, with the same geometry code: the board does it when Submit is pressed, Tighter before every send, and the solver's result is oriented at the end of each run. The server's score is then exactly the score the client computed.

This reverses the rule of 2026-10-07, under which the server also ran its own orientation search and kept the smaller size. That search was most of the verification time on large problems: 41.5 ms of 43.5 ms per board on average over Tighter's frontier (containers of 21 to 100 sides), against 2 ms for the check itself. Scoring at the orientation sent is sound, because the server still computes the container itself, so a client only chooses which valid container it is scored by. Entries stored before 2026-10-21 keep the scores they were given; a new entry must be oriented to compete with them.

## Leaderboard rule

Each (N, M, P) keeps one entry, its leader (`KEEP_PER_PROBLEM`, 1 since 2026-10-18, before that 3; a running tally keeps the number received). Every other entry is deleted when it is overtaken or does not lead. The exception is a leader pending review: the best entry that is not pending is kept behind it, so that rejecting the claim restores the previous record. A rejected or removed entry is deleted, so removing a leader that is not pending leaves the problem without a site entry. Pieces are stored as little-endian Float64 triples, 24 bytes per piece, in the `pieces` column. Rows from before 2026-10-18 hold JSON text there, are still read, and are converted and pruned by a background migration in the server (see `docs/DEPLOY_FLY.md`). The leader is the earliest listed entry whose score is within a relative 1e-9 (`SCORE_TIE`) of the smallest listed score. The tolerance has the magnitude of `TOL`, because a smaller difference cannot be told apart from the slack that validity allows; an entry of equal quality therefore never displaces an earlier one, and the response to a submission says whether it leads (`leader`, `leader_score`). Live events are sent only when the leader changes, and only to the streams that follow the problem (`GET /api/events?keys=N/M/P,N/M/*`, decided 2026-10-21): the board follows its problem, the records page its pair of shapes, Tighter its queue and the records it holds, so that a change costs a write per interested viewer rather than one per open page. A stream without keys follows every problem, for an overview or a script. Entries that beat the literature are shown with a "pending verification" highlight until reviewed on the admin page.

A problem whose published record has status `proven` or `trivial_tiling` is closed (`closedToSubmissions`): the server refuses submissions with HTTP 409 before examining them, and entries stored earlier are no longer listed, so the published packing stands alone. `proven_unrefereed` and `best_known` problems stay open, the first so that a counterexample to an unrefereed proof can still be entered. Rows of closed problems are kept in the database, and their share links keep working.

## How an entry was found

A submission says how its packing was found (`found_with`: `hand`, `optimizer`, `optimizer_edited` or `external`; decided 2026-10-13, replacing the self-declared Human/AI `agent`). Optimizer entries also carry the registered `method`, its resolved `method_params` (at most 4 KB of JSON), `seed` and `budget`, and optimizer and `external` ones an optional `software` name (the program that ran the search, such as the volunteer client, or one's own tool), so that a result can be reproduced. Only the short `found_with` label is shown and listed; the full record is returned by `GET /api/submissions/{id}`. The free-text `agent_note` is the submitter's own and is never filled in automatically. `parseProvenance` (geometry package) validates the fields; the store adds their columns to an older database when it opens it, and rows stored before have `found_with` null ("not recorded"). The legacy `agent` field is accepted and ignored, except that `agent: "ai"` without `found_with` is stored as not recorded rather than as by hand; the column stays in old databases and new rows store an empty string in it.

On the board the attribution is a function of the board and its lineage (`apps/web/src/found-with.ts`): a board that is exactly an accepted optimizer result is `optimizer`; an edit of such a board, or of an edited one, is `optimizer_edited` with the same run; a load from elsewhere or an empty board is `hand`; undo, redo and a reload return a board to what it was when made. Accepted results and edited boards are kept in local storage (`polypack.solve.accepted`, `polypack.solve.lineage`).

## Limits

N and M: 0 (circle) or 3 to 100. P: 1 to 500. Coordinates: |x|, |y| ≤ 1e6.

## Solver foundation

**[EST]** `packages/solver` (`@polypack/solver`) is consumed as TypeScript source and typechecks without DOM or Node ambient types. All scoring and validity use shared geometry; trials may request fixed orientation, while the final result is auto-oriented, so that it is ready to submit: the server scores it at its `container_phi`. Source: `packages/solver/src/`, `tsconfig.core.json`.

**[CALC]** Orchestration and float64 contact SQP/Newton stay in TypeScript so they can run unchanged in browser Workers, Node and Cloudflare Workers. A structural runtime adapter supplies performance measurements, MessageChannel yields and fallback timers. Framework methods share budgets, seeded randomness, pause/stop controls and progress; a synchronous geometry operation remains an atomic boundary that cannot be preempted. See [the solver README](../packages/solver/README.md) and [SOLVER_FRAMEWORK.md](SOLVER_FRAMEWORK.md).

**[CALC]** Python is limited to optional mpmath refinement at 50 working digits and an independent standard-library validity/enclosure/orientation reference. Keeping arbitrary precision outside the browser avoids a browser runtime dependency; Python refinements require shared TypeScript acceptance. The independent corpus test includes tight contacts and tolerance-boundary valid/invalid cases nested to preserve the existing server test. Local-venv high-precision measurements succeeded on five squares and seven circles; the actual ten-hexagon corpus run retained its valid input after rejecting refinement. Source: `python/README.md`, `python/measurements.json`.

## Browser solver integration (2026-10-11)

**[EST]** The website consumes `@polypack/solver` in a Vite module Web Worker. Registry metadata supplies the method selector, defaults and settings schemas; type-only imports keep the search implementations out of the main browser bundle. The existing algorithms and final float64 polish run unchanged. Source: `apps/web/src/solve-worker.ts`, `solve-runtime.ts`, `solve-protocol.ts` and `solve-panel.ts`.

**[CALC]** Job IDs and per-worker identity reject stale messages. The worker owns cooperative pause/abort flags and retains the best complete strict progress candidate, with its evaluated container orientation. The main thread renders a read-only preview separately from Board state/history/storage. Acceptance loads a final strict result in one undoable change; changing board configuration cancels outstanding jobs. Stop requests terminate an unresponsive worker after one second, retaining only its last received strict preview and labeling that fallback separately from a completed Result.

**[EST]** Scalar and nested method settings come from schemas, with numeric angular settings converted to degrees for display and back to radians when changed. Untouched fields remain omitted to preserve exact library defaults. Optional configuration JSON keeps storage radians. Run downloads contain the original request/start, seed, budget, resolved Result parameters, best configuration and trace. Source: `solve-params.ts` and `solve-panel.ts`.

The seven optimizers, the seed generators and contact polish are available on the website. Population/LLM search, CLI and HTTP solver jobs remain later build work. Python arbitrary-precision polish is still optional and is not invoked by the browser.

## The other dimensions on the board (2026-10-24, menus 2026-10-25)

**[EST]** The board's Problem set menu, one option per kind grouped by dimension (2D in 2D: Flat, Curved; 2D on 3D: Polyhedral surfaces, Sphere, Torus; 3D in 3D: Polyhedra, Balls; 3D on 4D: Polytope boundaries; then 4D in 4D, 4D on 5D, 5D in 5D, ... 9D on 10D, 10D in 10D, one option each), is built from one table, `apps/web/src/dimension-table.ts`. It replaced the Dimension and Kind menus. A kind other than Flat shows a problem of the curved, surface, sphere, torus, boundary, polyhedra, balls or ndim catalogue (the API's spaces; `ndim` backs 4D in 4D to 10D in 10D, one family each, and `boundary` backs 3D on 4D and 4D on 5D to 9D on 10D: a family holds the part of a space its scope names) in place of the polygon board, whose parts are hidden and kept as they are. The space code loads with a dynamic import when such a kind is chosen; the default board carries only the menu, the table and the address (`#space=<problem id>`). A run is a sequence of rounds of the space's search in a Web Worker, each the job the volunteer client runs (`packages/spaces/src/search`), from the best so far with a seed mixed from the run's seed; pause and stop end the worker at once, and a paused round is run again from its start, so a run on an evaluation budget is reproducible with or without pauses. Results pass the server's rule in the worker and again on the page before they can be submitted to `POST /api/spaces/submit`. The server stores a kept free-torus entry with its basis Lagrange-Gauss reduced and right-handed, the same lattice and score (`storedSpaceConfig`), so that every reader can draw it. Source: `apps/web/src/space/`, `apps/web/src/dimension-switch.ts`. Design, measurements and an interface for other pages: [spaces/BOARD.md](spaces/BOARD.md).

## 3D on 4D in the spaces registry (2026-10-25)

**[EST]** The fifth space, `boundary` (balls of diameter 1 and unit cubes on the boundary of a tesseract; [spaces/BOUNDARY.md](spaces/BOUNDARY.md)), goes through the same registry as the other four, `packages/spaces`, so the server, the board and the volunteer client need no space-specific code beyond their drawings. Its ids `boundary/tesseract/<ball|cube>/<P>` are read by the boundary package's own parser (`parseBoundaryId`); its configurations `{s, pieces: [{cell, u, q?}]}` are read by the registry (malformed input is a 400) and judged by the boundary package's float validator, `validateBoundary`, under the registry's rule: the touching tolerance 1e-9, the strict 1e-11 for an entry below the research record, P as in the id, the lower bound before any geometry, and the configuration stored as it was sent. A listing of a boundary problem also carries `extra: {nofold: {value, label}, fold_gain}`: the best edge with every piece inside one cell, and the research record's gain over it. Its search, `searchBoundary`, runs as one call per job of `runSpaceJob` (the board's rounds and the volunteer client's jobs), with the job's seed, its evaluation cap and the gate's stop, pause and active time; `BOUNDARY_ROUND_EVALS` = 300,000 evaluations make a round about as long as a sphere or torus round of 10,000. A job that ends at the search's own floor (aligned cubes at s = 1) ends the volunteer client's work on that problem. Source: `packages/spaces/src/{ids,info,validate,records}.ts`, `packages/spaces/src/search/{model,run,engine}.ts`.

**[CALC]** Work bounds: P is at most 64 (the catalogue has 16), s at most 1e4, and one piece may cross at most 1024 chains of cells. Every research record and 1,449 random valid single balls and cubes need at most 79 chains. With the cheap tests the validator runs first (the volume bound, then each piece against its own cell's edges), checks of 64 pieces took 0.1 to 20 ms on an Apple Silicon laptop; the 64-ball grid at s = 4, which is valid, took the longest. The server keeps the 32 records in about 55 kB of heap (all five catalogues about 6 MB).

## The nD spaces on the site (2026-11-01)

**[EST]** The API has eight spaces: `surface`, `curved`, `sphere`, `torus`, `boundary`, `polyhedra`, `balls` and `ndim`. Two of them back more than one dimension on the site. `ndim` (convex polytopes or balls in a polytope or ball, 4D to 10D, 6,131 problems; [spaces/NDIM.md](spaces/NDIM.md)) is 4D in 4D to 10D in 10D, a dimension per value of the id's `d`. `boundary` is 3D on 4D (the tesseract and the five regular 4-polytopes, 816 problems: balls, the tesseract's aligned cubes and the five Platonic solids) and, with the d-cubes (4,288 problems), 4D on 5D to 9D on 10D ([spaces/BOUNDARY.md](spaces/BOUNDARY.md) 4B). The table of dimensions gives each such family a scope (the part of the space it shows) and a key; the menu, the dimensions page, the Records page and `#space=<id>` addresses resolve to the family whose scope holds the id. The board draws 4D in 4D as a 3D slice and the others as a table and a chart; none of them is in Tighter. See [spaces/BOARD.md](spaces/BOARD.md).
