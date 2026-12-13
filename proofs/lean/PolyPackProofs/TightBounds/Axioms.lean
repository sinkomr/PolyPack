import PolyPackProofs.TightBounds.Octagons
import PolyPackProofs.TightBounds.EightDivides

/-!
# Axioms used by the tight-bounds theorems

Each line prints the axioms on which a main theorem of `Octagons.lean` or `EightDivides.lean`
depends. The expected output is `propext`, `Classical.choice` and `Quot.sound` only.
-/

open PolyPack.TightBounds

-- Theorem 1: two octagons.
#print axioms s_8_4_2
#print axioms octagons_two_lower
#print axioms isPacking_two

-- Theorem 2: five octagons.
#print axioms s_8_4_5
#print axioms s_8_4_5_of_disk_bound
#print axioms octagons_five_lower
#print axioms octagons_five_lower_of_disk_bound
#print axioms isPacking_five

-- The lemmas behind them.
#print axioms diskPacks_of_packs
#print axioms diskPacks_four_two
#print axioms diskPacks_four_five
#print axioms tan_pi_div_eight
#print axioms piece8_face

-- The disk values used for comparison: D(4,2) and D(4,5).
#print axioms diskPacks_four_two_optimal
#print axioms diskPacks_four_five_optimal

-- Theorem 3: N divisible by 8.
#print axioms s_N_4_2
#print axioms s_N_4_5
#print axioms packs_four_two_lower
#print axioms packs_four_five_lower
#print axioms isPacking_N_two
#print axioms isPacking_N_five
