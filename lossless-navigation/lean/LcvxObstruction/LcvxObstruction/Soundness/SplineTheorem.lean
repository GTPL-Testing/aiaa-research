import LcvxObstruction.Soundness.Theorem
import LcvxObstruction.Soundness.Spline

/-!
# Soundness of CoP-SOCP for a piecewise-quintic plan

`soundness_spline`: Theorem 1 with the hull hypotheses (`hull_u`, `hull_u1`, `hull_u2`) and the
Bernstein-weight hypotheses (`B_*`) of `Feasible` replaced by: `y` is, on every span, a quintic
with coefficients `c s` (in powers of `t - s h`), the weights are the cubic Bernstein polynomials
(`bernSpan`), and the control tuples are the degree-raised Bézier points `splineU`, `splineU1`,
`splineU2` of `u, u̇, ü` (linear in the coefficients). Everything else is as in `Feasible`.
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)
open Set

namespace LcvxObstruction.Soundness

/-- Feasibility of a piecewise-quintic plan with coefficients `c : ℕ → Fin 6 → E3`. -/
structure FeasibleSpline (C : Consts) (D : InitData) (P : Plan) (c : ℕ → Fin 6 → E3) : Prop where
  /-- `y` is four times differentiable with `y⁗` continuous. -/
  dy : ∀ t, HasDerivAt P.y (P.y1 t) t
  dy1 : ∀ t, HasDerivAt P.y1 (P.y2 t) t
  dy2 : ∀ t, HasDerivAt P.y2 (P.y3 t) t
  dy3 : ∀ t, HasDerivAt P.y3 (P.y4 t) t
  cy4 : Continuous P.y4
  /-- `y` is a quintic on every span. -/
  poly : ∀ s < C.S, EqOn P.y (quint0 (s * C.h) (c s)) (C.span s)
  /-- the weights are the cubic Bernstein polynomials and the tuples are the Bézier points. -/
  B_eq : P.B = bernSpan C.h
  U_eq : ∀ s < C.S, ∀ j, P.U s j = splineU C.g₀ C.h (c s) j
  U1_eq : ∀ s < C.S, ∀ j, P.U1 s j = splineU1 C.h (c s) j
  U2_eq : ∀ s < C.S, ∀ j, P.U2 s j = splineU2 C.h (c s) j
  /-- Eq. `bc0`. -/
  bc_y : P.y 0 = D.r0 + C.ε • D.b0
  bc_y1 : P.y1 0 = D.v0 + C.ε • D.bd0
  bc_u : P.u C 0 = ⟪D.b0, P.u C 0⟫ • D.b0
  bc_u1 : proj D.b0 (P.y3 0) = ⟪D.b0, P.u C 0⟫ • D.bd0
  bc_u2 : proj D.b0 (P.y4 0) = ⟪D.b0, P.u C 0⟫ • D.β0 + (2 * ⟪D.b0, P.y3 0⟫) • D.bd0
  /-- Eq. `bcf` (target at the origin; `proj ez` is the horizontal part). -/
  bcf_y : P.y C.tf = C.ε • ez
  bcf_y1 : P.y1 C.tf = 0
  bcf_u : proj ez (P.u C C.tf) = 0
  bcf_u1 : proj ez (P.y3 C.tf) = 0
  bcf_u2 : proj ez (P.y4 C.tf) = 0
  /-- Eqs. `tilt`, `gimbal`, `sigma` on every control tuple. -/
  rows : ∀ s < C.S, ∀ j, Rows C.θmax C.δmax C.ε C.φ C.ℓb (P.U s j) (P.U1 s j) (P.U2 s j)
    (P.q s j) (P.k s j) (P.G s j) (P.σ s j)
  /-- Eq. `mass`: `z_lo,s` confined to `[z_min,s, z_max,s]` (the two further linear rows) -/
  z_int : ∀ s < C.S, P.zmin s < P.zmax s ∧ P.zmin s ≤ P.zlo C D s ∧ P.zlo C D s ≤ P.zmax s
  /-- Eq. `mass`: `p ≥ T_min c_s(z_lo,s)` -/
  mass_lo : ∀ s < C.S, ∀ j, C.Tmin * chordExp (P.zmin s) (P.zmax s) (P.zlo C D s) ≤ ⟪ez, P.U s j⟫
  /-- Eq. `mass`: `σ ≤ T_max τ_s(z_up,s)` -/
  mass_up : ∀ s < C.S, ∀ j, P.σ s j ≤ C.Tmax * tangentExp (P.zhat s) (P.zup C D s)
  /-- dry-mass row `z_lo,S ≥ ln m_dry` -/
  dry : Real.log C.mdry ≤ P.zlo C D (C.S - 1)

theorem FeasibleSpline.toFeasible {C : Consts} {D : InitData} {P : Plan} {c : ℕ → Fin 6 → E3}
    (hC : Standing C D) (hF : FeasibleSpline C D P c) : Feasible C D P := by
  obtain ⟨hn, hs, hcont, hint⟩ := bernSpan_props C hC.h_pos
  have hull := fun s (hs : s < C.S) t (ht : t ∈ C.span s) =>
    hull_of_quintic (g₀ := C.g₀) hC.h_pos hF.dy hF.dy1 hF.dy2 hF.dy3 (hF.poly s hs) ht
  refine
    { dy := hF.dy, dy1 := hF.dy1, dy2 := hF.dy2, dy3 := hF.dy3, cy4 := hF.cy4
      B_nonneg := fun s _ t ht j => by rw [hF.B_eq]; exact hn s t ht j
      B_sum := fun s _ t _ => by rw [hF.B_eq]; exact hs s t
      hull_u := fun s hs' t ht => by
        rw [hF.B_eq, Plan.u, (hull s hs' t ht).1]
        exact Finset.sum_congr rfl fun j _ => by rw [hF.U_eq s hs' j]
      hull_u1 := fun s hs' t ht => by
        rw [hF.B_eq, (hull s hs' t ht).2.1]
        exact Finset.sum_congr rfl fun j _ => by rw [hF.U1_eq s hs' j]
      hull_u2 := fun s hs' t ht => by
        rw [hF.B_eq, (hull s hs' t ht).2.2]
        exact Finset.sum_congr rfl fun j _ => by rw [hF.U2_eq s hs' j]
      B_cont := fun s _ j => by rw [hF.B_eq]; exact (hcont s j).continuousOn
      B_int := fun s _ j => by rw [hF.B_eq]; exact hint s j
      bc_y := hF.bc_y, bc_y1 := hF.bc_y1, bc_u := hF.bc_u, bc_u1 := hF.bc_u1, bc_u2 := hF.bc_u2
      bcf_y := hF.bcf_y, bcf_y1 := hF.bcf_y1, bcf_u := hF.bcf_u, bcf_u1 := hF.bcf_u1
      bcf_u2 := hF.bcf_u2, rows := hF.rows, z_int := hF.z_int, mass_lo := hF.mass_lo
      mass_up := hF.mass_up, dry := hF.dry }

/-- **Theorem 1 for a piecewise-quintic plan.** Same conclusions as `soundness`; the hull identities
and the Bernstein-weight properties are proved, not assumed. -/
theorem soundness_spline {C : Consts} {D : InitData} {P : Plan} {c : ℕ → Fin 6 → E3}
    (hC : Standing C D) (hF : FeasibleSpline C D P c) :
    -- (0) equations of motion on `[0, t_f]`
    (∀ t ∈ Icc 0 C.tf,
      HasDerivAt (P.posF C) (P.velF C t) t ∧
      HasDerivAt (P.velF C) (P.accF C t) t ∧
      P.massF C D t • P.accF C t = P.thrustF C D t - (P.massF C D t * C.g₀) • ez ∧
      HasDerivAt (P.bF C) (cross3 (P.omegaF C t) (P.bF C t)) t ∧
      ⟪P.omegaF C t, P.bF C t⟫ = 0 ∧
      HasDerivAt (P.omegaF C) (P.omegaDotF C t) t ∧
      (∀ Jt L : ℝ, Jt = P.massF C D t * C.ε * L →
        Jt • P.omegaDotF C t = cross3 ((-L) • P.bF C t) (P.thrustF C D t)) ∧
      HasDerivAt (P.massF C D) (-(C.α * ‖P.thrustF C D t‖)) t ∧
      P.thrustF C D t = P.taF C D t • P.bF C t + P.tperpF C D t ∧
      ⟪P.bF C t, P.tperpF C D t⟫ = 0) ∧
    -- initial state
    (P.posF C 0 = D.r0 ∧ P.velF C 0 = D.v0 ∧ P.bF C 0 = D.b0 ∧ P.bdF C 0 = D.bd0 ∧
      P.omegaF C 0 = cross3 D.b0 D.bd0 ∧ P.massF C D 0 = D.m0) ∧
    -- (1)
    P.tperpF C D 0 = (-(D.m0 * C.ε)) • D.β0 ∧
    -- (2)
    (P.posF C C.tf = 0 ∧ P.velF C C.tf = 0 ∧ P.bF C C.tf = ez ∧ P.bdF C C.tf = 0 ∧
      P.omegaF C C.tf = 0 ∧ P.tperpF C D C.tf = 0) ∧
    -- (3)
    (∀ t ∈ Icc 0 C.tf,
      C.Tmin ≤ ‖P.thrustF C D t‖ ∧ ‖P.thrustF C D t‖ ≤ C.Tmax ∧
      0 < P.taF C D t ∧ ‖P.tperpF C D t‖ ≤ Real.tan C.δmax * P.taF C D t ∧
      Real.arctan (‖P.tperpF C D t‖ / P.taF C D t) ≤ C.δmax ∧
      InnerProductGeometry.angle (P.bF C t) ez ≤ C.θmax) ∧
    -- (4)
    (D.m0 - P.massF C D C.tf ≤ D.m0 * (1 - Real.exp (-(C.α * (C.h / 4 * P.sigmaSum C)))) ∧
      C.mdry ≤ P.massF C D C.tf) :=
  soundness hC (hF.toFeasible hC)

end LcvxObstruction.Soundness
