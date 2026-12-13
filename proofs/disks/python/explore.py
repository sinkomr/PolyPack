"""Floating-point exploration for docs/proofs/disks-three.md (not part of any proof).

Run from the repository root:

    python3 proofs/disks/python/explore.py 5 7 8

For the unit-side regular M-gon it lists the classes of edge triples (up to the symmetries of the
polygon) whose pairwise largest distances reach d_M, searches each class on a grid in the three edge
parameters, refines the best grid points by a pattern search, and prints the best values next to
d_M. Points may be pushed to the boundary (Lemma 5 of the page), so edge triples cover all cases.
"""

import itertools
import math
import sys


def polygon(M):
    R = 1 / (2 * math.sin(math.pi / M))
    return [(R * math.cos(2 * math.pi * j / M), R * math.sin(2 * math.pi * j / M)) for j in range(M)]


def d_M(M):
    k = M // 3
    return math.sin(k * math.pi / M) * math.sin((k + 1) * math.pi / M) / (
        math.sin(math.pi / M) * math.sin((2 * k + 1) * math.pi / M - math.pi / 3)
    )


def main():
    for M in [int(x) for x in sys.argv[1:]] or [5, 7, 8]:
        V = polygon(M)
        d = d_M(M)

        def pt(e, lam):
            a, b = V[e % M], V[(e + 1) % M]
            return (a[0] + lam * (b[0] - a[0]), a[1] + lam * (b[1] - a[1]))

        def val(es, L):
            p = [pt(es[i], L[i]) for i in range(3)]
            return min(math.dist(p[0], p[1]), math.dist(p[0], p[2]), math.dist(p[1], p[2]))

        def pair_max(a, b):
            return max(math.dist(V[(a + i) % M], V[(b + j) % M]) for i in (0, 1) for j in (0, 1))

        def canon(es):
            imgs = []
            for r in range(M):
                imgs.append(tuple(sorted((e + r) % M for e in es)))
                imgs.append(tuple(sorted((-e - 1 + r) % M for e in es)))
            return min(imgs)

        classes = sorted(
            {canon(es) for es in itertools.combinations_with_replacement(range(M), 3)
             if all(pair_max(es[i], es[j]) >= d - 1e-12 for i in range(3) for j in range(i + 1, 3))}
        )
        dirs = [v for v in itertools.product((-1, 0, 1), repeat=3) if v != (0, 0, 0)]
        print(f"M={M}: d_M = {d:.15f}; edge-triple classes that can reach d_M: {classes}")
        n = 24
        for es in classes:
            grid = sorted(((val(es, L), L) for L in itertools.product([i / n for i in range(n + 1)], repeat=3)), reverse=True)
            best = []
            for _, L in grid[:120]:
                L, v, step = list(L), val(es, L), 0.02
                while step > 1e-14:
                    moved = False
                    for dv in dirs:
                        T = [min(1.0, max(0.0, L[i] + step * dv[i])) for i in range(3)]
                        w = val(es, T)
                        if w > v + 1e-16:
                            L, v, moved = T, w, True
                    if not moved:
                        step /= 2
                best.append((v, L))
            v, L = max(best)
            print(f"  class {es}: best {v:.15f} (d_M - best = {d - v:.2e}) at parameters {[round(x, 9) for x in L]}")


if __name__ == "__main__":
    main()
