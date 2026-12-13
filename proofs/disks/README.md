# Two and three disks: machine checks

Checks for [docs/proofs/disks-two.md](../../docs/proofs/disks-two.md) (two disks of diameter 1 in a regular $M$-gon or a circle) and [docs/proofs/disks-three.md](../../docs/proofs/disks-three.md) (three disks in a regular $M$-gon). Each statement is checked by two independently written programs:

- **Checker A** (`python/`, Python standard library only): exact arithmetic in cyclotomic fields $\mathbb Q(\zeta_N)$ with `fractions`, and rational interval arithmetic with outward rounding.
- **Checker B** (`ts/`, TypeScript with BigInt, run with the repository's `tsx`): exact arithmetic in the real field $\mathbb Q(g)$, $g = 2\cos(2\pi/N)$, rational interval arithmetic on a fixed binary grid, and z3 for the exact facts (`z3/*.smt2`). z3 receives each fact as an unreduced term in $g$ (no reduction modulo the minimal polynomial, no division), so its answer is an independent decision, not a replay of checker B's reduction.

Floating point is used for drawing the figures, in the exploratory searches `python/explore.py` and `review/sample_three.py` (not part of any proof), for printing, and to choose starting points or rational constants that are then checked exactly (for example the isolating interval of $g$ and integer square roots in checker B). It never carries a claim.

## Commands

From the repository root:

```sh
python3 proofs/disks/python/check_two.py
npx tsx proofs/disks/ts/check-two.ts
python3 proofs/disks/python/check_three.py
npx tsx proofs/disks/ts/check-three.ts
for f in proofs/disks/z3/*.smt2; do z3 "$f"; done
python3 proofs/disks/python/z3_check.py
python3 proofs/disks/review/indep_three.py 4 5 7 8 10 11 13 14 16 17 19 20
python3 proofs/disks/python/figures.py
```

Each checker must end with "all checks passed", and the z3 loop must print only `unsat`. Run times on an Apple M1 Pro: `check_two.py` about 25 s, `check-two.ts` about 6 s, `check_three.py` about 100 s (M = 4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20), `check-three.ts` about 40 s (mostly z3), the z3 loop about 40 s (1232 queries: 616 for two disks, 616 for three), `z3_check.py` about 40 s, `indep_three.py` about 30 s. `check_three.py` and `check-three.ts` accept a list of $M$ (for example `5 7 8`). The TypeScript checkers rewrite the z3 files they run; the files are kept as certificates, and regenerating them gives byte-identical files.

The decimals of the values ($s_2$, $s_3$, $d_M$, $\mu_X$, $\lambda^*$, centre coordinates) are rounded with a certificate: the value is enclosed in a rational interval, and the digits are printed only if both ends of the interval round to the same decimal (rounding is monotone, so the enclosed value rounds alike). Differences, margins and interval end points shown with three to six significant digits (`4.345e-14`, `[0.450729, ...]`) are printed in floating point for information only; the checks behind them are exact. Checkers A and B print identical 30-place values of $s_2(M)$ for $M = 3, \dots, 24$ and of $s_3(M)$ for every $M$ of Theorem 1.

## Files

| File | Role |
|---|---|
| `python/exact.py` | Checker A's arithmetic: $\mathbb Q(\zeta_N)$ (reduction modulo the cyclotomic polynomial, inverses by the extended Euclidean algorithm, conjugation), rational intervals rounded outward to $2^{-120}$, enclosures of $\pi$ (Machin) and of cosine and sine (Taylor polynomial plus Lagrange remainder). |
| `python/check_two.py` | Two disks, $M = 3, \dots, 24$ and the circle: chords (Lemma 4), closed forms, the packing (exact), comparison with `data/records.json`, the site and Packomania, and the page's table. |
| `python/check_three.py` | Three disks: Lemma 4 (the triangle) and the closed form of $d_M$, $d_M > 1$, the packing (exact), Lemma 8 (local lemmas at the tight points, interval bisection elsewhere, negative controls), Proposition 2's identity for $3 \mid M$, comparison with the records, and the page's tables. |
| `python/figures.py` | The figures `docs/proofs/figures/disks-*.svg`. |
| `python/explore.py` | Floating-point search of the edge-triple classes for three points (Section 8 of disks-three); not part of the proof. `python3 proofs/disks/python/explore.py 5 7 8`. |
| `ts/num.ts` | Checker B's interval arithmetic: BigInt fixed point on the grid $2^{-160}$, $\pi$ (Euler's formula), cosine and sine (Taylor). |
| `ts/poly.ts` | Checker B's exact arithmetic: polynomials in $g = 2\cos(2\pi/N)$ reduced modulo $\Psi_N$, inverses, exact zero tests, signs, the isolating interval of $g$, and the class `E` that carries each number both as a reduced polynomial and as an unreduced SMT-LIB term. |
| `ts/z3run.ts` | Writes a batch of queries (common declarations, then `push`, the negated fact, `check-sat-using qfnra-nlsat`, `pop` per fact) and runs z3. |
| `ts/check-two.ts` | Two disks, $M = 3, \dots, 24$: the packing conditions reduced to polynomials in $g$, decided in $\mathbb Q(g)$ and by z3; the circle with BigInt rationals. |
| `ts/check-three.ts` | Three disks: the packing, the exact enumeration of the tight points of Lemma 8 (images of the triangle), local lemmas, bisection, controls; z3 for the exact facts when $M \le 14$. |
| `z3/two-M<M>.smt2`, `z3/three-M<M>.smt2` | z3 certificates written by checker B ($M = 3, \dots, 24$ for two disks; $M = 4, 5, 7, 8, 10, 11, 13, 14$ for three); each query asserts the negation of one exact fact, so every answer is `unsat`. |
| `python/z3_check.py` | Re-runs every z3 file (one `unsat` per query required) and runs each file's preamble alone, which must be `sat`, so that the axioms are consistent. |
| `review/indep_three.py`, `review/indep_exact.py`, `review/sample_three.py` | A separately written check by a different method: `indep_three.py` proves $\min(\lvert pq\rvert, \lvert pq'\rvert, \lvert qq'\rvert) \le d_M$ for boundary triples directly (3D branch-and-bound with first-order certificates at the tight configurations), without Lemmas 6-8; `indep_exact.py` checks Lemma 4 and the two-disk packings exactly in its own cyclotomic arithmetic and compares with the site scores in `review/site-scores-2026-12-06.json`; `sample_three.py` is a floating-point search (no claim). |
| `data/site-values.json` | The site's best scores for $0/M/2$ and $0/M/3$, $M \le 24$, read 2026-12-06 (GET). |
| `data/literature.json` | Packomania's radii for 2 and 3 circles in the regular pentagon, heptagon and octagon, read 2026-12-05. |

## What is proved where

| Statement | Written proof | Checker A | Checker B |
|---|---|---|---|
| Two disks, all $M \ge 3$ and the circle (disks-two, Theorem 2) | complete (a paper proof; the checkers only confirm it) | packings, closed forms and chords exact, $M \le 24$ and the circle | packings exact and z3, chords by intervals, $M \le 24$; the circle |
| Three disks, $3 \mid M$ (disks-three, Proposition 2) | complete | identity $d_M = \sqrt3 R_M$, $M \le 24$ | none needed |
| Three disks, $M \in \lbrace 4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20\rbrace$ (disks-three, Theorem 1) | complete except Lemma 8 | Lemma 8, triangle, packing | Lemma 8, triangle, packing (z3 for $M \le 14$) |

For the three-disk lower bound, `review/indep_three.py` adds a third, method-independent confirmation for the same twelve $M$ (it replaces Lemmas 6-8 by a direct branch-and-bound over boundary triples).
