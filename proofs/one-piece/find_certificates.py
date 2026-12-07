#!/usr/bin/env python3
"""Search, in floating point, for the certificates that prove the optimum of one
regular N-gon in a regular M-gon (PolyPack problem N/M/1).

This script only *finds* certificates. It carries no claim: the exact checkers
check_one_piece.py (Python, fractions) and check-one-piece.ts (TypeScript,
BigInt) recompute every number from the combinatorial data it writes.

Conventions (PolyPack, see docs/proofs/one-piece.md, Section 1). The piece is
normalised to circumradius 1. Its vertex k is at angle theta + pi/2 + 2 pi k/N
from its centre t. The container is the regular M-gon {x : <x, u_j> <= rho},
u_j = e(-pi/2 + 2 pi j/M), j = 0..M-1 (side j joins container vertices j-1 and
j in PolyPack's numbering; side 0 is the horizontal bottom side). The
fundamental interval of rotations is [0, pi/L], L = lcm(N, M).

For each pair the script
  1. evaluates f(theta) = min_t max_j (h(u_j) + <t, u_j>) at the endpoints
     0 and pi/L through the dual formula (largest balanced weighted average
     of support numbers), picks the smaller endpoint theta*;
  2. checks on a grid that no interior rotation is better (guidance only);
  3. finds a balanced support (an antipodal pair of sides, or a triple of
     sides whose normals surround the origin) and one piece vertex per side
     such that the fixed-vertex bound g equals f at theta* and exceeds it at
     the other endpoint;
  4. finds the optimal translation at theta* (a vertex of the LP), the
     tight constraints (side j, vertex k), and two of them with independent
     normals ("pins") that determine the translation.

Usage: python3 proofs/one-piece/find_certificates.py [--out FILE] [--pairs N/M,...]
"""
import argparse
import json
import math
import os
from itertools import combinations, product

LISTED = ["3/7", "4/7", "5/7", "6/7", "7/3", "7/4", "7/5", "7/6", "8/3", "7/8", "8/7"]
# Every other ordered pair N != M with 3 <= N, M <= 8: values proven in the
# literature (Friedman's Packing Center), used to validate the method.
VALIDATION = [f"{n}/{m}" for n in range(3, 9) for m in range(3, 9)
              if n != m and f"{n}/{m}" not in LISTED]
# The remaining ordered pairs N != M with 3 <= N, M <= 12.
EXTENSION = [f"{n}/{m}" for n in range(3, 13) for m in range(3, 13)
             if n != m and max(n, m) >= 9]


def normal_angle(M, j):
    return -math.pi / 2 + 2 * math.pi * j / M


def vertex_angle(N, theta, k):
    return theta + math.pi / 2 + 2 * math.pi * k / N


def supports(M):
    """Balanced supports: (sides, weights). Triples a<b<c whose consecutive
    normal gaps are all below pi (weights: sine of the opposite gap), and
    antipodal pairs (weights 1, 1)."""
    out = []
    ph = [normal_angle(M, j) for j in range(M)]
    for a, b, c in combinations(range(M), 3):
        lam = (math.sin(ph[c] - ph[b]), math.sin(ph[a] - ph[c]), math.sin(ph[b] - ph[a]))
        if min(lam) > 1e-12:
            out.append(((a, b, c), lam))
    if M % 2 == 0:
        for a in range(M // 2):
            out.append(((a, a + M // 2), (1.0, 1.0)))
    return out


def support_numbers(N, M, theta):
    return [max(math.cos(vertex_angle(N, theta, k) - normal_angle(M, j)) for k in range(N))
            for j in range(M)]


def f_dual(N, M, theta):
    """min over translations of the container inradius, by LP duality."""
    h = support_numbers(N, M, theta)
    return max(sum(l * h[j] for j, l in zip(js, lam)) / sum(lam) for js, lam in supports(M))


def g_fixed(N, M, js, ks, lam, theta):
    return sum(l * math.cos(vertex_angle(N, theta, k) - normal_angle(M, j))
               for j, k, l in zip(js, ks, lam)) / sum(lam)


def solve2(u1, b1, u2, b2):
    det = u1[0] * u2[1] - u1[1] * u2[0]
    return ((b1 * u2[1] - b2 * u1[1]) / det, (u1[0] * b2 - u2[0] * b1) / det)


def certificate(N, M, grid=4000):
    L = N * M // math.gcd(N, M)
    hlen = math.pi / L
    f0, f1 = f_dual(N, M, 0.0), f_dual(N, M, hlen)
    if abs(f0 - f1) < 1e-10:
        raise SystemExit(f"{N}/{M}: the two endpoints tie; this method needs a strict endpoint")
    star = 0 if f0 < f1 else 1
    th_star, th_other = (0.0, hlen) if star == 0 else (hlen, 0.0)
    rho = min(f0, f1)
    interior = min(f_dual(N, M, hlen * i / grid) for i in range(1, grid))
    if interior < rho - 1e-12:
        raise SystemExit(f"{N}/{M}: an interior rotation beats both endpoints")
    best = None
    for js, lam in supports(M):
        cands = []
        for j in js:
            vals = [math.cos(vertex_angle(N, th_star, k) - normal_angle(M, j)) for k in range(N)]
            mx = max(vals)
            cands.append([k for k in range(N) if vals[k] > mx - 1e-9])
        for ks in product(*cands):
            g0 = g_fixed(N, M, js, ks, lam, th_star)
            g1 = g_fixed(N, M, js, ks, lam, th_other)
            if abs(g0 - rho) < 1e-10 and g1 > rho + 1e-12:
                margin = g1 - rho
                if best is None or margin > best[0]:
                    best = (margin, js, ks)
    if best is None:
        raise SystemExit(f"{N}/{M}: no single balanced certificate covers the interval")
    margin, js, ks = best
    # optimal translation: a vertex of the LP min_t max_j (h_j + <t, u_j>)
    u = [(math.cos(normal_angle(M, j)), math.sin(normal_angle(M, j))) for j in range(M)]
    h = support_numbers(N, M, th_star)
    sols = []
    for a, b in combinations(range(M), 2):
        if abs(u[a][0] * u[b][1] - u[a][1] * u[b][0]) < 1e-9:
            continue
        t = solve2(u[a], rho - h[a], u[b], rho - h[b])
        if max(h[j] + t[0] * u[j][0] + t[1] * u[j][1] for j in range(M)) < rho + 1e-11:
            sols.append(t)
    distinct = {(round(t[0], 8), round(t[1], 8)) for t in sols}
    if len(distinct) != 1:
        raise SystemExit(f"{N}/{M}: the optimal translation is not a unique LP vertex: {distinct}")
    t = sols[0]
    tight = []
    for j in range(M):
        for k in range(N):
            c = math.cos(vertex_angle(N, th_star, k) - normal_angle(M, j)) + t[0] * u[j][0] + t[1] * u[j][1]
            if abs(c - rho) < 1e-9:
                tight.append([j, k])
    # pins: two tight constraints with independent normals; prefer the certificate's
    pref = [[j, k] for j, k in zip(js, ks) if [j, k] in tight] + [c for c in tight if c not in
                                                                    [[j, k] for j, k in zip(js, ks)]]
    pins = None
    for p, q in combinations(pref, 2):
        if abs(u[p[0]][0] * u[q[0]][1] - u[p[0]][1] * u[q[0]][0]) > 1e-6:
            pins = [p, q]
            break
    score = rho * math.tan(math.pi / M) / math.sin(math.pi / N)
    return {
        "N": N, "M": M, "L": L,
        "theta_star": star,
        "support": list(js), "vertices": list(ks),
        "pins": pins, "tight": tight,
        "float_guide": {"score": score, "rho": rho, "margin": margin,
                        "t": [t[0], t[1]]},
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "certificates.json"))
    ap.add_argument("--pairs", default=",".join(LISTED + VALIDATION + EXTENSION))
    args = ap.parse_args()
    cases = []
    for nm in args.pairs.split(","):
        N, M = map(int, nm.split("/"))
        c = certificate(N, M)
        c["role"] = "listed" if nm in LISTED else "validation" if nm in VALIDATION else "extension"
        cases.append(c)
        print(f"{N}/{M}: theta*={'0' if c['theta_star'] == 0 else 'pi/%d' % c['L']} "
              f"support={c['support']} vertices={c['vertices']} pins={c['pins']} "
              f"tight={c['tight']} score~{c['float_guide']['score']:.12f}")
    doc = {
        "format": "polypack-one-piece-certificates/1",
        "conventions": ("Piece: regular N-gon of circumradius 1, vertex k at angle theta + pi/2 + 2 pi k/N. "
                        "Container: {x : <x, u_j> <= rho}, u_j = e(-pi/2 + 2 pi j/M); side j joins PolyPack "
                        "container vertices j-1 and j. theta_star 0 means theta = 0, 1 means theta = pi/L, "
                        "L = lcm(N, M). support/vertices: the balanced certificate (side j_i, piece vertex k_i). "
                        "pins: two tight constraints (side, vertex) that define the optimal translation. "
                        "tight: every constraint (side, vertex) that holds with equality. float_guide: "
                        "floating-point values for orientation only; no checker reads them."),
        "cases": cases,
    }
    with open(args.out, "w") as fh:
        json.dump(doc, fh, indent=1)
        fh.write("\n")
    print(f"wrote {len(cases)} certificates to {args.out}")


if __name__ == "__main__":
    main()
