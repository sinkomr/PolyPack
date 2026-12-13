"""Mutation tests: both checkers must reject wrong inputs, so that their
"passed" is not vacuous.

  - seven corrupted certificates (an interval dropped, a derivative entry
    relabelled as a plain bound, a side flipped, a wrong list of tight pairs,
    a bound attached to the wrong pair, a second-order entry relabelled as
    first order, the second-order pairs removed);
  - s* moved by +-10^-6 (moved down, the constructions must fail; moved up,
    the exact values at the tight directions become negative), for every
    problem; for 5/6/2, whose lower bound is a written proof, the closed-form
    identity s* = r_5 + R_5 must fail instead;
  - the domino of 4/5/2 alone with s* moved down by 10^-6 (each checker's
    domino check by itself must reject it).

Run from the repository root (about 15 seconds):
  python3 proofs/two-pieces/python/test_mutations.py
"""

import copy
import json
import os
import subprocess
import sys
import tempfile
from fractions import Fraction as F

sys.dont_write_bytecode = True  # no __pycache__ next to the sources
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
CERTS = os.path.join(HERE, "..", "certificates")
TS = os.path.join(HERE, "..", "ts", "checker2.ts")

import check_two_pieces as C  # noqa: E402
from wedge_bound import Problem, verify_certificate  # noqa: E402
from construction import check_packing  # noqa: E402


def ts_run(problem, env_extra):
    env = dict(os.environ)
    env.update(env_extra)
    p = subprocess.run(["npx", "tsx", TS, problem], cwd=ROOT, env=env, capture_output=True, text=True)
    lines = (p.stdout + p.stderr).strip().splitlines()
    why = [ln.strip() for ln in lines if ln.strip().startswith("Error")][:1] or lines[-1:]
    return p.returncode == 0 and "ALL CHECKS PASSED" in p.stdout, why


def py_verify(problem, cert, shift=F(0)):
    sp = C.PROBLEMS[problem]
    P = Problem(sp["N"], sp["M"], sp["n"], lambda K: sp["s"](K) + shift, problem)
    try:
        verify_certificate(P, cert)
        return True, ""
    except AssertionError as e:
        return False, str(e)


def py_run(problem, shift):
    """the full checker-1 run for one problem with s* shifted"""
    sp = C.PROBLEMS[problem]
    old = sp["s"]
    sp["s"] = lambda K: old(K) + shift
    try:
        # the closed-form identities (and the exact contact pattern, which
        # holds only at s* itself) would stop a shifted s* at once; skip
        # them (except for 5/6/2, where they are the only check of s*) so
        # that the constructions and the certificate must catch it
        C.run(problem, False, skip_identities=(problem != "5/6/2"))
        return True, ""
    except (AssertionError, ArithmeticError) as e:
        return False, str(e)
    finally:
        sp["s"] = old


def py_domino(shift):
    """checker 1's domino check alone, with s* shifted"""
    sp = C.PROBLEMS["4/5/2"]
    P = Problem(4, 5, sp["n"], lambda K: sp["s"](K) + shift, "4/5/2")
    try:
        check_packing(P.K, 4, 5, P.sstar, C.domino_pieces(P.K, P.sstar), F(1, 2))
        return True, ""
    except (AssertionError, ArithmeticError) as e:
        return False, str(e)


def mutations():
    c45 = json.load(open(os.path.join(CERTS, "lemma7-4-5.json")))
    c65 = json.load(open(os.path.join(CERTS, "lemma7-6-5.json")))
    out = []
    m = copy.deepcopy(c45)
    del m["entries"][40]
    out.append(("drop an S interval", "4/5/2", m))
    m = copy.deepcopy(c45)
    next(e for e in m["entries"] if e["kind"] == "dT")["kind"] = "S"
    out.append(("dT entry relabelled S", "4/5/2", m))
    m = copy.deepcopy(c45)
    e = next(e for e in m["entries"] if e["kind"] == "dT")
    e["side"] = -e["side"]
    out.append(("dT side flipped", "4/5/2", m))
    m = copy.deepcopy(c45)
    m["anchors"][0]["zero_pairs"] = ["ee"]
    out.append(("wrong tight pairs", "4/5/2", m))
    m = copy.deepcopy(c45)
    next(e for e in m["entries"] if e["kind"] == "T")["pair"] = "ee"
    out.append(("T entry on the wrong pair", "4/5/2", m))
    m = copy.deepcopy(c65)
    e = next(e for e in m["entries"] if e["kind"] == "d2T")
    e["kind"], e["side"] = "dT", 1
    out.append(("d2T entry relabelled dT", "6/5/2", m))
    m = copy.deepcopy(c65)
    m["anchors"][0]["second_order_pairs"] = []
    out.append(("second-order pairs removed", "6/5/2", m))
    return out


def main():
    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        for i, (label, problem, cert) in enumerate(mutations()):
            d = os.path.join(tmp, str(i))
            os.makedirs(d)
            N, M, _ = problem.split("/")
            with open(os.path.join(d, "lemma7-%s-%s.json" % (N, M)), "w") as f:
                json.dump(cert, f)
            ok1, why1 = py_verify(problem, cert)
            ok2, why2 = ts_run(problem, {"TWO_PIECES_CERT_DIR": d})
            status = "rejected by both" if not ok1 and not ok2 else "NOT REJECTED"
            failures += ok1 or ok2
            print("%-30s %s: %s | %s | %s" % (label, problem, status, why1[:60], " ".join(why2)[:80]))
    for problem in ["4/5/2", "5/6/2", "6/5/2", "7/6/2"]:
        for shift in (F(-1, 10 ** 6), F(1, 10 ** 6)):
            ok1, why1 = py_run(problem, shift)
            ok2, why2 = ts_run(problem, {"TWO_PIECES_S_SHIFT": str(shift)})
            status = "rejected by both" if not ok1 and not ok2 else "NOT REJECTED"
            failures += ok1 or ok2
            print("%-30s %s: %s | %s | %s" % ("s* shifted by %s" % shift, problem, status, why1[:60], " ".join(why2)[:80]))
    shift = F(-1, 10 ** 6)
    ok1, why1 = py_domino(shift)
    ok2, why2 = ts_run("4/5/2", {"TWO_PIECES_S_SHIFT": str(shift), "TWO_PIECES_DOMINO_ONLY": "1"})
    status = "rejected by both" if not ok1 and not ok2 else "NOT REJECTED"
    failures += ok1 or ok2
    print("%-30s %s: %s | %s | %s" % ("domino alone, s* %s" % shift, "4/5/2", status, why1[:60], " ".join(why2)[:80]))
    if failures:
        print("MUTATION TESTS: %d mutation(s) not rejected" % failures)
        sys.exit(1)
    print("MUTATION TESTS: every mutation rejected by both checkers")


if __name__ == "__main__":
    main()
