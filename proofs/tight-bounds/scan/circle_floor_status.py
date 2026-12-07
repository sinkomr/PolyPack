#!/usr/bin/env python3
"""Which exact optima of docs/proofs/circle-container-floor.md are not recorded as proven?

Usage:  python3 proofs/tight-bounds/scan/circle_floor_status.py [SITE.jsonl] > circle-floor-status.csv

The page proves rho(N, P) = F(N, P), site score 2F = sqrt(rho0(P)^2 cot^2(pi/N) + 1), for
  * P = 1 and every N >= 3 (Section 3, edge cases: one piece centred in the circle, score 2 R_N);
  * Theorem 2: the 148 pairs (N, P), N <= 100, with q_P | N;
  * Theorem 3: the 30 further pairs (N, 6) with N even, 3 not dividing N, 10 <= N <= 100, N != 14.
For each pair this prints the status of data/records.json (no record, best_known, proven, ...), and,
given the site file of fetch_site.py, the site's best entry with its relative difference from 2F.
The values 2F are enclosed rigorously (rigorous.py), so "equal" means within a relative 1e-9 and
"below" means certainly below.
"""

import json
import os
import sys
from fractions import Fraction

sys.dont_write_bytecode = True  # no __pycache__ in the repository
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rigorous import FP, trig  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
S2, S3, S5, S6 = (FP.of(k).sqrt() for k in (2, 3, 5, 6))

# rho0(P) for unit circles (the site's circle-in-circle score), and q_P, from Theorem 2's table
THEOREM2 = {
    2: (FP.of(2), 2),
    3: (1 + 2 / S3, 12),
    4: (1 + S2, 8),
    5: (1 + 1 / trig(5)["sin"], 20),
    6: (FP.of(3), 3),
    7: (FP.of(3), 6),
    8: (1 + 1 / trig(7)["sin"], 28),
    9: (1 + 1 / trig(8)["sin"], 16),
    11: (1 + 1 / trig(9)["sin"], 36),
    13: (2 + S5, 10),
    19: (1 + S2 + S6, 24),
}


def score(N, rho0):
    c = trig(N)["cot"]
    return (rho0 * rho0 * c * c + 1).sqrt()


def pairs():
    out = []
    for N in range(3, 101):
        out.append((N, 1, "P = 1 (Section 3)", FP.of(1)))
    for P, (rho0, q) in THEOREM2.items():
        for N in range(3, 101):
            if N % q == 0:
                out.append((N, P, "Theorem 2", rho0))
    for N in range(10, 101):
        if N % 2 == 0 and N % 3 != 0 and N != 14:
            out.append((N, 6, "Theorem 3", FP.of(3)))
    return out


def main():
    with open(os.path.join(ROOT, "data", "records.json")) as f:
        recs = {(r["N"], r["M"], r["P"]): r for r in json.load(f)["records"]}
    site = {}
    if len(sys.argv) > 1:
        with open(sys.argv[1]) as f:
            for line in f:
                d = json.loads(line)
                if d["M"] == 0 and d["N"] >= 3:
                    for P, sc, eid, ver in d["site"]:
                        site[(d["N"], P)] = (sc, eid)
    rows = []
    for N, P, why, rho0 in pairs():
        v = score(N, rho0)
        r = recs.get((N, 0, P))
        status = r["status"] if r else "no record"
        row = {"N": N, "P": P, "theorem": why, "score_2F": float(v.lower()), "records_status": status,
               "records_display": r["display"] if r else None}
        if (N, P) in site:
            sc, eid = site[(N, P)]
            rel = float((Fraction(sc) - v.lower()) / v.lower())
            row.update({"site_score": sc, "site_id": eid, "site_rel": rel,
                        "site_vs_2F": "below" if Fraction(sc) < v.lower() * (1 - Fraction(1, 10**9)) else
                        ("equal" if Fraction(sc) <= v.upper() * (1 + Fraction(1, 10**9)) else "above")})
        else:
            row["site_vs_2F"] = "no open site entry" if site else "not read"
        rows.append(row)
    import csv

    w = csv.writer(sys.stdout, lineterminator="\n")
    keys = ["N", "P", "theorem", "score_2F", "records_status", "records_display", "site_score", "site_id", "site_rel", "site_vs_2F"]
    w.writerow(keys)
    for r in rows:
        w.writerow([("%.15f" % r[k]) if k == "score_2F" else (("%.2e" % r[k]) if k == "site_rel" and k in r else r.get(k, "")) for k in keys])
    from collections import Counter

    print(Counter((r["theorem"].split(" (")[0], r["records_status"]) for r in rows), file=sys.stderr)
    print(Counter((r["theorem"].split(" (")[0], r["site_vs_2F"]) for r in rows), file=sys.stderr)


if __name__ == "__main__":
    main()
