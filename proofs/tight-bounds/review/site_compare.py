#!/usr/bin/env python3
"""Review check: compare every value claimed on docs/proofs/tight-bounds.md with data/records.json and
with the live site (read-only GET requests, one at a time). Standard library only.

Usage:  python3 -I proofs/tight-bounds/review/site_compare.py CACHE_DIR

The claimed values are enumerated here from the statements of Theorems 1-6 (not from the prover's
files) and evaluated in floating point; a valid known packing below a claimed optimum by more than a
relative 1e-12 would refute it and is reported. CACHE_DIR keeps the downloaded JSON (one file per pair).
Floating point is adequate here because the check looks for gaps far above rounding; it carries no
claim of the page.
"""

import json
import math
import os
import sys
import time
import urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
BASE = "https://polypack.fly.dev/api/records"


def cot(n):
    return 1 / math.tan(math.pi / n)


def claims():
    c = {}
    s2, s3 = math.sqrt(2), math.sqrt(3)

    def add(N, M, P, v, th):
        c.setdefault((N, M, P), (v, th))

    for N in range(8, 101, 8):
        add(N, 4, 2, cot(N) * (1 + s2 / 2), "Thm 1/3")
        add(N, 4, 5, cot(N) * (1 + s2), "Thm 2/3")
    for M in range(3, 101):
        add(0, M, 1, math.tan(math.pi / M), "Thm 4")
        for N in range(M, 101, M):
            add(N, M, 1, cot(N) * math.tan(math.pi / M), "Thm 4")
    for k in range(1, 23):
        add(4, 4, k * k, k, "Thm 5")
        add(3, 3, k * k, k, "Thm 5")
    for k in range(1, 10):
        add(3, 6, 6 * k * k, k, "Thm 5")
    for N in range(4, 101, 4):
        for k in (2, 3, 4):
            add(N, 4, k * k, (cot(N) if N else 1) * k, "Thm 6a")
    for N in [0] + list(range(12, 101, 12)):
        f = cot(N) if N else 1
        for k in range(2, 32):
            add(N, 3, k * (k + 1) // 2, f * (k - 1 + s3), "Thm 6b")
        for k in range(1, 13):
            add(N, 6, 3 * k * (k + 1) + 1, f * (k + 1 / s3), "Thm 6c")
        if N:
            add(N, 6, 2, f * (0.5 + 1 / s3), "Thm 6d hex_2")
            add(N, 3, 2, f * (1 + s3), "Thm 6d T2-1")
            add(N, 3, 5, f * (2 + s3), "Thm 6d T3-1")
            add(N, 3, 9, f * (3 + s3), "Thm 6d T4-1")
    for N in range(6, 101, 3):
        add(N, 3, 4, cot(N) * 2 * s3, "Thm 6d tri_4")
    for N in range(6, 101, 6):
        add(N, 6, 3, cot(N) * 2 / s3, "Thm 6d hex_3")
    return c


def fetch(N, M, cache):
    fn = os.path.join(cache, f"{N}-{M}.json")
    if os.path.exists(fn):
        with open(fn) as f:
            return json.load(f)
    req = urllib.request.Request(f"{BASE}?N={N}&M={M}", headers={"User-Agent": "polypack-review"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                data = json.loads(r.read())
            break
        except Exception as ex:  # noqa: BLE001
            if attempt == 3:
                raise
            time.sleep(2 + 3 * attempt)
    with open(fn, "w") as f:
        json.dump(data, f)
    return data


def main():
    cache = sys.argv[1]
    os.makedirs(cache, exist_ok=True)
    cl = claims()
    with open(os.path.join(ROOT, "data", "records.json")) as f:
        recs = json.load(f)["records"]
    lit = {(r["N"], r["M"], r["P"]): r for r in recs}
    pairs = sorted({(N, M) for N, M, _ in cl})
    n_site = n_lit = 0
    below = []
    worst_site = 0.0
    lit_bad = []
    for N, M in pairs:
        data = fetch(N, M, cache)
        site = {e["P"]: e for e in data.get("site", [])}
        for (n, m, p), (v, th) in cl.items():
            if (n, m) != (N, M):
                continue
            if p in site:
                n_site += 1
                rel = (site[p]["score"] - v) / v
                worst_site = min(worst_site, rel)
                if rel < -1e-12:
                    below.append((n, m, p, th, v, site[p]["score"], site[p]["id"], rel))
            r = lit.get((n, m, p))
            if r is not None and isinstance(r.get("value"), (int, float)):
                n_lit += 1
                disp = r.get("display", "")
                prec = r.get("display_precision", 12)
                # the literature value is at least its printed lower end; allow ten units of the last digit
                if "+" in disp:
                    hi = r["value"] + 10 ** (1 - prec)
                    lo = r["value"]
                else:
                    hi = r["value"] + 10 ** (1 - prec)
                    lo = r["value"] - 10 ** (1 - prec)
                if v > hi * (1 + 1e-12) or v < lo * (1 - 1e-12):
                    lit_bad.append((n, m, p, th, v, disp, r["status"]))
    print(f"pairs fetched: {len(pairs)}; claims: {len(cl)}; with a site entry: {n_site}; with a literature record: {n_lit}")
    print(f"most negative relative difference site - claim: {worst_site:.3e}")
    print(f"site entries below a claim by more than 1e-12 relative: {len(below)}")
    for b in below:
        print("  BELOW", b)
    print(f"literature records inconsistent with a claim: {len(lit_bad)}")
    for b in lit_bad:
        print("  LIT", b)
    return 0 if not below and not lit_bad else 1


if __name__ == "__main__":
    sys.exit(main())
