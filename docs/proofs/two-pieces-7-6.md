# Two regular heptagons in a regular hexagon

**Abstract.** The smallest regular hexagon that holds two regular heptagons of side 1 with disjoint interiors has side

$$
s^\ast = \frac{1}{\cos(\pi/42)}\left(\frac12\cot\frac{\pi}{7} + \frac{\cos(2\pi/21) + \cot(\pi/7)\sin(4\pi/21)}{\sqrt3}\right) = 2.27166621111501740319\ldots
$$

This is the value of the packing published by Berthold, Kamp, Mexi, Pokutta and Polik (2026), $2.271666$ in the site's units. In the optimal packing each heptagon lies with one face flat on a side of the hexagon, touches the adjacent side with a vertex, and meets the other heptagon face to face on a line through the centre whose normal makes the angle $\pi/42 = 4.2857^\circ$ with a long diagonal. The proof uses the corner bound of [Two squares in a regular pentagon](two-pieces-4-5.md) and an inequality in one variable, checked by two independent exact checkers. The bound is attained at a kink of the one-variable function, where two of the three special orientations of a heptagon coincide.

**Status.** Theorem 1 is proved on this page, with one computer step (Lemma 7), checked by two independent exact checkers. The general lemmas are proved on the squares page. An independent review re-proved Lemma 7 and the packing with its own code, which does not use the certificate (Section 7), and found no error. Not yet refereed. Prior work: [BKMPP] reports that global-solver runs prove optimality for every instance with one or two pieces in its set (regular $m$-gons in regular $\ell$-gons, $3 \le \ell, m \le 7$), which includes this problem; that claim rests on the solvers' floating-point dual bounds (feasibility tolerance $10^{-8}$), and the paper describes no independent check of the bounds. This page gives an exact proof.

## Contents

1. [Conventions and the general lemmas](#1-conventions-and-the-general-lemmas)
2. [Result](#2-result)
3. [The upper bound](#3-the-upper-bound)
4. [The inequality in one variable (Lemma 7)](#4-the-inequality-in-one-variable-lemma-7)
5. [Proof of Theorem 1](#5-proof-of-theorem-1)
6. [Remarks](#6-remarks)
7. [How to check](#7-how-to-check)
8. [References](#8-references)
9. [Changelog](#9-changelog)

## 1. Conventions and the general lemmas

The conventions are those of [Two squares in a regular pentagon](two-pieces-4-5.md), Section 1, with $N = 7$ and $M = 6$: $e(\theta) = (\cos\theta, \sin\theta)$; $K_\varphi$ is the regular heptagon of side 1 centred at the origin with outward face normals $e(\varphi + 2\pi k/7)$ and vertices $R_7e(\varphi + \pi/7 + 2\pi k/7)$, $R_7 = 1/(2\sin(\pi/7))$, $r_7 = R_7\cos(\pi/7) = \frac12\cot(\pi/7)$; $C_s$ is the regular hexagon of side $s$ centred at the origin with vertices $s\,e(\pi/2 + k\pi/3)$ ($R_6 = 1$; the site's `container_phi` $= \pi/6$). The standard corner is $W_6 = \lbrace x : n_\pm\cdot x \le 0\rbrace$, $n_+ = e(60^\circ)$, $n_- = e(120^\circ)$; for $\lvert\gamma\rvert \le \pi/6$, $e_\gamma = e(-\pi/2 + \gamma)$, $\lambda_\pm(\gamma) = \sin(\pi/6 \mp \gamma)/\sin(\pi/3)$,

$$
G(\gamma, \varphi) = h_{K_\varphi}(e_\gamma) + \lambda_+(\gamma)h_{K_\varphi}(n_+) + \lambda_-(\gamma)h_{K_\varphi}(n_-),
$$
$$
G_e(\gamma) = G(\gamma, -\tfrac\pi2 + \gamma), \quad G_+(\gamma) = G(\gamma, \tfrac\pi3), \quad G_-(\gamma) = G(\gamma, \tfrac{2\pi}3), \quad g = \min(G_e, G_+, G_-).
$$

Proved for all $N, M \ge 3$ in Sections 4 and 5 of the squares page:

- **Lemma 1.** $h_{K_\varphi}(e(\psi)) = R_N\cos d$, $d$ the angular distance from $\psi$ to the nearest vertex direction of $K_\varphi$.
- **Lemma 2** [Ro70, Theorem 11.3]. Two compact convex sets with non-empty, disjoint interiors are separated by a line.
- **Lemma 3 (corner bound).** If a piece $c + K_\varphi$ lies in $v + W_M$ and $\lvert\gamma\rvert \le \pi/M$, then $\max_x e_\gamma\cdot(x - v) \ge G(\gamma, \varphi)$ over the piece.
- **Lemma 4 (three orientations).** $G(\gamma, \varphi) \ge g(\gamma)$ for all $\varphi$.
- **Lemma 5** and **Proposition 6.** If two pieces with disjoint interiors lie in $C_s$, then for some $\delta \in [0, \pi/M]$, with $\gamma_1 = \gamma_2 = \delta$ (even $M$),
  $$g(\delta) + g(\delta) \le sR_6(\cos\delta + \cos\delta), \quad\text{i.e.}\quad g(\delta) \le s\cos\delta. \tag{1.1}$$
  Here $\delta$ is the angle between a unit normal $u$ of a separating line and the direction of the hexagon vertex that maximises $u\cdot x$, after a symmetry of the hexagon; the vertex minimising $u\cdot x$ is the opposite one.

## 2. Result

**Theorem 1.** Two regular heptagons of side 1 with disjoint interiors fit in a regular hexagon of side $s$ if and only if $s \ge s^\ast = g^\ast/\cos(\pi/42)$, where

$$
g^\ast = G_e(\pi/42) = G_-(\pi/42) = \frac12\cot\frac\pi7 + \frac{\cos(2\pi/21) + \cot(\pi/7)\sin(4\pi/21)}{\sqrt3} = 2.26531417165208\ldots
$$

*Derivation of $g^\ast$.* At $\gamma = \pi/42$ the orientation $\varphi = -\pi/2 + \pi/42$ makes $e_\gamma$ a face normal, and also $n_-$: the angle from $e_\gamma$ to $n_-$ is $\frac{7\pi}{6} - \frac{\pi}{42} = \frac{48\pi}{42} = 4\cdot\frac{2\pi}{7}$. So $G_e(\pi/42) = G_-(\pi/42)$, $h(e_\gamma) = h(n_-) = r_7$. The vertex directions are $\varphi + \pi/7 + 2\pi k/7 = -60^\circ + k\cdot\frac{360^\circ}{7}$; the one nearest to $n_+ = e(60^\circ)$ is $-60^\circ + \frac{720^\circ}{7} = 42.857^\circ$, at distance $\frac{120^\circ}{7} = \frac{2\pi}{21}$, so $h(n_+) = R_7\cos(2\pi/21)$ (Lemma 1). With $\lambda_+ = \sin(\pi/7)/\sin(\pi/3)$, $\lambda_- = \sin(4\pi/21)/\sin(\pi/3)$, $R_7\sin(\pi/7) = \frac12$ and $r_7 = \frac12\cot(\pi/7)$ this gives the formula. Both checkers confirm $s^\ast\cos(\pi/42) = G_e(\pi/42)$ in exact arithmetic in $\mathbb Q(\zeta_{84})$, which contains $\cos$ and $\sin$ of every multiple of $\pi/42$.

[EST] The value is that of Berthold, Kamp, Mexi, Pokutta and Polik's packing, $R = 1.971278059560766$ for heptagons of circumradius 1, which is $2.271666$ in the site's units ([BKMPP], online supplement, file `polygon/l6/m7/n2`, read 2026-10-25 for `data/records.json`). PolyPack's best packing scores 2.271666211115126 (read 2026-12-05), $1.1\cdot 10^{-13}$ above $s^\ast$; its piece centres are $\pm(1.0365, -0.0629)$, the packing of Section 3 turned by a quarter turn.

## 3. The upper bound

Let $\delta^\ast = \pi/42$ and $u = e(\pi/2 + \delta^\ast)$. Place one heptagon $B$ with orientation $\varphi = -\pi/2 + \pi/42$ in the corner at the apex $s\,e(\pi/2)$, touching both sides of that corner, and let $A = -B$ (the half-turn about the centre, which maps the hexagon to itself). At $s = s^\ast$:

- $B$ lies with a face flat on the side of the apex corner with normal $n_- = e(120^\circ)$ and touches the side with normal $n_+$ with one vertex; likewise $A$ in the opposite corner (six vertex–side contacts in all); no other vertex touches the hexagon, the smallest slack being $0.149$;
- $B$ has a face on the line $\lbrace u\cdot x = 0\rbrace$ through the centre, and so has $A$; the line separates $A$ from $B$. The two faces have no vertex in common; [CALC] in floating point they overlap along most of their length, offset by $0.029$.

Both checkers build this packing from the description, exactly, in $\mathbb Q(\zeta_{84})$, and verify that every vertex lies in the closed hexagon of side $s^\ast$, that $\max_A u\cdot x \le \min_B u\cdot x$ (with equality), and the contacts stated above, exactly: six vertex–side contacts, two vertices of each heptagon on the line (so a face of each, since a supporting line meets a convex polygon in a vertex or a face), and no common vertex. So two heptagons fit in the hexagon of side $s^\ast$.

![Two heptagons in the hexagon of side s*](figures/two-pieces-7-6-packing.svg)

## 4. The inequality in one variable (Lemma 7)

For $\delta \in [0, \pi/6]$ and $X, Y \in \lbrace e, +, -\rbrace$ let

$$
T_{XY}(\delta) = G_X(\delta) + G_Y(\delta) - 2s^\ast\cos\delta .
$$

**Lemma 7.** $T_{XY}(\delta) \ge 0$ for all $\delta \in [0, \pi/6]$ and all nine pairs. Equality holds only at $\delta = \pi/42$, for the four pairs with $X, Y \in \lbrace e, -\rbrace$. At $\pi/42$ these four functions have a kink: the orientation $\varphi = -\pi/2 + \delta$ of $G_e$ crosses the orientation in which $n_-$ is a face normal, and $T_{XY}' < 0$ on $[\pi/42 - \pi/2000, \pi/42)$, $T_{XY}' > 0$ on $(\pi/42, \pi/42 + \pi/2000]$.

So $L(\delta) = g(\delta)/\cos\delta$ (the bound (1.1) on $s$) has a sharp minimum at $\pi/42$; a uniform grid of directions easily misses it (a grid of step $1/120^\circ$ gives a minimum $6\cdot 10^{-6}$ too high).

*Proof (computer-assisted).* The certificate `proofs/two-pieces/certificates/lemma7-7-6.json` covers $[0, \pi/6]$ by 107 closed intervals with rational end points (in units of $\pi$):

- **S** (89 intervals): $\min_X$ of lower bounds of $G_X(\delta)$, twice, minus an upper bound of $2s^\ast\cos\delta$, is positive: $T_{XY} > 0$ for all pairs;
- **T** (10 intervals, in $[\pi/42 - \pi/2000, \pi/42 + \pi/2000]$): $T_{XY} > 0$ for the five pairs that are positive at $\pi/42$;
- **dT** (8 intervals): for each of the four tight pairs, an upper bound $T_{XY}' < 0$ on $[\pi/42 - \pi/2000, \pi/42]$ and a lower bound $T_{XY}' > 0$ on $[\pi/42, \pi/42 + \pi/2000]$, each on one smooth branch (one-sided derivatives at the ends); with $T_{XY}(\pi/42) = 0$ the mean value theorem gives $T_{XY} \ge 0$ on both sides;
- the point $\pi/42$: $T_{XY}(\pi/42)$ for all nine pairs, exactly in $\mathbb Q(\zeta_{84})$: zero for the four pairs named, positive for the other five.

For every pair, the union of the intervals on which its claim holds is $[0, \pi/6]$. The interval arithmetic and the two checkers are described on the squares page, Section 11. $\square$

![The bound L(delta) for two heptagons in a hexagon](figures/two-pieces-7-6-bound.svg)

## 5. Proof of Theorem 1

*Upper bound.* Section 3.

*Lower bound.* For a packing in $C_s$, Proposition 6 gives $\delta \in [0, \pi/6]$ with $2g(\delta) \le 2s\cos\delta$. By Lemma 4 and Lemma 7, $2g(\delta) = \min_{X, Y}(G_X(\delta) + G_Y(\delta)) \ge 2s^\ast\cos\delta$, and $\cos\delta > 0$, so $s \ge s^\ast$. $\square$

## 6. Remarks

- Lemma 7 is strict away from $\pi/42$, so in every packing at $s^\ast$ the normal of every separating line makes the angle $\pi/42$ with a long diagonal of the hexagon.
- The simple width bound of [the pentagon-in-hexagon page](two-pieces-5-6.md) gives only $s \ge r_7 + R_7 = 2.1907$ here: a heptagon's vertex angle ($128.57^\circ$) exceeds the hexagon's ($120^\circ$), so no heptagon reaches into a corner with a vertex, and the corner bound is needed.

## 7. How to check

From the repository root:

```sh
python3 proofs/two-pieces/python/check_two_pieces.py 7/6/2
npx tsx proofs/two-pieces/ts/checker2.ts 7/6/2
python3 proofs/two-pieces/python/test_mutations.py
npx tsx proofs/two-pieces/ts/site_check.ts
```

Checker 1 (Python, fractions; about 5 seconds) checks the identities of Section 2, the packing of Section 3 with its contacts and the certificate of Lemma 7; checker 2 (TypeScript, BigInt, written separately; about 1 second) re-checks the certificate, the exact values at $\pi/42$, the identities $s^\ast\cos(\pi/42) = G_e(\pi/42) = G_-(\pi/42)$ and the packing with its contacts. `test_mutations.py` moves $s^\ast$ by $\pm 10^{-6}$ and both checkers reject it (moved down, the packing fails; moved up, $T_{ee}(\pi/42)$ becomes negative). `--search` (checker 1) rebuilds the certificate. `site_check.ts` scores the packing with the site's floating-point geometry (sanity check only).

`python3 proofs/two-pieces/review/indep_check.py` is the independent review's check, described on the squares page, Section 11. For this page it rebuilds the packing exactly and re-proves Lemma 7 for each pair by bisection, with interval automatic differentiation for the one-sided derivatives on each side of the kink at $\pi/42$.

## 8. References

- [BKMPP] T. Berthold, D. Kamp, G. Mexi, S. Pokutta, I. Polik, *Out-of-the-Box Global Optimization for Packing Problems: New Models and Improved Solutions*, submitted to the Journal of Global Optimization, 2026, arXiv:2605.04850 (read 2026-12-06), Section 6.2; online supplement https://github.com/DominikKamp/Packing, commit `27f7163`.
- [Ro70] R. T. Rockafellar, *Convex Analysis*, Princeton University Press, 1970, Theorem 11.3.

## 9. Changelog

- **2026-12-06.** First version.
- **2026-12-06.** After an independent review, which found no error: both checkers now also verify the contacts stated in Section 3 exactly (six vertex–side contacts; a face of each heptagon on the separating line; no common vertex), and checker 2 also checks $G_e(\pi/42) = G_-(\pi/42)$. The offset $0.029$ of the two faces is marked as a floating-point value.
