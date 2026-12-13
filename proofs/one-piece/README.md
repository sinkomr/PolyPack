# One piece: a regular N-gon in a regular M-gon

Machine checks for [docs/proofs/one-piece.md](../../docs/proofs/one-piece.md): the smallest regular M-gon holding one regular N-gon of side 1, for every ordered pair N != M with 3 <= N, M <= 12 (PolyPack problems N/M/1).

## Commands

From the repository root (Python 3 standard library; Node with the repository's `tsx`):

```sh
python3 proofs/one-piece/check_one_piece.py
npx tsx proofs/one-piece/check-one-piece.ts
python3 proofs/one-piece/negative_tests.py
```

Each exits with status 0 only if every check passes. Run them in this order: the TypeScript checker compares its values with `results.json`, written by the Python checker, and the negative tests read it too. Together they take about a minute and a quarter.

Every check in `check_one_piece.py` raises `CheckFailure` explicitly; the file has no `assert` statement, so `python3 -O` (which strips asserts) gives the same verdict. `negative_tests.py` checks this and runs the Python checker on each corrupted certificate both with and without `-O`.

A third exact check, written separately and sharing no code with the two checkers, is in `review/` (see `review/README.md`): `python3 proofs/one-piece/review/review_check.py` (eleven listed pairs, about 5 s) or with `--all` (all 90, about 90 s).

Regenerating the certificates and the figures (floating point; the certificate file comes out byte for byte the same):

```sh
python3 proofs/one-piece/find_certificates.py
python3 proofs/one-piece/figures.py
```

## Files

| File | Role |
|---|---|
| `certificates.json` | The 90 certificates: for each pair the end `theta_star` of the fundamental interval (0 for theta = 0, 1 for theta = pi/L, L = lcm(N, M)), the balanced support (`support`: container sides j, `vertices`: piece vertices k), two `pins` that define the optimal translation, and the `tight` contacts (side, vertex). `role` is `listed` (the eleven PolyPack problems of Theorem 1), `validation` (19 pairs with literature values, Theorem 2) or `extension` (60 further pairs, Theorem 3). `float_guide` holds floating-point values for orientation; no checker reads them. |
| `find_certificates.py` | Floating-point search that writes `certificates.json`. Carries no claim. |
| `check_one_piece.py` | Exact checker 1 (Python, `fractions`). Proves (C1)-(C3) of the page's Lemma 6 in the cyclotomic field Q(zeta_4L), checks (C4) (the published formulas and the page's closed forms), compares with `data/records.json` and `site-snapshot.json`, parses the page's tables, writes `results.json`. |
| `check-one-piece.ts` | Exact checker 2 (TypeScript, BigInt), written independently with another formulation (complex points, PolyPack's vertex formulas, cross products, Mobius-product cyclotomic polynomial, complex interval evaluation). Proves (C1)-(C3) and the page's identities for rho*. |
| `negative_tests.py` | Corrupts certificates in twelve ways (each must be rejected by the TypeScript checker and by the Python checker with and without `-O`) and the page in six ways (each must be rejected by the page check); also checks that `check_one_piece.py` has no `assert` statement. |
| `review/` | The independent review: a third exact checker (`review_check.py`, real subfield arithmetic, Descartes root isolation) and floating-point cross-checks. |
| `results.json` | Output of checker 1: 30-digit enclosures of each optimum, rho*, contacts, PolyPack poses (`site_pose`: piece centre and rotation, container centred at the origin with phi = 0, side = the score). |
| `site-snapshot.json` | Best site scores read on 2026-12-05 by read-only GET requests to `https://polypack.fly.dev/api/records`; used only in a remark. |
| `figures.py` | Writes `docs/proofs/figures/one-piece-optima.svg` and `docs/proofs/figures/one-piece-bound.svg` (illustrations, floating point). |

## Conventions

Piece of circumradius 1 with vertex k at angle theta + pi/2 + 2 pi k/N from its centre (PolyPack's pose formula, scaled). Container {x : <x, u_j> <= rho} with u_j = e(-pi/2 + 2 pi j/M): side j joins PolyPack's container vertices j - 1 and j, side 0 is the bottom side. The score of a container of inradius rho is rho tan(pi/M) / sin(pi/N).

## What is proved, and how

For a fixed rotation theta, a positive combination of two or three containment inequalities whose side normals balance removes the translation and gives the lower bound g(theta), a sinusoid in theta. By symmetry theta may be taken in [0, pi/L]; an interpolation identity shows that g on this interval is at least its smaller end value. A certificate is valid when g(other end) > g(theta*) > 0 and the placement at theta* with inradius g(theta*), translated by the pins, satisfies every vertex-side inequality. Both checkers decide every equality as an identity in Q(zeta_4L) and every inequality by a rigorous rational enclosure.
