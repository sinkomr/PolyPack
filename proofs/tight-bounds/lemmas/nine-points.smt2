; Lemma 4(i) of docs/proofs/tight-bounds.md (Schaer's argument for nine points in a square): the
; arithmetic and the rectangle step.
; Notation: 0 < s <= 1/3 is the side of the squares at one stage, h = sqrt(1/4 - s^2) (h > 0), and
; s1 = 1/2 + s/2 - h is the side at the next stage.
; Claims: (1) h > s; (2) 0 <= s1 <= (11/12) s; (3) 1 - 2h <= s1;
; (4) two points of the rectangle [0, w] x [0, s] with w^2 + s^2 = 1/4, w > 0, neither of them on the
;     side x = w, are at distance < 1/2.
; Each block, separated by (reset), is the negation of one claim. Expected: unsat four times; then a
; sanity block (the definitions are consistent), expected sat.
(set-logic QF_NRA)
(declare-const s Real)
(declare-const h Real)
(assert (and (> s 0.0) (<= s (/ 1.0 3.0)) (> h 0.0) (= (* h h) (- (/ 1.0 4.0) (* s s)))))
(assert (<= h s))
(check-sat)
(reset)
(set-logic QF_NRA)
(declare-const s Real)
(declare-const h Real)
(assert (and (> s 0.0) (<= s (/ 1.0 3.0)) (> h 0.0) (= (* h h) (- (/ 1.0 4.0) (* s s)))))
(define-fun s1 () Real (- (+ 0.5 (/ s 2.0)) h))
(assert (or (< s1 0.0) (> s1 (* (/ 11.0 12.0) s))))
(check-sat)
(reset)
(set-logic QF_NRA)
(declare-const s Real)
(declare-const h Real)
(assert (and (> s 0.0) (<= s (/ 1.0 3.0)) (> h 0.0) (= (* h h) (- (/ 1.0 4.0) (* s s)))))
(define-fun s1 () Real (- (+ 0.5 (/ s 2.0)) h))
(assert (> (- 1.0 (* 2.0 h)) s1))
(check-sat)
(reset)
(set-logic QF_NRA)
(declare-const s Real)
(declare-const w Real)
(declare-const p1 Real)
(declare-const p2 Real)
(declare-const q1 Real)
(declare-const q2 Real)
(assert (and (> s 0.0) (> w 0.0) (= (+ (* w w) (* s s)) (/ 1.0 4.0))))
(assert (and (<= 0.0 p1) (< p1 w) (<= 0.0 p2) (<= p2 s) (<= 0.0 q1) (< q1 w) (<= 0.0 q2) (<= q2 s)))
(assert (>= (+ (* (- p1 q1) (- p1 q1)) (* (- p2 q2) (- p2 q2))) (/ 1.0 4.0)))
(check-sat)
(reset)
(set-logic QF_NRA)
(declare-const s Real)
(declare-const h Real)
(assert (and (= s (/ 1.0 3.0)) (> h 0.0) (= (* h h) (- (/ 1.0 4.0) (* s s)))))
(check-sat)
