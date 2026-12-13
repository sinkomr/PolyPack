"""Exact and interval arithmetic for the disk proofs (checker A, standard library only).

- `Field(N)`: the cyclotomic field Q(zeta_N), zeta_N = exp(2 pi i / N), with exact arithmetic on
  coefficient vectors modulo the N-th cyclotomic polynomial (irreducible over Q, so an element is
  zero exactly when its reduced vector is zero). Complex conjugation is the automorphism
  zeta -> zeta^-1. Inverses use the extended Euclidean algorithm over Q.
- `Iv`: closed intervals with rational endpoints. Every operation rounds its result outward to
  the grid 2^-PREC (lower endpoint down, upper endpoint up), so the true value always lies inside.
- `pi_iv`, `cos_iv`, `sin_iv`: rational enclosures of pi (Machin's formula with alternating-series
  bounds) and of cos and sin (Taylor polynomial plus the Lagrange remainder |x|^(n+1)/(n+1)!).
- `Cyc.iv()`: an enclosure of a real field element, from enclosures of cos(2 pi j / N);
  `Cyc.sign()` returns 0 when the element is exactly 0 (zero reduced vector), and otherwise the
  sign of its enclosure. It does not refine the precision: if the enclosure contains 0 although
  the element is nonzero, it raises an error, so a sign is never guessed. (No such error occurs
  in the checks of proofs/disks.)

Floating point is never used for a claim.
"""

from fractions import Fraction
from functools import lru_cache
from math import isqrt

# ---------------------------------------------------------------------------------------------
# Rational intervals with outward rounding
# ---------------------------------------------------------------------------------------------

PREC = 120  # bits of the rounding grid used by interval operations


def _down(x, prec):
    """Largest multiple of 2^-prec that is <= x."""
    s = 1 << prec
    return Fraction((x.numerator * s) // x.denominator, s)


def _up(x, prec):
    """Smallest multiple of 2^-prec that is >= x."""
    s = 1 << prec
    return Fraction(-((-x.numerator * s) // x.denominator), s)


class Iv:
    """A closed interval [lo, hi] with rational endpoints, lo <= hi."""

    __slots__ = ("lo", "hi")

    def __init__(self, lo, hi=None, prec=None):
        lo = Fraction(lo)
        hi = lo if hi is None else Fraction(hi)
        assert lo <= hi, (lo, hi)
        if prec is not None:
            lo, hi = _down(lo, prec), _up(hi, prec)
        self.lo, self.hi = lo, hi

    @staticmethod
    def _r(lo, hi):
        return Iv(_down(lo, PREC), _up(hi, PREC))

    @staticmethod
    def lift(x):
        return x if isinstance(x, Iv) else Iv(Fraction(x))

    def __add__(self, o):
        o = Iv.lift(o)
        return Iv._r(self.lo + o.lo, self.hi + o.hi)

    __radd__ = __add__

    def __neg__(self):
        return Iv(-self.hi, -self.lo)

    def __sub__(self, o):
        return self + (-Iv.lift(o))

    def __rsub__(self, o):
        return Iv.lift(o) - self

    def __mul__(self, o):
        o = Iv.lift(o)
        p = (self.lo * o.lo, self.lo * o.hi, self.hi * o.lo, self.hi * o.hi)
        return Iv._r(min(p), max(p))

    __rmul__ = __mul__

    def sq(self):
        """The exact range of x^2 over the interval (tighter than x * x)."""
        a, b = self.lo, self.hi
        if a >= 0:
            return Iv._r(a * a, b * b)
        if b <= 0:
            return Iv._r(b * b, a * a)
        return Iv._r(Fraction(0), max(a * a, b * b))

    def inv(self):
        assert self.lo > 0 or self.hi < 0, "division by an interval containing 0"
        return Iv._r(1 / self.hi, 1 / self.lo)

    def __truediv__(self, o):
        return self * Iv.lift(o).inv()

    def __rtruediv__(self, o):
        return Iv.lift(o) * self.inv()

    def sqrt(self):
        """Enclosure of sqrt(x) for the x >= 0 in the interval (negative part dropped)."""
        assert self.hi >= 0
        lo = max(self.lo, Fraction(0))
        s = 1 << PREC
        a = (lo.numerator * s * s) // lo.denominator
        r_lo = Fraction(isqrt(a), s)
        b = -((-self.hi.numerator * s * s) // self.hi.denominator)
        r = isqrt(b)
        if r * r < b:
            r += 1
        return Iv(r_lo, Fraction(r, s))

    def meet(self, o):
        """Intersection, or None when empty."""
        lo, hi = max(self.lo, o.lo), min(self.hi, o.hi)
        return Iv(lo, hi) if lo <= hi else None

    def mid(self):
        return (self.lo + self.hi) / 2

    def width(self):
        return self.hi - self.lo

    def __repr__(self):
        return f"[{float(self.lo):.17g}, {float(self.hi):.17g}]"


# ---------------------------------------------------------------------------------------------
# Enclosures of pi, cos, sin
# ---------------------------------------------------------------------------------------------


def _atan_inv(n, terms):
    """Bounds of arctan(1/n), n >= 2, from the alternating series (terms decrease)."""
    s = Fraction(0)
    for k in range(terms):
        s += Fraction((-1) ** k, (2 * k + 1) * n ** (2 * k + 1))
    nxt = Fraction(1, (2 * terms + 1) * n ** (2 * terms + 1))
    # The error has the sign of the first omitted term and modulus below it.
    return (s, s + nxt) if terms % 2 == 0 else (s - nxt, s)


@lru_cache(maxsize=None)
def pi_iv(bits=320):
    """pi = 16 arctan(1/5) - 4 arctan(1/239) (Machin), enclosed to about 2^-bits."""
    terms = bits // 4 + 10
    a_lo, a_hi = _atan_inv(5, terms)
    b_lo, b_hi = _atan_inv(239, terms)
    return Iv(16 * a_lo - 4 * b_hi, 16 * a_hi - 4 * b_lo)


def _taylor(x, start, bits):
    """sum_k (-1)^k x^(2k+start)/(2k+start)! for x an Iv with 0 <= x <= 4, plus remainder."""
    n = start
    # term = x^start / start!
    term = Iv(Fraction(1))
    for k in range(1, start + 1):
        term = term * x / k
    total = Iv(Fraction(0))
    sign = 1
    while True:
        total = total + (term if sign > 0 else -term)
        # next term x^(n+2)/(n+2)!
        term = term * x * x / ((n + 1) * (n + 2))
        n += 2
        sign = -sign
        if term.hi < Fraction(1, 1 << bits):
            # Lagrange remainder of the Taylor polynomial of degree n-1 is at most |x|^n / n!
            return total + Iv(-term.hi, term.hi)


def _with_prec(bits, f, *args):
    """Run f with the interval rounding grid refined to 2^-(bits + 40)."""
    global PREC
    old = PREC
    PREC = bits + 40
    try:
        return f(*args)
    finally:
        PREC = old


def cos_iv(x, bits=300):
    """Enclosure of cos over the interval x, for 0 <= x <= 4."""
    assert x.lo >= 0 and x.hi <= 4
    return _with_prec(bits, _taylor, x, 0, bits)


def sin_iv(x, bits=300):
    """Enclosure of sin over the interval x, for 0 <= x <= 4."""
    assert x.lo >= 0 and x.hi <= 4
    return _with_prec(bits, _taylor, x, 1, bits)


@lru_cache(maxsize=None)
def cos_turn(j, n):
    """Enclosure of cos(2 pi j / n) for any integer j."""
    j %= n
    if 2 * j > n:
        j = n - j
    # 2 pi j / n in [0, pi]; use cos(x) = -cos(pi - x) for x > pi/2 to keep x <= pi/2 + small
    if 4 * j <= n:
        x = pi_iv() * Fraction(2 * j, n)
        return cos_iv(x)
    x = pi_iv() * Fraction(n - 2 * j, n)  # pi - 2 pi j / n
    return -cos_iv(x)


def sin_turn(j, n):
    """Enclosure of sin(2 pi j / n) = cos(2 pi (n/4 - j)/n), written with denominator 4n."""
    return cos_turn(n - 4 * j, 4 * n)


# ---------------------------------------------------------------------------------------------
# The cyclotomic field Q(zeta_N)
# ---------------------------------------------------------------------------------------------


def _poly_divide(num, den):
    num = list(num)
    out = [0] * (len(num) - len(den) + 1)
    for k in range(len(out) - 1, -1, -1):
        q = num[k + len(den) - 1]
        out[k] = q
        for j, d in enumerate(den):
            num[k + j] -= q * d
    assert not any(num), "division is not exact"
    return out


@lru_cache(maxsize=None)
def cyclotomic(m):
    """Integer coefficients of the m-th cyclotomic polynomial, low to high."""
    poly = [-1] + [0] * (m - 1) + [1]
    for d in range(1, m):
        if m % d == 0:
            poly = _poly_divide(poly, cyclotomic(d))
    return tuple(poly)


def _trim(p):
    p = list(p)
    while p and p[-1] == 0:
        p.pop()
    return p


def _pdivmod(a, b):
    """Division with remainder of polynomials over Q (lists low to high, b nonzero)."""
    a = [Fraction(x) for x in a]
    b = _trim([Fraction(x) for x in b])
    q = [Fraction(0)] * max(len(a) - len(b) + 1, 1)
    while True:
        a = _trim(a)
        if len(a) < len(b):
            return q, a
        c = a[-1] / b[-1]
        k = len(a) - len(b)
        q[k] = c
        for i, y in enumerate(b):
            a[i + k] -= c * y


def _pmul(a, b):
    if not a or not b:
        return []
    r = [Fraction(0)] * (len(a) + len(b) - 1)
    for i, x in enumerate(a):
        if x:
            for j, y in enumerate(b):
                r[i + j] += x * y
    return r


def _psub(a, b):
    n = max(len(a), len(b))
    return [(a[i] if i < len(a) else 0) - (b[i] if i < len(b) else 0) for i in range(n)]


class Field:
    """Q(zeta_N) with basis 1, zeta, ..., zeta^(n-1), n = phi(N)."""

    def __init__(self, N):
        self.N = N
        self.phi = cyclotomic(N)
        self.n = len(self.phi) - 1

    def element(self, coeffs):
        c = [Fraction(x) for x in coeffs]
        for k in range(len(c) - 1, self.n - 1, -1):
            t = c[k]
            if t:
                for j in range(self.n + 1):
                    c[k - self.n + j] -= t * self.phi[j]
        c = c[: self.n] + [Fraction(0)] * (self.n - len(c))
        return Cyc(self, tuple(c))

    def const(self, q):
        return self.element([q])

    def zeta(self, k):
        """zeta_N^k for any integer k."""
        return self.element([0] * (k % self.N) + [1])

    def e(self, num, den):
        """The unit complex number exp(2 pi i num/den); den must divide N."""
        k = Fraction(num * self.N, den)
        assert k.denominator == 1, f"{num}/{den} of a turn is not in Q(zeta_{self.N})"
        return self.zeta(int(k))

    def i(self):
        return self.e(1, 4)

    def cos(self, num, den):
        """cos(2 pi num/den) as a field element."""
        return (self.e(num, den) + self.e(-num, den)) * Fraction(1, 2)

    def sin(self, num, den):
        """sin(2 pi num/den) as a field element."""
        return (self.e(num, den) - self.e(-num, den)) / (self.i() * 2)


class Cyc:
    """An element of Q(zeta_N), used as a complex number."""

    __slots__ = ("f", "c")

    def __init__(self, field, coeffs):
        self.f = field
        self.c = coeffs

    def _lift(self, o):
        return o if isinstance(o, Cyc) else self.f.const(o)

    def __add__(self, o):
        o = self._lift(o)
        return Cyc(self.f, tuple(a + b for a, b in zip(self.c, o.c)))

    __radd__ = __add__

    def __neg__(self):
        return Cyc(self.f, tuple(-a for a in self.c))

    def __sub__(self, o):
        return self + (-self._lift(o))

    def __rsub__(self, o):
        return self._lift(o) - self

    def __mul__(self, o):
        if not isinstance(o, Cyc):
            q = Fraction(o)
            return Cyc(self.f, tuple(a * q for a in self.c))
        prod = [Fraction(0)] * (2 * self.f.n - 1)
        for i, a in enumerate(self.c):
            if a:
                for j, b in enumerate(o.c):
                    if b:
                        prod[i + j] += a * b
        return self.f.element(prod)

    __rmul__ = __mul__

    def inverse(self):
        """Inverse via Bezout: a u + phi v = 1 in Q[x]."""
        assert not self.is_zero(), "inverse of 0"
        r0, r1 = [Fraction(x) for x in self.f.phi], _trim(self.c)
        s0, s1 = [], [Fraction(1)]  # coefficients of a: r_i = s_i a (mod phi)
        while len(r1) > 1:
            q, r = _pdivmod(r0, r1)
            r0, r1 = r1, r
            s0, s1 = s1, _psub(s0, _pmul(q, s1))
            if not r1:
                raise AssertionError("not invertible")
        # r1 is a nonzero constant
        assert len(r1) == 1
        return self.f.element([x / r1[0] for x in s1])

    def __truediv__(self, o):
        if not isinstance(o, Cyc):
            return self * (1 / Fraction(o))
        return self * o.inverse()

    def __rtruediv__(self, o):
        return self._lift(o) * self.inverse()

    def conj(self):
        out = [Fraction(0)] * self.f.N
        for k, a in enumerate(self.c):
            out[(-k) % self.f.N] += a
        return self.f.element(out)

    def re(self):
        return (self + self.conj()) * Fraction(1, 2)

    def im(self):
        return (self - self.conj()) / (self.f.i() * 2)

    def norm2(self):
        """|z|^2 as a (real) field element."""
        return self * self.conj()

    def is_zero(self):
        return not any(self.c)

    def __eq__(self, o):
        return (self - self._lift(o)).is_zero()

    def __hash__(self):
        return hash(self.c)

    def is_real(self):
        return (self - self.conj()).is_zero()

    def iv(self):
        """Enclosure of a real element: sum_j a_j cos(2 pi j / N)."""
        assert self.is_real(), "iv() of a non-real element"
        total = Iv(Fraction(0))
        for j, a in enumerate(self.c):
            if a:
                total = total + cos_turn(j, self.f.N) * a
        return total

    def sign(self):
        """-1, 0 or +1 for a real element (exact for 0; certified by the enclosure otherwise)."""
        if self.is_zero():
            return 0
        x = self.iv()
        if x.lo > 0:
            return 1
        if x.hi < 0:
            return -1
        raise AssertionError("enclosure too wide to decide the sign; raise the precision")


def dot(a, b):
    """Euclidean inner product of complex numbers viewed as plane vectors: Re(conj(a) b)."""
    return (a.conj() * b).re()


def cross(a, b):
    """The 2D cross product a_x b_y - a_y b_x = Im(conj(a) b)."""
    return (a.conj() * b).im()
