# Disks: Lean formalization

Lean 4 / Mathlib formalization of [Two disks](../../../../docs/proofs/disks-two.md) and of the
main steps of [Three disks](../../../../docs/proofs/disks-three.md).

| File | Content |
|---|---|
| `Two.lean` | Definitions, Lemmas 1-4 and Theorems 1-2 of `disks-two.md`; the circle |
| `Three.lean` | Lemmas 3-7, Proposition 2 and Theorem 1 of `disks-three.md` (Lemma 8 as a hypothesis) |
| `Axioms.lean` | `#print axioms` for every main theorem |

## Setting

Points are in `Pt := EuclideanSpace ℝ (Fin 2)`. A disk of diameter 1 is `closedBall c (1/2)`.

- `regPoly M s` is the closed regular `M`-gon of side `s` in the site's frame (centre `0`,
  horizontal bottom edge), written as the intersection of the `M` closed half-planes
  `x 0 * cos α_w + x 1 * sin α_w ≤ s / (2 * tan (π / M))`, `α_w = -π/2 + 2πw/M`, `w : Fin M`.
- `IsPacking C c`: every `closedBall (c i) (1/2)` lies in `C`, and for `i ≠ j` the sets
  `interior (closedBall (c i) (1/2))` and `interior (closedBall (c j) (1/2))` are disjoint.
  `Fits C P` says that some `c : Fin P → Pt` is a packing.
- `innerBody K = {c | closedBall c (1/2) ⊆ K}` is the inner parallel body at distance `1/2`.
- `s2 M = tan (π/M) + (if Even M then sin (π/M) else 2 * sin (π/(2M)))`.
- `dM M = sin (kπ/M) sin ((k+1)π/M) / (sin (π/M) sin θ_M)` with `k = M / 3` and
  `θ_M = (2k+1)π/M - π/3`; `s3 M = tan (π/M) + 1 / dM M`.

## Results

All theorems below are proved with no `sorry`, no new axiom and no `native_decide`;
`Axioms.lean` shows that each depends only on `propext`, `Classical.choice` and `Quot.sound`.

### Two disks (`disks-two.md`): complete

| Lean | Statement |
|---|---|
| `disjoint_interiors_iff` | Lemma 1: interiors disjoint iff `1 ≤ dist c₁ c₂` |
| `closedBall_subset_halfPlane_iff` | Lemma 2: a disk lies in a half-plane iff its centre is `1/2` inside |
| `two_disks_fit_iff_diam` | Theorem 1, for every compact `K` (convexity is not needed) |
| `innerBody_regPoly` | Lemma 3: the inner body of `regPoly M s` is the polygon with inradius decreased by `1/2` |
| `two_disks_regPoly_iff_diam` | Theorem 1 for the regular `M`-gon |
| `diam_innerBody_regPoly` | Lemmas 3-4: for `s ≥ tan(π/M)` the inner body has diameter `(s - tan(π/M)) D_M` |
| `two_disks_regPoly` | Theorem 2: for every `M ≥ 3`, `Fits (regPoly M s) 2 ↔ s2 M ≤ s` |
| `two_disks_regPoly_isLeast` | `s2 M` is the least such side |
| `two_disks_heptagon` | 0/7/2: `Fits (regPoly 7 s) 2 ↔ tan (π/7) + 2 sin (π/14) ≤ s` |
| `two_disks_octagon` | 0/8/2: `Fits (regPoly 8 s) 2 ↔ √2 - 1 + √(2 - √2)/2 ≤ s` |
| `two_disks_circle` | `Fits (closedBall 0 (D/2)) 2 ↔ 2 ≤ D` |

The bound on distances in the inner polygon (Lemma 4) is proved by a support-function argument:
a unit direction within `π/M` of the direction of vertex `j` is a nonnegative combination of the
two wall normals at that vertex, so `x · u ≤ ρ cos t / cos(π/M)` on the polygon of inradius `ρ`;
opposite directions are compared with the nearest vertex on each side (for odd `M` the vertex
directions are not symmetric under `u ↦ -u`). No convex-hull argument is needed.

### Three disks (`disks-three.md`)

Unconditional:

| Lean | Statement |
|---|---|
| `three_disks_packing` | Lemma 4 and the packing: for every `M ≥ 3`, `s3 M ≤ s → Fits (regPoly M s) 3` |
| `three_disks_lower_bound` | Proposition 2 (inequality): for every `M ≥ 3`, `Fits (regPoly M s) 3 → tan(π/M) + 2 sin(π/M)/√3 ≤ s` |
| `three_disks_dvd_three` | For every `M ≥ 3` with `3 ∣ M`: `Fits (regPoly M s) 3 ↔ tan(π/M) + 2 sin(π/M)/√3 ≤ s` |
| `three_disks_dvd_three_isLeast` | the same value is the least side |
| `three_disks_triangle`, `three_disks_hexagon` | 0/3/3 (`1 + √3`) and 0/6/3 (`2/√3`) |
| `three_disks_pentagon_packing`, `three_disks_heptagon_packing`, `three_disks_octagon_packing` | the packings for 0/5/3, 0/7/3, 0/8/3 at the closed-form sides |
| `dM_gt_one` | `1 < dM M` for every `M ≥ 4` |

Proposition 2 is proved with the identity `Σ|pᵢ - pⱼ|² = 3 Σ|pᵢ|² - |Σ pᵢ|²` instead of the
angular-gap argument of the paper. The packing places the centres at a vertex `A` of the inner
polygon and at the two points at distance 1 from `A` at angle `π/6` on either side of the axis
`AO`; each of the two lies on an edge of the inner polygon, between its end vertices.

Under the isosceles lemma (Lemma 8) as an explicit hypothesis:

| Lean | Statement |
|---|---|
| `not_three_far` | for `M ≥ 4`: no three points of `regPoly M 1` are pairwise farther apart than `dM M` (that is, `δ_M ≤ d_M`) |
| `three_disks_of_isosceles` | Theorem 1: for `M ≥ 4`, `Fits (regPoly M s) 3 ↔ s3 M ≤ s` |
| `three_disks_of_isosceles_isLeast` | `s3 M` is the least side |
| `three_disks_pentagon` | 0/5/3: `Fits (regPoly 5 s) 3 ↔ tan(π/5) + sin(4π/15)/sin(2π/5) ≤ s` |
| `three_disks_heptagon` | 0/7/3: `Fits (regPoly 7 s) 3 ↔ tan(π/7) + sin(8π/21)/(2 cos(π/7) sin(3π/7)) ≤ s` |
| `three_disks_octagon` | 0/8/3: `Fits (regPoly 8 s) 3 ↔ √2 - 1 + 2 sin(7π/24)/(2 + √2) ≤ s` |

The hypothesis is

```lean
def IsoscelesByBisection (M : ℕ) : Prop :=
  ∀ p ∈ frontier (regPoly M 1), ∀ q ∈ frontier (regPoly M 1), ∀ q' ∈ frontier (regPoly M 1),
    dist p q = dM M → dist p q' = dM M → dist q q' ≤ dM M
```

which is Lemma 8 of `disks-three.md` for the regular `M`-gon of side 1 (stated in the site's
frame; the lemma is invariant under rotation). The paper establishes it for
`M ∈ {4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20}` by exact algebraic identities at the tight
points and rational interval bisection over the pairs of circle-edge branches
(`proofs/disks/python/check_three.py`, `proofs/disks/ts/check-three.ts`). Everything else in the
proof of Theorem 1 is formalized: Lemma 3 (reduction to points of the unit polygon by scaling),
Lemma 5 (`exists_frontier_far`: pushing a point to the boundary without decreasing its two
distances), Lemma 6 (`segment_interior`: an open segment longer than a side is interior), Lemma 7
(`exists_wide_pair`, via `wide_pair_core`: extreme directions on the half circle of admissible
directions give two boundary points more than `D` apart), and the case analysis of Section 5
(`apex_contra`, choosing the vertex opposite the longest side, whose angle is at least `π/3`).
Lemma 7 is used in the form where the two given points at distance `D` from `p` are interior
points; this covers the paper's equilateral case directly, since then the extreme directions
cannot both be the given ones.

### Not formalized

- The computation that proves Lemma 8 (branch-pair bisection with rational intervals and the
  local monotonicity lemmas at the tight points). It is the only hypothesis of the three-disk
  results for `M = 5, 7, 8`.

## How to check

From `proofs/lean`:

```sh
mkdir -p .lake/build/lib/lean/PolyPackProofs/Disks
lake env lean -o .lake/build/lib/lean/PolyPackProofs/Disks/Two.olean \
  -i .lake/build/lib/lean/PolyPackProofs/Disks/Two.ilean PolyPackProofs/Disks/Two.lean
lake env lean -o .lake/build/lib/lean/PolyPackProofs/Disks/Three.olean \
  -i .lake/build/lib/lean/PolyPackProofs/Disks/Three.ilean PolyPackProofs/Disks/Three.lean
lake env lean PolyPackProofs/Disks/Axioms.lean
```

Each `#print axioms` line must report `[propext, Classical.choice, Quot.sound]`.
