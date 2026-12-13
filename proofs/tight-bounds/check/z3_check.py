#!/usr/bin/env python3
"""Second, independent checker for packing certificates: SMT-LIB problems decided by z3.

Usage:  python3 proofs/tight-bounds/check/z3_check.py [--keep DIR] CERT.json [CERT.json ...]
        python3 proofs/tight-bounds/check/z3_check.py --selftest CERT.json ...   (negative tests)

One SMT-LIB file per check, in a temporary directory, or in DIR with --keep (then each file can be
re-run alone with `z3 FILE`; its first comment lines say what it checks and the answer expected). At
most four z3 processes run at a time. Standard library only.

Independence from check.ts. That checker computes the vertices with the identity
R_n e(a) = (r_n + i/2) e(a - pi/n) and closed forms of cot(pi/n) that it takes as given, and tests a
separating axis. This one assumes neither, and tests a different property. It works in two stages.

Stage 1, the trigonometry (files "defs-*"). Real unknowns are introduced for

    r = sqrt d:        r > 0, r^2 = d               (d = 2 or 3, the certificate's field)
    C = cos b, S = sin b for the base angle b = pi/8 (d = 2) or pi/12 (d = 3):
                       C^2 + S^2 = 1,  2 C S = sin 2b (= r/2 for d = 2, 1/2 for d = 3),  C > S > 0
    RP, RC:            2 sin(pi/N) RP = 1,  2 sin(pi/M) RC = size   (the circumradii of PROMPT.md s. 2)

These determine C and S uniquely: 2b is the only angle in (0, pi/2) whose sine is sin 2b, and C > S > 0
puts b in (0, pi/4). Cosines and sines of multiples of b are written with the angle addition formula
from C, S and the exact values at multiples of 2b (multiples of pi/4, or of pi/6). The script then
guesses, from floating-point values, elements of Q(sqrt d) for the products the vertices need
(RP C, RP S, RP, RC, ...), and z3 proves each guess from the definitions (unsat of its negation). A
wrong guess makes a check fail; it cannot make one pass. The bound cot(pi/N) D = size is also proved
here, as sin(pi/N) size = cos(pi/N) D.

Stage 2, the geometry (files "geom-*"). With the proved values substituted, every vertex is an
explicit polynomial in r, and z3 is asked to find

  * a piece vertex strictly outside an edge line of the container (one file per piece and edge), or
    a disk centre less than 1/2 inside an edge line, or a point outside a circular container;
  * for each pair of pieces, a point strictly inside both (strictly left of every directed edge of
    both counter-clockwise boundaries), or, for disks, centres closer than 1.

Every answer must be unsat. Two further files, one per stage, hold the definitions alone and must be
sat, so that no unsat answer is vacuous.
"""

import json
import math
import os
import subprocess
import sys
import tempfile
from fractions import Fraction


def num(q):
    """SMT-LIB term of a rational."""
    q = Fraction(q)
    n, d = q.numerator, q.denominator
    t = f"{abs(n)}.0" if d == 1 else f"(/ {abs(n)}.0 {d}.0)"
    return f"(- {t})" if n < 0 else t


def qd(ab, r):
    """SMT-LIB term of a + b sqrt d, given (a, b) as Fractions and the name r of sqrt d."""
    a, b = Fraction(ab[0]), Fraction(ab[1])
    if b == 0:
        return num(a)
    if a == 0:
        return f"(* {num(b)} {r})"
    return f"(+ {num(a)} (* {num(b)} {r}))"


def guess(v, d, max_den=96, max_b=64):
    """An element a + b sqrt d (a, b rational with a common denominator q <= max_den) within 1e-11
    of the float v, or None. Only a guess: z3 proves or refutes it."""
    sd = math.sqrt(d)
    for q in range(1, max_den + 1):
        for s in range(-max_b * q, max_b * q + 1):
            a = v - s * sd / q
            p = round(a * q)
            if abs(a * q - p) < 1e-9 and abs(p / q + s * sd / q - v) < 1e-11:
                return Fraction(p, q), Fraction(s, q)
    return None


class Angles:
    """Cosine and sine of integer multiples of the base angle b: as SMT-LIB terms in C, S, r, and as floats."""

    def __init__(self, d):
        self.d = d
        self.steps = 8 if d == 2 else 12  # b = pi/steps

    def even(self, m, r):
        """Exact cos and sin of m * 2b (2b = pi/4 or pi/6) as terms in r."""
        h = f"(/ {r} 2.0)"
        if self.d == 2:
            t = {0: ("1.0", "0.0"), 1: (h, h), 2: ("0.0", "1.0"), 3: (f"(- {h})", h),
                 4: ("(- 1.0)", "0.0"), 5: (f"(- {h})", f"(- {h})"), 6: ("0.0", "(- 1.0)"), 7: (h, f"(- {h})")}
            return t[m % 8]
        t = {0: ("1.0", "0.0"), 1: (h, "0.5"), 2: ("0.5", h), 3: ("0.0", "1.0"), 4: ("(- 0.5)", h),
             5: (f"(- {h})", "0.5"), 6: ("(- 1.0)", "0.0"), 7: (f"(- {h})", "(- 0.5)"),
             8: ("(- 0.5)", f"(- {h})"), 9: ("0.0", "(- 1.0)"), 10: ("0.5", f"(- {h})"), 11: (h, "(- 0.5)")}
        return t[m % 12]

    def index(self, q):
        """The integer a with q pi = a b, for a rational q."""
        a = Fraction(q) * self.steps
        if a.denominator != 1:
            raise ValueError(f"angle {q} pi is not a multiple of pi/{self.steps}")
        return a.numerator % (2 * self.steps)

    def term(self, a, r):
        """cos(a b), sin(a b) as terms in C, S, r (angle addition for odd a)."""
        if a % 2 == 0:
            return self.even(a // 2, r)
        c, s = self.even((a - 1) // 2, r)
        return f"(- (* {c} C) (* {s} S))", f"(+ (* {s} C) (* {c} S))"


def build(cert):
    N, M, P = cert["problem"]["N"], cert["problem"]["M"], cert["problem"]["P"]
    d = cert["field"]["sqrt"]
    if d not in (2, 3):
        raise ValueError("only Q(sqrt 2) and Q(sqrt 3)")
    A = Angles(d)
    r = "r"
    b = math.pi / A.steps
    F = lambda x: (Fraction(x[0]), Fraction(x[1]))  # noqa: E731
    fl = lambda ab: float(ab[0]) + float(ab[1]) * math.sqrt(d)  # noqa: E731
    size = F(cert["size"])
    cx, cy = F(cert["container"]["cx"]), F(cert["container"]["cy"])

    base = [f"(declare-const {r} Real)", f"(assert (> {r} 0.0))", f"(assert (= (* {r} {r}) {d}.0))",
            "(declare-const size Real)", f"(assert (= size {qd(size, r)}))"]
    defs = base + ["(declare-const C Real)", "(declare-const S Real)", "(assert (> C S))", "(assert (> S 0.0))",
                   "(assert (= (+ (* C C) (* S S)) 1.0))", f"(assert (= (* 2.0 C S) {'(/ r 2.0)' if d == 2 else '0.5'}))"]
    if N > 0:
        defs += ["(declare-const RP Real)", f"(assert (= (* 2.0 {A.term(A.index(Fraction(1, N)), r)[1]} RP) 1.0))"]
    if M > 0:
        defs += ["(declare-const RC Real)", f"(assert (= (* 2.0 {A.term(A.index(Fraction(1, M)), r)[1]} RC) size))"]
    RPf = 1 / (2 * math.sin(math.pi / N)) if N > 0 else None
    RCf = 1 / (2 * math.sin(math.pi / M)) if M > 0 else None  # for size 1

    lemmas = []  # (label, smt term of the unknown product, (a, b) value)
    values = {}

    def mulq(p, q):
        return (p[0] * q[0] + d * p[1] * q[1], p[0] * q[1] + p[1] * q[0])

    def prove(name, smt, val_float, per_size=False):
        """Guess the value g of an SMT product in Q(sqrt d) and record the lemma that z3 must prove:
        smt = g, or smt = size * g when per_size (the container's circumradius scales with its size)."""
        if name in values:
            return values[name]
        g = guess(val_float, d)
        if g is None:
            raise ValueError(f"{name} = {val_float!r} is not recognised in Q(sqrt {d})")
        rhs = f"(* size {qd(g, r)})" if per_size else qd(g, r)
        shown = f"size * ({qd(g, 'sqrt' + str(d))})" if per_size else qd(g, "sqrt" + str(d))
        lemmas.append((f"lemma {name} = {shown}", f"(assert (not (= {smt} {rhs})))"))
        values[name] = mulq(size, g) if per_size else g
        return values[name]

    def radial(Rname, Rf, a, per_size=False):
        """(Rname * cos(a b), Rname * sin(a b)) as proved elements of Q(sqrt d); with per_size, Rf is
        the value for size 1."""
        ct, st = A.term(a, r)
        pc = prove(f"{Rname}*cos({a}b)", f"(* {Rname} {ct})", Rf * math.cos(a * b), per_size)
        ps = prove(f"{Rname}*sin({a}b)", f"(* {Rname} {st})", Rf * math.sin(a * b), per_size)
        return pc, ps

    def addq(p, q):
        return (p[0] + q[0], p[1] + q[1])

    # container vertices: (cx, cy) + RC e(phi - pi/2 + pi/M + 2 pi k/M)
    cont = []
    if M > 0:
        phi = Fraction(cert["container"]["phi_over_pi"])
        for k in range(M):
            a = A.index(phi - Fraction(1, 2) + Fraction(1, M) + Fraction(2 * k, M))
            pc, ps = radial("RC", RCf, a, per_size=True)
            cont.append((addq(cx, pc), addq(cy, ps)))
    centres = [(F(p["x"]), F(p["y"])) for p in cert["pieces"]]
    polys = []
    if N > 0:
        for (x, y), p in zip(centres, cert["pieces"]):
            th = Fraction(p["theta_over_pi"])
            vs = []
            for k in range(N):
                a = A.index(th + Fraction(1, 2) + Fraction(2 * k, N))
                pc, ps = radial("RP", RPf, a)
                vs.append((addq(x, pc), addq(y, ps)))
            polys.append(vs)

    files = [("defs-0", "stage 1 definitions are consistent", defs, "sat")]
    for i, (label, line) in enumerate(lemmas):
        files.append((f"defs-{i + 1}", label, defs + [line], "unsat"))
    if "bound" in cert:
        n = cert["bound"]["cot_n"]
        ct, st = A.term(A.index(Fraction(1, n)), r)
        D = qd(F(cert["bound"]["disk"]), r)
        files.append((f"defs-{len(lemmas) + 1}", f"bound: size = cot(pi/{n}) * D, i.e. sin(pi/{n}) size = cos(pi/{n}) D",
                      defs + [f"(assert (not (= (* {st} size) (* {ct} {D}))))"], "unsat"))

    T = lambda p: (qd(p[0], r), qd(p[1], r))  # noqa: E731

    def cross(a, b2, p):
        """(b2 - a) x (p - a), with a, b2, p pairs of SMT terms."""
        return f"(- (* (- {b2[0]} {a[0]}) (- {p[1]} {a[1]})) (* (- {b2[1]} {a[1]}) (- {p[0]} {a[0]})))"

    geo = [("geom-0", "stage 2 definitions are consistent", base, "sat")]
    contT = [T(v) for v in cont]
    if M > 0:
        for i in range(P):
            for k in range(M):
                a, b2 = contT[k], contT[(k + 1) % M]
                if N > 0:
                    viol = [f"(< {cross(a, b2, T(v))} 0.0)" for v in polys[i]]
                else:
                    c = T(centres[i])
                    cr = cross(a, b2, c)
                    e2 = f"(+ (* (- {b2[0]} {a[0]}) (- {b2[0]} {a[0]})) (* (- {b2[1]} {a[1]}) (- {b2[1]} {a[1]})))"
                    viol = [f"(< {cr} 0.0)", f"(< (* 4.0 {cr} {cr}) {e2})"]
                geo.append((f"geom-{len(geo)}", f"piece {i} lies inside edge {k} of the container",
                            base + [f"(assert (or {' '.join(viol)}))"], "unsat"))
    else:
        c0 = T((cx, cy))
        for i in range(P):
            pts = polys[i] if N > 0 else [centres[i]]
            lim = "(* 0.25 size size)" if N > 0 else "(* 0.25 (- size 1.0) (- size 1.0))"
            viol = [f"(> (+ (* (- {v[0]} {c0[0]}) (- {v[0]} {c0[0]})) (* (- {v[1]} {c0[1]}) (- {v[1]} {c0[1]}))) {lim})"
                    for v in map(T, pts)]
            if N == 0:
                viol.append("(< size 1.0)")
            geo.append((f"geom-{len(geo)}", f"piece {i} lies inside the circle", base + [f"(assert (or {' '.join(viol)}))"], "unsat"))
    for i in range(P):
        for j in range(i + 1, P):
            if N == 0:
                (xi, yi), (xj, yj) = T(centres[i]), T(centres[j])
                geo.append((f"geom-{len(geo)}", f"disks {i}, {j} have centres at distance >= 1",
                            base + [f"(assert (< (+ (* (- {xi} {xj}) (- {xi} {xj})) (* (- {yi} {yj}) (- {yi} {yj}))) 1.0))"], "unsat"))
                continue
            lines = ["(declare-const px Real)", "(declare-const py Real)"]
            for vs in (polys[i], polys[j]):
                vt = [T(v) for v in vs]
                for k in range(N):
                    lines.append(f"(assert (> {cross(vt[k], vt[(k + 1) % N], ('px', 'py'))} 0.0))")
            geo.append((f"geom-{len(geo)}", f"pieces {i}, {j}: no point lies strictly inside both", base + lines, "unsat"))
    return files + geo


def run(path, keep=None, jobs=4):
    with open(path) as f:
        cert = json.load(f)
    try:
        checks = build(cert)
    except ValueError as e:
        print(f"{path}: FAIL ({e})")
        return False
    stem = os.path.splitext(os.path.basename(path))[0]
    outdir = keep or tempfile.mkdtemp(prefix="z3check-")
    os.makedirs(outdir, exist_ok=True)
    paths = []
    for tag, label, lines, want in checks:
        fn = os.path.join(outdir, f"{stem}-{tag}.smt2")
        with open(fn, "w") as f:
            f.write(f"; {stem}: {label}\n; expected: {want}\n(set-logic QF_NRA)\n" + "\n".join(lines + ["(check-sat)"]) + "\n")
        paths.append(fn)
    results = [None] * len(paths)
    running = {}
    nxt = 0
    while nxt < len(paths) or running:
        while nxt < len(paths) and len(running) < jobs:
            running[nxt] = subprocess.Popen(["z3", "-T:1200", paths[nxt]], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            nxt += 1
        done = [i for i, p in running.items() if p.poll() is not None]
        if not done:
            import time

            time.sleep(0.02)
            continue
        for i in done:
            out, err = running.pop(i).communicate()
            results[i] = out.strip() or err.strip() or "(no answer)"
    ok = all(res == want for res, (_, _, _, want) in zip(results, checks))
    print(f"{path}: {len(checks)} checks")
    for res, (tag, label, _, want) in zip(results, checks):
        print(f"  {res:6s} {tag:8s} {label}{'' if res == want else '   <-- expected ' + want}")
    print(f"  {'PASS' if ok else 'FAIL'}")
    if not keep:
        for fn in paths:
            os.unlink(fn)
        os.rmdir(outdir)
    return ok


def selftest(path):
    """The certificate must pass, and fail after each perturbation (size lowered by 1e-9; piece 0 moved
    1e-9 towards piece 1; the bound's D raised by 1e-9)."""
    with open(path) as f:
        cert = json.load(f)
    eps = Fraction(1, 10**9)
    tmp = tempfile.mkdtemp(prefix="z3self-")
    cases = [("as given", cert, True)]
    c1 = json.loads(json.dumps(cert))
    c1["size"][0] = str(Fraction(c1["size"][0]) - eps)
    cases.append(("size - 1e-9", c1, False))
    if len(cert["pieces"]) >= 2:
        c2 = json.loads(json.dumps(cert))
        fl = lambda x: float(Fraction(x[0])) + float(Fraction(x[1])) * math.sqrt(cert["field"]["sqrt"])  # noqa: E731
        for ax in ("x", "y"):
            v0, v1 = fl(cert["pieces"][0][ax]), fl(cert["pieces"][1][ax])
            if v1 != v0:
                c2["pieces"][0][ax][0] = str(Fraction(c2["pieces"][0][ax][0]) + (eps if v1 > v0 else -eps))
        cases.append(("piece 0 moved 1e-9 towards piece 1", c2, False))
    if "bound" in cert:
        c3 = json.loads(json.dumps(cert))
        c3["bound"]["disk"][0] = str(Fraction(c3["bound"]["disk"][0]) + eps)
        cases.append(("bound D + 1e-9", c3, False))
    ok = True
    for label, c, want in cases:
        fn = os.path.join(tmp, "cert.json")
        with open(fn, "w") as f:
            json.dump(c, f)
        import contextlib
        import io

        with contextlib.redirect_stdout(io.StringIO()):
            got = run(fn)
        good = got == want
        ok &= good
        print(f"  {'ok  ' if good else 'BAD '} {label}: {'pass' if got else 'fail'} (expected {'pass' if want else 'fail'})")
        os.unlink(fn)
    os.rmdir(tmp)
    return ok


def main():
    args = sys.argv[1:]
    if args and args[0] == "--selftest":
        ok = True
        for p in args[1:]:
            print(p)
            ok = selftest(p) and ok
        print("selftest: all as expected" if ok else "selftest: UNEXPECTED RESULT")
        sys.exit(0 if ok else 1)
    keep = None
    if "--keep" in args:
        i = args.index("--keep")
        keep = args[i + 1]
        del args[i : i + 2]
    ok = True
    for p in args:
        ok = run(p, keep) and ok
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
