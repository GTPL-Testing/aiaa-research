# Results: the landing algorithm (planner F) against successive convexification and planner B

Generated 2026-12-21 with the corrected mass properties (J_t 25.10 kg m², L 0.580 m when full, ε = 0.541 m; `../context/vehicle.md` section 1).
Every number was recomputed, including the final times. The version of 2026-11-10 (git history) used J_t 63.6 kg m² and ε = 1.35 m. The algorithm is described in [`LANDING-ALGORITHM.md`](https://github.com/Propulsive-Landers-GT/lander/blob/main/gnc/guidance/python/LANDING-ALGORITHM.md) and proved
sound in [`../math/10-landing-proof.md`](../math/10-landing-proof.md). Here it is called **F**. It is compared with

- **S**: standard 6-DoF successive convexification (`gtpl_guidance/scvx6dof.py`, unchanged from the earlier SCvx study),
- **B**: attitude-aware convex guidance (`gtpl_guidance/aacg.py`, unchanged).

All three use the same vehicle, planning limits (throttle 440 to 920 N, gimbal 10°, tilt 20°, glide slope 10° in the
air and none for hops), plant, tracker, disturbances, cases and random seeds as the earlier planner-B and SCvx studies. B and
S were run on the same machine alongside F (Apple M5, 3 jobs at a time, single-threaded BLAS). Solver times are
Clarabel's own. Rows marked "latency" or "4x slower" depend on the measured solver times, so they do not repeat exactly
(section 4).

F is the shipped configuration unless a row says otherwise: one fixed SOCP per plan with 16 spline spans, default
references, the arrive-in-hover terminal condition with fallback, and no information carried from one plan to the next.

## Summary

| | S (SCvx) | B | F |
|---|---|---|---|
| convex programs per plan, open loop | 25 to 38 | 9 to 37 | **1** |
| solver time per plan, open loop (median) | 0.68 s | 0.44 s | **0.025 s** |
| fuel against the best of B and S, same final time | reference | reference | +0.08 % mean, +0.21 % max |
| minimum final time, in-air | reference | reference | +0.03 to +0.20 s |
| plan holds its limits between grid points | checked on a finer grid | checked on a finer grid | **by construction** (Theorem F) |
| open-loop replay error in its own model | 7 nm to 24 µm | 0.1 to 1.9 mm | **at most 68 nm** |
| open-loop replay error against the plant's mass table (median) | **0.13 m** | **0.11 m** | 0.37 m |
| closed loop with solver time counted, in-air: lateral error, median / p95 | 11.5 / 22.4 cm | 10.8 / 23.9 cm | **0.4 / 2.2 cm** |
| same, touchdown speed, median / p95 | 0.16 / 0.33 m/s | 0.25 / 0.60 m/s | **0.13 / 0.21 m/s** |
| same, landings within limits (in-air, hops) | 40/40, 29/30 | 39/40, 25/30 | **40/40, 30/30** |
| needs an initial trajectory, trust region, penalty weights, iteration budget | yes | yes | **no** |

F does not win on fuel for pad hops (+2 %), on minimum flight time, on open-loop error against the plant's mass table, or, if
every planner is given zero computation time and the same replan rate, on lateral accuracy (medians are close, S has the smaller tail). Section 9 lists every place it is worse.

Reproduce (from `solver/`, with the environment of README.md):

```bash
OMP_NUM_THREADS=1 .venv/bin/python scripts/run_openloop_flat.py
```
```bash
OMP_NUM_THREADS=1 .venv/bin/python scripts/replay_flat.py
```
```bash
OMP_NUM_THREADS=1 .venv/bin/python scripts/run_hop_flat.py
```
```bash
OMP_NUM_THREADS=1 .venv/bin/python scripts/run_mc_flat.py --scenario inair --n 40 --workers 3 --methods B,S,Blat,Slat,Sh,Shlat,Slat4,Fplain,F10plainown,F5x4plainown,F10plain,F10own25,F10,F10hard,F,F0
```
```bash
OMP_NUM_THREADS=1 .venv/bin/python scripts/run_mc_flat.py --scenario hop --n 30 --workers 3 --methods B,S,Blat,Slat,Sh,Shlat,Slat4,Fplain,F10plainown,F5x4plainown,F10plain,F10own25,F10,F10hard,F,F0
```
```bash
.venv/bin/python scripts/report_flat.py && .venv/bin/python scripts/plot_flat.py
```

`report_flat.py` prints every table below from `results/*_flat.json`, `replay_flat.json`, `stress_flat.json` and
`audit_*.json`.

## 1. Open loop: fuel and solver work (8 in-air scenarios)

All three planners at the same final time, B's minimum certified t_f plus 0.5 s, which is where the closed loop
operates. "Lower bound" is the 3-DoF relaxation at that t_f. "F, one SOCP" is a single solve with default references.

| scenario | t_f [s] | lower bound [kg] | B [kg] | S [kg] | F, one SOCP [kg] | F vs best of B, S | SOCPs B / S / F | solver time B / S / F [s] |
|---|---|---|---|---|---|---|---|---|
| S1 | 8.87 | 3.8455 | 3.8455 | 3.8455 | 3.8455 | +0.00 % | 9 / 25 / 1 | 0.06 / 0.34 / 0.024 |
| S2 | 8.82 | 3.8483 | 3.8585 | 3.8591 | 3.8668 | +0.21 % | 37 / 36 / 1 | 0.52 / 0.73 / 0.025 |
| S3 | 7.71 | 3.5313 | 3.5317 | 3.5315 | 3.5316 | +0.00 % | 25 / 34 / 1 | 0.30 / 0.65 / 0.025 |
| S4 | 8.77 | 3.8998 | 3.9039 | 3.9068 | 3.9062 | +0.06 % | 37 / 38 / 1 | 0.54 / 0.76 / 0.025 |
| S5 | 7.95 | 3.6939 | 3.7018 | 3.7023 | 3.7075 | +0.15 % | 35 / 35 / 1 | 0.53 / 0.75 / 0.024 |
| S6 | 8.61 | 4.0083 | 4.0144 | 4.0148 | 4.0197 | +0.13 % | 37 / 33 / 1 | 0.52 / 0.67 / 0.025 |
| S7 | 7.39 | 3.3499 | 3.3513 | 3.3507 | 3.3506 | -0.00 % | 27 / 33 / 1 | 0.35 / 0.68 / 0.025 |
| S8 | 8.40 | 3.7414 | 3.7447 | 3.7450 | 3.7469 | +0.06 % | 27 / 33 / 1 | 0.35 / 0.67 / 0.026 |

F (one SOCP) vs best of B and S: mean +0.08 %, max +0.21 %. Median solver time: B 0.44 s, S 0.68 s, F 0.025 s (B/F = 18x, S/F = 27x).
F with 2 refinement passes: mean +0.07 %, max +0.19 %, SOCPs [2, 2, 2, 2, 3, 2, 2, 2].
All certificates passed: B True, S True, F True.

At a fixed final time the fuel is almost the same for every planner, because the total impulse is fixed by the
boundary conditions. What differs is the work: one SOCP against 9 to 37.

### Minimum final time

Each planner at the shortest final time it can certify. F's restriction costs it a little flight time, and fuel
follows flight time.

| scenario | min t_f: B [s] | min t_f: F [s] | difference [s] | fuel B at its min [kg] | fuel F at its min [kg] | F vs B |
|---|---|---|---|---|---|---|
| S1 | 8.37 | 8.40 | +0.04 | 3.6336 | 3.6489 | +0.42 % |
| S2 | 8.32 | 8.52 | +0.20 | 3.6700 | 3.7515 | +2.22 % |
| S3 | 7.21 | 7.24 | +0.03 | 3.3190 | 3.3311 | +0.36 % |
| S4 | 8.27 | 8.39 | +0.12 | 3.6999 | 3.7511 | +1.38 % |
| S5 | 7.45 | 7.57 | +0.11 | 3.5010 | 3.5486 | +1.36 % |
| S6 | 8.11 | 8.22 | +0.11 | 3.8138 | 3.8652 | +1.35 % |
| S7 | 6.89 | 6.98 | +0.09 | 3.1506 | 3.1765 | +0.82 % |
| S8 | 7.90 | 8.04 | +0.14 | 3.5523 | 3.6027 | +1.42 % |

### Certified lower bounds (added 2026-12-20)

The "lower bound" column above is the 3-DoF relaxation solved with piecewise-constant thrust on 35 intervals. Claim N7
covers it in continuous time only; the discretized number is not guaranteed to be below the continuous optimum. The
certificate in `gtpl_guidance/fuelbound.py` closes that gap. It is Lagrangian (primer-vector) duality with an affine
multiplier lam(t) = l0 + l1 t: integration by parts fixes int lam.(T/m) dt by the boundary data, the pointwise minimum of
||T/m|| - lam.(T/m) over the throttle range and the thrust-pointing cone (tilt limit plus the largest gimbal deflection)
has a closed form, and a one-sided Riemann sum bounds the integral, so the result has no quadrature or discretization
error. Attitude, rates and path constraints are dropped, so the bound holds for every flight of the full 6-DoF model
under any guidance. With the throttle range and cone dropped and ||lam|| <= 1 it reduces to the closed-form two-moment
bound ||B||/t_f + ||D - B/t_f|| (the "moment bound" column; it is the primer-vector bound of Lawden and appears as the
benchmark bound in the LCvx/OS-GLCvx note the team reviewed in December 2026). The same multipliers used as Farkas
certificates prove that no flight of a given duration exists; checked on a 0.01 s grid from 2 s up to the value shown.

| scenario | t_f [s] | moment bound [kg] | certified bound [kg] | 3-DoF ZOH [kg] | B | S | F, one SOCP | certified min t_f, planning / physical [s] | min t_f B / F [s] |
|---|---|---|---|---|---|---|---|---|---|
| S1 | 8.87 | 3.8455 | 3.8455 | 3.8455 | -0.00 % | +0.00 % | +0.00 % | 7.90 / 6.65 | 8.37 / 8.40 |
| S2 | 8.82 | 3.8338 | 3.8477 | 3.8483 | +0.28 % | +0.30 % | +0.50 % | 7.99 / 6.86 | 8.32 / 8.52 |
| S3 | 7.71 | 3.5312 | 3.5313 | 3.5313 | +0.01 % | +0.01 % | +0.01 % | 6.99 / 5.95 | 7.21 / 7.24 |
| S4 | 8.77 | 3.8944 | 3.8996 | 3.8998 | +0.11 % | +0.18 % | +0.17 % | 8.00 / 6.86 | 8.27 / 8.39 |
| S5 | 7.95 | 3.6834 | 3.6936 | 3.6939 | +0.22 % | +0.24 % | +0.38 % | 7.24 / 6.15 | 7.45 / 7.57 |
| S6 | 8.61 | 3.9993 | 4.0080 | 4.0083 | +0.16 % | +0.17 % | +0.29 % | 7.90 / 6.74 | 8.11 / 8.22 |
| S7 | 7.39 | 3.3498 | 3.3499 | 3.3499 | +0.04 % | +0.02 % | +0.02 % | 6.40 / 5.69 | 6.89 / 6.98 |
| S8 | 8.40 | 3.7377 | 3.7413 | 3.7414 | +0.09 % | +0.10 % | +0.15 % | 7.65 / 6.46 | 7.90 / 8.04 |

B above the certified bound: mean +0.11 %, max +0.28 %.
S above the certified bound: mean +0.13 %, max +0.30 %.
F1 above the certified bound: mean +0.19 %, max +0.50 %.

What this adds:

- **The planners' fuel is now measured against the true optimum, not against each other.** At these final times no flight
  by any planner can use less than the certified bound, and F is at most 0.50 % above it (mean 0.19 %). B and S are at most
  0.30 % above it.
- **The 3-DoF ZOH number was right.** It agrees with the certified bound to 0.015 %, so the earlier "lower bound" column
  can be read as a lower bound for these cases.
- **Minimum flight time.** Under the planning limits no flight is shorter than 6.4 to 8.0 s on these scenarios. F's
  minimum t_f is 0.25 to 0.58 s above that bound and B's 0.20 to 0.49 s. The bound ignores the attitude dynamics, so
  part of that gap is the time any real flight needs to rotate; it is an upper limit on F's loss, not a measurement of it.
- **Cost.** Each fuel bound takes 0.1 to 0.3 s (six-parameter search, then one rigorous evaluation). Script:
  `scripts/certify_bounds.py` -> `results/bounds_cert.json`; tests: `tests/test_fuelbound.py`.

## 2. Exactness: open-loop replay

The plan's throttle and gimbal commands are fed, with no feedback, to the full quaternion rigid body with depleting
mass (`flatcert.replay`, DOP853 at 1e-13 tolerance). In F's planning model the landing error is pure integration error:

| | position error | velocity error |
|---|---|---|
| 8 scenarios, upright start at rest | 0.005 to 7.4 nm | up to 3.6 nm/s |
| 8 scenarios, start tilted 3° and rotating at 0.036 rad/s | 7.7 to 68 nm | up to 36 nm/s |

This is for a gimballed engine whose steering force is fully coupled to translation, with mass depletion. It shows
the flat map is the exact inverse of the model, as Lemma 2 of the proof says. It says nothing about model error.

**Model error.** Each planner is exact in its own model and off in the others. In the plant's mass table ε = J_t/(mL) rises by about
4 % over a descent. F holds it constant. B and S freeze J_t and L at their initial values, so their J_t/(mL) rises by 5 %, which is
closer to the plant:

| scenario | B: own model (frozen J, L) | S: own model | F: own model (CoP) | B: plant table | S: plant table | F: plant table |
|---|---|---|---|---|---|---|
| S1 | 1.9e-03 | 7.1e-09 | 4.6e-12 | 0.002 | 0.000 | 0.000 |
| S2 | 1.5e-04 | 2.4e-05 | 7.4e-09 | 0.191 | 0.199 | 0.645 |
| S3 | 9.0e-05 | 1.3e-06 | 1.6e-09 | 0.021 | 0.016 | 0.048 |
| S4 | 2.3e-04 | 1.6e-05 | 1.2e-09 | 0.140 | 0.175 | 0.479 |
| S5 | 3.7e-04 | 1.7e-05 | 1.3e-09 | 0.156 | 0.182 | 0.589 |
| S6 | 3.7e-04 | 1.1e-05 | 6.6e-09 | 0.156 | 0.184 | 0.577 |
| S7 | 1.1e-04 | 2.4e-06 | 1.6e-09 | 0.018 | 0.026 | 0.052 |
| S8 | 3.9e-04 | 5.9e-06 | 2.7e-09 | 0.080 | 0.087 | 0.268 |

F own-model replay: median 1.6e-09 m, max 7.4e-09 m; velocity max 3.6e-09 m/s.
Median plant-table replay error: B 0.110 m, S 0.131 m, F 0.374 m.
F plan peaks over the 8 scenarios: gimbal cone 4.9 deg, gimbal rate 22 deg/s, throttle rate 134 N/s, tilt 15.0 deg, T in [441, 918] N.

The first three columns are each planner in its own model. (F's own-model column was produced by
`run_openloop_flat.py`; the tilted starts above are in `replay_flat.json`.) In the plant-table columns, B and S miss
by about 0.1 m and F by about 0.4 m (at most 0.65 m) with no feedback at all. With the old, wrong inertia this comparison went the other
way (0.43 m against 0.03 m). The closed loop removes these errors for every planner, but this is a real cost of assuming a constant ε.

## 3. Pad-hop map: soundness and completeness

Launch from the pad straight up at v0z and land d metres away after exactly 4 s. "Flyable" means the nonconvex IPOPT
reference found a plan (results/hop_map.json).

| v0z [m/s] | d = 0 m | d = 2 m | d = 4 m | d = 6 m |
|---|---|---|---|---|
| 5.0 | flyable; F ✓ (+0.00 % fuel) | flyable; F ✓ (+0.09 % fuel) | flyable; F ✓ (+0.36 % fuel) | flyable; F ✓ (+1.05 % fuel) |
| 5.5 | flyable; F ✓ (+0.00 % fuel) | flyable; F ✓ (+0.10 % fuel) | flyable; F ✓ (+0.36 % fuel) | flyable; F needs t_f 4.12 s |
| 6.0 | flyable; F ✓ (+0.00 % fuel) | flyable; F needs t_f 4.03 s | flyable; F needs t_f 4.09 s | flyable; F needs t_f 4.28 s |
| 6.5 | none found; F refuses (lands with t_f 4.34 s) | flyable; F needs t_f 4.34 s | none found; F refuses (lands with t_f 4.38 s) | none found; F refuses (lands with t_f 4.50 s) |
| 7.0 | none found; F refuses (lands with t_f 4.66 s) | none found; F refuses (lands with t_f 4.66 s) | none found; F refuses (lands with t_f 4.69 s) | none found; F refuses (lands with t_f 4.75 s) |

F feasible where IPOPT found no flyable plan: 0 of 7. Flyable cells kept at t_f = 4 s: 8 of 13; the rest need 0.03 to 0.34 s more.

- **Sound.** F never accepted a cell where no flyable plan was found. In a second map around the edge of
  feasibility (`audit_hop_ring.py`, v0z 6.36 to 6.52 m/s) it likewise accepted none of the 6 infeasible cells (nor any of the 14 flyable ones).
  That map shows the ring: launched at 6.44 or 6.48 m/s, landings 1, 2 and 3 m away exist and none was found at 0 m.
- **Not complete, as the theorem requires.** At exactly 4 s it keeps 8 of the 13 flyable cells. The others are the
  aggressive ones, where the vehicle must tilt hard to shed vertical impulse; F lands them with a slightly longer
  flight. Where the time of flight is F's to choose (the closed loop below), this costs fuel, not landings.
- 3-DoF LCvx reports "optimal" in all 20 cells, including the 7 where nothing flyable exists (RESULTS.md §2).

## 4. Closed-loop Monte Carlo

Plant: rigid body, pure TVC, mass-dependent J_t and L from the sim table, ±15° gimbal box at 100°/s, throttle 400 to
1000 N at 2000 N/s, RCS roll, wind 0 to 3 m/s with gusts, 2 % thrust noise, Isp error σ = 5 %, gimbal misalignment
σ = 0.2°. One tracker for every planner (CoP-LQR, 50 Hz). Success: touchdown speed ≤ 1 m/s, lateral error ≤ 1 m,
tilt ≤ 5°.

Two protocols:

- **Repo protocol** (as in RESULTS-SCVX.md): replans at 1 Hz, stopped 1.5 s before touchdown, **applied at the instant
  the state was sampled**, every planner at B's minimum final time + 0.5 s.
- **Realistic compute**: a plan computed from the state at time t becomes active at t + its solver time. Each planner
  replans as soon as it can: B and S at most every 0.5 s, F every 0.1 s (stopped 0.6 s before touchdown). F uses its
  own time of flight (smallest feasible + 0.25 s), so nothing in its row depends on B.

### In-air descents (40 cases)

**Repo protocol: 1 Hz replans, plans applied instantly, t_f = B's minimum + 0.5 s for all**

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| B | 39/40 | 8.7 / 16.7 / 28.9 | 0.22 / 0.43 / 0.49 | 0.30 / 1.77 / 5.38 | 3.671 | 344 / 1151 | 18.6 (34) | 4/248 | 21 |
| S (SCvx) | 40/40 | 6.8 / 16.4 / 17.0 | 0.16 / 0.34 / 0.39 | 0.31 / 3.05 / 4.63 | 3.696 | 637 / 2543 | 20.8 (31) | 2/260 | 34 |
| **F (landing algorithm)** | 40/40 | 6.9 / 18.7 / 23.8 | 0.13 / 0.26 / 0.31 | 0.22 / 0.60 / 0.74 | 3.539 | 16 / 236 | 1.1 (8) | 2/237 | 0 |

**Realistic compute: plans applied after their solver time, each planner at its sustainable rate**

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| B | 39/40 | 10.8 / 23.9 / 40.4 | 0.25 / 0.60 / 1.35 | 0.38 / 3.34 / 4.28 | 3.840 | 375 / 1529 | 18.3 (35) | 26/523 | 34 |
| S (SCvx) | 40/40 | 11.5 / 22.4 / 27.6 | 0.16 / 0.33 / 0.44 | 0.51 / 3.23 / 4.53 | 3.705 | 722 / 2952 | 21.4 (31) | 18/361 | 37 |
| **F (landing algorithm), 10 Hz, own t_f** | 40/40 | 0.4 / 2.2 / 4.1 | 0.13 / 0.21 / 0.28 | 0.46 / 0.98 / 2.04 | 3.457 | 15 / 223 | 1.0 (8) | 30/2893 | 4 |

**Four times slower computer: every solver time multiplied by 4**

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| S (SCvx) | 37/40 | 12.5 / 27.2 / 29.2 | 0.41 / 0.96 / 1.37 | 0.42 / 3.20 / 5.66 | 3.515 | 512 / 2869 | 19.7 (31) | 4/151 | 6 |
| **F (landing algorithm), 5 Hz, own t_f** | 40/40 | 0.4 / 4.4 / 5.6 | 0.13 / 0.24 / 0.28 | 0.36 / 1.04 / 1.89 | 3.465 | 15 / 203 | 1.0 (8) | 7/1393 | 2 |

**Actuator use, first plan, time-of-flight search**

| planner | gimbal travel [deg] mean | gimbal RMS [deg] mean | throttle travel [N] mean | throttle saturated (time) | gimbal saturated (time) | first plan: solver time [s] mean / max | time-of-flight search [s] mean |
|---|---|---|---|---|---|---|---|
| B | 86 | 1.48 | 3801 | 4.3 % | 0.0 % | 0.42 / 0.60 | 6.7 |
| S (SCvx) | 158 | 1.43 | 3128 | 7.3 % | 0.0 % | 0.67 / 0.71 | 6.7 |
| **F (landing algorithm)** | 35 | 1.23 | 1180 | 1.4 % | 0.0 % | 0.03 / 0.03 | 6.7 |
| B (latency) | 133 | 1.77 | 4789 | 11.1 % | 0.1 % | 0.42 / 0.59 | 6.7 |
| S (SCvx) (latency) | 157 | 1.36 | 3075 | 11.3 % | 0.0 % | 0.67 / 0.74 | 6.7 |
| **F (landing algorithm), 10 Hz, own t_f** | 25 | 0.81 | 1041 | 0.2 % | 0.0 % | 0.03 / 0.03 | 0.3 |
| S (SCvx) (latency) (4x slower computer) | 122 | 1.39 | 2751 | 6.3 % | 0.0 % | 0.67 / 0.74 | 6.7 |
| **F (landing algorithm), 5 Hz, own t_f** (4x slower computer) | 30 | 0.84 | 1152 | 2.0 % | 0.0 % | 0.03 / 0.04 | 0.3 |

Paired by case:

- F (landing algorithm) vs S (SCvx): smaller lateral error in 17/40 cases, lower touchdown speed in 26/40, fuel -4.18 % on average.
- F (landing algorithm), 10 Hz, own t_f vs S (SCvx) (latency): smaller lateral error in 40/40 cases, lower touchdown speed in 26/40, fuel -6.64 % on average.
- F (landing algorithm), 10 Hz, own t_f vs S + hover arrival (latency): smaller lateral error in 40/40 cases, lower touchdown speed in 34/40, fuel -3.37 % on average.
- F (landing algorithm), 10 Hz, own t_f vs S (SCvx): smaller lateral error in 40/40 cases, lower touchdown speed in 33/40, fuel -6.41 % on average.
- F (landing algorithm), 5 Hz, own t_f vs S (SCvx) (latency): smaller lateral error in 40/40 cases, lower touchdown speed in 37/40, fuel -1.31 % on average.
- F (landing algorithm), 10 Hz, own t_f vs F + references, own t_f: smaller lateral error in 29/40 cases, lower touchdown speed in 9/40, fuel +0.43 % on average.

### Pad hops (30 cases)

**Repo protocol: 1 Hz replans, plans applied instantly, t_f = B's minimum + 0.5 s for all**

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| B | 30/30 | 4.7 / 7.6 / 15.6 | 0.48 / 0.64 / 0.68 | 1.37 / 2.30 / 4.48 | 1.420 | 204 / 756 | 20.2 (36) | 1/61 | 4 |
| S (SCvx) | 30/30 | 4.5 / 7.6 / 10.1 | 0.47 / 0.58 / 0.60 | 1.41 / 2.50 / 2.80 | 1.400 | 190 / 222 | 15.7 (8) | 0/60 | 0 |
| **F (landing algorithm)** | 30/30 | 5.1 / 9.7 / 11.3 | 0.23 / 0.40 / 0.43 | 0.34 / 1.21 / 1.83 | 1.385 | 10 / 93 | 1.1 (8) | 1/60 | 0 |

**Realistic compute: plans applied after their solver time, each planner at its sustainable rate**

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| B | 25/30 | 5.9 / 14.4 / 33.4 | 0.45 / 1.14 / 1.50 | 1.33 / 5.42 / 6.88 | 1.519 | 231 / 617 | 18.3 (37) | 12/152 | 23 |
| S (SCvx) | 29/30 | 4.6 / 9.6 / 15.9 | 0.53 / 0.82 / 1.13 | 2.24 / 4.89 / 6.86 | 1.389 | 190 / 802 | 12.4 (26) | 0/131 | 0 |
| **F (landing algorithm), 10 Hz, own t_f** | 30/30 | 0.5 / 1.5 / 3.2 | 0.17 / 0.25 / 0.27 | 0.51 / 1.25 / 1.80 | 1.421 | 10 / 107 | 1.1 (8) | 14/1001 | 6 |

**Four times slower computer: every solver time multiplied by 4**

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| S (SCvx) | 19/30 | 7.2 / 17.7 / 20.3 | 0.77 / 0.98 / 1.02 | 4.20 / 6.50 / 7.64 | 1.322 | 189 / 794 | 13.9 (26) | 0/91 | 0 |
| **F (landing algorithm), 5 Hz, own t_f** | 30/30 | 0.4 / 1.3 / 4.1 | 0.19 / 0.31 / 0.34 | 0.75 / 1.45 / 1.56 | 1.412 | 9 / 103 | 1.0 (8) | 3/459 | 2 |

**Actuator use, first plan, time-of-flight search**

| planner | gimbal travel [deg] mean | gimbal RMS [deg] mean | throttle travel [N] mean | throttle saturated (time) | gimbal saturated (time) | first plan: solver time [s] mean / max | time-of-flight search [s] mean |
|---|---|---|---|---|---|---|---|
| B | 56 | 2.23 | 2067 | 5.8 % | 0.0 % | 0.26 / 0.41 | 5.5 |
| S (SCvx) | 152 | 2.41 | 1776 | 6.4 % | 0.0 % | 0.70 / 0.75 | 5.5 |
| **F (landing algorithm)** | 46 | 2.70 | 996 | 3.2 % | 0.0 % | 0.02 / 0.03 | 5.5 |
| B (latency) | 74 | 2.30 | 2719 | 9.3 % | 0.0 % | 0.26 / 0.41 | 5.5 |
| S (SCvx) (latency) | 175 | 2.44 | 1846 | 6.5 % | 0.0 % | 0.70 / 0.75 | 5.5 |
| **F (landing algorithm), 10 Hz, own t_f** | 39 | 2.34 | 993 | 0.0 % | 0.0 % | 0.02 / 0.03 | 0.3 |
| S (SCvx) (latency) (4x slower computer) | 139 | 2.37 | 1673 | 6.6 % | 0.0 % | 0.70 / 0.76 | 5.5 |
| **F (landing algorithm), 5 Hz, own t_f** (4x slower computer) | 48 | 2.49 | 1023 | 2.8 % | 0.0 % | 0.02 / 0.03 | 0.3 |

Paired by case:

- F (landing algorithm) vs S (SCvx): smaller lateral error in 16/30 cases, lower touchdown speed in 30/30, fuel -1.09 % on average.
- F (landing algorithm), 10 Hz, own t_f vs S (SCvx) (latency): smaller lateral error in 29/30 cases, lower touchdown speed in 26/30, fuel +2.57 % on average.
- F (landing algorithm), 10 Hz, own t_f vs S + hover arrival (latency): smaller lateral error in 28/30 cases, lower touchdown speed in 29/30, fuel +7.04 % on average.
- F (landing algorithm), 10 Hz, own t_f vs S (SCvx): smaller lateral error in 30/30 cases, lower touchdown speed in 30/30, fuel +1.57 % on average.
- F (landing algorithm), 5 Hz, own t_f vs S (SCvx) (latency): smaller lateral error in 30/30 cases, lower touchdown speed in 29/30, fuel +7.27 % on average.
- F (landing algorithm), 10 Hz, own t_f vs F + references, own t_f: smaller lateral error in 26/30 cases, lower touchdown speed in 5/30, fuel +0.38 % on average.

![touchdown accuracy](results/mc_flat_touchdown.png)

### What the tables show

- **Same replan rate, zero computation time (repo protocol):** median lateral accuracy is close (in-air 6.8 cm for S and 6.9 cm for F;
  hops 4.5 and 5.1 cm), and S has the smaller worst case in the air (17.0 against 23.8 cm). F touches down slower (hops 0.23 against
  0.47 m/s; in-air p95 0.26 against 0.34 m/s) and more upright, and needs no final-time extensions in the air (S: 34 of 40 runs),
  which is why it uses 4 % less fuel there.
- **Computation time counted:** S's median in-air error grows to 11.5 cm, and it misses the limits on 1 of 30 hops. B loses 1 of 40 in-air
  landings and 5 of 30 hops. F replans ten times a second and lands within 4.1 cm in every in-air case and within 3.2 cm in every hop.
- **Four times slower computer:** S loses 3 of 40 in-air landings and 11 of 30 hops, most of them on the 5° tilt limit. F, replanning at
  5 Hz, loses none.
- **Run-to-run variation.** Plans arrive after the measured solver time, so these runs do not repeat exactly. A second run of S
  (`results/mc_*_scvx_repeat.json`, `run_mc_flat.py --methods Slat,Slat4 --tag _scvx_repeat`) landed 40/40 and 29/30 at normal speed (in-air
  11.2 / 28.0 / 37.0 cm) and 39/40 and 18/30 on the four times slower computer. F was not repeated.
- **Solver time:** F's mean replan takes 15 ms in the air and 10 ms on hops, against 0.72 s and 0.19 s for S. F's
  worst replan (0.22 s) is one that ran the whole fallback chain of 8 programs.
- **Actuator activity:** F moves the gimbal about a fifth as far as S (25° against 157° in the air; 39° against 175°
  on hops) and the throttle about half as far or less, and almost never saturates the throttle.
- **Time-of-flight search:** 0.3 s for F (about 10 SOCPs) against 5 to 7 s for the bisection on planner B that B and
  S rely on here.

## 5. Options and ablations

| planner | success | lateral error [cm] median / p95 / max | touchdown speed [m/s] median / p95 / max | tilt [deg] median / p95 / max | fuel at t_f [kg] mean | solver time per replan [ms] mean / max | SOCPs per plan, mean (max in one replan) | replans kept previous plan | t_f extended (runs) |
|---|---|---|---|---|---|---|---|---|---|
| in-air: F at B's t_f + 0.5 s | 40/40 | 0.4 / 1.4 / 3.6 | 0.12 / 0.21 / 0.24 | 0.45 / 1.12 / 1.74 | 3.509 | 15 / 209 | 1.0 (8) | 27/2938 | 2 |
| in-air: F + references, own t_f | 40/40 | 0.6 / 1.7 / 2.5 | 0.11 / 0.16 / 0.17 | 0.63 / 1.32 / 2.05 | 3.442 | 15 / 424 | 1.0 (16) | 10/2883 | 0 |
| in-air: F + references, at B's t_f + 0.5 s | 40/40 | 0.5 / 1.8 / 2.3 | 0.10 / 0.17 / 0.18 | 0.58 / 1.36 / 2.13 | 3.496 | 15 / 423 | 1.0 (16) | 8/2933 | 0 |
| in-air: F + references, no hover arrival, at B's t_f + 0.5 s | 40/40 | 0.1 / 0.5 / 1.6 | 0.21 / 0.35 / 0.38 | 0.31 / 0.63 / 0.88 | 3.587 | 15 / 203 | 1.1 (8) | 27/3012 | 31 |
| in-air: S + hover arrival | 40/40 | 12.9 / 27.7 / 31.5 | 0.19 / 0.48 / 0.81 | 0.48 / 3.25 / 3.96 | 3.578 | 583 / 2997 | 19.1 (31) | 12/388 | 17 |
| in-air: S + hover arrival (1 Hz, instant) | 40/40 | 7.3 / 19.3 / 24.3 | 0.15 / 0.37 / 0.45 | 0.26 / 0.97 / 1.29 | 3.537 | 482 / 2618 | 19.2 (31) | 1/237 | 1 |
| in-air: F + references (1 Hz, instant) | 40/40 | 6.8 / 19.0 / 23.6 | 0.13 / 0.25 / 0.32 | 0.24 / 0.89 / 1.10 | 3.535 | 14 / 23 | 1.1 (1) | 0/237 | 0 |
| in-air: F + references, no hover arrival (1 Hz, instant) | 40/40 | 7.3 / 22.2 / 25.4 | 0.23 / 0.37 / 0.42 | 0.16 / 0.50 / 0.61 | 3.560 | 14 / 28 | 1.2 (3) | 0/238 | 1 |
| hop: F at B's t_f + 0.5 s | 30/30 | 0.5 / 1.6 / 3.2 | 0.17 / 0.24 / 0.25 | 0.62 / 1.40 / 1.80 | 1.422 | 10 / 103 | 1.1 (8) | 12/1004 | 5 |
| hop: F + references, own t_f | 30/30 | 0.7 / 1.8 / 1.9 | 0.12 / 0.21 / 0.22 | 0.76 / 2.02 / 2.54 | 1.416 | 9 / 30 | 1.0 (5) | 8/991 | 1 |
| hop: F + references, at B's t_f + 0.5 s | 30/30 | 0.7 / 1.8 / 1.9 | 0.12 / 0.19 / 0.21 | 0.84 / 2.03 / 2.54 | 1.414 | 9 / 30 | 1.0 (5) | 8/996 | 1 |
| hop: F + references, no hover arrival, at B's t_f + 0.5 s | 30/30 | 0.1 / 2.2 / 6.3 | 0.22 / 0.31 / 0.33 | 0.36 / 0.58 / 0.70 | 1.454 | 9 / 44 | 1.0 (6) | 3/999 | 1 |
| hop: S + hover arrival | 28/30 | 5.1 / 10.3 / 14.7 | 0.51 / 0.70 / 0.86 | 2.66 / 4.99 / 6.46 | 1.331 | 244 / 2677 | 12.9 (31) | 2/130 | 2 |
| hop: S + hover arrival (1 Hz, instant) | 30/30 | 4.1 / 7.5 / 8.9 | 0.45 / 0.57 / 0.61 | 2.21 / 3.69 / 3.87 | 1.341 | 193 / 217 | 15.7 (8) | 0/60 | 0 |
| hop: F + references (1 Hz, instant) | 30/30 | 5.2 / 9.7 / 11.7 | 0.21 / 0.38 / 0.39 | 0.50 / 2.12 / 2.58 | 1.378 | 9 / 12 | 1.3 (1) | 0/60 | 0 |
| hop: F + references, no hover arrival (1 Hz, instant) | 30/30 | 5.5 / 11.0 / 13.2 | 0.29 / 0.42 / 0.46 | 0.12 / 0.34 / 0.35 | 1.431 | 9 / 12 | 1.3 (1) | 0/60 | 0 |

Rows are under realistic compute unless marked "(1 Hz, instant)".

- **References from the previous plan** (`PlannerF(use_refs=True, refine_first=1)`) make the restriction tighter. They
  make the hover arrival feasible more often, so touchdown is slightly slower (in-air 0.11 against 0.13 m/s) and lateral error
  slightly larger (0.6 against 0.4 cm). Both are far inside the limits. The shipped configuration does without them because it
  is simpler and nothing is carried between plans.
- **Arrive in hover** (zero vertical acceleration at touchdown) lowers touchdown speed for F (in-air 0.21 to 0.10 m/s
  with references). The same condition was added to S for an equal comparison: it did not help S on hops (0.53 to 0.51 m/s, 28 of
  30 landings) or in the air (0.16 to 0.19 m/s, 12.9 cm).
- **F at B's final time** instead of its own makes little difference (in-air 0.4 cm, hops 0.5 cm).

## 6. What each planner needs as input

| | S (SCvx) | B | F |
|---|---|---|---|
| state estimate, target, vehicle constants | yes | yes | yes |
| initial trajectory | 3-DoF solution or straight line | 3-DoF solution, then a fitted attitude profile | none |
| previous plan (warm start) | used | used | not used |
| trust region (initial, minimum, maximum radius) | 3 parameters | 1 | none |
| penalty / merit weights | virtual control, state | position, velocity, attitude, state | state only (soft glide slope) |
| step acceptance thresholds | 3 | 1 | none |
| iteration budgets (first plan, replan, continuation) | 3 | 3 | none |
| variable scaling | 15 scale factors | none | none |
| time of flight | from B's bisection in these runs | bisection on B | bisection on F, about 10 SOCPs |
| control channels commanded | throttle, 2 gimbal angles | throttle, 2 gimbal angles | throttle, 2 gimbal angles |

F's remaining settings are the number of spline spans (16) and the four reference numbers (fixed defaults). None of
them can make a returned plan unflyable or a solve fail to converge; they only move the fuel and the edge of
feasibility.

## 7. Soundness stress test

`scripts/stress_flat.py`: 300 random problems wider than the Monte Carlo (in-air and hop starts, initial tilt
up to 8°, body rates σ = 0.08 rad/s, mass 62 to 80 kg, 8, 12 or 16 spans, random initial gimbal deflection), each
solved once with default references and once with random ones. Every plan was evaluated at 1201 instants.

| | solves | feasible | plans violating a planning limit or a boundary condition | throttle range [N] (limits 440, 920) | max gimbal [deg] (limit 10) | max tilt [deg] (limit 20) | plans failing the slew check |
|---|---|---|---|---|---|---|---|
| default references | 300 | 254 | 0 | 440.8 to 917.6 | 9.41 | 20.00 | 0 |
| random references | 300 | 248 | 0 | 440.8 to 918.0 | 9.30 | 20.00 | 0 |

In the closed loop, plans start from disturbed states with the gimbal already deflected, and there the slew check does
reject some: 0.8 % of in-air replans and 1.0 % of hop replans returned no plan or failed it, and the previous
plan was kept. Highest planned rates over all replans, including rejected ones: 164°/s gimbal (limit 100) and 1005 N/s throttle (limit 2000).

## 8. The relaxation-based single convex program on the same cases

The construction audited in November 2026 (audit in git history): keep the LCvx thrust relaxation and add the start attitude, the
upright landing and conservative rate limits as convex constraints on the thrust vector (`scripts/audit_single_convex.py`).

| scenario | cases | program feasible | of those, relaxation tight | infeasible cases: extra flight time needed [s] median / max | fuel vs planner F where both feasible | planner F feasible |
|---|---|---|---|---|---|---|
| inair | 40 | 37 | 37 | 0.34 / 1.19 | -0.12 % | 40 |
| hop | 30 | 0 | 0 | 0.67 / 0.97 | - | 30 |

Where feasible: gimbal angle a gimballed vehicle needs to follow the planned thrust direction, median / max 2.4 / 3.9 deg; largest mid-flight offset between the planned path and the CG, median / max 0.09 / 0.18 m; landing-point shift from the unplanned initial body rate, median / max 0.17 / 0.36 m.
Earlier closed-loop runs of the same construction without the boundary conditions (mc_inair.json): 34/40 runs produced at least one replan whose relaxation was not tight (smallest ||T||/Gamma = 0.80).
Earlier closed-loop runs of the same construction without the boundary conditions (mc_hop.json): 3/30 runs produced at least one replan whose relaxation was not tight (smallest ||T||/Gamma = 0.81).

## 9. Where F is worse, and what was not tested

Worse:

- **Fuel on pad hops:** +2.6 % against S on average with its own time of flight (it extends the flight in 6 of 30 runs and flies
  slightly longer).
- **Minimum final time:** 0.03 to 0.20 s later than B in the air; up to 0.34 s later on the 4 s hop map, where it
  keeps 8 of 13 flyable cells.
- **Open loop against the plant's mass table:** 0.37 m against 0.13 m for S (section 2).
- **Lateral accuracy at equal replan rate and zero computation time:** medians are close, and S has the smaller maximum in the air.
- **Slew limits** are not part of the guarantee; about 1 % of replans are rejected by the check.
- **Worst-case replan** takes 0.22 s (8 SOCPs) when every fallback is tried. A flight port should cap this.

Not tested: flight hardware timing; the club's Rust simulator and real MPC; actuator lag; state-estimation error;
flight below about 70 kg, where ε has moved by more than 10 %; SCvx variants (PTR,
free final time) or retuned SCvx parameters; SCvx or B with a faster solver implementation.

## 10. Guarantee over the whole descent envelope of a 50 m hop (added 2026-12-20)

Sections 1 to 9 test chosen cases. This section proves a statement for every state in a region, with no sampling.

**Envelope.** The hand-over to landing guidance during the descent of a 50 m hop: CG 40 to 60 m above the pad and
0 to 20 m from it horizontally, horizontal velocity up to 3 m/s in each axis, vertical velocity 0 to −6 m/s, upright
and not rotating, gimbal centred, mass 80 kg or 77 kg, planning limits. By the symmetry of the problem about the
vertical through the pad, the offset is taken along +x and the cross velocity as non-negative. Split into 64 boxes per
mass (5 m by 5 m by 3 m/s by 3 m/s by 3 m/s).

**Method** (`scripts/certify_envelope.py`, `results/envelope_cert.json`).

- *Planner side.* For a fixed final time, the set of initial positions and velocities at which program F is feasible
  is convex (Proposition 1 of the algorithm paper: the state enters the program only through linear equalities). So if F
  is feasible at all 32 corners of a box at one final time t_hi, it is feasible at every state inside, and by Theorem F
  every such plan is flyable. Corners count only if Clarabel reports `optimal` (not `optimal_inaccurate`) with zero
  state-constraint slack. t_hi is the first multiple of 0.05 s that works for all corners.
- *Lower side.* The infeasibility margin of one multiplier is affine in the initial state, so one multiplier that
  certifies every corner certifies the whole box: no flight of duration t_lo leaves the box and lands, under the
  planning throttle and pointing limits and the rotation time of the rigid body (angular acceleration at most
  T_max sin(deflection)/(eps m_dry) = 7.4 rad/s^2, from rest). Because the vehicle can hover at any admissible mass,
  a flight that lands earlier could hover and land at t_lo, so no flight is shorter than t_lo either.

**Result.** All 128 boxes are certified.

| mass | F lands within (every state) | no flight shorter than | margin t_hi − t_lo per box, min / median / max |
|---|---|---|---|
| 80 kg | 7.50 to 9.50 s | 6.37 to 7.90 s | 1.06 / 1.37 / 1.85 s |
| 77 kg | 7.00 to 9.10 s | 5.74 to 7.38 s | 1.09 / 1.39 / 2.06 s |

The margin grows with horizontal offset (at most 1.8 s within 5 m of the pad axis, up to 2.1 s at 15 to 20 m with 3 m/s
outward velocity). It took 66 CPU-minutes and 16 275 SOCPs.

**What it proves.** From every hand-over state in the envelope, at both masses, planner F returns a plan, the plan is
flyable within the planning limits at every instant (Theorem F, to solver tolerance), and its flight time is within the
box's margin of the shortest landing any guidance could achieve. So, within the model, landing guidance has a
flyable plan from every state in the envelope.

**What it does not prove, and why.**

- *A small margin.* The margin is an upper limit on F's loss, not its size. It has three parts: the spread of the true
  minimum time across a box (smaller boxes shrink it), the looseness of the lower bound, and F's own loss. On the
  eight single states of section 1 the bound sits 0.1 to 0.4 s below F's minimum time, and the best 6-DoF plan found by planners B
  and S is 0.03 to 0.20 s faster than F. Most of the margin therefore comes from covering a whole box with one multiplier.
- *Masses between 77 and 80 kg, initial tilt, body rate or gimbal deflection.* Each enters the program nonlinearly, so
  the corner argument does not cover them; they need their own grid points.
- *Pad hops.* The short hops of sections 3 and 4 (launched at 5 to 6 m/s from the pad toward a point up to 4 m away,
  about 4 s) are where the landable set is visibly nonconvex in the numerical search of section 3; F is infeasible at 5 of 13 reachable
  targets there. That case is not part of a 50 m hop's descent.

