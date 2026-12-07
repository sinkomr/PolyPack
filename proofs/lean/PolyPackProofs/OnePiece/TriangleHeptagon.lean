import PolyPackProofs.OnePiece.Trig

/-!
# Problem 3/7/1: a regular triangle of side 1 in the smallest regular heptagon

This file proves Theorem 1 of `docs/proofs/one-piece.md` for the pair `(N, M) = (3, 7)`, with no
hypotheses: the least side of a regular heptagon that holds a regular triangle of side `1` is

  `s(3, 7) = 2 sin(π/7) (cos(π/21) + cos(2π/7)) / (√3 (cos(π/7) + cos(2π/7))) = 0.5298811843…`,

the minimum is attained, and the placement of Table 4 of the page attains it.

The certificate is the one of Table 3: `L = lcm(3, 7) = 21`, `θ* = 0`, support
`(j, k) = (1, 2), (4, 0), (6, 1)` with weights `sin(4π/7), sin(4π/7), sin(6π/7)`. The optimal
centre (circumradius-1 units) is `t* = (0, y*)` with
`y* = (cos(π/21) - cos(π/7)) / (cos(π/7) + cos(2π/7))`, and `ρ* = cos(π/7) (y* + 1)`.

All conditions (C1)-(C3) of the page's Lemma 6 are proved here by hand from trigonometric
identities and the monotonicity of `cos` on `[0, π]`; no numerical computation is used.
-/

open Real

namespace PolyPack.OnePiece

noncomputable section

/-! ## Signs of the trigonometric numbers used -/

lemma cos_pi_div_seven_pos : 0 < cos (π / 7) :=
  cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩

lemma cos_two_pi_div_seven_pos : 0 < cos (2 * π / 7) :=
  cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩

lemma cos_two_pi_div_21_pos : 0 < cos (2 * π / 21) :=
  cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩

lemma sin_pi_div_seven_pos : 0 < sin (π / 7) :=
  sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])

lemma sin_four_pi_div_seven_pos : 0 < sin (4 * π / 7) :=
  sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])

lemma cos_pi_div_seven_le : cos (π / 7) ≤ cos (π / 21) :=
  cos_le_cos_of_nonneg_of_le_pi (by positivity) (by linarith [pi_pos]) (by linarith [pi_pos])

lemma den37_pos : 0 < cos (π / 7) + cos (2 * π / 7) := by
  linarith [cos_pi_div_seven_pos, cos_two_pi_div_seven_pos]

/-- `sin(π/7) + sin(4π/7)` versus `cos(2π/7)`: the identity
`cos(2π/7) (sin(4π/7) + sin(π/7)) = sin(4π/7) cos(π/7)`, which uses `7 · (π/7) = π`. -/
lemma key_identity :
    cos (2 * π / 7) * (sin (4 * π / 7) + sin (π / 7)) = sin (4 * π / 7) * cos (π / 7) := by
  have h1 : sin (π / 7) = sin (6 * π / 7) := by
    rw [← sin_pi_sub]; exact congrArg sin (by ring)
  have h2 : sin (5 * π / 7) = sin (2 * π / 7) := by
    rw [← sin_pi_sub]; exact congrArg sin (by ring)
  have h3 : sin (6 * π / 7) + sin (4 * π / 7) = 2 * sin (5 * π / 7) * cos (π / 7) := by
    have a1 := sin_add (5 * π / 7) (π / 7)
    have a2 := sin_sub (5 * π / 7) (π / 7)
    rw [show 5 * π / 7 + π / 7 = 6 * π / 7 by ring] at a1
    rw [show 5 * π / 7 - π / 7 = 4 * π / 7 by ring] at a2
    linarith
  have h4 : sin (4 * π / 7) = 2 * sin (2 * π / 7) * cos (2 * π / 7) := by
    rw [show 4 * π / 7 = 2 * (2 * π / 7) by ring, sin_two_mul]
  linear_combination cos (2 * π / 7) * h1 + cos (2 * π / 7) * h3 +
    2 * cos (2 * π / 7) * cos (π / 7) * h2 - cos (π / 7) * h4

/-- `cos(π/7) + cos(π/21) = 2 cos(2π/21) cos(π/21)`. -/
lemma sum_identity : cos (π / 7) + cos (π / 21) = 2 * cos (2 * π / 21) * cos (π / 21) := by
  have a1 := cos_add (2 * π / 21) (π / 21)
  have a2 := cos_sub (2 * π / 21) (π / 21)
  rw [show 2 * π / 21 + π / 21 = π / 7 by ring] at a1
  rw [show 2 * π / 21 - π / 21 = π / 21 by ring] at a2
  linarith

/-! ## The optimal placement -/

/-- The height of the optimal triangle's centre, for the piece of circumradius `1`. -/
def y37 : ℝ := (cos (π / 21) - cos (π / 7)) / (cos (π / 7) + cos (2 * π / 7))

/-- The optimal inradius `ρ*` for the piece of circumradius `1` (Table 1). -/
def ρ37 : ℝ := cos (π / 7) * (cos (π / 21) + cos (2 * π / 7)) / (cos (π / 7) + cos (2 * π / 7))

/-- The optimal side `s(3, 7)` in PolyPack units (Table 1). -/
def s37 : ℝ :=
  2 * sin (π / 7) * (cos (π / 21) + cos (2 * π / 7)) / (√3 * (cos (π / 7) + cos (2 * π / 7)))

lemma y37_nonneg : 0 ≤ y37 :=
  div_nonneg (by linarith [cos_pi_div_seven_le]) den37_pos.le

lemma y37_mul : y37 * (cos (π / 7) + cos (2 * π / 7)) = cos (π / 21) - cos (π / 7) := by
  unfold y37; exact div_mul_cancel₀ _ den37_pos.ne'

lemma ρ37_mul : ρ37 * (cos (π / 7) + cos (2 * π / 7)) =
    cos (π / 7) * (cos (π / 21) + cos (2 * π / 7)) := by
  unfold ρ37; exact div_mul_cancel₀ _ den37_pos.ne'

lemma ρ37_eq : ρ37 = cos (π / 7) * y37 + cos (π / 7) := by
  apply mul_right_cancel₀ den37_pos.ne'
  linear_combination ρ37_mul - cos (π / 7) * y37_mul

lemma ρ37_nonneg : 0 ≤ ρ37 := by
  unfold ρ37
  exact div_nonneg (mul_nonneg cos_pi_div_seven_pos.le
    (by linarith [cos_pi_div_seven_pos, cos_pi_div_seven_le, cos_two_pi_div_seven_pos]))
    den37_pos.le

/-- For every side `j`, `⟨e(π/2), u_j⟩ = -cos(2πj/7) ≤ cos(π/7)`: the top vertex test. -/
lemma bound_A (j : ℕ) (hj : j < 7) : sin (phi 7 j) ≤ cos (π / 7) := by
  rw [← cos_sub_pi_div_two]
  simp only [phi]
  interval_cases j <;> push_cast <;> cos_le_tac

/-- Every support value `a_{jk}(0)` other than the two contacts `(1, 2)` and `(6, 1)` is at
most `cos(π/7)`. -/
lemma bound_B (j k : ℕ) (hj : j < 7) (hk : k < 3) (h12 : ¬ (j = 1 ∧ k = 2))
    (h61 : ¬ (j = 6 ∧ k = 1)) : a 3 7 j k 0 ≤ cos (π / 7) := by
  rw [a_eq]
  simp only [phi]
  interval_cases j <;> interval_cases k <;> first | (exfalso; omega) | (push_cast; cos_le_tac)

lemma a_12 : a 3 7 1 2 0 = cos (π / 21) := by
  rw [a_eq]; exact cos_eq_of_eq_add 1 (by simp only [phi]; push_cast; ring)

lemma a_40 : a 3 7 4 0 0 = cos (π / 7) := by
  rw [a_eq]; exact cos_eq_of_eq_neg_add 0 (by simp only [phi]; push_cast; ring)

lemma a_61 : a 3 7 6 1 0 = cos (π / 21) := by
  rw [a_eq]; exact cos_eq_of_eq_neg_add 0 (by simp only [phi]; push_cast; ring)

lemma a_12_w : a 3 7 1 2 (π / 21) = cos (2 * π / 21) := by
  rw [a_eq]; exact cos_eq_of_eq_add 1 (by simp only [phi]; push_cast; ring)

lemma a_40_w : a 3 7 4 0 (π / 21) = cos (2 * π / 21) := by
  rw [a_eq]; exact cos_eq_of_eq_neg_add 0 (by simp only [phi]; push_cast; ring)

lemma a_61_w : a 3 7 6 1 (π / 21) = 1 := by
  rw [a_eq, ← cos_zero]; exact cos_eq_of_eq_add 0 (by simp only [phi]; push_cast; ring)

lemma sin_phi_1 : sin (phi 7 1) = -cos (2 * π / 7) := by
  rw [show phi 7 1 = 2 * π / 7 - π / 2 by simp only [phi]; push_cast; ring, sin_sub_pi_div_two]

lemma sin_phi_6 : sin (phi 7 6) = -cos (2 * π / 7) := by
  rw [show phi 7 6 = -(2 * π / 7) - π / 2 + ((1 : ℤ) : ℝ) * (2 * π) by
      simp only [phi]; push_cast; ring,
    sin_add_int_mul_two_pi, sin_sub_pi_div_two, cos_neg]

/-- **(C3), validity of the optimal placement.** The triangle of circumradius `1` with centre
`(0, y*)` and rotation `0` lies in the heptagon of inradius `ρ*` centred at the origin. -/
theorem feasible37 : Feasible 3 7 ρ37 ((0 : ℝ), y37) 0 := by
  rw [feasible_iff_fin (N := 3) (M := 7) (by norm_num) (by norm_num)]
  intro j k
  rw [dot_t_add_v]
  have hdot : ∀ i : ℤ, dot ((0 : ℝ), y37) (u 7 i) = y37 * sin (phi 7 i) := by
    intro i; simp only [dot, u, e]; ring
  rw [hdot, ρ37_eq]
  have hy := y37_nonneg
  have hym := y37_mul
  by_cases h12 : (j : ℕ) = 1 ∧ (k : ℕ) = 2
  · rw [h12.1, h12.2]
    push_cast
    rw [sin_phi_1, a_12]
    linarith
  by_cases h61 : (j : ℕ) = 6 ∧ (k : ℕ) = 1
  · rw [h61.1, h61.2]
    push_cast
    rw [sin_phi_6, a_61]
    linarith
  have hA := bound_A j j.isLt
  have hB := bound_B j k j.isLt k.isLt h12 h61
  have := mul_le_mul_of_nonneg_left hA hy
  linarith

/-! ## The lower-bound certificate -/

/-- Container sides of the support (Table 3). -/
def js37 : Fin 3 → ℤ := ![1, 4, 6]

/-- Piece vertices of the support (Table 3). -/
def ks37 : Fin 3 → ℤ := ![2, 0, 1]

/-- The balancing weights of the triple of sides `1, 4, 6`. -/
def lam37 : Fin 3 → ℝ :=
  ![sin (phi 7 6 - phi 7 4), sin (phi 7 1 - phi 7 6), sin (phi 7 4 - phi 7 1)]

lemma lam37_0 : lam37 0 = sin (4 * π / 7) := by
  show sin (phi 7 6 - phi 7 4) = _
  exact congrArg sin (by simp only [phi]; push_cast; ring)

lemma lam37_1 : lam37 1 = sin (4 * π / 7) := by
  show sin (phi 7 1 - phi 7 6) = _
  rw [show phi 7 1 - phi 7 6 = 4 * π / 7 + ((-1 : ℤ) : ℝ) * (2 * π) by
      simp only [phi]; push_cast; ring, sin_add_int_mul_two_pi]

lemma lam37_2 : lam37 2 = sin (π / 7) := by
  show sin (phi 7 4 - phi 7 1) = _
  rw [show phi 7 4 - phi 7 1 = π - π / 7 by simp only [phi]; push_cast; ring, sin_pi_sub]

/-- **(C1)**, positivity of the weights. -/
lemma lam37_nonneg : ∀ i, 0 ≤ lam37 i := by
  intro i
  fin_cases i
  · show 0 ≤ lam37 0; rw [lam37_0]; exact sin_four_pi_div_seven_pos.le
  · show 0 ≤ lam37 1; rw [lam37_1]; exact sin_four_pi_div_seven_pos.le
  · show 0 ≤ lam37 2; rw [lam37_2]; exact sin_pi_div_seven_pos.le

/-- **(C1)**, balance of the weights. -/
lemma lam37_balance : ∑ i, lam37 i • u 7 (js37 i) = 0 := by
  rw [Fin.sum_univ_three]
  exact triple_balance (phi 7 1) (phi 7 4) (phi 7 6)

lemma lam37_sum : ∑ i, lam37 i = sin (4 * π / 7) + sin (4 * π / 7) + sin (π / 7) := by
  rw [Fin.sum_univ_three, lam37_0, lam37_1, lam37_2]

lemma lam37_sum_pos : 0 < ∑ i, lam37 i := by
  rw [lam37_sum]; linarith [sin_four_pi_div_seven_pos, sin_pi_div_seven_pos]

/-- The certificate bound at the end `θ = 0` equals `S ρ*`. -/
lemma cert37_zero_eq : (∑ i, lam37 i) * ρ37 = ∑ i, lam37 i * a 3 7 (js37 i) (ks37 i) 0 := by
  rw [lam37_sum, Fin.sum_univ_three]
  show _ = lam37 0 * a 3 7 1 2 0 + lam37 1 * a 3 7 4 0 0 + lam37 2 * a 3 7 6 1 0
  rw [lam37_0, lam37_1, lam37_2, a_12, a_40, a_61]
  apply mul_right_cancel₀ den37_pos.ne'
  linear_combination (sin (4 * π / 7) + sin (4 * π / 7) + sin (π / 7)) * ρ37_mul +
    (cos (π / 7) - cos (π / 21)) * key_identity

/-- **(C2)**, the end `θ = π/21` gives a bound at least as large. -/
lemma cert37_w : (∑ i, lam37 i) * ρ37 ≤
    ∑ i, lam37 i * a 3 7 (js37 i) (ks37 i) (π / Nat.lcm 3 7) := by
  rw [cert37_zero_eq, show Nat.lcm 3 7 = 21 by norm_num, Fin.sum_univ_three, Fin.sum_univ_three]
  show lam37 0 * a 3 7 1 2 0 + lam37 1 * a 3 7 4 0 0 + lam37 2 * a 3 7 6 1 0 ≤
    lam37 0 * a 3 7 1 2 (π / ((21 : ℕ) : ℝ)) + lam37 1 * a 3 7 4 0 (π / ((21 : ℕ) : ℝ)) +
      lam37 2 * a 3 7 6 1 (π / ((21 : ℕ) : ℝ))
  have h21 : ((21 : ℕ) : ℝ) = 21 := by norm_num
  rw [h21, lam37_0, lam37_1, lam37_2, a_12, a_40, a_61, a_12_w, a_40_w, a_61_w]
  have hq1 : cos (π / 21) ≤ 1 := cos_le_one _
  have p1 := mul_nonneg (mul_nonneg sin_four_pi_div_seven_pos.le cos_two_pi_div_21_pos.le)
    (sub_nonneg.2 hq1)
  have p2 := mul_nonneg sin_pi_div_seven_pos.le (sub_nonneg.2 hq1)
  have hprod : sin (4 * π / 7) * (cos (π / 7) + cos (π / 21)) =
      sin (4 * π / 7) * (2 * cos (2 * π / 21) * cos (π / 21)) := by rw [sum_identity]
  linarith

lemma cert37_zero : (∑ i, lam37 i) * ρ37 ≤ ∑ i, lam37 i * a 3 7 (js37 i) (ks37 i) 0 :=
  (cert37_zero_eq).le

/-! ## The theorem -/

/-- The least feasible inradius for 3/7 (normalised problem) is `ρ*`. -/
theorem isLeast_ρ37 : IsLeast {ρ | ∃ t θ, Feasible 3 7 ρ t θ} ρ37 :=
  isLeast_of_certificate (by norm_num) (by norm_num) js37 ks37 lam37 lam37_nonneg lam37_balance
    lam37_sum_pos ρ37_nonneg cert37_zero cert37_w feasible37

lemma circumR_three : circumR 3 = 1 / √3 := by
  unfold circumR
  push_cast
  rw [sin_pi_div_three]
  ring

lemma side37_eq : 2 * circumR 3 * tan (π / ((7 : ℕ) : ℝ)) * ρ37 = s37 := by
  have h3 : (√3 : ℝ) ≠ 0 := by positivity
  have hc : cos (π / 7) ≠ 0 := cos_pi_div_seven_pos.ne'
  have hD : cos (π / 7) + cos (2 * π / 7) ≠ 0 := den37_pos.ne'
  rw [circumR_three, tan_eq_sin_div_cos]
  push_cast
  unfold ρ37 s37
  field_simp

/-- **Theorem 1 for 3/7/1.** Among all regular heptagons (any centre `c'`, any orientation
`φ`, side `s`) that contain a regular triangle of side `1` (any centre `c`, any rotation `β`),
the least side is `s(3, 7) = 2 sin(π/7)(cos(π/21) + cos(2π/7)) / (√3 (cos(π/7) + cos(2π/7)))`.
It is attained by the triangle with PolyPack pose `((0, y*/√3), 0)` in the heptagon of that side
centred at the origin with orientation `0`. -/
theorem triangle_in_heptagon :
    IsLeast {s : ℝ | ∃ (c : ℝ × ℝ) (β : ℝ) (c' : ℝ × ℝ) (φ : ℝ),
        piece 3 c β ⊆ container 7 s c' φ} s37 ∧
      piece 3 ((0 : ℝ), y37 / √3) 0 ⊆ container 7 s37 0 0 := by
  have hmain := isLeast_side_of_certificate (N := 3) (M := 7) (by norm_num) (by norm_num)
    js37 ks37 lam37 lam37_nonneg lam37_balance lam37_sum_pos ρ37_nonneg cert37_zero cert37_w
    feasible37
  have hc : circumR 3 • ((0 : ℝ), y37) = ((0 : ℝ), y37 / √3) := by
    rw [circumR_three, Prod.smul_mk, smul_eq_mul, smul_eq_mul, mul_zero, one_div, inv_mul_eq_div]
  rw [side37_eq, hc] at hmain
  exact hmain

/-- The lower bound alone: any regular heptagon of side `s` that contains a regular triangle of
side `1` has `s ≥ s(3, 7)`. -/
theorem triangle_in_heptagon_lower {s : ℝ} {c c' : ℝ × ℝ} {β φ : ℝ}
    (h : piece 3 c β ⊆ container 7 s c' φ) : s37 ≤ s :=
  triangle_in_heptagon.1.2 ⟨c, β, c', φ, h⟩

end

end PolyPack.OnePiece
