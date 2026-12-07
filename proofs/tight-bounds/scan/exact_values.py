"""Closed forms of the proven disk values that enter the inscribed-disk rule, in the site's units.

The published values in data/records.json are decimals that the sources truncated (Friedman) or
rounded (Packomania); a scan that only knows the decimal cannot tell whether a best known value equals
the bound. The closed forms below are the ones printed in the records' own citations (Friedman's
Packing Center gives s for circles of radius 1 in a polygon of side s; the site's disks have diameter
1, so each value is half the printed one). Each is checked against its printed decimal by
`check_against_records`, which the scan runs first: an error in this table stops the scan.

Each entry: (M, P) -> (text of the closed form, function returning an FP enclosure).
"""

from fractions import Fraction

from rigorous import FP, trig

S2 = FP.of(2).sqrt()
S3 = FP.of(3).sqrt()
S5 = FP.of(5).sqrt()
S6 = FP.of(6).sqrt()
S13 = FP.of(13).sqrt()
S33 = FP.of(33).sqrt()
H = FP.of(Fraction(1, 2))


def tan36():
    return trig(5)["tan"]


def sin36():
    return trig(5)["sin"]


EXACT_DISK = {
    # disks of diameter 1 in an equilateral triangle (Friedman, Circles in Triangles; s/2)
    (3, 1): ("sqrt3", lambda: S3),
    (3, 2): ("1 + sqrt3", lambda: 1 + S3),
    (3, 3): ("1 + sqrt3", lambda: 1 + S3),
    (3, 4): ("2 sqrt3", lambda: 2 * S3),
    (3, 5): ("2 + sqrt3", lambda: 2 + S3),
    (3, 6): ("2 + sqrt3", lambda: 2 + S3),
    (3, 7): ("1 + 2 sqrt3", lambda: 1 + 2 * S3),
    (3, 8): ("1 + sqrt3 + sqrt33/3", lambda: 1 + S3 + S33 / 3),
    (3, 9): ("3 + sqrt3", lambda: 3 + S3),
    (3, 10): ("3 + sqrt3", lambda: 3 + S3),
    (3, 11): ("2 + sqrt3 + 2 sqrt6/3", lambda: 2 + S3 + 2 * S6 / 3),
    (3, 12): ("2 + 2 sqrt3", lambda: 2 + 2 * S3),
    (3, 15): ("4 + sqrt3", lambda: 4 + S3),
    # in a square (Friedman, Circles in Squares; s/2)
    (4, 1): ("1", lambda: FP.of(1)),
    (4, 2): ("1 + sqrt2/2", lambda: 1 + S2 / 2),
    (4, 3): ("1 + sqrt2/4 + sqrt6/4", lambda: 1 + S2 / 4 + S6 / 4),
    (4, 4): ("2", lambda: FP.of(2)),
    (4, 5): ("1 + sqrt2", lambda: 1 + S2),
    (4, 6): ("1 + 6/sqrt13", lambda: 1 + 6 / S13),
    (4, 7): ("2 + sqrt3/2", lambda: 2 + S3 / 2),
    (4, 8): ("1 + (sqrt2 + sqrt6)/2", lambda: 1 + (S2 + S6) / 2),
    (4, 9): ("3", lambda: FP.of(3)),
    (4, 14): ("3 + sqrt3/2", lambda: 3 + S3 / 2),
    (4, 15): ("2 + (sqrt2 + sqrt6)/2", lambda: 2 + (S2 + S6) / 2),
    (4, 16): ("4", lambda: FP.of(4)),
    (4, 18): ("1 + 12/sqrt13", lambda: 1 + 12 / S13),
    (4, 23): ("1 + sqrt2 + sqrt6", lambda: 1 + S2 + S6),
    (4, 24): ("3 + (sqrt2 + sqrt6)/2", lambda: 3 + (S2 + S6) / 2),
    # in a regular pentagon (Friedman, Circles in Pentagons; s/2)
    (5, 1): ("tan 36deg", lambda: tan36()),
    (5, 2): ("tan 36deg + (sqrt5 - 1)/2", lambda: tan36() + (S5 - 1) / 2),
    (5, 5): ("tan 36deg + 1", lambda: tan36() + 1),
    (5, 6): ("tan 36deg + 2 sin 36deg", lambda: tan36() + 2 * sin36()),
    # in a regular hexagon (Friedman, Circles in Hexagons; s/2)
    (6, 1): ("1/sqrt3", lambda: 1 / S3),
    (6, 2): ("1/2 + 1/sqrt3", lambda: H + 1 / S3),
    (6, 3): ("2/sqrt3", lambda: 2 / S3),
    (6, 6): ("1 + 1/sqrt3", lambda: 1 + 1 / S3),
    (6, 7): ("1 + 1/sqrt3", lambda: 1 + 1 / S3),
    (6, 18): ("2 + 1/sqrt3", lambda: 2 + 1 / S3),
    (6, 19): ("2 + 1/sqrt3", lambda: 2 + 1 / S3),
}


def check_against_records(proven_intervals):
    """Every closed form must lie in the interval its record's printed decimal allows.
    proven_intervals: {(0, M, P): (lo, hi)} (Fractions). Returns the list of problems checked."""
    checked = []
    for (M, P), (text, f) in EXACT_DISK.items():
        iv = proven_intervals.get((0, M, P))
        if iv is None:
            raise AssertionError(f"0/{M}/{P}: no proven record for the closed form {text}")
        x = f()
        lo, hi = iv
        if not (x.lower() >= lo and x.upper() <= hi):
            raise AssertionError(f"0/{M}/{P}: {text} = {float(x.lower())} is outside the printed interval [{float(lo)}, {float(hi)}]")
        checked.append((M, P, text))
    return checked
