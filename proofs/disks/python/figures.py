"""Figures for docs/proofs/disks-two.md and docs/proofs/disks-three.md.

Run from the repository root:

    python3 proofs/disks/python/figures.py

Writes docs/proofs/figures/disks-*.svg (standard library only). The drawings use floating point;
they illustrate the proofs and carry no claim.
"""

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs/proofs/figures"
PANEL = 260
INK = "#1f2933"
FILL = "#dbeafe"
WALL = "#64748b"
ACCENT = "#c2410c"
INNER = "#94a3b8"


def svg(width, height, body):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}" font-family="Helvetica, Arial, sans-serif">\n'
        f'<rect width="{width}" height="{height}" fill="#ffffff"/>\n{"".join(body)}</svg>\n'
    )


def poly_pts(M, side, phi0=-math.pi / 2):
    """Vertices of the regular M-gon with the given side, centre 0, site frame (bottom edge flat)."""
    R = side / (2 * math.sin(math.pi / M))
    return [(R * math.cos(phi0 + math.pi / M + 2 * math.pi * j / M), R * math.sin(phi0 + math.pi / M + 2 * math.pi * j / M)) for j in range(M)]


def pts_attr(pts):
    return " ".join(f"{x:.5f},{y:.5f}" for x, y in pts)


def panel(ox, oy, scale, title, items, sub=None):
    c = PANEL / 2
    out = [f'<g transform="translate({ox + c:.1f},{oy + c + 10:.1f}) scale({scale:.4f},{-scale:.4f})">']
    out += items
    out.append("</g>\n")
    out.append(f'<text x="{ox + c:.1f}" y="{oy + 16}" text-anchor="middle" font-size="13" fill="{INK}">{title}</text>\n')
    if sub:
        out.append(f'<text x="{ox + c:.1f}" y="{oy + PANEL + 14}" text-anchor="middle" font-size="12" fill="{WALL}">{sub}</text>\n')
    return out


def s2(M):
    t = math.tan(math.pi / M)
    return t + (math.sin(math.pi / M) if M % 2 == 0 else 2 * math.sin(math.pi / (2 * M)))


def dM(M):
    k = M // 3
    return math.sin(k * math.pi / M) * math.sin((k + 1) * math.pi / M) / (
        math.sin(math.pi / M) * math.sin((2 * k + 1) * math.pi / M - math.pi / 3)
    )


def two_figure():
    cells = [0, 3, 4, 5, 6, 7, 8]
    cols = 4
    rows = 2
    body = []
    for idx, M in enumerate(cells):
        ox = (idx % cols) * PANEL
        oy = (idx // cols) * (PANEL + 24)
        items = []
        if M == 0:
            scale = (PANEL - 50) / 2.0
            lw = 1.2 / scale
            items.append(f'<circle cx="0" cy="0" r="1" fill="none" stroke="{WALL}" stroke-width="{lw:.4f}"/>')
            items.append(f'<circle cx="0" cy="0" r="0.5" fill="none" stroke="{INNER}" stroke-dasharray="{4 * lw:.4f},{3 * lw:.4f}" stroke-width="{lw:.4f}"/>')
            centres = [(-0.5, 0), (0.5, 0)]
            title, sub = "circle", "diameter 2"
        else:
            s = s2(M)
            V = poly_pts(M, s)
            R = max(math.hypot(x, y) for x, y in V)
            scale = (PANEL - 50) / (2 * R)
            lw = 1.2 / scale
            items.append(f'<polygon points="{pts_attr(V)}" fill="none" stroke="{WALL}" stroke-width="{lw:.4f}"/>')
            Q = poly_pts(M, s - math.tan(math.pi / M))
            items.append(f'<polygon points="{pts_attr(Q)}" fill="none" stroke="{INNER}" stroke-dasharray="{4 * lw:.4f},{3 * lw:.4f}" stroke-width="{lw:.4f}"/>')
            centres = [Q[0], Q[M // 2]]
            title, sub = f"M = {M}", f"side {s:.6f}"
        for x, y in centres:
            items.append(f'<circle cx="{x:.5f}" cy="{y:.5f}" r="0.5" fill="{FILL}" stroke="{INK}" stroke-width="{lw:.4f}"/>')
        (x1, y1), (x2, y2) = centres
        items.append(f'<line x1="{x1:.5f}" y1="{y1:.5f}" x2="{x2:.5f}" y2="{y2:.5f}" stroke="{ACCENT}" stroke-width="{lw:.4f}"/>')
        body += panel(ox, oy, scale, title, items, sub)
    (OUT / "disks-two-packings.svg").write_text(svg(cols * PANEL, rows * (PANEL + 24), body))


def three_centres(M):
    d = dM(M)
    t = 1 / d
    Q = poly_pts(M, t)
    A = Q[0]
    th = math.atan2(A[1], A[0])
    X = (A[0] + math.cos(th + math.pi - math.pi / 6), A[1] + math.sin(th + math.pi - math.pi / 6))
    Y = (A[0] + math.cos(th + math.pi + math.pi / 6), A[1] + math.sin(th + math.pi + math.pi / 6))
    return t, Q, [A, X, Y]


def three_figure():
    body = []
    for idx, M in enumerate([5, 7, 8]):
        t, Q, C = three_centres(M)
        s = t + math.tan(math.pi / M)
        V = poly_pts(M, s)
        R = max(math.hypot(x, y) for x, y in V)
        scale = (PANEL - 50) / (2 * R)
        lw = 1.2 / scale
        items = [f'<polygon points="{pts_attr(V)}" fill="none" stroke="{WALL}" stroke-width="{lw:.4f}"/>']
        items.append(f'<polygon points="{pts_attr(Q)}" fill="none" stroke="{INNER}" stroke-dasharray="{4 * lw:.4f},{3 * lw:.4f}" stroke-width="{lw:.4f}"/>')
        for x, y in C:
            items.append(f'<circle cx="{x:.5f}" cy="{y:.5f}" r="0.5" fill="{FILL}" stroke="{INK}" stroke-width="{lw:.4f}"/>')
        items.append(f'<polygon points="{pts_attr(C)}" fill="none" stroke="{ACCENT}" stroke-width="{lw:.4f}"/>')
        body += panel(idx * PANEL, 0, scale, f"M = {M}", items, f"side {s:.6f}")
    (OUT / "disks-three-packings.svg").write_text(svg(3 * PANEL, PANEL + 24, body))


def lemma_figure():
    """The isosceles lemma for M = 7 (unit side): the circle of radius d about p meets K in an arc
    set whose extreme points q, q' subtend at most 60 degrees; equality at the two tight points."""
    M = 7
    d = dM(M)
    V = poly_pts(M, 1)
    R = max(math.hypot(x, y) for x, y in V)
    body = []
    # tight point T1: p = v_0 (the bottom-right vertex); T2: p on the bottom edge
    t, Qs, C = three_centres(M)
    # unit-side copy of the optimal triangle with apex at v_0
    A = V[0]
    th = math.atan2(A[1], A[0])
    X = (A[0] + d * math.cos(th + math.pi - math.pi / 6), A[1] + d * math.sin(th + math.pi - math.pi / 6))
    Y = (A[0] + d * math.cos(th + math.pi + math.pi / 6), A[1] + d * math.sin(th + math.pi + math.pi / 6))
    configs = [("p = v0 (vertex)", A, X, Y), ("p = image of X on an edge", None, None, None)]
    # T2: rotate/reflect the triangle so that X lies on the bottom edge [v_6, v_0]
    # find the rotation by 2 pi j / M (and reflection x -> -x) that puts X or Y on y = -r with |x| <= 1/2
    r = 1 / (2 * math.tan(math.pi / M))
    best = None
    for j in range(M):
        for refl in (1, -1):
            for P in (X, Y):
                a = 2 * math.pi * j / M
                x, y = P
                x *= refl
                xr, yr = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
                if abs(yr + r) < 1e-9 and 0 <= xr <= 0.5:
                    best = (j, refl, P)
    j, refl, P = best

    def g(pt):
        a = 2 * math.pi * j / M
        x, y = pt
        x *= refl
        return (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a))

    others = [q for q in (A, X, Y) if q is not P]
    configs[1] = ("p = image of X (on an edge)", g(P), g(others[0]), g(others[1]))
    scale = (PANEL + 40 - 40) / (2 * R + 0.2)
    lw = 1.2 / scale
    W = PANEL + 60
    for idx, (title, p, q1, q2) in enumerate(configs):
        items = [f'<polygon points="{pts_attr(V)}" fill="{FILL}" fill-opacity="0.35" stroke="{WALL}" stroke-width="{lw:.4f}"/>']
        items.append(f'<circle cx="{p[0]:.5f}" cy="{p[1]:.5f}" r="{d:.5f}" fill="none" stroke="{INNER}" stroke-dasharray="{4 * lw:.4f},{3 * lw:.4f}" stroke-width="{lw:.4f}"/>')
        for q in (q1, q2):
            items.append(f'<line x1="{p[0]:.5f}" y1="{p[1]:.5f}" x2="{q[0]:.5f}" y2="{q[1]:.5f}" stroke="{INK}" stroke-width="{lw:.4f}"/>')
        items.append(f'<line x1="{q1[0]:.5f}" y1="{q1[1]:.5f}" x2="{q2[0]:.5f}" y2="{q2[1]:.5f}" stroke="{ACCENT}" stroke-width="{lw:.4f}"/>')
        for q, col in ((p, INK), (q1, ACCENT), (q2, ACCENT)):
            items.append(f'<circle cx="{q[0]:.5f}" cy="{q[1]:.5f}" r="{3 * lw:.5f}" fill="{col}"/>')
        c = W / 2
        half = (W / 2 - 6) / scale
        body.append(f'<clipPath id="lemma-clip-{idx}"><rect x="{-half:.4f}" y="{-half:.4f}" width="{2 * half:.4f}" height="{2 * half:.4f}"/></clipPath>\n')
        body.append(f'<g transform="translate({idx * W + c:.1f},{c + 24:.1f}) scale({scale:.4f},{-scale:.4f})" clip-path="url(#lemma-clip-{idx})">')
        body += items
        body.append("</g>\n")
        body.append(f'<text x="{idx * W + c:.1f}" y="16" text-anchor="middle" font-size="13" fill="{INK}">M = 7, {title}</text>\n')
    body.append(f'<text x="{W:.1f}" y="{W + 44}" text-anchor="middle" font-size="12" fill="{WALL}">dashed: the circle of radius d about p; red: |q - q\'| = d at the two tight points of Lemma 8</text>\n')
    (OUT / "disks-three-lemma.svg").write_text(svg(2 * W, W + 56, body))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    two_figure()
    three_figure()
    lemma_figure()
    print("wrote", ", ".join(p.name for p in sorted(OUT.glob("disks-*.svg"))))
