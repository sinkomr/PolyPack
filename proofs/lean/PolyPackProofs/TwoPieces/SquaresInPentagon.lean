import PolyPackProofs.TwoPieces.PentagonsInHexagon

/-!
# Two unit squares in a regular pentagon (4/5/2)

The page "Two squares in a regular pentagon" (`docs/proofs/two-pieces-4-5.md`) proves:

**Theorem 1.** Two unit squares with disjoint interiors fit in a regular pentagon of side `s` if
and only if `s ≥ s* = (4 + tan 36°) tan 18° = 1.5357…`.

This file formalizes:

* the upper bound: the domino (two unit squares stacked on the base) is a packing in the pentagon
  of side `s` for every `s ≥ s*` (`domino_packing`), with no hypothesis;
* the reduction to one variable (Proposition 6 of the page, with Lemmas 2–5 and the separating
  line): every packing of two unit squares in the pentagon of side `s` gives a direction
  `δ ∈ [0, π/5]` and two of the three special orientations `X, Y` with
  `G_X(δ) + G_Y(δ - π/5) ≤ s R₅ (cos δ + cos(δ - π/5))` (`two_squares_reduction`), with no
  hypothesis; this includes Lemma 4 (`three_orientations`), proved here by piecewise concavity;
* the lower bound and Theorem 1 from the one computer-assisted step of the page, Lemma 7, taken here
  as the explicit hypothesis `Lemma7` (`two_squares_lower`, `two_squares_in_pentagon`). The file
  `SquaresLemma7.lean` proves `Lemma7` and states Theorem 1 without hypotheses
  (`two_squares_in_pentagon_thm`).

Conventions as in `Basic.lean`: `piece 4 c φ` is the unit square with centre `c` and face normals
`e φ, e (φ + π/2), e (φ + π), e (φ + 3π/2)`; `cont 5 s` is the regular pentagon of side `s`
centred at the origin with its apex on the positive `y`-axis and a horizontal base.
-/

noncomputable section

open Real Set

namespace PolyPack.TwoPieces

/-! ### The unit square and its support function -/

lemma inr_four : inr 4 = 1 / 2 := by
  rw [inr]
  simp only [Nat.cast_ofNat, cos_pi_div_four, sin_pi_div_four]
  have h : (0 : ℝ) < √2 := by positivity
  rw [div_eq_iff (by positivity)]
  ring

/-- The support function of the unit square with face normals `e (kπ/2)`, in the direction
`e t`: `h(t) = (|cos t| + |sin t|)/2` (Lemma 1 of the page for `N = 4`). The square with
orientation `φ` has support function `h (t - φ)`. -/
def h4 (t : ℝ) : ℝ := (|cos t| + |sin t|) / 2

/-- Every point `c + a e φ + b e(φ + π/2)` with `|a|, |b| ≤ ½` lies in the square. -/
lemma square_mem (c : ℝ × ℝ) (φ : ℝ) {a b : ℝ} (ha : |a| ≤ 1 / 2) (hb : |b| ≤ 1 / 2) :
    c + (a • e φ + b • e (φ + π / 2)) ∈ piece 4 c φ := by
  intro k
  rw [add_sub_cancel_left, dot_add, dot_smul, dot_smul, dot_e_e, dot_e_e, inr_four]
  have h1 : φ + 2 * π * ((k : ℕ) : ℝ) / ((4 : ℕ) : ℝ) - φ = ((k : ℕ) : ℝ) * (π / 2) := by
    push_cast; ring
  have h2 : φ + 2 * π * ((k : ℕ) : ℝ) / ((4 : ℕ) : ℝ) - (φ + π / 2)
      = ((k : ℕ) : ℝ) * (π / 2) - π / 2 := by
    push_cast; ring
  rw [h1, h2, cos_sub_pi_div_two]
  obtain ⟨ha1, ha2⟩ := abs_le.mp ha
  obtain ⟨hb1, hb2⟩ := abs_le.mp hb
  have key : ∀ m : ℕ, m < 4 →
      a * cos ((m : ℝ) * (π / 2)) + b * sin ((m : ℝ) * (π / 2)) ≤ 1 / 2 := by
    intro m hm
    interval_cases m
    · simp; linarith
    · simp; linarith
    · rw [show ((2 : ℕ) : ℝ) * (π / 2) = π by push_cast; ring, cos_pi, sin_pi]; linarith
    · rw [show ((3 : ℕ) : ℝ) * (π / 2) = π / 2 + π by push_cast; ring, cos_add_pi, sin_add_pi,
        cos_pi_div_two, sin_pi_div_two]
      linarith
  exact key k k.isLt

/-- The support function `h4` is attained by a corner of the square. -/
lemma h4_attained (c : ℝ × ℝ) (φ ψ : ℝ) :
    ∃ x ∈ piece 4 c φ, h4 (ψ - φ) ≤ dot (e ψ) (x - c) := by
  obtain ⟨a, ha, ha'⟩ : ∃ a : ℝ, |a| ≤ 1 / 2 ∧ |cos (ψ - φ)| / 2 ≤ a * cos (ψ - φ) := by
    rcases le_or_gt 0 (cos (ψ - φ)) with h | h
    · exact ⟨1 / 2, by norm_num, by rw [abs_of_nonneg h]; linarith⟩
    · exact ⟨-1 / 2, by norm_num, by rw [abs_of_neg h]; linarith⟩
  obtain ⟨b, hb, hb'⟩ : ∃ b : ℝ, |b| ≤ 1 / 2 ∧ |sin (ψ - φ)| / 2 ≤ b * sin (ψ - φ) := by
    rcases le_or_gt 0 (sin (ψ - φ)) with h | h
    · exact ⟨1 / 2, by norm_num, by rw [abs_of_nonneg h]; linarith⟩
    · exact ⟨-1 / 2, by norm_num, by rw [abs_of_neg h]; linarith⟩
  refine ⟨c + (a • e φ + b • e (φ + π / 2)), square_mem c φ ha hb, ?_⟩
  rw [add_sub_cancel_left, dot_add, dot_smul, dot_smul, dot_e_e, dot_e_e,
    show ψ - (φ + π / 2) = (ψ - φ) - π / 2 by ring, cos_sub_pi_div_two]
  unfold h4
  linarith

lemma h4_add_pi_div_two (t : ℝ) : h4 (t + π / 2) = h4 t := by
  unfold h4; rw [cos_add_pi_div_two, sin_add_pi_div_two, abs_neg]; ring

lemma h4_periodic : Function.Periodic h4 (π / 2) := h4_add_pi_div_two

lemma h4_add_int (t : ℝ) (k : ℤ) : h4 (t + k * (π / 2)) = h4 t := h4_periodic.int_mul k t

lemma h4_neg (t : ℝ) : h4 (-t) = h4 t := by
  unfold h4; rw [cos_neg, sin_neg, abs_neg]

/-- On `[0, π/2]` the support function is `(cos t + sin t)/2`. -/
def sqF (t : ℝ) : ℝ := (cos t + sin t) / 2

lemma h4_of_mem {t : ℝ} (h0 : 0 ≤ t) (h1 : t ≤ π / 2) : h4 t = sqF t := by
  unfold h4 sqF
  rw [abs_of_nonneg (cos_nonneg_of_mem_Icc ⟨by linarith [pi_pos], h1⟩),
    abs_of_nonneg (sin_nonneg_of_nonneg_of_le_pi h0 (by linarith [pi_pos]))]

lemma sqF_concaveOn : ConcaveOn ℝ (Icc 0 (π / 2)) sqF := by
  have h1 : ConcaveOn ℝ (Icc 0 (π / 2)) cos :=
    strictConcaveOn_cos_Icc.concaveOn.subset (Icc_subset_Icc (by linarith [pi_pos]) le_rfl)
      (convex_Icc _ _)
  have h2 : ConcaveOn ℝ (Icc 0 (π / 2)) sin :=
    strictConcaveOn_sin_Icc.concaveOn.subset (Icc_subset_Icc le_rfl (by linarith [pi_pos]))
      (convex_Icc _ _)
  refine ⟨convex_Icc _ _, ?_⟩
  intro x hx y hy a b ha hb hab
  have e1 := h1.2 hx hy ha hb hab
  have e2 := h2.2 hx hy ha hb hab
  simp only [smul_eq_mul] at e1 e2 ⊢
  unfold sqF
  linarith

lemma sqF_comp_concaveOn {p a b : ℝ} (h1 : 0 ≤ p - b) (h2 : p - a ≤ π / 2) :
    ConcaveOn ℝ (Icc a b) (fun φ => sqF (p - φ)) := by
  refine ⟨convex_Icc a b, ?_⟩
  intro x hx y hy α β hα hβ hαβ
  have hx' : p - x ∈ Icc 0 (π / 2) := ⟨by linarith [hx.2], by linarith [hx.1]⟩
  have hy' : p - y ∈ Icc 0 (π / 2) := ⟨by linarith [hy.2], by linarith [hy.1]⟩
  have h := sqF_concaveOn.2 hx' hy' hα hβ hαβ
  simp only [smul_eq_mul] at h ⊢
  have e1 : α * (p - x) + β * (p - y) = p - (α * x + β * y) := by linear_combination p * hαβ
  rw [e1] at h
  exact h

/-- A sum of three concave pieces on an interval is at least its smaller end value. -/
lemma min3_le {a b φ p₁ p₂ p₃ w₂ w₃ : ℝ} (hab : a ≤ b) (hφ1 : a ≤ φ) (hφ2 : φ ≤ b)
    (hw₂ : 0 ≤ w₂) (hw₃ : 0 ≤ w₃)
    (h₁ : 0 ≤ p₁ - b) (h₁' : p₁ - a ≤ π / 2) (h₂ : 0 ≤ p₂ - b) (h₂' : p₂ - a ≤ π / 2)
    (h₃ : 0 ≤ p₃ - b) (h₃' : p₃ - a ≤ π / 2) :
    min (sqF (p₁ - a) + w₂ * sqF (p₂ - a) + w₃ * sqF (p₃ - a))
        (sqF (p₁ - b) + w₂ * sqF (p₂ - b) + w₃ * sqF (p₃ - b))
      ≤ sqF (p₁ - φ) + w₂ * sqF (p₂ - φ) + w₃ * sqF (p₃ - φ) := by
  have c1 := sqF_comp_concaveOn h₁ h₁'
  have c2 := (sqF_comp_concaveOn h₂ h₂').smul hw₂
  have c3 := (sqF_comp_concaveOn h₃ h₃').smul hw₃
  have c := (c1.add c2).add c3
  have h := c.min_le_of_mem_Icc (left_mem_Icc.2 hab) (right_mem_Icc.2 hab) ⟨hφ1, hφ2⟩
  simpa only [Pi.add_apply, smul_eq_mul] using h

/-! ### The corner bound for squares in the pentagon and Lemma 4 -/

/-- `G(γ, φ)` of Lemma 3 for a unit square in the corner of the pentagon (`N = 4`, `M = 5`). -/
def G (γ φ : ℝ) : ℝ := cornerG 5 h4 γ φ

lemma G_eq (γ φ : ℝ) : G γ φ = h4 (-(π / 2) + γ - φ) + lamP 5 γ * h4 (π / 2 - π / 5 - φ)
    + lamM 5 γ * h4 (π / 2 + π / 5 - φ) := by
  simp only [G, cornerG, Nat.cast_ofNat]

lemma sin_two_pi_div_five_pos : 0 < sin (2 * π / 5) :=
  sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])

lemma lamP_nonneg {γ : ℝ} (h1 : -(π / 5) ≤ γ) (h2 : γ ≤ π / 5) : 0 ≤ lamP 5 γ := by
  unfold lamP
  simp only [Nat.cast_ofNat]
  exact div_nonneg (sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith [pi_pos]))
    sin_two_pi_div_five_pos.le

lemma lamM_nonneg {γ : ℝ} (h1 : -(π / 5) ≤ γ) (h2 : γ ≤ π / 5) : 0 ≤ lamM 5 γ := by
  unfold lamM
  simp only [Nat.cast_ofNat]
  exact div_nonneg (sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith [pi_pos]))
    sin_two_pi_div_five_pos.le

lemma lamP_neg (γ : ℝ) : lamP 5 (-γ) = lamM 5 γ := by
  unfold lamP lamM; rw [sub_neg_eq_add]

lemma lamM_neg (γ : ℝ) : lamM 5 (-γ) = lamP 5 γ := by
  unfold lamP lamM; rw [← sub_eq_add_neg]

/-- `G` is `π/2`-periodic in the orientation. -/
lemma G_add_int (γ φ : ℝ) (k : ℤ) : G γ (φ + k * (π / 2)) = G γ φ := by
  rw [G_eq, G_eq]
  have e : ∀ p : ℝ, h4 (p - (φ + k * (π / 2))) = h4 (p - φ) := by
    intro p
    rw [show p - (φ + k * (π / 2)) = (p - φ) + ((-k : ℤ) : ℝ) * (π / 2) by push_cast; ring,
      h4_add_int]
  rw [e, e, e]

/-- The reflection `x ↦ (-x₁, x₂)`, which fixes the corner: `G(-γ, φ) = G(γ, π - φ)`. -/
lemma G_neg (γ φ : ℝ) : G (-γ) φ = G γ (π - φ) := by
  rw [G_eq, G_eq, lamP_neg, lamM_neg]
  have e1 : h4 (-(π / 2) + -γ - φ) = h4 (-(π / 2) + γ - (π - φ)) := by
    rw [← h4_neg (-(π / 2) + γ - (π - φ)),
      show -(-(π / 2) + γ - (π - φ)) = (-(π / 2) + -γ - φ) + ((4 : ℤ) : ℝ) * (π / 2) by
        push_cast; ring, h4_add_int]
  have e2 : h4 (π / 2 - π / 5 - φ) = h4 (π / 2 + π / 5 - (π - φ)) := by
    rw [← h4_neg (π / 2 + π / 5 - (π - φ)),
      show -(π / 2 + π / 5 - (π - φ)) = π / 2 - π / 5 - φ by ring]
  have e3 : h4 (π / 2 + π / 5 - φ) = h4 (π / 2 - π / 5 - (π - φ)) := by
    rw [← h4_neg (π / 2 - π / 5 - (π - φ)),
      show -(π / 2 - π / 5 - (π - φ)) = π / 2 + π / 5 - φ by ring]
  rw [e1, e2, e3]
  ring

/-- The three special orientations of Lemma 4: `e_γ`, `n₊` or `n₋` is a face normal. -/
inductive Orient
  | e
  | p
  | m
  deriving DecidableEq

/-- The orientation angle `φ` of each special orientation. -/
def Orient.angle : Orient → ℝ → ℝ
  | .e, γ => -(π / 2) + γ
  | .p, _ => π / 2 - π / 5
  | .m, _ => π / 2 + π / 5

/-- `G_e(γ) = G(γ, -π/2 + γ)`, `G_+(γ) = G(γ, π/2 - π/5)`, `G_-(γ) = G(γ, π/2 + π/5)`. -/
def GX (X : Orient) (γ : ℝ) : ℝ := G γ (X.angle γ)

/-- **Lemma 4 (three orientations)** for squares in the pentagon: for `|γ| ≤ π/5` and every
orientation `φ`, `G(γ, φ)` is at least one of `G_e(γ)`, `G_+(γ)`, `G_-(γ)`. -/
theorem three_orientations {γ : ℝ} (hγ1 : -(π / 5) ≤ γ) (hγ2 : γ ≤ π / 5) (φ : ℝ) :
    ∃ X : Orient, GX X γ ≤ G γ φ := by
  have hpi := pi_pos
  have hlp := lamP_nonneg hγ1 hγ2
  have hlm := lamM_nonneg hγ1 hγ2
  obtain ⟨k, hk1, hk2⟩ := exists_int_window (π / 5) (π / 2) φ (by positivity)
  have hG0 : G γ φ = G γ (φ - k * (π / 2)) := by
    rw [← G_add_int γ (φ - k * (π / 2)) k]; congr 1; ring
  have h01 : π / 5 ≤ φ - k * (π / 2) := by linarith
  have h02 : φ - k * (π / 2) < 7 * π / 10 := by linarith
  generalize φ - k * (π / 2) = φ₀ at hG0 h01 h02
  have hm : G γ (π / 5) = GX .m γ := by
    simp only [GX, Orient.angle]
    rw [← G_add_int γ (π / 5) 1]; congr 1; push_cast; ring
  have hp : G γ (3 * π / 10) = GX .p γ := by
    simp only [GX, Orient.angle]; congr 1; ring
  have he : G γ (π / 2 + γ) = GX .e γ := by
    simp only [GX, Orient.angle]
    rw [← G_add_int γ (-(π / 2) + γ) 2]; congr 1; push_cast; ring
  have hm' : G γ (7 * π / 10) = GX .m γ := by
    simp only [GX, Orient.angle]; congr 1; ring
  rw [hG0]
  rcases le_or_gt φ₀ (3 * π / 10) with h1 | h1
  · -- the arc `[π/5, 3π/10]`
    have hform : ∀ ψ, π / 5 ≤ ψ → ψ ≤ 3 * π / 10 → G γ ψ = sqF ((π / 2 + γ) - ψ)
        + lamP 5 γ * sqF (3 * π / 10 - ψ) + lamM 5 γ * sqF (7 * π / 10 - ψ) := by
      intro ψ hψ1 hψ2
      have t1 : h4 (-(π / 2) + γ - ψ) = sqF ((π / 2 + γ) - ψ) := by
        rw [show -(π / 2) + γ - ψ = ((π / 2 + γ) - ψ) + ((-2 : ℤ) : ℝ) * (π / 2) by
          push_cast; ring, h4_add_int]
        exact h4_of_mem (by linarith) (by linarith)
      have t2 : h4 (π / 2 - π / 5 - ψ) = sqF (3 * π / 10 - ψ) := by
        rw [show π / 2 - π / 5 - ψ = 3 * π / 10 - ψ by ring]
        exact h4_of_mem (by linarith) (by linarith)
      have t3 : h4 (π / 2 + π / 5 - ψ) = sqF (7 * π / 10 - ψ) := by
        rw [show π / 2 + π / 5 - ψ = 7 * π / 10 - ψ by ring]
        exact h4_of_mem (by linarith) (by linarith)
      rw [G_eq, t1, t2, t3]
    have h := min3_le (a := π / 5) (b := 3 * π / 10) (φ := φ₀) (p₁ := π / 2 + γ)
      (p₂ := 3 * π / 10) (p₃ := 7 * π / 10) (by linarith) h01 h1 hlp hlm
      (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) (by linarith)
    rw [← hform _ le_rfl (by linarith), ← hform _ (by linarith) le_rfl, ← hform _ h01 h1, hm,
      hp] at h
    rcases min_choice (GX .m γ) (GX .p γ) with hc | hc
    · exact ⟨.m, by rw [hc] at h; exact h⟩
    · exact ⟨.p, by rw [hc] at h; exact h⟩
  rcases le_or_gt φ₀ (π / 2 + γ) with h2 | h2
  · -- the arc `[3π/10, π/2 + γ]`
    have hform : ∀ ψ, 3 * π / 10 ≤ ψ → ψ ≤ π / 2 + γ → G γ ψ = sqF ((π / 2 + γ) - ψ)
        + lamP 5 γ * sqF (4 * π / 5 - ψ) + lamM 5 γ * sqF (7 * π / 10 - ψ) := by
      intro ψ hψ1 hψ2
      have t1 : h4 (-(π / 2) + γ - ψ) = sqF ((π / 2 + γ) - ψ) := by
        rw [show -(π / 2) + γ - ψ = ((π / 2 + γ) - ψ) + ((-2 : ℤ) : ℝ) * (π / 2) by
          push_cast; ring, h4_add_int]
        exact h4_of_mem (by linarith) (by linarith)
      have t2 : h4 (π / 2 - π / 5 - ψ) = sqF (4 * π / 5 - ψ) := by
        rw [show π / 2 - π / 5 - ψ = (4 * π / 5 - ψ) + ((-1 : ℤ) : ℝ) * (π / 2) by
          push_cast; ring, h4_add_int]
        exact h4_of_mem (by linarith) (by linarith)
      have t3 : h4 (π / 2 + π / 5 - ψ) = sqF (7 * π / 10 - ψ) := by
        rw [show π / 2 + π / 5 - ψ = 7 * π / 10 - ψ by ring]
        exact h4_of_mem (by linarith) (by linarith)
      rw [G_eq, t1, t2, t3]
    have h := min3_le (a := 3 * π / 10) (b := π / 2 + γ) (φ := φ₀) (p₁ := π / 2 + γ)
      (p₂ := 4 * π / 5) (p₃ := 7 * π / 10) (by linarith) h1.le h2 hlp hlm
      (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) (by linarith)
    rw [← hform _ le_rfl (by linarith), ← hform _ (by linarith) le_rfl, ← hform _ h1.le h2, hp,
      he] at h
    rcases min_choice (GX .p γ) (GX .e γ) with hc | hc
    · exact ⟨.p, by rw [hc] at h; exact h⟩
    · exact ⟨.e, by rw [hc] at h; exact h⟩
  · -- the arc `[π/2 + γ, 7π/10]`
    have hform : ∀ ψ, π / 2 + γ ≤ ψ → ψ ≤ 7 * π / 10 → G γ ψ = sqF ((π + γ) - ψ)
        + lamP 5 γ * sqF (4 * π / 5 - ψ) + lamM 5 γ * sqF (7 * π / 10 - ψ) := by
      intro ψ hψ1 hψ2
      have t1 : h4 (-(π / 2) + γ - ψ) = sqF ((π + γ) - ψ) := by
        rw [show -(π / 2) + γ - ψ = ((π + γ) - ψ) + ((-3 : ℤ) : ℝ) * (π / 2) by
          push_cast; ring, h4_add_int]
        exact h4_of_mem (by linarith) (by linarith)
      have t2 : h4 (π / 2 - π / 5 - ψ) = sqF (4 * π / 5 - ψ) := by
        rw [show π / 2 - π / 5 - ψ = (4 * π / 5 - ψ) + ((-1 : ℤ) : ℝ) * (π / 2) by
          push_cast; ring, h4_add_int]
        exact h4_of_mem (by linarith) (by linarith)
      have t3 : h4 (π / 2 + π / 5 - ψ) = sqF (7 * π / 10 - ψ) := by
        rw [show π / 2 + π / 5 - ψ = 7 * π / 10 - ψ by ring]
        exact h4_of_mem (by linarith) (by linarith)
      rw [G_eq, t1, t2, t3]
    have h := min3_le (a := π / 2 + γ) (b := 7 * π / 10) (φ := φ₀) (p₁ := π + γ)
      (p₂ := 4 * π / 5) (p₃ := 7 * π / 10) (by linarith) h2.le h02.le hlp hlm
      (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) (by linarith)
    rw [← hform _ le_rfl (by linarith), ← hform _ (by linarith) le_rfl, ← hform _ h2.le h02.le,
      he, hm'] at h
    rcases min_choice (GX .e γ) (GX .m γ) with hc | hc
    · exact ⟨.e, by rw [hc] at h; exact h⟩
    · exact ⟨.m, by rw [hc] at h; exact h⟩

/-! ### Proposition 6: reduction to one variable -/

/-- The corner bound (Lemma 3) for a unit square at the vertex `a_j` of the pentagon, with depth
direction `e(π/2 + 2πj/5 + γ)`. -/
lemma square_corner {s : ℝ} {c : ℝ × ℝ} {φ : ℝ} (hK : piece 4 c φ ⊆ cont 5 s) (j : ℤ) {γ : ℝ}
    (h1 : -(π / 5) ≤ γ) (h2 : γ ≤ π / 5) :
    ∃ x ∈ piece 4 c φ, G γ (φ - 2 * π * j / 5)
      ≤ s * circR 5 * cos γ - dot (e (π / 2 + 2 * π * j / 5 + γ)) x := by
  obtain ⟨x, hx, hle⟩ := corner_bound (M := 5) (by norm_num) hK (h4_attained c φ) j (γ := γ)
    (by simp only [Nat.cast_ofNat]; rw [abs_le]; exact ⟨h1, h2⟩)
  refine ⟨x, hx, ?_⟩
  rw [dot_sub, dot_cvert] at hle
  simp only [Nat.cast_ofNat] at hle
  rw [show π / 2 + 2 * π * (j : ℝ) / 5 + γ - (π / 2 + 2 * π * (j : ℝ) / 5) = γ by ring] at hle
  exact hle

/-- **Proposition 6 (reduction to one variable)** for two unit squares in the pentagon of side
`s`: there are `δ ∈ [0, π/5]` and special orientations `X, Y` with
`G_X(δ) + G_Y(δ - π/5) ≤ s R₅ (cos δ + cos(δ - π/5))`. -/
theorem two_squares_reduction {s : ℝ} {c₁ c₂ : ℝ × ℝ} {φ₁ φ₂ : ℝ}
    (h : IsPacking (cont 5 s) (piece 4 c₁ φ₁) (piece 4 c₂ φ₂)) :
    ∃ δ ∈ Icc 0 (π / 5), ∃ X Y : Orient,
      GX X δ + GX Y (δ - π / 5) ≤ s * circR 5 * (cos δ + cos (δ - π / 5)) := by
  have hpi := pi_pos
  obtain ⟨hA, hB, hd⟩ := h
  obtain ⟨ψ, t, hAt, hBt⟩ := separation (convex_piece _ _ _) (convex_piece _ _ _)
    (isClosed_piece _ _ _) (isClosed_piece _ _ _) (interior_piece_nonempty (by norm_num) _ _)
    (interior_piece_nonempty (by norm_num) _ _) hd
  obtain ⟨j, hj1, hj2⟩ := exists_int_window (π / 2 - π / 5) (2 * π / 5) ψ (by positivity)
  obtain ⟨δ', hδ'⟩ : ∃ δ', ψ = π / 2 + 2 * π * j / 5 + δ' :=
    ⟨ψ - (π / 2 + 2 * π * j / 5), by ring⟩
  subst hδ'
  have hd1 : -(π / 5) ≤ δ' := by linarith
  have hd2 : δ' < π / 5 := by linarith
  rcases le_or_gt 0 δ' with hpos | hneg
  · -- the separating direction is `δ = δ'`; the squares sit at the vertices `a_j`, `a_{j+3}`
    obtain ⟨xB, hxB, hB'⟩ := square_corner hB j (γ := δ') hd1 hd2.le
    obtain ⟨xA, hxA, hA'⟩ := square_corner hA (j + 3) (γ := δ' - π / 5) (by linarith)
      (by linarith)
    rw [show π / 2 + 2 * π * ((j + 3 : ℤ) : ℝ) / 5 + (δ' - π / 5)
        = (π / 2 + 2 * π * j / 5 + δ') + π by push_cast; ring, e_add_pi, dot_neg_left] at hA'
    obtain ⟨X, hX⟩ := three_orientations (γ := δ') hd1 hd2.le (φ₂ - 2 * π * j / 5)
    obtain ⟨Y, hY⟩ := three_orientations (γ := δ' - π / 5) (by linarith) (by linarith)
      (φ₁ - 2 * π * ((j + 3 : ℤ) : ℝ) / 5)
    have h1 := hBt xB hxB
    have h2 := hAt xA hxA
    exact ⟨δ', ⟨hpos, hd2.le⟩, X, Y, by linarith⟩
  · -- the separating direction is `δ = -δ'`; reflect, and use the vertices `a_j`, `a_{j+2}`
    obtain ⟨xB, hxB, hB'⟩ := square_corner hB j (γ := δ') hd1 (by linarith)
    obtain ⟨xA, hxA, hA'⟩ := square_corner hA (j + 2) (γ := δ' + π / 5) (by linarith)
      (by linarith)
    rw [show π / 2 + 2 * π * ((j + 2 : ℤ) : ℝ) / 5 + (δ' + π / 5)
        = (π / 2 + 2 * π * j / 5 + δ') + π by push_cast; ring, e_add_pi, dot_neg_left] at hA'
    have hGB : G δ' (φ₂ - 2 * π * j / 5) = G (-δ') (π - (φ₂ - 2 * π * j / 5)) := by
      rw [← G_neg, neg_neg]
    have hGA : G (δ' + π / 5) (φ₁ - 2 * π * ((j + 2 : ℤ) : ℝ) / 5)
        = G (-δ' - π / 5) (π - (φ₁ - 2 * π * ((j + 2 : ℤ) : ℝ) / 5)) := by
      rw [← G_neg]; congr 1; ring
    obtain ⟨X, hX⟩ := three_orientations (γ := -δ') (by linarith) (by linarith)
      (π - (φ₂ - 2 * π * j / 5))
    obtain ⟨Y, hY⟩ := three_orientations (γ := -δ' - π / 5) (by linarith) (by linarith)
      (π - (φ₁ - 2 * π * ((j + 2 : ℤ) : ℝ) / 5))
    have h1 := hBt xB hxB
    have h2 := hAt xA hxA
    refine ⟨-δ', ⟨by linarith, by linarith⟩, X, Y, ?_⟩
    have hc1 : cos (-δ') = cos δ' := cos_neg δ'
    have hc2 : cos (-δ' - π / 5) = cos (δ' + π / 5) := by
      rw [← cos_neg]; congr 1; ring
    rw [hc1, hc2]
    linarith

/-! ### Lemma 7 (the computer-assisted step) and the lower bound -/

/-- `s* = (4 + tan 36°) tan 18°`. -/
def sStar : ℝ := (4 + tan (π / 5)) * tan (π / 10)

/-- `T_XY(δ) = G_X(δ) + G_Y(δ - π/5) - s* R₅ (cos δ + cos(δ - π/5))`. -/
def T (X Y : Orient) (δ : ℝ) : ℝ :=
  GX X δ + GX Y (δ - π / 5) - sStar * circR 5 * (cos δ + cos (δ - π / 5))

/-- **Lemma 7 of the page, stated as a hypothesis.** For every `δ ∈ [0, π/5]` and each of the nine
pairs `(X, Y)` of special orientations, `T_XY(δ) ≥ 0`. This is the inequality in one variable
that the page proves by a machine check in exact rational interval arithmetic: the certificate
`proofs/two-pieces/certificates/lemma7-4-5.json` covers `[0, π/5]` by 94 closed intervals with
rational end points, on each of which `T_XY > 0` (for all nine pairs, or for one named pair), or
`T_XY` vanishes at an end point and has a derivative of the right sign, the values at `0` and `π/5`
being computed exactly. It is checked by two independent checkers, and for the closed forms of
Section 6 by z3. It is proved, by a different exact method, in `SquaresLemma7.lean`
(`lemma7_holds`); this file uses it only as a hypothesis. -/
def Lemma7 : Prop := ∀ δ ∈ Icc (0 : ℝ) (π / 5), ∀ X Y : Orient, 0 ≤ T X Y δ

/-- **Lower bound of Theorem 1, from Lemma 7.** -/
theorem two_squares_lower (h7 : Lemma7) {s : ℝ} {c₁ c₂ : ℝ × ℝ} {φ₁ φ₂ : ℝ}
    (h : IsPacking (cont 5 s) (piece 4 c₁ φ₁) (piece 4 c₂ φ₂)) : sStar ≤ s := by
  obtain ⟨δ, hδ, X, Y, hXY⟩ := two_squares_reduction h
  have hT := h7 δ hδ X Y
  simp only [T] at hT
  have hR : 0 < circR 5 := circR_pos (by norm_num)
  have hpi := pi_pos
  have hc1 : 0 < cos δ := cos_pos_of_mem_Ioo ⟨by linarith [hδ.1], by linarith [hδ.2]⟩
  have hc2 : 0 < cos (δ - π / 5) := cos_pos_of_mem_Ioo ⟨by linarith [hδ.1], by linarith [hδ.2]⟩
  have hpos : 0 < circR 5 * (cos δ + cos (δ - π / 5)) := by positivity
  by_contra hlt
  have hlt' := mul_lt_mul_of_pos_right (not_le.mp hlt) hpos
  linarith

/-! ### The upper bound: the domino -/

lemma tan_pi_div_ten : tan (π / 10) = sin (π / 5) / (1 + cos (π / 5)) := by
  have hc := cos_pi_div_ten_pos
  rw [one_add_cos_pi_div_five, show π / 5 = 2 * (π / 10) by ring, sin_two_mul, tan_eq_sin_div_cos,
    div_eq_div_iff hc.ne' (mul_pos two_pos (pow_pos hc 2)).ne']
  ring

lemma inr_five_eq' : inr 5 = cos (π / 5) / (2 * sin (π / 5)) := by
  rw [inr]; simp only [Nat.cast_ofNat]

/-- `s* r₅ = (4 cos 36° + sin 36°) / (2 (1 + cos 36°))`. -/
lemma sStar_mul_inr :
    sStar * inr 5 = (4 * cos (π / 5) + sin (π / 5)) / (2 * (1 + cos (π / 5))) := by
  have hc := cos_pi_div_five_pos
  have hs := sin_pi_div_five_pos
  rw [sStar, tan_pi_div_ten, tan_eq_sin_div_cos, inr_five_eq']
  field_simp

/-- The closed form `s* = 4 tan 18° + √5 - 2` of the page. -/
lemma sStar_eq : sStar = 4 * tan (π / 10) + √5 - 2 := by
  have hc := cos_pi_div_five_pos
  have hs := sin_pi_div_five_pos
  have h5 : cos (π / 5) = (1 + √5) / 4 := cos_pi_div_five
  have hsq : sin (π / 5) ^ 2 = 1 - cos (π / 5) ^ 2 := by rw [← sin_sq_add_cos_sq (π / 5)]; ring
  have h55 : √5 * √5 = 5 := Real.mul_self_sqrt (by norm_num)
  rw [sStar, add_mul, tan_pi_div_ten, tan_eq_sin_div_cos]
  have key : sin (π / 5) / cos (π / 5) * (sin (π / 5) / (1 + cos (π / 5))) = √5 - 2 := by
    rw [div_mul_div_comm, div_eq_iff (mul_pos hc (by linarith)).ne', ← pow_two, hsq, h5]
    linear_combination (-(√5 + 5) / 16) * h55
  rw [key]
  ring

lemma pentagon_consts : (0.8 : ℝ) < cos (π / 5) ∧ cos (π / 5) < 0.81 := by
  rw [cos_pi_div_five]
  have h5 : (2.2 : ℝ) < √5 := by rw [Real.lt_sqrt (by norm_num)]; norm_num
  have h5' : √5 < (2.24 : ℝ) := by rw [Real.sqrt_lt' (by norm_num)]; norm_num
  constructor <;> linarith

lemma sin_pi_div_ten_eq : sin (π / 10) = 2 * cos (π / 5) ^ 2 - 1 := by
  rw [← cos_pi_div_two_sub, show π / 2 - π / 10 = 2 * (π / 5) by ring, cos_two_mul]

/-- The rectangle `[-½, ½] × [-s r₅, -s r₅ + 2]` lies in the pentagon of side `s ≥ s*`. -/
lemma rect_sub_cont {s : ℝ} (hs : sStar ≤ s) {x : ℝ × ℝ} (h1 : |x.1| ≤ 1 / 2)
    (h2 : -(s * inr 5) ≤ x.2) (h3 : x.2 ≤ -(s * inr 5) + 2) : x ∈ cont 5 s := by
  have hpi := pi_pos
  have hc := cos_pi_div_five_pos
  have hs5 := sin_pi_div_five_pos
  have hr : 0 < inr 5 := inr_pos (by norm_num)
  have hsr : sStar * inr 5 ≤ s * inr 5 := mul_le_mul_of_nonneg_right hs hr.le
  rw [sStar_mul_inr] at hsr
  obtain ⟨hc1, hc2⟩ := pentagon_consts
  obtain ⟨hx1, hx2⟩ := abs_le.mp h1
  have hc10 : 0 ≤ cos (π / 10) := cos_pi_div_ten_pos.le
  have hc10' : cos (π / 10) ≤ 1 := cos_le_one _
  have hs10 : 0 ≤ sin (π / 10) := sin_nonneg_of_nonneg_of_le_pi (by positivity) (by linarith)
  have hs10e := sin_pi_div_ten_eq
  -- `s r₅ (1 + cos 36°) ≥ 2 cos 36° + sin 36° / 2`
  have hA : 2 * cos (π / 5) + sin (π / 5) / 2 ≤ s * inr 5 * (1 + cos (π / 5)) := by
    have h := mul_le_mul_of_nonneg_right hsr (by linarith : (0 : ℝ) ≤ 1 + cos (π / 5))
    rw [div_mul_eq_mul_div, div_le_iff₀ (by positivity)] at h
    nlinarith
  -- `s r₅ ≥ 2 cos 36° / (1 + cos 36°) > 0.88`
  have hB : 0.88 ≤ s * inr 5 := by
    have h4 : 4 * cos (π / 5) / (2 * (1 + cos (π / 5))) ≤ s * inr 5 := by
      refine le_trans ?_ hsr
      apply div_le_div_of_nonneg_right _ (by positivity)
      linarith
    rw [div_le_iff₀ (by positivity)] at h4
    nlinarith
  intro k
  rw [sub_zero]
  obtain ⟨m, hm⟩ := k
  have key : ∀ m : ℕ, m < 5 → dot (e (π / 2 + π / 5 + 2 * π * (m : ℝ) / 5)) x ≤ s * inr 5 := by
    intro m hm
    interval_cases m
    · rw [show π / 2 + π / 5 + 2 * π * ((0 : ℕ) : ℝ) / 5 = π / 5 + π / 2 by push_cast; ring]
      simp only [dot, e, cos_add_pi_div_two, sin_add_pi_div_two]
      nlinarith
    · rw [show π / 2 + π / 5 + 2 * π * ((1 : ℕ) : ℝ) / 5 = π / 10 + π by push_cast; ring]
      simp only [dot, e, cos_add_pi, sin_add_pi]
      nlinarith
    · rw [show π / 2 + π / 5 + 2 * π * ((2 : ℕ) : ℝ) / 5 = π / 2 + π by push_cast; ring]
      simp only [dot, e, cos_add_pi, sin_add_pi, cos_pi_div_two, sin_pi_div_two]
      nlinarith
    · rw [show π / 2 + π / 5 + 2 * π * ((3 : ℕ) : ℝ) / 5 = -(π / 10) + (1 : ℕ) * (2 * π) by
        push_cast; ring]
      simp only [dot, e, cos_add_nat_mul_two_pi, sin_add_nat_mul_two_pi, cos_neg, sin_neg]
      nlinarith
    · rw [show π / 2 + π / 5 + 2 * π * ((4 : ℕ) : ℝ) / 5 = (π / 2 - π / 5) + (1 : ℕ) * (2 * π) by
        push_cast; ring]
      simp only [dot, e, cos_add_nat_mul_two_pi, sin_add_nat_mul_two_pi, cos_pi_div_two_sub,
        sin_pi_div_two_sub]
      nlinarith
  have h := key m hm
  show dot (e (π / 2 + π / ((5 : ℕ) : ℝ) + 2 * π * ((m : ℕ) : ℝ) / ((5 : ℕ) : ℝ))) x ≤ s * inr 5
  simp only [Nat.cast_ofNat]
  exact h

lemma piece4_zero_bounds {c x : ℝ × ℝ} (hx : x ∈ piece 4 c 0) :
    |x.1 - c.1| ≤ 1 / 2 ∧ |x.2 - c.2| ≤ 1 / 2 := by
  have h0 := regPoly_int (N := 4) (by norm_num) hx 0
  have h1 := regPoly_int (N := 4) (by norm_num) hx 1
  have h2 := regPoly_int (N := 4) (by norm_num) hx 2
  have h3 := regPoly_int (N := 4) (by norm_num) hx 3
  rw [inr_four] at h0 h1 h2 h3
  rw [show (0 : ℝ) + 2 * π * ((0 : ℤ) : ℝ) / ((4 : ℕ) : ℝ) = 0 by push_cast; ring] at h0
  rw [show (0 : ℝ) + 2 * π * ((1 : ℤ) : ℝ) / ((4 : ℕ) : ℝ) = π / 2 by push_cast; ring] at h1
  rw [show (0 : ℝ) + 2 * π * ((2 : ℤ) : ℝ) / ((4 : ℕ) : ℝ) = π by push_cast; ring] at h2
  rw [show (0 : ℝ) + 2 * π * ((3 : ℤ) : ℝ) / ((4 : ℕ) : ℝ) = π / 2 + π by push_cast; ring,
    e_add_pi, dot_neg_left] at h3
  simp only [dot, e, cos_zero, sin_zero, cos_pi_div_two, sin_pi_div_two, cos_pi, sin_pi,
    Prod.fst_sub, Prod.snd_sub] at h0 h1 h2 h3
  constructor <;> rw [abs_le] <;> constructor <;> linarith

/-- The lower square of the domino: `[-½, ½] × [-s r₅, -s r₅ + 1]`, standing on the base. -/
def domLo (s : ℝ) : Set (ℝ × ℝ) := piece 4 (0, -(s * inr 5) + 1 / 2) 0

/-- The upper square of the domino: `[-½, ½] × [-s r₅ + 1, -s r₅ + 2]`. -/
def domHi (s : ℝ) : Set (ℝ × ℝ) := piece 4 (0, -(s * inr 5) + 3 / 2) 0

/-- **Upper bound of Theorem 1 (Section 3 of the page).** For `s ≥ s*` the domino is a packing of
two unit squares in the pentagon of side `s`. -/
theorem domino_packing {s : ℝ} (hs : sStar ≤ s) : IsPacking (cont 5 s) (domLo s) (domHi s) := by
  refine ⟨?_, ?_, ?_⟩
  · intro x hx
    obtain ⟨h1, h2⟩ := piece4_zero_bounds hx
    simp only [sub_zero] at h1 h2
    obtain ⟨h3, h4⟩ := abs_le.mp h2
    exact rect_sub_cont hs h1 (by linarith) (by linarith)
  · intro x hx
    obtain ⟨h1, h2⟩ := piece4_zero_bounds hx
    simp only [sub_zero] at h1 h2
    obtain ⟨h3, h4⟩ := abs_le.mp h2
    exact rect_sub_cont hs h1 (by linarith) (by linarith)
  · refine disjoint_interior_of_sep (u := ((0 : ℝ), (1 : ℝ))) (by simp)
      (t := -(s * inr 5) + 1) ?_ ?_
    · intro x hx
      obtain ⟨-, h2⟩ := piece4_zero_bounds hx
      obtain ⟨h3, h4⟩ := abs_le.mp h2
      simp only [dot]
      linarith
    · intro x hx
      obtain ⟨-, h2⟩ := piece4_zero_bounds hx
      obtain ⟨h3, h4⟩ := abs_le.mp h2
      simp only [dot]
      linarith

/-- **Theorem 1 (4/5/2), assuming Lemma 7.** Two unit squares with disjoint interiors fit in the
regular pentagon of side `s` if and only if `s ≥ s* = (4 + tan 36°) tan 18°`. The direction
`s ≥ s* → packing` does not use `Lemma7`. -/
theorem two_squares_in_pentagon (h7 : Lemma7) (s : ℝ) :
    (∃ (c₁ : ℝ × ℝ) (φ₁ : ℝ) (c₂ : ℝ × ℝ) (φ₂ : ℝ),
      IsPacking (cont 5 s) (piece 4 c₁ φ₁) (piece 4 c₂ φ₂)) ↔ sStar ≤ s := by
  constructor
  · rintro ⟨c₁, φ₁, c₂, φ₂, h⟩
    exact two_squares_lower h7 h
  · intro hs
    exact ⟨_, _, _, _, domino_packing hs⟩

end PolyPack.TwoPieces
