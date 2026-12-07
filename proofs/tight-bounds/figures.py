#!/usr/bin/env python3
"""Figure for docs/proofs/tight-bounds.md: the packings of Theorems 1 and 2, drawn from the certificates.

Run from the repository root: python3 proofs/tight-bounds/figures.py
Writes docs/proofs/figures/tight-bounds-octagons.svg (standard library only).
"""

import json
import math
from fractions import Fraction
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "docs/proofs/figures/tight-bounds-octagons.svg"
PANEL = 320
INK = "#1f2933"
FILL = "#dbeafe"
WALL = "#64748b"
DISK = "#c2410c"


def val(x, d):
    return float(Fraction(x[0])) + float(Fraction(x[1])) * math.sqrt(d)


def panel(ox, cert, title):
    d = cert["field"]["sqrt"]
    N, M = cert["problem"]["N"], cert["problem"]["M"]
    s = val(cert["size"], d)
    scale = (PANEL - 60) / s
    c = PANEL / 2
    sw = 1.2 / scale
    out = [f'<g transform="translate({ox + c:.1f},{c + 10:.1f}) scale({scale:.4f},{-scale:.4f})">']
    out.append(f'<rect x="{-s / 2:.5f}" y="{-s / 2:.5f}" width="{s:.5f}" height="{s:.5f}" fill="none" stroke="{WALL}" stroke-width="{1.5 * sw:.4f}"/>')
    R = 1 / (2 * math.sin(math.pi / N))
    r = 1 / (2 * math.tan(math.pi / N))
    for p in cert["pieces"]:
        x, y = val(p["x"], d), val(p["y"], d)
        th = float(Fraction(p["theta_over_pi"])) * math.pi
        pts = " ".join(
            f"{x + R * math.cos(th + math.pi / 2 + 2 * math.pi * k / N):.5f},{y + R * math.sin(th + math.pi / 2 + 2 * math.pi * k / N):.5f}"
            for k in range(N)
        )
        out.append(f'<polygon points="{pts}" fill="{FILL}" stroke="{INK}" stroke-width="{sw:.4f}"/>')
        out.append(f'<circle cx="{x:.5f}" cy="{y:.5f}" r="{r:.5f}" fill="none" stroke="{DISK}" stroke-width="{sw:.4f}" stroke-dasharray="{4 * sw:.4f} {3 * sw:.4f}"/>')
        out.append(f'<circle cx="{x:.5f}" cy="{y:.5f}" r="{2.2 * sw:.4f}" fill="{INK}"/>')
    out.append("</g>")
    out.append(f'<text x="{ox + c:.1f}" y="18" text-anchor="middle" font-size="13" fill="{INK}">{title}</text>')
    return out


def main():
    c2 = json.loads((HERE / "certificates/8-4-2.json").read_text())
    c5 = json.loads((HERE / "certificates/8-4-5.json").read_text())
    body = panel(0, c2, "P = 2: side 2 + 3√2/2 = 4.121320…") + panel(PANEL, c5, "P = 5: side 3 + 2√2 = 5.828427…")
    w, h = 2 * PANEL, PANEL + 20
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" '
        f'font-family="Helvetica, Arial, sans-serif">\n<rect width="{w}" height="{h}" fill="#ffffff"/>\n'
        + "\n".join(body)
        + "\n</svg>\n"
    )
    OUT.write_text(svg)
    print(f"wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
