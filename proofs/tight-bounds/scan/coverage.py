#!/usr/bin/env python3
"""Every problem settled on docs/proofs/tight-bounds.md, against the literature and the live site.

Usage:
    python3 proofs/tight-bounds/scan/coverage.py REPORT.json [SITE.jsonl] > results/coverage.csv

REPORT.json is the output of scan_bounds.py; SITE.jsonl the download of fetch_site.py (optional).
Lists each instance (N, M, P) of Theorems 1-6 with N, M <= 100 and P <= 500, its exact value (a
rigorous enclosure, printed to 15 digits), the source of its lower bound and what that source is
(column lower_bound_basis: "proved here", "proved here; cites Oler's inequality [FG69, read]",
"cited, not read" or "unproved literature claim"), the status of data/records.json and the site's best
entry, and whether the scan flagged it as a candidate. On stderr it prints the scan's candidates that
no theorem covers, and the flagged problems counted by theorem and basis.

This is a cross-reference table: it carries no step of any proof. The theorems are proved on the
page; the inputs REPORT.json and SITE.jsonl come from the read-only download of the live site
(about 45 minutes, not committed), so this command is not re-runnable from the repository alone.
"""

import csv
import json
import os
import sys
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # no __pycache__ in the repository
sys.path.insert(0, HERE)
from rigorous import FP, trig  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


def cot(N):
    return trig(N)["cot"]


def qd(a, b, d):
    return FP.of(Fraction(a)) + FP.of(Fraction(b)) * FP.of(d).sqrt()


def instances():
    out = []  # (N, M, P, theorem, closed form, FP value, lower-bound source)
    S2 = FP.of(2).sqrt()
    out.append((8, 4, 2, "Theorem 1", "2 + 3 sqrt2/2", 2 + 3 * S2 / 2, "Lemma 4(a)"))
    out.append((8, 4, 5, "Theorem 2", "3 + 2 sqrt2", 3 + 2 * S2, "Lemma 4(b)"))
    for N in range(16, 101, 8):
        out.append((N, 4, 2, "Theorem 3", f"cot(pi/{N}) (1 + sqrt2/2)", cot(N) * (1 + S2 / 2), "Lemma 4(a)"))
        out.append((N, 4, 5, "Theorem 3", f"cot(pi/{N}) (1 + sqrt2)", cot(N) * (1 + S2), "Lemma 4(b)"))
    for M in range(3, 101):
        out.append((0, M, 1, "Theorem 4", f"tan(pi/{M})", trig(M)["tan"], "Lemma 5"))
        for N in range(M, 101, M):
            v = FP.of(1) if N == M else cot(N) * trig(M)["tan"]
            out.append((N, M, 1, "Theorem 4", "1" if N == M else f"cot(pi/{N}) tan(pi/{M})", v, "Lemma 5"))
    for k in range(2, 23):
        out.append((4, 4, k * k, "Theorem 5", f"{k}", FP.of(k), "area"))
        out.append((3, 3, k * k, "Theorem 5", f"{k}", FP.of(k), "area"))
    for k in range(1, 10):
        out.append((3, 6, 6 * k * k, "Theorem 5", f"{k}", FP.of(k), "area"))
    # disks at the Groemer-Oler bound
    S3 = FP.of(3).sqrt()
    for k in range(2, 32):
        out.append((0, 3, k * (k + 1) // 2, "Theorem 6(b)", f"{k - 1} + sqrt3", k - 1 + S3, "[Ol61]"))
    for k in range(1, 13):
        out.append((0, 6, 3 * k * (k + 1) + 1, "Theorem 6(c)", f"{k} + 1/sqrt3", k + 1 / S3, "[Ol61]"))
    with open(os.path.join(HERE, "..", "results", "family-instances.json")) as f:
        fam = json.load(f)
    for e in fam:
        if e["family"] in ("sq_2", "sq_5"):
            continue  # Theorems 1-3 above
        a, b, d = e["D_value"]
        D = qd(a, b, d)
        fam = e["family"]
        if "Trivial" in e["lower_bound"]:
            tag = "conditional"
        elif " - 1" in fam:
            tag = "Theorem 6(d)"  # T_k or H_k less one disk
        else:
            tag = "Theorem 6" + {"grid": "(a)", "T": "(b)", "H": "(c)"}.get(fam.split("_")[0], "(d)")
        out.append((e["N"], e["M"], e["P"], tag, f"cot(pi/{e['N']}) ({e['D']})", cot(e["N"]) * D, e["lower_bound"]))
    # one instance per problem: Theorems 1-2 before 3, and the first listed otherwise
    seen = {}
    for row in out:
        key = row[:3]
        if key not in seen:
            seen[key] = row
    return list(seen.values())


def basis(lb):
    """What the lower bound of an instance rests on."""
    if lb.startswith("Lemma") or lb == "area":
        return "proved here"
    if lb.startswith("[Ol61]"):
        return "proved here; cites Oler's inequality [FG69, read]"
    if lb in ("[Sc65]", "[We83]", "[Me93]"):
        return "cited, not read"
    if "Trivial" in lb:
        return "unproved literature claim"
    raise ValueError(lb)


def main():
    with open(sys.argv[1]) as f:
        report = json.load(f)
    site = {}
    if len(sys.argv) > 2:
        with open(sys.argv[2]) as f:
            for line in f:
                d = json.loads(line)
                for P, sc, eid, ver in d["site"]:
                    site[(d["N"], d["M"], P)] = (sc, eid)
    with open(os.path.join(ROOT, "data", "records.json")) as f:
        recs = {(r["N"], r["M"], r["P"]): r for r in json.load(f)["records"]}
    cands = {(r["N"], r["M"], r["P"]) for r in report["site"]["candidates"]} | {(r["N"], r["M"], r["P"]) for r in report["literature"]["candidates"]}
    below = {(r["N"], r["M"], r["P"]) for r in report["site"]["below"]}
    w = csv.writer(sys.stdout, lineterminator="\n")
    w.writerow(["N", "M", "P", "theorem", "value", "value_decimal", "lower_bound", "lower_bound_basis", "records_status",
                "records_display", "site_best", "site_id", "site_rel", "scan"])
    covered = set()
    from collections import Counter

    flagged_by = Counter()
    rows = sorted(instances(), key=lambda r: (r[0], r[1], r[2]))
    for N, M, P, th, text, v, lb in rows:
        covered.add((N, M, P))
        if (N, M, P) in cands or (N, M, P) in below:
            flagged_by[(th, lb, basis(lb))] += 1
        r = recs.get((N, M, P))
        sc = site.get((N, M, P))
        rel = "" if sc is None else f"{float((Fraction(sc[0]) - v.lower()) / v.lower()):.2e}"
        scan = "candidate" if (N, M, P) in cands else ("below (rounding)" if (N, M, P) in below else "")
        w.writerow([N, M, P, th, text, f"{float(v.lower()):.15f}", lb, basis(lb), r["status"] if r else "no record",
                    r["display"] if r else "", "" if sc is None else repr(sc[0]), "" if sc is None else sc[1], rel, scan])
    missing = sorted((cands | below) - covered)
    print(f"{len(rows)} instances; scan candidates and below-bound entries: {len(cands | below)}; not covered by a theorem: {len(missing)}", file=sys.stderr)
    print("flagged problems covered, by theorem, lower-bound source and basis:", file=sys.stderr)
    for (th, lb, ba), n in sorted(flagged_by.items()):
        print(f"  {n:4d}  {th:13s} {lb:28s} {ba}", file=sys.stderr)
    by_basis = Counter()
    for (th, lb, ba), n in flagged_by.items():
        by_basis[ba] += n
    for ba, n in sorted(by_basis.items()):
        print(f"  total {n:4d}  {ba}", file=sys.stderr)
    by = Counter()
    for N, M, P in missing:
        by[(M, P)] += 1
    for (M, P), n in sorted(by.items()):
        Ns = [N for (N, MM, PP) in missing if MM == M and PP == P]
        print(f"  M={M} P={P}: {n} (N = {', '.join(map(str, Ns))})", file=sys.stderr)


if __name__ == "__main__":
    main()
