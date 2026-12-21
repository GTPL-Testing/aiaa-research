import LcvxObstruction.Soundness.Vec

/-!
# Soundness of CoP-SOCP: uniqueness of the attitude solution (Gronwall)

Paper `aiaa-2027-algorithm/main.tex`, proof of Theorem `thm:sound`, end of Step 1: "the right-hand
sides of Eqs. `eom` are locally Lipschitz in the state, so the solution is unique".

For a given thrust history `T` and a given scalar `μ` (below, `μ = -1/(m ε)`), the attitude
equations `ḃ = Ω × b`, `Ω̇ = μ (b × T)` have a right-hand side that is bilinear in `(b, Ω)`, so
Lipschitz on every ball. Two solutions continuous on `[0, t_f]` are bounded there (compactness);
on a ball containing both, Mathlib's `ODE_solution_unique_of_mem_Icc_right` (Gronwall) applies.
Solutions are understood with right derivatives (`HasDerivWithinAt … (Ici t) t` on `[0, t_f)`) and
continuity on `[0, t_f]`, the weakest notion that Mathlib's uniqueness theorem accepts.
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)
open Set Metric

namespace LcvxObstruction.Soundness

/-- Right-hand side of the attitude equations on the state `(b, Ω)`. -/
noncomputable def attRhs (μ : ℝ → ℝ) (T : ℝ → E3) (t : ℝ) (x : E3 × E3) : E3 × E3 :=
  (cross3 x.2 x.1, μ t • cross3 x.1 (T t))

theorem attRhs_lipschitz {μ : ℝ → ℝ} {T : ℝ → E3} {t R Mb Tb : ℝ} (hR : 0 ≤ R)
    (hμ : |μ t| ≤ Mb) (hT : ‖T t‖ ≤ Tb) :
    LipschitzOnWith (Real.toNNReal (2 * R + Mb * Tb)) (attRhs μ T t) (closedBall 0 R) := by
  apply LipschitzOnWith.of_dist_le'
  intro x hx y hy
  rw [mem_closedBall, dist_zero_right] at hx hy
  have hx1 : ‖x.1‖ ≤ R := le_trans (norm_fst_le x) hx
  have hy2 : ‖y.2‖ ≤ R := le_trans (norm_snd_le y) hy
  have hd1 : ‖x.1 - y.1‖ ≤ dist x y := by
    rw [← dist_eq_norm, Prod.dist_eq]; exact le_max_left _ _
  have hd2 : ‖x.2 - y.2‖ ≤ dist x y := by
    rw [← dist_eq_norm, Prod.dist_eq]; exact le_max_right _ _
  have hMb : 0 ≤ Mb := le_trans (abs_nonneg _) hμ
  have hTb : 0 ≤ Tb := le_trans (norm_nonneg _) hT
  have hd0 : 0 ≤ dist x y := dist_nonneg
  rw [Prod.dist_eq, max_le_iff]
  simp only [attRhs]
  constructor
  · rw [dist_eq_norm (cross3 x.2 x.1)]
    have e : cross3 x.2 x.1 - cross3 y.2 y.1 = cross3 (x.2 - y.2) x.1 + cross3 y.2 (x.1 - y.1) := by
      rw [cross3_sub_left, cross3_sub_right]; abel
    rw [e]
    refine le_trans (norm_add_le _ _) ?_
    refine le_trans (add_le_add (norm_cross3_le _ _) (norm_cross3_le _ _)) ?_
    have := mul_le_mul hd2 hx1 (norm_nonneg _) hd0
    have := mul_le_mul hy2 hd1 (norm_nonneg _) hR
    nlinarith [mul_nonneg hMb hTb]
  · rw [dist_eq_norm (μ t • cross3 x.1 (T t)), ← smul_sub, ← cross3_sub_left, norm_smul,
      Real.norm_eq_abs]
    have h1 := norm_cross3_le (x.1 - y.1) (T t)
    have h2 : |μ t| * ‖cross3 (x.1 - y.1) (T t)‖ ≤ Mb * (dist x y * Tb) :=
      mul_le_mul hμ (le_trans h1 (mul_le_mul hd1 hT (norm_nonneg _) hd0)) (norm_nonneg _) hMb
    nlinarith [mul_nonneg hR hd0]

/-- **Uniqueness of the attitude motion.** Two solutions of `ḃ = Ω × b`, `Ω̇ = μ(t) (b × T(t))`
on `[0, t_f]` with the same initial value coincide, provided `μ` and `T` are bounded on
`[0, t_f)`. -/
theorem attitude_unique {μ : ℝ → ℝ} {T : ℝ → E3} {tf Mb Tb : ℝ}
    (hμ : ∀ t ∈ Ico 0 tf, |μ t| ≤ Mb) (hT : ∀ t ∈ Ico 0 tf, ‖T t‖ ≤ Tb)
    {b Ω b' Ω' : ℝ → E3}
    (hb : ContinuousOn b (Icc 0 tf)) (hΩ : ContinuousOn Ω (Icc 0 tf))
    (hb' : ContinuousOn b' (Icc 0 tf)) (hΩ' : ContinuousOn Ω' (Icc 0 tf))
    (db : ∀ t ∈ Ico 0 tf, HasDerivWithinAt b (cross3 (Ω t) (b t)) (Ici t) t)
    (dΩ : ∀ t ∈ Ico 0 tf, HasDerivWithinAt Ω (μ t • cross3 (b t) (T t)) (Ici t) t)
    (db' : ∀ t ∈ Ico 0 tf, HasDerivWithinAt b' (cross3 (Ω' t) (b' t)) (Ici t) t)
    (dΩ' : ∀ t ∈ Ico 0 tf, HasDerivWithinAt Ω' (μ t • cross3 (b' t) (T t)) (Ici t) t)
    (h0 : b 0 = b' 0) (h0' : Ω 0 = Ω' 0) :
    EqOn b b' (Icc 0 tf) ∧ EqOn Ω Ω' (Icc 0 tf) := by
  set F : ℝ → E3 × E3 := fun t => (b t, Ω t)
  set F' : ℝ → E3 × E3 := fun t => (b' t, Ω' t)
  have hF : ContinuousOn F (Icc 0 tf) := hb.prodMk hΩ
  have hF' : ContinuousOn F' (Icc 0 tf) := hb'.prodMk hΩ'
  obtain ⟨C, hC⟩ := isCompact_Icc.exists_bound_of_continuousOn hF
  obtain ⟨C', hC'⟩ := isCompact_Icc.exists_bound_of_continuousOn hF'
  set R := max (max C C') 0
  have hR : 0 ≤ R := le_max_right _ _
  have hFs : ∀ t ∈ Ico 0 tf, F t ∈ closedBall (0 : E3 × E3) R := fun t ht => by
    rw [mem_closedBall, dist_zero_right]
    exact le_trans (hC t (Ico_subset_Icc_self ht)) (le_trans (le_max_left _ _) (le_max_left _ _))
  have hFs' : ∀ t ∈ Ico 0 tf, F' t ∈ closedBall (0 : E3 × E3) R := fun t ht => by
    rw [mem_closedBall, dist_zero_right]
    exact le_trans (hC' t (Ico_subset_Icc_self ht)) (le_trans (le_max_right _ _) (le_max_left _ _))
  have hv : ∀ t ∈ Ico 0 tf, LipschitzOnWith (Real.toNNReal (2 * R + Mb * Tb)) (attRhs μ T t)
      (closedBall 0 R) := fun t ht => attRhs_lipschitz hR (hμ t ht) (hT t ht)
  have hEq := ODE_solution_unique_of_mem_Icc_right (s := fun _ => closedBall (0 : E3 × E3) R)
    hv hF (fun t ht => (db t ht).prodMk (dΩ t ht)) hFs hF'
    (fun t ht => (db' t ht).prodMk (dΩ' t ht)) hFs' (by simp [F, F', h0, h0'])
  exact ⟨fun t ht => congrArg Prod.fst (hEq ht), fun t ht => congrArg Prod.snd (hEq ht)⟩

end LcvxObstruction.Soundness
