import LcvxObstruction.DiveBrakeQuantMass

/-!
# Quantitative Theorem B*, Euclidean form (the bound printed in the impossibility paper, Eq. (eta))

`DiveBrakeQuant.landingSet_dist_ge` and `DiveBrakeQuantMass.landingSet_dist_ge_mass` give the
distance from the witness midpoint to the landing set as `η₀ / (1 + s*)`, measured in the product
(maximum) norm of `E3 × E3`. The paper states the stronger Euclidean form
`dist(θ_m, F) ≥ η₀ / √(1 + s*²)`, with the distance of `(r₀, v₀)` taken as `√(‖r₀‖² + ‖v₀‖²)`.
This file proves exactly that form, for constant acceleration bounds and for explicit mass
depletion. The only new ingredient is the operator norm of `Λ(r, v) = r + s* v` in the Euclidean
norm, `√(1 + s*²)` (Cauchy-Schwarz).
-/

open Real MeasureTheory Set

namespace LcvxObstruction

/-- Euclidean norm of a boundary datum `(r₀, v₀)`: `√(‖r₀‖² + ‖v₀‖²)`. -/
noncomputable def euclNorm (θ : E3 × E3) : ℝ := Real.sqrt (‖θ.1‖ ^ 2 + ‖θ.2‖ ^ 2)

/-- `‖r + s v‖ ≤ √(1 + s²) · √(‖r‖² + ‖v‖²)`: the Euclidean operator norm of `Λ`. -/
theorem norm_lambda_le_euclid (sS : ℝ) (θ θ' : E3 × E3) :
    ‖(θ.1 + sS • θ.2) - (θ'.1 + sS • θ'.2)‖ ≤ Real.sqrt (1 + sS ^ 2) * euclNorm (θ - θ') := by
  have e : (θ.1 + sS • θ.2) - (θ'.1 + sS • θ'.2) = (θ - θ').1 + sS • (θ - θ').2 := by
    simp only [Prod.fst_sub, Prod.snd_sub, smul_sub]; abel
  rw [e, euclNorm, ← Real.sqrt_mul (by positivity)]
  set x := ‖(θ - θ').1‖
  set y := ‖(θ - θ').2‖
  have hx : 0 ≤ x := norm_nonneg _
  have hy : 0 ≤ y := norm_nonneg _
  calc ‖(θ - θ').1 + sS • (θ - θ').2‖ ≤ x + |sS| * y := by
        refine (norm_add_le _ _).trans ?_
        rw [norm_smul, Real.norm_eq_abs]
    _ ≤ Real.sqrt ((1 + sS ^ 2) * (x ^ 2 + y ^ 2)) := by
        apply Real.le_sqrt_of_sq_le
        have : (x + |sS| * y) ^ 2 + (|sS| * x - y) ^ 2 = (1 + sS ^ 2) * (x ^ 2 + y ^ 2) := by
          have : |sS| ^ 2 = sS ^ 2 := sq_abs sS
          nlinarith [this]
        nlinarith [sq_nonneg (|sS| * x - y)]

theorem div_le_euclNorm_of_le {sS η₀ : ℝ} {θ θ' : E3 × E3}
    (h : η₀ ≤ ‖(θ.1 + sS • θ.2) - (θ'.1 + sS • θ'.2)‖) :
    η₀ / Real.sqrt (1 + sS ^ 2) ≤ euclNorm (θ - θ') := by
  have hpos : 0 < Real.sqrt (1 + sS ^ 2) := Real.sqrt_pos.2 (by positivity)
  rw [div_le_iff₀ hpos, mul_comm]
  exact h.trans (norm_lambda_le_euclid sS θ θ')

/-- **Quantitative Theorem B\*, Euclidean form (paper Eq. (eta)), constant acceleration bounds.**
Every point of the landing set is at Euclidean distance at least `η₀ / √(1 + s*²)` from the
midpoint of the two mirror dive-then-brake witnesses. -/
theorem landingSet_dist_ge_euclid {Acc : Set (ℝ → ℝ)} {tf ω δ sS amin amax g₀ η₀ : ℝ}
    (hsS : 0 < sS) (hsStf : sS < tf) (hω : 0 < ω) (hδ : 0 < δ) (hδ4 : δ ≤ π / 4)
    (hωs : ω * sS ≤ δ) (hamin : 0 < amin) (h : amin ≤ amax)
    (hAcc : ∀ a ∈ Acc, IntegrableOn a (Icc 0 tf) ∧ ∀ s ∈ Icc 0 tf, amin ≤ a s ∧ a s ≤ amax)
    (hη₀ : 0 ≤ η₀)
    (hη₀γ : (1 + 1 / (ω * (amin * Real.sin δ / (4 * amax) * sS))) * η₀ +
      Real.sqrt (2 * (amax * (tf - sS) ^ 2 / 2) * η₀) ≤ 5 / 32 * amin * Real.sin δ * sS ^ 2)
    {θ : E3 × E3} (hθ : θ ∈ landingSet Acc tf ω δ (-(g₀ • ez))) :
    η₀ / Real.sqrt (1 + sS ^ 2) ≤ euclNorm (θ - ((1 / 2 : ℝ) • landingData (-(g₀ • ez))
        (aW sS amin amax) (dW ω δ sS ex) tf +
        (1 / 2 : ℝ) • landingData (-(g₀ • ez)) (aW sS amin amax) (dW ω δ sS (-ex)) tf)) :=
  div_le_euclNorm_of_le (lambda_dist_ge hsS hsStf hω hδ hδ4 hωs hamin h hAcc hη₀ hη₀γ hθ)

/-- **Quantitative Theorem B\*, Euclidean form, explicit mass depletion.** -/
theorem landingSet_dist_ge_mass_euclid {ρ₁ ρ₂ α m₀ mdry tf ω δ sS g₀ η₀ : ℝ}
    (hρ₁ : 0 < ρ₁) (h12 : ρ₁ < ρ₂) (hα : 0 < α) (hmdry : 0 < mdry)
    (hburn : mdry ≤ m₀ - α * ρ₂ * tf) (hsS : 0 < sS) (hsStf : sS < tf) (hω : 0 < ω)
    (hδ : 0 < δ) (hδ4 : δ ≤ π / 4) (hωs : ω * sS ≤ δ) (hη₀ : 0 ≤ η₀)
    (hη₀γ : (1 + 1 / (ω * (ρ₁ / m₀ * Real.sin δ / (4 * (ρ₂ / mdry)) * sS))) * η₀ +
      Real.sqrt (2 * (ρ₂ / mdry * (tf - sS) ^ 2 / 2) * η₀) ≤
        5 / 32 * (ρ₁ / m₀) * Real.sin δ * sS ^ 2) :
    ∃ ah ∈ AccMass ρ₁ ρ₂ α m₀ mdry tf, ∀ θ ∈ landingSet (AccMass ρ₁ ρ₂ α m₀ mdry tf) tf ω δ (-(g₀ • ez)),
      η₀ / Real.sqrt (1 + sS ^ 2) ≤ euclNorm (θ - ((1 / 2 : ℝ) • landingData (-(g₀ • ez)) ah
        (dW ω δ sS ex) tf + (1 / 2 : ℝ) • landingData (-(g₀ • ez)) ah (dW ω δ sS (-ex)) tf)) := by
  have hρ₂ : 0 < ρ₂ := hρ₁.trans h12
  have hm0 : mdry ≤ m₀ := by nlinarith [mul_pos (mul_pos hα hρ₂) (hsS.trans hsStf)]
  have hreg : δ + ω * sS ≤ π / 2 := by linarith
  obtain ⟨ah, hah, hmax, -, -⟩ := exists_mass_witness (ω := ω) (δ := δ) hρ₁ h12 hα hmdry hburn
    hsS.le hsStf.le hω.le hδ.le hreg
  have hAcc : ∀ a ∈ AccMass ρ₁ ρ₂ α m₀ mdry tf,
      IntegrableOn a (Icc 0 tf) ∧ ∀ s ∈ Icc 0 tf, ρ₁ / m₀ ≤ a s ∧ a s ≤ ρ₂ / mdry := by
    intro a ha
    obtain ⟨haI, hlow⟩ := accMass_lower hρ₁ h12 hα hmdry hburn a ha
    obtain ⟨-, T, -, hTb, hm, haT⟩ := ha
    refine ⟨haI, fun s hs => ⟨hlow s hs, ?_⟩⟩
    have hmpos : 0 < massOf α m₀ T s := hmdry.trans_le (hm s hs)
    rw [haT s hs]
    calc T s / massOf α m₀ T s ≤ ρ₂ / massOf α m₀ T s :=
          div_le_div_of_nonneg_right (hTb s hs).2 hmpos.le
      _ ≤ ρ₂ / mdry := div_le_div_of_nonneg_left hρ₂.le hmdry (hm s hs)
  have h : ρ₁ / m₀ ≤ ρ₂ / mdry :=
    div_le_div₀ hρ₂.le h12.le hmdry hm0
  have hm0pos : 0 < m₀ := hmdry.trans_le hm0
  refine ⟨ah, hah, fun θ hθ => ?_⟩
  exact div_le_euclNorm_of_le (lambda_dist_ge_of_max hsS hsStf hω hδ hδ4 hωs
    (div_pos hρ₁ hm0pos) h hAcc hah hmax hη₀ hη₀γ hθ)

end LcvxObstruction
