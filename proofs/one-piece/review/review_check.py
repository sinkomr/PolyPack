#!/usr/bin/env python3
"""Independent review check of docs/proofs/one-piece.md (Python standard library).

Written without reusing check_one_piece.py or check-one-piece.ts. Method:

* Arithmetic in the real field K = Q(c), c = cos(pi/(2L)), L = lcm(N, M),
  represented as Q[x]/mu(x), with mu the minimal polynomial of c obtained by
  splitting the Chebyshev polynomial T_L into the minimal polynomials of
  cos(2 pi/(4L/g)) for the odd divisors g of L. Every cosine and sine needed is
  T_m(c) for an integer m (sin(m w) = cos((L - m) w), w = pi/(2L)).
* Equalities are identities in K (zero remainder modulo mu, which implies the
  value is zero because mu(c) = 0).
* Signs: c is isolated as the unique root of T_L above a rational lo (Descartes'
  rule of signs on T_L(lo + y) shows exactly one sign variation), refined by
  exact bisection; a polynomial is enclosed on [lo, hi] (lo > 0) by splitting it
  into its positive and negative parts, both increasing on x > 0. No pi, no
  Taylor series, no floating point in any decision.
* The container is built from PolyPack's vertex formula (docs/ARCHITECTURE.md):
  vertex k at angle -pi/2 + pi/M + 2 pi k/M; containment of each piece vertex is
  tested by the cross product with each directed container edge.
* Triple weights are obtained by solving the 2x2 balance system (Cramer),
  not from the sine formula.

Usage: python3 proofs/one-piece/review/review_check.py [--all]
"""
import json
import math
import os
import sys
from fractions import Fraction as Fr

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


# ---------------------------------------------------------------- polynomials
def trim(p):
    p = list(p)
    while p and p[-1] == 0:
        p.pop()
    return p


def padd(a, b):
    n = max(len(a), len(b))
    return trim([(a[i] if i < len(a) else 0) + (b[i] if i < len(b) else 0) for i in range(n)])


def pscale(a, k):
    return trim([k * x for x in a])


def pmul(a, b):
    if not a or not b:
        return []
    out = [Fr(0)] * (len(a) + len(b) - 1)
    for i, x in enumerate(a):
        if x:
            for j, y in enumerate(b):
                if y:
                    out[i + j] += x * y
    return trim(out)


def pdivmod(a, b):
    a = [Fr(x) for x in trim(a)]
    b = trim(b)
    q = [Fr(0)] * max(len(a) - len(b) + 1, 1)
    lb = Fr(b[-1])
    while len(a) >= len(b) and a:
        c = a[-1] / lb
        s = len(a) - len(b)
        q[s] = c
        for i, y in enumerate(b):
            a[s + i] -= c * y
        a = trim(a)
    return trim(q), a


def chebyshev(m):
    """T_m with integer coefficients (low degree first)."""
    t0, t1 = [1], [0, 1]
    if m == 0:
        return t0
    for _ in range(m - 1):
        t0, t1 = t1, padd(pscale([0] + t1, 2), pscale(t0, -1))
    return t1


_MU = {}


def minpoly_cos(L):
    """Monic minimal polynomial of cos(pi/(2L)) = cos(2 pi/(4L)).
    Roots of T_L are cos(2 pi a/(4L)), a odd in (0, 2L); grouping by g = gcd(a, 4L)
    (odd, dividing L) gives T_L / 2^(L-1) = prod_{g | L, g odd} minpoly_cos(L/g)."""
    if L in _MU:
        return _MU[L]
    p = [Fr(x, 2 ** (L - 1)) for x in chebyshev(L)]
    for g in range(3, L + 1, 2):
        if L % g == 0:
            q, r = pdivmod(p, minpoly_cos(L // g))
            assert not r, "Chebyshev factorisation not exact"
            p = q
    phi4L = sum(1 for k in range(1, 4 * L + 1) if math.gcd(k, 4 * L) == 1)
    assert len(p) - 1 == phi4L // 2, "degree of the minimal polynomial is not phi(4L)/2"
    assert p[-1] == 1
    _MU[L] = p
    return p


# ---------------------------------------------------------------- the field
class K:
    def __init__(self, L):
        self.L = L
        self.mu = minpoly_cos(L)
        self.TL = [Fr(x) for x in chebyshev(L)]
        self.deg = len(self.mu) - 1
        # T_m(c) for 0 <= m <= 2L, reduced
        T = [self.red([1]), self.red([0, 1])]
        for m in range(2, 2 * L + 1):
            T.append(self.sub(self.mul(self.red([0, 2]), T[-1]), T[-2]))
        self.T = T
        self._isolate()

    def red(self, p):
        return tuple(pdivmod([Fr(x) for x in p], self.mu)[1])

    def add(self, a, b):
        return tuple(padd(a, b))

    def sub(self, a, b):
        return tuple(padd(a, pscale(b, -1)))

    def mul(self, a, b):
        return self.red(pmul(a, b))

    def const(self, q):
        return self.red([Fr(q)])

    def inv(self, a):
        """Inverse modulo mu by the extended Euclidean algorithm."""
        r0, r1 = list(self.mu), list(a)
        s0, s1 = [], [Fr(1)]
        assert trim(r1), "inverse of zero"
        while trim(r1):
            q, r = pdivmod(r0, r1)
            r0, r1 = r1, r
            s0, s1 = s1, padd(s0, pscale(pmul(q, s1), -1))
        assert len(trim(r0)) == 1, "element not invertible (mu reducible?)"
        return self.red(pscale(s0, 1 / Fr(r0[0])))

    def div(self, a, b):
        return self.mul(a, self.inv(b))

    def cos(self, m):
        """cos(m pi/(2L))."""
        m %= 4 * self.L
        if m > 2 * self.L:
            m = 4 * self.L - m
        return self.T[m]

    def sin(self, m):
        return self.cos(self.L - m)

    # ------------------------------------------------ isolation of c and signs
    def _peval_int(self, p, a, P):
        """2^(P*deg) * p(a / 2^P) as an exact Fraction (p has Fraction coefficients)."""
        d = len(p) - 1
        return sum(Fr(x) * a ** i * 2 ** (P * (d - i)) for i, x in enumerate(p))

    def _isolate(self):
        L = self.L
        guide = math.cos(math.pi / (2 * L)) - 0.5 * (math.cos(math.pi / (2 * L)) - math.cos(3 * math.pi / (2 * L)))
        lo = Fr(guide).limit_denominator(10 ** 12)
        # Descartes: coefficients of T_L(lo + y)
        coeffs = [Fr(0)] * (L + 1)
        binom = [[1]]
        for n in range(1, L + 1):
            prev = binom[-1]
            binom.append([1] + [prev[i] + prev[i + 1] for i in range(n - 1)] + [1])
        for i, a in enumerate(self.TL):
            if a:
                for j in range(i + 1):
                    coeffs[j] += a * binom[i][j] * lo ** (i - j)
        nz = [x for x in coeffs if x != 0]
        var = sum(1 for x, y in zip(nz, nz[1:]) if (x > 0) != (y > 0))
        assert var == 1, "Descartes test failed: cannot isolate c"
        assert self.ev_exact(self.TL, lo) < 0
        self.lo0, self.hi0 = lo, Fr(1)
        assert self.ev_exact(self.TL, Fr(1)) > 0
        # mu also changes sign on [lo, 1]: c is a root of mu (mu divides T_L)
        assert self.ev_exact(self.mu, lo) * self.ev_exact(self.mu, Fr(1)) < 0
        self.enc = {}

    def ev_exact(self, p, x):
        v = Fr(0)
        for coef in reversed(p):
            v = v * x + coef
        return v

    def c_interval(self, P):
        if P not in self.enc:
            lo, hi = self.lo0, self.hi0
            while hi - lo > Fr(1, 2 ** P):
                mid = Fr(math.floor((lo + hi) / 2 * 2 ** (P + 2)), 2 ** (P + 2))
                if mid <= lo or mid >= hi:
                    mid = (lo + hi) / 2
                v = self.ev_exact(self.TL, mid)
                assert v != 0
                if v > 0:
                    hi = mid
                else:
                    lo = mid
            self.enc[P] = (lo, hi)
        return self.enc[P]

    def enclose(self, a, P=256):
        lo, hi = self.c_interval(P)
        assert lo > 0
        pos = [x if x > 0 else Fr(0) for x in a]
        neg = [-x if x < 0 else Fr(0) for x in a]
        return (self.ev_exact(pos, lo) - self.ev_exact(neg, hi),
                self.ev_exact(pos, hi) - self.ev_exact(neg, lo))

    def sign(self, a):
        if not trim(a):
            return 0
        P = 128
        while P <= 8192:
            l, h = self.enclose(a, P)
            if l > 0:
                return 1
            if h < 0:
                return -1
            P *= 2
        raise AssertionError("sign undecided")


def dec(x, digits=25):
    s = "-" if x < 0 else ""
    x = abs(x)
    ip = x.numerator // x.denominator
    fr = ((x - ip) * 10 ** digits).numerator // ((x - ip) * 10 ** digits).denominator
    return f"{s}{ip}.{str(fr).zfill(digits)}"


# ---------------------------------------------------------------- one case
def check(cs, F=None):
    N, M = cs["N"], cs["M"]
    L = N * M // math.gcd(N, M)
    assert cs["L"] == L
    F = F or K(L)
    u = lambda j: (F.cos(-L + 4 * L * j // M), F.sin(-L + 4 * L * j // M))
    q_star = 2 * cs["theta_star"]          # theta in units of w = pi/(2L)
    q_oth = 2 - q_star
    vang = lambda q, k: q + L + 4 * L * k // N
    nang = lambda j: -L + 4 * L * j // M
    a = lambda j, k, q: F.cos(vang(q, k) - nang(j))
    cross = lambda p, r: F.sub(F.mul(p[0], r[1]), F.mul(p[1], r[0]))
    dot = lambda p, r: F.add(F.mul(p[0], r[0]), F.mul(p[1], r[1]))
    vsub = lambda p, r: (F.sub(p[0], r[0]), F.sub(p[1], r[1]))

    # ---- lower bound: balanced weights by Cramer
    js, ks = cs["support"], cs["vertices"]
    if len(js) == 3:
        ua, ub, uc = (u(j) for j in js)
        det = cross(ua, ub)
        assert F.sign(det) != 0
        muc = (F.sub(F.const(0), uc[0]), F.sub(F.const(0), uc[1]))
        la = F.div(cross(muc, ub), det)
        lb = F.div(cross(ua, muc), det)
        lam = [la, lb, F.const(1)]
    else:
        lam = [F.const(1), F.const(1)]
    for l_ in lam:
        assert F.sign(l_) == 1, "weight not positive"
    bal_x = F.const(0)
    bal_y = F.const(0)
    for l_, j in zip(lam, js):
        bal_x = F.add(bal_x, F.mul(l_, u(j)[0]))
        bal_y = F.add(bal_y, F.mul(l_, u(j)[1]))
    assert not trim(bal_x) and not trim(bal_y), "not balanced"
    S = F.const(0)
    for l_ in lam:
        S = F.add(S, l_)
    g = lambda q: F.div(F.red(sum_polys([F.mul(l_, a(j, k, q)) for l_, j, k in zip(lam, js, ks)])), S)
    rho = g(q_star)
    rho_o = g(q_oth)
    assert F.sign(rho) == 1
    assert F.sign(F.sub(rho_o, rho)) == 1, "other end not larger"

    # ---- upper bound: pins -> translation t (Cramer)
    (j1, k1), (j2, k2) = cs["pins"]
    u1, u2 = u(j1), u(j2)
    b1, b2 = F.sub(rho, a(j1, k1, q_star)), F.sub(rho, a(j2, k2, q_star))
    D = cross(u1, u2)
    assert F.sign(D) != 0
    tx = F.div(F.sub(F.mul(b1, u2[1]), F.mul(b2, u1[1])), D)
    ty = F.div(F.sub(F.mul(u1[0], b2), F.mul(u2[0], b1)), D)
    assert F.sub(dot((tx, ty), u1), b1) == () and F.sub(dot((tx, ty), u2), b2) == ()
    # container from PolyPack's vertex formula, circumradius rho / cos(pi/M) (piece circumradius 1)
    Rc = F.div(rho, F.cos(2 * L // M))
    V = [(F.mul(Rc, F.cos(-L + 2 * L // M + 4 * L * k // M)), F.mul(Rc, F.sin(-L + 2 * L // M + 4 * L * k // M)))
         for k in range(M)]
    Pk = [(F.add(tx, F.cos(vang(q_star, k))), F.add(ty, F.sin(vang(q_star, k)))) for k in range(N)]
    # u_j really is the outward unit normal of edge V_{j-1} V_j at distance rho
    for j in range(M):
        e = vsub(V[j], V[j - 1])
        assert dot(e, u(j)) == (), "u_j not normal to side j"
        assert F.sub(dot(V[j], u(j)), rho) == (), "side j not at distance rho"
    zeros = []
    min_slack = None
    for j in range(M):
        A, B = V[j - 1], V[j]
        for k in range(N):
            cr = cross(vsub(B, A), vsub(Pk[k], A))
            s = F.sign(cr)
            assert s >= 0, f"vertex {k} outside side {j}"
            if s == 0:
                zeros.append([j, k])
            else:
                lo, _ = F.enclose(cr, 64)
                min_slack = lo if min_slack is None else min(min_slack, lo)
    assert sorted(zeros) == sorted(cs["tight"]), f"tight set differs {zeros}"

    # ---- score: s = side of container / side of piece; check both ways exactly
    s_val = F.div(F.mul(rho, F.sin(2 * L // M)), F.mul(F.cos(2 * L // M), F.sin(2 * L // N)))
    side_c = dot(vsub(V[1], V[0]), vsub(V[1], V[0]))
    side_p = dot(vsub(Pk[1], Pk[0]), vsub(Pk[1], Pk[0]))
    assert F.sub(F.mul(F.mul(s_val, s_val), side_p), side_c) == (), "score conversion"
    assert F.sign(s_val) == 1
    return dict(F=F, N=N, M=M, L=L, rho=rho, s=s_val, tx=tx, ty=ty, zeros=zeros, min_slack=min_slack,
                margin=F.sub(rho_o, rho))


def sum_polys(ps):
    out = []
    for p in ps:
        out = padd(out, p)
    return out


# ---------------------------------------------------------------- page closed forms (my transcription)
def closed_forms(F, key, L):
    c = lambda a, b: F.cos(Fr(2 * L * a, b).numerator if Fr(2 * L * a, b).denominator == 1 else bad())
    s = lambda a, b: F.sin(Fr(2 * L * a, b).numerator if Fr(2 * L * a, b).denominator == 1 else bad())
    m, ad, sb, d, k = F.mul, F.add, F.sub, F.div, F.const
    r3 = lambda: m(k(2), s(1, 3))           # sqrt 3 = 2 sin(pi/3)
    r2 = lambda: m(k(2), s(1, 4))           # sqrt 2 = 2 sin(pi/4)
    if key == "3/7":
        rho = d(m(c(1, 7), ad(c(1, 21), c(2, 7))), ad(c(1, 7), c(2, 7)))
        sc = d(m(m(k(2), s(1, 7)), ad(c(1, 21), c(2, 7))), m(r3(), ad(c(1, 7), c(2, 7))))
    elif key == "4/7":
        den = m(ad(k(1), s(1, 14)), sb(c(1, 14), s(1, 14)))
        rho = d(m(c(1, 7), c(1, 28)), den)
        sc = d(m(m(r2(), s(1, 7)), c(1, 28)), den)
    elif key == "5/7":
        rho = d(ad(m(c(3, 7), c(3, 35)), m(c(2, 7), c(1, 35))), ad(c(3, 7), c(2, 7)))
        sc = m(d(d(s(1, 7), c(1, 7)), s(1, 5)), rho)
    elif key == "6/7":
        rho = d(ad(m(c(3, 7), c(5, 42)), m(c(2, 7), c(1, 14))), ad(c(3, 7), c(2, 7)))
        sc = m(m(k(2), d(s(1, 7), c(1, 7))), rho)
    elif key == "7/3":
        rho = d(ad(c(1, 7), m(k(2), c(1, 21))), k(3))
        sc = d(ad(c(1, 7), m(k(2), c(1, 21))), m(r3(), s(1, 7)))
    elif key == "7/4":
        rho = m(c(1, 14), c(1, 28))
        sc = d(c(1, 28), m(k(2), s(1, 14)))
        assert rho == d(ad(c(1, 28), c(3, 28)), k(2))
    elif key == "7/5":
        rho = d(ad(m(c(2, 5), c(3, 35)), m(c(1, 5), c(1, 35))), ad(c(2, 5), c(1, 5)))
        sc = m(d(d(s(1, 5), c(1, 5)), s(1, 7)), rho)
    elif key == "7/6":
        rho = m(c(1, 14), c(1, 42))
        sc = d(c(1, 42), m(m(k(2), r3()), s(1, 14)))
        assert rho == d(ad(c(1, 21), c(2, 21)), k(2))
    elif key == "8/3":
        rho = d(ad(c(1, 8), m(k(2), c(1, 24))), k(3))
        sc = d(ad(c(1, 8), m(k(2), c(1, 24))), m(r3(), s(1, 8)))
    elif key == "7/8":
        rho = m(c(1, 14), c(1, 56))
        sc = d(m(d(s(1, 8), c(1, 8)), c(1, 56)), m(k(2), s(1, 14)))
        assert rho == d(ad(c(3, 56), c(5, 56)), k(2))
    elif key == "8/7":
        rho = d(ad(m(c(3, 7), c(5, 56)), m(c(2, 7), c(3, 56))), ad(c(3, 7), c(2, 7)))
        sc = m(d(d(s(1, 7), c(1, 7)), s(1, 8)), rho)
    else:
        return None
    return rho, sc


def bad():
    raise AssertionError("angle not in the field")


# Table 2 of the page, transcribed by hand
TABLE2 = {"3/7": "0.52988118434382435303", "4/7": "0.66288757496874342158", "5/7": "0.80910705500335629666",
          "6/7": "0.92784078368222746357", "7/3": "3.83046875460983199977", "7/4": "2.23285106759512667149",
          "7/5": "1.65295298136983250544", "7/6": "1.29366678114990417194", "8/3": "4.38541068168007261055",
          "7/8": "0.92926521667966754549", "8/7": "1.23237549837596167671"}


def main():
    certs = json.load(open(os.path.join(ROOT, "proofs", "one-piece", "certificates.json")))["cases"]
    allp = "--all" in sys.argv
    out = {}
    for cs in certs:
        key = f"{cs['N']}/{cs['M']}"
        if not allp and cs["role"] != "listed":
            continue
        r = check(cs)
        F = r["F"]
        lo, hi = F.enclose(r["s"], 256)
        line = f"{key}: OK s* in [{dec(lo, 22)}, {dec(hi, 22)}] tight={sorted(r['zeros'])}"
        if key in TABLE2:
            v = Fr(TABLE2[key])
            assert abs(v - lo) <= Fr(1, 2 * 10 ** 20) + (hi - lo), f"{key}: Table 2 decimal"
            rho_cf, s_cf = closed_forms(F, key, r["L"])
            assert rho_cf == r["rho"], f"{key}: Table 1 rho* differs"
            assert s_cf == r["s"], f"{key}: Table 1 s differs"
            line += "; Table 1 and 2 agree exactly"
        RN = 1 / (2 * math.sin(math.pi / cs["N"]))
        x = float(sum(F.enclose(r["tx"], 80)) / 2) * RN
        y = float(sum(F.enclose(r["ty"], 80)) / 2) * RN
        ml, _ = F.enclose(r["margin"], 256)
        line += f"; centre ({x:.12f}, {y:.12f}); margin(rho) >= {float(ml):.3e}"
        print(line)
        out[key] = {"lo": dec(lo, 30), "hi": dec(hi, 30), "x": x, "y": y,
                    "theta": 0.0 if cs["theta_star"] == 0 else math.pi / r["L"]}
    with open(os.path.join(HERE, "review_results.json"), "w") as fh:
        json.dump(out, fh, indent=1)
    print(f"review check: {len(out)} cases verified independently")


if __name__ == "__main__":
    if not __debug__:
        sys.exit("refusing to run with python -O: the checks are assert statements")
    try:
        main()
    except AssertionError as e:
        print("FAILED:", e)
        sys.exit(1)
