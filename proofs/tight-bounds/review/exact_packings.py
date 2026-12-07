#!/usr/bin/env python3
"""Independent review check of the upper bounds of docs/proofs/tight-bounds.md (standard library only).

Usage:  python3 proofs/tight-bounds/review/exact_packings.py

Written without the code in proofs/tight-bounds/check or proofs/tight-bounds/families. For each
instance below the packing is rebuilt from the page's description, as regular N-gons of side 1 in a
regular M-gon of side s centred at the origin with a horizontal bottom edge, and checked exactly in
Q(sqrt d) (d = 2 or 3) with a method different from the prover's:

  * containment: every vertex of every piece satisfies x . u_j <= a for the M outward unit normals
    u_j = e(-90 + 360 j / M) and the apothem a = s / (2 tan(pi/M));
  * disjoint interiors: for each pair whose centres are closer than 2 R_N (otherwise the open
    circumdisks are disjoint), the intersection of the two convex polygons is computed exactly by
    Sutherland-Hodgman clipping and its area must be 0 (two convex bodies have intersecting interiors
    if and only if their intersection has positive area);
  * the side s equals cot(pi/N) D exactly, and the lower-bound arithmetic is redone.

Also the two certificates of Theorems 1 and 2 are read and their poses are converted with the site's
convention (vertex k at theta + pi/2 + 2 pi k / N) to check that they describe the same packings.
"""

import json
import os
import sys
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))


class K:
    """a + b sqrt(d)."""

    __slots__ = ("a", "b", "d")

    def __init__(self, a, b=0, d=2):
        self.a, self.b, self.d = F(a), F(b), d

    def lift(self, o):
        return o if isinstance(o, K) else K(o, 0, self.d)

    def __add__(self, o):
        o = self.lift(o)
        assert o.d == self.d
        return K(self.a + o.a, self.b + o.b, self.d)

    __radd__ = __add__

    def __neg__(self):
        return K(-self.a, -self.b, self.d)

    def __sub__(self, o):
        return self + (-self.lift(o))

    def __rsub__(self, o):
        return self.lift(o) - self

    def __mul__(self, o):
        o = self.lift(o)
        assert o.d == self.d
        return K(self.a * o.a + self.d * self.b * o.b, self.a * o.b + self.b * o.a, self.d)

    __rmul__ = __mul__

    def inv(self):
        n = self.a * self.a - self.d * self.b * self.b
        assert n != 0
        return K(self.a / n, -self.b / n, self.d)

    def __truediv__(self, o):
        return self * self.lift(o).inv()

    def sgn(self):
        # sign of a + b sqrt d, decided on squares
        a, b = self.a, self.b
        if b == 0:
            return (a > 0) - (a < 0)
        if a == 0:
            return (b > 0) - (b < 0)
        if (a > 0) == (b > 0):
            return 1 if a > 0 else -1
        A, B = a * a, self.d * b * b
        if A == B:
            return 0
        return (1 if a > 0 else -1) if A > B else (1 if b > 0 else -1)

    def __eq__(self, o):
        return (self - o).sgn() == 0

    def __lt__(self, o):
        return (self - o).sgn() < 0

    def __le__(self, o):
        return (self - o).sgn() <= 0

    def __gt__(self, o):
        return (self - o).sgn() > 0

    def __ge__(self, o):
        return (self - o).sgn() >= 0

    def __float__(self):
        return float(self.a) + float(self.b) * self.d ** 0.5

    def __repr__(self):
        return f"{self.a} + {self.b}*sqrt{self.d}"


def e(deg, d):
    """(cos, sin) of an angle in degrees, exactly; multiples of 45 (d=2) or 30 (d=3)."""
    deg %= 360
    one, zero, h = K(1, 0, d), K(0, 0, d), K(0, F(1, 2), d)
    if deg % 90 == 0:
        return {0: (one, zero), 90: (zero, one), 180: (-one, zero), 270: (zero, -one)}[deg]
    if d == 2 and deg % 45 == 0:
        q = {45: (1, 1), 135: (-1, 1), 225: (-1, -1), 315: (1, -1)}[deg]
        return (h * q[0], h * q[1])
    if d == 3 and deg % 30 == 0:
        half = K(F(1, 2), 0, d)
        t = {30: (h, half), 60: (half, h), 120: (-half, h), 150: (-h, half), 210: (-h, -half),
             240: (-half, -h), 300: (half, -h), 330: (h, -half)}
        return t[deg]
    raise ValueError(f"e({deg}) not exact in Q(sqrt {d})")


# tan and cot of pi/n, derived by hand (half-angle formula): tan(pi/8) = sqrt2 - 1,
# tan(pi/12) = 2 - sqrt3, tan(pi/6) = 1/sqrt3, tan(pi/3) = sqrt3, tan(pi/4) = 1.
def tan_pi(n, d):
    if n == 4:
        return K(1, 0, d)
    if n == 8 and d == 2:
        return K(-1, 1, d)
    if n == 3 and d == 3:
        return K(0, 1, d)
    if n == 6 and d == 3:
        return K(0, F(1, 3), d)
    if n == 12 and d == 3:
        return K(2, -1, d)
    raise ValueError((n, d))


def polygon(centre, n, normal0_deg, d):
    """Regular n-gon of side 1, centre `centre`, one outward face normal at normal0_deg; vertices
    counter-clockwise. A vertex lies between faces with normals phi and phi + 360/n, at
    r (e(phi) + tan(pi/n) e(phi + 90)) from the centre, where r = cot(pi/n)/2."""
    r = tan_pi(n, d).inv() * F(1, 2)
    t = tan_pi(n, d)
    vs = []
    for k in range(n):
        phi = normal0_deg + 360 * k // n
        cx, cy = e(phi, d)
        px, py = e(phi + 90, d)
        vs.append((centre[0] + r * (cx + t * px), centre[1] + r * (cy + t * py)))
    # side length check: |v1 - v0| = 1
    dx, dy = vs[1][0] - vs[0][0], vs[1][1] - vs[0][1]
    assert dx * dx + dy * dy == K(1, 0, d), "side is not 1"
    return vs


def cross(o, a, b):
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def clip(subject, clipper):
    """Sutherland-Hodgman: subject polygon clipped by the convex counter-clockwise polygon clipper."""
    out = subject
    m = len(clipper)
    for i in range(m):
        a, b = clipper[i], clipper[(i + 1) % m]
        inp, out = out, []
        if not inp:
            break
        for j in range(len(inp)):
            p, q = inp[j], inp[(j + 1) % len(inp)]
            sp, sq = cross(a, b, p), cross(a, b, q)
            if sp.sgn() >= 0:
                out.append(p)
            if (sp.sgn() > 0 and sq.sgn() < 0) or (sp.sgn() < 0 and sq.sgn() > 0):
                t = sp / (sp - sq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def area2(poly):
    s = K(0, 0, poly[0][0].d) if poly else None
    if not poly:
        return None
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        s = s + p[0] * q[1] - p[1] * q[0]
    return s


def check_packing(name, N, M, s, centres, normals, d, expect_side=None):
    """centres: piece centres; normals: an outward face normal (degrees) of each piece."""
    pieces = [polygon(c, N, nd, d) for c, nd in zip(centres, normals)]
    a = s / (2 * tan_pi(M, d))
    us = [e(-90 + 360 * j // M, d) for j in range(M)]
    wall = 0
    for i, P in enumerate(pieces):
        for ux, uy in us:
            for v in P:
                val = v[0] * ux + v[1] * uy
                if val > a:
                    return f"{name}: FAIL piece {i} outside the container"
                if val == a:
                    wall += 1
    # 2 R_N squared = 1 / sin^2(pi/N) = 1 + cot^2
    ct = tan_pi(N, d).inv()
    lim = 1 + ct * ct
    touch = near = 0
    for i in range(len(pieces)):
        for j in range(i + 1, len(pieces)):
            dx, dy = centres[i][0] - centres[j][0], centres[i][1] - centres[j][1]
            if dx * dx + dy * dy >= lim:
                continue
            near += 1
            inter = clip(pieces[i], pieces[j])
            if len(inter) >= 3:
                ar = area2(inter)
                if ar.sgn() != 0:
                    return f"{name}: FAIL pieces {i}, {j} overlap (2*area {float(ar):.3g})"
                touch += 1
            elif inter:
                touch += 1
    msg = f"{name}: OK N={N} M={M} P={len(pieces)} s={s} (~{float(s):.15f}); near pairs {near}, touching {touch}, wall vertex contacts {wall}"
    if expect_side is not None:
        assert s == expect_side
    return msg


def disk_configs():
    """The disk configurations of the page, rebuilt here: (name, M, d, D, centres, contact-normal function)."""
    out = []
    # sq_2, sq_5 in Q(sqrt2)
    d = 2
    a = K(0, F(1, 4), d)
    out.append(("sq_2", 4, d, K(1, F(1, 2), d), [(-a, -a), (a, a)]))
    b = K(0, F(1, 2), d)
    z = K(0, 0, d)
    out.append(("sq_5", 4, d, K(1, 1, d), [(z, z), (b, b), (-b, b), (-b, -b), (b, -b)]))
    for k in (2, 3, 4):
        h = F(1 - k, 2)
        out.append((f"grid_{k}", 4, 2, K(k, 0, 2), [(K(h + i, 0, 2), K(h + j, 0, 2)) for i in range(k) for j in range(k)]))
    d = 3
    # T_k: triangle of side k - 1 + sqrt3, lattice of spacing 1; inner triangle vertices
    for k in range(2, 9):
        s = K(k - 1, 1, d)
        apo = s / (2 * tan_pi(3, d))  # = s / (2 sqrt3)
        # inner triangle (apothem apo - 1/2) has bottom-left vertex at (-(k-1)/2, -(apo - 1/2))
        y0 = -(apo - F(1, 2))
        cs = []
        for row in range(k):
            y = y0 + K(0, F(1, 2), d) * row
            for i in range(k - row):
                x = K(F(-(k - 1), 2) + F(row, 2) + i, 0, d)
                cs.append((x, y))
        out.append((f"T_{k}", 3, d, s, cs))
    for k in range(1, 5):
        cs = []
        for p in range(-k, k + 1):
            for q in range(-k, k + 1):
                if abs(p + q) <= k:
                    cs.append((K(p + F(q, 2), 0, d), K(0, F(q, 2), d)))
        out.append((f"H_{k}", 6, d, K(k, F(1, 3), d), cs))
    s = K(0, 2, d)
    # tri_4: apothem 1, inner triangle circumradius 1: vertices at 90, 210, 330 degrees
    cs = [e(90, d), e(210, d), e(330, d), (K(0, 0, d), K(0, 0, d))]
    out.append(("tri_4", 3, d, s, cs))
    out.append(("hex_2", 6, d, K(F(1, 2), F(1, 3), d), [(K(F(1, 2), 0, d), K(0, 0, d)), (K(F(-1, 2), 0, d), K(0, 0, d))]))
    t = K(0, F(1, 3), d)
    out.append(("hex_3", 6, d, K(0, F(2, 3), d), [(t * e(g, d)[0], t * e(g, d)[1]) for g in (0, 120, 240)]))
    for k, nm in ((2, "T_2 - 1"), (3, "T_3 - 1"), (4, "T_4 - 1")):
        base = [c for c in out if c[0] == f"T_{k}"][0]
        out.append((nm, 3, d, base[3], base[4][1:]))
    return out


def disk_ok(name, M, d, D, cs):
    a = D / (2 * tan_pi(M, d))
    for c in cs:
        for j in range(M):
            ux, uy = e(-90 + 360 * j // M, d)
            assert c[0] * ux + c[1] * uy <= a - F(1, 2), (name, "wall")
    for i in range(len(cs)):
        for j in range(i + 1, len(cs)):
            dx, dy = cs[i][0] - cs[j][0], cs[i][1] - cs[j][1]
            assert dx * dx + dy * dy >= 1, (name, "overlap")


def main():
    ok = True
    # 1. the certificates of Theorems 1 and 2, read with the site's pose convention
    cdir = os.path.join(HERE, "..", "certificates")
    for fn, D, sval in (("8-4-2.json", K(1, F(1, 2)), K(2, F(3, 2))), ("8-4-5.json", K(1, 1), K(3, 2))):
        c = json.load(open(os.path.join(cdir, fn)))
        assert c["problem"]["N"] == 8 and c["problem"]["M"] == 4 and c["container"]["phi_over_pi"] == "0"
        assert c["container"]["cx"] == ["0", "0"] and c["container"]["cy"] == ["0", "0"]
        s = K(*c["size"])
        assert s == sval
        cs, nm = [], []
        for p in c["pieces"]:
            th = F(p["theta_over_pi"]) * 180  # degrees
            # site: vertices at theta + 90 + 360k/N, so face normals at theta + 90 + 180/N + 360k/N
            n0 = th + 90 + F(180, 8)
            assert n0.denominator == 1
            cs.append((K(*p["x"]), K(*p["y"])))
            nm.append(int(n0))
        msg = check_packing(f"certificate {fn}", 8, 4, s, cs, nm, 2)
        print(msg)
        ok &= "OK" in msg
        # lower bound arithmetic: cot(pi/8) * D = s, and D = 1 + t with t = sqrt2/2 (P=2) or sqrt2 (P=5)
        assert tan_pi(8, 2).inv() * D == s
        print(f"  cot(pi/8) * ({D}) = {s}: OK")
    # 2. the families, for the N whose N-gons are exact in Q(sqrt2) or Q(sqrt3)
    for name, M, d, D, cs in disk_configs():
        disk_ok(name, M, d, D, cs)
        Ns = []
        if name in ("sq_2", "sq_5"):
            Ns = [8]
        elif name.startswith("grid"):
            Ns = [8]  # 12 | N handled below in Q(sqrt3)
        elif name in ("tri_4", "hex_3"):
            Ns = [6, 12]
        else:
            Ns = [12]
        for N in Ns:
            # orientation: all face normals at multiples of 360/N starting from 0 (N=8: 0,45,...),
            # (N=12: 0,30,...), and for N=6 at 30 + 60 k
            n0 = 30 if N == 6 else 0
            kN = tan_pi(N, d).inv()  # cot(pi/N)
            centres = [(kN * x, kN * y) for x, y in cs]
            msg = check_packing(f"{name} with N={N}", N, M, kN * D, centres, [n0] * len(cs), d)
            print(msg)
            ok &= "OK" in msg
        if name.startswith("grid"):
            k = int(name.split("_")[1])
            h = F(1 - k, 2)
            cs3 = [(K(h + i, 0, 3), K(h + j, 0, 3)) for i in range(k) for j in range(k)]
            kN = tan_pi(12, 3).inv()
            msg = check_packing(f"{name} with N=12", 12, 4, kN * k, [(kN * x, kN * y) for x, y in cs3], [0] * len(cs3), 3)
            print(msg)
            ok &= "OK" in msg
    # 3. a negative test: the side lowered by 1e-9 must fail
    d = 3
    kN = tan_pi(12, 3).inv()
    name, M, _, D, cs = [c for c in disk_configs() if c[0] == "T_3"][0]
    msg = check_packing("T_3 with N=12, side - 1e-9", 12, 3, kN * D - F(1, 10**9), [(kN * x, kN * y) for x, y in cs], [0] * len(cs), 3)
    print(msg, "(expected FAIL)")
    ok &= "FAIL" in msg
    # moving piece 1 by 1e-9 towards its touching neighbour, piece 0, must fail
    moved = [(kN * x, kN * y) for x, y in cs]
    moved[1] = (moved[1][0] - F(1, 10**9), moved[1][1])
    msg = check_packing("T_3 with N=12, piece 1 moved 1e-9 towards piece 0", 12, 3, kN * D, moved, [0] * len(cs), 3)
    print(msg, "(expected FAIL)")
    ok &= "FAIL" in msg
    print("ALL OK" if ok else "SOME CHECK FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
