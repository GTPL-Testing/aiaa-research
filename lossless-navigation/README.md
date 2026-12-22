# lossless-navigation: two AIAA student-conference papers and what backs them

Powered-descent guidance research of Propulsive Landers at Georgia Tech (GTPL). The question was whether lossless
convexification (LCvx), which solves 3-DOF powered-descent guidance exactly as one convex program, extends to 5-DOF and
6-DOF landers whose thrust direction is tied to a finite-rate attitude. It does not, and the answer is machine-checked
in Lean 4. What we fly instead is a single convex program that gives up completeness to stay sound and fast.

This folder holds the two papers and only what their claims rest on: the Lean proofs, the certificates, the numerics and
the software behind every number. Both papers cite this repository for that. Older drafts, the comprehensive paper,
the agents' working notes and the session transcript were removed on 2026-12-21; they are still in git history.

| Path | What |
|---|---|
| [`aiaa-2027-impossibility/`](aiaa-2027-impossibility/) | Paper 1: *Lossless Convexification Is Impossible for Attitude-Rate-Limited Powered Descent* (10 pages). |
| [`aiaa-2027-algorithm/`](aiaa-2027-algorithm/) | Paper 2: *A Sound Single Convex Program for Powered-Descent Guidance of a Gimbaled Lander* (11 pages). The planner is CoP-SOCP. |
| [`lean/`](lean/) | The machine-checked proofs (Lake project `LcvxObstruction`), cited by both papers: the impossibility theorems, the soundness of CoP-SOCP (`SOUNDNESS.md`), and the analysis behind the gimbal-only certificates (`TVC-REDUCTION.md`). `MODEL.md` maps each Lean definition to the mathematics. |
| [`math/`](math/) | Long-form proofs: the impossibility theorems (`02`), the gimbal-only certificates (`06`, with the commands to re-verify them in `verify-tvc-report.md`), and the proof that every CoP-SOCP plan is flyable (`10`). |
| [`numerics/`](numerics/) | The gimbal-only certificates and their exact-arithmetic re-verification (`proof-tvc/`, with the 7 s case in `proof-tvc/tf7/repaired/`; `verify-tvc/` and `verify-tvc-arb/`, which checks the localization bounds in interval arithmetic), the reachable-set and effect-size studies, and the independent second reader's checks (`independent-check/`). |
| [`solver/`](solver/) | CoP-SOCP, the successive-convexification baseline, the scripts and results behind the algorithm paper and the hop-ring figure, and the tests. Benchmarks: [`solver/RESULTS-FLAT.md`](solver/RESULTS-FLAT.md). |
| [`simulations/`](simulations/) | Four flights from the papers in 3D: open `simulations/index.html` in a browser. |
| [`context/vehicle.md`](context/vehicle.md) | The vehicle constants the papers and numerics use (80 kg, 400 to 1000 N). The current flight values live in the `lander` repository. |

## Building the papers

From each paper's folder:

```bash
latexmk -pdf main.tex
```

Figures are rebuilt with `../solver/.venv/bin/python make_figures.py` from the same folder; they read `solver/results/`.

## Checking the results

**Lean proofs** (about 10 minutes; needs [elan](https://github.com/leanprover/elan)):
```bash
cd lean/LcvxObstruction
lake exe cache get
lake build
lake env lean Verify.lean
```
Expected last line: `PASS: all 138 cited declarations exist and depend only on propext, Classical.choice, Quot.sound.`

**Gimbal-only certificates** (Python with numpy, scipy, mpmath, python-flint, casadi):
```bash
cd numerics/verify-tvc
python exact_cert.py 120 cone 0 1.5 100
```
The full command list is in `math/verify-tvc-report.md`, sections 7 and 9 to 11.

**Planner and benchmarks:** `cd solver && pytest`, then `scripts/example_landing.py`; the commands that regenerate
every benchmark table are at the top of `solver/RESULTS-FLAT.md`.

Python environments (`.venv/`) and Lean build caches (`.lake/`) are not committed.
