import Mathlib

set_option linter.style.longLine false
set_option linter.unusedVariables false

/-!
# TVC-1 reduction: integration bookkeeping, moment (Minkowski) and bathtub lemmas

* `BM tf f`: `f` is a.e.-strongly measurable on `[0, tf]` and bounded there; closed under `+`, `-`,
  `*`, `|·|`, `max · 0`, constants, piecewise definition at a switch time; implies integrability.
* `sq_add_sq_integral_le` (**2D Minkowski**, math/06 §4.4): `(∫ φ x₀)² + (∫ φ x₁)² ≤ (∫ |φ| √(x₀² + x₁²))²`
  (separability: the moment of the vector tilt is bounded by the scalar bound).
* `bathtub_pointwise` (**§4.7, LP duality form of the bathtub principle**): for `0 ≤ D ≤ D_max`
  and any `θ`, `σ D ≤ θ ω D + max(σ - θ ω, 0) D_max`.
-/

open MeasureTheory Set Real

namespace LcvxObstruction.TVC

/-- Bounded and a.e.-strongly measurable on `[0, tf]`. -/
def BM (tf : ℝ) (f : ℝ → ℝ) : Prop :=
  AEStronglyMeasurable f (volume.restrict (Icc 0 tf)) ∧ ∃ M, ∀ s ∈ Icc 0 tf, |f s| ≤ M

namespace BM

variable {tf : ℝ} {f g : ℝ → ℝ}

theorem integrableOn (hf : BM tf f) : IntegrableOn f (Icc 0 tf) := by
  obtain ⟨hm, M, hM⟩ := hf
  have h := Measure.integrableOn_of_bounded (μ := volume.restrict (Icc 0 tf)) (s := univ)
    (by simp [Measure.restrict_apply, measure_Icc_lt_top.ne]) hm (M := M)
    (by rw [Measure.restrict_univ]; exact ae_restrict_of_forall_mem measurableSet_Icc hM)
  exact integrableOn_univ.1 h

theorem bound (hf : BM tf f) : ∃ M, 0 ≤ M ∧ ∀ s ∈ Icc 0 tf, |f s| ≤ M := by
  obtain ⟨-, M, hM⟩ := hf
  exact ⟨max M 0, le_max_right _ _, fun s hs => (hM s hs).trans (le_max_left _ _)⟩

theorem const (c : ℝ) : BM tf (fun _ => c) := ⟨aestronglyMeasurable_const, |c|, fun _ _ => le_rfl⟩

theorem add (hf : BM tf f) (hg : BM tf g) : BM tf (fun s => f s + g s) := by
  obtain ⟨M, -, hM⟩ := hf.bound; obtain ⟨N, -, hN⟩ := hg.bound
  exact ⟨hf.1.add hg.1, M + N, fun s hs => (abs_add_le _ _).trans (add_le_add (hM s hs) (hN s hs))⟩

theorem neg (hf : BM tf f) : BM tf (fun s => -f s) := by
  obtain ⟨M, -, hM⟩ := hf.bound
  exact ⟨hf.1.neg, M, fun s hs => by rw [abs_neg]; exact hM s hs⟩

theorem sub (hf : BM tf f) (hg : BM tf g) : BM tf (fun s => f s - g s) := by
  simpa [sub_eq_add_neg] using hf.add hg.neg

theorem mul (hf : BM tf f) (hg : BM tf g) : BM tf (fun s => f s * g s) := by
  obtain ⟨M, hM0, hM⟩ := hf.bound; obtain ⟨N, hN0, hN⟩ := hg.bound
  exact ⟨hf.1.mul hg.1, M * N, fun s hs => by
    rw [abs_mul]; exact mul_le_mul (hM s hs) (hN s hs) (abs_nonneg _) hM0⟩

theorem abs (hf : BM tf f) : BM tf (fun s => |f s|) := by
  obtain ⟨M, -, hM⟩ := hf.bound
  exact ⟨hf.1.norm, M, fun s hs => by rw [abs_abs]; exact hM s hs⟩

theorem max0 (hf : BM tf f) : BM tf (fun s => max (f s) 0) := by
  obtain ⟨M, hM0, hM⟩ := hf.bound
  refine ⟨hf.1.sup aestronglyMeasurable_const, M, fun s hs => ?_⟩
  rw [abs_le]; constructor
  · linarith [le_max_right (f s) 0]
  · exact max_le ((le_abs_self _).trans (hM s hs)) hM0

theorem pow2 (hf : BM tf f) : BM tf (fun s => f s ^ 2) := by
  simpa [sq] using hf.mul hf

theorem congr (hf : BM tf f) (h : ∀ s ∈ Icc 0 tf, f s = g s) : BM tf g := by
  obtain ⟨M, -, hM⟩ := hf.bound
  refine ⟨hf.1.congr ?_, M, fun s hs => by rw [← h s hs]; exact hM s hs⟩
  exact (ae_restrict_iff' measurableSet_Icc).2 (ae_of_all _ h)

theorem ite (c : ℝ) (hf : BM tf f) (hg : BM tf g) : BM tf (fun s => if s ≤ c then f s else g s) := by
  obtain ⟨M, -, hM⟩ := hf.bound; obtain ⟨N, -, hN⟩ := hg.bound
  refine ⟨?_, max M N, fun s hs => ?_⟩
  · have : (fun s => if s ≤ c then f s else g s) = (Iic c).piecewise f g := by
      funext s; simp [Set.piecewise, Set.mem_Iic]
    rw [this]
    exact AEStronglyMeasurable.piecewise measurableSet_Iic.nullMeasurableSet
      (hf.1.restrict) (hg.1.restrict)
  · show |(if s ≤ c then f s else g s)| ≤ _
    split_ifs
    · exact (hM s hs).trans (le_max_left _ _)
    · exact (hN s hs).trans (le_max_right _ _)

theorem of_continuousOn (hf : ContinuousOn f (Icc 0 tf)) : BM tf f := by
  obtain ⟨M, hM⟩ := isCompact_Icc.exists_bound_of_continuousOn hf
  exact ⟨hf.aestronglyMeasurable measurableSet_Icc, M, fun s hs => by
    rw [← Real.norm_eq_abs]; exact hM s hs⟩

theorem of_measurable (hf : Measurable f) {M : ℝ} (hM : ∀ s ∈ Icc 0 tf, |f s| ≤ M) : BM tf f :=
  ⟨hf.aestronglyMeasurable, M, hM⟩

end BM

/-- **2D Minkowski for integrals** (math/06 §4.4, separability of the moment bound):
`(∫ φ x₀)² + (∫ φ x₁)² ≤ (∫ |φ| √(x₀² + x₁²))²`. -/
theorem sq_add_sq_integral_le {S : Set ℝ} {φ x0 x1 : ℝ → ℝ}
    (h0 : IntegrableOn (fun s => φ s * x0 s) S) (h1 : IntegrableOn (fun s => φ s * x1 s) S)
    (hK : IntegrableOn (fun s => |φ s| * √(x0 s ^ 2 + x1 s ^ 2)) S) :
    (∫ s in S, φ s * x0 s) ^ 2 + (∫ s in S, φ s * x1 s) ^ 2 ≤
      (∫ s in S, |φ s| * √(x0 s ^ 2 + x1 s ^ 2)) ^ 2 := by
  set a := ∫ s in S, φ s * x0 s
  set b := ∫ s in S, φ s * x1 s
  set K := ∫ s in S, |φ s| * √(x0 s ^ 2 + x1 s ^ 2)
  have hK0 : 0 ≤ K := integral_nonneg fun s => by positivity
  have hr : 0 ≤ √(a ^ 2 + b ^ 2) := Real.sqrt_nonneg _
  have key : a ^ 2 + b ^ 2 ≤ √(a ^ 2 + b ^ 2) * K := by
    have hfun : (fun s => φ s * (a * x0 s + b * x1 s)) =
        fun s => a * (φ s * x0 s) + b * (φ s * x1 s) := by funext s; ring
    have e : a ^ 2 + b ^ 2 = ∫ s in S, φ s * (a * x0 s + b * x1 s) := by
      rw [hfun, integral_add (h0.const_mul a) (h1.const_mul b), integral_const_mul,
        integral_const_mul]; ring
    have hint : IntegrableOn (fun s => φ s * (a * x0 s + b * x1 s)) S := by
      rw [hfun]; exact (h0.const_mul a).add (h1.const_mul b)
    have pt : ∀ s, φ s * (a * x0 s + b * x1 s) ≤
        √(a ^ 2 + b ^ 2) * (|φ s| * √(x0 s ^ 2 + x1 s ^ 2)) := by
      intro s
      have hcs : |a * x0 s + b * x1 s| ≤ √(a ^ 2 + b ^ 2) * √(x0 s ^ 2 + x1 s ^ 2) := by
        rw [← Real.sqrt_mul (by positivity)]
        apply Real.abs_le_sqrt
        nlinarith [sq_nonneg (a * x1 s - b * x0 s)]
      calc φ s * (a * x0 s + b * x1 s) ≤ |φ s * (a * x0 s + b * x1 s)| := le_abs_self _
        _ = |φ s| * |a * x0 s + b * x1 s| := abs_mul _ _
        _ ≤ |φ s| * (√(a ^ 2 + b ^ 2) * √(x0 s ^ 2 + x1 s ^ 2)) :=
          mul_le_mul_of_nonneg_left hcs (abs_nonneg _)
        _ = √(a ^ 2 + b ^ 2) * (|φ s| * √(x0 s ^ 2 + x1 s ^ 2)) := by ring
    have step : ∫ s in S, φ s * (a * x0 s + b * x1 s) ≤
        ∫ s in S, √(a ^ 2 + b ^ 2) * (|φ s| * √(x0 s ^ 2 + x1 s ^ 2)) := by
      refine integral_mono hint (hK.const_mul _) fun s => ?_
      exact pt s
    rw [integral_const_mul] at step
    linarith
  have hsq : √(a ^ 2 + b ^ 2) ^ 2 = a ^ 2 + b ^ 2 := Real.sq_sqrt (by positivity)
  rcases eq_or_lt_of_le hr with h | h
  · rw [← h] at hsq; rw [← hsq]; nlinarith
  · have : √(a ^ 2 + b ^ 2) ≤ K := by
      by_contra hc; push Not at hc
      have := mul_lt_mul_of_pos_left hc h
      nlinarith
    rw [← hsq]; exact pow_le_pow_left₀ hr this 2

/-- **Bathtub principle, LP-duality form** (math/06 §4.7; the rigorous form of `moment_check.py`):
for `0 ≤ D ≤ D_max` and any `θ`, `σ D ≤ θ ω D + max(σ - θ ω, 0) D_max`. -/
theorem bathtub_pointwise {σ ω θ D Dmax : ℝ} (hD0 : 0 ≤ D) (hD : D ≤ Dmax) :
    σ * D ≤ θ * ω * D + max (σ - θ * ω) 0 * Dmax := by
  have h1 : (σ - θ * ω) * D ≤ max (σ - θ * ω) 0 * D :=
    mul_le_mul_of_nonneg_right (le_max_left _ _) hD0
  have h2 : max (σ - θ * ω) 0 * D ≤ max (σ - θ * ω) 0 * Dmax :=
    mul_le_mul_of_nonneg_left hD (le_max_right _ _)
  nlinarith

end LcvxObstruction.TVC
