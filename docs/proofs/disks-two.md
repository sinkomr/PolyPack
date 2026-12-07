# Two disks in a regular polygon or a circle

**Abstract.** Two disks of diameter 1 fit in a compact convex container exactly when the container shrunk by 1/2 (its inner parallel body) has diameter at least 1. For the regular $M$-gon this gives the smallest side

$$
s_2(M) = \tan\frac{\pi}{M} + \frac{1}{D_M}, \qquad D_M = \begin{cases} 1/\sin(\pi/M) & M \text{ even},\\ 1/\bigl(2\sin(\pi/(2M))\bigr) & M \text{ odd},\end{cases}
$$

that is, $s_2(M) = \tan(\pi/M) + \sin(\pi/M)$ for even $M$ and $s_2(M) = \tan(\pi/M) + 2\sin(\pi/(2M))$ for odd $M$, for every $M \ge 3$. For the circle the smallest diameter is 2. This settles the problems 0/7/2 and 0/8/2, which had no literature record, and agrees with the recorded proven values for the circle and $M = 3, 4, 5, 6$.

**Status.** Paper proof, for every $M \ge 3$ and for the circle: every step of Theorems 1 and 2 is proved in writing in Section 3, and no step depends on a computer. As a confirmation that the proof does not need, two independently written checkers verify in exact arithmetic, for $M = 3, \dots, 24$ and for the circle, the packing of Theorem 2, the closed form of $s_2(M)$ and the chord maximum of Lemma 4 (one checker also has z3 decide each of its exact facts; Section 6). For $M \ge 25$ the result rests on the written proof alone. Not yet reviewed by a human mathematician.

## Contents

1. [Conventions](#1-conventions)
2. [Results](#2-results)
3. [Proofs](#3-proofs)
4. [Values and the records](#4-values-and-the-records)
5. [Statements for formalization](#5-statements-for-formalization)
6. [How to check](#6-how-to-check)
7. [References](#7-references)
8. [Changelog](#8-changelog)

## 1. Conventions

PolyPack's conventions: a disk has diameter 1 (radius $1/2$); a container is a closed regular $M$-gon of side $s$ ($M \ge 3$) or a closed disc of diameter $D$ (the problem $0/0/P$); the score is $s$ or $D$. A *packing* is a set of disks with pairwise disjoint interiors, each contained in the container.

$B(c, \rho)$ is the closed disc of centre $c$ and radius $\rho$, $\lvert\cdot\rvert$ the Euclidean norm, $x \cdot y$ the inner product. For a compact convex set $K \subset \mathbb R^2$, its *inner parallel body at distance $1/2$* is

$$
K_{-1/2} = \lbrace c \in \mathbb R^2 : B(c, 1/2) \subseteq K \rbrace .
$$

The regular $M$-gon $K_s$ of side $s$ is placed with centre $O = 0$ and horizontal bottom edge (the site's frame): its vertex $j$ lies at angle $\theta_j = -\pi/2 + \pi/M + 2\pi j/M$, its circumradius is $s/(2\sin(\pi/M))$ and its inradius $r_s = s/(2\tan(\pi/M))$. With the outward unit normals $n_w$ at angle $-\pi/2 + 2\pi w/M$ ($w = 0, \dots, M-1$),

$$
K_s = \lbrace x : x \cdot n_w \le r_s \text{ for } w = 0, \dots, M-1 \rbrace .
$$

## 2. Results

**Theorem 1 (any convex container).** Let $K \subset \mathbb R^2$ be compact and convex. Two disks of diameter 1 with disjoint interiors fit in $K$ if and only if $K_{-1/2}$ is nonempty and $\operatorname{diam} K_{-1/2} \ge 1$.

**Theorem 2 (regular polygons and the circle).** Let $M \ge 3$. Two disks of diameter 1 fit in the regular $M$-gon of side $s$ if and only if $s \ge s_2(M)$, with $s_2(M)$ as in the abstract. An optimal packing has its centres at the vertices $0$ and $\lfloor M/2 \rfloor$ of the inner polygon $(K_{s_2})_{-1/2}$:

$$
c_1 = \rho_M (\cos\theta_0, \sin\theta_0), \qquad c_2 = \rho_M (\cos\theta_m, \sin\theta_m), \qquad m = \lfloor M/2\rfloor,
$$

with $\rho_M = 1/2$ for even $M$ and $\rho_M = 1/(2\cos(\pi/(2M)))$ for odd $M$. Two disks of diameter 1 fit in a closed disc of diameter $D$ if and only if $D \ge 2$ (centres $(\pm 1/2, 0)$).

![Optimal packings of two disks in the circle and in the regular 3- to 8-gon](figures/disks-two-packings.svg)

*The circle and $M = 3, \dots, 8$. Dashed: the inner parallel body; red: the segment of length 1 between the centres, a diameter of the inner body.*

## 3. Proofs

**Lemma 1 (two disks).** For $c_1, c_2 \in \mathbb R^2$, the discs $B(c_1, 1/2)$ and $B(c_2, 1/2)$ have disjoint interiors if and only if $\lvert c_1 - c_2\rvert \ge 1$.

*Proof.* If $\lvert c_1 - c_2\rvert < 1$, the midpoint $m = (c_1 + c_2)/2$ has $\lvert m - c_i\rvert < 1/2$ for both $i$, so it lies in both interiors. If $\lvert c_1 - c_2\rvert \ge 1$ and $x$ were in both open discs, then $\lvert c_1 - c_2\rvert \le \lvert c_1 - x\rvert + \lvert x - c_2\rvert < 1$. $\square$

**Lemma 2 (a disc in a half-plane).** For a unit vector $n$ and real $\rho$, $B(c, 1/2) \subseteq \lbrace x : x\cdot n \le \rho\rbrace$ if and only if $c \cdot n + 1/2 \le \rho$.

*Proof.* $\max_{x \in B(c,1/2)} x \cdot n = c\cdot n + 1/2$, attained at $x = c + n/2$. $\square$

*Proof of Theorem 1.* By definition a disk of diameter 1 with centre $c$ lies in $K$ if and only if $c \in K_{-1/2}$. By Lemma 1, a packing of two disks in $K$ is the same as two points $c_1, c_2 \in K_{-1/2}$ with $\lvert c_1 - c_2\rvert \ge 1$. The set $K_{-1/2} = \bigcap_{\lvert b\rvert \le 1/2} (K - b)$ is an intersection of compact sets, hence compact; if it is nonempty its diameter is attained by two of its points. So two such points exist if and only if $K_{-1/2} \ne \emptyset$ and $\operatorname{diam} K_{-1/2} \ge 1$. $\square$

**Lemma 3 (the inner parallel polygon).** Let $t_M = \tan(\pi/M)$. If $s > t_M$, then $(K_s)_{-1/2}$ is the regular $M$-gon with centre $O$, the same outward normals as $K_s$, inradius $r_s - 1/2$ and side $s - t_M$. If $s = t_M$ it is $\lbrace O\rbrace$, and if $s < t_M$ it is empty.

*Proof.* By Lemma 2 and the description of $K_s$ in Section 1, $(K_s)_{-1/2} = \lbrace x : x\cdot n_w \le \rho \ \forall w\rbrace$ with $\rho = r_s - 1/2$. If $\rho > 0$, this set is the image of $K_s$ under the homothety of centre $O$ and ratio $\rho/r_s$, a regular $M$-gon of inradius $\rho$ and side $2\rho\tan(\pi/M) = s - t_M$. Since $\sum_w n_w = 0$, any $x$ in the set satisfies $\sum_w x \cdot n_w = 0$ with every term at most $\rho$. If $\rho < 0$ this is impossible, so the set is empty. If $\rho = 0$ every term is $0$, so $x$ is orthogonal to all the $n_w$, which span $\mathbb R^2$; hence $x = O$. Finally $\rho = r_s - 1/2 = (s - t_M)/(2 t_M)$ has the sign of $s - t_M$. $\square$

**Lemma 4 (diameter of a regular polygon).** The regular $M$-gon of side $t \ge 0$ has diameter $t D_M$, attained by the vertices $0$ and $\lfloor M/2\rfloor$.

*Proof.* For fixed $y$, $x \mapsto \lvert x - y\rvert$ is convex, so its maximum over a convex polygon is attained at a vertex; applying this twice, the diameter of a convex polygon is the largest distance between two of its vertices. The vertices lie on the circle of radius $R = t/(2\sin(\pi/M))$, and vertices $i, j$ are at distance $2R\sin(\pi \lvert i-j\rvert/M)$. For integers $0 \le m \le M-1$, $\sin(\pi m/M)$ is largest at $m = \lfloor M/2 \rfloor$ (and $\lceil M/2\rceil$), since $\sin$ increases on $[0, \pi/2]$ and $\sin(\pi m/M) = \sin(\pi (M-m)/M)$. For even $M$ this gives $2R = t/\sin(\pi/M)$. For odd $M$ it gives $2R\sin(\pi(M-1)/(2M)) = 2R\cos(\pi/(2M)) = t\cos(\pi/(2M))/\sin(\pi/M) = t/(2\sin(\pi/(2M)))$, using $\sin(\pi/M) = 2\sin(\pi/(2M))\cos(\pi/(2M))$. $\square$

*Proof of Theorem 2.* By Theorem 1 and Lemma 3, two disks fit in $K_s$ if and only if $s \ge t_M$ and $(s - t_M) D_M \ge 1$ (Lemma 4 with $t = s - t_M$; for $s = t_M$ the diameter is $0$). Since $D_M > 0$, the second condition is $s \ge t_M + 1/D_M = s_2(M)$, and it implies the first. At $s = s_2(M)$ the inner polygon has side $1/D_M$ and circumradius $\rho_M = 1/(2 D_M \sin(\pi/M))$, which is $1/2$ for even $M$ and $\sin(\pi/(2M))/\sin(\pi/M) = 1/(2\cos(\pi/(2M)))$ for odd $M$; by Lemma 4 its vertices $0$ and $\lfloor M/2\rfloor$ are at distance 1. Its vertex $j$ lies at angle $\theta_j$, because the homothety of Lemma 3 fixes directions.

For the circle of diameter $D \ge 1$ the inner parallel body is the closed disc of diameter $D - 1$ about the centre (a disc of radius $1/2$ about $c$ lies in the disc of radius $D/2$ about $O$ if and only if $\lvert c\rvert \le (D-1)/2$), whose diameter is $D - 1$; for $D < 1$ it is empty. By Theorem 1 two disks fit if and only if $D \ge 2$. $\square$

## 4. Values and the records

| $M$ | $s_2(M)$ closed form | decimal | literature (data/records.json) |
|---:|---|---:|---|
| circle | $2$ | 2 | 2, proven |
| 3 | $1 + \sqrt3$ | 2.732050807569 | 2.732+, proven |
| 4 | $1 + \sqrt2/2$ | 1.707106781187 | 1.7071067812, proven |
| 5 | $\sqrt{5 - 2\sqrt5} + (\sqrt5 - 1)/2$ | 1.344576516755 | 1.3445+, proven |
| 6 | $1/2 + 1/\sqrt3$ | 1.077350269190 | 1.077+, proven |
| 7 | $\tan(\pi/7) + 2\sin(\pi/14)$ | 0.926616486720 | none |
| 8 | $\sqrt2 - 1 + \sqrt{2 - \sqrt2}/2$ | 0.796896994738 | none |
| 9 | $\tan(\pi/9) + 2\sin(\pi/18)$ | 0.711266589600 | none |
| 10 | $\tan(\pi/10) + \sin(\pi/10)$ | 0.633936690608 | none |
| 11 | $\tan(\pi/11) + 2\sin(\pi/22)$ | 0.578256169485 | none |
| 12 | $2 - \sqrt3 + (\sqrt6 - \sqrt2)/4$ | 0.526768237534 | none |

The decimals are rounded to 12 places from rational enclosures of width below $10^{-34}$; each rounding is certified (both ends of the enclosure round to the same decimal). Rounded to 30 places in the same way, and identical in both checkers (Section 6):

$$
s_2(7) \approx 0.926616486720157452909967482051, \qquad s_2(8) \approx 0.796896994738184820530148708240 .
$$

- [EST: data/records.json, from Friedman's Packing Center] The circle and $M = 3, 4, 5, 6$ are recorded as proven, marked "Trivial" by the source, with the values above (Friedman scales the disks to radius 1, so his sides are $2 s_2(M)$). [CALC] Checker A confirms that each recorded value is consistent with $s_2(M)$ to its printed precision.
- [CALC] The site's best scores, read on 2026-12-06 (`proofs/disks/data/site-values.json`), are $0.9266164867202009$ for $0/7/2$ and $0.7968969947382238$ for $0/8/2$; they lie above $s_2(7)$ and $s_2(8)$ by $4.3 \cdot 10^{-14}$ and $3.9\cdot 10^{-14}$, so the site's packings are optimal up to rounding. For every $M = 7, \dots, 24$ the site's best score for $0/M/2$ lies above $s_2(M)$, by between $1.4 \cdot 10^{-16}$ ($M = 22$) and $4.3 \cdot 10^{-14}$ ($M = 7$); no site packing contradicts Theorem 2. (The site lists no own score for the circle and $M = 3, \dots, 6$, whose literature values are proven.)
- [EST: Specht, Packomania] Packomania lists 2 circles in the regular heptagon and octagon with radii $0.468245218314$ and $0.480216935052$ (container circumradius 1), not marked as proven; [CALC] they agree with $\sin(\pi/M)/s_2(M)$ to $10^{-12}$. For $M = 5$ its radius $0.437152698242$ agrees as well.
- Theorem 2 is elementary, and the values for $M \le 6$ are classical; for the problems $0/7/2$ and $0/8/2$ the site had no recorded proof.

## 5. Statements for formalization

The proof uses only elementary plane geometry. A Lean 4 / Mathlib formalization can follow these statements (points in `EuclideanSpace ℝ (Fin 2)`, `Metric.closedBall`, `Metric.diam`):

1. *Lemma 1.* For all $c_1, c_2$: `Disjoint (interior (closedBall c₁ (1/2))) (interior (closedBall c₂ (1/2))) ↔ 1 ≤ dist c₁ c₂`.
2. *Lemma 2.* For $\lVert n\rVert = 1$ and $\rho \in \mathbb R$: `closedBall c (1/2) ⊆ {x | ⟪x, n⟫ ≤ ρ} ↔ ⟪c, n⟫ + 1/2 ≤ ρ`.
3. *Theorem 1.* For `K` compact and convex, with `K' = {c | closedBall c (1/2) ⊆ K}`: (∃ c₁ c₂ ∈ K', 1 ≤ dist c₁ c₂) ↔ (K'.Nonempty ∧ 1 ≤ Metric.diam K'). Hypotheses: `IsCompact K`, `Convex ℝ K` (convexity is not needed for this equivalence; compactness of `K'` is).
4. *Lemma 3.* For $M \ge 3$, $s > 0$, $n_w$ the unit vectors at angle $-\pi/2 + 2\pi w/M$ and $r = s/(2\tan(\pi/M))$: $\lbrace x \mid \forall w, \langle x, n_w\rangle \le r\rbrace' = \lbrace x \mid \forall w, \langle x, n_w\rangle \le r - 1/2\rbrace$, and the sum $\sum_w n_w = 0$.
5. *Lemma 4.* `Metric.diam (convexHull ℝ V) = Metric.diam V` for finite `V` (in Mathlib as `convexHull_diam`), and for the vertex set $V$ of a regular $M$-gon of circumradius $R$: `Metric.diam V = 2 R sin(π ⌊M/2⌋ / M)`.
6. *Theorem 2*, combining 1-5, with the closed forms of $D_M$.

## 6. How to check

From the repository root:

```sh
python3 proofs/disks/python/check_two.py
npx tsx proofs/disks/ts/check-two.ts
python3 proofs/disks/python/z3_check.py
```

- `proofs/disks/python/check_two.py` (checker A; Python standard library, `fractions`): for $M = 3, \dots, 24$ it works in the cyclotomic field $\mathbb Q(\zeta_{4M})$ and checks exactly that every chord of the unit-side $M$-gon is at most $D_M$ (Lemma 4), that $s_2(M)$ equals the closed form of the abstract, that the container of side $s_2(M)$ has the normals of Section 1, and that the packing of Theorem 2 is valid: the centres are at distance exactly 1 and each disk satisfies $c \cdot n_w + 1/2 \le r$ for every wall (equality checked exactly, strict inequalities by rational interval enclosures). It checks the circle with fractions, prints $s_2(M)$ rounded to 30 places (certified: both ends of the enclosure must round alike) and compares it with `data/records.json`, with the site's scores (`proofs/disks/data/site-values.json`) and with Packomania's radii (`proofs/disks/data/literature.json`), and checks the table of Section 4.
- `proofs/disks/ts/check-two.ts` (checker B; TypeScript with BigInt, written separately): for $M = 3, \dots, 24$ it expresses every quantity as a polynomial in $g = 2\cos(2\pi/4M)$, reduces the packing conditions to polynomial conditions on $g$ (derived in the file's header), decides each one exactly in $\mathbb Q(g)$, and again with z3 on the same expression written as an unreduced term in $g$, so that z3 has to use the minimal polynomial of $g$ itself (files `proofs/disks/z3/two-M<M>.smt2`, 616 queries, every answer `unsat`); it also checks Lemma 4's chord inequality with intervals, checks the circle's packing with BigInt rationals, and prints $s_2(M)$ rounded to 30 places in the same certified way. Its 30-place values coincide with checker A's for every $M = 3, \dots, 24$.
- `proofs/disks/python/z3_check.py` re-runs every z3 file, requires one `unsat` per query, and also runs each file's preamble (the minimal polynomial of $g$, its isolating interval and the definitions) alone, which must be `sat`, so that the `unsat` answers do not come from contradictory assumptions.

The written proofs do not depend on the checkers.

## 7. References

- [Fr] E. Friedman, *Erich's Packing Center*: Circles in Triangles, Squares, Pentagons, Hexagons, https://erich-friedman.github.io/packing/ (read 2026-12-05).
- [Sp] E. Specht, *Packomania*: equal circles in a regular pentagon, heptagon and octagon, http://www.packomania.com/ (read 2026-12-05).

## 8. Changelog

- **2026-12-06.** First version.
- **2026-12-06 (revision).** Status stated as a paper proof for every $M$, with the range of the machine confirmation made explicit. Checker A's 30-place decimals are now rounded (they were truncated, so the 30th digit was one too small for $M = 3, 4, 6, 7, 10, 14, 16, 18, 20$; for example $s_2(7)$ ends in $\ldots 482051$, not $\ldots 482050$); the 12-place table was already correct. Checker B extended from $M \le 12$ to $M \le 24$ and the circle; z3 preambles checked for consistency; site scores compared for every $M \le 24$.

Not yet reviewed by a human mathematician.
