# Two regular hexagons in a regular pentagon

**Abstract.** The smallest regular pentagon that holds two regular hexagons of side 1 with disjoint interiors has side

$$
s^\ast = 4\sqrt3\sin 18^\circ + \tan 18^\circ = \sqrt3(\sqrt5 - 1) + \tan 18^\circ = 2.46585223487144591780\ldots
$$

This is the value Jonathan Viquerat found in 2026 (Friedman's Packing Center, $2.46585+$). In the optimal packing the two hexagons share a face, which lies on a line parallel to an axis of symmetry of the pentagon, and each touches the two sides at one corner. The proof uses the corner bound of [Two squares in a regular pentagon](two-pieces-4-5.md) and an inequality in one variable checked by two independent exact checkers. Unlike the squares, the bound is attained in the interior of the range of directions, where the one-variable function has a minimum with zero derivative; there the certificate uses the second derivative.

**Status.** Theorem 1 is proved on this page, with one computer step (Lemma 7), checked by two independent exact checkers. The general lemmas are proved on the squares page. An independent review re-proved Lemma 7 and the packing with its own code, which does not use the certificate (Section 8), and found no mathematical error; its minor finding is corrected (Section 10). Not yet refereed. Prior work: [BKMPP] reports that global-solver runs prove optimality for every instance with one or two pieces in its set (regular $m$-gons in regular $\ell$-gons, $3 \le \ell, m \le 7$), which includes this problem; that claim rests on the solvers' floating-point dual bounds (feasibility tolerance $10^{-8}$), and the paper describes no independent check of the bounds. This page gives an exact proof.

## Contents

1. [Conventions and the general lemmas](#1-conventions-and-the-general-lemmas)
2. [Result](#2-result)
3. [The upper bound](#3-the-upper-bound)
4. [Hexagons in a corner of the pentagon](#4-hexagons-in-a-corner-of-the-pentagon)
5. [The inequality in one variable (Lemma 7)](#5-the-inequality-in-one-variable-lemma-7)
6. [Proof of Theorem 1](#6-proof-of-theorem-1)
7. [Remarks](#7-remarks)
8. [How to check](#8-how-to-check)
9. [References](#9-references)
10. [Changelog](#10-changelog)

## 1. Conventions and the general lemmas

The conventions are those of [Two squares in a regular pentagon](two-pieces-4-5.md), Section 1, with $N = 6$ and $M = 5$: $e(\theta) = (\cos\theta, \sin\theta)$; $K_\varphi$ is the regular hexagon of side 1 centred at the origin with outward face normals $e(\varphi + k\pi/3)$ and vertices $e(\varphi + \pi/6 + k\pi/3)$ ($R_6 = 1$, $r_6 = \sqrt3/2$); $C_s$ is the regular pentagon of side $s$ centred at the origin with a vertex $a_0$ on the positive $y$-axis, circumradius $sR_5$, $R_5 = 1/(2\sin 36^\circ)$. The standard corner is $W_5 = \lbrace x : n_\pm\cdot x \le 0\rbrace$, $n_+ = e(54^\circ)$, $n_- = e(126^\circ)$; for $\lvert\gamma\rvert \le 36^\circ$, $e_\gamma = e(-90^\circ + \gamma)$, $\lambda_\pm(\gamma) = \sin(36^\circ \mp \gamma)/\sin 72^\circ$ and

$$
G(\gamma, \varphi) = h_{K_\varphi}(e_\gamma) + \lambda_+(\gamma)h_{K_\varphi}(n_+) + \lambda_-(\gamma)h_{K_\varphi}(n_-),
$$
$$
G_e(\gamma) = G(\gamma, -90^\circ + \gamma), \quad G_+(\gamma) = G(\gamma, 54^\circ), \quad G_-(\gamma) = G(\gamma, 126^\circ), \quad g = \min(G_e, G_+, G_-).
$$

The following are proved for all $N, M \ge 3$ in Sections 4 and 5 of the squares page:

- **Lemma 1.** $h_{K_\varphi}(e(\psi)) = R_N\cos d$, $d$ the angular distance from $\psi$ to the nearest vertex direction of $K_\varphi$.
- **Lemma 2** [Ro70, Theorem 11.3]. Two compact convex sets with non-empty, disjoint interiors are separated by a line.
- **Lemma 3 (corner bound).** If a piece $c + K_\varphi$ lies in $v + W_M$ and $\lvert\gamma\rvert \le \pi/M$, then $\max_{x} e_\gamma\cdot(x - v) \ge G(\gamma, \varphi)$ over the piece.
- **Lemma 4 (three orientations).** $G(\gamma, \varphi) \ge g(\gamma)$ for all $\varphi$.
- **Lemma 5** and **Proposition 6.** If two pieces with disjoint interiors lie in $C_s$, then for some $\delta \in [0, \pi/M]$, with $\gamma_2 = \delta$ and $\gamma_1 = \delta - \pi/M$ (odd $M$),
  $$g(\gamma_2) + g(\gamma_1) \le sR_M(\cos\gamma_2 + \cos\gamma_1). \tag{1.1}$$
  Here $\delta$ is the angle between a unit normal $u$ of a separating line and the direction of the container vertex that maximises $u\cdot x$, after a symmetry of the container.

## 2. Result

**Theorem 1.** Two regular hexagons of side 1 with disjoint interiors fit in a regular pentagon of side $s$ if and only if $s \ge s^\ast = 4\sqrt3\sin 18^\circ + \tan 18^\circ$.

The two forms agree because $\sin 18^\circ = (\sqrt5 - 1)/4$. Another form, the one that comes out of the proof, is

$$
s^\ast = \frac{2\sin 36^\circ}{\cos 18^\circ}\, g^\ast, \qquad g^\ast = G_e(18^\circ) = \frac{\sqrt3}{2} + \frac{\sin 18^\circ\cos 24^\circ + \sin 54^\circ\cos 12^\circ}{\sin 72^\circ} = 1.99491636362844\ldots
$$

*Derivation of $g^\ast$.* With $\varphi = -72^\circ$ the hexagon's face normals are $-72^\circ + 60^\circ k$ and its vertex directions $-42^\circ + 60^\circ k$; by Lemma 1, $h(e_{18^\circ}) = r_6 = \sqrt3/2$, $h(n_+) = \cos 24^\circ$ (nearest vertex $78^\circ$) and $h(n_-) = \cos 12^\circ$ (nearest vertex $138^\circ$), and $\lambda_+ = \sin 18^\circ/\sin 72^\circ$, $\lambda_- = \sin 54^\circ/\sin 72^\circ$. *Simplification.* $\sin 18^\circ\cos 24^\circ + \sin 54^\circ\cos 12^\circ = \sin 42^\circ + \frac12(\sin 66^\circ - \sin 6^\circ) = \sin 42^\circ + \frac12\cos 36^\circ$; with $\sin 72^\circ = \cos 18^\circ$, $2\sin 36^\circ = 4\sin 18^\circ\cos 18^\circ$, $2\sin 42^\circ = \sqrt3\cos 18^\circ - \sin 18^\circ$ and $\cos 36^\circ - \sin 18^\circ = \frac12$:

$$
s^\ast = 4\sin 18^\circ\, g^\ast = 2\sqrt3\sin 18^\circ + \tan 18^\circ\,(4\sin 42^\circ + 2\cos 36^\circ) = 4\sqrt3\sin 18^\circ + \tan 18^\circ.
$$

Both checkers confirm these identities in exact arithmetic.

[EST] Erich Friedman's Packing Center lists $s = 2.46585+$, "Found by Jonathan Viquerat in May 2026", without a claim of optimality [Fr]. PolyPack's best packing scores 2.465852234871548 (read 2026-12-05), $1.0\cdot 10^{-13}$ above $s^\ast$.

## 3. The upper bound

In the frame of Section 1, let $u = e(108^\circ)$ (the direction $\delta = 18^\circ$). Place one hexagon $B$ with orientation $\varphi = -72^\circ$ (a face normal along $-u$) in the corner at the apex $a_0$, touching both sides of that corner; and the other, $A$, with a face normal along $u$ in the corner at $a_\ast = sR_5e(-54^\circ)$, touching both sides of that corner. (Equivalently, $A$ is the hexagon with orientation $-108^\circ$ placed in the apex corner touching both its sides, then turned by $-144^\circ$ about the centre; the turn maps the pentagon to itself and $a_0$ to $a_\ast$.) At $s = s^\ast$:

- each hexagon touches the two sides of its corner with one vertex each (four vertex–side contacts), and no other vertex touches the pentagon; the smallest slack of the other vertices is $0.1045$;
- the two hexagons touch along the line $\lbrace u\cdot x = t\rbrace$ separating them and share a whole face: each hexagon has exactly two vertices on that line, and they are the same two points. (A line that supports a convex polygon meets it in a vertex or in a face, so two vertices of a hexagon on such a line are the end points of a face.)

Both checkers build this packing from the description, exactly, in the cyclotomic field $\mathbb Q(\zeta_{60})$ (all coordinates are in it), and verify: every vertex of each hexagon in the closed pentagon of side $s^\ast$; $\max_A u\cdot x \le \min_B u\cdot x$, with equality; and the contacts stated above, exactly (four vertex–side contacts; two vertices of each hexagon on the line; two vertices in common). So two hexagons fit in the pentagon of side $s^\ast$. The slack $0.1045$ is the floating-point value of an exact quantity computed by checker 1.

![Two hexagons in the pentagon of side s*](figures/two-pieces-6-5-packing.svg)

## 4. Hexagons in a corner of the pentagon

For hexagons the three functions of Lemma 4 are explicit trigonometric expressions of $\gamma$ (Lemma 1 gives each $h$-term as $\cos$ of an affine function of $\gamma$, piecewise). Their values at $\pm 18^\circ$ are

$$
G_e(\pm 18^\circ) = g^\ast = 1.99491636\ldots, \qquad G_\pm(18^\circ) = G_\mp(-18^\circ) = 2.00395116\ldots,\ 2.02384980\ldots,
$$

so $g(18^\circ) = g(-18^\circ) = g^\ast$, and (1.1) at $\delta = 18^\circ$ reads $2g^\ast \le 2sR_5\cos 18^\circ$, i.e. $s \ge s^\ast$.

## 5. The inequality in one variable (Lemma 7)

For $\delta \in [0, \pi/5]$, $\gamma_2 = \delta$, $\gamma_1 = \delta - \pi/5$ and $X, Y \in \lbrace e, +, -\rbrace$ let

$$
T_{XY}(\delta) = G_X(\gamma_2) + G_Y(\gamma_1) - s^\ast R_5(\cos\gamma_2 + \cos\gamma_1).
$$

**Lemma 7.** $T_{XY}(\delta) \ge 0$ for all $\delta \in [0, \pi/5]$ and all nine pairs. Equality holds only at $\delta = \pi/10$ and only for $(X, Y) = (e, e)$; there $T_{ee}'(\pi/10) = 0$ and $T_{ee}'' > 0$ on $[\pi/10 - \pi/50, \pi/10 + \pi/50]$.

$T_{ee}'(\pi/10) = 0$ also follows from a symmetry. The reflection $x \mapsto (-x_1, x_2)$ maps $W_5$ to itself, exchanges $n_+$ and $n_-$, maps $e_\gamma$ to $e_{-\gamma}$ and $K_{-90^\circ + \gamma}$ to $K_{-90^\circ - \gamma}$, so $G_e(-\gamma) = G_e(\gamma)$. Hence $T_{ee}(\pi/5 - \delta) = G_e(\pi/5 - \delta) + G_e(-\delta) - s^\ast R_5(\cos(\pi/5 - \delta) + \cos\delta) = T_{ee}(\delta)$: $T_{ee}$ is symmetric about $\pi/10$, where it is differentiable.

*Proof (computer-assisted).* The certificate `proofs/two-pieces/certificates/lemma7-6-5.json` covers $[0, \pi/5]$ by 434 closed intervals with rational end points (in units of $\pi$):

- **S** (234 intervals): a lower bound of $\min_X G_X(\gamma_2) + \min_Y G_Y(\gamma_1)$ minus an upper bound of $s^\ast R_5(\cos\gamma_2 + \cos\gamma_1)$ is positive: $T_{XY} > 0$ for all pairs.
- **T** (198 intervals, in $[\pi/10 - \pi/50, \pi/10 + \pi/50]$): $T_{XY} > 0$ for the one pair named (the eight pairs other than $(e, e)$).
- **d2T** (2 intervals covering $[\pi/10 - \pi/50, \pi/10 + \pi/50]$): $T_{ee}'' > 0$, with no $h$-term crossing a face normal in the interior, so $T_{ee}$ is $C^2$ there; together with the exact values $T_{ee}(\pi/10) = 0$ and $T_{ee}'(\pi/10) = 0$, Taylor's theorem gives $T_{ee} \ge 0$ on the neighbourhood.
- the point $\delta = \pi/10$: the values $T_{XY}(\pi/10)$ for all nine pairs and $T_{ee}'(\pi/10)/\pi$, computed exactly in $\mathbb Q(\zeta_{60})$: zero for $(e, e)$ (value and derivative), positive for the other eight pairs.

For every pair, the union of the intervals on which its claim holds is $[0, \pi/5]$. The interval arithmetic and the two checkers are described on the squares page, Section 11. $\square$

![The bound L(delta) for two hexagons in a pentagon](figures/two-pieces-6-5-bound.svg)

## 6. Proof of Theorem 1

*Upper bound.* Section 3.

*Lower bound.* For a packing in $C_s$, Proposition 6 gives $\delta \in [0, \pi/5]$ with $g(\gamma_2) + g(\gamma_1) \le sR_5(\cos\gamma_2 + \cos\gamma_1)$. By Lemma 4 and Lemma 7, $g(\gamma_2) + g(\gamma_1) = \min_{X, Y}(G_X(\gamma_2) + G_Y(\gamma_1)) \ge s^\ast R_5(\cos\gamma_2 + \cos\gamma_1)$; as $\cos\gamma_2 + \cos\gamma_1 > 0$, $s \ge s^\ast$. $\square$

## 7. Remarks

- Lemma 7 is strict away from $\delta = \pi/10$ (all S and T claims are strict, and $T_{ee}'' > 0$ makes $\pi/10$ a strict minimum). So in every packing at $s^\ast$ the normal of every separating line makes $18^\circ$ with the direction of the extreme vertex, i.e. the line is parallel to an axis of symmetry of the pentagon (in Section 3, $u = e(108^\circ)$ is perpendicular to the axis through the vertex $sR_5e(18^\circ)$), as in the packing of Section 3.
- The corner bound is attained here, although the hexagons are large (side 1 against the pentagon's side $2.47$): the corner placements of Section 3 fit in the whole pentagon.

## 8. How to check

From the repository root:

```sh
python3 proofs/two-pieces/python/check_two_pieces.py 6/5/2
npx tsx proofs/two-pieces/ts/checker2.ts 6/5/2
python3 proofs/two-pieces/python/test_mutations.py
npx tsx proofs/two-pieces/ts/site_check.ts
```

Checker 1 (Python, fractions; about 15 seconds) checks the identities of Section 2, the packing of Section 3 with its contacts and shared face, and the certificate of Lemma 7; checker 2 (TypeScript, BigInt, written separately; about 2 seconds) re-checks the certificate, the exact values at $\pi/10$ (including $T_{ee}'(\pi/10) = 0$), the identities of Section 2 ($s^\ast = \sqrt3(\sqrt5 - 1) + \tan 18^\circ$, $g^\ast = G_e(\pm 18^\circ)$ with the closed form of $g^\ast$, and $s^\ast = 4\sin 18^\circ g^\ast = (2\sin 36^\circ/\cos 18^\circ)g^\ast$) and the packing with its contacts and shared face. `test_mutations.py` includes two corruptions of this certificate's second-order claims and $s^\ast \pm 10^{-6}$; both checkers reject all of them. `--search` (checker 1) rebuilds the certificate. `site_check.ts` scores the packing with the site's floating-point geometry (sanity check only).

`python3 proofs/two-pieces/review/indep_check.py` is the independent review's check, described on the squares page, Section 11. For this page it rebuilds the packing exactly (including the two common vertices) and re-proves Lemma 7 for each pair by bisection, with interval automatic differentiation showing $T_{ee}'' > 0$ on each side of $\pi/10$.

## 9. References

- [BKMPP] T. Berthold, D. Kamp, G. Mexi, S. Pokutta, I. Polik, *Out-of-the-Box Global Optimization for Packing Problems: New Models and Improved Solutions*, submitted to the Journal of Global Optimization, 2026, arXiv:2605.04850 (read 2026-12-06), Section 6.2; online supplement https://github.com/DominikKamp/Packing, commit `27f7163`.
- [Fr] E. Friedman, *Hexagons in Pentagons*, Erich's Packing Center, https://erich-friedman.github.io/packing/hexinpen/ (read 2026-12-05).
- [Ro70] R. T. Rockafellar, *Convex Analysis*, Princeton University Press, 1970, Theorem 11.3.

## 10. Changelog

- **2026-12-06.** First version.
- **2026-12-06.** After an independent review, which found no mathematical error: that the two hexagons share a whole face was marked as a floating-point observation; both checkers now verify it exactly (each hexagon has two vertices on the separating line, and the two hexagons have these two vertices in common), together with the four vertex–side contacts. Checker 2 now also checks every identity of Section 2, as that section says.
