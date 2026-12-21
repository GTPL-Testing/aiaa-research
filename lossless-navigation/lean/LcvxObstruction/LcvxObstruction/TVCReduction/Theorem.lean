import LcvxObstruction.TVCReduction.Bound

set_option linter.style.longLine false

/-!
# TVC-1 for the concrete model from a continuous certificate

* `J0_eq`: `J₀ = -k₁ s*²/2 + a₂ (tf - s*)²/2` (math/06 §3 baseline).
* `zero_lateral_bound`: the bound in the form used by `tvc1_skeleton`
  (`ℓ(θ) - κ ≤ max U 0` on `F^rel ∩ Fix(R_π)`, `κ = J₀ + g₀ tf (s* - tf/2)`).
* `tvc1_model_contCert`, `tvc1_model_contCert_ctrl`: Theorem TVC-1 for the concrete pure-TVC landing
  sets of `TVC/Model.lean`, with the unformalized `TVC1Reduction` replaced by the continuous
  certificate `TVCContCert` plus the named hypotheses `TVCRegular`, `TVCLocalized`.
-/

open MeasureTheory Set Real
open scoped RealInnerProductSpace

namespace LcvxObstruction.TVC

open LcvxObstruction

theorem J0_eq {k1 a2 tf sS : ℝ} (h0 : 0 ≤ sS) (h1 : sS ≤ tf) :
    J0 k1 a2 tf sS = -(k1 * sS ^ 2 / 2) + a2 * (tf - sS) ^ 2 / 2 := by
  have htf : 0 ≤ tf := h0.trans h1
  rw [J0, primitive_Icc_eq htf]
  have hB : IntegrableOn (fun s => (s - sS) * fref k1 a2 sS s) (Icc 0 tf) :=
    ((BM.of_continuousOn (tf := tf) (f := fun s => s - sS) (by fun_prop)).mul
      ((BM.ite sS (BM.const k1) (BM.const a2)).congr fun s _ => rfl)).integrableOn
  have hi1 : IntervalIntegrable (fun s => (s - sS) * fref k1 a2 sS s) volume 0 sS :=
    (intervalIntegrable_iff_integrableOn_Icc_of_le h0).2 (hB.mono_set (Icc_subset_Icc le_rfl h1))
  have hi2 : IntervalIntegrable (fun s => (s - sS) * fref k1 a2 sS s) volume sS tf :=
    (intervalIntegrable_iff_integrableOn_Icc_of_le h1).2 (hB.mono_set (Icc_subset_Icc h0 le_rfl))
  rw [← intervalIntegral.integral_add_adjacent_intervals hi1 hi2]
  have e1 : ∫ s in (0:ℝ)..sS, (s - sS) * fref k1 a2 sS s = ∫ s in (0:ℝ)..sS, (s - sS) * k1 := by
    apply intervalIntegral.integral_congr_ae
    refine ae_of_all _ fun s hs => ?_
    rw [uIoc_of_le h0] at hs
    simp [fref, hs.2]
  have e2 : ∫ s in sS..tf, (s - sS) * fref k1 a2 sS s = ∫ s in sS..tf, (s - sS) * a2 := by
    apply intervalIntegral.integral_congr_ae
    refine ae_of_all _ fun s hs => ?_
    rw [uIoc_of_le h1] at hs
    simp [fref, not_le.2 hs.1]
  rw [e1, e2, intervalIntegral.integral_mul_const, intervalIntegral.integral_mul_const,
    intervalIntegral.integral_comp_sub_right (fun x => x) sS,
    intervalIntegral.integral_comp_sub_right (fun x => x) sS]
  simp [integral_id]
  ring

/-- The competitor bound in the form of `tvc1_skeleton`. -/
theorem zero_lateral_bound {a₁ a₂ δ ε tf g₀ sS : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS)
    (hε : 0 < ε) (ha2 : 0 < a₂) (ha1 : 0 ≤ a₁) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2) (htf : 0 ≤ tf)
    (hreg : TVCRegular a₁ a₂ δ ε tf) (hloc : TVCLocalized g₀ CC) :
    ∀ θ ∈ tvcLandingSet (relaxedSet a₁ a₂ δ) ε tf g₀ univ, rotPiE2 θ = θ →
      ellE sS θ - (J0 (a₁ * cos δ) a₂ tf sS + g₀ * tf * (sS - tf / 2)) ≤ max CC.U 0 := by
  intro θ hθ hfix
  obtain ⟨b, bd, u, hadm, hr, hv, -⟩ := hθ
  rw [ellE_eq_Wz hadm hr hv]
  have := gain_le_of_contCert CC hε ha2 ha1 hδ0 hδ htf hreg hloc hadm hr hv hfix
  linarith

/-- **Theorem TVC-1 for the concrete pure-TVC landing sets, from a continuous certificate.**
Constant mass, roll held, unlimited gimbal rate (the class of `TVC/Model.lean`). Hypotheses: the
continuous certificate `CC` (its fields `coeff_*`, `cont`, `scalar` are the numerical content), the
regularity `TVCRegular`, the localization `TVCLocalized` (math/06 Lemma 4.0), and a witness
`θ_w ∈ F^X` of gain `G_w > max U 0`. Conclusion: the rotation midpoint is not relaxed-feasible,
`F^X` is not convex, and no uniform convex relaxation is lossless. -/
theorem tvc1_model_contCert {a₁ a₂ δ ε tf g₀ sS : ℝ} {X : Set (E3 × E3)}
    (ha1 : 0 ≤ a₁) (ha2 : 0 < a₂) (hε : 0 < ε) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2) (htf : 0 ≤ tf)
    (hXrot : ∀ x ∈ X, (rotPiE x.1, rotPiE x.2) ∈ X)
    (CC : TVCContCert a₁ a₂ δ ε tf sS) (hreg : TVCRegular a₁ a₂ δ ε tf)
    (hloc : TVCLocalized g₀ CC)
    {θw : E3 × E3} (hw : θw ∈ tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) {Gw : ℝ}
    (hGw : Gw ≤ ellE sS θw - (J0 (a₁ * cos δ) a₂ tf sS + g₀ * tf * (sS - tf / 2)))
    (hmargin : max CC.U 0 < Gw) :
    mid θw (rotPiE2 θw) ∉ tvcLandingSet (relaxedSet a₁ a₂ δ) ε tf g₀ univ ∧
      ¬ Convex ℝ (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) ∧
      ∀ (Y : Type*) [AddCommGroup Y] [Module ℝ Y] (R : UniformConvexRelaxation (E3 × E3) Y),
        ¬ R.IsLossless (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) ∧
          ∀ Jc, ¬ R.IsLosslessFor Jc (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) :=
  tvc1_skeleton (F := tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ univ)
    (tvcLandingSet_mono_X (subset_univ X))
    (tvcLandingSet_mono_C fun _ hb => ordinarySet_subset_relaxedSet hb hδ ha1)
    rotPiE2 (fun θ hθ => tvcLandingSet_rot (fun _ _ h => ordinarySet_rot h) hXrot hθ)
    rotPiE2_invol (ellE sS) _ (ellE_rot sS) hw hGw hmargin
    (zero_lateral_bound CC hε ha2 ha1 hδ0 hδ htf hreg hloc)

/-- **Theorem TVC-1, witness given as an ordinary control** with `W_z(u_w) - J₀ ≥ G_w > max U 0`. -/
theorem tvc1_model_contCert_ctrl {a₁ a₂ δ ε tf g₀ sS : ℝ} {X : Set (E3 × E3)}
    (ha1 : 0 ≤ a₁) (ha2 : 0 < a₂) (hε : 0 < ε) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2) (htf : 0 ≤ tf)
    (hXrot : ∀ x ∈ X, (rotPiE x.1, rotPiE x.2) ∈ X)
    (CC : TVCContCert a₁ a₂ δ ε tf sS) (hreg : TVCRegular a₁ a₂ δ ε tf)
    (hloc : TVCLocalized g₀ CC)
    {θw : E3 × E3} {bw bdw uw : ℝ → E3}
    (hwadm : TVCAdmissible (ordinarySet a₁ a₂ δ) ε tf bw bdw uw)
    (hwr : position (-(g₀ • ez)) θw.1 θw.2 (fun _ => 1) uw tf = 0)
    (hwv : velocity (-(g₀ • ez)) θw.2 (fun _ => 1) uw tf = 0)
    (hwX : ∀ t ∈ Icc 0 tf, (position (-(g₀ • ez)) θw.1 θw.2 (fun _ => 1) uw t,
      velocity (-(g₀ • ez)) θw.2 (fun _ => 1) uw t) ∈ X)
    {Gw : ℝ} (hGw : Gw ≤ Wz tf sS uw - J0 (a₁ * cos δ) a₂ tf sS) (hmargin : max CC.U 0 < Gw) :
    ¬ Convex ℝ (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) ∧
      ∀ (Y : Type*) [AddCommGroup Y] [Module ℝ Y] (R : UniformConvexRelaxation (E3 × E3) Y),
        ¬ R.IsLossless (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) := by
  have hw : θw ∈ tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X := ⟨bw, bdw, uw, hwadm, hwr, hwv, hwX⟩
  have hGw' : Gw ≤ ellE sS θw - (J0 (a₁ * cos δ) a₂ tf sS + g₀ * tf * (sS - tf / 2)) := by
    rw [ellE_eq_Wz hwadm hwr hwv]; linarith
  obtain ⟨-, hnc, hR⟩ := tvc1_model_contCert ha1 ha2 hε hδ0 hδ htf hXrot CC hreg hloc hw hGw' hmargin
  exact ⟨hnc, fun Y _ _ R => (hR Y R).1⟩

end LcvxObstruction.TVC
