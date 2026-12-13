"""Rational interval arithmetic with outward rounding, and enclosures of pi,
cos(pi q) and sin(pi q) for rational q.

Standard library only. Every interval is a pair of Fractions [lo, hi] with
lo <= hi; every operation returns an interval that contains the exact result
for all arguments in the operand intervals. After each operation the
endpoints are rounded outward to the grid 2^-PREC, so denominators stay
bounded; rounding outward only enlarges the interval.

Angles are given in units of pi: q means the angle q*pi radians. Critical
points of cos(pi q) are the integers and those of sin(pi q) the half-integers,
so monotonicity is decided by exact rational comparisons.
"""

from fractions import Fraction as F
from math import floor, ceil
from functools import lru_cache

PREC = 200
_SCALE = 1 << PREC


def _down(x):
    """Largest multiple of 2^-PREC that is <= x."""
    x = F(x)
    return F(floor(x * _SCALE), _SCALE)


def _up(x):
    x = F(x)
    return F(ceil(x * _SCALE), _SCALE)


class I:
    __slots__ = ("lo", "hi")

    def __init__(self, lo, hi=None, exact=False):
        if hi is None:
            hi = lo
        lo, hi = F(lo), F(hi)
        if lo > hi:
            raise ValueError("empty interval %s > %s" % (lo, hi))
        if exact:
            self.lo, self.hi = lo, hi
        else:
            self.lo, self.hi = _down(lo), _up(hi)

    def __repr__(self):
        return "[%.17g, %.17g]" % (float(self.lo), float(self.hi))

    @staticmethod
    def cast(x):
        return x if isinstance(x, I) else I(F(x), F(x), exact=True)

    def __add__(self, o):
        o = I.cast(o)
        return I(self.lo + o.lo, self.hi + o.hi)

    __radd__ = __add__

    def __neg__(self):
        return I(-self.hi, -self.lo, exact=True)

    def __sub__(self, o):
        o = I.cast(o)
        return I(self.lo - o.hi, self.hi - o.lo)

    def __rsub__(self, o):
        return I.cast(o) - self

    def __mul__(self, o):
        o = I.cast(o)
        p = [self.lo * o.lo, self.lo * o.hi, self.hi * o.lo, self.hi * o.hi]
        return I(min(p), max(p))

    __rmul__ = __mul__

    def __truediv__(self, o):
        o = I.cast(o)
        if o.lo <= 0 <= o.hi:
            raise ZeroDivisionError("interval division by an interval containing 0")
        return self * I(1 / o.hi, 1 / o.lo)

    def __rtruediv__(self, o):
        return I.cast(o) / self

    def hull(self, o):
        o = I.cast(o)
        return I(min(self.lo, o.lo), max(self.hi, o.hi), exact=True)

    def width(self):
        return self.hi - self.lo


# ---------------------------------------------------------------- pi

def _atan_inv(m, terms):
    """Enclosure of arctan(1/m) for an integer m >= 2 by the alternating
    series sum_k (-1)^k / ((2k+1) m^(2k+1)); its terms decrease, so
    consecutive partial sums bracket the value."""
    s = F(0)
    sums = []
    for k in range(terms):
        s += F((-1) ** k, (2 * k + 1) * m ** (2 * k + 1))
        sums.append(s)
    a, b = sums[-1], sums[-2]
    return I(min(a, b), max(a, b))


def _make_pi():
    # Machin: pi = 16 arctan(1/5) - 4 arctan(1/239)
    p = 16 * _atan_inv(5, 60) - 4 * _atan_inv(239, 30)
    assert p.width() < F(1, 10 ** 55)
    return p


PI = _make_pi()


# ------------------------------------------------------ cos, sin at a point

def _taylor_cos_point(x, n=60):
    """Enclosure of cos(x) for a rational x with |x| <= 8: the Taylor
    polynomial of degree 2n-2, summed in rounded interval arithmetic, plus
    the Lagrange bound |x|^(2n)/(2n)! on the remainder."""
    x = F(x)
    assert abs(x) <= 8
    xx = I(x) * I(x)
    s = I(0)
    term = I(1)
    for k in range(n):
        s = s + term
        term = -(term * xx) / ((2 * k + 1) * (2 * k + 2))
    err = max(abs(term.lo), abs(term.hi))  # >= |x|^(2n)/(2n)!
    return I(s.lo - err, s.hi + err)


def _taylor_sin_point(x, n=60):
    x = F(x)
    assert abs(x) <= 8
    xx = I(x) * I(x)
    s = I(0)
    term = I(x)
    for k in range(n):
        s = s + term
        term = -(term * xx) / ((2 * k + 2) * (2 * k + 3))
    err = max(abs(term.lo), abs(term.hi))
    return I(s.lo - err, s.hi + err)


@lru_cache(maxsize=None)
def cospi_point(q):
    """Enclosure of cos(pi q) for a rational q with |q| <= 2."""
    q = F(q)
    x = PI * q  # interval containing pi*q
    mid = (x.lo + x.hi) / 2
    rad = (x.hi - x.lo) / 2
    c = _taylor_cos_point(mid)
    # |cos(y) - cos(mid)| <= |y - mid| <= rad for y in x
    return I(c.lo - rad, c.hi + rad)


@lru_cache(maxsize=None)
def sinpi_point(q):
    q = F(q)
    x = PI * q
    mid = (x.lo + x.hi) / 2
    rad = (x.hi - x.lo) / 2
    c = _taylor_sin_point(mid)
    return I(c.lo - rad, c.hi + rad)


def _reduce(q):
    """Return (q', k) with q = q' + 2k and q' in [-1, 1)."""
    q = F(q)
    k = floor((q + 1) / 2)
    return q - 2 * k, k


# --------------------------------------------------- cos, sin on intervals

def cospi(qi):
    """Enclosure of {cos(pi q) : q in qi} for a rational interval qi of
    width < 1 (in units of pi)."""
    qi = I.cast(qi)
    lo, hi = qi.lo, qi.hi
    assert hi - lo < 1
    # shift both ends by the same even integer so that lo is in [-1, 1)
    lo_r, k = _reduce(lo)
    hi_r = hi - 2 * k
    res = cospi_point(lo_r).hull(cospi_point(hi_r))
    # critical points of cos(pi q): integers. Interior ones give +-1.
    for m in range(floor(lo_r), ceil(hi_r) + 1):
        if lo_r <= m <= hi_r:
            res = res.hull(I(1 if m % 2 == 0 else -1))
    return I(max(res.lo, F(-1)), min(res.hi, F(1)), exact=True)


def sinpi(qi):
    """Enclosure of {sin(pi q) : q in qi}, width < 1."""
    qi = I.cast(qi)
    lo, hi = qi.lo, qi.hi
    assert hi - lo < 1
    lo_r, k = _reduce(lo)
    hi_r = hi - 2 * k
    res = sinpi_point(lo_r).hull(sinpi_point(hi_r))
    # critical points: half-integers m + 1/2; sin(pi(m+1/2)) = (-1)^m
    for m in range(floor(lo_r) - 1, ceil(hi_r) + 1):
        c = F(2 * m + 1, 2)
        if lo_r <= c <= hi_r:
            res = res.hull(I(1 if m % 2 == 0 else -1))
    return I(max(res.lo, F(-1)), min(res.hi, F(1)), exact=True)


def _selftest():
    import math
    for q in [F(0), F(1, 7), F(-3, 5), F(1, 2), F(5, 4), F(-1), F(19, 10)]:
        c = cospi(I(q))
        s = sinpi(I(q))
        assert c.lo <= F(math.cos(math.pi * q)) + F(1, 10 ** 12) and F(math.cos(math.pi * q)) - F(1, 10 ** 12) <= c.hi
        assert s.lo <= F(math.sin(math.pi * q)) + F(1, 10 ** 12) and F(math.sin(math.pi * q)) - F(1, 10 ** 12) <= s.hi
        assert c.width() < F(1, 10 ** 50) and s.width() < F(1, 10 ** 50)
    # exact values
    assert cospi(I(F(1, 3))).lo <= F(1, 2) <= cospi(I(F(1, 3))).hi
    assert sinpi(I(F(1, 6))).lo <= F(1, 2) <= sinpi(I(F(1, 6))).hi
    c = cospi(I(F(-1, 10), F(1, 10)))
    assert c.hi == 1
    s = sinpi(I(F(2, 5), F(3, 5)))
    assert s.hi == 1


if __name__ == "__main__":
    _selftest()
    print("qinterval self-test passed; pi in", PI)
