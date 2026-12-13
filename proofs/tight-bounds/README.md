# Tight bounds: checks for docs/proofs/tight-bounds.md

Machine checks for the page [docs/proofs/tight-bounds.md](../../docs/proofs/tight-bounds.md): exact optima where the site's lower bound `flatLowerBound` meets the best known packing (two and five regular octagons in a square, and the families of Theorems 3–6), the rigorous scan of every flat problem, and the list of circle-container optima not recorded as proven.

Tools: Node with `tsx` from the repository's `node_modules`, the `z3` command-line solver, Python 3 (standard library only). Run everything from the repository root. Commands that write files write them to a temporary directory, `T="${TMPDIR:-/tmp}"`, except where they regenerate a committed file on purpose.

## Theorems 1 and 2 (two and five octagons in a square)

| command | time | establishes |
|---|---|---|
| `npx tsx proofs/tight-bounds/check/check.ts proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json` | 1 s | first exact checker (BigInt rationals in Q(√2)): the certificates are packings at sides 2 + 3√2/2 and 3 + 2√2, and cot(π/8)·D equals the side |
| `npx tsx proofs/tight-bounds/check/selftest.ts proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json` | 1 s | the first checker rejects perturbed certificates (side −1e-9, piece moved 1e-9, D +1e-9, container turned 45°) |
| `python3 proofs/tight-bounds/check/z3_check.py proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json` | 2 s | second, independent checker: SMT-LIB problems decided by z3 (36 and 57 checks); `--keep DIR` keeps the files, each re-runnable with `z3 FILE` |
| `python3 proofs/tight-bounds/check/z3_check.py --selftest proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json` | 5 s | the second checker rejects perturbed certificates |
| `python3 proofs/tight-bounds/review/exact_packings.py` | 6 s | a third, independently written exact check (polygon clipping in Q(√2), Q(√3)) of these certificates and of the family packings for N = 6, 8, 12 (see `review/README.md`) |
| `npx tsx proofs/tight-bounds/check/site_eval.ts proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json` | 1 s | floating-point cross-check with the site's `evaluate` and `strictVerify` (no claim rests on it) |

## Lemma 4 (geometric steps, z3)

| command | time | expected | establishes |
|---|---|---|---|
| `z3 proofs/tight-bounds/lemmas/two-points.smt2` | <1 s | `unsat` | Lemma 4(a) for t = 1 |
| `z3 proofs/tight-bounds/lemmas/disk-angle.smt2` | 6 s | `unsat unsat sat sat` | Lemmas 4(e), 4(h): the inequality after the pigeonhole on arguments |
| `z3 proofs/tight-bounds/lemmas/triangle-four-points.smt2` | <1 s | `unsat unsat sat` | Lemma 4(f): the three kites cover the triangle and have diameter t/√3 |
| `z3 proofs/tight-bounds/lemmas/triangle-five-points.smt2` | 1 s | `unsat` ×5, `sat` | Lemma 4(g): the four half-size triangles cover the triangle and have diameter t/2 |
| `z3 proofs/tight-bounds/lemmas/nine-points.smt2` | <1 s | `unsat` ×4, `sat` | Lemma 4(i): the rectangle fact (R) and the estimates of Schaer's iteration |

The pigeonhole steps are written proofs only.

## Theorems 3 and 6 (families)

| command | time | establishes |
|---|---|---|
| `python3 proofs/tight-bounds/families/families.py --check-instances proofs/tight-bounds/results/family-instances.json --certificates "$T/family-certificates.json" --poses "$T/family-poses.json"` | 60 s | exact check (Fractions in Q(√2), Q(√3)) of every disk configuration: containment, non-overlap, exact contact directions; conditions (a)–(c) of Lemma 6 for N ≤ 100 (rigorous intervals for cos(π/N)); the list of instances equals the committed `results/family-instances.json` (exit status 1 otherwise). Writes, to `$T` only, the exact certificates and the floating-point packings used below. `--instances FILE` regenerates the committed list. |
| `npx tsx proofs/tight-bounds/check/check_family.ts "$T/family-certificates.json"` | 2–3 min | exact check with `check.ts` of the 55 disk configurations (a second check of them) and of the 60 polygon packings with N ∈ {6, 8, 12}, whose vertices lie in Q(√3) or Q(√2); each certificate must pass, and must fail after the side is lowered by 1e-9 and after its closest pair is brought closer by 1e-9 of their distance |
| `npx tsx proofs/tight-bounds/families/site_check.ts "$T/family-poses.json"` | 15 s | the 528 polygon packings are valid for the site's own code at cot(π/N)·D (floating point; no claim rests on it) |

Theorems 4 and 5 are written proofs with no computer step.

## The scan and the coverage table (cross-references, not proof steps)

These read the live site; the download (about 190 MB) is not committed, so they cannot be re-run from the repository alone. They carry no step of any proof.

| command | time | does |
|---|---|---|
| `python3 proofs/tight-bounds/scan/rigorous.py` | <1 s | self-test of the interval enclosures (π by Machin, sin/cos by alternating series, outward rounding), also used by `families.py` |
| `python3 -I proofs/tight-bounds/scan/fetch_site.py "$T/site-best.jsonl"` | about 45 min | read-only GET of `/api/records?N=..&M=..` for every pair of `/api/records/pairs`; one request at a time; resumable |
| `python3 proofs/tight-bounds/scan/scan_bounds.py --out proofs/tight-bounds/results "$T/site-best.jsonl" > "$T/scan-report.json"` | 2 min | rigorous enclosure of the five rules of `flatLowerBound` for all literature records and site entries; candidates (within 1e-9) and entries below the bound; regenerates `results/scan-summary.json` and `results/scan-site-flagged.csv` |
| `python3 proofs/tight-bounds/scan/coverage.py "$T/scan-report.json" "$T/site-best.jsonl" > proofs/tight-bounds/results/coverage.csv` | 20 s | every instance of Theorems 1–6 (N, M ≤ 100, P ≤ 500) with its exact value, lower-bound source and its basis (proved here / cites Oler's inequality / cited, not read / unproved literature claim), record status and site best; on stderr the flagged problems by theorem and basis, and those no theorem covers |
| `python3 proofs/tight-bounds/scan/circle_floor_status.py "$T/site-best.jsonl" > proofs/tight-bounds/results/circle-floor-status.csv` | 5 s | the optima of docs/proofs/circle-container-floor.md against data/records.json and the site |
| `python3 proofs/tight-bounds/figures.py` | <1 s | redraws docs/proofs/figures/tight-bounds-octagons.svg |

The files in `results/` come from the download of 2026-12-05/06; `coverage.csv` and `family-instances.json` were regenerated from it on 2026-12-06 after the lower-bound changes of the page's changelog. A later run reads the site as it is then.

## Files

- `certificates/8-4-2.json`, `certificates/8-4-5.json`: the packings of Theorems 1 and 2, coordinates `[a, b]` = a + b√2, angles as multiples of π, in the site's pose conventions (PROMPT.md section 2); with the bound `cot(π/8) · D`.
- `check/quadratic.ts`: exact arithmetic in Q(√d). `check/check.ts`: first checker (also used for the families). `check/selftest.ts`: its negative tests. `check/check_family.ts`: the family certificates with negative tests. `check/z3_check.py`: second checker. `check/site_eval.ts`: float cross-check.
- `lemmas/*.smt2`: z3 checks of the geometric steps of Lemma 4.
- `families/families.py`: Section 7 of the page. `families/site_check.ts`: float cross-check of the family packings.
- `review/`: independently written checks (`exact_packings.py`, `site_compare.py`; see `review/README.md`).
- `scan/rigorous.py`: interval arithmetic. `scan/exact_values.py`: closed forms of 39 proven disk values, each checked against its printed decimal. `scan/scan_bounds.py`: the scan. `scan/fetch_site.py`: the download. `scan/coverage.py`, `scan/circle_floor_status.py`: the tables.
- `results/`: `scan-summary.json` (counts; the literature candidates), `scan-site-flagged.csv` (the 1,009 flagged site entries), `coverage.csv` (1,051 instances of the theorems), `family-instances.json`, `circle-floor-status.csv` (276 pairs).
