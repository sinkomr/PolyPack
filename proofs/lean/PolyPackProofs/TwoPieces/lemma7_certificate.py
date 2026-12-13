#!/usr/bin/env python3
"""Exact certificates for Lemma 7 of the page "Two squares in a regular pentagon" (4/5/2).

Python 3, standard library only (fractions). Prints the nine Lean theorems `lemma7_XY` of
SquaresLemma7.lean; with `--check FILE` it instead checks that FILE contains them verbatim.

For delta in [0, pi/5] put a = cos(delta/2), b = sin(delta/2), s = sin 36 deg, c = cos 36 deg,
x = cos delta = a^2 - b^2, y = sin delta = 2ab. By Section 6 of the page,

    2 s c G_X(gamma) = PX_X(cos gamma, sin gamma)        (a quadratic polynomial),

and with k = s* R_5, k * 2c(1 + c) = 4c + s. Hence

    N := 2s c * 2c(1 + c) * T_XY(delta)
       = 2c(1+c) [PX_X(x, y) + PX_Y(x', y')] - 2s c W (4c + s),

where x' = cos(delta - pi/5) = c x + s y, y' = sin(delta - pi/5) = c y - s x and
W = cos delta + cos(delta - pi/5) = x + x'.  N is a quartic in (a, b) once the terms of degree
0 and 2 are multiplied by (a^2 + b^2) and (a^2 + b^2)^2.  The forms L = (c - 1/2) a - 2 s c b
(= sin(18 deg - delta/2), since sin 18 deg = c - 1/2 and cos 18 deg = 2sc) and b are >= 0 on the
range, and (c - 1/2)^{-1} = 4c in Q(s, c), so a = 4c (L + 2 s c b).  Substituting and reducing
the coefficients modulo s^2 + c^2 = 1 and 4c^2 - 2c - 1 = 0 gives

    N = g0 L^4 + g1 L^3 b + g2 L^2 b^2 + g3 L b^3 + g4 b^4,   g_i = p + q c + r s + t s c.

The script checks this identity modulo the ideal (a^2 + b^2 - 1, s^2 + c^2 - 1, 4c^2 - 2c - 1)
by division (the three generators have coprime leading monomials a^2, s^2, c^2, so they form a
Groebner basis); the quotients are the multipliers given to `linear_combination`.  It also checks
that each g_i is >= 0 using 0.587785 < s < 0.587786 and 0.8090169 < c < 0.8090171.
"""
import sys
from fractions import Fraction as F

NV = 5  # variables a, b, s, c, l
NAMES = ['a', 'b', 's', 'c', 'l']


def clean(p):
    return {k: v for k, v in p.items() if v != 0}


def const(x):
    return {(0,) * NV: F(x)} if x != 0 else {}


def var(i):
    e = [0] * NV
    e[i] = 1
    return {tuple(e): F(1)}


def add(p, q):
    r = dict(p)
    for k, v in q.items():
        r[k] = r.get(k, 0) + v
    return clean(r)


def neg(p):
    return {k: -v for k, v in p.items()}


def sub(p, q):
    return add(p, neg(q))


def mul(p, q):
    r = {}
    for k1, v1 in p.items():
        for k2, v2 in q.items():
            k = tuple(x + y for x, y in zip(k1, k2))
            r[k] = r.get(k, 0) + v1 * v2
    return clean(r)


def smul(x, p):
    return clean({k: F(x) * v for k, v in p.items()})


def pw(p, n):
    r = const(1)
    for _ in range(n):
        r = mul(r, p)
    return r


def subst(p, i, q):
    r = {}
    for k, v in p.items():
        k0 = list(k)
        k0[i] = 0
        r = add(r, mul({tuple(k0): v}, pw(q, k[i])))
    return r


a, b, s, c, l = [var(i) for i in range(NV)]
one = const(1)
half = const(F(1, 2))


def reduce(p):
    """Divide by a^2 + b^2 - 1, s^2 + c^2 - 1, 4c^2 - 2c - 1; return (quotients, remainder)."""
    qs = [{}, {}, {}]
    rem = {}
    p = dict(p)
    while p:
        k = max(p.keys())
        v = p.pop(k)
        if v == 0:
            continue
        e = list(k)
        if e[0] >= 2:
            e[0] -= 2
            m = {tuple(e): v}
            qs[0] = add(qs[0], m)
            p = add(p, mul(m, sub(one, pw(b, 2))))
        elif e[2] >= 2:
            e[2] -= 2
            m = {tuple(e): v}
            qs[1] = add(qs[1], m)
            p = add(p, mul(m, sub(one, pw(c, 2))))
        elif e[3] >= 2:
            e[3] -= 2
            m = {tuple(e): v}
            qs[2] = add(qs[2], smul(F(1, 4), m))
            p = add(p, mul(m, smul(F(1, 4), add(smul(2, c), one))))
        else:
            rem = add(rem, {k: v})
    return qs, rem


def PX(X, x, y):
    """2 s c G_X(gamma) with x = cos gamma, y = sin gamma (the Lean definition `PX`)."""
    C2S = add(sub(smul(2, pw(c, 2)), one), smul(2, mul(s, c)))  # cos 72 + sin 72
    lp = sub(mul(s, x), mul(c, y))  # 2sc lambda_+ = sin(36 - gamma)
    lm = add(mul(s, x), mul(c, y))  # 2sc lambda_- = sin(36 + gamma)
    if X == 'e':
        return add(add(mul(s, c), mul(lp, smul(F(1, 2), add(mul(add(s, c), x), mul(sub(c, s), y))))),
                   mul(lm, smul(F(1, 2), add(mul(add(c, s), x), mul(sub(s, c), y)))))
    if X == 'p':
        return add(add(mul(mul(s, c), add(mul(add(c, s), x), mul(sub(c, s), y))), smul(F(1, 2), lp)),
                   mul(lm, smul(F(1, 2), C2S)))
    if X == 'm':
        return add(add(mul(mul(s, c), add(mul(add(s, c), x), mul(sub(s, c), y))),
                       mul(lp, smul(F(1, 2), C2S))), smul(F(1, 2), lm))
    raise ValueError(X)


x = sub(pw(a, 2), pw(b, 2))
y = smul(2, mul(a, b))
x2 = add(mul(c, x), mul(s, y))
y2 = sub(mul(c, y), mul(s, x))
W = add(x, x2)
e1 = mul(smul(2, c), add(one, c))
L1 = sub(mul(sub(c, half), a), smul(2, mul(mul(s, c), b)))


def homog(p):
    r = {}
    for k, v in p.items():
        d = k[0] + k[1]
        assert d % 2 == 0 and d <= 4
        r = add(r, mul({k: v}, pw(add(pw(a, 2), pw(b, 2)), (4 - d) // 2)))
    return r


def certificate(X, Y):
    N = sub(add(mul(e1, PX(X, x, y)), mul(e1, PX(Y, x2, y2))),
            mul(mul(smul(2, mul(s, c)), W), add(smul(4, c), s)))
    Nl = subst(homog(N), 0, mul(smul(4, c), add(l, smul(2, mul(mul(s, c), b)))))
    assert all(k[4] + k[1] == 4 for k in Nl)
    gam = []
    for i in range(5):
        coef = {}
        for k, v in Nl.items():
            if k[4] == 4 - i and k[1] == i:
                kk = list(k)
                kk[4] = 0
                kk[1] = 0
                coef = add(coef, {tuple(kk): v})
        gam.append(reduce(coef)[1])
    rhs = {}
    for i in range(5):
        rhs = add(rhs, mul(gam[i], mul(pw(L1, 4 - i), pw(b, i))))
    qs, rem = reduce(sub(N, rhs))
    assert rem == {}, 'the identity does not hold'
    return gam, qs


SLO, SHI, CLO, CHI = F('0.587785'), F('0.587786'), F('0.8090169'), F('0.8090171')


def lower_bound(g):
    tot = F(0)
    for k, v in g.items():
        es, ec = k[2], k[3]
        assert k[0] == k[1] == k[4] == 0 and es <= 1 and ec <= 1
        if es == 0 and ec == 0:
            tot += v
        elif ec == 0:
            tot += v * (SLO if v > 0 else SHI)
        elif es == 0:
            tot += v * (CLO if v > 0 else CHI)
        else:
            tot += v * (SLO * CLO if v > 0 else SHI * CHI)
    return tot


def fmt_coef(v):
    if v.denominator == 1:
        return '(%d : ℝ)' % v.numerator
    return '((%d : ℝ) / %d)' % (v.numerator, v.denominator)


def fmt_poly(p):
    if not p:
        return '0'
    terms = []
    for k in sorted(p.keys(), reverse=True):
        m = [NAMES[i] if e == 1 else '%s ^ %d' % (NAMES[i], e) for i, e in enumerate(k) if e]
        terms.append(' * '.join([fmt_coef(p[k])] + m))
    out = []
    line = ''
    for t in terms:
        piece = (' + ' if line or out else '') + t
        if len(line) + len(piece) > 88:
            out.append(line)
            line = '    + ' + t
        else:
            line += piece
    out.append(line)
    return '(' + '\n      '.join(out) + ')'


def lean_pair(X, Y):
    gam, qs = certificate(X, Y)
    for g in gam:
        assert g == {} or lower_bound(g) > 0
    G = [fmt_poly(g) for g in gam]
    Q = [fmt_poly(q) for q in qs]
    return f"""/-- Lemma 7 for the pair `({X}, {Y})`: an exact certificate. With `a = cos(δ/2)`, `b = sin(δ/2)`,
`s = sin 36°`, `c = cos 36°` and `L = sin(18° - δ/2) = (c - ½) a - 2 s c b`, the identity below
writes a positive multiple of `T_{X}{Y}(δ)` as a combination of `L⁴, L³b, L²b², Lb³, b⁴` with
nonnegative coefficients. -/
theorem lemma7_{X}{Y} {{δ : ℝ}} (h0 : 0 ≤ δ) (h1 : δ ≤ π / 5) : 0 ≤ T .{X} .{Y} δ := by
  obtain ⟨a, b, s, c, k, g1, g2, hab, hb, hL, hsc, hc, hs1, hs2, hc1, hc2, hsc1, hsc2, hK, hT,
    hg1, hg2, hk⟩ := lemma7_setup .{X} .{Y} h0 h1
  simp only [PX] at hg1 hg2
  refine lemma7_pair_of
    (γ₀ := {G[0]})
    (γ₁ := {G[1]})
    (γ₂ := {G[2]})
    (γ₃ := {G[3]})
    (γ₄ := {G[4]})
    hK hL hb (by linarith) (by linarith) (by linarith) (by linarith) (by linarith) ?_
  rw [hT]
  linear_combination (2 * c * (1 + c)) * hg1 + (2 * c * (1 + c)) * hg2
    - (2 * s * c * ((a ^ 2 - b ^ 2) + (c * (a ^ 2 - b ^ 2) + s * (2 * a * b)))) * hk
    + {Q[0]} * hab
    + {Q[1]} * hsc
    + {Q[2]} * hc
"""


def main():
    text = '\n'.join(lean_pair(X, Y) for X in 'epm' for Y in 'epm')
    if len(sys.argv) == 3 and sys.argv[1] == '--check':
        with open(sys.argv[2], encoding='utf-8') as f:
            ok = text in f.read()
        print('certificates match' if ok else 'MISMATCH')
        sys.exit(0 if ok else 1)
    sys.stdout.write(text)


if __name__ == '__main__':
    main()
