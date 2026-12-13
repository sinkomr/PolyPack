# Packings that meet the inscribed-disk bound

**Abstract.** Let $s(N,M,P)$ be the smallest side of a regular $M$-gon that holds $P$ regular $N$-gons of side 1 with disjoint interiors ($N = 0$: disks of diameter 1). A side-1 $N$-gon contains a disk of diameter $\cot(\pi/N)$, so $s(N,M,P) \ge \cot(\pi/N)\,D(M,P)$, where $D(M,P) = s(0,M,P)$ is the disk value. We prove that the smallest squares holding two and five regular octagons of side 1 have sides

$$
s(8,4,2) = 2 + \tfrac{3}{2}\sqrt2 = 4.1213203435\ldots, \qquad s(8,4,5) = 3 + 2\sqrt2 = 5.8284271247\ldots
$$

(Theorems 1 and 2). These are the best known values of Friedman's Packing Center, found by J. Viquerat in May 2026; no proof of their optimality was found in the literature. The same argument gives $s(N,4,2)$ and $s(N,4,5)$ for every $N$ divisible by 8 (Theorem 3). A general face-on construction (Lemma 6) then settles further families: one piece in an $M$-gon when $M \mid N$ (Theorem 4), tilings (Theorem 5), and $N$-gons on the optimal disk packings of triangular, centred hexagonal and square numbers and of a few small cases (Theorem 6, whose lower bounds are proved here except for Oler's inequality, which is cited, and two cited disk values, which make two of its lines conditional). A rigorous scan of every flat problem of PolyPack's literature records and of every best entry on the live site (4.9 million problems) finds where the site's lower bound already meets the best known value (Section 9). Of the 1,009 problems found, Theorems 1–6 settle 910; 31 more are settled up to two cited theorems on disk packings that were not checked here, 8 up to an unproved literature claim, and 60 remain open. Section 10 lists the optima of the [circle-container page](circle-container-floor.md) that `data/records.json` does not record as proven.

**Status.** Theorems 1 and 2: proved here in full (written proof; the packings and the arithmetic of the bound are checked exactly by two independent programs, Section 11). Theorems 3, 4, 5 and Theorem 6 except the two lines named next: written proofs, complete on this page; Theorem 6 (b) and (c) cite Oler's inequality, whose statement and an elementary proof of a generalization were read in [FG69]. Theorem 6 (a) for $k = 4$ and (d) for $T_4 - 1$: conditional on the cited values $D(4,16) = 4$ [We83] and $D(3,9) = 3 + \sqrt3$ [Me93], which were not consulted. For Theorems 3 and 6 every disk configuration is checked exactly by two programs; every polygon packing with $N \in \lbrace 6, 8, 12\rbrace$ (all its vertices in $\mathbb Q(\sqrt2)$ or $\mathbb Q(\sqrt3)$) is checked exactly by one program, and those of `sq_2`, `sq_5`, the grids, $T_2$–$T_8$, $H_1$–$H_4$, `tri_4`, `hex_2`, `hex_3` and $T_k - 1$ also by a second, independent one (Section 7); the packings with other $N$ rest on the written proof of Lemma 6, with a floating-point cross-check by the site's own code. Reviewed once independently: no error found, and the reviewer's findings are addressed (see the [changelog](#13-changelog)); Lemmas 4(f)–(i) and the line $H_1 - 1$ of Theorem 6 were added after that review. Not yet reviewed by a human mathematician.

## Contents

1. [Conventions](#1-conventions)
2. [Results](#2-results)
3. [Lemmas](#3-lemmas)
4. [Proof of Theorems 1 and 2](#4-proof-of-theorems-1-and-2)
5. [The face-on construction and Theorem 3](#5-the-face-on-construction-and-theorem-3)
6. [Proof of Theorems 4 and 5](#6-proof-of-theorems-4-and-5)
7. [Proof of Theorem 6](#7-proof-of-theorem-6)
8. [Statements for formalization](#8-statements-for-formalization)
9. [The scan](#9-the-scan)
10. [Optima of the circle-container page not recorded as proven](#10-optima-of-the-circle-container-page-not-recorded-as-proven)
11. [How to check](#11-how-to-check)
12. [Literature and references](#12-literature-and-references)
13. [Changelog](#13-changelog)

## 1. Conventions

These are PolyPack's conventions. A *piece* is a closed regular $N$-gon of side 1 ($N \ge 3$) or a closed disk of diameter 1 ($N = 0$). The *container* is a closed regular $M$-gon of side $s$ ($M \ge 3$). A *packing* is a set of $P$ pieces with pairwise disjoint interiors, each contained in the container. Pieces may be moved and turned freely. $s(N,M,P)$ is the infimum of the sides $s$ of containers that hold a packing; $D(M,P) = s(0,M,P)$. Theorems below show that the infimum is attained by exhibiting a packing.

For $n \ge 3$ let

$$
r_n = \tfrac12\cot\tfrac{\pi}{n}, \qquad R_n = \frac{1}{2\sin(\pi/n)} = r_n\sec\tfrac{\pi}{n},
$$

the inradius and circumradius of the side-1 regular $n$-gon, and $e(\varphi) = (\cos\varphi, \sin\varphi)$. Angles of directions are given in degrees.

**Poses** (PROMPT.md section 2). A piece with pose $(x, y, \theta)$ has vertices $(x,y) + R_N e(\theta + \pi/2 + 2\pi k/N)$, $k = 0, \dots, N-1$. Its outward face normals are $e(\theta + \pi/2 + \pi/N + 2\pi k/N)$, so $e(\psi)$ is an outward face normal if and only if $\theta \equiv \psi - \pi/2 - \pi/N \pmod{2\pi/N}$. The container with centre $(c_x, c_y)$, angle $\varphi$ and side $s$ has vertices $(c_x, c_y) + \frac{s}{2\sin(\pi/M)} e(\varphi - \pi/2 + \pi/M + 2\pi k/M)$; at $\varphi = 0$ its bottom edge is horizontal. We write a regular $M$-gon centred at $O$ as

$$
Q = \lbrace x : x\cdot u_j \le a,\ j = 1, \dots, M\rbrace, \qquad a = \frac{s}{2\tan(\pi/M)} = s\,r_M,
$$

with outward unit normals $u_j$ spaced $360^\circ/M$ apart and apothem $a$; at $\varphi = 0$ the normals are $-90^\circ + 360^\circ j/M$.

**Labels.** As in the house style, [EST] marks a statement taken from a cited source, [CALC] a computation reported here, [SPEC] a conjecture. The proofs use [EST] statements only where they cite a theorem; each such use is named.

## 2. Results

**Theorem 1.** $s(8,4,2) = 2 + \frac32\sqrt2$.

**Theorem 2.** $s(8,4,5) = 3 + 2\sqrt2$.

**Theorem 3.** If $8 \mid N$, then $s(N,4,2) = \cot(\pi/N)\,(1 + \frac{\sqrt2}{2})$ and $s(N,4,5) = \cot(\pi/N)\,(1 + \sqrt2)$.

**Theorem 4 (one piece).** For $M \ge 3$, $D(M,1) = \tan(\pi/M)$. If $N, M \ge 3$ and $M \mid N$, then $s(N,M,1) = \cot(\pi/N)\tan(\pi/M)$.

**Theorem 5 (tilings).** For $k \ge 1$: $s(4,4,k^2) = k$, $s(3,3,k^2) = k$ and $s(3,6,6k^2) = k$.

**Theorem 6 (disk packings that $N$-gons can follow).** Each line gives $D(M,P)$ and the $N$ for which $s(N,M,P) = \cot(\pi/N)\,D(M,P)$ is proved here; the last column is the source of the lower bound on $D(M,P)$.

| | configuration | $M$ | $P$ | $D(M,P)$ | $N$ | lower bound on $D$ |
|---|---|---:|---|---|---|---|
| (a) | $k \times k$ grid, $k = 2, 3, 4$ | 4 | $k^2$ | $k$ | $4 \mid N$ | $k = 2$: Lemma 4(c); $k = 3$: Lemma 4(i) (Schaer's proof [Sc65]); $k = 4$: [We83], **conditional** (not consulted) |
| (b) | triangular arrangement $T_k$, $2 \le k \le 31$ | 3 | $k(k+1)/2$ | $k - 1 + \sqrt3$ | $N = 0$ or $12 \mid N$ | Oler's inequality [Ol61a, FG69] |
| (c) | hexagonal arrangement $H_k$, $1 \le k \le 12$ | 6 | $3k(k+1)+1$ | $k + 1/\sqrt3$ | $N = 0$ or $12 \mid N$ | Oler's inequality |
| (d) | `tri_4`: corners and centre | 3 | 4 | $2\sqrt3$ | $3 \mid N$, $N \ge 6$ | Lemma 4(f) |
| (d) | `hex_2` | 6 | 2 | $\frac12 + \frac{1}{\sqrt3}$ | $12 \mid N$ | Lemma 4(d) |
| (d) | `hex_3` | 6 | 3 | $2/\sqrt3$ | $6 \mid N$ | Lemma 4(e) |
| (d) | $T_2$ less one disk | 3 | 2 | $1 + \sqrt3$ | $12 \mid N$ | Lemma 4(d) |
| (d) | $T_3$ less one disk | 3 | 5 | $2 + \sqrt3$ | $12 \mid N$ | Lemma 4(g) |
| (d) | $T_4$ less one disk | 3 | 9 | $3 + \sqrt3$ | $12 \mid N$ | [Me93], **conditional** (not consulted) |
| (d) | $H_1$ less one disk | 6 | 6 | $1 + \frac{1}{\sqrt3}$ | $12 \mid N$ | Lemma 4(h) |

For (b) and (c) the bound on $k$ is only the site's limit $P \le 500$; the proof holds for every $k$. For $N = 0$, line (b) is Oler's corollary [EST: Ol61b], and line (c) follows from Oler's inequality in the same way (Section 7). The $N$ listed are all $N \le 100$ for which conditions (a)–(c) of Lemma 6 hold for that configuration [CALC]; other $N$ may still meet the bound with a different configuration. The two lines marked conditional are proved here up to the cited disk value, whose source was not consulted (Section 12); the rest of their proof is complete.

**Conditional.** The hexagonal arrangement $H_2$ less one disk gives packings of $N$-gons, $12 \mid N$, at $\cot(\pi/N)(2 + 1/\sqrt3)$ for $P = 18$. They are optimal if $D(6,18) = 2 + 1/\sqrt3$, which Friedman's Packing Center lists as "Trivial" [EST]; no proof was found, so these 8 cases are not claimed. (Oler's inequality gives only $D(6,18) \ge 1.93 + 1/\sqrt3$.)

**Literature.** [EST] Friedman's Packing Center lists $s(8,4,2)$ and $s(8,4,5)$ with these closed forms as "Found by Jonathan Viquerat in May 2026", without a proof (read 2026-12-05). No other source for these values was found. Theorem 4 and Theorem 5 are folklore in the sense that the sources call such cases "Trivial"; the problems of Theorems 3–6 with $N \ge 9$ or $M \ge 9$ have no literature value in `data/records.json`. The disk values behind Lemmas 4(f)–(i) are known: [EST, per Fr] $D(3,4) = 2\sqrt3$ and $D(3,5) = 2 + \sqrt3$ are credited to Milano (1987), $D(6,6) = 1 + 1/\sqrt3$ is listed as "Trivial", and $D(4,9) = 3$ is Schaer's theorem [Sc65]. The proofs given here do not depend on those sources.

## 3. Lemmas

**Lemma T (exact values).** $\tan(\pi/8) = \sqrt2 - 1$, so $\cot(\pi/8) = 1 + \sqrt2$ and $r_8 = \frac{1+\sqrt2}{2}$, $R_8 \sin(\pi/8) = \frac12$, $R_8\cos(\pi/8) = r_8$. Also $\tan(\pi/3) = \sqrt3$, $\tan(\pi/4) = 1$, $\tan(\pi/6) = 1/\sqrt3$.

*Proof.* $\tan(x/2) = \sin x/(1 + \cos x)$ with $x = \pi/4$ gives $\frac{\sqrt2/2}{1 + \sqrt2/2} = \frac{\sqrt2}{2 + \sqrt2} = \sqrt2 - 1$, and $1/(\sqrt2 - 1) = \sqrt2 + 1$. The identities for $R_8$ are the definitions of $R_n$ and $r_n$. The others are standard. $\square$

**Lemma 1 (incircle).** A regular $N$-gon of side 1 with centre $p$ contains the closed disk $B(p, r_N)$.

*Proof.* The polygon is $\bigcap_k \lbrace x : (x - p)\cdot n_k \le r_N\rbrace$ over its outward unit face normals $n_k$, each face lying on the line at distance $r_N$ (the apothem) from $p$. For $|x - p| \le r_N$, $(x - p)\cdot n_k \le |x - p| \le r_N$. $\square$

**Lemma 2 (the inscribed-disk bound).** For $N \ge 3$, $M \ge 3$, $P \ge 1$: $s(N,M,P) \ge \cot(\pi/N)\,D(M,P)$.

*Proof.* Let $K_1, \dots, K_P$ be a packing in a container $Q$ of side $s$, with centres $p_i$. By Lemma 1 the disks $B_i = B(p_i, r_N) \subseteq K_i$; their interiors lie in the interiors of the $K_i$, so they are pairwise disjoint, and $B_i \subseteq Q$. Scaling by $1/(2r_N)$ about any point gives $P$ disks of diameter 1 with disjoint interiors in a regular $M$-gon of side $s/(2r_N)$. Hence $s/(2r_N) \ge D(M,P)$, and $2r_N = \cot(\pi/N)$. $\square$

**Lemma 3 (centres).** Let $Q = \lbrace x : x\cdot u_j \le a\rbrace$ be a regular $M$-gon centred at $O$ with apothem $a$, and $\rho \ge 0$.

1. $B(c, \rho) \subseteq Q$ if and only if $c\cdot u_j \le a - \rho$ for all $j$.
2. If such a $c$ exists, then $a \ge \rho$.
3. Two closed disks of radius $\rho$ with centres $c, c'$ have disjoint interiors if and only if $|c - c'| \ge 2\rho$.

Consequently $P$ disks of diameter 1 pack in $Q$ if and only if their centres lie in the concentric regular $M$-gon $Q'$ with the same normals and apothem $a - \frac12$, at mutual distances at least 1. The side of $Q'$ is $s - \tan(\pi/M)$, so $D(M,P) = \tan(\pi/M) + t(M,P)$, where $t(M,P)$ is the smallest side of a regular $M$-gon containing $P$ points at mutual distances at least 1.

*Proof.* (1) $\max_{x \in B(c,\rho)} x\cdot u_j = c\cdot u_j + \rho$. (2) The normals of a regular polygon sum to $0$, so summing $c\cdot u_j \le a - \rho$ over $j$ gives $0 \le M(a - \rho)$. (3) If $|c - c'| < 2\rho$, the midpoint is at distance less than $\rho$ from both centres, so it lies in both open disks, which are the interiors. If $|c - c'| \ge 2\rho$ and $|x - c| < \rho$, then $|x - c'| \ge |c - c'| - |x - c| > \rho$. The side of $Q'$ is $2(a - \frac12)\tan(\pi/M) = s - \tan(\pi/M)$. $\square$

**Lemma 4 (points).**

- (a) Two points of a closed square of side $t$ are at distance at most $t\sqrt2$.
- (b) Among five points of a closed square of side $t$, two are at distance at most $t\sqrt2/2$. [EST: a classical pigeonhole argument; the 1961 Annual High School Mathematics Examination, problem 39, asks for this constant, $\sqrt2/2$.]
- (c) If four points of a closed square of side $t$ are at mutual distances at least 1, then $t \ge 1$.
- (d) Two points of a closed convex polygon are at distance at most the largest distance between two of its vertices: $t$ for the regular triangle of side $t$, $2t$ for the regular hexagon of side $t$.
- (e) If three points of a closed disk of radius $\alpha$ are at mutual distances at least 1, then $\alpha \ge 1/\sqrt3$. A regular hexagon of side $t$ lies in the closed disk of radius $t$ about its centre, so three such points in it need $t \ge 1/\sqrt3$.
- (f) If four points of a closed regular triangle of side $t$ are at mutual distances at least 1, then $t \ge \sqrt3$.
- (g) If five points of a closed regular triangle of side $t$ are at mutual distances at least 1, then $t \ge 2$.
- (h) If six points of a closed disk of radius $\alpha$ are at mutual distances at least 1, then $\alpha \ge 1$. So six such points in a regular hexagon of side $t$ need $t \ge 1$.
- (i) [Schaer, Sc65] If nine points of a closed square of side $t$ are at mutual distances at least 1, then $t \ge 2$.

*Proof.* (a) The coordinate differences are at most $t$ in absolute value. (b) The four closed quarter squares of side $t/2$ cover the square, so two of the five points lie in one of them, and (a) applies with $t/2$. (c) Among four points at mutual distances at least 1, two are at distance at least $\sqrt2$: if three of them are collinear, the outer two are at distance at least 2. Otherwise, if one point $p$ lies in the triangle of the other three (on its boundary or inside), the three angles at $p$ subtended by the sides of that triangle sum to $360^\circ$, so one of them, say $\angle apb$, is at least $120^\circ$; then $|a - b|^2 = |pa|^2 + |pb|^2 - 2|pa||pb|\cos\angle apb \ge 1 + 1 + 1 = 3$. Otherwise the four points are the vertices of a convex quadrilateral, whose angles sum to $360^\circ$; at a vertex $b$ with angle $\angle abc \ge 90^\circ$ between its neighbours $a, c$, $|a - c|^2 \ge |ab|^2 + |bc|^2 \ge 2$. Finally, by (a), $\sqrt2 \le t\sqrt2$. (d) For fixed $y$, $x \mapsto |x - y|$ is convex, so its maximum over the polygon is at a vertex; apply this twice. The diameter of the regular triangle is its side; that of the regular hexagon is its long diagonal $2t$. (e) If one point is the centre $O$, another point is at distance at most $\alpha$ from it, so $1 \le \alpha$. Otherwise the three points have arguments about $O$ whose three angular gaps sum to $360^\circ$, so two of the points, $p$ and $q$, are at most $120^\circ$ apart; with $x = |p|, y = |q| \in (0, \alpha]$ and $\cos\angle pOq \ge -\frac12$, $1 \le |p - q|^2 \le x^2 + y^2 + xy \le 3\alpha^2$. The vertices of the hexagon are at distance $t$ from its centre.

For (f) and (g) let the triangle have vertices $A_1, A_2, A_3$ and centre $O$, let $M_{ij}$ be the midpoint of $A_iA_j$, and write its points as $\lambda_1A_1 + \lambda_2A_2 + \lambda_3A_3$ with $\lambda_i \ge 0$, $\lambda_1 + \lambda_2 + \lambda_3 = 1$.

(f) The three closed cells $K_i = \lbrace \lambda_i \ge \lambda_j \text{ for all } j\rbrace$ cover the triangle (take $i$ with $\lambda_i$ largest). $K_1$ is the convex polygon cut out by $\lambda_2 \ge 0$, $\lambda_3 \ge 0$, $\lambda_1 \ge \lambda_2$, $\lambda_1 \ge \lambda_3$; its vertices, where two of these are equalities and the others hold, are $A_1 = (1,0,0)$, $M_{12} = (\frac12,\frac12,0)$, $M_{13} = (\frac12,0,\frac12)$ and $O = (\frac13,\frac13,\frac13)$ (the two remaining pairs give $A_3$ and $A_2$, which violate an inequality). Their distances are $|A_1O| = t/\sqrt3$, $|A_1M_{12}| = |A_1M_{13}| = |M_{12}M_{13}| = t/2$ and $|OM_{12}| = |OM_{13}| = t/(2\sqrt3)$, so by (d) two points of $K_1$ are at distance at most $t/\sqrt3$, and by symmetry the same holds for $K_2$ and $K_3$. Two of the four points lie in one cell, so $1 \le t/\sqrt3$.

(g) The four closed cells $T_i = \lbrace \lambda_i \ge \frac12\rbrace$ ($i = 1, 2, 3$) and $T_0 = \lbrace \lambda_1, \lambda_2, \lambda_3 \le \frac12\rbrace$ cover the triangle (a point in no $T_i$ with $i \ge 1$ has every $\lambda_i < \frac12$). $T_1$ is the triangle $A_1M_{12}M_{13}$, and likewise $T_2$, $T_3$; $T_0$ is the triangle $M_{12}M_{23}M_{13}$; all four are regular of side $t/2$. By (d) two points of one cell are at distance at most $t/2$. Two of the five points lie in one cell, so $1 \le t/2$.

(h) If one of the points is the centre $O$, another one is at distance at least 1 from it and at most $\alpha$, so $\alpha \ge 1$. Otherwise order the six points by their arguments about $O$: the six angular gaps between cyclically consecutive points sum to $360^\circ$, so two of the points, $p$ and $q$, make an angle $\gamma \le 60^\circ$ at $O$. With $x = |p| \ge y = |q| > 0$ (after renaming) and $\cos\gamma \ge \frac12$, $1 \le |p - q|^2 = x^2 + y^2 - 2xy\cos\gamma \le x^2 + y^2 - xy = x^2 - y(x - y) \le x^2 \le \alpha^2$. The hexagon lies in the closed disk of radius $t$ about its centre.

(i) This is Schaer's theorem [Sc65]; the proof below is his, with the estimates written out. Scale the square to $U = [0,1]^2$; the points then have mutual distances at least $1/t$. We show: *nine points of $U$ at mutual distances at least $\frac12$ are the nine points of $G = \lbrace 0, \frac12, 1\rbrace^2$.* If $t < 2$, the scaled points are at mutual distances at least $1/t > \frac12$, so they are $G$, in which two points are at distance exactly $\frac12$; this contradiction gives $t \ge 2$.

For $g \in G$ and $s > 0$ let $Q_g(s)$ be the image of $U$ under the homothety with centre $g$ and ratio $s$; for example $Q_{(0,0)}(s) = [0, s]^2$, $Q_{(1/2,0)}(s) = [\frac12 - \frac s2, \frac12 + \frac s2] \times [0, s]$ and $Q_{(1/2,1/2)}(s) = [\frac12 - \frac s2, \frac12 + \frac s2]^2$. We use one fact. **(R)** If a closed rectangle has diagonal $\frac12$ and $\sigma$ is one of its sides, then two points of the rectangle not on $\sigma$ are at distance less than $\frac12$: two points of the rectangle are at distance at most its diagonal, with equality only for two opposite corners, and every side contains one corner of each opposite pair.

*Start.* The nine squares $Q_g(\frac13)$ cover $U$ and have diameter $\frac{\sqrt2}{3} < \frac12$, so each contains at most one of the points. Every point lies in one of them, so the points can be numbered $P_g$ ($g \in G$) with $P_g \in Q_g(\frac13)$.

*Step.* Let $0 < s \le \frac13$ with $P_g \in Q_g(s)$ for all $g$. Put $h = \sqrt{\frac14 - s^2}$ and $s' = \frac12 + \frac s2 - h$. Then $h > s$ (as $\frac14 - s^2 > s^2$) and $1 - 2h \le s'$ (equivalent to $h \ge \frac12 - \frac s2$, that is to $\frac14 - s^2 \ge \frac14 - \frac s2 + \frac{s^2}{4}$, that is to $s \le \frac25$). We show $P_g \in Q_g(s')$ for all $g$; by the symmetries of $U$ it suffices to take $g = (0,0)$, $(\frac12, 0)$ and $(\frac12, \frac12)$.

- $g = (0,0)$. The rectangle $[\frac12 + \frac s2 - h, \frac12 + \frac s2] \times [0, s]$ has diagonal $\frac12$ and contains $Q_{(1/2,0)}(s)$, hence $P_{(1/2,0)}$, off its left side (as $h > s$). By (R), $P_{(0,0)}$, whose second coordinate lies in $[0, s]$, is not in the rectangle off its left side, so its first coordinate is at most $\frac12 + \frac s2 - h = s'$. Exchanging the coordinates, $P_{(0,0)} \in [0, s']^2 = Q_{(0,0)}(s')$.
- $g = (\frac12, 0)$. The rectangle $[0, h] \times [0, s]$ contains $Q_{(0,0)}(s)$ off its right side, so the first coordinate of $P_{(1/2,0)}$ (whose second coordinate lies in $[0, s]$) is at least $h$; by the reflection $x_1 \mapsto 1 - x_1$ it is at most $1 - h$. The rectangle $[\frac12 - \frac s2, \frac12 + \frac s2] \times [\frac12 + \frac s2 - h, \frac12 + \frac s2]$ contains $Q_{(1/2,1/2)}(s)$ off its bottom side, so the second coordinate of $P_{(1/2,0)}$ (whose first coordinate lies in $[\frac12 - \frac s2, \frac12 + \frac s2]$ and second in $[0, s]$) is at most $\frac12 + \frac s2 - h = s'$. As $1 - 2h \le s'$, $P_{(1/2,0)} \in Q_{(1/2,0)}(s')$.
- $g = (\frac12, \frac12)$. The rectangle $[\frac12 - \frac s2, \frac12 + \frac s2] \times [0, h]$ contains $Q_{(1/2,0)}(s)$ off its top side, so the second coordinate of $P_{(1/2,1/2)}$ (whose first coordinate lies in $[\frac12 - \frac s2, \frac12 + \frac s2]$) is at least $h$. By symmetry both coordinates lie in $[h, 1 - h]$, and $1 - 2h \le s'$ gives $P_{(1/2,1/2)} \in Q_{(1/2,1/2)}(s')$.

*Iteration.* $s'(\frac12 + \frac s2 + h) = (\frac12 + \frac s2)^2 - h^2 = \frac{s(2 + 5s)}{4}$, so $s' > 0$ and, with $h \ge \sqrt{\frac14 - \frac19} = \frac{\sqrt5}{6}$,
$$
\frac{s'}{s} = \frac{2 + 5s}{2 + 2s + 4h} \le \frac{2 + 5s}{2 + 2s + \frac23\sqrt5} \le \frac{11/3}{\frac83 + \frac23\sqrt5} = \frac{11}{8 + 2\sqrt5} < \frac{11}{12},
$$
the second inequality because $\frac{2 + 5s}{c + 2s}$ increases in $s$ when $5c > 4$. Starting from $s_0 = \frac13$, the step gives $s_{n+1} = s_n'$ with $0 < s_n \le (\frac{11}{12})^n/3$ and $P_g \in Q_g(s_n)$ for all $n$. The square $Q_g(s_n)$ contains $g$ and has diameter $s_n\sqrt2 \to 0$, so $P_g = g$. $\square$

[CALC] z3 checks the geometric steps of (a) (`lemmas/two-points.smt2`), (e) and (h) (the inequality after the pigeonhole on arguments, `lemmas/disk-angle.smt2`), (f) (the diameter of $K_1$ and the cover, `lemmas/triangle-four-points.smt2`), (g) (the diameters of the four cells and the cover, `lemmas/triangle-five-points.smt2`) and (i) ((R), $h > s$, $0 \le s' \le \frac{11}{12}s$ and $1 - 2h \le s'$, `lemmas/nine-points.smt2`); each file states its claims and z3 answers `unsat` for each negation, with satisfiable sanity blocks. The pigeonhole steps themselves are not machine-checked (z3 did not decide the four-point statement (f) as a whole within 60 seconds).

**Lemma 5 (one disk).** If a closed disk of radius $\rho$ lies in a regular $M$-gon of side $s$, then $s \ge 2\rho\tan(\pi/M)$.

*Proof.* Lemma 3(2) gives $a = s/(2\tan(\pi/M)) \ge \rho$. $\square$

**Oler's inequality** [EST; Ol61a; stated in this form in FG69, Theorem (Oler), with an elementary proof]. If $X$ is a compact convex subset of the plane with area $A(X)$ and perimeter $L(X)$, and $S \subseteq X$ is a finite set of points at mutual distances at least 1, then $|S| \le \frac{2}{\sqrt3}A(X) + \frac12 L(X) + 1$.

## 4. Proof of Theorems 1 and 2

![The packings of Theorems 1 and 2](figures/tight-bounds-octagons.svg)

*Figure 1.* The packings of Theorems 1 and 2 with their incircles (dashed). Left: two octagons, side $2 + 3\sqrt2/2$. Right: five octagons, side $3 + 2\sqrt2$.

**Lower bounds.** Let $P$ octagons pack in a square of side $s$. By Lemmas 1–3 their centres $c_i$, scaled by $1/(2r_8) = 1/(1+\sqrt2)$, are $P$ points at mutual distances at least 1 in a closed square of side $t = s/(1+\sqrt2) - 1$.

- $P = 2$: by Lemma 4(a), $1 \le t\sqrt2$, so $s \ge (1+\sqrt2)(1 + \frac{\sqrt2}{2}) = 1 + \frac{\sqrt2}{2} + \sqrt2 + 1 = 2 + \frac32\sqrt2$.
- $P = 5$: by Lemma 4(b), $1 \le t\sqrt2/2$, so $t \ge \sqrt2$ and $s \ge (1+\sqrt2)(1 + \sqrt2) = 3 + 2\sqrt2$.

**Upper bounds.** Put the square $[-s/2, s/2]^2$ (pose: centre $O$, $\varphi = 0$) and give every octagon the pose angle $\theta = \pi/8$. By Section 1 its face normals are then $e(45^\circ k)$, and the octagon with centre $c$ is

$$
K(c) = \lbrace x : |x_1 - c_1| \le r,\ |x_2 - c_2| \le r,\ |x_1 - c_1| + |x_2 - c_2| \le \sqrt2\,r \rbrace, \qquad r = r_8 = \tfrac{1+\sqrt2}{2},\ \sqrt2\,r = 1 + \tfrac{\sqrt2}{2}.
$$

- *Theorem 1*, $s = 2 + \frac32\sqrt2$: centres $\pm(h, h)$ with $h = \frac{s}{2} - r = \frac12 + \frac{\sqrt2}{4}$. *Containment:* $K(h,h) \subseteq [h - r, h + r]^2$ and $h + r = s/2$, $h - r \ge -s/2$; the other piece is symmetric. *Disjointness:* on $K(-h,-h)$, $x_1 + x_2 \le -2h + \sqrt2 r$; on $K(h,h)$, $x_1 + x_2 \ge 2h - \sqrt2 r$; and $-2h + \sqrt2 r = -1 - \frac{\sqrt2}{2} + 1 + \frac{\sqrt2}{2} = 0 = 2h - \sqrt2 r$. So the line $x_1 + x_2 = 0$ separates them; they touch along it.
- *Theorem 2*, $s = 3 + 2\sqrt2$: centres $O$ and $(\pm h, \pm h)$ with $h = \frac{s}{2} - r = 1 + \frac{\sqrt2}{2}$. *Containment:* the corner pieces as before ($h + r = s/2$); $K(O) \subseteq [-r, r]^2$ and $r < s/2$. *Corner and centre:* on $K(O)$, $x_1 + x_2 \le \sqrt2 r$; on $K(h,h)$, $x_1 + x_2 \ge 2h - \sqrt2 r = \sqrt2 r$, since $2h = 2 + \sqrt2 = 2\sqrt2 r$. The other three corners follow by the symmetries $x_1 \mapsto -x_1$, $x_2 \mapsto -x_2$. *Two corners:* $K(h, \pm h)$ lies in $x_1 \ge h - r$ and $K(-h, \pm h)$ in $x_1 \le r - h$, and $h - r = \frac12 > 0$; likewise for the pairs that differ in $x_2$, and the diagonal pairs differ in both. $\square$

**Machine checks** (Section 11). The packings are given as certificates, `proofs/tight-bounds/certificates/8-4-2.json` and `8-4-5.json`: exact coordinates in $\mathbb Q(\sqrt2)$, angles as rational multiples of $\pi$, in the site's pose conventions. Two programs check them independently.

- `check.ts` (TypeScript, BigInt rationals in $\mathbb Q(\sqrt2)$) computes the vertices from the poses by Lemma V below, checks that every vertex is in the closed square, that every pair of pieces either has centres at least $2R_8$ apart (then the open circumdisks, which contain the interiors, are disjoint) or is weakly separated by one of their edge normals (so the interiors are disjoint, by the separating-axis criterion), and that $\cot(\pi/8)\,D = s$ with $D = 1 + \frac{\sqrt2}{2}$, respectively $1 + \sqrt2$. It reports one touching pair for Theorem 1, the four centre–corner pairs for Theorem 2, and the wall contacts.
- `z3_check.py` writes SMT-LIB problems for z3 that do not use Lemma T or Lemma V. Real unknowns $C, S$ with $C^2 + S^2 = 1$, $2CS = \sqrt2/2$, $C > S > 0$ (which define $\cos 22.5^\circ, \sin 22.5^\circ$), circumradii with $2\sin(\pi/n)R = 1$, and the angle-addition formula define the vertices; z3 proves each vertex coordinate equal to an element of $\mathbb Q(\sqrt2)$ (unsat of the negation), proves $\sin(\pi/8)\,s = \cos(\pi/8)\,D$, and then shows that no vertex lies outside an edge line of the square and that no point lies strictly inside two pieces (unsat). Two further problems, the definitions alone, must be satisfiable, so that no unsat answer is vacuous.

Both checkers also reject the certificates after each of these changes: the side lowered by $10^{-9}$, a touching piece moved by $10^{-9}$ towards its neighbour, the disk value $D$ raised by $10^{-9}$, and (for `check.ts`) the container turned by $45^\circ$. The site's own scoring routine (`evaluate`, `strictVerify`) accepts the packings in floating point at the same sides, to a relative $4.4 \times 10^{-16}$.

**Lemma V (vertices).** $R_n\, e(\alpha) = (r_n + \tfrac{i}{2})\, e(\alpha - \pi/n)$ as complex numbers, for every $n \ge 3$ and angle $\alpha$: indeed $R_n e(\pi/n) = R_n\cos(\pi/n) + iR_n\sin(\pi/n) = r_n + \frac{i}{2}$. With $\theta = \pi/8$, every vertex angle $\alpha$ of an octagon has $\alpha - \pi/8$ a multiple of $45^\circ$, so the vertices lie in $\mathbb Q(\sqrt2)^2$.

## 5. The face-on construction and Theorem 3

**Lemma 6 (face-on construction).** Let $N, M \ge 3$ and let $Q = \lbrace x : x\cdot u_j \le a\rbrace$ be a regular $M$-gon of side $D$ centred at $O$. Let $c_1, \dots, c_P \in Q$ satisfy $|c_i - c_j| \ge 1$ for $i \ne j$ and $c_i\cdot u_j \le a - \frac12$ for all $i, j$ (by Lemma 3, disks of diameter 1 about the $c_i$ pack in $Q$). Let $E = \lbrace \lbrace i,j\rbrace : |c_i - c_j| = 1\rbrace$, $W_i = \lbrace j : c_i\cdot u_j = a - \frac12\rbrace$, and

$$
\Psi_i = \lbrace \arg(c_j - c_i) : \lbrace i,j\rbrace \in E\rbrace \cup \lbrace \arg u_j : j \in W_i\rbrace .
$$

Assume

- (a) for each $i$, the elements of $\Psi_i$ are congruent modulo $2\pi/N$;
- (b) $|c_i - c_j| \ge \sec(\pi/N)$ for $\lbrace i,j\rbrace \notin E$, $i \ne j$;
- (c) $c_i\cdot u_j \le a - \frac12\sec(\pi/N)$ for $j \notin W_i$.

Let $k = \cot(\pi/N) = 2r_N$. Place a side-1 regular $N$-gon $K_i$ with centre $p_i = k c_i$ and with $e(\psi_i)$ as an outward face normal for some $\psi_i \in \Psi_i$ (any orientation if $\Psi_i = \emptyset$). Then $K_1, \dots, K_P$ is a packing in $kQ$, the regular $M$-gon of side $kD$ centred at $O$.

*Proof.* The face normals of $K_i$ are spaced $2\pi/N$ apart, so by (a) every direction of $\Psi_i$ is a face normal of $K_i$. *Pairs in $E$:* let $u = c_j - c_i$, a unit vector. Then $K_i \subseteq \lbrace x : (x - p_i)\cdot u \le r_N\rbrace$ and $K_j \subseteq \lbrace x : (x - p_j)\cdot u \ge -r_N\rbrace = \lbrace x : (x - p_i)\cdot u \ge k - r_N = r_N\rbrace$, so a line separates them and their interiors are disjoint. *Other pairs:* $|p_i - p_j| \ge k\sec(\pi/N) = 2R_N$ by (b); each $K_i$ lies in the closed disk of radius $R_N$ about $p_i$ and its interior in the open disk, and the open disks are disjoint. *Containment:* $kQ = \lbrace x : x\cdot u_j \le ka\rbrace$. If $j \in W_i$, $u_j$ is a face normal of $K_i$, so for $x \in K_i$, $x\cdot u_j \le p_i\cdot u_j + r_N = k(a - \frac12) + r_N = ka$. If $j \notin W_i$, for $x \in K_i$, $x\cdot u_j \le p_i\cdot u_j + R_N \le k(a - \frac12\sec\frac{\pi}{N}) + R_N = ka$ by (c), since $k\cdot\frac12\sec\frac{\pi}{N} = r_N\sec\frac{\pi}{N} = R_N$. $\square$

**Corollary.** If the $c_i$ attain $D = D(M,P)$ and satisfy (a)–(c) for $N$, then $s(N,M,P) = \cot(\pi/N)\,D(M,P)$: Lemma 6 gives "$\le$" and Lemma 2 gives "$\ge$". By *Poses* in Section 1, the pose angle of piece $i$ is $\theta_i = \psi_i - \pi/2 - \pi/N$.

**Proof of Theorem 3.** The lower bounds are those of Section 4 with $r_8$ replaced by $r_N$: $s \ge \cot(\pi/N)(1 + \frac{\sqrt2}{2})$ and $s \ge \cot(\pi/N)(1 + \sqrt2)$ (Lemmas 2, 3, 4(a), 4(b)). For the upper bounds apply Lemma 6 to the disk configurations `sq_2` (centres $\pm(\frac{\sqrt2}{4}, \frac{\sqrt2}{4})$ in the square of side $1 + \frac{\sqrt2}{2}$) and `sq_5` (centres $O$ and $(\pm\frac{\sqrt2}{2}, \pm\frac{\sqrt2}{2})$ in the square of side $1 + \sqrt2$), which attain $D(4,2)$ and $D(4,5)$ by the lower bounds just given. All contact directions and wall normals are multiples of $45^\circ$, so (a) holds when $8 \mid N$. (b): `sq_2` has no non-touching pair; in `sq_5` the non-touching pairs are corners at distance $\sqrt2$ or $2$, and $\sec(\pi/N) \le \sec(\pi/8) < 1.09 < \sqrt2$. (c): a disk off a wall is at distance at least $\frac12 + \frac{\sqrt2}{2}$ (`sq_2`), $\frac{1+\sqrt2}{2}$ (the centre of `sq_5`) or $\frac12 + \sqrt2$ (corners of `sq_5`, far walls) from its line, all more than $\frac12\sec(\pi/8)$. $\square$

For $N = 8$ this is Theorems 1 and 2 again; there the explicit description of Section 4 avoids Lemma 6.

## 6. Proof of Theorems 4 and 5

**Theorem 4.** *Lower bound:* a piece of $N \ge 3$ sides contains a disk of radius $r_N$ (Lemma 1), a disk piece one of radius $\frac12$; Lemma 5 gives $s \ge 2r_N\tan(\pi/M) = \cot(\pi/N)\tan(\pi/M)$, respectively $s \ge \tan(\pi/M)$. *Upper bound:* a disk of diameter 1 centred in the $M$-gon of side $\tan(\pi/M)$ (apothem $\frac12$) lies in it by Lemma 3(1). If $M \mid N$, turn a side-1 $N$-gon about $O$ so that the $M$ normals $u_j$ of the container are among its $N$ face normals (they are spaced $2\pi/M$, a multiple of $2\pi/N$). The $N$-gon is the intersection of its $N$ face half-planes $\lbrace x\cdot n \le r_N\rbrace$, hence contained in the intersection of the $M$ of them with $n = u_j$, which is the regular $M$-gon of apothem $r_N$, that is of side $2r_N\tan(\pi/M)$. $\square$

*Remark (converse, not used).* If $N \ge 3$ and $M \nmid N$, the bound is not attained. At the bound $a = r_N$, and the piece's incircle $B(c, r_N)$ lies in $Q$, so $c\cdot u_j \le 0$ for all $j$ (Lemma 3(1)); as $\sum_j u_j = 0$, all are equalities, and since the $u_j$ span the plane, $c = O$. Each point $r_N u_j$ then lies on the incircle and on an edge line of $Q$. The only points of the incircle on the boundary of the piece are the feet of its face normals; any other point of the incircle is interior to the piece, and a neighbourhood of it would cross the edge line. So every $u_j$ is a face normal of the piece, and $2\pi/M$ is a multiple of $2\pi/N$.

**Theorem 5.** *Lower bound:* the pieces have disjoint interiors in the container, so the sum of their areas is at most the container's area: $k^2 \le s^2$ for squares; $k^2\frac{\sqrt3}{4} \le \frac{\sqrt3}{4}s^2$ for triangles; $6k^2\frac{\sqrt3}{4} \le \frac{3\sqrt3}{2}s^2$ for triangles in a hexagon. *Upper bound:* the $k \times k$ grid of unit squares tiles the square of side $k$; the triangle of side $k$ is tiled by $k^2$ unit triangles (the lines parallel to its sides at integer distances along them); the hexagon of side $k$ is six triangles of side $k$ about its centre. $\square$

## 7. Proof of Theorem 6

Each line of the table is the Corollary of Section 5 applied to an explicit configuration $(c_i)$ in the $M$-gon of side $D$ centred at $O$ with $\varphi = 0$, which attains $D = D(M,P)$ (its existence is the upper bound on $D$; the lower bound is cited or proved as listed). It remains to check (a)–(c) of Lemma 6 for the stated $N$.

*(a) Grids.* Centres $(\frac{1-k}{2} + i, \frac{1-k}{2} + j)$, $0 \le i, j < k$, in the square of side $k$. Contacts and wall normals are multiples of $90^\circ$: (a) holds when $4 \mid N$. Non-touching pairs are at distance at least $\sqrt2 \ge \sec(\pi/N)$ for $N \ge 4$; a disk not touching an edge line is at distance at least $\frac32 \ge \frac12\sec(\pi/N)$ from it. Lower bounds: $D(4,4) \ge 2$ by Lemmas 3 and 4(c); $D(4,9) \ge 3$ by Lemmas 3 and 4(i); $D(4,16) \ge 4$ [EST: We83, not consulted], so the case $k = 4$ is conditional on that citation.

*(b) Triangular numbers.* The inner triangle $Q'$ of Lemma 3 has side $k - 1$; the centres are the $\frac{k(k+1)}{2}$ points $A + \frac{i}{k-1}(B - A) + \frac{j}{k-1}(C - A)$, $i, j \ge 0$, $i + j \le k - 1$, where $A, B, C$ are the vertices of $Q'$: the triangular lattice of spacing 1 in $Q'$. Contact directions are multiples of $60^\circ$ and wall normals are $-90^\circ, 30^\circ, 150^\circ$: all multiples of $30^\circ$, so (a) holds when $12 \mid N$. Non-touching lattice points are at distance at least $\sqrt3 > \sec(\pi/12) \ge \sec(\pi/N)$. A lattice point not on an edge line of $Q'$ is at distance at least $\frac{\sqrt3}{2}$ from it (the lattice rows parallel to an edge are $\frac{\sqrt3}{2}$ apart), hence at distance at least $\frac12 + \frac{\sqrt3}{2} > \frac12\sec(\pi/N)$ from the container's edge line. *Lower bound:* by Lemma 3, $P = \frac{k(k+1)}{2}$ points at mutual distances at least 1 lie in a triangle $Q'$ of side $t$. Oler's inequality with $A = \frac{\sqrt3}{4}t^2$, $L = 3t$ gives $\frac{k(k+1)}{2} \le \frac{t^2}{2} + \frac{3t}{2} + 1 = \frac{(t+1)(t+2)}{2}$; as $(t+1)(t+2)$ increases for $t \ge 0$ and equals $k(k+1)$ at $t = k-1$, $t \ge k - 1$ and $D \ge k - 1 + \sqrt3$. [EST: this is Oler's corollary in Ol61b, which states the bound $\frac{(n+1)(n+2)}{2}$ for a triangle of side $n$ and its attainment by the lattice.]

*(c) Centred hexagonal numbers.* $Q'$ has side $k$; the centres are the lattice points $a\,e(0^\circ) + b\,e(60^\circ)$ with $|a|, |b|, |a+b| \le k$, $3k(k+1) + 1$ of them. The container's normals at $\varphi = 0$ are $-90^\circ + 60^\circ j$; with the contacts at multiples of $60^\circ$ everything is a multiple of $30^\circ$: $12 \mid N$. (b) and (c) of Lemma 6 as in (b) above. *Lower bound:* Oler's inequality on the hexagon $Q'$ of side $t$ ($A = \frac{3\sqrt3}{2}t^2$, $L = 6t$) gives $3k(k+1) + 1 \le 3t^2 + 3t + 1$, so $t \ge k$ and $D \ge k + \frac{1}{\sqrt3}$.

*(d) Small cases.* In the triangle of side $2\sqrt3$ (apothem 1, $Q'$ of side $\sqrt3$), `tri_4` has centres at the vertices of $Q'$ and at $O$; the corner at the bottom left has $\Psi = \lbrace -90^\circ, 30^\circ, 150^\circ\rbrace$ (two walls and the centre), the centre $\lbrace 90^\circ, 210^\circ, 330^\circ\rbrace$, and the others are rotations by $120^\circ$: (a) holds when $3 \mid N$. Corners are at distance $\sqrt3 \ge \sec(\pi/6) \ge \sec(\pi/N)$ for $N \ge 6$; the centre is at distance 1 from each edge line, and $1 \ge \frac12\sec(\pi/6)$. In the hexagon of side $\frac12 + \frac{1}{\sqrt3}$, `hex_2` has centres $(\pm\frac12, 0)$; the right one has $\Psi = \lbrace -30^\circ, 30^\circ, 180^\circ\rbrace$, differences $60^\circ, 150^\circ, 210^\circ$: $12 \mid N$; its other edge lines are at distance at least $\frac12 + \frac{\sqrt3}{4}$. In the hexagon of side $\frac{2}{\sqrt3}$ (apothem 1), `hex_3` has centres $\frac{1}{\sqrt3}e(0^\circ), \frac{1}{\sqrt3}e(120^\circ), \frac{1}{\sqrt3}e(240^\circ)$, mutually at distance 1; the first has $\Psi = \lbrace -30^\circ, 30^\circ, 150^\circ, 210^\circ\rbrace$, differences multiples of $60^\circ$: $6 \mid N$; its other edge lines are at distance at least 1. $T_k$ less one disk: removing a disk removes contacts and wall contacts and changes no other distance, so (a)–(c) still hold; $D$ is unchanged and its lower bound is the value for $P = \frac{k(k+1)}{2} - 1$ given below. $H_1$ less one disk: in the hexagon of side $1 + \frac{1}{\sqrt3}$ ($Q'$ of side 1, with vertices $e(60^\circ j)$), the centres are $O$ and $e(0^\circ), e(60^\circ), e(180^\circ), e(240^\circ), e(300^\circ)$, the arrangement $H_1$ without $e(120^\circ)$. The contacts are $O$ with each of the five and the four pairs of outer centres $60^\circ$ apart, in directions that are multiples of $60^\circ$; each outer centre is a vertex of $Q'$ and touches the two walls with normals $\pm 30^\circ$ from its direction. So every $\Psi_i$ consists of multiples of $30^\circ$: (a) holds when $12 \mid N$. Non-touching pairs are at distance $\sqrt3$ or $2$, and $\sqrt3 > \sec(\pi/12)$; $O$ is at distance $\frac{\sqrt3}{2}$ from every edge line of $Q'$, and an outer centre at distance at least $\frac{\sqrt3}{2}$ from the edge lines of $Q'$ not through it, so (c) holds as $\frac12 + \frac{\sqrt3}{2} > \frac12\sec(\pi/12)$. *Lower bounds:* $D(3,2) \ge 1 + \sqrt3$ and $D(6,2) \ge \frac12 + \frac{1}{\sqrt3}$ by Lemmas 3 and 4(d) ($Q'$ needs diameter at least 1); $D(6,3) \ge \frac{2}{\sqrt3}$ by Lemmas 3 and 4(e); $D(3,4) \ge \sqrt3 + \sqrt3 = 2\sqrt3$ by Lemmas 3 and 4(f) ($Q'$ has side $D - \sqrt3$); $D(3,5) \ge 2 + \sqrt3$ by Lemmas 3 and 4(g); $D(6,6) \ge 1 + \frac{1}{\sqrt3}$ by Lemmas 3 and 4(h) ($Q'$ has side $D - \frac{1}{\sqrt3}$); $D(3,9) \ge 3 + \sqrt3$ [EST: Me93, as reported in Fr; not consulted], so the line $T_4 - 1$ is conditional on that citation. $\square$

[CALC] `proofs/tight-bounds/families/families.py` builds every configuration of Theorem 6 and Theorem 3 in exact arithmetic ($\mathbb Q(\sqrt3)$ or $\mathbb Q(\sqrt2)$), checks containment and non-overlap, identifies every contact direction exactly as $e(\psi)$, and checks (a) exactly and (b), (c) with rigorous interval enclosures of $\cos(\pi/N)$ for every $N \le 100$. The $N$ it finds are exactly those of the table (the only undecided cases are $N = 4$ for the grids, where (b) holds with equality, and $N = 3$ for `tri_4`, where (b) fails; both are covered by Theorem 5 or by the literature). The 528 resulting polygon packings, built in floating point and scored by the site's `evaluate` and `strictVerify`, are valid at $\cot(\pi/N)D$ to a relative $4.4 \times 10^{-16}$.

[CALC] Exact checks of the packings themselves. For $N = 6$ and $N = 12$ every vertex of the polygon packings lies in $\mathbb Q(\sqrt3)$, and for $N = 8$ in $\mathbb Q(\sqrt2)$ (Lemma V of Section 4: the centres are $\cot(\pi/N)c_i$ with $\cot(\pi/6) = \sqrt3$, $\cot(\pi/8) = 1 + \sqrt2$, $\cot(\pi/12) = 2 + \sqrt3$, and the vertex directions are multiples of $30^\circ$, respectively $45^\circ$, after the shift of Lemma V). `families.py --certificates` writes these 60 packings (every configuration of Theorems 3 and 6 with such an $N$: `sq_2` and `sq_5` for $N = 8$, the grids for $N = 8, 12$, $T_2$–$T_{31}$, $H_1$–$H_{12}$, `tri_4` and `hex_3` for $N = 6, 12$, the other lines of (d) for $N = 12$, and $H_2 - 1$), together with the 55 disk configurations themselves, as exact certificates, and `check/check_family.ts` checks each with the exact checker of Theorems 1 and 2 (containment, disjoint interiors, $\cot(\pi/N)D$ equal to the side), and checks that each is rejected after the side is lowered by $10^{-9}$ and after the closest pair of pieces is brought closer by $10^{-9}$ of their distance. All 115 pass and all 230 perturbed certificates are rejected. Independently, `review/exact_packings.py` rebuilds the packings for $N = 6, 8, 12$ from their descriptions and checks them by exact polygon clipping in $\mathbb Q(\sqrt2)$ and $\mathbb Q(\sqrt3)$ (`sq_2`, `sq_5`, the grids, $T_2$–$T_8$, $H_1$–$H_4$, and the lines of (d) except $H_1 - 1$). For $N \notin \lbrace 6, 8, 12\rbrace$ the coordinates are not in a quadratic field and the packings rest on the written proof of Lemma 6.

## 8. Statements for formalization

The proofs use only the following statements; each is stated with its hypotheses so that it can be formalized in Lean 4 with Mathlib (points of $\mathbb R^2$ as `EuclideanSpace ℝ (Fin 2)`, pieces as closed convex sets, "disjoint interiors" as `Disjoint (interior K) (interior K')`).

1. **Lemma T.** `Real.tan (π/8) = √2 - 1`.
2. **Lemma 1.** For a regular $N$-gon $K$ ($N \ge 3$) of side 1 with centre $p$, written as $\bigcap_{k<N}\lbrace x : \langle x - p, n_k\rangle \le r_N\rbrace$ with unit $n_k$: `Metric.closedBall p r_N ⊆ K`.
3. **Lemma 2.** If $K_1, \dots, K_P \subseteq Q$ have pairwise disjoint interiors and $B(p_i, r) \subseteq K_i$, then the balls $B(p_i, r)$ have pairwise disjoint interiors and lie in $Q$. (Then $s/(2r) \ge D(M,P)$ by scaling, with $D$ defined as an infimum.)
4. **Lemma 3.** (1) `closedBall c ρ ⊆ {x | ∀ j, ⟪x, u j⟫ ≤ a} ↔ ∀ j, ⟪c, u j⟫ ≤ a - ρ` for unit $u_j$; (2) if $\sum_j u_j = 0$ and $\langle c, u_j\rangle \le a - \rho$ for all $j$, then $\rho \le a$; (3) `Disjoint (ball c ρ) (ball c' ρ) ↔ 2ρ ≤ dist c c'` for $\rho > 0$.
5. **Lemma 4.** (a) $x, y \in [0,t]^2 \Rightarrow |x - y| \le t\sqrt2$; (b) for $f : \mathrm{Fin}\ 5 \to [0,t]^2$ there are $i \ne j$ with $|f(i) - f(j)| \le t\sqrt2/2$; (c) for $f : \mathrm{Fin}\ 4 \to [0,t]^2$ with $|f(i) - f(j)| \ge 1$ for $i \ne j$, $t \ge 1$; (d) the distance between two points of the convex hull of a finite set is at most the largest distance between two points of the set; (e) for $f : \mathrm{Fin}\ 3 \to \overline B(0, \alpha)$ with mutual distances at least 1, $\alpha\sqrt3 \ge 1$; (f), (g) with $T_t = \mathrm{convexHull}\lbrace (0,0), (t,0), (\frac t2, \frac{\sqrt3}{2}t)\rbrace$, $t \ge 0$: for $f : \mathrm{Fin}\ 4 \to T_t$ with mutual distances at least 1, $t \ge \sqrt3$; for $f : \mathrm{Fin}\ 5 \to T_t$ with mutual distances at least 1, $t \ge 2$; (h) for $f : \mathrm{Fin}\ 6 \to \overline B(0, \alpha)$ with mutual distances at least 1, $\alpha \ge 1$; (i) for $f : \mathrm{Fin}\ 9 \to [0,t]^2$ with mutual distances at least 1, $t \ge 2$ (proved via: $f : \mathrm{Fin}\ 9 \to [0,1]^2$ with mutual distances at least $\frac12$ is a bijection onto $\lbrace 0, \frac12, 1\rbrace^2$). A regular hexagon or triangle "of side $t$" in the applications is the image of the standard one under an isometry, and Lemma 3 supplies the inner polygon $Q'$.
6. **Lemma 5.** As Lemma 3(2) with $a = s/(2\tan(\pi/M))$.
7. **Lemma 6.** *Data:* integers $N \ge 3$, $M \ge 3$, $P \ge 1$; a real $a > 0$ and unit vectors $u_0, \dots, u_{M-1}$ with $u_j = e(\beta + 2\pi j/M)$ for some $\beta$; $Q = \lbrace x : \forall j,\ \langle x, u_j\rangle \le a\rbrace$; points $c : \mathrm{Fin}\ P \to \mathbb R^2$; reals $\psi : \mathrm{Fin}\ P \to \mathbb R$. *Definitions:* $E = \lbrace (i, j) : i \ne j,\ |c_i - c_j| = 1\rbrace$; $W_i = \lbrace j : \langle c_i, u_j\rangle = a - \frac12\rbrace$; $k = \cot(\pi/N)$; $K_i = \lbrace x : \forall m : \mathrm{Fin}\ N,\ \langle x - k c_i,\ e(\psi_i + 2\pi m/N)\rangle \le k/2\rbrace$ (the regular $N$-gon of side 1 with centre $kc_i$ and a face normal $e(\psi_i)$). *Hypotheses:* (H1) $|c_i - c_j| \ge 1$ for $i \ne j$; (H2) $\langle c_i, u_j\rangle \le a - \frac12$ for all $i, j$; (Ha) for every $(i, j) \in E$ there is $m \in \mathbb Z$ with $c_j - c_i = e(\psi_i + 2\pi m/N)$, and for every $j \in W_i$ there is $m \in \mathbb Z$ with $u_j = e(\psi_i + 2\pi m/N)$; (Hb) $|c_i - c_j|\cos(\pi/N) \ge 1$ for $i \ne j$, $(i, j) \notin E$; (Hc) $\langle c_i, u_j\rangle \le a - \frac{1}{2\cos(\pi/N)}$ for $j \notin W_i$. *Conclusion:* $K_i \subseteq \lbrace x : \forall j,\ \langle x, u_j\rangle \le ka\rbrace$ for all $i$, and `Disjoint (interior (K i)) (interior (K j))` for $i \ne j$. (Hypothesis (a) of Section 5, "the elements of $\Psi_i$ are congruent modulo $2\pi/N$", is (Ha) with $\psi_i$ any element of $\Psi_i$.) The proof uses $K_i \subseteq \overline B(kc_i, R_N)$ and `interior (K i) ⊆ ball (k c_i) R_N`, with $R_N = \frac{k}{2\cos(\pi/N)}$.
8. **Cited.** Oler's inequality (FG69, Theorem (Oler)), for Theorem 6 (b), (c); $D(4,16) = 4$ [We83], for Theorem 6(a) with $k = 4$; $D(3,9) = 3 + \sqrt3$ [Me93], for the line $T_4 - 1$. These would be axioms of a formalization until formalized themselves; the last two were not consulted (Section 12).

## 9. The scan

**Question.** For which flat problems does the site's lower bound `flatLowerBound` (`packages/geometry/src/flat-bounds.ts`; [RECORDS.md](../RECORDS.md#lower-bounds-of-the-flat-problems)) already equal the best known value? Each such problem is a candidate theorem: only a packing at the bound and a rigorous bound are missing. And does any best known value lie below the bound, which would be an error?

**Method** [CALC] (`proofs/tight-bounds/scan/`). Each of the five rules (area, proven, Groemer–Oler, inscribed disk, fewer pieces) is enclosed in an interval with rational endpoints: constants depending on $N$ or $M$ ($\pi$ by Machin's formula, $\sin$, $\cos$ and $\tan$ of $\pi/n$ by alternating Taylor series with their remainder bounds) in fixed point with 320 bits, rounded outward; the per-problem arithmetic in IEEE doubles widened by one unit in the last place after each operation, which encloses the exact result because IEEE 754 rounds $+, -, \times, \div$ and $\sqrt{}$ correctly.

*Precision of the literature.* The rules "proven", "inscribed disk" and "fewer pieces" use published values that the sources truncated (Friedman: "4.82842+") or rounded (Packomania). The implemented rule lowers each by half a unit of its last digit, which keeps it a valid lower bound but hides equalities: for example the proven value of two disks in a hexagon is printed `1.077+`, its exact value is $\frac12 + \frac{1}{\sqrt3} = 1.07735\ldots$, and the implemented bound for 12-gons is $7.9 \times 10^{-4}$ (relative) below the true one. The scan replaces each printed value by the interval of exact values it allows: an integer, or a decimal of at most 4 places without "+", is exact (Friedman prints exact rationals this way, "s = 13/2 = 6.5"); a value with "+" by $[v, v + 10^{1-p}]$; any other decimal by $[v - 10^{1-p}, v + 10^{1-p}]$, with $p$ the printed precision. (Ten units, not one: a value converted from the source's units by a factor 2 keeps the source's precision but doubles its uncertainty. For instance Friedman's radius `.577+` for one triangle in a circle is stored as the diameter `1.154+`, precision 3, whose exact value $2/\sqrt3 = 1.1547\ldots$ could have been anywhere in $[1.154, 1.156)$. Ten units is a safe margin; a wider interval can only add candidates, and a value near the bound is flagged as a candidate even when it cannot be shown to lie below it.) For the 39 proven disk values that enter the inscribed-disk rule (disks in triangles, squares, pentagons and hexagons) the closed forms printed in the records' citations replace these intervals, after a check that each closed form lies in its printed interval (`scan/exact_values.py`). The result for each problem is an interval $[B_{lo}, B_{hi}]$; $B_{lo}$ is a rigorous lower bound, and the exact value of the largest rule lies in it.

A best known value is a *candidate* if it agrees with some point of $[B_{lo}, B_{hi}]$ to a relative $10^{-9}$, and *below the bound* if it is certainly smaller than $B_{lo}$. A literature value is itself the interval its display allows; a site score is the stored double, an exact rational.

**Data.** `data/records.json` (generated 2026-10-25): all 2,818 flat records with status `best_known`, and, for errors, all 3,134 records of any status against the bound computed without their own entry. The live site: `GET /api/records?N=..&M=..` for all 9,801 pairs listed by `GET /api/records/pairs`, read 2026-12-05 to 2026-12-06; the best entry of every open problem, 4,900,200 entries.

**Results** [CALC].

- *Literature:* two candidates, $8/4/2$ (`4.12132+`) and $8/4/5$ (`5.82842+`), both proved here (Theorems 1 and 2). No literature value of any status lies below the bound.
- *Site, below the bound:* 15 entries, all with $P = 1$ ($N/3/1$ for $N = 24, 27, 30, 42, 45, 60, 63, 66, 69, 72, 75, 81, 84, 93$, and $72/4/1$), each below $B_{lo}$ by $2.0 \times 10^{-16}$ to $4.6 \times 10^{-16}$ relative. Each is an instance of Theorem 4, whose optimum equals the bound; the site's floating-point score of an exactly tight packing is one or two units in the last place below it, within the site's $10^{-9}$ validity tolerance. They are rounding, not packings below the optimum. None is below the implemented `flatLowerBound`, which is lower than $B_{lo}$ by its own margins.
- *Site, candidates:* 994 entries within $10^{-9}$ of the bound. Only 855 of them are also within $10^{-9}$ of the implemented `flatLowerBound` (a floating-point cross-check with the site's own code); the other 139 are hidden by truncated published values, as above.

The 1,009 flagged site problems, by what settles them (`results/coverage.csv`; each row also gives the exact value, the source of the lower bound and what that source is, the record's status and the site's best entry):

| family | problems | status |
|---|---:|---|
| Theorems 1–3: $N/4/2$ and $N/4/5$, $8 \mid N$ | 24 | proved here |
| Theorem 4: one piece, $M \mid N$ ($N \ge 3$), and one disk | 406 | proved here |
| Theorem 5: $4/4/k^2$ for $k = 19, \dots, 22$; $3/6/6k^2$ for $k = 3, \dots, 9$ | 11 | proved here |
| Theorem 6(a): grids $k = 2, 3$, $4 \mid N$, $N \ge 12$ | 46 | proved here ($k = 3$: Schaer's proof, Lemma 4(i)) |
| Theorem 6(a): grid $k = 4$, $4 \mid N$, $N \ge 12$ | 23 | **conditional** on $D(4,16) = 4$ [We83], not consulted |
| Theorem 6(b): $T_k$ in a triangle, $N = 0$ or $12 \mid N$ | 241 | proved here, citing Oler's inequality |
| Theorem 6(c): $H_k$ in a hexagon, $N = 0$ or $12 \mid N$ | 104 | proved here, citing Oler's inequality |
| Theorem 6(d): `tri_4`, `hex_2`, `hex_3`, $T_2 - 1$, $T_3 - 1$, $H_1 - 1$ | 78 | proved here |
| Theorem 6(d): $T_4 - 1$, $12 \mid N$ | 8 | **conditional** on $D(3,9) = 3 + \sqrt3$ [Me93], not consulted |
| Conditional: $N/6/18$, $12 \mid N$ | 8 | packing at the bound; lower bound only "Trivial" in Fr |
| Open: $N/3/7$, $N/3/12$ ($12 \mid N$); $N/4/3$ ($N = 24, 48, 72, 96$); $N/4/7$ ($12 \mid N$); $N/4/8$ ($N = 48, 72, 96$); $N/5/2$, $N/5/5$ ($20 \mid N$); $N/5/6$ ($5 \mid N$, $N \ge 10$) | 60 | not proved here |

In all, 910 are proved here (345 of them citing Oler's inequality), 31 are proved up to a cited disk value that was not consulted, 8 rest on an unproved literature claim, and 60 are open. `coverage.py` is a cross-reference: it lists the instances of the theorems and compares them with the records and the site, and carries no step of a proof.

The 60 open problems have the same shape: the disk value is proved in the literature [EST, per Fr: $D(3,7)$, $D(3,12)$ Melissen; $D(4,3)$ trivial; $D(4,7)$ Schaer; $D(4,8)$ Schaer and Meir; $D(5,2)$, $D(5,5)$, $D(5,6)$ "Trivial"], the site's packings meet the bound, and Lemma 6 would settle them once the optimal disk configuration's contacts are verified exactly; their contact directions involve multiples of $15^\circ$ or $18^\circ$, outside the fields used by the checkers here. [SPEC] They are very likely all true.

Theorems 3–6 also give exact values for problems that the scan did not flag because the site's best entry is not yet optimal: in 27 problems ($N/3/T_k$ and $N/6/H_k$ with $N \in \lbrace 24, 36, 48, 72, 84\rbrace$) the site's best is above the proven optimum, by up to 32% (`results/coverage.csv`, rows with a positive `site_rel` above $10^{-9}$). No site entry lies below a value proved here by more than $10^{-9}$, and every literature value of a problem settled here agrees with it to its printed precision (77 problems).

## 10. Optima of the circle-container page not recorded as proven

[The circle-container page](circle-container-floor.md) proves $2\rho(N,P) = \sqrt{\rho_0(P)^2\cot^2(\pi/N) + 1}$ for (i) $P = 1$ and every $N \ge 3$ (its Section 3, edge cases), (ii) the 148 pairs of its Theorem 2, and (iii) the 30 pairs of its Theorem 3. Against `data/records.json` [CALC] (`results/circle-floor-status.csv`):

- (ii): 7 of the 148 are recorded as `proven` ($4/0/2$, $6/0/2$, $8/0/2$, $8/0/4$, $3/0/6$, $6/0/6$, $6/0/7$); **the other 141 have no record**.
- (iii): **all 30 have no record**.
- (i): 5 are recorded as `proven` ($N = 3, 4, 5, 6, 8$); **the 93 others with $N \le 100$ ($N = 7$ and $9 \le N \le 100$) have no record**.

So 264 proved optima are not recorded, among them $7/0/1$ (score $2R_7 = 1/\sin(\pi/7) = 2.3047648\ldots$). By contrast $7/0/2$ and $7/0/3$ are *not* settled by that page: its Theorem 3 shows that the bound is not attained there ($q_2 = 2$ and $q_3 = 12$ do not divide 7). On the live site, every one of the 264 has an open best entry equal to the proven value within a relative $10^{-9}$; none lies below it.

## 11. How to check

From the repository root (Node with `tsx` from the repository's `node_modules`, the `z3` command-line solver, Python 3 standard library). `proofs/tight-bounds/README.md` lists the same commands with the time each takes.

```sh
npx tsx proofs/tight-bounds/check/check.ts proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json
npx tsx proofs/tight-bounds/check/selftest.ts proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json
python3 proofs/tight-bounds/check/z3_check.py proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json
python3 proofs/tight-bounds/check/z3_check.py --selftest proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json
for f in proofs/tight-bounds/lemmas/*.smt2; do z3 "$f"; done
npx tsx proofs/tight-bounds/check/site_eval.ts proofs/tight-bounds/certificates/8-4-2.json proofs/tight-bounds/certificates/8-4-5.json
python3 proofs/tight-bounds/scan/rigorous.py
T="${TMPDIR:-/tmp}"
python3 proofs/tight-bounds/families/families.py --check-instances proofs/tight-bounds/results/family-instances.json --certificates "$T/family-certificates.json" --poses "$T/family-poses.json"
npx tsx proofs/tight-bounds/check/check_family.ts "$T/family-certificates.json"
python3 proofs/tight-bounds/review/exact_packings.py
npx tsx proofs/tight-bounds/families/site_check.ts "$T/family-poses.json"
```

The `families.py` line writes only to the temporary directory; it compares its list of instances with the committed `results/family-instances.json` and fails if they differ. (`--instances FILE` writes the list, which regenerates that file.)

What each establishes:

- `check.ts`: for each certificate, exactly in $\mathbb Q(\sqrt2)$, that the poses form a packing in the container of the stated side (the upper bounds of Theorems 1 and 2), and that $\cot(\pi/8)D$ equals the side (the arithmetic of the lower bound, with Lemma T). `selftest.ts`: that it rejects the perturbed certificates of Section 4.
- `z3_check.py`: the same two facts by the independent method of Section 4; `--selftest` its rejection of the perturbed certificates.
- `lemmas/*.smt2`: the geometric steps of Lemma 4 listed at the end of Section 3 (`two-points.smt2`: (a) for $t = 1$; `disk-angle.smt2`: (e), (h); `triangle-four-points.smt2`: (f); `triangle-five-points.smt2`: (g); `nine-points.smt2`: (i)). Expected answers: `unsat` for every negated claim, `sat` for the sanity blocks, as each file's header says.
- `families.py`: Section 7's computation, for Theorems 3 and 6 (exact, with rigorous intervals for $\cos(\pi/N)$); with `--certificates` it also writes the exact certificates of the 55 disk configurations and of the 60 polygon packings with $N \in \lbrace 6, 8, 12\rbrace$. `check_family.ts`: checks those 115 certificates exactly with `check.ts`, with two negative tests each (Section 7). `review/exact_packings.py`: an independently written exact check of the certificates of Theorems 1 and 2 and of the packings for $N = 6, 8, 12$ by polygon clipping (Section 7).
- `site_eval.ts`, `site_check.ts`: floating-point cross-checks with the site's own scoring code; they carry no claim.
- `rigorous.py`: self-test of the interval enclosures used by the scan and by `families.py` ($\pi$, $\sin$, $\cos$ at $\pi/n$; $\cot(\pi/8) = 1 + \sqrt2$ enclosed).

Theorems 4 and 5 and the lower bounds of Theorems 1–6 are written proofs; no command is needed for them beyond the checks of Lemma 4 above.

The scan of Section 9 and the tables of Sections 9 and 10 are cross-references, not steps of a proof. They read the live site (about 45 minutes of read-only requests; the download is not committed, so they cannot be re-run from the repository alone) and are re-run by

```sh
T="${TMPDIR:-/tmp}"
python3 -I proofs/tight-bounds/scan/fetch_site.py "$T/site-best.jsonl"
python3 proofs/tight-bounds/scan/scan_bounds.py --out proofs/tight-bounds/results "$T/site-best.jsonl" > "$T/scan-report.json"
python3 proofs/tight-bounds/scan/coverage.py "$T/scan-report.json" "$T/site-best.jsonl" > proofs/tight-bounds/results/coverage.csv
python3 proofs/tight-bounds/scan/circle_floor_status.py "$T/site-best.jsonl" > proofs/tight-bounds/results/circle-floor-status.csv
```

These regenerate the files in `proofs/tight-bounds/results/`. A later run reads the site as it is then, so its counts may differ; the committed files are those of the download of 2026-12-05/06 (`coverage.csv` regenerated from that same download on 2026-12-06 after the changes listed in the changelog). `python3 proofs/tight-bounds/figures.py` redraws Figure 1.

## 12. Literature and references

Searched (2026-12-05): Friedman's Packing Center pages "Octagons in Squares" and "Circles in Squares", Crossref, zbMATH, general web search. No proof of $s(8,4,2)$ or $s(8,4,5)$ was found; Friedman lists both as found by J. Viquerat in May 2026. For five points in a square, Schaer and Meir [SM65, p. 22] state that the best-location problems "for 2, 3, 4 or 5 points in the unit square are easily solved" and give no proof; the pigeonhole proof of Lemma 4(b) is the standard one, and the constant $\sqrt2/2$ is the answer to problem 39 of the 1961 Annual High School Mathematics Examination [AHSME61]. Lemma 4(b) is proved in full above and does not depend on these sources. For the disk values used in Theorem 6: Oler's inequality is known here from the statement and the elementary proof of a generalization in [FG69] (read) and from [Ol61b] (read); Schaer's proof of $D(4,9) = 3$ [Sc65] was read and is reproduced as Lemma 4(i); $D(3,4)$, $D(3,5)$ and $D(6,6)$ are proved here by short pigeonhole arguments (Lemmas 4(f)–(h)); $D(4,16) = 4$ [We83] and $D(3,9) = 3 + \sqrt3$ [Me93] were not consulted, and the two lines of Theorem 6 that use them are marked conditional.

- **[AHSME61]** Twelfth Annual High School Mathematics Examination (1961), Mathematical Association of America, problem 39: "Any five points are taken inside or on a square with side length 1. Let $a$ be the smallest possible number with the property that it is always possible to select one pair of points from these five such that the distance between them is equal to or less than $a$." Answer (B), $\sqrt2/2$. Problem text and answer read in the archive of LIVE by Po-Shen Loh, <https://live.poshenloh.com/past-contests/amc12/1961/problem/39> (2026-12-05). The contests of 1961–1965 are collected in C. T. Salkind, *The MAA Problem Book II*, New Mathematical Library 17, MAA, 1966 (not consulted).
- **[FG69]** J. H. Folkman, R. L. Graham, A packing inequality for compact convex subsets of the plane, *Canad. Math. Bull.* 12 (1969), no. 6, 745–752. doi:10.4153/CMB-1969-096-7. (Section 1 read: the statement of Oler's theorem used here, and an elementary proof of a generalization.)
- **[Fr]** E. Friedman, Erich's Packing Center, <https://erich-friedman.github.io/packing/>: pages "Octagons in Squares" and "Circles in Squares" read 2026-12-05; "Circles in Triangles", "Circles in Pentagons" and "Circles in Hexagons" through `data/records.json` (read 2026-10-07).
- **[Gr60]** H. Groemer, Über die Einlagerung von Kreisen in einen konvexen Bereich, *Math. Z.* 73 (1960), no. 3, 285–294. doi:10.1007/BF01159721. (Cited in [RECORDS.md](../RECORDS.md) for the same inequality; not consulted.)
- **[Me93]** J. B. M. Melissen, Densest packings of congruent circles in an equilateral triangle, *Amer. Math. Monthly* 100 (1993), no. 10, 916–925. doi:10.1080/00029890.1993.11990512. (Credited by Fr with $n = 7, 8, 9, 11$; not consulted.)
- **[Mi87]** R. Milano, as credited by Fr ("Proved by Milano in 1987") for 4, 5 circles in a triangle; usually cited as R. Milano, *Configurations optimales de disques dans un polygone régulier*, mémoire de licence, Université Libre de Bruxelles, 1987. Not consulted; the values $D(3,4)$ and $D(3,5)$ are proved here independently (Lemmas 4(f), 4(g)).
- **[Ol61a]** N. Oler, An inequality in the geometry of numbers, *Acta Math.* 105 (1961), 19–48. doi:10.1007/BF02559533. (Not consulted; known here through [FG69] and [Ol61b].)
- **[Ol61b]** N. Oler, A finite packing problem, *Canad. Math. Bull.* 4 (1961), no. 2, 153–155. doi:10.4153/CMB-1961-018-7. (Read in full: it derives from the inequality of [Ol61a] that an equilateral triangle of side $n$ holds at most $\frac{(n+1)(n+2)}{2}$ points at mutual distances at least 1, with equality for the lattice.)
- **[Sc65]** J. Schaer, The densest packing of 9 circles in a square, *Canad. Math. Bull.* 8 (1965), no. 3, 273–277. doi:10.4153/CMB-1965-018-9. (Read 2026-12-06 through the text layer of the publisher's scan: the covering by nine squares of side $\frac13$, the reduction by rectangles of diagonal $\frac12$ and the recursion for the side. Lemma 4(i) reconstructs the proof with every estimate written out and checked; it does not depend on the source beyond the idea.)
- **[SM65]** J. Schaer, A. Meir, On a geometric extremum problem, *Canad. Math. Bull.* 8 (1965), no. 1, 21–27. doi:10.4153/CMB-1965-004-x. (Read: pp. 21–22.)
- **[We83]** G. Wengerodt, Die dichteste Packung von 16 Kreisen in einem Quadrat, *Beiträge Algebra Geom.* 16 (1983), 173–190, as cited by Fr ("Proved by Wengerodt in 1983"). Not consulted; the bibliographic data were not found in zbMATH's first results.

DOIs above were checked against Crossref on 2026-12-05.

## 13. Changelog

- **2026-12-06.** First version.
- **2026-12-06.** Independent review: no error found in the theorems or proofs; the reviewer re-ran every check and added an exact clipping checker (`proofs/tight-bounds/review/exact_packings.py`) and a comparison with the live site (`review/site_compare.py`). Changes made in response:
  - The lines of Theorem 6 whose lower bounds rested on sources not consulted are now marked. For four of the five such disk values a proof is now given on this page: $D(3,4)$ and $D(3,5)$ by pigeonhole on three kites and four half-size triangles (Lemmas 4(f), 4(g)), and $D(4,9)$ by Schaer's argument, which was read and is reproduced with all estimates (Lemma 4(i)). $D(4,16)$ [We83] and $D(3,9)$ [Me93] remain cited and not consulted, so Theorem 6(a) for $k = 4$ and the line $T_4 - 1$ (31 problems) are marked conditional in the theorem, in the table of Section 9 and in `results/coverage.csv` (new column `lower_bound_basis`).
  - New: Lemma 4(h) (six points in a disk) proves $D(6,6) = 1 + 1/\sqrt3$, so the line $H_1 - 1$ ($N/6/6$, $12 \mid N$, 8 problems) moves from "Conditional" to Theorem 6(d); only $N/6/18$ remains conditional. Count of the flagged problems: 910 proved, 31 conditional on cited sources, 8 on an unproved literature claim, 60 open (previously 933 counted as settled, of which 93 rested on citations that had not been consulted, and 16 conditional).
  - Exact checks of the polygon packings for $N = 6, 8, 12$, whose vertices lie in $\mathbb Q(\sqrt3)$ or $\mathbb Q(\sqrt2)$: `families.py --certificates` and `check/check_family.ts` (115 certificates with negative tests), besides the reviewer's clipping checker. `check.ts` now accepts a pair of pieces whose centres are at least $2R_N$ apart without the separating-axis test (needed for the large families; Theorems 1 and 2 re-checked).
  - Lemma 6 is stated with explicit hypotheses for formalization (Section 8, item 7), as are Lemmas 4(f)–(i).
  - The documented `families.py` command no longer writes into the repository: it writes to a temporary directory and compares the instances with the committed file (`--check-instances`). The scan commands are labelled as cross-references that need the uncommitted download.
  - New z3 files for the geometric steps of Lemmas 4(e)–(i); `two-points.smt2` now names Lemma 4(a).
