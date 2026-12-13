import PolyPackProofs.Disks.Three

/-!
# Axiom check for the disks track

Each main theorem must depend only on `propext`, `Classical.choice` and `Quot.sound`.
-/

open PolyPack.Disks

-- Two disks (`docs/proofs/disks-two.md`)
#print axioms disjoint_interiors_iff
#print axioms closedBall_subset_halfPlane_iff
#print axioms two_disks_fit_iff_diam
#print axioms innerBody_regPoly
#print axioms two_disks_regPoly_iff_diam
#print axioms diam_innerBody_regPoly
#print axioms two_disks_regPoly
#print axioms two_disks_regPoly_isLeast
#print axioms two_disks_heptagon
#print axioms two_disks_octagon
#print axioms two_disks_circle

-- Three disks (`docs/proofs/disks-three.md`)
#print axioms three_disks_packing
#print axioms three_disks_lower_bound
#print axioms three_disks_dvd_three
#print axioms three_disks_dvd_three_isLeast
#print axioms three_disks_triangle
#print axioms three_disks_hexagon
#print axioms not_three_far
#print axioms three_disks_of_isosceles
#print axioms three_disks_of_isosceles_isLeast
#print axioms three_disks_pentagon
#print axioms three_disks_heptagon
#print axioms three_disks_octagon
#print axioms three_disks_pentagon_packing
#print axioms three_disks_heptagon_packing
#print axioms three_disks_octagon_packing
