# One piece (P = 1): Lean formalization

Lean 4 / Mathlib formalization of [docs/proofs/one-piece.md](../../../../docs/proofs/one-piece.md): the smallest regular M-gon that holds one regular N-gon of side 1.

Two cases are proved end to end, with no hypotheses: **3/7/1** (a triangle in a heptagon) and **7/4/1** (a heptagon in a square). The general method (Lemmas 0 to 4 and Theorem 4 of the page, statements F1 to F6 of its Section 10) is proved for all N, M ≥ 3.

## Main results

| Lean name | File | Statement |
|---|---|---|
| `triangle_in_heptagon` | `TriangleHeptagon.lean` | `IsLeast {s \| ∃ c β c' φ, piece 3 c β ⊆ container 7 s c' φ} s37`, and `piece 3 (0, y37/√3) 0 ⊆ container 7 s37 0 0` |
| `triangle_in_heptagon_halfplanes` | `TriangleHalfPlanes.lean` | the same, with the triangle also written as an intersection of three half-planes (`container 3 1 c β`) |
| `heptagon_in_square` | `HeptagonSquare.lean` | `IsLeast {s \| ∃ c β c' φ, piece 7 c β ⊆ container 4 s c' φ} s74`, and the placement of Table 4 attains it |

Here

- `s37 = 2 sin(π/7) (cos(π/21) + cos(2π/7)) / (√3 (cos(π/7) + cos(2π/7)))`, the closed form of Table 1 (0.5298811843…);
- `s74 = cos(π/28) / (2 sin(π/14))`, the closed form of Table 1 (2.2328510675…).

## Definitions (all in `Basic.lean`)

Points are `ℝ × ℝ`; `dot p q = p.1 * q.1 + p.2 * q.2` and `e α = (cos α, sin α)`.

- `container M s c φ = {p | ∀ j : Fin M, dot (p - c) (e (φ - π/2 + 2πj/M)) ≤ s / (2 tan(π/M))}`: the closed regular M-gon of side `s`, centre `c`, orientation `φ`, as an intersection of M closed half-planes. With `φ = 0` its side `j` joins PolyPack's container vertices `j - 1` and `j` (`containerVertex_on_side`).
- `piece N c β`: the convex hull of PolyPack's piece vertices `c + R_N e(β + π/2 + 2πk/N)`, `k < N`, `R_N = 1 / (2 sin(π/N))`. Consecutive vertices are at Euclidean distance `√((Δx)² + (Δy)²) = 1` (`pieceVertex_dist`), so the piece has side 1. For `N = 3`, `piece_three_eq` proves `piece 3 c β = container 3 1 c β`: the triangle is also the intersection of its three half-planes.
- `Feasible N M ρ t θ`: the normalised containment condition of the page (piece of circumradius 1, centre `t`, rotation `θ`; container of inradius `ρ` centred at 0), quantified over all integer indices `j, k`.

The theorems quantify over every position and rotation of the piece and every position and orientation of the container, so a container in any position is covered (not only the one centred at the origin).

## The general method (`Basic.lean`)

| Page | Lean | Content |
|---|---|---|
| F1 | `dot`, `e`, `phi`, `u`, `v`, `a`, `Feasible` | definitions |
| F2 (Lemmas 0, 1) | `piece_subset_container_iff` | `piece N c β ⊆ container M s c' φ ↔ Feasible N M (s / (2 R_N tan(π/M))) (R_N⁻¹ rot(-φ)(c - c')) (β - φ)` |
| F3 (Lemma 2) | `exists_feasible_fundamental` | a feasible triple can be moved to rotation `θ ∈ [0, π / lcm(N, M)]` (Bezout on `gcd(N, M)`, reflection) |
| F4 (Lemma 3) | `balanced_bound`, `triple_balance` | nonnegative weights with `∑ λᵢ u_{jᵢ} = 0` give `∑ λᵢ a_{jᵢkᵢ}(θ) ≤ (∑ λᵢ) ρ`; the triple weights `sin(γ-β), sin(α-γ), sin(β-α)` balance |
| F5 (Lemma 4) | `interpolation_identity`, `interpolation_bound` | `sin w · h(θ) = sin(w-θ) h(0) + sin θ · h(w)` for `h = A cos + B sin`, hence `h ≥ c` on `[0, w]` |
| F6 (Theorem 4) | `lower_bound_of_certificate`, `isLeast_of_certificate`, `isLeast_side_of_certificate` | a certificate gives the least feasible inradius and the least side `2 R_N tan(π/M) ρ*`, attained at `(R_N t*, θ*)` |

In Lean, Theorem 4 takes the end conditions in the form `S ρ* ≤ h(0)` and `S ρ* ≤ h(π/L)` with `S = ∑ λᵢ`, `h = ∑ λᵢ a_{jᵢkᵢ}`, together with `0 ≤ ρ*`, `S > 0` and `Feasible N M ρ* t* θ*`. This is the page's condition (i) with (ii), with `ρ* = g(θ*)` relaxed to an inequality. The general theorems assume `N, M ≥ 3`.

## The two cases (statement F7)

The per-case conditions (C1) to (C3) of the page's Lemma 6 are proved in Lean by hand. They are not left as hypotheses, and no numerical or cyclotomic-field computation is used.

**3/7/1** (`TriangleHeptagon.lean`). The certificate of Table 3: `θ* = 0`, sides `1, 4, 6`, vertices `2, 0, 1`, weights `sin(φ₆ - φ₄), sin(φ₁ - φ₆), sin(φ₄ - φ₁)`, which equal `sin(4π/7), sin(4π/7), sin(π/7)`.

- (C1): `lam37_nonneg` and `lam37_balance`, the latter an instance of `triple_balance`.
- (C2): `cert37_zero_eq` gives `S ρ* = h(0)`, using the identity `cos(2π/7)(sin(4π/7) + sin(π/7)) = sin(4π/7) cos(π/7)` (`key_identity`). `cert37_w` gives `h(π/21) - h(0) = (1 - cos(π/21))(2 sin(4π/7) cos(2π/21) + sin(π/7)) ≥ 0`, using `cos(π/7) + cos(π/21) = 2 cos(2π/21) cos(π/21)`.
- (C3): `feasible37`, the 21 vertex-side inequalities at `t* = (0, y*)` with `y* = (cos(π/21) - cos(π/7)) / (cos(π/7) + cos(2π/7)) ≥ 0`. The contacts `(1, 2)` and `(6, 1)` are equalities by the choice of `y*`. Every other inequality reduces to `cos x ≤ cos(π/7)` for an explicit multiple `x` of `π/21`, which follows from the monotonicity of `cos` on `[0, π]` (`cos_le_of_mod`, tactic `cos_le_tac` in `Trig.lean`).

**7/4/1** (`HeptagonSquare.lean`). The certificate of Table 3: `θ* = π/28`, the antipodal pair of sides `1, 3` with vertices `5, 2` and weights `1, 1`.

- (C2): `cert74_zero` uses `cos(π/28) ≤ 1`; `cert74_w` uses `cos(π/28) + cos(3π/28) = 2 cos(π/14) cos(π/28)`.
- (C3): `feasible74`, the 28 inequalities at `t* = (δ, δ)` with `δ = (cos(3π/28) - cos(π/28))/2`. Each reduces to `cos x ≤ cos(π/28)` or `cos x ≤ cos(3π/28)`.

## What is not formalized

- The other 88 pairs of Theorems 1 to 3. For each of them `isLeast_side_of_certificate` reduces the theorem to (C1) to (C3) for its certificate in `proofs/one-piece/certificates.json`. Those conditions are not proved in Lean: the cyclotomic-field computations of the checkers are not reproduced. In most cases the translation `t*` is not as symmetric as in 3/7/1 and 7/4/1, so the inequalities are not single comparisons of cosines.
- For general `M`, the half-plane set `container M s c φ` is not proved equal to the convex hull of PolyPack's container vertices. It is the definition of the container; `containerVertex_on_side` checks that the vertices lie on the side lines. For the triangle piece the equality with the convex hull is proved (`piece_three_eq`). For the heptagon piece of 7/4/1, the piece is the convex hull of its vertices.
- Uniqueness of the optimal placement, and the closed-form identities of Table 1 for the other pairs.

## How to check

From `proofs/lean`, with `export PATH="$HOME/.elan/bin:$PATH"`, compile the files in order. Each step writes the `.olean` that the next file imports:

```sh
OUT=.lake/build/lib/lean/PolyPackProofs/OnePiece
mkdir -p $OUT
for f in Basic Trig TriangleHeptagon TriangleHalfPlanes HeptagonSquare; do
  lake env lean -o $OUT/$f.olean -i $OUT/$f.ilean PolyPackProofs/OnePiece/$f.lean
done
lake env lean PolyPackProofs/OnePiece/Axioms.lean
```

`Axioms.lean` prints `#print axioms` for every main theorem. Each depends only on `propext`, `Classical.choice` and `Quot.sound`. No file contains `sorry`, `admit`, `native_decide` or a new axiom.

## Files

| File | Content |
|---|---|
| `Basic.lean` | definitions, Lemmas 0 to 4, Theorem 4, sanity checks on the definitions |
| `Trig.lean` | reduction of cosines modulo `2π`, and the tactic `cos_le_tac` |
| `TriangleHeptagon.lean` | the case 3/7/1 |
| `TriangleHalfPlanes.lean` | `piece 3 c β = container 3 1 c β`, and 3/7/1 with both polygons given by half-planes |
| `HeptagonSquare.lean` | the case 7/4/1 |
| `Axioms.lean` | `#print axioms` for the main theorems |
