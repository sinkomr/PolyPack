#!/usr/bin/env python3
"""Exact checks of the disk configurations behind Theorems 3 and 6 of docs/proofs/tight-bounds.md.

Usage:  python3 proofs/tight-bounds/families/families.py [--check-instances FILE] [--instances OUT.json]
                                                      [--poses OUT.json] [--certificates OUT.json]

For every configuration listed in FAMILIES (disks of diameter 1 in a regular M-gon of side D, centred
at the origin, horizontal bottom edge, as in PROMPT.md section 2), with all coordinates in Q(sqrt d),
this script checks exactly (Fractions):

  1. every disk lies in the closed container: the centre is at distance >= 1/2 inside every edge line;
     distance exactly 1/2 is a wall contact, recorded with the edge's outward normal angle;
  2. every two centres are at distance >= 1; distance exactly 1 is a contact, and the direction from
     one centre to the other is identified exactly as e(psi), psi a multiple of 30 or 45 degrees;
  3. the side D is the claimed closed form;

and then, for each N from 3 to 100, the conditions of Lemma 6:

  (a) for every disk, its contact directions and wall normals are congruent modulo 360/N degrees
      (exact rational arithmetic on the angles);
  (b) non-touching pairs are at distance >= sec(pi/N), i.e. m^2 cos^2(pi/N) >= 1;
  (c) a disk that does not touch an edge line is at distance >= sec(pi/N)/2 from it;

(b) and (c) with rigorous interval enclosures of cos(pi/N) (scan/rigorous.py); a case that the
intervals cannot decide is reported as undecided, never as a pass. It prints, for each family, the
set of N for which (a), (b) and (c) hold.

Options (the script writes nothing unless asked):
  --check-instances FILE  compare the list of instances with FILE (the committed
                          results/family-instances.json) and exit with status 1 if they differ;
  --instances OUT.json    write that list (regenerates results/family-instances.json);
  --poses OUT.json        write the scaled polygon packings (centres cot(pi/N) c_i, angles from (a)) in
                          floating point, for the cross-check with the site's own code (site_check.ts);
  --certificates OUT.json write exact certificates, in the format of check/check.ts, of (i) every disk
                          configuration itself (N = 0, side D) and (ii) every polygon packing of
                          Lemma 6 whose coordinates lie in the configuration's quadratic field, that
                          is N = 6 and 12 in Q(sqrt 3) and N = 8 in Q(sqrt 2); checked by
                          check/check_family.ts. Point (ii) is an exact check of the polygon packings,
                          independent of the proof of Lemma 6.
"""

import json
import math
import os
import sys
from fractions import Fraction as Fr

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # no __pycache__ in the repository
sys.path.insert(0, os.path.join(HERE, "..", "scan"))
from rigorous import FP, trig  # noqa: E402


class Q:
    """a + b sqrt d, exact."""

    __slots__ = ("a", "b", "d")

    def __init__(self, a, b=0, d=3):
        self.a, self.b, self.d = Fr(a), Fr(b), d

    def _c(self, o):
        return o if isinstance(o, Q) else Q(o, 0, self.d)

    def __add__(self, o):
        o = self._c(o)
        return Q(self.a + o.a, self.b + o.b, self.d)

    __radd__ = __add__

    def __neg__(self):
        return Q(-self.a, -self.b, self.d)

    def __sub__(self, o):
        return self + (-self._c(o))

    def __rsub__(self, o):
        return self._c(o) - self

    def __mul__(self, o):
        o = self._c(o)
        return Q(self.a * o.a + self.d * self.b * o.b, self.a * o.b + self.b * o.a, self.d)

    __rmul__ = __mul__

    def __truediv__(self, o):
        o = self._c(o)
        n = o.a * o.a - self.d * o.b * o.b
        return self * Q(o.a / n, -o.b / n, self.d)

    def sign(self):
        sa = (self.a > 0) - (self.a < 0)
        sb = (self.b > 0) - (self.b < 0)
        if sb == 0:
            return sa
        if sa == 0 or sa == sb:
            return sb if sa == 0 else sa
        c = self.a * self.a - self.d * self.b * self.b
        return 0 if c == 0 else (sa if c > 0 else sb)

    def __eq__(self, o):
        return (self - o).sign() == 0

    def __lt__(self, o):
        return (self - o).sign() < 0

    def __le__(self, o):
        return (self - o).sign() <= 0

    def fp(self):
        return FP.of(self.a) + FP.of(self.b) * FP.of(self.d).sqrt()

    def __float__(self):
        return float(self.a) + float(self.b) * math.sqrt(self.d)

    def __repr__(self):
        if self.b == 0:
            return str(self.a)
        return f"{self.a} + {self.b}*sqrt{self.d}" if self.a != 0 else f"{self.b}*sqrt{self.d}"


def unit(deg, d):
    """e(deg) exactly in Q(sqrt d): multiples of 30 degrees (d = 3) or 45 degrees (d = 2)."""
    deg %= 360
    h = Q(0, Fr(1, 2), d)  # sqrt(d)/2
    half = Q(Fr(1, 2), 0, d)
    one, zero = Q(1, 0, d), Q(0, 0, d)
    t = {0: (one, zero), 90: (zero, one), 180: (-one, zero), 270: (zero, -one)}
    if d == 2:
        t.update({45: (h, h), 135: (-h, h), 225: (-h, -h), 315: (h, -h)})
    if d == 3:
        t.update({30: (h, half), 60: (half, h), 120: (-half, h), 150: (-h, half),
                  210: (-h, -half), 240: (-half, -h), 300: (half, -h), 330: (h, -half)})
    if deg not in t:
        raise ValueError(f"e({deg}) not exact in Q(sqrt {d})")
    return t[deg]


def half_cot(n, d):
    """cot(pi/n)/2 in Q(sqrt d) for the containers used here (Lemma T of the page)."""
    if n == 3 and d == 3:
        return Q(0, Fr(1, 6), d)
    if n == 4:
        return Q(Fr(1, 2), 0, d)
    if n == 6 and d == 3:
        return Q(0, Fr(1, 2), d)
    raise ValueError(f"cot(pi/{n}) not available in Q(sqrt {d})")


class Config:
    def __init__(self, name, M, d, D, D_text, centres, lower_bound):
        self.name, self.M, self.d, self.D, self.D_text = name, M, d, D, D_text
        self.c = centres
        self.P = len(centres)
        self.lower_bound = lower_bound  # where the value D(M, P) comes from


def triangle_inner(t, d=3):
    """Vertices of the regular triangle of side t, centred at the origin, horizontal bottom edge."""
    return [inner_vertex(3, t, k, d) for k in range(3)]


def inner_vertex(M, t, k, d):
    """Vertex k of the regular M-gon of side t about the origin (phi = 0): t (r_M + i/2) e(-90 + 360k/M)."""
    r = half_cot(M, d)
    ex, ey = unit(-90 + 360 * k // M, d)
    # (r + i/2)(ex + i ey) = (r ex - ey/2) + i (r ey + ex/2)
    return (t * (r * ex - ey * Fr(1, 2)), t * (r * ey + ex * Fr(1, 2)))


def tri(k):
    """T_k = k(k+1)/2 disks in the triangle of side k - 1 + sqrt 3 (triangular arrangement)."""
    d = 3
    t = k - 1
    if k == 1:
        cs = [(Q(0, 0, d), Q(0, 0, d))]
    else:
        A, B, C = triangle_inner(Q(t, 0, d))
        cs = []
        for i in range(k):
            for j in range(k - i):
                x = A[0] + (B[0] - A[0]) * Fr(i, t) + (C[0] - A[0]) * Fr(j, t)
                y = A[1] + (B[1] - A[1]) * Fr(i, t) + (C[1] - A[1]) * Fr(j, t)
                cs.append((x, y))
    return Config(f"T_{k}", 3, d, Q(k - 1, 1, d), f"{k - 1} + sqrt3", cs, "[Ol61] (Oler's inequality)")


def hexa(k):
    """H_k = 3k(k+1) + 1 disks in the hexagon of side k + 1/sqrt3 (hexagonal arrangement)."""
    d = 3
    cs = []
    e0, e60 = unit(0, d), unit(60, d)
    for a in range(-k, k + 1):
        for b in range(-k, k + 1):
            if abs(a + b) <= k:
                cs.append((e0[0] * a + e60[0] * b, e0[1] * a + e60[1] * b))
    return Config(f"H_{k}", 6, d, Q(k, Fr(1, 3), d), f"{k} + 1/sqrt3", cs, "[Ol61] (Oler's inequality)")


def grid(k):
    """k^2 disks in the square of side k."""
    d = 3
    cs = [(Q(Fr(1 - k, 2) + i, 0, d), Q(Fr(1 - k, 2) + j, 0, d)) for i in range(k) for j in range(k)]
    return Config(f"grid_{k}", 4, d, Q(k, 0, d), f"{k}", cs, {2: "Lemma 4(c)", 3: "Lemma 4(i)", 4: "[We83]"}[k])


def drop(cfg, idx, name, lower):
    cs = [c for i, c in enumerate(cfg.c) if i != idx]
    return Config(name, cfg.M, cfg.d, cfg.D, cfg.D_text, cs, lower)


def tri4():
    """4 disks in the triangle of side 2 sqrt 3: the corners of the inner triangle (side sqrt 3) and its centre."""
    d = 3
    A, B, C = triangle_inner(Q(0, 1, d))
    z = Q(0, 0, d)
    return Config("tri_4", 3, d, Q(0, 2, d), "2 sqrt3", [A, B, C, (z, z)], "Lemma 4(f)")


def hex2():
    d = 3
    h = Q(Fr(1, 2), 0, d)
    z = Q(0, 0, d)
    return Config("hex_2", 6, d, Q(Fr(1, 2), Fr(1, 3), d), "1/2 + 1/sqrt3", [(h, z), (-h, z)], "Lemma 4(d)")


def hex3():
    d = 3
    t = Q(0, Fr(1, 3), d)  # 1/sqrt3
    cs = []
    for ang in (0, 120, 240):
        ex, ey = unit(ang, d)
        cs.append((t * ex, t * ey))
    return Config("hex_3", 6, d, Q(0, Fr(2, 3), d), "2/sqrt3", cs, "Lemma 4(e)")


def sq2():
    d = 2
    a = Q(0, Fr(1, 4), d)
    return Config("sq_2", 4, d, Q(1, Fr(1, 2), d), "1 + sqrt2/2", [(-a, -a), (a, a)], "Lemma 4(a)")


def sq5():
    d = 2
    a = Q(0, Fr(1, 2), d)
    z = Q(0, 0, d)
    return Config("sq_5", 4, d, Q(1, 1, d), "1 + sqrt2", [(z, z), (a, a), (-a, a), (-a, -a), (a, -a)], "Lemma 4(b)")


def families():
    out = []
    out.append(("Theorem 3: two in a square", [sq2()]))
    out.append(("Theorem 3: five in a square", [sq5()]))
    out.append(("Theorem 6(a): grids", [grid(k) for k in (2, 3, 4)]))
    out.append(("Theorem 6(b): triangular numbers in a triangle", [tri(k) for k in range(2, 32)]))
    out.append(("Theorem 6(c): centred hexagonal numbers in a hexagon", [hexa(k) for k in range(1, 13)]))
    out.append(("Theorem 6(d): small cases", [tri4(), hex2(), hex3(),
                                               drop(tri(2), 0, "T_2 - 1", "Lemma 4(d)"),
                                               drop(tri(3), 0, "T_3 - 1", "Lemma 4(g)"),
                                               drop(tri(4), 0, "T_4 - 1", "[Me93]"),
                                               drop(hexa(1), 1, "H_1 - 1", "Lemma 4(h)")]))
    out.append(("Conditional: the disk value is Friedman's 'Trivial', no proof found",
                [drop(hexa(2), 0, "H_2 - 1", "Friedman's 'Trivial' (no proof found)")]))
    return out


def analyse(cfg):
    """Exact checks 1-3; returns per-disk direction sets, the smallest non-contact distance squared,
    the smallest non-wall slack, or raises on a failure."""
    d, M = cfg.d, cfg.M
    apo = cfg.D * half_cot(M, d)  # the container's apothem
    normals = []
    for k in range(M):
        ang = -90 + 360 * (k + 1) // M
        normals.append((ang % 360, unit(ang, d)))
    dirs = [set() for _ in range(cfg.P)]
    min_slack = None  # smallest (apothem - n.c) over non-contacts, minus nothing: compare with sec/2
    for i, (x, y) in enumerate(cfg.c):
        for ang, (nx, ny) in normals:
            slack = apo - (nx * x + ny * y)
            if slack < Fr(1, 2):
                raise AssertionError(f"{cfg.name}: disk {i} crosses the edge with normal {ang}")
            if slack == Q(Fr(1, 2), 0, d):
                dirs[i].add(ang)
            elif min_slack is None or slack < min_slack:
                min_slack = slack
    min_d2 = None
    contacts = 0
    for i in range(cfg.P):
        for j in range(i + 1, cfg.P):
            dx, dy = cfg.c[j][0] - cfg.c[i][0], cfg.c[j][1] - cfg.c[i][1]
            d2 = dx * dx + dy * dy
            if d2 < 1:
                raise AssertionError(f"{cfg.name}: disks {i}, {j} overlap")
            if d2 == 1:
                contacts += 1
                step = 30 if d == 3 else 45
                for psi in range(0, 360, step):
                    ux, uy = unit(psi, d)
                    if dx == ux and dy == uy:
                        dirs[i].add(psi)
                        dirs[j].add((psi + 180) % 360)
                        break
                else:
                    raise AssertionError(f"{cfg.name}: contact {i}-{j} not at a multiple of {step} degrees")
            elif min_d2 is None or d2 < min_d2:
                min_d2 = d2
    return dirs, min_d2, min_slack, contacts


def conditions(cfg, dirs, min_d2, min_slack, N):
    """(a), (b), (c) of Lemma 6 for N: returns (a, b, c) with b, c in {True, False, None (undecided)}."""
    a = all(all(Fr((x - y) * N, 360).denominator == 1 for x in s for y in s) for s in dirs)
    cos = trig(N)["cos"]
    if min_d2 is None:
        b = True
    else:
        v = min_d2.fp() * cos * cos  # need >= 1
        b = True if v.lower() >= 1 else (False if v.upper() < 1 else None)
    if min_slack is None:
        c = True
    else:
        v = 2 * min_slack.fp() * cos  # need >= 1
        c = True if v.lower() >= 1 else (False if v.upper() < 1 else None)
    return a, b, c


def ranges(ns):
    return ", ".join(str(n) for n in ns) if ns else "none"


# cot(pi/N) in the quadratic field where the N-gons of Lemma 6 have exact vertices (Lemma T)
EXACT_COT = {8: (2, Q(1, 1, 2)), 6: (3, Q(0, 1, 3)), 12: (3, Q(2, 1, 3))}


def in_field(x, d):
    """x (an element of Q(sqrt x.d)) as an element of Q(sqrt d), or None if it is not one."""
    if x.d == d:
        return x
    return Q(x.a, 0, d) if x.b == 0 else None


def qstr(x):
    return [str(x.a), str(x.b)]


def certificate(cfg, dirs, N):
    """The packing of Lemma 6 for N (N = 0: the disk configuration itself) in check.ts's format, or None
    if its coordinates are not in one quadratic field handled here."""
    if N == 0:
        d, k = cfg.d, Q(1, 0, cfg.d)
    elif N in EXACT_COT:
        d, k = EXACT_COT[N]
    else:
        return None
    cs = [(in_field(x, d), in_field(y, d)) for x, y in cfg.c]
    D = in_field(cfg.D, d)
    if D is None or any(x is None or y is None for x, y in cs):
        return None
    pieces = []
    for (x, y), s in zip(cs, dirs):
        p = {"x": qstr(k * x), "y": qstr(k * y)}
        if N:
            psi = min(s) if s else 0
            # pose angle theta = psi - pi/2 - pi/N (Corollary of Lemma 6), as a multiple of pi
            p["theta_over_pi"] = str(Fr(psi, 180) - Fr(1, 2) - Fr(1, N))
        pieces.append(p)
    cert = {"claim": f"{cfg.name}: {cfg.P} {'disks' if N == 0 else f'regular {N}-gons'} in the regular {cfg.M}-gon of side "
                     + (cfg.D_text if N == 0 else f"cot(pi/{N}) ({cfg.D_text})"),
            "problem": {"N": N, "M": cfg.M, "P": cfg.P}, "field": {"sqrt": d}, "size": qstr(k * D),
            "container": {"cx": ["0", "0"], "cy": ["0", "0"], "phi_over_pi": "0"}, "pieces": pieces}
    if N:
        cert["bound"] = {"cot_n": N, "disk": qstr(D)}
    return cert


def main():
    def opt(name):
        return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else None

    poses_out, inst_out, inst_check, cert_out = opt("--poses"), opt("--instances"), opt("--check-instances"), opt("--certificates")
    poses = []
    instances = []
    certs = []
    ok_all = True
    for title, cfgs in families():
        print(title)
        for cfg in cfgs:
            dirs, md2, msl, ncontacts = analyse(cfg)
            good, undecided = [], []
            for N in range(3, 101):
                a, b, c = conditions(cfg, dirs, md2, msl, N)
                if a and b and c:
                    good.append(N)
                elif a and (b is None or c is None):
                    undecided.append(N)
            for N in good:
                instances.append({"family": cfg.name, "group": title, "lower_bound": cfg.lower_bound, "N": N, "M": cfg.M,
                                  "P": cfg.P, "D": cfg.D_text, "D_value": [str(cfg.D.a), str(cfg.D.b), cfg.d]})
            print(f"  {cfg.name:8s} M={cfg.M} P={cfg.P:3d} D={cfg.D_text:14s} contacts={ncontacts:4d} "
                  f"lower bound: {cfg.lower_bound}; (a)-(c) hold for N = {ranges(good)}"
                  + (f"; undecided N = {ranges(undecided)}" if undecided else ""))
            if cert_out:
                for N in [0] + good:
                    cert = certificate(cfg, dirs, N)
                    if cert is not None:
                        certs.append({"family": cfg.name, "group": title, "N": N, "M": cfg.M, "P": cfg.P, "cert": cert})
            if poses_out:
                for N in good:
                    k = 1 / math.tan(math.pi / N)
                    ps = []
                    for (x, y), s in zip(cfg.c, dirs):
                        psi = min(s) if s else 0
                        theta = math.radians(psi) - math.pi / 2 - math.pi / N
                        ps.append({"x": k * float(x), "y": k * float(y), "theta": theta})
                    poses.append({"family": cfg.name, "group": title, "lower_bound": cfg.lower_bound, "N": N, "M": cfg.M,
                                  "P": cfg.P, "size": k * float(cfg.D), "D": cfg.D_text, "pieces": ps})
    if poses_out:
        with open(poses_out, "w") as f:
            json.dump(poses, f)
        print(f"wrote {len(poses)} packings to {poses_out}")
    if cert_out:
        with open(cert_out, "w") as f:
            json.dump(certs, f)
        print(f"wrote {len(certs)} exact certificates to {cert_out}")
    if inst_out:
        with open(inst_out, "w") as f:
            json.dump(instances, f, indent=0)
        print(f"wrote {len(instances)} instances to {inst_out}")
    if inst_check:
        with open(inst_check) as f:
            committed = json.load(f)
        if committed == instances:
            print(f"{len(instances)} instances, identical to {inst_check}")
        else:
            print(f"MISMATCH: the {len(instances)} instances differ from the {len(committed)} in {inst_check}")
            ok_all = False
    return 0 if ok_all else 1


if __name__ == "__main__":
    sys.exit(main())
