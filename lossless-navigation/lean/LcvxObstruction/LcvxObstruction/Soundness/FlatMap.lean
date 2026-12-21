import LcvxObstruction.Soundness.Pointwise

/-!
# Soundness of CoP-SOCP, Step 1: the flat map solves the equations of motion

Paper `aiaa-2027-algorithm/main.tex`, proof of Theorem `thm:sound`, Step 1 (math/10 Lemma 2).

Curves `u, u̇, ü : ℝ → E3` with `u' = u̇`, `u̇' = ü` at `t` and `u t ≠ 0`. With the flat map of
`Pointwise.lean` (`b = bOf u`, `ḃ = bdOf u u̇`, `Π_b b̈ = wOf u u̇ ü`):

* `hasDerivAt_norm_of`: `f' = ⟪b, u̇⟫`;
* `hasDerivAt_bOf`: the quantity named `ḃ` in the flat map is the derivative of `b`;
* `hasDerivAt_bdOf`: the derivative of `ḃ` is `b̈ = Π_b b̈ - ‖ḃ‖² b` with `Π_b b̈ = wOf u u̇ ü`,
  so the quantity named `Π_b b̈` is the projection of the second derivative of `b`;
* `hasDerivAt_omegaOf`, `inner_omegaOf`, `cross3_omegaOf`: `Ω = b × ḃ` has `Ω ⊥ b`, `Ω × b = ḃ`,
  `Ω̇ = b × Π_b b̈`;
* `newton_flat`, `euler_flat`, `norm_thrustOf`: the force and torque balance and `‖T‖ = m τ`
  for the flat-map thrust `T = m a b - m ε Π_b b̈`.
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)

namespace LcvxObstruction.Soundness

/-- `Ω = b × ḃ`. -/
noncomputable def omegaOf (u u1 : E3) : E3 := cross3 (bOf u) (bdOf u u1)

/-- Lateral thrust `T_⊥ = -m ε Π_b b̈`. -/
noncomputable def tperpOf (ε m : ℝ) (u u1 u2 : E3) : E3 := (-(m * ε)) • wOf u u1 u2

/-- Thrust of the flat map `T = T_a b + T_⊥`, `T_a = m a`. -/
noncomputable def thrustOf (ε m : ℝ) (u u1 u2 : E3) : E3 :=
  (m * aOf ε u u1) • bOf u + tperpOf ε m u u1 u2

section Calculus

variable {u u1 u2 : ℝ → E3} {t : ℝ}

theorem hasDerivAt_norm_of (hu : HasDerivAt u (u1 t) t) (h0 : u t ≠ 0) :
    HasDerivAt (fun s => ‖u s‖) ⟪bOf (u t), u1 t⟫ t := by
  have hn : ‖u t‖ ≠ 0 := norm_ne_zero_iff.2 h0
  have h1 := hu.norm_sq
  have h2 := h1.sqrt (by positivity)
  have e : (fun s => √(‖u s‖ ^ 2)) = fun s => ‖u s‖ :=
    funext fun s => Real.sqrt_sq (norm_nonneg _)
  simp only [e] at h2
  refine h2.congr_deriv ?_
  rw [Real.sqrt_sq (norm_nonneg _), bOf, real_inner_smul_left, real_inner_comm]
  field_simp

theorem hasDerivAt_inv_norm (hu : HasDerivAt u (u1 t) t) (h0 : u t ≠ 0) :
    HasDerivAt (fun s => ‖u s‖⁻¹) (-⟪bOf (u t), u1 t⟫ / ‖u t‖ ^ 2) t :=
  (hasDerivAt_norm_of hu h0).inv (norm_ne_zero_iff.2 h0)

/-- The flat-map `ḃ` is the derivative of `b`. -/
theorem hasDerivAt_bOf (hu : HasDerivAt u (u1 t) t) (h0 : u t ≠ 0) :
    HasDerivAt (fun s => bOf (u s)) (bdOf (u t) (u1 t)) t := by
  have hn : ‖u t‖ ≠ 0 := norm_ne_zero_iff.2 h0
  have h := (hasDerivAt_inv_norm hu h0).smul hu
  refine h.congr_deriv ?_
  simp only [bdOf, proj]
  generalize ⟪bOf (u t), u1 t⟫ = c
  simp only [bOf, smul_sub, smul_smul]
  match_scalars <;> field_simp

theorem inner_bdOf_u1 {u u1 : E3} (h0 : u ≠ 0) : ⟪bdOf u u1, u1⟫ = ‖u‖ * ‖bdOf u u1‖ ^ 2 := by
  have hn : ‖u‖ ≠ 0 := norm_ne_zero_iff.2 h0
  have e : u1 = ‖u‖ • bdOf u u1 + ⟪bOf u, u1⟫ • bOf u := by
    rw [bdOf, smul_smul, mul_inv_cancel₀ hn, one_smul, proj_add_inner]
  have e2 : ⟪bdOf u u1, u1⟫ = ⟪bdOf u u1, ‖u‖ • bdOf u u1 + ⟪bOf u, u1⟫ • bOf u⟫ :=
    congrArg _ e
  rw [e2, inner_add_right, real_inner_smul_right, real_inner_smul_right, real_inner_self_eq_norm_sq,
    real_inner_comm (bOf u) (bdOf u u1), inner_bOf_bdOf h0, mul_zero, add_zero]

theorem proj_eq_smul_bdOf {u u1 : E3} (h0 : u ≠ 0) :
    u1 - ⟪bOf u, u1⟫ • bOf u = ‖u‖ • bdOf u u1 := by
  rw [bdOf, smul_smul, mul_inv_cancel₀ (norm_ne_zero_iff.2 h0), one_smul, proj]

theorem bdd_alg (F c c2 n : ℝ) (hF : F ≠ 0) (u2 b bd : E3) :
    F⁻¹ • (u2 - (c • bd + (c2 + F * n) • b)) + (-c / F ^ 2) • (F • bd) =
      F⁻¹ • ((u2 - c2 • b) - (2 * c) • bd) - n • b := by
  match_scalars <;> field_simp <;> ring

/-- The derivative of `ḃ` is `Π_b b̈ - ‖ḃ‖² b` with `Π_b b̈ = wOf u u̇ ü`; equivalently
`Π_b b̈ = (Π_b ü - 2 ⟪b, u̇⟫ ḃ)/f` and `⟪b, b̈⟫ = -‖ḃ‖²`. -/
theorem hasDerivAt_bdOf (hu : HasDerivAt u (u1 t) t) (hu1 : HasDerivAt u1 (u2 t) t)
    (h0 : u t ≠ 0) :
    HasDerivAt (fun s => bdOf (u s) (u1 s))
      (wOf (u t) (u1 t) (u2 t) - ‖bdOf (u t) (u1 t)‖ ^ 2 • bOf (u t)) t := by
  have hn : ‖u t‖ ≠ 0 := norm_ne_zero_iff.2 h0
  have hb := hasDerivAt_bOf hu h0
  have hc := HasDerivAt.inner ℝ hb hu1
  have hcb := hc.smul hb
  have hP := hu1.sub hcb
  have h := (hasDerivAt_inv_norm hu h0).smul hP
  have e : (fun s => bdOf (u s) (u1 s)) =
      (fun s => ‖u s‖⁻¹) • (u1 - (fun s => ⟪bOf (u s), u1 s⟫) • fun s => bOf (u s)) := by
    funext s; simp [bdOf, proj]
  rw [e]
  refine h.congr_deriv ?_
  simp only [Pi.sub_apply, Pi.smul_apply']
  rw [proj_eq_smul_bdOf h0, inner_bdOf_u1 h0]
  rw [wOf, proj]
  exact bdd_alg _ _ _ _ hn _ _ _

/-- `Ω̇ = b × Π_b b̈`. -/
theorem hasDerivAt_omegaOf (hu : HasDerivAt u (u1 t) t) (hu1 : HasDerivAt u1 (u2 t) t)
    (h0 : u t ≠ 0) :
    HasDerivAt (fun s => omegaOf (u s) (u1 s))
      (cross3 (bOf (u t)) (wOf (u t) (u1 t) (u2 t))) t := by
  have h := HasDerivAt.cross3 (hasDerivAt_bOf hu h0) (hasDerivAt_bdOf hu hu1 h0)
  refine h.congr_deriv ?_
  rw [cross3_sub_right, cross3_smul_right, cross3_self, cross3_self, smul_zero, sub_zero, add_zero]

end Calculus

/-- `Ω ⊥ b` (zero roll rate). -/
theorem inner_omegaOf (u u1 : E3) : ⟪omegaOf u u1, bOf u⟫ = 0 :=
  inner_cross3_left _ _

/-- `Ω × b = ḃ`. -/
theorem cross3_omegaOf {u : E3} (h0 : u ≠ 0) (u1 : E3) :
    cross3 (omegaOf u u1) (bOf u) = bdOf u u1 := by
  rw [omegaOf, cross3_cross3, inner_self_of_norm (norm_bOf h0), real_inner_comm,
    inner_bOf_bdOf h0, one_smul, zero_smul, sub_zero]

/-- **Step 1, force.** With `u = ÿ + g₀ e_z` and `r̈ = ÿ - ε b̈`,
`m r̈ = T - m g₀ e_z` for the flat-map thrust. -/
theorem newton_flat {ε g₀ m : ℝ} {u u1 u2 y2 : E3} (h0 : u ≠ 0) (hu : u = y2 + g₀ • ez) :
    m • (y2 - ε • (wOf u u1 u2 - ‖bdOf u u1‖ ^ 2 • bOf u)) =
      thrustOf ε m u u1 u2 - (m * g₀) • ez := by
  have hy : y2 = ‖u‖ • bOf u - g₀ • ez := by rw [smul_bOf h0, hu]; abel
  rw [hy, thrustOf, tperpOf, aOf]
  module

/-- **Step 1, torque.** For any `L` and `J_t = m ε L`: `J_t Ω̇ = (-L b) × T`. -/
theorem euler_flat {ε m Jt L : ℝ} (u u1 u2 : E3) (hJ : Jt = m * ε * L) :
    Jt • cross3 (bOf u) (wOf u u1 u2) = cross3 ((-L) • bOf u) (thrustOf ε m u u1 u2) := by
  rw [thrustOf, tperpOf, cross3_add_right, cross3_smul_left, cross3_smul_left, cross3_smul_right,
    cross3_smul_right, cross3_self, hJ]
  module

theorem norm_add_perp_sq {b w : E3} (hb : ‖b‖ = 1) (hbw : ⟪b, w⟫ = 0) (α β : ℝ) :
    ‖α • b + β • w‖ ^ 2 = α ^ 2 + (β * ‖w‖) ^ 2 := by
  rw [norm_add_sq_real, real_inner_smul_left, real_inner_smul_right, hbw, norm_smul, norm_smul,
    hb, Real.norm_eq_abs, Real.norm_eq_abs]
  simp only [mul_zero, mul_one, mul_pow, sq_abs]
  ring

/-- `T = T_a b + T_⊥` with `T_⊥ ⊥ b`, and `‖T‖ = m τ` for `m ≥ 0`. -/
theorem inner_bOf_tperpOf {u : E3} (h0 : u ≠ 0) (ε m : ℝ) (u1 u2 : E3) :
    ⟪bOf u, tperpOf ε m u u1 u2⟫ = 0 := by
  rw [tperpOf, real_inner_smul_right, inner_bOf_wOf h0, mul_zero]

theorem norm_thrustOf {u : E3} (h0 : u ≠ 0) {ε m : ℝ} (hm : 0 ≤ m) (u1 u2 : E3) :
    ‖thrustOf ε m u u1 u2‖ = m * tauOf ε u u1 u2 := by
  have h := norm_add_perp_sq (norm_bOf h0) (inner_bOf_wOf h0 u1 u2) (m * aOf ε u u1) (-(m * ε))
  have hT : ‖thrustOf ε m u u1 u2‖ ^ 2 = m ^ 2 * (aOf ε u u1 ^ 2 + (ε * ‖wOf u u1 u2‖) ^ 2) := by
    rw [thrustOf, tperpOf, h]; ring
  rw [tauOf, ← Real.sqrt_sq (norm_nonneg (thrustOf ε m u u1 u2)), hT, Real.sqrt_mul (sq_nonneg m),
    Real.sqrt_sq hm]

theorem norm_tperpOf {ε m : ℝ} (hm : 0 ≤ m) (hε : 0 ≤ ε) (u u1 u2 : E3) :
    ‖tperpOf ε m u u1 u2‖ = m * (ε * ‖wOf u u1 u2‖) := by
  rw [tperpOf, norm_smul, norm_neg, Real.norm_eq_abs, abs_of_nonneg (mul_nonneg hm hε)]
  ring

end LcvxObstruction.Soundness
