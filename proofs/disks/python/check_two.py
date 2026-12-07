"""Checker A for docs/proofs/disks-two.md: two disks of diameter 1 in a regular M-gon or a circle.

Run from the repository root:

    python3 proofs/disks/python/check_two.py

Standard library only. For every M from 3 to MAX_M it works in the cyclotomic field Q(zeta_4M)
and checks, as identities or certified signs of exact field elements:

  (a) the closed form s2(M) = tan(pi/M) + sin(pi/M) (M even) or tan(pi/M) + 2 sin(pi/(2M)) (M odd)
      equals tan(pi/M) + 1/D_M, where D_M is the largest vertex-to-vertex distance of the
      unit-side M-gon (every chord is compared with it: Lemma 4);
  (b) the container of side s2(M) in the site's frame (centre 0, horizontal bottom edge): its M
      outward normals are the ones used below (each normal has exactly the two vertices of its edge
      on the support line, all other vertices strictly inside);
  (c) the packing of Theorem 2: the two centres are at distance exactly 1 and each disk lies in
      the container (c . n + 1/2 <= r for every outward normal n, r the inradius), touching it;
  (d) the circle: centres (+-1/2, 0) in the circle of diameter 2.

It then prints s2(M) rounded to 30 places (certified: both ends of the enclosure round alike) and
compares it with data/records.json, with the site's best scores read on 2026-12-06
(proofs/disks/data/site-values.json) and with Packomania's radii (proofs/disks/data/literature.json).
"""

import json
import sys
from fractions import Fraction
from pathlib import Path

sys.dont_write_bytecode = True  # keep the repository free of __pycache__
sys.path.insert(0, str(Path(__file__).resolve().parent))
from exact import Field, dot  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
MAX_M = 24
failures = []


def check(cond, msg):
    if not cond:
        failures.append(msg)
        print("FAIL:", msg)


def decimal(iv, digits=30):
    """The value rounded to `digits` places (half up), certified by the enclosure.

    Rounding x -> floor(10^digits x + 1/2) is nondecreasing, so when both endpoints of the
    enclosure round to the same integer n, the enclosed true value rounds to n as well. If they
    differ, the enclosure straddles a rounding boundary and no digits are claimed.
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


def two_disks(M):
    K = Field(4 * M)
    sin_pm = K.sin(1, 2 * M)  # sin(pi/M)
    cos_pm = K.cos(1, 2 * M)
    tan_pm = sin_pm / cos_pm
    # (a) chords of the unit-side M-gon: chord_j = sin(pi j / M) / sin(pi / M)
    chords = [K.sin(j, 2 * M) / sin_pm for j in range(M)]
    jmax = M // 2
    D = chords[jmax]
    for j in range(M):
        check((D - chords[j]).sign() >= 0, f"M={M}: chord {j} exceeds chord {jmax}")
    closed = tan_pm + (sin_pm if M % 2 == 0 else K.sin(1, 4 * M) * 2)
    s2 = tan_pm + 1 / D
    check(s2 == closed, f"M={M}: closed form of s2 differs from tan(pi/M) + 1/D_M")

    # (b) container of side s2 in the site's frame
    R = s2 / (sin_pm * 2)  # circumradius
    r = s2 / (tan_pm * 2)  # inradius
    # vertex j at angle -pi/2 + pi/M + 2 pi j / M = 2 pi (-1/4 + 1/(2M) + j/M), i.e. (4j + 2 - M)/(4M) turns
    verts = [K.e(4 * j + 2 - M, 4 * M) * R for j in range(M)]
    normals = [K.e(4 * m - M, 4 * M) for m in range(M)]  # angle -pi/2 + 2 pi m / M
    for m, n in enumerate(normals):
        on = 0
        for v in verts:
            sg = (dot(v, n) - r).sign()
            check(sg <= 0, f"M={M}: vertex outside normal {m}")
            on += sg == 0
        check(on == 2, f"M={M}: normal {m} supports {on} vertices, expected 2")

    # (c) the packing: centres at vertices 0 and floor(M/2) of the inner polygon Q
    RQ = (s2 - tan_pm) / (sin_pm * 2)
    c1 = K.e(2 - M, 4 * M) * RQ
    c2 = K.e(4 * jmax + 2 - M, 4 * M) * RQ
    check((c1 - c2).norm2() == 1, f"M={M}: centre distance is not 1")
    for c in (c1, c2):
        touching = 0
        for n in normals:
            sg = (dot(c, n) + Fraction(1, 2) - r).sign()
            check(sg <= 0, f"M={M}: disk crosses a wall")
            touching += sg == 0
        check(touching >= 2, f"M={M}: a disk touches {touching} walls")
    return s2, c1, c2


PAGE = ROOT / "docs/proofs/disks-two.md"


def closed_forms():
    """The closed forms in the table of docs/proofs/disks-two.md, as exact identities."""
    out = {}
    for M in (3, 4, 5, 6, 8, 12):
        K = Field(4 * M)
        s2 = K.sin(1, 2 * M) / K.cos(1, 2 * M) + (K.sin(1, 2 * M) if M % 2 == 0 else K.sin(1, 4 * M) * 2)
        r2, r3 = K.cos(1, 8) * 2 if (4 * M) % 8 == 0 else None, K.cos(1, 12) * 2 if (4 * M) % 12 == 0 else None
        if M == 3:
            check(s2 == 1 + r3, "closed form M=3: 1 + sqrt 3")
        if M == 4:
            check(s2 == 1 + r2 * Fraction(1, 2), "closed form M=4: 1 + sqrt2/2")
        if M == 5:
            r5 = K.cos(1, 5) * 4 + 1  # sqrt 5 = 4 cos 72 + 1
            check(r5 * r5 == 5 and r5.sign() > 0, "sqrt 5")
            t = K.sin(1, 10) / K.cos(1, 10)  # tan 36
            check(t * t == 5 - r5 * 2 and t.sign() > 0, "tan 36 = sqrt(5 - 2 sqrt 5)")
            check(s2 == t + (r5 - 1) * Fraction(1, 2), "closed form M=5")
        if M == 6:
            check(s2 == Fraction(1, 2) + 1 / r3, "closed form M=6: 1/2 + 1/sqrt 3")
        if M == 8:
            S = K.sin(1, 16) * 2  # 2 sin(pi/8)
            check(S * S == 2 - r2 and S.sign() > 0, "2 sin(pi/8) = sqrt(2 - sqrt 2)")
            check(s2 == r2 - 1 + S * Fraction(1, 2), "closed form M=8")
        if M == 12:
            check(s2 == 2 - r3 + (r2 * r3 - r2) * Fraction(1, 4), "closed form M=12")
        out[M] = s2
    return out


def check_page(values):
    """Compare the decimals of the table in docs/proofs/disks-two.md with s2(M)."""
    import re

    rows = re.findall(r"^\| (\d+) \| \$.+?\$ \| ([0-9.]+) \| (.+) \|$", PAGE.read_text(), re.M)
    check(len(rows) == 10, f"page: table has {len(rows)} polygon rows, expected 10")
    for M, dec, _ in rows:
        M = int(M)
        want = decimal(values[M].iv(), 12)
        check(dec == want, f"page: s2({M}) printed {dec}, computed {want}")


def main():
    records = json.loads((ROOT / "data/records.json").read_text())["records"]
    lit = {(r["M"], r["P"]): r for r in records if r["N"] == 0}
    site = json.loads((ROOT / "proofs/disks/data/site-values.json").read_text())
    packomania = json.loads((ROOT / "proofs/disks/data/literature.json").read_text())

    # (d) the circle: centres (+-1/2, 0), container radius 1 (diameter 2)
    c1, c2 = (Fraction(-1, 2), Fraction(0)), (Fraction(1, 2), Fraction(0))
    check((c2[0] - c1[0]) ** 2 + (c2[1] - c1[1]) ** 2 == 1, "circle: centre distance")
    for c in (c1, c2):
        # the disk of radius 1/2 about c lies in the disk of radius 1 about 0 iff |c| <= 1/2
        check(c[0] ** 2 + c[1] ** 2 <= Fraction(1, 4), "circle: containment")
    print("M=0 (circle): smallest diameter 2; packing with centres (+-1/2, 0) checked exactly")
    r0 = lit.get((0, 2))
    if r0:
        check(Fraction(r0["value"]) == 2 and r0["status"] == "proven", "circle: record is not proven 2")
        print(f"      records.json: {r0['display']} ({r0['status']})")

    closed_forms()
    print("closed forms of the page's table (M = 3, 4, 5, 6, 8, 12) checked as exact identities")
    values = {}
    print(f"{'M':>3}  {'s2(M) (30 digits)':<34} record")
    for M in range(3, MAX_M + 1):
        s2, c1, c2 = two_disks(M)
        values[M] = s2
        x = s2.iv()
        dec = decimal(x)
        note = ""
        r = lit.get((M, 2))
        if r:
            v = Fraction(r["value"])
            unit = Fraction(1, 10 ** r["display_precision"])
            if r["display"].endswith("+"):
                ok = v <= x.lo and x.hi < v + unit  # truncated value
            else:
                ok = abs(x.lo - v) <= unit / 2 and abs(x.hi - v) <= unit / 2  # rounded value
            check(ok, f"M={M}: records.json value {r['display']} disagrees with s2")
            note = f"records.json {r['display']} ({r['status']}): agrees"
        key = f"0/{M}/2"
        if key in site:
            sv = Fraction(site[key]["score"])
            diff = sv - x.hi
            # A valid packing is never smaller than the optimum; the site's checker allows 1e-9.
            check(sv >= x.lo - Fraction(1, 10**9), f"M={M}: site value below s2 by more than 1e-9")
            note += f" site {site[key]['score']}: above s2 by {float(sv - x.lo):.3e}" if diff >= 0 else (
                f" site {site[key]['score']}: below s2 by {float(x.lo - sv):.3e} (within the site's 1e-9)"
            )
        key = f"0/{M}/2"
        if key in packomania:
            # Packomania: circle radius rho in a container of circumradius 1; side = sin(pi/M) / rho
            rho = Fraction(packomania[key]["radius"])
            ex_rho = Field(4 * M).sin(1, 2 * M).iv() / x
            diff = abs(ex_rho.mid() - rho)
            check(diff < Fraction(1, 10**12), f"M={M}: Packomania radius disagrees")
            note += f" Packomania radius {packomania[key]['radius']}: agrees to {float(diff):.1e}"
        print(f"{M:>3}  {dec:<34} {note}")
    check_page(values)
    print(f"table of {PAGE.name} compared")
    if failures:
        print(f"{len(failures)} FAILURES")
        sys.exit(1)
    print(f"all checks passed for M = 3..{MAX_M} and the circle")


if __name__ == "__main__":
    main()
