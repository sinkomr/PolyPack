import PolyPackProofs.OnePiece.Basic

/-!
# Trigonometric helpers for the per-case checks

The per-case conditions (C2) and (C3) of `docs/proofs/one-piece.md` are inequalities between
cosines of rational multiples of `π`. Most of them follow from the monotonicity of `cos` on
`[0, π]` after reduction modulo `2π`: `cos_le_of_mod`, applied by the tactic `cos_le_tac`.
-/

open Real

namespace PolyPack.OnePiece

noncomputable section

lemma cos_le_of_reduced {δ y : ℝ} (hδ0 : 0 ≤ δ) (h1 : δ ≤ y)
    (h2 : y ≤ 2 * π - δ) : cos y ≤ cos δ := by
  rcases le_total y π with h | h
  · exact cos_le_cos_of_nonneg_of_le_pi hδ0 h h1
  · have e : cos (2 * π - y) = cos y := by
      have := cos_sub_int_mul_two_pi (-y) (-1)
      rw [cos_neg] at this
      rw [← this]; exact congrArg cos (by push_cast; ring)
    rw [← e]
    exact cos_le_cos_of_nonneg_of_le_pi hδ0 (by linarith) (by linarith)

/-- `cos x ≤ cos δ` whenever `x` reduced modulo `2π` lies in `[δ, 2π - δ]`. -/
lemma cos_le_of_mod {δ x : ℝ} (n : ℤ) (hδ0 : 0 ≤ δ)
    (h1 : δ ≤ x - n * (2 * π)) (h2 : x - n * (2 * π) ≤ 2 * π - δ) : cos x ≤ cos δ := by
  rw [← cos_sub_int_mul_two_pi x n]
  exact cos_le_of_reduced hδ0 h1 h2

lemma cos_eq_of_eq_add {x y : ℝ} (n : ℤ) (h : x = y + n * (2 * π)) : cos x = cos y := by
  rw [h, cos_add_int_mul_two_pi]

lemma cos_eq_of_eq_neg_add {x y : ℝ} (n : ℤ) (h : x = -y + n * (2 * π)) : cos x = cos y := by
  rw [h, cos_add_int_mul_two_pi, cos_neg]

/-- Proves `cos x ≤ cos δ` for explicit `x`, `δ` (rational multiples of `π`) by trying the
reductions of `x` by `0`, `2π` and `-2π`. -/
macro "cos_le_tac" : tactic => `(tactic| first
  | exact PolyPack.OnePiece.cos_le_of_mod 0 (by positivity)
      (by push_cast; linarith [Real.pi_pos]) (by push_cast; linarith [Real.pi_pos])
  | exact PolyPack.OnePiece.cos_le_of_mod 1 (by positivity)
      (by push_cast; linarith [Real.pi_pos]) (by push_cast; linarith [Real.pi_pos])
  | exact PolyPack.OnePiece.cos_le_of_mod (-1) (by positivity)
      (by push_cast; linarith [Real.pi_pos]) (by push_cast; linarith [Real.pi_pos]))

end

end PolyPack.OnePiece
