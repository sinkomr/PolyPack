import Mathlib

/-!
# Two disks in a convex container, a regular polygon or a circle

This file formalizes `docs/proofs/disks-two.md`.

Conventions (PolyPack): a disk has diameter 1, so it is a closed ball of radius `1/2`; a packing
is a family of such disks with pairwise disjoint interiors, each contained in the (closed)
container. Points are in the Euclidean plane `EuclideanSpace ℝ (Fin 2)`.

The regular `M`-gon of side `s` is placed with centre `0` and a horizontal bottom edge (the
site's frame): it is the intersection of the `M` closed half-planes
`x · n_w ≤ s / (2 tan (π/M))`, where `n_w = (cos α_w, sin α_w)` and `α_w = -π/2 + 2πw/M`.

Main results.
* `disjoint_interiors_iff` (Lemma 1): two disks have disjoint interiors iff their centres are at
  distance at least 1.
* `closedBall_subset_halfPlane_iff` (Lemma 2): a disk lies in a closed half-plane iff its centre
  is at distance at least `1/2` inside it.
* `two_disks_fit_iff_diam` (Theorem 1): for every compact set `K`, two disks fit in `K` iff the
  inner parallel body `{c | closedBall c (1/2) ⊆ K}` is nonempty and has diameter at least 1.
* `innerBody_regPoly` (Lemma 3): the inner parallel body of the regular `M`-gon is the
  intersection of the same half-planes with the inradius decreased by `1/2`.
* `two_disks_regPoly_iff_diam` (Theorem 1, regular-polygon case) and `diam_innerBody_regPoly`
  (Lemmas 3 and 4): for `s ≥ tan(π/M)` the inner parallel body has diameter
  `(s - tan(π/M)) D_M`, with `D_M = 1/sin(π/M)` for even `M` and `1/(2 sin(π/(2M)))` for odd
  `M`. The upper bound on distances is proved with a support-function argument (every direction
  is a nonnegative combination of the two wall normals at the nearest vertex), not with convex
  hulls.
* `two_disks_regPoly` (Theorem 2): for every `M ≥ 3`, two disks fit in the regular `M`-gon of
  side `s` iff `s ≥ s₂(M)`, with `s₂(M) = tan(π/M) + sin(π/M)` for even `M` and
  `s₂(M) = tan(π/M) + 2 sin(π/(2M))` for odd `M`; `two_disks_regPoly_isLeast` states that
  `s₂(M)` is the smallest such side.
* `two_disks_heptagon`, `two_disks_octagon`: the cases `M = 7` and `M = 8` with explicit values.
* `two_disks_circle`: two disks fit in a closed disc of diameter `D` iff `D ≥ 2`.
-/

noncomputable section

open Real Metric Set

namespace PolyPack.Disks

/-- Points of the Euclidean plane. -/
abbrev Pt := EuclideanSpace ℝ (Fin 2)

/-! ## Coordinates -/

/-- The point with coordinates `(a, b)`. -/
def pt (a b : ℝ) : Pt := !₂[a, b]

@[simp] lemma pt_zero (a b : ℝ) : pt a b 0 = a := by simp [pt]

@[simp] lemma pt_one (a b : ℝ) : pt a b 1 = b := by simp [pt]

lemma dist_sq_eq (x y : Pt) : dist x y ^ 2 = (x 0 - y 0) ^ 2 + (x 1 - y 1) ^ 2 := by
  rw [EuclideanSpace.dist_sq_eq]
  simp [Fin.sum_univ_two, Real.dist_eq, sq_abs]

lemma dist_eq_sqrt (x y : Pt) : dist x y = √((x 0 - y 0) ^ 2 + (x 1 - y 1) ^ 2) := by
  rw [← dist_sq_eq, Real.sqrt_sq dist_nonneg]

lemma norm_sq_eq (x : Pt) : ‖x‖ ^ 2 = x 0 ^ 2 + x 1 ^ 2 := by
  rw [EuclideanSpace.real_norm_sq_eq]
  simp [Fin.sum_univ_two]

lemma pt_eta (x : Pt) : pt (x 0) (x 1) = x := by
  ext i
  fin_cases i <;> simp

lemma continuous_coord (i : Fin 2) : Continuous fun x : Pt => x i := by
  fun_prop

/-- The coordinate of `x` along the unit vector `(cos α, sin α)`. -/
def proj (α : ℝ) (x : Pt) : ℝ := x 0 * cos α + x 1 * sin α

lemma continuous_proj (α : ℝ) : Continuous (proj α) := by
  unfold proj
  have h0 := continuous_coord 0
  have h1 := continuous_coord 1
  fun_prop

lemma proj_pt (α a b : ℝ) : proj α (pt a b) = a * cos α + b * sin α := by
  simp [proj]

/-- The coordinate along `α` of the point at distance `r` from the origin in direction `θ`. -/
lemma proj_polar (α r θ : ℝ) : proj α (pt (r * cos θ) (r * sin θ)) = r * cos (θ - α) := by
  rw [proj_pt, cos_sub]
  ring

/-- Decomposition of a coordinate in the orthonormal frame of angles `φ`, `φ + π/2`. -/
lemma proj_add (φ δ : ℝ) (v : Pt) :
    proj (φ + δ) v = cos δ * proj φ v + sin δ * proj (φ + π / 2) v := by
  simp only [proj, cos_add, sin_add, cos_pi_div_two, sin_pi_div_two]
  ring

lemma proj_add_pi (β : ℝ) (v : Pt) : proj (β + π) v = -proj β v := by
  simp only [proj, cos_add_pi, sin_add_pi]
  ring

/-- Cauchy-Schwarz along a unit direction. -/
lemma proj_sub_le_dist (α : ℝ) (x y : Pt) : proj α x - proj α y ≤ dist x y := by
  have hsq : (proj α x - proj α y) ^ 2 ≤ dist x y ^ 2 := by
    rw [dist_sq_eq]
    have key : (proj α x - proj α y) ^ 2
        + ((x 0 - y 0) * sin α - (x 1 - y 1) * cos α) ^ 2
        = ((x 0 - y 0) ^ 2 + (x 1 - y 1) ^ 2) * (sin α ^ 2 + cos α ^ 2) := by
      unfold proj; ring
    rw [sin_sq_add_cos_sq, mul_one] at key
    nlinarith [sq_nonneg ((x 0 - y 0) * sin α - (x 1 - y 1) * cos α)]
  nlinarith [dist_nonneg (x := x) (y := y)]

/-- Squared distance between two points at the same distance `r` from a common point. -/
lemma dist_sq_polar (a b r A B : ℝ) :
    dist (pt (a + r * cos A) (b + r * sin A)) (pt (a + r * cos B) (b + r * sin B)) ^ 2
      = r ^ 2 * (2 - 2 * cos (A - B)) := by
  rw [dist_sq_eq, cos_sub]
  simp only [pt_zero, pt_one]
  linear_combination r ^ 2 * (sin_sq_add_cos_sq A + sin_sq_add_cos_sq B)

lemma dist_polar (a b r A : ℝ) (hr : 0 ≤ r) :
    dist (pt a b) (pt (a + r * cos A) (b + r * sin A)) = r := by
  rw [dist_eq_sqrt]
  simp only [pt_zero, pt_one]
  have : (a - (a + r * cos A)) ^ 2 + (b - (b + r * sin A)) ^ 2 = r ^ 2 := by
    linear_combination r ^ 2 * sin_sq_add_cos_sq A
  rw [this, Real.sqrt_sq hr]

/-- Polar form of a vector of the plane. -/
lemma exists_polar (v : Pt) : ∃ β : ℝ, v 0 = ‖v‖ * cos β ∧ v 1 = ‖v‖ * sin β := by
  set z : ℂ := ⟨v 0, v 1⟩ with hz
  have hn : ‖z‖ = ‖v‖ := by
    have h1 : ‖z‖ ^ 2 = ‖v‖ ^ 2 := by
      rw [norm_sq_eq, Complex.sq_norm, Complex.normSq_apply]
      simp [hz]
      ring
    have := norm_nonneg z
    have := norm_nonneg v
    nlinarith
  refine ⟨Complex.arg z, ?_, ?_⟩
  · rw [← hn, Complex.norm_mul_cos_arg]
  · rw [← hn, Complex.norm_mul_sin_arg]

/-! ## Disks of diameter 1 and packings -/

/-- `c` is a packing of `P` disks of diameter 1 in the container `C`: every closed disk
`closedBall (c i) (1/2)` lies in `C`, and two distinct disks have disjoint interiors. -/
def IsPacking (C : Set Pt) {P : ℕ} (c : Fin P → Pt) : Prop :=
  (∀ i, closedBall (c i) (1 / 2) ⊆ C) ∧
    ∀ i j, i ≠ j →
      Disjoint (interior (closedBall (c i) (1 / 2))) (interior (closedBall (c j) (1 / 2)))

/-- `P` disks of diameter 1 can be packed in the container `C`. -/
def Fits (C : Set Pt) (P : ℕ) : Prop := ∃ c : Fin P → Pt, IsPacking C c

/-- **Lemma 1.** Two disks of diameter 1 have disjoint interiors iff their centres are at
distance at least 1. -/
theorem disjoint_interiors_iff (c₁ c₂ : Pt) :
    Disjoint (interior (closedBall c₁ (1 / 2))) (interior (closedBall c₂ (1 / 2))) ↔
      1 ≤ dist c₁ c₂ := by
  rw [interior_closedBall _ (by norm_num), interior_closedBall _ (by norm_num),
    disjoint_ball_ball_iff (by norm_num) (by norm_num)]
  norm_num

lemma pairwise_of_dist {P : ℕ} (c : Fin P → Pt) (h : ∀ i j, i ≠ j → 1 ≤ dist (c i) (c j)) :
    ∀ i j, i ≠ j →
      Disjoint (interior (closedBall (c i) (1 / 2))) (interior (closedBall (c j) (1 / 2))) :=
  fun i j hij => (disjoint_interiors_iff _ _).2 (h i j hij)

/-- **Lemma 2.** A disk of diameter 1 lies in the closed half-plane `x · (cos α, sin α) ≤ ρ`
iff its centre satisfies `c · (cos α, sin α) + 1/2 ≤ ρ`. -/
theorem closedBall_subset_halfPlane_iff (c : Pt) (α ρ : ℝ) :
    closedBall c (1 / 2) ⊆ {x | x 0 * cos α + x 1 * sin α ≤ ρ} ↔
      c 0 * cos α + c 1 * sin α + 1 / 2 ≤ ρ := by
  constructor
  · intro h
    have hx : pt (c 0 + 1 / 2 * cos α) (c 1 + 1 / 2 * sin α) ∈ closedBall c (1 / 2) := by
      rw [mem_closedBall, dist_comm]
      have := dist_polar (c 0) (c 1) (1 / 2) α (by norm_num)
      rw [pt_eta] at this
      exact this.le
    have h' := h hx
    simp only [mem_ofPred_eq, pt_zero, pt_one] at h'
    nlinarith [sin_sq_add_cos_sq α]
  · intro h x hx
    rw [mem_closedBall] at hx
    have := proj_sub_le_dist α x c
    simp only [proj] at this
    simp only [mem_ofPred_eq]
    linarith

/-! ## Theorem 1: any compact container -/

/-- The inner parallel body at distance `1/2`: the possible centres of a disk of diameter 1
contained in `K`. -/
def innerBody (K : Set Pt) : Set Pt := {c | closedBall c (1 / 2) ⊆ K}

lemma innerBody_subset (K : Set Pt) : innerBody K ⊆ K := fun c hc =>
  hc (mem_closedBall_self (by norm_num))

lemma isClosed_innerBody {K : Set Pt} (hK : IsClosed K) : IsClosed (innerBody K) := by
  have : innerBody K = ⋂ b ∈ closedBall (0 : Pt) (1 / 2), (fun c => c + b) ⁻¹' K := by
    ext c
    simp only [innerBody, mem_ofPred_eq, mem_iInter, mem_preimage]
    constructor
    · intro h b hb
      apply h
      rw [mem_closedBall, dist_eq_norm] at hb ⊢
      simpa using hb
    · intro h y hy
      have := h (y - c) (by rw [mem_closedBall, dist_eq_norm] at hy ⊢; simpa using hy)
      simpa using this
  rw [this]
  exact isClosed_biInter fun b _ => hK.preimage (continuous_id.add continuous_const)

lemma isCompact_innerBody {K : Set Pt} (hK : IsCompact K) : IsCompact (innerBody K) :=
  hK.of_isClosed_subset (isClosed_innerBody hK.isClosed) (innerBody_subset K)

/-- Two disks fit in `K` iff the inner parallel body contains two points at distance `≥ 1`. -/
lemma fits_two_iff (K : Set Pt) :
    Fits K 2 ↔ ∃ c₁ ∈ innerBody K, ∃ c₂ ∈ innerBody K, 1 ≤ dist c₁ c₂ := by
  constructor
  · rintro ⟨c, hin, hdisj⟩
    exact ⟨c 0, hin 0, c 1, hin 1, (disjoint_interiors_iff _ _).1 (hdisj 0 1 (by decide))⟩
  · rintro ⟨c₁, h₁, c₂, h₂, hd⟩
    refine ⟨![c₁, c₂], ?_, ?_⟩
    · intro i
      fin_cases i
      · exact h₁
      · exact h₂
    · apply pairwise_of_dist
      intro i j hij
      fin_cases i <;> fin_cases j
      · exact absurd rfl hij
      · simpa using hd
      · simpa [dist_comm] using hd
      · exact absurd rfl hij

/-- A compact nonempty set has two points realizing its diameter. -/
lemma exists_dist_eq_diam {S : Set Pt} (hS : IsCompact S) (hne : S.Nonempty) :
    ∃ x ∈ S, ∃ y ∈ S, diam S ≤ dist x y := by
  obtain ⟨p, hp, hmax⟩ := (hS.prod hS).exists_isMaxOn (hne.prod hne)
    (f := fun q : Pt × Pt => dist q.1 q.2) continuous_dist.continuousOn
  refine ⟨p.1, hp.1, p.2, hp.2, ?_⟩
  apply diam_le_of_forall_dist_le dist_nonneg
  intro x hx y hy
  exact isMaxOn_iff.1 hmax (x, y) (mk_mem_prod hx hy)

/-- **Theorem 1.** Two disks of diameter 1 with disjoint interiors fit in a compact set `K` iff
its inner parallel body is nonempty and has diameter at least 1. (The paper states it for
compact convex `K`; convexity is not needed.) -/
theorem two_disks_fit_iff_diam (K : Set Pt) (hK : IsCompact K) :
    Fits K 2 ↔ (innerBody K).Nonempty ∧ 1 ≤ diam (innerBody K) := by
  rw [fits_two_iff]
  have hc := isCompact_innerBody hK
  constructor
  · rintro ⟨c₁, h₁, c₂, h₂, hd⟩
    exact ⟨⟨c₁, h₁⟩, hd.trans (dist_le_diam_of_mem hc.isBounded h₁ h₂)⟩
  · rintro ⟨hne, hd⟩
    obtain ⟨x, hx, y, hy, hxy⟩ := exists_dist_eq_diam hc hne
    exact ⟨x, hx, y, hy, hd.trans hxy⟩

/-! ## The regular polygon -/

/-- Angle of the outward unit normal of wall `w` of the regular `M`-gon in the site's frame
(wall 0 is the horizontal bottom edge). -/
def wallAngle (M : ℕ) (w : ℤ) : ℝ := -(π / 2) + 2 * π * w / M

/-- Angle of vertex `j` of the regular `M`-gon in the site's frame; vertex `j` is the common
point of walls `j` and `j + 1`. -/
def vertexAngle (M : ℕ) (j : ℤ) : ℝ := -(π / 2) + π / M + 2 * π * j / M

/-- **The container.** The closed regular `M`-gon of side `s`, centred at the origin with a
horizontal bottom edge: the intersection of the `M` closed half-planes
`x₀ cos α_w + x₁ sin α_w ≤ s / (2 tan (π / M))`, `α_w = -π/2 + 2πw/M`, `w = 0, …, M-1`. -/
def regPoly (M : ℕ) (s : ℝ) : Set Pt :=
  {x | ∀ w : Fin M,
    x 0 * cos (-(π / 2) + 2 * π * (w : ℕ) / M) + x 1 * sin (-(π / 2) + 2 * π * (w : ℕ) / M)
      ≤ s / (2 * tan (π / M))}

/-- The regular `M`-gon with the given inradius `ρ` (same walls as `regPoly`). -/
def polyH (M : ℕ) (ρ : ℝ) : Set Pt := {x | ∀ w : Fin M, proj (wallAngle M (w : ℕ)) x ≤ ρ}

lemma regPoly_eq (M : ℕ) (s : ℝ) : regPoly M s = polyH M (s / (2 * tan (π / M))) := by
  ext x
  simp [regPoly, polyH, proj, wallAngle]

lemma vertexAngle_eq_wall (M : ℕ) (j : ℤ) : vertexAngle M j = wallAngle M j + π / M := by
  unfold vertexAngle wallAngle; ring

lemma vertexAngle_eq_wall_succ (M : ℕ) (hM : 0 < M) (j : ℤ) :
    vertexAngle M j = wallAngle M (j + 1) - π / M := by
  unfold vertexAngle wallAngle
  have : (M : ℝ) ≠ 0 := by positivity
  push_cast
  field_simp
  ring

lemma vertexAngle_add (M : ℕ) (j i : ℤ) :
    vertexAngle M (j + i) = vertexAngle M j + 2 * π * i / M := by
  unfold vertexAngle; push_cast; ring

/-- Every wall index, not only `0, …, M-1`, gives a valid inequality (periodicity). -/
lemma proj_wall_le {M : ℕ} (hM : 0 < M) {ρ : ℝ} {x : Pt} (hx : x ∈ polyH M ρ) (w : ℤ) :
    proj (wallAngle M w) x ≤ ρ := by
  have hM' : (0 : ℤ) < M := by exact_mod_cast hM
  have hr0 : 0 ≤ w % M := Int.emod_nonneg _ (ne_of_gt hM')
  have hrM : w % M < M := Int.emod_lt_of_pos _ hM'
  have hw : w = w % M + M * (w / M) := (Int.emod_add_mul_ediv w M).symm
  have hMr : (M : ℝ) ≠ 0 := by positivity
  have key : wallAngle M w = wallAngle M (w % M) + ((w / M : ℤ) : ℝ) * (2 * π) := by
    conv_lhs => rw [hw]
    unfold wallAngle
    push_cast
    field_simp
    ring
  have h := hx ⟨(w % M).toNat, by omega⟩
  have hc : (((w % M).toNat : ℕ) : ℤ) = w % M := Int.toNat_of_nonneg hr0
  simp only at h
  rw [hc] at h
  unfold proj at h ⊢
  rw [key, cos_add_int_mul_two_pi, sin_add_int_mul_two_pi]
  exact h

lemma pi_div_pos {M : ℕ} (hM : 3 ≤ M) : 0 < π / M := by
  have : (0 : ℝ) < M := by exact_mod_cast (by omega : 0 < M)
  positivity

lemma pi_div_le {M : ℕ} (hM : 3 ≤ M) : π / M ≤ π / 3 := by
  have : (3 : ℝ) ≤ M := by exact_mod_cast hM
  exact div_le_div_of_nonneg_left pi_pos.le (by norm_num) this

lemma cos_pi_div_pos {M : ℕ} (hM : 3 ≤ M) : 0 < cos (π / M) := by
  apply cos_pos_of_mem_Ioo
  constructor <;> linarith [pi_div_pos hM, pi_div_le hM, pi_pos]

lemma sin_pi_div_pos {M : ℕ} (hM : 3 ≤ M) : 0 < sin (π / M) := by
  apply sin_pos_of_pos_of_lt_pi (pi_div_pos hM)
  linarith [pi_div_le hM, pi_pos]

lemma tan_pi_div_pos {M : ℕ} (hM : 3 ≤ M) : 0 < tan (π / M) := by
  rw [tan_eq_sin_div_cos]
  exact div_pos (sin_pi_div_pos hM) (cos_pi_div_pos hM)

lemma tan_mul_cos {M : ℕ} (hM : 3 ≤ M) : tan (π / M) * cos (π / M) = sin (π / M) := by
  rw [tan_eq_sin_div_cos, div_mul_cancel₀ _ (cos_pi_div_pos hM).ne']

/-- **Support bound.** If the direction `β` is within `π/M` of the direction of vertex `j`,
`β = vertexAngle M j + t`, then every point `x` of the polygon of inradius `ρ` satisfies
`(x · e(β)) cos(π/M) ≤ ρ cos t`: the direction is a nonnegative combination of the two wall
normals at vertex `j`. -/
lemma proj_vertex_dir_le {M : ℕ} (hM : 3 ≤ M) {ρ : ℝ} {x : Pt} (hx : x ∈ polyH M ρ) (j : ℤ)
    {t : ℝ} (ht : |t| ≤ π / M) :
    proj (vertexAngle M j + t) x * cos (π / M) ≤ ρ * cos t := by
  have hpos := pi_div_pos hM
  have hle := pi_div_le hM
  have hsin : 0 < sin (π / M) := sin_pi_div_pos hM
  have hx1 : proj (vertexAngle M j - π / M) x ≤ ρ := by
    have := proj_wall_le (by omega) hx j
    rwa [show wallAngle M j = vertexAngle M j - π / M by rw [vertexAngle_eq_wall]; ring] at this
  have hx2 : proj (vertexAngle M j + π / M) x ≤ ρ := by
    have := proj_wall_le (by omega) hx (j + 1)
    rwa [show wallAngle M (j + 1) = vertexAngle M j + π / M by
      rw [vertexAngle_eq_wall_succ M (by omega)]; ring] at this
  set h := π / (M : ℝ) with hh
  set γ := vertexAngle M j with hγ
  have hs1 : 0 ≤ sin (h - t) := by
    apply sin_nonneg_of_nonneg_of_le_pi <;> linarith [abs_le.1 ht, pi_pos]
  have hs2 : 0 ≤ sin (h + t) := by
    apply sin_nonneg_of_nonneg_of_le_pi <;> linarith [abs_le.1 ht, pi_pos]
  have iden : 2 * sin h * cos h * proj (γ + t) x
      = sin (h - t) * proj (γ - h) x + sin (h + t) * proj (γ + h) x := by
    simp only [proj, sin_sub, cos_sub, sin_add, cos_add]
    ring
  have e1 : sin (h - t) * ρ + sin (h + t) * ρ = 2 * sin h * (ρ * cos t) := by
    rw [sin_sub, sin_add]; ring
  have m1 := mul_le_mul_of_nonneg_left hx1 hs1
  have m2 := mul_le_mul_of_nonneg_left hx2 hs2
  have H : 2 * sin h * (proj (γ + t) x * cos h) ≤ 2 * sin h * (ρ * cos t) := by
    have : 2 * sin h * (proj (γ + t) x * cos h) = 2 * sin h * cos h * proj (γ + t) x := by ring
    rw [this, iden]
    linarith
  exact le_of_mul_le_mul_left H (by positivity)

/-- Every direction is within `π/M` of the direction of some vertex. -/
lemma exists_near_vertex {M : ℕ} (hM : 0 < M) (β : ℝ) :
    ∃ j : ℤ, ∃ t : ℝ, |t| ≤ π / M ∧ β = vertexAngle M j + t := by
  have hMr : (0 : ℝ) < M := by exact_mod_cast hM
  have hc : 0 < 2 * π / M := by positivity
  set y := (β - vertexAngle M 0) / (2 * π / M) with hy
  refine ⟨round y, β - vertexAngle M (round y), ?_, by ring⟩
  have hv : vertexAngle M (round y) = vertexAngle M 0 + 2 * π / M * round y := by
    have := vertexAngle_add M 0 (round y)
    simp only [zero_add] at this
    rw [this]; ring
  have hyβ : β - vertexAngle M 0 = 2 * π / M * y := by
    rw [hy]; field_simp
  have : β - vertexAngle M (round y) = 2 * π / M * (y - round y) := by
    rw [hv]; linarith
  rw [this, abs_mul, abs_of_pos hc]
  have := abs_sub_round y
  calc 2 * π / M * |y - round y| ≤ 2 * π / M * (1 / 2) :=
        mul_le_mul_of_nonneg_left this hc.le
    _ = π / M := by ring

/-- **Circumscribed disc.** A point of the polygon of inradius `ρ` is at distance at most
`ρ / cos(π/M)` from the centre. -/
lemma norm_mul_cos_le {M : ℕ} (hM : 3 ≤ M) {ρ : ℝ} {x : Pt} (hx : x ∈ polyH M ρ) :
    ‖x‖ * cos (π / M) ≤ ρ := by
  obtain ⟨β, h0, h1⟩ := exists_polar x
  obtain ⟨j, t, ht, hβ⟩ := exists_near_vertex (by omega : 0 < M) β
  have hp : proj β x = ‖x‖ := by
    unfold proj; rw [h0, h1]
    linear_combination ‖x‖ * sin_sq_add_cos_sq β
  have key := proj_vertex_dir_le hM hx j ht
  rw [← hβ, hp] at key
  have hct : 0 < cos t := by
    apply cos_pos_of_mem_Ioo
    have := pi_div_le hM
    constructor <;> linarith [abs_le.1 ht, pi_pos]
  have hch := cos_pi_div_pos hM
  have hn := norm_nonneg x
  by_cases hρ : 0 ≤ ρ
  · nlinarith [cos_le_one t]
  · exfalso
    push Not at hρ
    nlinarith [mul_nonneg hn hch.le, mul_neg_of_neg_of_pos hρ hct]

lemma nonneg_of_mem_polyH {M : ℕ} (hM : 3 ≤ M) {ρ : ℝ} {x : Pt} (hx : x ∈ polyH M ρ) :
    0 ≤ ρ :=
  le_trans (mul_nonneg (norm_nonneg x) (cos_pi_div_pos hM).le) (norm_mul_cos_le hM hx)

/-- `cos ((2i+1)π/M) ≤ cos (π/M)` for every integer `i`. -/
lemma cos_odd_le {M : ℕ} (hM : 0 < M) (i : ℤ) : cos ((2 * i + 1) * π / M) ≤ cos (π / M) := by
  have hM' : (0 : ℤ) < M := by exact_mod_cast hM
  have hr0 : 0 ≤ i % M := Int.emod_nonneg _ (ne_of_gt hM')
  have hrM : i % M < M := Int.emod_lt_of_pos _ hM'
  have hi : i = i % M + M * (i / M) := (Int.emod_add_mul_ediv i M).symm
  have hMr : (0 : ℝ) < M := by exact_mod_cast hM
  set r := i % M
  have key : (2 * (i : ℝ) + 1) * π / M = (2 * (r : ℝ) + 1) * π / M + ((i / M : ℤ) : ℝ) * (2 * π) := by
    conv_lhs => rw [hi]
    push_cast
    field_simp
    ring
  rw [key, cos_add_int_mul_two_pi]
  have hr0' : (0 : ℝ) ≤ r := by exact_mod_cast hr0
  have hrM' : (r : ℝ) + 1 ≤ M := by exact_mod_cast (by omega : r + 1 ≤ (M : ℤ))
  set h := π / (M : ℝ) with hh
  have hhpos : 0 < h := by rw [hh]; positivity
  have hMh : (M : ℝ) * h = π := by rw [hh]; field_simp
  have hy : (2 * (r : ℝ) + 1) * π / M = (2 * r + 1) * h := by rw [hh]; ring
  rw [hy]
  by_cases hle : (2 * (r : ℝ) + 1) * h ≤ π
  · apply cos_le_cos_of_nonneg_of_le_pi hhpos.le hle
    nlinarith
  · push Not at hle
    rw [← cos_two_pi_sub]
    apply cos_le_cos_of_nonneg_of_le_pi hhpos.le (by linarith)
    nlinarith

/-- **Vertices lie in the polygon.** The point at distance `R` from the centre in the direction
of vertex `j` satisfies every wall inequality with inradius `R cos(π/M)`. -/
lemma proj_vertex_le {M : ℕ} (hM : 0 < M) (j w : ℤ) {R : ℝ} (hR : 0 ≤ R) :
    proj (wallAngle M w) (pt (R * cos (vertexAngle M j)) (R * sin (vertexAngle M j)))
      ≤ R * cos (π / M) := by
  rw [proj_polar]
  have : vertexAngle M j - wallAngle M w = (2 * ((j - w : ℤ) : ℝ) + 1) * π / M := by
    unfold vertexAngle wallAngle; push_cast; ring
  rw [this]
  exact mul_le_mul_of_nonneg_left (cos_odd_le hM _) hR

lemma vertex_mem_polyH {M : ℕ} (hM : 0 < M) (j : ℤ) {R : ℝ} (hR : 0 ≤ R) :
    pt (R * cos (vertexAngle M j)) (R * sin (vertexAngle M j)) ∈ polyH M (R * cos (π / M)) :=
  fun w => proj_vertex_le hM j w hR

/-- **Lemma 3.** The inner parallel body of the regular `M`-gon of side `s` is the polygon with
the same walls and inradius `s / (2 tan (π/M)) - 1/2`. -/
theorem innerBody_regPoly (M : ℕ) (s : ℝ) :
    innerBody (regPoly M s) = polyH M (s / (2 * tan (π / M)) - 1 / 2) := by
  ext c
  simp only [innerBody, regPoly, polyH, mem_ofPred_eq, proj, wallAngle, Int.cast_natCast]
  constructor
  · intro h w
    have hw : closedBall c (1 / 2) ⊆
        {x : Pt | x 0 * cos (-(π / 2) + 2 * π * (w : ℕ) / M) +
          x 1 * sin (-(π / 2) + 2 * π * (w : ℕ) / M) ≤ s / (2 * tan (π / M))} :=
      fun x hx => h hx w
    have := (closedBall_subset_halfPlane_iff c _ _).1 hw
    linarith
  · intro h x hx w
    have hw := h w
    have : c 0 * cos (-(π / 2) + 2 * π * (w : ℕ) / M) +
        c 1 * sin (-(π / 2) + 2 * π * (w : ℕ) / M) + 1 / 2 ≤ s / (2 * tan (π / M)) := by
      linarith
    exact (closedBall_subset_halfPlane_iff c _ _).2 this hx

/-! ## Theorem 2: two disks in the regular polygon -/

/-- **Diameter of the regular polygon** (Lemma 4, in the form used). For two points of the
polygon of inradius `ρ`, `|x - y| cos(π/M) ≤ 2ρ` for even `M` and
`|x - y| cos(π/M) ≤ 2ρ cos(π/(2M))` for odd `M`. -/
lemma dist_mul_cos_le {M : ℕ} (hM : 3 ≤ M) {ρ : ℝ} {x y : Pt} (hx : x ∈ polyH M ρ)
    (hy : y ∈ polyH M ρ) :
    dist x y * cos (π / M) ≤ ρ * (if Even M then 2 else 2 * cos (π / (2 * M))) := by
  have hρ := nonneg_of_mem_polyH hM hx
  have hpos := pi_div_pos hM
  have hle := pi_div_le hM
  have hch := cos_pi_div_pos hM
  have hMr : (0 : ℝ) < M := by exact_mod_cast (by omega : 0 < M)
  have hh2 : π / (2 * (M : ℝ)) = π / M / 2 := by field_simp
  rw [hh2]
  obtain ⟨β, h0, h1⟩ := exists_polar (x - y)
  have hxy : proj β x - proj β y = dist x y := by
    have e0 : (x - y) 0 = x 0 - y 0 := by simp
    have e1 : (x - y) 1 = x 1 - y 1 := by simp
    rw [e0] at h0
    rw [e1] at h1
    unfold proj
    rw [dist_eq_norm]
    linear_combination cos β * h0 + sin β * h1 + ‖x - y‖ * sin_sq_add_cos_sq β
  obtain ⟨j, t, ht, hβ⟩ := exists_near_vertex (by omega : 0 < M) β
  have kx : proj β x * cos (π / M) ≤ ρ * cos t := by
    have := proj_vertex_dir_le hM hx j ht
    rwa [← hβ] at this
  have hpy : ∀ j' : ℤ, ∀ t', |t'| ≤ π / M → β + π = vertexAngle M j' + t' →
      -proj β y * cos (π / M) ≤ ρ * cos t' := by
    intro j' t' ht' he
    have := proj_vertex_dir_le hM hy j' ht'
    rwa [← he, proj_add_pi] at this
  set h := π / (M : ℝ) with hh
  have hc2 : 0 < cos (h / 2) := by
    apply cos_pos_of_mem_Ioo; constructor <;> linarith [pi_pos]
  split_ifs with hev
  · obtain ⟨m, hm⟩ := hev
    have hMm : (M : ℝ) = 2 * m := by rw [hm]; push_cast; ring
    have hmpi : 2 * π * (((m : ℕ) : ℤ) : ℝ) / M = π := by
      rw [div_eq_iff hMr.ne', hMm]; push_cast; ring
    have he : β + π = vertexAngle M (j + (m : ℕ)) + t := by
      rw [vertexAngle_add, hmpi, hβ]; ring
    have ky := hpy _ t ht he
    have : dist x y * cos h ≤ ρ * cos t + ρ * cos t := by
      rw [← hxy]; linarith
    nlinarith [cos_le_one t]
  · have hodd : Odd M := Nat.not_even_iff_odd.mp hev
    obtain ⟨m, hm⟩ := hodd
    have hMm : (M : ℝ) = 2 * m + 1 := by rw [hm]; push_cast; ring
    by_cases ht0 : 0 ≤ t
    · have hmpi : 2 * π * ((((m + 1 : ℕ)) : ℤ) : ℝ) / M = π + h := by
        rw [hh, div_eq_iff hMr.ne', add_mul, div_mul_cancel₀ _ hMr.ne', hMm]; push_cast; ring
      have he : β + π = vertexAngle M (j + ((m + 1 : ℕ) : ℤ)) + (t - h) := by
        rw [vertexAngle_add, hmpi, hβ]; ring
      have ht' : |t - h| ≤ h := by
        rw [abs_le]; constructor <;> linarith [abs_le.1 ht]
      have ky := hpy _ _ ht' he
      have e1 : (t + (t - h)) / 2 = t - h / 2 := by ring
      have e2 : (t - (t - h)) / 2 = h / 2 := by ring
      have hsum : cos t + cos (t - h) = 2 * cos (t - h / 2) * cos (h / 2) := by
        rw [cos_add_cos, e1, e2]
      have : dist x y * cos h ≤ ρ * (cos t + cos (t - h)) := by
        rw [← hxy]; linarith
      rw [hsum] at this
      nlinarith [cos_le_one (t - h / 2), mul_nonneg hρ hc2.le]
    · push Not at ht0
      have hmpi : 2 * π * (((m : ℕ) : ℤ) : ℝ) / M = π - h := by
        rw [hh, div_eq_iff hMr.ne', sub_mul, div_mul_cancel₀ _ hMr.ne', hMm]; push_cast; ring
      have he : β + π = vertexAngle M (j + (m : ℕ)) + (t + h) := by
        rw [vertexAngle_add, hmpi, hβ]; ring
      have ht' : |t + h| ≤ h := by
        rw [abs_le]; constructor <;> linarith [abs_le.1 ht]
      have ky := hpy _ _ ht' he
      have e1 : (t + (t + h)) / 2 = t + h / 2 := by ring
      have e2 : (t - (t + h)) / 2 = -(h / 2) := by ring
      have hsum : cos t + cos (t + h) = 2 * cos (t + h / 2) * cos (h / 2) := by
        rw [cos_add_cos, e1, e2, cos_neg]
      have : dist x y * cos h ≤ ρ * (cos t + cos (t + h)) := by
        rw [← hxy]; linarith
      rw [hsum] at this
      nlinarith [cos_le_one (t + h / 2), mul_nonneg hρ hc2.le]

/-- `s₂(M)`, the smallest side of a regular `M`-gon holding two disks of diameter 1:
`tan(π/M) + sin(π/M)` for even `M`, `tan(π/M) + 2 sin(π/(2M))` for odd `M`. -/
def s2 (M : ℕ) : ℝ := tan (π / M) + if Even M then sin (π / M) else 2 * sin (π / (2 * M))

/-- Centres of the disks of the optimal packing are in the polygon `polyH M ρ` iff they satisfy
the wall inequalities; a disk lies in `regPoly M s` iff its centre is in the inner body. -/
lemma closedBall_subset_regPoly {M : ℕ} {s : ℝ} {c : Pt}
    (hc : c ∈ polyH M (s / (2 * tan (π / M)) - 1 / 2)) : closedBall c (1 / 2) ⊆ regPoly M s := by
  rw [← innerBody_regPoly] at hc
  exact hc

/-- **Theorem 2.** For every `M ≥ 3`, two disks of diameter 1 fit in the regular `M`-gon of
side `s` iff `s ≥ s₂(M)`. -/
theorem two_disks_regPoly {M : ℕ} (hM : 3 ≤ M) (s : ℝ) : Fits (regPoly M s) 2 ↔ s2 M ≤ s := by
  have hpos := pi_div_pos hM
  have hle := pi_div_le hM
  have hch := cos_pi_div_pos hM
  have hsh := sin_pi_div_pos hM
  have htp := tan_pi_div_pos hM
  have htc := tan_mul_cos hM
  have hMr : (0 : ℝ) < M := by exact_mod_cast (by omega : 0 < M)
  have hh2 : π / (2 * (M : ℝ)) = π / M / 2 := by field_simp
  rw [fits_two_iff, innerBody_regPoly]
  unfold s2
  rw [hh2]
  set h := π / (M : ℝ) with hh
  set T := tan h with hT
  have hc2 : 0 < cos (h / 2) := by
    apply cos_pos_of_mem_Ioo; constructor <;> linarith [pi_pos]
  have hc2' := hc2.ne'
  have hsin2 : sin h = 2 * sin (h / 2) * cos (h / 2) := by
    rw [← sin_two_mul]; ring_nf
  have hT2 : (0 : ℝ) < 2 * T := by linarith
  have hsT : s / (2 * T) * (2 * T) = s := div_mul_cancel₀ s hT2.ne'
  constructor
  · rintro ⟨c₁, h₁, c₂, h₂, hd⟩
    have key : dist c₁ c₂ * cos h ≤
        (s / (2 * T) - 1 / 2) * (if Even M then 2 else 2 * cos (h / 2)) := by
      have := dist_mul_cos_le hM h₁ h₂
      rwa [hh2] at this
    have k1 : cos h ≤ (s / (2 * T) - 1 / 2) * (if Even M then 2 else 2 * cos (h / 2)) := by
      have := mul_le_mul_of_nonneg_right hd hch.le
      linarith
    split_ifs with hev
    · rw [ite_eq_left hev] at k1
      have m := mul_le_mul_of_nonneg_left k1 htp.le
      linarith
    · rw [ite_eq_right hev] at k1
      have m := mul_le_mul_of_nonneg_left k1 htp.le
      have e1 : s / (2 * T) * (2 * T) * cos (h / 2) = s * cos (h / 2) := by rw [hsT]
      have : cos (h / 2) * (2 * sin (h / 2)) ≤ cos (h / 2) * (s - T) := by
        linarith
      have := le_of_mul_le_mul_left this hc2
      linarith
  · intro hs
    obtain ⟨R, hR, hRc, hdist⟩ : ∃ R : ℝ, 0 ≤ R ∧ R * cos h + 1 / 2 ≤ s / (2 * T) ∧
        R ^ 2 * (2 - 2 * cos (2 * π * (((M / 2 : ℕ) : ℤ) : ℝ) / M)) = 1 := by
      by_cases hev : Even M
      · rw [ite_eq_left hev] at hs
        obtain ⟨k, hk⟩ := hev
        refine ⟨1 / 2, by norm_num, ?_, ?_⟩
        · rw [le_div_iff₀ hT2]
          linarith
        · have hmk : M / 2 = k := by omega
          rw [hmk]
          have : 2 * π * (((k : ℕ) : ℤ) : ℝ) / M = π := by
            rw [div_eq_iff hMr.ne', show (M : ℝ) = k + k by exact_mod_cast hk]
            push_cast; ring
          rw [this, cos_pi]; norm_num
      · rw [ite_eq_right hev] at hs
        obtain ⟨k, hk⟩ := Nat.not_even_iff_odd.mp hev
        refine ⟨1 / (2 * cos (h / 2)), (div_pos one_pos (by linarith)).le, ?_, ?_⟩
        · have e : 1 / (2 * cos (h / 2)) * cos h * (2 * T) = 2 * sin (h / 2) := by
            field_simp
            linarith [htc, hsin2]
          rw [le_div_iff₀ hT2]
          linarith
        · have hmk : M / 2 = k := by omega
          rw [hmk]
          have : 2 * π * (((k : ℕ) : ℤ) : ℝ) / M = π - h := by
            rw [hh, div_eq_iff hMr.ne', sub_mul, div_mul_cancel₀ _ hMr.ne',
              show (M : ℝ) = 2 * k + 1 by exact_mod_cast hk]
            push_cast; ring
          rw [this, cos_pi_sub]
          have hc : cos h = 2 * cos (h / 2) ^ 2 - 1 := by
            rw [← cos_two_mul]; ring_nf
          rw [hc]
          field_simp
          ring
    refine ⟨pt (R * cos (vertexAngle M 0)) (R * sin (vertexAngle M 0)), ?_,
      pt (R * cos (vertexAngle M (M / 2 : ℕ))) (R * sin (vertexAngle M (M / 2 : ℕ))), ?_, ?_⟩
    · intro w
      have := proj_vertex_le (by omega : 0 < M) 0 w hR
      rw [← hh] at this
      linarith
    · intro w
      have := proj_vertex_le (by omega : 0 < M) (M / 2 : ℕ) w hR
      rw [← hh] at this
      linarith
    · have hd := dist_sq_polar 0 0 R (vertexAngle M 0) (vertexAngle M (M / 2 : ℕ))
      simp only [zero_add] at hd
      have hdiff : vertexAngle M 0 - vertexAngle M (M / 2 : ℕ)
          = -(2 * π * (((M / 2 : ℕ) : ℤ) : ℝ) / M) := by
        unfold vertexAngle; push_cast; ring
      rw [hdiff, cos_neg, hdist] at hd
      nlinarith [dist_nonneg (x := pt (R * cos (vertexAngle M 0)) (R * sin (vertexAngle M 0)))
        (y := pt (R * cos (vertexAngle M (M / 2 : ℕ))) (R * sin (vertexAngle M (M / 2 : ℕ))))]

/-- `s₂(M)` is the smallest side of a regular `M`-gon holding two disks of diameter 1. -/
theorem two_disks_regPoly_isLeast {M : ℕ} (hM : 3 ≤ M) :
    IsLeast {s : ℝ | Fits (regPoly M s) 2} (s2 M) :=
  ⟨(two_disks_regPoly hM _).2 le_rfl, fun _ hs => (two_disks_regPoly hM _).1 hs⟩

/-! ## Lemmas 3 and 4: the inner polygon is compact, and its diameter -/

lemma isClosed_polyH (M : ℕ) (ρ : ℝ) : IsClosed (polyH M ρ) := by
  have : polyH M ρ = ⋂ w : Fin M, {x | proj (wallAngle M (w : ℕ)) x ≤ ρ} := by
    ext x
    simp [polyH]
  rw [this]
  exact isClosed_iInter fun w => isClosed_le (continuous_proj _) continuous_const

lemma polyH_subset_closedBall {M : ℕ} (hM : 3 ≤ M) (ρ : ℝ) :
    polyH M ρ ⊆ closedBall 0 (ρ / cos (π / M)) := fun x hx => by
  rw [mem_closedBall, dist_zero_right, le_div_iff₀ (cos_pi_div_pos hM)]
  exact norm_mul_cos_le hM hx

lemma isCompact_polyH {M : ℕ} (hM : 3 ≤ M) (ρ : ℝ) : IsCompact (polyH M ρ) :=
  Metric.isCompact_of_isClosed_isBounded (isClosed_polyH M ρ)
    (isBounded_closedBall.subset (polyH_subset_closedBall hM ρ))

/-- **Theorem 1, regular-polygon case.** Two disks fit in the regular `M`-gon of side `s` iff its
inner parallel body is nonempty and has diameter at least 1. -/
theorem two_disks_regPoly_iff_diam {M : ℕ} (hM : 3 ≤ M) (s : ℝ) :
    Fits (regPoly M s) 2 ↔
      (innerBody (regPoly M s)).Nonempty ∧ 1 ≤ diam (innerBody (regPoly M s)) :=
  two_disks_fit_iff_diam _ (by rw [regPoly_eq]; exact isCompact_polyH hM _)

/-- `D_M`, the diameter of the regular `M`-gon of side 1: `1/sin(π/M)` for even `M` and
`1/(2 sin(π/(2M)))` for odd `M`. -/
def diamM (M : ℕ) : ℝ := if Even M then 1 / sin (π / M) else 1 / (2 * sin (π / (2 * M)))

/-- The vertices `0` and `⌊M/2⌋` of the regular `M`-gon of circumradius `R` are at distance
`2R` (even `M`) or `2R cos(π/(2M))` (odd `M`). -/
lemma dist_vertex_pair {M : ℕ} (hM : 3 ≤ M) {R : ℝ} (hR : 0 ≤ R) :
    dist (pt (R * cos (vertexAngle M 0)) (R * sin (vertexAngle M 0)))
      (pt (R * cos (vertexAngle M (M / 2 : ℕ))) (R * sin (vertexAngle M (M / 2 : ℕ))))
      = R * (if Even M then 2 else 2 * cos (π / (2 * M))) := by
  have hMr : (0 : ℝ) < M := by exact_mod_cast (by omega : 0 < M)
  have hpos := pi_div_pos hM
  have hle := pi_div_le hM
  have hd := dist_sq_polar 0 0 R (vertexAngle M 0) (vertexAngle M (M / 2 : ℕ))
  simp only [zero_add] at hd
  have hdiff : vertexAngle M 0 - vertexAngle M (M / 2 : ℕ)
      = -(2 * π * (((M / 2 : ℕ) : ℤ) : ℝ) / M) := by
    unfold vertexAngle; push_cast; ring
  rw [hdiff, cos_neg] at hd
  have hh2 : π / (2 * (M : ℝ)) = π / M / 2 := by field_simp
  have hc2 : 0 < cos (π / M / 2) := by
    apply cos_pos_of_mem_Ioo; constructor <;> linarith [pi_pos]
  rw [hh2]
  have hnn : 0 ≤ R * (if Even M then 2 else 2 * cos (π / M / 2)) := by
    apply mul_nonneg hR
    split_ifs <;> linarith
  rw [← Real.sqrt_sq dist_nonneg, hd, ← Real.sqrt_sq hnn]
  congr 1
  split_ifs with hev
  · obtain ⟨k, hk⟩ := hev
    have hmk : M / 2 = k := by omega
    rw [hmk]
    have : 2 * π * (((k : ℕ) : ℤ) : ℝ) / M = π := by
      rw [div_eq_iff hMr.ne', show (M : ℝ) = k + k by exact_mod_cast hk]
      push_cast; ring
    rw [this, cos_pi]
    ring
  · obtain ⟨k, hk⟩ := Nat.not_even_iff_odd.mp hev
    have hmk : M / 2 = k := by omega
    rw [hmk]
    have : 2 * π * (((k : ℕ) : ℤ) : ℝ) / M = π - π / M := by
      rw [div_eq_iff hMr.ne', sub_mul, div_mul_cancel₀ _ hMr.ne',
        show (M : ℝ) = 2 * k + 1 by exact_mod_cast hk]
      push_cast; ring
    rw [this, cos_pi_sub]
    have hc : cos (π / M) = 2 * cos (π / M / 2) ^ 2 - 1 := by
      rw [← cos_two_mul]; ring_nf
    rw [hc]
    ring

/-- **Lemmas 3 and 4.** For `s ≥ tan(π/M)`, the inner parallel body of the regular `M`-gon of
side `s` (a regular `M`-gon of side `s - tan(π/M)`) has diameter `(s - tan(π/M)) D_M`. -/
theorem diam_innerBody_regPoly {M : ℕ} (hM : 3 ≤ M) {s : ℝ} (hs : tan (π / M) ≤ s) :
    diam (innerBody (regPoly M s)) = (s - tan (π / M)) * diamM M := by
  rw [innerBody_regPoly]
  have hch := cos_pi_div_pos hM
  have hsh := sin_pi_div_pos hM
  have htp := tan_pi_div_pos hM
  have htc := tan_mul_cos hM
  have hpos := pi_div_pos hM
  have hle := pi_div_le hM
  have hMr : (0 : ℝ) < M := by exact_mod_cast (by omega : 0 < M)
  have hh2 : π / (2 * (M : ℝ)) = π / M / 2 := by field_simp
  have hc2 : 0 < cos (π / M / 2) := by
    apply cos_pos_of_mem_Ioo; constructor <;> linarith [pi_pos]
  have hs2 : 0 < sin (π / M / 2) := by
    apply sin_pos_of_pos_of_lt_pi <;> linarith [pi_pos]
  have hsin2 : sin (π / M) = 2 * sin (π / M / 2) * cos (π / M / 2) := by
    rw [← sin_two_mul]; ring_nf
  have hρ0 : 0 ≤ s / (2 * tan (π / M)) - 1 / 2 := by
    rw [sub_nonneg, le_div_iff₀ (by linarith)]
    linarith
  have hBnn : 0 ≤ (if Even M then (2 : ℝ) else 2 * cos (π / (2 * M))) := by
    rw [hh2]; split_ifs <;> linarith
  have hval : (s / (2 * tan (π / M)) - 1 / 2) * (if Even M then 2 else 2 * cos (π / (2 * M)))
      / cos (π / M) = (s - tan (π / M)) * diamM M := by
    unfold diamM
    rw [hh2]
    have htne := htp.ne'
    have hcne := hch.ne'
    have hc2ne := hc2.ne'
    have hs2ne := hs2.ne'
    split_ifs with hev
    · rw [← htc]
      field_simp
    · have e : 2 * sin (π / M / 2) = tan (π / M) * cos (π / M) / cos (π / M / 2) := by
        rw [htc, hsin2, mul_div_cancel_right₀ _ hc2ne]
      rw [e]
      field_simp
  apply le_antisymm
  · apply diam_le_of_forall_dist_le (by rw [← hval]; exact div_nonneg (mul_nonneg hρ0 hBnn) hch.le)
    intro x hx y hy
    rw [← hval, le_div_iff₀ hch]
    exact dist_mul_cos_le hM hx hy
  · have hR : 0 ≤ (s / (2 * tan (π / M)) - 1 / 2) / cos (π / M) := div_nonneg hρ0 hch.le
    have hv0 := vertex_mem_polyH (M := M) (by omega) 0 hR
    have hvm := vertex_mem_polyH (M := M) (by omega) (M / 2 : ℕ) hR
    rw [div_mul_cancel₀ _ hch.ne'] at hv0 hvm
    have hd := dist_vertex_pair hM hR
    rw [← hval]
    calc (s / (2 * tan (π / M)) - 1 / 2) * (if Even M then 2 else 2 * cos (π / (2 * M)))
          / cos (π / M)
        = (s / (2 * tan (π / M)) - 1 / 2) / cos (π / M)
          * (if Even M then 2 else 2 * cos (π / (2 * M))) := by ring
      _ = _ := hd.symm
      _ ≤ diam (polyH M (s / (2 * tan (π / M)) - 1 / 2)) :=
        dist_le_diam_of_mem (isCompact_polyH hM _).isBounded hv0 hvm

/-- **The heptagon (problem 0/7/2).** Two disks of diameter 1 fit in the regular heptagon of
side `s` iff `s ≥ tan(π/7) + 2 sin(π/14)` (≈ 0.926616486720). -/
theorem two_disks_heptagon (s : ℝ) :
    Fits (regPoly 7 s) 2 ↔ tan (π / 7) + 2 * sin (π / 14) ≤ s := by
  rw [two_disks_regPoly (by norm_num)]
  unfold s2
  have : ¬ Even 7 := by decide
  rw [ite_eq_right this]
  norm_num

/-- `tan(π/8) = √2 - 1`. -/
lemma tan_pi_div_eight : tan (π / 8) = √2 - 1 := by
  have hs : sin (π / 8) = √(2 - √2) / 2 := sin_pi_div_eight
  have hc : cos (π / 8) = √(2 + √2) / 2 := cos_pi_div_eight
  have hcpos : cos (π / 8) ≠ 0 := by rw [hc]; positivity
  have hsq : √(2 - √2) = (√2 - 1) * √(2 + √2) := by
    have h1 : (0 : ℝ) ≤ √2 - 1 := by have := Real.one_lt_sqrt_two; linarith
    rw [← Real.sqrt_sq h1, ← Real.sqrt_mul (sq_nonneg _)]
    congr 1
    have := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
    linear_combination (-√2) * this
  rw [tan_eq_sin_div_cos, div_eq_iff hcpos, hs, hc, hsq]
  ring

/-- **The octagon (problem 0/8/2).** Two disks of diameter 1 fit in the regular octagon of
side `s` iff `s ≥ √2 - 1 + √(2 - √2) / 2` (≈ 0.796896994738). -/
theorem two_disks_octagon (s : ℝ) :
    Fits (regPoly 8 s) 2 ↔ √2 - 1 + √(2 - √2) / 2 ≤ s := by
  rw [two_disks_regPoly (by norm_num)]
  unfold s2
  have : Even 8 := by decide
  rw [ite_eq_left this]
  push_cast
  rw [tan_pi_div_eight, sin_pi_div_eight]

/-! ## Two disks in a circle -/

/-- Two disks of diameter 1 fit in a closed disc of diameter `D` iff `D ≥ 2`. -/
theorem two_disks_circle (D : ℝ) : Fits (closedBall (0 : Pt) (D / 2)) 2 ↔ 2 ≤ D := by
  rw [fits_two_iff]
  have hsub : ∀ c : Pt, c ∈ innerBody (closedBall (0 : Pt) (D / 2)) ↔ 1 / 2 + ‖c‖ ≤ D / 2 := by
    intro c
    simp only [innerBody, mem_ofPred_eq]
    constructor
    · intro h
      obtain ⟨β, h0, h1⟩ := exists_polar c
      have hhalf : closedBall c (1 / 2) ⊆ {x : Pt | x 0 * cos β + x 1 * sin β ≤ D / 2} := by
        intro x hx
        have hx' := h hx
        have hp : x 0 * cos β + x 1 * sin β ≤ ‖x‖ := by
          have := proj_sub_le_dist β x 0
          simpa [proj] using this
        rw [mem_closedBall, dist_zero_right] at hx'
        show x 0 * cos β + x 1 * sin β ≤ D / 2
        linarith
      have := (closedBall_subset_halfPlane_iff c β (D / 2)).1 hhalf
      have e : c 0 * cos β + c 1 * sin β = ‖c‖ := by
        rw [h0, h1]
        linear_combination ‖c‖ * sin_sq_add_cos_sq β
      linarith
    · intro h
      exact closedBall_subset_closedBall' (by rwa [dist_zero_right])
  constructor
  · rintro ⟨c₁, h₁, c₂, h₂, hd⟩
    rw [hsub] at h₁ h₂
    have := dist_le_norm_add_norm c₁ c₂
    linarith
  · intro hD
    refine ⟨pt (1 / 2) 0, ?_, pt (-(1 / 2)) 0, ?_, ?_⟩
    · rw [hsub, ← dist_zero_right, dist_eq_sqrt]
      have : (pt (1 / 2) 0 0 - (0 : Pt) 0) ^ 2 + (pt (1 / 2) 0 1 - (0 : Pt) 1) ^ 2
          = (1 / 2) ^ 2 := by norm_num
      rw [this, Real.sqrt_sq (by norm_num)]
      linarith
    · rw [hsub, ← dist_zero_right, dist_eq_sqrt]
      have : (pt (-(1 / 2)) 0 0 - (0 : Pt) 0) ^ 2 + (pt (-(1 / 2)) 0 1 - (0 : Pt) 1) ^ 2
          = (1 / 2) ^ 2 := by norm_num
      rw [this, Real.sqrt_sq (by norm_num)]
      linarith
    · rw [dist_eq_sqrt]
      simp only [pt_zero, pt_one]
      norm_num

end PolyPack.Disks
