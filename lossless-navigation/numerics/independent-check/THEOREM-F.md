# numerics/independent-check: a second look at the landing algorithm (Theorem F)

December 2026. I read `math/10-landing-proof.md` on its own and re-derived every step by hand. Then I wrote the
program (P), the flat map and the vehicle model again from that text alone (`fcheck.py`, which imports nothing from
`solver/gtpl_guidance`) and tried to break each lemma numerically. Only after that did I open
`solver/tests/test_flat.py` and `solver/gtpl_guidance/fcg.py` to compare what they check and what they solve with
the printed statements. I did not read the other threads on this paper or the discussion on PR 10.

Theorem F holds. All six lemmas are correct as stated, and no attack produced a counterexample. Five points of
wording or scope should be fixed before submission; none of them changes a lemma or the theorem. They are listed
below the table.

## Lemma by lemma

"Tight" means the search reached the bound to many digits without crossing it, which shows the search could find
the edge of the inequality. A margin below zero at the 1e-8 level is solver tolerance, discussed in point 1.

| Lemma | By hand | What `test_flat.py` checks | What I added | Result |
|---|---|---|---|---|
| 1 (centre of percussion) | Correct. Uses only ω ⊥ b, (b × x) × b = x for x ⊥ b, and b·b″ = −‖ḃ‖². | Pointwise identity against `dynamics.deriv`, 50 flat-map points | 20 000 random states with arbitrary (non-flat) thrust, any body direction, m in 1-200 kg, L in 0.05-3 m (`f1`) | Holds, relative error 1e-15 |
| 2 (flat map solves the model) | Correct. Uniqueness is Picard-Lindelöf with the thrust as a given continuous function of time. | Finite differences of b only | Open-loop replay of (M1)-(M3) with body-frame commands, written independently (rotation matrices, not quaternions), lever arm varying with mass, 12 random splines (`f1`). Control run with J_t frozen | Holds: CG on y − εb to 1.3e-9 m, axis to 3e-11, mass to 1e-9 kg. The control run misses by 45 m, so the replay can see a broken assumption |
| 3 (boundary conditions) | Correct. See point 3 for the hypotheses. | Zero initial gimbal only (`T_lat0` is never set) | 99 solves with tilt up to 18°, body rate and an initial lateral gimbal force (30 N standard deviation per axis) (`f3`); new test `test_initial_gimbal_deflection_is_matched` | Holds, residuals at most 3.6e-9 |
| 4 (five pointwise bounds) | Correct, including the cross term 2\|b·x\|‖Px‖ ≤ ‖x‖² in (B3). | 4000 random points | Global search (differential evolution, four seeds, then Nelder-Mead) on each ratio, auxiliaries at their smallest allowed values, tilt to 89.9°, \|u\| over four decades (`f2`) | Holds and is tight: every ratio reaches 1 to 12 digits, none exceeds 1 + 1e-9 |
| 5 (hull) | Correct for (R1)-(R6). For (R7) see point 2. | Bezier tuples reproduce derivatives; dense grid of 2001 points | Every row (R1)-(R7) checked at every instant with the auxiliaries interpolated by the Bernstein weights: 200 points per span plus a bounded search around each span's worst point (`f3`) | Holds on all 99 plans |
| 6 (mass) | Correct. Both brackets and the chord and tangent steps check out. | Fuel bound and throttle range on the grid | Brackets z_lo,s ≤ ln m(t) ≤ z_up,s with the true mass from adaptive integration, throttle, fuel and dry mass (`f3`) | Holds on all 99 plans |

The 99 feasible plans of `f3` come from six families, chosen to make a restriction fail if it can:

| Family | Feasible / tried | Smallest throttle margin | Smallest gimbal margin (tan) | Replay miss |
|---|---|---|---|---|
| A in-air descents, default references | 15 / 25 | 7.5 N | 0.011 | 1.9e-7 m |
| B same, adversarial references (any sign of ρ, κ; φ and L_b far from p) | 7 / 50 | 3.2 N | 0.020 | 3.3e-7 m |
| C descents at the minimum final time (bisection) | 22 / 25 | 0.65 N | 0.0097 | 1.5e-6 m |
| D pad hops of 0 to 50 m at the minimum final time | 25 / 25 | 3.9 N | 0.0017 | 8.9e-7 m |
| E wider limits (tilt 45-70°, gimbal 20°, 150-1500 N, ε from 0.4 to 3 m) at minimum final time | 25 / 25 | 63 N | 0.026 | 5.0e-7 m |
| E with adversarial references | 5 / 25 | 177 N | 0.28 | 3.9e-8 m |

Every plan ended at the target upright (tilt after replay at most 2.3e-5°), above the dry mass, with true fuel below
the program's bound. The tilt limit is active on many plans, and on the hops it is exceeded by at most 1.0e-8 rad,
which is the solver's tolerance (point 1).

**Code against paper** (`f4`). On 27 problems feasible for both, the optimum of `fcg.py` is feasible for (P) as
printed, with the same fuel bound to 4.4e-8 relative. The two optimal values agree to 6.0e-5. The two problems where
they differ at all are those where the (P) optimum dips below the altitude floor, which `fcg.py` adds as a soft
penalty and the printed (P) leaves out. So the code solves the program the proof is about.

## Points to fix

1. **The theorem is about exactly feasible points; the solver returns approximately feasible ones.** The largest row
   residual I saw was 2.5e-6 (a hop), and margins of the active rows go to about −1e-7 in relative terms. Clarabel
   returned `optimal_inaccurate` for 20 of the 99 plans of `f3` (none of the 30 `fcg.py` solves in `f4`), and
   `FCG.solve` accepts that status as a plan. This does not threaten the vehicle, because the planning limits sit
   well inside the physical ones (440 N against 400 N, 10° against 15°) and `flatcert.check_limits` gates every plan.
   But the paper should say it. Proposed sentence for §10 and the paper's limitations: "Theorem F is stated for exact
   feasibility. A numerical solution violates the rows of (P) by up to the solver tolerance (about 1e-6 here), which
   the margin between planning and physical limits absorbs; each plan is also checked by `flatcert.check_limits`
   before it is flown." Consider also refusing `optimal_inaccurate` in `FCG.solve`, or certifying such plans before use.

2. **Lemma 5 applied to (R7).** The text says the sets "are convex and their parameters are constant on a span". For
   (R7) the parameters z_lo,s and z_up,s are themselves affine in the decision variables, and z_lo,s involves the σⱼ of
   the same span, so the four tuples do not share a fixed set in advance. The step is still right: fix the feasible
   point first, and then z_lo,s and z_up,s are numbers and the two rows are half-planes in (p, σ) with constant
   parameters. Add that sentence before "By Lemma 5 applied to the linear row of (R7)".

3. **Lemma 3's hypotheses.** The proof uses (R2) only, not (R1), and needs only that b₀ has a positive vertical
   component, not that it is within θ_max of vertical. It also uses ḃ₀ ⊥ b₀ and β₀ ⊥ b₀. Those are not extra
   assumptions, because (BC3) and (BC4) are infeasible otherwise (their b₀ components read 0 = f₀ b₀·ḃ₀ and
   0 = f₀ b₀·β₀ + 2 f₀′ b₀·ḃ₀), but one sentence saying so would stop a referee from asking.

4. **The CoP number.** §1 says ε = 1.35 m "within 1 % over a descent". From the mass-property table in `params.py`,
   ε is 1.352 m at 79.9 kg, 1.340 at 75 kg, 1.321 at 70.4 kg and 1.374 at 60.9 kg: 2.2 % between full and 70 kg, and
   4.0 % over the whole propellant load. The 1 % figure is right for a burn of about 4 kg from full, which covers a
   50 m hop (about 3 kg). State it that way, or give the range, in math/10 §1 and in `LANDING-ALGORITHM.md` (line 145).

5. **Which program the theorem covers.** `FCG` has options that drop parts of (BC5): `soft_terminal=True` turns the
   final position into a penalty, and `centre_gimbal_at_td=False` drops u″_xy(t_f) = 0. With either, conclusion 2
   fails as stated. Both are off by default and in `LandingGuidance`. One line in §2 ("the shipped defaults") is
   enough.

   *Added 2026-12-21, on point 4:* the vehicle's inertia was corrected after this check (`context/vehicle.md` section 1). ε is now 0.541 m full
   and varies more: 3 to 4 % over a landing, 21 % until the oxidizer is gone. The theorem holds for any constant ε, so the
   check of the proof stands; the numbers in point 4 and the constants in the table above are the old values.

Smaller, for §10 if space allows: (M2) has no jet-damping term. With a mass flow of about 0.4 kg/s and a nozzle exit 0.6 to
0.8 m from the CG the damping torque is below 0.3 kg m²/s times the rate, against J_t ≈ 60 kg m², so it is
negligible, but it belongs in the list of things outside the model.

## What `test_flat.py` does not cover

- No test sets an initial gimbal deflection, so (BC4) and conclusion 1 were exercised only by
  `scripts/stress_flat.py`. I added `test_initial_gimbal_deflection_is_matched`.
- The mass brackets of Lemma 6 are not tested directly; `FCG.solve` does not return σ, so they cannot be from outside.
  `f3` checks them on its own implementation.
- Lemma 5 is checked on a fixed grid of 2001 points. `f3` adds a local search between grid points; it found nothing
  the grid missed.

## Not checked

- The Proposition (incompleteness) beyond its convexity argument, which is correct. Whether the nonconvexity from
  Theorems A and B\* lies in the same slice (fixed b₀, ḃ₀, β₀, m₀, t_f) I did not check.
- Slew rates, the sampled state constraints, closed-loop behaviour and the Lean file for Lemma 1.

## Running

Python 3.13, numpy, scipy, cvxpy with Clarabel. From this folder, with the solver's virtual environment:

    python f1_lemmas12.py        # 15 s
    python f4_code_vs_paper.py   # 1 min
    python f3_theoremF.py 25     # 4 min
    python f2_lemma4.py          # 4 min

Each `fN_out.txt` is the output of the matching script; `f3_out.json` has every margin of every plan.
