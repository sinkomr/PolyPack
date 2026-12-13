"""The corner-cap lower bound for two regular N-gons in a regular M-gon.

Notation (all angles in units of pi; the page uses radians):

  R_N = 1/(2 sin(pi/N)), r_N = R_N cos(pi/N): circumradius, inradius of a
  piece of side 1. A piece with orientation phi has outward face normals at
  phi + 2k/N and vertices in the directions phi + 1/N + 2k/N; its support
  function about its centre is h_phi(psi) = R_N cos(pi * dist), dist the
  distance from psi to the nearest vertex direction (Lemma 4 of the page).

  Standard corner: apex at the origin, inward bisector e(-1/2), outward
  edge normals n+ = e(1/2 - 1/M), n- = e(1/2 + 1/M). For |gamma| <= 1/M the
  depth direction is e_gamma = e(-1/2 + gamma) and

     G(gamma, phi) = h_phi(-1/2 + gamma) + l+(gamma) h_phi(1/2 - 1/M)
                                          + l-(gamma) h_phi(1/2 + 1/M),
     l+-(gamma) = sin(pi(1/M -+ gamma)) / sin(2 pi / M).

  Candidates (Lemma 5): X in {'e', '+', '-'} puts a face normal of the
  piece along e_gamma, n+ or n- respectively, i.e. phi = psi_X(gamma).

  Directions: tau in [0, 1/M] is the angle between the separating normal u
  and the vertex that maximises u.x; gamma2 = tau, and gamma1 = tau - 1/M
  (M odd) or tau (M even).

     T_XY(tau) = G_X(gamma2) + G_Y(gamma1) - s* R_M (cos(pi gamma2) + cos(pi gamma1)).

  Lemma 7 of the page: T_XY(tau) >= 0 for all X, Y and tau in [0, 1/M].

This module checks Lemma 7 with rational interval arithmetic, and the values
at the tight points exactly in a cyclotomic field. A certificate (the list of
intervals and the claim checked on each) is written by `search` and checked
by `verify_certificate`, which recomputes every claim from scratch.
"""

from fractions import Fraction as F
import json

from qinterval import I, PI, cospi, sinpi
from cyclotomic import field

CANDS = ("e", "+", "-")


def frac(s):
    return F(s)


class Problem:
    def __init__(self, N, M, n_field, sstar_exact_fn, name):
        self.N, self.M, self.name = N, M, name
        self.K = field(n_field)
        self.sstar = sstar_exact_fn(self.K)
        assert self.sstar.is_real()
        self.sI = self.sstar.enclose()
        # interval constants
        self.RN = I(1) / (2 * sinpi(I(F(1, N))))
        self.RM = I(1) / (2 * sinpi(I(F(1, M))))
        self.s2M = sinpi(I(F(2, M)))
        # exact constants
        K = self.K
        self.RN_x = K.const(1) / (K.sinpi(F(1, N)) * 2)
        self.RM_x = K.const(1) / (K.sinpi(F(1, M)) * 2)
        self.s2M_x = K.sinpi(F(2, M))

    # ------------------------------------------------------------ geometry
    def psi(self, X, gamma):
        """Direction psi_X(gamma) (a rational, or an interval endpoint)."""
        if X == "e":
            return F(-1, 2) + gamma
        if X == "+":
            return F(1, 2) - F(1, self.M)
        if X == "-":
            return F(1, 2) + F(1, self.M)
        raise KeyError(X)

    def beta_affine(self, i, X):
        """beta_i(gamma) = psi_i(gamma) - psi_X(gamma) = a + b*gamma."""
        def coef(Z):
            return (F(-1, 2), 1) if Z == "e" else (self.psi(Z, 0), 0)
        ai, bi = coef(i)
        ax, bx = coef(X)
        return ai - ax, bi - bx

    def gammas(self, tau):
        """(gamma2, gamma1) as functions of tau (exact rationals)."""
        if self.M % 2 == 1:
            return tau, tau - F(1, self.M)
        return tau, tau

    # ------------------------------------------------- h on a beta-interval
    def _branches(self, blo, bhi):
        """Split [blo, bhi] (directions relative to face normal 0) into
        pieces on which h is a single branch; return the list of intervals
        of beta'' = beta - (nearest vertex direction), each in [-1/N, 1/N]."""
        N = self.N
        w = F(2, N)
        lo = blo - F(1, N)
        hi = bhi - F(1, N)
        # shift so that lo is in [-1/N, 1/N)
        k = (lo + F(1, N)) // w
        lo -= k * w
        hi -= k * w
        assert -F(1, N) <= lo < F(1, N)
        assert hi - lo < w, "beta-interval too wide"
        if hi <= F(1, N):
            return [(lo, hi)]
        return [(lo, F(1, N)), (-F(1, N), hi - w)]

    def h_int(self, blo, bhi):
        res = None
        for lo, hi in self._branches(blo, bhi):
            v = self.RN * cospi(I(lo, hi, exact=True))
            res = v if res is None else res.hull(v)
        return res

    def _single_branch(self, blo, bhi):
        """The beta''-interval if [blo, bhi] lies on one branch of h (its
        endpoints may be kinks), else None."""
        br = self._branches(blo, bhi)
        if len(br) > 1:
            br = [p for p in br if p[0] != p[1]]
        return br[0] if len(br) == 1 else None

    def dh_int(self, blo, bhi, b):
        """Enclosure of d/dgamma h(beta(gamma)) = -pi R_N sin(pi beta'') * b,
        valid when [blo, bhi] lies on one branch (endpoints may be kinks)."""
        br = self._single_branch(blo, bhi)
        if br is None:
            return None
        if b == 0:
            return I(0)
        return -(PI * self.RN) * sinpi(I(br[0], br[1], exact=True)) * b

    # ------------------------------------------------------ G and G' on box
    def _beta_int(self, i, X, glo, ghi):
        a, b = self.beta_affine(i, X)
        x, y = a + b * glo, a + b * ghi
        return (min(x, y), max(x, y)), b

    def lam_int(self, i, glo, ghi):
        if i == "e":
            return I(1)
        g = I(glo, ghi, exact=True)
        sgn = -1 if i == "+" else 1
        return sinpi(F(1, self.M) + sgn * g) / self.s2M

    def dlam_int(self, i, glo, ghi):
        if i == "e":
            return I(0)
        g = I(glo, ghi, exact=True)
        sgn = -1 if i == "+" else 1
        return sgn * PI * cospi(F(1, self.M) + sgn * g) / self.s2M

    def d2lam_int(self, i, glo, ghi):
        """lambda'' = -pi^2 lambda (lambda+- is sin(pi(1/M -+ gamma))/sin(2pi/M))."""
        if i == "e":
            return I(0)
        return -(PI * PI) * self.lam_int(i, glo, ghi)

    def d2h_int(self, blo, bhi, b):
        """d^2/dgamma^2 h(beta(gamma)) = -pi^2 R_N cos(pi beta'') b^2 on one branch."""
        br = self._single_branch(blo, bhi)
        if br is None:
            return None
        if b == 0:
            return I(0)
        return -(PI * PI * self.RN) * cospi(I(br[0], br[1], exact=True)) * (b * b)

    def d2G_int(self, X, glo, ghi):
        tot = I(0)
        for i in CANDS:
            (blo, bhi), b = self._beta_int(i, X, glo, ghi)
            dh = self.dh_int(blo, bhi, b)
            d2h = self.d2h_int(blo, bhi, b)
            if dh is None or d2h is None:
                return None
            h = self.h_int(blo, bhi)
            tot = tot + self.d2lam_int(i, glo, ghi) * h + 2 * self.dlam_int(i, glo, ghi) * dh + self.lam_int(i, glo, ghi) * d2h
        return tot

    def G_int(self, X, glo, ghi):
        tot = I(0)
        for i in CANDS:
            (blo, bhi), _ = self._beta_int(i, X, glo, ghi)
            tot = tot + self.lam_int(i, glo, ghi) * self.h_int(blo, bhi)
        return tot

    def dG_int(self, X, glo, ghi):
        tot = I(0)
        for i in CANDS:
            (blo, bhi), b = self._beta_int(i, X, glo, ghi)
            dh = self.dh_int(blo, bhi, b)
            if dh is None:
                return None
            tot = tot + self.dlam_int(i, glo, ghi) * self.h_int(blo, bhi) + self.lam_int(i, glo, ghi) * dh
        return tot

    # ----------------------------------------------------------- T and S
    def width_int(self, tlo, thi):
        g2lo, g1lo = self.gammas(tlo)
        g2hi, g1hi = self.gammas(thi)
        return self.sI * self.RM * (cospi(I(g2lo, g2hi, exact=True)) + cospi(I(g1lo, g1hi, exact=True)))

    def dwidth_int(self, tlo, thi):
        """d/dtau of s* R_M (cos(pi g2) + cos(pi g1)); dg/dtau = 1 for both."""
        g2lo, g1lo = self.gammas(tlo)
        g2hi, g1hi = self.gammas(thi)
        return -(PI * self.sI * self.RM) * (sinpi(I(g2lo, g2hi, exact=True)) + sinpi(I(g1lo, g1hi, exact=True)))

    def T_int(self, X, Y, tlo, thi):
        g2lo, g1lo = self.gammas(tlo)
        g2hi, g1hi = self.gammas(thi)
        return self.G_int(X, g2lo, g2hi) + self.G_int(Y, g1lo, g1hi) - self.width_int(tlo, thi)

    def dT_int(self, X, Y, tlo, thi):
        g2lo, g1lo = self.gammas(tlo)
        g2hi, g1hi = self.gammas(thi)
        a = self.dG_int(X, g2lo, g2hi)
        b = self.dG_int(Y, g1lo, g1hi)
        if a is None or b is None:
            return None
        return a + b - self.dwidth_int(tlo, thi)

    def d2T_int(self, X, Y, tlo, thi):
        g2lo, g1lo = self.gammas(tlo)
        g2hi, g1hi = self.gammas(thi)
        a = self.d2G_int(X, g2lo, g2hi)
        b = self.d2G_int(Y, g1lo, g1hi)
        if a is None or b is None:
            return None
        # -(width)'' = pi^2 s* R_M (cos(pi g2) + cos(pi g1))
        return a + b + self.width_int(tlo, thi) * (PI * PI)

    def S_lower(self, tlo, thi):
        """Lower bound of min_{X,Y} T_XY on [tlo, thi]."""
        g2lo, g1lo = self.gammas(tlo)
        g2hi, g1hi = self.gammas(thi)
        a = min(self.G_int(X, g2lo, g2hi).lo for X in CANDS)
        b = min(self.G_int(Y, g1lo, g1hi).lo for Y in CANDS)
        return a + b - self.width_int(tlo, thi).hi

    # -------------------------------------------------------- exact values
    def h_exact(self, beta):
        N = self.N
        w = F(2, N)
        x = beta - F(1, N)
        k = (x + F(1, N)) // w
        x -= k * w
        assert -F(1, N) <= x < F(1, N)
        return self.RN_x * self.K.cospi(x)

    def G_exact(self, X, gamma):
        K = self.K
        tot = K.const(0)
        for i in CANDS:
            a, b = self.beta_affine(i, X)
            beta = a + b * gamma
            if i == "e":
                lam = K.const(1)
            elif i == "+":
                lam = K.sinpi(F(1, self.M) - gamma) / self.s2M_x
            else:
                lam = K.sinpi(F(1, self.M) + gamma) / self.s2M_x
            tot = tot + lam * self.h_exact(beta)
        return tot

    def T_exact(self, X, Y, tau):
        g2, g1 = self.gammas(tau)
        K = self.K
        w = self.sstar * self.RM_x * (K.cospi(g2) + K.cospi(g1))
        return self.G_exact(X, g2) + self.G_exact(Y, g1) - w

    def _reduced(self, beta):
        """beta'' in [-1/N, 1/N): direction relative to the nearest vertex."""
        N = self.N
        w = F(2, N)
        x = beta - F(1, N)
        k = (x + F(1, N)) // w
        return x - k * w

    def kink_at(self, X, Y, tau):
        """True if some h-term of T_XY has its argument on a face normal
        (a kink of h) at tau."""
        g2, g1 = self.gammas(tau)
        for Z, g in ((X, g2), (Y, g1)):
            for i in CANDS:
                a, b = self.beta_affine(i, Z)
                if b != 0 and self._reduced(a + b * g) == -F(1, self.N):
                    return True
        return False

    def dG_exact_over_pi(self, X, gamma):
        K = self.K
        tot = K.const(0)
        for i in CANDS:
            a, b = self.beta_affine(i, X)
            x = self._reduced(a + b * gamma)
            h = self.RN_x * K.cospi(x)
            dh = self.RN_x * K.sinpi(x) * (-b)
            if i == "e":
                lam, dlam = K.const(1), K.const(0)
            elif i == "+":
                lam = K.sinpi(F(1, self.M) - gamma) / self.s2M_x
                dlam = -K.cospi(F(1, self.M) - gamma) / self.s2M_x
            else:
                lam = K.sinpi(F(1, self.M) + gamma) / self.s2M_x
                dlam = K.cospi(F(1, self.M) + gamma) / self.s2M_x
            tot = tot + dlam * h + lam * dh
        return tot

    def dT_exact_over_pi(self, X, Y, tau):
        """T_XY'(tau) / pi, exactly; only meaningful where kink_at is False."""
        g2, g1 = self.gammas(tau)
        K = self.K
        dw = -self.sstar * self.RM_x * (K.sinpi(g2) + K.sinpi(g1))
        return self.dG_exact_over_pi(X, g2) + self.dG_exact_over_pi(Y, g1) - dw

    # ------------------------------------------------------------- search
    def search(self, tight, eps, max_depth=40):
        """Build a certificate: a list of entries covering [0, 1/M].
        `tight` is the list of rational tau* where the bound is attained."""
        top = F(1, self.M)
        entries = []
        anchors = []
        # 1. tight points: exact values of every pair
        for ts in tight:
            vals = {}
            for X in CANDS:
                for Y in CANDS:
                    T = self.T_exact(X, Y, ts)
                    sg = T.sign()
                    if sg < 0:
                        raise AssertionError("T_%s%s(%s) < 0" % (X, Y, ts))
                    vals[X + Y] = sg
            anchors.append({"tau": str(ts), "zero_pairs": sorted(k for k, v in vals.items() if v == 0)})
        # 2. neighbourhoods of tight points. For a pair with T = 0 at ts:
        #    - if T is smooth at ts and T'(ts) = 0 exactly: T'' > 0 on
        #      [ts - eps, ts + eps] ("d2T");
        #    - otherwise T' > 0 on [ts, ts + eps] and T' < 0 on
        #      [ts - eps, ts] (one-sided derivatives at a kink; "dT").
        #    Pairs with T > 0 at ts: T > 0 on the neighbourhood ("T").
        holes = []
        for an in anchors:
            ts = F(an["tau"])
            zero = an["zero_pairs"]
            lo, hi = max(ts - eps, F(0)), min(ts + eps, top)
            holes.append((lo, hi))
            an["second_order_pairs"] = []
            for X in CANDS:
                for Y in CANDS:
                    if X + Y in zero and not self.kink_at(X, Y, ts) and self.dT_exact_over_pi(X, Y, ts).is_zero():
                        an["second_order_pairs"].append(X + Y)
                        ok = lambda a, b: self._d2T_ok(X, Y, a, b)
                        pieces = self._split_until(ok, lo, hi, max_depth)
                        for a, b in pieces:
                            entries.append({"lo": str(a), "hi": str(b), "kind": "d2T", "pair": X + Y,
                                            "anchor": str(ts)})
                        continue
                    for side in (-1, 1):
                        a0, b0 = (lo, ts) if side < 0 else (ts, hi)
                        if a0 == b0:
                            continue
                        if X + Y in zero:
                            pieces = self._split_until(lambda a, b: self._dT_ok(X, Y, a, b, side), a0, b0, max_depth)
                            for a, b in pieces:
                                entries.append({"lo": str(a), "hi": str(b), "kind": "dT", "pair": X + Y,
                                                "side": side, "anchor": str(ts)})
                        else:
                            pieces = self._split_until(lambda a, b: self.T_int(X, Y, a, b).lo > 0, a0, b0, max_depth)
                            for a, b in pieces:
                                entries.append({"lo": str(a), "hi": str(b), "kind": "T", "pair": X + Y})
        # 3. the rest: S > 0
        holes.sort()
        cur = F(0)
        gaps = []
        for lo, hi in holes:
            if lo > cur:
                gaps.append((cur, lo))
            cur = max(cur, hi)
        if cur < top:
            gaps.append((cur, top))
        for lo, hi in gaps:
            for a, b in self._split_until(lambda a, b: self.S_lower(a, b) > 0, lo, hi, max_depth):
                entries.append({"lo": str(a), "hi": str(b), "kind": "S"})
        return {"problem": self.name, "N": self.N, "M": self.M, "field_n": self.K.n,
                "tau_range": ["0", str(top)], "anchors": anchors, "entries": entries}

    def _dT_ok(self, X, Y, a, b, side):
        d = self.dT_int(X, Y, a, b)
        if d is None:
            return False
        return d.lo > 0 if side > 0 else d.hi < 0

    def _d2T_ok(self, X, Y, a, b):
        d = self.d2T_int(X, Y, a, b)
        return d is not None and d.lo > 0

    def _split_until(self, ok, lo, hi, max_depth):
        out = []
        stack = [(lo, hi, 0)]
        while stack:
            a, b, dep = stack.pop()
            if ok(a, b):
                out.append((a, b))
                continue
            if dep >= max_depth:
                raise AssertionError("no proof on [%s, %s] (%.12g, %.12g)" % (a, b, float(a), float(b)))
            m = (a + b) / 2
            stack.append((m, b, dep + 1))
            stack.append((a, m, dep + 1))
        return out


def verify_certificate(P, cert):
    """Re-check a certificate from scratch. Returns a summary dict."""
    assert cert["N"] == P.N and cert["M"] == P.M
    top = F(1, P.M)
    assert F(cert["tau_range"][0]) == 0 and F(cert["tau_range"][1]) == top
    # anchors: exact values
    zero_at = {}
    second = {}
    for an in cert["anchors"]:
        ts = F(an["tau"])
        zs = set()
        for X in CANDS:
            for Y in CANDS:
                sg = P.T_exact(X, Y, ts).sign()
                assert sg >= 0, "negative exact value"
                if sg == 0:
                    zs.add(X + Y)
        assert zs == set(an["zero_pairs"]), "zero pairs differ at %s" % ts
        zero_at[ts] = zs
        for k in an.get("second_order_pairs", []):
            assert k in zs
            assert not P.kink_at(k[0], k[1], ts)
            assert P.dT_exact_over_pi(k[0], k[1], ts).is_zero()
        second[ts] = set(an.get("second_order_pairs", []))
    # coverage: for every pair XY, the union of intervals on which T_XY >= 0
    # is established must be all of [0, 1/M]. An S entry establishes it for
    # all pairs at once.
    per_pair = {X + Y: [] for X in CANDS for Y in CANDS}
    nS = nT = nD = nD2 = 0
    for e in cert["entries"]:
        a, b = F(e["lo"]), F(e["hi"])
        assert 0 <= a < b <= top
        if e["kind"] == "S":
            assert P.S_lower(a, b) > 0, "S entry fails on [%s,%s]" % (a, b)
            for k in per_pair:
                per_pair[k].append((a, b))
            nS += 1
        elif e["kind"] == "T":
            X, Y = e["pair"][0], e["pair"][1]
            assert P.T_int(X, Y, a, b).lo > 0
            per_pair[e["pair"]].append((a, b))
            nT += 1
        elif e["kind"] == "dT":
            X, Y = e["pair"][0], e["pair"][1]
            ts = F(e["anchor"])
            assert ts in zero_at and e["pair"] in zero_at[ts]
            side = e["side"]
            d = P.dT_int(X, Y, a, b)
            assert d is not None
            if side > 0:
                assert d.lo > 0
            else:
                assert d.hi < 0
            per_pair[e["pair"]].append((a, b, ts, side))
            nD += 1
        elif e["kind"] == "d2T":
            X, Y = e["pair"][0], e["pair"][1]
            ts = F(e["anchor"])
            assert ts in second and e["pair"] in second[ts]
            d = P.d2T_int(X, Y, a, b)
            assert d is not None and d.lo > 0
            per_pair[e["pair"]].append((a, b, ts, 0))
            nD2 += 1
        else:
            raise AssertionError("unknown entry kind")
    # dT entries prove T >= T(anchor) = 0 only if the chain of dT intervals
    # is connected to the anchor: on the right side the union of the pair's
    # dT intervals for that anchor must be [ts, ts+e] with no gap, and T' > 0
    # on it (T continuous); similarly on the left.
    for k, lst in per_pair.items():
        plain = sorted((x[0], x[1]) for x in lst if len(x) == 2)
        chains = {}
        for x in lst:
            if len(x) == 4:
                chains.setdefault((x[2], x[3]), []).append((x[0], x[1]))
        for (ts, side), ivs in chains.items():
            ivs.sort()
            for (a1, b1), (a2, b2) in zip(ivs, ivs[1:]):
                assert b1 == a2, "gap in a derivative chain"
            if side > 0:
                assert ivs[0][0] == ts
            elif side < 0:
                assert ivs[-1][1] == ts
            else:
                # second order: T'(ts) = 0, T'' > 0 on the chain, and T is
                # C^2 on the chain's interior: no kink at the junctions
                assert ivs[0][0] <= ts <= ivs[-1][1]
                for a1, b1 in ivs[:-1]:
                    assert not P.kink_at(k[0], k[1], b1), "kink inside a second-order chain"
            plain.append((ivs[0][0], ivs[-1][1]))
        plain.sort()
        cur = F(0)
        for a, b in plain:
            assert a <= cur, "pair %s: gap at %s" % (k, cur)
            cur = max(cur, b)
        assert cur == top, "pair %s: covered only to %s" % (k, cur)
    return {"S_entries": nS, "T_entries": nT, "dT_entries": nD, "d2T_entries": nD2,
            "anchors": [(a["tau"], a["zero_pairs"]) for a in cert["anchors"]]}


def save(cert, path):
    with open(path, "w") as f:
        json.dump(cert, f, indent=0)
        f.write("\n")


def load(path):
    with open(path) as f:
        return json.load(f)
