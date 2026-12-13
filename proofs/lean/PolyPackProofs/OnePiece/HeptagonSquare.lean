import PolyPackProofs.OnePiece.Trig

/-!
# Problem 7/4/1: a regular heptagon of side 1 in the smallest square

This file proves Theorem 1 of `docs/proofs/one-piece.md` for the pair `(N, M) = (7, 4)`, with no
hypotheses: the least side of a square that holds a regular heptagon of side `1` is

  `s(7, 4) = cos(π/28) / (2 sin(π/14)) = 2.2328510675…`,

the minimum is attained, and the placement of Table 4 of the page attains it.

The certificate is the one of Table 3: `L = lcm(7, 4) = 28`, `θ* = π/28` (the other end of the
fundamental interval from 3/7/1), and the antipodal pair of sides `1` and `3` (the right and left
sides of the square) with vertices `5` and `2` and weights `1, 1`: the bound is half the
horizontal width of the heptagon between these two vertices. The optimal centre
(circumradius-1 units) is `t* = (δ, δ)` with `δ = (cos(3π/28) - cos(π/28)) / 2`, and
`ρ* = cos(π/14) cos(π/28)`.

All conditions (C1)-(C3) are proved by hand; no numerical computation is used.
-/

open Real

namespace PolyPack.OnePiece

noncomputable section

/-! ## Constants and identities -/

/-- The optimal inradius `ρ*` for the piece of circumradius `1` (Table 1). -/
def ρ74 : ℝ := cos (π / 14) * cos (π / 28)

/-- Both coordinates of the optimal centre, for the piece of circumradius `1`. -/
def δ74 : ℝ := (cos (3 * π / 28) - cos (π / 28)) / 2

/-- The optimal side `s(7, 4)` in PolyPack units (Table 1). -/
def s74 : ℝ := cos (π / 28) / (2 * sin (π / 14))

lemma cos_pi_div_14_pos : 0 < cos (π / 14) :=
  cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩

lemma sin_pi_div_14_pos : 0 < sin (π / 14) :=
  sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])

/-- `cos(π/28) + cos(3π/28) = 2 cos(π/14) cos(π/28)`. -/
lemma sum74 : cos (π / 28) + cos (3 * π / 28) = 2 * (cos (π / 14) * cos (π / 28)) := by
  have a1 := cos_add (π / 14) (π / 28)
  have a2 := cos_sub (π / 14) (π / 28)
  rw [show π / 14 + π / 28 = 3 * π / 28 by ring] at a1
  rw [show π / 14 - π / 28 = π / 28 by ring] at a2
  linarith

lemma ρ74_eq1 : ρ74 = δ74 + cos (π / 28) := by
  unfold ρ74 δ74; linarith [sum74]

lemma ρ74_eq3 : ρ74 = -δ74 + cos (3 * π / 28) := by
  unfold ρ74 δ74; linarith [sum74]

lemma ρ74_nonneg : 0 ≤ ρ74 :=
  mul_nonneg cos_pi_div_14_pos.le
    (cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩).le

/-! ## The square's side normals -/

lemma u4_0 : u 4 0 = (0, -1) := by
  rw [u, show phi 4 0 = -(π / 2) by simp only [phi]; push_cast; ring]
  simp [e]

lemma u4_1 : u 4 1 = (1, 0) := by
  rw [u, show phi 4 1 = 0 by simp only [phi]; push_cast; ring]
  simp [e]

lemma u4_2 : u 4 2 = (0, 1) := by
  rw [u, show phi 4 2 = π / 2 by simp only [phi]; push_cast; ring]
  simp [e]

lemma u4_3 : u 4 3 = (-1, 0) := by
  rw [u, show phi 4 3 = π by simp only [phi]; push_cast; ring]
  simp [e]

/-! ## (C3): validity of the optimal placement -/

lemma b74_0 (k : ℕ) (hk : k < 7) : a 7 4 0 k (π / 28) ≤ cos (3 * π / 28) := by
  rw [a_eq]; simp only [phi]
  interval_cases k <;> push_cast <;> cos_le_tac

lemma b74_1 (k : ℕ) (hk : k < 7) : a 7 4 1 k (π / 28) ≤ cos (π / 28) := by
  rw [a_eq]; simp only [phi]
  interval_cases k <;> push_cast <;> cos_le_tac

lemma b74_2 (k : ℕ) (hk : k < 7) : a 7 4 2 k (π / 28) ≤ cos (π / 28) := by
  rw [a_eq]; simp only [phi]
  interval_cases k <;> push_cast <;> cos_le_tac

lemma b74_3 (k : ℕ) (hk : k < 7) : a 7 4 3 k (π / 28) ≤ cos (3 * π / 28) := by
  rw [a_eq]; simp only [phi]
  interval_cases k <;> push_cast <;> cos_le_tac

/-- **(C3), validity.** The heptagon of circumradius `1` with centre `(δ, δ)` and rotation
`π/28` lies in the square of inradius `ρ*` centred at the origin. -/
theorem feasible74 : Feasible 7 4 ρ74 (δ74, δ74) (π / 28) := by
  rw [feasible_iff_fin (N := 7) (M := 4) (by norm_num) (by norm_num)]
  intro j k
  rw [dot_t_add_v]
  obtain ⟨j, hj⟩ := j
  obtain ⟨k, hk⟩ := k
  show dot (δ74, δ74) (u 4 (j : ℤ)) + a 7 4 (j : ℤ) (k : ℤ) (π / 28) ≤ ρ74
  interval_cases j
  · have := b74_0 k hk
    push_cast; rw [u4_0]; simp only [dot]; linarith [ρ74_eq3]
  · have := b74_1 k hk
    push_cast; rw [u4_1]; simp only [dot]; linarith [ρ74_eq1]
  · have := b74_2 k hk
    push_cast; rw [u4_2]; simp only [dot]; linarith [ρ74_eq1]
  · have := b74_3 k hk
    push_cast; rw [u4_3]; simp only [dot]; linarith [ρ74_eq3]

/-! ## The lower-bound certificate: an antipodal pair -/

/-- Container sides of the support: the right side `1` and the left side `3`. -/
def js74 : Fin 2 → ℤ := ![1, 3]

/-- Piece vertices of the support. -/
def ks74 : Fin 2 → ℤ := ![5, 2]

/-- Weights `1, 1`. -/
def lam74 : Fin 2 → ℝ := ![1, 1]

lemma lam74_nonneg : ∀ i, 0 ≤ lam74 i := by
  intro i
  fin_cases i
  · exact zero_le_one
  · exact zero_le_one

/-- **(C1)**: `u_1 + u_3 = 0`. -/
lemma lam74_balance : ∑ i, lam74 i • u 4 (js74 i) = 0 := by
  rw [Fin.sum_univ_two]
  show (1 : ℝ) • u 4 1 + (1 : ℝ) • u 4 3 = 0
  rw [u4_1, u4_3]
  ext <;> simp

lemma lam74_sum : ∑ i, lam74 i = 2 := by
  rw [Fin.sum_univ_two]
  show (1 : ℝ) + 1 = 2
  norm_num

lemma a74_15_0 : a 7 4 1 5 0 = cos (π / 14) := by
  rw [a_eq]; exact cos_eq_of_eq_neg_add 1 (by simp only [phi]; push_cast; ring)

lemma a74_32_0 : a 7 4 3 2 0 = cos (π / 14) := by
  rw [a_eq]; exact cos_eq_of_eq_add 0 (by simp only [phi]; push_cast; ring)

lemma a74_15_w : a 7 4 1 5 (π / 28) = cos (π / 28) := by
  rw [a_eq]; exact cos_eq_of_eq_neg_add 1 (by simp only [phi]; push_cast; ring)

lemma a74_32_w : a 7 4 3 2 (π / 28) = cos (3 * π / 28) := by
  rw [a_eq]; exact cos_eq_of_eq_add 0 (by simp only [phi]; push_cast; ring)

/-- **(C2)**, the end `θ = 0` gives a bound at least as large. -/
lemma cert74_zero : (∑ i, lam74 i) * ρ74 ≤ ∑ i, lam74 i * a 7 4 (js74 i) (ks74 i) 0 := by
  rw [lam74_sum, Fin.sum_univ_two]
  show 2 * ρ74 ≤ (1 : ℝ) * a 7 4 1 5 0 + (1 : ℝ) * a 7 4 3 2 0
  rw [a74_15_0, a74_32_0]
  unfold ρ74
  have := mul_le_mul_of_nonneg_left (cos_le_one (π / 28)) cos_pi_div_14_pos.le
  linarith

/-- The certificate bound at the end `θ = π/28` equals `S ρ*`. -/
lemma cert74_w : (∑ i, lam74 i) * ρ74 ≤
    ∑ i, lam74 i * a 7 4 (js74 i) (ks74 i) (π / Nat.lcm 7 4) := by
  rw [lam74_sum, show Nat.lcm 7 4 = 28 by norm_num, Fin.sum_univ_two]
  show 2 * ρ74 ≤ (1 : ℝ) * a 7 4 1 5 (π / ((28 : ℕ) : ℝ)) + (1 : ℝ) * a 7 4 3 2 (π / ((28 : ℕ) : ℝ))
  have h28 : ((28 : ℕ) : ℝ) = 28 := by norm_num
  rw [h28, a74_15_w, a74_32_w]
  unfold ρ74
  linarith [sum74]

/-! ## The theorem -/

/-- The least feasible inradius for 7/4 (normalised problem) is `ρ*`. -/
theorem isLeast_ρ74 : IsLeast {ρ | ∃ t θ, Feasible 7 4 ρ t θ} ρ74 :=
  isLeast_of_certificate (by norm_num) (by norm_num) js74 ks74 lam74 lam74_nonneg lam74_balance
    (by rw [lam74_sum]; norm_num) ρ74_nonneg cert74_zero cert74_w feasible74

lemma side74_eq : 2 * circumR 7 * tan (π / ((4 : ℕ) : ℝ)) * ρ74 = s74 := by
  have hs : sin (π / 14) ≠ 0 := sin_pi_div_14_pos.ne'
  have hc : cos (π / 14) ≠ 0 := cos_pi_div_14_pos.ne'
  unfold circumR ρ74 s74
  push_cast
  rw [tan_pi_div_four, show π / 7 = 2 * (π / 14) by ring, sin_two_mul]
  field_simp

/-- **Theorem 1 for 7/4/1.** Among all squares (any centre `c'`, any orientation `φ`, side `s`)
that contain a regular heptagon of side `1` (any centre `c`, any rotation `β`), the least side
is `s(7, 4) = cos(π/28) / (2 sin(π/14))`. It is attained by the heptagon with PolyPack pose
`(R_7 (δ, δ), π/28)` in the square of that side centred at the origin with orientation `0`. -/
theorem heptagon_in_square :
    IsLeast {s : ℝ | ∃ (c : ℝ × ℝ) (β : ℝ) (c' : ℝ × ℝ) (φ : ℝ),
        piece 7 c β ⊆ container 4 s c' φ} s74 ∧
      piece 7 (circumR 7 • (δ74, δ74)) (π / 28) ⊆ container 4 s74 0 0 := by
  have hmain := isLeast_side_of_certificate (N := 7) (M := 4) (by norm_num) (by norm_num)
    js74 ks74 lam74 lam74_nonneg lam74_balance (by rw [lam74_sum]; norm_num) ρ74_nonneg
    cert74_zero cert74_w feasible74
  rw [side74_eq] at hmain
  exact hmain

end

end PolyPack.OnePiece
