# Three disks in a regular polygon

**Abstract.** Let $M \ge 3$, $k = \lfloor M/3 \rfloor$, and

$$
d_M = \frac{\sin(k\pi/M)\sin((k+1)\pi/M)}{\sin(\pi/M)\sin\theta_M}, \qquad \theta_M = \frac{(2k+1)\pi}{M} - \frac{\pi}{3} = \frac{(6k+3-M)\pi}{3M}.
$$

$d_M$ is the side of the equilateral triangle in the regular $M$-gon of side 1 that has a vertex at a corner and is symmetric about the axis through that corner. We prove that the smallest regular $M$-gon holding three disks of diameter 1 has side

$$
s_3(M) = \tan\frac{\pi}{M} + \frac{1}{d_M}
$$

for $M = 4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20$ and for every $M$ divisible by 3 (where $d_M = \sqrt3/(2\sin(\pi/M))$). For $3 \mid M$ the proof takes a few lines. For the other twelve values the lower bound rests on one lemma about isosceles triangles with their apex on the boundary (Lemma 8), proved by computer with exact algebraic arithmetic and rational interval arithmetic, by two independently written checkers. In particular the problem $0/5/3$ has the exact value $1.507931239133\ldots$ (best known since 2012; no earlier proof was found), and $0/7/3$ and $0/8/3$, which had no literature record, have the values $1.011455803151\ldots$ and $0.878949189362\ldots$.

**Status.** Proved: Sections 3-5 and 7 are written proofs; Lemma 8 is established for each listed $M$ by a computation in exact arithmetic (algebraic identities and signs) and rational interval arithmetic, run by two independent checkers (Python and TypeScript; for $M \le 14$ the exact facts are also decided by z3). The packings are verified exactly by both checkers. A third program, by a different method that does not use Lemmas 6-8, confirms $\delta_M \le d_M$ for the same $M$ (Section 6). Not yet reviewed by a human mathematician.

## Contents

1. [Conventions](#1-conventions)
2. [Results](#2-results)
3. [From disks to points](#3-from-disks-to-points)
4. [The triangle](#4-the-triangle)
5. [The lower bound](#5-the-lower-bound)
6. [Proof of Lemma 8 by computation](#6-proof-of-lemma-8-by-computation)
7. [Multiples of 3](#7-multiples-of-3)
8. [Remarks outside the proof](#8-remarks-outside-the-proof)
9. [Statements for formalization](#9-statements-for-formalization)
10. [How to check](#10-how-to-check)
11. [References](#11-references)
12. [Changelog](#12-changelog)

## 1. Conventions

As in [Two disks](disks-two.md): a disk has diameter 1, the container is a closed regular $M$-gon of side $s$, the score is $s$, and a packing is a set of disks with pairwise disjoint interiors in the container. $t_M = \tan(\pi/M)$.

$K$ (or $K_M$) denotes the closed regular $M$-gon of side 1 with vertices $v_0, \dots, v_{M-1}$ in counterclockwise order (indices mod $M$), centre $O$, circumradius $R_M = 1/(2\sin(\pi/M))$, edges $e_j = [v_j, v_{j+1}]$ and unit edge directions $\tau_j = v_{j+1} - v_j$. Its boundary is $\partial K = \bigcup_j e_j$. For three points,

$$
\delta_M = \max \lbrace \min(\lvert p_1 - p_2\rvert, \lvert p_1 - p_3\rvert, \lvert p_2 - p_3\rvert) : p_1, p_2, p_3 \in K \rbrace ,
$$

the maximum existing because $K^3$ is compact. The *angle* of a triple at $p_1$ is the angle in $[0, \pi]$ between $p_2 - p_1$ and $p_3 - p_1$.

## 2. Results

**Theorem 1.** Let $\mathcal M = \lbrace 4, 5, 7, 8, 10, 11, 13, 14, 16, 17, 19, 20\rbrace$. For $M \in \mathcal M$, and for every $M \ge 3$ divisible by 3 (Proposition 2), $\delta_M = d_M$. Consequently three disks of diameter 1 fit in the regular $M$-gon of side $s$ if and only if $s \ge s_3(M) = t_M + 1/d_M$.

**Proposition 2.** For every $M \ge 3$, $\delta_M \le \sqrt3 R_M$, with equality if and only if $3 \mid M$; for $3 \mid M$, $d_M = \sqrt3 R_M$ and $s_3(M) = \tan(\pi/M) + 2\sin(\pi/M)/\sqrt3$.

(Proposition 2 is proved in Section 7. Its inequality gives the lower bound $s \ge t_M + 2\sin(\pi/M)/\sqrt3$ for every $M$; when $3 \nmid M$ it is not attained.)

| $M$ | $k$ | $\theta_M$ | $d_M$ | $s_3(M)$ | literature |
|---:|---:|---|---:|---:|---|
| 3 | 1 | $2\pi/3$ | 1 | 2.732050807569 | $1+\sqrt3$, proven |
| 4 | 1 | $5\pi/12$ | 1.035276180410 | 1.965925826289 | $1 + (\sqrt6+\sqrt2)/4$, proven |
| **5** | 1 | $4\pi/15$ | 1.279772776032 | **1.507931239133** | 1.5075+ (best known, 2012) |
| 6 | 2 | $\pi/2$ | 1.732050807569 | 1.154700538379 | $2/\sqrt3$, proven |
| **7** | 2 | $8\pi/21$ | 1.887215529720 | **1.011455803151** | none |
| **8** | 2 | $7\pi/24$ | 2.151761005455 | **0.878949189362** | none |
| 9 | 3 | $4\pi/9$ | 2.532088886238 | 0.758901077901 | none |
| 10 | 3 | $11\pi/30$ | 2.725532992423 | 0.691820409884 | none |
| 11 | 3 | $10\pi/33$ | 2.995539272365 | 0.627456200739 | none |
| 12 | 4 | $5\pi/12$ | 3.346065214951 | 0.566807683154 | none |
| 13 | 4 | $14\pi/39$ | 3.559057621249 | 0.527451116747 | none |
| 14 | 4 | $13\pi/42$ | 3.831302940932 | 0.489251286985 | none |
| 15 | 5 | $2\pi/5$ | 4.165352128003 | 0.452632302993 | none |
| 16 | 5 | $17\pi/48$ | 4.390309902657 | 0.426686720938 | none |
| 17 | 5 | $16\pi/51$ | 4.663686776310 | 0.401355030523 | none |
| 18 | 6 | $7\pi/18$ | 4.987241532966 | 0.376838624949 | none |
| 19 | 6 | $20\pi/57$ | 5.220302178637 | 0.358430278306 | none |
| 20 | 6 | $19\pi/60$ | 5.494329298954 | 0.340390276813 | none |

Decimals are rounded from rational enclosures, and each rounding is certified (both ends of the enclosure round to the same decimal); the two checkers print identical 30-place values of $s_3(M)$ for every $M \in \mathcal M$. Closed forms of the three targets:

- $s_3(5) = \tan 36^\circ + \sin 48^\circ/\sin 72^\circ$;
- $s_3(7) = \tan(\pi/7) + \sin(8\pi/21) / \bigl(2\cos(\pi/7)\sin(3\pi/7)\bigr)$;
- $s_3(8) = \sqrt2 - 1 + 2\sin(7\pi/24)/(2 + \sqrt2)$, with $\sin(7\pi/24) = \sqrt{(4 + \sqrt6 - \sqrt2)/8}$.

**The packings.** In the site's frame (container centred at 0, horizontal bottom edge, $\varphi = 0$), let $Q$ be the inner polygon of side $1/d_M$, with vertex $j$ at angle $-\pi/2 + \pi/M + 2\pi j/M$ and circumradius $1/(2 d_M \sin(\pi/M))$. The centres are $c_0 = $ vertex 0 of $Q$, $c_1 = c_0 + e(\theta + 150^\circ)$ and $c_2 = c_0 + e(\theta + 210^\circ)$, where $\theta$ is the angle of $c_0$ and $e(\alpha) = (\cos\alpha, \sin\alpha)$. They are pairwise at distance 1; $c_0$ touches two walls and $c_1$, $c_2$ one wall each. To 15 decimals:

| $M$ | $c_0$ | $c_1$ | $c_2$ |
|---:|---|---|---|
| 5 | (0.390694355563810, −0.537744647428164) | (0.286165892296156, 0.456777247940109) | (−0.522851102078791, −0.131008004352364) |
| 7 | (0.264940592171912, −0.550154808465521) | (0.339670685758336, 0.447048988715659) | (−0.561298182144083, 0.013165249598101) |
| 8 | (0.232367813494304, −0.560985526796931) | (0.362894005714356, 0.430459334576879) | (−0.560985526796931, 0.047775902211790) |

![Optimal packings of three disks in the regular pentagon, heptagon and octagon](figures/disks-three-packings.svg)

*Dashed: the inner polygon $Q$ (the possible centres); red: the equilateral triangle of the centres, side 1.*

## 3. From disks to points

**Lemma 3.** Three disks of diameter 1 fit in the regular $M$-gon of side $s$ if and only if $s > t_M$ and $(s - t_M) \delta_M \ge 1$, that is, if and only if $s \ge t_M + 1/\delta_M$.

*Proof.* By Lemmas 1 and 3 of [Two disks](disks-two.md#3-proofs), a packing of three disks in the $M$-gon $K_s$ of side $s$ is the same as three points of the inner parallel body $(K_s)_{-1/2}$ at pairwise distance at least 1, and $(K_s)_{-1/2}$ is empty for $s < t_M$, a point for $s = t_M$, and for $s > t_M$ a regular $M$-gon of side $s - t_M$, similar to $K$ with ratio $s - t_M$. Three points of it at pairwise distance $\ge 1$ correspond to three points of $K$ at pairwise distance $\ge 1/(s - t_M)$, which exist if and only if $\delta_M \ge 1/(s-t_M)$. $\square$

So Theorem 1 is the statement $\delta_M = d_M$, and $s_3(M) = t_M + 1/\delta_M$.

## 4. The triangle

**Lemma 4 (the triangle).** Let $M \ge 3$ and $k = \lfloor M/3\rfloor$. The ray from $A = v_0$ at angle $\pi/6$ to the axis $AO$, on the side of $v_1$, meets the edge $e_k$ at a point $X$ with $\lvert AX\rvert = d_M$. The mirror image $Y$ of $X$ in the line $AO$ lies on $e_{M-1-k}$, and $AXY$ is equilateral with side $d_M$. Hence $\delta_M \ge d_M$. If $3 \nmid M$, $X$ is an interior point of $e_k$; if $3 \mid M$, $X = v_k$.

*Proof.* The diagonal $Av_j$ ($1 \le j \le M-1$) makes the angle $(j-1)\pi/M$ with $Av_1$ (inscribed angle on the arc $v_1 \dots v_j$ of the circumcircle), and $AO$ makes the angle $\pi/2 - \pi/M$ with $Av_1$ (half the interior angle $(M-2)\pi/M$). The ray makes the angle $\alpha = \pi/2 - \pi/M - \pi/6 = \pi/3 - \pi/M$ with $Av_1$. Since $3k \le M < 3k + 3$, $(k-1)\pi/M \le \alpha < k\pi/M$, so the ray lies between the diagonals $Av_k$ and $Av_{k+1}$ (it may coincide with $Av_k$ when $3 \mid M$) and meets the segment $e_k$ at a point $X$ inside the triangle $Av_kv_{k+1} \subseteq K$. In the triangle $Av_kX$ the angle at $A$ is $\alpha - (k-1)\pi/M = \pi/3 - k\pi/M$, the angle at $v_k$ is $(M-2)\pi/M - (k-1)\pi/M = (M-k-1)\pi/M$ (the interior angle minus the inscribed angle between $v_kv_{k-1}$ and $v_kA$), so the angle at $X$ is $\pi - (\pi/3 - k\pi/M) - (M-k-1)\pi/M = \theta_M$, and $\theta_M \in (0, \pi)$ because $0 < 6k+3-M < 3M$. With $\lvert Av_k\rvert = \sin(k\pi/M)/\sin(\pi/M)$, the law of sines gives

$$
\lvert AX\rvert = \lvert Av_k\rvert \frac{\sin((M-k-1)\pi/M)}{\sin\theta_M} = \frac{\sin(k\pi/M)\sin((k+1)\pi/M)}{\sin(\pi/M)\sin\theta_M} = d_M .
$$

The reflection in $AO$ is a symmetry of $K$ mapping $v_j$ to $v_{-j}$, hence $e_k$ to $e_{M-1-k}$; so $Y \in e_{M-1-k}$, $\lvert AY\rvert = d_M$, and the angle $XAY$ is $2\cdot\pi/6$, so $AXY$ is equilateral. Finally $X \ne v_{k+1}$ because $\alpha < k\pi/M$, and $X = v_k$ exactly when $\alpha = (k-1)\pi/M$, that is, when $M = 3k$. $\square$

[CALC] Both checkers recompute $X$, $Y$ and $d_M$ independently in exact arithmetic (checker A: $X = A + \rho e(150^\circ)$ intersected with the line of $e_k$ in $\mathbb Q(\zeta_N)$, and $\rho/(2\sin(\pi/M))$ compared with the closed form as an identity; checker B: the packing of Section 2 built from the closed form, and every distance and wall condition decided in $\mathbb Q(g)$). Both check $d_M > 1$ exactly; checker A also checks $0 < \mu_X < 1$ for the parameter $\mu_X$ of $X$ on $e_k$.

## 5. The lower bound

**Lemma 5 (pushing to the boundary).** If $p_1, p_2, p_3 \in K$ are pairwise at distance at least $D > 0$, there are $p_1', p_2', p_3' \in \partial K$ pairwise at distance at least $D$.

*Proof.* Let $p_i$ be interior and $a = p_i - p_j$, $b = p_i - p_l$ the vectors to the other two points (nonzero). Choose a unit vector $u$ with $u \cdot a \ge 0$ and $u\cdot b \ge 0$: if $a/\lvert a\rvert + b/\lvert b\rvert \ne 0$ take $u$ in its direction (then $u \cdot a \propto \lvert a\rvert + a\cdot b/\lvert b\rvert \ge 0$ by Cauchy-Schwarz, and likewise for $b$); otherwise take $u \perp a$. Let $\tau^* = \max\lbrace \tau \ge 0 : p_i + \tau u \in K\rbrace$ (finite, since $K$ is compact) and $p_i' = p_i + \tau^* u \in \partial K$. Then $\lvert p_i' - p_j\rvert^2 = \lvert a\rvert^2 + 2\tau^* u\cdot a + \tau^{*2} \ge \lvert a\rvert^2$, and likewise for $p_l$. Moving one point does not change the distance between the other two; repeat for each interior point. $\square$

**Lemma 6 (open segments).** If $x, y \in K$ and $\lvert x - y\rvert > 1$, the open segment $(x, y)$ lies in the interior of $K$.

*Proof.* Every boundary point of $K$ lies on an edge $e$, whose line $\ell$ supports $K$: $K \subseteq \lbrace z : \lambda(z) \le 0\rbrace$ for an affine $\lambda$ vanishing on $\ell$, and $\ell \cap K = e$. If $z = (1-\theta)x + \theta y \in e$ with $0 < \theta < 1$, then $0 = \lambda(z) = (1-\theta)\lambda(x) + \theta\lambda(y)$ with both terms $\le 0$, so $\lambda(x) = \lambda(y) = 0$ and $x, y \in e$, whence $\lvert x - y\rvert \le 1$. $\square$

**Lemma 7 (extreme directions).** Let $p \in \partial K$, $D > 0$, and $A_D(p) = \lbrace u : \lvert u\rvert = 1,\ p + Du \in K\rbrace$. If $A_D(p)$ contains two unit vectors at angle $\gamma \in (\pi/3, \pi]$, there are $q, q' \in \partial K$ with $\lvert p - q\rvert = \lvert p - q'\rvert = D$ and $\lvert q - q'\rvert > D$.

*Proof.* Let $n$ be an outward normal of a supporting line at $p$, so $(x - p)\cdot n \le 0$ on $K$ and every $u \in A_D(p)$ has $u\cdot n \le 0$. Write the closed half circle $\lbrace u : u\cdot n \le 0\rbrace$ as $u(\varphi) = \cos\varphi  a - \sin\varphi  n$, $\varphi \in [0, \pi]$, with $a \perp n$ a unit vector; the angle between $u(\varphi_1)$ and $u(\varphi_2)$ is $\lvert\varphi_1 - \varphi_2\rvert$. The set $\Phi = \lbrace\varphi : u(\varphi) \in A_D(p)\rbrace$ is closed (preimage of $K$) and contains two parameters at distance $\gamma$; let $\varphi_- = \min\Phi$, $\varphi_+ = \max\Phi$, so $\varphi_+ - \varphi_- \ge \gamma$. The point $q' = p + Du(\varphi_+)$ is in $K$; if $\varphi_+ < \pi$ it is a limit of the points $p + Du(\varphi)$, $\varphi \downarrow \varphi_+$, which are not in $K$, and if $\varphi_+ = \pi$ it lies on the supporting line; in both cases $q' \in \partial K$. Likewise $q = p + Du(\varphi_-) \in \partial K$. Finally $\lvert q - q'\rvert = 2D\sin((\varphi_+ - \varphi_-)/2) > 2D\sin(\pi/6) = D$. $\square$

**Lemma 8 (isosceles lemma).** Let $M \in \mathcal M$. For all $p, q, q' \in \partial K$: if $\lvert p - q\rvert = \lvert p - q'\rvert = d_M$, then $\lvert q - q'\rvert \le d_M$.

Lemma 8 is proved by computation in Section 6. The equality cases include the triangle of Lemma 4 with $p$ at any of its vertices.

*Proof of Theorem 1 for $M \in \mathcal M$.* By Lemma 4, $\delta_M \ge d_M$. Suppose $\delta_M > d_M$: some $p_1, p_2, p_3 \in K$ are pairwise at distance at least $D_0 > d_M$. By Lemma 5 we may take them on $\partial K$. The angles of the triple at its three points sum to $\pi$ (one of them is $\pi$ if the points are collinear), so the largest, say at $p = p_1$, is $\gamma \in [\pi/3, \pi]$. Let $u_i = (p_i - p)/\lvert p_i - p\rvert$ ($i = 2, 3$). Since $\lvert p_i - p\rvert \ge D_0 > d_M$, the point $p + d_M u_i$ lies on the segment $[p, p_i] \subseteq K$, so $u_2, u_3 \in A_{d_M}(p)$.

- If $\gamma > \pi/3$, Lemma 7 applies to $u_2, u_3$.
- If $\gamma = \pi/3$, all three angles equal $\pi/3$ and the triangle is equilateral of side at least $D_0$. As $d_M > 1$ (checked exactly by both checkers; for instance $d_5 = 1.2797\ldots$), Lemma 6 shows that $p + d_M u_i$, a point of the open segment $(p, p_i)$ with $\lvert p - p_i\rvert > 1$, is interior to $K$. Since the interior is open, rotating $u_3$ away from $u_2$ by a small angle $\varepsilon > 0$ gives a unit vector $u_3'$ with $p + d_M u_3'$ still interior, so $u_3' \in A_{d_M}(p)$, at angle $\pi/3 + \varepsilon$ from $u_2$; Lemma 7 applies to $u_2, u_3'$.

In both cases Lemma 7 gives $q, q' \in \partial K$ with $\lvert p - q\rvert = \lvert p - q'\rvert = d_M$ and $\lvert q - q'\rvert > d_M$, contradicting Lemma 8. Hence $\delta_M = d_M$, and Lemma 3 gives $s_3(M) = t_M + 1/d_M$. $\square$

## 6. Proof of Lemma 8 by computation

**Reduction to a half edge.** The symmetries of $K$ (the dihedral group of order $2M$) preserve $\partial K$ and distances, and every boundary point is the image of a point of the half edge $H = \lbrace v_0 + \lambda\tau_0 : 0 \le \lambda \le 1/2\rbrace$. So it suffices to prove Lemma 8 for $p = p(\lambda) \in H$.

**Branches.** Fix $\lambda$ and $p = p(\lambda)$. A point $q \in \partial K$ with $\lvert p - q\rvert = d$ ($d = d_M$) lies on some edge, $q = v_j + \mu\tau_j$ with $0 \le \mu \le 1$, and $\lvert v_j + \mu\tau_j - p\rvert^2 = d^2$ reads $\mu^2 - 2\beta_j\mu + \lvert p - v_j\rvert^2 - d^2 = 0$, with

$$
\beta_j(\lambda) = (p - v_j)\cdot\tau_j, \qquad \gamma_j(\lambda) = (p - v_j)\times\tau_j, \qquad \lvert p - v_j\rvert^2 = \beta_j^2 + \gamma_j^2,
$$

both affine in $\lambda$. Hence $\mu = \mu_{j,s}(\lambda) = \beta_j + s\sqrt{d^2 - \gamma_j^2}$ for a sign $s \in \lbrace +1, -1\rbrace$: the point lies on the *branch* $(j, s)$. Lemma 8 for $p \in H$ is therefore equivalent to:

> **(L)** For every pair of branches $(j, s)$, $(j', s')$ and every $\lambda \in [0, 1/2]$ at which $\gamma_j^2, \gamma_{j'}^2 \le d^2$ and $\mu_{j,s}(\lambda), \mu_{j',s'}(\lambda) \in [0, 1]$: $h(\lambda) = \lvert q - q'\rvert^2 \le d^2$, where $q = v_j + \mu_{j,s}\tau_j$ and $q' = v_{j'} + \mu_{j',s'}\tau_{j'}$.

There are $\binom{2M+1}{2}$ unordered pairs of branches ($h$ is symmetric).

**Tight points.** $h = d^2$ holds at the following two places of $H$, both coming from the triangle $AXY$ of Lemma 4 (the computation shows $h < d^2$ everywhere else):

- $\lambda = 0$: $p = v_0 = A$, $q = X$ on $e_k$, $q' = Y$ on $e_{M-1-k}$;
- $\lambda = \lambda^*$: $p$ is the image of $X$ under the symmetry that maps $e_k$ onto $e_0$ with $X$ in $H$ (the rotation $v_j \mapsto v_{j-k}$ if $\mu_X \le 1/2$, giving $\lambda^* = \mu_X$; otherwise the reflection $v_j \mapsto v_{k+1-j}$, giving $\lambda^* = 1 - \mu_X$). Then one of $q, q'$ is the image of $A$, a vertex of $K$, which lies on two edges (parameters $\mu = 1$ and $\mu = 0$), and the other is the image of $Y$.

So three branch pairs are tight: one at $\lambda = 0$ and two at $\lambda^*$. Near each, the interval bisection below cannot succeed (an enclosure of $h$ always contains values above $d^2$), and a local lemma replaces it.

**Local lemma at $\lambda = 0$.** For the tight pair: (i) exactly, the branches pass through $X$ and $Y$ at $\lambda = 0$ (the sign $s$ is the sign of $\mu - \beta_j(0)$, nonzero) and $h(0) = \lvert X - Y\rvert^2 = d^2$; (ii) on $[0, \varepsilon]$, interval enclosures show $d^2 - \gamma^2 > 0$ for both branches (so they are smooth) and $h'(\lambda) < 0$, where $\mu_{j,s}' = \tau_0\cdot\tau_j - s \gamma_j (\tau_0\times\tau_j)/\sqrt{d^2 - \gamma_j^2}$ and $h' = 2(q - q')\cdot(\mu_{j,s}'\tau_j - \mu_{j',s'}'\tau_{j'})$. By the mean value theorem $h(\lambda) \le h(0) = d^2$ on $[0, \varepsilon]$, whatever the values of $\mu, \mu'$.

**Local lemma at $\lambda^*$.** For each of the two tight pairs, let $\mu_v$ be the branch through the vertex, with $\mu_v(\lambda^*) = a \in \lbrace 0, 1\rbrace$. (i) Exactly: the branches pass through the image of $A$ (with $\mu_v = a$) and of $Y$ at $\lambda^*$, and $h(\lambda^*) = d^2$; a rational interval $[r_1, r_2] = [\lambda^* - \varepsilon, \lambda^* + \varepsilon]$ (endpoints rounded outward) contains $\lambda^*$. (ii) On $[r_1, r_2]$, interval enclosures show that both discriminants are positive, that $h'$ has a constant sign $\sigma_h$, that $\mu_v'$ has a constant sign $\sigma_\mu$, and that $\sigma_\mu = \sigma_h$ if $a = 1$ and $\sigma_\mu = -\sigma_h$ if $a = 0$. Then on the side of $\lambda^*$ where $h > d^2$ (the side $\sigma_h(\lambda - \lambda^*) > 0$), $\mu_v$ lies outside $[0, 1]$, so there is no configuration; on the other side $h(\lambda) < h(\lambda^*) = d^2$.

**Bisection.** Every other part of $[0, 1/2]$, for every branch pair (for the tight pairs, $[0,1/2]$ minus the local intervals), is split in halves until, on each piece $\Lambda$, rational interval arithmetic with outward rounding shows either that a branch has no point there ($d^2 - \gamma^2 < 0$ on all of $\Lambda$, or the enclosure of $\mu$ misses $[0,1]$) or that the enclosure of $h$ (computed with $\mu$ clipped to $[0, 1]$) lies below the enclosure of $d^2$.

**Data for the targets** (checker A's frame; branch $(j, s)$, $\varepsilon = 1/512$):

| $M$ | tight point | branch pair | local interval | signs |
|---:|---|---|---|---|
| 5 | $\lambda = 0$ | $(1,+), (3,-)$ | $[0, 0.001953]$ | $h' < 0$ |
| 5 | $\lambda^* = 0.452681860747$ | $(1,+), (3,-)$ | $[0.450729, 0.454635]$ | $h' > 0$, $\mu' > 0$, vertex at $\mu = 1$ |
| 5 | $\lambda^*$ | $(2,-), (3,-)$ | same | $h' > 0$, $\mu' < 0$, vertex at $\mu = 0$ |
| 7 | $\lambda = 0$ | $(2,+), (4,-)$ | $[0, 0.001953]$ | $h' < 0$ |
| 7 | $\lambda^* = 0.288508386926$ | $(2,+), (4,-)$ | $[0.286555, 0.290462]$ | $h' > 0$, $\mu' > 0$, vertex at $\mu = 1$ |
| 7 | $\lambda^*$ | $(2,+), (5,-)$ | same | $h' < 0$, $\mu' > 0$, vertex at $\mu = 0$ |
| 8 | $\lambda = 0$ | $(2,+), (5,-)$ | $[0, 0.001953]$ | $h' < 0$ |
| 8 | $\lambda^* = 0.397197676620$ | $(2,+), (5,-)$ | $[0.395245, 0.399151]$ | $h' > 0$, $\mu' > 0$, vertex at $\mu = 1$ |
| 8 | $\lambda^*$ | $(3,+), (5,-)$ | same | $h' < 0$, $\mu' > 0$, vertex at $\mu = 0$ |

[CALC] Checker A evaluates 109, 199 and 214 intervals for $M = 5, 7, 8$ (between 86 and 1030 for the other $M$); the smallest certified margin $d^2 - h$ on a bisection piece is $3.3 \cdot 10^{-4}$, $6.8\cdot 10^{-5}$ and $1.1\cdot 10^{-3}$. The checkers print the same table for every $M \in \mathcal M$.

**What each checker establishes.** Both establish, for each $M \in \mathcal M$, statement (L) with the tight points above, Lemma 4's triangle, $d_M > 1$, and the packing of Section 2; they were written separately and differ in frame, parametrization and arithmetic:

- *Checker A* (`proofs/disks/python/check_three.py`, Python `fractions`). Exact layer: the cyclotomic field $\mathbb Q(\zeta_N)$, $N = \operatorname{lcm}(4M, 12)$, with $K$ of circumradius 1 and $v_j = \zeta_M^j$; equalities are identities of reduced field elements, signs come from rational enclosures of $\cos(2\pi j/N)$ (π by Machin's formula with alternating-series bounds, cosine by its Taylor polynomial plus the Lagrange remainder). Interval layer: unit side, $\lambda$ measured from the vertex $v_0$, discriminant $d^2 - \gamma_j^2$, endpoints on the grid $2^{-120}$. It finds the tight points from the triangle, as above.
- *Checker B* (`proofs/disks/ts/check-three.ts`, TypeScript with BigInt). Site frame, half edge $\lbrace (x, -r) : 0 \le x \le 1/2\rbrace$ of the bottom edge (so the vertex is at $x = 1/2$), discriminant $b^2 - c$ with $b = (p - w_j)\cdot\tau_j$, $c = \lvert p - w_j\rvert^2 - d^2$, grid $2^{-160}$, π by Euler's formula $\pi/4 = \arctan\frac12 + \arctan\frac13$. Exact layer: the real field $\mathbb Q(g)$, $g = 2\cos(2\pi/N)$, elements reduced modulo $\Psi_N$ (with $\Phi_N(z) = z^{\varphi(N)/2}\Psi_N(z + 1/z)$), the root $g$ isolated among the roots $2\cos(2\pi j/N)$ of $\Psi_N$ by interval enclosures. It finds the tight points by its own exact enumeration: the $M$ images of the triangle under the symmetries of $K$, and every vertex of them on the half edge. For $M \le 14$ every exact fact is also decided by z3, as a condition on the algebraic number $g$ written as an unreduced term (inverses enter as polynomials whose defining identity $x \cdot x^{-1} = 1$ is itself one of the facts), so z3 has to use $\Psi_N(g) = 0$ itself; see `proofs/disks/z3/three-M<M>.smt2`, all answers `unsat`.

Both checkers also run two negative controls for each $M$: the bisection must fail through a tight point without the local lemma, and must fail somewhere when $d^2$ is lowered by one part in $10^6$ (a radius for which the lemma is false). Both controls fail as required.

The z3 files are re-run by `proofs/disks/python/z3_check.py`, which also runs each file's preamble (the minimal polynomial $\Psi_N(g) = 0$, the isolating interval of $g$ and the definitions) on its own and requires the answer `sat`, so that the `unsat` answers do not come from contradictory assumptions.

**Supplementary check by a different method** (not needed for the status above). [CALC] A third program, `proofs/disks/review/indep_three.py` (Python `fractions`, sharing no code with checkers A and B), bypasses Lemmas 6-8 and the branches. For each $M \in \mathcal M$ it shows directly that every $p \in H$ and $q, q' \in \partial K$ satisfy $\min(\lvert p - q\rvert, \lvert p - q'\rvert, \lvert q - q'\rvert) \le d_M$, which with Lemma 5 and the symmetry reduction above gives $\delta_M \le d_M$. It runs a branch-and-bound over boxes in $(\lambda, \mu, \nu)$ for every pair of edges carrying $q, q'$, in rational fixed-point arithmetic with outward rounding (grid $2^{-100}$); each squared distance is a convex quadratic, so its maximum over a box is attained at a corner. Around each tight configuration (the triangle of Lemma 4 with a vertex on $H$, where all three squared distances equal $d^2$ by Lemma 4) it uses a first-order certificate: on every admissible direction $\Delta$ with $\lVert\Delta\rVert_\infty = 1$ the smallest of the three directional derivatives is at most $-1/4$ (checked on the faces of the unit cube with interval gradients), and the quadratic remainder is at most $4t^2$, so $\min_i f_i - d^2 \le -t/4 + 4t^2 \le 0$ for $t = \lVert\Delta\rVert_\infty \le 1/16$. It succeeds for all twelve values of $M$ (134 to 918 boxes), and its two negative controls ($d^2$ lowered by one part in $10^6$; the local certificates removed) fail as required.

## 7. Multiples of 3

*Proof of Proposition 2.* $K$ lies in its circumdisc $B(O, R_M)$. Let $p_1, p_2, p_3 \in B(O, R_M)$. If some $p_i = O$, then $\lvert p_i - p_j\rvert \le R_M$. Otherwise order the three rays $Op_i$ by angle; the three angular gaps sum to $2\pi$, so two of the points, say $p_1, p_2$, make an angle $\phi \le 2\pi/3$ at $O$, and with $a = \lvert Op_1\rvert$, $b = \lvert Op_2\rvert \le R_M$,

$$
\lvert p_1 - p_2\rvert^2 = a^2 + b^2 - 2ab\cos\phi \le a^2 + b^2 + ab \le 3R_M^2 .
$$

So $\delta_M \le \sqrt3 R_M$. If three points of $K$ are pairwise at distance $\sqrt3 R_M$, none is $O$, and for the pair with the smallest angular gap both inequalities above are equalities: $a = b = R_M$ and $\phi = 2\pi/3$. Then all three gaps equal $2\pi/3$, and the same argument for each pair puts all three points on the circumcircle, at mutual angles $2\pi/3$. The only points of $K$ on its circumcircle are its vertices, so equality requires three vertices at mutual angles $2\pi/3$, which exist if and only if $3 \mid M$ (the vertices $v_0, v_{M/3}, v_{2M/3}$). When $3 \mid M$: $k = M/3$, $\theta_M = \pi/3 + \pi/M$ and $\sin((k+1)\pi/M) = \sin\theta_M$, so $d_M = \sin(\pi/3)/\sin(\pi/M) = \sqrt3 R_M$, and $s_3(M) = t_M + 2\sin(\pi/M)/\sqrt3$ by Lemma 3. $\square$

[CALC] Checker A verifies $d_M = \sqrt3/(2\sin(\pi/M))$ as an identity in $\mathbb Q(\zeta_N)$ for $M = 3, 6, \dots, 24$.

## 8. Remarks outside the proof

- [EST: data/records.json] $0/3/3$ ($1 + \sqrt3$), $0/4/3$ ($1 + (\sqrt6 + \sqrt2)/4$) and $0/6/3$ ($2/\sqrt3$) are recorded as proven ("Trivial" in [Fr]); [CALC] Theorem 1 and Proposition 2 reproduce them.
- [EST: Friedman, Circles in Pentagons] For three circles of radius 1 in a pentagon, Friedman lists $s = 3.015+$, "Found by George Sicherman in July 2012", without a proof; `data/records.json` stores $1.5075+$ (half of it) as `best_known`. [CALC] $2 s_3(5) = 3.015862478266\ldots$, consistent with $3.015+$. Theorem 1 shows that this packing is optimal.
- [EST: Specht, Packomania] Packomania lists three circles in the regular pentagon, heptagon and octagon with radii $0.389795792433$, $0.428969548413$ and $0.435387434219$ (container circumradius 1), not marked proven; [CALC] they agree with $\sin(\pi/M)/s_3(M)$ to $10^{-13}$.
- [CALC] The site's best scores read on 2026-12-06 (`proofs/disks/data/site-values.json`; unchanged since 2026-12-05 for these three) are $1.5079312391330624$ ($0/5/3$), $1.011455803151406$ ($0/7/3$) and $0.8789491893617508$ ($0/8/3$), above $s_3(M)$ by $8.2\cdot10^{-14}$, $5.3\cdot10^{-14}$ and $4.7\cdot10^{-14}$: the site's packings are optimal up to rounding, and none contradicts Theorem 1. The same holds for the other values of $M \le 24$ covered by Theorem 1 or Proposition 2 for which the site has its own score, namely $M = 9, \dots, 21$ and $M = 24$: each site score for $0/M/3$ lies above $s_3(M)$, by between $1.8\cdot10^{-14}$ ($M = 20$) and $4.2\cdot10^{-14}$ ($M = 9$). (For $M = 3, 4, 6$ the site lists no own score, the literature values being proven.)
- No proof of these values for $M = 5, 7, 8$ was found in the literature searched (Friedman's pages, Packomania and the papers they cite, a web search for proofs of three equal circles in regular polygons).
- [CALC] A floating-point search over all classes of edge triples (`proofs/disks/python/explore.py`, not part of the proof) finds the same maxima $\delta_M$ for $M = 5, 7, 8$ to $10^{-14}$, at the configuration of Lemma 4 and its images.
- [SPEC] Theorem 1 probably holds for every $M \ge 4$: the checkers' method needs only $d_M > 1$ and the absence of other tight points, and it succeeded for every $M \le 20$ not divisible by 3.

![The isosceles lemma for M = 7 at its two tight points](figures/disks-three-lemma.svg)

*Lemma 8 for $M = 7$: the circle of radius $d_7$ about $p$ meets $\partial K$, and the two extreme meeting points $q, q'$ are at distance exactly $d_7$ at the two tight points ($p$ a vertex, and $p$ the image of $X$).*

## 9. Statements for formalization

For a Lean 4 / Mathlib formalization, with points in `EuclideanSpace ℝ (Fin 2)`, `K` the convex hull of the vertices $v_j = R_M(\cos(2\pi j/M), \sin(2\pi j/M))$:

1. *Lemma 3* (with [Two disks](disks-two.md#5-statements-for-formalization), items 1-4): three disks fit in side $s$ iff $s > \tan(\pi/M)$ and $\exists p_1 p_2 p_3 \in K$ pairwise at distance $\ge 1/(s - \tan(\pi/M))$; hypotheses $M \ge 3$, $s > 0$.
2. *Lemma 4:* the points $A = v_0$, $X = v_k + \mu_X(v_{k+1} - v_k)$, $Y$ = reflection of $X$ satisfy `dist A X = d_M`, `dist A Y = d_M`, `dist X Y = d_M` and $0 \le \mu_X \le 1$; hypotheses $M \ge 3$, $k = \lfloor M/3 \rfloor$. A formal proof can use the law of sines (`EuclideanGeometry.law_sin`), or the exact identities that checker A verifies in $\mathbb Q(\zeta_N)$.
3. *Lemma 5:* for compact `K` and $p_1, p_2, p_3 \in K$ pairwise $\ge D > 0$, there are $p_i' \in$ `frontier K` pairwise $\ge D$.
4. *Lemma 6:* for the convex polygon $K$ with edges of length 1, $x, y \in K$, `1 < dist x y` → `openSegment ℝ x y ⊆ interior K`.
5. *Lemma 7:* for $p \in$ `frontier K` of a compact convex `K`, $D > 0$, and $u_2, u_3$ unit vectors with $p + Du_i \in K$ and angle $\in (\pi/3, \pi]$: $\exists q, q' \in$ `frontier K` with `dist p q = D`, `dist p q' = D`, `D < dist q q'`.
6. *Lemma 8* for each $M \in \mathcal M$: $\forall p q q' \in$ `frontier K`, `dist p q = d_M → dist p q' = d_M → dist q q' ≤ d_M`. Its formal proof would replay the certificate: the list of branch pairs and rational $\lambda$-intervals (each a finite rational interval computation, checkable by `norm_num` or a verified interval library), the exact identities at the tight points (polynomial identities modulo the cyclotomic polynomial), and the monotonicity arguments (`monotoneOn_of_deriv_nonneg` and the mean value theorem).
7. *Theorem 1* from items 1-6, and *Proposition 2* (elementary).

## 10. How to check

From the repository root:

```sh
python3 proofs/disks/python/check_three.py
npx tsx proofs/disks/ts/check-three.ts
for f in proofs/disks/z3/three-M*.smt2; do z3 "$f"; done
python3 proofs/disks/python/z3_check.py
python3 proofs/disks/review/indep_three.py 4 5 7 8 10 11 13 14 16 17 19 20
python3 proofs/disks/python/figures.py
```

- `check_three.py` (checker A, about 100 s): for every $M \in \mathcal M$, Lemma 4 and the closed form of $d_M$ (identities in $\mathbb Q(\zeta_N)$), $d_M > 1$, the packing of Section 2 (exact), statement (L) with its local lemmas and bisection, the two negative controls, and the comparisons of Section 8; for $M = 3, 6, \dots, 24$, the identity $d_M = \sqrt3 R_M$. `python3 proofs/disks/python/check_three.py 5 7 8` restricts the list.
- `check-three.ts` (checker B, about 40 s, mostly z3): the same statements by its own route (Section 6), writing and running the z3 files for $M \le 14$; `npx tsx proofs/disks/ts/check-three.ts 5 7 8` restricts the list.
- The z3 files can be re-run alone; every answer must be `unsat`. `z3_check.py` (about 40 s) re-runs all of them (two and three disks, 1232 queries) and checks that each preamble alone is `sat`.
- `indep_three.py` (about 30 s) is the supplementary check of Section 6, by a different method.
- `figures.py` redraws the figures (floating point, illustration only).

## 11. References

- [Fr] E. Friedman, *Erich's Packing Center*, Circles in Pentagons and Circles in Hexagons, https://erich-friedman.github.io/packing/cirinpen/ and https://erich-friedman.github.io/packing/cirinhex/ (read 2026-12-05).
- [Sp] E. Specht, *Packomania*, The best known packings of equal circles in a regular pentagon, heptagon, octagon, https://packomania.com/cpt/cpt.html, https://packomania.com/chp/chp.html, https://packomania.com/coc/coc.html (read 2026-12-05).
- [Am] P. Amore, Circle packing in regular polygons, *Physics of Fluids* 35 (2023) 027130, arXiv:2212.12287 (numerical packings; cited by [Sp]).

## 12. Changelog

- **2026-12-06.** First version.
- **2026-12-06 (revision).** Decimal rounding in both checkers now certified (both ends of each enclosure must round alike; the printed values did not change). Proposition 2's identity checked up to $M = 24$; site scores compared for every $M \le 24$ covered by Theorem 1 or Proposition 2; the z3 preambles checked for consistency; the supplementary third check of Section 6 described.

Not yet reviewed by a human mathematician.
