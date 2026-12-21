import LcvxObstruction.Soundness.Mass

/-!
# Soundness of CoP-SOCP: Theorem 1 (`thm:sound`)

Paper `aiaa-2027-algorithm/main.tex`, Section "Soundness", Theorem `thm:sound`; math/10 Theorem F.

* `flat_eom` (Step 1): along `[0, t_f]` the flat-map trajectory `r = y - ε b`, `b`, `Ω = b × ḃ`,
  `m` satisfies the equations of motion (paper Eq. `eom`) under the flat-map thrust
  `T = T_a b + T_⊥`: `ṙ = v`, `m v̇ = T - m g₀ e_z`, `ḃ = Ω × b` with `Ω ⊥ b`,
  `J_t Ω̇ = (-L b) × T` for every `L` and `J_t = m ε L`, `ṁ = -α ‖T‖`.
* `flat_initial`, `flat_final` (Step 2): initial values `(r₀, v₀, b₀, ḃ₀, m₀)`, conclusion 1
  `T_⊥(0) = -m₀ ε β₀`, conclusion 2 `r = ṙ = 0`, `b = e_z`, `ḃ = 0`, `Ω = 0`, `T_⊥ = 0` at `t_f`.
* `flat_limits` (Steps 3–5): conclusion 3 at every `t ∈ [0, t_f]`.
* `fuel_bound` (Step 5): conclusion 4.
* `flat_unique`: the solution of Eq. `eom` with these initial values and this thrust is unique.
* `soundness`: all of the above in one statement.
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)
open Set

namespace LcvxObstruction.Soundness

variable {C : Consts} {D : InitData} {P : Plan}

theorem tauE_eq_norm_thrust (hC : Standing C D) (hP : Feasible C D P) {t : ℝ}
    (ht : t ∈ Icc 0 C.tf) : P.massF C D t * P.tauE C t = ‖P.thrustF C D t‖ := by
  rw [tauE_eq ht, Plan.thrustF, norm_thrustOf (u_pos hC hP ht).2 (massF_pos hC t).le]
  rfl

/-- **Step 1.** The flat map solves the equations of motion on `[0, t_f]`. -/
theorem flat_eom (hC : Standing C D) (hP : Feasible C D P) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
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
    ⟪P.bF C t, P.tperpF C D t⟫ = 0 := by
  have h0 := (u_pos hC hP ht).2
  have hu := hasDerivAt_u hP t
  have hu1 := hP.dy3 t
  have hb : HasDerivAt (P.bF C) (P.bdF C t) t := hasDerivAt_bOf hu h0
  have hbd : HasDerivAt (P.bdF C) (P.wF C t - ‖P.bdF C t‖ ^ 2 • P.bF C t) t :=
    hasDerivAt_bdOf hu hu1 h0
  refine ⟨(hP.dy t).sub (hb.const_smul C.ε), (hP.dy1 t).sub (hbd.const_smul C.ε),
    newton_flat h0 rfl, ?_, inner_omegaOf _ _, hasDerivAt_omegaOf hu hu1 h0,
    fun Jt L hJ => euler_flat _ _ _ hJ, ?_, rfl, inner_bOf_tperpOf h0 _ _ _ _⟩
  · rw [Plan.omegaF, Plan.bF, cross3_omegaOf h0]; exact hb
  · have := hasDerivAt_massF hC hP t
    rwa [tauE_eq_norm_thrust hC hP ht] at this

/-- **Step 2 at `t = 0`**: initial values and conclusion 1. -/
theorem flat_initial (hC : Standing C D) (hP : Feasible C D P) :
    P.posF C 0 = D.r0 ∧ P.velF C 0 = D.v0 ∧ P.bF C 0 = D.b0 ∧ P.bdF C 0 = D.bd0 ∧
    P.omegaF C 0 = cross3 D.b0 D.bd0 ∧ P.massF C D 0 = D.m0 ∧
    P.tperpF C D 0 = (-(D.m0 * C.ε)) • D.β0 := by
  have h0 : (0 : ℝ) ∈ Icc 0 C.tf := ⟨le_rfl, tf_nonneg hC⟩
  have hp : 0 < ⟪ez, P.u C 0⟫ := lt_of_lt_of_le hC.ℓb_pos (u_pos hC hP h0).1
  obtain ⟨-, -, hb, hbd, hw, -, -⟩ :=
    boundary_initial hC.b0_unit hC.b0_up hp hP.bc_u hP.bc_u1 hP.bc_u2
  have hb' : P.bF C 0 = D.b0 := hb
  have hbd' : P.bdF C 0 = D.bd0 := hbd
  refine ⟨?_, ?_, hb', hbd', ?_, massF_zero, ?_⟩
  · rw [Plan.posF, hb', hP.bc_y, add_sub_cancel_right]
  · rw [Plan.velF, hbd', hP.bc_y1, add_sub_cancel_right]
  · rw [Plan.omegaF, omegaOf, hb, hbd]
  · rw [Plan.tperpF, tperpOf, hw, massF_zero]

/-- **Step 2 at `t = t_f`**: conclusion 2. -/
theorem flat_final (hC : Standing C D) (hP : Feasible C D P) :
    P.posF C C.tf = 0 ∧ P.velF C C.tf = 0 ∧ P.bF C C.tf = ez ∧ P.bdF C C.tf = 0 ∧
    P.omegaF C C.tf = 0 ∧ P.tperpF C D C.tf = 0 := by
  have h0 : C.tf ∈ Icc 0 C.tf := ⟨tf_nonneg hC, le_rfl⟩
  have hp : 0 < ⟪ez, P.u C C.tf⟫ := lt_of_lt_of_le hC.ℓb_pos (u_pos hC hP h0).1
  obtain ⟨hb, hbd, hw⟩ := boundary_final hp hP.bcf_u hP.bcf_u1 hP.bcf_u2
  have hb' : P.bF C C.tf = ez := hb
  have hbd' : P.bdF C C.tf = 0 := hbd
  refine ⟨?_, ?_, hb', hbd', ?_, ?_⟩
  · rw [Plan.posF, hb', hP.bcf_y, sub_self]
  · rw [Plan.velF, hbd', hP.bcf_y1, smul_zero, sub_zero]
  · rw [Plan.omegaF, omegaOf, hbd, cross3_zero_right]
  · rw [Plan.tperpF, tperpOf, hw, smul_zero]

/-- **Steps 3–5**: conclusion 3 at every instant. The gimbal angle `μ` is defined by
`tan μ = ‖T_⊥‖ / T_a`; the tilt is `∠(b, e_z)`. -/
theorem flat_limits (hC : Standing C D) (hP : Feasible C D P) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
    C.Tmin ≤ ‖P.thrustF C D t‖ ∧ ‖P.thrustF C D t‖ ≤ C.Tmax ∧
    0 < P.taF C D t ∧ ‖P.tperpF C D t‖ ≤ Real.tan C.δmax * P.taF C D t ∧
    Real.arctan (‖P.tperpF C D t‖ / P.taF C D t) ≤ C.δmax ∧
    InnerProductGeometry.angle (P.bF C t) ez ≤ C.θmax := by
  obtain ⟨s, hs, hts⟩ := exists_span hC ht
  have hb := bounds_at hC hP hs hts
  have h0 := hb.2.1
  have hm := massF_pos (P := P) hC t
  have hT : ‖P.thrustF C D t‖ = P.massF C D t * P.tauF C t := by
    rw [← tauE_eq ht, tauE_eq_norm_thrust hC hP ht]
  have hthr := throttle_at hC hP ht
  have ha : 0 < P.aF C t := by
    rw [Plan.aF, aOf]
    have : 0 ≤ C.ε * ‖bdOf (P.u C t) (P.y3 t)‖ ^ 2 := by have := hC.ε_pos; positivity
    have : 0 < ‖P.u C t‖ := norm_pos_iff.2 h0
    linarith
  have hta : 0 < P.taF C D t := mul_pos hm ha
  have hTp : ‖P.tperpF C D t‖ ≤ Real.tan C.δmax * P.taF C D t := by
    rw [Plan.tperpF, norm_tperpOf hm.le hC.ε_pos.le, Plan.taF]
    have := mul_le_mul_of_nonneg_left hb.2.2.2.1 hm.le
    rw [Plan.wF] at this
    calc P.massF C D t * (C.ε * ‖wOf (P.u C t) (P.y3 t) (P.y4 t)‖)
        ≤ P.massF C D t * (Real.tan C.δmax * P.aF C t) := this
      _ = Real.tan C.δmax * (P.massF C D t * P.aF C t) := by ring
  refine ⟨hT ▸ hthr.1, hT ▸ hthr.2, hta, hTp, ?_, ?_⟩
  · have : ‖P.tperpF C D t‖ / P.taF C D t ≤ Real.tan C.δmax := by
      rw [div_le_iff₀ hta]; exact hTp
    calc Real.arctan (‖P.tperpF C D t‖ / P.taF C D t) ≤ Real.arctan (Real.tan C.δmax) :=
          Real.arctan_le_arctan_iff.2 this
      _ = C.δmax := Real.arctan_tan (by linarith [hC.δ_nonneg, Real.pi_pos]) hC.δ_lt
  · have hbn : ‖P.bF C t‖ = 1 := norm_bOf h0
    rw [InnerProductGeometry.angle, hbn, norm_ez, mul_one, div_one, real_inner_comm]
    calc Real.arccos ⟪ez, P.bF C t⟫ ≤ Real.arccos (Real.cos C.θmax) :=
          Real.arccos_le_arccos hb.2.2.1
      _ = C.θmax := Real.arccos_cos hC.θ_nonneg (by linarith [hC.θ_lt, Real.pi_pos])

/-! ### Uniqueness -/

theorem omegaDot_eq (hC : Standing C D) (hP : Feasible C D P) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
    P.omegaDotF C t = (-(P.massF C D t * C.ε)⁻¹) • cross3 (P.bF C t) (P.thrustF C D t) := by
  have hE := (flat_eom hC hP ht).2.2.2.2.2.2.1 (P.massF C D t * C.ε * 1) 1 rfl
  have hmε : P.massF C D t * C.ε ≠ 0 := (mul_pos (massF_pos hC t) hC.ε_pos).ne'
  rw [mul_one, cross3_smul_left] at hE
  calc P.omegaDotF C t = (P.massF C D t * C.ε)⁻¹ • ((P.massF C D t * C.ε) • P.omegaDotF C t) := by
        rw [smul_smul, inv_mul_cancel₀ hmε, one_smul]
    _ = _ := by rw [hE, smul_smul]; congr 1; ring

theorem massF_antitone (hC : Standing C D) (hP : Feasible C D P) {t t' : ℝ} (h : t ≤ t') :
    P.massF C D t' ≤ P.massF C D t := by
  rw [massF_eq_exp hC, massF_eq_exp hC]
  apply Real.exp_le_exp.2
  rw [Plan.logMass, Plan.logMass]
  have := mul_le_mul_of_nonneg_left (intTau_mono hC hP h) hC.α_nonneg
  linarith

/-- A body axis `b₀`, its rate `ḃ₀` and zero roll rate determine `Ω₀ = b₀ × ḃ₀`. -/
theorem omega0_eq {b0 bd0 Ω0 : E3} (hb0 : ‖b0‖ = 1) (hroll : ⟪Ω0, b0⟫ = 0)
    (hrate : cross3 Ω0 b0 = bd0) : Ω0 = cross3 b0 bd0 := by
  rw [← hrate, cross3_cross3', inner_self_of_norm hb0, real_inner_comm, hroll, one_smul, zero_smul,
    sub_zero]

/-- **Uniqueness** (end of Step 1). Any solution `(r', v', b', Ω', m')` of the equations of
motion (paper Eq. `eom`) on `[0, t_f]` driven by the same thrust `T`, with zero roll rate and the
same initial state `(r₀, v₀, b₀, ḃ₀, m₀)`, coincides with the flat-map solution. Solutions are taken
in the weakest sense Mathlib's uniqueness theorems use: continuous on `[0, t_f]` with right
derivatives on `[0, t_f)`. The transverse inertia of the other solution is `J_t = m' ε L` for an
arbitrary nonvanishing lever arm `L(t)` (assumption CoP). -/
theorem flat_unique (hC : Standing C D) (hP : Feasible C D P)
    {r' v' b' Ω' a' Ωd' : ℝ → E3} {m' L : ℝ → ℝ}
    (cr : ContinuousOn r' (Icc 0 C.tf)) (cv : ContinuousOn v' (Icc 0 C.tf))
    (cb : ContinuousOn b' (Icc 0 C.tf)) (cΩ : ContinuousOn Ω' (Icc 0 C.tf))
    (cm : ContinuousOn m' (Icc 0 C.tf))
    (dr : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt r' (v' t) (Ici t) t)
    (dv : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt v' (a' t) (Ici t) t)
    (newton : ∀ t ∈ Ico 0 C.tf, m' t • a' t = P.thrustF C D t - (m' t * C.g₀) • ez)
    (db : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt b' (cross3 (Ω' t) (b' t)) (Ici t) t)
    (dΩ : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt Ω' (Ωd' t) (Ici t) t)
    (euler : ∀ t ∈ Ico 0 C.tf,
      (m' t * C.ε * L t) • Ωd' t = cross3 ((-L t) • b' t) (P.thrustF C D t))
    (hL : ∀ t ∈ Ico 0 C.tf, L t ≠ 0)
    (dm : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt m' (-(C.α * ‖P.thrustF C D t‖)) (Ici t) t)
    (ir : r' 0 = D.r0) (iv : v' 0 = D.v0) (ib : b' 0 = D.b0)
    (iroll : ⟪Ω' 0, D.b0⟫ = 0) (irate : cross3 (Ω' 0) D.b0 = D.bd0) (im : m' 0 = D.m0) :
    EqOn r' (P.posF C) (Icc 0 C.tf) ∧ EqOn v' (P.velF C) (Icc 0 C.tf) ∧
    EqOn b' (P.bF C) (Icc 0 C.tf) ∧ EqOn Ω' (P.omegaF C) (Icc 0 C.tf) ∧
    EqOn m' (P.massF C D) (Icc 0 C.tf) := by
  have hIco : ∀ t ∈ Ico 0 C.tf, t ∈ Icc 0 C.tf := fun t ht => Ico_subset_Icc_self ht
  have eom := fun t (ht : t ∈ Ico 0 C.tf) => flat_eom hC hP (hIco t ht)
  obtain ⟨i_r, i_v, i_b, i_bd, i_Ω, i_m, -⟩ := flat_initial hC hP
  -- mass
  have hmEq : EqOn m' (P.massF C D) (Icc 0 C.tf) := fun t ht =>
    eq_of_has_deriv_right_eq dm (fun t ht => (eom t ht).2.2.2.2.2.2.2.1.hasDerivWithinAt) cm
      (continuous_massF hC hP).continuousOn (by rw [im, i_m]) t ht
  -- attitude
  set μ : ℝ → ℝ := fun t => -(P.massF C D t * C.ε)⁻¹
  have hmlow : ∀ t ∈ Icc 0 C.tf, P.massF C D C.tf ≤ P.massF C D t := fun t ht =>
    massF_antitone hC hP ht.2
  have hmf := massF_pos (P := P) hC C.tf
  have hμ : ∀ t ∈ Ico 0 C.tf, |μ t| ≤ (P.massF C D C.tf * C.ε)⁻¹ := by
    intro t ht
    have hpos : 0 < P.massF C D t * C.ε := mul_pos (massF_pos hC t) hC.ε_pos
    rw [abs_neg, abs_of_pos (inv_pos.2 hpos)]
    exact inv_anti₀ (mul_pos hmf hC.ε_pos)
      (mul_le_mul_of_nonneg_right (hmlow t (hIco t ht)) hC.ε_pos.le)
  have hT : ∀ t ∈ Ico 0 C.tf, ‖P.thrustF C D t‖ ≤ C.Tmax := fun t ht =>
    (flat_limits hC hP (hIco t ht)).2.1
  have dΩ'' : ∀ t ∈ Ico 0 C.tf,
      HasDerivWithinAt Ω' (μ t • cross3 (b' t) (P.thrustF C D t)) (Ici t) t := by
    intro t ht
    refine (dΩ t ht).congr_deriv ?_
    have hm' : m' t = P.massF C D t := hmEq (hIco t ht)
    have hk : m' t * C.ε * L t ≠ 0 :=
      mul_ne_zero (by rw [hm']; exact (mul_pos (massF_pos hC t) hC.ε_pos).ne') (hL t ht)
    have e := euler t ht
    rw [cross3_smul_left] at e
    calc Ωd' t = (m' t * C.ε * L t)⁻¹ • ((m' t * C.ε * L t) • Ωd' t) := by
          rw [smul_smul, inv_mul_cancel₀ hk, one_smul]
      _ = μ t • cross3 (b' t) (P.thrustF C D t) := by
          rw [e, smul_smul, hm']
          congr 1
          have : L t ≠ 0 := hL t ht
          have : P.massF C D t * C.ε ≠ 0 := (mul_pos (massF_pos hC t) hC.ε_pos).ne'
          simp only [μ]; field_simp
  have dΩF : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt (P.omegaF C)
      (μ t • cross3 (P.bF C t) (P.thrustF C D t)) (Ici t) t := by
    intro t ht
    have := ((eom t ht).2.2.2.2.2.1).hasDerivWithinAt (s := Ici t)
    rwa [omegaDot_eq hC hP (hIco t ht)] at this
  have hcb : ContinuousOn (P.bF C) (Icc 0 C.tf) := fun t ht =>
    (flat_eom hC hP ht).2.2.2.1.continuousAt.continuousWithinAt
  have hcΩ : ContinuousOn (P.omegaF C) (Icc 0 C.tf) := fun t ht =>
    (flat_eom hC hP ht).2.2.2.2.2.1.continuousAt.continuousWithinAt
  obtain ⟨hbEq, hΩEq⟩ := attitude_unique hμ hT cb cΩ hcb hcΩ db dΩ''
    (fun t ht => (eom t ht).2.2.2.1.hasDerivWithinAt) dΩF (by rw [ib, i_b])
    (by rw [i_Ω, omega0_eq hC.b0_unit iroll irate])
  -- translation
  have dvF : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt v' (P.accF C t) (Ici t) t := by
    intro t ht
    refine (dv t ht).congr_deriv ?_
    have hm' : m' t = P.massF C D t := hmEq (hIco t ht)
    have hpos : P.massF C D t ≠ 0 := (massF_pos hC t).ne'
    have e1 := newton t ht
    have e2 := (eom t ht).2.2.1
    rw [hm'] at e1
    rw [← e2] at e1
    calc a' t = (P.massF C D t)⁻¹ • (P.massF C D t • a' t) := by
          rw [smul_smul, inv_mul_cancel₀ hpos, one_smul]
      _ = _ := by rw [e1, smul_smul, inv_mul_cancel₀ hpos, one_smul]
  have hcv : ContinuousOn (P.velF C) (Icc 0 C.tf) := fun t ht =>
    (flat_eom hC hP ht).2.1.continuousAt.continuousWithinAt
  have hcr : ContinuousOn (P.posF C) (Icc 0 C.tf) := fun t ht =>
    (flat_eom hC hP ht).1.continuousAt.continuousWithinAt
  have hvEq : EqOn v' (P.velF C) (Icc 0 C.tf) := fun t ht =>
    eq_of_has_deriv_right_eq dvF (fun t ht => (eom t ht).2.1.hasDerivWithinAt) cv hcv
      (by rw [iv, i_v]) t ht
  have drF : ∀ t ∈ Ico 0 C.tf, HasDerivWithinAt r' (P.velF C t) (Ici t) t := fun t ht =>
    (dr t ht).congr_deriv (hvEq (hIco t ht))
  have hrEq : EqOn r' (P.posF C) (Icc 0 C.tf) := fun t ht =>
    eq_of_has_deriv_right_eq drF (fun t ht => (eom t ht).1.hasDerivWithinAt) cr hcr
      (by rw [ir, i_r]) t ht
  exact ⟨hrEq, hvEq, hbEq, hΩEq, hmEq⟩

/-! ### Lemma 1 as a cross-check -/

/-- **Lemma 1 on the flat-map solution.** `TVC.cop_identity_E3` (the centre-of-percussion identity,
`TVC/CentreOfPercussion.lean`), applied to the solution of `flat_eom` with `J_t = m ε L`, `L = 1`,
returns `ÿ = (T_a/m - ε ‖Ω‖²) b - g₀ e_z` for the planned curve `y = r + ε b`. -/
theorem flat_cop (hC : Standing C D) (hP : Feasible C D P) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
    P.y2 t = (P.taF C D t / P.massF C D t - C.ε * ‖P.omegaF C t‖ ^ 2) • P.bF C t - C.g₀ • ez := by
  obtain ⟨-, -, hN, -, hroll, -, hE, -, hT, hTp⟩ := flat_eom hC hP ht
  have h0 := (u_pos hC hP ht).2
  have hm := (massF_pos (P := P) hC t).ne'
  have hb1 : ‖P.bF C t‖ = 1 := norm_bOf h0
  have hbw : ⟪P.bF C t, P.wF C t⟫ = 0 := inner_bOf_wOf h0 _ _
  have hbbd : ⟪P.bF C t, P.bdF C t⟫ = 0 := inner_bOf_bdOf h0 _
  -- `b̈ = Ω̇ × b + Ω × (Ω × b)`
  have hΩb : cross3 (P.omegaF C t) (P.bF C t) = P.bdF C t := cross3_omegaOf h0 _
  have hbdd : P.wF C t - ‖P.bdF C t‖ ^ 2 • P.bF C t =
      cross3 (P.omegaDotF C t) (P.bF C t) +
        cross3 (P.omegaF C t) (cross3 (P.omegaF C t) (P.bF C t)) := by
    rw [hΩb, Plan.omegaDotF, cross3_cross3, inner_self_of_norm hb1, one_smul, real_inner_comm, hbw,
      zero_smul, sub_zero]
    have : cross3 (P.omegaF C t) (P.bdF C t) = -(‖P.bdF C t‖ ^ 2 • P.bF C t) := by
      rw [Plan.omegaF, omegaOf, cross3_cross3]
      change ⟪P.bF C t, P.bdF C t⟫ • P.bdF C t - ⟪P.bdF C t, P.bdF C t⟫ • P.bF C t = _
      rw [hbbd, zero_smul, zero_sub, real_inner_self_eq_norm_sq]
    rw [this, sub_eq_add_neg]
  have h := TVC.cop_identity_E3 (m := P.massF C D t) (L := 1) (Jt := P.massF C D t * C.ε * 1)
    (Ta := P.taF C D t) (b := P.bF C t) (ω := P.omegaF C t) (ωd := P.omegaDotF C t)
    (bdd := P.wF C t - ‖P.bdF C t‖ ^ 2 • P.bF C t) (rdd := P.accF C t) (T := P.thrustF C D t)
    (Tp := P.tperpF C D t) (g := C.g₀ • ez) hm one_ne_zero hb1 hroll hT hTp hbdd
    (hE _ 1 rfl) (by rw [hN, smul_smul])
  have hε : P.massF C D t * C.ε * 1 / (P.massF C D t * 1) = C.ε := by field_simp
  rw [hε] at h
  rw [← h, Plan.accF, sub_add_cancel]

/-! ### The theorem -/

/-- **Theorem 1 (`thm:sound`, math/10 Theorem F).** Let the plan `P` be feasible for the program
(`Feasible`), under the standing assumptions (`Standing`; `ε` constant is built into the model).
Then the flat-map trajectory `r = y - ε b`, `b`, `Ω = b × ḃ`, `m`, driven by the flat-map thrust
`T = T_a b + T_⊥`,

0. solves the equations of motion (Eq. `eom`) on `[0, t_f]`, from `(r₀, v₀, b₀, ḃ₀, m₀)`, and is
   the unique such solution (`flat_unique`, stated separately because of its many hypotheses on the
   competitor);
1. starts with `T_⊥(0) = -m₀ ε β₀`;
2. ends with `r = ṙ = 0`, `b = e_z`, `ḃ = 0`, `T_⊥ = 0`;
3. satisfies `T_min ≤ ‖T‖ ≤ T_max`, `tan μ = ‖T_⊥‖/T_a ≤ tan δ_max` (so `μ ≤ δ_max`) and
   `∠(b, e_z) ≤ θ_max` at every `t ∈ [0, t_f]`;
4. uses at most `m₀ (1 - exp(-α (h/4) Σ σ))` of propellant, and ends above the dry mass. -/
theorem soundness (hC : Standing C D) (hP : Feasible C D P) :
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
      C.mdry ≤ P.massF C D C.tf) := by
  obtain ⟨i1, i2, i3, i4, i5, i6, i7⟩ := flat_initial hC hP
  exact ⟨fun t ht => flat_eom hC hP ht, ⟨i1, i2, i3, i4, i5, i6⟩, i7, flat_final hC hP,
    fun t ht => flat_limits hC hP ht, fuel_bound hC hP⟩

end LcvxObstruction.Soundness
