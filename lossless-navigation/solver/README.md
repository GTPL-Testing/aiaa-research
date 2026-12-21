# solver/: the software behind the algorithm paper

The landing algorithm of [`../aiaa-2027-algorithm/`](../aiaa-2027-algorithm/) (CoP-SOCP, called planner F in the
code), the baselines it is compared with, and the scripts and results behind every number in that paper and in the
hop-ring figure of [`../aiaa-2027-impossibility/`](../aiaa-2027-impossibility/). Its proof is
[`../math/10-landing-proof.md`](../math/10-landing-proof.md); the benchmarks are in [RESULTS-FLAT.md](RESULTS-FLAT.md).
The flight version, with its porting notes, lives in the `lander` repository
([`gnc/guidance/python/LANDING-ALGORITHM.md`](https://github.com/Propulsive-Landers-GT/lander/blob/main/gnc/guidance/python/LANDING-ALGORITHM.md)).

| Path | What |
|---|---|
| `gtpl_guidance/landing.py`, `fcg.py`, `flat.py`, `flatcert.py` | CoP-SOCP: entry point, its convex program, the centre-of-percussion formulas and spline, the limit check and open-loop replay. |
| `gtpl_guidance/fuelbound.py` | The certified continuous-time fuel and final-time lower bounds. |
| `gtpl_guidance/scvx6dof.py` | Baseline: standard 6-DOF successive convexification (SCvx). |
| `gtpl_guidance/aacg.py`, `certify.py` | An earlier attitude-aware planner, still run as a baseline in the Monte Carlo scripts. |
| `gtpl_guidance/lcvx3dof.py`, `reference_nlp.py` | The 3-DOF relaxation and the IPOPT reference used by the hop-ring audit. |
| `gtpl_guidance/sim6dof.py`, `dynamics.py`, `attitude.py`, `rotations.py`, `params.py`, `guidance.py` | Closed-loop 6-DOF plant and tracker, vehicle and planner parameters. |
| `scripts/`, `results/`, `tests/` | Experiment drivers, their outputs (the JSON the paper figures read), and the pytest suite. |

## Running

```bash
uv venv --python 3.12 .venv && uv pip install --python .venv/bin/python numpy scipy cvxpy clarabel ecos casadi matplotlib pytest
.venv/bin/python -m pytest -q                       # tests
.venv/bin/python scripts/example_landing.py         # the landing algorithm on one descent
```

The commands that regenerate each benchmark table are at the top of [RESULTS-FLAT.md](RESULTS-FLAT.md). The paper
figures are rebuilt by `make_figures.py` in each paper folder, which reads `results/`.
