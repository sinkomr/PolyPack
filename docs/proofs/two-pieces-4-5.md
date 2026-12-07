# Two squares in a regular pentagon

**Abstract.** The smallest regular pentagon that holds two unit squares with disjoint interiors has side

$$
s^\ast = (4 + \tan 36^\circ)\tan 18^\circ = 4\tan 18^\circ + \sqrt5 - 2 = 1.53574676243141500103\ldots
$$

This is the value Erich Friedman found in 2012 (two squares stacked as a domino on the base). The upper bound is that packing, checked by hand and in exact arithmetic. The lower bound is a general argument for two pieces in a regular polygon: a line separates the two pieces; each piece lies in the corner of the container at the vertex farthest from the line on its side; a two-line duality bound gives the least depth a piece reaches in that corner; the depth is concave in the piece's angle between three special orientations, so only three orientations need to be considered. What remains is an inequality in one variable, the direction of the separating line. It is proved by a machine check in exact rational arithmetic, repeated by a second checker written independently in another language.

**Status.** Theorem 1 is proved on this page, with one computer step (Lemma 7), checked by two independent exact checkers and, for the closed forms of Section 6, also by z3 (Section 11). An independent review read the written proofs of Sections 4 and 5 line by line and re-proved Lemma 7 and the packings with its own code, which does not use the certificate (Section 11); it found no mathematical error, and its minor findings are corrected (Section 13). Not yet refereed. Prior work: [BKMPP] reports that global-solver runs prove optimality for every instance with one or two pieces in its set (regular $m$-gons in regular $\ell$-gons, $3 \le \ell, m \le 7$), which includes this problem; that claim rests on the solvers' floating-point dual bounds (feasibility tolerance $10^{-8}$), and the paper describes no independent check of the bounds. This page gives an exact proof. The same method gives the pages [two pentagons in a hexagon](two-pieces-5-6.md), [two hexagons in a pentagon](two-pieces-6-5.md) and [two heptagons in a hexagon](two-pieces-7-6.md).

## Contents

1. [Conventions](#1-conventions)
2. [Result](#2-result)
3. [The upper bound: the domino](#3-the-upper-bound-the-domino)
4. [Two pieces in a regular polygon: separation and corners](#4-two-pieces-in-a-regular-polygon-separation-and-corners)
5. [Reduction to one variable](#5-reduction-to-one-variable)
6. [Squares in a corner of the pentagon](#6-squares-in-a-corner-of-the-pentagon)
7. [The inequality in one variable (Lemma 7)](#7-the-inequality-in-one-variable-lemma-7)
8. [Proof of Theorem 1](#8-proof-of-theorem-1)
9. [Remarks](#9-remarks)
10. [Statements for a formal proof](#10-statements-for-a-formal-proof)
11. [How to check](#11-how-to-check)
12. [References](#12-references)
13. [Changelog](#13-changelog)

## 1. Conventions

$e(\theta) = (\cos\theta, \sin\theta)$. Angles are in radians in formulas and in degrees where a value is quoted. For a compact set $A \subset \mathbb R^2$ and a vector $v$, $h_A(v) = \max_{x \in A} v \cdot x$ is the support function; $h_{c + A}(v) = v\cdot c + h_A(v)$.

**Pieces.** A piece is a closed regular $N$-gon of side 1 ($N \ge 3$; here $N = 4$, the unit square). Its circumradius and inradius are $R_N = 1/(2\sin(\pi/N))$ and $r_N = R_N\cos(\pi/N)$. $K_\varphi$ denotes the piece centred at the origin whose outward face normals are $e(\varphi + 2\pi k/N)$, $k = 0, \dots, N-1$; its vertices are $R_N e(\varphi + \pi/N + 2\pi k/N)$. Every piece is $c + K_\varphi$ for a centre $c$ and an orientation $\varphi$, and $K_{\varphi + 2\pi/N} = K_\varphi$. In the site's convention a pose $(x, y, \theta)$ has vertex $k$ in the direction $\theta + \pi/2 + 2\pi k/N$, so $\varphi = \theta + \pi/2 - \pi/N$.

**Container.** $C_s$ is the closed regular $M$-gon of side $s$ centred at the origin with a vertex, the *apex*, on the positive $y$-axis (here $M = 5$): its vertices are $a_k = sR_M e(\pi/2 + 2\pi k/M)$, its outward edge normals $m_j = e(\pi/2 + \pi/M + 2\pi j/M)$, and

$$
C_s = \lbrace x : m_j\cdot x \le s r_M \text{ for } j = 0, \dots, M-1 \rbrace .
$$

For odd $M$ this is the site's container with `container_phi` $= 0$ (a horizontal edge at the bottom); for even $M$ it is `container_phi` $= \pi/M$.

**Packings.** A packing of two pieces in $C_s$ is a pair of pieces contained in $C_s$ with disjoint interiors. The score is $s$. $s^\ast(N, M)$ denotes the infimum of the sides $s$ for which a packing exists; Theorem 1 shows that for $(N, M) = (4, 5)$ it is attained.

## 2. Result

**Theorem 1.** Two unit squares with disjoint interiors fit in a regular pentagon of side $s$ if and only if $s \ge s^\ast$, where

$$
s^\ast = (4 + \tan 36^\circ)\tan 18^\circ = 4\tan 18^\circ + \sqrt5 - 2 = 4\sqrt{1 - 2/\sqrt5} + \sqrt5 - 2 = \frac{2 + \tfrac12\tan 36^\circ}{\sin 36^\circ + \sin 72^\circ} = 1.53574676243141500103\ldots
$$

The forms agree. With $c = \cos 36^\circ = (1 + \sqrt5)/4$, $\tan 36^\circ\tan 18^\circ = \frac{\sin 36^\circ}{c}\cdot\frac{\sin 36^\circ}{1 + c} = \frac{1 - c}{c} = \sqrt5 - 2$ (using $\tan(x/2) = \sin x/(1 + \cos x)$), and $\tan^2 18^\circ = \frac{1 - c}{1 + c} = 1 - 2/\sqrt5$. For the last form: $\sin 36^\circ + \sin 72^\circ$ is the distance from a vertex of the pentagon of side 1 to the opposite side (Section 3), which is $r_5 + R_5 = \frac{1 + \cos 36^\circ}{2\sin 36^\circ} = \frac{1}{2\tan 18^\circ}$; so the last form equals $(2 + \frac12\tan 36^\circ)\cdot 2\tan 18^\circ$, the first. Both checkers compare the forms in exact arithmetic (Section 11).

So Theorem 1 says: *the pentagon's height must be at least $2 + \tfrac12\tan 36^\circ$*, which is the height of a $1 \times 2$ domino standing on the base with its top corners on the two upper sides.

[EST] Erich Friedman's Packing Center lists $s = 4\sqrt{1 - 2/\sqrt5} + \sqrt5 - 2 = 1.535+$, "Found by Erich Friedman in March 2012", without a claim of optimality [Fr]. PolyPack's best packing for this problem scores 1.535746762431534 (read 2026-12-05), $1.2\cdot 10^{-13}$ above $s^\ast$.

## 3. The upper bound: the domino

Place the pentagon of side $s$ with its base on the $x$-axis and its axis of symmetry on the $y$-axis. Its vertices are $(\pm s/2, 0)$, $(\pm s(\tfrac12 + \cos 72^\circ), s\sin 72^\circ)$ and $(0, H)$ with $H = s(\sin 72^\circ + \sin 36^\circ)$ (from $(s/2, 0)$ go a distance $s$ in the direction $e(72^\circ)$, then in the direction $e(144^\circ)$; the $x$-coordinate returns to 0 because $\cos 36^\circ - \cos 72^\circ = \tfrac12$). Take the squares $[-\tfrac12, \tfrac12] \times [0, 1]$ and $[-\tfrac12, \tfrac12] \times [1, 2]$; their interiors are disjoint. Each is the convex hull of its corners, so it suffices that the six points $(\pm\tfrac12, 0), (\pm\tfrac12, 1), (\pm\tfrac12, 2)$ lie in the pentagon, which is the intersection of five half-planes:

- the base: $y \ge 0$;
- the lower sides, through $(\pm s/2, 0)$ in the directions $e(72^\circ)$ and $e(108^\circ)$: $\lvert x\rvert \le s/2 + y\cot 72^\circ$, true for $\lvert x\rvert = \frac12$, $y \ge 0$ because $s > 1$;
- the upper sides, through $(0, H)$ in the directions $e(-36^\circ)$ and $e(-144^\circ)$: $y \le H - \lvert x\rvert\tan 36^\circ$. For $\lvert x\rvert = \frac12$ the binding point is $y = 2$, which needs $H \ge 2 + \frac12\tan 36^\circ$.

So the domino fits exactly when $s(\sin 36^\circ + \sin 72^\circ) \ge 2 + \frac12\tan 36^\circ$, that is $s \ge s^\ast$. At $s = s^\ast$ the two top corners lie on the upper sides, the two bottom corners on the base, and no other corner touches. $\square$

The figure shows the domino and a second packing at $s^\ast$, the one found by the construction of Section 8: the top square as before, the bottom square pushed into a lower corner. Every horizontal position of the bottom square between these two gives a packing too, so the optimal packing is not unique.

![Two packings of two unit squares in the pentagon of side s*](figures/two-pieces-4-5-packing.svg)

Both checkers verify both packings in exact arithmetic in the cyclotomic field $\mathbb Q(\zeta_{40})$, which contains every coordinate: every corner in the closed pentagon, a line separating the squares (for the domino, $y = 1$ in the frame above), and, for the domino, the contacts stated above (exactly four corners on the boundary, and the two squares sharing the face on $y = 1$). Checker 1 works in the frame of Section 1, with the pentagon as an intersection of five half-planes. Checker 2 checks the domino in the frame above, by a different test: it takes the pentagon from the five vertices listed, checks that consecutive vertices differ by $s\,e(72^\circ k)$, $k = 0, \dots, 4$ (so they are, in counterclockwise order, the vertices of the regular pentagon of side $s$), and tests each corner of the squares against each side by the sign of a cross product. The site's own floating-point geometry (`evaluate`, `strictVerify`) scores both packings at $s^\ast$ to $10^{-15}$ (a sanity check, Section 11).

## 4. Two pieces in a regular polygon: separation and corners

Lemmas 1–5 hold for every $N \ge 3$ and $M \ge 3$; they are used again on the pages for other $N$ and $M$.

**Lemma 1 (support function of a piece).** For every $\varphi, \psi$: $h_{K_\varphi}(e(\psi)) = R_N\cos d$, where $d \in [0, \pi/N]$ is the angular distance from $\psi$ to the nearest vertex direction $\varphi + \pi/N + 2\pi k/N$.

*Proof.* $h_{K_\varphi}(e(\psi)) = \max_k R_N e(\varphi + \pi/N + 2\pi k/N)\cdot e(\psi) = R_N \max_k \cos(\psi - \varphi - \pi/N - 2\pi k/N)$. The vertex directions are spaced $2\pi/N$ apart, so the nearest is within $\pi/N$, and $\cos$ decreases in the angular distance on $[0, \pi]$. $\square$

**Lemma 2 (separating line) [Ro70, Theorem 11.3].** If $A, B \subset \mathbb R^2$ are compact convex sets with non-empty interiors and $\operatorname{int} A \cap \operatorname{int} B = \emptyset$, there are a unit vector $u$ and $t \in \mathbb R$ with $u\cdot x \le t$ for $x \in A$ and $u\cdot x \ge t$ for $x \in B$.

(Theorem 11.3 of [Ro70]: two non-empty convex sets in $\mathbb R^n$ can be properly separated by a hyperplane if and only if their relative interiors are disjoint; here the relative interiors are the interiors.)

**The standard corner.** Let $n_+ = e(\pi/2 - \pi/M)$, $n_- = e(\pi/2 + \pi/M)$ and

$$
W_M = \lbrace x : n_+\cdot x \le 0,\ n_-\cdot x \le 0 \rbrace ,
$$

the closed wedge of angle $\pi - 2\pi/M$ (the interior angle of the $M$-gon) with apex $0$ and inward bisector $e(-\pi/2)$. The two edges of $C_s$ at the apex $a_0$ have outward normals $m_0 = n_-$ and $m_{M-1} = n_+$ and pass through $a_0$, so

$$
C_s \subseteq a_0 + W_M. \tag{4.1}
$$

For $\lvert\gamma\rvert \le \pi/M$ put $e_\gamma = e(-\pi/2 + \gamma)$, the *depth direction*, and

$$
\lambda_\pm(\gamma) = \frac{\sin(\pi/M \mp \gamma)}{\sin(2\pi/M)} \ge 0 .
$$

**Lemma 3 (corner bound).** Let $\lvert\gamma\rvert \le \pi/M$, $v \in \mathbb R^2$, and let $K = c + K_\varphi$ be a piece with $K \subseteq v + W_M$. Then

$$
\max_{x \in K} e_\gamma\cdot(x - v) \ \ge\ G(\gamma, \varphi) := h_{K_\varphi}(e_\gamma) + \lambda_+(\gamma)h_{K_\varphi}(n_+) + \lambda_-(\gamma)h_{K_\varphi}(n_-).
$$

*Proof.* First, $\lambda_+ n_+ + \lambda_- n_- = -e_\gamma$. Indeed, for angles $\theta_1 < \theta_2$ with $\theta_2 - \theta_1 \in (0, \pi)$ and any $\theta$, Cramer's rule in the basis $e(\theta_1), e(\theta_2)$ with $\det(e(\alpha), e(\beta)) = \sin(\beta - \alpha)$ gives $\sin(\theta_2 - \theta_1)e(\theta) = \sin(\theta_2 - \theta)e(\theta_1) + \sin(\theta - \theta_1)e(\theta_2)$; take $\theta_1 = \pi/2 - \pi/M$, $\theta_2 = \pi/2 + \pi/M$, $\theta = \pi/2 + \gamma$, and note $e(\pi/2 + \gamma) = -e_\gamma$. The coefficients are non-negative because $\pi/M \mp \gamma \in [0, 2\pi/M] \subset [0, \pi]$, and $\sin(2\pi/M) > 0$ for $M \ge 3$.

Since $K \subseteq v + W_M$, for each sign $n_\pm\cdot(x - v) \le 0$ on $K$, that is $n_\pm\cdot(c - v) + h_{K_\varphi}(n_\pm) \le 0$. Hence

$$
e_\gamma\cdot(c - v) = -\lambda_+ n_+\cdot(c - v) - \lambda_- n_-\cdot(c - v) \ge \lambda_+ h_{K_\varphi}(n_+) + \lambda_- h_{K_\varphi}(n_-),
$$

and $\max_{x \in K} e_\gamma\cdot(x - v) = e_\gamma\cdot(c - v) + h_{K_\varphi}(e_\gamma)$. $\square$

Equality holds when the piece touches both edges of the corner; then $G$ is the exact depth of the piece in the direction $e_\gamma$.

**Lemma 4 (three orientations).** Let $\lvert\gamma\rvert \le \pi/M$. Put

$$
G_e(\gamma) = G(\gamma, -\tfrac{\pi}{2} + \gamma), \quad G_+(\gamma) = G(\gamma, \tfrac{\pi}{2} - \tfrac{\pi}{M}), \quad G_-(\gamma) = G(\gamma, \tfrac{\pi}{2} + \tfrac{\pi}{M}), \quad g(\gamma) = \min(G_e, G_+, G_-)(\gamma).
$$

Then $G(\gamma, \varphi) \ge g(\gamma)$ for every $\varphi$. (The three orientations are those in which $e_\gamma$, $n_+$ or $n_-$ is an outward face normal of the piece.)

*Proof.* Fix a direction $\psi$ and let $I$ be a closed interval of orientations $\varphi$ such that $e(\psi)$ is a face normal of $K_\varphi$ for no $\varphi$ in the interior of $I$, i.e. $\psi - \varphi \notin (2\pi/N)\mathbb Z$ there. Then $\psi - \varphi$ stays in one interval $[2\pi k/N, 2\pi(k+1)/N]$ for $\varphi \in I$, whose midpoint is the vertex direction offset $\pi/N + 2\pi k/N$; by Lemma 1, $h_{K_\varphi}(e(\psi)) = R_N\cos(\psi - \varphi - \pi/N - 2\pi k/N)$ on $I$, with argument in $[-\pi/N, \pi/N]$, a function of $\varphi$ whose second derivative is $-h_{K_\varphi}(e(\psi)) < 0$. So it is concave on $I$. The function $\varphi \mapsto G(\gamma, \varphi)$ is continuous and $2\pi/N$-periodic. The finitely many orientations at which one of $e_\gamma, n_+, n_-$ is a face normal, namely $\varphi \equiv -\pi/2 + \gamma$, $\pi/2 - \pi/M$, $\pi/2 + \pi/M \pmod{2\pi/N}$, cut the circle $\mathbb R/(2\pi/N)\mathbb Z$ into closed arcs; on each arc all three terms of $G$ are concave and their coefficients $1, \lambda_+, \lambda_-$ are non-negative, so $G(\gamma, \cdot)$ is concave on the arc and attains its minimum over the arc at an end point. Every end point is one of the three orientations. $\square$

**Lemma 5 (the extreme vertices).** Let $u = e(\pi/2 + \delta)$ with $0 \le \delta \le \pi/M$. Over $C_s$, $u\cdot x$ is largest at $a_0$ and smallest at $a_\ast$, where $a_\ast = sR_M e(-\pi/2)$ if $M$ is even and $a_\ast = sR_M e(-\pi/2 + \pi/M)$ if $M$ is odd. With

$$
\gamma_2 = \delta, \qquad \gamma_1 = \begin{cases} \delta & M \text{ even}, \\ \delta - \pi/M & M \text{ odd}, \end{cases}
$$

one has $\lvert\gamma_1\rvert, \lvert\gamma_2\rvert \le \pi/M$ and $u\cdot(a_0 - a_\ast) = sR_M(\cos\gamma_2 + \cos\gamma_1)$. Moreover the rotation $\rho$ about the origin by $\omega = \pi$ ($M$ even) or $\omega = \pi - \pi/M$ ($M$ odd) maps $C_s$ onto itself, $a_\ast$ to $a_0$, and $u$ to $e(-\pi/2 + \gamma_1)$, i.e. $\rho(u) = e_{\gamma_1}$; and $-u = e_{\gamma_2}$.

*Proof.* $u\cdot a_k = sR_M\cos(2\pi k/M - \delta)$, a decreasing function of the angular distance between $2\pi k/M$ and $\delta$. For $k = 0$ the distance is $\delta \le \pi/M$; for $k \ne 0$ it is at least $2\pi/M - \delta \ge \delta$. The smallest value belongs to the $k$ for which $2\pi k/M$ is nearest to $\delta + \pi$: for even $M$, $k = M/2$, at distance $\delta$, every other $k$ being at distance at least $2\pi/M - \delta \ge \delta$; for odd $M$, $k = (M+1)/2$ with $2\pi k/M = \pi + \pi/M$, at distance $\pi/M - \delta$, every other $k$ being at distance at least $2\pi/M - (\pi/M - \delta) \ge \pi/M - \delta$. A linear function on a polygon attains its extremes at vertices. The values are $u\cdot a_0 = sR_M\cos\delta$ and $u\cdot a_\ast = -sR_M\cos\delta$ ($M$ even) or $-sR_M\cos(\pi/M - \delta)$ ($M$ odd). The angle $\omega$ is a multiple of $2\pi/M$ ($\pi = \frac M2\cdot\frac{2\pi}M$, $\pi - \frac\pi M = \frac{M-1}2\cdot\frac{2\pi}M$), so $\rho(C_s) = C_s$; $\rho$ turns the direction of $a_\ast$ ($-\pi/2$, resp. $-\pi/2 + \pi/M$) into $\pi/2$, and $u$ into $e(\pi/2 + \delta + \omega) = e(-\pi/2 + \gamma_1)$. $\square$

## 5. Reduction to one variable

**Proposition 6.** If two pieces (regular $N$-gons of side 1) with disjoint interiors lie in $C_s$, then for some $\delta \in [0, \pi/M]$, with $\gamma_1, \gamma_2$ as in Lemma 5,

$$
g(\gamma_2) + g(\gamma_1) \le s R_M(\cos\gamma_2 + \cos\gamma_1). \tag{5.1}
$$

*Proof.* Lemma 2 gives $u$, $t$ with $A \subseteq \lbrace u\cdot x \le t\rbrace$ and $B \subseteq \lbrace u\cdot x \ge t\rbrace$ for the two pieces $A, B$. The symmetries of $C_s$ (rotations about the origin by multiples of $2\pi/M$, and the reflection $x \mapsto (-x_1, x_2)$) map packings to packings, pieces to pieces, and $u$ to the image direction, so we may apply one to the whole picture. First rotate so that a vertex maximising $u\cdot x$ over $C_s$ is $a_0$; writing $u = e(\pi/2 + \delta')$, this forces $\lvert\delta'\rvert \le \pi/M$ (modulo $2\pi$), since otherwise $a_1$ or $a_{M-1}$ would be strictly closer in angle to $u$. If $\delta' < 0$, reflect. Now $u = e(\pi/2 + \delta)$ with $0 \le \delta \le \pi/M$.

*The piece $B$ at the apex.* By (4.1) $B \subseteq a_0 + W_M$. Lemma 3 with $v = a_0$, $\gamma = \gamma_2$ (so $e_{\gamma_2} = -u$) and Lemma 4 give

$$
g(\gamma_2) \le \max_{x \in B} (-u)\cdot(x - a_0) = u\cdot a_0 - \min_{x \in B} u\cdot x \le u\cdot a_0 - t .
$$

*The piece $A$ at $a_\ast$.* Let $\rho$ be the rotation of Lemma 5. Then $\rho(A)$ is a piece in $\rho(C_s) = C_s \subseteq a_0 + W_M$, and $\rho(u) = e_{\gamma_1}$. Lemma 3 with $v = a_0$, $\gamma = \gamma_1$, and Lemma 4 give

$$
g(\gamma_1) \le \max_{y \in \rho(A)} e_{\gamma_1}\cdot(y - a_0) = \max_{x \in A} u\cdot(x - a_\ast) \le t - u\cdot a_\ast,
$$

since $\rho$ preserves inner products and $\rho(a_\ast) = a_0$. Adding, $g(\gamma_2) + g(\gamma_1) \le u\cdot(a_0 - a_\ast) = sR_M(\cos\gamma_2 + \cos\gamma_1)$ by Lemma 5. $\square$

Since $\cos\gamma_1 + \cos\gamma_2 > 0$, (5.1) says $s \ge L(\delta) := \dfrac{g(\gamma_2) + g(\gamma_1)}{R_M(\cos\gamma_2 + \cos\gamma_1)}$. The figure plots $L$ for $(N, M) = (4, 5)$; its minimum over $[0, 36^\circ]$ is $s^\ast$, attained at both ends.

![The bound L(delta) for two squares in a pentagon](figures/two-pieces-4-5-bound.svg)

## 6. Squares in a corner of the pentagon

For $N = 4$, $M = 5$ the corner $W_5$ has angle $108^\circ$, $n_+ = e(54^\circ)$, $n_- = e(126^\circ)$, $\lambda_\pm = \sin(36^\circ \mp \gamma)/\sin 72^\circ$, and by Lemma 1 $h_{K_\varphi}(e(\psi)) = \frac12(\lvert\cos(\psi - \varphi)\rvert + \lvert\sin(\psi - \varphi)\rvert)$. For $\lvert\gamma\rvert \le 36^\circ$ the three functions of Lemma 4 are

$$
\begin{aligned}
G_e(\gamma) &= 1 + \frac{\sin^2 36^\circ - \sin^2\gamma}{\sin 72^\circ}, \\
G_-(\gamma) &= \tfrac12\left(\cos(54^\circ + \gamma) + \sin(54^\circ + \gamma)\right) + \frac{\sin(36^\circ - \gamma)(\cos 18^\circ + \sin 18^\circ) + \sin(36^\circ + \gamma)}{2\sin 72^\circ}, \\
G_+(\gamma) &= G_-(-\gamma).
\end{aligned}
$$

*Derivation.* For $G_e$ the square has $\varphi = -90^\circ + \gamma$: $h(e_\gamma) = \frac12$, $h(n_+) = \frac12(\cos(54^\circ - \gamma) + \sin(54^\circ - \gamma))$ (the angle $144^\circ - \gamma$ reduced mod $90^\circ$ lies in $[18^\circ, 90^\circ]$), $h(n_-) = \frac12(\cos(36^\circ - \gamma) + \sin(36^\circ - \gamma))$ (the angle $216^\circ - \gamma$ reduced lies in $[0^\circ, 72^\circ]$). With $\sin(36^\circ - \gamma)\cos(54^\circ - \gamma) = \sin(36^\circ - \gamma)\sin(36^\circ + \gamma)$, $\sin(54^\circ - \gamma) = \cos(36^\circ + \gamma)$ and $\sin a\cos b + \cos a\sin b = \sin(a + b)$ the sum collapses to $1 + \sin(36^\circ - \gamma)\sin(36^\circ + \gamma)/\sin 72^\circ$, and $\sin(a - b)\sin(a + b) = \sin^2 a - \sin^2 b$. For $G_-$ the square has $\varphi = 126^\circ \equiv 36^\circ$: $h(e_\gamma) = h$ at $\gamma - 126^\circ \equiv 54^\circ + \gamma \in [18^\circ, 90^\circ]$, $h(n_+) = h$ at $18^\circ$, $h(n_-) = \frac12$. $G_+$ follows by the reflection $x \mapsto (-x_1, x_2)$, which fixes $W_5$ and exchanges $n_+$ and $n_-$. Checker 1 compares these closed forms with the definition, exactly, at the nine angles $\gamma \in \lbrace 0^\circ, \pm 9^\circ, \dots, \pm 36^\circ\rbrace$.

Special values: $G_e(0) = 1 + \frac12\tan 36^\circ$ (the square face-on at the apex, its top corners on the two edges); $G_e(\pm 36^\circ) = G_-(36^\circ) = G_+(-36^\circ) = 1$ (a square lying flat on an edge); $G_\pm(0) = 1.39680\ldots$; $G_-(-36^\circ) = \cos 18^\circ + \sin 18^\circ = 1.26007\ldots$

## 7. The inequality in one variable (Lemma 7)

For $\delta \in [0, \pi/5]$ let $\gamma_2 = \delta$, $\gamma_1 = \delta - \pi/5$, and for $X, Y \in \lbrace e, +, -\rbrace$

$$
T_{XY}(\delta) = G_X(\gamma_2) + G_Y(\gamma_1) - s^\ast R_5(\cos\gamma_2 + \cos\gamma_1), \qquad R_5 = \frac{1}{2\sin 36^\circ}.
$$

**Lemma 7.** $T_{XY}(\delta) \ge 0$ for all $\delta \in [0, \pi/5]$ and all nine pairs $(X, Y)$. Equality holds at $\delta = 0$ for $(X, Y) = (e, e)$ and $(e, +)$, and at $\delta = \pi/5$ for $(e, e)$ and $(-, e)$; at these points the one-sided derivatives are $T_{XY}'(0^+) = 1 - s^\ast/2 = 0.2321\ldots > 0$ and $T_{XY}'(\pi/5^-) = -(1 - s^\ast/2) < 0$.

The values at the end points can be checked by hand from Section 6: $T_{ee}(0) = G_e(0) + G_e(-36^\circ) - s^\ast\frac{1 + \cos 36^\circ}{2\sin 36^\circ} = 2 + \frac12\tan 36^\circ - s^\ast(\sin 36^\circ + \sin 72^\circ) = 0$ by Theorem 1's last form; $G_e'(\gamma) = -\sin 2\gamma/\sin 72^\circ$ gives $G_e'(0) = 0$ and $G_e'(-36^\circ) = 1$, and the width term has derivative $s^\ast R_5\sin 36^\circ = s^\ast/2$ at $\delta = 0$. The middle of the interval needs a computation.

*Proof (computer-assisted).* The functions $T_{XY}$ are explicit: by Lemma 1 every $h$-term is $R_N\cos(\cdot)$ of an argument affine in $\delta$, and the $\lambda_\pm$ and the width are sines and cosines of affine functions of $\delta$. A certificate, the file `proofs/two-pieces/certificates/lemma7-4-5.json`, covers $[0, \pi/5]$ (written in units of $\pi$: $[0, 1/5]$) by 94 closed intervals with rational end points, each carrying one of four claims:

- **S** (76 intervals): $\min_X \underline{G_X(\gamma_2)} + \min_Y \underline{G_Y(\gamma_1)} - \overline{s^\ast R_5(\cos\gamma_2 + \cos\gamma_1)} > 0$, where underline and overline are lower and upper bounds over the interval; this gives $T_{XY} > 0$ there for all nine pairs at once.
- **T** (14 intervals, near the end points): $T_{XY} > 0$ on the interval for the one pair named, from lower bounds of its terms.
- **dT** (4 intervals): for a pair with $T_{XY} = 0$ at an end point $\delta_0$, an upper or lower bound of $T_{XY}'$ of the right sign on $[\delta_0, \delta_0 + \frac{\pi}{200}]$ or $[\delta_0 - \frac{\pi}{200}, \delta_0]$. On these intervals no $h$-term crosses a face normal, so $T_{XY}$ is differentiable inside (one-sided at the ends) and the mean value theorem gives $T_{XY} \ge T_{XY}(\delta_0) = 0$.
- the end points themselves: the values $T_{XY}(0)$ and $T_{XY}(\pi/5)$ for all nine pairs, computed exactly in the cyclotomic field $\mathbb Q(\zeta_{40})$ (which contains $\cos$ and $\sin$ of every multiple of $9^\circ$ and $s^\ast$): exactly zero for the four pairs named, positive for the others.

For every pair, the union of the intervals on which its claim is established is $[0, \pi/5]$. Bounds over an interval are computed in interval arithmetic with rational end points, rounded outward to multiples of $2^{-200}$, with rigorous enclosures of $\pi$ and of $\cos$ and $\sin$ (Section 11). $\square$

## 8. Proof of Theorem 1

*Upper bound.* Section 3.

*Lower bound.* Suppose two unit squares with disjoint interiors lie in the pentagon of side $s$. By Proposition 6 (with $N = 4$, $M = 5$) there is $\delta \in [0, \pi/5]$ with $g(\gamma_2) + g(\gamma_1) \le sR_5(\cos\gamma_2 + \cos\gamma_1)$. By Lemma 4, $g(\gamma_2) + g(\gamma_1) = \min_{X, Y}(G_X(\gamma_2) + G_Y(\gamma_1))$, which by Lemma 7 is at least $s^\ast R_5(\cos\gamma_2 + \cos\gamma_1)$. Since $\cos\gamma_2 + \cos\gamma_1 > 0$, $s \ge s^\ast$. $\square$

*Where equality comes from.* At $\delta = 0$ the separating line is horizontal: the upper square sits face-on in the apex ($G_e(0)$) and the lower one lies flat on the base ($G_e(-36^\circ) = 1$), which is the domino. The other tight end, $\delta = 36^\circ$, is the same picture turned by a symmetry of the pentagon. For the packing found from the equality case (Section 3, left panel), each square touches both edges of its corner and the two squares touch along the separating line; both checkers build it from that description and check it exactly.

## 9. Remarks

- The certificate proves slightly more than Lemma 7: every claim in it is strict away from the two end points (the S and T claims are strict inequalities, and a dT claim gives $T_{XY} > 0$ on its interval except at the end point). So $L(\delta) > s^\ast$ for $0 < \delta < \pi/5$, and in a packing at $s^\ast$ every separating line is parallel to a side of the pentagon. This is not needed for Theorem 1.
- [CALC] In floating point, $L(\delta)$ rises from $s^\ast$ at $\delta = 0$ to $1.55754$ near $\delta = 14^\circ$, is constant up to about $22^\circ$, and falls back to $s^\ast$ at $36^\circ$ (figure in Section 5).
- The corner bound of Lemma 3 is sharp only if the minimising placement fits in the whole container, not just in the corner. That is the case here, so nothing is lost. For larger pieces relative to the container it may fail, and then $L$ is only a lower bound.
- The method is that of Hosono's proof for two squares in a triangle [Ho] in spirit (reduce to finitely many explicit one-variable functions, and settle a tight end point by its exact value and the sign of a derivative), with a different reduction: Hosono shows that every unit square in the triangle of the optimal side contains the centroid, while here a separating line and the two corners opposite to it are used.

## 10. Statements for a formal proof

The lemmas are stated with all hypotheses so that they can be formalised in Lean 4 with Mathlib. Notation: `e θ = (cos θ, sin θ)`; `piece N c φ` is the convex hull of `c + R N • e (φ + π/N + 2πk/N)`, `k < N`; `cont M s` is the intersection of the half-planes `m j ⬝ x ≤ s * r M`.

1. *Lemma 1.* For `N ≥ 3`, `φ ψ : ℝ`: `sSup ((fun x => e ψ ⬝ x) '' piece N 0 φ) = R N * cos (dist to nearest vertex)`; it suffices to state it as `= R N * ⨆ k : Fin N, cos (ψ - φ - π/N - 2πk/N)`.
2. *Lemma 2.* Mathlib's geometric Hahn–Banach (`geometric_hahn_banach_open_open` applied to the interiors, then closure) gives the separating functional; it is a linear functional on `ℝ²`, hence `x ↦ u ⬝ x`.
3. *Lemma 3.* Hypotheses: `M ≥ 3`, `|γ| ≤ π/M`, `piece N c φ ⊆ v + W M`. Conclusion: `G γ φ ≤ sSup ((fun x => e (-π/2 + γ) ⬝ (x - v)) '' piece N c φ)`. The proof is the identity `λ₊ • n₊ + λ₋ • n₋ = -e γ` (trigonometric) and linear inequalities.
4. *Lemma 4.* Hypotheses: `|γ| ≤ π/M`. Conclusion: `∀ φ, min (G γ (-π/2+γ)) (min (G γ (π/2-π/M)) (G γ (π/2+π/M))) ≤ G γ φ`. Proof: piecewise concavity (`ConcaveOn.min_le_of_mem_Icc`-style: a concave function on `[a, b]` is at least `min (f a) (f b)`).
5. *Lemma 5.* Hypotheses: `0 ≤ δ ≤ π/M`. Conclusions as stated (finitely many cosine comparisons).
6. *Proposition 6.* Hypotheses: two pieces in `cont M s` with disjoint interiors. Conclusion: `∃ δ ∈ [0, π/M], g γ₂ + g γ₁ ≤ s * R M * (cos γ₂ + cos γ₁)`.
7. *Lemma 7.* `∀ δ ∈ [0, π/5], ∀ X Y, 0 ≤ T X Y δ`. In Lean this is the one computational step: the certificate is a finite list of rational intervals and claims; each claim follows from rational arithmetic and enclosures of `π`, `sin`, `cos` (Mathlib has `Real.pi_gt_d20`-type bounds and `Real.sin_bound`/`Real.cos_bound`), and the exact end-point values are identities in `ℚ(√5)` and `tan 18°` (a degree-4 extension), provable by `norm_num`/`ring_nf` after rewriting with the minimal polynomials.

## 11. How to check

From the repository root:

```sh
python3 proofs/two-pieces/python/check_two_pieces.py 4/5/2
npx tsx proofs/two-pieces/ts/checker2.ts 4/5/2
python3 proofs/two-pieces/python/test_mutations.py
python3 proofs/two-pieces/smt/make_smt_452.py
for f in proofs/two-pieces/smt/*.smt2; do echo "$(z3 -T:600 $f) $f"; done
npx tsx proofs/two-pieces/ts/site_check.ts
python3 proofs/two-pieces/review/indep_check.py
```

- `check_two_pieces.py` (checker 1; Python, standard library only; about 5 seconds) checks, in the order of this page: the closed forms of Theorem 1 and Section 6, exactly in $\mathbb Q(\zeta_{40})$ (`cyclotomic.py`: elements reduced modulo the cyclotomic polynomial, inverses by linear algebra over $\mathbb Q$, signs from rational enclosures after an exact zero test); the two packings of Section 3 (every corner in the closed pentagon, the separating line, and the contacts, which for the domino must be the four corners and the shared face stated in Section 3; `construction.py`); and the certificate of Lemma 7 (`wedge_bound.py`): the exact values at the end points, every interval claim, and the coverage of $[0, \pi/5]$ for each of the nine pairs. Interval arithmetic (`qinterval.py`): rational end points rounded outward to $2^{-200}$, $\pi$ from Machin's formula, $\cos$ and $\sin$ of an interval from the values at its ends (Taylor series with the Lagrange remainder) and the critical points inside it. `--search` rebuilds the certificate (bisection until each claim holds; about 5 seconds).
- `checker2.ts` (checker 2; TypeScript with BigInt, written separately, about 1 second) re-checks the same certificate, the same end-point values, the forms of $s^\ast$ in Theorem 1, and both packings of Section 3 (the corner packing in the frame of Section 1, the domino in the frame of Section 3 as described there, each with its contacts), with different algorithms: $\pi$ from Størmer's formula; $\cos$ and $\sin$ of an interval by the mean-value form around its midpoint; the support function as a maximum over the vertices; dyadic fixed-point intervals; $\mathbb Q(\zeta_n)$ as the group ring $\mathbb Q[x]/(x^n - 1)$, with $\Phi_n$ from the Möbius product, zero tests by reduction modulo $\Phi_n$ and inverses through the norm.
- `test_mutations.py` (about 15 seconds) makes both checkers fail on purpose: seven corrupted certificates (an interval removed, a derivative claim relabelled, a side flipped, wrong tight pairs, a claim on the wrong pair, and two for the second-order claims of the hexagon page), $s^\ast$ moved by $\pm 10^{-6}$ for every problem, and the domino check alone with $s^\ast$ moved down by $10^{-6}$. Every mutation must be rejected by both.
- `smt/make_smt_452.py` writes a third check of Lemma 7, by a different method and from this page's formulas rather than from either checker: for each of the nine pairs, the statement "$T_{XY}(\delta) < 0$ for some $\delta \in [0, 36^\circ]$", with the closed forms of Section 6, as a system of polynomial equations and inequalities ($\cos\delta$ and $\sin\delta$ as variables on the unit circle, $\sqrt5$ and $\sin 36^\circ$ by their defining equations, everything multiplied by a positive constant to remove divisions). z3's decision procedure for nonlinear real arithmetic (nlsat) answers `unsat` for all nine (between 0.01 and 37 seconds each, z3 5.3.3), and `sat` for two controls (the constraints alone; the pair $(e, e)$ with $s^\ast$ raised by a relative $10^{-6}$), so the answers are not vacuous. This check covers Lemma 7 for the closed forms; that they equal the definitions is the derivation in Section 6.
- `site_check.ts` scores the packings with the site's floating-point geometry (`evaluate` with auto-orientation, and the shrink test `strictVerify`). It is a sanity check only.
- `review/indep_check.py` (about 1 minute for the four pages) is the independent review's check, written from the pages alone: it imports nothing from the two checkers and does not read the certificates. It uses its own $\pi$ (Euler's formula), rational intervals on the grid $10^{-60}$, and exact arithmetic in $\mathbb Q(\zeta_n)$ as fractions of polynomials. It rebuilds the packings from the descriptions of Section 3 and checks them exactly, and re-proves Lemma 7 for each pair by adaptive bisection, with interval automatic differentiation for the one-sided derivatives next to the tight points; with $s^\ast$ raised by $10^{-6}$ it fails at the tight points.
- `figures.py` redraws the figures.

The machine checks establish Lemma 7 and recheck the closed forms and the packings; the rest of the proof is on this page.

## 12. References

- [BKMPP] T. Berthold, D. Kamp, G. Mexi, S. Pokutta, I. Polik, *Out-of-the-Box Global Optimization for Packing Problems: New Models and Improved Solutions*, submitted to the Journal of Global Optimization, 2026, arXiv:2605.04850 (read 2026-12-06), Section 6.2; online supplement https://github.com/DominikKamp/Packing, commit `27f7163`.
- [Fr] E. Friedman, *Squares in Pentagons*, Erich's Packing Center, https://erich-friedman.github.io/packing/squinpen/ (read 2026-12-05).
- [Ho] H. Hosono, *square-packing*, https://github.com/wand125/square-packing, folder `problems/triangle` (release `triangle-v1`, MIT licence), in particular `certificates/n2/PROOF.md` (read 2026-12-05). Not peer reviewed.
- [Ro70] R. T. Rockafellar, *Convex Analysis*, Princeton University Press, 1970, Theorem 11.3.

## 13. Changelog

- **2026-12-06.** First version.
- **2026-12-06.** Corrections after an independent review, which found no mathematical error. Section 3 said that both checkers verify both packings, but checker 2 checked only the corner packing; checker 2 now checks the domino as well, in the frame of Section 3 with a different containment test, and Sections 3, 8 and 11 say what each checker does. Both checkers now also check the form $4\sqrt{1 - 2/\sqrt5} + \sqrt5 - 2$ of Theorem 1 ($\tan^2 18^\circ = 1 - 2/\sqrt5$ and $\tan 18^\circ > 0$) and the exact contacts of the domino stated in Section 3. The review's own check is listed in Section 11.
