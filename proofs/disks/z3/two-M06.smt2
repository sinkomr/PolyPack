; Two disks in the regular 6-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 24); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ 1 (* (- 4) g g) (* 1 g g g g))))
(assert (and (< (/ 2124093355143 1099511627776) g) (< g (/ 132755834697 68719476736))))
(define-fun sp () Real (/ 1 2))
(define-fun cp () Real (+ (- 1) (* (/ 1 2) g g)))
(define-fun iD () Real sp)
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (/ 1 2) (- (/ 1 2))) (- (/ 1 2) (- (/ 1 2)))) (* (- (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g))) (- (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (/ 1 2) 0) (* (+ 1 (* (- (/ 1 2)) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (/ 1 2) (+ (- 1) (* (/ 1 2) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (- (/ 1 2)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (/ 1 2) (+ (- 1) (* (/ 1 2) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (/ 1 2) 0) (* (+ 1 (* (- (/ 1 2)) g g)) 1)) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (/ 1 2) (+ 1 (* (- (/ 1 2)) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (/ 1 2) (+ 1 (* (- (/ 1 2)) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (- (/ 1 2)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (- (/ 1 2)) 0) (* (+ (- 1) (* (/ 1 2) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (- (/ 1 2)) (+ (- 1) (* (/ 1 2) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (- (/ 1 2)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (- (/ 1 2)) (+ (- 1) (* (/ 1 2) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (- (/ 1 2)) 0) (* (+ (- 1) (* (/ 1 2) g g)) 1)) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (- (/ 1 2)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (/ 1 2))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (- (/ 1 2)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (- (/ 1 2)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
