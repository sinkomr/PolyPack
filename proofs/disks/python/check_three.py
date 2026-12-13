"""Checker A for docs/proofs/disks-three.md: three disks of diameter 1 in a regular M-gon.

Run from the repository root:

    python3 proofs/disks/python/check_three.py          # M = 4, 5, 7, 8, 10, 11, ..., 20 (Theorem 1)
    python3 proofs/disks/python/check_three.py 5        # one M

Standard library only. Exact work is in the cyclotomic field Q(zeta_N), N = lcm(4M, 12); interval
work uses rational endpoints rounded outward (exact.Iv). Floating point is never used for a claim.

For each M it establishes:

  Lemma 4 (the triangle). In the M-gon with circumradius 1 and vertices v_j = zeta_M^j, the points
    A = v_0, X = A + rho e(150 deg) on the edge e_k = [v_k, v_k+1] (k = floor(M/3)) and Y = conj(X)
    form an equilateral triangle of side rho, with X strictly inside e_k; rho / (2 sin(pi/M)) equals
    the closed form d_M = sin(k pi/M) sin((k+1) pi/M) / (sin(pi/M) sin((2k+1) pi/M - pi/3)); d_M > 1.
  Packing. The three centres (1/rho) e^{i theta0} {A, X, Y}, theta0 = -pi/2 + pi/M, lie in the
    container of side s3 = tan(pi/M) + 1/d_M (site frame), each disk inside it, pairwise distance 1.
  Lemma 8 (the isosceles lemma), for the unit-side M-gon K: for every p on the half edge
    [v_0, (v_0 + v_1)/2] and q, q' on the boundary with |p - q| = |p - q'| = d_M, |q - q'| <= d_M.
    Proof by computer: for each pair of "branches" (edge j, sign s) and (edge j', sign s'), with
    q = v_j + mu t_j, mu = beta_j(lambda) + s sqrt(d^2 - delta_j(lambda)^2) (the two points of the
    line of e_j at distance d from p = v_0 + lambda t_0), a bisection over lambda in [0, 1/2] with
    interval arithmetic shows h = |q - q'|^2 <= d^2 wherever mu, mu' lie in [0, 1]; around the two
    places where equality holds (lambda = 0, and lambda* where p is the image of X) a local lemma
    replaces the bisection: exact values at the tight point plus certified signs of derivatives.
"""

import sys
from fractions import Fraction
from math import gcd
from pathlib import Path

sys.dont_write_bytecode = True  # keep the repository free of __pycache__
sys.path.insert(0, str(Path(__file__).resolve().parent))
from exact import Field, Iv, cross, dot  # noqa: E402

failures = []


def check(cond, msg):
    if not cond:
        failures.append(msg)
        print("FAIL:", msg)
    return cond


def lcm(a, b):
    return a * b // gcd(a, b)


def decimal(iv, digits):
    """The value rounded to `digits` places (half up), certified by the enclosure.

    Rounding x -> floor(10^digits x + 1/2) is nondecreasing, so when both endpoints of the
    enclosure round to the same integer n, the enclosed true value rounds to n as well; otherwise
    the enclosure straddles a rounding boundary and no digits are claimed.
    """

    def rnd(x):
        m = x * 10**digits
        return (m.numerator * 2 + m.denominator) // (2 * m.denominator)

    n = rnd(iv.lo)
    if rnd(iv.hi) != n:
        raise AssertionError("enclosure straddles a rounding boundary; refine it")
    sign = "-" if n < 0 else ""
    s = str(abs(n)).rjust(digits + 1, "0")
    return sign + s[:-digits] + "." + s[-digits:]


# ---------------------------------------------------------------------------------------------
# Lemma 4 and the packing
# ---------------------------------------------------------------------------------------------


class Exact:
    """Exact data of the optimal configuration for one M."""

    def __init__(self, M):
        self.M = M
        self.k = k = M // 3
        self.N = N = lcm(4 * M, 12)
        self.K = K = Field(N)
        self.v = [K.e(j, M) for j in range(M)]  # circumradius 1
        self.t = [self.v[(j + 1) % M] - self.v[j] for j in range(M)]
        self.sigma = K.sin(1, 2 * M) * 2  # side length, 2 sin(pi/M)
        self.sigma2 = self.sigma * self.sigma
        check(self.t[0].norm2() == self.sigma2, f"M={M}: side length")
        omega = K.e(5, 12)  # e(150 deg)
        A = K.const(1)
        tk = self.t[k]
        # X = A + rho omega on the line through v_k with direction t_k
        rho = cross(tk, self.v[k] - A) / cross(tk, omega)
        X = A + omega * rho
        muX = dot(tk, X - self.v[k]) / self.sigma2
        Y = X.conj()
        self.A, self.X, self.Y, self.rho, self.muX = A, X, Y, rho, muX
        check(cross(tk, X - self.v[k]).is_zero(), f"M={M}: X is on the line of e_k")
        check(rho.sign() > 0, f"M={M}: rho > 0")
        self.rho2 = rho * rho
        for P, Q, name in ((A, X, "AX"), (A, Y, "AY"), (X, Y, "XY")):
            check((P - Q).norm2() == self.rho2, f"M={M}: |{name}| = rho")
        jY = M - 1 - k
        muY = dot(self.t[jY], Y - self.v[jY]) / self.sigma2
        check(cross(self.t[jY], Y - self.v[jY]).is_zero(), f"M={M}: Y is on the line of e_(M-1-k)")
        check(muY == 1 - muX, f"M={M}: Y mirrors X")
        self.interior = muX.sign() > 0 and (1 - muX).sign() > 0
        check(muX.sign() >= 0 and (1 - muX).sign() >= 0, f"M={M}: X lies on the edge e_k")
        # closed form of d = rho / sigma
        dform = K.sin(k, 2 * M) * K.sin(k + 1, 2 * M) / (K.sin(1, 2 * M) * K.sin(3 * (2 * k + 1) - M, 6 * M))
        check(dform * self.sigma == rho, f"M={M}: rho / (2 sin(pi/M)) equals the closed form d_M")
        self.d = dform
        self.d2 = dform * dform
        check(self.d2 * self.sigma2 == self.rho2, f"M={M}: d^2 sigma^2 = rho^2")
        self.tan = K.sin(1, 2 * M) / K.cos(1, 2 * M)
        self.s3 = self.tan + 1 / dform

    def packing(self):
        """The three centres in the site's frame; exact checks of the packing."""
        M, K = self.M, self.K
        rot = K.e(2 - M, 4 * M)  # e^{i(-pi/2 + pi/M)}
        centres = [rot * P / self.rho for P in (self.A, self.X, self.Y)]
        r = self.s3 / (self.tan * 2)  # container inradius
        normals = [K.e(4 * m - M, 4 * M) for m in range(M)]
        R = self.s3 / (self.sigma)  # circumradius of the container: s / (2 sin(pi/M))
        verts = [K.e(4 * j + 2 - M, 4 * M) * R for j in range(M)]
        for m, n in enumerate(normals):
            on = 0
            for vv in verts:
                sg = (dot(vv, n) - r).sign()
                check(sg <= 0, f"M={M}: container vertex outside normal {m}")
                on += sg == 0
            check(on == 2, f"M={M}: normal {m} supports {on} container vertices")
        touches = []
        for c in centres:
            walls = 0
            for n in normals:
                sg = (dot(c, n) + Fraction(1, 2) - r).sign()
                check(sg <= 0, f"M={M}: a disk crosses a wall")
                walls += sg == 0
            touches.append(walls)
        for i in range(3):
            for j in range(i + 1, 3):
                check((centres[i] - centres[j]).norm2() == 1, f"M={M}: centres {i},{j} not at distance 1")
        return centres, touches


# ---------------------------------------------------------------------------------------------
# Lemma 8: interval part
# ---------------------------------------------------------------------------------------------


class Branches:
    """Interval constants of the unit-side M-gon and evaluation of the branches."""

    def __init__(self, ex):
        M = self.M = ex.M
        inv_sigma = 1 / ex.sigma
        # unit side: v_j / sigma
        self.vx = [(ex.v[j] * inv_sigma).re().iv() for j in range(M)]
        self.vy = [(ex.v[j] * inv_sigma).im().iv() for j in range(M)]
        self.tx = [(ex.t[j] * inv_sigma).re().iv() for j in range(M)]
        self.ty = [(ex.t[j] * inv_sigma).im().iv() for j in range(M)]
        self.d2 = ex.d2.iv()
        # beta_j(l) = (p - v_j).t_j = b0_j + l bl_j ; delta_j(l) = (p - v_j) x t_j = c0_j + l cl_j
        self.b0, self.bl, self.c0, self.cl = [], [], [], []
        for j in range(M):
            a = (ex.v[0] - ex.v[j]) * inv_sigma
            tj = ex.t[j] * inv_sigma
            t0 = ex.t[0] * inv_sigma
            self.b0.append(dot(a, tj).iv())
            self.bl.append(dot(t0, tj).iv())
            self.c0.append(cross(tj, a).iv())  # sign convention irrelevant: only delta^2 is used
            self.cl.append(cross(tj, t0).iv())

    def branch(self, j, s, lam, clip=True):
        """(mu, qx, qy, disc) on the interval lam, or None when the branch has no point with mu in [0,1]."""
        beta = self.b0[j] + lam * self.bl[j]
        delta = self.c0[j] + lam * self.cl[j]
        disc = self.d2 - delta.sq()
        if disc.hi < 0:
            return None
        root = disc.sqrt()
        mu = beta + root if s > 0 else beta - root
        if clip:
            mu = mu.meet(Iv(0, 1))
            if mu is None:
                return None
        qx = self.vx[j] + mu * self.tx[j]
        qy = self.vy[j] + mu * self.ty[j]
        return mu, qx, qy, disc, delta

    def h(self, a, b, lam):
        A = self.branch(*a, lam)
        if A is None:
            return None
        B = self.branch(*b, lam)
        if B is None:
            return None
        return (A[1] - B[1]).sq() + (A[2] - B[2]).sq()

    def derivatives(self, a, b, lam):
        """Enclosures of (mu_a', mu_b', h') on lam for the unclipped smooth branches (disc > 0)."""
        out = []
        for j, s in (a, b):
            A = self.branch(j, s, lam, clip=False)
            mu, qx, qy, disc, delta = A
            assert disc.lo > 0, "branch not smooth on the local interval"
            # mu' = t0.tj + s * (-(delta * delta')) / sqrt(disc), with delta' = cl_j
            dmu = self.bl[j] - (delta * self.cl[j]) / disc.sqrt() if s > 0 else self.bl[j] + (delta * self.cl[j]) / disc.sqrt()
            out.append((dmu, qx, qy, j))
        (dma, ax, ay, ja), (dmb, bx, by, jb) = out
        dh = ((ax - bx) * (dma * self.tx[ja] - dmb * self.tx[jb]) + (ay - by) * (dma * self.ty[ja] - dmb * self.ty[jb])) * 2
        return dma, dmb, dh


def bisect(br, a, b, lo, hi, max_depth=40):
    """Prove h <= d^2 on [lo, hi] for the branch pair (a, b). Returns (ok, intervals used, min margin)."""
    stack = [(Fraction(lo), Fraction(hi), 0)]
    count = 0
    margin = None
    while stack:
        l0, l1, depth = stack.pop()
        count += 1
        h = br.h(a, b, Iv(l0, l1))
        if h is None:
            continue
        gap = br.d2.lo - h.hi
        if gap >= 0:
            margin = gap if margin is None else min(margin, gap)
            continue
        if depth >= max_depth:
            return False, count, (l0, l1)
        mid = (l0 + l1) / 2
        stack.append((l0, mid, depth + 1))
        stack.append((mid, l1, depth + 1))
    return True, count, margin


# ---------------------------------------------------------------------------------------------
# Lemma 8: tight points (exact) and local lemmas
# ---------------------------------------------------------------------------------------------


def beta_exact(ex, j, p):
    """beta_j at the point p (circumradius-1 frame), in parameter units of e_j."""
    return dot(p - ex.v[j], ex.t[j]) / ex.sigma2


def branch_sign(ex, j, p, mu):
    """The sign s with mu = beta_j + s sqrt(disc) for a point at parameter mu of e_j."""
    sg = (mu - beta_exact(ex, j, p)).sign()
    assert sg != 0, "tangent branch"
    return sg


def tight_points(ex):
    """The two tight configurations of Lemma 8, mapped to the half edge [v_0, (v_0+v_1)/2].

    Returns a list of (lambda0 exact, [(branch a, branch b, mu_a exact, mu_b exact)]).
    """
    M, k = ex.M, ex.k
    out = []
    # T1: p = v_0 = A, q = X on e_k, q' = Y on e_(M-1-k)
    p = ex.v[0]
    jY = M - 1 - k
    a = (k, branch_sign(ex, k, p, ex.muX))
    b = (jY, branch_sign(ex, jY, p, 1 - ex.muX))
    out.append((ex.K.const(0), [(a, b, ex.muX, 1 - ex.muX)]))
    # T2: p = image of X. mu_X <= 1/2: rotation z -> zeta^-k z; else reflection z -> zeta^(k+1) conj(z)
    if (ex.muX * 2 - 1).sign() <= 0:
        g = lambda z: z * ex.K.e(-k, M)  # noqa: E731
    else:
        g = lambda z: z.conj() * ex.K.e(k + 1, M)  # noqa: E731
    pA, pX, pY = g(ex.A), g(ex.X), g(ex.Y)
    check(cross(ex.t[0], pX - ex.v[0]).is_zero(), f"M={M}: image of X on e_0")
    lam = dot(ex.t[0], pX - ex.v[0]) / ex.sigma2
    check(lam.sign() > 0 and (lam * 2 - 1).sign() < 0, f"M={M}: lambda* in (0, 1/2)")
    m = next(j for j in range(M) if ex.v[j] == pA)
    jy = next(j for j in range(M) if cross(ex.t[j], pY - ex.v[j]).is_zero()
              and dot(ex.t[j], pY - ex.v[j]).sign() > 0 and (dot(ex.t[j], pY - ex.v[j]) - ex.sigma2).sign() < 0)
    muy = dot(ex.t[jy], pY - ex.v[jy]) / ex.sigma2
    pairs = []
    for ja, mua in (((m - 1) % M, ex.K.const(1)), (m, ex.K.const(0))):
        a = (ja, branch_sign(ex, ja, pX, mua))
        b = (jy, branch_sign(ex, jy, pX, muy))
        pairs.append((a, b, mua, muy))
    out.append((lam, pairs))
    # exact distances at the tight points
    for P, Q, R in ((ex.v[0], ex.X, ex.Y), (pX, pA, pY)):
        check((P - Q).norm2() == ex.rho2 and (P - R).norm2() == ex.rho2 and (Q - R).norm2() == ex.rho2,
              f"M={M}: tight configuration is equilateral of side rho")
    return out


def local_lemma(br, ex, lam0, a, b, mua, mub, eps):
    """Verify the local lemma for the branch pair (a, b) around the tight point lam0.

    Returns the rational interval [r1, r2] it covers, or None.
    """
    M = ex.M
    x = lam0.iv()
    if lam0.is_zero():
        r1, r2 = Fraction(0), eps
    else:
        r1, r2 = x.lo - eps, x.hi + eps
    L = Iv(r1, r2)
    # exact facts at lam0: the branches pass through the tight points, and h(lam0) = d^2
    p = ex.v[0] + ex.t[0] * lam0
    qa = ex.v[a[0]] + ex.t[a[0]] * mua
    qb = ex.v[b[0]] + ex.t[b[0]] * mub
    ok = check((p - qa).norm2() == ex.rho2 and (p - qb).norm2() == ex.rho2, f"M={M}: tight branches on the circle")
    ok &= check(branch_sign(ex, a[0], p, mua) == a[1] and branch_sign(ex, b[0], p, mub) == b[1], f"M={M}: branch signs")
    ok &= check((qa - qb).norm2() == ex.rho2, f"M={M}: h(lambda0) = d^2")
    dma, dmb, dh = br.derivatives(a, b, L)
    if lam0.is_zero():
        # one-sided: h' < 0 on [0, eps] gives h(l) <= h(0) = d^2
        good = dh.hi < 0
        return (r1, r2, "h' < 0") if good else None
    # interior tight point: exactly one of the two branches sits at a vertex (mu = 0 or 1)
    if mua == 0 or mua == 1:
        dmv, at = dma, (0 if mua == 0 else 1)
    else:
        assert mub == 0 or mub == 1
        dmv, at = dmb, (0 if mub == 0 else 1)
    if dh.lo > 0:
        sh = 1
    elif dh.hi < 0:
        sh = -1
    else:
        return None
    if dmv.lo > 0:
        sm = 1
    elif dmv.hi < 0:
        sm = -1
    else:
        return None
    # where h > h(lam0) (the side sign(l - lam0) = sh), the vertex parameter must leave [0, 1]
    need = sh if at == 1 else -sh
    if sm != need:
        return None
    return (r1, r2, f"h' {'>' if sh > 0 else '<'} 0, mu' {'>' if sm > 0 else '<'} 0 at the vertex end mu = {at}")


def lemma_I(ex):
    M = ex.M
    br = Branches(ex)
    tights = tight_points(ex)
    labels = [(j, s) for j in range(M) for s in (-1, 1)]
    local = {}  # pair -> (r1, r2)
    report = []
    for lam0, pairs in tights:
        for a, b, mua, mub in pairs:
            key = tuple(sorted((a, b)))
            if key != (a, b):
                a, b, mua, mub = b, a, mub, mua
            eps = Fraction(1, 512)
            res = None
            while res is None and eps > Fraction(1, 2**20):
                res = local_lemma(br, ex, lam0, a, b, mua, mub, eps)
                eps /= 4
            check(res is not None, f"M={M}: local lemma failed for {a},{b}")
            if res:
                local[key] = local.get(key, []) + [res]
                report.append((key, res, lam0))
    total = 0
    worst = None
    for i, a in enumerate(labels):
        for b in labels[i:]:
            key = (a, b)
            pieces = [(Fraction(0), Fraction(1, 2))]
            for r1, r2, _ in local.get(key, []):
                new = []
                for u, w in pieces:
                    if r2 <= u or r1 >= w:
                        new.append((u, w))
                        continue
                    if u < r1:
                        new.append((u, r1))
                    if r2 < w:
                        new.append((r2, w))
                pieces = new
            for u, w in pieces:
                ok, n, margin = bisect(br, a, b, u, w)
                total += n
                if not check(ok, f"M={M}: bisection failed for {a},{b} near {margin}"):
                    continue
                if margin is not None and (worst is None or margin < worst[0]):
                    worst = (margin, a, b)
    return report, total, worst


def controls(ex):
    """Negative controls: the bisection must fail where the lemma is tight or false.

    (1) on a tight branch pair, without the local lemma, bisection cannot finish;
    (2) with d^2 lowered by one part in 10^6 (a radius below the optimum, for which the isosceles
        statement is false), bisection over all branch pairs fails somewhere.
    """
    M = ex.M
    br = Branches(ex)
    (lam0, pairs) = tight_points(ex)[0]
    a, b = sorted(pairs[0][:2])
    ok, _, where = bisect(br, a, b, Fraction(0), Fraction(1, 2), max_depth=30)
    check(not ok, f"M={M}: control 1 (bisection through a tight point) unexpectedly succeeded")
    low = Branches(ex)
    low.d2 = Iv(br.d2.lo * (1 - Fraction(1, 10**6)), br.d2.lo * (1 - Fraction(1, 10**6)))
    labels = [(j, s) for j in range(M) for s in (-1, 1)]
    failed = []
    for i, x in enumerate(labels):
        for y in labels[i:]:
            ok2, _, where2 = bisect(low, x, y, Fraction(0), Fraction(1, 2), max_depth=30)
            if not ok2:
                failed.append((x, y))
    check(bool(failed), f"M={M}: control 2 (radius below the optimum) unexpectedly succeeded")
    return where, failed


DEFAULT_M = [4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20]
PAGE = Path(__file__).resolve().parents[3] / "docs/proofs/disks-three.md"


def check_page(results):
    """Compare the tables of docs/proofs/disks-three.md with this script's values.

    results: {M: (Exact, report)} for the M of the lemma run; the value table is checked for every row.
    """
    import re

    text = PAGE.read_text()
    rows = re.findall(r"^\| \**(\d+)\** \| (\d+) \| \$([^$]+)\$ \| ([0-9.]+) \| \**([0-9.]+)\** \|", text, re.M)
    check(len(rows) == 18, f"page: value table has {len(rows)} rows, expected 18")
    for M, k, theta, dtxt, stxt in rows:
        M, k = int(M), int(k)
        ex = Exact(M)
        check(k == M // 3, f"page: k for M={M}")
        m = re.fullmatch(r"(\d*)\\pi/(\d+)", theta)
        check(m is not None and Fraction(int(m.group(1) or 1), int(m.group(2))) == Fraction(6 * k + 3 - M, 3 * M),
              f"page: theta_M for M={M} is {theta}")
        dd = decimal(ex.d.iv(), 12)
        check(dtxt == dd or (dtxt == "1" and ex.d == 1), f"page: d_M for M={M}: page {dtxt}, computed {dd}")
        check(stxt == decimal(ex.s3.iv(), 12), f"page: s3 for M={M}: page {stxt}, computed {decimal(ex.s3.iv(), 12)}")
    # coordinates of the packings, 15 decimals
    coords = re.findall(r"^\| (\d+) \| \(([-−0-9., ]+)\) \| \(([-−0-9., ]+)\) \| \(([-−0-9., ]+)\) \|$", text, re.M)
    check(len(coords) == 3, f"page: coordinate table has {len(coords)} rows")
    for M, *cs in coords:
        M = int(M)
        if M not in results:
            continue
        centres = results[M][0].packing()[0]
        for c, txt in zip(centres, cs):
            x, y = (t.strip().replace("−", "-") for t in txt.split(","))
            check(x == decimal(c.re().iv(), 15) and y == decimal(c.im().iv(), 15), f"page: centre of M={M}: {txt}")
    # tight-point table: lambda* and branch pairs
    tight = re.findall(r"^\| (\d) \| \$\\lambda\^\* = ([0-9.]+)\$ \| \$\((\d),([+-])\), \((\d),([+-])\)\$", text, re.M)
    tight += re.findall(r"^\| (\d) \| \$\\lambda\^\*\$() \| \$\((\d),([+-])\), \((\d),([+-])\)\$", text, re.M)
    zero = re.findall(r"^\| (\d) \| \$\\lambda = 0\$ \| \$\((\d),([+-])\), \((\d),([+-])\)\$", text, re.M)
    check(len(tight) == 6 and len(zero) == 3, "page: tight-point table rows")
    for M, lam, j1, s1, j2, s2 in tight:
        M = int(M)
        if M not in results:
            continue
        rep = results[M][1]
        pair = ((int(j1), 1 if s1 == "+" else -1), (int(j2), 1 if s2 == "+" else -1))
        hits = [lam0 for key, _, lam0 in rep if key == pair and not lam0.is_zero()]
        check(bool(hits), f"page: tight pair {pair} at lambda* for M={M}")
        if lam and hits:
            check(decimal(hits[0].iv(), 12) == lam, f"page: lambda* for M={M}")
    for M, j1, s1, j2, s2 in zero:
        M = int(M)
        if M not in results:
            continue
        pair = ((int(j1), 1 if s1 == "+" else -1), (int(j2), 1 if s2 == "+" else -1))
        check(any(key == pair and lam0.is_zero() for key, _, lam0 in results[M][1]), f"page: tight pair {pair} at 0 for M={M}")


def compare_records(M, s3):
    """[CALC] Compare s3 with data/records.json, the site's best scores and Packomania's radius."""
    import json

    root = Path(__file__).resolve().parents[3]
    recs = {(r["M"], r["P"]): r for r in json.loads((root / "data/records.json").read_text())["records"] if r["N"] == 0}
    site = json.loads((root / "proofs/disks/data/site-values.json").read_text())
    lit = json.loads((root / "proofs/disks/data/literature.json").read_text())
    x = s3.iv()
    notes = []
    r = recs.get((M, 3))
    if r:
        v = Fraction(r["value"])
        if r["display"].endswith("+"):
            # truncated by the source: the true value lies in [v, v + one unit of the source's last digit),
            # display_precision being the source's number of decimals (Friedman prints s for radius-1
            # disks; the stored value is s / 2, so it may show one more digit than the source did)
            ok = v <= x.lo and x.hi < v + Fraction(1, 10 ** r["display_precision"])
        else:
            half = Fraction(1, 2 * 10 ** r["display_precision"])
            ok = abs(x.lo - v) <= half and abs(x.hi - v) <= half  # rounded value: whole enclosure within
        check(ok, f"M={M}: records.json {r['display']} disagrees with s3")
        notes.append(f"records.json {r['display']} ({r['status']}): agrees")
    key = f"0/{M}/3"
    if key in site:
        sv = Fraction(site[key]["score"])
        check(sv >= x.lo - Fraction(1, 10**9), f"M={M}: site value below s3 by more than 1e-9")
        notes.append(f"site {site[key]['score']}: above s3 by {float(sv - x.lo):.2e}")
    if key in lit:
        # Packomania: circle radius rho in a container of circumradius 1; side = sin(pi/M) / rho
        rho = Fraction(lit[key]["radius"])
        ex_rho = (Field(4 * M).sin(1, 2 * M).iv() / x)
        diff = abs(ex_rho.mid() - rho)
        check(diff < Fraction(1, 10**12), f"M={M}: Packomania radius {lit[key]['radius']} disagrees")
        notes.append(f"Packomania radius {lit[key]['radius']}: agrees to {float(diff):.1e}")
    return notes


def closed_forms():
    """The closed forms of s3 quoted on the page, as exact identities."""
    for M in (3, 4, 5, 6, 7, 8):
        ex = Exact(M)
        K = ex.K
        r3 = K.cos(1, 12) * 2
        if M == 3:
            check(ex.s3 == 1 + r3, "closed form M=3")
        if M == 4:
            r2 = K.cos(1, 8) * 2
            check(ex.s3 == 1 + (r2 * r3 + r2) * Fraction(1, 4), "closed form M=4: 1 + (sqrt6 + sqrt2)/4")
        if M == 5:
            check(ex.s3 == ex.tan + K.sin(2, 15) / K.sin(1, 5), "closed form M=5: tan 36 + sin 48 / sin 72")
        if M == 6:
            check(ex.s3 == 2 / r3, "closed form M=6: 2/sqrt 3")
        if M == 7:
            check(ex.s3 == ex.tan + K.sin(4, 21) / (K.cos(1, 14) * K.sin(3, 14) * 2), "closed form M=7")
        if M == 8:
            r2 = K.cos(1, 8) * 2
            W = K.sin(7, 48)  # sin(7 pi / 24)
            check(W * W == (4 + r2 * r3 - r2) * Fraction(1, 8) and W.sign() > 0, "sin(7pi/24) = sqrt((4 + sqrt6 - sqrt2)/8)")
            check(ex.s3 == r2 - 1 + W * 2 / (2 + r2), "closed form M=8: sqrt2 - 1 + 2 sin(7pi/24)/(2 + sqrt2)")
    print("closed forms of s3 for M = 3, 4, 5, 6, 7, 8 checked as exact identities")


def main():
    Ms = [int(x) for x in sys.argv[1:]] or DEFAULT_M
    closed_forms()
    # Proposition 2 (3 | M): the closed form d_M equals sqrt(3) R = sqrt(3) / (2 sin(pi/M))
    for M in (3, 6, 9, 12, 15, 18, 21, 24):
        ex = Exact(M)
        sqrt3 = ex.K.cos(1, 12) * 2
        check(ex.d == sqrt3 / (ex.K.sin(1, 2 * M) * 2), f"M={M}: d_M is not sqrt(3) R")
        notes = compare_records(M, ex.s3)
        print(f"M={M} (3 | M, Proposition 2): d_M = sqrt(3)/(2 sin(pi/M)) exactly; s3 = {decimal(ex.s3.iv(), 20)} {'; '.join(notes)}")
    results = {}
    for M in Ms:
        ex = Exact(M)
        print(f"M={M}: k = {ex.k}, N = {ex.N}")
        print(f"  Lemma 4: d_M = {decimal(ex.d.iv(), 30)}; mu_X = {decimal(ex.muX.iv(), 30)}; X interior of e_k: {ex.interior}")
        check((ex.d - 1).sign() > 0, f"M={M}: d_M > 1")
        print(f"  s3(M) = tan(pi/M) + 1/d_M = {decimal(ex.s3.iv(), 30)}")
        for n in compare_records(M, ex.s3):
            print(f"    {n}")
        centres, touches = ex.packing()
        for i, c in enumerate(centres):
            print(f"    centre {i}: ({decimal(c.re().iv(), 20)}, {decimal(c.im().iv(), 20)}), touches {touches[i]} wall(s)")
        report, total, worst = lemma_I(ex)
        results[M] = (ex, report)
        for key, (r1, r2, why), lam0 in report:
            print(f"  local lemma at lambda0 = {decimal(lam0.iv(), 12)} for branches {key}: [{float(r1):.6f}, {float(r2):.6f}], {why}")
        print(f"  Lemma 8: {total} intervals evaluated; smallest certified gap d^2 - h = {float(worst[0]):.3e} (branches {worst[1]}, {worst[2]})")
        where, failed = controls(ex)
        print(f"  controls: bisection through the tight point fails at [{float(where[0]):.3g}, {float(where[1]):.3g}] (as it must); "
              f"with d^2 lowered by 1e-6 relative it fails for {len(failed)} branch pair(s), e.g. {failed[0]} (as it must)")
    check_page(results)
    print(f"page tables of {PAGE.name} compared (value table, coordinates for M in {sorted(set(results) & {5, 7, 8})}, tight points)")
    if failures:
        print(f"{len(failures)} FAILURES")
        sys.exit(1)
    print("all checks passed")


if __name__ == "__main__":
    main()
