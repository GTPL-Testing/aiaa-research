import LcvxObstruction.Soundness.Instant

/-!
# Soundness of CoP-SOCP, Step 5: mass brackets, throttle and fuel

Paper `aiaa-2027-algorithm/main.tex`, proof of Theorem `thm:sound`, Step 5 (math/10 Lemma 6).

With `z(t) = ln m(t) = ln m₀ - α ∫₀ᵗ τ` (`logMass`):

* `logMass_le_zup`, `zlo_le_logMass`: on span `s`, `z_lo,s ≤ z(t) ≤ z_up,s`. The upper bracket
  uses `τ ≥ p = u_z` on `[0, t_s]` and `∫₀^{t_s} u_z = ẏ_z(t_s) - ẏ_z(0) + g₀ t_s`; the lower uses
  `τ ≤ σ(t)` on every span and `∫_span Bⱼ = h/4`.
* `throttle_at`: `T_min ≤ ‖T(t)‖ ≤ T_max` at every `t ∈ [0, t_f]`, via the chord above and the
  tangent below `e^{-z}`.
* `fuel_bound`: `m₀ - m(t_f) ≤ m₀ (1 - exp(-α (h/4) Σ σ))` and `m(t_f) ≥ m_dry`.
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)
open Set MeasureTheory

namespace LcvxObstruction.Soundness

variable {C : Consts} {D : InitData} {P : Plan}

/-- `∫₀ᵗ τ`. -/
noncomputable def Plan.intTau (C : Consts) (P : Plan) (t : ℝ) : ℝ := ∫ s in (0 : ℝ)..t, P.tauE C s

/-- `z(t) = ln m₀ - α ∫₀ᵗ τ`. -/
noncomputable def Plan.logMass (C : Consts) (D : InitData) (P : Plan) (t : ℝ) : ℝ :=
  Real.log D.m0 - C.α * P.intTau C t

theorem massF_eq_exp (hC : Standing C D) (t : ℝ) :
    P.massF C D t = Real.exp (P.logMass C D t) := by
  rw [Plan.massF, Plan.logMass, Real.exp_sub, Real.exp_log hC.m0_pos, Plan.intTau, Real.exp_neg,
    div_eq_mul_inv]

theorem intTau_mono (hC : Standing C D) (hP : Feasible C D P) {t t' : ℝ} (h : t ≤ t') :
    P.intTau C t ≤ P.intTau C t' := by
  have hc := continuous_tauE hC hP
  have e := intervalIntegral.integral_interval_sub_left (hc.intervalIntegrable (μ := volume) 0 t')
    (hc.intervalIntegrable (μ := volume) 0 t)
  have : 0 ≤ ∫ x in t..t', P.tauE C x :=
    intervalIntegral.integral_nonneg h fun x _ => tauE_nonneg x
  rw [Plan.intTau, Plan.intTau]
  linarith

theorem knot_le_tf (hC : Standing C D) {s : ℕ} (hs : s < C.S) : (s : ℝ) * C.h ≤ C.tf := by
  rw [Consts.tf]
  exact mul_le_mul_of_nonneg_right (by exact_mod_cast hs.le) hC.h_pos.le

/-- `∫₀^{t_s} τ ≥ ∫₀^{t_s} u_z = ẏ_z(t_s) - ẏ_z(0) + g₀ t_s`. -/
theorem intTau_upper (hC : Standing C D) (hP : Feasible C D P) {s : ℕ} (hs : s < C.S) :
    ⟪ez, P.y1 (s * C.h)⟫ - ⟪ez, P.y1 0⟫ + C.g₀ * (s * C.h) ≤ P.intTau C (s * C.h) := by
  have hsh : 0 ≤ (s : ℝ) * C.h := by have := hC.h_pos; positivity
  have hFTC : ∫ x in (0 : ℝ)..(s * C.h), ⟪ez, P.u C x⟫ =
      (⟪ez, P.y1 (s * C.h)⟫ + C.g₀ * (s * C.h)) - (⟪ez, P.y1 0⟫ + C.g₀ * 0) := by
    apply intervalIntegral.integral_eq_sub_of_hasDerivAt (f := fun x => ⟪ez, P.y1 x⟫ + C.g₀ * x)
    · intro x _
      have h1 : HasDerivAt (fun x => ⟪ez, P.y1 x⟫) (⟪ez, P.y2 x⟫ + ⟪(0 : E3), P.y1 x⟫) x :=
        HasDerivAt.inner ℝ (hasDerivAt_const x ez) (hP.dy1 x)
      have h2 := (hasDerivAt_id x).const_mul C.g₀
      refine (h1.add h2).congr_deriv ?_
      simp [Plan.u, inner_add_right, real_inner_smul_right]
    · exact (continuous_const.inner (continuous_u hP)).intervalIntegrable _ _
  have hmono : ∫ x in (0 : ℝ)..(s * C.h), ⟪ez, P.u C x⟫ ≤
      ∫ x in (0 : ℝ)..(s * C.h), P.tauE C x := by
    apply intervalIntegral.integral_mono_on hsh
    · exact (continuous_const.inner (continuous_u hP)).intervalIntegrable _ _
    · exact (continuous_tauE hC hP).intervalIntegrable _ _
    · intro x hx
      have hxI : x ∈ Icc 0 C.tf := ⟨hx.1, le_trans hx.2 (knot_le_tf hC hs)⟩
      obtain ⟨s', hs', hxs⟩ := exists_span hC hxI
      rw [tauE_eq hxI]
      exact (bounds_at hC hP hs' hxs).2.2.2.2.1
  rw [hFTC] at hmono
  rw [Plan.intTau]
  linarith

/-- `∫_span τ ≤ ∫_span σ(t) = (h/4) Σⱼ σⱼ`. -/
theorem intTau_span (hC : Standing C D) (hP : Feasible C D P) {k : ℕ} (hk : k < C.S) :
    ∫ x in (k * C.h)..((k + 1) * C.h), P.tauE C x ≤ C.h / 4 * ∑ j, P.σ k j := by
  have hle : (k : ℝ) * C.h ≤ (k + 1) * C.h :=
    mul_le_mul_of_nonneg_right (by linarith) hC.h_pos.le
  have hBc : ∀ j, ContinuousOn (fun x => P.B k j x * P.σ k j) (C.span k) := fun j =>
    (hP.B_cont k hk j).mul continuousOn_const
  have hBi : ∀ j, IntervalIntegrable (fun x => P.B k j x * P.σ k j) volume (k * C.h)
      ((k + 1) * C.h) := fun j => (hBc j).intervalIntegrable_of_Icc hle
  have hσc : ContinuousOn (P.sigmaT k) (C.span k) := by
    unfold Plan.sigmaT
    exact continuousOn_finsetSum Finset.univ (fun j _ => hBc j)
  have h1 : ∫ x in (k * C.h)..((k + 1) * C.h), P.tauE C x ≤
      ∫ x in (k * C.h)..((k + 1) * C.h), P.sigmaT k x := by
    apply intervalIntegral.integral_mono_on hle
    · exact (continuous_tauE hC hP).intervalIntegrable _ _
    · exact hσc.intervalIntegrable_of_Icc hle
    · intro x hx
      have hxI := span_subset hC hk hx
      rw [tauE_eq hxI]
      exact (bounds_at hC hP hk hx).2.2.2.2.2.1
  have h2 : ∫ x in (k * C.h)..((k + 1) * C.h), P.sigmaT k x = C.h / 4 * ∑ j, P.σ k j := by
    simp only [Plan.sigmaT]
    rw [intervalIntegral.integral_finsetSum (fun j _ => hBi j), Finset.mul_sum]
    refine Finset.sum_congr rfl fun j _ => ?_
    rw [intervalIntegral.integral_mul_const, hP.B_int k hk j, mul_comm]
  linarith

/-- `∫₀^{t_{s+1}} τ ≤ (h/4) Σ_{spans ≤ s} Σⱼ σⱼ`. -/
theorem intTau_lower (hC : Standing C D) (hP : Feasible C D P) {s : ℕ} (hs : s < C.S) :
    P.intTau C ((s + 1) * C.h) ≤ C.h / 4 * ∑ k ∈ Finset.range (s + 1), ∑ j, P.σ k j := by
  have hsum := intervalIntegral.sum_integral_adjacent_intervals (f := P.tauE C) (μ := volume)
    (a := fun k : ℕ => (k : ℝ) * C.h) (n := s + 1)
    (fun k _ => (continuous_tauE hC hP).intervalIntegrable _ _)
  simp only [Nat.cast_zero, zero_mul, Nat.cast_add, Nat.cast_one] at hsum
  rw [Plan.intTau, ← hsum, Finset.mul_sum]
  apply Finset.sum_le_sum
  intro k hk
  have hkS : k < C.S := by rw [Finset.mem_range] at hk; omega
  exact intTau_span hC hP hkS

/-- **Step 5, brackets.** On span `s`: `z(t) ≤ z_up,s`. -/
theorem logMass_le_zup (hC : Standing C D) (hP : Feasible C D P) {s : ℕ} (hs : s < C.S) {t : ℝ}
    (ht : t ∈ C.span s) : P.logMass C D t ≤ P.zup C D s := by
  have h1 := intTau_upper hC hP hs
  have h2 := intTau_mono hC hP ht.1
  rw [Plan.logMass, Plan.zup]
  have := mul_le_mul_of_nonneg_left (le_trans h1 h2) hC.α_nonneg
  linarith

/-- **Step 5, brackets.** On span `s`: `z(t) ≥ z_lo,s`. -/
theorem zlo_le_logMass (hC : Standing C D) (hP : Feasible C D P) {s : ℕ} (hs : s < C.S) {t : ℝ}
    (ht : t ∈ C.span s) : P.zlo C D s ≤ P.logMass C D t := by
  have h1 := intTau_lower hC hP hs
  have h2 := intTau_mono hC hP ht.2
  rw [Plan.logMass, Plan.zlo]
  have := mul_le_mul_of_nonneg_left (le_trans h2 h1) hC.α_nonneg
  linarith

/-- **Step 5, throttle.** `T_min ≤ m p ≤ m τ ≤ m σ ≤ T_max` at every instant. -/
theorem throttle_at (hC : Standing C D) (hP : Feasible C D P) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
    C.Tmin ≤ P.massF C D t * P.tauF C t ∧ P.massF C D t * P.tauF C t ≤ C.Tmax := by
  obtain ⟨s, hs, hts⟩ := exists_span hC ht
  have hb := bounds_at hC hP hs hts
  have hm := massF_eq_exp (P := P) hC t
  have hz1 := zlo_le_logMass hC hP hs hts
  have hz2 := logMass_le_zup hC hP hs hts
  obtain ⟨hzz, hz3, hz4⟩ := hP.z_int s hs
  have hmpos : 0 < P.massF C D t := massF_pos hC t
  have hexp : P.massF C D t * Real.exp (-P.logMass C D t) = 1 := by
    rw [hm, ← Real.exp_add, add_neg_cancel, Real.exp_zero]
  constructor
  · -- `e^{-z} ≤ e^{-z_lo} ≤ c_s(z_lo)`
    have e1 : Real.exp (-P.logMass C D t) ≤ chordExp (P.zmin s) (P.zmax s) (P.zlo C D s) :=
      le_trans (Real.exp_le_exp.2 (by linarith)) (exp_neg_le_chordExp hzz hz3 hz4)
    have e2 : C.Tmin * Real.exp (-P.logMass C D t) ≤ ⟪ez, P.u C t⟫ :=
      le_trans (mul_le_mul_of_nonneg_left e1 hC.Tmin_nonneg) hb.2.2.2.2.2.2.1
    have e3 : C.Tmin ≤ P.massF C D t * ⟪ez, P.u C t⟫ := by
      have := mul_le_mul_of_nonneg_left e2 hmpos.le
      calc C.Tmin = P.massF C D t * (C.Tmin * Real.exp (-P.logMass C D t)) := by
            rw [mul_left_comm, hexp, mul_one]
        _ ≤ _ := this
    exact le_trans e3 (mul_le_mul_of_nonneg_left hb.2.2.2.2.1 hmpos.le)
  · -- `σ ≤ T_max τ_s(z_up) ≤ T_max e^{-z_up} ≤ T_max e^{-z}`
    have e1 : P.sigmaT s t ≤ C.Tmax * Real.exp (-P.logMass C D t) := by
      refine le_trans hb.2.2.2.2.2.2.2 (mul_le_mul_of_nonneg_left ?_ hC.Tmax_nonneg)
      exact le_trans (tangentExp_le_exp_neg _ _) (Real.exp_le_exp.2 (by linarith))
    have e2 := mul_le_mul_of_nonneg_left (le_trans hb.2.2.2.2.2.1 e1) hmpos.le
    calc P.massF C D t * P.tauF C t ≤ P.massF C D t * (C.Tmax * Real.exp (-P.logMass C D t)) := e2
      _ = C.Tmax := by rw [mul_left_comm, hexp, mul_one]

theorem tf_mem_span (hC : Standing C D) : C.tf ∈ C.span (C.S - 1) := by
  have hS1 : 1 ≤ C.S := hC.S_pos
  have e : ((C.S - 1 : ℕ) : ℝ) = (C.S : ℝ) - 1 := by rw [Nat.cast_sub hS1, Nat.cast_one]
  rw [Consts.span, e, Consts.tf]
  constructor <;> nlinarith [hC.h_pos]

/-- **Step 5, fuel.** `m(t_f) ≥ m₀ exp(-α (h/4) Σ σ)`, so the propellant used is at most
`m₀ (1 - exp(-α (h/4) Σ σ))`; and `m(t_f) ≥ m_dry`. -/
theorem fuel_bound (hC : Standing C D) (hP : Feasible C D P) :
    D.m0 - P.massF C D C.tf ≤ D.m0 * (1 - Real.exp (-(C.α * (C.h / 4 * P.sigmaSum C)))) ∧
    C.mdry ≤ P.massF C D C.tf := by
  have hS1 : 1 ≤ C.S := hC.S_pos
  have hlt : C.S - 1 < C.S := by omega
  have hz := zlo_le_logMass hC hP hlt (tf_mem_span hC)
  have hzlo : P.zlo C D (C.S - 1) = Real.log D.m0 - C.α * (C.h / 4 * P.sigmaSum C) := by
    rw [Plan.zlo, Nat.sub_add_cancel hS1, Plan.sigmaSum]
  have hm := massF_eq_exp (P := P) hC C.tf
  constructor
  · have : D.m0 * Real.exp (-(C.α * (C.h / 4 * P.sigmaSum C))) ≤ P.massF C D C.tf := by
      rw [hm, show D.m0 * Real.exp (-(C.α * (C.h / 4 * P.sigmaSum C))) =
        Real.exp (Real.log D.m0 + -(C.α * (C.h / 4 * P.sigmaSum C))) by
          rw [Real.exp_add, Real.exp_log hC.m0_pos]]
      apply Real.exp_le_exp.2
      rw [hzlo] at hz; linarith
    linarith
  · by_cases hd : C.mdry ≤ 0
    · exact le_trans hd (massF_pos hC _).le
    · push Not at hd
      rw [hm, ← Real.exp_log hd]
      exact Real.exp_le_exp.2 (le_trans hP.dry hz)

end LcvxObstruction.Soundness
