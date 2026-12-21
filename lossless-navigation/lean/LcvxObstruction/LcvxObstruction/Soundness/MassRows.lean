import Mathlib

/-!
# Soundness of CoP-SOCP, Step 5: chord and tangent of `e^{-z}`

Paper `aiaa-2027-algorithm/main.tex`, Eqs. `mass` and `z`, proof of Theorem `thm:sound`, Step 5
(math/10 Lemma 6). `e^{-z}` is decreasing and convex, so a chord lies above it on its interval and a
tangent lies below it everywhere.

* `chordExp zmin zmax z` is the chord of `e^{-z}` through `zmin`, `zmax`; `exp_neg_le_chordExp`;
* `tangentExp zh z = e^{-zh} (1 - (z - zh))` is the tangent at `zh`; `tangentExp_le_exp_neg`.
-/

namespace LcvxObstruction.Soundness

/-- The chord `c_s` of `e^{-z}` on `[zmin, zmax]`. -/
noncomputable def chordExp (zmin zmax z : ℝ) : ℝ :=
  Real.exp (-zmin) + (Real.exp (-zmax) - Real.exp (-zmin)) / (zmax - zmin) * (z - zmin)

/-- The tangent `τ_s` of `e^{-z}` at `zh`. -/
noncomputable def tangentExp (zh z : ℝ) : ℝ := Real.exp (-zh) * (1 - (z - zh))

/-- A chord of the convex function `e^{-z}` lies above it on its interval. -/
theorem exp_neg_le_chordExp {zmin zmax z : ℝ} (hlt : zmin < zmax) (h1 : zmin ≤ z)
    (h2 : z ≤ zmax) : Real.exp (-z) ≤ chordExp zmin zmax z := by
  have hd : 0 < zmax - zmin := sub_pos.2 hlt
  set lam := (z - zmin) / (zmax - zmin) with hlam
  have hl0 : 0 ≤ lam := div_nonneg (sub_nonneg.2 h1) hd.le
  have hl1 : lam ≤ 1 := (div_le_one hd).2 (by linarith)
  have hz : -z = (1 - lam) • (-zmin) + lam • (-zmax) := by
    simp only [smul_eq_mul, hlam]; field_simp; ring
  have hc := convexOn_exp.2 (Set.mem_univ (-zmin)) (Set.mem_univ (-zmax)) (sub_nonneg.2 hl1) hl0
    (by ring)
  rw [← hz] at hc
  simp only [smul_eq_mul] at hc
  refine le_trans hc (le_of_eq ?_)
  rw [chordExp, hlam]; field_simp; ring

/-- A tangent of `e^{-z}` lies below it. -/
theorem tangentExp_le_exp_neg (zh z : ℝ) : tangentExp zh z ≤ Real.exp (-z) := by
  have h := Real.add_one_le_exp (-(z - zh))
  have e : Real.exp (-z) = Real.exp (-zh) * Real.exp (-(z - zh)) := by
    rw [← Real.exp_add]; ring_nf
  rw [e, tangentExp]
  exact mul_le_mul_of_nonneg_left (by linarith) (Real.exp_pos _).le

end LcvxObstruction.Soundness
