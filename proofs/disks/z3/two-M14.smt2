; Two disks in the regular 14-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 56); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ 1 (* (- 24) g g) (* 86 g g g g) (* (- 104) g g g g g g) (* 53 g g g g g g g g) (* (- 12) g g g g g g g g g g) (* 1 g g g g g g g g g g g g))))
(assert (and (< (/ 2185196258877 1099511627776) g) (< g (/ 1092598129443 549755813888))))
(define-fun sp () Real (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))
(define-fun cp () Real (+ (- 1) (* (/ 1 2) g g)))
(define-fun iD () Real sp)
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g))) (- (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) (* (- (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g))) (- (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) 1)) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 11
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 12
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 13
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) 0) (* (+ (- 1) (* (/ 1 2) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) 0) (* (+ (- 1) (* (/ 1 2) g g)) 1)) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (/ 1 2) (* (- 6) g g) (* (/ 19 2) g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 11
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 12
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 13
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 6 g g) (* (- (/ 19 2)) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
