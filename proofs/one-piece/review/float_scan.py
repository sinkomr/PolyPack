#!/usr/bin/env python3
"""Floating-point sanity scan (guidance only, carries no claim).

For each listed pair, computes the smallest container inradius f(theta) for a
piece of circumradius 1 at rotation theta, by the PRIMAL linear program
(enumerating the vertices defined by three tight constraints in (t_x, t_y, rho)),
over the FULL range theta in [0, 2 pi) without using any symmetry reduction, and
compares its minimum with the claimed optimum. Then reports the minimum score.

Usage: python3 proofs/one-piece/review/float_scan.py
"""
import json
import math
import os
from itertools import combinations

HERE = os.path.dirname(os.path.abspath(__file__))
RES = json.load(open(os.path.join(HERE, "review_results.json")))


def f_primal(N, M, th):
    nrm = [(-math.pi / 2 + 2 * math.pi * j / M) for j in range(M)]
    u = [(math.cos(a), math.sin(a)) for a in nrm]
    h = [max(math.cos(th + math.pi / 2 + 2 * math.pi * k / N - a) for k in range(N)) for a in nrm]
    best = math.inf
    for tri in combinations(range(M), 3):
        # u_j . t - rho = -h_j for j in tri
        A = [[u[j][0], u[j][1], -1.0] for j in tri]
        b = [-h[j] for j in tri]
        det = (A[0][0] * (A[1][1] * A[2][2] - A[1][2] * A[2][1]) - A[0][1] * (A[1][0] * A[2][2] - A[1][2] * A[2][0])
               + A[0][2] * (A[1][0] * A[2][1] - A[1][1] * A[2][0]))
        if abs(det) < 1e-12:
            continue
        sol = []
        for col in range(3):
            Ac = [row[:] for row in A]
            for r in range(3):
                Ac[r][col] = b[r]
            d = (Ac[0][0] * (Ac[1][1] * Ac[2][2] - Ac[1][2] * Ac[2][1])
                 - Ac[0][1] * (Ac[1][0] * Ac[2][2] - Ac[1][2] * Ac[2][0])
                 + Ac[0][2] * (Ac[1][0] * Ac[2][1] - Ac[1][1] * Ac[2][0]))
            sol.append(d / det)
        tx, ty, rho = sol
        if all(h[j] + u[j][0] * tx + u[j][1] * ty <= rho + 1e-12 for j in range(M)):
            best = min(best, rho)
    return best


def main():
    for key in ["3/7", "4/7", "5/7", "6/7", "7/3", "7/4", "7/5", "7/6", "8/3", "7/8", "8/7"]:
        N, M = map(int, key.split("/"))
        L = N * M // math.gcd(N, M)
        K = 24
        n = 2 * L * K                      # step pi/(L K) over [0, 2 pi)
        vals = [(f_primal(N, M, 2 * math.pi * i / n), i) for i in range(n)]
        fmin, imin = min(vals)
        conv = math.tan(math.pi / M) / math.sin(math.pi / N)
        claimed = float(RES[key]["lo"])
        th = 2 * math.pi * imin / n
        print(f"{key}: min over {n} rotations in [0, 2pi): score {fmin * conv:.15f} at theta = {th / (math.pi / L):.3f} pi/L;"
              f" claimed {claimed:.15f}; diff {fmin * conv - claimed:+.2e}")


if __name__ == "__main__":
    main()
