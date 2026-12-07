"""Rigorous interval enclosures, standard library only.

Two layers:

* `FP`: fixed-point intervals [lo, hi] / 2**K with integer endpoints, every operation rounded outward
  (floor for lower ends, ceiling for upper ends). Used for the constants that depend on N or M only:
  pi, sin, cos, tan and cot of pi/n, the areas of the pieces.
* `DI`: intervals of IEEE doubles (dyadic rationals), every operation widened outward by one unit in
  the last place with math.nextafter. IEEE 754 rounds +, -, *, / and sqrt correctly (to nearest), so
  the exact result lies within one ulp of the computed one and the widened interval contains it.
  Used for the per-(N, M, P) arithmetic of the bounds.

Every function returns an interval that contains the exact real value.
"""

from fractions import Fraction
import math

K = 320  # fixed-point bits; about 96 decimal digits
ONE = 1 << K


def _fdiv(a, b):
    return a // b


def _cdiv(a, b):
    return -((-a) // b)


class FP:
    """Closed interval [lo, hi] * 2**-K with integer lo <= hi."""

    __slots__ = ("lo", "hi")

    def __init__(self, lo, hi):
        assert lo <= hi, (lo, hi)
        self.lo, self.hi = lo, hi

    @staticmethod
    def of(q):
        """Enclosure of a rational number (int or Fraction)."""
        q = Fraction(q)
        return FP(_fdiv(q.numerator * ONE, q.denominator), _cdiv(q.numerator * ONE, q.denominator))

    def __add__(self, o):
        o = o if isinstance(o, FP) else FP.of(o)
        return FP(self.lo + o.lo, self.hi + o.hi)

    __radd__ = __add__

    def __neg__(self):
        return FP(-self.hi, -self.lo)

    def __sub__(self, o):
        o = o if isinstance(o, FP) else FP.of(o)
        return FP(self.lo - o.hi, self.hi - o.lo)

    def __rsub__(self, o):
        return FP.of(o) - self

    def __mul__(self, o):
        o = o if isinstance(o, FP) else FP.of(o)
        ps = [self.lo * o.lo, self.lo * o.hi, self.hi * o.lo, self.hi * o.hi]
        return FP(_fdiv(min(ps), ONE), _cdiv(max(ps), ONE))

    __rmul__ = __mul__

    def recip(self):
        if self.lo > 0:
            return FP(_fdiv(ONE * ONE, self.hi), _cdiv(ONE * ONE, self.lo))
        if self.hi < 0:
            return -((-self).recip())
        raise ZeroDivisionError("division by an interval containing 0")

    def __truediv__(self, o):
        o = o if isinstance(o, FP) else FP.of(o)
        return self * o.recip()

    def __rtruediv__(self, o):
        return FP.of(o) * self.recip()

    def sqrt(self):
        assert self.lo >= 0
        lo = math.isqrt(self.lo * ONE)
        hi = math.isqrt(self.hi * ONE)
        if hi * hi < self.hi * ONE:
            hi += 1
        return FP(lo, hi)

    def lower(self):
        return Fraction(self.lo, ONE)

    def upper(self):
        return Fraction(self.hi, ONE)

    def to_di(self):
        """A double interval, rounded outward, that contains this interval."""
        return DI(_down(float(Fraction(self.lo, ONE))), _up(float(Fraction(self.hi, ONE))))

    def __repr__(self):
        return f"FP[{float(self.lower())!r}, {float(self.upper())!r}]"


def _arctan_inv(m):
    """Enclosure of arctan(1/m) for an integer m >= 2: an alternating series with decreasing terms,
    whose remainder is at most the first omitted term."""
    s = Fraction(0)
    k = 0
    while True:
        t = Fraction(1, (2 * k + 1) * m ** (2 * k + 1))
        if t < Fraction(1, 2 ** (K + 8)):
            return FP(_fdiv((s - t).numerator * ONE, (s - t).denominator), _cdiv((s + t).numerator * ONE, (s + t).denominator))
        s += t if k % 2 == 0 else -t
        k += 1


# Machin's formula: pi = 16 arctan(1/5) - 4 arctan(1/239)
PI = 16 * _arctan_inv(5) - 4 * _arctan_inv(239)


def _sin_point(x):
    """sin(x) for a rational 0 <= x <= 2. The terms x^(2k+1)/(2k+1)! decrease (x^2 < 6) and alternate,
    so the remainder is at most the first omitted term; each term is itself an outward enclosure."""
    xs = FP.of(Fraction(x))
    x2 = xs * xs
    term = xs
    s = FP.of(0)
    k = 0
    while True:
        if term.hi < 2 ** 4:  # the term is below 2^(4 - K)
            return FP(s.lo - term.hi, s.hi + term.hi)
        s = s + term if k % 2 == 0 else s - term
        term = term * x2 / ((2 * k + 2) * (2 * k + 3))
        k += 1


def _cos_point(x):
    """cos(x) for a rational 0 <= x <= 1.4: the terms x^(2k)/(2k)! decrease (x^2 < 2) and alternate."""
    xs = FP.of(Fraction(x))
    x2 = xs * xs
    term = FP.of(1)
    s = FP.of(0)
    k = 0
    while True:
        if term.hi < 2 ** 4:
            return FP(s.lo - term.hi, s.hi + term.hi)
        s = s + term if k % 2 == 0 else s - term
        term = term * x2 / ((2 * k + 1) * (2 * k + 2))
        k += 1


def sin_cos_pi_over(n):
    """Enclosures of sin(pi/n) and cos(pi/n) for an integer n >= 3 (so 0 < pi/n <= pi/3 < 1.4)."""
    assert n >= 3
    a = PI.lower() / n
    b = PI.upper() / n
    # sin increases and cos decreases on [0, pi/2]
    return FP(_sin_point(a).lo, _sin_point(b).hi), FP(_cos_point(b).lo, _cos_point(a).hi)


_CACHE = {}


def trig(n):
    """sin, cos, tan and cot of pi/n, as FP intervals."""
    if n not in _CACHE:
        s, c = sin_cos_pi_over(n)
        _CACHE[n] = {"sin": s, "cos": c, "tan": s / c, "cot": c / s}
    return _CACHE[n]


SQRT3 = FP.of(3).sqrt()


def piece_area(N):
    """Area of a piece: a side-1 regular N-gon, N cot(pi/N) / 4, or a disk of diameter 1, pi / 4."""
    if N == 0:
        return PI / 4
    return N * trig(N)["cot"] / 4


# ---------------------------------------------------------------- doubles with outward rounding


def _down(x):
    return math.nextafter(x, -math.inf)


def _up(x):
    return math.nextafter(x, math.inf)


class DI:
    """Closed interval of doubles, for non-negative quantities only."""

    __slots__ = ("lo", "hi")

    def __init__(self, lo, hi):
        assert lo <= hi
        self.lo, self.hi = lo, hi

    def add(self, o):
        return DI(_down(self.lo + o.lo), _up(self.hi + o.hi))

    def mul(self, o):
        assert self.lo >= 0 and o.lo >= 0
        return DI(_down(self.lo * o.lo), _up(self.hi * o.hi))

    def div(self, o):
        assert self.lo >= 0 and o.lo > 0
        return DI(_down(self.lo / o.hi), _up(self.hi / o.lo))

    def sqrt(self):
        assert self.lo >= 0
        return DI(_down(math.sqrt(self.lo)), _up(math.sqrt(self.hi)))

    def scale(self, k):
        """Multiply by an exactly representable k >= 0 (an integer below 2^53, for instance)."""
        return DI(_down(self.lo * k), _up(self.hi * k))

    def __repr__(self):
        return f"DI[{self.lo!r}, {self.hi!r}]"


def dmax(a, b):
    """Enclosure of max(x, y) for x in a and y in b."""
    return DI(max(a.lo, b.lo), max(a.hi, b.hi))


if __name__ == "__main__":
    # self-test against known digits
    p = PI
    assert p.lower() < Fraction(314159265358979323846264338327950288, 10**35) + Fraction(1, 10**35)
    assert abs(float(p.lower()) - math.pi) < 1e-15 and float(p.upper() - p.lower()) < 1e-90
    for n in (3, 4, 5, 6, 8, 12, 100):
        t = trig(n)
        assert abs(float(t["sin"].lower()) - math.sin(math.pi / n)) < 1e-15
        assert float(t["sin"].upper() - t["sin"].lower()) < 1e-85
    # exact checks: sin(pi/6) = 1/2, cos(pi/3) = 1/2, tan(pi/4) = 1, cot(pi/8) = 1 + sqrt 2
    assert trig(6)["sin"].lower() <= Fraction(1, 2) <= trig(6)["sin"].upper()
    assert trig(3)["cos"].lower() <= Fraction(1, 2) <= trig(3)["cos"].upper()
    assert trig(4)["tan"].lower() <= 1 <= trig(4)["tan"].upper()
    c8 = trig(8)["cot"] - 1
    assert (c8 * c8).lower() <= 2 <= (c8 * c8).upper()
    print("rigorous.py self-test passed")
