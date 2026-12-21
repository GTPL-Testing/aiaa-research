import LcvxObstruction.TVCReduction.Chain

set_option linter.style.longLine false
set_option linter.unusedVariables false

/-!
# TVC-1 reduction, link R0: regularity of admissible controls (discharges `TVCRegular`)

`TVCAdmissible` defines `ḃ` only through the integral equation `ḃ(t) = ∫₀ᵗ G` with
`G = -(1/ε) Π_b u - ‖ḃ‖² b`. A priori `G` need not be integrable (then Lean's integral is `0`).
We prove that it always is, for any control map whose values satisfy `‖u‖ ≤ a₂` — not even this is
needed: only `u ∈ L¹`.

* `sq_primitive`: `(∫₀^τ φ)² = 2 ∫₀^τ (∫₀^s φ) φ(s) ds` (product rule for absolutely continuous functions).
* `energy_bound` (**math/06 Lemma 2.2, integral form**): if `G` is integrable on `[0, t]`, then
  `‖ḃ(τ)‖ ≤ (2/ε) ∫₀^T ‖u‖` on `[0, t]`. (From `‖ḃ‖² = 2∫⟪ḃ, G⟫ = -(2/ε)∫⟪ḃ, u⟫`, using
  `⟪ḃ, b⟫ = 0`.)
* `integrableOn_Gacc` / `tvcRegular` (**R0**): `G` is integrable on `[0, tf]` for every admissible
  control; hence `TVCRegular` holds and is no longer a hypothesis.
-/

open MeasureTheory Set Real Filter
open scoped RealInnerProductSpace Topology

namespace LcvxObstruction.TVC

open LcvxObstruction

/-- `(∫₀^τ φ)² = 2 ∫₀^τ (∫₀^s φ) φ(s)`. -/
theorem sq_primitive {φ : ℝ → ℝ} {τ : ℝ} (hτ : 0 ≤ τ) (hφ : IntegrableOn φ (Icc 0 τ)) :
    (∫ s in Icc 0 τ, φ s) ^ 2 = 2 * ∫ s in Icc 0 τ, (∫ v in Icc 0 s, φ v) * φ s := by
  have hφi : IntervalIntegrable φ volume 0 τ :=
    (intervalIntegrable_iff_integrableOn_Icc_of_le hτ).2 hφ
  set Φ : ℝ → ℝ := fun x => ∫ v in (0:ℝ)..x, φ v with hΦ
  have hvac : AbsolutelyContinuousOnInterval Φ 0 τ :=
    hφi.absolutelyContinuousOnInterval_intervalIntegral (by simp [hτ])
  have hibp := hvac.integral_mul_deriv_eq_deriv_mul hvac
  have hder : ∀ᵐ x, x ∈ uIoc (0 : ℝ) τ → deriv Φ x = φ x := by
    filter_upwards [hφi.ae_hasDerivAt_integral] with x hx hxI
    exact (hx (uIoc_subset_uIcc hxI) 0 (by simp [hτ])).deriv
  have e1 : ∫ x in (0:ℝ)..τ, Φ x * deriv Φ x = ∫ x in (0:ℝ)..τ, Φ x * φ x := by
    apply intervalIntegral.integral_congr_ae
    filter_upwards [hder] with x hx hxI
    rw [hx hxI]
  have e2 : ∫ x in (0:ℝ)..τ, deriv Φ x * Φ x = ∫ x in (0:ℝ)..τ, Φ x * φ x := by
    apply intervalIntegral.integral_congr_ae
    filter_upwards [hder] with x hx hxI
    rw [hx hxI, mul_comm]
  rw [e1, e2] at hibp
  have hΦ0 : Φ 0 = 0 := by simp [hΦ]
  rw [hΦ0, mul_zero, sub_zero] at hibp
  rw [primitive_Icc_eq hτ, primitive_Icc_eq hτ]
  have e3 : ∫ x in (0:ℝ)..τ, (∫ v in Icc 0 x, φ v) * φ x = ∫ x in (0:ℝ)..τ, Φ x * φ x := by
    apply intervalIntegral.integral_congr
    intro x hx
    rw [uIcc_of_le hτ] at hx
    simp only [hΦ]; rw [primitive_Icc_eq hx.1]
  rw [e3]
  have : Φ τ = ∫ v in (0:ℝ)..τ, φ v := rfl
  rw [← this]; linarith

/-- Orthogonality `⟪ḃ, b⟫ = 0` on `(0, t)` from the integral equations on `[0, t]`. -/
theorem inner_bd_b_gen {b bd : ℝ → E3} {t : ℝ} (hbdc : ContinuousOn bd (Icc 0 t))
    (hbeq : ∀ x ∈ Icc 0 t, b x = ez + ∫ s in Icc 0 x, bd s)
    (hb1 : ∀ x ∈ Icc 0 t, ‖b x‖ = 1) {s : ℝ} (hs : s ∈ Ioo 0 t) : ⟪bd s, b s⟫ = 0 := by
  have hnhds : Icc 0 t ∈ 𝓝 s := Icc_mem_nhds hs.1 hs.2
  have hderI : HasDerivAt (fun x => ∫ v in (0:ℝ)..x, bd v) (bd s) s := by
    apply intervalIntegral.integral_hasDerivAt_right
    · exact (hbdc.mono (Icc_subset_Icc le_rfl hs.2.le)).intervalIntegrable_of_Icc hs.1.le
    · exact (hbdc.mono Ioo_subset_Icc_self).stronglyMeasurableAtFilter isOpen_Ioo s hs
    · exact hbdc.continuousAt hnhds
  have hb : HasDerivAt b (bd s) s := by
    apply (hderI.const_add ez).congr_of_eventuallyEq
    filter_upwards [hnhds] with x hx
    rw [hbeq x hx, primitive_Icc_eq hx.1]
  have hconst : HasDerivAt (fun x => ⟪b x, b x⟫) 0 s := by
    apply (hasDerivAt_const s (1:ℝ)).congr_of_eventuallyEq
    filter_upwards [hnhds] with x hx
    rw [real_inner_self_eq_norm_sq, hb1 x hx]; norm_num
  have := (hb.inner ℝ hb).unique hconst
  rw [real_inner_comm (bd s) (b s)] at this
  linarith

theorem norm_proj_le {B U : E3} (hB : ‖B‖ = 1) : ‖U - ⟪U, B⟫ • B‖ ≤ ‖U‖ := by
  have e : ‖U - ⟪U, B⟫ • B‖ ^ 2 = ‖U‖ ^ 2 - ⟪U, B⟫ ^ 2 := by
    rw [@norm_sub_sq_real, real_inner_smul_right, norm_smul, mul_pow, hB, Real.norm_eq_abs,
      sq_abs]; ring
  have : ‖U - ⟪U, B⟫ • B‖ ^ 2 ≤ ‖U‖ ^ 2 := by rw [e]; nlinarith [sq_nonneg ⟪U, B⟫]
  exact (pow_le_pow_iff_left₀ (norm_nonneg _) (norm_nonneg _) two_ne_zero).1 this

theorem coord_integrableOn {φ : ℝ → E3} {S : Set ℝ} (h : IntegrableOn φ S) (i : Fin 3) :
    IntegrableOn (fun s => φ s i) S := by
  have := Integrable.inner_const (𝕜 := ℝ) h (EuclideanSpace.single i (1:ℝ))
  simp only [inner_single_eq] at this
  exact this

section

variable {ε T : ℝ} {b bd u : ℝ → E3}

/-- **Energy bound** (math/06 Lemma 2.2 in integral form). -/
theorem energy_bound (hε : 0 < ε) (hT : 0 ≤ T) (hu : IntegrableOn u (Icc 0 T))
    (hb1 : ∀ x ∈ Icc 0 T, ‖b x‖ = 1)
    (hbeq : ∀ x ∈ Icc 0 T, b x = ez + ∫ s in Icc 0 x, bd s)
    (hbdeq : ∀ x ∈ Icc 0 T, bd x = ∫ s in Icc 0 x, Gacc ε b bd u s)
    {t : ℝ} (ht : t ∈ Icc 0 T) (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 t)) :
    ∀ τ ∈ Icc 0 t, ‖bd τ‖ ≤ 2 / ε * ∫ s in Icc 0 T, ‖u s‖ := by
  have hsub : Icc 0 t ⊆ Icc 0 T := Icc_subset_Icc le_rfl ht.2
  have hbdc : ContinuousOn bd (Icc 0 t) :=
    (continuousOn_primitive_Icc hG ht.1).congr fun x hx => hbdeq x (hsub hx)
  set K := ∫ s in Icc 0 T, ‖u s‖ with hK
  have hK0 : 0 ≤ K := integral_nonneg fun s => norm_nonneg _
  obtain ⟨τ0, hτ0, hmax⟩ := isCompact_Icc.exists_isMaxOn (nonempty_Icc.2 ht.1) hbdc.norm
  have hmax' : ∀ x ∈ Icc 0 t, ‖bd x‖ ≤ ‖bd τ0‖ := fun x hx => isMaxOn_iff.1 hmax x hx
  set M := ‖bd τ0‖ with hM
  have hM0 : 0 ≤ M := norm_nonneg _
  have key : ∀ τ ∈ Icc 0 t, ‖bd τ‖ ^ 2 ≤ 2 / ε * (M * K) := by
    intro τ hτ
    have hsubτ : Icc 0 τ ⊆ Icc 0 t := Icc_subset_Icc le_rfl hτ.2
    have hGτ := hG.mono_set hsubτ
    have hbdcτ := hbdc.mono hsubτ
    have hprod : ∀ i : Fin 3, IntegrableOn (fun s => bd s i * Gacc ε b bd u s i) (Icc 0 τ) :=
      fun i => IntegrableOn.continuousOn_mul ((PiLp.continuous_apply 2 _ i).comp_continuousOn hbdcτ)
        (coord_integrableOn hGτ i) isCompact_Icc
    have hcoord : ∀ i : Fin 3, bd τ i ^ 2 = 2 * ∫ s in Icc 0 τ, bd s i * Gacc ε b bd u s i := by
      intro i
      have h1 : bd τ i = ∫ s in Icc 0 τ, Gacc ε b bd u s i := by
        rw [hbdeq τ (hsub hτ)]; exact coord_integral hGτ i
      rw [h1, sq_primitive hτ.1 (coord_integrableOn hGτ i)]
      congr 1
      apply setIntegral_congr_fun measurableSet_Icc
      intro s hs
      simp only
      rw [hbdeq s (hsub (hsubτ hs)), coord_integral (hG.mono_set (Icc_subset_Icc le_rfl
        (hs.2.trans hτ.2))) i]
    have hsum : ‖bd τ‖ ^ 2 = 2 * ∫ s in Icc 0 τ, ⟪bd s, Gacc ε b bd u s⟫ := by
      rw [norm_sq_E3, hcoord 0, hcoord 1, hcoord 2]
      have e : (fun s => ⟪bd s, Gacc ε b bd u s⟫) = fun s =>
          bd s 0 * Gacc ε b bd u s 0 + bd s 1 * Gacc ε b bd u s 1 + bd s 2 * Gacc ε b bd u s 2 := by
        funext s; rw [inner_E3]
      have i1 := integral_add (μ := volume.restrict (Icc 0 τ)) (hprod 0) (hprod 1)
      have i2 := integral_add (μ := volume.restrict (Icc 0 τ)) ((hprod 0).add (hprod 1)) (hprod 2)
      simp only [Pi.add_apply] at i2
      rw [e, i2, i1]
      ring
    -- ⟪ḃ, G⟫ ≤ (1/ε) M ‖u‖ a.e. on [0, τ]
    have hpt : ∀ s ∈ Ioo 0 τ, ⟪bd s, Gacc ε b bd u s⟫ ≤ ε⁻¹ * M * ‖u s‖ := by
      intro s hs
      have hst : s ∈ Ioo 0 t := ⟨hs.1, hs.2.trans_le hτ.2⟩
      have horth := inner_bd_b_gen hbdc (fun x hx => hbeq x (hsub hx)) (fun x hx => hb1 x (hsub hx)) hst
      have e : ⟪bd s, Gacc ε b bd u s⟫ = -(ε⁻¹ * ⟪bd s, u s⟫) := by
        simp only [Gacc, inner_sub_right, inner_smul_right, inner_neg_right, real_inner_smul_right,
          horth]
        ring
      rw [e]
      have h1 : -⟪bd s, u s⟫ ≤ ‖bd s‖ * ‖u s‖ := by
        have := abs_real_inner_le_norm (bd s) (u s); rw [abs_le] at this; linarith
      have h2 : ‖bd s‖ * ‖u s‖ ≤ M * ‖u s‖ :=
        mul_le_mul_of_nonneg_right (hmax' s (Ioo_subset_Icc_self hst)) (norm_nonneg _)
      have hεi : 0 ≤ ε⁻¹ := inv_nonneg.2 hε.le
      nlinarith [mul_le_mul_of_nonneg_left (h1.trans h2) hεi]
    have hint1 : IntegrableOn (fun s => ⟪bd s, Gacc ε b bd u s⟫) (Icc 0 τ) := by
      have e : (fun s => ⟪bd s, Gacc ε b bd u s⟫) = fun s =>
          bd s 0 * Gacc ε b bd u s 0 + bd s 1 * Gacc ε b bd u s 1 + bd s 2 * Gacc ε b bd u s 2 := by
        funext s; rw [inner_E3]
      rw [e]; exact ((hprod 0).add (hprod 1)).add (hprod 2)
    have hint2 : IntegrableOn (fun s => ε⁻¹ * M * ‖u s‖) (Icc 0 T) := hu.norm.const_mul _
    have hI : ∫ s in Icc 0 τ, ⟪bd s, Gacc ε b bd u s⟫ ≤ ∫ s in Icc 0 τ, ε⁻¹ * M * ‖u s‖ := by
      apply setIntegral_mono_on_ae hint1 (hint2.mono_set (hsubτ.trans hsub)) measurableSet_Icc
      have : ∀ᵐ s ∂volume, s ≠ 0 ∧ s ≠ τ := by
        filter_upwards [Measure.ae_ne volume 0, Measure.ae_ne volume τ] with s h1 h2
        exact ⟨h1, h2⟩
      filter_upwards [this] with s hne hs
      exact hpt s ⟨lt_of_le_of_ne hs.1 (Ne.symm hne.1), lt_of_le_of_ne hs.2 hne.2⟩
    have hI2 : ∫ s in Icc 0 τ, ε⁻¹ * M * ‖u s‖ ≤ ∫ s in Icc 0 T, ε⁻¹ * M * ‖u s‖ :=
      setIntegral_mono_set hint2 (ae_of_all _ fun s => by positivity)
        (ae_of_all _ (hsubτ.trans hsub))
    have hI3 : ∫ s in Icc 0 T, ε⁻¹ * M * ‖u s‖ = ε⁻¹ * M * K := integral_const_mul _ _
    rw [hsum]
    have : 2 / ε * (M * K) = 2 * (ε⁻¹ * M * K) := by rw [div_eq_mul_inv]; ring
    rw [this]
    linarith
  intro τ hτ
  have hτM := hmax' τ hτ
  have hMM := key τ0 hτ0
  have hB0 : 0 ≤ 2 / ε * K := by positivity
  rcases eq_or_lt_of_le hM0 with h | h
  · rw [← h] at hτM; linarith
  · have : M ≤ 2 / ε * K := by
      have e : 2 / ε * (M * K) = M * (2 / ε * K) := by ring
      rw [← hM, e, sq] at hMM
      exact le_of_mul_le_mul_left hMM h
    linarith

/-- **Regularity (link R0).** Under the integral equations of `TVCAdmissible`, `G` is integrable. -/
theorem integrableOn_Gacc (hε : 0 < ε) (hT : 0 ≤ T) (hu : IntegrableOn u (Icc 0 T))
    (hb1 : ∀ x ∈ Icc 0 T, ‖b x‖ = 1)
    (hbeq : ∀ x ∈ Icc 0 T, b x = ez + ∫ s in Icc 0 x, bd s)
    (hbdeq : ∀ x ∈ Icc 0 T, bd x = ∫ s in Icc 0 x, Gacc ε b bd u s) :
    IntegrableOn (Gacc ε b bd u) (Icc 0 T) := by
  set A := {t | t ∈ Icc 0 T ∧ IntegrableOn (Gacc ε b bd u) (Icc 0 t)} with hA
  have h0A : (0:ℝ) ∈ A := ⟨⟨le_rfl, hT⟩, by
    rw [Icc_self, integrableOn_singleton_iff]; right; simp⟩
  have hne : A.Nonempty := ⟨0, h0A⟩
  have hbdd : BddAbove A := ⟨T, fun t ht => ht.1.2⟩
  set Ts := sSup A with hTs
  have hTs0 : 0 ≤ Ts := le_csSup hbdd h0A
  have hTsT : Ts ≤ T := csSup_le hne fun t ht => ht.1.2
  have hdown : ∀ t, 0 ≤ t → t < Ts → t ∈ A := by
    intro t ht0 htT
    obtain ⟨t', ht'A, htt'⟩ := exists_lt_of_lt_csSup hne htT
    exact ⟨⟨ht0, htt'.le.trans ht'A.1.2⟩, ht'A.2.mono_set (Icc_subset_Icc le_rfl htt'.le)⟩
  set K := ∫ s in Icc 0 T, ‖u s‖ with hK
  set B := 2 / ε * K with hB
  have hGbound : ∀ x ∈ Icc 0 T, ‖bd x‖ ≤ B →
      ‖Gacc ε b bd u x‖ ≤ ε⁻¹ * ‖u x‖ + B ^ 2 := by
    intro x hx hbx
    simp only [Gacc]
    have h1 : ‖-(ε⁻¹) • (u x - ⟪u x, b x⟫ • b x)‖ ≤ ε⁻¹ * ‖u x‖ := by
      rw [norm_smul, norm_neg, Real.norm_eq_abs, abs_of_pos (inv_pos.2 hε)]
      exact mul_le_mul_of_nonneg_left (norm_proj_le (hb1 x hx)) (inv_nonneg.2 hε.le)
    have h2 : ‖⟪bd x, bd x⟫ • b x‖ ≤ B ^ 2 := by
      rw [norm_smul, hb1 x hx, mul_one, real_inner_self_eq_norm_sq, Real.norm_eq_abs,
        abs_of_nonneg (sq_nonneg _)]
      exact pow_le_pow_left₀ (norm_nonneg _) hbx 2
    exact (norm_sub_le _ _).trans (add_le_add h1 h2)
  -- integrable up to `Ts`
  have hTsA : IntegrableOn (Gacc ε b bd u) (Icc 0 Ts) := by
    rcases eq_or_lt_of_le hTs0 with h | h
    · rw [← h]; exact h0A.2
    · set bs : ℕ → ℝ := fun n => Ts - Ts * (1 / ((n:ℝ) + 1)) with hbs
      have hbs0 : ∀ n, 0 ≤ bs n := fun n => by
        simp only [hbs]
        have : 1 / ((n:ℝ) + 1) ≤ 1 := by rw [div_le_one (by positivity)]; linarith [n.cast_nonneg (α := ℝ)]
        nlinarith
      have hbslt : ∀ n, bs n < Ts := fun n => by
        simp only [hbs]
        have : 0 < 1 / ((n:ℝ) + 1) := by positivity
        nlinarith
      have hbsA : ∀ n, bs n ∈ A := fun n => hdown _ (hbs0 n) (hbslt n)
      have hIoc := integrableOn_Ioc_of_intervalIntegral_norm_bounded (l := atTop)
        (a := fun _ => (0:ℝ)) (b := bs) (I := ε⁻¹ * K + B ^ 2 * T)
        (fun n => (hbsA n).2.mono_set Ioc_subset_Icc_self) tendsto_const_nhds
        (by
          have := (tendsto_one_div_add_atTop_nhds_zero_nat (𝕜 := ℝ)).const_mul Ts
          have h2 := (tendsto_const_nhds (x := Ts)).sub this
          simpa [hbs] using h2)
        (Eventually.of_forall fun n => by
          have hsubn : Ioc 0 (bs n) ⊆ Icc 0 T :=
            Ioc_subset_Icc_self.trans (Icc_subset_Icc le_rfl ((hbslt n).le.trans hTsT))
          have hdom : IntegrableOn (fun x => ε⁻¹ * ‖u x‖ + B ^ 2) (Icc 0 T) :=
            (hu.norm.const_mul _).add (integrableOn_const (by simp [measure_Icc_lt_top.ne]))
          calc ∫ x in Ioc 0 (bs n), ‖Gacc ε b bd u x‖
              ≤ ∫ x in Ioc 0 (bs n), (ε⁻¹ * ‖u x‖ + B ^ 2) := by
                apply setIntegral_mono_on ((hbsA n).2.mono_set Ioc_subset_Icc_self).norm
                  (hdom.mono_set hsubn) measurableSet_Ioc
                intro x hx
                exact hGbound x (hsubn hx) (energy_bound hε hT hu hb1 hbeq hbdeq (hbsA n).1
                  (hbsA n).2 x (Ioc_subset_Icc_self hx))
            _ ≤ ∫ x in Icc 0 T, (ε⁻¹ * ‖u x‖ + B ^ 2) :=
                setIntegral_mono_set hdom (ae_of_all _ fun x => by positivity) (ae_of_all _ hsubn)
            _ = ε⁻¹ * K + B ^ 2 * T := by
                rw [integral_add (hu.norm.const_mul _)
                  (integrableOn_const (by simp [measure_Icc_lt_top.ne])), integral_const_mul]
                simp [Measure.real, hT]
                ring)
      exact (integrableOn_Icc_iff_integrableOn_Ioc).2 hIoc
  -- `Ts = T`
  have hTsEq : Ts = T := by
    by_contra hne'
    have hlt : Ts < T := lt_of_le_of_ne hTsT hne'
    -- beyond `Ts`, `ḃ = 0`
    have hbd0 : ∀ x ∈ Ioc Ts T, bd x = 0 := by
      intro x hx
      have hxA : x ∉ A := fun h => absurd (le_csSup hbdd h) (not_le.2 hx.1)
      have hni : ¬ IntegrableOn (Gacc ε b bd u) (Icc 0 x) := fun h =>
        hxA ⟨⟨hTs0.trans hx.1.le, hx.2⟩, h⟩
      rw [hbdeq x ⟨hTs0.trans hx.1.le, hx.2⟩]
      exact integral_undef hni
    have hunion : Icc 0 Ts ∪ Ioc Ts T = Icc 0 T := Icc_union_Ioc_eq_Icc hTs0 hTsT
    have hbdi : IntegrableOn bd (Icc 0 T) := by
      rw [← hunion]
      refine IntegrableOn.union ?_ ?_
      · exact ((continuousOn_primitive_Icc hTsA hTs0).congr fun x hx =>
          hbdeq x ⟨hx.1, hx.2.trans hTsT⟩).integrableOn_compact isCompact_Icc
      · exact (integrableOn_zero).congr_fun (fun x hx => (hbd0 x hx).symm) measurableSet_Ioc
    have hbc : ContinuousOn b (Icc 0 T) :=
      ((continuousOn_primitive_Icc hbdi hT).const_add ez).congr fun x hx => hbeq x hx
    have hF : IntegrableOn (fun x => -(ε⁻¹) • (u x - ⟪u x, b x⟫ • b x)) (Icc 0 T) := by
      refine (hu.sub ?_).smul (-(ε⁻¹))
      refine Integrable.mono' hu.norm ?_ ?_
      · exact (hu.aestronglyMeasurable.inner (𝕜 := ℝ) (hbc.aestronglyMeasurable measurableSet_Icc)).smul
          (hbc.aestronglyMeasurable measurableSet_Icc)
      · refine (ae_restrict_iff' measurableSet_Icc).2 (ae_of_all _ fun x hx => ?_)
        rw [norm_smul, hb1 x hx, mul_one, Real.norm_eq_abs]
        exact abs_real_inner_le_norm _ _ |>.trans (by rw [hb1 x hx, mul_one])
    have hTA : T ∈ A := by
      refine ⟨⟨hT, le_rfl⟩, ?_⟩
      rw [← hunion]
      refine IntegrableOn.union hTsA ?_
      refine (hF.mono_set (Ioc_subset_Icc_self.trans (Icc_subset_Icc hTs0 le_rfl))).congr_fun
        (fun x hx => ?_) measurableSet_Ioc
      simp only [Gacc, hbd0 x hx, inner_zero_left, zero_smul, sub_zero]
    exact hne' (le_antisymm hTsT (le_csSup hbdd hTA))
  rw [← hTsEq]; exact hTsA

end

/-- **`TVCRegular` holds** for every relaxed control class: the regularity hypothesis is discharged. -/
theorem tvcRegular {a₁ a₂ δ ε tf : ℝ} (hε : 0 < ε) (htf : 0 ≤ tf) : TVCRegular a₁ a₂ δ ε tf :=
  fun _ _ _ hadm => integrableOn_Gacc hε htf hadm.u_int hadm.b_unit hadm.b_eq hadm.bd_eq

end LcvxObstruction.TVC
