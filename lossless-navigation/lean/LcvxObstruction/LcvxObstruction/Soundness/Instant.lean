import LcvxObstruction.Soundness.Setup

/-!
# Soundness of CoP-SOCP: Steps 3 and 4 along the plan, regularity of the flat map

* `exists_span`: every `t ∈ [0, t_f]` lies in some span `s < S`.
* `rows_at`: on span `s`, the rows `tilt`, `gimbal`, `sigma` hold at `(u, u̇, ü)(t)` with the
  Bernstein-weighted auxiliaries (Step 4); `bounds_at`: hence Step 3's conclusions hold at `t`,
  together with the mass rows `p(t) ≥ T_min c_s`, `σ(t) ≤ T_max τ_s`.
* `tauF_continuousOn`, `continuous_tauE`, `hasDerivAt_massF`: `τ` is continuous on `[0, t_f]`, and
  the mass of the flat map satisfies `ṁ = -α m τ`.
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)
open Set

namespace LcvxObstruction.Soundness

variable {C : Consts} {D : InitData} {P : Plan}

theorem exists_span (hC : Standing C D) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
    ∃ s < C.S, t ∈ C.span s := by
  have hh := hC.h_pos
  set n := ⌊t / C.h⌋₊ with hn
  have hn1 : (n : ℝ) ≤ t / C.h := Nat.floor_le (div_nonneg ht.1 hh.le)
  have hn2 : t / C.h < n + 1 := Nat.lt_floor_add_one _
  have htf : t / C.h ≤ C.S := by
    rw [div_le_iff₀ hh]; exact ht.2
  by_cases hnS : n < C.S
  · refine ⟨n, hnS, ?_, ?_⟩
    · rwa [le_div_iff₀ hh] at hn1
    · rw [div_lt_iff₀ hh] at hn2; exact hn2.le
  · push Not at hnS
    have hS1 : 1 ≤ C.S := hC.S_pos
    refine ⟨C.S - 1, by omega, ?_, ?_⟩
    · have : ((C.S - 1 : ℕ) : ℝ) = (C.S : ℝ) - 1 := by rw [Nat.cast_sub hS1, Nat.cast_one]
      rw [this]
      have hnS' : (C.S : ℝ) ≤ n := by exact_mod_cast hnS
      have : ((C.S : ℝ) - 1) ≤ t / C.h := by linarith
      rwa [le_div_iff₀ hh] at this
    · have : ((C.S - 1 : ℕ) : ℝ) + 1 = (C.S : ℝ) := by
        rw [Nat.cast_sub hS1, Nat.cast_one]; ring
      rw [this]; exact ht.2

theorem span_subset (hC : Standing C D) {s : ℕ} (hs : s < C.S) : C.span s ⊆ Icc 0 C.tf := by
  intro t ht
  have hh := hC.h_pos
  refine ⟨le_trans (by positivity) ht.1, le_trans ht.2 ?_⟩
  rw [Consts.tf]
  have : (s : ℝ) + 1 ≤ C.S := by exact_mod_cast hs
  exact mul_le_mul_of_nonneg_right this hh.le

/-- **Step 4.** On span `s` the rows hold at `(u, u̇, ü)(t)` with Bernstein-weighted auxiliaries. -/
theorem rows_at (hC : Standing C D) (hP : Feasible C D P) {s : ℕ} (hs : s < C.S) {t : ℝ}
    (ht : t ∈ C.span s) :
    Rows C.θmax C.δmax C.ε C.φ C.ℓb (P.u C t) (P.y3 t) (P.y4 t) (∑ j, P.B s j t * P.q s j)
      (∑ j, P.B s j t * P.k s j) (∑ j, P.B s j t * P.G s j) (P.sigmaT s t) := by
  rw [hP.hull_u s hs t ht, hP.hull_u1 s hs t ht, hP.hull_u2 s hs t ht, Plan.sigmaT]
  exact rows_combo Finset.univ hC.ℓb_pos hC.ε_pos.le hC.θ_nonneg hC.θ_lt _
    (fun j _ => hP.B_nonneg s hs t ht j) (hP.B_sum s hs t ht) _ _ _ _ _ _ _
    (fun j _ => hP.rows s hs j)

/-- **Steps 3 and 4 along the plan.** -/
theorem bounds_at (hC : Standing C D) (hP : Feasible C D P) {s : ℕ} (hs : s < C.S) {t : ℝ}
    (ht : t ∈ C.span s) :
    C.ℓb ≤ ⟪ez, P.u C t⟫ ∧ P.u C t ≠ 0 ∧
    Real.cos C.θmax ≤ ⟪ez, P.bF C t⟫ ∧
    C.ε * ‖P.wF C t‖ ≤ Real.tan C.δmax * P.aF C t ∧
    ⟪ez, P.u C t⟫ ≤ P.tauF C t ∧ P.tauF C t ≤ P.sigmaT s t ∧
    C.Tmin * chordExp (P.zmin s) (P.zmax s) (P.zlo C D s) ≤ ⟪ez, P.u C t⟫ ∧
    P.sigmaT s t ≤ C.Tmax * tangentExp (P.zhat s) (P.zup C D s) := by
  have hr := rows_at hC hP hs ht
  have hpb := pointwise_bounds hC.ℓb_pos hC.ε_pos.le hC.θ_nonneg hC.θ_lt hC.δ_nonneg hC.δ_lt hr
  have hp : 0 < ⟪ez, P.u C t⟫ := lt_of_lt_of_le hC.ℓb_pos hr.lower
  have hu : P.u C t ≠ 0 := by intro h; rw [h, inner_zero_right] at hp; exact lt_irrefl _ hp
  refine ⟨hr.lower, hu, hpb.1, hpb.2.2.2.1, hpb.2.2.2.2.1, hpb.2.2.2.2.2, ?_, ?_⟩
  · rw [hP.hull_u s hs t ht, inner_ez_sum]
    exact le_combo Finset.univ _ (fun j _ => hP.B_nonneg s hs t ht j) (hP.B_sum s hs t ht) _
      (fun j _ => hP.mass_lo s hs j)
  · exact combo_le Finset.univ _ (fun j _ => hP.B_nonneg s hs t ht j) (hP.B_sum s hs t ht) _
      (fun j _ => hP.mass_up s hs j)

theorem u_pos (hC : Standing C D) (hP : Feasible C D P) {t : ℝ} (ht : t ∈ Icc 0 C.tf) :
    C.ℓb ≤ ⟪ez, P.u C t⟫ ∧ P.u C t ≠ 0 := by
  obtain ⟨s, hs, hts⟩ := exists_span hC ht
  have := bounds_at hC hP hs hts
  exact ⟨this.1, this.2.1⟩

/-! ### Regularity -/

theorem hasDerivAt_u (hP : Feasible C D P) (t : ℝ) : HasDerivAt (P.u C) (P.y3 t) t := by
  have := (hP.dy2 t).add_const (C.g₀ • ez)
  exact this

theorem continuous_u (hP : Feasible C D P) : Continuous (P.u C) :=
  continuous_iff_continuousAt.2 fun t => (hasDerivAt_u hP t).continuousAt

theorem continuous_y3 (hP : Feasible C D P) : Continuous P.y3 :=
  continuous_iff_continuousAt.2 fun t => (hP.dy3 t).continuousAt

theorem continuous_y2 (hP : Feasible C D P) : Continuous P.y2 :=
  continuous_iff_continuousAt.2 fun t => (hP.dy2 t).continuousAt

theorem continuousAt_tauOf {u u1 u2 : ℝ → E3} {ε t : ℝ} (hu : Continuous u) (hu1 : Continuous u1)
    (hu2 : Continuous u2) (h0 : u t ≠ 0) :
    ContinuousAt (fun s => tauOf ε (u s) (u1 s) (u2 s)) t := by
  have hn : ‖u t‖ ≠ 0 := norm_ne_zero_iff.2 h0
  have hinv : ContinuousAt (fun s => ‖u s‖⁻¹) t :=
    (continuous_norm.comp hu).continuousAt.inv₀ hn
  have hb : ContinuousAt (fun s => bOf (u s)) t := hinv.smul hu.continuousAt
  have hi1 : ContinuousAt (fun s => ⟪bOf (u s), u1 s⟫) t := hb.inner hu1.continuousAt
  have hi2 : ContinuousAt (fun s => ⟪bOf (u s), u2 s⟫) t := hb.inner hu2.continuousAt
  have hP1 : ContinuousAt (fun s => proj (bOf (u s)) (u1 s)) t :=
    hu1.continuousAt.sub (hi1.smul hb)
  have hP2 : ContinuousAt (fun s => proj (bOf (u s)) (u2 s)) t :=
    hu2.continuousAt.sub (hi2.smul hb)
  have hbd : ContinuousAt (fun s => bdOf (u s) (u1 s)) t := hinv.smul hP1
  have hw : ContinuousAt (fun s => wOf (u s) (u1 s) (u2 s)) t :=
    hinv.smul (hP2.sub ((continuousAt_const.mul hi1).smul hbd))
  have ha : ContinuousAt (fun s => aOf ε (u s) (u1 s)) t :=
    (continuous_norm.comp hu).continuousAt.add (continuousAt_const.mul (hbd.norm.pow 2))
  exact ((ha.pow 2).add ((continuousAt_const.mul hw.norm).pow 2)).sqrt

theorem tauF_continuousOn (hC : Standing C D) (hP : Feasible C D P) :
    ContinuousOn (P.tauF C) (Icc 0 C.tf) := fun _ ht =>
  (continuousAt_tauOf (continuous_u hP) (continuous_y3 hP) hP.cy4
    (u_pos hC hP ht).2).continuousWithinAt

theorem tf_nonneg (hC : Standing C D) : 0 ≤ C.tf := by
  rw [Consts.tf]; have := hC.h_pos; positivity

theorem clamp_mem (hC : Standing C D) (t : ℝ) : C.clamp t ∈ Icc 0 C.tf :=
  ⟨le_max_left _ _, max_le (tf_nonneg hC) (min_le_right _ _)⟩

theorem clamp_of_mem {t : ℝ} (ht : t ∈ Icc 0 C.tf) : C.clamp t = t := by
  rw [Consts.clamp, min_eq_left ht.2, max_eq_right ht.1]

theorem continuous_clamp : Continuous C.clamp :=
  continuous_const.max (continuous_id.min continuous_const)

theorem continuous_tauE (hC : Standing C D) (hP : Feasible C D P) : Continuous (P.tauE C) :=
  (tauF_continuousOn hC hP).comp_continuous continuous_clamp (clamp_mem hC)

theorem tauE_eq {t : ℝ} (ht : t ∈ Icc 0 C.tf) : P.tauE C t = P.tauF C t := by
  rw [Plan.tauE, clamp_of_mem ht]

theorem tauF_nonneg (t : ℝ) : 0 ≤ P.tauF C t := Real.sqrt_nonneg _

theorem tauE_nonneg (t : ℝ) : 0 ≤ P.tauE C t := Real.sqrt_nonneg _

theorem massF_pos (hC : Standing C D) (t : ℝ) : 0 < P.massF C D t :=
  mul_pos hC.m0_pos (Real.exp_pos _)

theorem massF_zero : P.massF C D 0 = D.m0 := by
  simp [Plan.massF]

/-- `ṁ = -α m τ` (with the continuous extension of `τ`). -/
theorem hasDerivAt_massF (hC : Standing C D) (hP : Feasible C D P) (t : ℝ) :
    HasDerivAt (P.massF C D) (-(C.α * (P.massF C D t * P.tauE C t))) t := by
  have hI := ((continuous_tauE hC hP).integral_hasStrictDerivAt 0 t).hasDerivAt
  have h := ((hI.const_mul C.α).neg.exp).const_mul D.m0
  refine h.congr_deriv ?_
  simp only [Pi.neg_apply, Plan.massF]; ring

theorem continuous_massF (hC : Standing C D) (hP : Feasible C D P) :
    Continuous (P.massF C D) :=
  continuous_iff_continuousAt.2 fun t => (hasDerivAt_massF hC hP t).continuousAt

end LcvxObstruction.Soundness
