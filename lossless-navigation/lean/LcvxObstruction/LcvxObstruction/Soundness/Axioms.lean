import LcvxObstruction.Soundness.Theorem
import LcvxObstruction.Soundness.Bernstein
import LcvxObstruction.Soundness.SplineTheorem

/-! `#print axioms` for the soundness theorem of CoP-SOCP and its steps (expected: only
`[propext, Classical.choice, Quot.sound]`). Not imported from the root; run with
`lake build LcvxObstruction.Soundness.Axioms`. -/

-- Theorem 1 and its parts (`Theorem.lean`)
#print axioms LcvxObstruction.Soundness.soundness
#print axioms LcvxObstruction.Soundness.flat_unique
#print axioms LcvxObstruction.Soundness.flat_eom
#print axioms LcvxObstruction.Soundness.flat_initial
#print axioms LcvxObstruction.Soundness.flat_final
#print axioms LcvxObstruction.Soundness.flat_limits
#print axioms LcvxObstruction.Soundness.flat_cop
-- Step 1 (`FlatMap.lean`)
#print axioms LcvxObstruction.Soundness.hasDerivAt_bOf
#print axioms LcvxObstruction.Soundness.hasDerivAt_bdOf
#print axioms LcvxObstruction.Soundness.hasDerivAt_omegaOf
#print axioms LcvxObstruction.Soundness.newton_flat
#print axioms LcvxObstruction.Soundness.euler_flat
#print axioms LcvxObstruction.Soundness.norm_thrustOf
-- Step 2 (`Boundary.lean`)
#print axioms LcvxObstruction.Soundness.boundary_initial
#print axioms LcvxObstruction.Soundness.boundary_final
-- Step 3 (`Pointwise.lean`)
#print axioms LcvxObstruction.Soundness.pointwise_bounds
-- Step 4 (`Hull.lean`, `Instant.lean`)
#print axioms LcvxObstruction.Soundness.convex_rowSet
#print axioms LcvxObstruction.Soundness.rows_combo
#print axioms LcvxObstruction.Soundness.rows_at
#print axioms LcvxObstruction.Soundness.bounds_at
-- Step 5 (`MassRows.lean`, `Mass.lean`)
#print axioms LcvxObstruction.Soundness.exp_neg_le_chordExp
#print axioms LcvxObstruction.Soundness.tangentExp_le_exp_neg
#print axioms LcvxObstruction.Soundness.logMass_le_zup
#print axioms LcvxObstruction.Soundness.zlo_le_logMass
#print axioms LcvxObstruction.Soundness.throttle_at
#print axioms LcvxObstruction.Soundness.fuel_bound
-- uniqueness (`Uniqueness.lean`)
#print axioms LcvxObstruction.Soundness.attitude_unique
-- Bernstein weights (`Bernstein.lean`)
#print axioms LcvxObstruction.Soundness.bernSpan_props
-- piecewise-quintic plan (`Spline.lean`, `SplineTheorem.lean`)
#print axioms LcvxObstruction.Soundness.sum_bern3_bezier3
#print axioms LcvxObstruction.Soundness.hull_of_quintic
#print axioms LcvxObstruction.Soundness.FeasibleSpline.toFeasible
#print axioms LcvxObstruction.Soundness.soundness_spline
