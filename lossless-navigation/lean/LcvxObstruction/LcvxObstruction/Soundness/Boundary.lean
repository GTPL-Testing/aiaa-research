import LcvxObstruction.Soundness.FlatMap

/-!
# Soundness of CoP-SOCP, Step 2: boundary conditions

Paper `aiaa-2027-algorithm/main.tex`, proof of Theorem `thm:sound`, Step 2 (math/10 Lemma 3), at one
instant. The hypotheses are the rows of Eq. `bc0` (resp. `bcf`) on `(u, u̇, ü)(0)` (resp. `(t_f)`),
plus `u_z > 0` at that instant, which Step 4 gives from the row `p ≥ ℓ_b`.

`boundary_initial` uses `⟪e_z, b₀⟫ > 0` only, not the paper's `∠(b₀, e_z) ≤ θ_max` (independent
check, `numerics/independent-check/THEOREM-F.md`, point 3), and derives `ḃ₀ ⊥ b₀`, `β₀ ⊥ b₀` from
the boundary rows (they are not extra hypotheses: the rows are infeasible otherwise).
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)

namespace LcvxObstruction.Soundness

/-- **Step 2 at `t = 0`.** If `u = f₀ b₀`, `Π₀ u̇ = f₀ ḃ₀`, `Π₀ ü = f₀ β₀ + 2 ⟪b₀, u̇⟫ ḃ₀` with
`f₀ = ⟪b₀, u⟫`, `‖b₀‖ = 1`, `⟪e_z, b₀⟫ > 0` and `u_z > 0`, then `f₀ > 0`, `‖u‖ = f₀`, the flat map
gives `b = b₀`, `ḃ = ḃ₀`, `Π_b b̈ = β₀`, and `ḃ₀ ⊥ b₀`, `β₀ ⊥ b₀`. -/
theorem boundary_initial {b0 bd0 β0 u u1 u2 : E3} (hb0 : ‖b0‖ = 1) (hb0z : 0 < ⟪ez, b0⟫)
    (hpz : 0 < ⟪ez, u⟫) (hbc2 : u = ⟪b0, u⟫ • b0) (hbc3 : proj b0 u1 = ⟪b0, u⟫ • bd0)
    (hbc4 : proj b0 u2 = ⟪b0, u⟫ • β0 + (2 * ⟪b0, u1⟫) • bd0) :
    0 < ⟪b0, u⟫ ∧ ‖u‖ = ⟪b0, u⟫ ∧ bOf u = b0 ∧ bdOf u u1 = bd0 ∧ wOf u u1 u2 = β0 ∧
      ⟪b0, bd0⟫ = 0 ∧ ⟪b0, β0⟫ = 0 := by
  set f0 := ⟪b0, u⟫ with hf0
  have hf0pos : 0 < f0 := by
    have : ⟪ez, u⟫ = f0 * ⟪ez, b0⟫ := by
      conv_lhs => rw [hbc2]
      rw [real_inner_smul_right]
    rw [this] at hpz
    exact pos_of_mul_pos_left hpz hb0z.le
  have hnorm : ‖u‖ = f0 := by
    rw [hbc2, norm_smul, hb0, mul_one, Real.norm_eq_abs, abs_of_pos hf0pos]
  have hb : bOf u = b0 := by
    rw [bOf, hnorm]
    conv_lhs => rw [hbc2]
    rw [smul_smul, inv_mul_cancel₀ hf0pos.ne', one_smul]
  have hbd : bdOf u u1 = bd0 := by
    rw [bdOf, hb, hnorm, hbc3, smul_smul, inv_mul_cancel₀ hf0pos.ne', one_smul]
  have hw : wOf u u1 u2 = β0 := by
    rw [wOf, hb, hbd, hnorm, hbc4, add_sub_cancel_right, smul_smul, inv_mul_cancel₀ hf0pos.ne',
      one_smul]
  have hperp1 : ⟪b0, bd0⟫ = 0 := by
    have h := inner_proj hb0 u1
    rw [hbc3, real_inner_smul_right] at h
    exact (mul_eq_zero.1 h).resolve_left hf0pos.ne'
  have hperp2 : ⟪b0, β0⟫ = 0 := by
    have h := inner_proj hb0 u2
    rw [hbc4, inner_add_right, real_inner_smul_right, real_inner_smul_right, hperp1, mul_zero,
      add_zero] at h
    exact (mul_eq_zero.1 h).resolve_left hf0pos.ne'
  exact ⟨hf0pos, hnorm, hb, hbd, hw, hperp1, hperp2⟩

/-- **Step 2 at `t = t_f`.** If `u_h = u̇_h = ü_h = 0` and `u_z > 0`, then `b = e_z`, `ḃ = 0`,
`Π_b b̈ = 0`. -/
theorem boundary_final {u u1 u2 : E3} (hpz : 0 < ⟪ez, u⟫) (h1 : proj ez u = 0)
    (h2 : proj ez u1 = 0) (h3 : proj ez u2 = 0) :
    bOf u = ez ∧ bdOf u u1 = 0 ∧ wOf u u1 u2 = 0 := by
  have hu : u = ⟪ez, u⟫ • ez := by
    have := proj_add_inner ez u
    rw [h1, zero_add] at this
    exact this.symm
  have hnorm : ‖u‖ = ⟪ez, u⟫ := by
    conv_lhs => rw [hu]
    rw [norm_smul, norm_ez, mul_one, Real.norm_eq_abs, abs_of_pos hpz]
  have hb : bOf u = ez := by
    rw [bOf, hnorm]
    calc ⟪ez, u⟫⁻¹ • u = ⟪ez, u⟫⁻¹ • (⟪ez, u⟫ • ez) := congrArg _ hu
      _ = ez := by rw [smul_smul, inv_mul_cancel₀ hpz.ne', one_smul]
  have hbd : bdOf u u1 = 0 := by rw [bdOf, hb, h2, smul_zero]
  refine ⟨hb, hbd, ?_⟩
  rw [wOf, hb, hbd, h3, smul_zero, sub_zero, smul_zero]

end LcvxObstruction.Soundness
