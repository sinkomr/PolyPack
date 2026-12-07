import Mathlib

/-!
# Two pieces in a regular polygon: definitions and general lemmas

Points are elements of `ℝ × ℝ`. `dot` is the Euclidean inner product, written out, and
`e θ = (cos θ, sin θ)` is the unit vector at angle `θ`. The topology on `ℝ × ℝ` is the product
topology, which is the Euclidean one, so `interior` is the usual interior in the plane.

* `regPoly N c φ ρ` is the closed regular `N`-gon with centre `c`, outward face normals
  `e (φ + 2πk/N)` (`k = 0, …, N-1`) and inradius `ρ`, given as an intersection of `N` closed
  half-planes.
* `piece N c φ` is the regular `N`-gon of side 1 (inradius `inr N = cot(π/N)/2`) with centre `c`
  and face normals `e (φ + 2πk/N)`. Every regular `N`-gon of side 1 in the plane is of this form.
* `cont M s` is the regular `M`-gon of side `s` centred at the origin with a vertex (the apex)
  on the positive `y`-axis: its outward edge normals are `e (π/2 + π/M + 2πj/M)` and its inradius
  is `s * inr M`.
* `IsPacking K A B` says that `A` and `B` lie in `K` and have disjoint interiors.

The general lemmas are the ones of Section 4 of the page "Two squares in a regular pentagon":
the separating line (Lemma 2), the corner bound (Lemma 3), and the support-function facts
(Lemma 1) in the forms needed below.
-/

noncomputable section

open Real Set Filter Topology

namespace PolyPack.TwoPieces

/-- The Euclidean inner product on `ℝ × ℝ`. -/
def dot (u v : ℝ × ℝ) : ℝ := u.1 * v.1 + u.2 * v.2

/-- The unit vector at angle `θ`. -/
def e (θ : ℝ) : ℝ × ℝ := (cos θ, sin θ)

/-- The closed regular `N`-gon with centre `c`, outward face normals `e (φ + 2πk/N)` for
`k = 0, …, N-1`, and inradius `ρ`: the intersection of `N` closed half-planes. -/
def regPoly (N : ℕ) (c : ℝ × ℝ) (φ ρ : ℝ) : Set (ℝ × ℝ) :=
  {x | ∀ k : Fin N, dot (e (φ + 2 * π * (k : ℕ) / N)) (x - c) ≤ ρ}

/-- The inradius `cot(π/N)/2` of the regular `N`-gon of side 1. -/
def inr (N : ℕ) : ℝ := cos (π / N) / (2 * sin (π / N))

/-- The circumradius `1/(2 sin(π/N))` of the regular `N`-gon of side 1. -/
def circR (N : ℕ) : ℝ := 1 / (2 * sin (π / N))

/-- A piece: the closed regular `N`-gon of side 1 with centre `c` and face normals
`e (φ + 2πk/N)`. -/
def piece (N : ℕ) (c : ℝ × ℝ) (φ : ℝ) : Set (ℝ × ℝ) := regPoly N c φ (inr N)

/-- The container: the closed regular `M`-gon of side `s` centred at the origin, with outward edge
normals `e (π/2 + π/M + 2πj/M)`; its apex `s R_M e(π/2)` is on the positive `y`-axis. -/
def cont (M : ℕ) (s : ℝ) : Set (ℝ × ℝ) := regPoly M 0 (π / 2 + π / M) (s * inr M)

/-- `A` and `B` lie in `K` and have disjoint interiors. -/
def IsPacking (K A B : Set (ℝ × ℝ)) : Prop :=
  A ⊆ K ∧ B ⊆ K ∧ Disjoint (interior A) (interior B)

/-! ### Inner products and unit vectors -/

lemma dot_sub (u x y : ℝ × ℝ) : dot u (x - y) = dot u x - dot u y := by
  simp only [dot, Prod.fst_sub, Prod.snd_sub]; ring

lemma dot_add (u x y : ℝ × ℝ) : dot u (x + y) = dot u x + dot u y := by
  simp only [dot, Prod.fst_add, Prod.snd_add]; ring

lemma dot_smul (u x : ℝ × ℝ) (a : ℝ) : dot u (a • x) = a * dot u x := by
  simp only [dot, Prod.smul_fst, Prod.smul_snd, smul_eq_mul]; ring

lemma dot_neg (u x : ℝ × ℝ) : dot u (-x) = -dot u x := by
  simp only [dot, Prod.fst_neg, Prod.snd_neg]; ring

lemma dot_neg_left (u x : ℝ × ℝ) : dot (-u) x = -dot u x := by
  simp only [dot, Prod.fst_neg, Prod.snd_neg]; ring

lemma dot_zero (u : ℝ × ℝ) : dot u 0 = 0 := by simp [dot]

lemma dot_e_e (a b : ℝ) : dot (e a) (e b) = cos (a - b) := by
  rw [cos_sub]; rfl

lemma e_add_pi (θ : ℝ) : e (θ + π) = -e θ := by
  simp [e, cos_add_pi, sin_add_pi]

lemma e_sub_pi (θ : ℝ) : e (θ - π) = -e θ := by
  simp [e, cos_sub_pi, sin_sub_pi]

lemma e_add_int_mul_two_pi (θ : ℝ) (n : ℤ) : e (θ + n * (2 * π)) = e θ := by
  simp only [e, cos_add_int_mul_two_pi, sin_add_int_mul_two_pi]

lemma dot_self_pos {u : ℝ × ℝ} (hu : u ≠ 0) : 0 < dot u u := by
  simp only [dot]
  by_contra h0
  have h := not_lt.mp h0
  have h1 : u.1 = 0 := by nlinarith [mul_self_nonneg u.1, mul_self_nonneg u.2]
  have h2 : u.2 = 0 := by nlinarith [mul_self_nonneg u.1, mul_self_nonneg u.2]
  exact hu (Prod.ext h1 h2)

/-- Cramer's rule in the basis `e α, e β`. -/
lemma cramer (α β ψ : ℝ) (x : ℝ × ℝ) :
    sin (β - α) * dot (e ψ) x = sin (β - ψ) * dot (e α) x + sin (ψ - α) * dot (e β) x := by
  simp only [dot, e, sin_sub]; ring

/-! ### Elementary facts about angles -/

lemma exists_int_window (a p ψ : ℝ) (hp : 0 < p) :
    ∃ j : ℤ, a + j * p ≤ ψ ∧ ψ < a + j * p + p := by
  refine ⟨⌊(ψ - a) / p⌋, ?_, ?_⟩
  · have h1 := Int.floor_le ((ψ - a) / p)
    have h2 := (le_div_iff₀ hp).mp h1
    linarith
  · have h1 := Int.lt_floor_add_one ((ψ - a) / p)
    have h2 := (div_lt_iff₀ hp).mp h1
    rw [add_mul, one_mul] at h2
    linarith

lemma cos_le_cos_pi_div {N : ℕ} (hN : 1 ≤ N) {θ : ℝ} (h1 : π / N ≤ θ)
    (h2 : θ ≤ 2 * π - π / N) : cos θ ≤ cos (π / N) := by
  have hN' : (1 : ℝ) ≤ N := by exact_mod_cast hN
  have hpN : π / N ≤ π := div_le_self pi_pos.le hN'
  have hpN0 : 0 ≤ π / N := div_nonneg pi_pos.le (by linarith)
  rcases le_total θ π with h | h
  · exact cos_le_cos_of_nonneg_of_le_pi hpN0 h h1
  · have h3 : cos θ = cos (2 * π - θ) := by
      rw [show 2 * π - θ = -θ + 2 * π by ring, cos_add_two_pi, cos_neg]
    rw [h3]
    exact cos_le_cos_of_nonneg_of_le_pi hpN0 (by linarith) (by linarith)

/-- Write an integer `n` as `n % N + N * (n / N)`, as reals. -/
lemma int_cast_emod_ediv (n : ℤ) (N : ℕ) :
    (n : ℝ) = ((n % (N : ℤ) : ℤ) : ℝ) + (N : ℝ) * ((n / (N : ℤ) : ℤ) : ℝ) := by
  have h := Int.emod_add_mul_ediv n N
  exact_mod_cast h.symm

/-- Among the directions `θ + 2πn/N`, the one with `n = 0` has the largest cosine when
`|θ| ≤ π/N`. -/
lemma cos_add_two_pi_mul_le {N : ℕ} (hN : 1 ≤ N) {θ : ℝ} (hθ : |θ| ≤ π / N) (n : ℤ) :
    cos (θ + 2 * π * n / N) ≤ cos θ := by
  have hNpos : (0 : ℤ) < N := by exact_mod_cast hN
  have hNr : (0 : ℝ) < N := by exact_mod_cast hN
  have hNr' : (N : ℝ) ≠ 0 := hNr.ne'
  have hm0 : 0 ≤ n % (N : ℤ) := Int.emod_nonneg n hNpos.ne'
  have hmN : n % (N : ℤ) < N := Int.emod_lt_of_pos n hNpos
  have hrw : θ + 2 * π * n / N
      = (θ + 2 * π * ((n % (N : ℤ) : ℤ) : ℝ) / N) + ((n / (N : ℤ) : ℤ) : ℝ) * (2 * π) := by
    rw [int_cast_emod_ediv n N]; field_simp; ring
  rw [hrw, cos_add_int_mul_two_pi]
  have hpN : π / N ≤ π := div_le_self pi_pos.le (by exact_mod_cast hN)
  have hcθ : cos (π / N) ≤ cos θ := by
    rw [← cos_abs θ]
    exact cos_le_cos_of_nonneg_of_le_pi (abs_nonneg θ) hpN hθ
  have hq : 0 < π / N := div_pos pi_pos hNr
  have hθ' := abs_le.mp hθ
  rcases eq_or_lt_of_le hm0 with h0 | hpos
  · rw [← h0]; simp
  · have hm1 : (1 : ℝ) ≤ ((n % (N : ℤ) : ℤ) : ℝ) := by
      exact_mod_cast (show (1 : ℤ) ≤ n % (N : ℤ) by omega)
    have hmN' : ((n % (N : ℤ) : ℤ) : ℝ) ≤ (N : ℝ) - 1 := by
      have h3 : n % (N : ℤ) ≤ (N : ℤ) - 1 := by omega
      exact_mod_cast h3
    have hmul : 2 * π * ((n % (N : ℤ) : ℤ) : ℝ) / N = 2 * (π / N) * ((n % (N : ℤ) : ℤ) : ℝ) := by
      ring
    have hpNN : π / N * N = π := div_mul_cancel₀ π hNr.ne'
    refine le_trans (cos_le_cos_pi_div hN ?_ ?_) hcθ
    · rw [hmul]; nlinarith
    · rw [hmul]; nlinarith

/-! ### Regular polygons given by half-planes -/

/-- The half-plane inequalities hold for every integer index, not only for `k < N`. -/
lemma regPoly_int {N : ℕ} (hN : 0 < N) {c x : ℝ × ℝ} {φ ρ : ℝ} (hx : x ∈ regPoly N c φ ρ)
    (k : ℤ) : dot (e (φ + 2 * π * k / N)) (x - c) ≤ ρ := by
  have hNz : (N : ℤ) ≠ 0 := by exact_mod_cast hN.ne'
  have hNpos : (0 : ℤ) < N := by exact_mod_cast hN
  have hm0 : 0 ≤ k % (N : ℤ) := Int.emod_nonneg k hNz
  have hmN : k % (N : ℤ) < N := Int.emod_lt_of_pos k hNpos
  have hx' : dot (e (φ + 2 * π * (((k % (N : ℤ)).toNat : ℕ) : ℝ) / N)) (x - c) ≤ ρ :=
    hx ⟨(k % (N : ℤ)).toNat, by omega⟩
  have hcast : (((k % (N : ℤ)).toNat : ℕ) : ℝ) = ((k % (N : ℤ) : ℤ) : ℝ) := by
    rw [← Int.cast_natCast, Int.toNat_of_nonneg hm0]
  rw [hcast] at hx'
  have hNr : (N : ℝ) ≠ 0 := by exact_mod_cast hN.ne'
  have hrw : φ + 2 * π * k / N
      = (φ + 2 * π * ((k % (N : ℤ) : ℤ) : ℝ) / N) + ((k / (N : ℤ) : ℤ) : ℝ) * (2 * π) := by
    rw [int_cast_emod_ediv k N]; field_simp; ring
  rw [hrw, e_add_int_mul_two_pi]
  exact hx'

/-- Turning the face normals by a multiple of `2π/N` does not change the polygon. -/
lemma regPoly_rotate {N : ℕ} (hN : 0 < N) {c x : ℝ × ℝ} {φ ρ : ℝ} (hx : x ∈ regPoly N c φ ρ)
    (m : ℤ) : x ∈ regPoly N c (φ + 2 * π * m / N) ρ := by
  intro k
  have h := regPoly_int hN hx (m + (k : ℕ))
  have e1 : φ + 2 * π * (m : ℝ) / N + 2 * π * ((k : ℕ) : ℝ) / N
      = φ + 2 * π * ((m + (k : ℕ) : ℤ) : ℝ) / N := by push_cast; ring
  rw [e1]
  exact h

lemma neg_mem_regPoly {N : ℕ} {c x : ℝ × ℝ} {φ ρ : ℝ} (hx : x ∈ regPoly N c φ ρ) :
    -x ∈ regPoly N (-c) (φ + π) ρ := by
  intro k
  have h := hx k
  rw [show φ + π + 2 * π * ((k : ℕ) : ℝ) / N = (φ + 2 * π * ((k : ℕ) : ℝ) / N) + π by ring,
    e_add_pi, dot_neg_left, show -x - -c = -(x - c) by abel, dot_neg, neg_neg]
  exact h

lemma convex_regPoly (N : ℕ) (c : ℝ × ℝ) (φ ρ : ℝ) : Convex ℝ (regPoly N c φ ρ) := by
  intro x hx y hy a b ha hb hab
  simp only [regPoly, Set.mem_ofPred_eq] at hx hy ⊢
  intro k
  have h1 := hx k
  have h2 := hy k
  have hc : c = a • c + b • c := by rw [← add_smul, hab, one_smul]
  have hrw : a • x + b • y - c = a • (x - c) + b • (y - c) := by
    conv_lhs => rw [hc]
    simp only [smul_sub]; abel
  rw [hrw, dot_add, dot_smul, dot_smul]
  have h3 : a * ρ + b * ρ = ρ := by rw [← add_mul, hab, one_mul]
  nlinarith [mul_le_mul_of_nonneg_left h1 ha, mul_le_mul_of_nonneg_left h2 hb]

lemma continuous_dot_sub (v c : ℝ × ℝ) : Continuous fun x : ℝ × ℝ => dot v (x - c) := by
  unfold dot; fun_prop

lemma isClosed_regPoly (N : ℕ) (c : ℝ × ℝ) (φ ρ : ℝ) : IsClosed (regPoly N c φ ρ) := by
  unfold regPoly
  rw [Set.ofPred_forall]
  exact isClosed_iInter fun k => isClosed_le (continuous_dot_sub _ _) continuous_const

lemma center_mem_interior (N : ℕ) (c : ℝ × ℝ) (φ : ℝ) {ρ : ℝ} (hρ : 0 < ρ) :
    c ∈ interior (regPoly N c φ ρ) := by
  have hopen : IsOpen {x : ℝ × ℝ | ∀ k : Fin N, dot (e (φ + 2 * π * (k : ℕ) / N)) (x - c) < ρ} := by
    rw [Set.ofPred_forall]
    exact isOpen_iInter_of_finite fun k => isOpen_lt (continuous_dot_sub _ _) continuous_const
  have hsub : {x : ℝ × ℝ | ∀ k : Fin N, dot (e (φ + 2 * π * (k : ℕ) / N)) (x - c) < ρ}
      ⊆ regPoly N c φ ρ := fun x hx k => (hx k).le
  refine interior_maximal hsub hopen ?_
  intro k
  simp only [sub_self, dot_zero]
  exact hρ

lemma inr_pos {N : ℕ} (hN : 3 ≤ N) : 0 < inr N := by
  have hNr : (3 : ℝ) ≤ N := by exact_mod_cast hN
  have h1 : 0 < π / N := div_pos pi_pos (by linarith)
  have h2 : π / N ≤ π / 3 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hNr
  have hs : 0 < sin (π / N) := sin_pos_of_pos_of_lt_pi h1 (by linarith [pi_pos])
  have hc : 0 < cos (π / N) := cos_pos_of_mem_Ioo ⟨by linarith, by linarith [pi_pos]⟩
  unfold inr; positivity

lemma circR_pos {N : ℕ} (hN : 3 ≤ N) : 0 < circR N := by
  have hNr : (3 : ℝ) ≤ N := by exact_mod_cast hN
  have h1 : 0 < π / N := div_pos pi_pos (by linarith)
  have h2 : π / N ≤ π / 3 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hNr
  have hs : 0 < sin (π / N) := sin_pos_of_pos_of_lt_pi h1 (by linarith [pi_pos])
  unfold circR; positivity

lemma circR_mul_cos (N : ℕ) (hN : 3 ≤ N) : circR N * cos (π / N) = inr N := by
  unfold circR inr
  have hNr : (3 : ℝ) ≤ N := by exact_mod_cast hN
  have h1 : 0 < π / N := div_pos pi_pos (by linarith)
  have h2 : π / N ≤ π / 3 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hNr
  have hs : 0 < sin (π / N) := sin_pos_of_pos_of_lt_pi h1 (by linarith [pi_pos])
  field_simp

lemma convex_piece (N : ℕ) (c : ℝ × ℝ) (φ : ℝ) : Convex ℝ (piece N c φ) := convex_regPoly _ _ _ _

lemma isClosed_piece (N : ℕ) (c : ℝ × ℝ) (φ : ℝ) : IsClosed (piece N c φ) :=
  isClosed_regPoly _ _ _ _

lemma interior_piece_nonempty {N : ℕ} (hN : 3 ≤ N) (c : ℝ × ℝ) (φ : ℝ) :
    (interior (piece N c φ)).Nonempty :=
  ⟨c, center_mem_interior N c φ (inr_pos hN)⟩

/-- The vertices `c + R e(φ + π/N + 2πk/N)` (any integer `k`) lie in the polygon of inradius
`R cos(π/N)`. -/
lemma vertex_mem {N : ℕ} (hN : 1 ≤ N) (c : ℝ × ℝ) (φ : ℝ) {R : ℝ} (hR : 0 ≤ R) (k : ℤ) :
    c + R • e (φ + π / N + 2 * π * k / N) ∈ regPoly N c φ (R * cos (π / N)) := by
  intro j
  rw [add_sub_cancel_left, dot_smul, dot_e_e]
  apply mul_le_mul_of_nonneg_left _ hR
  have hNr : (0 : ℝ) < N := by exact_mod_cast hN
  have habs : |(-(π / N))| ≤ π / N := by
    rw [abs_neg, abs_of_nonneg (div_nonneg pi_pos.le hNr.le)]
  have h := cos_add_two_pi_mul_le hN habs ((j : ℕ) - k : ℤ)
  rw [cos_neg] at h
  have e1 : φ + 2 * π * ((j : ℕ) : ℝ) / N - (φ + π / N + 2 * π * k / N)
      = -(π / N) + 2 * π * (((j : ℕ) - k : ℤ) : ℝ) / N := by push_cast; ring
  rw [e1]
  exact h

/-- A vertex of a piece. -/
def pvert (N : ℕ) (c : ℝ × ℝ) (φ : ℝ) (k : ℤ) : ℝ × ℝ :=
  c + circR N • e (φ + π / N + 2 * π * k / N)

lemma pvert_mem {N : ℕ} (hN : 3 ≤ N) (c : ℝ × ℝ) (φ : ℝ) (k : ℤ) :
    pvert N c φ k ∈ piece N c φ := by
  have h := vertex_mem (N := N) (by omega) c φ (circR_pos hN).le k
  rw [circR_mul_cos N hN] at h
  exact h

lemma dot_pvert (N : ℕ) (c : ℝ × ℝ) (φ ψ : ℝ) (k : ℤ) :
    dot (e ψ) (pvert N c φ k - c) = circR N * cos (ψ - (φ + π / N + 2 * π * k / N)) := by
  rw [pvert, add_sub_cancel_left, dot_smul, dot_e_e]

/-- Support bound from two adjacent faces: if `ψ` lies between the normals `e α` and
`e (α + 2a)`, then `cos a * (e ψ ⬝ y) ≤ ρ cos(ψ - α - a)`. -/
lemma dot_le_of_faces {a ρ α ψ : ℝ} (ha : 0 < a) (ha' : a ≤ π / 2) (h1 : α ≤ ψ)
    (h2 : ψ ≤ α + 2 * a) {y : ℝ × ℝ} (hy1 : dot (e α) y ≤ ρ) (hy2 : dot (e (α + 2 * a)) y ≤ ρ) :
    cos a * dot (e ψ) y ≤ ρ * cos (ψ - α - a) := by
  have hc := cramer α (α + 2 * a) ψ y
  have hs1 : 0 ≤ sin (α + 2 * a - ψ) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have hs2 : 0 ≤ sin (ψ - α) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have hsum : sin (α + 2 * a - ψ) + sin (ψ - α) = 2 * sin a * cos (ψ - α - a) := by
    have e1 : sin (α + 2 * a - ψ) = sin (a - (ψ - α - a)) := by congr 1; ring
    have e2 : sin (ψ - α) = sin (a + (ψ - α - a)) := by congr 1; ring
    rw [e1, e2, sin_sub, sin_add]; ring
  have hsa : 0 < sin a := sin_pos_of_pos_of_lt_pi ha (by linarith [pi_pos])
  have h2a : sin (α + 2 * a - α) = 2 * sin a * cos a := by
    rw [show α + 2 * a - α = 2 * a by ring, sin_two_mul]
  rw [h2a] at hc
  have h3 : sin (α + 2 * a - ψ) * dot (e α) y + sin (ψ - α) * dot (e (α + 2 * a)) y
      ≤ sin (α + 2 * a - ψ) * ρ + sin (ψ - α) * ρ :=
    add_le_add (mul_le_mul_of_nonneg_left hy1 hs1) (mul_le_mul_of_nonneg_left hy2 hs2)
  have h4 : sin (α + 2 * a - ψ) * ρ + sin (ψ - α) * ρ = 2 * sin a * (ρ * cos (ψ - α - a)) := by
    rw [← add_mul, hsum]; ring
  have h5 : 2 * sin a * (cos a * dot (e ψ) y) ≤ 2 * sin a * (ρ * cos (ψ - α - a)) := by
    calc 2 * sin a * (cos a * dot (e ψ) y) = 2 * sin a * cos a * dot (e ψ) y := by ring
      _ = _ := hc
      _ ≤ _ := h3
      _ = _ := h4
  exact le_of_mul_le_mul_left h5 (by positivity)

/-- Support bound for a regular polygon, between its faces `j` and `j + 1`. -/
lemma regPoly_dot_le {N : ℕ} (hN : 2 ≤ N) {c x : ℝ × ℝ} {φ ρ : ℝ} (hx : x ∈ regPoly N c φ ρ)
    (j : ℤ) {ψ : ℝ} (h1 : φ + 2 * π * j / N ≤ ψ) (h2 : ψ ≤ φ + 2 * π * j / N + 2 * π / N) :
    cos (π / N) * dot (e ψ) (x - c) ≤ ρ * cos (ψ - (φ + 2 * π * j / N) - π / N) := by
  have hNr : (2 : ℝ) ≤ N := by exact_mod_cast hN
  have ha : 0 < π / N := div_pos pi_pos (by linarith)
  have ha' : π / N ≤ π / 2 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hNr
  have hy1 := regPoly_int (by omega) hx j
  have hy2 := regPoly_int (by omega) hx (j + 1)
  have e2 : φ + 2 * π * ((j + 1 : ℤ) : ℝ) / N = (φ + 2 * π * j / N) + 2 * (π / N) := by
    push_cast; ring
  rw [e2] at hy2
  exact dot_le_of_faces ha ha' h1 (by linarith [show 2 * (π / N) = 2 * π / N by ring]) hy1 hy2

/-- Support bound for a regular polygon in every direction: the value is at most
`ρ cos θ / cos(π/N)` for some `|θ| ≤ π/N`. -/
lemma regPoly_dot_le' {N : ℕ} (hN : 2 ≤ N) {c x : ℝ × ℝ} {φ ρ : ℝ} (hx : x ∈ regPoly N c φ ρ)
    (ψ : ℝ) : ∃ θ, |θ| ≤ π / N ∧ cos (π / N) * dot (e ψ) (x - c) ≤ ρ * cos θ := by
  have hNr : (2 : ℝ) ≤ N := by exact_mod_cast hN
  have hp : 0 < 2 * π / N := div_pos (by linarith [pi_pos]) (by linarith)
  obtain ⟨j, hj1, hj2⟩ := exists_int_window φ (2 * π / N) ψ hp
  have e1 : (j : ℝ) * (2 * π / N) = 2 * π * j / N := by ring
  rw [e1] at hj1 hj2
  refine ⟨ψ - (φ + 2 * π * j / N) - π / N, ?_, regPoly_dot_le hN hx j hj1 hj2.le⟩
  rw [abs_le]
  constructor <;> nlinarith [show 2 * π / N = 2 * (π / N) by ring]

/-! ### The separating line (Lemma 2) -/

/-- Two closed convex sets in the plane with non-empty, disjoint interiors are separated by a
line: there are an angle `ψ` and `t` with `e ψ ⬝ x ≤ t` on `A` and `e ψ ⬝ x ≥ t` on `B`. -/
theorem separation {A B : Set (ℝ × ℝ)} (hAc : Convex ℝ A) (hBc : Convex ℝ B)
    (hAcl : IsClosed A) (hBcl : IsClosed B) (hAi : (interior A).Nonempty)
    (hBi : (interior B).Nonempty) (hd : Disjoint (interior A) (interior B)) :
    ∃ ψ t : ℝ, (∀ x ∈ A, dot (e ψ) x ≤ t) ∧ (∀ x ∈ B, t ≤ dot (e ψ) x) := by
  obtain ⟨f, u, hfA, hfB⟩ :=
    geometric_hahn_banach_open_open hAc.interior isOpen_interior hBc.interior isOpen_interior hd
  have hA : ∀ x ∈ A, f x ≤ u := by
    intro x hx
    have hx' : x ∈ closure (interior A) := by
      rw [hAc.closure_interior_eq_closure_of_nonempty_interior hAi, hAcl.closure_eq]; exact hx
    exact closure_minimal (fun y hy => (hfA y hy).le) (isClosed_le f.continuous continuous_const)
      hx'
  have hB : ∀ x ∈ B, u ≤ f x := by
    intro x hx
    have hx' : x ∈ closure (interior B) := by
      rw [hBc.closure_interior_eq_closure_of_nonempty_interior hBi, hBcl.closure_eq]; exact hx
    exact closure_minimal (fun y hy => (hfB y hy).le) (isClosed_le continuous_const f.continuous)
      hx'
  set a := f ((1 : ℝ), (0 : ℝ)) with ha
  set b := f ((0 : ℝ), (1 : ℝ)) with hb
  have hf : ∀ x : ℝ × ℝ, f x = a * x.1 + b * x.2 := by
    intro x
    have hx : x = x.1 • ((1 : ℝ), (0 : ℝ)) + x.2 • ((0 : ℝ), (1 : ℝ)) := by
      ext <;> simp
    conv_lhs => rw [hx]
    rw [map_add, map_smul, map_smul, smul_eq_mul, smul_eq_mul, mul_comm x.1, mul_comm x.2]
  obtain ⟨p, hp⟩ := hAi
  obtain ⟨q, hq⟩ := hBi
  have hpq : f p < f q := (hfA p hp).trans (hfB q hq)
  let z : ℂ := ⟨a, b⟩
  have hre : z.re = a := rfl
  have him : z.im = b := rfl
  have hz0 : z ≠ 0 := by
    intro h0
    have h1 : a = 0 := by rw [← hre, h0, Complex.zero_re]
    have h2 : b = 0 := by rw [← him, h0, Complex.zero_im]
    rw [hf p, hf q, h1, h2] at hpq
    simp at hpq
  have hn : 0 < ‖z‖ := norm_pos_iff.mpr hz0
  have hdot : ∀ x, dot (e (Complex.arg z)) x = f x / ‖z‖ := by
    intro x
    simp only [dot, e, Complex.cos_arg hz0, Complex.sin_arg, hre, him, hf x]
    field_simp
  refine ⟨Complex.arg z, u / ‖z‖, fun x hx => ?_, fun x hx => ?_⟩
  · rw [hdot]; exact div_le_div_of_nonneg_right (hA x hx) hn.le
  · rw [hdot]; exact div_le_div_of_nonneg_right (hB x hx) hn.le

/-- Conversely, two sets on the two sides of a line have disjoint interiors. -/
theorem disjoint_interior_of_sep {A B : Set (ℝ × ℝ)} {u : ℝ × ℝ} (hu : u ≠ 0) {t : ℝ}
    (hA : ∀ x ∈ A, dot u x ≤ t) (hB : ∀ x ∈ B, t ≤ dot u x) :
    Disjoint (interior A) (interior B) := by
  rw [Set.disjoint_left]
  intro x hxA hxB
  have huu := dot_self_pos hu
  have hT : Tendsto (fun δ : ℝ => x + δ • u) (𝓝 0) (𝓝 x) := by
    have hc : Continuous (fun δ : ℝ => x + δ • u) := by fun_prop
    simpa using hc.tendsto 0
  have hevA : ∀ᶠ δ in 𝓝[>] (0 : ℝ), x + δ • u ∈ A ∧ δ ∈ Ioi 0 :=
    ((hT.eventually_mem (mem_interior_iff_mem_nhds.mp hxA)).filter_mono nhdsWithin_le_nhds).and
      self_mem_nhdsWithin
  have hevB : ∀ᶠ δ in 𝓝[<] (0 : ℝ), x + δ • u ∈ B ∧ δ ∈ Iio 0 :=
    ((hT.eventually_mem (mem_interior_iff_mem_nhds.mp hxB)).filter_mono nhdsWithin_le_nhds).and
      self_mem_nhdsWithin
  obtain ⟨δ₁, hδ₁A, hδ₁⟩ := hevA.exists
  obtain ⟨δ₂, hδ₂B, hδ₂⟩ := hevB.exists
  have h1 := hA _ hδ₁A
  have h2 := hB _ hδ₂B
  rw [dot_add, dot_smul] at h1 h2
  have hδ₁' : (0 : ℝ) < δ₁ := hδ₁
  have hδ₂' : δ₂ < (0 : ℝ) := hδ₂
  nlinarith [mul_pos hδ₁' huu, mul_neg_of_neg_of_pos hδ₂' huu]

/-! ### The container -/

/-- The vertex `a_j = s R_M e(π/2 + 2πj/M)` of `cont M s`. -/
def cvert (M : ℕ) (s : ℝ) (j : ℤ) : ℝ × ℝ := (s * circR M) • e (π / 2 + 2 * π * j / M)

lemma dot_cvert (M : ℕ) (s ψ : ℝ) (j : ℤ) :
    dot (e ψ) (cvert M s j) = s * circR M * cos (ψ - (π / 2 + 2 * π * j / M)) := by
  rw [cvert, dot_smul, dot_e_e]

/-- The two edges of the container at the vertex `a_j`. -/
lemma cont_face_lo {M : ℕ} (hM : 0 < M) {s : ℝ} {x : ℝ × ℝ} (hx : x ∈ cont M s) (j : ℤ) :
    dot (e (π / 2 + 2 * π * j / M - π / M)) x ≤ s * inr M := by
  have h := regPoly_int hM hx (j - 1)
  rw [sub_zero] at h
  convert h using 3
  push_cast; ring

lemma cont_face_hi {M : ℕ} (hM : 0 < M) {s : ℝ} {x : ℝ × ℝ} (hx : x ∈ cont M s) (j : ℤ) :
    dot (e (π / 2 + 2 * π * j / M + π / M)) x ≤ s * inr M := by
  have h := regPoly_int hM hx j
  rw [sub_zero] at h
  convert h using 3
  ring

lemma cvert_face_lo {M : ℕ} (hM : 3 ≤ M) (s : ℝ) (j : ℤ) :
    dot (e (π / 2 + 2 * π * j / M - π / M)) (cvert M s j) = s * inr M := by
  rw [dot_cvert, show π / 2 + 2 * π * j / M - π / M - (π / 2 + 2 * π * j / M) = -(π / M) by ring,
    cos_neg, mul_assoc, circR_mul_cos M hM]

lemma cvert_face_hi {M : ℕ} (hM : 3 ≤ M) (s : ℝ) (j : ℤ) :
    dot (e (π / 2 + 2 * π * j / M + π / M)) (cvert M s j) = s * inr M := by
  rw [dot_cvert, show π / 2 + 2 * π * j / M + π / M - (π / 2 + 2 * π * j / M) = π / M by ring,
    mul_assoc, circR_mul_cos M hM]

/-- A larger container contains a smaller one. -/
lemma cont_mono {M : ℕ} (hM : 3 ≤ M) {s s' : ℝ} (hs : s ≤ s') : cont M s ⊆ cont M s' := by
  intro x hx k
  have h := hx k
  have := inr_pos hM
  nlinarith

/-! ### Sanity checks of the definitions: side lengths and vertices -/

lemma dot_sub_e_e (r α t : ℝ) :
    dot (r • e (α + t) - r • e α) (r • e (α + t) - r • e α) = r ^ 2 * (4 * sin (t / 2) ^ 2) := by
  have key : (cos (α + t) - cos α) ^ 2 + (sin (α + t) - sin α) ^ 2 = 2 - 2 * cos t := by
    rw [cos_add, sin_add]
    linear_combination ((cos t - 1) ^ 2 + sin t ^ 2) * sin_sq_add_cos_sq α + sin_sq_add_cos_sq t
  have h2 : cos t = 1 - 2 * sin (t / 2) ^ 2 := by
    have h := cos_two_mul (t / 2)
    rw [show 2 * (t / 2) = t by ring] at h
    linarith [sin_sq_add_cos_sq (t / 2)]
  simp only [dot, e, Prod.fst_sub, Prod.snd_sub, Prod.smul_fst, Prod.smul_snd, smul_eq_mul]
  have e1 : (r * cos (α + t) - r * cos α) * (r * cos (α + t) - r * cos α)
      + (r * sin (α + t) - r * sin α) * (r * sin (α + t) - r * sin α)
      = r ^ 2 * ((cos (α + t) - cos α) ^ 2 + (sin (α + t) - sin α) ^ 2) := by ring
  rw [e1, key, h2]
  ring

/-- A piece has side 1: consecutive vertices are at Euclidean distance 1. -/
lemma pvert_side {N : ℕ} (hN : 3 ≤ N) (c : ℝ × ℝ) (φ : ℝ) (k : ℤ) :
    dot (pvert N c φ (k + 1) - pvert N c φ k) (pvert N c φ (k + 1) - pvert N c φ k) = 1 := by
  have hNr : (3 : ℝ) ≤ N := by exact_mod_cast hN
  have h1 : 0 < π / N := div_pos pi_pos (by linarith)
  have h2 : π / N ≤ π / 3 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hNr
  have hs : 0 < sin (π / N) := sin_pos_of_pos_of_lt_pi h1 (by linarith [pi_pos])
  have hα : φ + π / N + 2 * π * ((k + 1 : ℤ) : ℝ) / N
      = (φ + π / N + 2 * π * k / N) + 2 * π / N := by push_cast; ring
  rw [pvert, pvert, hα, add_sub_add_left_eq_sub, dot_sub_e_e,
    show 2 * π / N / 2 = π / N by ring, circR, one_div, inv_pow,
    inv_mul_eq_iff_eq_mul₀ (by positivity)]
  ring

/-- The container `cont M s` has side `s`: consecutive vertices are at Euclidean distance `s`. -/
lemma cvert_side {M : ℕ} (hM : 3 ≤ M) (s : ℝ) (j : ℤ) :
    dot (cvert M s (j + 1) - cvert M s j) (cvert M s (j + 1) - cvert M s j) = s ^ 2 := by
  have hMr : (3 : ℝ) ≤ M := by exact_mod_cast hM
  have h1 : 0 < π / M := div_pos pi_pos (by linarith)
  have h2 : π / M ≤ π / 3 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hMr
  have hs : 0 < sin (π / M) := sin_pos_of_pos_of_lt_pi h1 (by linarith [pi_pos])
  have hα : π / 2 + 2 * π * ((j + 1 : ℤ) : ℝ) / M
      = (π / 2 + 2 * π * j / M) + 2 * π / M := by push_cast; ring
  rw [cvert, cvert, hα, dot_sub_e_e, show 2 * π / M / 2 = π / M by ring, circR]
  field_simp
  ring

/-- The points `a_j` are the vertices of the container: they lie in it (and on two of its edges,
`cvert_face_lo`, `cvert_face_hi`). -/
lemma cvert_mem {M : ℕ} (hM : 3 ≤ M) {s : ℝ} (hs : 0 ≤ s) (j : ℤ) : cvert M s j ∈ cont M s := by
  have h := vertex_mem (N := M) (by omega) 0 (π / 2 + π / M)
    (mul_nonneg hs (circR_pos hM).le) (j - 1)
  rw [zero_add, mul_assoc, circR_mul_cos M hM] at h
  have hM3 : (3 : ℝ) ≤ M := by exact_mod_cast hM
  have hMr : (M : ℝ) ≠ 0 := (by linarith : (0 : ℝ) < M).ne'
  have e1 : π / 2 + π / M + π / M + 2 * π * ((j - 1 : ℤ) : ℝ) / M = π / 2 + 2 * π * j / M := by
    push_cast; field_simp; ring
  rw [e1] at h
  exact h

/-! ### The corner bound (Lemma 3) -/

/-- `λ₊(γ) = sin(π/M - γ)/sin(2π/M)`. -/
def lamP (M : ℕ) (γ : ℝ) : ℝ := sin (π / M - γ) / sin (2 * π / M)

/-- `λ₋(γ) = sin(π/M + γ)/sin(2π/M)`. -/
def lamM (M : ℕ) (γ : ℝ) : ℝ := sin (π / M + γ) / sin (2 * π / M)

/-- The corner bound `G(γ, φ) = h(e_γ) + λ₊ h(n₊) + λ₋ h(n₋)` of a piece with orientation `φ` in
the standard corner of the `M`-gon, where `h t` is the support function of the piece with
orientation `0` in the direction `e t` (so the piece with orientation `φ` has support function
`h (t - φ)`), `e_γ = e(-π/2 + γ)`, `n₊ = e(π/2 - π/M)` and `n₋ = e(π/2 + π/M)`. -/
def cornerG (M : ℕ) (h : ℝ → ℝ) (γ φ : ℝ) : ℝ :=
  h (-(π / 2) + γ - φ) + lamP M γ * h (π / 2 - π / M - φ) + lamM M γ * h (π / 2 + π / M - φ)

/-- **Corner bound (Lemma 3).** Let `K ⊆ cont M s` be a convex body with centre `c`, orientation
`φ` and support function `h (· - φ)` (only the lower bound `h (ψ - φ) ≤ max_K e ψ ⬝ (x - c)` is
used). Then for each vertex `a_j` of the container and `|γ| ≤ π/M`, some point `x ∈ K` lies at depth
at least `G(γ, φ - 2πj/M)` below `a_j` in the direction `e (π/2 + 2πj/M + γ)`. -/
theorem corner_bound {M : ℕ} (hM : 3 ≤ M) {s : ℝ} {K : Set (ℝ × ℝ)} (hK : K ⊆ cont M s)
    {c : ℝ × ℝ} {φ : ℝ} {h : ℝ → ℝ} (hatt : ∀ ψ, ∃ x ∈ K, h (ψ - φ) ≤ dot (e ψ) (x - c))
    (j : ℤ) {γ : ℝ} (hγ : |γ| ≤ π / M) :
    ∃ x ∈ K, cornerG M h γ (φ - 2 * π * j / M)
      ≤ dot (e (π / 2 + 2 * π * j / M + γ)) (cvert M s j - x) := by
  have hM0 : 0 < M := by omega
  have hMr : (3 : ℝ) ≤ M := by exact_mod_cast hM
  have hq : 0 < π / M := div_pos pi_pos (by linarith)
  have hq2 : π / M ≤ π / 3 := div_le_div_of_nonneg_left pi_pos.le (by norm_num) hMr
  obtain ⟨hγ1, hγ2⟩ := abs_le.mp hγ
  -- the two edge normals at `a_j` and the depth direction
  obtain ⟨xα, hxαK, hxα⟩ := hatt (π / 2 + 2 * π * j / M - π / M)
  obtain ⟨xβ, hxβK, hxβ⟩ := hatt (π / 2 + 2 * π * j / M + π / M)
  obtain ⟨x0, hx0K, hx0⟩ := hatt (π / 2 + 2 * π * j / M + γ - π)
  refine ⟨x0, hx0K, ?_⟩
  have hA : h (π / 2 + 2 * π * j / M - π / M - φ)
      ≤ dot (e (π / 2 + 2 * π * j / M - π / M)) (cvert M s j - c) := by
    have h1 := cont_face_lo hM0 (hK hxαK) j
    have h2 := cvert_face_lo hM s j
    rw [dot_sub] at hxα ⊢
    linarith
  have hB : h (π / 2 + 2 * π * j / M + π / M - φ)
      ≤ dot (e (π / 2 + 2 * π * j / M + π / M)) (cvert M s j - c) := by
    have h1 := cont_face_hi hM0 (hK hxβK) j
    have h2 := cvert_face_hi hM s j
    rw [dot_sub] at hxβ ⊢
    linarith
  rw [e_sub_pi, dot_neg_left] at hx0
  have hcr := cramer (π / 2 + 2 * π * j / M - π / M) (π / 2 + 2 * π * j / M + π / M)
    (π / 2 + 2 * π * j / M + γ) (cvert M s j - c)
  have e1 : π / 2 + 2 * π * j / M + π / M - (π / 2 + 2 * π * j / M - π / M) = 2 * π / M := by ring
  have e2 : π / 2 + 2 * π * j / M + π / M - (π / 2 + 2 * π * j / M + γ) = π / M - γ := by ring
  have e3 : π / 2 + 2 * π * j / M + γ - (π / 2 + 2 * π * j / M - π / M) = π / M + γ := by ring
  rw [e1, e2, e3] at hcr
  have hS : 0 < sin (2 * π / M) :=
    sin_pos_of_pos_of_lt_pi (by linarith [show 2 * π / M = 2 * (π / M) by ring])
      (by linarith [show 2 * π / M = 2 * (π / M) by ring])
  have hl1 : 0 ≤ sin (π / M - γ) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have hl2 : 0 ≤ sin (π / M + γ) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have key : sin (π / M - γ) * h (π / 2 + 2 * π * j / M - π / M - φ)
      + sin (π / M + γ) * h (π / 2 + 2 * π * j / M + π / M - φ)
      ≤ sin (2 * π / M) * dot (e (π / 2 + 2 * π * j / M + γ)) (cvert M s j - c) := by
    rw [hcr]
    exact add_le_add (mul_le_mul_of_nonneg_left hA hl1) (mul_le_mul_of_nonneg_left hB hl2)
  have hG : cornerG M h γ (φ - 2 * π * j / M)
      = h (π / 2 + 2 * π * j / M + γ - π - φ)
        + (sin (π / M - γ) * h (π / 2 + 2 * π * j / M - π / M - φ)
          + sin (π / M + γ) * h (π / 2 + 2 * π * j / M + π / M - φ)) / sin (2 * π / M) := by
    simp only [cornerG, lamP, lamM]
    rw [show -(π / 2) + γ - (φ - 2 * π * j / M) = π / 2 + 2 * π * j / M + γ - π - φ by ring,
      show π / 2 - π / M - (φ - 2 * π * j / M) = π / 2 + 2 * π * j / M - π / M - φ by ring,
      show π / 2 + π / M - (φ - 2 * π * j / M) = π / 2 + 2 * π * j / M + π / M - φ by ring]
    ring
  have hdiv : (sin (π / M - γ) * h (π / 2 + 2 * π * j / M - π / M - φ)
          + sin (π / M + γ) * h (π / 2 + 2 * π * j / M + π / M - φ)) / sin (2 * π / M)
      ≤ dot (e (π / 2 + 2 * π * j / M + γ)) (cvert M s j - c) := by
    rw [div_le_iff₀ hS]; linarith
  rw [hG]
  rw [dot_sub] at hdiv hx0 ⊢
  linarith

end PolyPack.TwoPieces
