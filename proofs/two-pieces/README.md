# Two pieces: exact optima for P = 2

Machine checks for the pages

| Page | Problem | Optimal side | Lower bound |
|---|---|---|---|
| [docs/proofs/two-pieces-4-5.md](../../docs/proofs/two-pieces-4-5.md) | 2 squares in a pentagon (4/5/2) | $(4 + \tan 36^\circ)\tan 18^\circ = 1.535746762431415$ | corner bound + Lemma 7 (certificate) |
| [docs/proofs/two-pieces-5-6.md](../../docs/proofs/two-pieces-5-6.md) | 2 pentagons in a hexagon (5/6/2) | $r_5 + R_5 = 1.538841768587627$ | written proof (widths) |
| [docs/proofs/two-pieces-6-5.md](../../docs/proofs/two-pieces-6-5.md) | 2 hexagons in a pentagon (6/5/2) | $4\sqrt3\sin 18^\circ + \tan 18^\circ = 2.465852234871446$ | corner bound + Lemma 7 (certificate, second order) |
| [docs/proofs/two-pieces-7-6.md](../../docs/proofs/two-pieces-7-6.md) | 2 heptagons in a hexagon (7/6/2) | $\frac{1}{\cos(\pi/42)}\left(\frac12\cot\frac\pi7 + \frac{\cos(2\pi/21) + \cot(\pi/7)\sin(4\pi/21)}{\sqrt3}\right) = 2.271666211115017$ | corner bound + Lemma 7 (certificate, at a kink) |

The method (squares page, Sections 4–5): a line separates the two pieces; each lies in the corner of the container at the vertex extreme on its side; a two-constraint duality bound (Lemma 3) bounds its depth in that corner; that bound is concave in the piece's angle between three special orientations (Lemma 4). What is left is an inequality in one variable, the direction of the separating line (Lemma 7), checked here.

## Commands

From the repository root. Python 3 (standard library only), Node with `tsx` from the repository's `node_modules`.

```sh
# checker 1 (Python, fractions): closed forms, packings, certificates      ~25 s
python3 proofs/two-pieces/python/check_two_pieces.py
# checker 2 (TypeScript, BigInt), written separately                        ~3 s
npx tsx proofs/two-pieces/ts/checker2.ts
# both checkers must reject 7 corrupted certificates, s* +- 1e-6 for every
# problem, and the 4/5/2 domino alone at s* - 1e-6                          ~15 s
python3 proofs/two-pieces/python/test_mutations.py
# third check of Lemma 7 for 4/5/2 with z3 (nine files unsat, two controls sat; ~1 min)
python3 proofs/two-pieces/smt/make_smt_452.py
for f in proofs/two-pieces/smt/*.smt2; do echo "$(z3 -T:600 $f) $f"; done
# sanity check with the site's floating-point geometry (not a proof step)
npx tsx proofs/two-pieces/ts/site_check.ts
# module self-tests
python3 proofs/two-pieces/python/qinterval.py
python3 proofs/two-pieces/python/cyclotomic.py
# the independent review's check: own code, no certificates                 ~1 min
python3 proofs/two-pieces/review/indep_check.py
```

One problem only: append `4/5/2`, `5/6/2`, `6/5/2` or `7/6/2` to the first two commands.

To rebuild the certificates and `certificates/packings.json` (deterministic; about 30 s), then the figures:

```sh
python3 proofs/two-pieces/python/check_two_pieces.py --search
python3 proofs/two-pieces/python/figures.py
```

Each checker prints a JSON line per problem and ends with `ALL CHECKS PASSED`; any failed claim raises an error. The Python scripts do not write `__pycache__` (and `.gitignore` here ignores it).

## Files

- `python/qinterval.py`: rational interval arithmetic, endpoints rounded outward to $2^{-200}$; $\pi$ by Machin's formula; $\cos(\pi q)$, $\sin(\pi q)$ on intervals from Taylor enclosures at the ends and the critical points inside.
- `python/cyclotomic.py`: exact arithmetic in $\mathbb Q(\zeta_n)$ (reduction modulo $\Phi_n$, inverses by Gaussian elimination, signs of real elements by an exact zero test and a rational enclosure).
- `python/wedge_bound.py`: the functions $G_X$, $T_{XY}$ and their first and second derivatives in interval arithmetic and exactly; `search` builds a certificate, `verify_certificate` re-checks one from scratch.
- `python/construction.py`: exact check of a packing (every vertex in the closed container, a separating line, contacts, the vertices on the line and the vertices common to both pieces).
- `python/check_two_pieces.py`: checker 1, the driver: closed forms of $s^\ast$, constructions with the contact pattern each page states (`claims`), certificates.
- `python/test_mutations.py`: mutation tests for both checkers.
- `python/figures.py`: the SVG figures of the pages (floating point, illustration only).
- `ts/checker2.ts`: checker 2. Different algorithms throughout: $\pi$ by Størmer's formula; $\cos$/$\sin$ of an interval by the mean-value form; support function as a maximum over vertices; dyadic fixed-point intervals; $\mathbb Q(\zeta_n)$ as the group ring $\mathbb Q[x]/(x^n - 1)$ with $\Phi_n$ from the Möbius product and inverses by the norm. The 4/5/2 domino is checked in the frame of the squares page, Section 3 (pentagon from its five vertices, containment by cross products). Test hooks: `TWO_PIECES_CERT_DIR`, `TWO_PIECES_S_SHIFT`, `TWO_PIECES_DOMINO_ONLY` (used only by the mutation tests; the output then says `TEST MODE`).
- `smt/make_smt_452.py` and the eleven `smt/*.smt2` files it writes: Lemma 7 for 4/5/2 from the closed forms of the squares page (Section 6), as polynomial systems for z3's nonlinear real arithmetic (`qfnra-nlsat`). The nine `lemma7-4-5-XY.smt2` must be `unsat` (they are, in 0.01 to 37 s each with z3 5.3.3); the two `control-*.smt2` must be `sat`.
- `ts/site_check.ts`: scores the packings with `packages/geometry` (`evaluate`, `strictVerify`).
- `certificates/lemma7-4-5.json`, `lemma7-6-5.json`, `lemma7-7-6.json`: the certificates of Lemma 7 (94, 434 and 107 intervals). Angles are in units of $\pi$; `tau` is the direction $\delta/\pi$ of the separating normal. Entry kinds: `S` (all nine pairs positive on the interval), `T` (one pair positive), `dT` (one pair, zero at the `anchor`, derivative of sign `side` on the interval), `d2T` (one pair with value and derivative zero at the anchor, second derivative positive). `anchors` lists the exact zeros.
- `review/indep_check.py`: the independent review's check, written from the pages only (it imports nothing from `python/` or `ts/` and does not read the certificates): own $\pi$ (Euler's formula), rational intervals on the grid $10^{-60}$, $\mathbb Q(\zeta_n)$ as fractions of polynomials; it rebuilds every packing exactly and re-proves Lemma 7 for each pair by bisection, with interval automatic differentiation next to the tight points.
- `certificates/packings.json`: floating-point poses of the constructed packings in the site's convention (for `site_check.ts` and the figures; the checkers rebuild the packings exactly from their descriptions).

## What each check establishes

| Claim | Where | Checker 1 (Python) | Checker 2 (TypeScript) | z3 |
|---|---|---|---|---|
| Lemma 7, $T_{XY} \ge 0$ on $[0, \pi/M]$, all nine pairs | pages, Lemma 7 | certificate re-checked, exact anchors in $\mathbb Q(\zeta_n)$ | same certificate, own arithmetic | 4/5/2 only, from the closed forms of the squares page |
| packing at $s^\ast$ (upper bound) | pages, Section 3 (5/6/2: Section 4) | exact, $\mathbb Q(\zeta_n)$; for 4/5/2 the corner packing and the domino | exact, own arithmetic; for 4/5/2 the corner packing and the domino (the domino in another frame, by cross products) | |
| contacts stated on the pages (vertex–side contacts; vertices on the separating line; common vertices, e.g. the shared face of 6/5/2) | pages, Section 3 (5/6/2: Section 4) | exact | exact | |
| closed forms of $s^\ast$ | pages, Section 2 | exact | exact | |
| closed forms $G_e, G_\pm$ for squares | squares page, Section 6 | exact, at nine angles | | |

Lemmas 1–6 and the 5/6/2 lower bound are written proofs on the pages; no computer step is involved there. The review's check (`review/indep_check.py`) repeats Lemma 7 and the packings for 4/5/2, 6/5/2 and 7/6/2 (and the packing for 5/6/2) without the certificates.
