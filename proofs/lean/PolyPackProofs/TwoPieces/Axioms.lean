import PolyPackProofs.TwoPieces.SquaresLemma7

/-!
# Axioms used by the main theorems of the two-pieces track

Each line below must print only `propext`, `Classical.choice` and `Quot.sound`.
-/

open PolyPack.TwoPieces

-- 5/6/2: Theorem 1 and its two halves
#print axioms two_pentagons_in_hexagon
#print axioms two_pentagons_lower
#print axioms pentagons_packing
#print axioms pentagon_width
#print axioms inr_five_add_circR_five

-- 4/5/2: Theorem 1 without hypotheses, Lemma 7, and the conditional form
#print axioms two_squares_in_pentagon_thm
#print axioms lemma7_holds
#print axioms two_squares_in_pentagon
#print axioms two_squares_lower
#print axioms two_squares_reduction
#print axioms three_orientations
#print axioms domino_packing
#print axioms sStar_eq

-- general lemmas
#print axioms separation
#print axioms disjoint_interior_of_sep
#print axioms corner_bound
#print axioms pvert_side
#print axioms cvert_side
#print axioms cvert_mem
