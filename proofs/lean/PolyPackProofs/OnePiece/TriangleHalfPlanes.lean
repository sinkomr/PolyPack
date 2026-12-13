import PolyPackProofs.OnePiece.TriangleHeptagon

/-!
# The triangle as an intersection of three half-planes

`piece 3 c β` is defined as the convex hull of the three vertices of PolyPack's pose `(c, β)`.
Here it is shown to be the intersection of three half-planes,
`piece 3 c β = container 3 1 c β`: the closed regular triangle of side `1` described exactly as
the containers are (outward normals `e(β - π/2 + 2πj/3)`, inradius `1 / (2 tan(π/3))`).

With this, Theorem 1 for 3/7/1 is restated with both polygons given by half-planes
(`triangle_in_heptagon_halfplanes`).
-/

open Real

namespace PolyPack.OnePiece

noncomputable section

lemma e_shift (β γ : ℝ) :
    e (β + γ) = (cos β * cos γ - sin β * sin γ, sin β * cos γ + cos β * sin γ) := by
  simp only [e, cos_add, sin_add]

lemma cos_sin_7pi6 : cos (7 * π / 6) = -(√3 / 2) ∧ sin (7 * π / 6) = -(1 / 2) := by
  have h : 7 * π / 6 = π / 6 + π := by ring
  rw [h, cos_add_pi, sin_add_pi, cos_pi_div_six, sin_pi_div_six]
  exact ⟨rfl, rfl⟩

lemma cos_sin_11pi6 : cos (11 * π / 6) = √3 / 2 ∧ sin (11 * π / 6) = -(1 / 2) := by
  have h : 11 * π / 6 = -(π / 6) + 2 * π := by ring
  rw [h, cos_add_two_pi, sin_add_two_pi, cos_neg, sin_neg, cos_pi_div_six, sin_pi_div_six]
  exact ⟨rfl, rfl⟩

lemma cos_sin_5pi6 : cos (5 * π / 6) = -(√3 / 2) ∧ sin (5 * π / 6) = 1 / 2 := by
  have h : 5 * π / 6 = π - π / 6 := by ring
  rw [h, cos_pi_sub, sin_pi_sub, cos_pi_div_six, sin_pi_div_six]
  exact ⟨rfl, rfl⟩

lemma tan_pi_div_three_nat : tan (π / ((3 : ℕ) : ℝ)) = √3 := by
  push_cast
  rw [tan_eq_sin_div_cos, sin_pi_div_three, cos_pi_div_three]
  ring

lemma circumR_three' : circumR 3 = √3 / 3 := by
  have h3 : (√3 : ℝ) ≠ 0 := by positivity
  rw [circumR_three, div_eq_div_iff h3 (by norm_num), one_mul]
  exact (Real.mul_self_sqrt (by norm_num : (0 : ℝ) ≤ 3)).symm

/-- Every support value of the triangle in its own half-planes is at most `cos(π/3)`. -/
lemma tri_bound (j k : ℕ) (hj : j < 3) (hk : k < 3) : a 3 3 j k 0 ≤ cos (π / 3) := by
  rw [a_eq]
  simp only [phi]
  interval_cases j <;> interval_cases k <;> push_cast <;> cos_le_tac

lemma pieceVertex3_0 (c : ℝ × ℝ) (β : ℝ) : pieceVertex 3 c β 0 =
    c + circumR 3 • (cos β * 0 - sin β * 1, sin β * 0 + cos β * 1) := by
  unfold pieceVertex
  rw [show β + π / 2 + 2 * π * ((0 : ℕ) : ℝ) / ((3 : ℕ) : ℝ) = β + π / 2 by push_cast; ring,
    e_shift, cos_pi_div_two, sin_pi_div_two]

lemma pieceVertex3_1 (c : ℝ × ℝ) (β : ℝ) : pieceVertex 3 c β 1 =
    c + circumR 3 • (cos β * -(√3 / 2) - sin β * -(1 / 2),
      sin β * -(√3 / 2) + cos β * -(1 / 2)) := by
  unfold pieceVertex
  rw [show β + π / 2 + 2 * π * ((1 : ℕ) : ℝ) / ((3 : ℕ) : ℝ) = β + 7 * π / 6 by push_cast; ring,
    e_shift, cos_sin_7pi6.1, cos_sin_7pi6.2]

lemma pieceVertex3_2 (c : ℝ × ℝ) (β : ℝ) : pieceVertex 3 c β 2 =
    c + circumR 3 • (cos β * (√3 / 2) - sin β * -(1 / 2),
      sin β * (√3 / 2) + cos β * -(1 / 2)) := by
  unfold pieceVertex
  rw [show β + π / 2 + 2 * π * ((2 : ℕ) : ℝ) / ((3 : ℕ) : ℝ) = β + 11 * π / 6 by push_cast; ring,
    e_shift, cos_sin_11pi6.1, cos_sin_11pi6.2]

/-- **The triangle by half-planes.** The closed regular triangle of side `1` with PolyPack pose
`(c, β)` (convex hull of its vertices) is the intersection of the three half-planes
`⟨p - c, e(β - π/2 + 2πj/3)⟩ ≤ 1 / (2 tan(π/3))`, `j = 0, 1, 2`. -/
theorem piece_three_eq (c : ℝ × ℝ) (β : ℝ) : piece 3 c β = container 3 1 c β := by
  have h3 : (√3 : ℝ) ≠ 0 := by positivity
  have h3pos : (0 : ℝ) < √3 := by positivity
  have ha : √3 ^ 2 = 3 := Real.sq_sqrt (by norm_num)
  apply Set.Subset.antisymm
  · rw [piece_subset_container_iff (N := 3) (M := 3) (by norm_num) (by norm_num)]
    have e1 : 1 / (2 * circumR 3 * tan (π / ((3 : ℕ) : ℝ))) = 1 / 2 := by
      rw [circumR_three, tan_pi_div_three_nat, mul_assoc, one_div_mul_cancel h3, mul_one]
    have e2 : (circumR 3)⁻¹ • rot (-β) (c - c) = 0 := by
      rw [sub_self]
      ext <;> simp [rot]
    rw [e1, e2, sub_self, feasible_iff_fin (N := 3) (M := 3) (by norm_num) (by norm_num)]
    intro j k
    rw [zero_add]
    have := tri_bound j k j.isLt k.isLt
    rw [cos_pi_div_three] at this
    exact this
  · intro p hp
    simp only [container, Set.mem_ofPred_eq] at hp
    have hj : ∀ (j : ℕ) (hj : j < 3), dot (p - c)
        (e (β - π / 2 + 2 * π * (j : ℝ) / ((3 : ℕ) : ℝ))) ≤
          1 / (2 * tan (π / ((3 : ℕ) : ℝ))) := fun j hj => hp ⟨j, hj⟩
    have h0 := hj 0 (by norm_num)
    have h1 := hj 1 (by norm_num)
    have h2 := hj 2 (by norm_num)
    rw [tan_pi_div_three_nat] at h0 h1 h2
    rw [show β - π / 2 + 2 * π * ((0 : ℕ) : ℝ) / ((3 : ℕ) : ℝ) = β + -(π / 2) by push_cast; ring,
      e_shift, cos_neg, sin_neg, cos_pi_div_two, sin_pi_div_two] at h0
    rw [show β - π / 2 + 2 * π * ((1 : ℕ) : ℝ) / ((3 : ℕ) : ℝ) = β + π / 6 by push_cast; ring,
      e_shift, cos_pi_div_six, sin_pi_div_six] at h1
    rw [show β - π / 2 + 2 * π * ((2 : ℕ) : ℝ) / ((3 : ℕ) : ℝ) = β + 5 * π / 6 by push_cast; ring,
      e_shift, cos_sin_5pi6.1, cos_sin_5pi6.2] at h2
    simp only [dot, Prod.fst_sub, Prod.snd_sub] at h0 h1 h2
    -- barycentric weights
    set cb := cos β with hcb
    set sb := sin β with hsb
    have hcs : sb ^ 2 + cb ^ 2 = 1 := sin_sq_add_cos_sq β
    set w1 := p.1 - c.1 with hw1
    set w2 := p.2 - c.2 with hw2
    set l0 : ℝ := 1 / 3 + 2 * √3 / 3 * (w1 * (cb * 0 - sb * 1) + w2 * (sb * 0 + cb * 1)) with hl0
    set l1 : ℝ := 1 / 3 + 2 * √3 / 3 * (w1 * (cb * -(√3 / 2) - sb * -(1 / 2)) +
      w2 * (sb * -(√3 / 2) + cb * -(1 / 2))) with hl1
    set l2 : ℝ := 1 / 3 + 2 * √3 / 3 * (w1 * (cb * (√3 / 2) - sb * -(1 / 2)) +
      w2 * (sb * (√3 / 2) + cb * -(1 / 2))) with hl2
    have hinv : √3 * (1 / (2 * √3)) = 1 / 2 := by
      rw [mul_one_div, div_eq_iff (by positivity)]; ring
    have hl0nn : 0 ≤ l0 := by
      have := mul_le_mul_of_nonneg_left h0 h3pos.le
      rw [hl0]; linarith
    have hl1nn : 0 ≤ l1 := by
      have := mul_le_mul_of_nonneg_left h1 h3pos.le
      rw [hl1]; linarith
    have hl2nn : 0 ≤ l2 := by
      have := mul_le_mul_of_nonneg_left h2 h3pos.le
      rw [hl2]; linarith
    have hsum : l0 + l1 + l2 = 1 := by rw [hl0, hl1, hl2]; ring
    let lam : Fin 3 → ℝ := ![l0, l1, l2]
    have hmem : ∑ k, lam k • pieceVertex 3 c β (k : ℕ) ∈ piece 3 c β := by
      apply (convex_convexHull ℝ _).sum_mem
      · intro k _
        fin_cases k
        · exact hl0nn
        · exact hl1nn
        · exact hl2nn
      · rw [Fin.sum_univ_three]; exact hsum
      · intro k _
        exact subset_convexHull ℝ _ ⟨k, rfl⟩
    have heq : ∑ k, lam k • pieceVertex 3 c β (k : ℕ) = p := by
      rw [Fin.sum_univ_three]
      show l0 • pieceVertex 3 c β 0 + l1 • pieceVertex 3 c β 1 + l2 • pieceVertex 3 c β 2 = p
      rw [pieceVertex3_0, pieceVertex3_1, pieceVertex3_2, circumR_three']
      ext
      · simp only [Prod.fst_add, Prod.smul_fst, smul_eq_mul]
        rw [hl0, hl1, hl2]
        linear_combination w1 * hcs +
          (w1 * (sb ^ 2 / 3 + cb ^ 2 / 3 + √3 ^ 2 * cb ^ 2 / 9) + √3 ^ 2 / 9 * w2 * sb * cb) * ha +
          hw1
      · simp only [Prod.snd_add, Prod.smul_snd, smul_eq_mul]
        rw [hl0, hl1, hl2]
        linear_combination w2 * hcs +
          (w2 * (cb ^ 2 / 3 + sb ^ 2 / 3 + √3 ^ 2 * sb ^ 2 / 9) + √3 ^ 2 / 9 * w1 * sb * cb) * ha +
          hw2
    rw [← heq]
    exact hmem

/-- **Theorem 1 for 3/7/1, both polygons given by half-planes.** The least side `s` of a
regular heptagon (closed, any centre `c'` and orientation `φ`, given by its seven half-planes)
containing a regular triangle of side `1` (closed, any centre `c` and rotation `β`, given by its
three half-planes) is `s(3, 7)`, and the triangle with centre `(0, y*/√3)` and rotation `0`
fits in the heptagon of side `s(3, 7)` centred at the origin. -/
theorem triangle_in_heptagon_halfplanes :
    IsLeast {s : ℝ | ∃ (c : ℝ × ℝ) (β : ℝ) (c' : ℝ × ℝ) (φ : ℝ),
        container 3 1 c β ⊆ container 7 s c' φ} s37 ∧
      container 3 1 ((0 : ℝ), y37 / √3) 0 ⊆ container 7 s37 0 0 := by
  have h : ∀ c β, container 3 1 c β = piece 3 c β := fun c β => (piece_three_eq c β).symm
  simp only [h]
  exact triangle_in_heptagon

end

end PolyPack.OnePiece
