; Two disks in the regular 5-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 20); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ 5 (* (- 5) g g) (* 1 g g g g))))
(assert (and (< (/ 2091395396673 1099511627776) g) (< g (/ 1045697698341 549755813888))))
(define-fun sp () Real (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)))
(define-fun cp () Real (+ (- 1) (* (/ 1 2) g g)))
(define-fun iD () Real (+ (- 3) (* 1 g g)))
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) 0) (- (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) 0)) (* (- (+ 1 (* (- (/ 1 2)) g g)) 1) (- (+ 1 (* (- (/ 1 2)) g g)) 1)))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) (* (/ 1 2) g)) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 3 2) (* (- (/ 1 2)) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) (+ (* (/ 3 2) g) (* (- (/ 1 2)) g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g)) (* (- (/ 1 2)) g)) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 3 2) (* (- (/ 1 2)) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* 0 0) (* 1 (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (/ 1 2) g)) (* 1 (+ (/ 3 2) (* (- (/ 1 2)) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g))) (* 1 (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 3 2) g) (* (- (/ 1 2)) g g g))) (* 1 (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (- (/ 1 2)) g)) (* 1 (+ (/ 3 2) (* (- (/ 1 2)) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
