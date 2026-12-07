; Two disks in the regular 3-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 12); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ (- 3) (* 1 g g))))
(assert (and (< (/ 14878203147 8589934592) g) (< g (/ 1904410002825 1099511627776))))
(define-fun sp () Real (* (/ 1 2) g))
(define-fun cp () Real (/ 1 2))
(define-fun iD () Real 1)
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (* (/ 1 2) g) 0) (- (* (/ 1 2) g) 0)) (* (- (- (/ 1 2)) 1) (- (- (/ 1 2)) 1)))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (* (/ 1 2) g) 0) (* (- (/ 1 2)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (* (/ 1 2) g) (* (/ 1 2) g)) (* (- (/ 1 2)) (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (* (/ 1 2) g) (* (- (/ 1 2)) g)) (* (- (/ 1 2)) (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* 0 0) (* 1 (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (/ 1 2) g)) (* 1 (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (- (/ 1 2)) g)) (* 1 (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
