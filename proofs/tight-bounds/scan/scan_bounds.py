#!/usr/bin/env python3
"""Scan the flat problems for best known values that meet, or fall below, the rigorous lower bound.

Usage:
    python3 proofs/tight-bounds/scan/scan_bounds.py [--out DIR] [SITE.jsonl] > report.json

With --out, also writes DIR/scan-summary.json and DIR/scan-site-flagged.csv.

Reads data/records.json (the literature) and, if given, the site's best entries downloaded by
fetch_site.py. For every flat problem it encloses the five rules of flatLowerBound
(packages/geometry/src/flat-bounds.ts) in rigorous intervals (rigorous.py):

  area, proven (same problem), Groemer-Oler (disks), inscribed disk (polygons), fewer pieces.

The rules "proven", "inscribed disk" and "fewer pieces" use published values of proven problems. A
published value is a decimal that the source rounded or truncated, so it is replaced here by the
interval of exact values it allows:

  an integer display              -> exactly that integer
  a decimal of at most 4 places   -> exactly that decimal (Friedman's exact rationals, s = 13/2 = 6.5)
  a display ending in "+"         -> [v, v + 10^-(p-1)]   (truncated, then perhaps doubled or halved)
  any other decimal               -> [v - 10^-(p-1), v + 10^-(p-1)]

with v the printed number and p its display_precision. The lower ends are rigorous lower bounds for
the proven value. For the proven disk values that enter the inscribed-disk rule, the closed forms of
exact_values.py (checked against these intervals first) replace the intervals. The result for each problem is an interval [B_lo, B_hi]: B_lo is a rigorous lower
bound for the optimum; the exact value of the largest rule (with the exact proven values in place of
the printed ones) lies in [B_lo, B_hi].

A best known value is
  * a candidate (bound met) if it agrees with some point of [B_lo, B_hi] to a relative 1e-9;
  * below the bound if it is certainly smaller than B_lo.
For a literature value the "value" is itself the interval its display allows (same rules as above);
for a site entry it is the stored double, an exact rational.

The output is JSON: counts, the candidates and the cases below the bound, each with the rule that
attains the bound and its ingredients.
"""

import json
import math
import os
import sys
from fractions import Fraction

sys.dont_write_bytecode = True  # no __pycache__ in the repository
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from exact_values import EXACT_DISK, check_against_records  # noqa: E402
from rigorous import DI, FP, PI, SQRT3, dmax, piece_area, trig  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
REL = 1e-9
SHAPES = [0] + list(range(3, 101))
MAX_P = 500


def display_interval(rec):
    """The exact values a printed literature value allows, as a pair of Fractions."""
    d = rec["display"].strip()
    p = rec["display_precision"]
    plus = d.endswith("+")
    v = Fraction(d.rstrip("+"))
    if not plus and ("." not in d or p <= 4):
        # an integer, or a short decimal without "+": an exact value (Friedman prints s = 13/2 = 6.5)
        return v, v
    # Ten units of the printed precision p: a value converted from the source's units by a factor 2
    # keeps p but doubles the uncertainty (Friedman's r = .577+ is stored as the diameter 1.154+, p = 3,
    # exact value 1.1547...). A wider interval can only add candidates.
    u = Fraction(1, 10 ** (p - 1))
    return (v, v + u) if plus else (v - u, v + u)


def frac_di(lo, hi):
    """A double interval that contains [lo, hi] (Fractions)."""
    a, b = float(lo), float(hi)
    if Fraction(a) > lo:
        a = math.nextafter(a, -math.inf)
    if Fraction(b) < hi:
        b = math.nextafter(b, math.inf)
    return DI(a, b)


class Bounds:
    def __init__(self, records):
        # proven ingredients: (N, M) -> {P: (lo, hi) Fractions}
        self.proven = {}
        for r in records:
            if r["status"] in ("proven", "trivial_tiling"):
                self.proven.setdefault((r["N"], r["M"]), {})[r["P"]] = display_interval(r)
        # closed forms of the proven disk values, each checked against its printed interval
        flat = {(0, M, P): iv for (N, M), d in self.proven.items() if N == 0 for P, iv in d.items()}
        self.exact_checked = check_against_records(flat)
        for (M, P), (_, f) in EXACT_DISK.items():
            x = f()
            self.proven[(0, M)][P] = (x.lower(), x.upper())
        self._disk = {}
        self._const = {}
        self._go = {}
        self._trig_di = {}
        self._upto = {}

    def tdi(self, n, which):
        key = (n, which)
        if key not in self._trig_di:
            self._trig_di[key] = trig(n)[which].to_di()
        return self._trig_di[key]

    def proven_di(self, N, M, P):
        iv = self.proven.get((N, M), {}).get(P)
        return None if iv is None else frac_di(*iv)

    def best_proven_upto(self, N, M, P, strict):
        """max over P' <= P (P' < P if strict) of the proven interval, with the P' of the largest lower end."""
        if (N, M) not in self.proven:
            return None, None
        key = (N, M, P, strict)
        if key not in self._upto:
            self._upto[key] = self._best_proven_upto(N, M, P, strict)
        return self._upto[key]

    def _best_proven_upto(self, N, M, P, strict):
        best, bestP = None, None
        for Q, iv in self.proven.get((N, M), {}).items():
            if Q > P or (strict and Q == P):
                continue
            di = frac_di(*iv)
            if best is None:
                best, bestP = di, Q
            else:
                if di.lo > best.lo:
                    bestP = Q
                best = dmax(best, di)
        return best, bestP

    def consts(self, N, M):
        key = (N, M)
        if key not in self._const:
            A = piece_area(N)
            if M == 0:
                cA = (A / PI).to_di()  # area bound = 2 sqrt(P A / pi)
            else:
                cA = (A * 4 * trig(M)["tan"] / M).to_di()  # area bound = sqrt(P A 4 tan(pi/M) / M)
            self._const[key] = cA
        return self._const[key]

    def area(self, N, M, P):
        s = self.consts(N, M).scale(P).sqrt()
        return s.scale(2) if M == 0 else s

    def groemer(self, M, P):
        if (M, P) not in self._go:
            self._go[(M, P)] = self._groemer(M, P)
        return self._go[(M, P)]

    def _groemer(self, M, P):
        n1 = P - 1
        if M == 0:
            alpha = (2 * PI / SQRT3).to_di()
            beta = PI.to_di()
        else:
            t = trig(M)["tan"]
            alpha = (2 * M * t / SQRT3).to_di()
            beta = (M * t).to_di()
        if n1 == 0:
            a = DI(0.0, 0.0)
        else:
            den = beta.add(beta.mul(beta).add(alpha.scale(4 * n1)).sqrt())
            a = DI(2.0 * n1, 2.0 * n1).div(den)
        if M == 0:
            return a.scale(2).add(DI(1.0, 1.0))
        t = self.tdi(M, "tan")
        return t.mul(a).scale(2).add(t)

    def disk(self, M, P):
        """D(M, P): the disk bound used by the inscribed-disk rule, with the rule that gives it."""
        key = (M, P)
        if key not in self._disk:
            cands = [(self.area(0, M, P), "area"), (self.groemer(M, P), "Groemer-Oler")]
            pv, pq = self.best_proven_upto(0, M, P, False)
            if pv is not None:
                cands.append((pv, f"proven 0/{M}/{pq}"))
            best = cands[0][0]
            for c, _ in cands[1:]:
                best = dmax(best, c)
            rule = max(cands, key=lambda c: c[0].lo)[1]
            self._disk[key] = (best, rule)
        return self._disk[key]

    def bound(self, N, M, P, skip_same=False):
        """[B_lo, B_hi] and the rule with the largest lower end, with its description."""
        rules = [(self.area(N, M, P), "area", "")]
        same = None if skip_same else self.proven_di(N, M, P)
        if same is not None:
            rules.append((same, "proven", f"{N}/{M}/{P}"))
        if N == 0:
            rules.append((self.groemer(M, P), "groemer", ""))
        else:
            d, why = self.disk(M, P)
            rules.append((self.tdi(N, "cot").mul(d), "inscribed disk", why))
        fv, fq = self.best_proven_upto(N, M, P, True)
        if fv is not None:
            rules.append((fv, "fewer pieces", f"{N}/{M}/{fq}"))
        best = rules[0][0]
        for r in rules[1:]:
            best = dmax(best, r[0])
        top = max(rules, key=lambda r: r[0].lo)
        return best, top[1], top[2]


def classify(vlo, vhi, b):
    """Compare a value interval [vlo, vhi] (Fractions) with a bound interval b (DI)."""
    blo, bhi = Fraction(b.lo), Fraction(b.hi)
    below = vhi < blo
    near = vlo <= bhi * (1 + Fraction(REL)) and vhi >= blo * (1 - Fraction(REL))
    # relative position of the value's midpoint against the bound's lower end, for reporting only
    rel = float(((vlo + vhi) / 2 - blo) / blo)
    return below, near, rel


def export(out, outdir):
    """Write the summary (counts, literature results) and the flagged site entries as CSV."""
    import csv

    os.makedirs(outdir, exist_ok=True)
    lit, site = out["literature"], out["site"]
    summary = {
        "literature_best_known_checked": lit["checked"],
        "literature_candidates": lit["candidates"],
        "literature_below": lit["below"],
        "literature_all_statuses_below": out["literature_all_statuses_below"],
        "site_pairs": site["pairs"],
        "site_entries_checked": site["checked"],
        "site_candidates": len(site["candidates"]),
        "site_below": len(site["below"]),
        "exact_disk_values_checked": len(EXACT_DISK),
    }
    with open(os.path.join(outdir, "scan-summary.json"), "w") as f:
        json.dump(summary, f, indent=1)
        f.write("\n")
    with open(os.path.join(outdir, "scan-site-flagged.csv"), "w") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["kind", "N", "M", "P", "site_score", "site_id", "bound_lo", "bound_hi", "rule", "ingredient", "rel_gap"])
        for kind in ("below", "candidates"):
            for r in sorted(site[kind], key=lambda r: (r["N"], r["M"], r["P"])):
                w.writerow([kind[:-1] if kind == "candidates" else kind, r["N"], r["M"], r["P"], repr(r["score"]), r["id"],
                            repr(r["bound_lo"]), repr(r["bound_hi"]), r["rule"], r["ingredient"], f"{r['rel_gap']:.3e}"])


def main():
    args = sys.argv[1:]
    outdir = None
    if "--out" in args:
        i = args.index("--out")
        outdir = args[i + 1]
        del args[i : i + 2]
    site_path = args[0] if args else None
    with open(os.path.join(ROOT, "data", "records.json")) as f:
        records = json.load(f)["records"]
    B = Bounds(records)
    out = {"literature": {"checked": 0, "candidates": [], "below": []}, "site": {"checked": 0, "candidates": [], "below": [], "pairs": 0}}

    lit_status = {(r["N"], r["M"], r["P"]): r["status"] for r in records}
    # every literature value, whatever its status, against the bound computed without its own entry
    # (the "proven" rule of a proven record is its own value)
    out["literature_all_statuses_below"] = []
    for r in records:
        N, M, P = r["N"], r["M"], r["P"]
        b, rule, why = B.bound(N, M, P, skip_same=True)
        vlo, vhi = display_interval(r)
        if vhi < Fraction(b.lo):
            out["literature_all_statuses_below"].append({
                "N": N, "M": M, "P": P, "status": r["status"], "display": r["display"],
                "bound_lo": b.lo, "rule": rule, "ingredient": why})
    for r in records:
        if r["status"] != "best_known":
            continue
        N, M, P = r["N"], r["M"], r["P"]
        b, rule, why = B.bound(N, M, P)
        vlo, vhi = display_interval(r)
        below, near, rel = classify(vlo, vhi, b)
        out["literature"]["checked"] += 1
        row = {
            "N": N, "M": M, "P": P, "display": r["display"], "citation": r.get("citation", ""),
            "bound_lo": b.lo, "bound_hi": b.hi, "rule": rule, "ingredient": why, "rel_gap": rel,
        }
        if below:
            out["literature"]["below"].append(row)
        elif near:
            out["literature"]["candidates"].append(row)

    if site_path:
        with open(site_path) as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                d = json.loads(line)
                N, M = d["N"], d["M"]
                out["site"]["pairs"] += 1
                for P, score, eid, ver in d["site"]:
                    b, rule, why = B.bound(N, M, P)
                    s = Fraction(score)
                    below, near, rel = classify(s, s, b)
                    out["site"]["checked"] += 1
                    if below or near:
                        row = {
                            "N": N, "M": M, "P": P, "score": score, "id": eid, "verification": ver,
                            "literature_status": lit_status.get((N, M, P)),
                            "bound_lo": b.lo, "bound_hi": b.hi, "rule": rule, "ingredient": why, "rel_gap": rel,
                        }
                        out["site"]["below" if below else "candidates"].append(row)
    json.dump(out, sys.stdout, indent=1)
    print(file=sys.stdout)
    if outdir:
        export(out, outdir)
    lit, site = out["literature"], out["site"]
    print(
        f"literature: {lit['checked']} best_known checked, {len(lit['candidates'])} candidates, {len(lit['below'])} below"
        f" (all statuses: {len(out['literature_all_statuses_below'])} below);"
        f" site: {site['pairs']} pairs, {site['checked']} entries, {len(site['candidates'])} candidates, {len(site['below'])} below",
        file=sys.stderr,
    )


if __name__ == "__main__":
    main()
