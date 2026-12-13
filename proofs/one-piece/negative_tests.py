#!/usr/bin/env python3
"""Adversarial tests: both exact checkers must reject corrupted certificates.

Each mutation below breaks one ingredient of a certificate of
certificates.json; the script writes the mutated certificate to a temporary
file, runs check_one_piece.py (with plain python3 and with python3 -O, which
strips assert statements) and check-one-piece.ts on it, and requires all three
runs to exit with a failure. It also runs both checkers on the unmodified file
and requires success (the -O run on two of the listed cases). It checks that
check_one_piece.py contains no assert statement, so that no check depends on
Python's debug mode. Finally it puts typos into a copy of
docs/proofs/one-piece.md (a closed form, a digit, a weight, a contact, a
rotation) and requires the page check of check_one_piece.py to reject each.
Run from the repository root, after check_one_piece.py has written results.json:

    python3 proofs/one-piece/negative_tests.py
"""
import ast
import copy
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
CERT = os.path.join(HERE, "certificates.json")
CHECKER = os.path.join(HERE, "check_one_piece.py")


class TestFailure(Exception):
    pass


def require(cond, msg):
    if not cond:
        raise TestFailure(msg)


def run_py(path, optimize=False, extra=()):
    out = os.path.join(tempfile.gettempdir(), "one-piece-negative-results.json")
    cmd = [sys.executable] + (["-O"] if optimize else []) + [CHECKER, "--cert", path, "--out", out] + list(extra)
    p = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True,
                       env=dict(os.environ, PYTHONDONTWRITEBYTECODE="1"))
    return p.returncode == 0, p.stdout + p.stderr


def run_ts(path):
    p = subprocess.run(["npx", "tsx", os.path.join(HERE, "check-one-piece.ts"), path],
                       cwd=ROOT, capture_output=True, text=True)
    return p.returncode == 0, p.stdout + p.stderr


def case(doc, key):
    for c in doc["cases"]:
        if f"{c['N']}/{c['M']}" == key:
            return c
    raise KeyError(key)


def mutations(doc):
    """Yield (description, mutated document) pairs; each mutated document holds one case."""
    def single(key, fn, desc):
        d = copy.deepcopy(doc)
        c = case(d, key)
        fn(c)
        d["cases"] = [c]
        return desc, d

    def flip_theta(c):
        c["theta_star"] = 1 - c["theta_star"]
    yield single("7/6", flip_theta, "7/6: theta* moved to the other endpoint")
    yield single("8/7", flip_theta, "8/7: theta* moved to the other endpoint")

    def theta_two(c):
        c["theta_star"] = 2
    yield single("4/7", theta_two, "4/7: theta_star set to 2 (not an end of [0, pi/L])")

    def other_vertex(c):
        c["vertices"][0] = (c["vertices"][0] + 1) % c["N"]
    yield single("3/7", other_vertex, "3/7: a certificate vertex replaced by its neighbour")
    yield single("7/4", other_vertex, "7/4: a certificate vertex replaced by its neighbour")

    def drop_tight(c):
        c["tight"] = c["tight"][1:]
    yield single("5/7", drop_tight, "5/7: one tight contact removed from the list")

    def extra_tight(c):
        for j in range(c["M"]):
            for k in range(c["N"]):
                if [j, k] not in c["tight"]:
                    c["tight"].append([j, k])
                    return
    yield single("7/5", extra_tight, "7/5: a non-contact added to the tight list")

    def bad_pin(c):
        for j in range(c["M"]):
            for k in range(c["N"]):
                if [j, k] not in c["tight"] and j != c["pins"][0][0]:
                    c["pins"][1] = [j, k]
                    return
    yield single("6/7", bad_pin, "6/7: a pin replaced by a constraint that is not tight")

    def unbalanced(c):
        c["support"] = [0, 1, 2]
    yield single("4/7", unbalanced, "4/7: support replaced by three consecutive sides (not balanced)")

    def wrong_L(c):
        c["L"] = c["L"] * 2
    yield single("8/3", wrong_L, "8/3: L doubled")

    def swap_support(c):
        a = (c["support"][0] + 1) % c["M"]
        c["support"] = sorted([a, (a + c["M"] // 2) % c["M"]])
    yield single("7/8", swap_support, "7/8: support replaced by another antipodal pair")

    def side_out_of_range(c):
        c["support"][-1] += c["M"]
    yield single("7/6", side_out_of_range, "7/6: a support side index shifted by M (out of range)")


PAGE_MUTATIONS = [
    ("Table 1: an angle in a closed form of rho*", r"$\cos\frac{\pi}{14}\cos\frac{\pi}{28}$ |",
     r"$\cos\frac{\pi}{14}\cos\frac{\pi}{27}$ |"),
    ("Table 1: a closed form of s", r"$\dfrac{\cos\frac{\pi}{42}}{2\sqrt3\sin\frac{\pi}{14}}$",
     r"$\dfrac{\cos\frac{\pi}{42}}{2\sqrt2\sin\frac{\pi}{14}}$"),
    ("Table 2: one digit of a decimal", "| 6/7/1 | 0.92784078368222746357 |", "| 6/7/1 | 0.92784078368222746457 |"),
    ("Table 3: a weight", r"| 8/7/1 | 56 | $\pi/56$ | (2, 6), (5, 2), (6, 3) | $\sin\tfrac{2\pi}{7}$",
     r"| 8/7/1 | 56 | $\pi/56$ | (2, 6), (5, 2), (6, 3) | $\sin\tfrac{3\pi}{7}$"),
    ("Table 4: a contact", "| 7/6/1 | (2, 6), (1, 5) | (1, 5), (2, 6), (4, 1), (5, 2) |",
     "| 7/6/1 | (2, 6), (1, 5) | (1, 5), (2, 6), (4, 1), (5, 3) |"),
    ("Table 6: an optimal rotation", r"| 12/11/1 | 1.124501605726075 | $\pi/132$ |",
     r"| 12/11/1 | 1.124501605726075 | $0$ |"),
]


def no_assert_statements():
    """check_one_piece.py must not rely on assert (python3 -O removes asserts)."""
    tree = ast.parse(open(CHECKER).read())
    lines = [n.lineno for n in ast.walk(tree) if isinstance(n, ast.Assert)]
    require(not lines, f"check_one_piece.py has assert statements at lines {lines}")
    print("check_one_piece.py contains no assert statement")


def page_tests():
    """Each typo in a copy of the page must make the page check fail."""
    sys.dont_write_bytecode = True      # leave no __pycache__ in the repository
    sys.path.insert(0, HERE)
    import check_one_piece as C
    certs = json.load(open(CERT))["cases"]
    results = json.load(open(os.path.join(HERE, "results.json")))["results"]
    text = open(C.PAGE).read()
    quiet = lambda *a: None
    C.check_page(results, certs, quiet)        # the page as committed passes
    bad = 0
    for desc, old, new in PAGE_MUTATIONS:
        require(text.count(old) == 1, f"mutation anchor not found once: {desc}")
        with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as fh:
            fh.write(text.replace(old, new))
            path = fh.name
        saved = C.PAGE
        C.PAGE = path
        try:
            C.check_page(results, certs, quiet)
            print(f"page, {desc}: NOT REJECTED")
            bad += 1
        except C.CheckFailure as e:
            print(f"page, {desc}: rejected ({e})")
        finally:
            C.PAGE = saved
            os.unlink(path)
    return bad


def first_failure(out):
    lines = [ln for ln in out.splitlines() if "FAILED" in ln or "Error" in ln]
    return lines[0] if lines else "passed"


def main():
    no_assert_statements()
    ok_py, out_py = run_py(CERT)
    ok_ts, out_ts = run_ts(CERT)
    require(ok_py, "the unmodified certificates must pass check_one_piece.py: " + first_failure(out_py))
    require(ok_ts, "the unmodified certificates must pass check-one-piece.ts: " + first_failure(out_ts))
    ok_opt, out_opt = run_py(CERT, optimize=True, extra=["--only", "7/6,8/7"])
    require(ok_opt, "python3 -O must accept the unmodified 7/6 and 8/7: " + first_failure(out_opt))
    print("unmodified certificates: both checkers pass (and python3 -O passes 7/6, 8/7)")
    failures = 0
    for desc, d in mutations(json.load(open(CERT))):
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as fh:
            json.dump(d, fh)
            path = fh.name
        try:
            py, o_py = run_py(path)
            pyo, o_pyo = run_py(path, optimize=True)
            ts, o_ts = run_ts(path)
        finally:
            os.unlink(path)
        rejected = not py and not pyo and not ts
        if not rejected:
            failures += 1
        print(f"{desc}: {'rejected by both checkers' if rejected else 'NOT REJECTED'}")
        print(f"    python:    {first_failure(o_py)}")
        print(f"    python -O: {first_failure(o_pyo)}")
        print(f"    ts:        {first_failure(o_ts)}")
    failures += page_tests()
    if failures:
        print(f"{failures} mutation(s) not rejected")
        sys.exit(1)
    print("all mutations rejected (certificates by both checkers, also under python3 -O; "
          "page typos by the page check)")


if __name__ == "__main__":
    try:
        main()
    except TestFailure as e:
        print("FAILED:", e)
        sys.exit(1)
