import LcvxObstruction.TVC.CentreOfPercussion

/-!
# Soundness of CoP-SOCP: vectors of `ℝ³`

The soundness proof (paper `aiaa-2027-algorithm/main.tex`, Theorem `thm:sound`) works in
`E3 = EuclideanSpace ℝ (Fin 3)`, so that `‖·‖` is the Euclidean norm and `⟪·, ·⟫` the dot product.
The cross product is `TVC.cross3` of `TVC/CentreOfPercussion.lean` (Mathlib's `⨯₃` transported
to `EuclideanSpace`).

* `ez` is the vertical unit vector, `proj b x = x - ⟪b, x⟫ b` is `Π_b x`; `proj ez x` is the
  horizontal part `x_h`.
* the identities of the cross product used in Step 1 (`cross3_cross3`, `inner_cross3_left`, …),
  the bound `‖x × y‖ ≤ ‖x‖ ‖y‖`, and the product rule `HasDerivAt.cross3`.
-/

open scoped RealInnerProductSpace
open Matrix
open LcvxObstruction.TVC (cross3 inner_eq_dot)

namespace LcvxObstruction.Soundness

/-- Euclidean `ℝ³`. -/
abbrev E3 := EuclideanSpace ℝ (Fin 3)

/-- The vertical unit vector `e_z`. -/
noncomputable def ez : E3 := EuclideanSpace.single 2 1

@[simp] theorem norm_ez : ‖ez‖ = 1 := by simp [ez]

@[simp] theorem inner_ez_ez : ⟪ez, ez⟫ = 1 := by
  rw [real_inner_self_eq_norm_sq, norm_ez, one_pow]

/-- `Π_b x = x - ⟪b, x⟫ b`, the projection onto the plane orthogonal to the unit vector `b`. -/
noncomputable def proj (b x : E3) : E3 := x - ⟪b, x⟫ • b

theorem inner_self_of_norm {b : E3} (hb : ‖b‖ = 1) : ⟪b, b⟫ = 1 := by
  rw [real_inner_self_eq_norm_sq, hb, one_pow]

theorem inner_proj {b : E3} (hb : ‖b‖ = 1) (x : E3) : ⟪b, proj b x⟫ = 0 := by
  simp [proj, inner_sub_right, real_inner_smul_right, hb]

theorem inner_proj' {b : E3} (hb : ‖b‖ = 1) (x : E3) : ⟪proj b x, b⟫ = 0 := by
  rw [real_inner_comm, inner_proj hb]

theorem proj_of_inner {b x : E3} (h : ⟪b, x⟫ = 0) : proj b x = x := by
  simp [proj, h]

theorem proj_add (b x y : E3) : proj b (x + y) = proj b x + proj b y := by
  simp only [proj, inner_add_right, add_smul]; abel

theorem proj_sub (b x y : E3) : proj b (x - y) = proj b x - proj b y := by
  simp only [proj, inner_sub_right, sub_smul]; abel

theorem proj_smul (b x : E3) (c : ℝ) : proj b (c • x) = c • proj b x := by
  simp only [proj, real_inner_smul_right, smul_sub, smul_smul]

theorem proj_self {b : E3} (hb : ‖b‖ = 1) : proj b b = 0 := by
  simp [proj, hb]

/-- `x = Π_b x + ⟪b, x⟫ b`. -/
theorem proj_add_inner (b x : E3) : proj b x + ⟪b, x⟫ • b = x := by
  simp [proj]

/-- `‖Π_b x‖² + ⟪b, x⟫² = ‖x‖²` (Pythagoras). -/
theorem norm_proj_sq {b : E3} (hb : ‖b‖ = 1) (x : E3) :
    ‖proj b x‖ ^ 2 + ⟪b, x⟫ ^ 2 = ‖x‖ ^ 2 := by
  have h := norm_add_sq_real (proj b x) (⟪b, x⟫ • b)
  rw [proj_add_inner, real_inner_smul_right, inner_proj' hb, mul_zero, mul_zero, add_zero,
    norm_smul, hb, mul_one, Real.norm_eq_abs, sq_abs] at h
  linarith

theorem norm_proj_le {b : E3} (hb : ‖b‖ = 1) (x : E3) : ‖proj b x‖ ≤ ‖x‖ := by
  have h := norm_proj_sq hb x
  have : ‖proj b x‖ ^ 2 ≤ ‖x‖ ^ 2 := by nlinarith [sq_nonneg ⟪b, x⟫]
  exact (pow_le_pow_iff_left₀ (norm_nonneg _) (norm_nonneg _) two_ne_zero).1 this

/-- `2 |⟪b, x⟫| ‖Π_b x‖ ≤ ‖x‖²`: the parts of `x` along and across `b`. -/
theorem two_mul_inner_mul_proj_le {b : E3} (hb : ‖b‖ = 1) (x : E3) :
    2 * |⟪b, x⟫| * ‖proj b x‖ ≤ ‖x‖ ^ 2 := by
  have h := norm_proj_sq hb x
  nlinarith [sq_nonneg (|⟪b, x⟫| - ‖proj b x‖), sq_abs ⟪b, x⟫]

/-! ### Cross product -/

theorem ofLp_cross3 (x y : E3) : WithLp.ofLp (cross3 x y) = WithLp.ofLp x ⨯₃ WithLp.ofLp y := rfl

theorem cross3_ext {x y : E3} (h : WithLp.ofLp x = WithLp.ofLp y) : x = y :=
  WithLp.ofLp_injective 2 h

theorem cross3_add_left (x y z : E3) : cross3 (x + y) z = cross3 x z + cross3 y z := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_add_right (x y z : E3) : cross3 x (y + z) = cross3 x y + cross3 x z := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_smul_left (c : ℝ) (x y : E3) : cross3 (c • x) y = c • cross3 x y := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_smul_right (c : ℝ) (x y : E3) : cross3 x (c • y) = c • cross3 x y := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_sub_left (x y z : E3) : cross3 (x - y) z = cross3 x z - cross3 y z := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_sub_right (x y z : E3) : cross3 x (y - z) = cross3 x y - cross3 x z := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_self (x : E3) : cross3 x x = 0 := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_zero_left (x : E3) : cross3 0 x = 0 := by
  apply cross3_ext; simp [ofLp_cross3]

theorem cross3_zero_right (x : E3) : cross3 x 0 = 0 := by
  apply cross3_ext; simp [ofLp_cross3]

theorem inner_cross3_left (x y : E3) : ⟪cross3 x y, x⟫ = 0 := by
  rw [inner_eq_dot, ofLp_cross3, dotProduct_comm, dot_self_cross]

theorem inner_cross3_right (x y : E3) : ⟪cross3 x y, y⟫ = 0 := by
  rw [inner_eq_dot, ofLp_cross3, dotProduct_comm, dot_cross_self]

/-- `(x × y) × z = ⟪x, z⟫ y - ⟪y, z⟫ x`. -/
theorem cross3_cross3 (x y z : E3) :
    cross3 (cross3 x y) z = ⟪x, z⟫ • y - ⟪y, z⟫ • x := by
  apply cross3_ext
  simp only [ofLp_cross3, WithLp.ofLp_sub, WithLp.ofLp_smul, inner_eq_dot]
  exact cross_cross_eq_smul_sub_smul _ _ _

/-- `x × (y × z) = ⟪x, z⟫ y - ⟪x, y⟫ z`. -/
theorem cross3_cross3' (x y z : E3) :
    cross3 x (cross3 y z) = ⟪x, z⟫ • y - ⟪x, y⟫ • z := by
  apply cross3_ext
  simp only [ofLp_cross3, WithLp.ofLp_sub, WithLp.ofLp_smul, inner_eq_dot]
  rw [cross_cross_eq_smul_sub_smul', dotProduct_comm (WithLp.ofLp y)]

/-- Lagrange's identity `‖x × y‖² = ‖x‖² ‖y‖² - ⟪x, y⟫²`. -/
theorem norm_cross3_sq (x y : E3) : ‖cross3 x y‖ ^ 2 = ‖x‖ ^ 2 * ‖y‖ ^ 2 - ⟪x, y⟫ ^ 2 := by
  rw [← real_inner_self_eq_norm_sq, ← real_inner_self_eq_norm_sq, ← real_inner_self_eq_norm_sq,
    inner_eq_dot, inner_eq_dot, inner_eq_dot, inner_eq_dot, ofLp_cross3, cross_dot_cross,
    dotProduct_comm (WithLp.ofLp y) (WithLp.ofLp x)]
  ring

theorem norm_cross3_le (x y : E3) : ‖cross3 x y‖ ≤ ‖x‖ * ‖y‖ := by
  have h := norm_cross3_sq x y
  have h2 : ‖cross3 x y‖ ^ 2 ≤ (‖x‖ * ‖y‖) ^ 2 := by nlinarith [sq_nonneg ⟪x, y⟫]
  exact (pow_le_pow_iff_left₀ (norm_nonneg _) (by positivity) two_ne_zero).1 h2

/-! ### Product rule for the cross product -/

/-- The cross product as a bilinear map. -/
noncomputable def crossL : E3 →ₗ[ℝ] E3 →ₗ[ℝ] E3 :=
  LinearMap.mk₂ ℝ cross3 cross3_add_left cross3_smul_left cross3_add_right cross3_smul_right

/-- The cross product as a continuous bilinear map. -/
noncomputable def crossCLM : E3 →L[ℝ] E3 →L[ℝ] E3 :=
  LinearMap.toContinuousLinearMap
    ((LinearMap.toContinuousLinearMap : (E3 →ₗ[ℝ] E3) ≃ₗ[ℝ] (E3 →L[ℝ] E3)).toLinearMap ∘ₗ crossL)

theorem crossCLM_apply (x y : E3) : crossCLM x y = cross3 x y := rfl

/-- Product rule: `(f × g)' = f × g' + f' × g`. -/
theorem HasDerivAt.cross3 {f g : ℝ → E3} {f' g' : E3} {t : ℝ}
    (hf : HasDerivAt f f' t) (hg : HasDerivAt g g' t) :
    HasDerivAt (fun s => TVC.cross3 (f s) (g s)) (TVC.cross3 (f t) g' + TVC.cross3 f' (g t)) t :=
  crossCLM.hasDerivAt_of_bilinear (fun _ => hf) (fun _ => hg)

theorem continuous_cross3 : Continuous fun p : E3 × E3 => cross3 p.1 p.2 :=
  crossCLM.continuous₂

end LcvxObstruction.Soundness
