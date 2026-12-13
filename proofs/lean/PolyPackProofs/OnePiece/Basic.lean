import Mathlib

/-!
# One regular polygon in a regular polygon: the lower-bound method

This file formalizes Sections 1, 4 and 5 of `docs/proofs/one-piece.md` for general `N`
(sides of the piece) and `M` (sides of the container).

Points are elements of `ℝ × ℝ`, with the Euclidean dot product `dot` written out explicitly.

* `container M s c φ` is the closed regular `M`-gon of side `s`, centre `c` and orientation `φ`,
  given as the intersection of its `M` closed half-planes: side `j` has outward unit normal
  `e (φ - π/2 + 2πj/M)` and lies at distance `s / (2 tan (π/M))` (the inradius) from `c`.
  PolyPack's container vertices `c + r e(φ - π/2 + π/M + 2πk/M)`, `r = s / (2 sin (π/M))`,
  lie on its side lines, vertices `k - 1` and `k` on side `k` (`containerVertex_on_side`).
* `piece N c β` is the closed regular `N`-gon of side `1` with PolyPack's pose `(c, β)`: the
  convex hull of the points `c + R_N e(β + π/2 + 2πk/N)`, `k < N`, with `R_N = 1/(2 sin(π/N))`.
* `Feasible N M ρ t θ` is the normalised containment condition of the page (circumradius-1 piece
  with centre `t` and rotation `θ` in the container of inradius `ρ` centred at the origin).

Main results:

* `balanced_bound` (Lemma 3, F4): a nonnegative combination of containment inequalities whose
  side normals balance gives a lower bound that does not depend on the translation.
* `triple_balance`: the weights `sin(γ-β), sin(α-γ), sin(β-α)` balance three unit vectors.
* `interpolation_identity`, `interpolation_bound` (Lemma 4, F5).
* `exists_feasible_fundamental` (Lemma 2, F3): the rotation may be taken in `[0, π/lcm(N,M)]`.
* `isLeast_of_certificate` (Theorem 4, F6): a certificate gives the exact optimum `ρ*`.
* `piece_subset_container_iff` (Lemmas 0 and 1, F2): containment of the actual polygons is
  equivalent to feasibility of the normalised triple.
* `isLeast_side_of_certificate`: the certificate theorem in terms of the actual polygons, with
  the container in any position and orientation.
-/

open Real

namespace PolyPack.OnePiece

noncomputable section

/-! ## Definitions (F1) -/

/-- The Euclidean dot product on `ℝ × ℝ`. -/
def dot (p q : ℝ × ℝ) : ℝ := p.1 * q.1 + p.2 * q.2

/-- The unit vector at angle `α`. -/
def e (α : ℝ) : ℝ × ℝ := (cos α, sin α)

/-- The angle of the outward normal of side `j` of the normalised container. -/
def phi (M : ℕ) (j : ℤ) : ℝ := -(π / 2) + 2 * π * j / M

/-- The outward unit normal of side `j` of the normalised container. -/
def u (M : ℕ) (j : ℤ) : ℝ × ℝ := e (phi M j)

/-- Vertex `k` of the circumradius-1 piece with centre `0` and rotation `θ`. -/
def v (N : ℕ) (k : ℤ) (θ : ℝ) : ℝ × ℝ := e (θ + π / 2 + 2 * π * k / N)

/-- The support value `a_{jk}(θ) = ⟨v_k(θ), u_j⟩`. -/
def a (N M : ℕ) (j k : ℤ) (θ : ℝ) : ℝ := dot (v N k θ) (u M j)

/-- The phase of `a_{jk}`: `a_{jk}(θ) = cos (θ + gam N M j k)`. -/
def gam (N M : ℕ) (j k : ℤ) : ℝ := π / 2 + 2 * π * k / N - phi M j

/-- `(t, θ, ρ)` is feasible: every vertex of the circumradius-1 piece with centre `t` and
rotation `θ` satisfies every side inequality of the container of inradius `ρ` centred at `0`. -/
def Feasible (N M : ℕ) (ρ : ℝ) (t : ℝ × ℝ) (θ : ℝ) : Prop :=
  ∀ j k : ℤ, dot (t + v N k θ) (u M j) ≤ ρ

/-- Rotation of the plane by the angle `ψ` about the origin. -/
def rot (ψ : ℝ) (p : ℝ × ℝ) : ℝ × ℝ := (p.1 * cos ψ - p.2 * sin ψ, p.1 * sin ψ + p.2 * cos ψ)

/-- Reflection of the plane in the vertical axis. -/
def refl (p : ℝ × ℝ) : ℝ × ℝ := (-p.1, p.2)

/-! ## Elementary facts -/

lemma dot_add_left (p q r : ℝ × ℝ) : dot (p + q) r = dot p r + dot q r := by
  simp only [dot, Prod.fst_add, Prod.snd_add]; ring

lemma dot_sub_left (p q r : ℝ × ℝ) : dot (p - q) r = dot p r - dot q r := by
  simp only [dot, Prod.fst_sub, Prod.snd_sub]; ring

lemma dot_smul_left (c : ℝ) (p q : ℝ × ℝ) : dot (c • p) q = c * dot p q := by
  simp only [dot, Prod.smul_fst, Prod.smul_snd, smul_eq_mul]; ring

lemma dot_e_e (α β : ℝ) : dot (e α) (e β) = cos (α - β) := by
  simp only [dot, e, cos_sub]

lemma dot_rot_e (ψ α : ℝ) (p : ℝ × ℝ) : dot (rot ψ p) (e α) = dot p (e (α - ψ)) := by
  simp only [dot, rot, e, cos_sub, sin_sub]; ring

lemma dot_refl_e (α : ℝ) (p : ℝ × ℝ) : dot (refl p) (e α) = dot p (e (π - α)) := by
  simp only [dot, refl, e, cos_pi_sub, sin_pi_sub]; ring

lemma e_add_int_mul_two_pi (x : ℝ) (n : ℤ) : e (x + n * (2 * π)) = e x := by
  simp only [e, cos_add_int_mul_two_pi, sin_add_int_mul_two_pi]

lemma rot_zero (p : ℝ × ℝ) : rot 0 p = p := by
  simp [rot]

lemma a_eq (N M : ℕ) (j k : ℤ) (θ : ℝ) :
    a N M j k θ = cos (θ + π / 2 + 2 * π * k / N - phi M j) := by
  simp only [a, v, u, dot_e_e]

lemma a_eq_gam (N M : ℕ) (j k : ℤ) (θ : ℝ) : a N M j k θ = cos (θ + gam N M j k) := by
  rw [a_eq, gam]; congr 1; ring

lemma dot_t_add_v (N M : ℕ) (j k : ℤ) (θ : ℝ) (t : ℝ × ℝ) :
    dot (t + v N k θ) (u M j) = dot t (u M j) + a N M j k θ := by
  rw [dot_add_left]; rfl

/-! ## Lemma 3: the balanced bound (F4) -/

/-- **Lemma 3 (balanced bound, F4).** If nonnegative weights balance the side normals used,
the weighted sum of the corresponding containment inequalities does not involve the
translation. -/
theorem balanced_bound {N M r : ℕ} (js ks : Fin r → ℤ) (lam : Fin r → ℝ)
    (hlam : ∀ i, 0 ≤ lam i) (hbal : ∑ i, lam i • u M (js i) = 0)
    {ρ : ℝ} {t : ℝ × ℝ} {θ : ℝ} (h : Feasible N M ρ t θ) :
    ∑ i, lam i * a N M (js i) (ks i) θ ≤ (∑ i, lam i) * ρ := by
  have h1 := congrArg Prod.fst hbal
  have h2 := congrArg Prod.snd hbal
  simp only [Prod.fst_sum, Prod.snd_sum, Prod.smul_fst, Prod.smul_snd, smul_eq_mul,
    Prod.fst_zero, Prod.snd_zero] at h1 h2
  have key : ∑ i, lam i * dot t (u M (js i)) = 0 := by
    have : ∑ i, lam i * dot t (u M (js i)) =
        t.1 * ∑ i, lam i * (u M (js i)).1 + t.2 * ∑ i, lam i * (u M (js i)).2 := by
      rw [Finset.mul_sum, Finset.mul_sum, ← Finset.sum_add_distrib]
      refine Finset.sum_congr rfl fun i _ => ?_
      simp only [dot]; ring
    rw [this, h1, h2]; ring
  have hle : ∀ i ∈ (Finset.univ : Finset (Fin r)),
      lam i * (dot t (u M (js i)) + a N M (js i) (ks i) θ) ≤ lam i * ρ := by
    intro i _
    have := h (js i) (ks i)
    rw [dot_t_add_v] at this
    exact mul_le_mul_of_nonneg_left this (hlam i)
  have hs := Finset.sum_le_sum hle
  simp only [mul_add, Finset.sum_add_distrib, key, zero_add] at hs
  rw [Finset.sum_mul]
  exact hs

/-- The weights of a triple of sides balance:
`sin(γ-β) e(α) + sin(α-γ) e(β) + sin(β-α) e(γ) = 0`. -/
theorem triple_balance (α β γ : ℝ) :
    sin (γ - β) • e α + sin (α - γ) • e β + sin (β - α) • e γ = 0 := by
  ext <;> simp only [e, Prod.fst_add, Prod.snd_add, Prod.smul_fst, Prod.smul_snd, smul_eq_mul,
    Prod.fst_zero, Prod.snd_zero, sin_sub] <;> ring

/-! ## Lemma 4: interpolation (F5) -/

/-- **Lemma 4, identity.** For `h(θ) = A cos θ + B sin θ`,
`sin w · h(θ) = sin(w - θ) h(0) + sin θ · h(w)`. -/
theorem interpolation_identity (A B w θ : ℝ) :
    sin w * (A * cos θ + B * sin θ) =
      sin (w - θ) * (A * cos 0 + B * sin 0) + sin θ * (A * cos w + B * sin w) := by
  rw [sin_sub, cos_zero, sin_zero]; ring

/-- **Lemma 4 (F5).** A sinusoid that is at least `c ≥ 0` at both ends of an interval `[0, w]`
with `0 < w < π` is at least `c` on the whole interval. -/
theorem interpolation_bound {A B w c θ : ℝ} (hw0 : 0 < w) (hwπ : w < π) (hc : 0 ≤ c)
    (h0 : c ≤ A) (hw : c ≤ A * cos w + B * sin w) (hθ0 : 0 ≤ θ) (hθw : θ ≤ w) :
    c ≤ A * cos θ + B * sin θ := by
  have hsw : 0 < sin w := sin_pos_of_pos_of_lt_pi hw0 hwπ
  have hs1 : 0 ≤ sin (w - θ) := sin_nonneg_of_nonneg_of_le_pi (by linarith) (by linarith)
  have hs2 : 0 ≤ sin θ := sin_nonneg_of_nonneg_of_le_pi hθ0 (by linarith)
  have hsum : sin w ≤ sin (w - θ) + sin θ := by
    have hw' := sin_add (w - θ) θ
    rw [sub_add_cancel] at hw'
    have e1 := mul_le_mul_of_nonneg_left (cos_le_one θ) hs1
    have e2 := mul_le_mul_of_nonneg_left (cos_le_one (w - θ)) hs2
    linarith
  have hid := interpolation_identity A B w θ
  rw [cos_zero, sin_zero, mul_one, mul_zero, add_zero] at hid
  have e1 := mul_le_mul_of_nonneg_left h0 hs1
  have e2 := mul_le_mul_of_nonneg_left hw hs2
  have e3 := mul_le_mul_of_nonneg_left hsum hc
  have : sin w * c ≤ sin w * (A * cos θ + B * sin θ) := by linarith
  exact le_of_mul_le_mul_left this hsw

/-- A weighted sum of shifted cosines is a sinusoid `A cos θ + B sin θ`. -/
lemma sum_cos_add_eq {r : ℕ} (lam γ : Fin r → ℝ) (θ : ℝ) :
    ∑ i, lam i * cos (θ + γ i) =
      (∑ i, lam i * cos (γ i)) * cos θ + (-∑ i, lam i * sin (γ i)) * sin θ := by
  have h : ∀ i, lam i * cos (θ + γ i) =
      lam i * cos (γ i) * cos θ + -(lam i * sin (γ i)) * sin θ := fun i => by
    rw [cos_add]; ring
  rw [Finset.sum_congr rfl fun i _ => h i, Finset.sum_add_distrib, ← Finset.sum_mul,
    ← Finset.sum_mul, Finset.sum_neg_distrib]

/-! ## Lemma 2: symmetry (F3) -/

lemma feasible_iff (N M : ℕ) (ρ : ℝ) (t : ℝ × ℝ) (θ : ℝ) :
    Feasible N M ρ t θ ↔ ∀ j k : ℤ, dot t (u M j) + a N M j k θ ≤ ρ := by
  simp only [Feasible, dot_t_add_v]

/-- Lemma 2 (a): turning the piece by a multiple of `2π/N` permutes its vertices. -/
lemma Feasible.shift_piece {N M : ℕ} {ρ : ℝ} {t : ℝ × ℝ} {θ : ℝ} (h : Feasible N M ρ t θ)
    (m : ℤ) : Feasible N M ρ t (θ + 2 * π * m / N) := by
  rw [feasible_iff] at h ⊢
  intro j k
  have := h j (k + m)
  rw [a_eq] at this ⊢
  convert this using 3
  push_cast; ring

/-- Lemma 2 (b): turning the whole configuration by a multiple of `2π/M` permutes the
container's sides. -/
lemma Feasible.rotate {N M : ℕ} {ρ : ℝ} {t : ℝ × ℝ} {θ : ℝ} (h : Feasible N M ρ t θ)
    (m : ℤ) : Feasible N M ρ (rot (2 * π * m / M) t) (θ + 2 * π * m / M) := by
  rw [feasible_iff] at h ⊢
  intro j k
  have := h (j - m) k
  have hphi : phi M (j - m) = phi M j - 2 * π * m / M := by
    simp only [phi]; push_cast; ring
  rw [a_eq, u, hphi] at this
  rw [a_eq, u, dot_rot_e]
  convert this using 3
  ring

/-- Lemma 2 (c): reflecting the configuration in the vertical axis. -/
lemma Feasible.reflect {N M : ℕ} {ρ : ℝ} {t : ℝ × ℝ} {θ : ℝ} (h : Feasible N M ρ t θ) :
    Feasible N M ρ (refl t) (-θ) := by
  rw [feasible_iff] at h ⊢
  intro j k
  have := h (-j) (-k)
  rw [a_eq, u] at this
  rw [a_eq]
  have hphi : π - phi M j = phi M (-j) + ((1 : ℤ) : ℝ) * (2 * π) := by
    simp only [phi]; push_cast; ring
  rw [u, dot_refl_e, hphi, e_add_int_mul_two_pi]
  have hcos : cos (-θ + π / 2 + 2 * π * k / N - phi M j) =
      cos (θ + π / 2 + 2 * π * ((-k : ℤ) : ℝ) / N - phi M (-j)) := by
    rw [← cos_neg (-θ + π / 2 + 2 * π * k / N - phi M j)]
    have : -(-θ + π / 2 + 2 * π * k / N - phi M j) =
        θ + π / 2 + 2 * π * ((-k : ℤ) : ℝ) / N - phi M (-j) + ((-1 : ℤ) : ℝ) * (2 * π) := by
      simp only [phi]; push_cast; ring
    rw [this, cos_add_int_mul_two_pi]
  rw [hcos]
  exact this

/-- Combining (a) and (b) with Bezout: the rotation can be changed by any multiple of
`2π/lcm(N, M)`. -/
lemma Feasible.shift_lcm {N M : ℕ} (hN : 0 < N) (hM : 0 < M) {ρ : ℝ} {t : ℝ × ℝ} {θ : ℝ}
    (h : Feasible N M ρ t θ) (m : ℤ) :
    ∃ t', Feasible N M ρ t' (θ + m * (2 * π / Nat.lcm N M)) := by
  have hg : ((Nat.gcd N M : ℕ) : ℝ) = (N : ℝ) * (Nat.gcdA N M : ℝ) + (M : ℝ) * (Nat.gcdB N M : ℝ) := by
    exact_mod_cast Nat.gcd_eq_gcd_ab N M
  have hgl : ((Nat.gcd N M : ℕ) : ℝ) * ((Nat.lcm N M : ℕ) : ℝ) = (N : ℝ) * M := by
    exact_mod_cast Nat.gcd_mul_lcm N M
  have hNr : (N : ℝ) ≠ 0 := by exact_mod_cast hN.ne'
  have hMr : (M : ℝ) ≠ 0 := by exact_mod_cast hM.ne'
  have hLr : ((Nat.lcm N M : ℕ) : ℝ) ≠ 0 := by
    exact_mod_cast (Nat.lcm_pos hN hM).ne'
  have hstep : 2 * π / ((Nat.lcm N M : ℕ) : ℝ) =
      2 * π * (Nat.gcdB N M : ℝ) / N + 2 * π * (Nat.gcdA N M : ℝ) / M := by
    rw [div_add_div _ _ hNr hMr, div_eq_div_iff hLr (mul_ne_zero hNr hMr)]
    linear_combination (-2 * π) * hgl + (2 * π * ((Nat.lcm N M : ℕ) : ℝ)) * hg
  have h1 := h.shift_piece (m * Nat.gcdB N M)
  have h2 := h1.rotate (m * Nat.gcdA N M)
  have heq : θ + m * (2 * π / Nat.lcm N M) =
      θ + 2 * π * ((m * Nat.gcdB N M : ℤ) : ℝ) / N +
        2 * π * ((m * Nat.gcdA N M : ℤ) : ℝ) / M := by
    rw [hstep]; push_cast; ring
  rw [heq]
  exact ⟨_, h2⟩

/-- **Lemma 2 (F3).** If `(t, θ, ρ)` is feasible then so is some `(t', θ', ρ)` with
`0 ≤ θ' ≤ π / lcm(N, M)`. -/
theorem exists_feasible_fundamental {N M : ℕ} (hN : 0 < N) (hM : 0 < M) {ρ : ℝ} {t : ℝ × ℝ}
    {θ : ℝ} (h : Feasible N M ρ t θ) :
    ∃ t' θ', 0 ≤ θ' ∧ θ' ≤ π / Nat.lcm N M ∧ Feasible N M ρ t' θ' := by
  have hL : (0 : ℝ) < Nat.lcm N M := by exact_mod_cast Nat.lcm_pos hN hM
  obtain ⟨P, hPdef⟩ : ∃ P : ℝ, P = 2 * π / Nat.lcm N M := ⟨_, rfl⟩
  have hP : 0 < P := by rw [hPdef]; exact div_pos (by linarith [pi_pos]) hL
  have hhalf : P / 2 = π / Nat.lcm N M := by rw [hPdef]; ring
  obtain ⟨m, hm⟩ : ∃ m : ℤ, m = ⌊θ / P⌋ := ⟨_, rfl⟩
  have hm1 : (m : ℝ) * P ≤ θ := by
    have := Int.floor_le (θ / P)
    rw [← hm, le_div_iff₀ hP] at this
    exact this
  have hm2 : θ < ((m : ℝ) + 1) * P := by
    have := Int.lt_floor_add_one (θ / P)
    rw [← hm, div_lt_iff₀ hP] at this
    exact this
  obtain ⟨t₁, h₁⟩ := h.shift_lcm hN hM (-m)
  rw [← hPdef] at h₁
  have hθa : 0 ≤ θ + ((-m : ℤ) : ℝ) * P := by push_cast; linarith
  have hθb : θ + ((-m : ℤ) : ℝ) * P < P := by push_cast; linarith
  by_cases hc : θ + ((-m : ℤ) : ℝ) * P ≤ P / 2
  · refine ⟨t₁, _, hθa, ?_, h₁⟩
    rw [← hhalf]; exact hc
  · obtain ⟨t₂, h₂⟩ := h₁.reflect.shift_lcm hN hM 1
    rw [← hPdef] at h₂
    refine ⟨t₂, _, ?_, ?_, h₂⟩
    · push_cast; linarith
    · have hc' := not_le.mp hc
      rw [← hhalf]; push_cast at hc' ⊢; linarith

/-! ## Theorem 4: the certificate theorem (F6) -/

lemma pi_div_lcm_lt_pi {N M : ℕ} (hN : 3 ≤ N) (hM : 3 ≤ M) : π / Nat.lcm N M < π := by
  have hL : N ≤ Nat.lcm N M := Nat.le_of_dvd (Nat.lcm_pos (by omega) (by omega))
    (Nat.dvd_lcm_left N M)
  have hL' : (1 : ℝ) < Nat.lcm N M := by exact_mod_cast (by omega : 1 < Nat.lcm N M)
  rw [div_lt_iff₀ (by linarith)]
  nlinarith [pi_pos]

/-- **Theorem 4, lower bound.** Let nonnegative weights `lam` balance the side normals
`u_{j_i}`, with positive sum `S`, and let `h(θ) = ∑ lam_i a_{j_i k_i}(θ)`. If
`0 ≤ ρ*`, `S ρ* ≤ h(0)` and `S ρ* ≤ h(π / lcm(N, M))`, then every feasible `ρ` is at
least `ρ*`. -/
theorem lower_bound_of_certificate {N M r : ℕ} (hN : 3 ≤ N) (hM : 3 ≤ M)
    (js ks : Fin r → ℤ) (lam : Fin r → ℝ) (hlam : ∀ i, 0 ≤ lam i)
    (hbal : ∑ i, lam i • u M (js i) = 0) (hS : 0 < ∑ i, lam i)
    {ρs : ℝ} (hρs : 0 ≤ ρs)
    (h0 : (∑ i, lam i) * ρs ≤ ∑ i, lam i * a N M (js i) (ks i) 0)
    (hw : (∑ i, lam i) * ρs ≤ ∑ i, lam i * a N M (js i) (ks i) (π / Nat.lcm N M))
    {ρ : ℝ} {t : ℝ × ℝ} {θ : ℝ} (h : Feasible N M ρ t θ) : ρs ≤ ρ := by
  obtain ⟨t', θ', hθ0, hθw, hf⟩ := exists_feasible_fundamental (by omega) (by omega) h
  have hb := balanced_bound js ks lam hlam hbal hf
  have ha : ∀ x, ∑ i, lam i * a N M (js i) (ks i) x =
      (∑ i, lam i * cos (gam N M (js i) (ks i))) * cos x +
        (-∑ i, lam i * sin (gam N M (js i) (ks i))) * sin x := by
    intro x
    simp only [a_eq_gam]
    exact sum_cos_add_eq lam _ x
  rw [ha] at h0 hw hb
  rw [cos_zero, sin_zero, mul_one, mul_zero, add_zero] at h0
  have hw0 : 0 < π / Nat.lcm N M :=
    div_pos pi_pos (by exact_mod_cast Nat.lcm_pos (by omega : 0 < N) (by omega : 0 < M))
  have := interpolation_bound hw0 (pi_div_lcm_lt_pi hN hM) (mul_nonneg hS.le hρs) h0 hw hθ0 hθw
  exact le_of_mul_le_mul_left (this.trans hb) hS

/-- **Theorem 4 (F6).** A certificate (balanced weights, end conditions, and a feasible
placement at the claimed optimum) determines the least feasible inradius. -/
theorem isLeast_of_certificate {N M r : ℕ} (hN : 3 ≤ N) (hM : 3 ≤ M)
    (js ks : Fin r → ℤ) (lam : Fin r → ℝ) (hlam : ∀ i, 0 ≤ lam i)
    (hbal : ∑ i, lam i • u M (js i) = 0) (hS : 0 < ∑ i, lam i)
    {ρs : ℝ} (hρs : 0 ≤ ρs)
    (h0 : (∑ i, lam i) * ρs ≤ ∑ i, lam i * a N M (js i) (ks i) 0)
    (hw : (∑ i, lam i) * ρs ≤ ∑ i, lam i * a N M (js i) (ks i) (π / Nat.lcm N M))
    {ts : ℝ × ℝ} {θs : ℝ} (hfeas : Feasible N M ρs ts θs) :
    IsLeast {ρ | ∃ t θ, Feasible N M ρ t θ} ρs := by
  refine ⟨⟨ts, θs, hfeas⟩, ?_⟩
  rintro ρ ⟨t, θ, h⟩
  exact lower_bound_of_certificate hN hM js ks lam hlam hbal hS hρs h0 hw h

/-! ## Lemmas 0 and 1: the actual polygons (F2) -/

/-- The circumradius of the regular `N`-gon of side `1`. -/
def circumR (N : ℕ) : ℝ := 1 / (2 * sin (π / N))

/-- Vertex `k` of the regular `N`-gon of side `1` with PolyPack's pose `(c, β)`. -/
def pieceVertex (N : ℕ) (c : ℝ × ℝ) (β : ℝ) (k : ℕ) : ℝ × ℝ :=
  c + circumR N • e (β + π / 2 + 2 * π * k / N)

/-- The closed regular `N`-gon of side `1` with PolyPack's pose `(c, β)`: the convex hull of its
`N` vertices. -/
def piece (N : ℕ) (c : ℝ × ℝ) (β : ℝ) : Set (ℝ × ℝ) :=
  convexHull ℝ (Set.range fun k : Fin N => pieceVertex N c β k)

/-- The closed regular `M`-gon of side `s`, centre `c` and orientation `φ`, as the intersection
of its `M` closed half-planes. -/
def container (M : ℕ) (s : ℝ) (c : ℝ × ℝ) (φ : ℝ) : Set (ℝ × ℝ) :=
  {p | ∀ j : Fin M, dot (p - c) (e (φ - π / 2 + 2 * π * (j : ℕ) / M)) ≤ s / (2 * tan (π / M))}

lemma convex_container (M : ℕ) (s : ℝ) (c : ℝ × ℝ) (φ : ℝ) : Convex ℝ (container M s c φ) := by
  intro x hx y hy p q hp hq hpq
  simp only [container, Set.mem_ofPred_eq] at hx hy ⊢
  intro j
  have hx' := hx j
  have hy' := hy j
  have key : ∀ n : ℝ × ℝ,
      dot (p • x + q • y - c) n = p * dot (x - c) n + q * dot (y - c) n := by
    intro n
    obtain rfl : q = 1 - p := by linarith
    simp only [dot, Prod.fst_sub, Prod.snd_sub, Prod.fst_add, Prod.snd_add, Prod.smul_fst,
      Prod.smul_snd, smul_eq_mul]
    ring
  rw [key]
  have e1 := mul_le_mul_of_nonneg_left hx' hp
  have e2 := mul_le_mul_of_nonneg_left hy' hq
  have e3 : p * (s / (2 * tan (π / M))) + q * (s / (2 * tan (π / M))) =
      s / (2 * tan (π / M)) := by rw [← add_mul, hpq, one_mul]
  linarith

lemma sin_pi_div_pos {N : ℕ} (hN : 2 ≤ N) : 0 < sin (π / N) := by
  have hN' : (2 : ℝ) ≤ N := by exact_mod_cast hN
  apply sin_pos_of_pos_of_lt_pi (div_pos pi_pos (by linarith))
  rw [div_lt_iff₀ (by linarith)]; nlinarith [pi_pos]

lemma tan_pi_div_pos {M : ℕ} (hM : 3 ≤ M) : 0 < tan (π / M) := by
  have hM' : (3 : ℝ) ≤ M := by exact_mod_cast hM
  apply tan_pos_of_pos_of_lt_pi_div_two (div_pos pi_pos (by linarith))
  rw [div_lt_iff₀ (by linarith)]; nlinarith [pi_pos]

lemma circumR_pos {N : ℕ} (hN : 2 ≤ N) : 0 < circumR N := by
  unfold circumR
  have := sin_pi_div_pos hN
  exact div_pos one_pos (by linarith)

/-- Indices of `u` can be reduced modulo `M`. -/
lemma u_emod {M : ℕ} (hM : 0 < M) (j : ℤ) : u M j = u M (j % M) := by
  have hMr : (M : ℝ) ≠ 0 := by exact_mod_cast hM.ne'
  have hj : (j : ℝ) = ((j % M : ℤ) : ℝ) + M * ((j / M : ℤ) : ℝ) := by
    exact_mod_cast (Int.emod_add_mul_ediv j M).symm
  have hMM : (M : ℝ) * (M : ℝ)⁻¹ = 1 := mul_inv_cancel₀ hMr
  have : phi M j = phi M (j % M) + ((j / M : ℤ) : ℝ) * (2 * π) := by
    simp only [phi]; rw [hj]
    linear_combination (2 * π * ((j / M : ℤ) : ℝ)) * hMM
  rw [u, u, this, e_add_int_mul_two_pi]

/-- Indices of `v` can be reduced modulo `N`. -/
lemma v_emod {N : ℕ} (hN : 0 < N) (k : ℤ) (θ : ℝ) : v N k θ = v N (k % N) θ := by
  have hNr : (N : ℝ) ≠ 0 := by exact_mod_cast hN.ne'
  have hk : (k : ℝ) = ((k % N : ℤ) : ℝ) + N * ((k / N : ℤ) : ℝ) := by
    exact_mod_cast (Int.emod_add_mul_ediv k N).symm
  have hNN : (N : ℝ) * (N : ℝ)⁻¹ = 1 := mul_inv_cancel₀ hNr
  have : θ + π / 2 + 2 * π * k / N =
      θ + π / 2 + 2 * π * ((k % N : ℤ) : ℝ) / N + ((k / N : ℤ) : ℝ) * (2 * π) := by
    rw [hk]
    linear_combination (2 * π * ((k / N : ℤ) : ℝ)) * hNN
  rw [v, v, this, e_add_int_mul_two_pi]

lemma exists_fin_of_int {n : ℕ} (hn : 0 < n) (j : ℤ) :
    ∃ j' : Fin n, ((j' : ℕ) : ℤ) = j % n := by
  have h0 : 0 ≤ j % n := Int.emod_nonneg j (by exact_mod_cast hn.ne')
  have h1 : j % n < n := Int.emod_lt_of_pos j (by exact_mod_cast hn)
  refine ⟨⟨(j % n).toNat, by omega⟩, ?_⟩
  exact Int.toNat_of_nonneg h0

/-- **Lemma 1 (vertex test), finite form.** It suffices to check `j < M` and `k < N`. -/
lemma feasible_iff_fin {N M : ℕ} (hN : 0 < N) (hM : 0 < M) (ρ : ℝ) (t : ℝ × ℝ) (θ : ℝ) :
    Feasible N M ρ t θ ↔
      ∀ j : Fin M, ∀ k : Fin N, dot (t + v N ((k : ℕ) : ℤ) θ) (u M ((j : ℕ) : ℤ)) ≤ ρ := by
  constructor
  · intro h j k; exact h _ _
  · intro h j k
    obtain ⟨j', hj'⟩ := exists_fin_of_int hM j
    obtain ⟨k', hk'⟩ := exists_fin_of_int hN k
    rw [u_emod hM, v_emod hN, ← hj', ← hk']
    exact h j' k'

/-- The key computation behind Lemma 0: a side inequality of the actual container at a vertex
of the actual piece is `R_N` times the normalised one. -/
lemma dot_pieceVertex (N M : ℕ) (c c' : ℝ × ℝ) (β φ : ℝ) (j k : ℕ) (hR : circumR N ≠ 0) :
    dot (pieceVertex N c β k - c') (e (φ - π / 2 + 2 * π * j / M)) =
      circumR N * dot ((circumR N)⁻¹ • rot (-φ) (c - c') + v N k (β - φ)) (u M j) := by
  have h1 : pieceVertex N c β k - c' =
      (c - c') + circumR N • e (β + π / 2 + 2 * π * k / N) := by
    simp only [pieceVertex]; abel
  have hB : phi M j - -φ = φ - π / 2 + 2 * π * j / M := by
    simp only [phi]; push_cast; ring
  have hA : β - φ + π / 2 + 2 * π * ((k : ℤ) : ℝ) / N - phi M j =
      β + π / 2 + 2 * π * k / N - (φ - π / 2 + 2 * π * j / M) := by
    simp only [phi]; push_cast; ring
  rw [h1]
  simp only [dot_add_left, dot_smul_left, u, v, dot_rot_e, dot_e_e]
  rw [hB, hA, mul_add, ← mul_assoc, mul_inv_cancel₀ hR, one_mul]

/-- **Lemmas 0 and 1 (F2).** The regular `N`-gon of side `1` with pose `(c, β)` lies in the
regular `M`-gon of side `s` with centre `c'` and orientation `φ` if and only if the normalised
triple is feasible, with inradius `s / (2 R_N tan(π/M))`, centre `R_N⁻¹ rot(-φ)(c - c')` and
rotation `β - φ`. -/
theorem piece_subset_container_iff {N M : ℕ} (hN : 3 ≤ N) (hM : 3 ≤ M) (s : ℝ)
    (c c' : ℝ × ℝ) (β φ : ℝ) :
    piece N c β ⊆ container M s c' φ ↔
      Feasible N M (s / (2 * circumR N * tan (π / M)))
        ((circumR N)⁻¹ • rot (-φ) (c - c')) (β - φ) := by
  have hR := circumR_pos (by omega : 2 ≤ N)
  have hvert : ∀ j k : ℕ, dot (pieceVertex N c β k - c') (e (φ - π / 2 + 2 * π * j / M)) =
      circumR N * dot ((circumR N)⁻¹ • rot (-φ) (c - c') + v N k (β - φ)) (u M j) :=
    fun j k => dot_pieceVertex N M c c' β φ j k hR.ne'
  have hρ : s / (2 * circumR N * tan (π / M)) = s / (2 * tan (π / M)) / circumR N := by
    rw [div_div]; congr 1; ring
  rw [feasible_iff_fin (N := N) (M := M) (by omega) (by omega), hρ]
  constructor
  · intro hsub j k
    have hmem : pieceVertex N c β k ∈ container M s c' φ :=
      hsub (subset_convexHull ℝ _ ⟨k, rfl⟩)
    simp only [container, Set.mem_ofPred_eq] at hmem
    have := hmem j
    rw [hvert] at this
    rw [le_div_iff₀ hR]
    linarith
  · intro h
    unfold piece
    refine convexHull_min ?_ (convex_container M s c' φ)
    rintro _ ⟨k, rfl⟩
    simp only [container, Set.mem_ofPred_eq]
    intro j
    rw [hvert]
    have := h j k
    rw [le_div_iff₀ hR] at this
    linarith

/-- **Theorem 4 for the actual polygons.** Under the hypotheses of `isLeast_of_certificate`, the
least side of a regular `M`-gon (in any position and orientation) holding a regular `N`-gon of
side `1` is `2 R_N tan(π/M) ρ* = ρ* tan(π/M) / sin(π/N)`, and it is attained by the piece with
pose `(R_N t*, θ*)` in the container centred at the origin with orientation `0`. -/
theorem isLeast_side_of_certificate {N M r : ℕ} (hN : 3 ≤ N) (hM : 3 ≤ M)
    (js ks : Fin r → ℤ) (lam : Fin r → ℝ) (hlam : ∀ i, 0 ≤ lam i)
    (hbal : ∑ i, lam i • u M (js i) = 0) (hS : 0 < ∑ i, lam i)
    {ρs : ℝ} (hρs : 0 ≤ ρs)
    (h0 : (∑ i, lam i) * ρs ≤ ∑ i, lam i * a N M (js i) (ks i) 0)
    (hw : (∑ i, lam i) * ρs ≤ ∑ i, lam i * a N M (js i) (ks i) (π / Nat.lcm N M))
    {ts : ℝ × ℝ} {θs : ℝ} (hfeas : Feasible N M ρs ts θs) :
    IsLeast {s | ∃ c β c' φ, piece N c β ⊆ container M s c' φ}
      (2 * circumR N * tan (π / M) * ρs) ∧
    piece N (circumR N • ts) θs ⊆ container M (2 * circumR N * tan (π / M) * ρs) 0 0 := by
  have hR := circumR_pos (by omega : 2 ≤ N)
  have hT := tan_pi_div_pos hM
  have hK : 0 < 2 * circumR N * tan (π / M) := mul_pos (mul_pos two_pos hR) hT
  have hplace : piece N (circumR N • ts) θs ⊆
      container M (2 * circumR N * tan (π / M) * ρs) 0 0 := by
    rw [piece_subset_container_iff hN hM]
    have e1 : 2 * circumR N * tan (π / M) * ρs / (2 * circumR N * tan (π / M)) = ρs := by
      rw [eq_comm, eq_div_iff hK.ne']; ring
    have e2 : (circumR N)⁻¹ • rot (-0) (circumR N • ts - 0) = ts := by
      rw [neg_zero, rot_zero, sub_zero, smul_smul, inv_mul_cancel₀ hR.ne', one_smul]
    rw [e1, e2, sub_zero]
    exact hfeas
  refine ⟨⟨⟨_, _, _, _, hplace⟩, ?_⟩, hplace⟩
  rintro s ⟨c, β, c', φ, hsub⟩
  rw [piece_subset_container_iff hN hM] at hsub
  have := lower_bound_of_certificate hN hM js ks lam hlam hbal hS hρs h0 hw hsub
  rw [le_div_iff₀ hK] at this
  linarith

/-! ## Sanity checks on the definitions -/

lemma dist_sq_e_e (R α x : ℝ) (hR : R * (2 * sin x) = 1) :
    (R * cos α - R * cos (α + 2 * x)) ^ 2 + (R * sin α - R * sin (α + 2 * x)) ^ 2 = 1 := by
  have h1 := sin_sq_add_cos_sq α
  have h2 := sin_sq_add_cos_sq (α + 2 * x)
  have hcosd : cos α * cos (α + 2 * x) + sin α * sin (α + 2 * x) = cos (2 * x) := by
    rw [← cos_sub, show α - (α + 2 * x) = -(2 * x) by ring, cos_neg]
  have hc2 : cos (2 * x) = 1 - 2 * sin x ^ 2 := by
    have := cos_two_mul x
    have := sin_sq_add_cos_sq x
    linarith
  linear_combination R ^ 2 * h1 + R ^ 2 * h2 - 2 * R ^ 2 * hcosd - 2 * R ^ 2 * hc2 +
    (2 * R * sin x + 1) * hR

/-- Consecutive vertices of `piece N c β` are at Euclidean distance `1`: the piece has
side `1`. -/
theorem pieceVertex_dist {N : ℕ} (hN : 2 ≤ N) (c : ℝ × ℝ) (β : ℝ) (k : ℕ) :
    Real.sqrt ((pieceVertex N c β k - pieceVertex N c β (k + 1)).1 ^ 2 +
      (pieceVertex N c β k - pieceVertex N c β (k + 1)).2 ^ 2) = 1 := by
  have hs := sin_pi_div_pos hN
  have hR2 : circumR N * (2 * sin (π / N)) = 1 := by
    unfold circumR; rw [one_div, inv_mul_cancel₀ (mul_pos two_pos hs).ne']
  have hα : β + π / 2 + 2 * π * ((k + 1 : ℕ) : ℝ) / N =
      (β + π / 2 + 2 * π * (k : ℝ) / N) + 2 * (π / N) := by
    push_cast; ring
  have := dist_sq_e_e (circumR N) (β + π / 2 + 2 * π * (k : ℝ) / N) (π / N) hR2
  simp only [pieceVertex, hα, Prod.fst_sub, Prod.snd_sub, Prod.fst_add, Prod.snd_add,
    Prod.smul_fst, Prod.smul_snd, smul_eq_mul, e]
  rw [Real.sqrt_eq_one]
  linear_combination this

/-- Vertex `k` of the container with PolyPack's vertex formula (centre `c`, orientation `φ`,
side `s`, circumradius `s / (2 sin (π/M))`). -/
def containerVertex (M : ℕ) (s : ℝ) (c : ℝ × ℝ) (φ : ℝ) (k : ℕ) : ℝ × ℝ :=
  c + (s / (2 * sin (π / M))) • e (φ - π / 2 + π / M + 2 * π * k / M)

/-- PolyPack's container vertices `k - 1` and `k` lie on the line of side `k` of
`container M s c φ` (here written for vertices `k` and `k + 1` and side `k + 1`). -/
theorem containerVertex_on_side (M : ℕ) (s : ℝ) (c : ℝ × ℝ) (φ : ℝ) (k : ℕ) :
    dot (containerVertex M s c φ k - c) (e (φ - π / 2 + 2 * π * ((k + 1 : ℕ) : ℝ) / M)) =
      s / (2 * tan (π / M)) ∧
    dot (containerVertex M s c φ (k + 1) - c) (e (φ - π / 2 + 2 * π * ((k + 1 : ℕ) : ℝ) / M)) =
      s / (2 * tan (π / M)) := by
  have hval : s / (2 * sin (π / M)) * cos (π / M) = s / (2 * tan (π / M)) := by
    have h2 : 2 * (sin (π / M) / cos (π / M)) = 2 * sin (π / M) / cos (π / M) := by ring
    rw [tan_eq_sin_div_cos, h2, div_div_eq_mul_div]
    ring
  have key1 : ∀ x : ℝ, x = -(π / M) → s / (2 * sin (π / M)) * cos x = s / (2 * tan (π / M)) := by
    intro x hx; rw [hx, cos_neg, hval]
  have key2 : ∀ x : ℝ, x = π / M → s / (2 * sin (π / M)) * cos x = s / (2 * tan (π / M)) := by
    intro x hx; rw [hx, hval]
  constructor
  · simp only [containerVertex, add_sub_cancel_left, dot_smul_left, dot_e_e]
    apply key1; push_cast; ring
  · simp only [containerVertex, add_sub_cancel_left, dot_smul_left, dot_e_e]
    apply key2; push_cast; ring

end

end PolyPack.OnePiece
