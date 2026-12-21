import LcvxObstruction.TVCReduction.Theorem
import LcvxObstruction.TVCReduction.Regularity

set_option linter.style.longLine false

/-!
# TVC-1 for the concrete model: final statements (regularity discharged)

With `tvcRegular` (link R0) the regularity hypothesis is gone. What remains as hypotheses is exactly:
the continuous certificate `TVCContCert` (numerical content: `coeff_*`, `cont` = (C), `scalar`),
the localization `TVCLocalized` (math/06 Lemma 4.0), and the witness.
-/

open MeasureTheory Set Real
open scoped RealInnerProductSpace

namespace LcvxObstruction.TVC

open LcvxObstruction

/-- **Competitor bound, concrete model.** Every relaxed admissible control landing upright at rest
from zero lateral data has `W_z(u) - J₀ ≤ max U 0`, `J₀ = -a₁ cos δ s*²/2 + a₂ (tf - s*)²/2`.
Hypotheses: the continuous certificate `CC` and localization only. -/
theorem tvc_gain_le {a₁ a₂ δ ε tf g₀ sS : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS)
    (hε : 0 < ε) (ha2 : 0 < a₂) (ha1 : 0 ≤ a₁) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2)
    (hs0 : 0 ≤ sS) (hs1 : sS ≤ tf) (hloc : TVCLocalized g₀ CC)
    {θ : E3 × E3} {b bd u : ℝ → E3} (hadm : TVCAdmissible (relaxedSet a₁ a₂ δ) ε tf b bd u)
    (hr : position (-(g₀ • ez)) θ.1 θ.2 (fun _ => 1) u tf = 0)
    (hv : velocity (-(g₀ • ez)) θ.2 (fun _ => 1) u tf = 0) (hfix : rotPiE2 θ = θ) :
    Wz tf sS u - (-(a₁ * cos δ * sS ^ 2 / 2) + a₂ * (tf - sS) ^ 2 / 2) ≤ max CC.U 0 := by
  have htf : 0 ≤ tf := hs0.trans hs1
  rw [← J0_eq hs0 hs1]
  exact gain_le_of_contCert CC hε ha2 ha1 hδ0 hδ htf (tvcRegular hε htf) hloc hadm hr hv hfix

/-- **Theorem TVC-1 (concrete model, continuous certificate).** -/
theorem tvc1_concrete {a₁ a₂ δ ε tf g₀ sS : ℝ} {X : Set (E3 × E3)}
    (ha1 : 0 ≤ a₁) (ha2 : 0 < a₂) (hε : 0 < ε) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2) (htf : 0 ≤ tf)
    (hXrot : ∀ x ∈ X, (rotPiE x.1, rotPiE x.2) ∈ X)
    (CC : TVCContCert a₁ a₂ δ ε tf sS) (hloc : TVCLocalized g₀ CC)
    {θw : E3 × E3} (hw : θw ∈ tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) {Gw : ℝ}
    (hGw : Gw ≤ ellE sS θw - (J0 (a₁ * cos δ) a₂ tf sS + g₀ * tf * (sS - tf / 2)))
    (hmargin : max CC.U 0 < Gw) :
    mid θw (rotPiE2 θw) ∉ tvcLandingSet (relaxedSet a₁ a₂ δ) ε tf g₀ univ ∧
      ¬ Convex ℝ (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) ∧
      ∀ (Y : Type*) [AddCommGroup Y] [Module ℝ Y] (R : UniformConvexRelaxation (E3 × E3) Y),
        ¬ R.IsLossless (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) ∧
          ∀ Jc, ¬ R.IsLosslessFor Jc (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) :=
  tvc1_model_contCert ha1 ha2 hε hδ0 hδ htf hXrot CC (tvcRegular hε htf) hloc hw hGw hmargin

/-- **Theorem TVC-1 (concrete model), witness as an ordinary control.** -/
theorem tvc1_concrete_ctrl {a₁ a₂ δ ε tf g₀ sS : ℝ} {X : Set (E3 × E3)}
    (ha1 : 0 ≤ a₁) (ha2 : 0 < a₂) (hε : 0 < ε) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2) (htf : 0 ≤ tf)
    (hXrot : ∀ x ∈ X, (rotPiE x.1, rotPiE x.2) ∈ X)
    (CC : TVCContCert a₁ a₂ δ ε tf sS) (hloc : TVCLocalized g₀ CC)
    {θw : E3 × E3} {bw bdw uw : ℝ → E3}
    (hwadm : TVCAdmissible (ordinarySet a₁ a₂ δ) ε tf bw bdw uw)
    (hwr : position (-(g₀ • ez)) θw.1 θw.2 (fun _ => 1) uw tf = 0)
    (hwv : velocity (-(g₀ • ez)) θw.2 (fun _ => 1) uw tf = 0)
    (hwX : ∀ t ∈ Icc 0 tf, (position (-(g₀ • ez)) θw.1 θw.2 (fun _ => 1) uw t,
      velocity (-(g₀ • ez)) θw.2 (fun _ => 1) uw t) ∈ X)
    {Gw : ℝ} (hGw : Gw ≤ Wz tf sS uw - J0 (a₁ * cos δ) a₂ tf sS) (hmargin : max CC.U 0 < Gw) :
    ¬ Convex ℝ (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) ∧
      ∀ (Y : Type*) [AddCommGroup Y] [Module ℝ Y] (R : UniformConvexRelaxation (E3 × E3) Y),
        ¬ R.IsLossless (tvcLandingSet (ordinarySet a₁ a₂ δ) ε tf g₀ X) :=
  tvc1_model_contCert_ctrl ha1 ha2 hε hδ0 hδ htf hXrot CC (tvcRegular hε htf) hloc hwadm hwr hwv
    hwX hGw hmargin

end LcvxObstruction.TVC
