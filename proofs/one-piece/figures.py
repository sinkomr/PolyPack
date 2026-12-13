#!/usr/bin/env python3
"""Figures for docs/proofs/one-piece.md (floating point; illustrations only).

  docs/proofs/figures/one-piece-optima.svg  the eleven optimal placements
  docs/proofs/figures/one-piece-bound.svg   f(theta) and the certificate bound for 6/7 and 8/7

Reads certificates.json and results.json (run check_one_piece.py first).
Usage: python3 proofs/one-piece/figures.py
"""
import json
import math
import os
from itertools import combinations

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
FIG = os.path.join(ROOT, "docs", "proofs", "figures")

STYLE = """<style>
  .bg { fill: #ffffff; }
  .cont { fill: none; stroke: #1f2937; stroke-width: 1.2; }
  .cert { stroke: #c2410c; stroke-width: 3.2; stroke-linecap: round; }
  .piece { fill: #93c5fd; fill-opacity: 0.55; stroke: #1d4ed8; stroke-width: 1.1; }
  .contact { fill: #b91c1c; }
  .lbl { font: 13px sans-serif; fill: #111827; }
  .small { font: 11px sans-serif; fill: #374151; }
  .axis { stroke: #6b7280; stroke-width: 1; fill: none; }
  .f { fill: none; stroke: #1d4ed8; stroke-width: 1.6; }
  .g { fill: none; stroke: #c2410c; stroke-width: 1.6; stroke-dasharray: 5 3; }
  .rho { stroke: #6b7280; stroke-width: 1; stroke-dasharray: 2 3; }
  @media (prefers-color-scheme: dark) {
    .bg { fill: #111827; }
    .cont { stroke: #e5e7eb; }
    .piece { fill: #1e3a8a; stroke: #93c5fd; }
    .lbl { fill: #f3f4f6; }
    .small { fill: #d1d5db; }
    .axis { stroke: #9ca3af; }
    .f { stroke: #93c5fd; }
    .contact { fill: #f87171; }
  }
</style>"""


def e(a):
    return (math.cos(a), math.sin(a))


def placement(cs, res):
    """Container vertices and piece vertices in PolyPack units (piece side 1)."""
    N, M = cs["N"], cs["M"]
    s = res["score_float"]
    rc = s / (2 * math.sin(math.pi / M))
    cont = [tuple(rc * x for x in e(-math.pi / 2 + math.pi / M + 2 * math.pi * k / M)) for k in range(M)]
    R = 1 / (2 * math.sin(math.pi / N))
    pose = res["site_pose"]
    piece = [(pose["x"] + R * math.cos(pose["theta"] + math.pi / 2 + 2 * math.pi * k / N),
              pose["y"] + R * math.sin(pose["theta"] + math.pi / 2 + 2 * math.pi * k / N)) for k in range(N)]
    return cont, piece


def optima_svg(certs, results):
    listed = [c for c in certs if c["role"] == "listed"]
    cols, cell = 4, 210
    rows = (len(listed) + cols - 1) // cols
    W, H = cols * cell, rows * (cell + 26)
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
           f'role="img" aria-label="Optimal placements of one regular N-gon in a regular M-gon">', STYLE,
           f'<rect class="bg" x="0" y="0" width="{W}" height="{H}"/>']
    for idx, cs in enumerate(listed):
        res = results[f"{cs['N']}/{cs['M']}"]
        cont, piece = placement(cs, res)
        cx0 = (idx % cols) * cell + cell / 2
        cy0 = (idx // cols) * (cell + 26) + cell / 2 + 4
        rmax = max(math.hypot(x, y) for x, y in cont)
        sc = (cell / 2 - 14) / rmax

        def P(pt):
            return (cx0 + sc * pt[0], cy0 - sc * pt[1])
        pts = " ".join(f"{P(p)[0]:.2f},{P(p)[1]:.2f}" for p in cont)
        out.append(f'<polygon class="cont" points="{pts}"/>')
        # certificate sides: side j joins container vertices j-1 and j
        for j in cs["support"]:
            a, b = P(cont[(j - 1) % cs["M"]]), P(cont[j])
            out.append(f'<line class="cert" x1="{a[0]:.2f}" y1="{a[1]:.2f}" x2="{b[0]:.2f}" y2="{b[1]:.2f}"/>')
        pts = " ".join(f"{P(p)[0]:.2f},{P(p)[1]:.2f}" for p in piece)
        out.append(f'<polygon class="piece" points="{pts}"/>')
        for j, k in cs["tight"]:
            x, y = P(piece[k])
            out.append(f'<circle class="contact" cx="{x:.2f}" cy="{y:.2f}" r="3.2"/>')
        label = f"{cs['N']}/{cs['M']}/1   s = {res['score_lower_30'][:9]}"
        out.append(f'<text class="lbl" x="{cx0:.1f}" y="{cy0 + cell / 2 + 12:.1f}" '
                   f'text-anchor="middle">{label}</text>')
    out.append("</svg>")
    return "\n".join(out) + "\n"


def f_dual(N, M, th):
    ph = [-math.pi / 2 + 2 * math.pi * j / M for j in range(M)]
    h = [max(math.cos(th + math.pi / 2 + 2 * math.pi * k / N - p) for k in range(N)) for p in ph]
    best = -1.0
    for a, b, c in combinations(range(M), 3):
        lam = (math.sin(ph[c] - ph[b]), math.sin(ph[a] - ph[c]), math.sin(ph[b] - ph[a]))
        if min(lam) > 1e-12:
            best = max(best, (lam[0] * h[a] + lam[1] * h[b] + lam[2] * h[c]) / sum(lam))
    if M % 2 == 0:
        for a in range(M // 2):
            best = max(best, (h[a] + h[a + M // 2]) / 2)
    return best


def g_cert(cs, th):
    N, M = cs["N"], cs["M"]
    ph = [-math.pi / 2 + 2 * math.pi * j / M for j in range(M)]
    js, ks = cs["support"], cs["vertices"]
    if len(js) == 3:
        a, b, c = js
        lam = (math.sin(ph[c] - ph[b]), math.sin(ph[a] - ph[c]), math.sin(ph[b] - ph[a]))
    else:
        lam = (1.0, 1.0)
    return sum(l * math.cos(th + math.pi / 2 + 2 * math.pi * k / N - ph[j])
               for l, j, k in zip(lam, js, ks)) / sum(lam)


def bound_svg(certs):
    panels = [c for c in certs if f"{c['N']}/{c['M']}" in ("6/7", "8/7")]
    pw, ph_, pad = 380, 250, 54
    W, H = len(panels) * pw, ph_ + 40
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
           f'role="img" aria-label="Container size per rotation and the certificate bound">', STYLE,
           f'<rect class="bg" x="0" y="0" width="{W}" height="{H}"/>']
    for i, cs in enumerate(panels):
        N, M, L = cs["N"], cs["M"], cs["L"]
        conv = math.tan(math.pi / M) / math.sin(math.pi / N)   # inradius (circumradius-1 piece) -> score
        w = math.pi / L
        K = 300
        th = [w * t / K for t in range(-K, 2 * K + 1)]   # theta in [-pi/L, 2 pi/L]
        fv = [f_dual(N, M, t) * conv for t in th]
        gv = [g_cert(cs, t) * conv for t in th]
        lo, hi = min(fv + gv), max(fv + gv)
        lo, hi = lo - 0.08 * (hi - lo), hi + 0.08 * (hi - lo)
        x0, y0 = i * pw + pad, 20
        iw, ih = pw - pad - 16, ph_ - 40

        def X(t):
            return x0 + iw * (t + w) / (3 * w)

        def Y(v):
            return y0 + ih * (1 - (v - lo) / (hi - lo))
        out.append(f'<rect x="{X(0):.2f}" y="{y0}" width="{X(w) - X(0):.2f}" height="{ih}" '
                   f'fill="#9ca3af" fill-opacity="0.18"/>')
        out.append(f'<rect class="axis" x="{x0}" y="{y0}" width="{iw}" height="{ih}"/>')
        out.append('<polyline class="f" points="' + " ".join(f"{X(t):.2f},{Y(v):.2f}" for t, v in zip(th, fv)) + '"/>')
        out.append('<polyline class="g" points="' + " ".join(f"{X(t):.2f},{Y(v):.2f}" for t, v in zip(th, gv)) + '"/>')
        rs = min(f_dual(N, M, 0.0), f_dual(N, M, w)) * conv
        out.append(f'<line class="rho" x1="{x0}" y1="{Y(rs):.2f}" x2="{x0 + iw}" y2="{Y(rs):.2f}"/>')
        for v in (lo + 0.08 * (hi - lo) / 1.16, rs, hi - 0.08 * (hi - lo) / 1.16):
            out.append(f'<text class="small" x="{x0 - 4}" y="{Y(v) + 4:.1f}" text-anchor="end">{v:.5f}</text>')
        for tv, lab in ((-w, f"-pi/{L}"), (0, "0"), (w, f"pi/{L}"), (2 * w, f"2pi/{L}")):
            out.append(f'<text class="small" x="{X(tv):.1f}" y="{y0 + ih + 15}" text-anchor="middle">{lab}</text>')
        out.append(f'<text class="lbl" x="{x0 + iw / 2}" y="{y0 + ih + 32}" text-anchor="middle">'
                   f'{N}/{M}/1: score per rotation theta</text>')
    out.append("</svg>")
    return "\n".join(out) + "\n"


def main():
    certs = json.load(open(os.path.join(HERE, "certificates.json")))["cases"]
    results = {f"{r['N']}/{r['M']}": r for r in json.load(open(os.path.join(HERE, "results.json")))["results"]}
    os.makedirs(FIG, exist_ok=True)
    with open(os.path.join(FIG, "one-piece-optima.svg"), "w") as fh:
        fh.write(optima_svg(certs, results))
    with open(os.path.join(FIG, "one-piece-bound.svg"), "w") as fh:
        fh.write(bound_svg(certs))
    print("wrote docs/proofs/figures/one-piece-optima.svg and one-piece-bound.svg")


if __name__ == "__main__":
    main()
