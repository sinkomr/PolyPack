import PolyPackProofs.TwoPieces.SquaresInPentagon

/-!
# Lemma 7 for two squares in the pentagon, and Theorem 1 (4/5/2) without hypotheses

The page proves Lemma 7 (`T_XY(δ) ≥ 0` for `δ ∈ [0, π/5]` and the nine pairs of special
orientations) by a machine check in rational interval arithmetic. This file gives a different,
exact proof, checked by Lean.

**Method.** By Section 6 of the page, `2 sin 36° cos 36° · G_X(γ)` is a quadratic polynomial
`PX X (cos γ) (sin γ) (sin 36°) (cos 36°)` (`SGX_eq`). With `a = cos(δ/2)`, `b = sin(δ/2)`,
`cos δ = a² - b²`, `sin δ = 2ab`, a positive multiple of `T_XY(δ)` is a binary quartic form in
`(a, b)` with coefficients in `ℚ(sin 36°, cos 36°)`. For `δ ∈ [0, π/5]` the two linear forms
`L = sin(18° - δ/2) = (c - ½) a - 2 s c b` and `b = sin(δ/2)` are nonnegative, and the quartic is
`γ₀ L⁴ + γ₁ L³ b + γ₂ L² b² + γ₃ L b³ + γ₄ b⁴` with `γᵢ = p + q c + r s + t s c` (rational
`p, q, r, t`), the Bernstein form on the arc. All `γᵢ` are nonnegative; they vanish exactly at the
tight end points of the page (`γ₀ = 0` for `(e, e)` and `(e, +)`, `γ₄ = 0` for `(e, e)` and
`(-, e)`). Each identity is checked by `linear_combination` modulo `a² + b² = 1`,
`s² + c² = 1` and `4c² - 2c - 1 = 0` (the minimal polynomial of `cos 36°`), with explicit
multipliers; the signs of the `γᵢ` follow from `0.587785 < sin 36° < 0.587786` and
`0.8090169 < cos 36° < 0.8090171`. The coefficients and multipliers were computed in exact rational
arithmetic; Lean re-checks every identity and inequality.
-/

noncomputable section

open Real Set

namespace PolyPack.TwoPieces

/-- `2 sin 36° cos 36° · G_X(γ)` as a polynomial in `x = cos γ`, `y = sin γ`, `s = sin 36°`,
`c = cos 36°` (Section 6 of the page, valid for `|γ| ≤ π/5`). -/
def PX : Orient → ℝ → ℝ → ℝ → ℝ → ℝ
  | .e, x, y, s, c => s * c + (s * x - c * y) * ((s + c) * x + (c - s) * y) / 2
      + (s * x + c * y) * ((c + s) * x + (s - c) * y) / 2
  | .p, x, y, s, c => s * c * ((c + s) * x + (c - s) * y) + (s * x - c * y) / 2
      + (s * x + c * y) * (2 * c ^ 2 - 1 + 2 * s * c) / 2
  | .m, x, y, s, c => s * c * ((s + c) * x + (s - c) * y)
      + (s * x - c * y) * (2 * c ^ 2 - 1 + 2 * s * c) / 2 + (s * x + c * y) / 2

/-- The closed forms of Section 6: for `|γ| ≤ π/5`,
`G_e(γ) = ½ + λ₊ h(3π/10 - γ) + λ₋ h(π/5 - γ)`, `G_+(γ) = h(γ + π/5) + λ₊/2 + λ₋ h(2π/5)`,
`G_-(γ) = h(γ + 3π/10) + λ₊ h(2π/5) + λ₋/2`, multiplied out. -/
lemma SGX_eq (X : Orient) {γ : ℝ} (h1 : -(π / 5) ≤ γ) (h2 : γ ≤ π / 5) :
    2 * sin (π / 5) * cos (π / 5) * GX X γ
      = PX X (cos γ) (sin γ) (sin (π / 5)) (cos (π / 5)) := by
  have hpi := pi_pos
  have hs := sin_pi_div_five_pos
  have hc := cos_pi_div_five_pos
  have hs' : sin (π / 5) ≠ 0 := hs.ne'
  have hc' : cos (π / 5) ≠ 0 := hc.ne'
  have hS : sin (2 * π / 5) = 2 * sin (π / 5) * cos (π / 5) := by
    rw [show 2 * π / 5 = 2 * (π / 5) by ring, sin_two_mul]
  have hC : cos (2 * π / 5) = 2 * cos (π / 5) ^ 2 - 1 := by
    rw [show 2 * π / 5 = 2 * (π / 5) by ring, cos_two_mul]
  have h3c : cos (3 * π / 10) = sin (π / 5) := by
    rw [← cos_pi_div_two_sub]; congr 1; ring
  have h3s : sin (3 * π / 10) = cos (π / 5) := by
    rw [← sin_pi_div_two_sub]; congr 1; ring
  have hlp : lamP 5 γ = sin (π / 5 - γ) / (2 * sin (π / 5) * cos (π / 5)) := by
    unfold lamP; simp only [Nat.cast_ofNat]; rw [hS]
  have hlm : lamM 5 γ = sin (π / 5 + γ) / (2 * sin (π / 5) * cos (π / 5)) := by
    unfold lamM; simp only [Nat.cast_ofNat]; rw [hS]
  have h40 : h4 0 = 1 / 2 := by simp [h4]
  have h25 : h4 (2 * π / 5) = sqF (2 * π / 5) := h4_of_mem (by positivity) (by linarith)
  cases X
  · simp only [GX, Orient.angle]
    rw [G_eq, show -(π / 2) + γ - (-(π / 2) + γ) = 0 by ring, h40,
      show π / 2 - π / 5 - (-(π / 2) + γ) = (3 * π / 10 - γ) + ((1 : ℤ) : ℝ) * (π / 2) by
        push_cast; ring, h4_add_int, h4_of_mem (t := 3 * π / 10 - γ) (by linarith) (by linarith),
      show π / 2 + π / 5 - (-(π / 2) + γ) = (π / 5 - γ) + ((2 : ℤ) : ℝ) * (π / 2) by
        push_cast; ring, h4_add_int, h4_of_mem (t := π / 5 - γ) (by linarith) (by linarith),
      hlp, hlm]
    simp only [PX, sqF, sin_sub, cos_sub, sin_add, h3c, h3s]
    field_simp
    ring
  · simp only [GX, Orient.angle]
    rw [G_eq, show -(π / 2) + γ - (π / 2 - π / 5) = (γ + π / 5) + ((-2 : ℤ) : ℝ) * (π / 2) by
        push_cast; ring, h4_add_int, h4_of_mem (t := γ + π / 5) (by linarith) (by linarith),
      show π / 2 - π / 5 - (π / 2 - π / 5) = 0 by ring, h40,
      show π / 2 + π / 5 - (π / 2 - π / 5) = 2 * π / 5 by ring, h25, hlp, hlm]
    simp only [PX, sqF, sin_sub, sin_add, cos_add, hS, hC]
    field_simp
    ring
  · simp only [GX, Orient.angle]
    rw [G_eq, show -(π / 2) + γ - (π / 2 + π / 5) = (γ + 3 * π / 10) + ((-3 : ℤ) : ℝ) * (π / 2) by
        push_cast; ring, h4_add_int, h4_of_mem (t := γ + 3 * π / 10) (by linarith) (by linarith),
      show π / 2 - π / 5 - (π / 2 + π / 5) = -(2 * π / 5) by ring, h4_neg, h25,
      show π / 2 + π / 5 - (π / 2 + π / 5) = 0 by ring, h40, hlp, hlm]
    simp only [PX, sqF, sin_sub, sin_add, cos_add, h3c, h3s, hS, hC]
    field_simp
    ring

/-- The data of Lemma 7 at `δ ∈ [0, π/5]`, as real numbers satisfying polynomial relations:
`a = cos(δ/2)`, `b = sin(δ/2)`, `s = sin 36°`, `c = cos 36°`, `k = s* R₅`, `g₁ = G_X(δ)`,
`g₂ = G_Y(δ - π/5)`. -/
lemma lemma7_setup (X Y : Orient) {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) :
    ∃ a b s c k g1 g2 : ℝ, a ^ 2 + b ^ 2 = 1 ∧ 0 ≤ b ∧ 0 ≤ (c - 1 / 2) * a - 2 * s * c * b ∧
      s ^ 2 + c ^ 2 = 1 ∧ 4 * c ^ 2 - 2 * c - 1 = 0 ∧
      (0.587785 : ℝ) < s ∧ s < 0.587786 ∧ (0.8090169 : ℝ) < c ∧ c < 0.8090171 ∧
      (0.587785 * 0.8090169 : ℝ) < s * c ∧ s * c < 0.587786 * 0.8090171 ∧
      0 < 2 * s * c * (2 * c * (1 + c)) ∧
      T X Y δ = g1 + g2 - k * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b))) ∧
      2 * s * c * g1 = PX X (a ^ 2 - b ^ 2) (2 * a * b) s c ∧
      2 * s * c * g2 = PX Y (c * (a ^ 2 - b ^ 2) + s * (2 * a * b))
        (c * (2 * a * b) - s * (a ^ 2 - b ^ 2)) s c ∧
      k * (2 * c * (1 + c)) = 4 * c + s := by
  have hpi := pi_pos
  have h55 : √5 * √5 = 5 := Real.mul_self_sqrt (by norm_num)
  have h5a : (2.2360679 : ℝ) < √5 := by rw [Real.lt_sqrt (by norm_num)]; norm_num
  have h5b : √5 < (2.2360680 : ℝ) := by rw [Real.sqrt_lt' (by norm_num)]; norm_num
  have hcv : cos (π / 5) = (1 + √5) / 4 := cos_pi_div_five
  have hs0 := sin_pi_div_five_pos
  have hc0 := cos_pi_div_five_pos
  have hsc : sin (π / 5) ^ 2 + cos (π / 5) ^ 2 = 1 := sin_sq_add_cos_sq _
  have hc : 4 * cos (π / 5) ^ 2 - 2 * cos (π / 5) - 1 = 0 := by
    rw [hcv]; linear_combination (1 / 4) * h55
  have hc1 : (0.8090169 : ℝ) < cos (π / 5) := by rw [hcv]; linarith
  have hc2 : cos (π / 5) < 0.8090171 := by rw [hcv]; linarith
  have hs1 : (0.587785 : ℝ) < sin (π / 5) := by
    by_contra h
    have h' := not_lt.mp h
    have e1 : sin (π / 5) ^ 2 ≤ 0.587785 ^ 2 := by nlinarith
    have e2 : cos (π / 5) ^ 2 < 0.8090171 ^ 2 := by nlinarith
    nlinarith
  have hs2 : sin (π / 5) < 0.587786 := by
    by_contra h
    have h' := not_lt.mp h
    have e1 : 0.587786 ^ 2 ≤ sin (π / 5) ^ 2 := by nlinarith
    have e2 : 0.8090169 ^ 2 < cos (π / 5) ^ 2 := by nlinarith
    nlinarith
  have hsc1 : (0.587785 * 0.8090169 : ℝ) < sin (π / 5) * cos (π / 5) :=
    mul_lt_mul'' hs1 hc1 (by norm_num) (by norm_num)
  have hsc2 : sin (π / 5) * cos (π / 5) < 0.587786 * 0.8090171 :=
    mul_lt_mul'' hs2 hc2 hs0.le hc0.le
  have hK : 0 < 2 * sin (π / 5) * cos (π / 5) * (2 * cos (π / 5) * (1 + cos (π / 5))) := by
    have : 0 < 1 + cos (π / 5) := by linarith
    positivity
  have hab : cos (δ / 2) ^ 2 + sin (δ / 2) ^ 2 = 1 := cos_sq_add_sin_sq _
  have hb : 0 ≤ sin (δ / 2) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have hs10 : sin (π / 10) = cos (π / 5) - 1 / 2 := by
    rw [← cos_pi_div_two_sub, show π / 2 - π / 10 = 2 * (π / 5) by ring, cos_two_mul]
    linarith
  have hc10 : cos (π / 10) = 2 * sin (π / 5) * cos (π / 5) := by
    rw [← sin_pi_div_two_sub, show π / 2 - π / 10 = 2 * (π / 5) by ring, sin_two_mul]
  have hL : 0 ≤ (cos (π / 5) - 1 / 2) * cos (δ / 2)
      - 2 * sin (π / 5) * cos (π / 5) * sin (δ / 2) := by
    have e : sin (π / 10 - δ / 2) = (cos (π / 5) - 1 / 2) * cos (δ / 2)
        - 2 * sin (π / 5) * cos (π / 5) * sin (δ / 2) := by
      rw [sin_sub, hs10, hc10]
    rw [← e]
    exact sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have hx : cos δ = cos (δ / 2) ^ 2 - sin (δ / 2) ^ 2 := by
    have h := cos_two_mul (δ / 2)
    rw [show 2 * (δ / 2) = δ by ring] at h
    linarith
  have hy : sin δ = 2 * cos (δ / 2) * sin (δ / 2) := by
    have h := sin_two_mul (δ / 2)
    rw [show 2 * (δ / 2) = δ by ring] at h
    rw [h]; ring
  have hx2 : cos (δ - π / 5) = cos (π / 5) * (cos (δ / 2) ^ 2 - sin (δ / 2) ^ 2)
      + sin (π / 5) * (2 * cos (δ / 2) * sin (δ / 2)) := by
    rw [cos_sub, hx, hy]; ring
  have hy2 : sin (δ - π / 5) = cos (π / 5) * (2 * cos (δ / 2) * sin (δ / 2))
      - sin (π / 5) * (cos (δ / 2) ^ 2 - sin (δ / 2) ^ 2) := by
    rw [sin_sub, hx, hy]; ring
  have hT : T X Y δ = GX X δ + GX Y (δ - π / 5) - sStar * circR 5
      * ((cos (δ / 2) ^ 2 - sin (δ / 2) ^ 2) + (cos (π / 5) * (cos (δ / 2) ^ 2 - sin (δ / 2) ^ 2)
        + sin (π / 5) * (2 * cos (δ / 2) * sin (δ / 2)))) := by
    simp only [T]; rw [hx2, hx]
  have hg1 := SGX_eq X (γ := δ) (by linarith) h1
  rw [hx, hy] at hg1
  have hg2 := SGX_eq Y (γ := δ - π / 5) (by linarith) (by linarith)
  rw [hx2, hy2] at hg2
  have hk : sStar * circR 5 * (2 * cos (π / 5) * (1 + cos (π / 5)))
      = 4 * cos (π / 5) + sin (π / 5) := by
    have h := sStar_mul_inr
    rw [inr_five_eq, eq_div_iff (by positivity)] at h
    linear_combination h
  exact ⟨cos (δ / 2), sin (δ / 2), sin (π / 5), cos (π / 5), sStar * circR 5, GX X δ,
    GX Y (δ - π / 5), hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT, hg1, hg2, hk⟩

/-- A positive multiple of `t` written with nonnegative coefficients in the nonnegative forms
`L` and `b` is nonnegative. -/
lemma lemma7_pair_of {t K L b γ₀ γ₁ γ₂ γ₃ γ₄ : ℝ} (hK : 0 < K) (hL : 0 ≤ L) (hb : 0 ≤ b)
    (hg0 : 0 ≤ γ₀) (hg1 : 0 ≤ γ₁) (hg2 : 0 ≤ γ₂) (hg3 : 0 ≤ γ₃) (hg4 : 0 ≤ γ₄)
    (key : K * t = γ₀ * L ^ 4 + γ₁ * L ^ 3 * b + γ₂ * L ^ 2 * b ^ 2 + γ₃ * L * b ^ 3
      + γ₄ * b ^ 4) : 0 ≤ t := by
  have e0 := mul_nonneg hg0 (pow_nonneg hL 4)
  have e1 := mul_nonneg (mul_nonneg hg1 (pow_nonneg hL 3)) hb
  have e2 := mul_nonneg (mul_nonneg hg2 (pow_nonneg hL 2)) (pow_nonneg hb 2)
  have e3 := mul_nonneg (mul_nonneg hg3 hL) (pow_nonneg hb 3)
  have e4 := mul_nonneg hg4 (pow_nonneg hb 4)
  by_contra hneg
  have := mul_neg_of_pos_of_neg hK (not_le.mp hneg)
  linarith

/-- Lemma 7 for the pair `(e, e)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_ee(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_ee {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .e .e δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .e .e h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := 0)
    (γ₁ := ((256 : ℝ) * s * c + (76 : ℝ) * s + (-112 : ℝ) * c + (-32 : ℝ)))
    (γ₂ := ((-352 : ℝ) * s * c + (-112 : ℝ) * s + (296 : ℝ) * c + (96 : ℝ)))
    (γ₃ := ((256 : ℝ) * s * c + (76 : ℝ) * s + (-112 : ℝ) * c + (-32 : ℝ)))
    (γ₄ := 0)
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((2 : ℝ) * a ^ 2 * s ^ 3 * c ^ 3 + (2 : ℝ) * a ^ 2 * s ^ 3 * c ^ 2
          + (2 : ℝ) * a ^ 2 * s ^ 2 * c ^ 2 + (2 : ℝ) * a ^ 2 * s ^ 2 * c
          + (2 : ℝ) * a ^ 2 * s * c ^ 5 + (2 : ℝ) * a ^ 2 * s * c ^ 4
          + (2 : ℝ) * a ^ 2 * s * c ^ 3 + (2 : ℝ) * a ^ 2 * s * c ^ 2
          + (8 : ℝ) * a * b * s ^ 3 * c ^ 3 + (8 : ℝ) * a * b * s ^ 3 * c ^ 2
          + (8 : ℝ) * a * b * s * c ^ 5 + (-248 : ℝ) * a * b * s * c ^ 4
          + (308 : ℝ) * a * b * s * c ^ 3 + (-78 : ℝ) * a * b * s * c ^ 2
          + (-25 : ℝ) * a * b * s * c + ((19 : ℝ) / 2) * a * b * s + (112 : ℝ) * a * b * c ^ 4
          + (-136 : ℝ) * a * b * c ^ 3 + (36 : ℝ) * a * b * c ^ 2 + (10 : ℝ) * a * b * c
          + (-4 : ℝ) * a * b + (8 : ℝ) * b ^ 2 * s ^ 4 * c ^ 2 + (8 : ℝ) * b ^ 2 * s ^ 4 * c
          + (2 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3 + (2 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2
          + (1536 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4 + (-1080 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3
          + (-78 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (108 : ℝ) * b ^ 2 * s ^ 2 * c
          + (2 : ℝ) * b ^ 2 * s * c ^ 5 + (-670 : ℝ) * b ^ 2 * s * c ^ 4
          + (834 : ℝ) * b ^ 2 * s * c ^ 3 + (-214 : ℝ) * b ^ 2 * s * c ^ 2
          + (-72 : ℝ) * b ^ 2 * s * c + (28 : ℝ) * b ^ 2 * s + (-8 : ℝ) * b ^ 2 * c ^ 6
          + (-8 : ℝ) * b ^ 2 * c ^ 5 + (-8 : ℝ) * b ^ 2 * c ^ 4 + (-304 : ℝ) * b ^ 2 * c ^ 3
          + (200 : ℝ) * b ^ 2 * c ^ 2 + (22 : ℝ) * b ^ 2 * c + (-24 : ℝ) * b ^ 2
          + (2 : ℝ) * s ^ 3 * c ^ 3 + (2 : ℝ) * s ^ 3 * c ^ 2 + (2 : ℝ) * s * c ^ 5
          + (2 : ℝ) * s * c ^ 4 + (-6 : ℝ) * s * c ^ 3 + (-6 : ℝ) * s * c ^ 2) * hab
    + ((-3072 : ℝ) * a * b ^ 3 * s * c ^ 4 + (608 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (440 : ℝ) * a * b ^ 3 * s * c ^ 2 + (1344 : ℝ) * a * b ^ 3 * c ^ 4
          + (-1696 : ℝ) * a * b ^ 3 * c ^ 3 + (64 : ℝ) * a * b ^ 3 * c ^ 2
          + (224 : ℝ) * a * b ^ 3 * c + (8 : ℝ) * a * b * s * c ^ 3
          + (8 : ℝ) * a * b * s * c ^ 2 + (-4 : ℝ) * a * b * s * c + (-16 : ℝ) * a * b * c ^ 2
          + (2048 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4 + (608 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3
          + (-8 : ℝ) * b ^ 4 * s ^ 2 * c ^ 2 + (-8 : ℝ) * b ^ 4 * s ^ 2 * c
          + (-896 : ℝ) * b ^ 4 * s * c ^ 4 + (1152 : ℝ) * b ^ 4 * s * c ^ 3
          + (448 : ℝ) * b ^ 4 * s * c ^ 2 + (-2048 : ℝ) * b ^ 4 * c ^ 6
          + (-608 : ℝ) * b ^ 4 * c ^ 5 + (520 : ℝ) * b ^ 4 * c ^ 4 + (512 : ℝ) * b ^ 4 * c ^ 3
          + (200 : ℝ) * b ^ 4 * c ^ 2 + (38 : ℝ) * b ^ 4 * c + (8 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2
          + (8 : ℝ) * b ^ 2 * s ^ 2 * c + (1528 : ℝ) * b ^ 2 * c ^ 4
          + (-1088 : ℝ) * b ^ 2 * c ^ 3 + (-68 : ℝ) * b ^ 2 * c ^ 2 + (118 : ℝ) * b ^ 2 * c
          + (2 : ℝ) * s * c ^ 3 + (2 : ℝ) * s * c ^ 2) * hsc
    + ((768 : ℝ) * a * b ^ 3 * s * c ^ 4 + (228 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (-512 : ℝ) * a * b ^ 3 * s * c ^ 2 + (172 : ℝ) * a * b ^ 3 * s * c
          + ((-57 : ℝ) / 2) * a * b ^ 3 * s + (-336 : ℝ) * a * b ^ 3 * c ^ 4
          + (256 : ℝ) * a * b ^ 3 * c ^ 3 + (336 : ℝ) * a * b ^ 3 * c ^ 2
          + (-214 : ℝ) * a * b ^ 3 * c + (12 : ℝ) * a * b ^ 3 + (-64 : ℝ) * a * b * s * c ^ 2
          + (48 : ℝ) * a * b * s * c + ((-19 : ℝ) / 2) * a * b * s + (32 : ℝ) * a * b * c ^ 2
          + (-18 : ℝ) * a * b * c + (4 : ℝ) * a * b + (224 : ℝ) * b ^ 4 * s * c ^ 4
          + (-176 : ℝ) * b ^ 4 * s * c ^ 3 + (-200 : ℝ) * b ^ 4 * s * c ^ 2
          + (-64 : ℝ) * b ^ 4 * s * c + (28 : ℝ) * b ^ 4 * s + (512 : ℝ) * b ^ 4 * c ^ 6
          + (408 : ℝ) * b ^ 4 * c ^ 5 + (-308 : ℝ) * b ^ 4 * c ^ 4
          + (-330 : ℝ) * b ^ 4 * c ^ 3 + (-160 : ℝ) * b ^ 4 * c ^ 2 + (32 : ℝ) * b ^ 4 * c
          + (-24 : ℝ) * b ^ 4 + (-168 : ℝ) * b ^ 2 * s * c ^ 2 + (128 : ℝ) * b ^ 2 * s * c
          + (-28 : ℝ) * b ^ 2 * s + (-384 : ℝ) * b ^ 2 * c ^ 4 + (78 : ℝ) * b ^ 2 * c ^ 3
          + (340 : ℝ) * b ^ 2 * c ^ 2 + (-188 : ℝ) * b ^ 2 * c + (24 : ℝ) * b ^ 2) * hc

/-- Lemma 7 for the pair `(e, p)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_ep(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_ep {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .e .p δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .e .p h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := 0)
    (γ₁ := ((256 : ℝ) * s * c + (76 : ℝ) * s + (-112 : ℝ) * c + (-32 : ℝ)))
    (γ₂ := ((-440 : ℝ) * s * c + (-140 : ℝ) * s + (328 : ℝ) * c + (108 : ℝ)))
    (γ₃ := ((424 : ℝ) * s * c + (124 : ℝ) * s + (-212 : ℝ) * c + (-62 : ℝ)))
    (γ₄ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((2 : ℝ) * a ^ 2 * s ^ 2 * c ^ 2 + (2 : ℝ) * a ^ 2 * s ^ 2 * c
          + (2 : ℝ) * a ^ 2 * s * c ^ 3 + (2 : ℝ) * a ^ 2 * s * c ^ 2
          + (-256 : ℝ) * a * b * s * c ^ 4 + (308 : ℝ) * a * b * s * c ^ 3
          + (-78 : ℝ) * a * b * s * c ^ 2 + (-25 : ℝ) * a * b * s * c
          + ((19 : ℝ) / 2) * a * b * s + (112 : ℝ) * a * b * c ^ 4
          + (-136 : ℝ) * a * b * c ^ 3 + (36 : ℝ) * a * b * c ^ 2 + (10 : ℝ) * a * b * c
          + (-4 : ℝ) * a * b + (1536 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4
          + (-1080 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3 + (-78 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2
          + (108 : ℝ) * b ^ 2 * s ^ 2 * c + (-672 : ℝ) * b ^ 2 * s * c ^ 4
          + (922 : ℝ) * b ^ 2 * s * c ^ 3 + (-274 : ℝ) * b ^ 2 * s * c ^ 2
          + (-78 : ℝ) * b ^ 2 * s * c + (35 : ℝ) * b ^ 2 * s + (-8 : ℝ) * b ^ 2 * c ^ 4
          + (-336 : ℝ) * b ^ 2 * c ^ 3 + (220 : ℝ) * b ^ 2 * c ^ 2 + (26 : ℝ) * b ^ 2 * c
          + (-27 : ℝ) * b ^ 2 + (2 : ℝ) * s ^ 3 * c ^ 3 + (2 : ℝ) * s ^ 3 * c ^ 2
          + (2 : ℝ) * s * c ^ 5 + (2 : ℝ) * s * c ^ 4 + (-4 : ℝ) * s * c ^ 3
          + (-4 : ℝ) * s * c ^ 2) * hab
    + ((-3072 : ℝ) * a * b ^ 3 * s * c ^ 4 + (624 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (456 : ℝ) * a * b ^ 3 * s * c ^ 2 + (1344 : ℝ) * a * b ^ 3 * c ^ 4
          + (-2048 : ℝ) * a * b ^ 3 * c ^ 3 + (128 : ℝ) * a * b ^ 3 * c ^ 2
          + (280 : ℝ) * a * b ^ 3 * c + (8 : ℝ) * a * b * s * c ^ 3
          + (8 : ℝ) * a * b * s * c ^ 2 + (-4 : ℝ) * a * b * s * c + (4 : ℝ) * a * b * c ^ 4
          + (4 : ℝ) * a * b * c ^ 3 + (-16 : ℝ) * a * b * c ^ 2
          + (2048 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4 + (608 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3
          + (-896 : ℝ) * b ^ 4 * s * c ^ 4 + (1504 : ℝ) * b ^ 4 * s * c ^ 3
          + (560 : ℝ) * b ^ 4 * s * c ^ 2 + (-2048 : ℝ) * b ^ 4 * c ^ 6
          + (-608 : ℝ) * b ^ 4 * c ^ 5 + (512 : ℝ) * b ^ 4 * c ^ 4 + (376 : ℝ) * b ^ 4 * c ^ 3
          + (496 : ℝ) * b ^ 4 * c ^ 2 + (142 : ℝ) * b ^ 4 * c + (-4 : ℝ) * b ^ 2 * s * c ^ 3
          + (-4 : ℝ) * b ^ 2 * s * c ^ 2 + (1536 : ℝ) * b ^ 2 * c ^ 4
          + (-1080 : ℝ) * b ^ 2 * c ^ 3 + (-76 : ℝ) * b ^ 2 * c ^ 2 + (110 : ℝ) * b ^ 2 * c
          + (2 : ℝ) * s * c ^ 3 + (2 : ℝ) * s * c ^ 2) * hsc
    + ((768 : ℝ) * a * b ^ 3 * s * c ^ 4 + (228 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (-512 : ℝ) * a * b ^ 3 * s * c ^ 2 + (208 : ℝ) * a * b ^ 3 * s * c
          + ((-105 : ℝ) / 2) * a * b ^ 3 * s + (-336 : ℝ) * a * b ^ 3 * c ^ 4
          + (344 : ℝ) * a * b ^ 3 * c ^ 3 + (364 : ℝ) * a * b ^ 3 * c ^ 2
          + (-280 : ℝ) * a * b ^ 3 * c + (27 : ℝ) * a * b ^ 3 + (-64 : ℝ) * a * b * s * c ^ 2
          + (48 : ℝ) * a * b * s * c + ((-19 : ℝ) / 2) * a * b * s + (32 : ℝ) * a * b * c ^ 2
          + (-18 : ℝ) * a * b * c + (4 : ℝ) * a * b + (224 : ℝ) * b ^ 4 * s * c ^ 4
          + (-264 : ℝ) * b ^ 4 * s * c ^ 3 + (-272 : ℝ) * b ^ 4 * s * c ^ 2
          + (-56 : ℝ) * b ^ 4 * s * c + (7 : ℝ) * b ^ 4 * s + (512 : ℝ) * b ^ 4 * c ^ 6
          + (408 : ℝ) * b ^ 4 * c ^ 5 + (-308 : ℝ) * b ^ 4 * c ^ 4
          + (-298 : ℝ) * b ^ 4 * c ^ 3 + (-220 : ℝ) * b ^ 4 * c ^ 2 + (-42 : ℝ) * b ^ 4 * c
          + (-7 : ℝ) * b ^ 4 + (-168 : ℝ) * b ^ 2 * s * c ^ 2 + (148 : ℝ) * b ^ 2 * s * c
          + (-35 : ℝ) * b ^ 2 * s + (-384 : ℝ) * b ^ 2 * c ^ 4 + (78 : ℝ) * b ^ 2 * c ^ 3
          + (344 : ℝ) * b ^ 2 * c ^ 2 + (-190 : ℝ) * b ^ 2 * c + (27 : ℝ) * b ^ 2) * hc

/-- Lemma 7 for the pair `(e, m)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_em(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_em {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .e .m δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .e .m h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-320 : ℝ) * s * c + (-100 : ℝ) * s + (260 : ℝ) * c + (80 : ℝ)))
    (γ₁ := ((1560 : ℝ) * s * c + (480 : ℝ) * s + (-672 : ℝ) * c + (-202 : ℝ)))
    (γ₂ := ((-1400 : ℝ) * s * c + (-440 : ℝ) * s + (1108 : ℝ) * c + (348 : ℝ)))
    (γ₃ := ((888 : ℝ) * s * c + (268 : ℝ) * s + (-412 : ℝ) * c + (-122 : ℝ)))
    (γ₄ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((2 : ℝ) * a ^ 2 * s ^ 2 * c ^ 2 + (2 : ℝ) * a ^ 2 * s ^ 2 * c
          + (320 : ℝ) * a ^ 2 * s * c ^ 5 + (-540 : ℝ) * a ^ 2 * s * c ^ 4
          + (282 : ℝ) * a ^ 2 * s * c ^ 3 + (-8 : ℝ) * a ^ 2 * s * c ^ 2
          + (-30 : ℝ) * a ^ 2 * s * c + ((25 : ℝ) / 4) * a ^ 2 * s
          + (-260 : ℝ) * a ^ 2 * c ^ 5 + (440 : ℝ) * a ^ 2 * c ^ 4
          + (-230 : ℝ) * a ^ 2 * c ^ 3 + (10 : ℝ) * a ^ 2 * c ^ 2 + ((95 : ℝ) / 4) * a ^ 2 * c
          + (-5 : ℝ) * a ^ 2 + (-2560 : ℝ) * a * b * s ^ 2 * c ^ 5
          + (3040 : ℝ) * a * b * s ^ 2 * c ^ 4 + (-720 : ℝ) * a * b * s ^ 2 * c ^ 3
          + (-280 : ℝ) * a * b * s ^ 2 * c ^ 2 + (100 : ℝ) * a * b * s ^ 2 * c
          + (2080 : ℝ) * a * b * s * c ^ 5 + (-4040 : ℝ) * a * b * s * c ^ 4
          + (2460 : ℝ) * a * b * s * c ^ 3 + (-230 : ℝ) * a * b * s * c ^ 2
          + (-245 : ℝ) * a * b * s * c + (60 : ℝ) * a * b * s + (672 : ℝ) * a * b * c ^ 4
          + (-806 : ℝ) * a * b * c ^ 3 + (201 : ℝ) * a * b * c ^ 2
          + ((135 : ℝ) / 2) * a * b * c + ((-101 : ℝ) / 4) * a * b
          + (7680 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5 + (-5280 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4
          + (-480 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3 + (600 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2
          + (-6240 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5 + (13680 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4
          + (-6120 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3 + (-1026 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2
          + (714 : ℝ) * b ^ 2 * s ^ 2 * c + (-320 : ℝ) * b ^ 2 * s * c ^ 5
          + (-3492 : ℝ) * b ^ 2 * s * c ^ 4 + (3942 : ℝ) * b ^ 2 * s * c ^ 3
          + (-744 : ℝ) * b ^ 2 * s * c ^ 2 + (-363 : ℝ) * b ^ 2 * s * c
          + ((415 : ℝ) / 4) * b ^ 2 * s + (260 : ℝ) * b ^ 2 * c ^ 5
          + (-448 : ℝ) * b ^ 2 * c ^ 4 + (-886 : ℝ) * b ^ 2 * c ^ 3
          + (750 : ℝ) * b ^ 2 * c ^ 2 + ((189 : ℝ) / 4) * b ^ 2 * c + (-82 : ℝ) * b ^ 2
          + (-2 : ℝ) * s ^ 3 * c ^ 3 + (-2 : ℝ) * s ^ 3 * c ^ 2 + (8 : ℝ) * s ^ 2 * c ^ 4
          + (8 : ℝ) * s ^ 2 * c ^ 3 + (326 : ℝ) * s * c ^ 5 + (-534 : ℝ) * s * c ^ 4
          + (272 : ℝ) * s * c ^ 3 + (-18 : ℝ) * s * c ^ 2 + (-30 : ℝ) * s * c
          + ((25 : ℝ) / 4) * s + (-260 : ℝ) * c ^ 5 + (440 : ℝ) * c ^ 4 + (-230 : ℝ) * c ^ 3
          + (10 : ℝ) * c ^ 2 + ((95 : ℝ) / 4) * c + (-5 : ℝ)) * hab
    + ((-10240 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (1920 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (1600 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (8320 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-20320 : ℝ) * a * b ^ 3 * s * c ^ 4 + (2320 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (2880 : ℝ) * a * b ^ 3 * s * c ^ 2 + (10240 : ℝ) * a * b ^ 3 * c ^ 7
          + (-1920 : ℝ) * a * b ^ 3 * c ^ 6 + (-9280 : ℝ) * a * b ^ 3 * c ^ 5
          + (6944 : ℝ) * a * b ^ 3 * c ^ 4 + (-4888 : ℝ) * a * b ^ 3 * c ^ 3
          + (108 : ℝ) * a * b ^ 3 * c ^ 2 + (780 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-2560 : ℝ) * a * b * c ^ 5
          + (3052 : ℝ) * a * b * c ^ 4 + (-708 : ℝ) * a * b * c ^ 3
          + (-296 : ℝ) * a * b * c ^ 2 + (100 : ℝ) * a * b * c
          + (5120 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (1600 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-4160 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (11200 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (3840 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-5120 : ℝ) * b ^ 4 * s * c ^ 7
          + (-1600 : ℝ) * b ^ 4 * s * c ^ 6 + (-2560 : ℝ) * b ^ 4 * s * c ^ 5
          + (1504 : ℝ) * b ^ 4 * s * c ^ 4 + (4464 : ℝ) * b ^ 4 * s * c ^ 3
          + (1160 : ℝ) * b ^ 4 * s * c ^ 2 + (4160 : ℝ) * b ^ 4 * c ^ 7
          + (-11200 : ℝ) * b ^ 4 * c ^ 6 + (-1760 : ℝ) * b ^ 4 * c ^ 5
          + (-2480 : ℝ) * b ^ 4 * c ^ 4 + (5528 : ℝ) * b ^ 4 * c ^ 3
          + (1412 : ℝ) * b ^ 4 * c ^ 2 + (-176 : ℝ) * b ^ 4 * c
          + (7680 : ℝ) * b ^ 2 * s * c ^ 5 + (-5280 : ℝ) * b ^ 2 * s * c ^ 4
          + (-476 : ℝ) * b ^ 2 * s * c ^ 3 + (604 : ℝ) * b ^ 2 * s * c ^ 2
          + (-6240 : ℝ) * b ^ 2 * c ^ 5 + (13664 : ℝ) * b ^ 2 * c ^ 4
          + (-6136 : ℝ) * b ^ 2 * c ^ 3 + (-1024 : ℝ) * b ^ 2 * c ^ 2 + (716 : ℝ) * b ^ 2 * c
          + (-2 : ℝ) * s * c ^ 3 + (-2 : ℝ) * s * c ^ 2 + (8 : ℝ) * c ^ 4 + (8 : ℝ) * c ^ 3) * hsc
    + ((-2080 : ℝ) * a * b ^ 3 * s * c ^ 5 + (4040 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (2480 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-2540 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (423 : ℝ) * a * b ^ 3 * s * c + (-74 : ℝ) * a * b ^ 3 * s
          + (-2560 : ℝ) * a * b ^ 3 * c ^ 7 + (-800 : ℝ) * a * b ^ 3 * c ^ 6
          + (3840 : ℝ) * a * b ^ 3 * c ^ 5 + (-496 : ℝ) * a * b ^ 3 * c ^ 4
          + (-386 : ℝ) * a * b ^ 3 * c ^ 3 + (1224 : ℝ) * a * b ^ 3 * c ^ 2
          + (-700 : ℝ) * a * b ^ 3 * c + ((143 : ℝ) / 4) * a * b ^ 3
          + (516 : ℝ) * a * b * s * c ^ 3 + (-756 : ℝ) * a * b * s * c ^ 2
          + (369 : ℝ) * a * b * s * c + (-60 : ℝ) * a * b * s + (640 : ℝ) * a * b * c ^ 5
          + (-444 : ℝ) * a * b * c ^ 4 + (-526 : ℝ) * a * b * c ^ 3
          + (632 : ℝ) * a * b * c ^ 2 + (-218 : ℝ) * a * b * c + ((101 : ℝ) / 4) * a * b
          + (1280 : ℝ) * b ^ 4 * s * c ^ 7 + (1040 : ℝ) * b ^ 4 * s * c ^ 6
          + (200 : ℝ) * b ^ 4 * s * c ^ 5 + (-416 : ℝ) * b ^ 4 * s * c ^ 4
          + (-1834 : ℝ) * b ^ 4 * s * c ^ 3 + (-62 : ℝ) * b ^ 4 * s * c ^ 2
          + ((-717 : ℝ) / 2) * b ^ 4 * s * c + ((303 : ℝ) / 4) * b ^ 4 * s
          + (-1040 : ℝ) * b ^ 4 * c ^ 7 + (2280 : ℝ) * b ^ 4 * c ^ 6
          + (2360 : ℝ) * b ^ 4 * c ^ 5 + (-430 : ℝ) * b ^ 4 * c ^ 4
          + (-1512 : ℝ) * b ^ 4 * c ^ 3 + ((-3449 : ℝ) / 2) * b ^ 4 * c ^ 2
          + ((1629 : ℝ) / 4) * b ^ 4 * c + (-62 : ℝ) * b ^ 4 + (-1920 : ℝ) * b ^ 2 * s * c ^ 5
          + (360 : ℝ) * b ^ 2 * s * c ^ 4 + (1576 : ℝ) * b ^ 2 * s * c ^ 3
          + (-1334 : ℝ) * b ^ 2 * s * c ^ 2 + (528 : ℝ) * b ^ 2 * s * c
          + ((-195 : ℝ) / 2) * b ^ 2 * s + (1560 : ℝ) * b ^ 2 * c ^ 5
          + (-2636 : ℝ) * b ^ 2 * c ^ 4 + (-824 : ℝ) * b ^ 2 * c ^ 3
          + (2379 : ℝ) * b ^ 2 * c ^ 2 + ((-1787 : ℝ) / 2) * b ^ 2 * c + (77 : ℝ) * b ^ 2
          + (82 : ℝ) * s * c ^ 3 + (-92 : ℝ) * s * c ^ 2 + ((85 : ℝ) / 2) * s * c
          + ((-25 : ℝ) / 4) * s + (-2 : ℝ) * c ^ 4 + (-68 : ℝ) * c ^ 3
          + ((155 : ℝ) / 2) * c ^ 2 + ((-135 : ℝ) / 4) * c + (5 : ℝ)) * hc

/-- Lemma 7 for the pair `(p, e)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_pe(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_pe {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .p .e δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .p .e h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    (γ₁ := ((888 : ℝ) * s * c + (268 : ℝ) * s + (-412 : ℝ) * c + (-122 : ℝ)))
    (γ₂ := ((-1400 : ℝ) * s * c + (-440 : ℝ) * s + (1108 : ℝ) * c + (348 : ℝ)))
    (γ₃ := ((1560 : ℝ) * s * c + (480 : ℝ) * s + (-672 : ℝ) * c + (-202 : ℝ)))
    (γ₄ := ((-320 : ℝ) * s * c + (-100 : ℝ) * s + (260 : ℝ) * c + (80 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((2 : ℝ) * a ^ 2 * s ^ 3 * c ^ 3 + (2 : ℝ) * a ^ 2 * s ^ 3 * c ^ 2
          + (90 : ℝ) * a ^ 2 * s * c ^ 5 + (-146 : ℝ) * a ^ 2 * s * c ^ 4
          + (76 : ℝ) * a ^ 2 * s * c ^ 3 + (-2 : ℝ) * a ^ 2 * s * c ^ 2
          + ((-17 : ℝ) / 2) * a ^ 2 * s * c + ((7 : ℝ) / 4) * a ^ 2 * s
          + (-60 : ℝ) * a ^ 2 * c ^ 5 + (100 : ℝ) * a ^ 2 * c ^ 4 + (-50 : ℝ) * a ^ 2 * c ^ 3
          + ((25 : ℝ) / 4) * a ^ 2 * c + ((-5 : ℝ) / 4) * a ^ 2
          + (8 : ℝ) * a * b * s ^ 3 * c ^ 3 + (8 : ℝ) * a * b * s ^ 3 * c ^ 2
          + (-704 : ℝ) * a * b * s ^ 2 * c ^ 5 + (832 : ℝ) * a * b * s ^ 2 * c ^ 4
          + (-192 : ℝ) * a * b * s ^ 2 * c ^ 3 + (-80 : ℝ) * a * b * s ^ 2 * c ^ 2
          + (28 : ℝ) * a * b * s ^ 2 * c + (488 : ℝ) * a * b * s * c ^ 5
          + (-1440 : ℝ) * a * b * s * c ^ 4 + (1184 : ℝ) * a * b * s * c ^ 3
          + (-204 : ℝ) * a * b * s * c ^ 2 + (-110 : ℝ) * a * b * s * c
          + ((67 : ℝ) / 2) * a * b * s + (412 : ℝ) * a * b * c ^ 4
          + (-496 : ℝ) * a * b * c ^ 3 + (126 : ℝ) * a * b * c ^ 2 + (40 : ℝ) * a * b * c
          + ((-61 : ℝ) / 4) * a * b + (8 : ℝ) * b ^ 2 * s ^ 4 * c ^ 2
          + (8 : ℝ) * b ^ 2 * s ^ 4 * c + (2112 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5
          + (-1440 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4 + (-142 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3
          + (170 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2 + (-1440 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5
          + (6288 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4 + (-3600 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3
          + (-396 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (402 : ℝ) * b ^ 2 * s ^ 2 * c
          + (-86 : ℝ) * b ^ 2 * s * c ^ 5 + (-2322 : ℝ) * b ^ 2 * s * c ^ 4
          + (3064 : ℝ) * b ^ 2 * s * c ^ 3 + (-844 : ℝ) * b ^ 2 * s * c ^ 2
          + ((-529 : ℝ) / 2) * b ^ 2 * s * c + ((433 : ℝ) / 4) * b ^ 2 * s
          + (-8 : ℝ) * b ^ 2 * c ^ 6 + (52 : ℝ) * b ^ 2 * c ^ 5 + (-100 : ℝ) * b ^ 2 * c ^ 4
          + (-1058 : ℝ) * b ^ 2 * c ^ 3 + (760 : ℝ) * b ^ 2 * c ^ 2
          + ((259 : ℝ) / 4) * b ^ 2 * c + ((-343 : ℝ) / 4) * b ^ 2 + (2 : ℝ) * s ^ 3 * c ^ 3
          + (2 : ℝ) * s ^ 3 * c ^ 2 + (4 : ℝ) * s ^ 2 * c ^ 3 + (2 : ℝ) * s ^ 2 * c ^ 2
          + (-2 : ℝ) * s ^ 2 * c + (90 : ℝ) * s * c ^ 5 + (-142 : ℝ) * s * c ^ 4
          + (72 : ℝ) * s * c ^ 3 + (-10 : ℝ) * s * c ^ 2 + ((-17 : ℝ) / 2) * s * c
          + ((7 : ℝ) / 4) * s + (-60 : ℝ) * c ^ 5 + (100 : ℝ) * c ^ 4 + (-50 : ℝ) * c ^ 3
          + ((25 : ℝ) / 4) * c + ((-5 : ℝ) / 4)) * hab
    + ((-2816 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (512 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (448 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (1920 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-10976 : ℝ) * a * b ^ 3 * s * c ^ 4 + (1776 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (1592 : ℝ) * a * b ^ 3 * s * c ^ 2 + (2816 : ℝ) * a * b ^ 3 * c ^ 7
          + (-512 : ℝ) * a * b ^ 3 * c ^ 6 + (-2560 : ℝ) * a * b ^ 3 * c ^ 5
          + (4624 : ℝ) * a * b ^ 3 * c ^ 4 + (-5968 : ℝ) * a * b ^ 3 * c ^ 3
          + (388 : ℝ) * a * b ^ 3 * c ^ 2 + (852 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-704 : ℝ) * a * b * c ^ 5 + (832 : ℝ) * a * b * c ^ 4
          + (-196 : ℝ) * a * b * c ^ 3 + (-100 : ℝ) * a * b * c ^ 2 + (28 : ℝ) * a * b * c
          + (1408 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (448 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-960 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (6784 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (2144 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-8 : ℝ) * b ^ 4 * s ^ 2 * c ^ 2
          + (-8 : ℝ) * b ^ 4 * s ^ 2 * c + (-1408 : ℝ) * b ^ 4 * s * c ^ 7
          + (-448 : ℝ) * b ^ 4 * s * c ^ 6 + (-704 : ℝ) * b ^ 4 * s * c ^ 5
          + (-1408 : ℝ) * b ^ 4 * s * c ^ 4 + (4768 : ℝ) * b ^ 4 * s * c ^ 3
          + (1592 : ℝ) * b ^ 4 * s * c ^ 2 + (960 : ℝ) * b ^ 4 * c ^ 7
          + (-6784 : ℝ) * b ^ 4 * c ^ 6 + (-1664 : ℝ) * b ^ 4 * c ^ 5
          + (504 : ℝ) * b ^ 4 * c ^ 4 + (1320 : ℝ) * b ^ 4 * c ^ 3
          + (2116 : ℝ) * b ^ 4 * c ^ 2 + (550 : ℝ) * b ^ 4 * c
          + (8 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (8 : ℝ) * b ^ 2 * s ^ 2 * c
          + (2112 : ℝ) * b ^ 2 * s * c ^ 5 + (-1440 : ℝ) * b ^ 2 * s * c ^ 4
          + (-144 : ℝ) * b ^ 2 * s * c ^ 3 + (168 : ℝ) * b ^ 2 * s * c ^ 2
          + (-1440 : ℝ) * b ^ 2 * c ^ 5 + (6280 : ℝ) * b ^ 2 * c ^ 4
          + (-3616 : ℝ) * b ^ 2 * c ^ 3 + (-392 : ℝ) * b ^ 2 * c ^ 2 + (414 : ℝ) * b ^ 2 * c
          + (2 : ℝ) * s * c ^ 3 + (2 : ℝ) * s * c ^ 2 + (4 : ℝ) * c ^ 3 + (2 : ℝ) * c ^ 2
          + (-2 : ℝ) * c) * hsc
    + ((-480 : ℝ) * a * b ^ 3 * s * c ^ 5 + (2504 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (1044 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-1636 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (699 : ℝ) * a * b ^ 3 * s * c + ((-413 : ℝ) / 2) * a * b ^ 3 * s
          + (-704 : ℝ) * a * b ^ 3 * c ^ 7 + (-224 : ℝ) * a * b ^ 3 * c ^ 6
          + (1056 : ℝ) * a * b ^ 3 * c ^ 5 + (-812 : ℝ) * a * b ^ 3 * c ^ 4
          + (710 : ℝ) * a * b ^ 3 * c ^ 3 + (1108 : ℝ) * a * b ^ 3 * c ^ 2
          + ((-1699 : ℝ) / 2) * a * b ^ 3 * c + ((343 : ℝ) / 4) * a * b ^ 3
          + (120 : ℝ) * a * b * s * c ^ 3 + (-300 : ℝ) * a * b * s * c ^ 2
          + (181 : ℝ) * a * b * s * c + ((-67 : ℝ) / 2) * a * b * s
          + (176 : ℝ) * a * b * c ^ 5 + (-120 : ℝ) * a * b * c ^ 4
          + (-142 : ℝ) * a * b * c ^ 3 + (236 : ℝ) * a * b * c ^ 2
          + ((-197 : ℝ) / 2) * a * b * c + ((61 : ℝ) / 4) * a * b
          + (352 : ℝ) * b ^ 4 * s * c ^ 7 + (288 : ℝ) * b ^ 4 * s * c ^ 6
          + (56 : ℝ) * b ^ 4 * s * c ^ 5 + (340 : ℝ) * b ^ 4 * s * c ^ 4
          + (-1162 : ℝ) * b ^ 4 * s * c ^ 3 + (-665 : ℝ) * b ^ 4 * s * c ^ 2
          + (-197 : ℝ) * b ^ 4 * s * c + ((33 : ℝ) / 4) * b ^ 4 * s
          + (-240 : ℝ) * b ^ 4 * c ^ 7 + (1576 : ℝ) * b ^ 4 * c ^ 6
          + (1384 : ℝ) * b ^ 4 * c ^ 5 + (-734 : ℝ) * b ^ 4 * c ^ 4
          + (-780 : ℝ) * b ^ 4 * c ^ 3 + ((-1903 : ℝ) / 2) * b ^ 4 * c ^ 2
          + ((-855 : ℝ) / 4) * b ^ 4 * c + ((-23 : ℝ) / 4) * b ^ 4
          + (-528 : ℝ) * b ^ 2 * s * c ^ 5 + (96 : ℝ) * b ^ 2 * s * c ^ 4
          + (436 : ℝ) * b ^ 2 * s * c ^ 3 + (-706 : ℝ) * b ^ 2 * s * c ^ 2
          + (469 : ℝ) * b ^ 2 * s * c + ((-213 : ℝ) / 2) * b ^ 2 * s
          + (360 : ℝ) * b ^ 2 * c ^ 5 + (-1392 : ℝ) * b ^ 2 * c ^ 4
          + (-34 : ℝ) * b ^ 2 * c ^ 3 + (1253 : ℝ) * b ^ 2 * c ^ 2
          + ((-1283 : ℝ) / 2) * b ^ 2 * c + ((169 : ℝ) / 2) * b ^ 2 + (22 : ℝ) * s * c ^ 3
          + (-25 : ℝ) * s * c ^ 2 + (12 : ℝ) * s * c + ((-7 : ℝ) / 4) * s + (-16 : ℝ) * c ^ 3
          + ((33 : ℝ) / 2) * c ^ 2 + ((-27 : ℝ) / 4) * c + ((5 : ℝ) / 4)) * hc

/-- Lemma 7 for the pair `(p, p)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_pp(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_pp {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .p .p δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .p .p h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    (γ₁ := ((888 : ℝ) * s * c + (268 : ℝ) * s + (-412 : ℝ) * c + (-122 : ℝ)))
    (γ₂ := ((-1488 : ℝ) * s * c + (-468 : ℝ) * s + (1140 : ℝ) * c + (360 : ℝ)))
    (γ₃ := ((1728 : ℝ) * s * c + (528 : ℝ) * s + (-772 : ℝ) * c + (-232 : ℝ)))
    (γ₄ := ((-408 : ℝ) * s * c + (-128 : ℝ) * s + (320 : ℝ) * c + (100 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((88 : ℝ) * a ^ 2 * s * c ^ 5 + (-148 : ℝ) * a ^ 2 * s * c ^ 4
          + (76 : ℝ) * a ^ 2 * s * c ^ 3 + (-2 : ℝ) * a ^ 2 * s * c ^ 2
          + ((-17 : ℝ) / 2) * a ^ 2 * s * c + ((7 : ℝ) / 4) * a ^ 2 * s
          + (-60 : ℝ) * a ^ 2 * c ^ 5 + (100 : ℝ) * a ^ 2 * c ^ 4 + (-50 : ℝ) * a ^ 2 * c ^ 3
          + ((25 : ℝ) / 4) * a ^ 2 * c + ((-5 : ℝ) / 4) * a ^ 2
          + (-704 : ℝ) * a * b * s ^ 2 * c ^ 5 + (832 : ℝ) * a * b * s ^ 2 * c ^ 4
          + (-192 : ℝ) * a * b * s ^ 2 * c ^ 3 + (-80 : ℝ) * a * b * s ^ 2 * c ^ 2
          + (28 : ℝ) * a * b * s ^ 2 * c + (480 : ℝ) * a * b * s * c ^ 5
          + (-1448 : ℝ) * a * b * s * c ^ 4 + (1184 : ℝ) * a * b * s * c ^ 3
          + (-204 : ℝ) * a * b * s * c ^ 2 + (-110 : ℝ) * a * b * s * c
          + ((67 : ℝ) / 2) * a * b * s + (412 : ℝ) * a * b * c ^ 4
          + (-496 : ℝ) * a * b * c ^ 3 + (126 : ℝ) * a * b * c ^ 2 + (40 : ℝ) * a * b * c
          + ((-61 : ℝ) / 4) * a * b + (2112 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5
          + (-1440 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4 + (-144 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3
          + (168 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2 + (-1440 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5
          + (6288 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4 + (-3600 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3
          + (-396 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (402 : ℝ) * b ^ 2 * s ^ 2 * c
          + (-88 : ℝ) * b ^ 2 * s * c ^ 5 + (-2324 : ℝ) * b ^ 2 * s * c ^ 4
          + (3152 : ℝ) * b ^ 2 * s * c ^ 3 + (-904 : ℝ) * b ^ 2 * s * c ^ 2
          + ((-541 : ℝ) / 2) * b ^ 2 * s * c + ((461 : ℝ) / 4) * b ^ 2 * s
          + (60 : ℝ) * b ^ 2 * c ^ 5 + (-100 : ℝ) * b ^ 2 * c ^ 4
          + (-1090 : ℝ) * b ^ 2 * c ^ 3 + (780 : ℝ) * b ^ 2 * c ^ 2
          + ((275 : ℝ) / 4) * b ^ 2 * c + ((-355 : ℝ) / 4) * b ^ 2 + (2 : ℝ) * s ^ 3 * c ^ 3
          + (2 : ℝ) * s ^ 3 * c ^ 2 + (4 : ℝ) * s ^ 2 * c ^ 3 + (2 : ℝ) * s ^ 2 * c ^ 2
          + (-2 : ℝ) * s ^ 2 * c + (90 : ℝ) * s * c ^ 5 + (-142 : ℝ) * s * c ^ 4
          + (74 : ℝ) * s * c ^ 3 + (-8 : ℝ) * s * c ^ 2 + ((-17 : ℝ) / 2) * s * c
          + ((7 : ℝ) / 4) * s + (-60 : ℝ) * c ^ 5 + (100 : ℝ) * c ^ 4 + (-50 : ℝ) * c ^ 3
          + ((25 : ℝ) / 4) * c + ((-5 : ℝ) / 4)) * hab
    + ((-2816 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (512 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (448 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (1920 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-10976 : ℝ) * a * b ^ 3 * s * c ^ 4 + (1792 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (1608 : ℝ) * a * b ^ 3 * s * c ^ 2 + (2816 : ℝ) * a * b ^ 3 * c ^ 7
          + (-512 : ℝ) * a * b ^ 3 * c ^ 6 + (-2560 : ℝ) * a * b ^ 3 * c ^ 5
          + (4624 : ℝ) * a * b ^ 3 * c ^ 4 + (-6320 : ℝ) * a * b ^ 3 * c ^ 3
          + (452 : ℝ) * a * b ^ 3 * c ^ 2 + (908 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-704 : ℝ) * a * b * c ^ 5 + (836 : ℝ) * a * b * c ^ 4
          + (-192 : ℝ) * a * b * c ^ 3 + (-100 : ℝ) * a * b * c ^ 2 + (28 : ℝ) * a * b * c
          + (1408 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (448 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-960 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (6784 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (2144 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-1408 : ℝ) * b ^ 4 * s * c ^ 7
          + (-448 : ℝ) * b ^ 4 * s * c ^ 6 + (-704 : ℝ) * b ^ 4 * s * c ^ 5
          + (-1408 : ℝ) * b ^ 4 * s * c ^ 4 + (5120 : ℝ) * b ^ 4 * s * c ^ 3
          + (1704 : ℝ) * b ^ 4 * s * c ^ 2 + (960 : ℝ) * b ^ 4 * c ^ 7
          + (-6784 : ℝ) * b ^ 4 * c ^ 6 + (-1664 : ℝ) * b ^ 4 * c ^ 5
          + (496 : ℝ) * b ^ 4 * c ^ 4 + (1184 : ℝ) * b ^ 4 * c ^ 3
          + (2412 : ℝ) * b ^ 4 * c ^ 2 + (654 : ℝ) * b ^ 4 * c
          + (2112 : ℝ) * b ^ 2 * s * c ^ 5 + (-1440 : ℝ) * b ^ 2 * s * c ^ 4
          + (-148 : ℝ) * b ^ 2 * s * c ^ 3 + (164 : ℝ) * b ^ 2 * s * c ^ 2
          + (-1440 : ℝ) * b ^ 2 * c ^ 5 + (6288 : ℝ) * b ^ 2 * c ^ 4
          + (-3608 : ℝ) * b ^ 2 * c ^ 3 + (-400 : ℝ) * b ^ 2 * c ^ 2 + (406 : ℝ) * b ^ 2 * c
          + (2 : ℝ) * s * c ^ 3 + (2 : ℝ) * s * c ^ 2 + (4 : ℝ) * c ^ 3 + (2 : ℝ) * c ^ 2
          + (-2 : ℝ) * c) * hsc
    + ((-480 : ℝ) * a * b ^ 3 * s * c ^ 5 + (2504 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (1044 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-1636 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (735 : ℝ) * a * b ^ 3 * s * c + ((-461 : ℝ) / 2) * a * b ^ 3 * s
          + (-704 : ℝ) * a * b ^ 3 * c ^ 7 + (-224 : ℝ) * a * b ^ 3 * c ^ 6
          + (1056 : ℝ) * a * b ^ 3 * c ^ 5 + (-812 : ℝ) * a * b ^ 3 * c ^ 4
          + (798 : ℝ) * a * b ^ 3 * c ^ 3 + (1136 : ℝ) * a * b ^ 3 * c ^ 2
          + ((-1831 : ℝ) / 2) * a * b ^ 3 * c + ((403 : ℝ) / 4) * a * b ^ 3
          + (120 : ℝ) * a * b * s * c ^ 3 + (-300 : ℝ) * a * b * s * c ^ 2
          + (181 : ℝ) * a * b * s * c + ((-67 : ℝ) / 2) * a * b * s
          + (176 : ℝ) * a * b * c ^ 5 + (-120 : ℝ) * a * b * c ^ 4
          + (-142 : ℝ) * a * b * c ^ 3 + (236 : ℝ) * a * b * c ^ 2
          + ((-197 : ℝ) / 2) * a * b * c + ((61 : ℝ) / 4) * a * b
          + (352 : ℝ) * b ^ 4 * s * c ^ 7 + (288 : ℝ) * b ^ 4 * s * c ^ 6
          + (56 : ℝ) * b ^ 4 * s * c ^ 5 + (340 : ℝ) * b ^ 4 * s * c ^ 4
          + (-1250 : ℝ) * b ^ 4 * s * c ^ 3 + (-737 : ℝ) * b ^ 4 * s * c ^ 2
          + (-189 : ℝ) * b ^ 4 * s * c + ((-51 : ℝ) / 4) * b ^ 4 * s
          + (-240 : ℝ) * b ^ 4 * c ^ 7 + (1576 : ℝ) * b ^ 4 * c ^ 6
          + (1384 : ℝ) * b ^ 4 * c ^ 5 + (-734 : ℝ) * b ^ 4 * c ^ 4
          + (-748 : ℝ) * b ^ 4 * c ^ 3 + ((-2023 : ℝ) / 2) * b ^ 4 * c ^ 2
          + ((-1151 : ℝ) / 4) * b ^ 4 * c + ((45 : ℝ) / 4) * b ^ 4
          + (-528 : ℝ) * b ^ 2 * s * c ^ 5 + (96 : ℝ) * b ^ 2 * s * c ^ 4
          + (436 : ℝ) * b ^ 2 * s * c ^ 3 + (-706 : ℝ) * b ^ 2 * s * c ^ 2
          + (489 : ℝ) * b ^ 2 * s * c + ((-227 : ℝ) / 2) * b ^ 2 * s
          + (360 : ℝ) * b ^ 2 * c ^ 5 + (-1392 : ℝ) * b ^ 2 * c ^ 4
          + (-34 : ℝ) * b ^ 2 * c ^ 3 + (1257 : ℝ) * b ^ 2 * c ^ 2
          + ((-1287 : ℝ) / 2) * b ^ 2 * c + ((175 : ℝ) / 2) * b ^ 2 + (22 : ℝ) * s * c ^ 3
          + (-25 : ℝ) * s * c ^ 2 + (12 : ℝ) * s * c + ((-7 : ℝ) / 4) * s + (-16 : ℝ) * c ^ 3
          + ((33 : ℝ) / 2) * c ^ 2 + ((-27 : ℝ) / 4) * c + ((5 : ℝ) / 4)) * hc

/-- Lemma 7 for the pair `(p, m)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_pm(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_pm {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .p .m δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .p .m h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-408 : ℝ) * s * c + (-128 : ℝ) * s + (320 : ℝ) * c + (100 : ℝ)))
    (γ₁ := ((2192 : ℝ) * s * c + (672 : ℝ) * s + (-972 : ℝ) * c + (-292 : ℝ)))
    (γ₂ := ((-2448 : ℝ) * s * c + (-768 : ℝ) * s + (1920 : ℝ) * c + (600 : ℝ)))
    (γ₃ := ((2192 : ℝ) * s * c + (672 : ℝ) * s + (-972 : ℝ) * c + (-292 : ℝ)))
    (γ₄ := ((-408 : ℝ) * s * c + (-128 : ℝ) * s + (320 : ℝ) * c + (100 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((408 : ℝ) * a ^ 2 * s * c ^ 5 + (-688 : ℝ) * a ^ 2 * s * c ^ 4
          + (356 : ℝ) * a ^ 2 * s * c ^ 3 + (-12 : ℝ) * a ^ 2 * s * c ^ 2
          + ((-77 : ℝ) / 2) * a ^ 2 * s * c + (8 : ℝ) * a ^ 2 * s + (-320 : ℝ) * a ^ 2 * c ^ 5
          + (540 : ℝ) * a ^ 2 * c ^ 4 + (-280 : ℝ) * a ^ 2 * c ^ 3 + (10 : ℝ) * a ^ 2 * c ^ 2
          + (30 : ℝ) * a ^ 2 * c + ((-25 : ℝ) / 4) * a ^ 2
          + (-3264 : ℝ) * a * b * s ^ 2 * c ^ 5 + (3872 : ℝ) * a * b * s ^ 2 * c ^ 4
          + (-912 : ℝ) * a * b * s ^ 2 * c ^ 3 + (-360 : ℝ) * a * b * s ^ 2 * c ^ 2
          + (128 : ℝ) * a * b * s ^ 2 * c + (2560 : ℝ) * a * b * s * c ^ 5
          + (-5232 : ℝ) * a * b * s * c ^ 4 + (3336 : ℝ) * a * b * s * c ^ 3
          + (-356 : ℝ) * a * b * s * c ^ 2 + (-330 : ℝ) * a * b * s * c + (84 : ℝ) * a * b * s
          + (972 : ℝ) * a * b * c ^ 4 + (-1166 : ℝ) * a * b * c ^ 3
          + (291 : ℝ) * a * b * c ^ 2 + ((195 : ℝ) / 2) * a * b * c + ((-73 : ℝ) / 2) * a * b
          + (9792 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5 + (-6720 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4
          + (-624 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3 + (768 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2
          + (-7680 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5 + (18432 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4
          + (-8640 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3 + (-1344 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2
          + (1008 : ℝ) * b ^ 2 * s ^ 2 * c + (-408 : ℝ) * b ^ 2 * s * c ^ 5
          + (-5144 : ℝ) * b ^ 2 * s * c ^ 4 + (6172 : ℝ) * b ^ 2 * s * c ^ 3
          + (-1374 : ℝ) * b ^ 2 * s * c ^ 2 + ((-1111 : ℝ) / 2) * b ^ 2 * s * c
          + (184 : ℝ) * b ^ 2 * s + (320 : ℝ) * b ^ 2 * c ^ 5 + (-540 : ℝ) * b ^ 2 * c ^ 4
          + (-1640 : ℝ) * b ^ 2 * c ^ 3 + (1310 : ℝ) * b ^ 2 * c ^ 2 + (90 : ℝ) * b ^ 2 * c
          + ((-575 : ℝ) / 4) * b ^ 2 + (-2 : ℝ) * s ^ 3 * c ^ 3 + (-2 : ℝ) * s ^ 3 * c ^ 2
          + (8 : ℝ) * s ^ 2 * c ^ 4 + (12 : ℝ) * s ^ 2 * c ^ 3 + (2 : ℝ) * s ^ 2 * c ^ 2
          + (-2 : ℝ) * s ^ 2 * c + (414 : ℝ) * s * c ^ 5 + (-678 : ℝ) * s * c ^ 4
          + (350 : ℝ) * s * c ^ 3 + (-22 : ℝ) * s * c ^ 2 + ((-77 : ℝ) / 2) * s * c
          + (8 : ℝ) * s + (-320 : ℝ) * c ^ 5 + (540 : ℝ) * c ^ 4 + (-280 : ℝ) * c ^ 3
          + (10 : ℝ) * c ^ 2 + (30 : ℝ) * c + ((-25 : ℝ) / 4)) * hab
    + ((-13056 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (2432 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (2048 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (10240 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-28224 : ℝ) * a * b ^ 3 * s * c ^ 4 + (3488 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (4032 : ℝ) * a * b ^ 3 * s * c ^ 2 + (13056 : ℝ) * a * b ^ 3 * c ^ 7
          + (-2432 : ℝ) * a * b ^ 3 * c ^ 6 + (-11840 : ℝ) * a * b ^ 3 * c ^ 5
          + (10224 : ℝ) * a * b ^ 3 * c ^ 4 + (-9160 : ℝ) * a * b ^ 3 * c ^ 3
          + (432 : ℝ) * a * b ^ 3 * c ^ 2 + (1408 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-3264 : ℝ) * a * b * c ^ 5
          + (3884 : ℝ) * a * b * c ^ 4 + (-904 : ℝ) * a * b * c ^ 3
          + (-380 : ℝ) * a * b * c ^ 2 + (128 : ℝ) * a * b * c
          + (6528 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (2048 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-5120 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (15936 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (5376 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-6528 : ℝ) * b ^ 4 * s * c ^ 7
          + (-2048 : ℝ) * b ^ 4 * s * c ^ 6 + (-3264 : ℝ) * b ^ 4 * s * c ^ 5
          + (992 : ℝ) * b ^ 4 * s * c ^ 4 + (8080 : ℝ) * b ^ 4 * s * c ^ 3
          + (2304 : ℝ) * b ^ 4 * s * c ^ 2 + (5120 : ℝ) * b ^ 4 * c ^ 7
          + (-15936 : ℝ) * b ^ 4 * c ^ 6 + (-2816 : ℝ) * b ^ 4 * c ^ 5
          + (-2496 : ℝ) * b ^ 4 * c ^ 4 + (6336 : ℝ) * b ^ 4 * c ^ 3
          + (3328 : ℝ) * b ^ 4 * c ^ 2 + (336 : ℝ) * b ^ 4 * c
          + (9792 : ℝ) * b ^ 2 * s * c ^ 5 + (-6720 : ℝ) * b ^ 2 * s * c ^ 4
          + (-620 : ℝ) * b ^ 2 * s * c ^ 3 + (772 : ℝ) * b ^ 2 * s * c ^ 2
          + (-7680 : ℝ) * b ^ 2 * c ^ 5 + (18416 : ℝ) * b ^ 2 * c ^ 4
          + (-8664 : ℝ) * b ^ 2 * c ^ 3 + (-1348 : ℝ) * b ^ 2 * c ^ 2 + (1012 : ℝ) * b ^ 2 * c
          + (-2 : ℝ) * s * c ^ 3 + (-2 : ℝ) * s * c ^ 2 + (8 : ℝ) * c ^ 4 + (12 : ℝ) * c ^ 3
          + (2 : ℝ) * c ^ 2 + (-2 : ℝ) * c) * hsc
    + ((-2560 : ℝ) * a * b ^ 3 * s * c ^ 5 + (5776 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (3296 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-3664 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (950 : ℝ) * a * b ^ 3 * s * c + (-252 : ℝ) * a * b ^ 3 * s
          + (-3264 : ℝ) * a * b ^ 3 * c ^ 7 + (-1024 : ℝ) * a * b ^ 3 * c ^ 6
          + (4896 : ℝ) * a * b ^ 3 * c ^ 5 + (-972 : ℝ) * a * b ^ 3 * c ^ 4
          + (68 : ℝ) * a * b ^ 3 * c ^ 3 + (1996 : ℝ) * a * b ^ 3 * c ^ 2
          + ((-2671 : ℝ) / 2) * a * b ^ 3 * c + ((219 : ℝ) / 2) * a * b ^ 3
          + (636 : ℝ) * a * b * s * c ^ 3 + (-992 : ℝ) * a * b * s * c ^ 2
          + (502 : ℝ) * a * b * s * c + (-84 : ℝ) * a * b * s + (816 : ℝ) * a * b * c ^ 5
          + (-564 : ℝ) * a * b * c ^ 4 + (-668 : ℝ) * a * b * c ^ 3
          + (836 : ℝ) * a * b * c ^ 2 + ((-597 : ℝ) / 2) * a * b * c + ((73 : ℝ) / 2) * a * b
          + (1632 : ℝ) * b ^ 4 * s * c ^ 7 + (1328 : ℝ) * b ^ 4 * s * c ^ 6
          + (256 : ℝ) * b ^ 4 * s * c ^ 5 + (-300 : ℝ) * b ^ 4 * s * c ^ 4
          + (-2820 : ℝ) * b ^ 4 * s * c ^ 3 + (-527 : ℝ) * b ^ 4 * s * c ^ 2
          + ((-983 : ℝ) / 2) * b ^ 4 * s * c + (56 : ℝ) * b ^ 4 * s
          + (-1280 : ℝ) * b ^ 4 * c ^ 7 + (3344 : ℝ) * b ^ 4 * c ^ 6
          + (3336 : ℝ) * b ^ 4 * c ^ 5 + (-856 : ℝ) * b ^ 4 * c ^ 4
          + (-1962 : ℝ) * b ^ 4 * c ^ 3 + (-2516 : ℝ) * b ^ 4 * c ^ 2
          + ((323 : ℝ) / 2) * b ^ 4 * c + ((-175 : ℝ) / 4) * b ^ 4
          + (-2448 : ℝ) * b ^ 2 * s * c ^ 5 + (456 : ℝ) * b ^ 2 * s * c ^ 4
          + (2012 : ℝ) * b ^ 2 * s * c ^ 3 + (-1872 : ℝ) * b ^ 2 * s * c ^ 2
          + (869 : ℝ) * b ^ 2 * s * c + (-176 : ℝ) * b ^ 2 * s + (1920 : ℝ) * b ^ 2 * c ^ 5
          + (-3644 : ℝ) * b ^ 2 * c ^ 4 + (-936 : ℝ) * b ^ 2 * c ^ 3
          + (3292 : ℝ) * b ^ 2 * c ^ 2 + (-1347 : ℝ) * b ^ 2 * c + ((275 : ℝ) / 2) * b ^ 2
          + (104 : ℝ) * s * c ^ 3 + (-117 : ℝ) * s * c ^ 2 + ((109 : ℝ) / 2) * s * c
          + (-8 : ℝ) * s + (-2 : ℝ) * c ^ 4 + (-84 : ℝ) * c ^ 3 + (94 : ℝ) * c ^ 2
          + ((-81 : ℝ) / 2) * c + ((25 : ℝ) / 4)) * hc

/-- Lemma 7 for the pair `(m, e)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_me(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_me {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .m .e δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .m .e h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    (γ₁ := ((424 : ℝ) * s * c + (124 : ℝ) * s + (-212 : ℝ) * c + (-62 : ℝ)))
    (γ₂ := ((-440 : ℝ) * s * c + (-140 : ℝ) * s + (328 : ℝ) * c + (108 : ℝ)))
    (γ₃ := ((256 : ℝ) * s * c + (76 : ℝ) * s + (-112 : ℝ) * c + (-32 : ℝ)))
    (γ₄ := 0)
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((2 : ℝ) * a ^ 2 * s ^ 3 * c ^ 3 + (2 : ℝ) * a ^ 2 * s ^ 3 * c ^ 2
          + (90 : ℝ) * a ^ 2 * s * c ^ 5 + (-146 : ℝ) * a ^ 2 * s * c ^ 4
          + (76 : ℝ) * a ^ 2 * s * c ^ 3 + (-2 : ℝ) * a ^ 2 * s * c ^ 2
          + ((-17 : ℝ) / 2) * a ^ 2 * s * c + ((7 : ℝ) / 4) * a ^ 2 * s
          + (-60 : ℝ) * a ^ 2 * c ^ 5 + (100 : ℝ) * a ^ 2 * c ^ 4 + (-50 : ℝ) * a ^ 2 * c ^ 3
          + ((25 : ℝ) / 4) * a ^ 2 * c + ((-5 : ℝ) / 4) * a ^ 2
          + (8 : ℝ) * a * b * s ^ 3 * c ^ 3 + (8 : ℝ) * a * b * s ^ 3 * c ^ 2
          + (-704 : ℝ) * a * b * s ^ 2 * c ^ 5 + (832 : ℝ) * a * b * s ^ 2 * c ^ 4
          + (-192 : ℝ) * a * b * s ^ 2 * c ^ 3 + (-80 : ℝ) * a * b * s ^ 2 * c ^ 2
          + (28 : ℝ) * a * b * s ^ 2 * c + (488 : ℝ) * a * b * s * c ^ 5
          + (-976 : ℝ) * a * b * s * c ^ 4 + (632 : ℝ) * a * b * s * c ^ 3
          + (-72 : ℝ) * a * b * s * c ^ 2 + (-60 : ℝ) * a * b * s * c
          + ((31 : ℝ) / 2) * a * b * s + (212 : ℝ) * a * b * c ^ 4
          + (-256 : ℝ) * a * b * c ^ 3 + (66 : ℝ) * a * b * c ^ 2 + (20 : ℝ) * a * b * c
          + ((-31 : ℝ) / 4) * a * b + (8 : ℝ) * b ^ 2 * s ^ 4 * c ^ 2
          + (8 : ℝ) * b ^ 2 * s ^ 4 * c + (2112 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5
          + (-1440 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4 + (-142 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3
          + (170 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2 + (-1440 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5
          + (3504 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4 + (-1680 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3
          + (-228 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (186 : ℝ) * b ^ 2 * s ^ 2 * c
          + (-86 : ℝ) * b ^ 2 * s * c ^ 5 + (-1122 : ℝ) * b ^ 2 * s * c ^ 4
          + (1264 : ℝ) * b ^ 2 * s * c ^ 3 + (-244 : ℝ) * b ^ 2 * s * c ^ 2
          + ((-229 : ℝ) / 2) * b ^ 2 * s * c + ((133 : ℝ) / 4) * b ^ 2 * s
          + (-8 : ℝ) * b ^ 2 * c ^ 6 + (52 : ℝ) * b ^ 2 * c ^ 5 + (-100 : ℝ) * b ^ 2 * c ^ 4
          + (-278 : ℝ) * b ^ 2 * c ^ 3 + (220 : ℝ) * b ^ 2 * c ^ 2
          + ((79 : ℝ) / 4) * b ^ 2 * c + ((-103 : ℝ) / 4) * b ^ 2 + (2 : ℝ) * s ^ 3 * c ^ 3
          + (2 : ℝ) * s ^ 3 * c ^ 2 + (4 : ℝ) * s ^ 2 * c ^ 3 + (2 : ℝ) * s ^ 2 * c ^ 2
          + (-2 : ℝ) * s ^ 2 * c + (90 : ℝ) * s * c ^ 5 + (-142 : ℝ) * s * c ^ 4
          + (72 : ℝ) * s * c ^ 3 + (-10 : ℝ) * s * c ^ 2 + ((-17 : ℝ) / 2) * s * c
          + ((7 : ℝ) / 4) * s + (-60 : ℝ) * c ^ 5 + (100 : ℝ) * c ^ 4 + (-50 : ℝ) * c ^ 3
          + ((25 : ℝ) / 4) * c + ((-5 : ℝ) / 4)) * hab
    + ((-2816 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (512 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (448 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (1920 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-5408 : ℝ) * a * b ^ 3 * s * c ^ 4 + (720 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (728 : ℝ) * a * b ^ 3 * s * c ^ 2 + (2816 : ℝ) * a * b ^ 3 * c ^ 7
          + (-512 : ℝ) * a * b ^ 3 * c ^ 6 + (-2560 : ℝ) * a * b ^ 3 * c ^ 5
          + (2224 : ℝ) * a * b ^ 3 * c ^ 4 + (-1648 : ℝ) * a * b ^ 3 * c ^ 3
          + (28 : ℝ) * a * b ^ 3 * c ^ 2 + (252 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-704 : ℝ) * a * b * c ^ 5 + (832 : ℝ) * a * b * c ^ 4
          + (-188 : ℝ) * a * b * c ^ 3 + (-92 : ℝ) * a * b * c ^ 2 + (28 : ℝ) * a * b * c
          + (1408 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (448 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-960 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (3072 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (992 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-8 : ℝ) * b ^ 4 * s ^ 2 * c ^ 2
          + (-8 : ℝ) * b ^ 4 * s ^ 2 * c + (-1408 : ℝ) * b ^ 4 * s * c ^ 7
          + (-448 : ℝ) * b ^ 4 * s * c ^ 6 + (-704 : ℝ) * b ^ 4 * s * c ^ 5
          + (192 : ℝ) * b ^ 4 * s * c ^ 4 + (1408 : ℝ) * b ^ 4 * s * c ^ 3
          + (392 : ℝ) * b ^ 4 * s * c ^ 2 + (960 : ℝ) * b ^ 4 * c ^ 7
          + (-3072 : ℝ) * b ^ 4 * c ^ 6 + (-512 : ℝ) * b ^ 4 * c ^ 5
          + (-424 : ℝ) * b ^ 4 * c ^ 4 + (1368 : ℝ) * b ^ 4 * c ^ 3
          + (300 : ℝ) * b ^ 4 * c ^ 2 + (-42 : ℝ) * b ^ 4 * c
          + (8 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (8 : ℝ) * b ^ 2 * s ^ 2 * c
          + (2112 : ℝ) * b ^ 2 * s * c ^ 5 + (-1440 : ℝ) * b ^ 2 * s * c ^ 4
          + (-144 : ℝ) * b ^ 2 * s * c ^ 3 + (168 : ℝ) * b ^ 2 * s * c ^ 2
          + (-1440 : ℝ) * b ^ 2 * c ^ 5 + (3496 : ℝ) * b ^ 2 * c ^ 4
          + (-1696 : ℝ) * b ^ 2 * c ^ 3 + (-224 : ℝ) * b ^ 2 * c ^ 2 + (198 : ℝ) * b ^ 2 * c
          + (2 : ℝ) * s * c ^ 3 + (2 : ℝ) * s * c ^ 2 + (4 : ℝ) * c ^ 3 + (2 : ℝ) * c ^ 2
          + (-2 : ℝ) * c) * hsc
    + ((-480 : ℝ) * a * b ^ 3 * s * c ^ 5 + (1112 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (612 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-708 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (149 : ℝ) * a * b ^ 3 * s * c + ((-45 : ℝ) / 2) * a * b ^ 3 * s
          + (-704 : ℝ) * a * b ^ 3 * c ^ 7 + (-224 : ℝ) * a * b ^ 3 * c ^ 6
          + (1056 : ℝ) * a * b ^ 3 * c ^ 5 + (-212 : ℝ) * a * b ^ 3 * c ^ 4
          + (-70 : ℝ) * a * b ^ 3 * c ^ 3 + (408 : ℝ) * a * b ^ 3 * c ^ 2
          + ((-449 : ℝ) / 2) * a * b ^ 3 * c + ((33 : ℝ) / 4) * a * b ^ 3
          + (120 : ℝ) * a * b * s * c ^ 3 + (-188 : ℝ) * a * b * s * c ^ 2
          + (95 : ℝ) * a * b * s * c + ((-31 : ℝ) / 2) * a * b * s + (176 : ℝ) * a * b * c ^ 5
          + (-120 : ℝ) * a * b * c ^ 4 + (-146 : ℝ) * a * b * c ^ 3
          + (180 : ℝ) * a * b * c ^ 2 + ((-127 : ℝ) / 2) * a * b * c + ((31 : ℝ) / 4) * a * b
          + (352 : ℝ) * b ^ 4 * s * c ^ 7 + (288 : ℝ) * b ^ 4 * s * c ^ 6
          + (56 : ℝ) * b ^ 4 * s * c ^ 5 + (-60 : ℝ) * b ^ 4 * s * c ^ 4
          + (-522 : ℝ) * b ^ 4 * s * c ^ 3 + (-45 : ℝ) * b ^ 4 * s * c ^ 2
          + (-117 : ℝ) * b ^ 4 * s * c + ((133 : ℝ) / 4) * b ^ 4 * s
          + (-240 : ℝ) * b ^ 4 * c ^ 7 + (648 : ℝ) * b ^ 4 * c ^ 6 + (632 : ℝ) * b ^ 4 * c ^ 5
          + (-182 : ℝ) * b ^ 4 * c ^ 4 + (-416 : ℝ) * b ^ 4 * c ^ 3
          + ((-819 : ℝ) / 2) * b ^ 4 * c ^ 2 + ((453 : ℝ) / 4) * b ^ 4 * c
          + ((-103 : ℝ) / 4) * b ^ 4 + (-528 : ℝ) * b ^ 2 * s * c ^ 5
          + (96 : ℝ) * b ^ 2 * s * c ^ 4 + (436 : ℝ) * b ^ 2 * s * c ^ 3
          + (-406 : ℝ) * b ^ 2 * s * c ^ 2 + (169 : ℝ) * b ^ 2 * s * c
          + ((-63 : ℝ) / 2) * b ^ 2 * s + (360 : ℝ) * b ^ 2 * c ^ 5
          + (-696 : ℝ) * b ^ 2 * c ^ 4 + (-166 : ℝ) * b ^ 2 * c ^ 3
          + (623 : ℝ) * b ^ 2 * c ^ 2 + ((-521 : ℝ) / 2) * b ^ 2 * c + ((49 : ℝ) / 2) * b ^ 2
          + (22 : ℝ) * s * c ^ 3 + (-25 : ℝ) * s * c ^ 2 + (12 : ℝ) * s * c
          + ((-7 : ℝ) / 4) * s + (-16 : ℝ) * c ^ 3 + ((33 : ℝ) / 2) * c ^ 2
          + ((-27 : ℝ) / 4) * c + ((5 : ℝ) / 4)) * hc

/-- Lemma 7 for the pair `(m, p)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_mp(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_mp {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .m .p δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .m .p h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    (γ₁ := ((424 : ℝ) * s * c + (124 : ℝ) * s + (-212 : ℝ) * c + (-62 : ℝ)))
    (γ₂ := ((-528 : ℝ) * s * c + (-168 : ℝ) * s + (360 : ℝ) * c + (120 : ℝ)))
    (γ₃ := ((424 : ℝ) * s * c + (124 : ℝ) * s + (-212 : ℝ) * c + (-62 : ℝ)))
    (γ₄ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((88 : ℝ) * a ^ 2 * s * c ^ 5 + (-148 : ℝ) * a ^ 2 * s * c ^ 4
          + (76 : ℝ) * a ^ 2 * s * c ^ 3 + (-2 : ℝ) * a ^ 2 * s * c ^ 2
          + ((-17 : ℝ) / 2) * a ^ 2 * s * c + ((7 : ℝ) / 4) * a ^ 2 * s
          + (-60 : ℝ) * a ^ 2 * c ^ 5 + (100 : ℝ) * a ^ 2 * c ^ 4 + (-50 : ℝ) * a ^ 2 * c ^ 3
          + ((25 : ℝ) / 4) * a ^ 2 * c + ((-5 : ℝ) / 4) * a ^ 2
          + (-704 : ℝ) * a * b * s ^ 2 * c ^ 5 + (832 : ℝ) * a * b * s ^ 2 * c ^ 4
          + (-192 : ℝ) * a * b * s ^ 2 * c ^ 3 + (-80 : ℝ) * a * b * s ^ 2 * c ^ 2
          + (28 : ℝ) * a * b * s ^ 2 * c + (480 : ℝ) * a * b * s * c ^ 5
          + (-984 : ℝ) * a * b * s * c ^ 4 + (632 : ℝ) * a * b * s * c ^ 3
          + (-72 : ℝ) * a * b * s * c ^ 2 + (-60 : ℝ) * a * b * s * c
          + ((31 : ℝ) / 2) * a * b * s + (212 : ℝ) * a * b * c ^ 4
          + (-256 : ℝ) * a * b * c ^ 3 + (66 : ℝ) * a * b * c ^ 2 + (20 : ℝ) * a * b * c
          + ((-31 : ℝ) / 4) * a * b + (2112 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5
          + (-1440 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4 + (-144 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3
          + (168 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2 + (-1440 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5
          + (3504 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4 + (-1680 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3
          + (-228 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2 + (186 : ℝ) * b ^ 2 * s ^ 2 * c
          + (-88 : ℝ) * b ^ 2 * s * c ^ 5 + (-1124 : ℝ) * b ^ 2 * s * c ^ 4
          + (1352 : ℝ) * b ^ 2 * s * c ^ 3 + (-304 : ℝ) * b ^ 2 * s * c ^ 2
          + ((-241 : ℝ) / 2) * b ^ 2 * s * c + ((161 : ℝ) / 4) * b ^ 2 * s
          + (60 : ℝ) * b ^ 2 * c ^ 5 + (-100 : ℝ) * b ^ 2 * c ^ 4 + (-310 : ℝ) * b ^ 2 * c ^ 3
          + (240 : ℝ) * b ^ 2 * c ^ 2 + ((95 : ℝ) / 4) * b ^ 2 * c + ((-115 : ℝ) / 4) * b ^ 2
          + (2 : ℝ) * s ^ 3 * c ^ 3 + (2 : ℝ) * s ^ 3 * c ^ 2 + (4 : ℝ) * s ^ 2 * c ^ 3
          + (2 : ℝ) * s ^ 2 * c ^ 2 + (-2 : ℝ) * s ^ 2 * c + (90 : ℝ) * s * c ^ 5
          + (-142 : ℝ) * s * c ^ 4 + (74 : ℝ) * s * c ^ 3 + (-8 : ℝ) * s * c ^ 2
          + ((-17 : ℝ) / 2) * s * c + ((7 : ℝ) / 4) * s + (-60 : ℝ) * c ^ 5
          + (100 : ℝ) * c ^ 4 + (-50 : ℝ) * c ^ 3 + ((25 : ℝ) / 4) * c + ((-5 : ℝ) / 4)) * hab
    + ((-2816 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (512 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (448 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (1920 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-5408 : ℝ) * a * b ^ 3 * s * c ^ 4 + (736 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (744 : ℝ) * a * b ^ 3 * s * c ^ 2 + (2816 : ℝ) * a * b ^ 3 * c ^ 7
          + (-512 : ℝ) * a * b ^ 3 * c ^ 6 + (-2560 : ℝ) * a * b ^ 3 * c ^ 5
          + (2224 : ℝ) * a * b ^ 3 * c ^ 4 + (-2000 : ℝ) * a * b ^ 3 * c ^ 3
          + (92 : ℝ) * a * b ^ 3 * c ^ 2 + (308 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-704 : ℝ) * a * b * c ^ 5 + (836 : ℝ) * a * b * c ^ 4
          + (-184 : ℝ) * a * b * c ^ 3 + (-92 : ℝ) * a * b * c ^ 2 + (28 : ℝ) * a * b * c
          + (1408 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (448 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-960 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (3072 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (992 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-1408 : ℝ) * b ^ 4 * s * c ^ 7
          + (-448 : ℝ) * b ^ 4 * s * c ^ 6 + (-704 : ℝ) * b ^ 4 * s * c ^ 5
          + (192 : ℝ) * b ^ 4 * s * c ^ 4 + (1760 : ℝ) * b ^ 4 * s * c ^ 3
          + (504 : ℝ) * b ^ 4 * s * c ^ 2 + (960 : ℝ) * b ^ 4 * c ^ 7
          + (-3072 : ℝ) * b ^ 4 * c ^ 6 + (-512 : ℝ) * b ^ 4 * c ^ 5
          + (-432 : ℝ) * b ^ 4 * c ^ 4 + (1232 : ℝ) * b ^ 4 * c ^ 3
          + (596 : ℝ) * b ^ 4 * c ^ 2 + (62 : ℝ) * b ^ 4 * c + (2112 : ℝ) * b ^ 2 * s * c ^ 5
          + (-1440 : ℝ) * b ^ 2 * s * c ^ 4 + (-148 : ℝ) * b ^ 2 * s * c ^ 3
          + (164 : ℝ) * b ^ 2 * s * c ^ 2 + (-1440 : ℝ) * b ^ 2 * c ^ 5
          + (3504 : ℝ) * b ^ 2 * c ^ 4 + (-1688 : ℝ) * b ^ 2 * c ^ 3
          + (-232 : ℝ) * b ^ 2 * c ^ 2 + (190 : ℝ) * b ^ 2 * c + (2 : ℝ) * s * c ^ 3
          + (2 : ℝ) * s * c ^ 2 + (4 : ℝ) * c ^ 3 + (2 : ℝ) * c ^ 2 + (-2 : ℝ) * c) * hsc
    + ((-480 : ℝ) * a * b ^ 3 * s * c ^ 5 + (1112 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (612 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-708 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (185 : ℝ) * a * b ^ 3 * s * c + ((-93 : ℝ) / 2) * a * b ^ 3 * s
          + (-704 : ℝ) * a * b ^ 3 * c ^ 7 + (-224 : ℝ) * a * b ^ 3 * c ^ 6
          + (1056 : ℝ) * a * b ^ 3 * c ^ 5 + (-212 : ℝ) * a * b ^ 3 * c ^ 4
          + (18 : ℝ) * a * b ^ 3 * c ^ 3 + (436 : ℝ) * a * b ^ 3 * c ^ 2
          + ((-581 : ℝ) / 2) * a * b ^ 3 * c + ((93 : ℝ) / 4) * a * b ^ 3
          + (120 : ℝ) * a * b * s * c ^ 3 + (-188 : ℝ) * a * b * s * c ^ 2
          + (95 : ℝ) * a * b * s * c + ((-31 : ℝ) / 2) * a * b * s + (176 : ℝ) * a * b * c ^ 5
          + (-120 : ℝ) * a * b * c ^ 4 + (-146 : ℝ) * a * b * c ^ 3
          + (180 : ℝ) * a * b * c ^ 2 + ((-127 : ℝ) / 2) * a * b * c + ((31 : ℝ) / 4) * a * b
          + (352 : ℝ) * b ^ 4 * s * c ^ 7 + (288 : ℝ) * b ^ 4 * s * c ^ 6
          + (56 : ℝ) * b ^ 4 * s * c ^ 5 + (-60 : ℝ) * b ^ 4 * s * c ^ 4
          + (-610 : ℝ) * b ^ 4 * s * c ^ 3 + (-117 : ℝ) * b ^ 4 * s * c ^ 2
          + (-109 : ℝ) * b ^ 4 * s * c + ((49 : ℝ) / 4) * b ^ 4 * s
          + (-240 : ℝ) * b ^ 4 * c ^ 7 + (648 : ℝ) * b ^ 4 * c ^ 6 + (632 : ℝ) * b ^ 4 * c ^ 5
          + (-182 : ℝ) * b ^ 4 * c ^ 4 + (-384 : ℝ) * b ^ 4 * c ^ 3
          + ((-939 : ℝ) / 2) * b ^ 4 * c ^ 2 + ((157 : ℝ) / 4) * b ^ 4 * c
          + ((-35 : ℝ) / 4) * b ^ 4 + (-528 : ℝ) * b ^ 2 * s * c ^ 5
          + (96 : ℝ) * b ^ 2 * s * c ^ 4 + (436 : ℝ) * b ^ 2 * s * c ^ 3
          + (-406 : ℝ) * b ^ 2 * s * c ^ 2 + (189 : ℝ) * b ^ 2 * s * c
          + ((-77 : ℝ) / 2) * b ^ 2 * s + (360 : ℝ) * b ^ 2 * c ^ 5
          + (-696 : ℝ) * b ^ 2 * c ^ 4 + (-166 : ℝ) * b ^ 2 * c ^ 3
          + (627 : ℝ) * b ^ 2 * c ^ 2 + ((-525 : ℝ) / 2) * b ^ 2 * c + ((55 : ℝ) / 2) * b ^ 2
          + (22 : ℝ) * s * c ^ 3 + (-25 : ℝ) * s * c ^ 2 + (12 : ℝ) * s * c
          + ((-7 : ℝ) / 4) * s + (-16 : ℝ) * c ^ 3 + ((33 : ℝ) / 2) * c ^ 2
          + ((-27 : ℝ) / 4) * c + ((5 : ℝ) / 4)) * hc

/-- Lemma 7 for the pair `(m, m)`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_mm(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_mm {δ : ℝ} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .m .m δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .m .m h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := ((-408 : ℝ) * s * c + (-128 : ℝ) * s + (320 : ℝ) * c + (100 : ℝ)))
    (γ₁ := ((1728 : ℝ) * s * c + (528 : ℝ) * s + (-772 : ℝ) * c + (-232 : ℝ)))
    (γ₂ := ((-1488 : ℝ) * s * c + (-468 : ℝ) * s + (1140 : ℝ) * c + (360 : ℝ)))
    (γ₃ := ((888 : ℝ) * s * c + (268 : ℝ) * s + (-412 : ℝ) * c + (-122 : ℝ)))
    (γ₄ := ((-88 : ℝ) * s * c + (-28 : ℝ) * s + (60 : ℝ) * c + (20 : ℝ)))
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + ((408 : ℝ) * a ^ 2 * s * c ^ 5 + (-688 : ℝ) * a ^ 2 * s * c ^ 4
          + (356 : ℝ) * a ^ 2 * s * c ^ 3 + (-12 : ℝ) * a ^ 2 * s * c ^ 2
          + ((-77 : ℝ) / 2) * a ^ 2 * s * c + (8 : ℝ) * a ^ 2 * s + (-320 : ℝ) * a ^ 2 * c ^ 5
          + (540 : ℝ) * a ^ 2 * c ^ 4 + (-280 : ℝ) * a ^ 2 * c ^ 3 + (10 : ℝ) * a ^ 2 * c ^ 2
          + (30 : ℝ) * a ^ 2 * c + ((-25 : ℝ) / 4) * a ^ 2
          + (-3264 : ℝ) * a * b * s ^ 2 * c ^ 5 + (3872 : ℝ) * a * b * s ^ 2 * c ^ 4
          + (-912 : ℝ) * a * b * s ^ 2 * c ^ 3 + (-360 : ℝ) * a * b * s ^ 2 * c ^ 2
          + (128 : ℝ) * a * b * s ^ 2 * c + (2560 : ℝ) * a * b * s * c ^ 5
          + (-4768 : ℝ) * a * b * s * c ^ 4 + (2784 : ℝ) * a * b * s * c ^ 3
          + (-224 : ℝ) * a * b * s * c ^ 2 + (-280 : ℝ) * a * b * s * c + (66 : ℝ) * a * b * s
          + (772 : ℝ) * a * b * c ^ 4 + (-926 : ℝ) * a * b * c ^ 3 + (231 : ℝ) * a * b * c ^ 2
          + ((155 : ℝ) / 2) * a * b * c + (-29 : ℝ) * a * b
          + (9792 : ℝ) * b ^ 2 * s ^ 3 * c ^ 5 + (-6720 : ℝ) * b ^ 2 * s ^ 3 * c ^ 4
          + (-624 : ℝ) * b ^ 2 * s ^ 3 * c ^ 3 + (768 : ℝ) * b ^ 2 * s ^ 3 * c ^ 2
          + (-7680 : ℝ) * b ^ 2 * s ^ 2 * c ^ 5 + (15648 : ℝ) * b ^ 2 * s ^ 2 * c ^ 4
          + (-6720 : ℝ) * b ^ 2 * s ^ 2 * c ^ 3 + (-1176 : ℝ) * b ^ 2 * s ^ 2 * c ^ 2
          + (792 : ℝ) * b ^ 2 * s ^ 2 * c + (-408 : ℝ) * b ^ 2 * s * c ^ 5
          + (-3944 : ℝ) * b ^ 2 * s * c ^ 4 + (4372 : ℝ) * b ^ 2 * s * c ^ 3
          + (-774 : ℝ) * b ^ 2 * s * c ^ 2 + ((-811 : ℝ) / 2) * b ^ 2 * s * c
          + (109 : ℝ) * b ^ 2 * s + (320 : ℝ) * b ^ 2 * c ^ 5 + (-540 : ℝ) * b ^ 2 * c ^ 4
          + (-860 : ℝ) * b ^ 2 * c ^ 3 + (770 : ℝ) * b ^ 2 * c ^ 2 + (45 : ℝ) * b ^ 2 * c
          + ((-335 : ℝ) / 4) * b ^ 2 + (-2 : ℝ) * s ^ 3 * c ^ 3 + (-2 : ℝ) * s ^ 3 * c ^ 2
          + (8 : ℝ) * s ^ 2 * c ^ 4 + (12 : ℝ) * s ^ 2 * c ^ 3 + (2 : ℝ) * s ^ 2 * c ^ 2
          + (-2 : ℝ) * s ^ 2 * c + (414 : ℝ) * s * c ^ 5 + (-678 : ℝ) * s * c ^ 4
          + (350 : ℝ) * s * c ^ 3 + (-22 : ℝ) * s * c ^ 2 + ((-77 : ℝ) / 2) * s * c
          + (8 : ℝ) * s + (-320 : ℝ) * c ^ 5 + (540 : ℝ) * c ^ 4 + (-280 : ℝ) * c ^ 3
          + (10 : ℝ) * c ^ 2 + (30 : ℝ) * c + ((-25 : ℝ) / 4)) * hab
    + ((-13056 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 5 + (2432 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 4
          + (2048 : ℝ) * a * b ^ 3 * s ^ 2 * c ^ 3 + (10240 : ℝ) * a * b ^ 3 * s * c ^ 5
          + (-22656 : ℝ) * a * b ^ 3 * s * c ^ 4 + (2432 : ℝ) * a * b ^ 3 * s * c ^ 3
          + (3168 : ℝ) * a * b ^ 3 * s * c ^ 2 + (13056 : ℝ) * a * b ^ 3 * c ^ 7
          + (-2432 : ℝ) * a * b ^ 3 * c ^ 6 + (-11840 : ℝ) * a * b ^ 3 * c ^ 5
          + (7824 : ℝ) * a * b ^ 3 * c ^ 4 + (-4840 : ℝ) * a * b ^ 3 * c ^ 3
          + (72 : ℝ) * a * b ^ 3 * c ^ 2 + (808 : ℝ) * a * b ^ 3 * c
          + (8 : ℝ) * a * b * s * c ^ 3 + (8 : ℝ) * a * b * s * c ^ 2
          + (-4 : ℝ) * a * b * s * c + (-3264 : ℝ) * a * b * c ^ 5
          + (3884 : ℝ) * a * b * c ^ 4 + (-896 : ℝ) * a * b * c ^ 3
          + (-372 : ℝ) * a * b * c ^ 2 + (128 : ℝ) * a * b * c
          + (6528 : ℝ) * b ^ 4 * s ^ 3 * c ^ 5 + (2048 : ℝ) * b ^ 4 * s ^ 3 * c ^ 4
          + (-5120 : ℝ) * b ^ 4 * s ^ 2 * c ^ 5 + (12224 : ℝ) * b ^ 4 * s ^ 2 * c ^ 4
          + (4224 : ℝ) * b ^ 4 * s ^ 2 * c ^ 3 + (-6528 : ℝ) * b ^ 4 * s * c ^ 7
          + (-2048 : ℝ) * b ^ 4 * s * c ^ 6 + (-3264 : ℝ) * b ^ 4 * s * c ^ 5
          + (2592 : ℝ) * b ^ 4 * s * c ^ 4 + (4720 : ℝ) * b ^ 4 * s * c ^ 3
          + (1104 : ℝ) * b ^ 4 * s * c ^ 2 + (5120 : ℝ) * b ^ 4 * c ^ 7
          + (-12224 : ℝ) * b ^ 4 * c ^ 6 + (-1664 : ℝ) * b ^ 4 * c ^ 5
          + (-3424 : ℝ) * b ^ 4 * c ^ 4 + (6384 : ℝ) * b ^ 4 * c ^ 3
          + (1512 : ℝ) * b ^ 4 * c ^ 2 + (-256 : ℝ) * b ^ 4 * c
          + (9792 : ℝ) * b ^ 2 * s * c ^ 5 + (-6720 : ℝ) * b ^ 2 * s * c ^ 4
          + (-620 : ℝ) * b ^ 2 * s * c ^ 3 + (772 : ℝ) * b ^ 2 * s * c ^ 2
          + (-7680 : ℝ) * b ^ 2 * c ^ 5 + (15632 : ℝ) * b ^ 2 * c ^ 4
          + (-6744 : ℝ) * b ^ 2 * c ^ 3 + (-1180 : ℝ) * b ^ 2 * c ^ 2 + (796 : ℝ) * b ^ 2 * c
          + (-2 : ℝ) * s * c ^ 3 + (-2 : ℝ) * s * c ^ 2 + (8 : ℝ) * c ^ 4 + (12 : ℝ) * c ^ 3
          + (2 : ℝ) * c ^ 2 + (-2 : ℝ) * c) * hsc
    + ((-2560 : ℝ) * a * b ^ 3 * s * c ^ 5 + (4384 : ℝ) * a * b ^ 3 * s * c ^ 4
          + (2864 : ℝ) * a * b ^ 3 * s * c ^ 3 + (-2736 : ℝ) * a * b ^ 3 * s * c ^ 2
          + (400 : ℝ) * a * b ^ 3 * s * c + (-68 : ℝ) * a * b ^ 3 * s
          + (-3264 : ℝ) * a * b ^ 3 * c ^ 7 + (-1024 : ℝ) * a * b ^ 3 * c ^ 6
          + (4896 : ℝ) * a * b ^ 3 * c ^ 5 + (-372 : ℝ) * a * b ^ 3 * c ^ 4
          + (-712 : ℝ) * a * b ^ 3 * c ^ 3 + (1296 : ℝ) * a * b ^ 3 * c ^ 2
          + ((-1421 : ℝ) / 2) * a * b ^ 3 * c + (32 : ℝ) * a * b ^ 3
          + (636 : ℝ) * a * b * s * c ^ 3 + (-880 : ℝ) * a * b * s * c ^ 2
          + (416 : ℝ) * a * b * s * c + (-66 : ℝ) * a * b * s + (816 : ℝ) * a * b * c ^ 5
          + (-564 : ℝ) * a * b * c ^ 4 + (-672 : ℝ) * a * b * c ^ 3
          + (780 : ℝ) * a * b * c ^ 2 + ((-527 : ℝ) / 2) * a * b * c + (29 : ℝ) * a * b
          + (1632 : ℝ) * b ^ 4 * s * c ^ 7 + (1328 : ℝ) * b ^ 4 * s * c ^ 6
          + (256 : ℝ) * b ^ 4 * s * c ^ 5 + (-700 : ℝ) * b ^ 4 * s * c ^ 4
          + (-2180 : ℝ) * b ^ 4 * s * c ^ 3 + (93 : ℝ) * b ^ 4 * s * c ^ 2
          + ((-823 : ℝ) / 2) * b ^ 4 * s * c + (81 : ℝ) * b ^ 4 * s
          + (-1280 : ℝ) * b ^ 4 * c ^ 7 + (2416 : ℝ) * b ^ 4 * c ^ 6
          + (2584 : ℝ) * b ^ 4 * c ^ 5 + (-304 : ℝ) * b ^ 4 * c ^ 4
          + (-1598 : ℝ) * b ^ 4 * c ^ 3 + (-1974 : ℝ) * b ^ 4 * c ^ 2
          + ((977 : ℝ) / 2) * b ^ 4 * c + ((-255 : ℝ) / 4) * b ^ 4
          + (-2448 : ℝ) * b ^ 2 * s * c ^ 5 + (456 : ℝ) * b ^ 2 * s * c ^ 4
          + (2012 : ℝ) * b ^ 2 * s * c ^ 3 + (-1572 : ℝ) * b ^ 2 * s * c ^ 2
          + (569 : ℝ) * b ^ 2 * s * c + (-101 : ℝ) * b ^ 2 * s + (1920 : ℝ) * b ^ 2 * c ^ 5
          + (-2948 : ℝ) * b ^ 2 * c ^ 4 + (-1068 : ℝ) * b ^ 2 * c ^ 3
          + (2662 : ℝ) * b ^ 2 * c ^ 2 + (-966 : ℝ) * b ^ 2 * c + ((155 : ℝ) / 2) * b ^ 2
          + (104 : ℝ) * s * c ^ 3 + (-117 : ℝ) * s * c ^ 2 + ((109 : ℝ) / 2) * s * c
          + (-8 : ℝ) * s + (-2 : ℝ) * c ^ 4 + (-84 : ℝ) * c ^ 3 + (94 : ℝ) * c ^ 2
          + ((-81 : ℝ) / 2) * c + ((25 : ℝ) / 4)) * hc

/-- **Lemma 7 of the page, proved.** -/
theorem lemma7_holds : Lemma7 := by
  intro δ hδ X Y
  obtain ⟨h0, h1⟩ := hδ
  cases X <;> cases Y
  · exact lemma7_ee h0 h1
  · exact lemma7_ep h0 h1
  · exact lemma7_em h0 h1
  · exact lemma7_pe h0 h1
  · exact lemma7_pp h0 h1
  · exact lemma7_pm h0 h1
  · exact lemma7_me h0 h1
  · exact lemma7_mp h0 h1
  · exact lemma7_mm h0 h1

/-- **Theorem 1 (4/5/2).** Two unit squares with disjoint interiors fit in the regular pentagon of
side `s` if and only if `s ≥ s* = (4 + tan 36°) tan 18° = 1.5357…`. No hypotheses. -/
theorem two_squares_in_pentagon_thm (s : ℝ) :
    (∃ (c₁ : ℝ × ℝ) (φ₁ : ℝ) (c₂ : ℝ × ℝ) (φ₂ : ℝ),
      IsPacking (cont 5 s) (piece 4 c₁ φ₁) (piece 4 c₂ φ₂)) ↔ sStar ≤ s :=
  two_squares_in_pentagon lemma7_holds s

end PolyPack.TwoPieces
