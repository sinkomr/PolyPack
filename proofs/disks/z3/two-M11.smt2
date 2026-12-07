; Two disks in the regular 11-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 44); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ (- 11) (* 55 g g) (* (- 77) g g g g) (* 44 g g g g g g) (* (- 11) g g g g g g g g) (* 1 g g g g g g g g g g))))
(assert (and (< (/ 17005002887 8589934592) g) (< g (/ 2176640369545 1099511627776))))
(define-fun sp () Real (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)))
(define-fun cp () Real (+ (- 1) (* (/ 1 2) g g)))
(define-fun iD () Real (+ 9 (* (- 30) g g) (* 27 g g g g) (* (- 9) g g g g g g) (* 1 g g g g g g g g)))
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) 0) (- (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) 0)) (* (- (+ 1 (* (- (/ 1 2)) g g)) 1) (- (+ 1 (* (- (/ 1 2)) g g)) 1)))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (- (/ 7 2)) g) (* 7 g g g) (* (- (/ 7 2)) g g g g g) (* (/ 1 2) g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (* (/ 1 2) g)) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 9 2) (* (- 15) g g) (* (/ 27 2) g g g g) (* (- (/ 9 2)) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (/ 5 2) g) (* (- (/ 5 2)) g g g) (* (/ 1 2) g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (- (/ 9 2)) g) (* 15 g g g) (* (- (/ 27 2)) g g g g g) (* (/ 9 2) g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (- (/ 5 2)) g) (* (/ 5 2) g g g) (* (- (/ 1 2)) g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (* (- (/ 1 2)) g)) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 9 2) (* (- 15) g g) (* (/ 27 2) g g g g) (* (- (/ 9 2)) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (/ 3 2) g) (* (- (/ 1 2)) g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g)) (+ (* (/ 7 2) g) (* (- 7) g g g) (* (/ 7 2) g g g g g) (* (- (/ 1 2)) g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* 0 0) (* 1 (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 7 2)) g) (* 7 g g g) (* (- (/ 7 2)) g g g g g) (* (/ 1 2) g g g g g g g))) (* 1 (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g))) (* 1 (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (/ 1 2) g)) (* 1 (+ (/ 9 2) (* (- 15) g g) (* (/ 27 2) g g g g) (* (- (/ 9 2)) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 5 2) g) (* (- (/ 5 2)) g g g) (* (/ 1 2) g g g g g))) (* 1 (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 9 2)) g) (* 15 g g g) (* (- (/ 27 2)) g g g g g) (* (/ 9 2) g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 5 2)) g) (* (/ 5 2) g g g) (* (- (/ 1 2)) g g g g g))) (* 1 (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (- (/ 1 2)) g)) (* 1 (+ (/ 9 2) (* (- 15) g g) (* (/ 27 2) g g g g) (* (- (/ 9 2)) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 3 2) g) (* (- (/ 1 2)) g g g))) (* 1 (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 7 2) g) (* (- 7) g g g) (* (/ 7 2) g g g g g) (* (- (/ 1 2)) g g g g g g g))) (* 1 (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
