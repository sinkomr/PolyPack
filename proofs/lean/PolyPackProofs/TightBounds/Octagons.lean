import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.Normed.Module.Ball.Pointwise
import Mathlib.Analysis.Normed.Module.RCLike.Real
import Mathlib.Data.Fintype.Pigeonhole
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.FinCases
import Mathlib.Tactic.IntervalCases
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.FieldSimp

/-!
# Two and five regular octagons in a square

This file formalizes Theorems 1 and 2 of `docs/proofs/tight-bounds.md`:

* `s_8_4_2`: the smallest square that holds two regular octagons of side 1 with disjoint
  interiors has side `2 + (3/2)√2 = 4.1213…`;
* `s_8_4_5`: the smallest square that holds five has side `3 + 2√2 = 5.8284…`.

Both directions are proved: every packing needs at least that side (through the inscribed
disks of the octagons), and an explicit packing attains it.

## Conventions

Points are elements of the Euclidean plane `EuclideanSpace ℝ (Fin 2)`, and `e(ψ) = (cos ψ, sin ψ)`.
A closed regular `n`-gon is the intersection of its `n` supporting half-planes: with centre `c`,
apothem `a` and outward unit face normals `e(φ + 2πk/n)`, `k = 0, …, n - 1`, it is
`{x | ⟨x - c, e(φ + 2πk/n)⟩ ≤ a for all k < n}`. A regular `n`-gon of apothem `a` has side
`2 a tan(π/n)`, so

* a piece, a regular `N`-gon of side 1, has apothem `1 / (2 tan(π/N))`;
* a container, a regular `M`-gon of side `s`, has apothem `s / (2 tan(π/M))`.

Pieces and containers may have any centre and any orientation. A packing of `P` pieces in a
container asks that every piece lie in the container and that the interiors of any two distinct
pieces be disjoint. A disk piece is a closed disk of diameter 1.

## Structure

1. Elementary facts about `e(ψ)`, half-planes and closed disks (Lemmas 1 and 3 of the page).
2. The inscribed-disk bound (Lemma 2 of the page), for any `N ≥ 3`, `M` and `P`: a packing of
   regular `N`-gons of side 1 in a regular `M`-gon of side `s` yields a packing of disks of
   diameter 1 in a regular `M`-gon of side `s · tan(π/N)`.
3. Disks in a square: two disks need side `1 + √2/2` (Lemma 4(a)), five need `1 + √2`
   (Lemma 4(b), the pigeonhole on the four quarter squares).
4. The regular octagon in coordinates (`piece8_bounds`, `mem_piece8_of_bounds`), a check that
   its faces have length 1 (`piece8_face`), the explicit octagon packings, and the two optima.
5. The disk values `D(4,2) = 1 + √2/2` and `D(4,5) = 1 + √2` with their packings `sq_2` and
   `sq_5`, for comparison with the page.
-/

open Real Metric

noncomputable section

namespace PolyPack.TightBounds

/-! ## Definitions -/

/-- The Euclidean plane. -/
abbrev Plane : Type := EuclideanSpace ℝ (Fin 2)

/-- The unit vector `e(ψ) = (cos ψ, sin ψ)`. -/
def unitVec (ψ : ℝ) : Plane := !₂[Real.cos ψ, Real.sin ψ]

/-- The closed regular `n`-gon with centre `c`, apothem `a` and outward unit face normals
`e(φ + 2πk/n)`, `k = 0, …, n - 1`, as an intersection of `n` closed half-planes. -/
def regularPolygon (n : ℕ) (c : Plane) (φ a : ℝ) : Set Plane :=
  {x | ∀ k : ℕ, k < n → inner ℝ (x - c) (unitVec (φ + 2 * π * k / n)) ≤ a}

/-- A piece: the closed regular `N`-gon of side 1 with centre `p` and outward face normal `e(θ)`
(apothem `1 / (2 tan(π/N))`). -/
def piece (N : ℕ) (p : Plane) (θ : ℝ) : Set Plane :=
  regularPolygon N p θ (1 / (2 * Real.tan (π / N)))

/-- The container: the closed regular `M`-gon of side `s` with centre `c` and outward face
normal `e(φ)` (apothem `s / (2 tan(π/M))`). -/
def container (M : ℕ) (c : Plane) (φ s : ℝ) : Set Plane :=
  regularPolygon M c φ (s / (2 * Real.tan (π / M)))

/-- `P` regular `N`-gons of side 1, with centres `p i` and face-normal angles `θ i`, are packed
in the regular `M`-gon of side `s` with centre `c` and face-normal angle `φ`: each lies in the
container, and distinct pieces have disjoint interiors. -/
def IsPacking (N M P : ℕ) (s : ℝ) (c : Plane) (φ : ℝ) (p : Fin P → Plane) (θ : Fin P → ℝ) :
    Prop :=
  (∀ i, piece N (p i) (θ i) ⊆ container M c φ s) ∧
    Pairwise fun i j => Disjoint (interior (piece N (p i) (θ i))) (interior (piece N (p j) (θ j)))

/-- Some regular `M`-gon of side `s` holds a packing of `P` regular `N`-gons of side 1. -/
def Packs (N M P : ℕ) (s : ℝ) : Prop :=
  ∃ (c : Plane) (φ : ℝ) (p : Fin P → Plane) (θ : Fin P → ℝ), IsPacking N M P s c φ p θ

/-- `P` closed disks of diameter 1 with centres `q i` are packed in the regular `M`-gon of
side `s` with centre `c` and face-normal angle `φ`. -/
def IsDiskPacking (M P : ℕ) (s : ℝ) (c : Plane) (φ : ℝ) (q : Fin P → Plane) : Prop :=
  (∀ i, closedBall (q i) (1 / 2) ⊆ container M c φ s) ∧
    Pairwise fun i j =>
      Disjoint (interior (closedBall (q i) (1 / 2))) (interior (closedBall (q j) (1 / 2)))

/-- Some regular `M`-gon of side `s` holds a packing of `P` disks of diameter 1. -/
def DiskPacks (M P : ℕ) (s : ℝ) : Prop :=
  ∃ (c : Plane) (φ : ℝ) (q : Fin P → Plane), IsDiskPacking M P s c φ q

theorem mem_regularPolygon {n : ℕ} {c x : Plane} {φ a : ℝ} :
    x ∈ regularPolygon n c φ a ↔
      ∀ k : ℕ, k < n → inner ℝ (x - c) (unitVec (φ + 2 * π * k / n)) ≤ a :=
  Iff.rfl

/-! ## Coordinates -/

theorem sub_coord (x y : Plane) (i : Fin 2) : (x - y) i = x i - y i := by simp

theorem vec2_coord_zero (a b : ℝ) : (!₂[a, b] : Plane) 0 = a := by simp

theorem vec2_coord_one (a b : ℝ) : (!₂[a, b] : Plane) 1 = b := by simp

theorem inner_vec2 (x : Plane) (a b : ℝ) : inner ℝ x (!₂[a, b] : Plane) = x 0 * a + x 1 * b := by
  simp [PiLp.inner_apply, Fin.sum_univ_two]; ring

theorem inner_unitVec (x : Plane) (ψ : ℝ) :
    inner ℝ x (unitVec ψ) = x 0 * Real.cos ψ + x 1 * Real.sin ψ := by
  simp [unitVec, PiLp.inner_apply, Fin.sum_univ_two]; ring

theorem norm_sq_eq_coords (x : Plane) : ‖x‖ ^ 2 = x 0 ^ 2 + x 1 ^ 2 := by
  rw [EuclideanSpace.real_norm_sq_eq, Fin.sum_univ_two]

theorem norm_unitVec (ψ : ℝ) : ‖unitVec ψ‖ = 1 := by
  have h : ‖unitVec ψ‖ ^ 2 = 1 := by
    rw [norm_sq_eq_coords, unitVec, vec2_coord_zero, vec2_coord_one, Real.cos_sq_add_sin_sq]
  have h0 := norm_nonneg (unitVec ψ)
  nlinarith

theorem inner_unitVec_add_pi (x : Plane) (ψ : ℝ) :
    inner ℝ x (unitVec (ψ + π)) = -inner ℝ x (unitVec ψ) := by
  rw [inner_unitVec, inner_unitVec, Real.cos_add_pi, Real.sin_add_pi]; ring

/-- In the orthonormal frame `e(φ), e(φ + π/2)`, the squared distance is the sum of the squared
coordinate differences. -/
theorem dist_sq_eq_frame (x y : Plane) (φ : ℝ) :
    dist x y ^ 2 =
      inner ℝ (x - y) (unitVec φ) ^ 2 + inner ℝ (x - y) (unitVec (φ + π / 2)) ^ 2 := by
  rw [dist_eq_norm, norm_sq_eq_coords, inner_unitVec, inner_unitVec, Real.cos_add_pi_div_two,
    Real.sin_add_pi_div_two]
  linear_combination (-((x - y) 0 ^ 2 + (x - y) 1 ^ 2)) * Real.sin_sq_add_cos_sq φ

/-! ## Half-planes and disks (Lemmas 1 and 3 of the page) -/

/-- A point of the closed disk `B(p, ρ)` lies in every half-plane `⟨x - p, u⟩ ≤ ρ`, `‖u‖ = 1`. -/
theorem inner_le_of_mem_closedBall {x p u : Plane} {ρ : ℝ} (hu : ‖u‖ = 1)
    (hx : x ∈ closedBall p ρ) : inner ℝ (x - p) u ≤ ρ :=
  calc inner ℝ (x - p) u ≤ ‖x - p‖ * ‖u‖ := real_inner_le_norm _ _
    _ = dist x p := by rw [hu, mul_one, dist_eq_norm]
    _ ≤ ρ := mem_closedBall.mp hx

/-- Lemma 1 (incircle): a regular polygon with centre `c` and apothem `a` contains the closed
disk `B(c, a)`. -/
theorem closedBall_subset_regularPolygon (n : ℕ) (c : Plane) (φ a : ℝ) :
    closedBall c a ⊆ regularPolygon n c φ a := fun _ hx _ _ =>
  inner_le_of_mem_closedBall (norm_unitVec _) hx

/-- Lemma 3(1), the direction used: if the closed disk `B(p, ρ)` lies in the half-plane
`⟨x - c, u⟩ ≤ a` with `‖u‖ = 1`, then `⟨p - c, u⟩ ≤ a - ρ`. -/
theorem inner_le_of_closedBall_subset {p c u : Plane} {ρ a : ℝ} (hρ : 0 ≤ ρ) (hu : ‖u‖ = 1)
    (h : ∀ x ∈ closedBall p ρ, inner ℝ (x - c) u ≤ a) : inner ℝ (p - c) u ≤ a - ρ := by
  have hn : ‖ρ • u‖ = ρ := by rw [norm_smul, hu, mul_one, Real.norm_eq_abs, abs_of_nonneg hρ]
  have hmem : p + ρ • u ∈ closedBall p ρ := by
    have e : p + ρ • u - p = ρ • u := by abel
    rw [mem_closedBall, dist_eq_norm, e]
    exact hn.le
  have h1 := h _ hmem
  have h2 : inner ℝ (p + ρ • u - c) u = inner ℝ (p - c) u + ρ := by
    have e : p + ρ • u - c = (p - c) + ρ • u := by abel
    rw [e, inner_add_left, real_inner_smul_left, real_inner_self_eq_norm_sq, hu]; ring
  linarith

/-- Lemma 3(3), the direction used: if two sets contain closed disks of radius `r > 0` about `p`
and `q` and have disjoint interiors, then `|p - q| ≥ 2r`. -/
theorem two_mul_le_dist_of_disjoint_interior {K L : Set Plane} {p q : Plane} {r : ℝ}
    (hr : 0 < r) (hK : closedBall p r ⊆ K) (hL : closedBall q r ⊆ L)
    (h : Disjoint (interior K) (interior L)) : 2 * r ≤ dist p q := by
  have hK' : ball p r ⊆ interior K := by
    rw [← interior_closedBall p hr.ne']; exact interior_mono hK
  have hL' : ball q r ⊆ interior L := by
    rw [← interior_closedBall q hr.ne']; exact interior_mono hL
  have := (disjoint_ball_ball_iff hr hr).mp (h.mono hK' hL')
  linarith

/-- Two disks of diameter 1 with disjoint interiors have centres at distance at least 1. -/
theorem one_le_dist_of_disjoint_disks {p q : Plane}
    (h : Disjoint (interior (closedBall p (1 / 2))) (interior (closedBall q (1 / 2)))) :
    1 ≤ dist p q := by
  have := two_mul_le_dist_of_disjoint_interior (by norm_num : (0 : ℝ) < 1 / 2) subset_rfl
    subset_rfl h
  linarith

/-- Two sets on the two sides of a line `⟨x, v⟩ = b` (`v ≠ 0`) have disjoint interiors. -/
theorem disjoint_interior_of_separated {A B : Set Plane} {v : Plane} (hv : 0 < ‖v‖) {b : ℝ}
    (hA : ∀ x ∈ A, inner ℝ x v ≤ b) (hB : ∀ x ∈ B, b ≤ inner ℝ x v) :
    Disjoint (interior A) (interior B) := by
  rw [Set.disjoint_left]
  intro x hxA hxB
  obtain ⟨ε, hε, hball⟩ := Metric.isOpen_iff.mp isOpen_interior x hxA
  have hv0 : ‖v‖ ≠ 0 := hv.ne'
  have ht : 0 < ε / 2 / ‖v‖ := div_pos (half_pos hε) hv
  have htv : ε / 2 / ‖v‖ * ‖v‖ = ε / 2 := div_mul_cancel₀ (ε / 2) hv0
  have hmem : x + (ε / 2 / ‖v‖) • v ∈ ball x ε := by
    have e : x + (ε / 2 / ‖v‖) • v - x = (ε / 2 / ‖v‖) • v := by abel
    rw [mem_ball, dist_eq_norm, e, norm_smul, Real.norm_eq_abs, abs_of_pos ht, htv]
    linarith
  have h1 := hA _ (interior_subset (hball hmem))
  have h2 := hB _ (interior_subset hxB)
  rw [inner_add_left, real_inner_smul_left, real_inner_self_eq_norm_sq] at h1
  have h3 : 0 < ε / 2 / ‖v‖ * ‖v‖ ^ 2 := mul_pos ht (pow_pos hv 2)
  linarith

/-! ## The inscribed-disk bound (Lemma 2 of the page) -/

theorem tan_pi_div_pos {N : ℕ} (hN : 3 ≤ N) : 0 < Real.tan (π / N) := by
  have hN' : (3 : ℝ) ≤ N := by exact_mod_cast hN
  apply Real.tan_pos_of_pos_of_lt_pi_div_two
  · exact div_pos pi_pos (by linarith)
  · rw [div_lt_div_iff₀ (by linarith) (by norm_num)]
    nlinarith [pi_pos, mul_le_mul_of_nonneg_left hN' pi_pos.le]

/-- **Lemma 2 (inscribed-disk bound).** If some regular `M`-gon of side `s` holds `P` regular
`N`-gons of side 1 (`N ≥ 3`) with disjoint interiors, then some regular `M`-gon of side
`s · tan(π/N)` holds `P` disks of diameter 1 with disjoint interiors. In other words
`s(N, M, P) ≥ cot(π/N) · D(M, P)`. The disks are the inscribed disks of the pieces, scaled
by `tan(π/N)` about the centre of the container. -/
theorem diskPacks_of_packs {N M P : ℕ} (hN : 3 ≤ N) {s : ℝ} (h : Packs N M P s) :
    DiskPacks M P (s * Real.tan (π / N)) := by
  obtain ⟨c, φ, p, θ, hsub, hdisj⟩ := h
  have hτ : 0 < Real.tan (π / N) := tan_pi_div_pos hN
  have h2τ : 0 < 2 * Real.tan (π / N) := mul_pos two_pos hτ
  have hr : 0 < 1 / (2 * Real.tan (π / N)) := div_pos one_pos h2τ
  have hτr : Real.tan (π / N) * (1 / (2 * Real.tan (π / N))) = 1 / 2 := by
    rw [mul_one_div, div_eq_iff h2τ.ne']; ring
  have hball : ∀ i, closedBall (p i) (1 / (2 * Real.tan (π / N))) ⊆ piece N (p i) (θ i) :=
    fun i => closedBall_subset_regularPolygon _ _ _ _
  refine ⟨c, φ, fun i => c + Real.tan (π / N) • (p i - c), fun i => ?_, fun i j hij => ?_⟩
  · show closedBall (c + Real.tan (π / N) • (p i - c)) (1 / 2) ⊆
      container M c φ (s * Real.tan (π / N))
    intro x hx
    rw [container, mem_regularPolygon]
    intro k hk
    have h1 : inner ℝ (p i - c) (unitVec (φ + 2 * π * k / M)) ≤
        s / (2 * Real.tan (π / M)) - 1 / (2 * Real.tan (π / N)) :=
      inner_le_of_closedBall_subset hr.le (norm_unitVec _)
        (fun y hy => mem_regularPolygon.mp ((hball i).trans (hsub i) hy) k hk)
    have h2 := inner_le_of_mem_closedBall (norm_unitVec (φ + 2 * π * k / M)) hx
    have h3 : inner ℝ (x - c) (unitVec (φ + 2 * π * k / M)) =
        inner ℝ (x - (c + Real.tan (π / N) • (p i - c))) (unitVec (φ + 2 * π * k / M)) +
          Real.tan (π / N) * inner ℝ (p i - c) (unitVec (φ + 2 * π * k / M)) := by
      rw [← real_inner_smul_left, ← inner_add_left]
      congr 1
      abel
    have h4 : s * Real.tan (π / N) / (2 * Real.tan (π / M)) =
        Real.tan (π / N) * (s / (2 * Real.tan (π / M)) - 1 / (2 * Real.tan (π / N))) + 1 / 2 := by
      rw [mul_sub, hτr]; ring
    rw [h3, h4]
    nlinarith [mul_le_mul_of_nonneg_left h1 hτ.le]
  · have hd := two_mul_le_dist_of_disjoint_interior hr (hball i) (hball j) (hdisj hij)
    show Disjoint (interior (closedBall (c + Real.tan (π / N) • (p i - c)) (1 / 2)))
      (interior (closedBall (c + Real.tan (π / N) • (p j - c)) (1 / 2)))
    rw [interior_closedBall _ (by norm_num), interior_closedBall _ (by norm_num),
      disjoint_ball_ball_iff (by norm_num) (by norm_num)]
    have e : c + Real.tan (π / N) • (p i - c) - (c + Real.tan (π / N) • (p j - c)) =
        Real.tan (π / N) • (p i - p j) := by
      simp only [smul_sub]; abel
    have hq : dist (c + Real.tan (π / N) • (p i - c)) (c + Real.tan (π / N) • (p j - c)) =
        Real.tan (π / N) * dist (p i) (p j) := by
      rw [dist_eq_norm, dist_eq_norm, e, norm_smul, Real.norm_eq_abs, abs_of_pos hτ]
    rw [hq]
    have h5 : Real.tan (π / N) * (2 * (1 / (2 * Real.tan (π / N)))) = 1 := by
      rw [show Real.tan (π / N) * (2 * (1 / (2 * Real.tan (π / N)))) =
        2 * (Real.tan (π / N) * (1 / (2 * Real.tan (π / N)))) by ring, hτr]
      norm_num
    nlinarith [mul_le_mul_of_nonneg_left hd hτ.le]

/-! ## The square -/

theorem tan_pi_div_four_nat : Real.tan (π / ((4 : ℕ) : ℝ)) = 1 := by
  rw [Nat.cast_ofNat, Real.tan_pi_div_four]

/-- Membership in the square of side `s` with centre `c` and face normal `e(φ)`: both
coordinates in the frame `e(φ), e(φ + π/2)` are at most `s/2` in absolute value. -/
theorem mem_container_four {c x : Plane} {φ s : ℝ} :
    x ∈ container 4 c φ s ↔
      |inner ℝ (x - c) (unitVec φ)| ≤ s / 2 ∧ |inner ℝ (x - c) (unitVec (φ + π / 2))| ≤ s / 2 := by
  have ha : s / (2 * Real.tan (π / ((4 : ℕ) : ℝ))) = s / 2 := by
    rw [tan_pi_div_four_nat, mul_one]
  have e0 : φ + 2 * π * ((0 : ℕ) : ℝ) / ((4 : ℕ) : ℝ) = φ := by push_cast; ring
  have e1 : φ + 2 * π * ((1 : ℕ) : ℝ) / ((4 : ℕ) : ℝ) = φ + π / 2 := by push_cast; ring
  have e2 : φ + 2 * π * ((2 : ℕ) : ℝ) / ((4 : ℕ) : ℝ) = φ + π := by push_cast; ring
  have e3 : φ + 2 * π * ((3 : ℕ) : ℝ) / ((4 : ℕ) : ℝ) = (φ + π / 2) + π := by push_cast; ring
  rw [container, mem_regularPolygon, ha]
  constructor
  · intro h
    have h0 := h 0 (by norm_num)
    have h1 := h 1 (by norm_num)
    have h2 := h 2 (by norm_num)
    have h3 := h 3 (by norm_num)
    rw [e0] at h0
    rw [e1] at h1
    rw [e2, inner_unitVec_add_pi] at h2
    rw [e3, inner_unitVec_add_pi] at h3
    exact ⟨abs_le.mpr ⟨by linarith, h0⟩, abs_le.mpr ⟨by linarith, h1⟩⟩
  · rintro ⟨h0, h1⟩ k hk
    rw [abs_le] at h0 h1
    interval_cases k
    · rw [e0]; exact h0.2
    · rw [e1]; exact h1.2
    · rw [e2, inner_unitVec_add_pi]; linarith [h0.1]
    · rw [e3, inner_unitVec_add_pi]; linarith [h1.1]

/-- Lemma 3(1) for a square: a closed disk `B(q, ρ)` in the square of side `s` has its centre at
frame coordinates at most `s/2 - ρ` in absolute value. -/
theorem square_frame {c q : Plane} {φ s ρ : ℝ} (hρ : 0 ≤ ρ)
    (h : closedBall q ρ ⊆ container 4 c φ s) :
    |inner ℝ (q - c) (unitVec φ)| ≤ s / 2 - ρ ∧
      |inner ℝ (q - c) (unitVec (φ + π / 2))| ≤ s / 2 - ρ := by
  have hx : ∀ x ∈ closedBall q ρ, |inner ℝ (x - c) (unitVec φ)| ≤ s / 2 ∧
      |inner ℝ (x - c) (unitVec (φ + π / 2))| ≤ s / 2 :=
    fun x hx => mem_container_four.mp (h hx)
  have hn : ∀ ψ : ℝ, ‖-unitVec ψ‖ = 1 := fun ψ => by rw [norm_neg, norm_unitVec]
  have a1 : inner ℝ (q - c) (unitVec φ) ≤ s / 2 - ρ :=
    inner_le_of_closedBall_subset hρ (norm_unitVec φ)
      (fun x hx' => (abs_le.mp (hx x hx').1).2)
  have a2 : inner ℝ (q - c) (-unitVec φ) ≤ s / 2 - ρ :=
    inner_le_of_closedBall_subset hρ (hn φ)
      (fun x hx' => by rw [inner_neg_right]; linarith [(abs_le.mp (hx x hx').1).1])
  have b1 : inner ℝ (q - c) (unitVec (φ + π / 2)) ≤ s / 2 - ρ :=
    inner_le_of_closedBall_subset hρ (norm_unitVec _)
      (fun x hx' => (abs_le.mp (hx x hx').2).2)
  have b2 : inner ℝ (q - c) (-unitVec (φ + π / 2)) ≤ s / 2 - ρ :=
    inner_le_of_closedBall_subset hρ (hn _)
      (fun x hx' => by rw [inner_neg_right]; linarith [(abs_le.mp (hx x hx').2).1])
  rw [inner_neg_right] at a2 b2
  exact ⟨abs_le.mpr ⟨by linarith, a1⟩, abs_le.mpr ⟨by linarith, b1⟩⟩

/-! ## Disks in a square (Lemmas 3 and 4 of the page) -/

/-- **`D(4,2) ≥ 1 + √2/2`.** Two disks of diameter 1 with disjoint interiors in a square of
side `t` force `t ≥ 1 + √2/2`: their centres lie in the concentric square of side `t - 1`, at
distance at least 1, and two points of a square of side `t - 1` are at distance at most
`(t - 1)√2` (Lemma 4(a)). -/
theorem diskPacks_four_two {t : ℝ} (h : DiskPacks 4 2 t) : 1 + √2 / 2 ≤ t := by
  obtain ⟨c, φ, q, hsub, hdisj⟩ := h
  obtain ⟨ha0, hb0⟩ := square_frame (by norm_num) (hsub 0)
  obtain ⟨ha1, hb1⟩ := square_frame (by norm_num) (hsub 1)
  have hd := one_le_dist_of_disjoint_disks (hdisj (show (0 : Fin 2) ≠ 1 by decide))
  have hf := dist_sq_eq_frame (q 0) (q 1) φ
  have e : q 0 - q 1 = (q 0 - c) - (q 1 - c) := by abel
  rw [e, inner_sub_left (q 0 - c) (q 1 - c) (unitVec φ),
    inner_sub_left (q 0 - c) (q 1 - c) (unitVec (φ + π / 2))] at hf
  obtain ⟨ha0l, ha0r⟩ := abs_le.mp ha0
  obtain ⟨hb0l, hb0r⟩ := abs_le.mp hb0
  obtain ⟨ha1l, ha1r⟩ := abs_le.mp ha1
  obtain ⟨hb1l, hb1r⟩ := abs_le.mp hb1
  have hA : (inner ℝ (q 0 - c) (unitVec φ) - inner ℝ (q 1 - c) (unitVec φ)) ^ 2 ≤ (t - 1) ^ 2 :=
    sq_le_sq' (by linarith) (by linarith)
  have hB : (inner ℝ (q 0 - c) (unitVec (φ + π / 2)) -
      inner ℝ (q 1 - c) (unitVec (φ + π / 2))) ^ 2 ≤ (t - 1) ^ 2 :=
    sq_le_sq' (by linarith) (by linarith)
  have hd2 : 1 ≤ dist (q 0) (q 1) ^ 2 := by
    have h := mul_le_mul hd hd zero_le_one (le_trans zero_le_one hd)
    rw [one_mul] at h; rw [sq]; exact h
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have hb : (√2 / 2) ^ 2 ≤ (t - 1) ^ 2 := by
    rw [div_pow, h2]; linarith
  have := (sq_le_sq₀ (by positivity) (by linarith)).mp hb
  linarith

/-- **`D(4,5) ≥ 1 + √2`.** Five disks of diameter 1 with disjoint interiors in a square of side
`t` force `t ≥ 1 + √2`: their centres lie in the concentric square of side `t - 1`, at mutual
distances at least 1; two of them lie in one of its four closed quarter squares of side
`(t - 1)/2`, so they are at distance at most `(t - 1)√2/2` (Lemma 4(b)). -/
theorem diskPacks_four_five {t : ℝ} (h : DiskPacks 4 5 t) : 1 + √2 ≤ t := by
  obtain ⟨c, φ, q, hsub, hdisj⟩ := h
  have hfr := fun i => square_frame (by norm_num) (hsub i)
  -- The quarter square of a centre: the signs of its two frame coordinates.
  obtain ⟨i, j, hij, hf⟩ := Fintype.exists_ne_map_eq_of_card_lt
    (fun i => (decide (0 ≤ inner ℝ (q i - c) (unitVec φ)),
      decide (0 ≤ inner ℝ (q i - c) (unitVec (φ + π / 2))))) (by simp)
  simp only [Prod.mk.injEq, decide_eq_decide] at hf
  obtain ⟨hfa, hfb⟩ := hf
  have hd := one_le_dist_of_disjoint_disks (hdisj hij)
  have hframe := dist_sq_eq_frame (q i) (q j) φ
  have e : q i - q j = (q i - c) - (q j - c) := by abel
  rw [e, inner_sub_left (q i - c) (q j - c) (unitVec φ),
    inner_sub_left (q i - c) (q j - c) (unitVec (φ + π / 2))] at hframe
  have key : ∀ x y m : ℝ, |x| ≤ m → |y| ≤ m → (0 ≤ x ↔ 0 ≤ y) → (x - y) ^ 2 ≤ m ^ 2 := by
    intro x y m hx hy hxy
    obtain ⟨hxl, hxr⟩ := abs_le.mp hx
    obtain ⟨hyl, hyr⟩ := abs_le.mp hy
    by_cases h0 : 0 ≤ x
    · have h0' := hxy.mp h0
      exact sq_le_sq' (by linarith) (by linarith)
    · have h0' : ¬0 ≤ y := fun h' => h0 (hxy.mpr h')
      push Not at h0 h0'
      exact sq_le_sq' (by linarith) (by linarith)
  have hA := key _ _ _ (hfr i).1 (hfr j).1 hfa
  have hB := key _ _ _ (hfr i).2 (hfr j).2 hfb
  have hm : 0 ≤ t / 2 - 1 / 2 := le_trans (abs_nonneg _) (hfr i).1
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have hd2 : 1 ≤ dist (q i) (q j) ^ 2 := by
    have h := mul_le_mul hd hd zero_le_one (le_trans zero_le_one hd)
    rw [one_mul] at h; rw [sq]; exact h
  have hb : (√2 / 2) ^ 2 ≤ (t / 2 - 1 / 2) ^ 2 := by
    rw [div_pow, h2]; linarith
  have := (sq_le_sq₀ (by positivity) hm).mp hb
  linarith

/-! ## Regular octagons -/

/-- Lemma T: `tan(π/8) = √2 - 1`. -/
theorem tan_pi_div_eight : Real.tan (π / 8) = √2 - 1 := by
  have hc : 0 < Real.cos (π / 8) :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [pi_pos], by linarith [pi_pos]⟩
  have hs : 0 < Real.sin (π / 8) := Real.sin_pos_of_pos_of_lt_pi (by positivity) (by linarith [pi_pos])
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have hr : 0 ≤ √2 - 1 := by nlinarith [Real.sqrt_nonneg 2]
  have hcos2 : Real.cos (π / 8) ^ 2 = 1 / 2 + √2 / 4 := by
    rw [Real.cos_sq (π / 8), show 2 * (π / 8) = π / 4 by ring, Real.cos_pi_div_four]; ring
  have hsq : Real.sin (π / 8) ^ 2 = ((√2 - 1) * Real.cos (π / 8)) ^ 2 := by
    rw [Real.sin_sq, mul_pow, hcos2]; linear_combination (-√2 / 4) * h2
  rw [Real.tan_eq_sin_div_cos, div_eq_iff hc.ne']
  exact (sq_eq_sq₀ hs.le (mul_nonneg hr hc.le)).mp hsq

/-- The apothem of the regular octagon of side 1: `cot(π/8)/2 = (1 + √2)/2`. -/
theorem piece8_apothem : 1 / (2 * Real.tan (π / ((8 : ℕ) : ℝ))) = (1 + √2) / 2 := by
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  rw [Nat.cast_ofNat, tan_pi_div_eight]
  rw [one_div]
  exact inv_eq_of_mul_eq_one_right (by linear_combination h2)

/-- The regular octagon of side 1 with centre `p` and face normals `e(kπ/4)`: the coordinate
differences `(u, v) = x - p` satisfy `|u|, |v| ≤ (1 + √2)/2` and `|u ± v| ≤ 1 + √2/2`. -/
theorem piece8_bounds {p x : Plane} (hx : x ∈ piece 8 p 0) :
    |x 0 - p 0| ≤ (1 + √2) / 2 ∧ |x 1 - p 1| ≤ (1 + √2) / 2 ∧
      |(x 0 - p 0) + (x 1 - p 1)| ≤ 1 + √2 / 2 ∧ |(x 0 - p 0) - (x 1 - p 1)| ≤ 1 + √2 / 2 := by
  rw [piece, mem_regularPolygon, piece8_apothem] at hx
  have h : ∀ k : ℕ, k < 8 → (x 0 - p 0) * Real.cos (k * (π / 4)) +
      (x 1 - p 1) * Real.sin (k * (π / 4)) ≤ (1 + √2) / 2 := by
    intro k hk
    have := hx k hk
    rw [inner_unitVec, sub_coord, sub_coord,
      show (0 : ℝ) + 2 * π * (k : ℝ) / ((8 : ℕ) : ℝ) = k * (π / 4) by push_cast; ring] at this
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
  have key : ∀ u : ℝ, u * (√2 / 2) ≤ (1 + √2) / 2 → u ≤ 1 + √2 / 2 := by
    intro u hu
    have hpos : 0 < √2 / 2 := by positivity
    have e : (1 + √2) / 2 = (1 + √2 / 2) * (√2 / 2) := by linear_combination (-1 / 4 : ℝ) * h2
    rw [e] at hu
    exact le_of_mul_le_mul_right hu hpos
  refine ⟨abs_le.mpr ⟨by linarith, by linarith⟩, abs_le.mpr ⟨by linarith, by linarith⟩,
    abs_le.mpr ⟨?_, key _ (by linarith)⟩, abs_le.mpr ⟨?_, key _ (by linarith)⟩⟩
  · have := key (-((x 0 - p 0) + (x 1 - p 1))) (by linarith)
    linarith
  · have := key (-((x 0 - p 0) - (x 1 - p 1))) (by linarith)
    linarith

/-- Conversely, the eight inequalities of `piece8_bounds` describe the octagon. -/
theorem mem_piece8_of_bounds {p x : Plane}
    (h0 : |x 0 - p 0| ≤ (1 + √2) / 2) (h1 : |x 1 - p 1| ≤ (1 + √2) / 2)
    (h2 : |(x 0 - p 0) + (x 1 - p 1)| ≤ 1 + √2 / 2)
    (h3 : |(x 0 - p 0) - (x 1 - p 1)| ≤ 1 + √2 / 2) : x ∈ piece 8 p 0 := by
  obtain ⟨a0, a0'⟩ := abs_le.mp h0
  obtain ⟨a1, a1'⟩ := abs_le.mp h1
  obtain ⟨a2, a2'⟩ := abs_le.mp h2
  obtain ⟨a3, a3'⟩ := abs_le.mp h3
  have hs2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have key : ∀ u : ℝ, u ≤ 1 + √2 / 2 → u * (√2 / 2) ≤ (1 + √2) / 2 := by
    intro u hu
    have e : (1 + √2) / 2 = (1 + √2 / 2) * (√2 / 2) := by
      linear_combination (-1 / 4 : ℝ) * hs2
    rw [e]
    exact mul_le_mul_of_nonneg_right hu (by positivity)
  rw [piece, mem_regularPolygon, piece8_apothem]
  intro k hk
  rw [inner_unitVec, sub_coord, sub_coord,
    show (0 : ℝ) + 2 * π * (k : ℝ) / ((8 : ℕ) : ℝ) = k * (π / 4) by push_cast; ring]
  interval_cases k
  · rw [show ((0 : ℕ) : ℝ) * (π / 4) = 0 by push_cast; ring, Real.cos_zero, Real.sin_zero]
    linarith
  · rw [show ((1 : ℕ) : ℝ) * (π / 4) = π / 4 by push_cast; ring, Real.cos_pi_div_four,
      Real.sin_pi_div_four]
    have := key _ a2'
    linarith
  · rw [show ((2 : ℕ) : ℝ) * (π / 4) = π / 2 by push_cast; ring, Real.cos_pi_div_two,
      Real.sin_pi_div_two]
    linarith
  · rw [show ((3 : ℕ) : ℝ) * (π / 4) = π / 4 + π / 2 by push_cast; ring,
      Real.cos_add_pi_div_two, Real.sin_add_pi_div_two, Real.cos_pi_div_four,
      Real.sin_pi_div_four]
    have := key (-((x 0 - p 0) - (x 1 - p 1))) (by linarith)
    linarith
  · rw [show ((4 : ℕ) : ℝ) * (π / 4) = π by push_cast; ring, Real.cos_pi, Real.sin_pi]
    linarith
  · rw [show ((5 : ℕ) : ℝ) * (π / 4) = π / 4 + π by push_cast; ring, Real.cos_add_pi,
      Real.sin_add_pi, Real.cos_pi_div_four, Real.sin_pi_div_four]
    have := key (-((x 0 - p 0) + (x 1 - p 1))) (by linarith)
    linarith
  · rw [show ((6 : ℕ) : ℝ) * (π / 4) = π / 2 + π by push_cast; ring, Real.cos_add_pi,
      Real.sin_add_pi, Real.cos_pi_div_two, Real.sin_pi_div_two]
    linarith
  · rw [show ((7 : ℕ) : ℝ) * (π / 4) = (π / 4 + π / 2) + π by push_cast; ring,
      Real.cos_add_pi, Real.sin_add_pi, Real.cos_add_pi_div_two, Real.sin_add_pi_div_two,
      Real.cos_pi_div_four, Real.sin_pi_div_four]
    have := key ((x 0 - p 0) - (x 1 - p 1)) a3'
    linarith

/-- A check of the side length in the definition of `piece`: the face of the octagon
`piece 8 0 0` with outward normal `e(0)` lies on the line `x₁ = (1 + √2)/2`, and the points of
the octagon on that line are exactly those with `|x₂| ≤ 1/2`, a segment of length 1. -/
theorem piece8_face (y : ℝ) :
    (!₂[(1 + √2) / 2, y] : Plane) ∈ piece 8 0 0 ↔ |y| ≤ 1 / 2 := by
  have hz0 : (0 : Plane) 0 = 0 := by simp
  have hz1 : (0 : Plane) 1 = 0 := by simp
  have hx0 := vec2_coord_zero ((1 + √2) / 2) y
  have hx1 := vec2_coord_one ((1 + √2) / 2) y
  have hs := Real.sqrt_nonneg 2
  constructor
  · intro h
    obtain ⟨-, -, b2, b3⟩ := piece8_bounds h
    obtain ⟨-, b2'⟩ := abs_le.mp b2
    obtain ⟨-, b3r⟩ := abs_le.mp b3
    rw [abs_le]; constructor <;> linarith
  · intro h
    obtain ⟨hl, hr⟩ := abs_le.mp h
    apply mem_piece8_of_bounds <;> rw [abs_le] <;> constructor <;> linarith

/-- An octagon with face normals `e(kπ/4)` whose centre `p` satisfies `|p_i| + (1 + √2)/2 ≤ s/2`
lies in the axis-parallel square `[-s/2, s/2]²`. -/
theorem piece8_subset_square {p : Plane} {s : ℝ} (h0 : (1 + √2) / 2 - s / 2 ≤ p 0)
    (h0' : p 0 ≤ s / 2 - (1 + √2) / 2) (h1 : (1 + √2) / 2 - s / 2 ≤ p 1)
    (h1' : p 1 ≤ s / 2 - (1 + √2) / 2) : piece 8 p 0 ⊆ container 4 0 0 s := by
  intro x hx
  obtain ⟨b0, b1, -, -⟩ := piece8_bounds hx
  obtain ⟨b0l, b0r⟩ := abs_le.mp b0
  obtain ⟨b1l, b1r⟩ := abs_le.mp b1
  rw [mem_container_four, sub_zero, zero_add, inner_unitVec, inner_unitVec, Real.cos_zero,
    Real.sin_zero, Real.cos_pi_div_two, Real.sin_pi_div_two]
  constructor
  · rw [abs_le]; constructor <;> linarith
  · rw [abs_le]; constructor <;> linarith

/-- Two octagons with face normals `e(kπ/4)` whose centres differ by at least `1 + √2` in the
first coordinate have disjoint interiors (a vertical line separates them). -/
theorem sep_x {p q : Plane} (h : 1 + √2 ≤ q 0 - p 0) :
    Disjoint (interior (piece 8 p 0)) (interior (piece 8 q 0)) := by
  have hv : 0 < ‖(!₂[1, 0] : Plane)‖ := by
    have := norm_sq_eq_coords (!₂[1, 0] : Plane)
    rw [vec2_coord_zero, vec2_coord_one] at this
    nlinarith [norm_nonneg (!₂[1, 0] : Plane)]
  refine disjoint_interior_of_separated hv (b := p 0 + (1 + √2) / 2) (fun x hx => ?_)
    (fun x hx => ?_)
  · obtain ⟨b0, -, -, -⟩ := piece8_bounds hx
    have hb := abs_le.mp b0
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨b0, -, -, -⟩ := piece8_bounds hx
    have hb := abs_le.mp b0
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-- As `sep_x`, for the second coordinate. -/
theorem sep_y {p q : Plane} (h : 1 + √2 ≤ q 1 - p 1) :
    Disjoint (interior (piece 8 p 0)) (interior (piece 8 q 0)) := by
  have hv : 0 < ‖(!₂[0, 1] : Plane)‖ := by
    have := norm_sq_eq_coords (!₂[0, 1] : Plane)
    rw [vec2_coord_zero, vec2_coord_one] at this
    nlinarith [norm_nonneg (!₂[0, 1] : Plane)]
  refine disjoint_interior_of_separated hv (b := p 1 + (1 + √2) / 2) (fun x hx => ?_)
    (fun x hx => ?_)
  · obtain ⟨-, b1, -, -⟩ := piece8_bounds hx
    have hb := abs_le.mp b1
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨-, b1, -, -⟩ := piece8_bounds hx
    have hb := abs_le.mp b1
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-- Two octagons with face normals `e(kπ/4)` whose centres differ by at least `2 + √2` in the
sum of the coordinates have disjoint interiors (a line of slope `-1` separates them). -/
theorem sep_diag {p q : Plane} (h : 2 + √2 ≤ (q 0 + q 1) - (p 0 + p 1)) :
    Disjoint (interior (piece 8 p 0)) (interior (piece 8 q 0)) := by
  have hv : 0 < ‖(!₂[1, 1] : Plane)‖ := by
    have := norm_sq_eq_coords (!₂[1, 1] : Plane)
    rw [vec2_coord_zero, vec2_coord_one] at this
    nlinarith [norm_nonneg (!₂[1, 1] : Plane)]
  refine disjoint_interior_of_separated hv (b := p 0 + p 1 + (1 + √2 / 2)) (fun x hx => ?_)
    (fun x hx => ?_)
  · obtain ⟨-, -, b2, -⟩ := piece8_bounds hx
    have hb := abs_le.mp b2
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨-, -, b2, -⟩ := piece8_bounds hx
    have hb := abs_le.mp b2
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-- As `sep_diag`, for the difference of the coordinates (a line of slope `1`). -/
theorem sep_antidiag {p q : Plane} (h : 2 + √2 ≤ (q 0 - q 1) - (p 0 - p 1)) :
    Disjoint (interior (piece 8 p 0)) (interior (piece 8 q 0)) := by
  have hv : 0 < ‖(!₂[1, -1] : Plane)‖ := by
    have := norm_sq_eq_coords (!₂[1, -1] : Plane)
    rw [vec2_coord_zero, vec2_coord_one] at this
    nlinarith [norm_nonneg (!₂[1, -1] : Plane)]
  refine disjoint_interior_of_separated hv (b := p 0 - p 1 + (1 + √2 / 2)) (fun x hx => ?_)
    (fun x hx => ?_)
  · obtain ⟨-, -, -, b3⟩ := piece8_bounds hx
    have hb := abs_le.mp b3
    rw [inner_vec2]; linarith [hb.1, hb.2]
  · obtain ⟨-, -, -, b3⟩ := piece8_bounds hx
    have hb := abs_le.mp b3
    rw [inner_vec2]; linarith [hb.1, hb.2]

/-! ## Theorem 1: two octagons, `s(8,4,2) = 2 + (3/2)√2` -/

/-- **Lower bound of Theorem 1.** Every square that holds two regular octagons of side 1 with
disjoint interiors (any positions, any orientations) has side at least `2 + (3/2)√2`. -/
theorem octagons_two_lower {s : ℝ} (h : Packs 8 4 2 s) : 2 + 3 / 2 * √2 ≤ s := by
  have hD := diskPacks_four_two (diskPacks_of_packs (by norm_num) h)
  rw [Nat.cast_ofNat, tan_pi_div_eight] at hD
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have hpos : 0 ≤ √2 + 1 := by positivity
  have h3 := mul_le_mul_of_nonneg_right hD hpos
  have e1 : s * (√2 - 1) * (√2 + 1) = s := by linear_combination s * h2
  have e2 : (1 + √2 / 2) * (√2 + 1) = 2 + 3 / 2 * √2 := by linear_combination (1 / 2 : ℝ) * h2
  linarith

/-- The packing of Theorem 1: centres `±(h, h)` with `h = 1/2 + √2/4`, face normals `e(kπ/4)`;
the two octagons touch along the line `x₁ + x₂ = 0`. -/
theorem isPacking_two :
    IsPacking 8 4 2 (2 + 3 / 2 * √2) 0 0
      ![!₂[-(1 / 2 + √2 / 4), -(1 / 2 + √2 / 4)], !₂[1 / 2 + √2 / 4, 1 / 2 + √2 / 4]]
      (fun _ => 0) := by
  have hs := Real.sqrt_nonneg 2
  have hsep : Disjoint (interior (piece 8 !₂[-(1 / 2 + √2 / 4), -(1 / 2 + √2 / 4)] 0))
      (interior (piece 8 !₂[1 / 2 + √2 / 4, 1 / 2 + √2 / 4] 0)) := by
    apply sep_diag
    have e0 := vec2_coord_zero (1 / 2 + √2 / 4) (1 / 2 + √2 / 4)
    have e1 := vec2_coord_one (1 / 2 + √2 / 4) (1 / 2 + √2 / 4)
    have e2 := vec2_coord_zero (-(1 / 2 + √2 / 4)) (-(1 / 2 + √2 / 4))
    have e3 := vec2_coord_one (-(1 / 2 + √2 / 4)) (-(1 / 2 + √2 / 4))
    linarith
  refine ⟨fun i => ?_, fun i j hij => ?_⟩
  · fin_cases i <;>
      exact piece8_subset_square (by simp; linarith) (by simp; linarith)
        (by simp; linarith) (by simp; linarith)
  · fin_cases i <;> fin_cases j
    · exact absurd rfl hij
    · exact hsep
    · exact hsep.symm
    · exact absurd rfl hij

/-- The packing of Theorem 1 exists. -/
theorem packs_two : Packs 8 4 2 (2 + 3 / 2 * √2) := ⟨_, _, _, _, isPacking_two⟩

/-- **Theorem 1.** `s(8,4,2) = 2 + (3/2)√2`: the least side of a square that holds two regular
octagons of side 1 with disjoint interiors. -/
theorem s_8_4_2 : IsLeast {s | Packs 8 4 2 s} (2 + 3 / 2 * √2) := by
  refine ⟨packs_two, ?_⟩
  intro s hs
  exact octagons_two_lower hs

/-! ## Theorem 2: five octagons, `s(8,4,5) = 3 + 2√2` -/

/-- **Lower bound of Theorem 2, from the disk value.** If every square that holds five disks of
diameter 1 with disjoint interiors has side at least `1 + √2` (the classical value `D(4,5)`),
then every square that holds five regular octagons of side 1 has side at least `3 + 2√2`. -/
theorem octagons_five_lower_of_disk_bound (hD : ∀ t, DiskPacks 4 5 t → 1 + √2 ≤ t) {s : ℝ}
    (h : Packs 8 4 5 s) : 3 + 2 * √2 ≤ s := by
  have hD' := hD _ (diskPacks_of_packs (by norm_num) h)
  rw [Nat.cast_ofNat, tan_pi_div_eight] at hD'
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  have hpos : 0 ≤ √2 + 1 := by positivity
  have h3 := mul_le_mul_of_nonneg_right hD' hpos
  have e1 : s * (√2 - 1) * (√2 + 1) = s := by linear_combination s * h2
  have e2 : (1 + √2) * (√2 + 1) = 3 + 2 * √2 := by linear_combination h2
  linarith

/-- **Lower bound of Theorem 2.** Every square that holds five regular octagons of side 1 with
disjoint interiors has side at least `3 + 2√2`. -/
theorem octagons_five_lower {s : ℝ} (h : Packs 8 4 5 s) : 3 + 2 * √2 ≤ s :=
  octagons_five_lower_of_disk_bound (fun _ => diskPacks_four_five) h

/-- The packing of Theorem 2: one octagon at the centre and four at the corners, with centre
offset `1 + √2/2`, all with face normals `e(kπ/4)`. -/
theorem isPacking_five :
    IsPacking 8 4 5 (3 + 2 * √2) 0 0
      ![!₂[0, 0], !₂[1 + √2 / 2, 1 + √2 / 2], !₂[-(1 + √2 / 2), 1 + √2 / 2],
        !₂[-(1 + √2 / 2), -(1 + √2 / 2)], !₂[1 + √2 / 2, -(1 + √2 / 2)]]
      (fun _ => 0) := by
  have hs := Real.sqrt_nonneg 2
  refine ⟨fun i => ?_, fun i j hij => ?_⟩
  · fin_cases i <;>
      exact piece8_subset_square (by simp; linarith) (by simp; linarith)
        (by simp; linarith) (by simp; linarith)
  · fin_cases i <;> fin_cases j <;>
      first
      | exact absurd rfl hij
      | (refine sep_x ?_; simp; linarith)
      | (refine (sep_x ?_).symm; simp; linarith)
      | (refine sep_y ?_; simp; linarith)
      | (refine (sep_y ?_).symm; simp; linarith)
      | (refine sep_diag ?_; simp; linarith)
      | (refine (sep_diag ?_).symm; simp; linarith)
      | (refine sep_antidiag ?_; simp; linarith)
      | (refine (sep_antidiag ?_).symm; simp; linarith)

/-- The packing of Theorem 2 exists. -/
theorem packs_five : Packs 8 4 5 (3 + 2 * √2) := ⟨_, _, _, _, isPacking_five⟩

/-- **Theorem 2, from the disk value.** If `D(4,5) ≥ 1 + √2` (stated as the hypothesis `hD`),
then `s(8,4,5) = 3 + 2√2`. -/
theorem s_8_4_5_of_disk_bound (hD : ∀ t, DiskPacks 4 5 t → 1 + √2 ≤ t) :
    IsLeast {s | Packs 8 4 5 s} (3 + 2 * √2) := by
  refine ⟨packs_five, ?_⟩
  intro s hs
  exact octagons_five_lower_of_disk_bound hD hs

/-- **Theorem 2.** `s(8,4,5) = 3 + 2√2`: the least side of a square that holds five regular
octagons of side 1 with disjoint interiors. The disk bound `D(4,5) ≥ 1 + √2` is proved above
(`diskPacks_four_five`), so no hypothesis remains. -/
theorem s_8_4_5 : IsLeast {s | Packs 8 4 5 s} (3 + 2 * √2) :=
  s_8_4_5_of_disk_bound fun _ => diskPacks_four_five

/-! ## The disk values `D(4,2) = 1 + √2/2` and `D(4,5) = 1 + √2` -/

/-- A disk of diameter 1 whose centre `q` satisfies `|q_i| ≤ t/2 - 1/2` lies in the
axis-parallel square `[-t/2, t/2]²`. -/
theorem disk_subset_square {q : Plane} {t : ℝ} (h0 : 1 / 2 - t / 2 ≤ q 0)
    (h0' : q 0 ≤ t / 2 - 1 / 2) (h1 : 1 / 2 - t / 2 ≤ q 1) (h1' : q 1 ≤ t / 2 - 1 / 2) :
    closedBall q (1 / 2) ⊆ container 4 0 0 t := by
  intro x hx
  have hd : ‖x - q‖ ≤ 1 / 2 := by rw [← dist_eq_norm]; exact mem_closedBall.mp hx
  have hn : ‖x - q‖ ^ 2 = (x 0 - q 0) ^ 2 + (x 1 - q 1) ^ 2 := by
    rw [norm_sq_eq_coords, sub_coord, sub_coord]
  have hnn := norm_nonneg (x - q)
  have hsq : ‖x - q‖ ^ 2 ≤ 1 / 4 := by nlinarith [mul_le_mul_of_nonneg_left hd hnn]
  have ha : (x 0 - q 0) ^ 2 ≤ 1 / 4 := by nlinarith [sq_nonneg (x 1 - q 1)]
  have hb : (x 1 - q 1) ^ 2 ≤ 1 / 4 := by nlinarith [sq_nonneg (x 0 - q 0)]
  have ha' : -(1 / 2) ≤ x 0 - q 0 ∧ x 0 - q 0 ≤ 1 / 2 := ⟨by nlinarith, by nlinarith⟩
  have hb' : -(1 / 2) ≤ x 1 - q 1 ∧ x 1 - q 1 ≤ 1 / 2 := ⟨by nlinarith, by nlinarith⟩
  obtain ⟨a0, a0'⟩ := ha'
  obtain ⟨b0, b0'⟩ := hb'
  rw [mem_container_four, sub_zero, zero_add, inner_unitVec, inner_unitVec, Real.cos_zero,
    Real.sin_zero, Real.cos_pi_div_two, Real.sin_pi_div_two]
  constructor
  · rw [abs_le]; constructor <;> linarith
  · rw [abs_le]; constructor <;> linarith

/-- Two disks of diameter 1 whose centres are at squared distance at least 1 have disjoint
interiors. -/
theorem disks_disjoint_of_sq {p q : Plane} (h : 1 ≤ (p 0 - q 0) ^ 2 + (p 1 - q 1) ^ 2) :
    Disjoint (interior (closedBall p (1 / 2))) (interior (closedBall q (1 / 2))) := by
  rw [interior_closedBall _ (by norm_num), interior_closedBall _ (by norm_num),
    disjoint_ball_ball_iff (by norm_num) (by norm_num)]
  have hn : dist p q ^ 2 = (p 0 - q 0) ^ 2 + (p 1 - q 1) ^ 2 := by
    rw [dist_eq_norm, norm_sq_eq_coords, sub_coord, sub_coord]
  have h0 := dist_nonneg (x := p) (y := q)
  nlinarith

/-- The packing `sq_2`: centres `±(√2/4, √2/4)` in the square of side `1 + √2/2`. -/
theorem isDiskPacking_two :
    IsDiskPacking 4 2 (1 + √2 / 2) 0 0 ![!₂[-(√2 / 4), -(√2 / 4)], !₂[√2 / 4, √2 / 4]] := by
  have hs := Real.sqrt_nonneg 2
  have h1 := Real.one_lt_sqrt_two
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  refine ⟨fun i => ?_, fun i j hij => ?_⟩
  · fin_cases i <;>
      exact disk_subset_square (by simp; linarith) (by simp; linarith)
        (by simp; linarith) (by simp; linarith)
  · fin_cases i <;> fin_cases j <;>
      first
      | exact absurd rfl hij
      | (refine disks_disjoint_of_sq ?_; simp; nlinarith [h2, hs, h1])

set_option linter.unusedTactic false in
set_option linter.unreachableTactic false in
set_option linter.unnecessarySeqFocus false in
/-- The packing `sq_5`: centres `0` and `(±√2/2, ±√2/2)` in the square of side `1 + √2`. -/
theorem isDiskPacking_five :
    IsDiskPacking 4 5 (1 + √2) 0 0
      ![!₂[0, 0], !₂[√2 / 2, √2 / 2], !₂[-(√2 / 2), √2 / 2], !₂[-(√2 / 2), -(√2 / 2)],
        !₂[√2 / 2, -(√2 / 2)]] := by
  have hs := Real.sqrt_nonneg 2
  have h1 := Real.one_lt_sqrt_two
  have h2 := Real.sq_sqrt (show (0 : ℝ) ≤ 2 by norm_num)
  refine ⟨fun i => ?_, fun i j hij => ?_⟩
  · fin_cases i <;>
      exact disk_subset_square (by simp; linarith) (by simp; linarith)
        (by simp; linarith) (by simp; linarith)
  · fin_cases i <;> fin_cases j <;>
      first
      | exact absurd rfl hij
      | (refine disks_disjoint_of_sq ?_
         -- `simp` closes some of these goals, and states others as `1 ≤ |a|`
         (try simp) <;>
           first
           | nlinarith [h2, hs, h1]
           | exact le_abs.mpr (Or.inl (by nlinarith [h2, hs, h1]))
           | exact le_abs.mpr (Or.inr (by nlinarith [h2, hs, h1])))

/-- `D(4,2) = 1 + √2/2`: the least side of a square that holds two disks of diameter 1 with
disjoint interiors. -/
theorem diskPacks_four_two_optimal : IsLeast {t | DiskPacks 4 2 t} (1 + √2 / 2) := by
  refine ⟨⟨_, _, _, isDiskPacking_two⟩, ?_⟩
  intro t ht
  exact diskPacks_four_two ht

/-- `D(4,5) = 1 + √2`: the least side of a square that holds five disks of diameter 1 with
disjoint interiors (the classical value; the lower bound is `diskPacks_four_five`). -/
theorem diskPacks_four_five_optimal : IsLeast {t | DiskPacks 4 5 t} (1 + √2) := by
  refine ⟨⟨_, _, _, isDiskPacking_five⟩, ?_⟩
  intro t ht
  exact diskPacks_four_five ht

end PolyPack.TightBounds
