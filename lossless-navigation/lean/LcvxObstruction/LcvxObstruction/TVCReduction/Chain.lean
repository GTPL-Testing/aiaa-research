import LcvxObstruction.TVCReduction.PointwiseCert
import LcvxObstruction.TVCReduction.Trajectory
import LcvxObstruction.TVCReduction.Integrals

set_option linter.style.longLine false
set_option linter.unusedVariables false

/-!
# TVC-1 reduction, links R3–R5: from a continuous certificate to `gain ≤ U` for the concrete model

This file assembles math/06 §4.1–4.5 and §4.7 for the **concrete** pure-TVC model of
`TVC/Model.lean` (constant mass, roll held, unlimited gimbal rate, relaxed controls `relaxedSet`):

* `TVCContCert`: a **continuous-level certificate** (Def. 4.5 in continuous form): coefficient
  functions `α, β, λ, μ, N̄²` of the scalar quadratic form, the a-priori/localized bounds
  `c̄ = cos φ̄`, `V̄ = v̄²`, `s̄ ≥ sin φ̄`, the late penalty weight `ω_L` and splitting parameter `ϑ`,
  the scalars `κ, ξ, ζ, ρ₀, ρ_w, c_w, Pen_max, U`, and three numerical facts as fields:
  - `coeff_*`: the pointwise coefficient inequalities (math/06 §4.2–4.3 coefficient formulas and
    absorption (i)),
  - `cont`: the continuous certificate inequality **(C)** for every clamped `x = I²n`,
  - `scalar`: `V_λ + ρ₀ (A₀(θ) + θ P)² + ρ_w (A_w + c_w P)² - P ≤ U` on `[0, Pen_max]` (§4.7).
* `TVCRegular` (hypothesis): the `∇ḃ` integrand `G` of every admissible relaxed control is integrable.
* `TVCLocalized` (hypothesis, math/06 Lemma 4.0): zero-lateral relaxed competitors with gain `≥ 0`
  satisfy `b_z ≥ c̄`, `‖ḃ‖² ≤ V̄` on `[0, tf]` and `Pen ≤ Pen_max`.
* `density_le` (**R3**, proved): the pointwise inequality "gain density ≤ certificate density".
* `gain_le_of_contCert` (**R4 + R5**, proved): every zero-lateral relaxed competitor has
  `W_z(u) - J₀ ≤ max U 0`.
* `tvc1_model_contCert`: Theorem TVC-1 for the concrete sets from a witness with gain `> max U 0`.
-/

open MeasureTheory Set Real Filter
open scoped RealInnerProductSpace

namespace LcvxObstruction.TVC

open LcvxObstruction

/-! ### Coordinates in `E3` -/

theorem inner_E3 (x y : E3) : ⟪x, y⟫ = x 0 * y 0 + x 1 * y 1 + x 2 * y 2 := by
  simp [PiLp.inner_apply, Fin.sum_univ_three]; ring

theorem norm_sq_E3 (x : E3) : ‖x‖ ^ 2 = x 0 ^ 2 + x 1 ^ 2 + x 2 ^ 2 := by
  simp [EuclideanSpace.norm_sq_eq, Fin.sum_univ_three]

theorem abs_coord_le (x : E3) (i : Fin 3) : |x i| ≤ ‖x‖ := by
  simpa using PiLp.norm_apply_le x i

/-! ### Reference force, baseline, certificate -/

/-- Reference force `f₀ = a₁ cos δ` on `E = [0, s*]`, `a₂` on `L` (math/06 §3, §4.4). -/
noncomputable def fref (k1 a2 sS : ℝ) (s : ℝ) : ℝ := if s ≤ sS then k1 else a2

/-- Baseline `J₀ = ∫ (s - s*) f₀` (`= -k₁ s*²/2 + a₂ (tf - s*)²/2`, math/06 §3). -/
noncomputable def J0 (k1 a2 tf sS : ℝ) : ℝ := ∫ s in Icc 0 tf, (s - sS) * fref k1 a2 sS s

/-- **Continuous-level TVC-1 certificate** (math/06 Def. 4.5 + §4.7, continuous form). -/
structure TVCContCert (a₁ a₂ δ ε tf sS : ℝ) where
  α : ℝ → ℝ
  β : ℝ → ℝ
  lam : ℝ → ℝ
  mu : ℝ → ℝ
  Nb2 : ℝ → ℝ
  cbar : ℝ → ℝ
  Vbar : ℝ → ℝ
  sbar : ℝ → ℝ
  ωL : ℝ → ℝ
  ϑ : ℝ → ℝ
  κ : ℝ
  ξ : ℝ
  ζ : ℝ
  ρ0 : ℝ
  ρw : ℝ
  cw : ℝ
  Penmax : ℝ
  U : ℝ
  Mb : ℝ
  meas : Measurable α ∧ Measurable β ∧ Measurable lam ∧ Measurable mu ∧ Measurable Nb2 ∧
    Measurable cbar ∧ Measurable Vbar ∧ Measurable sbar ∧ Measurable ωL
  bdd : ∀ s ∈ Icc 0 tf, |α s| ≤ Mb ∧ |β s| ≤ Mb ∧ |lam s| ≤ Mb ∧ |mu s| ≤ Mb ∧ |Nb2 s| ≤ Mb ∧
    |cbar s| ≤ Mb ∧ |Vbar s| ≤ Mb ∧ |sbar s| ≤ Mb ∧ |ωL s| ≤ Mb
  hκ : 0 < κ
  hξ : 0 ≤ ξ
  hζ0 : 0 ≤ ζ
  hζ1 : ζ ≤ 1
  hρ0 : 0 ≤ ρ0
  hρw : 0 ≤ ρw
  /-- signs and `s̄ ≥ sin φ̄` -/
  coeff_all : ∀ s ∈ Icc 0 tf, 0 < cbar s ∧ 0 ≤ lam s ∧ 0 ≤ ωL s ∧ 0 ≤ sbar s ∧
    1 - cbar s ^ 2 ≤ sbar s ^ 2
  /-- early coefficients (math/06 §4.2 `A₁, B₁`, §4.3 early torque, Def. 4.5 (i)) -/
  coeff_early : ∀ s ∈ Icc 0 tf, s ≤ sS →
    (sS - s) * (a₁ * cos δ) / (1 + cbar s) + lam s * (1 + 1 / κ) * Vbar s ^ 2 ≤ α s ∧
    (sS - s) * ε / cbar s ≤ β s ∧
    (((a₁ * cos δ) ^ 2 * tan δ ^ 2 ≤ Nb2 s * ε ^ 2 ∧
        lam s * (1 + κ) * ((a₁ * cos δ + a₂) * tan δ ^ 2 / ε ^ 2) ≤ (1 - ξ) * (sS - s) * cbar s) ∨
      (a₂ ^ 2 * tan δ ^ 2 ≤ ε ^ 2 * Nb2 s * (1 + tan δ ^ 2) ∧ ξ ≤ 1)) ∧
    mu s ≤ 0 ∧ sbar s ≤ cw * (ξ * cbar s)
  /-- late coefficients (math/06 §4.2 `A₂, B₂, C₂`, §4.3 late torque with `ϑ`) -/
  coeff_late : ∀ s ∈ Icc 0 tf, sS < s →
    0 < ϑ s ∧ ϑ s ≤ 1 ∧
    -((1 - ζ) * (s - sS) * (a₂ / 2 - cbar s ^ 2 / (2 * a₂) * ε ^ 2 * (1 / ϑ s - 1) * Vbar s ^ 2)) +
      lam s * (1 + 1 / κ) * Vbar s ^ 2 ≤ α s ∧
    -((1 - ζ) * (s - sS) * (ε * cbar s)) ≤ β s ∧
    mu s ≤ (1 - ζ) * (s - sS) * (cbar s ^ 2 / (2 * a₂) * ε ^ 2 * (1 - ϑ s)) ∧
    a₂ ^ 2 * tan δ ^ 2 ≤ ε ^ 2 * Nb2 s * (1 + tan δ ^ 2) ∧
    (ωL s ≤ cbar s ∨ (ωL s ≤ 1 ∧ ε * Vbar s ≤ a₁ * cos δ)) ∧
    sbar s ≤ cw * (ζ * ωL s)
  /-- **(C)**, the continuous certificate inequality on clamped functions `x = I²n` -/
  cont : ∀ x xd n : ℝ → ℝ, IntegrableOn n (Icc 0 tf) → IntegrableOn (fun s => n s ^ 2) (Icc 0 tf) →
    (∀ t ∈ Icc 0 tf, xd t = ∫ s in Icc 0 t, n s) → (∀ t ∈ Icc 0 tf, x t = ∫ s in Icc 0 t, xd s) →
    x tf = 0 → xd tf = 0 →
    ∫ s in Icc 0 tf, (α s * x s ^ 2 + β s * xd s ^ 2 - (lam s + mu s) * n s ^ 2) ≤
      ρ0 * (∫ s in Icc 0 tf, fref (a₁ * cos δ) a₂ sS s * x s) ^ 2 +
        ρw * (∫ s in Icc 0 tf, (s - sS) * fref (a₁ * cos δ) a₂ sS s * x s) ^ 2
  /-- **§4.7 scalar bound** (moment shift by bathtub/LP duality, `Pen ∈ [0, Pen_max]`) -/
  scalar : ∀ P, 0 ≤ P → P ≤ Penmax → ∃ θ : ℝ,
    (∫ s in Icc 0 tf, lam s * (1 + κ) * Nb2 s) +
      ρ0 * ((∫ s in Icc 0 tf, (if s ≤ sS then sbar s * ε * Vbar s else 0)) +
          (∫ s in Icc 0 tf, max (sbar s - θ * ((if s ≤ sS then ξ * cbar s else ζ * ωL s) * |s - sS|)) 0 *
            (a₂ - a₁ * cos δ + ε * Vbar s)) + θ * P) ^ 2 +
      ρw * ((∫ s in Icc 0 tf, |s - sS| * (if s ≤ sS then sbar s * ε * Vbar s else 0)) + cw * P) ^ 2
      - P ≤ U

namespace TVCContCert

variable {a₁ a₂ δ ε tf sS : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS)

/-- Penalty weight `ω_D` (`ξ c̄` on `E`, `ζ ω_L` on `L`). -/
noncomputable def omegaD (s : ℝ) : ℝ := if s ≤ sS then CC.ξ * CC.cbar s else CC.ζ * CC.ωL s

/-- Moment velocity density (`s̄ ε v̄²` on `E`). -/
noncomputable def m0dens (s : ℝ) : ℝ := if s ≤ sS then CC.sbar s * ε * CC.Vbar s else 0

end TVCContCert

/-- Throttle deficit `D` (`Δp = p - a₁ cos δ` on `E`, `|a₂ - f|` on `L`). -/
noncomputable def Dthr (k1 a2 ε sS : ℝ) (b bd u : ℝ → E3) (s : ℝ) : ℝ :=
  if s ≤ sS then ⟪u s, b s⟫ - k1 else |a2 - fdens ε b bd u s|

/-- The competitor's penalty `Pen = ∫ |w| ω_D D` (math/06 §4.5). -/
noncomputable def Pen {a₁ a₂ δ ε tf sS : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS) (b bd u : ℝ → E3) : ℝ :=
  ∫ s in Icc 0 tf, |s - sS| * CC.omegaD s * Dthr (a₁ * cos δ) a₂ ε sS b bd u s

/-- **Regularity hypothesis**: `G` is integrable for every admissible relaxed control. -/
def TVCRegular (a₁ a₂ δ ε tf : ℝ) : Prop :=
  ∀ b bd u, TVCAdmissible (relaxedSet a₁ a₂ δ) ε tf b bd u → IntegrableOn (Gacc ε b bd u) (Icc 0 tf)

/-- **Localization hypothesis** (math/06 Lemma 4.0): zero-lateral relaxed competitors with gain
`≥ 0` obey the localized a-priori bounds and `Pen ≤ Pen_max`. -/
def TVCLocalized {a₁ a₂ δ ε tf sS : ℝ} (g₀ : ℝ) (CC : TVCContCert a₁ a₂ δ ε tf sS) : Prop :=
  ∀ (θ : E3 × E3) (b bd u : ℝ → E3), TVCAdmissible (relaxedSet a₁ a₂ δ) ε tf b bd u →
    position (-(g₀ • ez)) θ.1 θ.2 (fun _ => 1) u tf = 0 →
    velocity (-(g₀ • ez)) θ.2 (fun _ => 1) u tf = 0 → rotPiE2 θ = θ →
    J0 (a₁ * cos δ) a₂ tf sS ≤ Wz tf sS u →
    (∀ s ∈ Icc 0 tf, CC.cbar s ≤ b s 2 ∧ ⟪bd s, bd s⟫ ≤ CC.Vbar s) ∧ Pen CC b bd u ≤ CC.Penmax

/-! ### R3: the pointwise density inequality -/

/-- Pointwise data of a relaxed control at one instant. -/
theorem relaxed_point {a₁ a₂ δ : ℝ} {B U : E3} (hB : ‖B‖ = 1) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2)
    (hU : U ∈ relaxedSet a₁ a₂ δ B) :
    a₁ * cos δ ≤ ⟪U, B⟫ ∧
      ⟪U, B⟫ ^ 2 + ‖U - ⟪U, B⟫ • B‖ ^ 2 ≤ a₂ ^ 2 ∧
      ‖U - ⟪U, B⟫ • B‖ ^ 2 ≤ ⟪U, B⟫ ^ 2 * tan δ ^ 2 := by
  obtain ⟨h1, h2, h3⟩ := hU
  refine ⟨h1, ?_, ?_⟩
  · have e : ‖U - ⟪U, B⟫ • B‖ ^ 2 = ‖U‖ ^ 2 - ⟪U, B⟫ ^ 2 := by
      rw [@norm_sub_sq_real, real_inner_smul_right, norm_smul, mul_pow, hB, Real.norm_eq_abs,
        sq_abs]; ring
    rw [e]
    have := pow_le_pow_left₀ (norm_nonneg U) h2 2
    linarith
  · rw [← mul_pow]
    exact pow_le_pow_left₀ (norm_nonneg _) h3 2

/-- Gain density `g = (s - s*) (f b_z - f₀)` (so `∫ g = W_z - J₀`). -/
noncomputable def gdens (k1 a2 ε sS : ℝ) (b bd u : ℝ → E3) (s : ℝ) : ℝ :=
  (s - sS) * (fdens ε b bd u s * b s 2) - (s - sS) * fref k1 a2 sS s

/-- Certificate density (summed over the two tilt components). -/
noncomputable def Rdens {a₁ a₂ δ ε tf sS : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS) (b bd u : ℝ → E3)
    (s : ℝ) : ℝ :=
  (CC.α s * b s 0 ^ 2 + CC.β s * bd s 0 ^ 2 - (CC.lam s + CC.mu s) * Gacc ε b bd u s 0 ^ 2) +
    (CC.α s * b s 1 ^ 2 + CC.β s * bd s 1 ^ 2 - (CC.lam s + CC.mu s) * Gacc ε b bd u s 1 ^ 2) +
    CC.lam s * (1 + CC.κ) * CC.Nb2 s - |s - sS| * CC.omegaD s * Dthr (a₁ * cos δ) a₂ ε sS b bd u s

theorem Gacc_coord {ε : ℝ} {b bd u : ℝ → E3} (s : ℝ) (i : Fin 3) :
    Gacc ε b bd u s i = -(ε⁻¹) * (u s i - ⟪u s, b s⟫ * b s i) - ⟪bd s, bd s⟫ * b s i := by
  simp [Gacc]

/-- **R3: pointwise certificate inequality along a competitor** (math/06 §4.2, §4.3, Def. 4.5 (i)),
at every interior time, under the localized bounds at that time. -/
theorem density_le {a₁ a₂ δ ε tf sS : ℝ} (CC : TVCContCert a₁ a₂ δ ε tf sS)
    (hε : 0 < ε) (ha2 : 0 < a₂) (ha1 : 0 ≤ a₁) (hδ0 : 0 ≤ δ) (hδ : δ < π / 2)
    {b bd u : ℝ → E3} (hadm : TVCAdmissible (relaxedSet a₁ a₂ δ) ε tf b bd u)
    (hG : IntegrableOn (Gacc ε b bd u) (Icc 0 tf)) (htf : 0 ≤ tf) {s : ℝ} (hs : s ∈ Ioo 0 tf)
    (hcb : CC.cbar s ≤ b s 2) (hV : ⟪bd s, bd s⟫ ≤ CC.Vbar s) :
    gdens (a₁ * cos δ) a₂ ε sS b bd u s ≤ Rdens CC b bd u s := by
  have hsI : s ∈ Icc 0 tf := Ioo_subset_Icc_self hs
  have hB := hadm.b_unit s hsI
  obtain ⟨hp, hpQ, hqT⟩ := relaxed_point hB hδ0 hδ (hadm.ctrl s hsI)
  have hunit : b s 0 ^ 2 + b s 1 ^ 2 + b s 2 ^ 2 = 1 := by rw [← norm_sq_E3, hB]; norm_num
  have horth : b s 0 * bd s 0 + b s 1 * bd s 1 + b s 2 * bd s 2 = 0 := by
    have := inner_bd_b hadm hG htf hs; rw [inner_E3] at this; linarith
  have hvv : ⟪bd s, bd s⟫ = bd s 0 ^ 2 + bd s 1 ^ 2 + bd s 2 ^ 2 := by rw [inner_E3]; ring
  set p := ⟪u s, b s⟫ with hpdef
  set q := u s - p • b s with hqdef
  have hq0 : q 0 = u s 0 - p * b s 0 := by simp [hqdef]
  have hq1 : q 1 = u s 1 - p * b s 1 := by simp [hqdef]
  have hQ : q 0 ^ 2 + q 1 ^ 2 ≤ ‖q‖ ^ 2 := by rw [norm_sq_E3]; linarith only [sq_nonneg (q 2)]
  have hn : ∀ i : Fin 3, ε * Gacc ε b bd u s i =
      -q i - ε * (bd s 0 ^ 2 + bd s 1 ^ 2 + bd s 2 ^ 2) * b s i := by
    intro i
    rw [Gacc_coord, ← hvv, show q i = u s i - p * b s i by simp [hqdef]]
    field_simp
    ring
  obtain ⟨hc0, hlam0, hωL0, hsb0, hsb⟩ := CC.coeff_all s hsI
  have hfd : fdens ε b bd u s = p - ε * (bd s 0 ^ 2 + bd s 1 ^ 2 + bd s 2 ^ 2) := by
    rw [fdens, hvv]
  rw [hvv] at hV
  rcases le_or_gt s sS with hE | hL
  · obtain ⟨hα, hβ, hmode, hmu, -⟩ := CC.coeff_early s hsI hE
    have key := early_density_le (h0 := b s 0) (h1 := b s 1) (bz := b s 2) (d0 := bd s 0)
      (d1 := bd s 1) (dz := bd s 2) (p := p) (q0 := q 0) (q1 := q 1) (Q := ‖q‖ ^ 2)
      (n0 := Gacc ε b bd u s 0) (n1 := Gacc ε b bd u s 1) (k1 := a₁ * cos δ) (a2 := a₂)
      (T := tan δ) (W := sS - s) (lam := CC.lam s) (κ := CC.κ) (ξ := CC.ξ) (c := CC.cbar s)
      (V := CC.Vbar s) (α := CC.α s) (β := CC.β s) (Nb2 := CC.Nb2 s)
      hunit horth hε (mul_nonneg ha1 (cos_nonneg_of_mem_Icc ⟨by linarith, hδ.le⟩)) ha2.le hp hQ
      hpQ hqT (hn 0) (hn 1) (by linarith) hlam0 CC.hκ hc0 hcb hV hα hβ hmode
    have hN2 : 0 ≤ Gacc ε b bd u s 0 ^ 2 + Gacc ε b bd u s 1 ^ 2 := by positivity
    have hmuN := mul_le_mul_of_nonneg_right hmu hN2
    simp only [gdens, Rdens, fref, if_pos hE, TVCContCert.omegaD, Dthr, hfd]
    rw [abs_of_nonpos (by linarith : s - sS ≤ 0)]
    linarith only [key, hmuN]
  · obtain ⟨hϑ0, hϑ1, hα, hβ, hμ, hNb, hωL, -⟩ := CC.coeff_late s hsI hL
    have key := late_density_le (h0 := b s 0) (h1 := b s 1) (bz := b s 2) (d0 := bd s 0)
      (d1 := bd s 1) (dz := bd s 2) (p := p) (q0 := q 0) (q1 := q 1) (Q := ‖q‖ ^ 2)
      (n0 := Gacc ε b bd u s 0) (n1 := Gacc ε b bd u s 1) (k1 := a₁ * cos δ) (a2 := a₂)
      (T := tan δ) (w := s - sS) (lam := CC.lam s) (μ := CC.mu s) (κ := CC.κ) (ζ := CC.ζ)
      (ϑ := CC.ϑ s) (c := CC.cbar s) (V := CC.Vbar s) (α := CC.α s) (β := CC.β s)
      (Nb2 := CC.Nb2 s) (ωL := CC.ωL s)
      hunit hε ha2 hp hQ hpQ hqT (hn 0) (hn 1) (by linarith) hlam0 CC.hκ CC.hζ0 CC.hζ1 hϑ0 hϑ1
      hc0 hcb hV hα hβ hμ hNb hωL
    have hnE : ¬ s ≤ sS := not_le.2 hL
    simp only [gdens, Rdens, fref, if_neg hnE, TVCContCert.omegaD, Dthr, hfd]
    rw [abs_of_pos (by linarith : 0 < s - sS)]
    linarith only [key]

end LcvxObstruction.TVC
