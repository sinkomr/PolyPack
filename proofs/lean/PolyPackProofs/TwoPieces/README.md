# Two pieces: Lean formalization

Lean 4 + Mathlib proofs for the pages

- [Two squares in a regular pentagon](../../../../docs/proofs/two-pieces-4-5.md) (4/5/2)
- [Two regular pentagons in a regular hexagon](../../../../docs/proofs/two-pieces-5-6.md) (5/6/2)

Both theorems are proved in full, with no hypotheses, no `sorry` and no new axiom. Every main
theorem depends only on `propext`, `Classical.choice` and `Quot.sound` (`Axioms.lean`).

| Problem | Lean theorem | Statement | Status |
|---|---|---|---|
| 5/6/2 | `two_pentagons_in_hexagon` | two regular pentagons of side 1 with disjoint interiors fit in the regular hexagon of side `s` iff `s ≥ r₅ + R₅` (`= ½ cot 18°`, `inr_five_add_circR_five`) | proved |
| 4/5/2 | `two_squares_in_pentagon_thm` | two unit squares with disjoint interiors fit in the regular pentagon of side `s` iff `s ≥ s* = (4 + tan 36°) tan 18°` (`= 4 tan 18° + √5 - 2`, `sStar_eq`) | proved |
| 4/5/2 | `two_squares_in_pentagon` | the same, from the hypothesis `Lemma7` | proved (conditional form, kept as the reduction to one variable) |

## The statements

Everything is stated with points of `ℝ × ℝ` and explicit half-planes (`Basic.lean`):

- `dot u v = u.1 * v.1 + u.2 * v.2` and `e θ = (cos θ, sin θ)`.
- `regPoly N c φ ρ = {x | ∀ k : Fin N, dot (e (φ + 2πk/N)) (x - c) ≤ ρ}`: the closed regular
  `N`-gon with centre `c`, outward face normals `e (φ + 2πk/N)` and inradius `ρ`.
- `piece N c φ = regPoly N c φ (inr N)` with `inr N = cos(π/N)/(2 sin(π/N))`: the regular `N`-gon
  of side 1. Every regular `N`-gon of side 1 is `piece N c φ` for some centre `c` and angle `φ`,
  so the theorems quantify over all positions and orientations of both pieces.
- `cont M s = regPoly M 0 (π/2 + π/M) (s * inr M)`: the regular `M`-gon of side `s` centred at the
  origin with its apex on the positive `y`-axis (for `M = 5`, a horizontal base).
- `IsPacking K A B`: `A ⊆ K`, `B ⊆ K` and `Disjoint (interior A) (interior B)`. The topology of
  `ℝ × ℝ` is the product topology, which is the Euclidean one.

Sanity checks of the conventions: consecutive vertices of `piece N c φ` are at Euclidean distance
1 (`pvert_side`) and lie in the piece (`pvert_mem`); consecutive vertices `a_j` of `cont M s` are
at distance `s` (`cvert_side`) and lie in the container (`cvert_mem`), on two of its edges
(`cvert_face_lo`, `cvert_face_hi`).

## Correspondence with the pages

General lemmas (`Basic.lean`, any `N` and `M`):

| Page | Lean |
|---|---|
| Lemma 1 (support function) | `pvert_mem`, `dot_pvert` (attained at a vertex); `regPoly_dot_le`, `regPoly_dot_le'` (upper bound from two adjacent faces); for squares `h4`, `h4_attained` |
| Lemma 2 (separating line) | `separation` (from `geometric_hahn_banach_open_open` on the interiors, then closures); converse `disjoint_interior_of_sep` |
| Lemma 3 (corner bound) | `corner_bound`, at every vertex `a_j` of the container, with `cornerG`, `lamP`, `lamM` |

5/6/2 (`PentagonsInHexagon.lean`): Lemma 2 of the page is `pentagon_width`, Lemma 3 is
`hex_dot_le` (from the two hexagon edges adjacent to the direction, rather than the circumscribed
disc), the lower bound is `two_pentagons_lower`, and the packing of Section 4 is
`pentagons_packing` (`pentUp`, `pentDown`, separated by `y = 0`).

4/5/2 (`SquaresInPentagon.lean`, `SquaresLemma7.lean`):

| Page | Lean |
|---|---|
| Section 3, the domino (upper bound) | `domino_packing` (for every `s ≥ s*`) |
| Lemma 4 (three orientations) | `three_orientations`, by concavity on the three arcs between the special orientations (`min3_le`, `sqF_concaveOn`) |
| Lemma 5 and Proposition 6 (reduction to one variable) | `two_squares_reduction` |
| Section 6 (closed forms of `G_e`, `G_±`) | `SGX_eq` |
| Lemma 7 | `lemma7_holds` (the nine cases `lemma7_XY`); the statement is `Lemma7` |
| Theorem 1 | `two_squares_in_pentagon_thm` |

Differences from the written proof:

- Proposition 6. The vertex `a_j` is chosen from the separating direction `ψ` directly
  (`ψ = π/2 + 2πj/5 + δ'` with `|δ'| ≤ π/5`), and the corner bound is applied at `a_j` and at the
  vertex opposite to it (`a_{j+3}` or `a_{j+2}`); the extremality part of Lemma 5 is not needed.
  The reflection of the picture when `δ' < 0` is replaced by the identity
  `G(-γ, φ) = G(γ, π - φ)` (`G_neg`).
- Lemma 7. The page proves it with a certificate of 94 rational intervals checked in interval
  arithmetic. The Lean proof does not use that certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
  a positive multiple of `T_XY(δ)` is a quartic form in `(a, b)`; it is written as
  `γ₀ L⁴ + γ₁ L³ b + γ₂ L² b² + γ₃ L b³ + γ₄ b⁴` with `L = sin(18° - δ/2) ≥ 0`, `b ≥ 0` and
  coefficients `γᵢ ∈ ℚ(sin 36°, cos 36°)` that are all nonnegative (its Bernstein form on the
  arc). The identities are checked by `linear_combination` modulo `a² + b² = 1`,
  `sin²36° + cos²36° = 1` and `4 cos²36° - 2 cos 36° - 1 = 0`; the signs of the `γᵢ` follow from
  `0.587785 < sin 36° < 0.587786` and `0.8090169 < cos 36° < 0.8090171`. The coefficients vanish
  exactly at the tight end points stated on the page (`γ₀ = 0` for `(e, e)`, `(e, +)`; `γ₄ = 0`
  for `(e, e)`, `(-, e)`); elsewhere the smallest is about 10 in these units. The coefficients and
  the `linear_combination` multipliers were computed with exact rational arithmetic by
  `lemma7_certificate.py` (standard library only); Lean re-checks every identity and inequality,
  so the script is not part of the trusted base.

## Files

- `Basic.lean`: definitions and the general lemmas above.
- `PentagonsInHexagon.lean`: 5/6/2.
- `SquaresInPentagon.lean`: 4/5/2 except Lemma 7: the domino, Lemma 4, Proposition 6, and the
  theorem from the hypothesis `Lemma7`.
- `SquaresLemma7.lean`: Lemma 7 and the theorem without hypotheses.
- `Axioms.lean`: `#print axioms` for the main theorems.
- `lemma7_certificate.py`: regenerates the nine proofs `lemma7_XY` and checks the signs of the
  coefficients in exact arithmetic.

## How to check

From `proofs/lean`, one file at a time (each imports the previous ones):

```sh
export PATH="$HOME/.elan/bin:$PATH"
D=.lake/build/lib/lean/PolyPackProofs/TwoPieces; mkdir -p $D
for f in Basic PentagonsInHexagon SquaresInPentagon SquaresLemma7; do
  lake env lean -o $D/$f.olean PolyPackProofs/TwoPieces/$f.lean
done
lake env lean PolyPackProofs/TwoPieces/Axioms.lean
python3 PolyPackProofs/TwoPieces/lemma7_certificate.py --check PolyPackProofs/TwoPieces/SquaresLemma7.lean
```

Each file takes between about 10 and 50 seconds on an idle machine. The axioms check prints
`[propext, Classical.choice, Quot.sound]` for every theorem listed.

## Not formalized

- The pages for 6/5/2 and 7/6/2. The general lemmas of `Basic.lean` (separation, corner bound)
  apply to them; Lemma 4 and Lemma 7 would have to be redone for hexagons and heptagons.
- For 4/5/2: the second optimal packing of Section 3 (the lower square in a corner), the contacts
  stated there, and the remark that at `s*` every separating line is parallel to a side.
- For 5/6/2: the description of the equality cases after the proof.
