import PolyPackProofs.Disks.Two

/-!
# Three disks in a regular polygon

This file formalizes the main steps of `docs/proofs/disks-three.md`.

Notation: `h = π/M`, `k = ⌊M/3⌋`, `θ_M = (2k+1)π/M - π/3`,
`d_M = sin(kπ/M) sin((k+1)π/M) / (sin(π/M) sin θ_M)` and `s₃(M) = tan(π/M) + 1/d_M`.

Main results.
* `three_disks_packing` (Lemma 4, the packing): for every `M ≥ 3`, three disks of diameter 1
  fit in the regular `M`-gon of side `s` whenever `s ≥ s₃(M)`. The centres form an equilateral
  triangle of side 1 with one vertex at a vertex of the inner polygon.
* `three_disks_lower_bound` (Proposition 2, inequality): for every `M ≥ 3`, if three disks fit
  then `s ≥ tan(π/M) + 2 sin(π/M)/√3`.
* `three_disks_dvd_three` (Proposition 2 and Theorem 1 for `3 ∣ M`): for `M` divisible by 3,
  three disks fit iff `s ≥ tan(π/M) + 2 sin(π/M)/√3`; this is unconditional. The cases
  `M = 3` and `M = 6` are `three_disks_triangle` (`1 + √3`) and `three_disks_hexagon` (`2/√3`).
* `three_disks_of_isosceles` (Theorem 1): for every `M ≥ 4`, assuming the isosceles lemma
  (Lemma 8) for that `M`, three disks fit iff `s ≥ s₃(M)`. The proof formalizes Lemmas 3, 4, 5,
  6 and 7 and the argument of Section 5 (including `d_M > 1`); Lemma 8 is the explicit hypothesis
  `IsoscelesByBisection M`, which the paper establishes by an exact and interval-arithmetic
  computation for `M ∈ {4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20}`.
* `three_disks_pentagon`, `three_disks_heptagon`, `three_disks_octagon`: the problems 0/5/3,
  0/7/3 and 0/8/3 with their closed forms, under the same hypothesis; the packings
  (`s ≥` the value implies the disks fit) are unconditional.
-/

noncomputable section

open Real Metric Set

namespace PolyPack.Disks

/-! ## Plane helpers -/

lemma ext2 {x y : Pt} (h0 : x 0 = y 0) (h1 : x 1 = y 1) : x = y := by
  rw [← pt_eta x, ← pt_eta y, h0, h1]

lemma pt_eq_smul (a b : ℝ) : pt a b = a • pt 1 0 + b • pt 0 1 := by
  apply ext2 <;> simp

lemma continuous_pt {X : Type*} [TopologicalSpace X] {F G : X → ℝ} (hF : Continuous F)
    (hG : Continuous G) : Continuous fun x => pt (F x) (G x) := by
  have e : (fun x => pt (F x) (G x)) = fun x => F x • pt 1 0 + G x • pt 0 1 :=
    funext fun x => pt_eq_smul _ _
  rw [e]
  exact (hF.smul continuous_const).add (hG.smul continuous_const)

lemma pt_ne_zero {a b : ℝ} (h : a ≠ 0 ∨ b ≠ 0) : pt a b ≠ 0 := by
  intro h0
  have e0 := congrArg (fun v : Pt => v 0) h0
  have e1 := congrArg (fun v : Pt => v 1) h0
  simp only [pt_zero, pt_one, PiLp.zero_apply] at e0 e1
  rcases h with h | h
  · exact h e0
  · exact h e1

lemma proj_smul (α k : ℝ) (x : Pt) : proj α (k • x) = k * proj α x := by
  simp only [proj, PiLp.smul_apply, smul_eq_mul]
  ring

lemma smul_mem_polyH {M : ℕ} {ρ k : ℝ} {x : Pt} (hk : 0 ≤ k) (hx : x ∈ polyH M ρ) :
    k • x ∈ polyH M (k * ρ) := fun w => by
  rw [proj_smul]
  exact mul_le_mul_of_nonneg_left (hx w) hk

lemma polyH_mono {M : ℕ} {ρ ρ' : ℝ} (h : ρ ≤ ρ') : polyH M ρ ⊆ polyH M ρ' :=
  fun _ hx w => (hx w).trans h

lemma proj_two (α R γ L ψ : ℝ) :
    proj α (pt (R * cos γ + L * cos ψ) (R * sin γ + L * sin ψ))
      = R * cos (γ - α) + L * cos (ψ - α) := by
  simp only [proj, pt_zero, pt_one, cos_sub]
  ring

/-- The squared distance in the orthonormal frame of angles `α`, `α + π/2`. -/
lemma dist_sq_frame (α : ℝ) (x y : Pt) :
    dist x y ^ 2 = (proj α x - proj α y) ^ 2
      + (proj (α + π / 2) x - proj (α + π / 2) y) ^ 2 := by
  rw [dist_sq_eq]
  simp only [proj, cos_add_pi_div_two, sin_add_pi_div_two]
  linear_combination (-((x 0 - y 0) ^ 2 + (x 1 - y 1) ^ 2)) * sin_sq_add_cos_sq α

lemma dist_towards (p a : Pt) {t : ℝ} (ht : 0 ≤ t) :
    dist p (pt ((1 - t) * p 0 + t * a 0) ((1 - t) * p 1 + t * a 1)) = t * dist p a := by
  rw [dist_eq_sqrt, dist_eq_sqrt]
  simp only [pt_zero, pt_one]
  have e : (p 0 - ((1 - t) * p 0 + t * a 0)) ^ 2 + (p 1 - ((1 - t) * p 1 + t * a 1)) ^ 2
      = t ^ 2 * ((p 0 - a 0) ^ 2 + (p 1 - a 1) ^ 2) := by ring
  rw [e, Real.sqrt_mul (sq_nonneg t), Real.sqrt_sq ht]

lemma dist_sq_towards (p a b : Pt) (s t : ℝ) :
    dist (pt ((1 - s) * p 0 + s * a 0) ((1 - s) * p 1 + s * a 1))
      (pt ((1 - t) * p 0 + t * b 0) ((1 - t) * p 1 + t * b 1)) ^ 2
    = (s * (a 0 - p 0) - t * (b 0 - p 0)) ^ 2 + (s * (a 1 - p 1) - t * (b 1 - p 1)) ^ 2 := by
  rw [dist_sq_eq]
  simp only [pt_zero, pt_one]
  ring

/-! ## Topology of the polygon -/

lemma mem_interior_polyH {M : ℕ} {ρ : ℝ} {x : Pt} :
    x ∈ interior (polyH M ρ) ↔ ∀ w : Fin M, proj (wallAngle M (w : ℕ)) x < ρ := by
  constructor
  · intro hx w
    rw [mem_interior_iff_mem_nhds, Metric.mem_nhds_iff] at hx
    obtain ⟨ε, hε, hball⟩ := hx
    have hp : pt (x 0 + ε / 2 * cos (wallAngle M (w : ℕ)))
        (x 1 + ε / 2 * sin (wallAngle M (w : ℕ))) ∈ ball x ε := by
      rw [mem_ball, dist_comm]
      have := dist_polar (x 0) (x 1) (ε / 2) (wallAngle M (w : ℕ)) (by positivity)
      rw [pt_eta] at this
      rw [this]
      linarith
    have h1 := hball hp w
    have h2 : proj (wallAngle M (w : ℕ)) (pt (x 0 + ε / 2 * cos (wallAngle M (w : ℕ)))
        (x 1 + ε / 2 * sin (wallAngle M (w : ℕ)))) = proj (wallAngle M (w : ℕ)) x + ε / 2 := by
      rw [proj_pt]
      unfold proj
      linear_combination (ε / 2) * sin_sq_add_cos_sq (wallAngle M (w : ℕ))
    linarith
  · intro h
    have hopen : IsOpen {y : Pt | ∀ w : Fin M, proj (wallAngle M (w : ℕ)) y < ρ} := by
      have : {y : Pt | ∀ w : Fin M, proj (wallAngle M (w : ℕ)) y < ρ} =
          ⋂ w : Fin M, {y | proj (wallAngle M (w : ℕ)) y < ρ} := by
        ext
        simp
      rw [this]
      exact isOpen_iInter_of_finite fun w => isOpen_lt (continuous_proj _) continuous_const
    have hsub : {y : Pt | ∀ w : Fin M, proj (wallAngle M (w : ℕ)) y < ρ} ⊆ polyH M ρ :=
      fun y hy w => (hy w).le
    exact interior_maximal hsub hopen h

lemma mem_frontier_polyH {M : ℕ} {ρ : ℝ} {x : Pt} :
    x ∈ frontier (polyH M ρ) ↔ x ∈ polyH M ρ ∧ ∃ w : Fin M, proj (wallAngle M (w : ℕ)) x = ρ := by
  rw [(isClosed_polyH M ρ).frontier_eq, mem_sdiff, mem_interior_polyH]
  constructor
  · rintro ⟨hx, hn⟩
    push Not at hn
    obtain ⟨w, hw⟩ := hn
    exact ⟨hx, w, le_antisymm (hx w) hw⟩
  · rintro ⟨hx, w, hw⟩
    exact ⟨hx, fun h => by have := h w; linarith⟩

/-! ## Points on a wall -/

/-- A point of the polygon on the line of wall `j` lies within half a side of the midpoint of
that wall: `|τ| cos(π/M) ≤ ρ sin(π/M)` for its tangential coordinate `τ`. -/
lemma tangential_le {M : ℕ} (hM : 3 ≤ M) {ρ : ℝ} {x : Pt} (hx : x ∈ polyH M ρ) (j : ℤ)
    (hj : proj (wallAngle M j) x = ρ) :
    |proj (wallAngle M j + π / 2) x| * cos (π / M) ≤ ρ * sin (π / M) := by
  have hs := sin_pi_div_pos hM
  have e1 : wallAngle M (j + 1) = wallAngle M j + 2 * (π / M) := by
    unfold wallAngle; push_cast; ring
  have e2 : wallAngle M (j - 1) = wallAngle M j + -(2 * (π / M)) := by
    unfold wallAngle; push_cast; ring
  have h1 := proj_wall_le (by omega) hx (j + 1)
  have h2 := proj_wall_le (by omega) hx (j - 1)
  rw [e1, proj_add, hj, cos_two_mul, sin_two_mul] at h1
  rw [e2, proj_add, hj, cos_neg, sin_neg, cos_two_mul, sin_two_mul] at h2
  have hsc := sin_sq_add_cos_sq (π / M)
  have hρ : ρ * sin (π / M) ^ 2 + ρ * cos (π / M) ^ 2 = ρ := by
    rw [← mul_add, hsc, mul_one]
  have k1 : sin (π / M) * (cos (π / M) * proj (wallAngle M j + π / 2) x)
      ≤ sin (π / M) * (ρ * sin (π / M)) := by
    linarith
  have k2 : sin (π / M) * (-(cos (π / M) * proj (wallAngle M j + π / 2) x))
      ≤ sin (π / M) * (ρ * sin (π / M)) := by
    linarith
  have k1' := le_of_mul_le_mul_left k1 hs
  have k2' := le_of_mul_le_mul_left k2 hs
  rcases abs_cases (proj (wallAngle M j + π / 2) x) with ⟨ha, _⟩ | ⟨ha, _⟩ <;> rw [ha] <;>
    linarith

/-- A point on the line of wall `j` within half a side of its midpoint lies in the polygon:
the edge between two vertices is contained in the polygon. -/
lemma mem_polyH_of_wall {M : ℕ} (hM : 3 ≤ M) {R : ℝ} (hR : 0 ≤ R) (j : ℤ) {v : Pt}
    (h1 : proj (wallAngle M j) v = R * cos (π / M))
    (h2 : |proj (wallAngle M j + π / 2) v| ≤ R * sin (π / M)) :
    v ∈ polyH M (R * cos (π / M)) := by
  intro w
  have e1 : vertexAngle M (j - 1) - wallAngle M (w : ℕ)
      = -(π / M + (wallAngle M (w : ℕ) - wallAngle M j)) := by
    unfold vertexAngle wallAngle; push_cast; ring
  have e2 : vertexAngle M j - wallAngle M (w : ℕ)
      = π / M - (wallAngle M (w : ℕ) - wallAngle M j) := by
    unfold vertexAngle wallAngle; ring
  have hm := proj_vertex_le (by omega : 0 < M) (j - 1) (w : ℕ) hR
  have hp := proj_vertex_le (by omega : 0 < M) j (w : ℕ) hR
  rw [proj_polar, e1, cos_neg, cos_add] at hm
  rw [proj_polar, e2, cos_sub] at hp
  have hdec := proj_add (wallAngle M j) (wallAngle M (w : ℕ) - wallAngle M j) v
  rw [show wallAngle M j + (wallAngle M (w : ℕ) - wallAngle M j) = wallAngle M (w : ℕ) by ring,
    h1] at hdec
  rw [hdec]
  have ht1 := le_abs_self (proj (wallAngle M j + π / 2) v)
  have ht2 := neg_abs_le (proj (wallAngle M j + π / 2) v)
  rcases le_total 0 (sin (wallAngle M (w : ℕ) - wallAngle M j)) with hs | hs
  · have := mul_le_mul_of_nonneg_left (ht1.trans h2) hs
    nlinarith
  · have := mul_le_mul_of_nonpos_left (show -(R * sin (π / M)) ≤
      proj (wallAngle M j + π / 2) v by linarith) hs
    nlinarith

/-! ## Lemma 6: open segments longer than a side are interior -/

/-- **Lemma 6.** If two points of the polygon are farther apart than its side `2ρ tan(π/M)`, every
point of the open segment between them is an interior point. -/
lemma segment_interior {M : ℕ} (hM : 3 ≤ M) {ρ : ℝ} {x y : Pt} (hx : x ∈ polyH M ρ)
    (hy : y ∈ polyH M ρ) (hxy : 2 * ρ * tan (π / M) < dist x y) {a b : ℝ} (ha : 0 < a)
    (hb : 0 < b) (hab : a + b = 1) :
    pt (a * x 0 + b * y 0) (a * x 1 + b * y 1) ∈ interior (polyH M ρ) := by
  rw [mem_interior_polyH]
  intro w
  by_contra hge
  push Not at hge
  have hc : proj (wallAngle M (w : ℕ)) (pt (a * x 0 + b * y 0) (a * x 1 + b * y 1))
      = a * proj (wallAngle M (w : ℕ)) x + b * proj (wallAngle M (w : ℕ)) y := by
    rw [proj_pt]; unfold proj; ring
  rw [hc] at hge
  have hxw := hx w
  have hyw := hy w
  have hab' : a * ρ + b * ρ = ρ := by rw [← add_mul, hab, one_mul]
  have ex : proj (wallAngle M (w : ℕ)) x = ρ := by
    by_contra hne
    have hlt : proj (wallAngle M (w : ℕ)) x < ρ := lt_of_le_of_ne hxw hne
    nlinarith [mul_lt_mul_of_pos_left hlt ha, mul_le_mul_of_nonneg_left hyw hb.le]
  have ey : proj (wallAngle M (w : ℕ)) y = ρ := by
    by_contra hne
    have hlt : proj (wallAngle M (w : ℕ)) y < ρ := lt_of_le_of_ne hyw hne
    nlinarith [mul_lt_mul_of_pos_left hlt hb, mul_le_mul_of_nonneg_left hxw ha.le]
  have tx := tangential_le hM hx _ ex
  have ty := tangential_le hM hy _ ey
  have hd := dist_sq_frame (wallAngle M (w : ℕ)) x y
  rw [ex, ey, sub_self] at hd
  have hdist : dist x y = |proj (wallAngle M (w : ℕ) + π / 2) x
      - proj (wallAngle M (w : ℕ) + π / 2) y| := by
    rw [← Real.sqrt_sq dist_nonneg, hd, ← Real.sqrt_sq_eq_abs]
    congr 1
    ring
  have habs : |proj (wallAngle M (w : ℕ) + π / 2) x - proj (wallAngle M (w : ℕ) + π / 2) y|
      ≤ |proj (wallAngle M (w : ℕ) + π / 2) x| + |proj (wallAngle M (w : ℕ) + π / 2) y| := by
    rw [abs_le]
    constructor
    · linarith [neg_abs_le (proj (wallAngle M (w : ℕ) + π / 2) x),
        le_abs_self (proj (wallAngle M (w : ℕ) + π / 2) y)]
    · linarith [le_abs_self (proj (wallAngle M (w : ℕ) + π / 2) x),
        neg_abs_le (proj (wallAngle M (w : ℕ) + π / 2) y)]
  have hch := cos_pi_div_pos hM
  have htc := tan_mul_cos hM
  have m1 := mul_lt_mul_of_pos_right hxy hch
  rw [hdist] at m1
  have m2 := mul_le_mul_of_nonneg_right habs hch.le
  have e3 : 2 * ρ * tan (π / M) * cos (π / M) = 2 * ρ * sin (π / M) := by
    rw [mul_assoc (2 * ρ), htc]
  linarith

/-! ## Lemma 5: pushing a point to the boundary -/

lemma exists_dir (a0 a1 b0 b1 : ℝ) :
    ∃ u0 u1 : ℝ, (u0 ≠ 0 ∨ u1 ≠ 0) ∧ 0 ≤ u0 * a0 + u1 * a1 ∧ 0 ≤ u0 * b0 + u1 * b1 := by
  by_cases ha : a0 = 0 ∧ a1 = 0
  · obtain ⟨h0, h1⟩ := ha
    by_cases hb : b0 = 0 ∧ b1 = 0
    · exact ⟨1, 0, Or.inl one_ne_zero, by simp [h0, h1], by simp [hb.1, hb.2]⟩
    · refine ⟨b0, b1, ?_, by simp [h0, h1], by nlinarith [sq_nonneg b0, sq_nonneg b1]⟩
      by_contra hc
      push Not at hc
      exact hb hc
  · have hne : -a1 ≠ 0 ∨ a0 ≠ 0 := by
      by_contra hc
      push Not at hc
      exact ha ⟨hc.2, neg_eq_zero.1 hc.1⟩
    rcases le_total 0 (-a1 * b0 + a0 * b1) with h | h
    · exact ⟨-a1, a0, hne, le_of_eq (by ring), h⟩
    · refine ⟨a1, -a0, ?_, le_of_eq (by ring), by linarith⟩
      rcases hne with h' | h'
      · left; intro h''; exact h' (by rw [h'']; ring)
      · right; exact neg_ne_zero.2 h'

/-- **Lemma 5** (one point). A point of a compact set can be moved to the boundary without
decreasing its distances to two given points. -/
lemma exists_frontier_far {K : Set Pt} (hK : IsCompact K) {p : Pt} (hp : p ∈ K) (a b : Pt) :
    ∃ p' ∈ frontier K, dist p a ≤ dist p' a ∧ dist p b ≤ dist p' b := by
  by_cases hpi : p ∈ interior K
  swap
  · exact ⟨p, ⟨subset_closure hp, hpi⟩, le_rfl, le_rfl⟩
  obtain ⟨u0, u1, hu, hua, hub⟩ := exists_dir (p 0 - a 0) (p 1 - a 1) (p 0 - b 0) (p 1 - b 1)
  have hu0 : pt u0 u1 ≠ 0 := pt_ne_zero hu
  have hun : 0 < ‖pt u0 u1‖ := norm_pos_iff.2 hu0
  have hf : Continuous fun τ : ℝ => p + τ • pt u0 u1 :=
    continuous_const.add (continuous_id.smul continuous_const)
  have hf0 : ∀ τ : ℝ, (p + τ • pt u0 u1) 0 = p 0 + τ * u0 := fun τ => by simp
  have hf1 : ∀ τ : ℝ, (p + τ • pt u0 u1) 1 = p 1 + τ * u1 := fun τ => by simp
  obtain ⟨r, hr⟩ := hK.isBounded.subset_closedBall p
  have hTc : IsCompact {τ : ℝ | 0 ≤ τ ∧ p + τ • pt u0 u1 ∈ K} := by
    apply Metric.isCompact_of_isClosed_isBounded
    · exact isClosed_Ici.inter (hK.isClosed.preimage hf)
    · apply (Metric.isBounded_Icc (0 : ℝ) (r / ‖pt u0 u1‖)).subset
      rintro τ ⟨hτ0, hτK⟩
      refine ⟨hτ0, ?_⟩
      have := hr hτK
      rw [mem_closedBall, dist_eq_norm] at this
      have e : p + τ • pt u0 u1 - p = τ • pt u0 u1 := by abel
      rw [e, norm_smul, Real.norm_eq_abs, abs_of_nonneg hτ0] at this
      rw [le_div_iff₀ hun]
      exact this
  obtain ⟨τ, ⟨hτ0, hτK⟩, hmax⟩ := hTc.exists_isMaxOn
    ⟨0, le_rfl, by simpa using hp⟩ continuous_id.continuousOn
  refine ⟨p + τ • pt u0 u1, ⟨subset_closure hτK, ?_⟩, ?_, ?_⟩
  · intro hint
    rw [mem_interior_iff_mem_nhds, Metric.mem_nhds_iff] at hint
    obtain ⟨ε, hε, hball⟩ := hint
    have hδ : 0 < ε / (2 * ‖pt u0 u1‖) := by positivity
    have hmem : p + (τ + ε / (2 * ‖pt u0 u1‖)) • pt u0 u1 ∈ K := by
      apply hball
      rw [mem_ball, dist_eq_norm]
      have e : p + (τ + ε / (2 * ‖pt u0 u1‖)) • pt u0 u1 - (p + τ • pt u0 u1)
          = (ε / (2 * ‖pt u0 u1‖)) • pt u0 u1 := by
        rw [add_smul]; abel
      rw [e, norm_smul, Real.norm_eq_abs, abs_of_pos hδ, div_mul_eq_mul_div,
        mul_div_mul_right _ _ hun.ne']
      linarith
    have h' : τ + ε / (2 * ‖pt u0 u1‖) ≤ τ := isMaxOn_iff.1 hmax _ ⟨by linarith, hmem⟩
    linarith
  · rw [dist_eq_sqrt, dist_eq_sqrt, hf0, hf1]
    apply Real.sqrt_le_sqrt
    nlinarith [mul_nonneg hτ0 hua, mul_nonneg (sq_nonneg τ) (add_nonneg (sq_nonneg u0)
      (sq_nonneg u1))]
  · rw [dist_eq_sqrt, dist_eq_sqrt, hf0, hf1]
    apply Real.sqrt_le_sqrt
    nlinarith [mul_nonneg hτ0 hub, mul_nonneg (sq_nonneg τ) (add_nonneg (sq_nonneg u0)
      (sq_nonneg u1))]

/-! ## Lemma 7: extreme directions -/

/-- The point at distance `D` from `p` in the direction `α + π/2 + φ`; for `φ ∈ [0, π]` these
are the directions on the inner side of the line `x · e(α) = p · e(α)`. -/
def arcPt (p : Pt) (D α φ : ℝ) : Pt :=
  pt (p 0 + D * cos (α + π / 2 + φ)) (p 1 + D * sin (α + π / 2 + φ))

lemma continuous_arcPt (p : Pt) (D α : ℝ) : Continuous (arcPt p D α) := by
  unfold arcPt
  exact continuous_pt (by fun_prop) (by fun_prop)

lemma dist_arcPt (p : Pt) {D : ℝ} (hD : 0 ≤ D) (α φ : ℝ) : dist p (arcPt p D α φ) = D := by
  have := dist_polar (p 0) (p 1) D (α + π / 2 + φ) hD
  rwa [pt_eta] at this

lemma dist_sq_arcPt (p : Pt) (D α φ φ' : ℝ) :
    dist (arcPt p D α φ) (arcPt p D α φ') ^ 2 = D ^ 2 * (2 - 2 * cos (φ - φ')) := by
  have := dist_sq_polar (p 0) (p 1) D (α + π / 2 + φ) (α + π / 2 + φ')
  rw [show α + π / 2 + φ - (α + π / 2 + φ') = φ - φ' by ring] at this
  exact this

lemma proj_arcPt (p : Pt) (D α φ : ℝ) :
    proj α (arcPt p D α φ) = proj α p - D * sin φ := by
  unfold arcPt
  rw [proj_pt]
  unfold proj
  rw [cos_add (α + π / 2) φ, sin_add (α + π / 2) φ, cos_add_pi_div_two, sin_add_pi_div_two]
  linear_combination (-D * sin φ) * sin_sq_add_cos_sq α

/-- Every point at distance `D` from `p` on the inner side of a line through `p` is an
`arcPt` with parameter in `[0, π]`. -/
lemma exists_arc_angle {D : ℝ} (hD : 0 < D) (α : ℝ) {p a : Pt} (hd : dist p a = D)
    (hn : proj α a ≤ proj α p) : ∃ φ ∈ Icc 0 π, a = arcPt p D α φ := by
  have hfr := dist_sq_frame α a p
  rw [dist_comm, hd] at hfr
  obtain ⟨n, hn_def⟩ : ∃ n, n = proj α a - proj α p := ⟨_, rfl⟩
  obtain ⟨c, hc_def⟩ : ∃ c, c = proj (α + π / 2) a - proj (α + π / 2) p := ⟨_, rfl⟩
  rw [← hn_def, ← hc_def] at hfr
  have hn0 : n ≤ 0 := by rw [hn_def]; linarith
  have hDne := hD.ne'
  have hc1 : -1 ≤ c / D := by
    rw [le_div_iff₀ hD]
    nlinarith [sq_nonneg n]
  have hc2 : c / D ≤ 1 := by
    rw [div_le_iff₀ hD]
    nlinarith [sq_nonneg n]
  have h1 : 1 - (c / D) ^ 2 = (n / D) ^ 2 := by
    field_simp
    linarith
  have hDc : D * cos (arccos (c / D)) = c := by
    rw [cos_arccos hc1 hc2]
    field_simp
  have hDs : D * sin (arccos (c / D)) = -n := by
    rw [sin_arccos, h1, Real.sqrt_sq_eq_abs,
      abs_of_nonpos (div_nonpos_of_nonpos_of_nonneg hn0 hD.le)]
    field_simp
  refine ⟨arccos (c / D), ⟨arccos_nonneg _, arccos_le_pi _⟩, ?_⟩
  unfold arcPt
  apply ext2
  · simp only [pt_zero]
    have e : p 0 + D * cos (α + π / 2 + arccos (c / D))
        = p 0 - sin α * (D * cos (arccos (c / D))) - cos α * (D * sin (arccos (c / D))) := by
      rw [cos_add (α + π / 2) (arccos (c / D)), cos_add_pi_div_two, sin_add_pi_div_two]
      ring
    rw [e, hDc, hDs, hc_def, hn_def]
    unfold proj
    rw [cos_add_pi_div_two, sin_add_pi_div_two]
    linear_combination (-(a 0 - p 0)) * sin_sq_add_cos_sq α
  · simp only [pt_one]
    have e : p 1 + D * sin (α + π / 2 + arccos (c / D))
        = p 1 + cos α * (D * cos (arccos (c / D))) - sin α * (D * sin (arccos (c / D))) := by
      rw [sin_add (α + π / 2) (arccos (c / D)), cos_add_pi_div_two, sin_add_pi_div_two]
      ring
    rw [e, hDc, hDs, hc_def, hn_def]
    unfold proj
    rw [cos_add_pi_div_two, sin_add_pi_div_two]
    linear_combination (-(a 1 - p 1)) * sin_sq_add_cos_sq α

/-- **Lemma 7** (in the form used). Let `S` be closed and lie in the half-plane
`x · e(α) ≤ ρ`, with `p · e(α) = ρ`. If `a₂, a₃` are interior points at distance `D` from `p`
and at distance at least `D` from each other, then the circle of radius `D` about `p` meets the
boundary of `S` in two points at distance more than `D` from each other. -/
lemma wide_pair_core {S : Set Pt} (hSc : IsClosed S) {α ρ D : ℝ} {p a₂ a₃ : Pt} (hD : 0 < D)
    (hw : proj α p = ρ) (hS : ∀ x ∈ S, proj α x ≤ ρ)
    (h₂ : a₂ ∈ interior S) (h₃ : a₃ ∈ interior S)
    (hd₂ : dist p a₂ = D) (hd₃ : dist p a₃ = D) (h23 : D ≤ dist a₂ a₃) :
    ∃ q ∈ frontier S, ∃ q' ∈ frontier S, dist p q = D ∧ dist p q' = D ∧ D < dist q q' := by
  have hg := continuous_arcPt p D α
  have hsin_nonneg : ∀ φ, arcPt p D α φ ∈ S → 0 ≤ sin φ := fun φ hφ => by
    have := hS _ hφ
    rw [proj_arcPt, hw] at this
    nlinarith
  have hΦc : IsCompact (Icc (-1 : ℝ) 5 ∩ arcPt p D α ⁻¹' S) :=
    isCompact_Icc.inter_right (hSc.preimage hg)
  have hΦsub : ∀ φ ∈ Icc (-1 : ℝ) 5 ∩ arcPt p D α ⁻¹' S, 0 ≤ φ ∧ φ ≤ π := by
    rintro φ ⟨⟨h1, h2⟩, h3⟩
    have hs := hsin_nonneg φ h3
    constructor
    · by_contra hneg
      push Not at hneg
      have := sin_neg_of_neg_of_neg_pi_lt hneg (by linarith [pi_gt_three])
      linarith
    · by_contra hgt
      push Not at hgt
      have := sin_pos_of_pos_of_lt_pi (by linarith : 0 < φ - π) (by linarith [pi_gt_three] : φ - π < π)
      rw [sin_sub_pi] at this
      linarith
  obtain ⟨φ₂, hφ₂, ha₂⟩ := exists_arc_angle hD α hd₂
    (by rw [hw]; exact hS _ (interior_subset h₂))
  obtain ⟨φ₃, hφ₃, ha₃⟩ := exists_arc_angle hD α hd₃
    (by rw [hw]; exact hS _ (interior_subset h₃))
  have hφ₂Φ : φ₂ ∈ Icc (-1 : ℝ) 5 ∩ arcPt p D α ⁻¹' S :=
    ⟨⟨by linarith [hφ₂.1], by linarith [hφ₂.2, pi_le_four]⟩,
      show arcPt p D α φ₂ ∈ S by rw [← ha₂]; exact interior_subset h₂⟩
  have hφ₃Φ : φ₃ ∈ Icc (-1 : ℝ) 5 ∩ arcPt p D α ⁻¹' S :=
    ⟨⟨by linarith [hφ₃.1], by linarith [hφ₃.2, pi_le_four]⟩,
      show arcPt p D α φ₃ ∈ S by rw [← ha₃]; exact interior_subset h₃⟩
  obtain ⟨φm, hφmΦ, hmin⟩ := hΦc.exists_isMinOn ⟨φ₂, hφ₂Φ⟩ continuous_id.continuousOn
  obtain ⟨φM, hφMΦ, hmax⟩ := hΦc.exists_isMaxOn ⟨φ₂, hφ₂Φ⟩ continuous_id.continuousOn
  have hm2 : φm ≤ φ₂ := isMinOn_iff.1 hmin _ hφ₂Φ
  have hm3 : φm ≤ φ₃ := isMinOn_iff.1 hmin _ hφ₃Φ
  have hM2 : φ₂ ≤ φM := isMaxOn_iff.1 hmax _ hφ₂Φ
  have hM3 : φ₃ ≤ φM := isMaxOn_iff.1 hmax _ hφ₃Φ
  obtain ⟨hm0, hmπ⟩ := hΦsub _ hφmΦ
  obtain ⟨hM0, hMπ⟩ := hΦsub _ hφMΦ
  have hopen : IsOpen (arcPt p D α ⁻¹' interior S) := isOpen_interior.preimage hg
  -- the extreme parameters give boundary points
  have hfrM : arcPt p D α φM ∈ frontier S := by
    rw [hSc.frontier_eq]
    refine ⟨hφMΦ.2, fun hint => ?_⟩
    obtain ⟨ε, hε, hball⟩ := Metric.isOpen_iff.1 hopen φM hint
    have hδ0 : 0 < min (ε / 2) 1 := lt_min (by linarith) one_pos
    have hδ1 : min (ε / 2) 1 ≤ 1 := min_le_right _ _
    have hδε : min (ε / 2) 1 < ε := lt_of_le_of_lt (min_le_left _ _) (by linarith)
    have hb : φM + min (ε / 2) 1 ∈ ball φM ε := by
      rw [mem_ball, Real.dist_eq, show φM + min (ε / 2) 1 - φM = min (ε / 2) 1 by ring,
        abs_of_pos hδ0]
      exact hδε
    have hin : arcPt p D α (φM + min (ε / 2) 1) ∈ interior S := hball hb
    have hmem : φM + min (ε / 2) 1 ∈ Icc (-1 : ℝ) 5 ∩ arcPt p D α ⁻¹' S :=
      ⟨⟨by linarith, by linarith [pi_le_four]⟩, interior_subset (s := S) hin⟩
    have h' : φM + min (ε / 2) 1 ≤ φM := isMaxOn_iff.1 hmax _ hmem
    linarith
  have hfrm : arcPt p D α φm ∈ frontier S := by
    rw [hSc.frontier_eq]
    refine ⟨hφmΦ.2, fun hint => ?_⟩
    obtain ⟨ε, hε, hball⟩ := Metric.isOpen_iff.1 hopen φm hint
    have hδ0 : 0 < min (ε / 2) 1 := lt_min (by linarith) one_pos
    have hδ1 : min (ε / 2) 1 ≤ 1 := min_le_right _ _
    have hδε : min (ε / 2) 1 < ε := lt_of_le_of_lt (min_le_left _ _) (by linarith)
    have hb : φm - min (ε / 2) 1 ∈ ball φm ε := by
      rw [mem_ball, Real.dist_eq, show φm - min (ε / 2) 1 - φm = -min (ε / 2) 1 by ring,
        abs_neg, abs_of_pos hδ0]
      exact hδε
    have hin : arcPt p D α (φm - min (ε / 2) 1) ∈ interior S := hball hb
    have hmem : φm - min (ε / 2) 1 ∈ Icc (-1 : ℝ) 5 ∩ arcPt p D α ⁻¹' S :=
      ⟨⟨by linarith, by linarith [pi_le_four]⟩, interior_subset (s := S) hin⟩
    have h' : φm ≤ φm - min (ε / 2) 1 := isMinOn_iff.1 hmin _ hmem
    linarith
  -- the angle between the two given directions is at least π/3
  have hcos23 : cos (φ₂ - φ₃) ≤ 1 / 2 := by
    have h := dist_sq_arcPt p D α φ₂ φ₃
    rw [← ha₂, ← ha₃] at h
    have : D ^ 2 ≤ dist a₂ a₃ ^ 2 := by nlinarith
    nlinarith [sq_pos_of_pos hD]
  have hgap : π / 3 ≤ |φ₂ - φ₃| := by
    by_contra hlt
    push Not at hlt
    have := cos_lt_cos_of_nonneg_of_le_pi (abs_nonneg _) (by linarith [pi_pos] : π / 3 ≤ π) hlt
    rw [cos_pi_div_three, cos_abs] at this
    linarith
  -- the extreme parameters are more than π/3 apart
  have hwide : π / 3 < φM - φm := by
    by_contra hle
    push Not at hle
    rcases le_total φ₂ φ₃ with h | h
    · rw [abs_of_nonpos (by linarith)] at hgap
      have e : φm = φ₂ := by linarith
      have hfr := hfrm
      rw [e, ← ha₂, hSc.frontier_eq] at hfr
      exact hfr.2 h₂
    · rw [abs_of_nonneg (by linarith)] at hgap
      have e : φm = φ₃ := by linarith
      have hfr := hfrm
      rw [e, ← ha₃, hSc.frontier_eq] at hfr
      exact hfr.2 h₃
  refine ⟨arcPt p D α φm, hfrm, arcPt p D α φM, hfrM, dist_arcPt p hD.le α φm,
    dist_arcPt p hD.le α φM, ?_⟩
  have hc : cos (φm - φM) < 1 / 2 := by
    rw [← cos_neg, neg_sub, ← cos_pi_div_three]
    exact cos_lt_cos_of_nonneg_of_le_pi (by linarith [pi_pos]) (by linarith) hwide
  have h := dist_sq_arcPt p D α φm φM
  nlinarith [dist_nonneg (x := arcPt p D α φm) (y := arcPt p D α φM), sq_pos_of_pos hD]

/-- **Lemma 7** for the regular polygon. -/
lemma exists_wide_pair {M : ℕ} {ρ D : ℝ} (hD : 0 < D) {p a₂ a₃ : Pt}
    (hp : p ∈ frontier (polyH M ρ)) (h₂ : a₂ ∈ interior (polyH M ρ))
    (h₃ : a₃ ∈ interior (polyH M ρ)) (hd₂ : dist p a₂ = D) (hd₃ : dist p a₃ = D)
    (h23 : D ≤ dist a₂ a₃) :
    ∃ q ∈ frontier (polyH M ρ), ∃ q' ∈ frontier (polyH M ρ),
      dist p q = D ∧ dist p q' = D ∧ D < dist q q' := by
  obtain ⟨_, w, hw⟩ := mem_frontier_polyH.1 hp
  exact wide_pair_core (isClosed_polyH M ρ) hD hw (fun x hx => hx w) h₂ h₃ hd₂ hd₃ h23

/-! ## The value `d_M` -/

/-- `θ_M = (2k+1)π/M - π/3` with `k = ⌊M/3⌋`. -/
def thetaM (M : ℕ) : ℝ := (2 * ((M / 3 : ℕ) : ℝ) + 1) * π / M - π / 3

/-- `d_M = sin(kπ/M) sin((k+1)π/M) / (sin(π/M) sin θ_M)`, `k = ⌊M/3⌋`: the side of the
equilateral triangle of Lemma 4 in the regular `M`-gon of side 1. -/
def dM (M : ℕ) : ℝ :=
  sin (((M / 3 : ℕ) : ℝ) * π / M) * sin ((((M / 3 : ℕ) : ℝ) + 1) * π / M) /
    (sin (π / M) * sin (thetaM M))

/-- `s₃(M) = tan(π/M) + 1/d_M`. -/
def s3 (M : ℕ) : ℝ := tan (π / M) + 1 / dM M

/-- Elementary facts about `k = ⌊M/3⌋`, `h = π/M` and `θ_M`. -/
lemma angle_facts {M : ℕ} (hM : 3 ≤ M) :
    1 ≤ ((M / 3 : ℕ) : ℝ) ∧ ((M / 3 : ℕ) : ℝ) * (π / M) ≤ π / 3 ∧
      π / 3 < (((M / 3 : ℕ) : ℝ) + 1) * (π / M) ∧
      thetaM M = (2 * ((M / 3 : ℕ) : ℝ) + 1) * (π / M) - π / 3 ∧
      0 < thetaM M ∧ thetaM M < π ∧ (((M / 3 : ℕ) : ℝ) + 1) * (π / M) < π := by
  have hn1 : 1 ≤ M / 3 := by omega
  have hn2 : 3 * (M / 3) ≤ M := by omega
  have hn3 : M < 3 * (M / 3) + 3 := by omega
  have hθ' : thetaM M = (2 * ((M / 3 : ℕ) : ℝ) + 1) * (π / M) - π / 3 := by
    unfold thetaM; ring
  rw [hθ']
  obtain ⟨k, hk⟩ : ∃ k : ℝ, k = ((M / 3 : ℕ) : ℝ) := ⟨_, rfl⟩
  obtain ⟨h, hh⟩ : ∃ h : ℝ, h = π / M := ⟨_, rfl⟩
  rw [← hk, ← hh]
  have hk1 : (1 : ℝ) ≤ k := by rw [hk]; exact_mod_cast hn1
  have hk2 : 3 * k ≤ (M : ℝ) := by rw [hk]; exact_mod_cast hn2
  have hk3 : (M : ℝ) < 3 * k + 3 := by rw [hk]; exact_mod_cast hn3
  have hM3 : (3 : ℝ) ≤ M := by exact_mod_cast hM
  have hMpos : (0 : ℝ) < M := by linarith
  have hpos : 0 < h := by rw [hh]; exact div_pos pi_pos hMpos
  have hMh : (M : ℝ) * h = π := by rw [hh]; field_simp
  have a1 : k * h ≤ π / 3 := by nlinarith
  have a2 : π / 3 < (k + 1) * h := by nlinarith
  refine ⟨hk1, a1, a2, rfl, ?_, ?_, ?_⟩
  · nlinarith
  · nlinarith
  · nlinarith

lemma sin_k_pos {M : ℕ} (hM : 3 ≤ M) :
    0 < sin (((M / 3 : ℕ) : ℝ) * (π / M)) ∧ 0 < sin ((((M / 3 : ℕ) : ℝ) + 1) * (π / M)) := by
  obtain ⟨hk1, a1, a2, -, -, -, a3⟩ := angle_facts hM
  have hpos := pi_div_pos hM
  constructor
  · apply sin_pos_of_pos_of_lt_pi
    · exact mul_pos (by linarith) hpos
    · linarith [pi_pos]
  · apply sin_pos_of_pos_of_lt_pi
    · exact mul_pos (by linarith) hpos
    · exact a3

lemma dM_eq (M : ℕ) :
    dM M = sin (((M / 3 : ℕ) : ℝ) * (π / M)) * sin ((((M / 3 : ℕ) : ℝ) + 1) * (π / M)) /
      (sin (π / M) * sin (thetaM M)) := by
  unfold dM
  rw [show ((M / 3 : ℕ) : ℝ) * π / M = ((M / 3 : ℕ) : ℝ) * (π / M) by ring,
    show (((M / 3 : ℕ) : ℝ) + 1) * π / M = (((M / 3 : ℕ) : ℝ) + 1) * (π / M) by ring]

lemma dM_pos {M : ℕ} (hM : 3 ≤ M) : 0 < dM M := by
  obtain ⟨-, -, -, -, hθ0, hθπ, -⟩ := angle_facts hM
  obtain ⟨hs1, hs2⟩ := sin_k_pos hM
  rw [dM_eq M]
  have := sin_pi_div_pos hM
  have := sin_pos_of_pos_of_lt_pi hθ0 hθπ
  positivity

/-- `d_M > 1` for `M ≥ 4` (needed for Lemma 6 in the unit polygon). -/
lemma dM_gt_one {M : ℕ} (hM : 4 ≤ M) : 1 < dM M := by
  have hM3 : 3 ≤ M := by omega
  obtain ⟨hk1, a1, a2, hθ, hθ0, hθπ, a3⟩ := angle_facts hM3
  have hpos := pi_div_pos hM3
  have hsh : 0 < sin (π / M) := sin_pi_div_pos hM3
  have hsθ : 0 < sin (thetaM M) := sin_pos_of_pos_of_lt_pi hθ0 hθπ
  rw [dM_eq M, lt_div_iff₀ (mul_pos hsh hsθ), one_mul]
  set h := π / (M : ℝ) with hh
  set k : ℝ := ((M / 3 : ℕ) : ℝ) with hk
  have hn4 : 2 * (M / 3) + 2 ≤ M := by omega
  have hk4 : 2 * k + 2 ≤ (M : ℝ) := by rw [hk]; exact_mod_cast hn4
  have hMpos : (0 : ℝ) < M := by positivity
  have hMh : (M : ℝ) * h = π := by rw [hh]; field_simp
  have hk1h : (k + 1) * h ≤ π / 2 := by nlinarith
  have hs1 : sin h ≤ sin (k * h) :=
    sin_le_sin_of_le_of_le_pi_div_two (by linarith [pi_pos]) (by linarith [pi_pos])
      (by nlinarith)
  have hs2 : sin (thetaM M) ≤ sin ((k + 1) * h) :=
    sin_le_sin_of_le_of_le_pi_div_two (by linarith [pi_pos]) hk1h (by rw [hθ]; linarith)
  have hstrict : sin h * sin (thetaM M) < sin (k * h) * sin ((k + 1) * h) := by
    by_cases h3 : 3 * (M / 3) = M
    · -- `k ≥ 2`, so `sin h < sin (k h)`
      have hk2 : (2 : ℝ) ≤ k := by
        rw [hk]; exact_mod_cast (show 2 ≤ M / 3 by omega)
      have hlt : sin h < sin (k * h) :=
        sin_lt_sin_of_lt_of_le_pi_div_two (by linarith [pi_pos]) (by linarith [pi_pos])
          (by nlinarith)
      nlinarith [mul_lt_mul_of_pos_right hlt hsθ,
        mul_le_mul_of_nonneg_left hs2 (by linarith : 0 ≤ sin (k * h))]
    · -- `3k < M`, so `θ_M < (k+1) h`
      have h3' : 3 * (M / 3) < M := by omega
      have h3r : 3 * k < (M : ℝ) := by rw [hk]; exact_mod_cast h3'
      have hlt : sin (thetaM M) < sin ((k + 1) * h) :=
        sin_lt_sin_of_lt_of_le_pi_div_two (by linarith [pi_pos]) hk1h
          (by rw [hθ]; nlinarith)
      nlinarith [mul_lt_mul_of_pos_left hlt hsh,
        mul_le_mul_of_nonneg_right hs1 (by linarith : 0 ≤ sin ((k + 1) * h))]
  exact hstrict

/-- `1 / d_M` in the form used for the packing. -/
lemma one_div_dM {M : ℕ} (hM : 3 ≤ M) :
    1 / dM M = 2 * sin (π / M) * sin (thetaM M) /
      (cos (π / M) - cos ((2 * ((M / 3 : ℕ) : ℝ) + 1) * (π / M))) := by
  obtain ⟨hs1, hs2⟩ := sin_k_pos hM
  have hD : cos (π / M) - cos ((2 * ((M / 3 : ℕ) : ℝ) + 1) * (π / M))
      = 2 * sin (((M / 3 : ℕ) : ℝ) * (π / M)) * sin ((((M / 3 : ℕ) : ℝ) + 1) * (π / M)) := by
    rw [cos_sub_cos,
      show (π / M + (2 * ((M / 3 : ℕ) : ℝ) + 1) * (π / M)) / 2
        = (((M / 3 : ℕ) : ℝ) + 1) * (π / M) by ring,
      show (π / M - (2 * ((M / 3 : ℕ) : ℝ) + 1) * (π / M)) / 2
        = -(((M / 3 : ℕ) : ℝ) * (π / M)) by ring, sin_neg]
    ring
  rw [hD, dM_eq M, one_div_div, mul_assoc (2 : ℝ), mul_assoc (2 : ℝ),
    mul_div_mul_left _ _ (two_ne_zero)]

/-! ## Lemma 4: the equilateral triangle and the packing -/

lemma triangle_mem_aux {M : ℕ} (hM : 3 ≤ M) {R L γ b θ : ℝ} (hR : 0 ≤ R) (j₁ j₂ : ℤ)
    (hφ₁ : wallAngle M j₁ = γ + b) (hφ₂ : wallAngle M j₂ = γ - b) (hθ : θ = b - π / 3)
    (hsθ : 0 < sin θ) (hc1 : cos (π / M + θ) ≤ 1 / 2) (hc2 : 1 / 2 ≤ cos (θ - π / M))
    (hL : L * sin θ = R * (cos (π / M) - cos b)) :
    pt (R * cos γ + L * cos (γ + 5 * π / 6)) (R * sin γ + L * sin (γ + 5 * π / 6))
        ∈ polyH M (R * cos (π / M)) ∧
      pt (R * cos γ + L * cos (γ - 5 * π / 6)) (R * sin γ + L * sin (γ - 5 * π / 6))
        ∈ polyH M (R * cos (π / M)) := by
  have hτ : (-R * sin b + L * cos θ) * sin θ = R * (cos (π / M) * cos θ - 1 / 2) := by
    have hbθ : cos b * cos θ + sin b * sin θ = 1 / 2 := by
      rw [← cos_sub, show b - θ = π / 3 by rw [hθ]; ring, cos_pi_div_three]
    linear_combination (cos θ) * hL + (-R) * hbθ
  have e1 : cos (π / M + θ) = cos (π / M) * cos θ - sin (π / M) * sin θ := cos_add _ _
  have e2 : cos (θ - π / M) = cos θ * cos (π / M) + sin θ * sin (π / M) := cos_sub _ _
  have hup : -R * sin b + L * cos θ ≤ R * sin (π / M) := by
    have h1 : (-R * sin b + L * cos θ) * sin θ ≤ R * sin (π / M) * sin θ := by
      rw [hτ]
      have := mul_le_mul_of_nonneg_left hc1 hR
      rw [e1] at this
      linarith
    exact le_of_mul_le_mul_right h1 hsθ
  have hlow : -(R * sin (π / M)) ≤ -R * sin b + L * cos θ := by
    have h1 : -(R * sin (π / M)) * sin θ ≤ (-R * sin b + L * cos θ) * sin θ := by
      rw [hτ]
      have := mul_le_mul_of_nonneg_left hc2 hR
      rw [e2] at this
      linarith
    exact le_of_mul_le_mul_right h1 hsθ
  have habs : |-R * sin b + L * cos θ| ≤ R * sin (π / M) := abs_le.2 ⟨hlow, hup⟩
  constructor
  · apply mem_polyH_of_wall hM hR j₁
    · rw [hφ₁, proj_two, show γ - (γ + b) = -b by ring, cos_neg,
        show γ + 5 * π / 6 - (γ + b) = π / 2 - θ by rw [hθ]; ring, cos_pi_div_two_sub]
      linarith [hL]
    · rw [hφ₁, proj_two, show γ - (γ + b + π / 2) = -(b + π / 2) by ring, cos_neg,
        cos_add_pi_div_two, show γ + 5 * π / 6 - (γ + b + π / 2) = -θ by rw [hθ]; ring,
        cos_neg]
      convert habs using 2
      ring
  · apply mem_polyH_of_wall hM hR j₂
    · rw [hφ₂, proj_two, show γ - (γ - b) = b by ring,
        show γ - 5 * π / 6 - (γ - b) = θ - π / 2 by rw [hθ]; ring, cos_sub_pi_div_two]
      linarith [hL]
    · rw [hφ₂, proj_two, show γ - (γ - b + π / 2) = b - π / 2 by ring, cos_sub_pi_div_two,
        show γ - 5 * π / 6 - (γ - b + π / 2) = θ - π by rw [hθ]; ring, cos_sub_pi]
      rw [show R * sin b + L * -cos θ = -(-R * sin b + L * cos θ) by ring, abs_neg]
      exact habs

lemma fits_three {C : Set Pt} {A B X : Pt} (hA : closedBall A (1 / 2) ⊆ C)
    (hB : closedBall B (1 / 2) ⊆ C) (hX : closedBall X (1 / 2) ⊆ C) (hAB : 1 ≤ dist A B)
    (hAX : 1 ≤ dist A X) (hBX : 1 ≤ dist B X) : Fits C 3 := by
  refine ⟨![A, B, X], ?_, ?_⟩
  · intro i
    fin_cases i
    exacts [hA, hB, hX]
  · apply pairwise_of_dist
    intro i j hij
    fin_cases i <;> fin_cases j <;> simp_all [dist_comm]

/-- **Lemma 4 and the packing of Section 2.** For every `M ≥ 3` and every side `s ≥ s₃(M)`,
three disks of diameter 1 fit in the regular `M`-gon of side `s`: the centres are a vertex `A`
of the inner polygon and the two points at distance 1 from `A` at angle `π/6` on either side of
the axis through `A`. -/
theorem three_disks_packing {M : ℕ} (hM : 3 ≤ M) {s : ℝ} (hs : s3 M ≤ s) :
    Fits (regPoly M s) 3 := by
  obtain ⟨hk1, a1, a2, hθ, hθ0, hθπ, a3⟩ := angle_facts hM
  have hpos := pi_div_pos hM
  have hch := cos_pi_div_pos hM
  have hsh := sin_pi_div_pos hM
  have htp := tan_pi_div_pos hM
  have htc := tan_mul_cos hM
  have hsθ : 0 < sin (thetaM M) := sin_pos_of_pos_of_lt_pi hθ0 hθπ
  obtain ⟨hs1, hs2⟩ := sin_k_pos hM
  have hdM := one_div_dM hM
  unfold s3 at hs
  set h := π / (M : ℝ) with hh
  set k : ℝ := ((M / 3 : ℕ) : ℝ) with hk
  set θ := thetaM M with hθdef
  -- the angle conditions of `triangle_mem_aux`
  have hc1 : cos (h + θ) ≤ 1 / 2 := by
    rw [← cos_pi_div_three]
    apply cos_le_cos_of_nonneg_of_le_pi (by linarith [pi_pos])
    · rw [hθ]; nlinarith [pi_pos]
    · rw [hθ]; nlinarith
  have hc2 : 1 / 2 ≤ cos (θ - h) := by
    rw [← cos_pi_div_three, ← cos_abs (θ - h)]
    apply cos_le_cos_of_nonneg_of_le_pi (abs_nonneg _) (by linarith [pi_pos])
    rw [abs_le, hθ]
    constructor <;> nlinarith
  have hDpos : 0 < cos h - cos ((2 * k + 1) * h) := by
    have hD : cos h - cos ((2 * k + 1) * h) = 2 * sin (k * h) * sin ((k + 1) * h) := by
      rw [cos_sub_cos, show (h + (2 * k + 1) * h) / 2 = (k + 1) * h by ring,
        show (h - (2 * k + 1) * h) / 2 = -(k * h) by ring, sin_neg]
      ring
    rw [hD]
    exact mul_pos (mul_pos two_pos hs1) hs2
  obtain ⟨R, hR⟩ : ∃ R : ℝ, R = sin θ / (cos h - cos ((2 * k + 1) * h)) := ⟨_, rfl⟩
  have hR0 : 0 < R := by rw [hR]; exact div_pos hsθ hDpos
  have hL : (1 : ℝ) * sin θ = R * (cos h - cos ((2 * k + 1) * h)) := by
    rw [hR, one_mul, div_mul_cancel₀ _ hDpos.ne']
  obtain ⟨γ, hγ⟩ : ∃ γ : ℝ, γ = vertexAngle M 0 := ⟨_, rfl⟩
  have hφ₁ : wallAngle M (((M / 3 : ℕ) : ℤ) + 1) = γ + (2 * k + 1) * h := by
    rw [hγ, hk, hh]; unfold wallAngle vertexAngle
    simp only [Int.cast_add, Int.cast_natCast, Int.cast_one, Int.cast_zero]
    ring
  have hφ₂ : wallAngle M (-((M / 3 : ℕ) : ℤ)) = γ - (2 * k + 1) * h := by
    rw [hγ, hk, hh]; unfold wallAngle vertexAngle
    simp only [Int.cast_neg, Int.cast_natCast, Int.cast_zero]
    ring
  obtain ⟨hX, hY⟩ := triangle_mem_aux hM hR0.le _ _ hφ₁ hφ₂ hθ hsθ hc1 hc2 hL
  have hA : pt (R * cos γ) (R * sin γ) ∈ polyH M (R * cos h) := by
    rw [hγ]; exact vertex_mem_polyH (by omega) 0 hR0.le
  -- the inner polygon of side `s` contains the polygon of inradius `R cos h`
  have hρ : R * cos h ≤ s / (2 * tan h) - 1 / 2 := by
    have e : 2 * tan h * (R * cos h) = 1 / dM M := by
      rw [hdM]
      have : 2 * tan h * (R * cos h) = 2 * R * (tan h * cos h) := by ring
      rw [this, htc, hR]
      ring
    have hT2 : (0 : ℝ) < 2 * tan h := by linarith
    rw [le_sub_iff_add_le, le_div_iff₀ hT2]
    nlinarith
  have hsub := polyH_mono (M := M) hρ
  have dAX : dist (pt (R * cos γ) (R * sin γ))
      (pt (R * cos γ + 1 * cos (γ + 5 * π / 6)) (R * sin γ + 1 * sin (γ + 5 * π / 6))) = 1 :=
    dist_polar _ _ 1 _ zero_le_one
  have dAY : dist (pt (R * cos γ) (R * sin γ))
      (pt (R * cos γ + 1 * cos (γ - 5 * π / 6)) (R * sin γ + 1 * sin (γ - 5 * π / 6))) = 1 :=
    dist_polar _ _ 1 _ zero_le_one
  have dXY : dist
      (pt (R * cos γ + 1 * cos (γ + 5 * π / 6)) (R * sin γ + 1 * sin (γ + 5 * π / 6)))
      (pt (R * cos γ + 1 * cos (γ - 5 * π / 6)) (R * sin γ + 1 * sin (γ - 5 * π / 6))) = 1 := by
    have := dist_sq_polar (R * cos γ) (R * sin γ) 1 (γ + 5 * π / 6) (γ - 5 * π / 6)
    rw [show γ + 5 * π / 6 - (γ - 5 * π / 6) = 2 * π - π / 3 by ring, cos_two_pi_sub,
      cos_pi_div_three] at this
    nlinarith [dist_nonneg (x := pt (R * cos γ + 1 * cos (γ + 5 * π / 6))
      (R * sin γ + 1 * sin (γ + 5 * π / 6)))
      (y := pt (R * cos γ + 1 * cos (γ - 5 * π / 6)) (R * sin γ + 1 * sin (γ - 5 * π / 6)))]
  exact fits_three (closedBall_subset_regPoly (hsub hA)) (closedBall_subset_regPoly (hsub hX))
    (closedBall_subset_regPoly (hsub hY)) dAX.ge dAY.ge dXY.ge

/-! ## Proposition 2: the bound from the circumscribed disc -/

/-- **Proposition 2 (inequality).** For every `M ≥ 3`, if three disks of diameter 1 fit in the
regular `M`-gon of side `s`, then `s ≥ tan(π/M) + 2 sin(π/M)/√3`. -/
theorem three_disks_lower_bound {M : ℕ} (hM : 3 ≤ M) {s : ℝ} (hfit : Fits (regPoly M s) 3) :
    tan (π / M) + 2 * sin (π / M) / √3 ≤ s := by
  obtain ⟨c, hin, hdisj⟩ := hfit
  have hc : ∀ i, c i ∈ polyH M (s / (2 * tan (π / M)) - 1 / 2) := fun i => by
    rw [← innerBody_regPoly]; exact hin i
  have hd : ∀ i j, i ≠ j → 1 ≤ dist (c i) (c j) := fun i j hij =>
    (disjoint_interiors_iff _ _).1 (hdisj i j hij)
  have hρ0 := nonneg_of_mem_polyH hM (hc 0)
  have hch := cos_pi_div_pos hM
  have htp := tan_pi_div_pos hM
  have htc := tan_mul_cos hM
  have hn : ∀ i, ‖c i‖ * cos (π / M) ≤ s / (2 * tan (π / M)) - 1 / 2 := fun i =>
    norm_mul_cos_le hM (hc i)
  have h01 := hd 0 1 (by decide)
  have h02 := hd 0 2 (by decide)
  have h12 := hd 1 2 (by decide)
  have key : dist (c 0) (c 1) ^ 2 + dist (c 0) (c 2) ^ 2 + dist (c 1) (c 2) ^ 2
      ≤ 3 * (‖c 0‖ ^ 2 + ‖c 1‖ ^ 2 + ‖c 2‖ ^ 2) := by
    rw [dist_sq_eq, dist_sq_eq, dist_sq_eq, norm_sq_eq, norm_sq_eq, norm_sq_eq]
    nlinarith [sq_nonneg (c 0 0 + c 1 0 + c 2 0), sq_nonneg (c 0 1 + c 1 1 + c 2 1)]
  have hsum : 1 ≤ ‖c 0‖ ^ 2 + ‖c 1‖ ^ 2 + ‖c 2‖ ^ 2 := by nlinarith
  set ρ := s / (2 * tan (π / M)) - 1 / 2 with hρ
  have hsq : ∀ i, (‖c i‖ * cos (π / M)) ^ 2 ≤ ρ ^ 2 := fun i => by
    have h1 := hn i
    have h2 := mul_nonneg (norm_nonneg (c i)) hch.le
    nlinarith
  have h3 : cos (π / M) ^ 2 ≤ 3 * ρ ^ 2 := by
    have := mul_le_mul_of_nonneg_left hsum (sq_nonneg (cos (π / M)))
    nlinarith [hsq 0, hsq 1, hsq 2]
  have hcρ : cos (π / M) ≤ √3 * ρ := by
    have := Real.sqrt_le_sqrt h3
    rwa [Real.sqrt_sq hch.le, Real.sqrt_mul (by norm_num), Real.sqrt_sq hρ0] at this
  have htne := htp.ne'
  have e : 2 * tan (π / M) * ρ = s - tan (π / M) := by
    have : 2 * tan (π / M) * (s / (2 * tan (π / M))) = s := by
      field_simp
    rw [hρ]
    linarith
  have hs2 : 2 * sin (π / M) ≤ (s - tan (π / M)) * √3 := by
    rw [← e, ← htc]
    nlinarith [mul_le_mul_of_nonneg_left hcρ htp.le]
  rw [← le_sub_iff_add_le', div_le_iff₀ (Real.sqrt_pos.2 (by norm_num))]
  exact hs2

/-- For `3 ∣ M`, `s₃(M) = tan(π/M) + 2 sin(π/M)/√3`. -/
lemma s3_of_dvd_three {M : ℕ} (hM : 3 ≤ M) (h3 : 3 ∣ M) :
    s3 M = tan (π / M) + 2 * sin (π / M) / √3 := by
  obtain ⟨q, hq⟩ := h3
  have hk : M / 3 = q := by omega
  have hq1 : (1 : ℝ) ≤ q := by exact_mod_cast (show 1 ≤ q by omega)
  have hMr : (M : ℝ) = 3 * q := by rw [hq]; push_cast; ring
  have hpos := pi_div_pos hM
  have hle := pi_div_le hM
  have hsh := sin_pi_div_pos hM
  have hq0 : (q : ℝ) ≠ 0 := ne_of_gt (by linarith)
  have e1 : ((M / 3 : ℕ) : ℝ) * (π / M) = π / 3 := by
    rw [hk, hMr]; field_simp
  have e2 : (((M / 3 : ℕ) : ℝ) + 1) * (π / M) = π / 3 + π / M := by
    rw [add_mul, e1, one_mul]
  have e3 : thetaM M = π / 3 + π / M := by
    unfold thetaM
    rw [hk]
    rw [hMr]
    field_simp
    ring
  have hs3 : 0 < sin (π / 3 + π / M) := by
    apply sin_pos_of_pos_of_lt_pi (by linarith [pi_pos]) (by linarith [pi_pos])
  unfold s3
  rw [dM_eq M, one_div_div, e1, e2, e3, sin_pi_div_three]
  congr 1
  rw [mul_div_mul_right _ _ hs3.ne', div_div_eq_mul_div]
  ring

/-- **Three disks, `3 ∣ M`.** For every `M ≥ 3` divisible by 3, three disks of diameter 1 fit
in the regular `M`-gon of side `s` iff `s ≥ tan(π/M) + 2 sin(π/M)/√3`. -/
theorem three_disks_dvd_three {M : ℕ} (hM : 3 ≤ M) (h3 : 3 ∣ M) (s : ℝ) :
    Fits (regPoly M s) 3 ↔ tan (π / M) + 2 * sin (π / M) / √3 ≤ s :=
  ⟨three_disks_lower_bound hM, fun hs => three_disks_packing hM (by rw [s3_of_dvd_three hM h3]; exact hs)⟩

/-- `s₃(M)` is the smallest side for `3 ∣ M`. -/
theorem three_disks_dvd_three_isLeast {M : ℕ} (hM : 3 ≤ M) (h3 : 3 ∣ M) :
    IsLeast {s : ℝ | Fits (regPoly M s) 3} (tan (π / M) + 2 * sin (π / M) / √3) :=
  ⟨(three_disks_dvd_three hM h3 _).2 le_rfl, fun _ hs => (three_disks_dvd_three hM h3 _).1 hs⟩

/-- Problem 0/3/3: three disks fit in the equilateral triangle of side `s` iff `s ≥ 1 + √3`. -/
theorem three_disks_triangle (s : ℝ) : Fits (regPoly 3 s) 3 ↔ 1 + √3 ≤ s := by
  rw [three_disks_dvd_three le_rfl (dvd_refl 3)]
  have h3 : (0 : ℝ) < √3 := Real.sqrt_pos.2 (by norm_num)
  have e : tan (π / ((3 : ℕ) : ℝ)) + 2 * sin (π / ((3 : ℕ) : ℝ)) / √3 = 1 + √3 := by
    push_cast
    rw [tan_pi_div_three, sin_pi_div_three]
    field_simp
    ring
  rw [e]

/-- Problem 0/6/3: three disks fit in the regular hexagon of side `s` iff `s ≥ 2/√3`. -/
theorem three_disks_hexagon (s : ℝ) : Fits (regPoly 6 s) 3 ↔ 2 / √3 ≤ s := by
  rw [three_disks_dvd_three (by norm_num) (by norm_num)]
  have h3 : (0 : ℝ) < √3 := Real.sqrt_pos.2 (by norm_num)
  have e : tan (π / ((6 : ℕ) : ℝ)) + 2 * sin (π / ((6 : ℕ) : ℝ)) / √3 = 2 / √3 := by
    push_cast
    rw [tan_pi_div_six, sin_pi_div_six]
    ring
  rw [e]

/-! ## Theorem 1 under the isosceles lemma -/

/-- **Lemma 8 (the isosceles lemma), as a hypothesis.** In the regular `M`-gon of side 1, two
boundary points at distance `d_M` from a third boundary point are at distance at most `d_M` from
each other. The paper establishes it, for `M ∈ {4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20}`, by
a computation: exact algebraic identities at the tight points and rational interval bisection
over all pairs of circle-edge branches (`proofs/disks/python/check_three.py` and
`proofs/disks/ts/check-three.ts`). That computation is not reproduced here. -/
def IsoscelesByBisection (M : ℕ) : Prop :=
  ∀ p ∈ frontier (regPoly M 1), ∀ q ∈ frontier (regPoly M 1), ∀ q' ∈ frontier (regPoly M 1),
    dist p q = dM M → dist p q' = dM M → dist q q' ≤ dM M

/-- The core of the proof of Theorem 1: a boundary point `p` of the unit polygon whose angle in
a triangle `p a b` with sides `> d_M` is the largest contradicts the isosceles lemma. -/
lemma apex_contra {M : ℕ} (hM : 4 ≤ M) (hL : IsoscelesByBisection M) {p a b : Pt}
    (hp : p ∈ frontier (regPoly M 1)) (ha : a ∈ regPoly M 1) (hb : b ∈ regPoly M 1)
    (hpa : dM M < dist p a) (hpb : dM M < dist p b)
    (hab₁ : dist p a ≤ dist a b) (hab₂ : dist p b ≤ dist a b) : False := by
  have hM3 : 3 ≤ M := by omega
  have hd1 : 1 < dM M := dM_gt_one hM
  unfold IsoscelesByBisection at hL
  rw [regPoly_eq] at hL hp ha hb
  have ht := (tan_pi_div_pos hM3).ne'
  have hside : 2 * (1 / (2 * tan (π / M))) * tan (π / M) = 1 := by field_simp
  have hna : 0 < dist p a := by linarith
  have hnb : 0 < dist p b := by linarith
  obtain ⟨ta, hta⟩ : ∃ ta, ta = dM M / dist p a := ⟨_, rfl⟩
  obtain ⟨tb, htb⟩ : ∃ tb, tb = dM M / dist p b := ⟨_, rfl⟩
  have hta0 : 0 < ta := by rw [hta]; exact div_pos (by linarith) hna
  have htb0 : 0 < tb := by rw [htb]; exact div_pos (by linarith) hnb
  have hta1 : ta < 1 := by rw [hta]; exact (div_lt_one hna).2 hpa
  have htb1 : tb < 1 := by rw [htb]; exact (div_lt_one hnb).2 hpb
  have e1 : ta * dist p a = dM M := by rw [hta]; exact div_mul_cancel₀ _ hna.ne'
  have e2 : tb * dist p b = dM M := by rw [htb]; exact div_mul_cancel₀ _ hnb.ne'
  have hpK := (isClosed_polyH M _).frontier_subset hp
  have hai := segment_interior hM3 hpK ha (by rw [hside]; linarith)
    (by linarith : 0 < 1 - ta) hta0 (by ring)
  have hbi := segment_interior hM3 hpK hb (by rw [hside]; linarith)
    (by linarith : 0 < 1 - tb) htb0 (by ring)
  have hda := dist_towards p a hta0.le
  have hdb := dist_towards p b htb0.le
  rw [e1] at hda
  rw [e2] at hdb
  -- the angle at `p` is at least `π/3`
  have hA2 : dist p a ^ 2 = (a 0 - p 0) ^ 2 + (a 1 - p 1) ^ 2 := by rw [dist_sq_eq]; ring
  have hB2 : dist p b ^ 2 = (b 0 - p 0) ^ 2 + (b 1 - p 1) ^ 2 := by rw [dist_sq_eq]; ring
  have hAB2 : dist a b ^ 2 = ((a 0 - p 0) - (b 0 - p 0)) ^ 2 + ((a 1 - p 1) - (b 1 - p 1)) ^ 2 := by
    rw [dist_sq_eq]; ring
  have s1 : dist p a ^ 2 ≤ dist a b ^ 2 := by nlinarith
  have s2 : dist p b ^ 2 ≤ dist a b ^ 2 := by nlinarith
  have hdot : 2 * ((a 0 - p 0) * (b 0 - p 0) + (a 1 - p 1) * (b 1 - p 1))
      ≤ dist p a * dist p b := by
    rcases le_total (dist p a) (dist p b) with h | h
    · have := mul_le_mul_of_nonneg_left h hna.le
      nlinarith
    · have := mul_le_mul_of_nonneg_left h hnb.le
      nlinarith
  have hab' : dM M ≤ dist (pt ((1 - ta) * p 0 + ta * a 0) ((1 - ta) * p 1 + ta * a 1))
      (pt ((1 - tb) * p 0 + tb * b 0) ((1 - tb) * p 1 + tb * b 1)) := by
    have key := dist_sq_towards p a b ta tb
    have m := mul_le_mul_of_nonneg_left hdot (mul_nonneg hta0.le htb0.le)
    have q1 : (ta * dist p a) ^ 2 = dM M ^ 2 := by rw [e1]
    have q2 : (tb * dist p b) ^ 2 = dM M ^ 2 := by rw [e2]
    have q3 : (ta * dist p a) * (tb * dist p b) = dM M * dM M := by rw [e1, e2]
    have expand : (ta * (a 0 - p 0) - tb * (b 0 - p 0)) ^ 2
        + (ta * (a 1 - p 1) - tb * (b 1 - p 1)) ^ 2
        = ta ^ 2 * dist p a ^ 2 + tb ^ 2 * dist p b ^ 2
          - ta * tb * (2 * ((a 0 - p 0) * (b 0 - p 0) + (a 1 - p 1) * (b 1 - p 1))) := by
      rw [hA2, hB2]; ring
    have q1' : ta ^ 2 * dist p a ^ 2 = dM M ^ 2 := by rw [← q1]; ring
    have q2' : tb ^ 2 * dist p b ^ 2 = dM M ^ 2 := by rw [← q2]; ring
    have q3' : ta * tb * (dist p a * dist p b) = dM M ^ 2 := by rw [sq, ← q3]; ring
    have hsq : dM M ^ 2 ≤ dist (pt ((1 - ta) * p 0 + ta * a 0) ((1 - ta) * p 1 + ta * a 1))
        (pt ((1 - tb) * p 0 + tb * b 0) ((1 - tb) * p 1 + tb * b 1)) ^ 2 := by
      rw [key, expand]
      linarith
    have := Real.sqrt_le_sqrt hsq
    rwa [Real.sqrt_sq (by linarith), Real.sqrt_sq dist_nonneg] at this
  obtain ⟨q, hq, q', hq', hpq, hpq', hqq⟩ :=
    exists_wide_pair (by linarith : 0 < dM M) hp hai hbi hda hdb hab'
  have := hL p hp q hq q' hq' hpq hpq'
  linarith

/-- **No three far points.** For `M ≥ 4`, under the isosceles lemma, no three points of the
regular `M`-gon of side 1 are pairwise at distance more than `d_M`; that is, `δ_M ≤ d_M`. -/
theorem not_three_far {M : ℕ} (hM : 4 ≤ M) (hL : IsoscelesByBisection M) {p₁ p₂ p₃ : Pt}
    (h₁ : p₁ ∈ regPoly M 1) (h₂ : p₂ ∈ regPoly M 1) (h₃ : p₃ ∈ regPoly M 1) :
    ¬ (dM M < dist p₁ p₂ ∧ dM M < dist p₁ p₃ ∧ dM M < dist p₂ p₃) := by
  rintro ⟨d12, d13, d23⟩
  have hK : IsCompact (regPoly M 1) := by rw [regPoly_eq]; exact isCompact_polyH (by omega) _
  have hfs : frontier (regPoly M 1) ⊆ regPoly M 1 := hK.isClosed.frontier_subset
  obtain ⟨q₁, hq₁, e12, e13⟩ := exists_frontier_far hK h₁ p₂ p₃
  obtain ⟨q₂, hq₂, e21, e23⟩ := exists_frontier_far hK h₂ q₁ p₃
  obtain ⟨q₃, hq₃, e31, e32⟩ := exists_frontier_far hK h₃ q₁ q₂
  have f12 : dM M < dist q₁ q₂ := by
    have := dist_comm q₂ q₁; have := dist_comm p₂ q₁; linarith
  have f13 : dM M < dist q₁ q₃ := by
    have := dist_comm q₃ q₁; have := dist_comm p₃ q₁; linarith
  have f23 : dM M < dist q₂ q₃ := by
    have := dist_comm q₃ q₂; have := dist_comm p₃ q₂; linarith
  by_cases hA : dist q₁ q₂ ≤ dist q₂ q₃ ∧ dist q₁ q₃ ≤ dist q₂ q₃
  · exact apex_contra hM hL hq₁ (hfs hq₂) (hfs hq₃) f12 f13 hA.1 hA.2
  by_cases hB : dist q₁ q₂ ≤ dist q₁ q₃ ∧ dist q₂ q₃ ≤ dist q₁ q₃
  · exact apex_contra hM hL hq₂ (hfs hq₁) (hfs hq₃) (by rw [dist_comm]; exact f12) f23
      (by rw [dist_comm]; exact hB.1) hB.2
  push Not at hA hB
  have hC1 : dist q₁ q₃ ≤ dist q₁ q₂ := by
    by_contra h
    push Not at h
    have := hB h.le
    have := hA (by linarith)
    linarith
  have hC2 : dist q₂ q₃ ≤ dist q₁ q₂ := by
    by_contra h
    push Not at h
    have := hA h.le
    have := hB (by linarith)
    linarith
  exact apex_contra hM hL hq₃ (hfs hq₁) (hfs hq₂) (by rw [dist_comm]; exact f13)
    (by rw [dist_comm]; exact f23) (by rw [dist_comm]; exact hC1) (by rw [dist_comm]; exact hC2)

/-- **Theorem 1 (three disks), under the isosceles lemma.** For `M ≥ 4`, if Lemma 8 holds for
`M`, then three disks of diameter 1 fit in the regular `M`-gon of side `s` iff `s ≥ s₃(M)`. -/
theorem three_disks_of_isosceles {M : ℕ} (hM : 4 ≤ M) (hL : IsoscelesByBisection M) (s : ℝ) :
    Fits (regPoly M s) 3 ↔ s3 M ≤ s := by
  have hM3 : 3 ≤ M := by omega
  refine ⟨fun hfit => ?_, three_disks_packing hM3⟩
  obtain ⟨c, hin, hdisj⟩ := hfit
  have hc : ∀ i, c i ∈ polyH M (s / (2 * tan (π / M)) - 1 / 2) := fun i => by
    rw [← innerBody_regPoly]; exact hin i
  have hd : ∀ i j, i ≠ j → 1 ≤ dist (c i) (c j) := fun i j hij =>
    (disjoint_interiors_iff _ _).1 (hdisj i j hij)
  have hch := cos_pi_div_pos hM3
  have htp := tan_pi_div_pos hM3
  have hdpos := dM_pos hM3
  set ρ := s / (2 * tan (π / M)) - 1 / 2 with hρ
  have hρ0 : 0 < ρ := by
    rcases (nonneg_of_mem_polyH hM3 (hc 0)).lt_or_eq with h | h
    · exact h
    · exfalso
      have z : ∀ i, c i = 0 := fun i => by
        have := norm_mul_cos_le hM3 (hc i)
        rw [← h] at this
        have : ‖c i‖ = 0 := le_antisymm (by nlinarith [norm_nonneg (c i)]) (norm_nonneg _)
        exact norm_eq_zero.1 this
      have := hd 0 1 (by decide)
      rw [z 0, z 1, dist_self] at this
      linarith
  -- scale to the polygon of side 1
  set lam := 2 * tan (π / M) * ρ with hlam
  have hlam0 : 0 < lam := by positivity
  have htne := htp.ne'
  have hρne := hρ0.ne'
  have hlam_eq : lam = s - tan (π / M) := by
    have : 2 * tan (π / M) * (s / (2 * tan (π / M))) = s := by
      field_simp
    rw [hlam, hρ]
    linarith
  have hp : ∀ i, lam⁻¹ • c i ∈ regPoly M 1 := fun i => by
    rw [regPoly_eq]
    have := smul_mem_polyH (inv_nonneg.2 hlam0.le) (hc i)
    have e : lam⁻¹ * ρ = 1 / (2 * tan (π / M)) := by
      rw [hlam]; field_simp
    rwa [e] at this
  have hdist : ∀ i j, i ≠ j → lam⁻¹ ≤ dist (lam⁻¹ • c i) (lam⁻¹ • c j) := fun i j hij => by
    rw [dist_smul₀, Real.norm_eq_abs, abs_of_pos (inv_pos.2 hlam0)]
    have := hd i j hij
    have := inv_pos.2 hlam0
    nlinarith
  by_contra hs
  push Not at hs
  unfold s3 at hs
  have hlt : lam < 1 / dM M := by linarith
  have hinv : dM M < lam⁻¹ := by
    rw [lt_inv_comm₀ hdpos hlam0]
    rwa [one_div] at hlt
  exact not_three_far hM hL (hp 0) (hp 1) (hp 2)
    ⟨hinv.trans_le (hdist 0 1 (by decide)), hinv.trans_le (hdist 0 2 (by decide)),
      hinv.trans_le (hdist 1 2 (by decide))⟩

/-- `s₃(M)` is the smallest side, under the isosceles lemma. -/
theorem three_disks_of_isosceles_isLeast {M : ℕ} (hM : 4 ≤ M) (hL : IsoscelesByBisection M) :
    IsLeast {s : ℝ | Fits (regPoly M s) 3} (s3 M) :=
  ⟨(three_disks_of_isosceles hM hL _).2 le_rfl, fun _ hs => (three_disks_of_isosceles hM hL _).1 hs⟩

/-! ## The pentagon, the heptagon and the octagon -/

/-- `s₃(5) = tan(π/5) + sin(4π/15) / sin(2π/5)` (≈ 1.507931239133). -/
lemma s3_pentagon : s3 5 = tan (π / 5) + sin (4 * π / 15) / sin (2 * π / 5) := by
  have hk : ((5 / 3 : ℕ) : ℝ) = 1 := by norm_num
  have hθ : thetaM 5 = 4 * π / 15 := by
    unfold thetaM; rw [hk]; push_cast; ring
  have a1 : ((5 / 3 : ℕ) : ℝ) * (π / ((5 : ℕ) : ℝ)) = π / 5 := by rw [hk]; push_cast; ring
  have a2 : (((5 / 3 : ℕ) : ℝ) + 1) * (π / ((5 : ℕ) : ℝ)) = 2 * π / 5 := by
    rw [hk]; push_cast; ring
  have a3 : π / ((5 : ℕ) : ℝ) = π / 5 := by push_cast; ring
  have hs : sin (π / 5) ≠ 0 :=
    (sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])).ne'
  unfold s3
  rw [dM_eq _, one_div_div, a1, a2, hθ, a3, mul_div_mul_left _ _ hs]

/-- `s₃(7) = tan(π/7) + sin(8π/21) / (2 cos(π/7) sin(3π/7))` (≈ 1.011455803151). -/
lemma s3_heptagon :
    s3 7 = tan (π / 7) + sin (8 * π / 21) / (2 * cos (π / 7) * sin (3 * π / 7)) := by
  have hk : ((7 / 3 : ℕ) : ℝ) = 2 := by norm_num
  have hθ : thetaM 7 = 8 * π / 21 := by
    unfold thetaM; rw [hk]; push_cast; ring
  have a1 : ((7 / 3 : ℕ) : ℝ) * (π / ((7 : ℕ) : ℝ)) = 2 * (π / 7) := by
    rw [hk]; push_cast; ring
  have a2 : (((7 / 3 : ℕ) : ℝ) + 1) * (π / ((7 : ℕ) : ℝ)) = 3 * π / 7 := by
    rw [hk]; push_cast; ring
  have a3 : π / ((7 : ℕ) : ℝ) = π / 7 := by push_cast; ring
  have h1 : 0 < sin (π / 7) := sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])
  have h2 : 0 < cos (π / 7) := cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩
  have h3 : 0 < sin (3 * π / 7) :=
    sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])
  unfold s3
  rw [dM_eq _, one_div_div, a1, a2, hθ, a3, sin_two_mul]
  congr 1
  rw [div_eq_div_iff (mul_pos (mul_pos (mul_pos two_pos h1) h2) h3).ne'
    (mul_pos (mul_pos two_pos h2) h3).ne']
  ring

/-- `s₃(8) = √2 - 1 + 2 sin(7π/24) / (2 + √2)` (≈ 0.878949189362). -/
lemma s3_octagon : s3 8 = √2 - 1 + 2 * sin (7 * π / 24) / (2 + √2) := by
  have hk : ((8 / 3 : ℕ) : ℝ) = 2 := by norm_num
  have hθ : thetaM 8 = 7 * π / 24 := by
    unfold thetaM; rw [hk]; push_cast; ring
  have a1 : ((8 / 3 : ℕ) : ℝ) * (π / ((8 : ℕ) : ℝ)) = π / 4 := by rw [hk]; push_cast; ring
  have a2 : (((8 / 3 : ℕ) : ℝ) + 1) * (π / ((8 : ℕ) : ℝ)) = π / 2 - π / 8 := by
    rw [hk]; push_cast; ring
  have a3 : π / ((8 : ℕ) : ℝ) = π / 8 := by push_cast; ring
  have hc8 : 0 < cos (π / 8) := cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩
  have hsin8 : sin (π / 8) = (√2 - 1) * cos (π / 8) := by
    rw [← tan_pi_div_eight, tan_eq_sin_div_cos, div_mul_cancel₀ _ hc8.ne']
  have h2sq : √2 ^ 2 = 2 := Real.sq_sqrt (by norm_num)
  have hden1 : √2 / 2 * cos (π / 8) ≠ 0 := (mul_pos (by positivity) hc8).ne'
  have hden2 : (2 : ℝ) + √2 ≠ 0 := by positivity
  unfold s3
  rw [dM_eq _, one_div_div, a1, a2, hθ, a3, sin_pi_div_four, sin_pi_div_two_sub,
    tan_pi_div_eight]
  congr 1
  rw [div_eq_div_iff hden1 hden2]
  linear_combination (sin (7 * π / 24) * (2 + √2)) * hsin8 +
    (cos (π / 8) * sin (7 * π / 24)) * h2sq

/-- **Problem 0/5/3.** Under the isosceles lemma for `M = 5`, three disks of diameter 1 fit in
the regular pentagon of side `s` iff `s ≥ tan(π/5) + sin(4π/15)/sin(2π/5)`. -/
theorem three_disks_pentagon (hL : IsoscelesByBisection 5) (s : ℝ) :
    Fits (regPoly 5 s) 3 ↔ tan (π / 5) + sin (4 * π / 15) / sin (2 * π / 5) ≤ s := by
  rw [three_disks_of_isosceles (by norm_num) hL, s3_pentagon]

/-- **Problem 0/7/3.** Under the isosceles lemma for `M = 7`, three disks of diameter 1 fit in
the regular heptagon of side `s` iff `s ≥ tan(π/7) + sin(8π/21)/(2 cos(π/7) sin(3π/7))`. -/
theorem three_disks_heptagon (hL : IsoscelesByBisection 7) (s : ℝ) :
    Fits (regPoly 7 s) 3 ↔
      tan (π / 7) + sin (8 * π / 21) / (2 * cos (π / 7) * sin (3 * π / 7)) ≤ s := by
  rw [three_disks_of_isosceles (by norm_num) hL, s3_heptagon]

/-- **Problem 0/8/3.** Under the isosceles lemma for `M = 8`, three disks of diameter 1 fit in
the regular octagon of side `s` iff `s ≥ √2 - 1 + 2 sin(7π/24)/(2 + √2)`. -/
theorem three_disks_octagon (hL : IsoscelesByBisection 8) (s : ℝ) :
    Fits (regPoly 8 s) 3 ↔ √2 - 1 + 2 * sin (7 * π / 24) / (2 + √2) ≤ s := by
  rw [three_disks_of_isosceles (by norm_num) hL, s3_octagon]

/-- The packing for 0/5/3 (unconditional). -/
theorem three_disks_pentagon_packing {s : ℝ}
    (hs : tan (π / 5) + sin (4 * π / 15) / sin (2 * π / 5) ≤ s) : Fits (regPoly 5 s) 3 :=
  three_disks_packing (by norm_num) (by rw [s3_pentagon]; exact hs)

/-- The packing for 0/7/3 (unconditional). -/
theorem three_disks_heptagon_packing {s : ℝ}
    (hs : tan (π / 7) + sin (8 * π / 21) / (2 * cos (π / 7) * sin (3 * π / 7)) ≤ s) :
    Fits (regPoly 7 s) 3 :=
  three_disks_packing (by norm_num) (by rw [s3_heptagon]; exact hs)

/-- The packing for 0/8/3 (unconditional). -/
theorem three_disks_octagon_packing {s : ℝ}
    (hs : √2 - 1 + 2 * sin (7 * π / 24) / (2 + √2) ≤ s) : Fits (regPoly 8 s) 3 :=
  three_disks_packing (by norm_num) (by rw [s3_octagon]; exact hs)

end PolyPack.Disks
