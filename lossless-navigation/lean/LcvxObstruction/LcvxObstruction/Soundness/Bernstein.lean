import LcvxObstruction.Soundness.Setup

/-!
# Soundness of CoP-SOCP: the cubic Bernstein weights

Paper `aiaa-2027-algorithm/main.tex`, Eq. `hull`: on each span the cubic Bernstein polynomials
`Bⱼ` are nonnegative, sum to one and have integral `h/4`. `bernSpan_props` proves these four
properties (with continuity) for `Bⱼ(t) = C(3,j) x^j (1-x)^{3-j}`, `x = t/h - s`, so the fields
`B_nonneg`, `B_sum`, `B_cont`, `B_int` of `Feasible` hold for `Plan.B := bernSpan C.h`. The
remaining hull fields `hull_u`, `hull_u1`, `hull_u2` (the spline's `u, u̇, ü` are the Bernstein
combinations of the degree-elevated control tuples) are a property of the B-spline
parametrization and stay hypotheses.
-/

open intervalIntegral Set

namespace LcvxObstruction.Soundness

/-- Cubic Bernstein basis on `[0, 1]`. -/
noncomputable def bern3 (j : Fin 4) (x : ℝ) : ℝ :=
  (Nat.choose 3 j : ℝ) * x ^ (j : ℕ) * (1 - x) ^ (3 - (j : ℕ))

theorem integral_bern3 (j : Fin 4) : ∫ x in (0 : ℝ)..1, bern3 j x = 1 / 4 := by
  fin_cases j
  · have : (fun x : ℝ => bern3 0 x) = fun x => 1 - 3 * x + 3 * x ^ 2 - x ^ 3 := by
      funext x; simp [bern3]; ring
    simp only [Fin.zero_eta] at this ⊢
    rw [this, integral_sub, integral_add, integral_sub, integral_const_mul, integral_const_mul]
    · norm_num [integral_pow, integral_id]
    all_goals exact (by fun_prop : Continuous _).intervalIntegrable _ _
  · have : (fun x : ℝ => bern3 1 x) = fun x => 3 * x - 6 * x ^ 2 + 3 * x ^ 3 := by
      funext x; simp [bern3]; ring
    simp only [Fin.mk_one] at this ⊢
    rw [this, integral_add, integral_sub, integral_const_mul, integral_const_mul,
      integral_const_mul]
    · norm_num [integral_pow, integral_id]
    all_goals exact (by fun_prop : Continuous _).intervalIntegrable _ _
  · have : (fun x : ℝ => bern3 2 x) = fun x => 3 * x ^ 2 - 3 * x ^ 3 := by
      funext x; simp [bern3]; ring
    simp only [Fin.reduceFinMk] at this ⊢
    rw [this, integral_sub, integral_const_mul, integral_const_mul]
    · norm_num [integral_pow, integral_id]
    all_goals exact (by fun_prop : Continuous _).intervalIntegrable _ _
  · have : (fun x : ℝ => bern3 3 x) = fun x => x ^ 3 := by
      funext x; simp [bern3]
    simp only [Fin.reduceFinMk] at this ⊢
    rw [this]
    norm_num [integral_pow]

theorem sum_bern3 (x : ℝ) : ∑ j, bern3 j x = 1 := by
  simp [Fin.sum_univ_four, bern3]; ring

theorem bern3_nonneg (j : Fin 4) {x : ℝ} (h0 : 0 ≤ x) (h1 : x ≤ 1) : 0 ≤ bern3 j x := by
  have : 0 ≤ 1 - x := by linarith
  unfold bern3; positivity

theorem continuous_bern3 (j : Fin 4) : Continuous (bern3 j) := by
  unfold bern3; fun_prop

/-- Bernstein weights of span `s` (span length `h`). -/
noncomputable def bernSpan (h : ℝ) (s : ℕ) (j : Fin 4) (t : ℝ) : ℝ := bern3 j (t / h - s)

/-- The cubic Bernstein weights satisfy the fields `B_nonneg`, `B_sum`, `B_cont`, `B_int` of
`Feasible`. -/
theorem bernSpan_props (C : Consts) (hh : 0 < C.h) :
    (∀ s : ℕ, ∀ t ∈ C.span s, ∀ j, 0 ≤ bernSpan C.h s j t) ∧
    (∀ s : ℕ, ∀ t, ∑ j, bernSpan C.h s j t = 1) ∧
    (∀ s : ℕ, ∀ j, Continuous (bernSpan C.h s j)) ∧
    (∀ s : ℕ, ∀ j, ∫ t in (s * C.h)..((s + 1) * C.h), bernSpan C.h s j t = C.h / 4) := by
  refine ⟨fun s t ht j => ?_, fun s t => sum_bern3 _, fun s j => ?_, fun s j => ?_⟩
  · apply bern3_nonneg
    · rw [sub_nonneg, le_div_iff₀ hh]; exact ht.1
    · rw [sub_le_iff_le_add, div_le_iff₀ hh, add_comm]; exact ht.2
  · unfold bernSpan; exact (continuous_bern3 j).comp (by fun_prop)
  · unfold bernSpan
    rw [integral_comp_div_sub (f := bern3 j) hh.ne', mul_div_assoc, mul_div_assoc,
      div_self hh.ne', mul_one, mul_one, sub_self, add_sub_cancel_left, integral_bern3,
      smul_eq_mul]
    ring

end LcvxObstruction.Soundness
