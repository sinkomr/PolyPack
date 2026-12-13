"""Floating-point sanity test (not part of any proof): random and grid triples of boundary points of
the unit-side M-gon never have all three pairwise distances above d_M, and the best sampled
min-distance approaches d_M. Usage: python3 proofs/disks/review/sample_three.py [M ...]"""
import math
import random
import sys


def poly(M):
    R = 1 / (2 * math.sin(math.pi / M))
    return [(R * math.cos(2 * math.pi * j / M), R * math.sin(2 * math.pi * j / M)) for j in range(M)]


def point(v, M, s):
    j = int(s) % M
    u = s - math.floor(s)
    a, b = v[j], v[(j + 1) % M]
    return (a[0] + u * (b[0] - a[0]), a[1] + u * (b[1] - a[1]))


def main():
    random.seed(1)
    for M in [int(x) for x in sys.argv[1:]] or [4, 5, 7, 8]:
        k = M // 3
        d = math.sin(k * math.pi / M) * math.sin((k + 1) * math.pi / M) / (
            math.sin(math.pi / M) * math.sin((6 * k + 3 - M) * math.pi / (3 * M)))
        v = poly(M)
        best = 0
        for _ in range(300000):
            pts = [point(v, M, random.uniform(0, M)) for _ in range(3)]
            m = min(math.dist(pts[0], pts[1]), math.dist(pts[0], pts[2]), math.dist(pts[1], pts[2]))
            best = max(best, m)
        # local hill climb from the best random samples
        for _ in range(200):
            s = [random.uniform(0, M) for _ in range(3)]
            step = 0.1
            f = lambda s: min(math.dist(point(v, M, s[0]), point(v, M, s[1])), math.dist(point(v, M, s[0]), point(v, M, s[2])), math.dist(point(v, M, s[1]), point(v, M, s[2])))
            cur = f(s)
            while step > 1e-12:
                improved = False
                for i in range(3):
                    for dl in (step, -step):
                        t = list(s)
                        t[i] += dl
                        val = f(t)
                        if val > cur:
                            s, cur, improved = t, val, True
                if not improved:
                    step /= 2
            best = max(best, cur)
        print(f"M={M}: d_M = {d:.15f}; best sampled min-distance {best:.15f}; excess {best - d:.2e}")


main()
