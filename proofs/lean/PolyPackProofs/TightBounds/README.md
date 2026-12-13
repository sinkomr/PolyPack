# Tight bounds: Lean formalization

Lean 4 + Mathlib formalization of Theorems 1, 2 and 3 of [docs/proofs/tight-bounds.md](../../../../docs/proofs/tight-bounds.md): the smallest squares that hold two and five regular octagons of side 1, and the same for regular `N`-gons with `8 ∣ N`. Both directions are proved for each optimum, with no hypotheses left: the lower bound through the inscribed disks, and the validity of an explicit packing.

## Files

| file | contents |
|---|---|
| `Octagons.lean` | definitions; Lemmas 1, 2, 3 and 4(a), 4(b) of the page; Lemma T (`tan(π/8) = √2 − 1`); Theorems 1 and 2; the disk values `D(4,2)` and `D(4,5)` |
| `EightDivides.lean` | Theorem 3 (`8 ∣ N`), and the lower bounds of Theorem 3 for every `N ≥ 3` |
| `Axioms.lean` | `#print axioms` for every main theorem |

## How to check

From the repository root:

```sh
export PATH="$HOME/.elan/bin:$PATH"
cd proofs/lean
mkdir -p .lake/build/lib/lean/PolyPackProofs/TightBounds
lake env lean -o .lake/build/lib/lean/PolyPackProofs/TightBounds/Octagons.olean PolyPackProofs/TightBounds/Octagons.lean
lake env lean -o .lake/build/lib/lean/PolyPackProofs/TightBounds/EightDivides.olean PolyPackProofs/TightBounds/EightDivides.lean
lake env lean PolyPackProofs/TightBounds/Axioms.lean
```

The first two commands print nothing (no errors, no warnings). The last prints, for each of the 21 theorems listed in `Axioms.lean`, `depends on axioms: [propext, Classical.choice, Quot.sound]`. The files contain no `sorry`, no `admit`, no `axiom` and no `native_decide`. They import individual Mathlib modules rather than all of Mathlib.

## Definitions (in `Octagons.lean`)

Points are elements of `Plane := EuclideanSpace ℝ (Fin 2)`, and `unitVec ψ = (cos ψ, sin ψ)`.

- `regularPolygon n c φ a = {x | ∀ k < n, ⟪x − c, unitVec (φ + 2πk/n)⟫ ≤ a}`: the closed regular `n`-gon with centre `c`, apothem `a` and outward unit face normals `e(φ + 2πk/n)`, as an intersection of `n` closed half-planes.
- `piece N p θ = regularPolygon N p θ (1 / (2 tan(π/N)))`: the regular `N`-gon of side 1 (its apothem is `cot(π/N)/2`) with centre `p` and a face normal `e(θ)`. In the site's pose convention (a pose `(x, y, θ_site)` has face normals `e(θ_site + π/2 + π/N + 2πk/N)`), this is the piece with pose `(p, θ − π/2 − π/N)`.
- `container M c φ s = regularPolygon M c φ (s / (2 tan(π/M)))`: the regular `M`-gon of side `s`.
- `IsPacking N M P s c φ p θ`: every `piece N (p i) (θ i)` lies in `container M c φ s`, and for `i ≠ j` the interiors (in the topology of the plane) are disjoint: `Disjoint (interior (piece …)) (interior (piece …))`.
- `Packs N M P s`: some centre, orientation and pieces give such a packing. The pieces and the container may be anywhere and turned in any way.
- `IsDiskPacking`, `DiskPacks`: the same for closed disks `closedBall (q i) (1/2)` of diameter 1.

`piece8_face` checks the side length on one face: the points of `piece 8 0 0` on its face line `x₁ = (1 + √2)/2` are exactly those with `|x₂| ≤ 1/2`, a segment of length 1.

## Main results

| Lean name | statement | page |
|---|---|---|
| `s_8_4_2` | `IsLeast {s \| Packs 8 4 2 s} (2 + 3/2·√2)` | Theorem 1 |
| `octagons_two_lower` | `Packs 8 4 2 s → 2 + 3/2·√2 ≤ s` | Theorem 1, lower bound |
| `isPacking_two` | the octagons with centres `±(1/2 + √2/4)(1, 1)` and face normals `e(kπ/4)` pack in the square `[−s/2, s/2]²`, `s = 2 + 3/2·√2` | Theorem 1, packing |
| `s_8_4_5` | `IsLeast {s \| Packs 8 4 5 s} (3 + 2√2)` | Theorem 2 |
| `s_8_4_5_of_disk_bound` | the same, from the hypothesis `∀ t, DiskPacks 4 5 t → 1 + √2 ≤ t` | Theorem 2, with `D(4,5)` as hypothesis |
| `octagons_five_lower` | `Packs 8 4 5 s → 3 + 2√2 ≤ s` | Theorem 2, lower bound |
| `isPacking_five` | the octagons with centres `0` and `(±h, ±h)`, `h = 1 + √2/2`, pack in the square of side `3 + 2√2` | Theorem 2, packing |
| `diskPacks_of_packs` | for `N ≥ 3` and any `M`, `P`: `Packs N M P s → DiskPacks M P (s · tan(π/N))` | Lemma 2 |
| `diskPacks_four_two` | `DiskPacks 4 2 t → 1 + √2/2 ≤ t` | Lemmas 3, 4(a) |
| `diskPacks_four_five` | `DiskPacks 4 5 t → 1 + √2 ≤ t` | Lemmas 3, 4(b) |
| `diskPacks_four_two_optimal`, `diskPacks_four_five_optimal` | `D(4,2) = 1 + √2/2`, `D(4,5) = 1 + √2` (`IsLeast`, with the packings `sq_2`, `sq_5`) | Section 5 |
| `tan_pi_div_eight` | `tan(π/8) = √2 − 1` | Lemma T |
| `s_N_4_2`, `s_N_4_5` | for `8 ∣ N`, `N > 0`: `IsLeast {s \| Packs N 4 2 s} ((1 + √2/2) / tan(π/N))` and `IsLeast {s \| Packs N 4 5 s} ((1 + √2) / tan(π/N))` | Theorem 3 |
| `packs_four_two_lower`, `packs_four_five_lower` | for every `N ≥ 3`: `Packs N 4 2 s → (1 + √2/2)/tan(π/N) ≤ s`, and the same with `1 + √2` for `P = 5` | Theorem 3, lower bounds |

## Hypotheses

The main theorems `s_8_4_2`, `s_8_4_5`, `s_N_4_2` and `s_N_4_5` have no hypotheses beyond `8 ∣ N`, `N > 0` for Theorem 3. The classical five-disk value enters `s_8_4_5_of_disk_bound` as the explicit hypothesis `hD : ∀ t, DiskPacks 4 5 t → 1 + √2 ≤ t`; the page proves it by the pigeonhole argument of Lemma 4(b), and so does `diskPacks_four_five`, which `s_8_4_5` passes for `hD`.

## How the proofs follow the page

- Lower bounds: each piece contains its inscribed disk (`closedBall_subset_regularPolygon`, Lemma 1). Disjoint interiors of the pieces give centres at distance at least `cot(π/N)` (`two_mul_le_dist_of_disjoint_interior`), and a disk in a half-plane has its centre at the apothem minus the radius (`inner_le_of_closedBall_subset`, Lemma 3(1)). Scaling by `tan(π/N)` about the centre of the container gives a disk packing (`diskPacks_of_packs`, Lemma 2). In a square, the centres have frame coordinates `|·| ≤ t/2 − 1/2` (`square_frame`) and distance `dist² = Δ₁² + Δ₂²` in any orthonormal frame (`dist_sq_eq_frame`). Two points then give Lemma 4(a); for five points, `Fintype.exists_ne_map_eq_of_card_lt` on the signs of the two frame coordinates puts two centres in one closed quarter square, which is Lemma 4(b).
- Packings: the octagon with face normals `e(kπ/4)` is described by `|u|, |v| ≤ (1 + √2)/2`, `|u ± v| ≤ 1 + √2/2` for `(u, v) = x − p` (`piece8_bounds`). Containment in the square follows coordinate by coordinate (`piece8_subset_square`). Each pair of pieces is separated by a line `⟨x, v⟩ = b` with `v` one of `(1,0)`, `(0,1)`, `(1,1)`, `(1,−1)` (`sep_x`, `sep_y`, `sep_diag`, `sep_antidiag`), and two sets on the two sides of a line have disjoint interiors (`disjoint_interior_of_separated`). For `8 ∣ N` (`EightDivides.lean`), the `N`-gon with face normal `e(0)` has the eight face normals `e(jπ/4)`, so it satisfies the same inequalities with its own apothem (`piece_octagon_bounds`), and the same argument applies. This is the case of Lemma 6 of the page needed for `sq_2` and `sq_5`; Lemma 6 in general is not formalized.

## Not formalized here

Theorems 4, 5 and 6 of the page, Lemma 6 in its general form, Lemmas 4(c)–(i), Oler's inequality and the cited disk values, and the scan of Section 9.
