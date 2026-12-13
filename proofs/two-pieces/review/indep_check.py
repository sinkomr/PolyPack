"""Independent review check of the two-piece pages (4/5/2, 5/6/2, 6/5/2, 7/6/2).

Written from the pages' statements only; it imports nothing from
proofs/two-pieces/python or ts and does not read the certificates.

Methods (deliberately different from the prover's checkers):
  * pi from Euler's formula 20 atan(1/7) + 8 atan(3/79);
  * rational intervals rounded outward to the grid 10^-60;
  * exact arithmetic in Q(zeta_n) as FRACTIONS num/den of polynomials
    reduced modulo Phi_n (no inverses are ever computed; a value is zero iff
    its numerator reduces to 0, and its denominator is checked non-zero);
  * Lemma 7 proved by an independent adaptive bisection PER PAIR (no
    certificate), with first and second derivatives obtained by forward-mode
    automatic differentiation in interval arithmetic (no hand-derived
    derivative formulas); derivatives are taken with respect to theta = pi*tau,
    so no factor pi appears in them;
  * the upper-bound packings built from the pages' verbal descriptions with
    a separately written corner-placement routine, every comparison exact.

Run from the repository root:  python3 proofs/two-pieces/review/indep_check.py
"""

import sys
import time
from fractions import Fraction as F
from math import floor, ceil
from functools import lru_cache

# ----------------------------------------------------------------- intervals
DEN = 10 ** 60


def rdn(x):
    return F(floor(x * DEN), DEN)


def rup(x):
    return F(ceil(x * DEN), DEN)


class Iv:
    __slots__ = ("a", "b")

    def __init__(self, a, b=None, exact=False):
        if b is None:
            b = a
        a, b = F(a), F(b)
        assert a <= b
        if exact:
            self.a, self.b = a, b
        else:
            self.a, self.b = rdn(a), rup(b)

    @staticmethod
    def of(x):
        return x if isinstance(x, Iv) else Iv(x, x, True)

    def __add__(self, o):
        o = Iv.of(o)
        return Iv(self.a + o.a, self.b + o.b, True)

    __radd__ = __add__

    def __neg__(self):
        return Iv(-self.b, -self.a, True)

    def __sub__(self, o):
        o = Iv.of(o)
        return Iv(self.a - o.b, self.b - o.a, True)

    def __rsub__(self, o):
        return Iv.of(o) - self

    def __mul__(self, o):
        o = Iv.of(o)
        p = (self.a * o.a, self.a * o.b, self.b * o.a, self.b * o.b)
        return Iv(min(p), max(p))

    __rmul__ = __mul__

    def inv(self):
        assert self.a > 0 or self.b < 0
        return Iv(1 / self.b, 1 / self.a)

    def __truediv__(self, o):
        return self * Iv.of(o).inv()

    def join(self, o):
        return Iv(min(self.a, o.a), max(self.b, o.b), True)

    def __repr__(self):
        return "[%.15g, %.15g]" % (float(self.a), float(self.b))


def atan_recip(p, q, n):
    """atan(p/q), 0 < p/q < 1, alternating series; two consecutive partial
    sums bracket the value."""
    x = F(p, q)
    s, prev = F(0), F(0)
    for k in range(n):
        prev = s
        s += (-1) ** k * x ** (2 * k + 1) / (2 * k + 1)
    return Iv(min(s, prev), max(s, prev))


# Euler: pi = 20 atan(1/7) + 8 atan(3/79)
PI = 20 * atan_recip(1, 7, 80) + 8 * atan_recip(3, 79, 60)
assert PI.b - PI.a < F(1, 10 ** 55) and PI.a < F(355, 113) and PI.b > F(314159, 100000)


def _cos_series(x):
    """cos(x) for a rational |x| <= 4: Taylor polynomial summed in rounded
    interval arithmetic, plus the Lagrange remainder bound x^(2n)/(2n)!
    (the enclosure of the next term)."""
    x = F(x)
    assert abs(x) <= 4
    xx = Iv(x) * Iv(x)
    s, t = Iv(0), Iv(1)
    for k in range(45):
        s = s + t
        t = -(t * xx) * Iv(F(1, (2 * k + 1) * (2 * k + 2)))
    r = max(abs(t.a), abs(t.b))
    return Iv(s.a - r, s.b + r, True)


def cospi(q):
    """Enclosure of {cos(pi t) : t in q}, q a rational interval (units of pi)."""
    q = Iv.of(q)
    lo, hi = q.a, q.b
    assert hi - lo <= F(1, 2)
    # shift by an even integer so that lo is in [-1, 1)
    k = floor((lo + 1) / 2)
    lo, hi = lo - 2 * k, hi - 2 * k
    out = None
    # split at integer points (extrema of cos(pi t)) inside
    cuts = [lo] + [F(m) for m in range(ceil(lo), floor(hi) + 1) if lo < m < hi] + [hi]
    for a, b in zip(cuts, cuts[1:] if len(cuts) > 1 else cuts):
        for t in (a, b):
            v = _cos_point_pi(t)
            out = v if out is None else out.join(v)
    if len(cuts) == 1:
        out = _cos_point_pi(lo)
    return Iv(max(out.a, F(-1)), min(out.b, F(1)), True)


@lru_cache(maxsize=None)
def _cos_point_pi(t):
    """cos(pi t) for a rational t in [-1, 2]: reduce to |pi t'| <= pi/2 by
    exact symmetries, then a Taylor series on the radian interval pi*t' with
    the Lipschitz bound |cos x - cos y| <= |x - y|."""
    t = F(t)
    sign = 1
    # into [-1, 1]
    if t > 1:
        t -= 2
    # cos(pi t) = cos(-pi t)
    t = abs(t)
    # cos(pi t) = -cos(pi (1 - t))
    if t > F(1, 2):
        t = 1 - t
        sign = -1
    X = PI * t
    m = (X.a + X.b) / 2
    r = (X.b - X.a) / 2
    c = _cos_series(m)
    v = Iv(c.a - r, c.b + r)
    return v if sign == 1 else -v


def sinpi(q):
    q = Iv.of(q)
    return cospi(Iv(F(1, 2) - q.b, F(1, 2) - q.a, True))


# --------------------------------------------- forward AD on intervals
class D:
    """(value, d/dtheta, d2/dtheta2) with theta = pi*tau; entries are Iv."""
    __slots__ = ("v", "d", "dd")

    def __init__(self, v, d=0, dd=0):
        self.v, self.d, self.dd = Iv.of(v), Iv.of(d), Iv.of(dd)

    @staticmethod
    def of(x):
        return x if isinstance(x, D) else D(x)

    def __add__(self, o):
        o = D.of(o)
        return D(self.v + o.v, self.d + o.d, self.dd + o.dd)

    __radd__ = __add__

    def __neg__(self):
        return D(-self.v, -self.d, -self.dd)

    def __sub__(self, o):
        return self + (-D.of(o))

    def __mul__(self, o):
        o = D.of(o)
        return D(self.v * o.v, self.d * o.v + self.v * o.d,
                 self.dd * o.v + 2 * (self.d * o.d) + self.v * o.dd)

    __rmul__ = __mul__


def cos_aff(a, b, tau):
    """cos(pi (a + b tau)) as a D over the tau-interval, a, b rational."""
    arg = Iv(min(a + b * tau.a, a + b * tau.b), max(a + b * tau.a, a + b * tau.b), True)
    c, s = cospi(arg), sinpi(arg)
    return D(c, -b * s, -(b * b) * c)


def sin_aff(a, b, tau):
    arg = Iv(min(a + b * tau.a, a + b * tau.b), max(a + b * tau.a, a + b * tau.b), True)
    c, s = cospi(arg), sinpi(arg)
    return D(s, b * c, -(b * b) * s)


# ------------------------------------------------------------- the model
class Model:
    """Two regular N-gons (side 1) in the regular M-gon (side s); the
    functions G_X(gamma) and T_XY(tau) of the pages (all angles in units of
    pi)."""

    def __init__(self, N, M, s_iv):
        self.N, self.M = N, M
        self.s = s_iv
        self.RN = Iv(1) / (2 * sinpi(F(1, N)))
        self.RM = Iv(1) / (2 * sinpi(F(1, M)))
        self.sin2M = sinpi(F(2, M))

    def gam(self, tau_aff):
        """gamma2, gamma1 as affine (a, b) in tau."""
        if self.M % 2:
            return (F(0), F(1)), (-F(1, self.M), F(1))
        return (F(0), F(1)), (F(0), F(1))

    def dirs(self, ga):
        """directions (units of pi), affine in tau, of e_gamma, n+, n-."""
        a, b = ga
        return {"e": (F(-1, 2) + a, b), "+": (F(1, 2) - F(1, self.M), F(0)),
                "-": (F(1, 2) + F(1, self.M), F(0))}

    def h_value(self, rel, tau):
        """support function value only: max over vertices (no branch needed).
        rel = (a, b): direction minus orientation, affine in tau."""
        a, b = rel
        best = None
        for k in range(self.N):
            v = F(2 * k + 1, self.N)
            c = cos_aff(a - v, b, tau).v
            best = c if best is None else Iv(max(best.a, c.a), max(best.b, c.b), True)
        return self.RN * best

    def h_D(self, rel, tau):
        """support function with derivatives: needs one vertex nearest over
        the whole tau-interval; returns None otherwise."""
        a, b = rel
        x0, x1 = a + b * tau.a, a + b * tau.b
        lo, hi = min(x0, x1), max(x0, x1)
        for k in range(self.N):
            v = F(2 * k + 1, self.N)
            # shift lo - v into [-1, 1)
            sh = 2 * floor((lo - v + 1) / 2)
            if -F(1, self.N) <= lo - v - sh and hi - v - sh <= F(1, self.N):
                c = cos_aff(a - v - sh, b, tau)
                return D(self.RN * c.v, self.RN * c.d, self.RN * c.dd)
        return None

    def G(self, X, ga, tau, deriv):
        dd = self.dirs(ga)
        phi = dd[X]
        tot = D(0)
        for i in ("e", "+", "-"):
            rel = (dd[i][0] - phi[0], dd[i][1] - phi[1])
            if deriv:
                h = self.h_D(rel, tau)
                if h is None:
                    return None
            else:
                h = D(self.h_value(rel, tau))
            if i == "e":
                lam = D(1)
            else:
                sg = -1 if i == "+" else 1
                l = sin_aff(F(1, self.M) + sg * ga[0], sg * ga[1], tau)
                inv = self.sin2M.inv()
                lam = D(l.v * inv, l.d * inv, l.dd * inv)
            tot = tot + lam * h
        return tot

    def T(self, X, Y, tau, deriv=False):
        g2, g1 = self.gam(None)
        A = self.G(X, g2, tau, deriv)
        B = self.G(Y, g1, tau, deriv)
        if A is None or B is None:
            return None
        w = cos_aff(g2[0], g2[1], tau) + cos_aff(g1[0], g1[1], tau)
        k = self.s * self.RM
        W = D(k * w.v, k * w.d, k * w.dd)
        if not deriv:
            return A.v + B.v - W.v
        return A + B - W


def prove_positive(f, lo, hi, depth=0, maxdepth=34, out=None):
    """Bisect [lo, hi] until f(interval) > 0 on every piece."""
    stack = [(lo, hi, 0)]
    n = 0
    while stack:
        a, b, d = stack.pop()
        if f(Iv(a, b, True)):
            n += 1
            continue
        if d >= maxdepth:
            raise AssertionError("cannot prove on [%s, %s] = [%.15g, %.15g]" % (a, b, float(a), float(b)))
        m = (a + b) / 2
        stack += [(a, m, d + 1), (m, b, d + 1)]
    return n


# ------------------------------------------------------- exact Q(zeta_n)
def polymul(p, q):
    r = [F(0)] * (len(p) + len(q) - 1)
    for i, x in enumerate(p):
        if x:
            for j, y in enumerate(q):
                if y:
                    r[i + j] += x * y
    return r


def polydivmod(p, q):
    p = list(p)
    out = [F(0)] * max(1, len(p) - len(q) + 1)
    while len(p) >= len(q) and any(p):
        c = p[-1] / q[-1]
        sh = len(p) - len(q)
        out[sh] = c
        for j, y in enumerate(q):
            p[sh + j] -= c * y
        while p and p[-1] == 0:
            p.pop()
    return out, p


_PHI = {}


def cyclotomic(n):
    if n in _PHI:
        return _PHI[n]
    p = [F(-1)] + [F(0)] * (n - 1) + [F(1)]
    for d in range(1, n):
        if n % d == 0:
            p, r = polydivmod(p, cyclotomic(d))
            assert not any(r)
    while p and p[-1] == 0:
        p.pop()
    _PHI[n] = p
    return p


class Cyc:
    """Q(zeta_n) elements as fractions num/den of polynomials in zeta."""

    def __init__(self, n):
        self.n = n
        self.phi = cyclotomic(n)

    def red(self, p):
        _, r = polydivmod(p, self.phi)
        return r

    def mk(self, num, den=None):
        return (self.red(num), self.red(den if den is not None else [F(1)]))

    def const(self, c):
        return ([F(c)], [F(1)])

    def zeta(self, k):
        k %= self.n
        return self.mk([F(0)] * k + [F(1)])

    def cospi(self, q):
        k = F(q) * self.n / 2
        assert k.denominator == 1, "angle not in the field"
        k = int(k)
        num = [F(0)] * self.n
        num[k % self.n] += F(1, 2)
        num[(-k) % self.n] += F(1, 2)
        return self.mk(num)

    def sinpi(self, q):
        return self.cospi(F(1, 2) - F(q))

    def add(self, x, y):
        return self.mk([a + b for a, b in _zip(polymul(x[0], y[1]), polymul(y[0], x[1]))], polymul(x[1], y[1]))

    def neg(self, x):
        return ([-c for c in x[0]], x[1])

    def sub(self, x, y):
        return self.add(x, self.neg(y))

    def mul(self, x, y):
        return self.mk(polymul(x[0], y[0]), polymul(x[1], y[1]))

    def div(self, x, y):
        assert any(y[0]), "division by zero"
        return self.mk(polymul(x[0], y[1]), polymul(x[1], y[0]))

    def is_zero(self, x):
        return not any(self.red(x[0]))

    def _val(self, p):
        """real part of p(zeta) (the value, when the element is real)."""
        s = Iv(0)
        for k, c in enumerate(p):
            if c:
                s = s + c * cospi(F(2 * k, self.n))
        return s

    def value(self, x):
        return self._val(x[0]) / self._val(x[1])

    def sign(self, x):
        if self.is_zero(x):
            return 0
        v = self.value(x)
        assert v.a > 0 or v.b < 0, "sign undecided"
        return 1 if v.a > 0 else -1

    def is_real(self, x):
        # x real  <=>  num * conj(den) - conj(num) * den == 0 (den != 0)
        def conj(p):
            q = [F(0)] * self.n
            for k, c in enumerate(p):
                q[(-k) % self.n] += c
            return self.red(q)
        return not any(self.red([a - b for a, b in _zip(polymul(x[0], conj(x[1])), polymul(conj(x[0]), x[1]))]))


def _zip(p, q):
    L = max(len(p), len(q))
    return zip(p + [F(0)] * (L - len(p)), q + [F(0)] * (L - len(q)))


class ExactModel:
    def __init__(self, K, N, M, s):
        self.K, self.N, self.M, self.s = K, N, M, s
        self.RN = K.div(K.const(1), K.mul(K.const(2), K.sinpi(F(1, N))))
        self.RM = K.div(K.const(1), K.mul(K.const(2), K.sinpi(F(1, M))))

    def h(self, rel):
        """R_N cos(pi d), d = distance to the nearest vertex (exact rational)."""
        best = None
        for k in range(self.N):
            t = rel - F(2 * k + 1, self.N)
            t -= 2 * floor((t + 1) / 2)
            if best is None or abs(t) < abs(best):
                best = t
        return self.K.mul(self.RN, self.K.cospi(best))

    def h_d(self, rel, side):
        """derivative of h(rel + theta*b) w.r.t. the angle, divided by b, on
        the branch to the side `side` of rel: -R_N sin(pi d) with d signed."""
        eps = F(1, 10 ** 9) * side
        best = None
        for k in range(self.N):
            t = rel + eps - F(2 * k + 1, self.N)
            t -= 2 * floor((t + 1) / 2)
            if best is None or abs(t) < abs(best):
                best = t
        best -= eps
        return self.K.mul(self.RN, self.K.neg(self.K.sinpi(best)))

    def G(self, X, g, deriv=False, side=1):
        K = self.K
        M = self.M
        d = {"e": F(-1, 2) + g, "+": F(1, 2) - F(1, M), "-": F(1, 2) + F(1, M)}
        b = {"e": 1, "+": 0, "-": 0}
        tot = K.const(0)
        s2 = K.sinpi(F(2, M))
        for i in ("e", "+", "-"):
            rel = d[i] - d[X]
            slope = b[i] - b[X]
            h = self.h(rel)
            if i == "e":
                lam, dlam = K.const(1), K.const(0)
            else:
                sg = -1 if i == "+" else 1
                lam = K.div(K.sinpi(F(1, M) + sg * g), s2)
                dlam = K.mul(K.const(sg), K.div(K.cospi(F(1, M) + sg * g), s2))
            if not deriv:
                tot = K.add(tot, K.mul(lam, h))
            else:
                dh = K.mul(K.const(slope), self.h_d(rel, side if slope >= 0 else -side)) if slope else K.const(0)
                tot = K.add(tot, K.add(K.mul(dlam, h), K.mul(lam, dh)))
        return tot

    def T(self, X, Y, tau, deriv=False, side=1):
        K = self.K
        g2 = tau
        g1 = tau - F(1, self.M) if self.M % 2 else tau
        if not deriv:
            w = K.mul(K.mul(self.s, self.RM), K.add(K.cospi(g2), K.cospi(g1)))
            return K.sub(K.add(self.G(X, g2), self.G(Y, g1)), w)
        w = K.mul(K.mul(self.s, self.RM), K.neg(K.add(K.sinpi(g2), K.sinpi(g1))))
        return K.sub(K.add(self.G(X, g2, True, side), self.G(Y, g1, True, side)), w)


# ----------------------------------------------------------- s* values
def tan(K, q):
    return K.div(K.sinpi(q), K.cospi(q))


def s_452(K):
    return K.mul(K.add(K.const(4), tan(K, F(1, 5))), tan(K, F(1, 10)))


def s_562(K):
    return K.add(K.sinpi(F(1, 5)), K.sinpi(F(2, 5)))


def s_652(K):
    sq3 = K.mul(K.const(2), K.cospi(F(1, 6)))
    return K.add(K.mul(K.const(4), K.mul(sq3, K.sinpi(F(1, 10)))), tan(K, F(1, 10)))


def s_762(K):
    sq3 = K.mul(K.const(2), K.cospi(F(1, 6)))
    cot7 = K.div(K.cospi(F(1, 7)), K.sinpi(F(1, 7)))
    inner = K.add(K.mul(K.const(F(1, 2)), cot7),
                  K.div(K.add(K.cospi(F(2, 21)), K.mul(cot7, K.sinpi(F(4, 21)))), sq3))
    return K.div(inner, K.cospi(F(1, 42)))


# --------------------------------------------------------- packings (exact)
class Geo:
    def __init__(self, K):
        self.K = K

    def e(self, q):
        return (self.K.cospi(q), self.K.sinpi(q))

    def dot(self, u, v):
        K = self.K
        return K.add(K.mul(u[0], v[0]), K.mul(u[1], v[1]))

    def addp(self, u, v):
        return (self.K.add(u[0], v[0]), self.K.add(u[1], v[1]))

    def scl(self, u, k):
        return (self.K.mul(u[0], k), self.K.mul(u[1], k))


def polygon(G, N, centre, phi):
    """vertices of the regular N-gon of side 1, outward face normal e(phi)."""
    K = G.K
    R = K.div(K.const(1), K.mul(K.const(2), K.sinpi(F(1, N))))
    return [G.addp(centre, G.scl(G.e(phi + F(2 * k + 1, N)), R)) for k in range(N)]


def container_ok(G, M, s, theta0, pts):
    """closed regular M-gon of side s centred at 0, vertices at angles
    theta0 + 2k/M (units of pi): edge normals theta0 + (2k+1)/M, inradius
    s/(2 tan(pi/M)). Returns the number of contacts (equalities)."""
    K = G.K
    r = K.div(K.mul(s, K.cospi(F(1, M))), K.mul(K.const(2), K.sinpi(F(1, M))))
    contacts = 0
    for p in pts:
        for k in range(M):
            m = G.e(theta0 + F(2 * k + 1, M))
            sg = K.sign(K.sub(r, G.dot(m, p)))
            assert sg >= 0, "vertex outside the container"
            contacts += sg == 0
    return contacts


def separated(G, A, B, u):
    K = G.K
    va = [G.dot(u, p) for p in A]
    vb = [G.dot(u, p) for p in B]
    # every a <= every b: check max a <= min b pairwise, exactly
    worst = 1
    for x in va:
        for y in vb:
            sg = K.sign(K.sub(y, x))
            assert sg >= 0, "not separated"
            worst = min(worst, sg)
    return worst == 0


def support_exact(G, verts, n):
    K = G.K
    best = None
    for v in verts:
        d = G.dot(n, v)
        if best is None or K.sign(K.sub(d, best)) > 0:
            best = d
    return best


def in_corner(G, N, M, s, theta0, vertex_index, phi):
    """the piece with orientation phi touching both edges at the container
    vertex `vertex_index` (container vertices at theta0 + 2k/M): solve
    m1.c = r - h(m1), m2.c = r - h(m2) by Cramer's rule."""
    K = G.K
    r = K.div(K.mul(s, K.cospi(F(1, M))), K.mul(K.const(2), K.sinpi(F(1, M))))
    va = theta0 + F(2 * vertex_index, M)
    m1, m2 = G.e(va - F(1, M)), G.e(va + F(1, M))
    zero = (K.const(0), K.const(0))
    V0 = polygon(G, N, zero, phi)
    b1 = K.sub(r, support_exact(G, V0, m1))
    b2 = K.sub(r, support_exact(G, V0, m2))
    det = K.sub(K.mul(m1[0], m2[1]), K.mul(m1[1], m2[0]))
    cx = K.div(K.sub(K.mul(b1, m2[1]), K.mul(b2, m1[1])), det)
    cy = K.div(K.sub(K.mul(m1[0], b2), K.mul(m2[0], b1)), det)
    return polygon(G, N, (cx, cy), phi)


def check_packings():
    out = {}
    # 4/5/2: the domino. pentagon with apex up (vertices at 1/2 + 2k/5), side s
    K = Cyc(40)
    G = Geo(K)
    s = s_452(K)
    r5 = K.div(K.mul(s, K.cospi(F(1, 5))), K.mul(K.const(2), K.sinpi(F(1, 5))))
    y0 = K.neg(r5)  # the base line
    half = K.const(F(1, 2))
    pts = []
    for dy in (0, 1, 2):
        y = K.add(y0, K.const(dy))
        pts += [(half, y), (K.neg(half), y)]
    A = pts[0:4]
    B = pts[2:6]
    c = container_ok(G, 5, s, F(1, 2), A + B)
    sep = separated(G, A, B, G.e(F(1, 2)))
    out["4/5/2 domino"] = {"contacts": c, "touch": sep}
    # 5/6/2: B pentagon standing on [-1/2,1/2]x{0}, apex (0, s); A = -B;
    # hexagon vertices s e(1/2 + k/3)
    K = Cyc(60)
    G = Geo(K)
    s = s_562(K)
    c72, s72 = K.cospi(F(2, 5)), K.sinpi(F(2, 5))
    B = [(half, K.const(0)), (K.neg(half), K.const(0)), (K.add(half, c72), s72),
         (K.neg(K.add(half, c72)), s72), (K.const(0), s)]
    # check B is a regular pentagon of side 1: all sides 1 and convex order
    order = [0, 2, 4, 3, 1]
    for i in range(5):
        p, q = B[order[i]], B[order[(i + 1) % 5]]
        d = (K.sub(p[0], q[0]), K.sub(p[1], q[1]))
        assert K.is_zero(K.sub(G.dot(d, d), K.const(1))), "side not 1"
    # and its diagonals are the golden ratio (so it is regular)
    phi_g = K.mul(K.const(2), K.cospi(F(1, 5)))
    for i in range(5):
        p, q = B[order[i]], B[order[(i + 2) % 5]]
        d = (K.sub(p[0], q[0]), K.sub(p[1], q[1]))
        assert K.is_zero(K.sub(G.dot(d, d), K.mul(phi_g, phi_g))), "diagonal"
    A = [(K.neg(p[0]), K.neg(p[1])) for p in B]
    c = container_ok(G, 6, s, F(1, 2), A + B)
    sep = separated(G, A, B, G.e(F(1, 2)))
    out["5/6/2 face-to-face"] = {"contacts": c, "touch": sep}
    # 6/5/2: u = e(108 deg) = e(3/5); B: face normal along -u (phi = -2/5) in
    # the apex corner; A: face normal along u (phi = 3/5) in the corner at
    # s R5 e(-54 deg) = container vertex index 3 (1/2 + 6/5 = 17/10 = -3/10)
    K = Cyc(60)
    G = Geo(K)
    s = s_652(K)
    Bv = in_corner(G, 6, 5, s, F(1, 2), 0, F(-2, 5))
    Av = in_corner(G, 6, 5, s, F(1, 2), 3, F(3, 5))
    c = container_ok(G, 5, s, F(1, 2), Av + Bv)
    sep = separated(G, Av, Bv, G.e(F(3, 5)))
    # do they share a whole face? count vertices of each on the common line
    t = support_exact(G, Av, G.e(F(3, 5)))
    onA = sum(K.is_zero(K.sub(G.dot(G.e(F(3, 5)), p), t)) for p in Av)
    onB = sum(K.is_zero(K.sub(G.dot(G.e(F(3, 5)), p), t)) for p in Bv)
    same = sum(any(K.is_zero(K.sub(p[0], q[0])) and K.is_zero(K.sub(p[1], q[1])) for q in Bv) for p in Av)
    out["6/5/2"] = {"contacts": c, "touch": sep, "A_vertices_on_line": onA, "B_vertices_on_line": onB,
                    "common_vertices": same}
    # 7/6/2: B with phi = -1/2 + 1/42 in the apex corner of the hexagon with
    # vertices s e(1/2 + k/3); A = -B; u = e(1/2 + 1/42)
    K = Cyc(84)
    G = Geo(K)
    s = s_762(K)
    Bv = in_corner(G, 7, 6, s, F(1, 2), 0, F(-1, 2) + F(1, 42))
    Av = [(K.neg(p[0]), K.neg(p[1])) for p in Bv]
    c = container_ok(G, 6, s, F(1, 2), Av + Bv)
    u = G.e(F(1, 2) + F(1, 42))
    sep = separated(G, Av, Bv, u)
    onB = sum(K.is_zero(G.dot(u, p)) for p in Bv)
    out["7/6/2"] = {"contacts": c, "touch": sep, "B_vertices_on_line_u.x=0": onB}
    return out


# --------------------------------------------------------------- Lemma 7
PROBS = {
    "4/5/2": dict(N=4, M=5, n=40, s=s_452, anchors=[F(0), F(1, 5)]),
    "6/5/2": dict(N=6, M=5, n=60, s=s_652, anchors=[F(1, 10)]),
    "7/6/2": dict(N=7, M=6, n=84, s=s_762, anchors=[F(1, 42)]),
}
PAIRS = [X + Y for X in "e+-" for Y in "e+-"]


def lemma7(name):
    sp = PROBS[name]
    K = Cyc(sp["n"])
    s = sp["s"](K)
    assert K.is_real(s)
    E = ExactModel(K, sp["N"], sp["M"], s)
    Mdl = Model(sp["N"], sp["M"], K.value(s))
    top = F(1, sp["M"])
    report = {"s*": "%.16f" % float(K.value(s).a)}
    # exact values at the anchors
    zero = {}
    for t0 in sp["anchors"]:
        zs = []
        for p in PAIRS:
            sg = K.sign(E.T(p[0], p[1], t0))
            assert sg >= 0, "T_%s(%s) < 0" % (p, t0)
            if sg == 0:
                zs.append(p)
        zero[t0] = zs
    report["zeros"] = {str(k): v for k, v in zero.items()}
    # neighbourhoods: for each zero pair and side, derivative arguments
    nb = []
    blocks = {p: [] for p in PAIRS}  # intervals already proved per pair
    for t0, zs in zero.items():
        for p in zs:
            for side in (-1, 1):
                if (t0 == 0 and side < 0) or (t0 == top and side > 0):
                    continue
                # one-sided first derivative at t0 (exact, theta-derivative)
                d1 = E.T(p[0], p[1], t0, deriv=True, side=side)
                sg = K.sign(d1)
                if sg * side > 0:
                    # first order: T' has sign `side` near t0 -> find eps
                    for eps in (F(1, 50), F(1, 100), F(1, 200), F(1, 500), F(1, 1000), F(1, 2000), F(1, 5000)):
                        a, b = (t0, t0 + eps) if side > 0 else (t0 - eps, t0)
                        a, b = max(a, F(0)), min(b, top)
                        Td = Mdl.T(p[0], p[1], Iv(a, b, True), deriv=True)
                        if Td is not None and ((side > 0 and Td.d.a > 0) or (side < 0 and Td.d.b < 0)):
                            blocks[p].append((a, b))
                            nb.append((p, str(t0), side, "first order", str(eps)))
                            break
                    else:
                        raise AssertionError("no first-order neighbourhood for %s at %s" % (p, t0))
                elif sg == 0:
                    # second order: T'(t0) = 0 from this side, need T'' > 0
                    for eps in (F(1, 50), F(1, 100), F(1, 200), F(1, 500), F(1, 1000)):
                        a, b = (t0, t0 + eps) if side > 0 else (t0 - eps, t0)
                        # split into a few pieces for tighter enclosures
                        k = 8
                        # one closed branch over the whole side interval (no
                        # kink inside), so T is C^2 there
                        ok = Mdl.T(p[0], p[1], Iv(a, b, True), deriv=True) is not None
                        for j in range(k if ok else 0):
                            aa, bb = a + (b - a) * j / k, a + (b - a) * (j + 1) / k
                            Td = Mdl.T(p[0], p[1], Iv(aa, bb, True), deriv=True)
                            if Td is None or Td.dd.a <= 0:
                                ok = False
                                break
                        if ok:
                            blocks[p].append((a, b))
                            nb.append((p, str(t0), side, "second order (T(t0)=T'(t0)=0, T''>0)", str(eps)))
                            break
                    else:
                        raise AssertionError("no second-order neighbourhood for %s at %s" % (p, t0))
                else:
                    raise AssertionError("T' has the wrong sign at a zero: %s at %s side %d" % (p, t0, side))
    report["neighbourhoods"] = nb
    # the rest, per pair, by bisection on the value
    counts = {}
    for p in PAIRS:
        cuts = sorted(blocks[p])
        cur = F(0)
        gaps = []
        for a, b in cuts:
            if a > cur:
                gaps.append((cur, a))
            cur = max(cur, b)
        if cur < top:
            gaps.append((cur, top))
        n = 0
        for a, b in gaps:
            n += prove_positive(lambda iv: Mdl.T(p[0], p[1], iv).a > 0, a, b)
        counts[p] = n
    report["value_boxes_per_pair"] = counts
    return report


def main():
    t0 = time.time()
    names = [a for a in sys.argv[1:]] or ["packings", "4/5/2", "6/5/2", "7/6/2"]
    for nm in names:
        if nm == "packings":
            print("packings:", check_packings())
        else:
            print(nm, lemma7(nm))
        sys.stdout.flush()
    print("INDEPENDENT CHECK PASSED (%.1f s)" % (time.time() - t0))


if __name__ == "__main__":
    main()
