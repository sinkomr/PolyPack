# PolyPack proofs in Lean 4

Lean 4 and Mathlib proofs of optimal packings from [docs/proofs/](../../docs/proofs/README.md). Each statement is about the packing itself: pieces of side 1 (disks of diameter 1), the container as an explicit intersection of closed half-planes, and disjoint interiors.

## What is proved

**Optimal, with no hypotheses.** Both directions are proved: no smaller container works, and an explicit packing fits.

| Problem | Theorem | File |
|---|---|---|
| 0/M/2 for every M ≥ 3, and 0/0/2: two disks | `two_disks_regPoly`, `two_disks_heptagon` (0/7/2), `two_disks_octagon` (0/8/2), `two_disks_circle` | `Disks/Two.lean` |
| 0/M/3 for every M divisible by 3 | `three_disks_dvd_three` | `Disks/Three.lean` |
| 3/7/1, a triangle in a heptagon | `triangle_in_heptagon` | `OnePiece/TriangleHeptagon.lean` |
| 7/4/1, a heptagon in a square | `heptagon_in_square` | `OnePiece/HeptagonSquare.lean` |
| 8/4/2 and 8/4/5, octagons in a square; N/4/2 and N/4/5 for 8 ∣ N | `s_8_4_2`, `s_8_4_5`, `s_N_4_2`, `s_N_4_5` | `TightBounds/` |
| 4/5/2, two squares in a pentagon | `two_squares_in_pentagon_thm` | `TwoPieces/SquaresLemma7.lean` |
| 5/6/2, two pentagons in a hexagon | `two_pentagons_in_hexagon` | `TwoPieces/PentagonsInHexagon.lean` |

The theorem for two disks in a compact container (`two_disks_fit_iff_diam`) does not need convexity.

**With one named hypothesis.**
- **0/5/3, 0/7/3 and 0/8/3** (`three_disks_pentagon`, `three_disks_heptagon`, `three_disks_octagon`). These use `IsoscelesByBisection M`, which is Lemma 8 of [disks-three.md](../../docs/proofs/disks-three.md). That lemma is established by the page's exact computation, and the computation is not reproduced in Lean. Their packings (the upper bounds) need no hypothesis.
- **The other one-piece pairs.** `isLeast_side_of_certificate` reduces each one to the certificate conditions (C1)–(C3) of [one-piece.md](../../docs/proofs/one-piece.md), which are proved in Lean only for 3/7/1 and 7/4/1.

**Not formalized yet:** 6/5/2, 7/6/2, the other one-piece pairs, and Theorems 4–6 of [tight-bounds.md](../../docs/proofs/tight-bounds.md).

Each folder's README lists its definitions and lemmas.

## How to check

The toolchain is in `lean-toolchain`, and Mathlib is pinned in `lake-manifest.json`. With [elan](https://github.com/leanprover/elan) installed, run from this folder:

```sh
lake exe cache get
lake build
lake env lean PolyPackProofs/Disks/Axioms.lean
lake env lean PolyPackProofs/OnePiece/Axioms.lean
lake env lean PolyPackProofs/TightBounds/Axioms.lean
lake env lean PolyPackProofs/TwoPieces/Axioms.lean
```

- `lake build` checks every proof.
- Each `Axioms.lean` prints `#print axioms` for its main theorems, 90 in all. Each one depends only on `propext`, `Classical.choice` and `Quot.sound`.
- No file contains `sorry`, `admit`, `native_decide` or a new axiom.
