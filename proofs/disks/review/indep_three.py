"""Independent review check for docs/proofs/disks-three.md (three disks in a regular M-gon).

Written without reusing any code of proofs/disks/python or proofs/disks/ts, and by a different method:
it does not use Lemmas 6-8 or the square-root branches. It proves directly

    (*)  for all p, q, q' on the boundary of the unit-side regular M-gon K:
         min(|pq|, |pq'|, |qq'|) <= d_M,

which with Lemma 5 of the page (pushing three points to the boundary) gives delta_M <= d_M.

Method. By the dihedral symmetry, p = v_0 + lam t_0 with lam in [0, 1/2]; q = v_j + mu t_j and
q' = v_j' + nu t_j' with mu, nu in [0, 1] and j <= j'. The three squared distances
f1 = |p - q|^2 (in lam, mu), f2 = |p - q'|^2 (in lam, nu), f3 = |q - q'|^2 (in mu, nu) are convex
quadratics, so the maximum of each over a box is attained at a corner. A box is settled when some
f_i has all corner values <= d^2 (rational interval arithmetic, outward rounding to 2^-S).

Tight configurations (the triangle A X Y of Lemma 4 with one vertex on the half edge) cannot be
settled by boxes. Around each, with x0 the exact configuration (f_i(x0) = d^2 for i = 1, 2, 3 by
Lemma 4 and the symmetry of K) and Delta = x - x0 in the cone of admissible directions:
    f_i(x0 + Delta) - d^2 = grad f_i(x0) . Delta + Q_i(Delta),   0 <= Q_i(Delta) <= 4 |Delta|_inf^2
(Q_i is |a t - b t'|^2 for two of the coordinate increments a, b and unit vectors t, t').
A certificate kappa > 0 with min_i grad f_i(x0) . Delta <= -kappa for every Delta in the cone with
|Delta|_inf = 1 (checked on the faces of the unit cube by bisection; the bound is linear in Delta,
so corners of each face square suffice, also with interval gradients) gives
min_i f_i(x) - d^2 <= -kappa t + 4 t^2 <= 0 for t = |Delta|_inf <= kappa / 4.
Boxes inside that neighbourhood are settled by it.

Constants: pi from Gauss's formula pi/4 = 12 atan(1/18) + 8 atan(1/57) - 5 atan(1/239) with
alternating-series bounds; cos and sin by Taylor polynomials at a dyadic point with the Lagrange
remainder plus the Lipschitz bound for the rounding of the argument. Floating point is used only to
print.

Usage: python3 proofs/disks/review/indep_three.py [M ...]   (default 4 5 7 8)
"""

import sys
import time
from fractions import Fraction as Fr

sys.dont_write_bytecode = True

# ------------------------------------------------------------------ rational enclosures (Fractions)


def atan_inv(n, terms):
    s = Fr(0)
    for k in range(terms):
        s += Fr((-1) ** k, (2 * k + 1) * n ** (2 * k + 1))
    t = Fr(1, (2 * terms + 1) * n ** (2 * terms + 1))
    return (s, s + t) if terms % 2 == 0 else (s - t, s)


def pi_bounds():
    a = atan_inv(18, 40)
    b = atan_inv(57, 40)
    c = atan_inv(239, 40)
    lo = 4 * (12 * a[0] + 8 * b[0] - 5 * c[1])
    hi = 4 * (12 * a[1] + 8 * b[1] - 5 * c[0])
    assert 0 < hi - lo < Fr(1, 10**60)
    return lo, hi


PI = pi_bounds()
GRID = 1 << 230


def trig(num, den, which):
    """Rational enclosure (lo, hi) of cos or sin of x = pi * num / den, 0 <= x <= 2 pi."""
    xlo, xhi = PI[0] * Fr(num, den), PI[1] * Fr(num, den)
    if num < 0 or xhi > 7:
        raise ValueError("argument out of range")
    a = Fr((xlo.numerator * GRID) // xlo.denominator, GRID)  # dyadic a <= xlo
    lip = xhi - a  # |cos x - cos a|, |sin x - sin a| <= |x - a| <= lip for x in [xlo, xhi]
    start = 0 if which == "cos" else 1
    term = Fr(1)
    for i in range(1, start + 1):
        term = term * a / i
    s = Fr(0)
    n = start
    sign = 1
    while True:
        s += sign * term
        term = term * a * a / ((n + 1) * (n + 2))
        n += 2
        sign = -sign
        if term < Fr(1, 10**70):
            err = term + lip  # Lagrange remainder |a|^n/n! (n = degree + 1 or + 2) and the rounding
            return s - err, s + err


def fr_mul(a, b):
    p = (a[0] * b[0], a[0] * b[1], a[1] * b[0], a[1] * b[1])
    return min(p), max(p)


def fr_div(a, b):
    assert b[0] > 0 or b[1] < 0
    return fr_mul(a, (1 / b[1], 1 / b[0]))


def fr_add(a, b):
    return a[0] + b[0], a[1] + b[1]


def fr_sub(a, b):
    return a[0] - b[1], a[1] - b[0]


# ------------------------------------------------------------------ fixed-point intervals (ints)

S = 100


def fx(q):
    """Fraction interval (lo, hi) -> integer interval on the grid 2^-S, rounded outward."""
    lo, hi = q
    return ((lo.numerator << S) // lo.denominator, -((-(hi.numerator << S)) // hi.denominator))


def iadd(a, b):
    return a[0] + b[0], a[1] + b[1]


def isub(a, b):
    return a[0] - b[1], a[1] - b[0]


def imul(a, b):
    p = (a[0] * b[0], a[0] * b[1], a[1] * b[0], a[1] * b[1])
    return min(p) >> S, -((-max(p)) >> S)


def ifl(x):
    return x / (1 << S)


# ------------------------------------------------------------------ the polygon and the triangle


class Polygon:
    def __init__(self, M):
        self.M = M
        self.k = k = M // 3
        sin1 = trig(1, M, "sin")
        R = fr_div((Fr(1), Fr(1)), fr_mul((Fr(2), Fr(2)), sin1))  # circumradius of the unit-side M-gon
        self.v = []
        for j in range(M):
            c = trig(2 * j, M, "cos")
            s = trig(2 * j, M, "sin")
            self.v.append((fr_mul(R, c), fr_mul(R, s)))
        self.t = [(fr_sub(self.v[(j + 1) % M][0], self.v[j][0]), fr_sub(self.v[(j + 1) % M][1], self.v[j][1])) for j in range(M)]
        # d_M from the closed form
        th_num, th_den = 6 * k + 3 - M, 3 * M
        num = fr_mul(trig(k, M, "sin"), trig(k + 1, M, "sin"))
        den = fr_mul(sin1, trig(th_num, th_den, "sin"))
        self.d = fr_div(num, den)
        self.d2 = fr_mul(self.d, self.d)
        self.tan = fr_div(sin1, trig(1, M, "cos"))
        self.s3 = fr_add(self.tan, fr_div((Fr(1), Fr(1)), self.d))
        # Lemma 4 recomputed geometrically: X = A + rho w, w = e(150 deg), on the line of e_k
        sq3h = (Fr(1732050807568877293527446341505872366942805253810380628055806, 10**60),
                Fr(1732050807568877293527446341505872366942805253810380628055807, 10**60))
        sq3h = (sq3h[0] / 2, sq3h[1] / 2)
        assert sq3h[0] ** 2 * 4 < 3 < sq3h[1] ** 2 * 4
        w = ((-sq3h[1], -sq3h[0]), (Fr(1, 2), Fr(1, 2)))
        A = self.v[0]
        tk, vk = self.t[k], self.v[k]

        def cross(a, b):
            return fr_sub(fr_mul(a[0], b[1]), fr_mul(a[1], b[0]))

        def sub(a, b):
            return (fr_sub(a[0], b[0]), fr_sub(a[1], b[1]))

        rho = fr_div(cross(tk, sub(vk, A)), cross(tk, w))
        X = (fr_add(A[0], fr_mul(rho, w[0])), fr_add(A[1], fr_mul(rho, w[1])))
        dXk = sub(X, vk)
        self.muX = fr_add(fr_mul(dXk[0], tk[0]), fr_mul(dXk[1], tk[1]))
        self.rho = rho
        assert not (rho[1] < self.d[0] or self.d[1] < rho[0]), "geometric |AX| and the closed form disagree"
        # fixed-point copies
        self.V = [(fx(a), fx(b)) for a, b in self.v]
        self.T = [(fx(a), fx(b)) for a, b in self.t]
        self.D2 = fx(self.d2)


def fmt(q, n=15):
    """Exact decimal of the enclosure's midpoint rounded to n places; the enclosure must be much narrower."""
    lo, hi = q
    assert (hi - lo) * 10 ** (n + 2) < 1, "enclosure too wide to print"
    m = (lo + hi) / 2 * 10**n
    r = (2 * m.numerator + m.denominator) // (2 * m.denominator)
    sg = "-" if r < 0 else ""
    t = str(abs(r)).rjust(n + 1, "0")
    return f"{sg}{t[:-n]}.{t[-n:]}"


# ------------------------------------------------------------------ squared distances as quadratics


def quad(P, ja, jb, a_on_e0=False):
    """Coefficients of |(v_ja + x t_ja) - (v_jb + y t_jb)|^2 = c0 + c1 x + c2 y + c3 x^2 + c4 x y + c5 y^2."""
    va, ta, vb, tb = P.V[ja], P.T[ja], P.V[jb], P.T[jb]
    ax, ay = isub(va[0], vb[0]), isub(va[1], vb[1])

    def dot(u, w):
        return iadd(imul(u[0], w[0]), imul(u[1], w[1]))

    a = (ax, ay)
    c0 = dot(a, a)
    c1 = imul(dot(a, ta), (2 << S, 2 << S))
    c2 = imul(dot(a, tb), (-(2 << S), -(2 << S)))
    c3 = dot(ta, ta)
    c4 = imul(dot(ta, tb), (-(2 << S), -(2 << S)))
    c5 = dot(tb, tb)
    return (c0, c1, c2, c3, c4, c5)


def qeval(c, x, y):
    """Interval value of the quadratic at the exact grid point (x, y) (ints on the grid 2^-S)."""
    X, Y = (x, x), (y, y)
    r = iadd(c[0], imul(c[1], X))
    r = iadd(r, imul(c[2], Y))
    r = iadd(r, imul(c[3], imul(X, X)))
    r = iadd(r, imul(c[4], imul(X, Y)))
    r = iadd(r, imul(c[5], imul(Y, Y)))
    return r


def qmax_hi(c, x0, x1, y0, y1):
    """Upper bound of the max over the box of a convex quadratic: max over the 4 corners."""
    return max(qeval(c, x, y)[1] for x in (x0, x1) for y in (y0, y1))


def qgrad(c, x, y):
    """Interval gradient at interval point (x, y)."""
    two = (2 << S, 2 << S)
    gx = iadd(iadd(c[1], imul(two, imul(c[3], x))), imul(c[4], y))
    gy = iadd(iadd(c[2], imul(c[4], x)), imul(two, imul(c[5], y)))
    return gx, gy


# ------------------------------------------------------------------ tight configurations and cones


def tight_configs(P):
    """Exact tight configurations as (edge pair, box enclosing x0, cone) with lam on the half edge."""
    M, k = P.M, P.k
    one = (Fr(1), Fr(1))
    zero = (Fr(0), Fr(0))
    muX = P.muX
    out = []
    # T0: p = A = v_0 (lam = 0), q = X on e_k (mu_X), q' = Y on e_(M-1-k) (1 - mu_X)
    out.append(((k, M - 1 - k), (zero, muX, fr_sub(one, muX)), ("ge", "free", "free"), "T0: p = A"))
    if muX[1] <= Fr(1, 2):
        lam, m, jy, muy = muX, (-k) % M, (M - 1 - 2 * k) % M, fr_sub(one, muX)
    elif muX[0] > Fr(1, 2):
        lam, m, jy, muy = fr_sub(one, muX), (k + 1) % M, (2 * k + 1 - M) % M, muX
    else:
        raise AssertionError("mu_X too close to 1/2")
    assert Fr(0) < lam[0] and lam[1] < Fr(1, 2)
    out.append((((m - 1) % M, jy), (lam, one, muy), ("free", "le", "free"), f"T*: p = image of X, q = v_{m} on e_{(m - 1) % M} (mu = 1)"))
    out.append(((m, jy), (lam, zero, muy), ("free", "ge", "free"), f"T*: p = image of X, q = v_{m} on e_{m} (mu = 0)"))
    canon = []
    for (ja, jb), (l, a, b), (cl, ca, cb), name in out:
        if ja > jb:
            ja, jb, a, b, ca, cb = jb, ja, b, a, cb, ca
        canon.append(((ja, jb), (l, a, b), (cl, ca, cb), name))
    return canon


def functions(P, ja, jb):
    """f1(lam, mu), f2(lam, nu), f3(mu, nu) as quadratics."""
    return quad(P, 0, ja), quad(P, 0, jb), quad(P, ja, jb)


def certify_cone(P, cfg, kappa):
    """Check min_i grad f_i(x0) . D <= -kappa on the cone part of the unit cube surface."""
    (ja, jb), box, cone, _ = cfg
    f1, f2, f3 = functions(P, ja, jb)
    L, U, W = (fx(c) for c in box)
    g1 = qgrad(f1, L, U)  # d/dlam, d/dmu
    g2 = qgrad(f2, L, W)  # d/dlam, d/dnu
    g3 = qgrad(f3, U, W)  # d/dmu, d/dnu
    zero = (0, 0)
    grads = [(g1[0], g1[1], zero), (g2[0], zero, g2[1]), (zero, g3[0], g3[1])]
    rng = {"ge": (Fr(0), Fr(1)), "le": (Fr(-1), Fr(0)), "free": (Fr(-1), Fr(1))}
    K = int(kappa * (1 << S))
    squares = 0

    def ok_square(corners):
        for g in grads:
            worst = None
            for c in corners:
                val = (0, 0)
                for gi, ci in zip(g, c):
                    cc = fx((ci, ci))
                    val = iadd(val, imul(gi, cc))
                worst = val[1] if worst is None else max(worst, val[1])
            if worst <= -K:
                return True
        return False

    for axis in range(3):
        for sgn in (Fr(-1), Fr(1)):
            lo, hi = rng[cone[axis]]
            if not (lo <= sgn <= hi):
                continue
            others = [i for i in range(3) if i != axis]
            stack = [(rng[cone[others[0]]], rng[cone[others[1]]], 0)]
            while stack:
                (a0, a1), (b0, b1), depth = stack.pop()
                squares += 1
                corners = []
                for a in (a0, a1):
                    for b in (b0, b1):
                        c = [None] * 3
                        c[axis], c[others[0]], c[others[1]] = sgn, a, b
                        corners.append(c)
                if ok_square(corners):
                    continue
                if depth > 14:
                    return False, squares
                am, bm = (a0 + a1) / 2, (b0 + b1) / 2
                stack += [((a0, am), (b0, bm), depth + 1), ((am, a1), (b0, bm), depth + 1),
                          ((a0, am), (bm, b1), depth + 1), ((am, a1), (bm, b1), depth + 1)]
    return True, squares


# ------------------------------------------------------------------ the global bisection


def bisect_pair(P, ja, jb, locals_, max_depth=60):
    f1, f2, f3 = functions(P, ja, jb)
    d2lo = P.D2[0]
    half = 1 << (S - 1)
    oneS = 1 << S
    stack = [(0, half, 0, oneS, 0, oneS, 0)]
    count = 0
    by_local = 0
    while stack:
        l0, l1, m0, m1, n0, n1, depth = stack.pop()
        count += 1
        if (qmax_hi(f1, l0, l1, m0, m1) <= d2lo or qmax_hi(f3, m0, m1, n0, n1) <= d2lo
                or qmax_hi(f2, l0, l1, n0, n1) <= d2lo):
            continue
        inside = False
        for (lo, hi) in locals_:
            if lo[0] <= l0 and l1 <= hi[0] and lo[1] <= m0 and m1 <= hi[1] and lo[2] <= n0 and n1 <= hi[2]:
                inside = True
                break
        if inside:
            by_local += 1
            continue
        if depth >= max_depth:
            return False, count, (ifl(l0), ifl(l1), ifl(m0), ifl(m1), ifl(n0), ifl(n1)), by_local
        wl, wm, wn = 2 * (l1 - l0), m1 - m0, n1 - n0  # lam range is half as long: weight it double
        if wl >= wm and wl >= wn:
            c = (l0 + l1) >> 1
            stack += [(l0, c, m0, m1, n0, n1, depth + 1), (c, l1, m0, m1, n0, n1, depth + 1)]
        elif wm >= wn:
            c = (m0 + m1) >> 1
            stack += [(l0, l1, m0, c, n0, n1, depth + 1), (l0, l1, c, m1, n0, n1, depth + 1)]
        else:
            c = (n0 + n1) >> 1
            stack += [(l0, l1, m0, m1, n0, c, depth + 1), (l0, l1, m0, m1, c, n1, depth + 1)]
    return True, count, None, by_local


def run(M):
    t0 = time.time()
    P = Polygon(M)
    print(f"M={M}: k={P.k}")
    print(f"  d_M  = {fmt(P.d, 30)}   (closed form; geometric |AX| agrees: {fmt(P.rho, 15)})")
    print(f"  s3   = {fmt(P.s3, 30)}")
    print(f"  mu_X = {fmt(P.muX, 15)}")
    assert P.d[0] > 1, "d_M > 1 fails"
    cfgs = tight_configs(P)
    locals_by_pair = {}
    for cfg in cfgs:
        (ja, jb), box, cone, name = cfg
        # consistency: all three squared distances at the enclosure of x0 contain d^2
        f1, f2, f3 = functions(P, ja, jb)
        L, U, W = (fx(c) for c in box)
        for f, x, y in ((f1, L, U), (f2, L, W), (f3, U, W)):
            v = iadd(iadd(f[0], imul(f[1], x)), iadd(imul(f[2], y), iadd(imul(f[3], imul(x, x)), iadd(imul(f[4], imul(x, y)), imul(f[5], imul(y, y))))))
            assert v[0] - (1 << 40) <= P.D2[1] and P.D2[0] <= v[1] + (1 << 40), f"tight value mismatch at {name}"
        kappa = Fr(1, 4)
        while True:
            ok, nsq = certify_cone(P, cfg, kappa)
            if ok or kappa < Fr(1, 1 << 12):
                break
            kappa /= 2
        assert ok, f"cone certificate failed at {name}"
        rho = kappa / 4
        lo = tuple(fx(c)[1] - int(rho * (1 << S)) for c in box)
        hi = tuple(fx(c)[0] + int(rho * (1 << S)) for c in box)
        locals_by_pair.setdefault((ja, jb), []).append((lo, hi))
        print(f"  local: {name}; edges {ja},{jb}; x0 = ({fmt(box[0], 12)}, {fmt(box[1], 12)}, {fmt(box[2], 12)}); "
              f"cone {cone}; kappa = {kappa}; radius {rho} ({nsq} face squares)")
    total = 0
    for ja in range(M):
        for jb in range(ja, M):
            ok, n, where, nloc = bisect_pair(P, ja, jb, locals_by_pair.get((ja, jb), []))
            total += n
            if not ok:
                print(f"  FAIL: edges {ja},{jb}: unsettled box {where}")
                return False
    print(f"  (*) proved: {total} boxes over {M * (M + 1) // 2} edge pairs; {time.time() - t0:.1f} s")
    return True


def control(M):
    """Negative control: with d^2 lowered by one part in 10^6 the bisection must fail."""
    P = Polygon(M)
    P.D2 = (P.D2[0] - P.D2[0] // 10**6, P.D2[1] - P.D2[0] // 10**6)
    cfgs = tight_configs(P)
    (ja, jb) = cfgs[0][0]
    ok, n, where, _ = bisect_pair(P, ja, jb, [], max_depth=36)
    print(f"  control M={M}: lowered d^2, edges {ja},{jb}: {'FAILED as it must' if not ok else 'UNEXPECTEDLY SUCCEEDED'}")
    P = Polygon(M)
    ok2, _, _, _ = bisect_pair(P, ja, jb, [], max_depth=36)
    print(f"  control M={M}: true d^2 without the local lemmas, edges {ja},{jb}: {'FAILED as it must' if not ok2 else 'UNEXPECTEDLY SUCCEEDED'}")
    return not ok and not ok2


if __name__ == "__main__":
    Ms = [int(a) for a in sys.argv[1:]] or [4, 5, 7, 8]
    good = True
    for M in Ms:
        good &= run(M)
        good &= control(M)
    print("all checks passed" if good else "FAILURES")
    sys.exit(0 if good else 1)
