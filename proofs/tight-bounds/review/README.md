# Review checks for docs/proofs/tight-bounds.md

These checks were written separately from the code in `proofs/tight-bounds/check`, `families` and `scan`. They do not import that code. Run them from the repository root.

| command | time | checks |
|---|---|---|
| `python3 proofs/tight-bounds/review/exact_packings.py` | 6 s | exact arithmetic in Q(√2) and Q(√3), using Python fractions. It rebuilds the packings of Theorems 1 and 2 from the certificates, reading them with the site's pose convention. It rebuilds the packings of Theorems 3 and 6 for N = 8 (`sq_2`, `sq_5`, grids), N = 6 (`tri_4`, `hex_3`) and N = 12 (grids, T_2 to T_8, H_1 to H_4, `tri_4`, `hex_2`, `hex_3`, and T_k less one disk for k = 2, 3, 4). Containment uses the container's half-planes. Disjoint interiors are checked by exact Sutherland–Hodgman clipping: the intersection must have area 0. This method differs from the separating-axis test and the z3 test. The script also checks that the side equals cot(π/N)·D exactly. It includes two negative tests: the side lowered by 1e-9, and a touching piece moved by 1e-9. |
| `python3 -I proofs/tight-bounds/review/site_compare.py CACHE_DIR` | 2 min (network) | enumerates the values claimed by Theorems 1–6 from their statements. It compares them with `data/records.json` and with the live site's best entries. It uses read-only GET requests to `/api/records`, one at a time, and caches the JSON in CACHE_DIR. Floating point is used here only to search for gaps well above rounding error. |
