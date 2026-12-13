"""Exact arithmetic in the cyclotomic field Q(zeta_n), zeta_n = exp(2 pi i / n).

An element is a vector of Fractions (a_0, ..., a_{d-1}), d = phi(n),
standing for sum a_k zeta^k, reduced modulo the cyclotomic polynomial
Phi_n. Equality is exact (compare vectors). The sign of a real element
is read from a rational interval enclosure of its value (qinterval), after
an exact test for zero, so it is rigorous.

cos(pi q) and sin(pi q) are elements of the field whenever q n / 2 is an
integer; 4 | n is required so that i = zeta^(n/4) is in the field.
"""

import sys
from fractions import Fraction as F

sys.dont_write_bytecode = True  # the self-test run imports qinterval; no __pycache__
from qinterval import I, cospi as icospi, sinpi as isinpi  # noqa: E402


def _polydiv_exact(num, den):
    """Exact division of integer polynomials (lists, lowest degree first)."""
    num = list(num)
    out = [0] * (len(num) - len(den) + 1)
    for i in range(len(out) - 1, -1, -1):
        c = num[i + len(den) - 1] // den[-1]
        assert c * den[-1] == num[i + len(den) - 1]
        out[i] = c
        for j, dj in enumerate(den):
            num[i + j] -= c * dj
    assert all(x == 0 for x in num[: len(den) - 1])
    return out


_PHI = {}


def cyclotomic_poly(n):
    if n in _PHI:
        return _PHI[n]
    p = [-1] + [0] * (n - 1) + [1]  # x^n - 1
    for d in range(1, n):
        if n % d == 0:
            p = _polydiv_exact(p, cyclotomic_poly(d))
    _PHI[n] = p
    return p


class Field:
    def __init__(self, n):
        assert n % 4 == 0
        self.n = n
        self.phi = cyclotomic_poly(n)
        self.d = len(self.phi) - 1
        assert self.phi[-1] == 1
        # powers zeta^k reduced, k = 0..n-1
        self._pow = []
        v = [F(0)] * self.d
        v[0] = F(1)
        for k in range(n):
            self._pow.append(tuple(v))
            v = self._mulx(v)
        # interval enclosures of Re zeta^k and Im zeta^k
        self._re = [icospi(I(F(2 * k, n))) for k in range(self.d)]
        self._im = [isinpi(I(F(2 * k, n))) for k in range(self.d)]

    def _mulx(self, v):
        # multiply by x and reduce with the monic Phi_n
        top = v[-1]
        w = [F(0)] + list(v[:-1])
        if top != 0:
            for j in range(self.d):
                w[j] -= top * self.phi[j]
        return w

    # ------------------------------------------------------------ elements
    def el(self, v):
        return E(self, tuple(F(x) for x in v))

    def const(self, c):
        v = [F(0)] * self.d
        v[0] = F(c)
        return E(self, tuple(v))

    def zeta(self, k):
        return E(self, self._pow[k % self.n])

    def _check_q(self, q):
        k = F(q) * self.n / 2
        if k.denominator != 1:
            raise ValueError("angle %s*pi not in Q(zeta_%d)" % (q, self.n))
        return int(k)

    def cospi(self, q):
        k = self._check_q(q)
        return (self.zeta(k) + self.zeta(-k)) * F(1, 2)

    def sinpi(self, q):
        k = self._check_q(q)
        # sin = (z^k - z^-k) / (2i) = -i (z^k - z^-k) / 2, i = zeta^(n/4)
        return (self.zeta(k) - self.zeta(-k)) * self.zeta(self.n // 4) * F(-1, 2)


_FIELDS = {}


def field(n):
    """The field Q(zeta_n), built once per n (elements of one instance only
    combine with each other)."""
    if n not in _FIELDS:
        _FIELDS[n] = Field(n)
    return _FIELDS[n]


class E:
    __slots__ = ("K", "v")

    def __init__(self, K, v):
        self.K = K
        self.v = v

    def _c(self, o):
        if isinstance(o, E):
            assert o.K is self.K
            return o
        return self.K.const(o)

    def __add__(self, o):
        o = self._c(o)
        return E(self.K, tuple(a + b for a, b in zip(self.v, o.v)))

    __radd__ = __add__

    def __neg__(self):
        return E(self.K, tuple(-a for a in self.v))

    def __sub__(self, o):
        return self + (-self._c(o))

    def __rsub__(self, o):
        return self._c(o) - self

    def __mul__(self, o):
        if not isinstance(o, E):
            o = F(o)
            return E(self.K, tuple(a * o for a in self.v))
        assert o.K is self.K
        d = self.K.d
        prod = [F(0)] * (2 * d - 1)
        for i, a in enumerate(self.v):
            if a == 0:
                continue
            for j, b in enumerate(o.v):
                if b:
                    prod[i + j] += a * b
        # reduce from the top
        phi = self.K.phi
        for k in range(2 * d - 2, d - 1, -1):
            c = prod[k]
            if c:
                prod[k] = F(0)
                for j in range(d):
                    prod[k - d + j] -= c * phi[j]
        return E(self.K, tuple(prod[:d]))

    __rmul__ = __mul__

    def inverse(self):
        """Solve self * y = 1 by Gaussian elimination over Q."""
        d = self.K.d
        cols = []
        b = [F(0)] * d
        b[0] = F(1)
        basis = [F(0)] * d
        for j in range(d):
            e = [F(0)] * d
            e[j] = F(1)
            cols.append((self * E(self.K, tuple(e))).v)
        # matrix A[i][j] = cols[j][i]
        A = [[cols[j][i] for j in range(d)] + [b[i]] for i in range(d)]
        for c in range(d):
            p = next(r for r in range(c, d) if A[r][c] != 0)
            A[c], A[p] = A[p], A[c]
            pv = A[c][c]
            A[c] = [x / pv for x in A[c]]
            for r in range(d):
                if r != c and A[r][c] != 0:
                    f = A[r][c]
                    A[r] = [x - f * y for x, y in zip(A[r], A[c])]
        y = E(self.K, tuple(A[i][d] for i in range(d)))
        assert (self * y).is_one()
        return y

    def __truediv__(self, o):
        if not isinstance(o, E):
            return self * (F(1) / F(o))
        return self * o.inverse()

    def __rtruediv__(self, o):
        return self._c(o) * self.inverse()

    def is_zero(self):
        return all(a == 0 for a in self.v)

    def is_one(self):
        return self.v[0] == 1 and all(a == 0 for a in self.v[1:])

    def __eq__(self, o):
        return (self - o).is_zero()

    def conj(self):
        r = self.K.const(0)
        for k, a in enumerate(self.v):
            if a:
                r = r + self.K.zeta(-k) * a
        return r

    def is_real(self):
        return self == self.conj()

    def enclose(self):
        """Interval enclosure of the real part (the value, for a real element)."""
        s = I(0)
        for a, re in zip(self.v, self.K._re):
            if a:
                s = s + re * a
        return s

    def sign(self):
        assert self.is_real(), "sign of a non-real element"
        if self.is_zero():
            return 0
        e = self.enclose()
        if e.lo > 0:
            return 1
        if e.hi < 0:
            return -1
        raise ArithmeticError("enclosure too wide to decide the sign: %r" % e)

    def __float__(self):
        e = self.enclose()
        return float((e.lo + e.hi) / 2)

    def __repr__(self):
        return "E(%.15g)" % float(self)


def _selftest():
    K = Field(40)
    c36 = K.cospi(F(1, 5))
    r5 = 4 * c36 - 1
    assert r5 * r5 == K.const(5)
    s = K.sinpi(F(1, 5))
    assert s * s + c36 * c36 == K.const(1)
    assert s.sign() == 1 and (c36 - F(4, 5)).sign() == 1
    t = s / c36
    assert t * c36 == s
    K84 = Field(84)
    a = K84.cospi(F(1, 42))
    assert (a * a * 2 - 1) == K84.cospi(F(1, 21))
    assert K84.sinpi(F(1, 2)) == K84.const(1)


if __name__ == "__main__":
    _selftest()
    print("cyclotomic self-test passed")
