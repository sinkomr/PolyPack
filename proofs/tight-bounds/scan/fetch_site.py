#!/usr/bin/env python3
"""Download the live site's best entry per P for every (N, M) pair, read-only.

Usage:  python3 -I proofs/tight-bounds/scan/fetch_site.py OUT.jsonl

For every pair listed by GET /api/records/pairs, one GET /api/records?N=..&M=.. is made, one at a
time, with a short pause between requests. Each line of OUT.jsonl is one pair:

    {"N": .., "M": .., "site": [[P, score, id, verification], ...]}

Only the leader of each P is kept (the site's own `site` list), with no names. A pair already in
OUT.jsonl is skipped, so an interrupted run resumes. Standard library only.
"""

import gzip
import json
import os
import sys
import time
import urllib.error
import urllib.request

BASE = "https://polypack.fly.dev"
HEADERS = {"Accept-Encoding": "gzip", "User-Agent": "polypack-bound-scan"}
PAUSE = 0.05


def get(path):
    """GET a JSON document, retrying with back-off on transient errors."""
    delay = 2.0
    for attempt in range(8):
        try:
            req = urllib.request.Request(BASE + path, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=60) as r:
                body = r.read()
                if r.headers.get("Content-Encoding") == "gzip":
                    body = gzip.decompress(body)
                return json.loads(body)
        except (urllib.error.URLError, TimeoutError, ConnectionError, json.JSONDecodeError) as e:
            code = getattr(e, "code", None)
            print(f"  {path}: {e} (attempt {attempt + 1})", file=sys.stderr)
            if code == 429:
                delay = max(delay, 60.0)
            time.sleep(delay)
            delay = min(delay * 2, 300.0)
    raise RuntimeError(f"giving up on {path}")


def main():
    out = sys.argv[1]
    done = set()
    if os.path.exists(out):
        with open(out) as f:
            for line in f:
                line = line.strip()
                if line:
                    d = json.loads(line)
                    done.add((d["N"], d["M"]))
    pairs = get("/api/records/pairs")["pairs"]
    todo = [(p["N"], p["M"]) for p in pairs if p.get("site") and (p["N"], p["M"]) not in done]
    print(f"{len(pairs)} pairs, {len(done)} done, {len(todo)} to fetch", file=sys.stderr)
    t0 = time.time()
    with open(out, "a") as f:
        for i, (N, M) in enumerate(todo):
            d = get(f"/api/records?N={N}&M={M}")
            site = [[e["P"], e["score"], e["id"], e.get("verification")] for e in d.get("site", [])]
            f.write(json.dumps({"N": N, "M": M, "site": site}, separators=(",", ":")) + "\n")
            f.flush()
            if (i + 1) % 200 == 0:
                rate = (i + 1) / (time.time() - t0)
                print(f"  {i + 1}/{len(todo)}  {rate:.1f} pairs/s", file=sys.stderr)
            time.sleep(PAUSE)


if __name__ == "__main__":
    main()
