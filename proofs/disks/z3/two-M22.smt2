; Two disks in the regular 22-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 88); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ 1 (* (- 60) g g) (* 575 g g g g) (* (- 2072) g g g g g g) (* 3683 g g g g g g g g) (* (- 3664) g g g g g g g g g g) (* 2172 g g g g g g g g g g g g) (* (- 784) g g g g g g g g g g g g g g) (* 169 g g g g g g g g g g g g g g g g) (* (- 20) g g g g g g g g g g g g g g g g g g) (* 1 g g g g g g g g g g g g g g g g g g g g))))
(assert (and (< (/ 2193420396323 1099511627776) g) (< g (/ 548355099083 274877906944))))
(define-fun sp () Real (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))
(define-fun cp () Real (+ (- 1) (* (/ 1 2) g g)))
(define-fun iD () Real sp)
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g))) (- (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) (* (- (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g))) (- (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 32) g g) (* 168 g g g g) (* (- 336) g g g g g g) (* 330 g g g g g g g g) (* (- 176) g g g g g g g g g g) (* 52 g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 18) g g) (* (/ 105 2) g g g g) (* (- 56) g g g g g g) (* 27 g g g g g g g g) (* (- 6) g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 11
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) 1)) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 12
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 81 2)) g g) (* 270 g g g g) (* (- 693) g g g g g g) (* 891 g g g g g g g g) (* (- (/ 1287 2)) g g g g g g g g g g) (* 273 g g g g g g g g g g g g) (* (- (/ 135 2)) g g g g g g g g g g g g g g) (* 9 g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 13
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 49 2)) g g) (* 98 g g g g) (* (- 147) g g g g g g) (* 105 g g g g g g g g) (* (- (/ 77 2)) g g g g g g g g g g) (* 7 g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 14
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 18) g g) (* (/ 105 2) g g g g) (* (- 56) g g g g g g) (* 27 g g g g g g g g) (* (- 6) g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 15
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ 1 (* (- 32) g g) (* 168 g g g g) (* (- 336) g g g g g g) (* 330 g g g g g g g g) (* (- 176) g g g g g g g g g g) (* 52 g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 16
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 17
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 18
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 19
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 20
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 49 2)) g g) (* 98 g g g g) (* (- 147) g g g g g g) (* 105 g g g g g g g g) (* (- (/ 77 2)) g g g g g g g g g g) (* 7 g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 21
(push)
(assert (not (<= (* iD (- (+ (* (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 81 2)) g g) (* 270 g g g g) (* (- 693) g g g g g g) (* 891 g g g g g g g g) (* (- (/ 1287 2)) g g g g g g g g g g) (* 273 g g g g g g g g g g g g) (* (- (/ 135 2)) g g g g g g g g g g g g g g) (* 9 g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) 0) (* (+ (- 1) (* (/ 1 2) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 1 2) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 32) g g) (* 168 g g g g) (* (- 336) g g g g g g) (* 330 g g g g g g g g) (* (- 176) g g g g g g g g g g) (* 52 g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 18) g g) (* (/ 105 2) g g g g) (* (- 56) g g g g g g) (* 27 g g g g g g g g) (* (- 6) g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 11
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) 0) (* (+ (- 1) (* (/ 1 2) g g)) 1)) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 12
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 81 2)) g g) (* 270 g g g g) (* (- 693) g g g g g g) (* 891 g g g g g g g g) (* (- (/ 1287 2)) g g g g g g g g g g) (* 273 g g g g g g g g g g g g) (* (- (/ 135 2)) g g g g g g g g g g g g g g) (* 9 g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 2) g g) (* (/ 1 2) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 13
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 49 2)) g g) (* 98 g g g g) (* (- 147) g g g g g g) (* 105 g g g g g g g g) (* (- (/ 77 2)) g g g g g g g g g g) (* 7 g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 8) g g) (* 10 g g g g) (* (- 4) g g g g g g) (* (/ 1 2) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 14
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 18) g g) (* (/ 105 2) g g g g) (* (- 56) g g g g g g) (* 27 g g g g g g g g) (* (- 6) g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 15
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ 1 (* (- 32) g g) (* 168 g g g g) (* (- 336) g g g g g g) (* 330 g g g g g g g g) (* (- 176) g g g g g g g g g g) (* 52 g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 16
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (/ 1 2) (* (- 20) g g) (* 125 g g g g) (* (- 284) g g g g g g) (* (/ 607 2) g g g g g g g g) (* (- 170) g g g g g g g g g g) (* (/ 103 2) g g g g g g g g g g g g) (* (- 8) g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 17
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 1 2)) g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 18
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 9 2)) g g) (* 3 g g g g) (* (- (/ 1 2)) g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 19
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 25 2)) g g) (* 25 g g g g) (* (- (/ 35 2)) g g g g g g) (* 5 g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 20
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 49 2)) g g) (* 98 g g g g) (* (- 147) g g g g g g) (* 105 g g g g g g g g) (* (- (/ 77 2)) g g g g g g g g g g) (* 7 g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 21
(push)
(assert (not (<= (* iD (- (+ (* (+ (- (/ 1 2)) (* 20 g g) (* (- 125) g g g g) (* 284 g g g g g g) (* (- (/ 607 2)) g g g g g g g g) (* 170 g g g g g g g g g g) (* (- (/ 103 2)) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)) (+ 1 (* (- (/ 81 2)) g g) (* 270 g g g g) (* (- 693) g g g g g g) (* 891 g g g g g g g g) (* (- (/ 1287 2)) g g g g g g g g g g) (* 273 g g g g g g g g g g g g) (* (- (/ 135 2)) g g g g g g g g g g g g g g) (* 9 g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g))) (* (+ (- 1) (* (/ 1 2) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
