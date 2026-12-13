"""Independent review check of the upper bounds (packings) and the decimals in docs/proofs/disks-two.md
and docs/proofs/disks-three.md. Own code; nothing is imported from proofs/disks/python or ts.

1. Lemma 4 of disks-three as an identity in the ring Z[zeta_N], N = lcm(6M, 12): in the M-gon with
   circumradius 1 (v_j = zeta_M^j), the point X = A + rho w (A = v_0, w = e^{5 pi i/6}) lies on the
   line of e_k when rho = 2 sin(k pi/M) sin((k+1) pi/M) / sin(theta_M) (that is, rho = 2 sin(pi/M) d_M).
   Clearing denominators (sin x = S_x / 2i with S_x = e^{ix} - e^{-ix}; cross(a, b) = C / 2i with
   C = conj(a) b - a conj(b)), the claim is the integer identity
        2i S_theta C(t_k, A - v_k) + 2 S_{k pi/M} S_{(k+1) pi/M} C(t_k, w) = 0,
   decided by reducing modulo the cyclotomic polynomial Phi_N (computed here by Moebius products).
   With |AX| = rho, the mirror point Y and the 60-degree angle, AXY is equilateral of side rho.
2. The two-disk packing: |c_0 - c_m|^2 = 1 for the centres of disks-two, Theorem 2, as an identity.
3. Decimals: s2(M) and s3(M) to 30 places from rational enclosures, compared with the pages and
   the prover's report; the three-disk centres for M = 5, 7, 8 (site frame) compared with the page's
   table, with every wall slack and every distance enclosed (touching walls: enclosure contains 0,
   exact by construction and item 1; other walls: strictly negative).
4. The live-site scores and data/records.json are compared with s2 and s3 (values passed in a file
   written from read-only GET requests).

Usage: python3 proofs/disks/review/indep_exact.py
"""

import json
import re
import sys
from fractions import Fraction as Fr
from math import gcd
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from indep_three import fmt, fr_add, fr_div, fr_mul, fr_sub, trig  # noqa: E402  (review code)

ROOT = Path(__file__).resolve().parents[3]
fails = []


def check(c, msg):
    if not c:
        fails.append(msg)
        print("FAIL:", msg)


# ------------------------------------------------------------------ Z[zeta_N]


def lcm(a, b):
    return a * b // gcd(a, b)


def mobius(n):
    res, p = 1, 2
    while p * p <= n:
        if n % p == 0:
            n //= p
            if n % p == 0:
                return 0
            res = -res
        p += 1
    return -res if n > 1 else res


def pmul(a, b):
    r = [0] * (len(a) + len(b) - 1)
    for i, x in enumerate(a):
        if x:
            for j, y in enumerate(b):
                r[i + j] += x * y
    return r


def pdiv_exact(a, b):
    a = list(a)
    q = [0] * (len(a) - len(b) + 1)
    for i in range(len(q) - 1, -1, -1):
        c = a[i + len(b) - 1]
        assert c % b[-1] == 0
        c //= b[-1]
        q[i] = c
        for j, y in enumerate(b):
            a[i + j] -= c * y
    assert not any(a)
    return q


def phi(N):
    num, den = [1], [1]
    for d in range(1, N + 1):
        if N % d == 0:
            mu = mobius(N // d)
            f = [-1] + [0] * (d - 1) + [1]
            if mu == 1:
                num = pmul(num, f)
            elif mu == -1:
                den = pmul(den, f)
    return pdiv_exact(num, den)


class Z:
    """Element of Z[zeta_N] as {exponent mod N: integer}."""

    def __init__(self, N, terms=None):
        self.N = N
        self.t = {}
        for e, c in (terms or {}).items():
            e %= N
            self.t[e] = self.t.get(e, 0) + c

    @staticmethod
    def z(N, e, c=1):
        return Z(N, {e: c})

    def __add__(self, o):
        r = Z(self.N, self.t)
        for e, c in o.t.items():
            r.t[e] = r.t.get(e, 0) + c
        return r

    def __neg__(self):
        return Z(self.N, {e: -c for e, c in self.t.items()})

    def __sub__(self, o):
        return self + (-o)

    def __mul__(self, o):
        if isinstance(o, int):
            return Z(self.N, {e: c * o for e, c in self.t.items()})
        r = {}
        for e1, c1 in self.t.items():
            for e2, c2 in o.t.items():
                e = (e1 + e2) % self.N
                r[e] = r.get(e, 0) + c1 * c2
        return Z(self.N, r)

    def conj(self):
        return Z(self.N, {-e: c for e, c in self.t.items()})

    def is_zero(self):
        P = phi(self.N)
        n = len(P) - 1
        a = [0] * self.N
        for e, c in self.t.items():
            a[e] += c
        for i in range(len(a) - 1, n - 1, -1):  # Phi_N is monic
            c = a[i]
            if c:
                for j, y in enumerate(P):
                    a[i - n + j] -= c * y
        return not any(a[:n])


def lemma4_identity(M):
    k = M // 3
    N = lcm(6 * M, 12)
    u = N // (2 * M)  # zeta_N^u = e^{i pi / M}

    def S(num, den):  # e^{i pi num/den} - e^{-i pi num/den}
        e = Fr(num * N, 2 * den)
        assert e.denominator == 1
        return Z.z(N, int(e)) - Z.z(N, -int(e))

    v = lambda j: Z.z(N, 2 * u * j)  # noqa: E731
    A = v(0)
    tk = v(k + 1) - v(k)
    w = Z.z(N, 5 * N // 12)
    two_i = Z.z(N, N // 4, 2)

    def C(a, b):
        return a.conj() * b - a * b.conj()

    E = two_i * S(6 * k + 3 - M, 3 * M) * C(tk, A - v(k)) + S(k, M) * S(k + 1, M) * C(tk, w) * 2
    return E.is_zero()


def two_disk_identity(M):
    """|e^{i a} - e^{i b}|^2 = 1/rho_M^2 for the vertices 0 and m of the inner polygon."""
    N = 4 * M
    m = M // 2
    # angles theta_j = -pi/2 + pi/M + 2 pi j/M; the difference only matters: e^{i 2 pi m/M}
    diff = Z.z(N, 0) - Z.z(N, 4 * m)
    lhs = diff * diff.conj()
    if M % 2 == 0:
        rhs = Z.z(N, 0, 4)  # 1/rho^2 = 4
    else:
        c = Z.z(N, 1) + Z.z(N, -1)  # 2 cos(pi/(2M))
        rhs = c * c  # 1/rho^2 = 4 cos^2(pi/(2M))
    return (lhs - rhs).is_zero()


# ------------------------------------------------------------------ decimals


ONE = (Fr(1), Fr(1))


def s2(M):
    tan = fr_div(trig(1, M, "sin"), trig(1, M, "cos"))
    if M % 2 == 0:
        return fr_add(tan, trig(1, M, "sin"))
    return fr_add(tan, fr_mul((Fr(2), Fr(2)), trig(1, 2 * M, "sin")))


def s3(M):
    k = M // 3
    d = fr_div(fr_mul(trig(k, M, "sin"), trig(k + 1, M, "sin")), fr_mul(trig(1, M, "sin"), trig(6 * k + 3 - M, 3 * M, "sin")))
    return fr_add(fr_div(trig(1, M, "sin"), trig(1, M, "cos")), fr_div(ONE, d)), d


def ang(num, den, which):
    """cos/sin of 2 pi num/den for any integer num (reduced to [0, 2 pi))."""
    num %= den
    return trig(2 * num, den, which)


def centres(M):
    """Three-disk centres in the site frame and the container data, as rational enclosures."""
    s, d = s3(M)
    k = M // 3
    RQ = fr_div(ONE, fr_mul((Fr(2), Fr(2)), fr_mul(d, trig(1, M, "sin"))))
    # angles in units of 1/(12 M) turn: theta = -pi/2 + pi/M -> 12M(-1/4 + 1/(2M)) = -3M + 6
    th = -3 * M + 6
    c0 = (fr_mul(RQ, ang(th, 12 * M, "cos")), fr_mul(RQ, ang(th, 12 * M, "sin")))
    c1 = (fr_add(c0[0], ang(th + 5 * M, 12 * M, "cos")), fr_add(c0[1], ang(th + 5 * M, 12 * M, "sin")))
    c2 = (fr_add(c0[0], ang(th + 7 * M, 12 * M, "cos")), fr_add(c0[1], ang(th + 7 * M, 12 * M, "sin")))
    r = fr_div(s, fr_mul((Fr(2), Fr(2)), fr_div(trig(1, M, "sin"), trig(1, M, "cos"))))
    normals = [(ang(-M + 4 * w, 4 * M, "cos"), ang(-M + 4 * w, 4 * M, "sin")) for w in range(M)]
    return [c0, c1, c2], r, normals, k


def main():
    # 1, 2: identities
    for M in [4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20, 3, 6, 9, 12]:
        check(lemma4_identity(M), f"Lemma 4 identity fails for M={M}")
    print("Lemma 4 identity (X on the line of e_k at distance rho = 2 sin(pi/M) d_M from A) holds in Z[zeta_N] "
          "for M = 3..14, 16, 17, 19, 20")
    for M in range(3, 25):
        check(two_disk_identity(M), f"two-disk distance identity fails for M={M}")
    print("two-disk centre distance identity holds for M = 3..24")
    # 3: decimals
    report2 = {7: "0.926616486720157452909967482050", 8: "0.796896994738184820530148708240"}
    report3 = {5: "1.507931239132980735685675777842", 7: "1.011455803151352997357208075102",
               8: "0.878949189361703375268278892388"}
    for M in range(3, 13):
        v = fmt(s2(M), 30)
        note = ""
        if M in report2:
            note = "report " + ("agrees" if report2[M] == v else f"DIFFERS ({report2[M]})")
        print(f"s2({M}) = {v} {note}")
    for M in [4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20]:
        v = fmt(s3(M)[0], 30)
        note = ""
        if M in report3:
            note = "report " + ("agrees" if report3[M] == v else f"DIFFERS ({report3[M]})")
            check(report3[M] == v, f"s3({M}) 30-digit value")
        print(f"s3({M}) = {v} {note}")
    # the page tables, 12 places
    for page, fn, col in (("disks-two.md", s2, None), ("disks-three.md", None, None)):
        text = (ROOT / "docs/proofs" / page).read_text()
        if page == "disks-two.md":
            for M, val in re.findall(r"^\| (\d+) \| \$[^|]*\$ \| ([0-9.]+) \|", text, re.M):
                check(fmt(s2(int(M)), 12) == val, f"{page}: s2({M}) = {val} vs {fmt(s2(int(M)), 12)}")
        else:
            for M, dv, sv in re.findall(r"^\| \**(\d+)\** \| \d+ \| \$[^$]+\$ \| ([0-9.]+) \| \**([0-9.]+)\** \|", text, re.M):
                s, d = s3(int(M))
                if dv != "1":
                    check(fmt(d, 12) == dv, f"{page}: d_{M} = {dv} vs {fmt(d, 12)}")
                check(fmt(s, 12) == sv, f"{page}: s3({M}) = {sv} vs {fmt(s, 12)}")
    print("page value tables compared at 12 places")
    # centres
    text = (ROOT / "docs/proofs/disks-three.md").read_text()
    rows = {int(m): cs for m, *cs in re.findall(r"^\| (\d+) \| \(([^)]*)\) \| \(([^)]*)\) \| \(([^)]*)\) \|$", text, re.M)}
    for M in (5, 7, 8):
        cs, r, normals, k = centres(M)
        for i in range(3):
            for j in range(i + 1, 3):
                dx, dy = fr_sub(cs[i][0], cs[j][0]), fr_sub(cs[i][1], cs[j][1])
                dd = fr_add(fr_mul(dx, dx), fr_mul(dy, dy))
                check(dd[0] - Fr(1, 10**40) <= 1 <= dd[1] + Fr(1, 10**40), f"M={M}: centres {i},{j} not at distance 1")
        touch = []
        for i, c in enumerate(cs):
            n_t = 0
            for w, n in enumerate(normals):
                sl = fr_sub(fr_add(fr_add(fr_mul(c[0], n[0]), fr_mul(c[1], n[1])), (Fr(1, 2), Fr(1, 2))), r)
                if sl[1] < -Fr(1, 10**30):
                    continue
                check(abs(sl[0]) < Fr(1, 10**40) and abs(sl[1]) < Fr(1, 10**40), f"M={M}: disk {i} wall {w} slack {float(sl[0])}")
                n_t += 1
            touch.append(n_t)
        check(touch == [2, 1, 1], f"M={M}: touching walls {touch}")
        page = [tuple(x.strip().replace("−", "-") for x in t.split(",")) for t in rows[M]]
        mine = [(fmt(c[0], 15), fmt(c[1], 15)) for c in cs]
        check(page == mine, f"M={M}: page centres {page} vs {mine}")
        print(f"M={M}: centres {mine} match the page; touching walls {touch}; other walls strictly inside")
    # 4: records and site
    recs = json.loads((ROOT / "data/records.json").read_text())["records"]
    site_file = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    for r in recs:
        if r["N"] == 0 and r["P"] in (2, 3) and r["M"] >= 3:
            M, P = r["M"], r["P"]
            sv = s2(M) if P == 2 else s3(M)[0]
            v = Fr(r["value"])
            if r["display"].endswith("+"):
                ok = v <= sv[0] and sv[1] < v + Fr(1, 10 ** r["display_precision"])
            else:
                ok = abs((sv[0] + sv[1]) / 2 - v) <= Fr(1, 2 * 10 ** r["display_precision"])
            check(ok, f"records.json 0/{M}/{P} {r['display']} vs {fmt(sv, 12)}")
            print(f"records.json 0/{M}/{P} = {r['display']} ({r['status']}): consistent with {fmt(sv, 12)}")
    if site_file:
        site = json.loads(site_file.read_text())
        for key, score in sorted(site.items()):
            _, M, P = (int(x) for x in key.split("/"))
            sv = s2(M) if P == 2 else s3(M)[0]
            diff = Fr(score) - sv[1]
            check(Fr(score) > sv[1] - Fr(1, 10**9), f"site {key} below the claimed optimum by more than 1e-9")
            print(f"site {key} = {score}: above the claimed optimum by {float(diff):.2e}")
    print(f"{len(fails)} FAILURES" if fails else "all checks passed")
    sys.exit(1 if fails else 0)


main()
