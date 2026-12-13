"""Write SMT-LIB files that check Lemma 7 of docs/proofs/two-pieces-4-5.md
for the closed forms of its Section 6, with z3's nonlinear real arithmetic.

This is a third check of Lemma 7 for two squares in a pentagon, by a
different method (a decision procedure for real algebra) and from the page's
formulas (not from the checkers' code). Each file asserts the negation,
T_XY(delta) < 0 for some delta in [0, 36 deg], and must be `unsat`.

Encoding (polynomial; no trigonometric functions and no division):
  r5 = sqrt 5 > 0, c36 = (1 + r5)/4, s36 = sin 36 deg > 0 with s36^2 = 1 - c36^2;
  c72 = 2 c36^2 - 1 = sin 18, s72 = 2 s36 c36 = cos 18, c54 = s36, s54 = c36;
  (c, s) = (cos delta, sin delta): c^2 + s^2 = 1, s >= 0, c >= c36;
  gamma2 = delta, gamma1 = delta - 36 deg by the addition formulas.
The page's formulas, multiplied by the positive constant D = 4 s36 s72 c36:
  D G_e(g) = D + 4 s36 c36 (s36^2 - sin^2 g)
  D G_-(g) = 2 s36 s72 c36 (cos(54+g) + sin(54+g)) + 2 s36 c36 (sin(36-g)(c18+s18) + sin(36+g))
  D G_+(g) = D G_-(-g)
  D s* R_5 (cos gamma2 + cos gamma1) = 2 (4 c36 + s36) c72 (cos gamma2 + cos gamma1),
using s* = (4 + tan 36) tan 18 = (4 c36 + s36) c72 / (c36 s72) and R_5 = 1/(2 s36).

Run from the repository root:
  python3 proofs/two-pieces/smt/make_smt_452.py
  for f in proofs/two-pieces/smt/*.smt2; do echo "$(z3 -T:600 $f) $f"; done
The nine lemma files must print `unsat`, the two control files `sat`.
"""

from pathlib import Path

HERE = Path(__file__).resolve().parent

HEAD = """; Lemma 7 of docs/proofs/two-pieces-4-5.md for the pair (X, Y) = ({X}, {Y}):
; T_XY(delta) >= 0 for 0 <= delta <= 36 deg. The negation must be unsat.
(set-logic QF_NRA)
(declare-const r5 Real)
(declare-const s36 Real)
(declare-const c Real)
(declare-const s Real)
(assert (= (* r5 r5) 5.0))
(assert (> r5 0.0))
(define-fun c36 () Real (/ (+ 1.0 r5) 4.0))
(assert (= (* s36 s36) (- 1.0 (* c36 c36))))
(assert (> s36 0.0))
(define-fun c72 () Real (- (* 2.0 c36 c36) 1.0))
(define-fun s72 () Real (* 2.0 s36 c36))
(define-fun c18 () Real s72)
(define-fun s18 () Real c72)
(define-fun c54 () Real s36)
(define-fun s54 () Real c36)
(define-fun D () Real (* 4.0 s36 s72 c36))
; delta in [0, 36 deg]
(assert (= (+ (* c c) (* s s)) 1.0))
(assert (>= s 0.0))
(assert (>= c c36))
; gamma2 = delta, gamma1 = delta - 36 deg
(define-fun cg2 () Real c)
(define-fun sg2 () Real s)
(define-fun cg1 () Real (+ (* c c36) (* s s36)))
(define-fun sg1 () Real (- (* s c36) (* c s36)))
(define-fun DGe ((cg Real) (sg Real)) Real
  (+ D (* 4.0 s36 c36 (- (* s36 s36) (* sg sg)))))
(define-fun DGm ((cg Real) (sg Real)) Real
  (+ (* 2.0 s36 s72 c36 (+ (- (* c54 cg) (* s54 sg)) (+ (* s54 cg) (* c54 sg))))
     (* 2.0 s36 c36 (+ (* (- (* s36 cg) (* c36 sg)) (+ c18 s18)) (+ (* s36 cg) (* c36 sg))))))
(define-fun DGp ((cg Real) (sg Real)) Real (DGm cg (- sg)))
(define-fun DW () Real (* 2.0 (+ (* 4.0 c36) s36) c72 (+ cg2 cg1)))
{GOAL}
(check-sat-using (then simplify purify-arith qfnra-nlsat))
"""

NAMES = {"e": "DGe", "+": "DGp", "-": "DGm"}
TAG = {"e": "e", "+": "p", "-": "m"}


GOAL = "(assert (< (+ ({FX} cg2 sg2) ({FY} cg1 sg1)) DW))"


def main():
    for old in HERE.glob("*.smt2"):
        old.unlink()
    for X in "e+-":
        for Y in "e+-":
            goal = GOAL.format(FX=NAMES[X], FY=NAMES[Y])
            text = HEAD.format(X=X, Y=Y, GOAL=goal)
            (HERE / f"lemma7-4-5-{TAG[X]}{TAG[Y]}.smt2").write_text(text)
    # two controls that must be `sat`, so that the unsat answers are not
    # vacuous: the constraints without the goal, and the tight pair (e, e)
    # with s* raised by a relative 10^-6
    base = HEAD.format(X="-", Y="-", GOAL="(assert true)")
    (HERE / "control-constraints-sat.smt2").write_text(base.replace(
        "; T_XY(delta) >= 0", "; CONTROL (must be sat): the constraints alone; T_XY(delta) >= 0"))
    plus = HEAD.format(X="e", Y="e", GOAL=GOAL.format(FX="DGe", FY="DGe")).replace(
        "(define-fun DW () Real (* 2.0 ", "(define-fun DW () Real (* 2.000002 ")
    (HERE / "control-ee-raised-sat.smt2").write_text(plus.replace(
        "; T_XY(delta) >= 0", "; CONTROL (must be sat): s* raised by a relative 1e-6; T_XY(delta) >= 0"))
    print("wrote 9 files and 2 controls to", HERE.name)


if __name__ == "__main__":
    main()
