#!/usr/bin/env python3
"""Exact checker 1 (Python standard library only) for docs/proofs/one-piece.md.

For every case in certificates.json it establishes, in exact arithmetic in the
cyclotomic field Q(zeta_n), n = 4 L, L = lcm(N, M), the computational lemmas of
the page (Section 5):

  (C1) the certificate's weights are positive and balanced:
       sum_i lambda_i u_{j_i} = 0 exactly;
  (C2) with P(theta) = sum_i lambda_i cos(alpha_{k_i}(theta) - phi_{j_i}) and
       S = sum_i lambda_i:  S > 0, P(theta*) > 0 and P(theta_o) > P(theta*),
       where theta_o is the other endpoint of [0, pi/L];
  (C3) the translation t* defined by the two pins satisfies every
       containment constraint <t* + v_k(theta*), u_j> <= rho* = P(theta*)/S,
       with equality exactly for the listed tight constraints;
  (C4) rho* equals the value given by the published formula of the case
       (Dilworth-Mane, or Cynamon's endpoint formula), an identity in the field;
       for the coprime cases with M, N >= 5, the other endpoint candidate of
       that formula is strictly larger.

Signs of real field elements are decided by rigorous rational interval
enclosures (Machin's formula for pi, Taylor series with Lagrange remainder for
cos), with outward rounding; equalities are exact identities in the field.
Floating point is used only to print decimals that are also enclosed.

Formulation: angles in units of w = pi/(2L) = 2 pi/n. Side j of the container
has outward normal u_j = e(phi_j), phi_j = (-L + 4 L j/M) w. Piece vertex k at
rotation theta = q w has direction alpha_k = (q + L + 4 L k/N) w (circumradius
1). theta* = 0 is q = 0 and theta* = pi/L is q = 2.

Usage: python3 proofs/one-piece/check_one_piece.py [--cert FILE] [--out FILE]
Exit status 0 iff every check passes. Every check raises CheckFailure
explicitly (no assert statements), so the result is the same under python3 -O.
"""
import argparse
import json
import math
import os
import re
import sys
from fractions import Fraction as Fr
from math import gcd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


class CheckFailure(Exception):
    """A check failed. Every check raises this explicitly; the file contains no
    assert statement, so running Python with -O (which strips asserts) does not
    weaken it (negative_tests.py verifies both facts)."""


def ensure(cond, msg):
    if not cond:
        raise CheckFailure(msg)

# ----------------------------------------------------------------------------
# Rigorous enclosures: dyadic intervals with outward rounding
# ----------------------------------------------------------------------------


def round_down(x, p):
    """Largest multiple of 2^-p that is <= x (x a Fraction)."""
    return Fr((x.numerator << p) // x.denominator, 1 << p)


def round_up(x, p):
    return -round_down(-x, p)


def atan_inv_interval(q, p):
    """Enclosure of atan(1/q), q >= 2 an integer: the alternating series
    sum (-1)^k / ((2k+1) q^(2k+1)) has decreasing terms, so the value lies
    between consecutive partial sums."""
    s = Fr(0)
    k = 0
    while True:
        term = Fr(1, (2 * k + 1) * q ** (2 * k + 1))
        s_next = s + term if k % 2 == 0 else s - term
        if term < Fr(1, 1 << (p + 8)) and k >= 1:
            lo, hi = min(s, s_next), max(s, s_next)
            return round_down(lo, p + 4), round_up(hi, p + 4)
        s = s_next
        k += 1


_PI = {}


def pi_interval(p):
    """Machin: pi = 16 atan(1/5) - 4 atan(1/239)."""
    if p not in _PI:
        a_lo, a_hi = atan_inv_interval(5, p + 8)
        b_lo, b_hi = atan_inv_interval(239, p + 8)
        lo, hi = 16 * a_lo - 4 * b_hi, 16 * a_hi - 4 * b_lo
        ensure(Fr(3141592653589793, 10 ** 15) < hi and lo < Fr(3141592653589794, 10 ** 15), "enclosure of pi is inconsistent")
        _PI[p] = (round_down(lo, p + 4), round_up(hi, p + 4))
    return _PI[p]


_COS = {}


def cos_pi_frac(num, den, p):
    """Enclosure [lo, hi] of cos(pi * num / den), width about 2^-p."""
    key = (num % (2 * den), den, p)
    if key in _COS:
        return _COS[key]
    a = num % (2 * den)            # angle pi a/den in [0, 2 pi)
    if 2 * a > 2 * den:            # cos(2 pi - y) = cos y
        a = 2 * den - a            # now y = pi a/den in [0, pi]
    pl, ph = pi_interval(p + 16)
    ylo, yhi = pl * a / den, ph * a / den
    ylo, yhi = round_down(ylo, p + 16), round_up(yhi, p + 16)
    # Taylor polynomial at ylo, Lagrange remainder bound y^(2K+2)/(2K+2)!
    K = 1
    while Fr(4) ** (2 * K + 2) / math.factorial(2 * K + 2) > Fr(1, 1 << (p + 8)):
        K += 1
    t = Fr(0)
    term = Fr(1)
    y2 = ylo * ylo
    for j in range(K + 1):
        t += term
        term = -term * y2 / ((2 * j + 1) * (2 * j + 2))
    rem = abs(ylo) ** (2 * K + 2) / math.factorial(2 * K + 2)
    w = yhi - ylo                  # |cos y - cos ylo| <= |y - ylo|
    res = (round_down(t - rem - w, p), round_up(t + rem + w, p))
    _COS[key] = res
    return res

# ----------------------------------------------------------------------------
# The cyclotomic field Q(zeta_n): elements are (integer vector, denominator)
# ----------------------------------------------------------------------------


def poly_divexact(a, b):
    """Exact division of integer polynomials (low degree first); b monic."""
    a = list(a)
    db = len(b) - 1
    q = [0] * (len(a) - db)
    for i in range(len(a) - 1, db - 1, -1):
        c = a[i]
        if c:
            q[i - db] = c
            for k in range(db + 1):
                a[i - db + k] -= c * b[k]
    ensure(all(x == 0 for x in a), "division not exact")
    return q


_CYC = {}


def cyclotomic(n):
    """Phi_n by recursive division: Phi_n = (x^n - 1) / prod_{d | n, d < n} Phi_d."""
    if n not in _CYC:
        p = [-1] + [0] * (n - 1) + [1]
        for d in range(1, n):
            if n % d == 0:
                p = poly_divexact(p, cyclotomic(d))
        _CYC[n] = p
    return _CYC[n]


def euler_phi(n):
    return sum(1 for k in range(1, n + 1) if gcd(k, n) == 1)


class Field:
    def __init__(self, n):
        self.n = n
        self.phi = cyclotomic(n)
        self.D = len(self.phi) - 1
        ensure(self.D == euler_phi(n), "degree of Phi_n differs from phi(n)")
        # red[e] = x^e mod Phi_n for 0 <= e < n
        red = []
        v = [1] + [0] * (self.D - 1)
        for _ in range(n):
            red.append(v)
            w = [0] + v[:-1]
            top = v[-1]
            if top:
                w = [w[i] - top * self.phi[i] for i in range(self.D)]
            v = w
        self.red = red
        self.cos_cache = {}

    # elements: (tuple of ints of length D, positive int denominator), normalised
    def norm(self, v, d):
        g = d
        for x in v:
            if g == 1:
                break
            g = gcd(g, x)
        if d < 0:
            g = -g
        return (tuple(x // g for x in v), d // g)

    def from_exponents(self, terms, d=1):
        """sum of c * zeta^e over (c, e), divided by d."""
        acc = [0] * self.D
        for c, e in terms:
            r = self.red[e % self.n]
            for i in range(self.D):
                if r[i]:
                    acc[i] += c * r[i]
        return self.norm(acc, d)

    def const(self, q):
        q = Fr(q)
        return self.from_exponents([(q.numerator, 0)], q.denominator)

    def cos(self, a):
        """cos(a w), w = 2 pi/n."""
        return self.from_exponents([(1, a), (1, -a)], 2)

    def sin(self, a):
        """sin(a w) = (zeta^a - zeta^-a)/(2i), and 1/i = zeta^(3n/4)."""
        q = 3 * self.n // 4
        return self.from_exponents([(1, a + q), (-1, -a + q)], 2)

    def add(self, x, y):
        (u, a), (v, b) = x, y
        return self.norm([ui * b + vi * a for ui, vi in zip(u, v)], a * b)

    def neg(self, x):
        return (tuple(-u for u in x[0]), x[1])

    def sub(self, x, y):
        return self.add(x, self.neg(y))

    def mul(self, x, y):
        (u, a), (v, b) = x, y
        D, n = self.D, self.n
        conv = [0] * (2 * D - 1)
        for i, ui in enumerate(u):
            if ui:
                for j, vj in enumerate(v):
                    if vj:
                        conv[i + j] += ui * vj
        acc = list(conv[:D])
        for e in range(D, 2 * D - 1):
            c = conv[e]
            if c:
                r = self.red[e % n]
                for i in range(D):
                    if r[i]:
                        acc[i] += c * r[i]
        return self.norm(acc, a * b)

    def sum(self, xs):
        out = self.const(0)
        for x in xs:
            out = self.add(out, x)
        return out

    def is_zero(self, x):
        return all(c == 0 for c in x[0])

    def conj(self, x):
        u, d = x
        return self.from_exponents([(c, -e) for e, c in enumerate(u) if c], d)

    def enclose(self, x, p):
        """Rigorous enclosure of the real number x (x must be real)."""
        u, d = x
        lo = hi = Fr(0)
        for e, c in enumerate(u):
            if c:
                cl, ch = cos_pi_frac(2 * e, self.n, p)
                if c > 0:
                    lo += c * cl
                    hi += c * ch
                else:
                    lo += c * ch
                    hi += c * cl
        return lo / d, hi / d

    def sign(self, x):
        """Exact sign of a real element: 0 by the identity test, otherwise by
        enclosures of increasing precision."""
        if not self.is_zero(self.sub(x, self.conj(x))):
            raise CheckFailure("element is not real")
        if self.is_zero(x):
            return 0
        p = 96
        while p <= 4096:
            lo, hi = self.enclose(x, p)
            if lo > 0:
                return 1
            if hi < 0:
                return -1
            p *= 2
        raise CheckFailure("sign undecided")


def pi_str(a, L, fn):
    """Render fn(a w), w = pi/(2L), as a string such as cos(3pi/7); a reduced to (-pi, pi]."""
    a = a % (4 * L)
    if a > 2 * L:
        a -= 4 * L
    if fn == "cos":
        a = abs(a)
    fr = Fr(a, 2 * L)
    if fr == 0:
        return "1" if fn == "cos" else "0"
    num = "" if abs(fr.numerator) == 1 else str(abs(fr.numerator))
    sign = "-" if fr < 0 else ""
    den = "" if fr.denominator == 1 else f"/{fr.denominator}"
    return f"{fn}({sign}{num}pi{den})"


def fmt_up(fr, digits=30):
    """Decimal digits of a Fraction rounded up (for upper ends of enclosures)."""
    t = Fr(fmt(fr, digits))
    if t < fr:
        t += Fr(1, 10 ** digits)
    return fmt(t, digits)


def fmt(fr, digits=30):
    """Decimal digits of a Fraction (truncated), for printing only."""
    s = "-" if fr < 0 else ""
    fr = abs(fr)
    ip = fr.numerator // fr.denominator
    frac = fr - ip
    ds = (frac.numerator * 10 ** digits) // frac.denominator
    return f"{s}{ip}.{str(ds).zfill(digits)}"

# ----------------------------------------------------------------------------
# Published formulas (outer m = M, inner n = N), as field elements num/den
# ----------------------------------------------------------------------------


def published_value(F, N, M, L):
    """Returns (case name, [(num, den), ...] candidates, index of the selected
    one, description). All angles are written in units of w = pi/(2L)."""
    pi_w = 2 * L

    def c(frac):  # cos(pi * frac)
        a = Fr(frac) * pi_w
        ensure(a.denominator == 1, "angle is not a multiple of pi/(2L)")
        return F.cos(int(a))

    def s(frac):
        a = Fr(frac) * pi_w
        ensure(a.denominator == 1, "angle is not a multiple of pi/(2L)")
        return F.sin(int(a))
    one = F.const(1)
    if gcd(N, M) > 1:
        return ("common divisor (Dilworth-Mane Eq. (3.1), Thm 4.5)", [(c(Fr(1, L)), one)], 0,
                f"cos(pi/{L})")
    m, n = M, N
    if m == 3:
        num = F.add(c(Fr(1, n)), F.mul(F.const(2), c(Fr(1, 3 * n))))
        return ("outer triangle (Dilworth-Mane Eq. (6.1))", [(num, F.const(3))], 0,
                f"(cos(pi/{n}) + 2 cos(pi/{3*n}))/3")
    if m == 4:
        return ("outer square (Dilworth-Mane Eq. (8.1), after Dureisseix)",
                [(F.mul(c(Fr(1, 2 * n)), c(Fr(1, 4 * n))), one)], 0,
                f"cos(pi/{2*n}) cos(pi/{4*n})")
    if n == 3:
        eta = Fr(-1, 3) if m % 3 == 1 else Fr(1, 3)
        ce = c(Fr(1, 3 * m) + eta)
        num = F.mul(c(Fr(1, m)), F.add(c(Fr(1, 3 * m)), ce))
        den = F.add(c(Fr(1, m)), ce)
        return ("inner triangle (Dilworth-Mane Eq. (5.1))", [(num, den)], 0,
                f"cos(pi/{m}) (cos(pi/{3*m}) + cos(pi/{3*m}{'-' if eta < 0 else '+'}pi/3)) / "
                f"(cos(pi/{m}) + cos(pi/{3*m}{'-' if eta < 0 else '+'}pi/3))")
    if n == 4:
        sm, cm, qm = s(Fr(1, 2 * m)), c(Fr(1, 2 * m)), c(Fr(1, 4 * m))
        if m % 4 == 1:
            sv = (F.add(c(Fr(1, m)), sm), F.add(cm, sm))
            aa = (F.mul(F.sub(one, sm), F.add(cm, sm)), qm)
        else:
            sv = (F.sub(c(Fr(1, m)), sm), F.sub(cm, sm))
            aa = (F.mul(F.add(one, sm), F.sub(cm, sm)), qm)
        sel = sv if m in (5, 9) else aa
        # B = cos(pi/m) / rho_sel
        return ("inner square (Dilworth-Mane Eqs. (7.2)-(7.4), Prop. 7.3)",
                [(F.mul(c(Fr(1, m)), sel[1]), sel[0])], 0,
                "cos(pi/m)/rho_sv" if m in (5, 9) else "cos(pi/m)/rho_aa")
    # coprime, m, n >= 5: Cynamon's Definition (Dilworth-Mane Section 9)
    a = [a for a in range(1, (m + 1) // 2) if (n * a) % m in (1, m - 1)][0]
    eps = 1 if (n * a) % m == 1 else -1
    uu = (n * a - eps) // m
    x, y = Fr(m, 4 * a), Fr(n, 4 * uu)
    mu = min(k for k in range(-2, 100) if k <= x <= k + 1 and k <= y <= k + 1)
    nu = min(k for k in range(-2, 100) if k - Fr(1, 2) <= x <= k + Fr(1, 2) and k - Fr(1, 2) <= y <= k + Fr(1, 2))
    alpha = Fr(a, m)          # times pi
    hh = Fr(1, m * n)         # times pi

    def B(p, q):
        num = F.sub(F.mul(c(p * alpha), c(q * hh)), F.mul(c(q * alpha), c(p * hh)))
        den = F.sub(c(p * alpha), c(q * alpha))
        return (num, den)
    if mu == 0:
        return (f"coprime m,n>=5, mu=0 (a={a}, u={uu})", [B(1, 3)], 0, "B_{1,3}")
    E, O = (2 * mu, 2 * mu + 2), (2 * nu - 1, 2 * nu + 1)
    return (f"coprime m,n>=5 (a={a}, u={uu}, mu={mu}, nu={nu})", [B(*E), B(*O)], None,
            f"min(B_{E}, B_{O})")

# ----------------------------------------------------------------------------
# The closed forms printed on the page for the listed pairs
# ----------------------------------------------------------------------------
# rho* (container inradius for a piece of circumradius 1), as (numerator, denominator)
# built from cos(pi a/b) and sin(pi a/b); each is checked as an exact identity
# num * S = den * P(theta*) in the field.
SIMPLE_RHO = {
    "3/7": (lambda c, s: (c(1, 7) * (c(1, 21) + c(2, 7)), c(1, 7) + c(2, 7))),
    "4/7": (lambda c, s: (c(1, 7) * c(1, 28), (1 + s(1, 14)) * (c(1, 14) - s(1, 14)))),
    "5/7": (lambda c, s: (c(3, 7) * c(3, 35) + c(2, 7) * c(1, 35), c(3, 7) + c(2, 7))),
    "6/7": (lambda c, s: (c(3, 7) * c(5, 42) + c(2, 7) * c(1, 14), c(3, 7) + c(2, 7))),
    "7/3": (lambda c, s: (c(1, 7) + 2 * c(1, 21), 3)),
    "7/4": (lambda c, s: (c(1, 14) * c(1, 28), 1)),
    "7/5": (lambda c, s: (c(2, 5) * c(3, 35) + c(1, 5) * c(1, 35), c(2, 5) + c(1, 5))),
    "7/6": (lambda c, s: (c(1, 14) * c(1, 42), 1)),
    "8/3": (lambda c, s: (c(1, 8) + 2 * c(1, 24), 3)),
    "7/8": (lambda c, s: (c(1, 14) * c(1, 56), 1)),
    "8/7": (lambda c, s: (c(3, 7) * c(5, 56) + c(2, 7) * c(3, 56), c(3, 7) + c(2, 7))),
}

# the score s* (container side for a piece of side 1), as printed on the page
SIMPLE_SCORE = {
    "3/7": lambda c, s, r2, r3: 2 * s(1, 7) * (c(1, 21) + c(2, 7)) / (r3 * (c(1, 7) + c(2, 7))),
    "4/7": lambda c, s, r2, r3: r2 * s(1, 7) * c(1, 28) / ((1 + s(1, 14)) * (c(1, 14) - s(1, 14))),
    "5/7": lambda c, s, r2, r3: (s(1, 7) / (c(1, 7) * s(1, 5)) * (c(3, 7) * c(3, 35) + c(2, 7) * c(1, 35))
                                 / (c(3, 7) + c(2, 7))),
    "6/7": lambda c, s, r2, r3: (2 * s(1, 7) / c(1, 7) * (c(3, 7) * c(5, 42) + c(2, 7) * c(1, 14))
                                 / (c(3, 7) + c(2, 7))),
    "7/3": lambda c, s, r2, r3: (c(1, 7) + 2 * c(1, 21)) / (r3 * s(1, 7)),
    "7/4": lambda c, s, r2, r3: c(1, 28) / (2 * s(1, 14)),
    "7/5": lambda c, s, r2, r3: (s(1, 5) / (c(1, 5) * s(1, 7)) * (c(2, 5) * c(3, 35) + c(1, 5) * c(1, 35))
                                 / (c(2, 5) + c(1, 5))),
    "7/6": lambda c, s, r2, r3: c(1, 42) / (2 * r3 * s(1, 14)),
    "8/3": lambda c, s, r2, r3: (c(1, 8) + 2 * c(1, 24)) / (r3 * s(1, 8)),
    "7/8": lambda c, s, r2, r3: s(1, 8) / c(1, 8) * c(1, 56) / (2 * s(1, 14)),
    "8/7": lambda c, s, r2, r3: (s(1, 7) / (c(1, 7) * s(1, 8)) * (c(3, 7) * c(5, 56) + c(2, 7) * c(3, 56))
                                 / (c(3, 7) + c(2, 7))),
}


class FE:
    """Field element wrapper with operators, for the closed forms above."""
    def __init__(self, F, x):
        self.F, self.x = F, x

    def _w(self, o):
        return o if isinstance(o, FE) else FE(self.F, self.F.const(o))

    def __add__(self, o):
        return FE(self.F, self.F.add(self.x, self._w(o).x))
    __radd__ = __add__

    def __sub__(self, o):
        return FE(self.F, self.F.sub(self.x, self._w(o).x))

    def __rsub__(self, o):
        return FE(self.F, self.F.sub(self._w(o).x, self.x))

    def __mul__(self, o):
        return FE(self.F, self.F.mul(self.x, self._w(o).x))
    __rmul__ = __mul__


class IV:
    """Rational interval with outward-correct operations (exact Fractions)."""
    def __init__(self, lo, hi=None):
        self.lo, self.hi = Fr(lo), Fr(lo if hi is None else hi)
        ensure(self.lo <= self.hi, "interval with lo > hi")

    def _w(self, o):
        return o if isinstance(o, IV) else IV(o)

    def __add__(self, o):
        o = self._w(o)
        return IV(self.lo + o.lo, self.hi + o.hi)
    __radd__ = __add__

    def __sub__(self, o):
        o = self._w(o)
        return IV(self.lo - o.hi, self.hi - o.lo)

    def __rsub__(self, o):
        return self._w(o) - self

    def __mul__(self, o):
        o = self._w(o)
        ps = [self.lo * o.lo, self.lo * o.hi, self.hi * o.lo, self.hi * o.hi]
        return IV(min(ps), max(ps))
    __rmul__ = __mul__

    def __truediv__(self, o):
        o = self._w(o)
        ensure(o.lo > 0 or o.hi < 0, "division by an interval containing 0")
        return self * IV(1 / o.hi, 1 / o.lo)

    def __rtruediv__(self, o):
        return self._w(o) / self


def check_simple_forms(key, F, L, S, P_star, s_lo, s_hi):
    """Exact identity for rho*, rigorous 40-digit agreement for the score."""
    def c(a, b):          # cos(pi a/b) in the field
        x = Fr(a, b) * 2 * L
        ensure(x.denominator == 1, "closed-form angle is not a multiple of pi/(2L)")
        return FE(F, F.cos(int(x)))

    def s(a, b):
        x = Fr(a, b) * 2 * L
        ensure(x.denominator == 1, "closed-form angle is not a multiple of pi/(2L)")
        return FE(F, F.sin(int(x)))
    num, den = SIMPLE_RHO[key](c, s)
    num, den = FE(F, F.const(0)) + num, FE(F, F.const(0)) + den
    ensure(F.sign(den.x) != 0, f"{key}: closed form of rho* has a zero denominator")
    ensure(F.is_zero(F.sub(F.mul(num.x, S), F.mul(den.x, P_star))), f"{key}: closed form of rho* differs")
    p = 200
    ci = lambda a, b: IV(*cos_pi_frac(a, b, p))
    si = lambda a, b: IV(*cos_pi_frac(b - 2 * a, 2 * b, p))      # sin(pi a/b) = cos(pi/2 - pi a/b)
    r2, r3 = 2 * ci(1, 4), 2 * ci(1, 6)                          # sqrt 2, sqrt 3
    v = SIMPLE_SCORE[key](ci, si, r2, r3)
    ensure(v.hi - v.lo < Fr(1, 10 ** 40), f"{key}: enclosure of the closed form of the score is too wide")
    ensure(v.lo <= s_hi and s_lo <= v.hi, f"{key}: closed form of the score differs")

# ----------------------------------------------------------------------------
# One case
# ----------------------------------------------------------------------------


def is_int(x):
    return type(x) is int          # JSON integers only (not bool, not float)


def validate_certificate(cs):
    """Shape of a certificate: integer fields in range, theta_star an end of [0, pi/L]."""
    for f in ("N", "M", "L", "theta_star", "support", "vertices", "pins", "tight"):
        ensure(f in cs, f"certificate field {f} missing")
    N, M = cs["N"], cs["M"]
    ensure(is_int(N) and is_int(M) and N >= 3 and M >= 3 and N != M, "N, M must be integers >= 3, N != M")
    ensure(is_int(cs["L"]), "L must be an integer")
    ensure(is_int(cs["theta_star"]) and cs["theta_star"] in (0, 1),
           "theta_star must be 0 (theta* = 0) or 1 (theta* = pi/L)")
    ensure(isinstance(cs["support"], list) and isinstance(cs["vertices"], list), "support and vertices must be lists")
    ensure(all(is_int(j) and 0 <= j < M for j in cs["support"]), "a support side index is out of range")
    ensure(all(is_int(k) and 0 <= k < N for k in cs["vertices"]), "a support vertex index is out of range")
    ensure(len(set(cs["support"])) == len(cs["support"]), "support sides must be distinct")

    def pair_ok(p):
        return (isinstance(p, list) and len(p) == 2 and is_int(p[0]) and is_int(p[1])
                and 0 <= p[0] < M and 0 <= p[1] < N)
    ensure(isinstance(cs["pins"], list) and len(cs["pins"]) == 2 and all(pair_ok(p) for p in cs["pins"]),
           "pins must be two (side, vertex) pairs in range")
    ensure(isinstance(cs["tight"], list) and all(pair_ok(p) for p in cs["tight"]),
           "tight contacts must be (side, vertex) pairs in range")


def check_case(cs, log):
    validate_certificate(cs)
    N, M, L = cs["N"], cs["M"], cs["L"]
    ensure(L == N * M // gcd(N, M), "L is not lcm(N, M)")
    n = 4 * L
    F = Field(n)
    ensure((4 * L) % M == 0 and (4 * L) % N == 0, "4L is not a multiple of M and of N")
    phi = lambda j: -L + 4 * L * j // M                 # normal angle, units of w
    alpha = lambda q, k: q + L + 4 * L * k // N         # vertex angle at theta = q w
    q_star = 2 * cs["theta_star"]
    q_oth = 2 - q_star
    cvk = lambda j, k, q: F.cos(alpha(q, k) - phi(j))   # <v_k(theta), u_j>

    js, ks = cs["support"], cs["vertices"]
    ensure(len(js) == len(ks) and len(js) in (2, 3), "support and vertices must have equal length, 2 or 3")
    ensure(all(0 <= j < M for j in js) and all(0 <= k < N for k in ks), "a support side or vertex index is out of range")
    # (C1) weights and balance
    if len(js) == 3:
        a, b, c = js
        ensure(a < b < c, "a triple support must be strictly increasing")
        lam = [F.sin(phi(c) - phi(b)), F.sin(phi(a) - phi(c)), F.sin(phi(b) - phi(a))]
        for x in lam:
            ensure(F.sign(x) == 1, "a weight is not positive")
    else:
        a, b = js
        ensure(phi(b) - phi(a) == 2 * L, "pair is not antipodal")
        lam = [F.const(1), F.const(1)]
    bx = F.sum(F.mul(l, F.cos(phi(j))) for l, j in zip(lam, js))
    by = F.sum(F.mul(l, F.sin(phi(j))) for l, j in zip(lam, js))
    ensure(F.is_zero(bx) and F.is_zero(by), "weights are not balanced")
    # (C2) endpoint values
    S = F.sum(lam)
    P_star = F.sum(F.mul(l, cvk(j, k, q_star)) for l, j, k in zip(lam, js, ks))
    P_oth = F.sum(F.mul(l, cvk(j, k, q_oth)) for l, j, k in zip(lam, js, ks))
    ensure(F.sign(S) == 1, "the weight sum S is not positive")
    ensure(F.sign(P_star) == 1, "g(theta*) is not positive")
    ensure(F.sign(F.sub(P_oth, P_star)) == 1, "the other endpoint is not larger")
    # (C3) the packing
    (j1, k1), (j2, k2) = cs["pins"]
    det = F.sin(phi(j2) - phi(j1))
    co1, s1, co2, s2 = F.cos(phi(j1)), F.sin(phi(j1)), F.cos(phi(j2)), F.sin(phi(j2))
    ensure(F.is_zero(F.sub(det, F.sub(F.mul(co1, s2), F.mul(s1, co2)))), "pin determinant identity fails")
    sd = F.sign(det)
    ensure(sd != 0, "pins have parallel normals")
    c1, c2 = cvk(j1, k1, q_star), cvk(j2, k2, q_star)
    r1, r2 = F.sub(P_star, F.mul(S, c1)), F.sub(P_star, F.mul(S, c2))   # S (rho - c_i)
    Tx = F.sub(F.mul(r1, s2), F.mul(r2, s1))                              # S det t*_x
    Ty = F.sub(F.mul(r2, co1), F.mul(r1, co2))                            # S det t*_y
    Sdet = F.mul(S, det)
    zeros = []
    min_slack = None          # rigorous lower bound (Fraction) of the smallest non-zero slack
    for j in range(M):
        cj, sj = F.cos(phi(j)), F.sin(phi(j))
        tu = F.add(F.mul(Tx, cj), F.mul(Ty, sj))                          # S det <t*, u_j>
        for k in range(N):
            delta = F.sub(F.sub(F.mul(det, P_star), tu), F.mul(Sdet, cvk(j, k, q_star)))
            sg = F.sign(delta) * sd     # sign of the slack rho* - <t* + v_k, u_j>
            ensure(sg >= 0, f"constraint (side {j}, vertex {k}) violated")
            if sg == 0:
                zeros.append([j, k])
            else:
                lo, hi = F.enclose(delta, 64)
                dl, dh = F.enclose(Sdet, 64)
                # slack = delta / Sdet > 0; lower bound from the enclosures
                # both enclosures exclude 0 (the slack's sign is already decided), so the
                # smallest of the four quotients is a lower bound for delta / Sdet
                ensure((lo > 0 or hi < 0) and (dl > 0 or dh < 0), "enclosure too wide")
                v = min(lo / dl, lo / dh, hi / dl, hi / dh)
                ensure(v > 0, "slack lower bound is not positive")
                min_slack = v if min_slack is None else min(min_slack, v)
    ensure(sorted(zeros) == sorted(cs["tight"]), f"tight set differs: {zeros}")
    # value and decimals (rigorous enclosure of the score)
    p = 200
    Pl, Ph = F.enclose(P_star, p)
    Sl, Sh = F.enclose(S, p)
    sMl, sMh = cos_pi_frac(L - 2 * L // M, 2 * L, p)        # sin(pi/M) = cos(pi/2 - pi/M)
    cMl, cMh = cos_pi_frac(2 * L // M, 2 * L, p)             # cos(pi/M)
    sNl, sNh = cos_pi_frac(L - 2 * L // N, 2 * L, p)        # sin(pi/N)
    rho_lo, rho_hi = Pl / Sh, Ph / Sl
    s_lo = rho_lo * sMl / (cMh * sNh)
    s_hi = rho_hi * sMh / (cMl * sNl)
    ensure(s_hi - s_lo < Fr(1, 10 ** 40), "enclosure of the score is too wide")
    # translation t* in site units (piece side 1): R t*, R = 1/(2 sin(pi/N))
    Txl, Txh = F.enclose(Tx, 120)
    Tyl, Tyh = F.enclose(Ty, 120)
    Dl, Dh = F.enclose(Sdet, 120)
    R = 1 / (2 * math.sin(math.pi / N))
    tx = float((Txl + Txh) / 2) / float((Dl + Dh) / 2) * R
    ty = float((Tyl + Tyh) / 2) / float((Dl + Dh) / 2) * R
    # (C4) published formula
    name, cands, sel, desc = published_value(F, N, M, L)
    matches = []
    for i, (num, den) in enumerate(cands):
        ensure(F.sign(den) != 0, "a published formula has a zero denominator")
        if F.is_zero(F.sub(F.mul(num, S), F.mul(den, P_star))):
            matches.append(i)
    ensure(len(matches) == 1, f"published formula does not match: {matches}")
    if sel is None:   # min of two candidates: the other must be strictly larger
        other = 1 - matches[0]
        num, den = cands[other]
        # other/1 > P/S  <=>  sign(num S - den P) * sign(den S) > 0
        ensure(F.sign(F.sub(F.mul(num, S), F.mul(den, P_star))) * F.sign(F.mul(den, S)) == 1, "the other published candidate is not strictly larger")
    elif matches[0] != sel:
        raise CheckFailure("published formula selects another candidate")
    # human-readable certificate formula: rho* = sum lambda_i cos(A_i) / sum lambda_i
    if len(js) == 3:
        a, b, c = js
        lam_s = [pi_str(phi(c) - phi(b), L, "sin"), pi_str(phi(a) - phi(c), L, "sin"),
                 pi_str(phi(b) - phi(a), L, "sin")]
        cos_s = [pi_str(alpha(q_star, k) - phi(j), L, "cos") for j, k in zip(js, ks)]
        formula = ("(" + " + ".join(f"{l} {c}" for l, c in zip(lam_s, cos_s)) + ") / ("
                   + " + ".join(lam_s) + ")")
    else:
        cos_s = [pi_str(alpha(q_star, k) - phi(j), L, "cos") for j, k in zip(js, ks)]
        formula = f"({cos_s[0]} + {cos_s[1]}) / 2"
    ml, mh = F.enclose(F.sub(P_oth, P_star), 64)
    margin = float((ml + mh) / 2) / float((Sl + Sh) / 2) * math.tan(math.pi / M) / math.sin(math.pi / N)
    key = f"{N}/{M}"
    simple = key in SIMPLE_RHO
    if simple:
        check_simple_forms(key, F, L, S, P_star, s_lo, s_hi)
    res = {
        "N": N, "M": M, "P": 1, "role": cs["role"],
        "page_closed_forms_checked": simple,
        "certificate_formula_rho": formula,
        "endpoint_margin_score_units": margin,
        "score_lower_30": fmt(s_lo), "score_upper_30": fmt_up(s_hi),
        "score_float": float((s_lo + s_hi) / 2),
        "rho_star_30": fmt(rho_lo), "rho_star_upper_30": fmt_up(rho_hi, 30),
        "weights_float": [float(sum(F.enclose(l, 64)) / 2) for l in lam],
        "a_float": [float(sum(F.enclose(cvk(j, k, q_star), 64)) / 2) for j, k in zip(js, ks)],
        "theta_star": "0" if cs["theta_star"] == 0 else f"pi/{L}",
        "site_pose": {"x": tx, "y": ty, "theta": 0.0 if cs["theta_star"] == 0 else math.pi / L,
                      "container_phi": 0.0, "container_center": [0.0, 0.0]},
        "tight": zeros, "min_other_slack_circumradius_units": float(min_slack),
        "min_other_slack_floor4": fmt(min_slack, 4),
        "center_x_exactly_zero": F.is_zero(Tx),
        "published_case": name, "published_formula": desc,
        "published_candidate_matched": matches[0],
        "field": f"Q(zeta_{n}), degree {F.D}",
    }
    log(f"{N}/{M}: OK  s* = {fmt(s_lo, 25)}...  theta* = {res['theta_star']}, "
        f"{len(zeros)} tight, published formula [{name}] matches; field degree {F.D}")
    return res

# ----------------------------------------------------------------------------
# Comparison with data/records.json and the frozen site snapshot (remarks only)
# ----------------------------------------------------------------------------


def compare_records(results, log):
    path = os.path.join(ROOT, "data", "records.json")
    recs = {(r["N"], r["M"], r["P"]): r for r in json.load(open(path))["records"]}
    out = []
    for r in results:
        rec = recs.get((r["N"], r["M"], 1))
        s_lo = Fr(r["score_lower_30"])
        if rec is None:
            out.append((r["N"], r["M"], None, None, "no record"))
            continue
        v = Fr(repr(rec["value"])) if isinstance(rec["value"], float) else Fr(rec["value"])
        prec = rec.get("display_precision", 6)
        if rec["status"] in ("proven", "trivial_tiling"):
            # a published value rounds or truncates: it must be within one unit of its last digit
            ok = abs(v - s_lo) <= Fr(1, 10 ** prec)
            verdict = "agrees (proven value)" if ok else "DISAGREES with proven value"
        else:
            # a best-known value comes from a valid packing: it cannot be below the optimum
            # (beyond the float tolerance 1e-9 of the importers' validity check)
            # (beyond the float tolerance 1e-9 of the importers' validity check, or one unit of
            # the last printed digit when the source truncates, as Friedman's "4.38541+")
            truncated = str(rec.get("display", "")).endswith("+")
            tol = Fr(1, 10 ** prec) if truncated else Fr(1, 10 ** 9)
            ok = v >= s_lo - tol
            if v >= s_lo:
                verdict = f"best known value is {float(v - s_lo):.3e} above the optimum"
            elif ok:
                verdict = (f"best known value {rec.get('display')} is the optimum truncated to "
                           f"{prec} decimals")
            else:
                verdict = "BELOW the proven optimum"
        ensure(ok, f"{r['N']}/{r['M']}: {verdict}")
        out.append((r["N"], r["M"], rec["status"], rec["value"], verdict))
        log(f"  records.json {r['N']}/{r['M']}/1: {rec['status']} {rec['value']} -> {verdict}")
    snap = os.path.join(HERE, "site-snapshot.json")
    if os.path.exists(snap):
        site = json.load(open(snap))
        for r in results:
            key = f"{r['N']}/{r['M']}"
            if key in site["site_best"]:
                v = Fr(repr(site["site_best"][key]))
                diff = v - Fr(r["score_lower_30"])
                # the site's validity check allows overlaps of 1e-9 (docs/ARCHITECTURE.md);
                # a valid site packing cannot be below the optimum by more than that
                ensure(diff > -Fr(1, 10 ** 8), f"{key}: site value far below the optimum")
                log(f"  site snapshot {key}/1: {site['site_best'][key]!r} -> "
                    f"{float(diff):+.3e} relative to the optimum")
                r["site_snapshot_minus_optimum"] = float(diff)
    return out

# ----------------------------------------------------------------------------
# The page: every table row "| N/M/1 | ..." must agree with the computed data
# ----------------------------------------------------------------------------
PAGE = os.path.join(ROOT, "docs", "proofs", "one-piece.md")


class TexExpr:
    r"""Rigorous interval evaluation of the small LaTeX subset used in the page's
    closed forms: \dfrac \frac \tfrac {..}{..}, \cos \sin \tan of k\pi/m,
    \sqrt2, \sqrt3, \left( \right), ( ), + -, integers, \rho^* (juxtaposition
    is multiplication)."""
    TOK = re.compile(r"\\left\(|\\right\)|\\rho\^\*|\\[a-zA-Z]+|\d+|[{}()+\-]|\s+")

    def __init__(self, text, rho, p=200):
        self.toks = [t for t in self.TOK.findall(text) if not t.isspace()]
        ensure("".join(self.toks).replace(" ", "") == text.replace(" ", ""), f"untokenised text in {text!r}")
        self.i, self.rho, self.p = 0, rho, p

    def peek(self):
        return self.toks[self.i] if self.i < len(self.toks) else None

    def take(self, t=None):
        tok = self.peek()
        ensure(t is None or tok == t, f"expected {t}, got {tok}")
        self.i += 1
        return tok

    def parse(self):
        v = self.expr()
        ensure(self.peek() is None, f"trailing tokens {self.toks[self.i:]}")
        return v

    def expr(self):
        v = self.term()
        while self.peek() in ("+", "-"):
            op = self.take()
            w = self.term()
            v = v + w if op == "+" else v - w
        return v

    def term(self):
        v = self.factor()
        while self.peek() not in (None, "+", "-", "}", ")", "\\right)"):
            v = v * self.factor()
        return v

    def angle(self):
        r"""\frac{k\pi}{m} as the fraction k/m (times pi)."""
        self.take()                       # \frac or \tfrac
        self.take("{")
        k = int(self.take()) if self.peek().isdigit() else 1
        self.take("\\pi")
        self.take("}")
        self.take("{")
        m = int(self.take())
        self.take("}")
        return Fr(k, m)

    def factor(self):
        t = self.peek()
        if t.isdigit():
            return IV(int(self.take()))
        if t in ("\\dfrac", "\\frac", "\\tfrac"):
            self.take()
            self.take("{")
            a = self.expr()
            self.take("}")
            self.take("{")
            b = self.expr()
            self.take("}")
            return a / b
        if t in ("\\cos", "\\sin", "\\tan"):
            self.take()
            q = self.angle()
            c = IV(*cos_pi_frac(q.numerator, q.denominator, self.p))
            sn = IV(*cos_pi_frac(q.denominator - 2 * q.numerator, 2 * q.denominator, self.p))
            return c if t == "\\cos" else sn if t == "\\sin" else sn / c
        if t == "\\sqrt":
            self.take()
            d = int(self.take())
            ensure(d in (2, 3), "only sqrt2 and sqrt3 are supported")
            return 2 * IV(*cos_pi_frac(1, 4 if d == 2 else 6, self.p))
        if t in ("\\left(", "("):
            self.take()
            v = self.expr()
            self.take("\\right)" if t == "\\left(" else ")")
            return v
        if t == "\\rho^*":
            self.take()
            return self.rho
        raise CheckFailure(f"unexpected token {t}")


def tex_value(cell, rho):
    m = re.fullmatch(r"\$(.*)\$", cell.strip())
    ensure(m, f"not a formula: {cell}")
    return TexExpr(m.group(1), rho).parse()


def check_page(results, certs, log):
    text = open(PAGE).read()
    res = {f"{r['N']}/{r['M']}": r for r in results}
    cer = {f"{c['N']}/{c['M']}": c for c in certs}
    lines = text.splitlines()
    counts = []
    i = 0
    while i < len(lines):
        if lines[i].startswith("| Problem") and i + 1 < len(lines) and lines[i + 1].startswith("|---"):
            head = [c.strip() for c in lines[i].strip().strip("|").split("|")]
            i += 2
            n = 0
            while i < len(lines) and lines[i].startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                ensure(len(cells) == len(head), f"row has {len(cells)} cells: {lines[i]}")
                m = re.fullmatch(r"(\d+)/(\d+)/1", cells[0])
                ensure(m, f"bad problem cell {cells[0]}")
                key = f"{m.group(1)}/{m.group(2)}"
                ensure(key in res, f"page row {key} has no computed result")
                check_row(dict(zip(head, cells)), res[key], cer[key])
                n += 1
                i += 1
            counts.append(n)
        else:
            i += 1
    ensure(counts == [11, 11, 11, 11, 19, 60], f"unexpected page tables {counts}")
    log(f"page docs/proofs/one-piece.md: {sum(counts)} table rows agree with the computed data")


def pairs_text(lst):
    return ", ".join(f"({a}, {b})" for a, b in lst)


def check_row(row, r, c):
    s_lo, s_hi = Fr(r["score_lower_30"]), Fr(r["score_upper_30"])
    rho = IV(Fr(r["rho_star_30"]), Fr(r["rho_star_upper_30"]))
    key = f"{r['N']}/{r['M']}"
    for col, cell in row.items():
        if col == "Problem":
            continue
        if col == "$s(N, M)$":
            if re.fullmatch(r"\d+\.\d+", cell):
                d = len(cell.split(".")[1])
                v = Fr(cell)
                ensure(v - Fr(1, 2 * 10 ** d) <= s_hi and s_lo <= v + Fr(1, 2 * 10 ** d), f"{key}: s = {cell}")
            else:
                v = tex_value(cell, rho)
                ensure(v.lo <= s_hi and s_lo <= v.hi and v.hi - v.lo < Fr(1, 10 ** 25), f"{key}: s formula")
        elif col == "$\\rho^*$":
            v = tex_value(cell, rho)
            ensure(v.lo <= rho.hi and rho.lo <= v.hi and v.hi - v.lo < Fr(1, 10 ** 25), f"{key}: rho formula")
        elif col == "$\\theta^*$":
            want = "$0$" if c["theta_star"] == 0 else f"$\\pi/{c['L']}$"
            ensure(cell == want, f"{key}: theta* {cell}")
        elif col == "$L$":
            ensure(int(cell) == c["L"], f"{key}: L")
        elif col == "support $(j, k)$":
            ensure(cell == pairs_text(zip(c["support"], c["vertices"])), f"{key}: support")
        elif col == "weights $\\lambda$":
            vals = [tex_value(x, rho) for x in cell.split(", ")]
            ensure(len(vals) == len(r["weights_float"]), f"{key}: number of weights")
            for v, w in zip(vals, r["weights_float"]):
                ensure(abs(float(v.lo) - w) < 1e-12, f"{key}: weights")
        elif col == "$a_{jk}(\\theta^*)$":
            vals = [tex_value(x, rho) for x in cell.split(", ")]
            ensure(len(vals) == len(r["a_float"]), f"{key}: number of values a_jk")
            for v, w in zip(vals, r["a_float"]):
                ensure(abs(float(v.lo) - w) < 1e-12, f"{key}: a values")
        elif col == "margin":
            ensure(abs(float(cell) - r["endpoint_margin_score_units"]) <= 0.006 * r["endpoint_margin_score_units"], f"{key}: margin {cell}")
        elif col == "pins":
            ensure(cell == pairs_text(c["pins"]), f"{key}: pins")
        elif col == "contacts":
            ensure(cell == pairs_text(sorted(r["tight"])), f"{key}: contacts")
        elif col in ("$x$", "$y$"):
            d = len(cell.split(".")[1])
            v = r["site_pose"]["x" if col == "$x$" else "y"]
            ensure(abs(float(cell) - v) <= 0.5 * 10 ** -d + 1e-15, f"{key}: {col}")
            if col == "$x$" and r["center_x_exactly_zero"]:
                ensure(float(cell) == 0.0, f"{key}: x must be printed as 0 when the centre is exactly on the axis")
        elif col == "other slack $\\ge$":
            ensure(cell == r["min_other_slack_floor4"], f"{key}: slack {cell}")
        elif col == "record":
            path = os.path.join(ROOT, "data", "records.json")
            recs = {(q["N"], q["M"], q["P"]): q for q in json.load(open(path))["records"]}
            ensure(cell == recs[(r["N"], r["M"], 1)]["display"], f"{key}: record")
        elif col == "published case":
            case = r["published_case"]
            want = "coprime, $N, M \\ge 5$" if case.startswith("coprime") else case.split(" (")[0]
            ensure(cell == want, f"{key}: published case {cell}")
        elif col == "literature":
            want = "[Cy26]" if r["published_case"].startswith("coprime") else "[DM10]"
            ensure(cell == want, f"{key}: literature {cell}")
        else:
            raise CheckFailure(f"unknown page column {col}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cert", default=os.path.join(HERE, "certificates.json"))
    ap.add_argument("--out", default=os.path.join(HERE, "results.json"))
    ap.add_argument("--only", default="", help="comma-separated N/M list")
    ap.add_argument("--no-page", action="store_true", help="skip the check of docs/proofs/one-piece.md")
    args = ap.parse_args()
    doc = json.load(open(args.cert))
    ensure(doc["format"] == "polypack-one-piece-certificates/1", "unknown certificate format")
    only = set(args.only.split(",")) if args.only else None
    results = []
    for cs in doc["cases"]:
        if only and f"{cs['N']}/{cs['M']}" not in only:
            continue
        results.append(check_case(cs, print))
    compare_records(results, print)
    full = not only and os.path.abspath(args.cert) == os.path.join(HERE, "certificates.json")
    if full and not args.no_page:
        check_page(results, doc["cases"], print)
    with open(args.out, "w") as fh:
        json.dump({"checker": "check_one_piece.py", "results": results}, fh, indent=1)
        fh.write("\n")
    print(f"all {len(results)} cases verified; wrote {args.out}")


if __name__ == "__main__":
    try:
        main()
    except CheckFailure as e:
        print("FAILED:", e)
        sys.exit(1)
