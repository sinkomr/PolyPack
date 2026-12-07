; Lemma 4(a) of docs/proofs/tight-bounds.md for t = 1: two points of the closed unit square are at
; distance <= sqrt 2 (the general t follows by scaling).
; Negation: two points in [0,1]^2 at squared distance > 2. Expected: unsat.
(set-logic QF_NRA)
(declare-const x1 Real)
(declare-const y1 Real)
(assert (and (<= 0.0 x1) (<= x1 1.0) (<= 0.0 y1) (<= y1 1.0)))
(declare-const x2 Real)
(declare-const y2 Real)
(assert (and (<= 0.0 x2) (<= x2 1.0) (<= 0.0 y2) (<= y2 1.0)))
(assert (> (+ (* (- x1 x2) (- x1 x2)) (* (- y1 y2) (- y1 y2))) 2.0))
(check-sat)
