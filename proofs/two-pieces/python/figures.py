"""Figures for the pages docs/proofs/two-pieces-N-M.md (illustrations only,
drawn in floating point; no claim rests on them).

Run from the repository root:  python3 proofs/two-pieces/python/figures.py
Reads proofs/two-pieces/certificates/packings.json (written by
check_two_pieces.py --search) and writes docs/proofs/figures/two-pieces-*.svg.
"""

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs/proofs/figures"
DATA = ROOT / "proofs/two-pieces/certificates/packings.json"
INK = "#1f2933"
FILL = "#dbeafe"
WALL = "#64748b"
LINE = "#c2410c"
MUTED = "#94a3b8"
PANEL = 320


def svg(width, height, body):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}" font-family="Helvetica, Arial, sans-serif">\n'
        f'<rect width="{width}" height="{height}" fill="#ffffff"/>\n' + "\n".join(body) + "\n</svg>\n"
    )


def pts(vs):
    return " ".join(f"{x:.5f},{y:.5f}" for x, y in vs)


def piece_vertices(N, p):
    R = 1 / (2 * math.sin(math.pi / N))
    return [(p["x"] + R * math.cos(p["theta"] + math.pi / 2 + 2 * math.pi * k / N),
             p["y"] + R * math.sin(p["theta"] + math.pi / 2 + 2 * math.pi * k / N)) for k in range(N)]


def container_vertices(M, s):
    """Apex up, centred at the origin (the pages' convention)."""
    R = s / (2 * math.sin(math.pi / M))
    return [(R * math.cos(math.pi / 2 + 2 * math.pi * k / M), R * math.sin(math.pi / 2 + 2 * math.pi * k / M))
            for k in range(M)]


def packing_panel(ox, N, M, s, pieces, u_angle, title):
    R = s / (2 * math.sin(math.pi / M))
    scale = (PANEL / 2 - 22) / R
    c = PANEL / 2
    w = 0.9 / scale
    out = [f'<g transform="translate({ox + c:.1f},{c + 18:.1f}) scale({scale:.4f},{-scale:.4f})">']
    out.append(f'<polygon points="{pts(container_vertices(M, s))}" fill="none" stroke="{WALL}" stroke-width="{1.6 * w:.4f}"/>')
    # separating line through the contact: u . x = t, t = max over the lower piece
    ux, uy = math.cos(u_angle), math.sin(u_angle)
    vs0 = piece_vertices(N, pieces[0])
    t = max(ux * x + uy * y for x, y in vs0)
    px, py = ux * t, uy * t
    L = 1.15 * R
    out.append(f'<line x1="{px - uy * L:.5f}" y1="{py + ux * L:.5f}" x2="{px + uy * L:.5f}" y2="{py - ux * L:.5f}" '
               f'stroke="{LINE}" stroke-width="{1.2 * w:.4f}" stroke-dasharray="{6 * w:.4f},{4 * w:.4f}"/>')
    for p in pieces:
        out.append(f'<polygon points="{pts(piece_vertices(N, p))}" fill="{FILL}" stroke="{INK}" stroke-width="{1.1 * w:.4f}"/>')
    out.append("</g>")
    out.append(f'<text x="{ox + c:.1f}" y="16" text-anchor="middle" font-size="13" fill="{INK}">{title}</text>')
    return out


# ------------------------------------------------- the bound of Theorem 1
def h(N, beta):
    """support function of the side-1 N-gon with a face normal at angle 0"""
    R = 1 / (2 * math.sin(math.pi / N))
    a = 2 * math.pi / N
    b = (beta - math.pi / N) % a
    if b > a / 2:
        b -= a
    return R * math.cos(b)


def G(N, M, gam, phi):
    lp = math.sin(math.pi / M - gam) / math.sin(2 * math.pi / M)
    lm = math.sin(math.pi / M + gam) / math.sin(2 * math.pi / M)
    return (h(N, -math.pi / 2 + gam - phi) + lp * h(N, math.pi / 2 - math.pi / M - phi)
            + lm * h(N, math.pi / 2 + math.pi / M - phi))


def g(N, M, gam):
    return min(G(N, M, gam, ph) for ph in (-math.pi / 2 + gam, math.pi / 2 - math.pi / M, math.pi / 2 + math.pi / M))


def bound(N, M, d):
    g2 = d
    g1 = d - math.pi / M if M % 2 else d
    RM = 1 / (2 * math.sin(math.pi / M))
    return (g(N, M, g2) + g(N, M, g1)) / (RM * (math.cos(g2) + math.cos(g1)))


def bound_figure(N, M, s, tight_deg, label):
    W, H = 640, 300
    x0, x1, y0, y1 = 60, W - 20, 30, H - 45
    top = 180 / M
    xs = [top * k / 1200 for k in range(1201)]
    ys = [bound(N, M, math.radians(x)) for x in xs]
    lo, hi = min(ys + [s]), max(ys)
    pad = (hi - lo) * 0.08
    lo, hi = lo - pad, hi + pad

    def X(x):
        return x0 + (x1 - x0) * x / top

    def Y(y):
        return y1 - (y1 - y0) * (y - lo) / (hi - lo)

    body = [f'<line x1="{x0}" y1="{y1}" x2="{x1}" y2="{y1}" stroke="{WALL}"/>',
            f'<line x1="{x0}" y1="{y0}" x2="{x0}" y2="{y1}" stroke="{WALL}"/>']
    path = " ".join(f"{'M' if i == 0 else 'L'}{X(x):.2f},{Y(y):.2f}" for i, (x, y) in enumerate(zip(xs, ys)))
    body.append(f'<line x1="{x0}" y1="{Y(s):.2f}" x2="{x1}" y2="{Y(s):.2f}" stroke="{LINE}" stroke-dasharray="6,4"/>')
    body.append(f'<path d="{path}" fill="none" stroke="{INK}" stroke-width="1.6"/>')
    for td in tight_deg:
        body.append(f'<circle cx="{X(td):.2f}" cy="{Y(s):.2f}" r="4" fill="{LINE}"/>')
    for k in range(0, int(top) + 1, 3 if top < 40 else 6):
        body.append(f'<line x1="{X(k):.2f}" y1="{y1}" x2="{X(k):.2f}" y2="{y1 + 4}" stroke="{WALL}"/>')
        body.append(f'<text x="{X(k):.2f}" y="{y1 + 17}" text-anchor="middle" font-size="11" fill="{INK}">{k}°</text>')
    for v in (lo + pad, (lo + hi) / 2, hi - pad):
        body.append(f'<text x="{x0 - 6}" y="{Y(v) + 4:.2f}" text-anchor="end" font-size="11" fill="{INK}">{v:.4f}</text>')
    body.append(f'<text x="{(x0 + x1) / 2:.1f}" y="{H - 8}" text-anchor="middle" font-size="12" fill="{INK}">δ (angle between u and the vertex direction)</text>')
    body.append(f'<text x="{x1:.1f}" y="{Y(s) - 6:.2f}" text-anchor="end" font-size="12" fill="{LINE}">s* = {s:.10f}</text>')
    body.append(f'<text x="{(x0 + x1) / 2:.1f}" y="18" text-anchor="middle" font-size="13" fill="{INK}">{label}</text>')
    return svg(W, H, body)


def main():
    data = json.loads(DATA.read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    u_angles = {"4/5/2": [math.pi / 2, math.pi / 2], "5/6/2": [math.pi / 2],
                "6/5/2": [math.pi / 2 + math.pi / 10], "7/6/2": [math.pi / 2 + math.pi / 42]}
    titles = {"4/5/2": ["corner placement", "the domino"], "5/6/2": ["face to face"],
              "6/5/2": ["two corner placements"], "7/6/2": ["two corner placements"]}
    tight = {"4/5/2": [0, 36], "6/5/2": [18], "7/6/2": [30 / 7]}
    written = []
    for name, rec in data.items():
        N, M = rec["N"], rec["M"]
        s = float(rec["s_star"])
        pks = rec["packings"][:1] if name == "7/6/2" else rec["packings"]
        # pieces in the pages' frame: the container apex up, centred at the origin
        body = []
        for i, pk in enumerate(pks):
            body += packing_panel(i * PANEL, N, M, s, pk["pieces"], u_angles[name][i],
                                  f"{titles[name][i]}: s = {s:.10f}")
        fn = OUT / f"two-pieces-{N}-{M}-packing.svg"
        fn.write_text(svg(PANEL * len(pks), PANEL + 20, body))
        written.append(fn)
        if name in tight:
            fn = OUT / f"two-pieces-{N}-{M}-bound.svg"
            fn.write_text(bound_figure(N, M, s, tight[name],
                                      f"lower bound for a separating direction δ, {name}"))
            written.append(fn)
    for fn in written:
        print(fn.relative_to(ROOT))


if __name__ == "__main__":
    main()
