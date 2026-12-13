# One regular polygon in a regular polygon: exact optima

**Abstract.** Let $s(N,M)$ be the smallest side of a regular $M$-gon that holds a regular $N$-gon of side 1. We determine $s(N,M)$ exactly for every ordered pair $N \ne M$ with $3 \le N, M \le 12$ (90 pairs), among them the eleven PolyPack problems 3/7/1, 4/7/1, 5/7/1, 6/7/1, 7/3/1, 7/4/1, 7/5/1, 7/6/1, 8/3/1, 7/8/1 and 8/7/1. For a fixed rotation of the piece, a weighted sum of two or three containment inequalities, with weights that balance the side normals, removes the translation and bounds the container from below (linear-programming duality). By symmetry the rotation may be taken in $[0, \pi/L]$, $L = \operatorname{lcm}(N,M)$; there the bound is a single sinusoid in the rotation, and an interpolation identity reduces it to its values at the two ends of the interval. Each case is then closed by a finite computation with numbers of the cyclotomic field $\mathbb Q(e^{2\pi i/4L})$: one end value is smaller than the other, and an explicit placement attains it. Both computations are carried out in exact arithmetic by two independently written programs. All 90 values agree exactly with the closed forms of Dilworth and Mane [DM10] (as transcribed in [Cy26]) and, for coprime $N, M \ge 5$, with the endpoint formula that Dilworth and Mane conjectured and Cynamon [Cy26] claims to prove.

**Units.** PolyPack's: pieces have side 1, and the score of a polygon container is its side length.

**Status.** Proved in this document; the finite computations of Lemma 6 are checked by two independent exact programs (Section 12). The proof uses no published result. A separate review (2026-12-06) re-derived Lemmas 0 to 4 and Theorem 4, re-ran every check, and confirmed the eleven values of Theorem 1 with a third exact check written without the code of the other two (`proofs/one-piece/review/`); it found no mathematical error, and the one robustness defect it found in a checker is fixed (see the [changelog](#14-changelog)). No outside referee has read the proof.

[EST] Literature status (Section 3). For the 32 pairs with a common divisor, [DM10] gives a complete solution. For the 20 coprime pairs that involve a triangle or a square, among them 3/7, 4/7, 7/3, 7/4 and 8/3, the sources disagree: [Cy26] attributes proofs to [DM10] (and, for the square container, to [Du06]), while [Fi15] states that only conjectural results are known for coprime pairs. [DM10] could not be read here, so this document does not decide whether those 20 values were proved before. The 38 coprime pairs with $N, M \ge 5$ were conjectured in [DM10] and are claimed in Cynamon's preprint [Cy26], which is not refereed.

## Contents

1. [Conventions](#1-conventions)
2. [Results](#2-results)
3. [Literature](#3-literature)
4. [The lower-bound method](#4-the-lower-bound-method)
5. [The certificate theorem](#5-the-certificate-theorem)
6. [The computations](#6-the-computations)
7. [Proof of Theorems 1 to 3](#7-proof-of-theorems-1-to-3)
8. [The certificates of Theorem 1](#8-the-certificates-of-theorem-1)
9. [The 79 further pairs](#9-the-79-further-pairs)
10. [Statements for formalization](#10-statements-for-formalization)
11. [Remarks outside the proof](#11-remarks-outside-the-proof)
12. [How to check](#12-how-to-check)
13. [References](#13-references)
14. [Changelog](#14-changelog)

## 1. Conventions

$e(\alpha) = (\cos\alpha, \sin\alpha)$, and $\langle x, y\rangle$ is the dot product of $\mathbb R^2$, so $\langle e(\alpha), e(\beta)\rangle = \cos(\alpha - \beta)$. Throughout, $N, M \ge 3$ are integers with $N \ne M$, and $L = \operatorname{lcm}(N, M)$.

**PolyPack's poses** ([docs/ARCHITECTURE.md](../ARCHITECTURE.md#conventions)). A piece is a closed regular $N$-gon of side 1, of circumradius $R_N = 1/(2\sin(\pi/N))$; with pose $(x, y, \theta)$ its vertices are $(x,y) + R_N e(\theta + \pi/2 + 2\pi k/N)$, $k = 0, \dots, N-1$. A container is a closed regular $M$-gon of side $s$; with centre $c$ and orientation $\varphi$ its vertex $k$ is $c + \frac{s}{2\sin(\pi/M)} e(\varphi - \pi/2 + \pi/M + 2\pi k/M)$. Its inradius is $s/(2\tan(\pi/M))$. A placement is valid when the piece lies in the container. $s(N, M)$ is the infimum of the sides $s$ of containers that admit a valid placement; Theorem 4 shows that it is attained in every case treated here.

**Normalised problem.** The proofs work with a piece of circumradius 1 and a container centred at the origin with $\varphi = 0$. For $j \in \mathbb Z$ and $k \in \mathbb Z$ put

$$
\varphi_j = -\frac{\pi}{2} + \frac{2\pi j}{M}, \qquad u_j = e(\varphi_j), \qquad v_k(\theta) = e\left(\theta + \frac{\pi}{2} + \frac{2\pi k}{N}\right), \qquad a_{jk}(\theta) = \langle v_k(\theta), u_j \rangle = \cos\left(\theta + \frac{\pi}{2} + \frac{2\pi k}{N} - \varphi_j\right).
$$

Indices of $u$ are taken modulo $M$ and of $v$ modulo $N$. For $\rho \ge 0$ let $C(\rho) = \lbrace x : \langle x, u_j\rangle \le \rho \text{ for } j = 0, \dots, M-1 \rbrace$. This is the regular $M$-gon of inradius $\rho$ centred at the origin with a horizontal bottom side: its side $j$ has outward normal $u_j$ and joins PolyPack's container vertices $j - 1$ and $j$ (the midpoint direction of that side is $-\pi/2 + \pi/M + 2\pi(j-1)/M + \pi/M = \varphi_j$). For $t \in \mathbb R^2$ and $\theta \in \mathbb R$, $K(t, \theta)$ is the convex hull of the points $t + v_k(\theta)$: the regular $N$-gon of circumradius 1 with centre $t$ and rotation $\theta$.

**Feasibility.** A triple $(t, \theta, \rho)$ is *feasible* if $\langle t + v_k(\theta), u_j\rangle \le \rho$ for all $j, k$. Let $\rho_1(N, M)$ be the infimum of the $\rho$ for which some $(t, \theta, \rho)$ is feasible. A pair $(j, k)$ is a *contact* of a feasible triple when equality holds; it means that vertex $k$ of the piece lies on the line of side $j$.

**Labels.** As in [docs/RECORDS.md](../RECORDS.md): [EST] marks a statement taken from a cited source, [CALC] a computed remark outside the proofs. Nothing in the proofs depends on a remark so labelled.

## 2. Results

**Theorem 1.** For the eleven pairs of Table 1, $s(N, M)$ is the value given there (decimals in Table 2). It is attained with the piece at the rotation $\theta^*$ of Table 2 and the container centred at the origin with $\varphi = 0$; the piece's centre is given in Table 4 (Section 8).

Table 1. Closed forms of $s(N, M)$; $\rho^*$ is the inradius of the optimal container for a piece of circumradius 1 (Section 5), and $s(N, M) = \rho^* \tan(\pi/M)/\sin(\pi/N)$.

| Problem | $\rho^*$ | $s(N, M)$ | literature |
|---|---|---|---|
| 3/7/1 | $\dfrac{\cos\frac{\pi}{7}\left(\cos\frac{\pi}{21} + \cos\frac{2\pi}{7}\right)}{\cos\frac{\pi}{7} + \cos\frac{2\pi}{7}}$ | $\dfrac{2\sin\frac{\pi}{7}\left(\cos\frac{\pi}{21} + \cos\frac{2\pi}{7}\right)}{\sqrt3\left(\cos\frac{\pi}{7} + \cos\frac{2\pi}{7}\right)}$ | [DM10] |
| 4/7/1 | $\dfrac{\cos\frac{\pi}{7}\cos\frac{\pi}{28}}{\left(1 + \sin\frac{\pi}{14}\right)\left(\cos\frac{\pi}{14} - \sin\frac{\pi}{14}\right)}$ | $\dfrac{\sqrt2\sin\frac{\pi}{7}\cos\frac{\pi}{28}}{\left(1 + \sin\frac{\pi}{14}\right)\left(\cos\frac{\pi}{14} - \sin\frac{\pi}{14}\right)}$ | [DM10] |
| 5/7/1 | $\dfrac{\cos\frac{3\pi}{7}\cos\frac{3\pi}{35} + \cos\frac{2\pi}{7}\cos\frac{\pi}{35}}{\cos\frac{3\pi}{7} + \cos\frac{2\pi}{7}}$ | $\dfrac{\tan\frac{\pi}{7}}{\sin\frac{\pi}{5}} \rho^*$ | [Cy26] |
| 6/7/1 | $\dfrac{\cos\frac{3\pi}{7}\cos\frac{5\pi}{42} + \cos\frac{2\pi}{7}\cos\frac{\pi}{14}}{\cos\frac{3\pi}{7} + \cos\frac{2\pi}{7}}$ | $2\tan\frac{\pi}{7} \rho^*$ | [Cy26] |
| 7/3/1 | $\dfrac{\cos\frac{\pi}{7} + 2\cos\frac{\pi}{21}}{3}$ | $\dfrac{\cos\frac{\pi}{7} + 2\cos\frac{\pi}{21}}{\sqrt3\sin\frac{\pi}{7}}$ | [DM10] |
| 7/4/1 | $\cos\frac{\pi}{14}\cos\frac{\pi}{28}$ | $\dfrac{\cos\frac{\pi}{28}}{2\sin\frac{\pi}{14}}$ | [DM10] |
| 7/5/1 | $\dfrac{\cos\frac{2\pi}{5}\cos\frac{3\pi}{35} + \cos\frac{\pi}{5}\cos\frac{\pi}{35}}{\cos\frac{2\pi}{5} + \cos\frac{\pi}{5}}$ | $\dfrac{\tan\frac{\pi}{5}}{\sin\frac{\pi}{7}} \rho^*$ | [Cy26] |
| 7/6/1 | $\cos\frac{\pi}{14}\cos\frac{\pi}{42}$ | $\dfrac{\cos\frac{\pi}{42}}{2\sqrt3\sin\frac{\pi}{14}}$ | [Cy26] |
| 8/3/1 | $\dfrac{\cos\frac{\pi}{8} + 2\cos\frac{\pi}{24}}{3}$ | $\dfrac{\cos\frac{\pi}{8} + 2\cos\frac{\pi}{24}}{\sqrt3\sin\frac{\pi}{8}}$ | [DM10] |
| 7/8/1 | $\cos\frac{\pi}{14}\cos\frac{\pi}{56}$ | $\dfrac{\tan\frac{\pi}{8}\cos\frac{\pi}{56}}{2\sin\frac{\pi}{14}}$ | [Cy26] |
| 8/7/1 | $\dfrac{\cos\frac{3\pi}{7}\cos\frac{5\pi}{56} + \cos\frac{2\pi}{7}\cos\frac{3\pi}{56}}{\cos\frac{3\pi}{7} + \cos\frac{2\pi}{7}}$ | $\dfrac{\tan\frac{\pi}{7}}{\sin\frac{\pi}{8}} \rho^*$ | [Cy26] |

Table 2. Decimal values of $s(N, M)$ and the optimal rotation $\theta^*$.

| Problem | $s(N, M)$ | $\theta^*$ |
|---|---|---|
| 3/7/1 | 0.52988118434382435303 | $0$ |
| 4/7/1 | 0.66288757496874342158 | $\pi/28$ |
| 5/7/1 | 0.80910705500335629666 | $0$ |
| 6/7/1 | 0.92784078368222746357 | $\pi/42$ |
| 7/3/1 | 3.83046875460983199977 | $0$ |
| 7/4/1 | 2.23285106759512667149 | $\pi/28$ |
| 7/5/1 | 1.65295298136983250544 | $0$ |
| 7/6/1 | 1.29366678114990417194 | $0$ |
| 8/3/1 | 4.38541068168007261055 | $\pi/24$ |
| 7/8/1 | 0.92926521667966754549 | $\pi/56$ |
| 8/7/1 | 1.23237549837596167671 | $\pi/56$ |

The decimals are rounded to 20 places from rigorous enclosures of width below $10^{-40}$. The column "literature" names the published source of the closed form: [DM10] for the triangle and square cases (as transcribed in [Cy26]), and [Cy26] for the endpoint formula of the coprime pairs with $N, M \ge 5$. Whether [DM10] proves the coprime triangle and square cases is not settled here (Section 3). The theorems do not depend on it.

The expressions for $s(N,M)$ follow from those for $\rho^*$ by $\sin\frac{\pi}{3} = \frac{\sqrt3}{2}$, $\tan\frac{\pi}{3} = \sqrt3$, $\tan\frac{\pi}{6} = \frac{1}{\sqrt3}$, $\sin\frac{\pi}{4} = \frac{1}{\sqrt2}$, $\sin\frac{\pi}{6} = \frac12$ and $\sin\frac{\pi}{7} = 2\sin\frac{\pi}{14}\cos\frac{\pi}{14}$.

**Theorem 2.** For the 19 further ordered pairs $N \ne M$ with $3 \le N, M \le 8$, $s(N, M)$ is the value in Table 5 (Section 9). Each agrees with the value that PolyPack's records hold as proven, to the digits printed there.

**Theorem 3.** For the 60 ordered pairs $N \ne M$ with $3 \le N, M \le 12$ and $\max(N, M) \ge 9$, $s(N, M)$ is the value in Table 6 (Section 9).

Figure 1 shows the eleven optimal placements of Theorem 1. Each has exactly four contacts (red); the sides used by the lower-bound certificate are drawn thick.

![The eleven optimal placements of Theorem 1](figures/one-piece-optima.svg)

## 3. Literature

[EST] The problem is Croft's: the largest regular $n$-gon that fits in a regular $m$-gon. For one piece it is PolyPack's problem after scaling, with $m = M$ (container) and $n = N$ (piece), as in Cynamon [Cy26]; Dilworth and Mane [DM10] use the letters the other way round.

- **Dilworth and Mane** [DM10]. Their summary (zbMATH, Zbl 1231.68264) reads: "We show that the optimal polygons are concentric if and only if gcd$(m, n) > 1$. Our principal result is a complete solution for the case where $m$ and $n$ share a common divisor. For the case of coprime $m$ and $n$, we present partial results and a conjecture for the general solution." So the 32 pairs with $\gcd(N, M) > 1$ are settled there, with $\rho^* = \cos(\pi/L)$. According to [Cy26, Appendix A], the partial results include closed forms with proofs for the coprime cases where the piece is a triangle or a square or the container is a triangle, and, crediting Dureisseix [Du06], where the container is a square. For coprime $N, M \ge 5$ they give two candidate configurations at the ends of the fundamental interval and conjecture that the better one is optimal (their Section 9).
- **Firsching** [Fi15, Section 1] gives a different account: "the size of the largest copy of P inside Q is known if and only if n and m share a common prime factor. If they are coprime only conjectural results are known; see the article by Dilworth and Mane, [DM10]." He checked the conjecture of Dilworth and Mane numerically, to $10^{-10}$, for every coprime pair with $m, n \le 120$. This is not a proof.
- **The two accounts disagree** about the 20 coprime pairs that involve a triangle or a square, among them five pairs of Theorem 1: 3/7, 4/7, 7/3, 7/4 and 8/3. [DM10] itself was not read here (it is not openly available), so this document does not decide which account is right. Either way, the theorems below rest only on Sections 4 to 7. The other six pairs of Theorem 1 are coprime with $N, M \ge 5$, and no refereed proof of them is known to us.
- **Cynamon** [Cy26] (Zenodo preprint, version 1.0.0, 30 October 2026, not refereed) claims a proof of the Dilworth–Mane conjecture for all coprime $N, M \ge 5$, and so, with [DM10], the exact optimum for every pair. The proof uses the same linear-programming duality as Lemma 3 below ("balanced three-constraint certificates"), followed by a general argument for all $N, M$. Its worked example is the hexagon in the heptagon, our 6/7/1, with $\rho^* = \mathcal B_{3,5} = 0.9633406200\ldots$.
- PolyPack's records ([docs/RECORDS.md](../RECORDS.md)) hold, for the heptagon problems, the numerical values of Berthold, Kamp, Mexi, Pokutta and Polik [BKMPP], marked best known; for 8/3/1, Friedman's 4.38541+ ("Found by Jonathan Viquerat in May 2026"); for the 19 pairs of Theorem 2, Friedman's values marked "Trivial".

*Source check.* Of [DM10], only its summary was read. Its formulas, and the itemised list of what it proves, are taken from [Cy26] (Appendix A: the equations and propositions of [DM10] for each case). The full LaTeX source of [Cy26] was read, and Sections 1 and 4 of the arXiv version of [Fi15]. The checkers compare every value of Theorems 1 to 3 with these formulas (Section 6, item C4); they agree exactly. That agreement identifies the values. It does not show what [DM10] proves.

This document does not use [DM10] or [Cy26]: Theorems 1 to 3 rest only on Sections 4 to 7. What is new here, relative to [Cy26], is a proof that is local to each pair: a finite certificate, checked twice in exact arithmetic, instead of a general argument.

## 4. The lower-bound method

**Lemma 0 (normal form).** A regular $M$-gon of side $s$ holds a regular $N$-gon of side 1 if and only if $(t, \theta, \rho)$ is feasible for some $t, \theta$, where $\rho = s/(2R_N\tan(\pi/M))$. Hence $s(N, M) = 2R_N\tan(\pi/M)\rho_1(N, M) = \rho_1(N,M)\tan(\pi/M)/\sin(\pi/N)$, and a feasible $(t, \theta, \rho)$ gives the valid PolyPack placement with piece pose $(R_N t, \theta)$ in the container of side $2R_N\tan(\pi/M)\rho$, centre $0$ and $\varphi = 0$.

*Proof.* Any two regular $M$-gons of the same side are images of each other under a rotation followed by a translation, and such a map takes a regular $N$-gon of side 1 to a regular $N$-gon of side 1. So we may take the container to be the one with centre $0$ and $\varphi = 0$, which is $R_N C(\rho)$ with $\rho$ as stated (its inradius is $s/(2\tan(\pi/M))$). Scaling by $1/R_N$ turns the piece into a regular $N$-gon of circumradius 1, whose vertices are $t + e(\beta + 2\pi k/N)$ for some $t$ and $\beta$; this is $K(t, \beta - \pi/2)$. By Lemma 1, $K(t, \theta) \subseteq C(\rho)$ if and only if $(t, \theta, \rho)$ is feasible. $\square$

**Lemma 1 (vertex test).** $K(t, \theta) \subseteq C(\rho)$ if and only if $(t, \theta, \rho)$ is feasible.

*Proof.* $C(\rho)$ is an intersection of half-planes, hence convex, so it contains the convex hull of any of its subsets. Conversely, the points $t + v_k(\theta)$ belong to $K(t, \theta)$. $\square$

**Lemma 2 (symmetry).** If $(t, \theta, \rho)$ is feasible, so are

- (a) $(t, \theta + 2\pi/N, \rho)$;
- (b) $(Qt, \theta + 2\pi/M, \rho)$, where $Q$ is the rotation by $2\pi/M$ about the origin;
- (c) $(\sigma t, -\theta, \rho)$, where $\sigma(x, y) = (-x, y)$.

Consequently some $(t', \theta', \rho)$ with $0 \le \theta' \le \pi/L$ is feasible.

*Proof.* (a) $v_k(\theta + 2\pi/N) = v_{k+1}(\theta)$, so the inequalities are the same. (b) $Q v_k(\theta) = v_k(\theta + 2\pi/M)$ and $Q u_j = u_{j+1}$; as $Q$ preserves dot products, $\langle Qt + v_k(\theta + 2\pi/M), u_{j+1}\rangle = \langle t + v_k(\theta), u_j\rangle$, and $j \mapsto j + 1$ permutes the sides. (c) $\sigma e(\alpha) = e(\pi - \alpha)$, so $\sigma v_k(\theta) = e(-\theta + \pi/2 - 2\pi k/N) = v_{-k}(-\theta)$ and $\sigma u_j = e(3\pi/2 - 2\pi j/M) = u_{-j}$; as $\sigma$ preserves dot products, $\langle \sigma t + v_{-k}(-\theta), u_{-j}\rangle = \langle t + v_k(\theta), u_j \rangle$.

Let $g = \gcd(N, M)$. As $\gcd(M/g, N/g) = 1$ there are integers $a, b$ with $aM/g + bN/g = 1$, so $a \cdot 2\pi/N + b \cdot 2\pi/M = 2\pi(aM + bN)/(NM) = 2\pi g/(NM) = 2\pi/L$. The operations (a) and (b) can be repeated, and their inverses are repeats ($N - 1$ times (a), $M - 1$ times (b)); so $\theta$ can be changed by any integer multiple of $2\pi/L$, keeping feasibility. Choose the multiple that puts $\theta$ in $[0, 2\pi/L)$. If then $\theta > \pi/L$, apply (c) and shift by $2\pi/L$: the new rotation $2\pi/L - \theta$ lies in $(0, \pi/L)$. $\square$

**Lemma 3 (balanced bound).** Let $r \ge 1$, $j_1, \dots, j_r \in \mathbb Z$, $k_1, \dots, k_r \in \mathbb Z$ and $\lambda_1, \dots, \lambda_r \ge 0$ with $S = \sum_i \lambda_i > 0$ and $\sum_i \lambda_i u_{j_i} = 0$. Put

$$
g(\theta) = \frac{1}{S}\sum_{i=1}^r \lambda_i a_{j_i k_i}(\theta).
$$

If $(t, \theta, \rho)$ is feasible, then $\rho \ge g(\theta)$.

*Proof.* Multiply the inequality $\langle t, u_{j_i}\rangle + a_{j_i k_i}(\theta) \le \rho$ by $\lambda_i \ge 0$ and add: $\langle t, \sum_i \lambda_i u_{j_i}\rangle + S g(\theta) \le S\rho$, and the first term is 0. $\square$

The weights used below are of two kinds.

- *Antipodal pair* ($M$ even): $j_2 = j_1 + M/2$, $\lambda_1 = \lambda_2 = 1$. Then $u_{j_2} = -u_{j_1}$, and $g$ is half the width of the piece in direction $u_{j_1}$ measured between two chosen vertices.
- *Triple*: $0 \le a < b < c \le M - 1$ with $b - a$, $c - b$ and $M - c + a$ all less than $M/2$, $\lambda_a = \sin(\varphi_c - \varphi_b)$, $\lambda_b = \sin(\varphi_a - \varphi_c)$, $\lambda_c = \sin(\varphi_b - \varphi_a)$. The three angles are $2\pi(c-b)/M$, $2\pi(M - c + a)/M - 2\pi$ and $2\pi(b-a)/M$, each in $(0, \pi)$ modulo $2\pi$, so the weights are positive; and $\sin(\gamma - \beta)e(\alpha) + \sin(\alpha - \gamma)e(\beta) + \sin(\beta - \alpha)e(\gamma) = 0$ for all $\alpha, \beta, \gamma$ (expand both coordinates with the addition formulas), so they balance.

**Lemma 4 (interpolation).** Let $A, B \in \mathbb R$, $h(\theta) = A\cos\theta + B\sin\theta$, $0 < w < \pi$ and $c \ge 0$. If $h(0) \ge c$ and $h(w) \ge c$, then $h(\theta) \ge c$ for all $\theta \in [0, w]$.

*Proof.* For all $\theta$,

$$
\sin w \cdot h(\theta) = \sin(w - \theta) h(0) + \sin\theta \cdot h(w).
$$

Both sides are of the form $A'\cos\theta + B'\sin\theta$ (expand $\sin(w - \theta)$), and they agree at $\theta = 0$ and at $\theta = w$. A function $A'\cos\theta + B'\sin\theta$ that vanishes at $0$ and at $w$ has $A' = 0$ and $B'\sin w = 0$, so it is zero, because $\sin w > 0$. For $\theta \in [0, w]$ both $\sin(w - \theta)$ and $\sin\theta$ are $\ge 0$, so

$$
\sin w \cdot h(\theta) \ge c\left(\sin(w - \theta) + \sin\theta\right) = 2c\sin\tfrac{w}{2}\cos\left(\tfrac{w}{2} - \theta\right) \ge 2c\sin\tfrac{w}{2}\cos\tfrac{w}{2} = c\sin w,
$$

since $\lvert w/2 - \theta\rvert \le w/2 < \pi/2$, the cosine is even and decreasing on $[0, \pi]$, and $c\sin(w/2) \ge 0$. Divide by $\sin w > 0$. $\square$

The function $g$ of Lemma 3 has the form of Lemma 4: each $a_{jk}(\theta) = \cos(\theta + \gamma_{jk})$ with a constant $\gamma_{jk}$, and $\cos(\theta + \gamma) = \cos\gamma\cos\theta - \sin\gamma\sin\theta$.

## 5. The certificate theorem

Let $w = \pi/L$. A *certificate* for $(N, M)$ consists of

- an end $\theta^* \in \lbrace 0, w\rbrace$, the other end being $\theta^\circ$;
- a balanced support $(j_i, k_i, \lambda_i)_{i \le r}$ as in Lemma 3, defining $g$;
- two *pins* $(j'_1, k'_1)$, $(j'_2, k'_2)$ with $\sin(\varphi_{j'_2} - \varphi_{j'_1}) \ne 0$.

Put $\rho^* = g(\theta^*)$ and let $t^*$ be the solution of the two linear equations $\langle t, u_{j'_i}\rangle = \rho^* - a_{j'_i k'_i}(\theta^*)$, $i = 1, 2$:

$$
t^* = \frac{1}{\sin(\varphi_{j'_2} - \varphi_{j'_1})}\Big( (\rho^* - a_1)\sin\varphi_{j'_2} - (\rho^* - a_2)\sin\varphi_{j'_1}, \quad (\rho^* - a_2)\cos\varphi_{j'_1} - (\rho^* - a_1)\cos\varphi_{j'_2} \Big), \qquad a_i = a_{j'_i k'_i}(\theta^*).
$$

**Theorem 4 (certificate theorem).** Suppose that

- (i) $g(\theta^\circ) \ge g(\theta^*) \ge 0$, and
- (ii) $(t^*, \theta^*, \rho^*)$ is feasible.

Then $\rho_1(N, M) = \rho^*$, the infimum is attained at $(t^*, \theta^*)$, and $s(N, M) = \rho^*\tan(\pi/M)/\sin(\pi/N)$, attained by the PolyPack placement with piece pose $(R_N t^*, \theta^*)$ and the container of that side with centre $0$ and $\varphi = 0$.

*Proof.* By (ii), $\rho_1 \le \rho^*$. Let $(t, \theta, \rho)$ be feasible. By Lemma 2 some $(t', \theta', \rho)$ with $\theta' \in [0, w]$ is feasible, and by Lemma 3, $\rho \ge g(\theta')$. By (i), $g(0) \ge \rho^*$ and $g(w) \ge \rho^*$, and $\rho^* \ge 0$; Lemma 4 with $h = g$ and $c = \rho^*$ gives $g(\theta') \ge \rho^*$. So $\rho \ge \rho^*$, hence $\rho_1 = \rho^*$, attained. The rest is Lemma 0. $\square$

All the numbers in (i) and (ii) are explicit: sines and cosines of integer multiples of $\pi/(2L)$, combined by finitely many field operations. With $\zeta = e^{2\pi i/n}$, $n = 4L$, they all lie in the cyclotomic field $\mathbb Q(\zeta)$: $\cos(m\pi/2L) = (\zeta^m + \zeta^{-m})/2$ and $\sin(m\pi/2L) = (\zeta^m - \zeta^{-m})/(2i)$ with $i = \zeta^{L}$. Conditions (i) and (ii) are therefore finitely many sign conditions on elements of $\mathbb Q(\zeta)$ (Section 6).

## 6. The computations

**Lemma 6 (computational).** For each of the 90 certificates in `proofs/one-piece/certificates.json` (the eleven of Theorem 1 are printed in Section 8), with the weights of Lemma 3:

- **(C1)** the weights are positive and $\sum_i \lambda_i u_{j_i} = 0$;
- **(C2)** $S > 0$, $g(\theta^*) > 0$ and $g(\theta^\circ) > g(\theta^*)$;
- **(C3)** $\langle t^*, u_j\rangle + a_{jk}(\theta^*) \le \rho^*$ for all $j < M$ and $k < N$, with equality exactly for the contacts listed in the certificate;
- **(C4)** $\rho^*$ equals the published closed form of its case ([DM10] as transcribed in [Cy26], or the endpoint formula $B_{\mathrm G}$ of [Cy26] for coprime $N, M \ge 5$, where the other endpoint candidate is strictly larger), and, for the eleven pairs of Theorem 1, the expressions for $\rho^*$ and $s(N, M)$ in Table 1.

(C1) to (C3) are the hypotheses of Theorem 4 (with (C2) giving (i), and (C3) giving (ii) and the contacts). (C4) is not used by the proof; it identifies the values.

**How the computations are done.** Every equality is an identity of elements of $\mathbb Q(\zeta)$; every inequality is a sign of a real element of $\mathbb Q(\zeta)$, decided by a rigorous enclosure with rational endpoints that excludes 0. Floating point is not used for any of them. Two programs do this independently:

- `proofs/one-piece/check_one_piece.py` (Python standard library). It represents $\mathbb Q(\zeta)$ as $\mathbb Q[x]/\Phi_n(x)$, with $\Phi_n$ computed by recursive division of $x^n - 1$, and follows the formulation above: angles as integers in units of $\pi/(2L)$, the weights of Lemma 3, $t^*$ by the formula of Section 5 with denominators cleared, every slack $\rho^* - \langle t^* + v_k(\theta^*), u_j\rangle$ times $S\sin(\varphi_{j'_2} - \varphi_{j'_1})$. A real element $\sum_m c_m\zeta^m$ (reality is checked by comparing it with its complex conjugate in the field) is enclosed by $\sum_m c_m\cos(2\pi m/n)$, each cosine enclosed by its Taylor polynomial with the Lagrange remainder plus the width of the argument interval, and $\pi$ by Machin's formula $\pi = 16\arctan\frac15 - 4\arctan\frac{1}{239}$ with alternating-series bounds; all with outward-rounded dyadic rationals. Precision doubles until the sign is decided. It checks (C4) as identities in the field: for the published formulas, and for the expressions for $\rho^*$ in Table 1; the expressions for $s(N, M)$ in Table 1 are compared with the certified value to $10^{-40}$ by rigorous intervals (a transcription check; their equality is the elementary derivation in Section 2).
- `proofs/one-piece/check-one-piece.ts` (TypeScript, BigInt only). It represents the plane as $\mathbb Q(\zeta) \subset \mathbb C$, computes $\Phi_n$ by the Möbius product $\prod_{d \mid n}(x^d - 1)^{\mu(n/d)}$, and uses a different formulation: the container is built from PolyPack's vertex formula ($W_k = e(-\pi/2 + \pi/M + 2\pi k/M)$, scaled), the outward normal of side $j$ is $\nu_j = -i(W_j - W_{j-1})$, the triple weights are cross products $\lambda_a = \nu_b \times \nu_c$, $\lambda_b = \nu_c \times \nu_a$, $\lambda_c = \nu_a \times \nu_b$ (positive multiples of the weights above), the translation solves the pin equations in complex form, and containment is tested for every side and every piece vertex $q$ by the sign of $(W_j - W_{j-1}) \times (q - W_{j-1})$, after clearing denominators by a common real scale (which multiplies every cross product by a positive square). Signs are decided by evaluating $\sum_m c_m\zeta^m$ in complex fixed-point interval arithmetic with outward rounding, from an enclosure of $\zeta$ obtained from the alternating Taylor series of $\cos$ and $\sin$ at $2\pi/n$ and $\pi/4 = \arctan\frac12 + \arctan\frac13$. It also checks that the pins hold with equality, the identities for $\rho^*$ of Table 1 (in its own formulation, $\rho^* = r^*\cos(\pi/M)$ with $r^*$ the circumradius), and compares its enclosure of $s(N, M)$ with the Python one.

Both programs first check that a certificate is well formed (integer indices in range, $\theta^*$ one of the two ends) and then reject corrupted certificates (`proofs/one-piece/negative_tests.py`: the end $\theta^*$ swapped, $\theta^*$ not an end of the interval, a certificate vertex or a pin replaced, a contact added or removed, an unbalanced triple, another antipodal pair, a side index out of range, a wrong $L$). Every check of the Python program raises an error explicitly; it uses no `assert` statement, so its verdict is the same under `python3 -O`, and the negative tests run it both ways. For the 90 certificates the Python checker takes about 20 seconds and the TypeScript checker about 3.

## 7. Proof of Theorems 1 to 3

For each pair, Lemma 6 (C1) to (C3) gives the hypotheses of Theorem 4 for the certificate in `proofs/one-piece/certificates.json`: the support is a triple or antipodal pair of Lemma 3 with positive balanced weights (C1), (i) holds strictly (C2), and (ii) holds (C3). Theorem 4 gives $s(N, M) = \rho^*\tan(\pi/M)/\sin(\pi/N)$ with $\rho^* = g(\theta^*)$, attained at $(t^*, \theta^*)$. The closed forms and decimals of Tables 1, 5 and 6 are those of $\rho^*$ and $s(N, M)$ by Lemma 6 (C4) and the enclosures. $\square$

Every certificate has a strict margin in (C2), so the other end $\theta^\circ$ is never optimal. The proof does not show that the optimal placement is unique.

## 8. The certificates of Theorem 1

Sides are numbered as in Section 1 (side $j$ has outward normal at angle $-90° + 360° j/M$ and joins PolyPack's container vertices $j - 1$ and $j$; side 0 is the bottom side), piece vertices as in PolyPack's pose formula (vertex $k$ at angle $\theta + 90° + 360° k/N$ from the centre).

Table 3. Lower-bound certificates. The support lists $(j_i, k_i)$; the weights and the values $a_{j_i k_i}(\theta^*)$ are in the same order, so that $\rho^* = \sum_i \lambda_i a_{j_i k_i}(\theta^*)/\sum_i\lambda_i$. The margin is $g(\theta^\circ) - g(\theta^*)$ converted to the score, $\left(g(\theta^\circ) - g(\theta^*)\right)\tan(\pi/M)/\sin(\pi/N)$.

| Problem | $L$ | $\theta^*$ | support $(j, k)$ | weights $\lambda$ | $a_{jk}(\theta^*)$ | margin |
|---|---|---|---|---|---|---|
| 3/7/1 | 21 | $0$ | (1, 2), (4, 0), (6, 1) | $\sin\tfrac{4\pi}{7}$, $\sin\tfrac{4\pi}{7}$, $\sin\tfrac{6\pi}{7}$ | $\cos\tfrac{\pi}{21}$, $\cos\tfrac{\pi}{7}$, $\cos\tfrac{\pi}{21}$ | 5.99e-03 |
| 4/7/1 | 28 | $\pi/28$ | (0, 2), (2, 3), (5, 1) | $\sin\tfrac{6\pi}{7}$, $\sin\tfrac{4\pi}{7}$, $\sin\tfrac{4\pi}{7}$ | $\cos\tfrac{\pi}{28}$, $\cos\tfrac{\pi}{28}$, $\cos\tfrac{3\pi}{28}$ | 4.19e-03 |
| 5/7/1 | 35 | $0$ | (1, 3), (2, 4), (5, 1) | $\sin\tfrac{6\pi}{7}$, $\sin\tfrac{6\pi}{7}$, $\sin\tfrac{2\pi}{7}$ | $\cos\tfrac{3\pi}{35}$, $\cos\tfrac{\pi}{35}$, $\cos\tfrac{\pi}{35}$ | 3.27e-03 |
| 6/7/1 | 42 | $\pi/42$ | (1, 4), (2, 5), (5, 1) | $\sin\tfrac{6\pi}{7}$, $\sin\tfrac{6\pi}{7}$, $\sin\tfrac{2\pi}{7}$ | $\cos\tfrac{\pi}{14}$, $\cos\tfrac{5\pi}{42}$, $\cos\tfrac{\pi}{14}$ | 9.44e-04 |
| 7/3/1 | 21 | $0$ | (0, 3), (1, 6), (2, 1) | $\sin\tfrac{2\pi}{3}$, $\sin\tfrac{2\pi}{3}$, $\sin\tfrac{2\pi}{3}$ | $\cos\tfrac{\pi}{7}$, $\cos\tfrac{\pi}{21}$, $\cos\tfrac{\pi}{21}$ | 4.33e-02 |
| 7/4/1 | 28 | $\pi/28$ | (1, 5), (3, 2) | $1$, $1$ | $\cos\tfrac{\pi}{28}$, $\cos\tfrac{3\pi}{28}$ | 1.41e-02 |
| 7/5/1 | 35 | $0$ | (1, 5), (2, 6), (4, 2) | $\sin\tfrac{4\pi}{5}$, $\sin\tfrac{4\pi}{5}$, $\sin\tfrac{2\pi}{5}$ | $\cos\tfrac{\pi}{35}$, $\cos\tfrac{3\pi}{35}$, $\cos\tfrac{\pi}{35}$ | 6.68e-03 |
| 7/6/1 | 42 | $0$ | (2, 6), (5, 2) | $1$, $1$ | $\cos\tfrac{\pi}{21}$, $\cos\tfrac{2\pi}{21}$ | 3.63e-03 |
| 8/3/1 | 24 | $\pi/24$ | (0, 4), (1, 7), (2, 1) | $\sin\tfrac{2\pi}{3}$, $\sin\tfrac{2\pi}{3}$, $\sin\tfrac{2\pi}{3}$ | $\cos\tfrac{\pi}{24}$, $\cos\tfrac{\pi}{8}$, $\cos\tfrac{\pi}{24}$ | 3.78e-02 |
| 7/8/1 | 56 | $\pi/56$ | (2, 5), (6, 2) | $1$, $1$ | $\cos\tfrac{3\pi}{56}$, $\cos\tfrac{5\pi}{56}$ | 1.46e-03 |
| 8/7/1 | 56 | $\pi/56$ | (2, 6), (5, 2), (6, 3) | $\sin\tfrac{2\pi}{7}$, $\sin\tfrac{6\pi}{7}$, $\sin\tfrac{6\pi}{7}$ | $\cos\tfrac{3\pi}{56}$, $\cos\tfrac{5\pi}{56}$, $\cos\tfrac{3\pi}{56}$ | 7.06e-04 |

For example, for 7/4/1 the certificate is the width of the heptagon in the horizontal direction (sides 1 and 3 of the square are its right and left sides): at $\theta^* = \pi/28$ the horizontal half-width between vertices 5 and 2 is $\frac12\left(\cos\frac{\pi}{28} + \cos\frac{3\pi}{28}\right) = \cos\frac{\pi}{14}\cos\frac{\pi}{28}$, and at $\theta = 0$ the same two vertices give a larger value. Lemma 4 then bounds the half-width from below on the whole interval, and Lemma 2 extends this to every rotation. For the triples, $g$ is a weighted average of the extents of the piece in three directions.

Table 4. Optimal placements. The pins define $t^*$ (Section 5); the contacts are all pairs (side $j$, vertex $k$) with equality in (C3). The centre $(x, y) = R_N t^*$ is in PolyPack units (piece side 1, container of side $s(N,M)$ centred at the origin, $\varphi = 0$, piece rotation $\theta^*$ from Table 2). The last column is the smallest slack $\rho^* - \langle t^* + v_k(\theta^*), u_j\rangle$ over the other pairs, for the piece of circumradius 1.

| Problem | pins | contacts | $x$ | $y$ | other slack $\ge$ |
|---|---|---|---|---|---|
| 3/7/1 | (1, 2), (4, 0) | (1, 2), (3, 0), (4, 0), (6, 1) | 0.000000000000 | 0.033275500540 | 0.2070 |
| 4/7/1 | (0, 2), (2, 3) | (0, 2), (2, 3), (4, 0), (5, 1) | -0.018070227662 | 0.014410525691 | 0.1193 |
| 5/7/1 | (1, 3), (2, 4) | (1, 3), (2, 4), (5, 1), (6, 2) | 0.000000000000 | -0.032187004798 | 0.1206 |
| 6/7/1 | (1, 4), (2, 5) | (1, 4), (2, 5), (4, 0), (5, 1) | 0.022593549219 | 0.046915988378 | 0.0130 |
| 7/3/1 | (0, 3), (1, 6) | (0, 3), (0, 4), (1, 6), (2, 1) | 0.000000000000 | -0.067500385012 | 0.2557 |
| 7/4/1 | (1, 5), (0, 3) | (0, 3), (1, 5), (2, 0), (3, 2) | -0.028710962807 | -0.028710962807 | 0.0971 |
| 7/5/1 | (1, 5), (2, 6) | (1, 5), (2, 6), (3, 1), (4, 2) | 0.000000000000 | 0.032994894467 | 0.1147 |
| 7/6/1 | (2, 6), (1, 5) | (1, 5), (2, 6), (4, 1), (5, 2) | 0.000000000000 | -0.038325958593 | 0.0054 |
| 8/3/1 | (0, 4), (1, 7) | (0, 4), (1, 6), (1, 7), (2, 1) | 0.050967532832 | 0.029426118800 | 0.1980 |
| 7/8/1 | (2, 5), (1, 4) | (1, 4), (2, 5), (5, 1), (6, 2) | -0.014378100816 | -0.034711805990 | 0.0050 |
| 8/7/1 | (2, 6), (5, 2) | (2, 6), (3, 7), (5, 2), (6, 3) | -0.016721018740 | 0.034721553186 | 0.0074 |

The decimals of $x$ and $y$ are rounded to 12 places; the exact centre is $R_N t^*$ with $t^*$ the closed form of Section 5. When $\theta^* = 0$, $x = 0$ exactly (the first coordinate of $t^*$ is checked to be 0 as an identity in the field): the placement is symmetric about the vertical axis. The slack column is rounded down from a rigorous lower bound. Contact structure: in 7/3/1 and 8/3/1 a side of the piece lies on a side of the triangle (two contacts on side 0, respectively side 1); in 3/7/1 vertex 0 of the triangle is the top corner of the heptagon (contacts $(3, 0)$ and $(4, 0)$); in the other eight, four distinct vertices touch four distinct sides.

## 9. The 79 further pairs

The same method, with the same two checkers, gives Theorems 2 and 3. The certificates are in `proofs/one-piece/certificates.json` (role `validation` and `extension`).

Table 5. Theorem 2: the other 19 ordered pairs with $3 \le N, M \le 8$. The column "record" is the value in `data/records.json`, where all 19 are marked proven ([EST] Friedman, "Trivial"); the published case is that of (C4).

| Problem | $s(N, M)$ | record | $\theta^*$ | published case |
|---|---|---|---|---|
| 3/4/1 | 0.965925826289068 | 0.965+ | $\pi/12$ | outer square |
| 3/5/1 | 0.781388711127620 | 0.781+ | $0$ | inner triangle |
| 3/6/1 | 0.577350269189626 | 0.577+ | $\pi/6$ | common divisor |
| 3/8/1 | 0.464735626988608 | 0.46473+ | $\pi/24$ | inner triangle |
| 4/3/1 | 2.154700538379252 | 2.154+ | $\pi/12$ | outer triangle |
| 4/5/1 | 0.936859701733909 | 0.936+ | $0$ | inner square |
| 4/6/1 | 0.788675134594813 | 0.78867+ | $\pi/12$ | common divisor |
| 4/8/1 | 0.541196100146197 | 0.54119+ | $\pi/8$ | common divisor |
| 5/3/1 | 2.716219460145004 | 2.71621+ | $0$ | outer triangle |
| 5/4/1 | 1.598113305374915 | 1.59811+ | $\pi/20$ | outer square |
| 5/6/1 | 0.929054865036251 | 0.92905+ | $0$ | coprime, $N, M \ge 5$ |
| 5/8/1 | 0.697463194217299 | 0.69746+ | $\pi/40$ | coprime, $N, M \ge 5$ |
| 6/3/1 | 3.000000000000000 | 3 | $\pi/6$ | common divisor |
| 6/4/1 | 1.931851652578137 | 1.931+ | $\pi/12$ | common divisor |
| 6/5/1 | 1.395385965552176 | 1.39538+ | $0$ | coprime, $N, M \ge 5$ |
| 6/8/1 | 0.821339815852291 | 0.82133+ | $\pi/24$ | common divisor |
| 8/4/1 | 2.414213562373095 | 2.41421+ | $\pi/8$ | common divisor |
| 8/5/1 | 1.879813386716710 | 1.87981+ | $\pi/40$ | coprime, $N, M \ge 5$ |
| 8/6/1 | 1.495781915781360 | 1.49578+ | $\pi/24$ | common divisor |

Four of these, 5/6/1, 6/5/1, 5/8/1 and 8/5/1, are coprime with $N, M \ge 5$: the literature proof of their values is [Cy26] (unrefereed), although the records mark them proven on the strength of Friedman's word "Trivial". Theorem 2 proves them.

Table 6. Theorem 3: the 60 ordered pairs with $\max(N, M) \ge 9$. None has a record in `data/records.json`.

| Problem | $s(N, M)$ | $\theta^*$ | published case |
|---|---|---|---|
| 3/9/1 | 0.394930843634698 | $0$ | common divisor |
| 3/10/1 | 0.366900713651284 | $\pi/30$ | inner triangle |
| 3/11/1 | 0.333829707800969 | $0$ | inner triangle |
| 3/12/1 | 0.298858490722685 | $\pi/12$ | common divisor |
| 4/9/1 | 0.503289738384816 | $0$ | inner square |
| 4/10/1 | 0.453848561684619 | $\pi/20$ | common divisor |
| 4/11/1 | 0.410501908811195 | $\pi/44$ | inner square |
| 4/12/1 | 0.366025403784439 | $\pi/12$ | common divisor |
| 5/9/1 | 0.610395461926948 | $\pi/45$ | coprime, $N, M \ge 5$ |
| 5/10/1 | 0.525731112119134 | $\pi/10$ | common divisor |
| 5/11/1 | 0.492515976561644 | $\pi/55$ | coprime, $N, M \ge 5$ |
| 5/12/1 | 0.453901206158582 | $\pi/60$ | coprime, $N, M \ge 5$ |
| 6/9/1 | 0.716881417142051 | $\pi/18$ | common divisor |
| 6/10/1 | 0.646279504280067 | $\pi/30$ | common divisor |
| 6/11/1 | 0.581506878709330 | $0$ | coprime, $N, M \ge 5$ |
| 6/12/1 | 0.517638090205042 | $\pi/12$ | common divisor |
| 7/9/1 | 0.835676646810039 | $0$ | coprime, $N, M \ge 5$ |
| 7/10/1 | 0.745808735892679 | $\pi/70$ | coprime, $N, M \ge 5$ |
| 7/11/1 | 0.674207225668981 | $0$ | coprime, $N, M \ge 5$ |
| 7/12/1 | 0.616203274883204 | $\pi/84$ | coprime, $N, M \ge 5$ |
| 8/9/1 | 0.932021470814210 | $0$ | coprime, $N, M \ge 5$ |
| 8/10/1 | 0.846438726766882 | $\pi/40$ | common divisor |
| 8/11/1 | 0.765613524468664 | $\pi/88$ | coprime, $N, M \ge 5$ |
| 8/12/1 | 0.694194803007974 | $\pi/24$ | common divisor |
| 9/3/1 | 4.758770483143634 | $0$ | common divisor |
| 9/4/1 | 2.868428311417464 | $\pi/36$ | outer square |
| 9/5/1 | 2.086564400373967 | $\pi/45$ | coprime, $N, M \ge 5$ |
| 9/6/1 | 1.662413844322124 | $\pi/18$ | common divisor |
| 9/7/1 | 1.402603614075480 | $0$ | coprime, $N, M \ge 5$ |
| 9/8/1 | 1.191545250874045 | $\pi/72$ | coprime, $N, M \ge 5$ |
| 9/10/1 | 0.934999054685841 | $0$ | coprime, $N, M \ge 5$ |
| 9/11/1 | 0.857192563508898 | $0$ | coprime, $N, M \ge 5$ |
| 9/12/1 | 0.780449836264998 | $\pi/36$ | common divisor |
| 10/3/1 | 5.493120878813616 | $\pi/30$ | outer triangle |
| 10/4/1 | 3.196226610749831 | $\pi/20$ | common divisor |
| 10/5/1 | 2.236067977499790 | $\pi/10$ | common divisor |
| 10/6/1 | 1.858109730072502 | $\pi/30$ | common divisor |
| 10/7/1 | 1.551712389135424 | $\pi/70$ | coprime, $N, M \ge 5$ |
| 10/8/1 | 1.336291167520864 | $\pi/40$ | common divisor |
| 10/9/1 | 1.162689902110859 | $0$ | coprime, $N, M \ge 5$ |
| 10/11/1 | 0.938162389185595 | $\pi/110$ | coprime, $N, M \ge 5$ |
| 10/12/1 | 0.865913468340462 | $\pi/60$ | common divisor |
| 11/3/1 | 6.046285564707437 | $0$ | outer triangle |
| 11/4/1 | 3.504385511421025 | $\pi/44$ | outer square |
| 11/5/1 | 2.548150550204780 | $\pi/55$ | coprime, $N, M \ge 5$ |
| 11/6/1 | 2.026128596846006 | $0$ | coprime, $N, M \ge 5$ |
| 11/7/1 | 1.703261469728946 | $0$ | coprime, $N, M \ge 5$ |
| 11/8/1 | 1.467107011008100 | $\pi/88$ | coprime, $N, M \ge 5$ |
| 11/9/1 | 1.289909119400277 | $0$ | coprime, $N, M \ge 5$ |
| 11/10/1 | 1.141086887323849 | $0$ | coprime, $N, M \ge 5$ |
| 11/12/1 | 0.941129228153501 | $\pi/132$ | coprime, $N, M \ge 5$ |
| 12/3/1 | 6.464101615137755 | $\pi/12$ | common divisor |
| 12/4/1 | 3.732050807568877 | $\pi/12$ | common divisor |
| 12/5/1 | 2.794808665429691 | $\pi/60$ | coprime, $N, M \ge 5$ |
| 12/6/1 | 2.154700538379252 | $\pi/12$ | common divisor |
| 12/7/1 | 1.856625295439695 | $\pi/84$ | coprime, $N, M \ge 5$ |
| 12/8/1 | 1.586706680582470 | $\pi/24$ | common divisor |
| 12/9/1 | 1.400921703793389 | $\pi/36$ | common divisor |
| 12/10/1 | 1.253672831352643 | $\pi/60$ | common divisor |
| 12/11/1 | 1.124501605726075 | $\pi/132$ | coprime, $N, M \ge 5$ |

The decimals in Tables 5 and 6 are rounded to 15 places. The certificates, contacts and centres of these placements are in `proofs/one-piece/certificates.json` and `proofs/one-piece/results.json`.

## 10. Statements for formalization

The proof is organised so that it can be stated in Lean 4 with Mathlib. Write $\mathbb R^2$ for `EuclideanSpace ℝ (Fin 2)`, and let $N, M \ge 3$ be natural numbers.

- **F1 (definitions).** $e(\alpha) = (\cos\alpha, \sin\alpha)$; $u_j = e(-\pi/2 + 2\pi j/M)$ and $v_k(\theta) = e(\theta + \pi/2 + 2\pi k/N)$ for $j, k \in \mathbb Z$; $\mathrm{Feasible}(\rho, t, \theta) :\Leftrightarrow \forall j, k \in \mathbb Z: \langle t + v_k(\theta), u_j\rangle \le \rho$.
- **F2 (Lemma 0 and Lemma 1).** For $s > 0$: there exist a direct isometry $g$ of $\mathbb R^2$ and a regular $N$-gon $P$ of side 1 with $P \subseteq g(\mathrm{RegPoly}_M(s))$ if and only if $\exists t, \theta: \mathrm{Feasible}(s/(2R_N\tan(\pi/M)), t, \theta)$. Here $\mathrm{RegPoly}_M(s)$ is the convex hull of PolyPack's container vertices with centre 0, $\varphi = 0$ and side $s$, and a regular $N$-gon of side 1 is the convex hull of $c + R_N e(\beta + 2\pi k/N)$, $k < N$, for some $c, \beta$.
- **F3 (Lemma 2).** $\mathrm{Feasible}(\rho, t, \theta) \to \exists t', \theta': 0 \le \theta' \wedge \theta' \le \pi/\operatorname{lcm}(N, M) \wedge \mathrm{Feasible}(\rho, t', \theta')$.
- **F4 (Lemma 3).** For $r \in \mathbb N$, $j, k : \mathrm{Fin}(r) \to \mathbb Z$, $\lambda : \mathrm{Fin}(r) \to \mathbb R$ with $\forall i: 0 \le \lambda_i$ and $\sum_i \lambda_i u_{j_i} = 0$: $\mathrm{Feasible}(\rho, t, \theta) \to \sum_i \lambda_i \langle v_{k_i}(\theta), u_{j_i}\rangle \le (\sum_i \lambda_i)\rho$.
- **F5 (Lemma 4).** For $A, B, w, c, \theta \in \mathbb R$: $0 < w \to w < \pi \to 0 \le c \to c \le A \to c \le A\cos w + B\sin w \to 0 \le \theta \to \theta \le w \to c \le A\cos\theta + B\sin\theta$.
- **F6 (Theorem 4).** Given a certificate as in Section 5 with $\sum_i\lambda_i > 0$, $\sum_i\lambda_i u_{j_i} = 0$, $\lambda_i \ge 0$, hypotheses (i) and (ii): $\mathrm{Feasible}(\rho^*, t^*, \theta^*)$ and $\forall \rho, t, \theta: \mathrm{Feasible}(\rho, t, \theta) \to \rho^* \le \rho$; hence $s(N, M) = \rho^*\tan(\pi/M)/\sin(\pi/N)$ is the least element of the set of feasible sides (`IsLeast`).
- **F7 (Lemma 6, per pair).** Finitely many statements of the forms $0 < x$ and $x = y$ for explicit real numbers $x, y$ built from $\sin$ and $\cos$ of rational multiples of $\pi$ by ring operations (the denominators of $\rho^*$ and $t^*$ are cleared, as in the checkers). In Lean these can be discharged by working in $\mathbb Q(\zeta_n)$ (the identities) and by certified rational bounds on $\cos(2\pi m/n)$ (the signs), mirroring the two checkers.

F1 to F6 are short; F2 needs the facts that regular polygons of equal side are directly congruent and that convex hulls are preserved by affine maps. F7 is the only part that needs computation.

## 11. Remarks outside the proof

- **7/0/1, the heptagon in a circle** (not part of the theorems). The smallest circle holding a regular $N$-gon of side 1 is its circumcircle, of diameter $2R_N = 1/\sin(\pi/N)$; for $N = 7$ this is $2.3047648709\ldots$ Proof: if the vertices are $p_k = c_0 + R_N e(\beta + 2\pi k/N)$ and $c$ is any point, then $\sum_k \lvert p_k - c\rvert^2 = N R_N^2 + N\lvert c_0 - c\rvert^2 \ge N R_N^2$, because $\sum_k e(\beta + 2\pi k/N) = 0$; so some vertex is at distance at least $R_N$ from $c$.
- [CALC] **Records and the site.** For the ten heptagon problems held in `data/records.json` (the numerical values of [BKMPP]), the record exceeds $s(N, M)$ by $6 \times 10^{-11}$ to $1.7 \times 10^{-9}$; for 8/3/1 the record 4.38541+ is $s(8, 3)$ truncated. The site's best scores read on 2026-12-05 (`proofs/one-piece/site-snapshot.json`, 71 of the 90 pairs) all lie within $3.3 \times 10^{-15}$ of $s(N, M)$, the rounding of double precision; none is below it by more than that. So the site already holds optimal placements of these problems to double precision, and no valid packing contradicts Theorems 1 to 3.
- [CALC] **The certificate is tight on the whole interval.** In floating point, for all 90 pairs the bound $g$ of the certificate coincides with the best container size $f(\theta) = \min_t \max_j(\langle t, u_j\rangle + \max_k a_{jk}(\theta))$ to $10^{-15}$ on all of $[0, \pi/L]$: on the fundamental interval $f$ is a single sinusoid, and its minimum is the smaller end value. Figure 2 shows $f$ and $g$ over $[-\pi/L, 2\pi/L]$ for 6/7/1 and 8/7/1, the two listed pairs with the smallest margins.

![The best container side per rotation (solid) and the certificate bound (dashed), for 6/7/1 and 8/7/1; the fundamental interval is shaded](figures/one-piece-bound.svg)

- [EST] **The same dual in PolyPack's scorer.** The site computes the smallest container at a fixed orientation through the dual of Lemma 3, as the largest weighted support average over antipodal pairs and over triples of normals that positively span the plane ([docs/ARCHITECTURE.md](../ARCHITECTURE.md#geometry-model)). Lemma 3 is the inequality half of that formula, which is all the proof needs.
- [CALC] **Search.** The certificates were found by `proofs/one-piece/find_certificates.py` in floating point (the end values of $f$, a grid check for interior minima, all balanced supports and vertex choices at $\theta^*$, the optimal translation as a vertex of the linear program). The search carries no claim; the checkers recompute everything from the indices.
- [SPEC] **Larger $N, M$.** The method applies whenever the optimum is at an end of $[0, \pi/L]$ and one balanced support covers the interval. [EST] [Cy26] states that for coprime $N, M \ge 5$ every optimal rotation is an end of the interval. Whether a single support always suffices was not examined beyond $N, M \le 12$, where it does for all 90 pairs. The cost of the checks grows with the degree $\varphi(4L)$ of the field (at most 160 here).

## 12. How to check

From the repository root:

```sh
python3 proofs/one-piece/check_one_piece.py
npx tsx proofs/one-piece/check-one-piece.ts
python3 proofs/one-piece/negative_tests.py
```

- `check_one_piece.py` verifies (C1) to (C4) for the 90 certificates, writes `proofs/one-piece/results.json` (values, enclosures, contacts, PolyPack poses), compares with `data/records.json` (a proven record must agree to one unit of its last printed digit; a best-known record may not lie below $s(N, M)$ by more than $10^{-9}$, or one unit of its last digit when the source truncates) and with `proofs/one-piece/site-snapshot.json`, and parses this page: every table row of the form `| N/M/1 | ...` must agree with the computed data (the closed forms of Table 1, evaluated with rigorous intervals; the decimals of $s(N,M)$ and of the centres to the digits printed; $\theta^*$, $L$, the supports, weights, values $a_{jk}(\theta^*)$, margins, pins, contacts, slacks, records and published cases).
- `check-one-piece.ts` verifies (C1) to (C3) and the identities for $\rho^*$ of Table 1 in its own formulation, and confirms that its enclosure of each $s(N, M)$ overlaps the one in `results.json`.
- `negative_tests.py` corrupts certificates in twelve ways and requires both checkers to reject each (the Python checker run with and without `-O`), and both to accept the unmodified file; it checks that `check_one_piece.py` contains no `assert` statement; and it puts six typos into a copy of this page (a closed form, a digit, a weight, a contact, a rotation) and requires the page check to reject each. Run it after `check_one_piece.py`, whose `results.json` it reads. It takes about 45 seconds.

A third exact check, written separately from the two checkers and sharing no code with them, is in `proofs/one-piece/review/` (see its README):

```sh
python3 proofs/one-piece/review/review_check.py          # the eleven pairs of Theorem 1
python3 proofs/one-piece/review/review_check.py --all    # all 90 certificates
```

It works in the real field $\mathbb Q(\cos(\pi/2L))$, with the minimal polynomial obtained from Chebyshev polynomials, and decides signs by isolating $\cos(\pi/2L)$ with Descartes' rule of signs and exact bisection (no value of $\pi$, no series). It solves the triple weights by Cramer's rule, builds the container from PolyPack's vertex formula, and tests containment by cross products. It confirms the certificates, the contacts, the closed forms of Table 1 (as identities in the field) and the decimals of Table 2.

To regenerate the certificates and the figures (floating point; the certificate file is reproduced byte for byte):

```sh
python3 proofs/one-piece/find_certificates.py
python3 proofs/one-piece/figures.py
```

`proofs/one-piece/README.md` describes the files and the certificate format.

## 13. References

DOIs checked against Crossref, Zenodo and arXiv on 2026-12-05.

- **[DM10]** S. J. Dilworth, S. R. Mane, On a problem of Croft on optimally nested regular polygons, *Journal of Geometry* 99 (2010), no. 1–2, 43–66. doi:10.1007/s00022-011-0065-3. zbMATH Zbl 1231.68264. Not openly available and not read here. Only its summary (on zbMATH) was read; its detailed content is known only through [Cy26] and [Fi15], which disagree about the coprime triangle and square cases (Section 3).
- **[Cy26]** B. Z. Cynamon, Optimal unrestricted containment of one regular polygon in another, preprint, version 1.0.0, Zenodo, 30 October 2026. doi:10.5281/zenodo.23824216. Not refereed. (LaTeX source read: abstract, Sections 1–3, Appendix A.)
- **[Fi15]** M. Firsching, Computing maximal copies of polyhedra contained in a polyhedron, *Experimental Mathematics* 24 (2015), no. 1, 98–105. doi:10.1080/10586458.2014.956374. arXiv:1407.0683 (as "Computing maximal copies of polytopes contained in a polytope"; Sections 1 and 4 of the arXiv version read).
- **[Du06]** D. Dureisseix, Folding optimal polygons from squares, *Mathematics Magazine* 79 (2006), no. 4, 272–280. doi:10.1080/0025570X.2006.11953415. Cited by [DM10] for polygons in a square. Not consulted.
- **[BKMPP]** T. Berthold, D. Kamp, G. Mexi, S. Pokutta, I. Polik, Packing Solutions (online supplement of "Out-of-the-Box Global Optimization for Packing Problems"), <https://github.com/DominikKamp/Packing>, as imported in `data/records.json`.
- E. Friedman, Erich's Packing Center, <https://erich-friedman.github.io/packing/>, via `data/records.json`.

## 14. Changelog

- **2026-12-05.** First version: Theorems 1 to 3 (90 pairs), the certificate method, two exact checkers, adversarial tests, figures.
- **2026-12-06.** Review and corrections. A separate review re-derived Lemmas 0 to 4 and Theorem 4 and re-ran every command. It added a third exact check in `proofs/one-piece/review/`, which confirms the eleven certificates of Theorem 1 (all 90 with `--all`), the closed forms of Table 1 and the decimals of Table 2. It found no mathematical error. Corrections:
  - `check_one_piece.py` used `assert` statements for its checks. Under `python3 -O`, which removes them, it accepted a corrupted certificate. Every check now raises an error explicitly.
  - Both checkers now reject malformed certificates: $\theta^*$ other than the two ends, and indices out of range. Before, the TypeScript checker accepted a support side index shifted by $M$; this was harmless, because indices are taken modulo $M$, but it was not the stated format.
  - `negative_tests.py` now runs the Python checker also under `-O`, adds two corruptions (now twelve), and checks that no `assert` remains.
  - Section 3 and the status now give the account of [Fi15] (only conjectural results for coprime pairs) next to that of [Cy26] (proofs in [DM10] for the coprime triangle and square cases). The literature status of those pairs, among them 3/7, 4/7, 7/3, 7/4 and 8/3, is left open, because [DM10] could not be read. Theorems 1 to 3 do not depend on it.

No outside referee has read the proof.
