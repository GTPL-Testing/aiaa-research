import LcvxObstruction.TVC.Model

set_option linter.style.longLine false
set_option linter.unusedVariables false

/-!
# TVC-1 reduction, link R1: trajectory identities for the concrete model (math/06 Lemmas 2.1, 2.3)

For an admissible pure-TVC control `(b, ḃ, u)` of `TVC/Model.lean` (`TVCAdmissible`) whose
`∇ḃ`-integrand `G = -(1/ε) Π_b u - ‖ḃ‖² b` (`Gacc`) is integrable on `[0, tf]` (`hG`), we prove:

* `bd_continuousOn`, `b_continuousOn`: `ḃ` and `b` are continuous on `[0, tf]`;
* `inner_bd_b`: `⟪ḃ, b⟫ = 0` on `(0, tf)` (from `‖b‖ = 1`);
* `u_decomp`: `u = f b - ε G` with `f = ⟪u, b⟫ - ε ‖ḃ‖²` (`fdens`) (math/06 Lemma 2.1: `ÿ = f b - g₀ e_z`);
* `ibp_weight`: `∫₀^T (s - c) φ = (T - c) ∫₀^T φ - ∫₀^T ∫₀^t φ` for integrable `φ`;
* `integral_inner_u`, `integral_weight_inner_u`: for every vector `e`,
  `∫ ⟪u, e⟫ = ∫ f ⟪b, e⟫` and `∫ (s - c) ⟪u, e⟫ = ∫ (s - c) f ⟪b, e⟫` (uses `ḃ(tf) = 0`, `b(tf) = e_z`);
* `Wz_eq_f`: `W_z(u) = ∫ (s - s*) f b_z` (math/06 Lemma 2.3, `ℓ = W_z + κ`);
* `lateral_moments_zero`: for zero lateral data (`R_π θ = θ`) and landing,
  `∫ f bᵢ = 0` and `∫ (s - s*) f bᵢ = 0` for `i = 0, 1` (math/06 §2: `v_{0h} = -∫ f h`, `Λ_h = ∫ w f h`);
* `coord_repr`: the tilt coordinate `x = bᵢ` (`i = 0, 1`) satisfies `ẋ(t) = ∫₀ᵗ n`,
  `x(t) = ∫₀ᵗ ẋ` with `n = Gᵢ`, and `x(tf) = ẋ(tf) = 0` (the clamped-function form used in (C)).

Regularity: the hypothesis `hG` (integrability of `G`) is the only thing assumed beyond
`TVCAdmissible`; see `TVC-REDUCTION.md` for why it always holds and what remains to formalize it.
-/

open MeasureTheory Set Real Filter
open scoped RealInnerProductSpace Topology

namespace LcvxObstruction.TVC

open LcvxObstruction

/-- The integrand of `bd_eq`: `G = -(1/ε) (u - ⟪u,b⟫ b) - ‖ḃ‖² b`, so that `ḃ(t) = ∫₀ᵗ G`. -/
noncomputable def Gacc (ε : ℝ) (b bd u : ℝ → E3) (s : ℝ) : E3 :=
  -(ε⁻¹) • (u s - ⟪u s, b s⟫ • b s) - ⟪bd s, bd s⟫ • b s

/-- The axial specific force `f = ⟪u, b⟫ - ε ‖ḃ‖²` (math/06 Lemma 2.1). -/
noncomputable def fdens (ε : ℝ) (b bd u : ℝ → E3) (s : ℝ) : ℝ :=
  ⟪u s, b s⟫ - ε * ⟪bd s, bd s⟫

theorem coord_integral {φ : ℝ → E3} {S : Set ℝ} (hφ : IntegrableOn φ S) (i : Fin 3) :
    (∫ s in S, φ s) i = ∫ s in S, φ s i := by
  have := integral_inner (𝕜 := ℝ) hφ (EuclideanSpace.single i (1:ℝ))
  simpa [EuclideanSpace.inner_single_left] using this.symm

theorem inner_integral_Icc {φ : ℝ → E3} {S : Set ℝ} (hφ : IntegrableOn φ S) (e : E3) :
    ⟪∫ s in S, φ s, e⟫ = ∫ s in S, ⟪φ s, e⟫ := by
  rw [real_inner_comm, ← integral_inner hφ e]
  exact integral_congr_ae (ae_of_all _ fun s => real_inner_comm _ _)

theorem primitive_Icc_eq {V : Type*} [NormedAddCommGroup V] [NormedSpace ℝ V] {φ : ℝ → V} {t : ℝ}
    (ht : 0 ≤ t) : ∫ s in Icc 0 t, φ s = ∫ s in (0 : ℝ)..t, φ s := by
  rw [integral_Icc_eq_integral_Ioc, intervalIntegral.integral_of_le ht]

theorem continuousOn_primitive_Icc {V : Type*} [NormedAddCommGroup V] [NormedSpace ℝ V]
    {φ : ℝ → V} {T : ℝ} (hφ : IntegrableOn φ (Icc 0 T)) (hT : 0 ≤ T) :
    ContinuousOn (fun t => ∫ s in Icc 0 t, φ s) (Icc 0 T) := by
  have := intervalIntegral.continuousOn_primitive_interval (μ := volume) (a := 0) (b := T)
    (f := φ) (by rwa [uIcc_of_le hT])
  rw [uIcc_of_le hT] at this
  exact this.congr fun t ht => primitive_Icc_eq ht.1

section Admissible

variable {C : E3 → Set E3} {ε tf : ℝ} {b bd u : ℝ → E3}

theorem bd_continuousOn (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) :
    ContinuousOn bd (Icc 0 tf) :=
  (continuousOn_primitive_Icc hG htf).congr fun t ht => hadm.bd_eq t ht

theorem bd_integrableOn (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) :
    IntegrableOn bd (Icc 0 tf) :=
  (bd_continuousOn hadm hG htf).integrableOn_compact isCompact_Icc

theorem b_continuousOn (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) :
    ContinuousOn b (Icc 0 tf) := by
  have h := (continuousOn_primitive_Icc (bd_integrableOn hadm hG htf) htf).const_add ez
  exact h.congr fun t ht => hadm.b_eq t ht

/-- `u = f b - ε G` (pure algebra; math/06 Lemma 2.1). -/
theorem u_decomp (hε : ε ≠ 0) (s : ℝ) :
    u s = fdens ε b bd u s • b s - ε • Gacc ε b bd u s := by
  simp only [fdens, Gacc]
  have key : ε • (-(ε⁻¹) • (u s - ⟪u s, b s⟫ • b s)) = -(u s - ⟪u s, b s⟫ • b s) := by
    rw [neg_smul, smul_neg, smul_inv_smul₀ hε]
  rw [smul_sub, key]; module

/-- `⟪ḃ, b⟫ = 0` on the open interval, from `‖b‖ = 1` and `b' = ḃ`. -/
theorem inner_bd_b (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) {t : ℝ} (ht : t ∈ Ioo 0 tf) :
    ⟪bd t, b t⟫ = 0 := by
  have hbdc := bd_continuousOn hadm hG htf
  have hnhds : Icc 0 tf ∈ 𝓝 t := Icc_mem_nhds ht.1 ht.2
  -- derivative of b at t
  have hderI : HasDerivAt (fun x => ∫ s in (0:ℝ)..x, bd s) (bd t) t := by
    apply intervalIntegral.integral_hasDerivAt_right
    · exact (hbdc.mono (Icc_subset_Icc le_rfl ht.2.le)).intervalIntegrable_of_Icc ht.1.le
    · exact (hbdc.mono Ioo_subset_Icc_self).stronglyMeasurableAtFilter isOpen_Ioo t ht
    · exact hbdc.continuousAt hnhds
  have hb : HasDerivAt b (bd t) t := by
    have h2 := hderI.const_add ez
    apply h2.congr_of_eventuallyEq
    filter_upwards [hnhds] with x hx
    rw [hadm.b_eq x hx, primitive_Icc_eq hx.1]
  have hinn := hb.inner ℝ hb
  have hconst : HasDerivAt (fun x => ⟪b x, b x⟫) 0 t := by
    apply (hasDerivAt_const t (1:ℝ)).congr_of_eventuallyEq
    filter_upwards [hnhds] with x hx
    rw [real_inner_self_eq_norm_sq, hadm.b_unit x hx]; norm_num
  have := hinn.unique hconst
  rw [real_inner_comm (bd t) (b t)] at this
  linarith

/-- Integration by parts against the weight `s - c`. -/
theorem ibp_weight {φ : ℝ → ℝ} {T c : ℝ} (hT : 0 ≤ T) (hφ : IntegrableOn φ (Icc 0 T)) :
    ∫ s in Icc 0 T, (s - c) * φ s =
      (T - c) * (∫ s in Icc 0 T, φ s) - ∫ t in Icc 0 T, ∫ s in Icc 0 t, φ s := by
  have hφi : IntervalIntegrable φ volume 0 T :=
    (intervalIntegrable_iff_integrableOn_Icc_of_le hT).2 hφ
  set Φ : ℝ → ℝ := fun x => ∫ v in (0:ℝ)..x, φ v with hΦ
  have hvac : AbsolutelyContinuousOnInterval Φ 0 T :=
    hφi.absolutelyContinuousOnInterval_intervalIntegral (by simp [hT])
  have hgac : AbsolutelyContinuousOnInterval (fun t : ℝ => t - c) 0 T :=
    ContDiffOn.absolutelyContinuousOnInterval (by fun_prop)
  have hibp := hvac.integral_mul_deriv_eq_deriv_mul hgac
  have hdg : ∀ x, deriv (fun t : ℝ => t - c) x = 1 := fun x => by simp
  simp only [hdg, mul_one] at hibp
  have hder : ∀ᵐ x, x ∈ uIoc (0 : ℝ) T → deriv Φ x = φ x := by
    filter_upwards [hφi.ae_hasDerivAt_integral] with x hx hxI
    exact (hx (uIoc_subset_uIcc hxI) 0 (by simp [hT])).deriv
  have e1 : ∫ x in (0:ℝ)..T, deriv Φ x * (x - c) = ∫ x in (0:ℝ)..T, (x - c) * φ x := by
    apply intervalIntegral.integral_congr_ae
    filter_upwards [hder] with x hx hxI
    rw [hx hxI, mul_comm]
  rw [e1] at hibp
  have hΦ0 : Φ 0 = 0 := by simp [hΦ]
  rw [hΦ0, zero_mul, sub_zero] at hibp
  -- convert to Icc integrals
  rw [primitive_Icc_eq hT, primitive_Icc_eq hT]
  have e2 : ∫ t in Icc 0 T, ∫ s in Icc 0 t, φ s = ∫ t in (0:ℝ)..T, Φ t := by
    rw [primitive_Icc_eq hT]
    apply intervalIntegral.integral_congr
    intro t ht
    rw [uIcc_of_le hT] at ht
    exact primitive_Icc_eq ht.1
  rw [e2]
  have : Φ T = ∫ s in (0:ℝ)..T, φ s := rfl
  rw [this] at hibp
  linarith

/-- `∫₀^tf ⟪G, e⟫ = ⟪ḃ(tf), e⟫`. -/
theorem integral_inner_G (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (e : E3) :
    ∫ s in Icc 0 tf, ⟪Gacc ε b bd u s, e⟫ = ⟪bd tf, e⟫ := by
  rw [hadm.bd_eq tf ⟨htf, le_rfl⟩, ← inner_integral_Icc hG]
  rfl

theorem integral_inner_bd (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (e : E3) :
    ∫ s in Icc 0 tf, ⟪bd s, e⟫ = ⟪b tf - ez, e⟫ := by
  rw [hadm.b_eq tf ⟨htf, le_rfl⟩, add_sub_cancel_left,
    inner_integral_Icc (bd_integrableOn hadm hG htf)]

/-- `∫₀^tf (s - c) ⟪G, e⟫ = (tf - c) ⟪ḃ(tf), e⟫ - ⟪b(tf) - e_z, e⟫`. -/
theorem integral_weight_inner_G (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (c : ℝ) (e : E3) :
    ∫ s in Icc 0 tf, (s - c) * ⟪Gacc ε b bd u s, e⟫ = (tf - c) * ⟪bd tf, e⟫ - ⟪b tf - ez, e⟫ := by
  have hφ : IntegrableOn (fun s => ⟪Gacc ε b bd u s, e⟫) (Icc 0 tf) := hG.inner_const e
  rw [ibp_weight (c := c) htf hφ, ← integral_inner_bd hadm hG htf e,
    integral_inner_G hadm hG htf e]
  congr 1
  apply setIntegral_congr_fun measurableSet_Icc
  intro t ht
  simp only
  rw [hadm.bd_eq t ht]
  show _ = ⟪∫ s in Icc 0 t, Gacc ε b bd u s, e⟫
  rw [inner_integral_Icc (hG.mono_set (Icc_subset_Icc le_rfl ht.2))]

theorem integrable_f_inner (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (hε : ε ≠ 0) (e : E3) :
    IntegrableOn (fun s => fdens ε b bd u s * ⟪b s, e⟫) (Icc 0 tf) := by
  have h : ∀ s, fdens ε b bd u s * ⟪b s, e⟫ = ⟪u s, e⟫ + ε * ⟪Gacc ε b bd u s, e⟫ := fun s => by
    have := congrArg (fun x => ⟪x, e⟫) (u_decomp (b := b) (bd := bd) (u := u) hε s)
    simp only [inner_sub_left, real_inner_smul_left] at this
    linarith
  simp_rw [h]
  exact (hadm.u_int.inner_const e).add ((hG.inner_const e).const_mul ε)

/-- `∫ ⟪u, e⟫ = ∫ f ⟪b, e⟫` for a landing-upright-at-rest control. -/
theorem integral_inner_u (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (hε : ε ≠ 0) (e : E3) :
    ∫ s in Icc 0 tf, ⟪u s, e⟫ = ∫ s in Icc 0 tf, fdens ε b bd u s * ⟪b s, e⟫ := by
  have h : ∀ s, ⟪u s, e⟫ = fdens ε b bd u s * ⟪b s, e⟫ - ε * ⟪Gacc ε b bd u s, e⟫ := fun s => by
    have := congrArg (fun x => ⟪x, e⟫) (u_decomp (b := b) (bd := bd) (u := u) hε s)
    simpa only [inner_sub_left, real_inner_smul_left] using this
  simp_rw [h]
  rw [integral_sub (integrable_f_inner hadm hG hε e) ((hG.inner_const e).const_mul ε),
    integral_const_mul, integral_inner_G hadm hG htf, hadm.bd_final, inner_zero_left, mul_zero,
    sub_zero]

/-- `∫ (s - c) ⟪u, e⟫ = ∫ (s - c) f ⟪b, e⟫` for a landing-upright-at-rest control. -/
theorem integral_weight_inner_u (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (hε : ε ≠ 0) (c : ℝ) (e : E3) :
    ∫ s in Icc 0 tf, (s - c) * ⟪u s, e⟫ =
      ∫ s in Icc 0 tf, (s - c) * (fdens ε b bd u s * ⟪b s, e⟫) := by
  have h : ∀ s, (s - c) * ⟪u s, e⟫ = (s - c) * (fdens ε b bd u s * ⟪b s, e⟫) -
      ε * ((s - c) * ⟪Gacc ε b bd u s, e⟫) := fun s => by
    have := congrArg (fun x => ⟪x, e⟫) (u_decomp (b := b) (bd := bd) (u := u) hε s)
    simp only [inner_sub_left, real_inner_smul_left] at this
    rw [this]; ring
  simp_rw [h]
  have hi1 : IntegrableOn (fun s => (s - c) * (fdens ε b bd u s * ⟪b s, e⟫)) (Icc 0 tf) :=
    (integrable_f_inner hadm hG hε e).continuousOn_mul (by fun_prop) isCompact_Icc
  have hi2 : IntegrableOn (fun s => (s - c) * ⟪Gacc ε b bd u s, e⟫) (Icc 0 tf) :=
    IntegrableOn.continuousOn_mul (by fun_prop) (hG.inner_const e) isCompact_Icc
  rw [integral_sub hi1 (hi2.const_mul ε), integral_const_mul,
    integral_weight_inner_G hadm hG htf, hadm.bd_final, hadm.b_final]
  simp

theorem inner_ez_eq (x : E3) : ⟪x, ez⟫ = x 2 := by
  simp [ez, EuclideanSpace.inner_single_right]

/-- **`W_z(u) = ∫ (s - s*) f b_z`** (math/06 Lemma 2.3 with the CoP identity). -/
theorem Wz_eq_f (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (hε : ε ≠ 0) (sS : ℝ) :
    Wz tf sS u = ∫ s in Icc 0 tf, (s - sS) * (fdens ε b bd u s * b s 2) := by
  rw [Wz, integral_weight_inner_u hadm hG htf hε sS ez]
  simp only [inner_ez_eq]

theorem inner_single_eq (x : E3) (i : Fin 3) : ⟪x, EuclideanSpace.single i (1:ℝ)⟫ = x i := by
  simp [EuclideanSpace.inner_single_right]

/-- **Zero lateral data ⇒ vanishing lateral moments of `f h`** (math/06 §2, §4.4):
`∫ f bᵢ = 0` and `∫ (s - s*) f bᵢ = 0` for `i ≠ 2`. -/
theorem lateral_moments_zero {g₀ sS : ℝ} {θ : E3 × E3} (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (hε : ε ≠ 0)
    (hr : position (-(g₀ • ez)) θ.1 θ.2 (fun _ => 1) u tf = 0)
    (hv : velocity (-(g₀ • ez)) θ.2 (fun _ => 1) u tf = 0) (hfix : rotPiE2 θ = θ)
    (i : Fin 3) (hi : i ≠ 2) :
    ∫ s in Icc 0 tf, fdens ε b bd u s * b s i = 0 ∧
      ∫ s in Icc 0 tf, (s - sS) * (fdens ε b bd u s * b s i) = 0 := by
  have hfx := (rotPiE2_fixed_iff θ).1 hfix
  set e : E3 := EuclideanSpace.single i (1:ℝ) with he
  have hez : ⟪ez, e⟫ = 0 := by
    simp [he, ez, EuclideanSpace.inner_single_right, hi]
  have hθ1 : ⟪θ.1, e⟫ = 0 := by
    rw [hfx.1, real_inner_smul_left, hez, mul_zero]
  have hθ2 : ⟪θ.2, e⟫ = 0 := by
    rw [hfx.2, real_inner_smul_left, hez, mul_zero]
  have hu1 : IntegrableOn (fun s => (fun _ => (1:ℝ)) s • u s) (Icc 0 tf) := by
    simpa using hadm.u_int
  constructor
  · have hv' := congrArg (fun x => ⟪x, e⟫) hv
    simp only [velocity, one_smul, inner_add_left, real_inner_smul_left, inner_neg_left,
      hez, hθ2, inner_zero_left, mul_zero, neg_zero, zero_add] at hv'
    rw [inner_integral_Icc hadm.u_int, integral_inner_u hadm hG htf hε] at hv'
    simpa [he, inner_single_eq] using hv'
  · have hΛ := lambda_identity (sS := sS) hu1 hr hv
    have h' := congrArg (fun x => ⟪x, e⟫) hΛ
    simp only [one_smul, inner_add_left, real_inner_smul_left, inner_neg_left, hez, hθ1, hθ2,
      mul_zero, add_zero, neg_zero] at h'
    have hI : IntegrableOn (fun s => (s - sS) • u s) (Icc 0 tf) :=
      hadm.u_int.continuousOn_smul (by fun_prop) isCompact_Icc
    rw [inner_integral_Icc hI] at h'
    simp only [real_inner_smul_left] at h'
    rw [integral_weight_inner_u hadm hG htf hε sS e] at h'
    simpa [he, inner_single_eq] using h'.symm

/-- **The tilt coordinate as a clamped double primitive** (input of the continuous certificate
(C)): for `i ≠ 2`, `x = bᵢ`, `ẋ = ḃᵢ`, `n = Gᵢ` satisfy `ẋ(t) = ∫₀ᵗ n`, `x(t) = ∫₀ᵗ ẋ` on `[0, tf]`
and `x(tf) = ẋ(tf) = 0`. -/
theorem coord_repr (hadm : TVCAdmissible C ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) (i : Fin 3) (hi : i ≠ 2) :
    (∀ t ∈ Icc 0 tf, bd t i = ∫ s in Icc 0 t, Gacc ε b bd u s i) ∧
      (∀ t ∈ Icc 0 tf, b t i = ∫ s in Icc 0 t, bd s i) ∧ b tf i = 0 ∧ bd tf i = 0 := by
  have hezi : ez i = 0 := by simp [ez, hi]
  refine ⟨fun t ht => ?_, fun t ht => ?_, ?_, ?_⟩
  · rw [hadm.bd_eq t ht]
    exact coord_integral (hG.mono_set (Icc_subset_Icc le_rfl ht.2)) i
  · rw [hadm.b_eq t ht, PiLp.add_apply, hezi, zero_add]
    exact coord_integral ((bd_integrableOn hadm hG htf).mono_set (Icc_subset_Icc le_rfl ht.2)) i
  · rw [hadm.b_final, hezi]
  · rw [hadm.bd_final]; rfl

end Admissible

end LcvxObstruction.TVC
