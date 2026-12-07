import PolyPackProofs.TwoPieces.Basic

/-!
# Two regular pentagons in a regular hexagon (5/6/2)

The page "Two regular pentagons in a regular hexagon" (`docs/proofs/two-pieces-5-6.md`) proves:

**Theorem 1.** Two regular pentagons of side 1 with disjoint interiors fit in a regular hexagon of
side `s` if and only if `s ≥ r₅ + R₅ = ½ cot 18°`.

This file proves Theorem 1 completely: `two_pentagons_in_hexagon`. The pieces and the container
are the half-plane descriptions of `Basic.lean`: `piece 5 c φ` is any regular pentagon of side 1
(centre `c`, orientation `φ`), and `cont 6 s` is the regular hexagon of side `s` centred at the
origin.

* Lower bound (Section 4 of the page): a line separates the pentagons (`separation`); each
  pentagon is at least `r₅ + R₅` wide in every direction (`pentagon_width`, Lemma 2); the hexagon
  of side `s` is at most `2s` wide (`hex_dot_le`, Lemma 3).
* Upper bound: the pentagon standing on `[-½, ½] × {0}` and its image under `x ↦ -x` lie in the
  hexagon of side `r₅ + R₅` (`pentUp_sub`, `pentDown_sub`) and are separated by the line `y = 0`.
-/

noncomputable section

open Real Set

namespace PolyPack.TwoPieces

lemma cos_pi_div_ten_pos : 0 < cos (π / 10) :=
  cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩

lemma cos_pi_div_five_pos : 0 < cos (π / 5) :=
  cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩

lemma sin_pi_div_five_pos : 0 < sin (π / 5) :=
  sin_pos_of_pos_of_lt_pi (by linarith [pi_pos]) (by linarith [pi_pos])

lemma cos_add_add_cos_sub (x y : ℝ) : cos (x + y) + cos (x - y) = 2 * cos x * cos y := by
  rw [cos_add, cos_sub]; ring

lemma inr_five_eq : inr 5 = circR 5 * cos (π / 5) := by
  rw [← circR_mul_cos 5 (by norm_num)]; simp only [Nat.cast_ofNat]

lemma inr_six : inr 6 = cos (π / 6) := by
  rw [inr]; simp only [Nat.cast_ofNat, sin_pi_div_six]; ring

lemma one_add_cos_pi_div_five : 1 + cos (π / 5) = 2 * cos (π / 10) ^ 2 := by
  have h := cos_sq (π / 10)
  rw [show 2 * (π / 10) = π / 5 by ring] at h
  linarith

/-- The optimal side `r₅ + R₅` equals `½ cot 18°`. -/
theorem inr_five_add_circR_five : inr 5 + circR 5 = cos (π / 10) / (2 * sin (π / 10)) := by
  have hs : sin (π / 5) = 2 * sin (π / 10) * cos (π / 10) := by
    rw [show π / 5 = 2 * (π / 10) by ring, sin_two_mul]
  have hs10 : 0 < sin (π / 10) := sin_pos_of_pos_of_lt_pi (by linarith [pi_pos])
    (by linarith [pi_pos])
  have hc10 := cos_pi_div_ten_pos
  calc inr 5 + circR 5 = circR 5 * (2 * cos (π / 10) ^ 2) := by
        rw [inr_five_eq, ← one_add_cos_pi_div_five]; ring
    _ = cos (π / 10) / (2 * sin (π / 10)) := by
        rw [circR]
        simp only [Nat.cast_ofNat]
        rw [hs, div_mul_eq_mul_div, one_mul,
          div_eq_div_iff (mul_pos two_pos (mul_pos (mul_pos two_pos hs10) hc10)).ne'
            (mul_pos two_pos hs10).ne']
        ring

/-! ### Lemma 2: the width of a regular pentagon -/

/-- **Lemma 2.** In every direction `e ψ`, a regular pentagon of side 1 has two points whose
projections differ by at least `r₅ + R₅` (two of its vertices). -/
theorem pentagon_width (c : ℝ × ℝ) (φ ψ : ℝ) :
    ∃ p ∈ piece 5 c φ, ∃ q ∈ piece 5 c φ, inr 5 + circR 5 ≤ dot (e ψ) p - dot (e ψ) q := by
  have hp : (0 : ℝ) < 2 * π / 5 := by positivity
  obtain ⟨k, hk1, hk2⟩ := exists_int_window φ (2 * π / 5) ψ hp
  have hR : 0 < circR 5 := circR_pos (by norm_num)
  have hrR := inr_five_eq
  have hc10 := one_add_cos_pi_div_five
  have hcos10 := cos_pi_div_ten_pos
  have hv : ∀ m : ℤ, dot (e ψ) (pvert 5 c φ m)
      = dot (e ψ) c + circR 5 * cos (ψ - (φ + π / 5 + 2 * π * m / 5)) := by
    intro m
    have h := dot_pvert 5 c φ ψ m
    rw [dot_sub] at h
    simp only [Nat.cast_ofNat] at h
    linarith
  have hk1' : φ + 2 * π * k / 5 ≤ ψ := by
    have : (k : ℝ) * (2 * π / 5) = 2 * π * k / 5 := by ring
    linarith
  have hk2' : ψ < φ + 2 * π * k / 5 + 2 * π / 5 := by
    have : (k : ℝ) * (2 * π / 5) = 2 * π * k / 5 := by ring
    linarith
  refine ⟨pvert 5 c φ k, pvert_mem (by norm_num) c φ k, ?_⟩
  set θ := ψ - (φ + π / 5 + 2 * π * k / 5) with hθ
  have hθ1 : -(π / 5) ≤ θ := by rw [hθ]; linarith
  have hθ2 : θ < π / 5 := by rw [hθ]; linarith
  rcases le_or_gt 0 θ with hθ0 | hθ0
  · refine ⟨pvert 5 c φ (k + 3), pvert_mem (by norm_num) c φ (k + 3), ?_⟩
    have ha : ψ - (φ + π / 5 + 2 * π * ((k + 3 : ℤ) : ℝ) / 5) = (θ - π / 5) - π := by
      rw [hθ]; push_cast; ring
    have hsum : cos θ + cos (θ - π / 5) = 2 * cos (θ - π / 10) * cos (π / 10) := by
      have h := cos_add_add_cos_sub (θ - π / 10) (π / 10)
      rw [show θ - π / 10 + π / 10 = θ by ring, show θ - π / 10 - π / 10 = θ - π / 5 by ring] at h
      exact h
    have hmono : cos (π / 10) ≤ cos (θ - π / 10) := by
      rw [← cos_abs (θ - π / 10)]
      apply cos_le_cos_of_nonneg_of_le_pi (abs_nonneg _) (by linarith [pi_pos])
      rw [abs_le]; constructor <;> linarith
    have h1 : 2 * cos (π / 10) ^ 2 ≤ 2 * cos (θ - π / 10) * cos (π / 10) := by
      nlinarith [mul_le_mul_of_nonneg_right hmono hcos10.le]
    rw [hv k, hv (k + 3), ha, cos_sub_pi]
    calc inr 5 + circR 5 = circR 5 * (1 + cos (π / 5)) := by rw [hrR]; ring
      _ = circR 5 * (2 * cos (π / 10) ^ 2) := by rw [hc10]
      _ ≤ circR 5 * (2 * cos (θ - π / 10) * cos (π / 10)) := mul_le_mul_of_nonneg_left h1 hR.le
      _ = circR 5 * (cos θ + cos (θ - π / 5)) := by rw [hsum]
      _ = _ := by ring
  · refine ⟨pvert 5 c φ (k + 2), pvert_mem (by norm_num) c φ (k + 2), ?_⟩
    have ha : ψ - (φ + π / 5 + 2 * π * ((k + 2 : ℤ) : ℝ) / 5) = (θ + π / 5) - π := by
      rw [hθ]; push_cast; ring
    have hsum : cos θ + cos (θ + π / 5) = 2 * cos (θ + π / 10) * cos (π / 10) := by
      have h := cos_add_add_cos_sub (θ + π / 10) (π / 10)
      rw [show θ + π / 10 + π / 10 = θ + π / 5 by ring, show θ + π / 10 - π / 10 = θ by ring] at h
      linarith
    have hmono : cos (π / 10) ≤ cos (θ + π / 10) := by
      rw [← cos_abs (θ + π / 10)]
      apply cos_le_cos_of_nonneg_of_le_pi (abs_nonneg _) (by linarith [pi_pos])
      rw [abs_le]; constructor <;> linarith
    have h1 : 2 * cos (π / 10) ^ 2 ≤ 2 * cos (θ + π / 10) * cos (π / 10) := by
      nlinarith [mul_le_mul_of_nonneg_right hmono hcos10.le]
    rw [hv k, hv (k + 2), ha, cos_sub_pi]
    calc inr 5 + circR 5 = circR 5 * (1 + cos (π / 5)) := by rw [hrR]; ring
      _ = circR 5 * (2 * cos (π / 10) ^ 2) := by rw [hc10]
      _ ≤ circR 5 * (2 * cos (θ + π / 10) * cos (π / 10)) := mul_le_mul_of_nonneg_left h1 hR.le
      _ = circR 5 * (cos θ + cos (θ + π / 5)) := by rw [hsum]
      _ = _ := by ring

/-! ### Lemma 3: the width of the hexagon -/

/-- **Lemma 3.** Over the hexagon of side `s`, `e ψ ⬝ x ≤ s c` with `0 < c ≤ 1`; hence the
hexagon is at most `2s` wide in every direction. -/
lemma hex_dot_le {s : ℝ} {x : ℝ × ℝ} (hx : x ∈ cont 6 s) (ψ : ℝ) :
    ∃ c, 0 < c ∧ c ≤ 1 ∧ dot (e ψ) x ≤ s * c := by
  obtain ⟨θ, hθ, h⟩ := regPoly_dot_le' (N := 6) (by norm_num) hx ψ
  rw [sub_zero, inr_six] at h
  simp only [Nat.cast_ofNat] at hθ h
  have hc6 : 0 < cos (π / 6) := cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩
  have hθ' := abs_le.mp hθ
  refine ⟨cos θ, cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩,
    cos_le_one θ, ?_⟩
  have h2 : cos (π / 6) * dot (e ψ) x ≤ cos (π / 6) * (s * cos θ) := h.trans_eq (by ring)
  exact le_of_mul_le_mul_left h2 hc6

/-! ### Proof of the lower bound -/

/-- **Lower bound of Theorem 1.** -/
theorem two_pentagons_lower {s : ℝ} {c₁ c₂ : ℝ × ℝ} {φ₁ φ₂ : ℝ}
    (h : IsPacking (cont 6 s) (piece 5 c₁ φ₁) (piece 5 c₂ φ₂)) : inr 5 + circR 5 ≤ s := by
  obtain ⟨hA, hB, hd⟩ := h
  obtain ⟨ψ, t, hAt, hBt⟩ := separation (convex_piece _ _ _) (convex_piece _ _ _)
    (isClosed_piece _ _ _) (isClosed_piece _ _ _) (interior_piece_nonempty (by norm_num) _ _)
    (interior_piece_nonempty (by norm_num) _ _) hd
  obtain ⟨pA, hpA, qA, hqA, hwA⟩ := pentagon_width c₁ φ₁ ψ
  obtain ⟨pB, hpB, qB, hqB, hwB⟩ := pentagon_width c₂ φ₂ ψ
  have h1 := hAt pA hpA
  have h2 := hBt qB hqB
  obtain ⟨k1, hk1, hk1', h3⟩ := hex_dot_le (hB hpB) ψ
  obtain ⟨k2, hk2, hk2', h4⟩ := hex_dot_le (hA hqA) (ψ + π)
  rw [e_add_pi, dot_neg_left] at h4
  have hw : 0 < inr 5 + circR 5 := add_pos (inr_pos (by norm_num)) (circR_pos (by norm_num))
  have hsum : 2 * (inr 5 + circR 5) ≤ s * k1 + s * k2 := by linarith
  by_contra hlt
  have hlt' := not_le.mp hlt
  rcases le_or_gt 0 s with hs | hs
  · nlinarith [mul_le_mul_of_nonneg_left hk1' hs, mul_le_mul_of_nonneg_left hk2' hs]
  · nlinarith [mul_neg_of_neg_of_pos hs hk1, mul_neg_of_neg_of_pos hs hk2]

/-! ### The packing at `s = r₅ + R₅` -/

/-- The pentagon of side 1 standing on the segment `[-½, ½] × {0}`, pointing up. -/
def pentUp : Set (ℝ × ℝ) := piece 5 (0, inr 5) (-(π / 2))

/-- Its image under `x ↦ -x`. -/
def pentDown : Set (ℝ × ℝ) := piece 5 (0, -inr 5) (π / 2)

lemma pentUp_dot {x : ℝ × ℝ} (hx : x ∈ pentUp) (j : ℤ) {ψ : ℝ}
    (h1 : -(π / 2) + 2 * π * j / 5 ≤ ψ) (h2 : ψ ≤ -(π / 2) + 2 * π * j / 5 + 2 * π / 5) :
    dot (e ψ) x ≤ circR 5 * cos (ψ - (-(π / 2) + 2 * π * j / 5) - π / 5) + inr 5 * sin ψ := by
  have h := regPoly_dot_le (N := 5) (by norm_num) hx j (ψ := ψ)
    (by simp only [Nat.cast_ofNat]; exact h1) (by simp only [Nat.cast_ofNat]; exact h2)
  simp only [Nat.cast_ofNat] at h
  have hd : dot (e ψ) (x - (0, inr 5)) = dot (e ψ) x - inr 5 * sin ψ := by
    rw [dot_sub]; simp only [dot, e]; ring
  rw [hd] at h
  have hc5 := cos_pi_div_five_pos
  have key : cos (π / 5) * (dot (e ψ) x - inr 5 * sin ψ)
      ≤ cos (π / 5) * (circR 5 * cos (ψ - (-(π / 2) + 2 * π * j / 5) - π / 5)) := by
    calc _ ≤ _ := h
      _ = _ := by rw [inr_five_eq]; ring
  have := le_of_mul_le_mul_left key hc5
  linarith

lemma circR_five_le : circR 5 ≤ (inr 5 + circR 5) * cos (π / 6) := by
  have hR : 0 < circR 5 := circR_pos (by norm_num)
  have h5 : (2.2 : ℝ) < √5 := by rw [Real.lt_sqrt (by norm_num)]; norm_num
  have h3 : (1.7 : ℝ) < √3 := by rw [Real.lt_sqrt (by norm_num)]; norm_num
  rw [inr_five_eq, cos_pi_div_five, cos_pi_div_six]
  have : 1 ≤ ((1 + √5) / 4 + 1) * (√3 / 2) := by nlinarith
  nlinarith

lemma sin_nonpos_of_mem {ψ : ℝ} (h1 : π ≤ ψ) (h2 : ψ ≤ 2 * π) : sin ψ ≤ 0 := by
  have : 0 ≤ sin (ψ - π) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  rw [sin_sub_pi] at this
  linarith

/-- The upright pentagon lies in the hexagon of side `r₅ + R₅`. -/
theorem pentUp_sub : pentUp ⊆ cont 6 (inr 5 + circR 5) := by
  intro x hx k
  obtain ⟨m, hm⟩ := k
  have hR : 0 < circR 5 := circR_pos (by norm_num)
  have hr : 0 < inr 5 := inr_pos (by norm_num)
  have hle := circR_five_le
  have key : ∀ m : ℕ, m < 6 →
      dot (e (π / 2 + π / 6 + 2 * π * (m : ℝ) / 6)) x ≤ (inr 5 + circR 5) * cos (π / 6) := by
    intro m hm
    interval_cases m
    · -- the direction `e(120°)`: tight
      have ha : π / 2 + π / 6 + 2 * π * ((0 : ℕ) : ℝ) / 6 = 2 * π / 3 := by push_cast; ring
      rw [ha]
      have h := pentUp_dot hx 2 (ψ := 2 * π / 3) (by push_cast; linarith [pi_pos])
        (by push_cast; linarith [pi_pos])
      have hs : sin (2 * π / 3) = cos (π / 6) := by
        rw [show 2 * π / 3 = π / 6 + π / 2 by ring, sin_add_pi_div_two]
      have hb : 2 * π / 3 - (-(π / 2) + 2 * π * ((2 : ℤ) : ℝ) / 5) - π / 5 = π / 6 := by
        push_cast; ring
      rw [hb, hs] at h
      linarith
    · -- `e(180°)`
      have ha : π / 2 + π / 6 + 2 * π * ((1 : ℕ) : ℝ) / 6 = π := by push_cast; ring
      rw [ha]
      have h := pentUp_dot hx 3 (ψ := π) (by push_cast; linarith [pi_pos])
        (by push_cast; linarith [pi_pos])
      have hc := cos_le_one (π - (-(π / 2) + 2 * π * ((3 : ℤ) : ℝ) / 5) - π / 5)
      rw [sin_pi] at h
      nlinarith
    · -- `e(240°)`
      have ha : π / 2 + π / 6 + 2 * π * ((2 : ℕ) : ℝ) / 6 = 4 * π / 3 := by push_cast; ring
      rw [ha]
      have h := pentUp_dot hx 4 (ψ := 4 * π / 3) (by push_cast; linarith [pi_pos])
        (by push_cast; linarith [pi_pos])
      have hc := cos_le_one (4 * π / 3 - (-(π / 2) + 2 * π * ((4 : ℤ) : ℝ) / 5) - π / 5)
      have hs := sin_nonpos_of_mem (ψ := 4 * π / 3) (by linarith [pi_pos]) (by linarith [pi_pos])
      nlinarith
    · -- `e(300°)`
      have ha : π / 2 + π / 6 + 2 * π * ((3 : ℕ) : ℝ) / 6 = 5 * π / 3 := by push_cast; ring
      rw [ha]
      have h := pentUp_dot hx 5 (ψ := 5 * π / 3) (by push_cast; linarith [pi_pos])
        (by push_cast; linarith [pi_pos])
      have hc := cos_le_one (5 * π / 3 - (-(π / 2) + 2 * π * ((5 : ℤ) : ℝ) / 5) - π / 5)
      have hs := sin_nonpos_of_mem (ψ := 5 * π / 3) (by linarith [pi_pos]) (by linarith [pi_pos])
      nlinarith
    · -- `e(360°)`
      have ha : π / 2 + π / 6 + 2 * π * ((4 : ℕ) : ℝ) / 6 = 2 * π := by push_cast; ring
      rw [ha]
      have h := pentUp_dot hx 6 (ψ := 2 * π) (by push_cast; linarith [pi_pos])
        (by push_cast; linarith [pi_pos])
      have hc := cos_le_one (2 * π - (-(π / 2) + 2 * π * ((6 : ℤ) : ℝ) / 5) - π / 5)
      rw [sin_two_pi] at h
      nlinarith
    · -- the direction `e(60°)`: tight
      have ha : π / 2 + π / 6 + 2 * π * ((5 : ℕ) : ℝ) / 6 = 7 * π / 3 := by push_cast; ring
      rw [ha]
      have h := pentUp_dot hx 7 (ψ := 7 * π / 3) (by push_cast; linarith [pi_pos])
        (by push_cast; linarith [pi_pos])
      have hs : sin (7 * π / 3) = cos (π / 6) := by
        rw [show 7 * π / 3 = (π / 2 - π / 6) + (1 : ℕ) * (2 * π) by push_cast; ring,
          sin_add_nat_mul_two_pi, sin_pi_div_two_sub]
      have hb : 7 * π / 3 - (-(π / 2) + 2 * π * ((7 : ℤ) : ℝ) / 5) - π / 5 = -(π / 6) := by
        push_cast; ring
      rw [hb, hs, cos_neg] at h
      linarith
  have h := key m hm
  show dot (e (π / 2 + π / ((6 : ℕ) : ℝ) + 2 * π * ((m : ℕ) : ℝ) / ((6 : ℕ) : ℝ))) (x - 0)
    ≤ (inr 5 + circR 5) * inr 6
  rw [sub_zero, inr_six]
  simp only [Nat.cast_ofNat]
  exact h

/-- The downward pentagon lies in the hexagon of side `r₅ + R₅`. -/
theorem pentDown_sub : pentDown ⊆ cont 6 (inr 5 + circR 5) := by
  intro x hx
  have h1 : -x ∈ regPoly 5 (-((0 : ℝ), -inr 5)) (π / 2 + π) (inr 5) := neg_mem_regPoly hx
  have h2 : -x ∈ pentUp := by
    have h3 := regPoly_rotate (N := 5) (by norm_num) h1 (-5)
    have e1 : π / 2 + π + 2 * π * ((-5 : ℤ) : ℝ) / ((5 : ℕ) : ℝ) = -(π / 2) := by push_cast; ring
    have e2 : -((0 : ℝ), -inr 5) = ((0 : ℝ), inr 5) := by simp
    rw [e1, e2] at h3
    exact h3
  have h4 : -x ∈ regPoly 6 0 (π / 2 + π / 6) ((inr 5 + circR 5) * inr 6) := by
    have := pentUp_sub h2
    simpa [cont] using this
  have h5 := neg_mem_regPoly h4
  have h6 := regPoly_rotate (N := 6) (by norm_num) h5 (-3)
  have e3 : π / 2 + π / 6 + π + 2 * π * ((-3 : ℤ) : ℝ) / ((6 : ℕ) : ℝ) = π / 2 + π / 6 := by
    push_cast; ring
  rw [e3, neg_neg, neg_zero] at h6
  show x ∈ regPoly 6 0 (π / 2 + π / ((6 : ℕ) : ℝ)) ((inr 5 + circR 5) * inr 6)
  simpa using h6

lemma pentUp_snd {x : ℝ × ℝ} (hx : x ∈ pentUp) : 0 ≤ x.2 := by
  have h := regPoly_int (N := 5) (by norm_num) hx 0
  rw [show -(π / 2) + 2 * π * ((0 : ℤ) : ℝ) / ((5 : ℕ) : ℝ) = -(π / 2) by push_cast; ring] at h
  simp only [dot, e, cos_neg, sin_neg, cos_pi_div_two, sin_pi_div_two, Prod.fst_sub,
    Prod.snd_sub] at h
  linarith

lemma pentDown_snd {x : ℝ × ℝ} (hx : x ∈ pentDown) : x.2 ≤ 0 := by
  have h := regPoly_int (N := 5) (by norm_num) hx 0
  rw [show π / 2 + 2 * π * ((0 : ℤ) : ℝ) / ((5 : ℕ) : ℝ) = π / 2 by push_cast; ring] at h
  simp only [dot, e, cos_pi_div_two, sin_pi_div_two, Prod.fst_sub, Prod.snd_sub] at h
  linarith

/-- **Upper bound of Theorem 1.** The two pentagons face to face form a packing in the hexagon of
side `r₅ + R₅`. -/
theorem pentagons_packing : IsPacking (cont 6 (inr 5 + circR 5)) pentDown pentUp := by
  refine ⟨pentDown_sub, pentUp_sub, ?_⟩
  refine disjoint_interior_of_sep (u := ((0 : ℝ), (1 : ℝ))) (by simp) (t := 0) ?_ ?_
  · intro x hx; have := pentDown_snd hx; simp only [dot]; linarith
  · intro x hx; have := pentUp_snd hx; simp only [dot]; linarith

/-- **Theorem 1 (5/6/2).** Two regular pentagons of side 1 with disjoint interiors fit in the
regular hexagon of side `s` if and only if `s ≥ r₅ + R₅ = ½ cot 18° = 1.5388…`. -/
theorem two_pentagons_in_hexagon (s : ℝ) :
    (∃ (c₁ : ℝ × ℝ) (φ₁ : ℝ) (c₂ : ℝ × ℝ) (φ₂ : ℝ),
      IsPacking (cont 6 s) (piece 5 c₁ φ₁) (piece 5 c₂ φ₂)) ↔ inr 5 + circR 5 ≤ s := by
  constructor
  · rintro ⟨c₁, φ₁, c₂, φ₂, h⟩
    exact two_pentagons_lower h
  · intro hs
    obtain ⟨h1, h2, h3⟩ := pentagons_packing
    exact ⟨_, _, _, _, h1.trans (cont_mono (by norm_num) hs),
      h2.trans (cont_mono (by norm_num) hs), h3⟩

end PolyPack.TwoPieces
