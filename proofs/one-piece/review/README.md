# Independent review checks for the one-piece page

Checks of [docs/proofs/one-piece.md](../../../docs/proofs/one-piece.md) written separately from `check_one_piece.py` and `check-one-piece.ts`. They share no code with them and use another arithmetic.

## Commands

From the repository root:

```sh
python3 proofs/one-piece/review/review_check.py          # the eleven pairs of Theorem 1 (about 5 s)
python3 proofs/one-piece/review/review_check.py --all    # all 90 certificates (about 90 s)
python3 proofs/one-piece/review/float_scan.py           # floating point, guidance only
npx tsx proofs/one-piece/review/site-scorer-check.ts    # floating point, guidance only
```

`float_scan.py` and `site-scorer-check.ts` read `review_results.json`, which `review_check.py` writes.

## Method of `review_check.py` (exact)

- Arithmetic is done in the real field Q(c), with c = cos(pi/(2L)) and L = lcm(N, M), represented as Q[x]/mu(x). The minimal polynomial mu is obtained by dividing T_L / 2^(L-1) by the minimal polynomials of cos(pi/(2L/g)) for the odd divisors g > 1 of L. Its degree is checked to be phi(4L)/2. Every cosine and sine of a multiple of pi/(2L) is a Chebyshev value T_m(c).
- An equality is proved by a zero remainder modulo mu. Since mu(c) = 0, this implies the value is 0.
- Signs are decided as follows. Descartes' rule shows that T_L(lo + y) has exactly one sign variation, so c is the only root of T_L above a rational lo. Exact bisection then gives a dyadic interval [lo, hi] around c. Each polynomial is enclosed on that interval by splitting it into its positive and negative coefficient parts. No value of pi, no series and no floating point enters any decision.
- Lower bound: the balanced weights of each triple are found by solving the 2x2 system with Cramer's rule, and their positivity and balance are checked. The check then shows g(theta*) > 0 and g(other end) > g(theta*).
- Upper bound: the translation is solved from the two pins. The container is built from PolyPack's vertex formula. Each normal u_j is checked to be the outward normal of edge (V_{j-1}, V_j) at distance rho*. Containment of every piece vertex is checked by the sign of a cross product, and the zero set must equal the listed contacts.
- Score: the score is computed as rho* tan(pi/M) / sin(pi/N), and also checked exactly as the ratio of the container side to the piece side. The script then checks the following against hand transcriptions from the page: the closed forms of Table 1 (exact identities) and the decimals of Table 2.

## Results

All 90 certificates pass, with the same contacts as stated. The 90 enclosures and PolyPack poses agree with `results.json`. PolyPack's own `enclose()` reproduces each listed score from the pose to within 1.8e-15.
