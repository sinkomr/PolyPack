"""Re-run the z3 certificates in proofs/disks/z3 and check that they are not vacuous.

Run from the repository root:

    python3 proofs/disks/python/z3_check.py

For every file proofs/disks/z3/*.smt2 (written by the TypeScript checker B):

  1. the whole file is run with z3; there must be exactly one answer per (push) block, and every
     answer must be `unsat` (each block asserts the negation of one exact fact);
  2. the common preamble alone (everything before the first (push): the declaration of g, the
     minimal polynomial Psi_N(g) = 0, the isolating interval of g, and the define-fun
     definitions) is run with (check-sat-using qfnra-nlsat); the answer must be `sat`.

Step 2 shows that the axioms are consistent, so the `unsat` answers of step 1 come from the
negated facts and not from contradictory assumptions. Standard library only; needs the z3 CLI.
"""

import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True

Z3_DIR = Path(__file__).resolve().parents[1] / "z3"


def z3(args, text=None):
    out = subprocess.run(["z3", *args], input=text, capture_output=True, text=True, check=False)
    return out.stdout.split()


def main():
    files = sorted(Z3_DIR.glob("*.smt2"))
    failures = 0
    total = 0
    for f in files:
        src = f.read_text()
        blocks = src.count("(push)")
        answers = z3(["-T:900", str(f)])
        ok_queries = len(answers) == blocks and all(a == "unsat" for a in answers)
        preamble = src.split("(push)", 1)[0] + "(check-sat-using qfnra-nlsat)\n"
        pre = z3(["-in", "-T:300"], preamble)
        ok_pre = pre == ["sat"]
        total += len(answers)
        status = "ok" if ok_queries and ok_pre else "FAIL"
        failures += status == "FAIL"
        print(f"{f.name:<18} {len(answers):>3}/{blocks:<3} unsat: {ok_queries}; preamble alone: {' '.join(pre) or '(no answer)'}  {status}")
    print(f"{len(files)} files, {total} queries")
    if failures or not files:
        print(f"{failures} FAILURES")
        sys.exit(1)
    print("all z3 queries unsat, every preamble sat")


if __name__ == "__main__":
    main()
