; Two disks in the regular 23-gon at side s2 = tan(pi/M) + 1/D_M (docs/proofs/disks-two.md, Theorem 2).
; g = 2 cos(2 pi / 92); each query is one condition of the packing, negated, as an unreduced term in g. Expected: unsat for all.
(set-logic QF_NRA)
(declare-fun g () Real)
(assert (= 0 (+ (- 23) (* 506 g g) (* (- 3289) g g g g) (* 9867 g g g g g g) (* (- 16445) g g g g g g g g) (* 16744 g g g g g g g g g g) (* (- 10948) g g g g g g g g g g g g) (* 4692 g g g g g g g g g g g g g g) (* (- 1311) g g g g g g g g g g g g g g g g) (* 230 g g g g g g g g g g g g g g g g g g) (* (- 23) g g g g g g g g g g g g g g g g g g g g) (* 1 g g g g g g g g g g g g g g g g g g g g g g))))
(assert (and (< (/ 2193896824783 1099511627776) g) (< g (/ 274237103099 137438953472))))
(define-fun sp () Real (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)))
(define-fun cp () Real (+ (- 1) (* (/ 1 2) g g)))
(define-fun iD () Real (+ 21 (* (- 385) g g) (* 2079 g g g g) (* (- 5148) g g g g g g) (* 7007 g g g g g g g g) (* (- 5733) g g g g g g g g g g) (* 2940 g g g g g g g g g g g g) (* (- 952) g g g g g g g g g g g g g g) (* 189 g g g g g g g g g g g g g g g g) (* (- 21) g g g g g g g g g g g g g g g g g g) (* 1 g g g g g g g g g g g g g g g g g g g g)))
; centres at distance 1
(push)
(assert (not (= (- (* (* iD iD) (+ (* (- (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) 0) (- (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) 0)) (* (- (+ 1 (* (- (/ 1 2)) g g)) 1) (- (+ 1 (* (- (/ 1 2)) g g)) 1)))) (* (* 4 sp) sp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) 0) (* (+ 1 (* (- (/ 1 2)) g g)) (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 19 2)) g) (* (/ 285 2) g g g) (* (- 627) g g g g g) (* 1254 g g g g g g g) (* (- (/ 2717 2)) g g g g g g g g g) (* (/ 1729 2) g g g g g g g g g g g) (* (- (/ 665 2)) g g g g g g g g g g g g g) (* 76 g g g g g g g g g g g g g g g) (* (- (/ 19 2)) g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 15 2)) g) (* 70 g g g) (* (- 189) g g g g g) (* 225 g g g g g g g) (* (- (/ 275 2)) g g g g g g g g g) (* 45 g g g g g g g g g g g) (* (- (/ 15 2)) g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 11 2)) g) (* (/ 55 2) g g g) (* (- (/ 77 2)) g g g g g) (* 22 g g g g g g g) (* (- (/ 11 2)) g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 7 2)) g) (* 7 g g g) (* (- (/ 7 2)) g g g g g) (* (/ 1 2) g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 50 g g) (* (- (/ 825 2)) g g g g) (* 1320 g g g g g g) (* (- 2145) g g g g g g g g) (* 2002 g g g g g g g g g g) (* (- (/ 2275 2)) g g g g g g g g g g g g) (* 400 g g g g g g g g g g g g g g) (* (- 85) g g g g g g g g g g g g g g g g) (* 10 g g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (* (/ 1 2) g)) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 21 2) (* (- (/ 385 2)) g g) (* (/ 2079 2) g g g g) (* (- 2574) g g g g g g) (* (/ 7007 2) g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g) (* 1470 g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 5 2) g) (* (- (/ 5 2)) g g g) (* (/ 1 2) g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 13 2) g) (* (- (/ 91 2)) g g g) (* 91 g g g g g) (* (- 78) g g g g g g g) (* (/ 65 2) g g g g g g g g g) (* (- (/ 13 2)) g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 17 2) g) (* (- 102) g g g) (* 357 g g g g g) (* (- 561) g g g g g g g) (* (/ 935 2) g g g g g g g g g) (* (- 221) g g g g g g g g g g g) (* (/ 119 2) g g g g g g g g g g g g g) (* (- (/ 17 2)) g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 11
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 12
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 21 2)) g) (* (/ 385 2) g g g) (* (- (/ 2079 2)) g g g g g) (* 2574 g g g g g g g) (* (- (/ 7007 2)) g g g g g g g g g) (* (/ 5733 2) g g g g g g g g g g g) (* (- 1470) g g g g g g g g g g g g g) (* 476 g g g g g g g g g g g g g g g) (* (- (/ 189 2)) g g g g g g g g g g g g g g g g g) (* (/ 21 2) g g g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 13
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 17 2)) g) (* 102 g g g) (* (- 357) g g g g g) (* 561 g g g g g g g) (* (- (/ 935 2)) g g g g g g g g g) (* 221 g g g g g g g g g g g) (* (- (/ 119 2)) g g g g g g g g g g g g g) (* (/ 17 2) g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 14
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 13 2)) g) (* (/ 91 2) g g g) (* (- 91) g g g g g) (* 78 g g g g g g g) (* (- (/ 65 2)) g g g g g g g g g) (* (/ 13 2) g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 15
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 9 2)) g) (* 15 g g g) (* (- (/ 27 2)) g g g g g) (* (/ 9 2) g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 16
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (- (/ 5 2)) g) (* (/ 5 2) g g g) (* (- (/ 1 2)) g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 17
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (* (- (/ 1 2)) g)) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (/ 21 2) (* (- (/ 385 2)) g g) (* (/ 2079 2) g g g g) (* (- 2574) g g g g g g) (* (/ 7007 2) g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g) (* 1470 g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 18
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 3 2) g) (* (- (/ 1 2)) g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 50 g g) (* (- (/ 825 2)) g g g g) (* 1320 g g g g g g) (* (- 2145) g g g g g g g g) (* 2002 g g g g g g g g g g) (* (- (/ 2275 2)) g g g g g g g g g g g g) (* 400 g g g g g g g g g g g g g g) (* (- 85) g g g g g g g g g g g g g g g g) (* 10 g g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 19
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 7 2) g) (* (- 7) g g g) (* (/ 7 2) g g g g g) (* (- (/ 1 2)) g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 20
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 11 2) g) (* (- (/ 55 2)) g g g) (* (/ 77 2) g g g g g) (* (- 22) g g g g g g g) (* (/ 11 2) g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 21
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 15 2) g) (* (- 70) g g g) (* 189 g g g g g) (* (- 225) g g g g g g g) (* (/ 275 2) g g g g g g g g g) (* (- 45) g g g g g g g g g g g) (* (/ 15 2) g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 0 inside wall 22
(push)
(assert (not (<= (* iD (- (+ (* (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g)) (+ (* (/ 19 2) g) (* (- (/ 285 2)) g g g) (* 627 g g g g g) (* (- 1254) g g g g g g g) (* (/ 2717 2) g g g g g g g g g) (* (- (/ 1729 2)) g g g g g g g g g g g) (* (/ 665 2) g g g g g g g g g g g g g) (* (- 76) g g g g g g g g g g g g g g g) (* (/ 19 2) g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g))) (* (+ 1 (* (- (/ 1 2)) g g)) (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 0
(push)
(assert (not (<= (* iD (- (+ (* 0 0) (* 1 (- 1))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 1
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 19 2)) g) (* (/ 285 2) g g g) (* (- 627) g g g g g) (* 1254 g g g g g g g) (* (- (/ 2717 2)) g g g g g g g g g) (* (/ 1729 2) g g g g g g g g g g g) (* (- (/ 665 2)) g g g g g g g g g g g g g) (* 76 g g g g g g g g g g g g g g g) (* (- (/ 19 2)) g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 2
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 15 2)) g) (* 70 g g g) (* (- 189) g g g g g) (* 225 g g g g g g g) (* (- (/ 275 2)) g g g g g g g g g) (* 45 g g g g g g g g g g g) (* (- (/ 15 2)) g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 3
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 11 2)) g) (* (/ 55 2) g g g) (* (- (/ 77 2)) g g g g g) (* 22 g g g g g g g) (* (- (/ 11 2)) g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g))) (* 1 (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 4
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 7 2)) g) (* 7 g g g) (* (- (/ 7 2)) g g g g g) (* (/ 1 2) g g g g g g g))) (* 1 (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 5
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 3 2)) g) (* (/ 1 2) g g g))) (* 1 (+ (- 1) (* 50 g g) (* (- (/ 825 2)) g g g g) (* 1320 g g g g g g) (* (- 2145) g g g g g g g g) (* 2002 g g g g g g g g g g) (* (- (/ 2275 2)) g g g g g g g g g g g g) (* 400 g g g g g g g g g g g g g g) (* (- 85) g g g g g g g g g g g g g g g g) (* 10 g g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 6
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (/ 1 2) g)) (* 1 (+ (/ 21 2) (* (- (/ 385 2)) g g) (* (/ 2079 2) g g g g) (* (- 2574) g g g g g g) (* (/ 7007 2) g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g) (* 1470 g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 7
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 5 2) g) (* (- (/ 5 2)) g g g) (* (/ 1 2) g g g g g))) (* 1 (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 8
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 9 2) g) (* (- 15) g g g) (* (/ 27 2) g g g g g) (* (- (/ 9 2)) g g g g g g g) (* (/ 1 2) g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 9
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 13 2) g) (* (- (/ 91 2)) g g g) (* 91 g g g g g) (* (- 78) g g g g g g g) (* (/ 65 2) g g g g g g g g g) (* (- (/ 13 2)) g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 10
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 17 2) g) (* (- 102) g g g) (* 357 g g g g g) (* (- 561) g g g g g g g) (* (/ 935 2) g g g g g g g g g) (* (- 221) g g g g g g g g g g g) (* (/ 119 2) g g g g g g g g g g g g g) (* (- (/ 17 2)) g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 11
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 21 2) g) (* (- (/ 385 2)) g g g) (* (/ 2079 2) g g g g g) (* (- 2574) g g g g g g g) (* (/ 7007 2) g g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g g) (* 1470 g g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 12
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 21 2)) g) (* (/ 385 2) g g g) (* (- (/ 2079 2)) g g g g g) (* 2574 g g g g g g g) (* (- (/ 7007 2)) g g g g g g g g g) (* (/ 5733 2) g g g g g g g g g g g) (* (- 1470) g g g g g g g g g g g g g) (* 476 g g g g g g g g g g g g g g g) (* (- (/ 189 2)) g g g g g g g g g g g g g g g g g) (* (/ 21 2) g g g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 1 2) g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 13
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 17 2)) g) (* 102 g g g) (* (- 357) g g g g g) (* 561 g g g g g g g) (* (- (/ 935 2)) g g g g g g g g g) (* 221 g g g g g g g g g g g) (* (- (/ 119 2)) g g g g g g g g g g g g g) (* (/ 17 2) g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 9 2) g g) (* (- 3) g g g g) (* (/ 1 2) g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 14
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 13 2)) g) (* (/ 91 2) g g g) (* (- 91) g g g g g) (* 78 g g g g g g g) (* (- (/ 65 2)) g g g g g g g g g) (* (/ 13 2) g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 25 2) g g) (* (- 25) g g g g) (* (/ 35 2) g g g g g g) (* (- 5) g g g g g g g g) (* (/ 1 2) g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 15
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 9 2)) g) (* 15 g g g) (* (- (/ 27 2)) g g g g g) (* (/ 9 2) g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g))) (* 1 (+ (- 1) (* (/ 49 2) g g) (* (- 98) g g g g) (* 147 g g g g g g) (* (- 105) g g g g g g g g) (* (/ 77 2) g g g g g g g g g g) (* (- 7) g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 16
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (- (/ 5 2)) g) (* (/ 5 2) g g g) (* (- (/ 1 2)) g g g g g))) (* 1 (+ (- 1) (* (/ 81 2) g g) (* (- 270) g g g g) (* 693 g g g g g g) (* (- 891) g g g g g g g g) (* (/ 1287 2) g g g g g g g g g g) (* (- 273) g g g g g g g g g g g g) (* (/ 135 2) g g g g g g g g g g g g g g) (* (- 9) g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 17
(push)
(assert (not (<= (* iD (- (+ (* 0 (* (- (/ 1 2)) g)) (* 1 (+ (/ 21 2) (* (- (/ 385 2)) g g) (* (/ 2079 2) g g g g) (* (- 2574) g g g g g g) (* (/ 7007 2) g g g g g g g g) (* (- (/ 5733 2)) g g g g g g g g g g) (* 1470 g g g g g g g g g g g g) (* (- 476) g g g g g g g g g g g g g g) (* (/ 189 2) g g g g g g g g g g g g g g g g) (* (- (/ 21 2)) g g g g g g g g g g g g g g g g g g) (* (/ 1 2) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 18
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 3 2) g) (* (- (/ 1 2)) g g g))) (* 1 (+ (- 1) (* 50 g g) (* (- (/ 825 2)) g g g g) (* 1320 g g g g g g) (* (- 2145) g g g g g g g g) (* 2002 g g g g g g g g g g) (* (- (/ 2275 2)) g g g g g g g g g g g g) (* 400 g g g g g g g g g g g g g g) (* (- 85) g g g g g g g g g g g g g g g g) (* 10 g g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 19
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 7 2) g) (* (- 7) g g g) (* (/ 7 2) g g g g g) (* (- (/ 1 2)) g g g g g g g))) (* 1 (+ (- 1) (* 32 g g) (* (- 168) g g g g) (* 336 g g g g g g) (* (- 330) g g g g g g g g) (* 176 g g g g g g g g g g) (* (- 52) g g g g g g g g g g g g) (* 8 g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 20
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 11 2) g) (* (- (/ 55 2)) g g g) (* (/ 77 2) g g g g g) (* (- 22) g g g g g g g) (* (/ 11 2) g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g))) (* 1 (+ (- 1) (* 18 g g) (* (- (/ 105 2)) g g g g) (* 56 g g g g g g) (* (- 27) g g g g g g g g) (* 6 g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 21
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 15 2) g) (* (- 70) g g g) (* 189 g g g g g) (* (- 225) g g g g g g g) (* (/ 275 2) g g g g g g g g g) (* (- 45) g g g g g g g g g g g) (* (/ 15 2) g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* 8 g g) (* (- 10) g g g g) (* 4 g g g g g g) (* (- (/ 1 2)) g g g g g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
; centre 1 inside wall 22
(push)
(assert (not (<= (* iD (- (+ (* 0 (+ (* (/ 19 2) g) (* (- (/ 285 2)) g g g) (* 627 g g g g g) (* (- 1254) g g g g g g g) (* (/ 2717 2) g g g g g g g g g) (* (- (/ 1729 2)) g g g g g g g g g g g) (* (/ 665 2) g g g g g g g g g g g g g) (* (- 76) g g g g g g g g g g g g g g g) (* (/ 19 2) g g g g g g g g g g g g g g g g g) (* (- (/ 1 2)) g g g g g g g g g g g g g g g g g g g))) (* 1 (+ (- 1) (* 2 g g) (* (- (/ 1 2)) g g g g)))) cp)) 0)))
(check-sat-using qfnra-nlsat)
(pop)
