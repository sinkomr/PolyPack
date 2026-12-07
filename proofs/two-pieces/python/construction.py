"""Exact check of explicit packings of two regular N-gons in a regular M-gon.

Container: the regular M-gon of side s centred at the origin, apex up:
vertices s R_M e(1/2 + 2k/M), outward edge normals m_j = e(1/2 + 1/M + 2j/M),
inradius s r_M, r_M = R_M cos(pi/M). A point x lies in it iff
m_j . x <= s r_M for every j.

Piece: centre c, orientation phi (units of pi; a face normal points along
e(phi)); vertices c + R_N e(phi + 1/N + 2k/N).

A packing is certified by: every vertex of every piece in the container
(the container is convex and a piece is the convex hull of its vertices),
and, for the two pieces, a unit vector u with max_A u.x <= min_B u.x over
their vertices (a separating line, so the interiors are disjoint).
All comparisons are exact in Q(zeta_n); equalities are recorded as contacts.
The report also lists, exactly, the vertices of each piece on the line
u.x = max_A u.x and the vertices the two pieces have in common.
"""

from fractions import Fraction as F


class Pt:
    def __init__(self, x, y):
        self.x, self.y = x, y

    def __add__(self, o):
        return Pt(self.x + o.x, self.y + o.y)

    def __sub__(self, o):
        return Pt(self.x - o.x, self.y - o.y)

    def scale(self, k):
        return Pt(self.x * k, self.y * k)

    def dot(self, o):
        return self.x * o.x + self.y * o.y


def e(K, q):
    return Pt(K.cospi(q), K.sinpi(q))


def rot(K, p, q):
    c, s = K.cospi(q), K.sinpi(q)
    return Pt(p.x * c - p.y * s, p.x * s + p.y * c)


def piece_vertices(K, N, c, phi):
    RN = K.const(1) / (K.sinpi(F(1, N)) * 2)
    return [c + e(K, phi + F(1, N) + F(2 * k, N)).scale(RN) for k in range(N)]


def support(K, N, phi, q):
    """h_phi(q): max over the piece's vertices (centre 0) of v . e(q), exact."""
    vs = piece_vertices(K, N, Pt(K.const(0), K.const(0)), phi)
    u = e(K, q)
    best = None
    for v in vs:
        d = v.dot(u)
        if best is None or (d - best).sign() > 0:
            best = d
    return best


def corner_piece(K, N, M, s, phi, omega):
    """A piece with orientation phi placed in the apex corner of the container
    (the corner at e(1/2)), touching both edges of that corner, then the
    whole picture rotated by omega (a multiple of 2/M, which maps the
    container to itself). Returns (centre, orientation)."""
    RM = K.const(1) / (K.sinpi(F(1, M)) * 2)
    apex = Pt(K.const(0), s * RM)
    qp, qm = F(1, 2) - F(1, M), F(1, 2) + F(1, M)
    npl, nmi = e(K, qp), e(K, qm)
    # n.(c - apex) = -h(n)  for n = n+, n-
    b1 = npl.dot(apex) - support(K, N, phi, qp)
    b2 = nmi.dot(apex) - support(K, N, phi, qm)
    det = npl.x * nmi.y - npl.y * nmi.x
    cx = (b1 * nmi.y - npl.y * b2) / det
    cy = (npl.x * b2 - b1 * nmi.x) / det
    c = Pt(cx, cy)
    return rot(K, c, omega), phi + omega


def check_packing(K, N, M, s, pieces, u_angle):
    """pieces: [(centre Pt, phi)], two of them; the first must lie on the side
    u.x <= t of the separating line, the second on u.x >= t."""
    RM = K.const(1) / (K.sinpi(F(1, M)) * 2)
    rM = RM * K.cospi(F(1, M))
    normals = [e(K, F(1, 2) + F(1, M) + F(2 * j, M)) for j in range(M)]
    report = {"vertices_on_container_edges": [], "strict_min_slack": None}
    min_slack = None
    verts = []
    for pi_, (c, phi) in enumerate(pieces):
        vs = piece_vertices(K, N, c, phi)
        verts.append(vs)
        for k, v in enumerate(vs):
            for j, m in enumerate(normals):
                slack = s * rM - m.dot(v)
                sg = slack.sign()
                if sg < 0:
                    raise AssertionError("piece %d vertex %d outside edge %d" % (pi_, k, j))
                if sg == 0:
                    report["vertices_on_container_edges"].append((pi_, k, j))
                else:
                    fs = float(slack)
                    min_slack = fs if min_slack is None else min(min_slack, fs)
    report["strict_min_slack"] = min_slack
    u = e(K, u_angle)
    a_vals = [u.dot(v) for v in verts[0]]
    b_vals = [u.dot(v) for v in verts[1]]
    amax = a_vals[0]
    for v in a_vals[1:]:
        if (v - amax).sign() > 0:
            amax = v
    bmin = b_vals[0]
    for v in b_vals[1:]:
        if (v - bmin).sign() < 0:
            bmin = v
    gap = bmin - amax
    sg = gap.sign()
    if sg < 0:
        raise AssertionError("the line does not separate the pieces")
    report["separation_gap_is_zero"] = (sg == 0)
    report["vertices_on_line_A"] = [k for k, v in enumerate(a_vals) if v == amax]
    report["vertices_on_line_B"] = [k for k, v in enumerate(b_vals) if v == bmin]
    # vertices the two pieces have in common (both coordinates equal, exactly).
    # When the pieces touch (gap 0), a common vertex lies on the line
    # u.x = amax = bmin, because it is in both pieces.
    report["common_vertices"] = [(i, j) for i, a in enumerate(verts[0]) for j, b in enumerate(verts[1])
                                 if a.x == b.x and a.y == b.y]
    return report


def site_pose(c, phi, N):
    """Float pose in the site's convention: vertex k at theta + pi/2 + 2 pi k/N,
    so theta = phi + pi/N - pi/2 (mod 2 pi / N)."""
    import math
    th = float((phi + F(1, N) - F(1, 2)) % F(2, N)) * math.pi
    return {"x": float(c.x), "y": float(c.y), "theta": th}
