import LcvxObstruction.TVCReduction.Chain

set_option linter.style.longLine false
set_option linter.unusedVariables false

/-!
# TVC-1 reduction, links R4–R5: integration, (C), moments, bathtub ⇒ `gain ≤ U`

* `moment_pt` (math/06 §4.4): `|f₀ - f| |h| ≤ m0dens + s̄ D` with `0 ≤ D ≤ D_max`.
* `gain_le_of_contCert` (**main result**): for the concrete model, every relaxed competitor landing
  upright at rest from zero lateral data satisfies `W_z(u) - J₀ ≤ max U 0`, given a continuous
  certificate `TVCContCert`, `TVCRegular` and `TVCLocalized`.
* `tvc1_model_contCert`: Theorem TVC-1 for the concrete landing sets of `TVC/Model.lean`.
-/

open MeasureTheory Set Real Filter
open scoped RealInnerProductSpace

namespace LcvxObstruction.TVC

open LcvxObstruction

section

variable {a₁ a₂ δ ε tf sS : ℝ}

/-- Pointwise moment and deficit bounds (math/06 §4.4, §4.7). -/
theorem moment_pt (CC : TVCContCert a₁ a₂ δ ε tf sS) (hε : 0 < ε) (ha2 : 0 < a₂)
    (hδ0 : 0 ≤ δ) (hδ : δ < π / 2)
    {b bd u : ℝ → E3} (hadm : TVCAdmissible (relaxedSet a₁ a₂ δ) ε tf b bd u)
    {s : ℝ} (hs : s ∈ Icc 0 tf) (hcb : CC.cbar s ≤ b s 2) (hV : ⟪bd s, bd s⟫ ≤ CC.Vbar s) :
    |fref (a₁ * cos δ) a₂ sS s - fdens ε b bd u s| * √(b s 0 ^ 2 + b s 1 ^ 2) ≤
        CC.m0dens s + CC.sbar s * Dthr (a₁ * cos δ) a₂ ε sS b bd u s ∧
      0 ≤ Dthr (a₁ * cos δ) a₂ ε sS b bd u s ∧
      Dthr (a₁ * cos δ) a₂ ε sS b bd u s ≤ a₂ - a₁ * cos δ + ε * CC.Vbar s := by
  have hB := hadm.b_unit s hs
  obtain ⟨hp, hpQ, hqT⟩ := relaxed_point hB hδ0 hδ (hadm.ctrl s hs)
  obtain ⟨hc0, -, -, hsb0, hsb⟩ := CC.coeff_all s hs
  have hunit : b s 0 ^ 2 + b s 1 ^ 2 + b s 2 ^ 2 = 1 := by rw [← norm_sq_E3, hB]; norm_num
  have hpa : ⟪u s, b s⟫ ≤ a₂ :=
    (abs_le_of_sq_le_sq' (by nlinarith [sq_nonneg ‖u s - ⟪u s, b s⟫ • b s‖]) ha2.le).2
  have hv0 : 0 ≤ ⟪bd s, bd s⟫ := real_inner_self_nonneg
  have hev : 0 ≤ ε * ⟪bd s, bd s⟫ := mul_nonneg hε.le hv0
  have hevV : ε * ⟪bd s, bd s⟫ ≤ ε * CC.Vbar s := mul_le_mul_of_nonneg_left hV hε.le
  have hsq : √(b s 0 ^ 2 + b s 1 ^ 2) ≤ CC.sbar s := by
    have hc2 : CC.cbar s ^ 2 ≤ b s 2 ^ 2 := pow_le_pow_left₀ hc0.le hcb 2
    rw [show CC.sbar s = √(CC.sbar s ^ 2) from (Real.sqrt_sq hsb0).symm]
    exact Real.sqrt_le_sqrt (by linarith)
  have hsq0 : 0 ≤ √(b s 0 ^ 2 + b s 1 ^ 2) := Real.sqrt_nonneg _
  simp only [fref, Dthr, TVCContCert.m0dens, fdens]
  split_ifs with hE
  · refine ⟨?_, by linarith, by linarith⟩
    have h1 : |a₁ * cos δ - (⟪u s, b s⟫ - ε * ⟪bd s, bd s⟫)| ≤
        (⟪u s, b s⟫ - a₁ * cos δ) + ε * CC.Vbar s := by
      rw [abs_le]; constructor <;> linarith
    have h2 := mul_le_mul h1 hsq hsq0 (by linarith)
    linarith
  · refine ⟨?_, abs_nonneg _, ?_⟩
    · have := mul_le_mul_of_nonneg_left hsq (abs_nonneg (a₂ - (⟪u s, b s⟫ - ε * ⟪bd s, bd s⟫)))
      linarith
    · rw [abs_of_nonneg (by linarith)]; linarith

/-- **Main result (links R1–R5).** For the concrete pure-TVC model (constant mass, roll held,
unlimited gimbal rate), given a continuous certificate `CC`, regularity and localization, every
relaxed admissible control that lands upright at rest from boundary data with zero lateral
components has `W_z(u) - J₀ ≤ max U 0`. -/
theorem gain_le_of_contCert {g₀ : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS)
    (hε : 0 < ε) (ha2 : 0 < a₂) (ha1 : 0 ≤ a₁) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2) (htf : 0 ≤ tf)
    (hreg : TVCRegular a₁ a₂ δ ε tf) (hloc : TVCLocalized g₀ CC)
    {θ : E3 × E3} {b bd u : ℝ → E3} (hadm : TVCAdmissible (relaxedSet a₁ a₂ δ) ε tf b bd u)
    (hr : position (-(g₀ • ez)) θ.1 θ.2 (fun _ => 1) u tf = 0)
    (hv : velocity (-(g₀ • ez)) θ.2 (fun _ => 1) u tf = 0) (hfix : rotPiE2 θ = θ) :
    Wz tf sS u - J0 (a₁ * cos δ) a₂ tf sS ≤ max CC.U 0 := by
  by_cases hgain : J0 (a₁ * cos δ) a₂ tf sS ≤ Wz tf sS u
  swap
  · linarith [le_max_right CC.U 0]
  obtain ⟨hpt, hPen⟩ := hloc θ b bd u hadm hr hv hfix hgain
  have hG := hreg b bd u hadm
  have hεne : ε ≠ 0 := hε.ne'
  set k1 := a₁ * cos δ with hk1
  -- bounded-measurable building blocks
  have hbc := b_continuousOn hadm hG htf
  have hbdc := bd_continuousOn hadm hG htf
  have Bx : ∀ i : Fin 3, BM tf (fun s => b s i) := fun i =>
    BM.of_continuousOn ((PiLp.continuous_apply 2 _ i).comp_continuousOn hbc)
  have Bd : ∀ i : Fin 3, BM tf (fun s => bd s i) := fun i =>
    BM.of_continuousOn ((PiLp.continuous_apply 2 _ i).comp_continuousOn hbdc)
  have Bu : ∀ i : Fin 3, BM tf (fun s => u s i) := fun i =>
    ⟨(PiLp.continuous_apply 2 _ i).comp_aestronglyMeasurable hadm.u_int.aestronglyMeasurable,
      a₂, fun s hs => (abs_coord_le _ _).trans (hadm.ctrl s hs).2.1⟩
  have Bp : BM tf (fun s => ⟪u s, b s⟫) :=
    ((((Bu 0).mul (Bx 0)).add ((Bu 1).mul (Bx 1))).add ((Bu 2).mul (Bx 2))).congr
      fun s _ => (inner_E3 _ _).symm
  have Bvv : BM tf (fun s => ⟪bd s, bd s⟫) :=
    ((((Bd 0).mul (Bd 0)).add ((Bd 1).mul (Bd 1))).add ((Bd 2).mul (Bd 2))).congr
      fun s _ => (inner_E3 _ _).symm
  have BG : ∀ i : Fin 3, BM tf (fun s => Gacc ε b bd u s i) := fun i =>
    (((BM.const (-(ε⁻¹))).mul ((Bu i).sub (Bp.mul (Bx i)))).sub (Bvv.mul (Bx i))).congr
      fun s _ => (Gacc_coord s i).symm
  have Bf : BM tf (fdens ε b bd u) := (Bp.sub ((BM.const ε).mul Bvv)).congr fun s _ => rfl
  obtain ⟨mα, mβ, mlam, mmu, mNb, mc, mV, msb, mωL⟩ := CC.meas
  have Bα : BM tf CC.α := BM.of_measurable mα fun s hs => (CC.bdd s hs).1
  have Bβ : BM tf CC.β := BM.of_measurable mβ fun s hs => (CC.bdd s hs).2.1
  have Blam : BM tf CC.lam := BM.of_measurable mlam fun s hs => (CC.bdd s hs).2.2.1
  have Bmu : BM tf CC.mu := BM.of_measurable mmu fun s hs => (CC.bdd s hs).2.2.2.1
  have BNb : BM tf CC.Nb2 := BM.of_measurable mNb fun s hs => (CC.bdd s hs).2.2.2.2.1
  have Bc : BM tf CC.cbar := BM.of_measurable mc fun s hs => (CC.bdd s hs).2.2.2.2.2.1
  have BV : BM tf CC.Vbar := BM.of_measurable mV fun s hs => (CC.bdd s hs).2.2.2.2.2.2.1
  have Bsb : BM tf CC.sbar := BM.of_measurable msb fun s hs => (CC.bdd s hs).2.2.2.2.2.2.2.1
  have BωL : BM tf CC.ωL := BM.of_measurable mωL fun s hs => (CC.bdd s hs).2.2.2.2.2.2.2.2
  have Bw : BM tf (fun s => s - sS) := BM.of_continuousOn (by fun_prop)
  have Bwa : BM tf (fun s => |s - sS|) := Bw.abs
  have Bfref : BM tf (fref k1 a₂ sS) := (BM.ite sS (BM.const k1) (BM.const a₂)).congr fun s _ => rfl
  have Bω : BM tf CC.omegaD :=
    (BM.ite sS ((BM.const CC.ξ).mul Bc) ((BM.const CC.ζ).mul BωL)).congr fun s _ => rfl
  have BD : BM tf (Dthr k1 a₂ ε sS b bd u) :=
    (BM.ite sS (Bp.sub (BM.const k1)) ((BM.const a₂).sub Bf).abs).congr fun s _ => rfl
  have Bm0 : BM tf CC.m0dens :=
    (BM.ite sS ((Bsb.mul (BM.const ε)).mul BV) (BM.const 0)).congr fun s _ => rfl
  have Bpen : BM tf (fun s => |s - sS| * CC.omegaD s * Dthr k1 a₂ ε sS b bd u s) :=
    (Bwa.mul Bω).mul BD
  have Bsq : BM tf (fun s => √(b s 0 ^ 2 + b s 1 ^ 2)) :=
    BM.of_continuousOn ((((PiLp.continuous_apply 2 _ 0).comp_continuousOn hbc).pow 2).add
      (((PiLp.continuous_apply 2 _ 1).comp_continuousOn hbc).pow 2)).sqrt
  have BT : ∀ i : Fin 3, BM tf (fun s => CC.α s * b s i ^ 2 + CC.β s * bd s i ^ 2 -
      (CC.lam s + CC.mu s) * Gacc ε b bd u s i ^ 2) := fun i =>
    ((Bα.mul (Bx i).pow2).add (Bβ.mul (Bd i).pow2)).sub ((Blam.add Bmu).mul (BG i).pow2)
  have BV0 : BM tf (fun s => CC.lam s * (1 + CC.κ) * CC.Nb2 s) :=
    (Blam.mul (BM.const _)).mul BNb
  -- Step 1: integrate the pointwise inequality
  have Bg : BM tf (gdens k1 a₂ ε sS b bd u) :=
    ((Bw.mul (Bf.mul (Bx 2))).sub (Bw.mul Bfref)).congr fun s _ => rfl
  have BR : BM tf (Rdens CC b bd u) :=
    ((((BT 0).add (BT 1)).add BV0).sub Bpen).congr fun s _ => rfl
  have hae : ∀ᵐ s ∂(volume.restrict (Icc 0 tf)), gdens k1 a₂ ε sS b bd u s ≤ Rdens CC b bd u s := by
    rw [← Measure.restrict_congr_set Ioo_ae_eq_Icc]
    exact ae_restrict_of_forall_mem measurableSet_Ioo fun s hs =>
      density_le CC hε ha2 ha1 hδ0 hδ hadm hG htf hs (hpt s (Ioo_subset_Icc_self hs)).1
        (hpt s (Ioo_subset_Icc_self hs)).2
  have step1 := integral_mono_ae Bg.integrableOn BR.integrableOn hae
  -- Step 2: ∫ g = W_z - J₀
  have hWz := Wz_eq_f hadm hG htf hεne sS
  have step2 : ∫ s in Icc 0 tf, gdens k1 a₂ ε sS b bd u s = Wz tf sS u - J0 k1 a₂ tf sS := by
    simp only [gdens]
    rw [integral_sub (Bw.mul (Bf.mul (Bx 2))).integrableOn (Bw.mul Bfref).integrableOn, hWz, J0]
  -- Step 3: split ∫ R
  have step3 : ∫ s in Icc 0 tf, Rdens CC b bd u s =
      (∫ s in Icc 0 tf, (CC.α s * b s 0 ^ 2 + CC.β s * bd s 0 ^ 2 -
        (CC.lam s + CC.mu s) * Gacc ε b bd u s 0 ^ 2)) +
      (∫ s in Icc 0 tf, (CC.α s * b s 1 ^ 2 + CC.β s * bd s 1 ^ 2 -
        (CC.lam s + CC.mu s) * Gacc ε b bd u s 1 ^ 2)) +
      (∫ s in Icc 0 tf, CC.lam s * (1 + CC.κ) * CC.Nb2 s) - Pen CC b bd u := by
    simp only [Rdens, Pen]
    rw [integral_sub (((BT 0).add (BT 1)).add BV0).integrableOn Bpen.integrableOn,
      integral_add ((BT 0).add (BT 1)).integrableOn BV0.integrableOn,
      integral_add (BT 0).integrableOn (BT 1).integrableOn]
  -- Step 4: the continuous certificate (C) for each tilt component
  have hC : ∀ i : Fin 3, i ≠ 2 →
      (∫ s in Icc 0 tf, (CC.α s * b s i ^ 2 + CC.β s * bd s i ^ 2 -
        (CC.lam s + CC.mu s) * Gacc ε b bd u s i ^ 2)) ≤
      CC.ρ0 * (∫ s in Icc 0 tf, fref k1 a₂ sS s * b s i) ^ 2 +
        CC.ρw * (∫ s in Icc 0 tf, (s - sS) * fref k1 a₂ sS s * b s i) ^ 2 := by
    intro i hi
    obtain ⟨h1, h2, h3, h4⟩ := coord_repr hadm hG htf i hi
    exact CC.cont (fun s => b s i) (fun s => bd s i) (fun s => Gacc ε b bd u s i)
      (BG i).integrableOn (BG i).pow2.integrableOn h1 h2 h3 h4
  -- Step 5: moments
  have hm0 : ∀ i : Fin 3, i ≠ 2 → ∫ s in Icc 0 tf, fref k1 a₂ sS s * b s i =
      ∫ s in Icc 0 tf, (fref k1 a₂ sS s - fdens ε b bd u s) * b s i := by
    intro i hi
    have hz := (lateral_moments_zero (sS := sS) hadm hG htf hεne hr hv hfix i hi).1
    have e : (fun s => (fref k1 a₂ sS s - fdens ε b bd u s) * b s i) =
        fun s => fref k1 a₂ sS s * b s i - fdens ε b bd u s * b s i := by funext s; ring
    rw [e, integral_sub (Bfref.mul (Bx i)).integrableOn (Bf.mul (Bx i)).integrableOn, hz, sub_zero]
  have hmw : ∀ i : Fin 3, i ≠ 2 → ∫ s in Icc 0 tf, (s - sS) * fref k1 a₂ sS s * b s i =
      ∫ s in Icc 0 tf, ((s - sS) * (fref k1 a₂ sS s - fdens ε b bd u s)) * b s i := by
    intro i hi
    have hz := (lateral_moments_zero (sS := sS) hadm hG htf hεne hr hv hfix i hi).2
    have e : (fun s => ((s - sS) * (fref k1 a₂ sS s - fdens ε b bd u s)) * b s i) =
        fun s => (s - sS) * fref k1 a₂ sS s * b s i - (s - sS) * (fdens ε b bd u s * b s i) := by
      funext s; ring
    rw [e, integral_sub ((Bw.mul Bfref).mul (Bx i)).integrableOn
      (Bw.mul (Bf.mul (Bx i))).integrableOn, hz, sub_zero]
  have hφ : BM tf (fun s => fref k1 a₂ sS s - fdens ε b bd u s) := Bfref.sub Bf
  have hφw : BM tf (fun s => (s - sS) * (fref k1 a₂ sS s - fdens ε b bd u s)) := Bw.mul hφ
  have hK := sq_add_sq_integral_le (hφ.mul (Bx 0)).integrableOn (hφ.mul (Bx 1)).integrableOn
    (hφ.abs.mul Bsq).integrableOn
  have hKw := sq_add_sq_integral_le (hφw.mul (Bx 0)).integrableOn (hφw.mul (Bx 1)).integrableOn
    (hφw.abs.mul Bsq).integrableOn
  -- penalty is nonnegative
  have hpen0 : ∀ s ∈ Icc 0 tf, 0 ≤ |s - sS| * CC.omegaD s * Dthr k1 a₂ ε sS b bd u s := by
    intro s hs
    obtain ⟨hc0, -, hωL0, -, -⟩ := CC.coeff_all s hs
    have hω : 0 ≤ CC.omegaD s := by
      simp only [TVCContCert.omegaD]; split_ifs
      · exact mul_nonneg CC.hξ hc0.le
      · exact mul_nonneg CC.hζ0 hωL0
    have hD := (moment_pt CC hε ha2 hδ0 hδ hadm hs (hpt s hs).1 (hpt s hs).2).2.1
    exact mul_nonneg (mul_nonneg (abs_nonneg _) hω) hD
  have hPen0 : 0 ≤ Pen CC b bd u := setIntegral_nonneg measurableSet_Icc hpen0
  obtain ⟨θ', hscal⟩ := CC.scalar (Pen CC b bd u) hPen0 hPen
  -- bathtub: K ≤ A₀(θ') + θ' Pen
  have BA : BM tf (fun s => max (CC.sbar s - θ' * (CC.omegaD s * |s - sS|)) 0 *
      (a₂ - a₁ * cos δ + ε * CC.Vbar s)) :=
    (Bsb.sub ((BM.const θ').mul (Bω.mul Bwa))).max0.mul
      (((BM.const a₂).sub (BM.const _)).add ((BM.const ε).mul BV))
  have hKb : ∫ s in Icc 0 tf, |fref k1 a₂ sS s - fdens ε b bd u s| * √(b s 0 ^ 2 + b s 1 ^ 2) ≤
      (∫ s in Icc 0 tf, CC.m0dens s) +
        (∫ s in Icc 0 tf, max (CC.sbar s - θ' * (CC.omegaD s * |s - sS|)) 0 *
          (a₂ - a₁ * cos δ + ε * CC.Vbar s)) + θ' * Pen CC b bd u := by
    rw [Pen, ← integral_const_mul, ← integral_add Bm0.integrableOn BA.integrableOn,
      ← integral_add (Bm0.add BA).integrableOn ((BM.const θ').mul Bpen).integrableOn]
    refine setIntegral_mono_on (hφ.abs.mul Bsq).integrableOn
      ((Bm0.add BA).add ((BM.const θ').mul Bpen)).integrableOn measurableSet_Icc fun s hs => ?_
    obtain ⟨h1, hD0, hDm⟩ := moment_pt CC hε ha2 hδ0 hδ hadm hs (hpt s hs).1 (hpt s hs).2
    have h2 := bathtub_pointwise (σ := CC.sbar s) (ω := CC.omegaD s * |s - sS|) (θ := θ') hD0 hDm
    have e : θ' * (CC.omegaD s * |s - sS|) * Dthr k1 a₂ ε sS b bd u s =
        θ' * (|s - sS| * CC.omegaD s * Dthr k1 a₂ ε sS b bd u s) := by ring
    linarith
  have hKwb : ∫ s in Icc 0 tf, |(s - sS) * (fref k1 a₂ sS s - fdens ε b bd u s)| *
      √(b s 0 ^ 2 + b s 1 ^ 2) ≤
      (∫ s in Icc 0 tf, |s - sS| * CC.m0dens s) + CC.cw * Pen CC b bd u := by
    rw [Pen, ← integral_const_mul, ← integral_add (Bwa.mul Bm0).integrableOn
      ((BM.const CC.cw).mul Bpen).integrableOn]
    refine setIntegral_mono_on (hφw.abs.mul Bsq).integrableOn
      ((Bwa.mul Bm0).add ((BM.const CC.cw).mul Bpen)).integrableOn measurableSet_Icc
      fun s hs => ?_
    obtain ⟨h1, hD0, hDm⟩ := moment_pt CC hε ha2 hδ0 hδ hadm hs (hpt s hs).1 (hpt s hs).2
    have hsbω : CC.sbar s ≤ CC.cw * CC.omegaD s := by
      simp only [TVCContCert.omegaD]; split_ifs with hE
      · exact (CC.coeff_early s hs hE).2.2.2.2
      · exact (CC.coeff_late s hs (not_le.1 hE)).2.2.2.2.2.2.2
    have hwD : 0 ≤ |s - sS| * Dthr k1 a₂ ε sS b bd u s := mul_nonneg (abs_nonneg _) hD0
    have h3 := mul_le_mul_of_nonneg_left h1 (abs_nonneg (s - sS))
    have h4 := mul_le_mul_of_nonneg_right hsbω hwD
    rw [abs_mul]
    have e1 : |s - sS| * |fref k1 a₂ sS s - fdens ε b bd u s| * √(b s 0 ^ 2 + b s 1 ^ 2) =
        |s - sS| * (|fref k1 a₂ sS s - fdens ε b bd u s| * √(b s 0 ^ 2 + b s 1 ^ 2)) := by ring
    have e2 : |s - sS| * (CC.m0dens s + CC.sbar s * Dthr k1 a₂ ε sS b bd u s) =
        |s - sS| * CC.m0dens s + CC.sbar s * (|s - sS| * Dthr k1 a₂ ε sS b bd u s) := by ring
    have e3 : CC.cw * CC.omegaD s * (|s - sS| * Dthr k1 a₂ ε sS b bd u s) =
        CC.cw * (|s - sS| * CC.omegaD s * Dthr k1 a₂ ε sS b bd u s) := by ring
    linarith
  -- squares
  have hK0 : 0 ≤ ∫ s in Icc 0 tf, |fref k1 a₂ sS s - fdens ε b bd u s| * √(b s 0 ^ 2 + b s 1 ^ 2) :=
    integral_nonneg fun s => by positivity
  have hKw0 : 0 ≤ ∫ s in Icc 0 tf, |(s - sS) * (fref k1 a₂ sS s - fdens ε b bd u s)| *
      √(b s 0 ^ 2 + b s 1 ^ 2) := integral_nonneg fun s => by positivity
  have hsq1 := pow_le_pow_left₀ hK0 hKb 2
  have hsq2 := pow_le_pow_left₀ hKw0 hKwb 2
  have hC0 := hC 0 (by decide)
  have hC1 := hC 1 (by decide)
  rw [hm0 0 (by decide), hmw 0 (by decide)] at hC0
  rw [hm0 1 (by decide), hmw 1 (by decide)] at hC1
  have r1 := mul_le_mul_of_nonneg_left (hK.trans hsq1) CC.hρ0
  have r2 := mul_le_mul_of_nonneg_left (hKw.trans hsq2) CC.hρw
  have hU : (∫ s in Icc 0 tf, CC.lam s * (1 + CC.κ) * CC.Nb2 s) +
      CC.ρ0 * ((∫ s in Icc 0 tf, CC.m0dens s) +
          (∫ s in Icc 0 tf, max (CC.sbar s - θ' * (CC.omegaD s * |s - sS|)) 0 *
            (a₂ - a₁ * cos δ + ε * CC.Vbar s)) + θ' * Pen CC b bd u) ^ 2 +
      CC.ρw * ((∫ s in Icc 0 tf, |s - sS| * CC.m0dens s) + CC.cw * Pen CC b bd u) ^ 2
      - Pen CC b bd u ≤ CC.U := hscal
  have := le_max_left CC.U 0
  rw [← step2]
  rw [step3] at step1
  nlinarith [step1, hC0, hC1, r1, r2, hU]

end

end LcvxObstruction.TVC
