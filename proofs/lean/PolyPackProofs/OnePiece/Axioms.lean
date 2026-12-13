import PolyPackProofs.OnePiece.TriangleHalfPlanes
import PolyPackProofs.OnePiece.HeptagonSquare

/-!
# Axiom check for the one-piece track

Each theorem below must depend only on `propext`, `Classical.choice` and `Quot.sound`.
-/

-- The general method (Basic.lean)
#print axioms PolyPack.OnePiece.balanced_bound
#print axioms PolyPack.OnePiece.triple_balance
#print axioms PolyPack.OnePiece.interpolation_identity
#print axioms PolyPack.OnePiece.interpolation_bound
#print axioms PolyPack.OnePiece.exists_feasible_fundamental
#print axioms PolyPack.OnePiece.lower_bound_of_certificate
#print axioms PolyPack.OnePiece.isLeast_of_certificate
#print axioms PolyPack.OnePiece.piece_subset_container_iff
#print axioms PolyPack.OnePiece.isLeast_side_of_certificate
#print axioms PolyPack.OnePiece.pieceVertex_dist
#print axioms PolyPack.OnePiece.containerVertex_on_side

-- The case 3/7/1 (TriangleHeptagon.lean)
#print axioms PolyPack.OnePiece.feasible37
#print axioms PolyPack.OnePiece.cert37_zero_eq
#print axioms PolyPack.OnePiece.cert37_w
#print axioms PolyPack.OnePiece.isLeast_ρ37
#print axioms PolyPack.OnePiece.triangle_in_heptagon
#print axioms PolyPack.OnePiece.triangle_in_heptagon_lower

-- The triangle by half-planes (TriangleHalfPlanes.lean)
#print axioms PolyPack.OnePiece.piece_three_eq
#print axioms PolyPack.OnePiece.triangle_in_heptagon_halfplanes

-- The case 7/4/1 (HeptagonSquare.lean)
#print axioms PolyPack.OnePiece.feasible74
#print axioms PolyPack.OnePiece.cert74_zero
#print axioms PolyPack.OnePiece.cert74_w
#print axioms PolyPack.OnePiece.isLeast_ρ74
#print axioms PolyPack.OnePiece.heptagon_in_square
