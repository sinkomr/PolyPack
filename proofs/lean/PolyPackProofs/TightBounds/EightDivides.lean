import PolyPackProofs.TightBounds.Octagons

/-!
# Two and five regular `N`-gons in a square when `8 ∣ N`

This file formalizes Theorem 3 of `docs/proofs/tight-bounds.md`: if `8 ∣ N`, then

* `s(N,4,2) = cot(π/N) · (1 + √2/2)` (`s_N_4_2`),
* `s(N,4,5) = cot(π/N) · (1 + √2)` (`s_N_4_5`),

written here as `(1 + √2/2) / tan(π/N)` and `(1 + √2) / tan(π/N)`. The lower bounds hold for
every `N ≥ 3` (`packs_four_two_lower`, `packs_four_five_lower`). For `N = 8` these are again
Theorems 1 and 2 of `Octagons.lean`.

The packings are those of the page: the disk packings `sq_2` and `sq_5` scaled by `cot(π/N)`,
with every piece turned so that `e(0)` is a face normal. When `N = 8m`, the directions
`e(jπ/4)` (`j < 8`) are face normals of such a piece, so the piece lies in the regular octagon
with the same centre and apothem (`piece_octagon_bounds`); the containment and separation
arguments of `Octagons.lean` then apply with the apothem `a = 1/(2 tan(π/N))` in place of
`(1 + √2)/2`.
-/

open Real Metric

noncomputable section

namespace PolyPack.TightBounds

/-- The apothem `1 / (2 tan(π/N)) = cot(π/N)/2` of the regular `N`-gon of side 1. -/
def apothem (N : ℕ) : ℝ := 1 / (2 * Real.tan (π / N))

theorem piece_eq (N : ℕ) (p : Plane) (θ : ℝ) :
    piece N p θ = regularPolygon N p θ (apothem N) := rfl

theorem apothem_pos {N : ℕ} (hN : 3 ≤ N) : 0 < apothem N :=
  div_pos one_pos (mul_pos two_pos (tan_pi_div_pos hN))

theorem three_le_of_dvd {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) : 3 ≤ N := by
  have := Nat.le_of_dvd hN0 hN
  omega

/-- If `8 ∣ N`, the regular `N`-gon of side 1 with centre `p` and face normal `e(0)` has the eight
face normals `e(jπ/4)`; in coordinates `(u, v) = x - p` its points satisfy `|u|, |v| ≤ a` and
`|u ± v| ≤ √2 a`, where `a` is its apothem. -/
theorem piece_octagon_bounds {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) {p x : Plane}
    (hx : x ∈ piece N p 0) :
    |x 0 - p 0| ≤ apothem N ∧ |x 1 - p 1| ≤ apothem N ∧
      |(x 0 - p 0) + (x 1 - p 1)| ≤ √2 * apothem N ∧
      |(x 0 - p 0) - (x 1 - p 1)| ≤ √2 * apothem N := by
  obtain ⟨m, rfl⟩ := hN
  have hm : 0 < m := by omega
  have hmR : (m : ℝ) ≠ 0 := by positivity
  rw [piece_eq, mem_regularPolygon] at hx
  have h : ∀ j : ℕ, j < 8 → (x 0 - p 0) * Real.cos (j * (π / 4)) +
      (x 1 - p 1) * Real.sin (j * (π / 4)) ≤ apothem (8 * m) := by
    intro j hj
    have hk : j * m < 8 * m := Nat.mul_lt_mul_of_pos_right hj hm
    have := hx (j * m) hk
    have hang : (0 : ℝ) + 2 * π * ((j * m : ℕ) : ℝ) / ((8 * m : ℕ) : ℝ) = j * (π / 4) := by
      push_cast
      field_simp
      ring
    rw [inner_unitVec, sub_coord, sub_coord, hang] at this
    exact this
  have c0 := h 0 (by norm_num)
  have c1 := h 1 (by norm_num)
  have c2 := h 2 (by norm_num)
  have c3 := h 3 (by norm_num)
  have c4 := h 4 (by norm_num)
  have c5 := h 5 (by norm_num)
  have c6 := h 6 (by norm_num)
  have c7 := h 7 (by norm_num)
  rw [show ((0 : ℕ) : ℝ) * (π / 4) = 0 by push_cast; ring, Real.cos_zero, Real.sin_zero] at c0
  rw [show ((1 : ℕ) : ℝ) * (π / 4) = π / 4 by push_cast; ring, Real.cos_pi_div_four,
    Real.sin_pi_div_four] at c1
  rw [show ((2 : ℕ) : ℝ) * (π / 4) = π / 2 by push_cast; ring, Real.cos_pi_div_two,
    Real.sin_pi_div_two] at c2
  rw [show ((3 : ℕ) : ℝ) * (π / 4) = π / 4 + π / 2 by push_cast; ring, Real.cos_add_pi_div_two,
    Real.sin_add_pi_div_two, Real.cos_pi_div_four, Real.sin_pi_div_four] at c3
  rw [show ((4 : ℕ) : ℝ) * (π / 4) = π by push_cast; ring, Real.cos_pi, Real.sin_pi] at c4
  rw [show ((5 : ℕ) : ℝ) * (π / 4) = π / 4 + π by push_cast; ring, Real.cos_add_pi,
    Real.sin_add_pi, Real.cos_pi_div_four, Real.sin_pi_div_four] at c5
  rw [show ((6 : ℕ) : ℝ) * (π / 4) = π / 2 + π by push_cast; ring, Real.cos_add_pi,
    Real.sin_add_pi, Real.cos_pi_div_two, Real.sin_pi_div_two] at c6
  rw [show ((7 : ℕ) : ℝ) * (π / 4) = (π / 4 + π / 2) + π by push_cast; ring, Real.cos_add_pi,
    Real.sin_add_pi, Real.cos_add_pi_div_two, Real.sin_add_pi_div_two, Real.cos_pi_div_four,
    Real.sin_pi_div_four] at c7
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have hs := Real.sqrt_nonneg 2
  have key : ∀ u : ℝ, u * (√2 / 2) ≤ apothem (8 * m) → u ≤ √2 * apothem (8 * m) := by
    intro u hu
    calc u = u * (√2 / 2) * √2 := by linear_combination (-(u / 2)) * h2
      _ ≤ apothem (8 * m) * √2 := mul_le_mul_of_nonneg_right hu hs
      _ = √2 * apothem (8 * m) := by ring
  refine ⟨abs_le.mpr ⟨by linarith, by linarith⟩, abs_le.mpr ⟨by linarith, by linarith⟩,
    abs_le.mpr ⟨?_, key _ (by linarith)⟩, abs_le.mpr ⟨?_, key _ (by linarith)⟩⟩
  · have := key (-((x 0 - p 0) + (x 1 - p 1))) (by linarith)
    linarith
  · have := key (-((x 0 - p 0) - (x 1 - p 1))) (by linarith)
    linarith

/-- If `8 ∣ N`, a piece with face normal `e(0)` whose centre `p` satisfies `|p_i| ≤ s/2 - a`
(`a` the apothem) lies in the axis-parallel square `[-s/2, s/2]²`. -/
theorem piece_subset_square {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) {p : Plane} {s : ℝ}
    (h0 : apothem N - s / 2 ≤ p 0) (h0' : p 0 ≤ s / 2 - apothem N)
    (h1 : apothem N - s / 2 ≤ p 1) (h1' : p 1 ≤ s / 2 - apothem N) :
    piece N p 0 ⊆ container 4 0 0 s := by
  intro x hx
  obtain ⟨b0, b1, -, -⟩ := piece_octagon_bounds hN hN0 hx
  obtain ⟨b0l, b0r⟩ := abs_le.mp b0
  obtain ⟨b1l, b1r⟩ := abs_le.mp b1
  rw [mem_container_four, sub_zero, zero_add, inner_unitVec, inner_unitVec, Real.cos_zero,
    Real.sin_zero, Real.cos_pi_div_two, Real.sin_pi_div_two]
  constructor
  · rw [abs_le]; constructor <;> linarith
  · rw [abs_le]; constructor <;> linarith

theorem norm_vec2_pos {a b : ℝ} (h : 0 < a ^ 2 + b ^ 2) : 0 < ‖(!₂[a, b] : Plane)‖ := by
  have := norm_sq_eq_coords (!₂[a, b] : Plane)
  rw [vec2_coord_zero, vec2_coord_one] at this
  nlinarith [norm_nonneg (!₂[a, b] : Plane)]

/-- If `8 ∣ N`, two pieces with face normal `e(0)` whose centres differ by at least `2a` in the
first coordinate have disjoint interiors. -/
theorem sepN_x {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) {p q : Plane}
    (h : 2 * apothem N ≤ q 0 - p 0) :
    Disjoint (interior (piece N p 0)) (interior (piece N q 0)) := by
  refine disjoint_interior_of_separated (norm_vec2_pos (a := 1) (b := 0) (by norm_num))
    (b := p 0 + apothem N) (fun x hx => ?_) (fun x hx => ?_)
  · obtain ⟨b0, -, -, -⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b0
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨b0, -, -, -⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b0
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-- As `sepN_x`, for the second coordinate. -/
theorem sepN_y {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) {p q : Plane}
    (h : 2 * apothem N ≤ q 1 - p 1) :
    Disjoint (interior (piece N p 0)) (interior (piece N q 0)) := by
  refine disjoint_interior_of_separated (norm_vec2_pos (a := 0) (b := 1) (by norm_num))
    (b := p 1 + apothem N) (fun x hx => ?_) (fun x hx => ?_)
  · obtain ⟨-, b1, -, -⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b1
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨-, b1, -, -⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b1
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-- If `8 ∣ N`, two pieces with face normal `e(0)` whose centres differ by at least `2√2 a` in the
sum of the coordinates have disjoint interiors. -/
theorem sepN_diag {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) {p q : Plane}
    (h : 2 * (√2 * apothem N) ≤ (q 0 + q 1) - (p 0 + p 1)) :
    Disjoint (interior (piece N p 0)) (interior (piece N q 0)) := by
  refine disjoint_interior_of_separated (norm_vec2_pos (a := 1) (b := 1) (by norm_num))
    (b := p 0 + p 1 + √2 * apothem N) (fun x hx => ?_) (fun x hx => ?_)
  · obtain ⟨-, -, b2, -⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b2
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨-, -, b2, -⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b2
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-- As `sepN_diag`, for the difference of the coordinates. -/
theorem sepN_antidiag {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) {p q : Plane}
    (h : 2 * (√2 * apothem N) ≤ (q 0 - q 1) - (p 0 - p 1)) :
    Disjoint (interior (piece N p 0)) (interior (piece N q 0)) := by
  refine disjoint_interior_of_separated (norm_vec2_pos (a := 1) (b := -1) (by norm_num))
    (b := p 0 - p 1 + √2 * apothem N) (fun x hx => ?_) (fun x hx => ?_)
  · obtain ⟨-, -, -, b3⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b3
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨-, -, -, b3⟩ := piece_octagon_bounds hN hN0 hx
    have hb := abs_le.mp b3
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-! ## Lower bounds, for every `N ≥ 3` -/

/-- **Lower bound for two pieces.** For every `N ≥ 3`, a square that holds two regular `N`-gons
of side 1 with disjoint interiors has side at least `cot(π/N) · (1 + √2/2)`. -/
theorem packs_four_two_lower {N : ℕ} (hN : 3 ≤ N) {s : ℝ} (h : Packs N 4 2 s) :
    (1 + √2 / 2) / Real.tan (π / N) ≤ s :=
  (div_le_iff₀ (tan_pi_div_pos hN)).mpr (diskPacks_four_two (diskPacks_of_packs hN h))

/-- **Lower bound for five pieces.** For every `N ≥ 3`, a square that holds five regular `N`-gons
of side 1 with disjoint interiors has side at least `cot(π/N) · (1 + √2)`. -/
theorem packs_four_five_lower {N : ℕ} (hN : 3 ≤ N) {s : ℝ} (h : Packs N 4 5 s) :
    (1 + √2) / Real.tan (π / N) ≤ s :=
  (div_le_iff₀ (tan_pi_div_pos hN)).mpr (diskPacks_four_five (diskPacks_of_packs hN h))

/-! ## The packings, for `8 ∣ N` -/

theorem two_apothem_mul {N : ℕ} (hN : 3 ≤ N) (c : ℝ) :
    c / Real.tan (π / N) = 2 * c * apothem N := by
  have hτ := (tan_pi_div_pos hN).ne'
  rw [apothem, mul_one_div, mul_div_mul_left c _ two_ne_zero]

/-- The packing of `s(N,4,2)` for `8 ∣ N`: centres `±(√2a/2, √2a/2)` in the square of side
`2a + √2a = cot(π/N)(1 + √2/2)`, where `a` is the apothem; the two pieces touch along the line
`x₁ + x₂ = 0`. -/
theorem isPacking_N_two {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) :
    IsPacking N 4 2 (2 * apothem N + √2 * apothem N) 0 0
      ![!₂[-(√2 / 2 * apothem N), -(√2 / 2 * apothem N)],
        !₂[√2 / 2 * apothem N, √2 / 2 * apothem N]]
      (fun _ => 0) := by
  have hs := Real.sqrt_nonneg 2
  have ha := apothem_pos (three_le_of_dvd hN hN0)
  have hsa0 : 0 ≤ √2 * apothem N := by positivity
  refine ⟨fun i => ?_, fun i j hij => ?_⟩
  · fin_cases i <;>
      exact piece_subset_square hN hN0 (by simp; linarith) (by simp; linarith)
        (by simp; linarith) (by simp; linarith)
  · fin_cases i <;> fin_cases j <;>
      first
      | exact absurd rfl hij
      | (refine sepN_diag hN hN0 ?_; simp; linarith)
      | (refine (sepN_diag hN hN0 ?_).symm; simp; linarith)

/-- The packing of `s(N,4,5)` for `8 ∣ N`: centres `0` and `(±√2a, ±√2a)` in the square of side
`2a + 2√2a = cot(π/N)(1 + √2)`, where `a` is the apothem. -/
theorem isPacking_N_five {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) :
    IsPacking N 4 5 (2 * apothem N + 2 * (√2 * apothem N)) 0 0
      ![!₂[0, 0], !₂[√2 * apothem N, √2 * apothem N], !₂[-(√2 * apothem N), √2 * apothem N],
        !₂[-(√2 * apothem N), -(√2 * apothem N)], !₂[√2 * apothem N, -(√2 * apothem N)]]
      (fun _ => 0) := by
  have hs := Real.sqrt_nonneg 2
  have ha := apothem_pos (three_le_of_dvd hN hN0)
  have hsa : apothem N ≤ √2 * apothem N := by
    nlinarith [Real.one_lt_sqrt_two]
  have hsa0 : 0 ≤ √2 * apothem N := by positivity
  refine ⟨fun i => ?_, fun i j hij => ?_⟩
  · fin_cases i <;>
      exact piece_subset_square hN hN0 (by simp; linarith) (by simp; linarith)
        (by simp; linarith) (by simp; linarith)
  · fin_cases i <;> fin_cases j <;>
      first
      | exact absurd rfl hij
      | (refine sepN_x hN hN0 ?_; simp; linarith)
      | (refine (sepN_x hN hN0 ?_).symm; simp; linarith)
      | (refine sepN_y hN hN0 ?_; simp; linarith)
      | (refine (sepN_y hN hN0 ?_).symm; simp; linarith)
      | (refine sepN_diag hN hN0 ?_; simp; linarith)
      | (refine (sepN_diag hN hN0 ?_).symm; simp; linarith)
      | (refine sepN_antidiag hN hN0 ?_; simp; linarith)
      | (refine (sepN_antidiag hN hN0 ?_).symm; simp; linarith)

/-! ## Theorem 3 -/

/-- **Theorem 3, two pieces.** If `8 ∣ N` (`N > 0`), the least side of a square that holds two
regular `N`-gons of side 1 with disjoint interiors is `cot(π/N) · (1 + √2/2)`. -/
theorem s_N_4_2 {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) :
    IsLeast {s | Packs N 4 2 s} ((1 + √2 / 2) / Real.tan (π / N)) := by
  have h3 := three_le_of_dvd hN hN0
  refine ⟨?_, ?_⟩
  · have e : (1 + √2 / 2) / Real.tan (π / N) = 2 * apothem N + √2 * apothem N := by
      rw [two_apothem_mul h3]; ring
    show Packs N 4 2 ((1 + √2 / 2) / Real.tan (π / N))
    rw [e]
    exact ⟨_, _, _, _, isPacking_N_two hN hN0⟩
  · intro s hs
    exact packs_four_two_lower h3 hs

/-- **Theorem 3, five pieces.** If `8 ∣ N` (`N > 0`), the least side of a square that holds five
regular `N`-gons of side 1 with disjoint interiors is `cot(π/N) · (1 + √2)`. -/
theorem s_N_4_5 {N : ℕ} (hN : 8 ∣ N) (hN0 : 0 < N) :
    IsLeast {s | Packs N 4 5 s} ((1 + √2) / Real.tan (π / N)) := by
  have h3 := three_le_of_dvd hN hN0
  refine ⟨?_, ?_⟩
  · have e : (1 + √2) / Real.tan (π / N) = 2 * apothem N + 2 * (√2 * apothem N) := by
      rw [two_apothem_mul h3]; ring
    show Packs N 4 5 ((1 + √2) / Real.tan (π / N))
    rw [e]
    exact ⟨_, _, _, _, isPacking_N_five hN hN0⟩
  · intro s hs
    exact packs_four_five_lower h3 hs

end PolyPack.TightBounds
