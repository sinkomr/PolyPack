# Two regular pentagons in a regular hexagon

**Abstract.** The smallest regular hexagon that holds two regular pentagons of side 1 with disjoint interiors has side

$$
s^\ast = r_5 + R_5 = \sin 36^\circ + \sin 72^\circ = \tfrac12\cot 18^\circ = 1.53884176858762670128\ldots,
$$

the height of the pentagon (the distance from a vertex to the opposite side). The proof is short and uses no computer: a line separates the two pentagons, each pentagon is at least as wide as its height in every direction, and the hexagon is at most twice its side wide in every direction. Two pentagons face to face, their far vertices in opposite corners of the hexagon, attain the bound.

**Status.** Proved on this page without a computer step. The packing is also checked in exact arithmetic by two independent checkers (Section 6). An independent review checked the written proof by hand and the packing exactly with its own code, and found no error. Not yet refereed. Prior work: [BKMPP] reports that global-solver runs prove optimality for every instance with one or two pieces in its set (regular $m$-gons in regular $\ell$-gons, $3 \le \ell, m \le 7$), which includes this problem; that claim rests on the solvers' floating-point dual bounds (feasibility tolerance $10^{-8}$), and the paper describes no independent check of the bounds. This page gives a short written proof.

## Contents

1. [Conventions](#1-conventions)
2. [Result](#2-result)
3. [Widths](#3-widths)
4. [Proof of Theorem 1](#4-proof-of-theorem-1)
5. [Remarks](#5-remarks)
6. [How to check](#6-how-to-check)
7. [Statements for a formal proof](#7-statements-for-a-formal-proof)
8. [References](#8-references)
9. [Changelog](#9-changelog)

## 1. Conventions

$e(\theta) = (\cos\theta, \sin\theta)$. A piece is a closed regular pentagon of side 1, with circumradius $R_5 = 1/(2\sin 36^\circ)$ and inradius $r_5 = R_5\cos 36^\circ$. The container $C_s$ is the closed regular hexagon of side $s$ centred at the origin with vertices $s\,e(90^\circ + 60^\circ k)$; its circumradius is $s$ and its inradius $s\sqrt3/2$. (In the site's convention this is `container_phi` $= \pi/6$.) For a compact set $A$ and a unit vector $u$, $h_A(u) = \max_{x \in A} u\cdot x$ and the width of $A$ in the direction $u$ is $w_A(u) = h_A(u) + h_A(-u)$. A packing is two pieces in $C_s$ with disjoint interiors.

## 2. Result

**Theorem 1.** Two regular pentagons of side 1 with disjoint interiors fit in a regular hexagon of side $s$ if and only if $s \ge s^\ast = r_5 + R_5$.

The three forms of $s^\ast$ agree: $r_5 + R_5 = \frac{1 + \cos 36^\circ}{2\sin 36^\circ} = \frac{2\cos^2 18^\circ}{4\sin 18^\circ\cos 18^\circ} = \frac12\cot 18^\circ$; and the pentagon of side 1 standing on its base $[-\frac12, \frac12]\times\lbrace 0\rbrace$ has its top vertex at height $\sin 72^\circ + \sin 36^\circ$ (go along the side from $(\frac12, 0)$ in the direction $e(72^\circ)$, then along the next side in the direction $e(144^\circ)$), and that height is $r_5 + R_5$.

## 3. Widths

**Lemma 1 (support function).** If $K$ is a regular $N$-gon with centre $c$ and circumradius $R$, then $h_K(e(\psi)) = e(\psi)\cdot c + R\cos d$, where $d \in [0, \pi/N]$ is the angular distance from $\psi$ to the nearest direction of a vertex as seen from $c$.

*Proof.* $h_K(e(\psi))$ is the maximum over the vertices $c + R\,e(\beta_k)$ of $e(\psi)\cdot c + R\cos(\psi - \beta_k)$; the vertex directions are $2\pi/N$ apart and $\cos$ decreases in the angular distance on $[0, \pi]$. $\square$

**Lemma 2 (width of a regular pentagon).** For every piece $K$ and unit vector $u$, $w_K(u) \ge r_5 + R_5$, with equality exactly when $u$ or $-u$ points from the centre to a vertex.

*Proof.* Let $\theta \in [0, 36^\circ]$ be the angular distance from $u$ to the nearest vertex direction. The vertex directions are spaced $72^\circ$ apart and $180^\circ = 2.5 \cdot 72^\circ$, so measured from that nearest vertex, $-u$ lies at $180^\circ \pm \theta$, between the vertices at $144^\circ$ and $216^\circ$, at angular distance $36^\circ - \theta$ from the nearer one. By Lemma 1 (the terms $u\cdot c$ and $-u\cdot c$ cancel),

$$
w_K(u) = R_5(\cos\theta + \cos(36^\circ - \theta)) = 2R_5\cos 18^\circ\cos(\theta - 18^\circ) \ge 2R_5\cos^2 18^\circ = R_5(1 + \cos 36^\circ) = R_5 + r_5,
$$

since $\lvert\theta - 18^\circ\rvert \le 18^\circ$; equality holds if and only if $\theta \in \lbrace 0, 36^\circ\rbrace$. $\square$

**Lemma 3 (width of the hexagon).** For every unit vector $u$, $w_{C_s}(u) \le 2s$.

*Proof.* $C_s$ lies in the closed disc of radius $s$ about the origin (its vertices do, and the disc is convex), whose width in every direction is $2s$. $\square$

**Lemma 4 (separating line) [Ro70, Theorem 11.3].** Two compact convex sets $A, B \subset \mathbb R^2$ with non-empty, disjoint interiors are separated by a line: there are a unit vector $u$ and $t$ with $u\cdot x \le t$ on $A$ and $u\cdot x \ge t$ on $B$.

## 4. Proof of Theorem 1

*Lower bound.* Let $A, B$ be a packing in $C_s$, and $u, t$ as in Lemma 4. Then

$$
\min_{C_s} u\cdot x \le \min_A u\cdot x, \qquad \max_A u\cdot x \le t \le \min_B u\cdot x, \qquad \max_B u\cdot x \le \max_{C_s} u\cdot x,
$$

so $w_{C_s}(u) \ge w_A(u) + w_B(u) \ge 2(r_5 + R_5)$ by Lemma 2, and $w_{C_s}(u) \le 2s$ by Lemma 3. Hence $s \ge r_5 + R_5$.

*Upper bound.* Let $s = s^\ast$. Let $B$ be the pentagon with vertices $(\pm\frac12, 0)$, $(\pm(\frac12 + \cos 72^\circ), \sin 72^\circ)$ and $(0, s^\ast)$ (the pentagon standing on the segment $[-\frac12, \frac12] \times \lbrace 0\rbrace$, Section 2), and $A = -B$. The line $y = 0$ separates them, so their interiors are disjoint. The hexagon is

$$
C_{s} = \lbrace x : e(60^\circ j)\cdot x \le s\sqrt3/2,\ j = 0, \dots, 5 \rbrace,
$$

and by the central symmetry of $C_s$ it suffices to show $B \subseteq C_{s^\ast}$, i.e. that the five vertices of $B$ satisfy the six inequalities. For the vertices with $y \ge 0$ and $\lvert x\rvert \le \frac12 + \cos 72^\circ = \cos 36^\circ$ the inequalities with $j = 4, 5$ (normals $e(240^\circ), e(300^\circ)$) and $j = 0, 3$ ($\pm x \le s\sqrt3/2$) hold because $\frac12\lvert x\rvert \le \frac12$ and $\lvert x\rvert \le \cos 36^\circ < 1.33 < s^\ast\sqrt3/2$. For $j = 1$ ($e(60^\circ)$; $j = 2$ is its mirror image):

- the top vertex $(0, s^\ast)$: $\frac{\sqrt3}{2}s^\ast$, with equality: it is the vertex $s^\ast e(90^\circ)$ of the hexagon;
- $(\frac12 + \cos 72^\circ, \sin 72^\circ)$: $\frac12(\frac12 + \cos 72^\circ) + \frac{\sqrt3}2\sin 72^\circ$, which is smaller than $\frac{\sqrt3}2 s^\ast = \frac{\sqrt3}2(\sin 36^\circ + \sin 72^\circ)$ by $\frac{\sqrt3}2\sin 36^\circ - \frac14 - \frac12\cos 72^\circ = 0.50904 - 0.40451 > 0.1$;
- $(\pm\frac12, 0)$ and $(-\frac12 - \cos 72^\circ, \sin 72^\circ)$: at most the previous value.

So $B \subseteq C_{s^\ast}$ and $A, B$ is a packing. $\square$

![Two pentagons face to face in the hexagon of side r + R](figures/two-pieces-5-6-packing.svg)

At $s^\ast$ the far vertices of the pentagons are opposite corners of the hexagon, the two pentagons share their bottom faces, and no other vertex touches the hexagon. Since Lemma 2 is tight only when $u$ or $-u$ points at a vertex of the piece, and Lemma 3 only when $u$ points at a vertex of the hexagon, in every optimal packing the separating direction points from one hexagon corner to the opposite one, and each pentagon has a vertex or a face normal along it.

## 5. Remarks

- [EST] Erich Friedman's Packing Center lists $s = 1.53879+$ for this problem, marked "Trivial" [Fr]. That value is below $r_5 + R_5 = 1.538841\ldots$, so by Theorem 1 no packing attains it. The site already excludes it with the bound $\sin(\pi/6)\cdot 2(r_5 + R_5)$ from two pentagons in a circle (see `docs/RECORDS.md`, "Checks made by the scripts"), which is the same number. [SPEC] Friedman's figure is presumably the face-to-face packing, and the printed decimals a slip.
- [CALC] The site's record (`data/records.json`) is PolyPack's derived value $1.538841768588$, the packing above. The site's best submission scores $1.538841768587621$ (read 2026-12-05), $5.8\cdot 10^{-15}$ below $s^\ast$: it is the same face-to-face packing in floating point, whose two pentagons overlap by $1.4\cdot 10^{-14}$, within the site's tolerance of $10^{-9}$ for overlaps. It is not a packing below $s^\ast$.
- For two $N$-gons in an $M$-gon the same argument gives $s \ge w_{\min}/R_M$, with $w_{\min}$ the least width of the piece, since the container's widest direction is a diameter $2sR_M$. Here it is attained because the pentagon's vertex angle, $108^\circ$, is smaller than the hexagon's, $120^\circ$, so a pentagon can put a vertex into a corner while its least width lies along the diameter. For heptagons in a hexagon it is not attained ($w_{\min} = r_7 + R_7 = 2.1907$ against the optimum $2.2717$), and the corner bound of [Two squares in a regular pentagon](two-pieces-4-5.md) is needed ([Two heptagons in a hexagon](two-pieces-7-6.md)).

## 6. How to check

From the repository root:

```sh
python3 proofs/two-pieces/python/check_two_pieces.py 5/6/2
npx tsx proofs/two-pieces/ts/checker2.ts 5/6/2
```

Both build the packing of Section 4 from its description (each pentagon touching both edges of its hexagon corner, with a face perpendicular to the corner's bisector) in exact arithmetic in the cyclotomic field $\mathbb Q(\zeta_{60})$, and check that every vertex lies in the closed hexagon of side $s^\ast$ and that the line through the centre separates the pentagons, and, exactly, the contacts stated after the proof (the two far vertices at opposite corners of the hexagon and no other vertex on its boundary; the two pentagons sharing their bottom faces); they also check the identities $s^\ast = r_5 + R_5$ and $2s^\ast\tan 18^\circ = 1$. Checker 1 is Python with fractions, checker 2 TypeScript with BigInt, written separately (see Section 11 of [the squares page](two-pieces-4-5.md#11-how-to-check)). `python3 proofs/two-pieces/python/test_mutations.py` checks that both reject $s^\ast \pm 10^{-6}$. `python3 proofs/two-pieces/review/indep_check.py`, the independent review's check (squares page, Section 11), rebuilds the packing from the vertices listed in Section 4 and checks it exactly with its own code. The proof above does not depend on these checks.

## 7. Statements for a formal proof

1. Lemma 1 for $N = 5$: `h (piece c φ) (e ψ) = e ψ ⬝ c + R₅ * ⨆ k : Fin 5, cos (ψ - φ - π/5 - 2πk/5)`.
2. Lemma 2: `∀ u, ‖u‖ = 1 → r₅ + R₅ ≤ width (piece c φ) u`; the proof is the identity $\cos\theta + \cos(36^\circ - \theta) = 2\cos 18^\circ\cos(\theta - 18^\circ)$ and monotonicity of $\cos$ on $[0, \pi]$.
3. Lemma 3: `width (hexagon s) u ≤ 2 * s`.
4. Lemma 4: geometric Hahn–Banach in Mathlib (`geometric_hahn_banach_open_open` on the interiors).
5. The packing: five vertices, six linear inequalities with coefficients in $\mathbb Q(\sqrt3, \sqrt5, \sin 36^\circ)$.

## 8. References

- [BKMPP] T. Berthold, D. Kamp, G. Mexi, S. Pokutta, I. Polik, *Out-of-the-Box Global Optimization for Packing Problems: New Models and Improved Solutions*, submitted to the Journal of Global Optimization, 2026, arXiv:2605.04850 (read 2026-12-06), Section 6.2; online supplement https://github.com/DominikKamp/Packing, commit `27f7163`.
- [Fr] E. Friedman, *Pentagons in Hexagons*, Erich's Packing Center, https://erich-friedman.github.io/packing/peninhex/ (read 2026-12-05).
- [Ro70] R. T. Rockafellar, *Convex Analysis*, Princeton University Press, 1970, Theorem 11.3.

## 9. Changelog

- **2026-12-06.** First version.
- **2026-12-06.** After an independent review, which found no error: both checkers now also verify exactly the contacts stated after the proof in Section 4.
