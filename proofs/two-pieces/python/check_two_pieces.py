"""Checker 1 (Python, standard library only) for the two-piece proofs:

  4/5/2  two unit squares in a regular pentagon
  5/6/2  two regular pentagons in a regular hexagon
  6/5/2  two regular hexagons in a regular pentagon
  7/6/2  two regular heptagons in a regular hexagon

For each problem it checks, exactly:
  (U) an explicit packing in the container of side s* (closed form), every
      vertex in the closed container and a separating line (construction.py);
  (L) Lemma 7 of the page, T_XY(tau) >= 0 on [0, 1/M] for all nine candidate
      pairs, from the certificate file (wedge_bound.py): exact values at the
      tight directions, rational interval bounds elsewhere;
  (F) the closed forms printed on the pages, at exact points, and the exact
      contact pattern each page states for its packing at s* (number of
      vertex-side contacts, vertices on the separating line, common vertices).

Usage (from the repository root):
  python3 proofs/two-pieces/python/check_two_pieces.py            # verify
  python3 proofs/two-pieces/python/check_two_pieces.py --search   # rebuild certificates, then verify
  python3 proofs/two-pieces/python/check_two_pieces.py 4/5/2      # one problem
"""

import os
import sys
import time
import json
from fractions import Fraction as F

sys.dont_write_bytecode = True  # no __pycache__ next to the sources
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from wedge_bound import Problem, verify_certificate, save, load, CANDS  # noqa: E402
from construction import Pt, corner_piece, check_packing, site_pose  # noqa: E402

CERT_DIR = os.path.join(os.path.dirname(HERE), "certificates")


# ------------------------------------------------------------ closed forms

def tan(K, q):
    return K.sinpi(q) / K.cospi(q)


def sqrt3(K):
    return K.cospi(F(1, 6)) * 2


def sqrt5(K):
    return K.cospi(F(1, 5)) * 4 - 1


def s_452(K):
    # s* = (4 + tan 36 deg) tan 18 deg
    return (tan(K, F(1, 5)) + 4) * tan(K, F(1, 10))


def s_562(K):
    # s* = sin 36 deg + sin 72 deg  (= r_5 + R_5)
    return K.sinpi(F(1, 5)) + K.sinpi(F(2, 5))


def s_652(K):
    # s* = 4 sqrt(3) sin 18 deg + tan 18 deg
    return sqrt3(K) * K.sinpi(F(1, 10)) * 4 + tan(K, F(1, 10))


def s_762(K):
    # s* = [ cot(pi/7)/2 + (cos(2pi/21) + cot(pi/7) sin(4pi/21)) / sqrt(3) ] / cos(pi/42)
    cot7 = K.cospi(F(1, 7)) / K.sinpi(F(1, 7))
    inner = cot7 * F(1, 2) + (K.cospi(F(2, 21)) + cot7 * K.sinpi(F(4, 21))) / sqrt3(K)
    return inner / K.cospi(F(1, 42))


PROBLEMS = {
    # name: N, M, field n, s*, tight directions tau (units of pi), eps, decimal;
    # claims: what the page states about each packing at s*, checked exactly:
    #   contacts = number of (vertex, container side) incidences,
    #   on_line = numbers of vertices of A and of B on the separating line,
    #   common = number of vertices common to A and B
    "4/5/2": dict(N=4, M=5, n=40, s=s_452, tight=[F(0), F(1, 5)], eps=F(1, 200),
                  decimal="1.5357467624314", corner=[("e", "e", F(0))],
                  claims={"domino": dict(contacts=4, on_line=(2, 2), common=2)}),
    "6/5/2": dict(N=6, M=5, n=60, s=s_652, tight=[F(1, 10)], eps=F(1, 50),
                  decimal="2.4658522348714", corner=[("e", "e", F(1, 10))],
                  claims={"ee": dict(contacts=4, on_line=(2, 2), common=2)}),
    "7/6/2": dict(N=7, M=6, n=84, s=s_762, tight=[F(1, 42)], eps=F(1, 2000),
                  decimal="2.2716662111150", corner=[("e", "e", F(1, 42)), ("-", "-", F(1, 42))],
                  claims={"ee": dict(contacts=6, on_line=(2, 2), common=0),
                          "--": dict(contacts=6, on_line=(2, 2), common=0)}),
    "5/6/2": dict(N=5, M=6, n=60, s=s_562, tight=None, eps=None,
                  decimal="1.5388417685876", corner=[("e", "e", F(0))],
                  claims={"ee": dict(contacts=4, on_line=(2, 2), common=2)}),
}


def check_claims(name, rep, claim):
    """The page's statements about a packing at s*, from an exact report.
    Two vertices of a convex polygon on a supporting line are the end points
    of a face (a supporting line meets a convex polygon in a vertex or an
    edge), so on_line = (2, 2) with common = 2 means the pieces share a face."""
    if "contacts" in claim:
        got = len(rep["vertices_on_container_edges"])
        assert got == claim["contacts"], "%s: %d contacts, page says %d" % (name, got, claim["contacts"])
    if "on_line" in claim:
        assert rep["separation_gap_is_zero"], "%s: the pieces do not touch" % name
        got = (len(rep["vertices_on_line_A"]), len(rep["vertices_on_line_B"]))
        assert got == claim["on_line"], "%s: vertices on the line %s, page says %s" % (name, got, claim["on_line"])
    if "common" in claim:
        got = len(rep["common_vertices"])
        assert got == claim["common"], "%s: %d common vertices, page says %d" % (name, got, claim["common"])


def corner_construction(P, K, N, M, s, X, Y, tau):
    """Pieces of the equality case of Lemma 7 at direction tau: piece B in the
    apex corner with candidate X at gamma2, piece A in the corner of the
    vertex minimising u.x with candidate Y at gamma1 (see the page)."""
    g2, g1 = P.gammas(tau)
    top = corner_piece(K, N, M, s, P.psi(X, g2), F(0))
    omega = F(1) if M % 2 == 0 else F(1) - F(1, M)  # rotation taking v- to the apex
    bot = corner_piece(K, N, M, s, P.psi(Y, g1), -omega)
    return [bot, top], F(1, 2) + tau


def domino_pieces(K, s):
    """The domino of the squares page, Section 3, in the frame of Section 1
    (centre at the origin, base y = -s r_5): two unit squares with face
    normals e(-pi/2 + k pi/2), stacked on the base, centres on the axis."""
    RM = K.const(1) / (K.sinpi(F(1, 5)) * 2)
    y0 = -s * RM * K.cospi(F(1, 5))
    return [(Pt(K.const(0), y0 + F(1, 2)), F(-1, 2)), (Pt(K.const(0), y0 + F(3, 2)), F(-1, 2))]


def check_closed_forms_452(K):
    """The page's formulas for G_e, G_+, G_- (squares, pentagon corner)."""
    P = Problem(4, 5, 40, s_452, "4/5/2")
    s36, s72 = K.sinpi(F(1, 5)), K.sinpi(F(2, 5))
    c18, s18 = K.cospi(F(1, 10)), K.sinpi(F(1, 10))
    n = 0
    for k in range(-4, 5):
        g = F(k, 20)  # gamma = 9k degrees, |gamma| <= 36 degrees
        Ge = 1 + (s36 * s36 - K.sinpi(g) * K.sinpi(g)) / s72
        Gm = (K.cospi(F(3, 10) + g) + K.sinpi(F(3, 10) + g)) * F(1, 2) + \
            (K.sinpi(F(1, 5) - g) * (c18 + s18) + K.sinpi(F(1, 5) + g)) / (s72 * 2)
        Gp = (K.cospi(F(3, 10) - g) + K.sinpi(F(3, 10) - g)) * F(1, 2) + \
            (K.sinpi(F(1, 5) + g) * (c18 + s18) + K.sinpi(F(1, 5) - g)) / (s72 * 2)
        assert P.G_exact("e", g) == Ge
        assert P.G_exact("-", g) == Gm
        assert P.G_exact("+", g) == Gp
        n += 3
    # s* identities
    s = s_452(K)
    assert s == tan(K, F(1, 10)) * 4 + sqrt5(K) - 2
    # 4 tan 18 = 4 sqrt(1 - 2/sqrt5): sqrt5 > 0 squares to 5, tan 18 > 0
    # and tan^2 18 = 1 - 2/sqrt5
    r5, t18 = sqrt5(K), tan(K, F(1, 10))
    assert r5 * r5 == 5 and r5.sign() > 0 and t18.sign() > 0
    assert t18 * t18 == 1 - 2 / r5
    assert s * (K.sinpi(F(1, 5)) + K.sinpi(F(2, 5))) == 2 + tan(K, F(1, 5)) * F(1, 2)
    assert s == (1 + K.cospi(F(1, 5)) / K.sinpi(F(1, 5)) * 4) / (2 + sqrt5(K))
    return n + 5


def check_closed_forms_652(K):
    s = s_652(K)
    assert s == sqrt3(K) * (sqrt5(K) - 1) + tan(K, F(1, 10))
    # the corner value g(18 deg) of the page
    g18 = sqrt3(K) * F(1, 2) + (K.sinpi(F(1, 10)) * K.cospi(F(2, 15)) + K.sinpi(F(3, 10)) * K.cospi(F(1, 15))) / K.sinpi(F(2, 5))
    P = Problem(6, 5, 60, s_652, "6/5/2")
    assert P.G_exact("e", F(1, 10)) == g18
    assert P.G_exact("e", F(-1, 10)) == g18
    assert s == g18 * 2 * K.sinpi(F(1, 5)) / K.cospi(F(1, 10))
    return 4


def check_closed_forms_762(K):
    P = Problem(7, 6, 84, s_762, "7/6/2")
    g = P.G_exact("e", F(1, 42))
    assert g == P.G_exact("-", F(1, 42))
    assert s_762(K) * K.cospi(F(1, 42)) == g
    return 2


def check_closed_forms_562(K):
    s = s_562(K)
    RN = K.const(1) / (K.sinpi(F(1, 5)) * 2)
    rN = RN * K.cospi(F(1, 5))
    assert s == RN + rN
    assert s * tan(K, F(1, 10)) * 2 == 1  # s* = cot(18 deg)/2
    return 2


CLOSED = {"4/5/2": check_closed_forms_452, "6/5/2": check_closed_forms_652,
          "7/6/2": check_closed_forms_762, "5/6/2": check_closed_forms_562}


def run(name, do_search, skip_identities=False):
    spec = PROBLEMS[name]
    t0 = time.time()
    N, M = spec["N"], spec["M"]
    P = Problem(N, M, spec["n"], spec["s"], name)
    K = P.K
    out = {"problem": name}
    sv = P.sstar.enclose()
    assert str(float(sv.lo))[:15] == spec["decimal"][:15] or abs(float(sv.lo) - float(spec["decimal"])) < 1e-12
    out["s_star"] = "%.15f" % float(sv.lo)
    # (F) closed forms
    if not skip_identities:
        out["closed_form_identities"] = CLOSED[name](K)
    # (U) constructions
    cons = []
    claims = spec.get("claims", {})

    def record(label, pieces, u, extra):
        rep = check_packing(K, N, M, P.sstar, pieces, u)
        if not skip_identities and label in claims:
            # the exact contact pattern holds only at s* itself; a run with a
            # shifted s* (mutation tests) skips it, like the identities
            check_claims(name + " " + label, rep, claims[label])
        cons.append(dict({"candidates": label}, **extra, **{
            "u_angle_over_pi": str(u),
            "contacts_with_container": rep["vertices_on_container_edges"],
            "pieces_touch": rep["separation_gap_is_zero"],
            "vertices_on_line": [rep["vertices_on_line_A"], rep["vertices_on_line_B"]],
            "common_vertices": rep["common_vertices"],
            "page_claims_checked": (not skip_identities) and label in claims,
            "min_strict_slack": rep["strict_min_slack"],
            "site_poses": [site_pose(c, phi, N) for c, phi in pieces]}))

    for X, Y, tau in spec["corner"]:
        pieces, u = corner_construction(P, K, N, M, P.sstar, X, Y, tau)
        record(X + Y, pieces, u, {"tau": str(tau)})
    if name == "4/5/2":
        # the symmetric domino of the page
        record("domino", domino_pieces(K, P.sstar), F(1, 2), {})
    out["constructions"] = cons
    # (L) the lower bound certificate
    if spec["tight"] is not None:
        path = os.path.join(CERT_DIR, "lemma7-%d-%d.json" % (N, M))
        if do_search:
            cert = P.search(spec["tight"], spec["eps"])
            save(cert, path)
        cert = load(path)
        out["lemma7"] = verify_certificate(P, cert)
    else:
        out["lemma7"] = "not used (the lower bound of this page is a written proof)"
    out["seconds"] = round(time.time() - t0, 1)
    return out


def main(argv):
    do_search = "--search" in argv
    names = [a for a in argv if a in PROBLEMS] or ["4/5/2", "5/6/2", "6/5/2", "7/6/2"]
    results = []
    for nm in names:
        r = run(nm, do_search)
        results.append(r)
        print(json.dumps(r, indent=1))
    if do_search:
        # float poses of the constructions, in the site's convention, for the
        # optional sanity check with the site's own geometry (site_check.ts)
        import math
        path = os.path.join(CERT_DIR, "packings.json")
        old = load(path) if os.path.exists(path) else {}
        for r in results:
            N, M, _ = (int(x) for x in r["problem"].split("/"))
            old[r["problem"]] = {
                "N": N, "M": M, "P": 2, "s_star": r["s_star"],
                "container_phi": 0 if M % 2 else math.pi / M,
                "packings": [{"name": c["candidates"], "pieces": c["site_poses"]} for c in r["constructions"]],
            }
        with open(path, "w") as f:
            json.dump(old, f, indent=1)
            f.write("\n")
    print("ALL CHECKS PASSED: " + ", ".join(names))


if __name__ == "__main__":
    main(sys.argv[1:])
