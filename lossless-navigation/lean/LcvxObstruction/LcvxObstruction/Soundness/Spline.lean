import LcvxObstruction.Soundness.Bernstein

/-!
# Soundness of CoP-SOCP: the hull identities for a piecewise quintic

Paper `aiaa-2027-algorithm/main.tex`, Section "Spline Parametrization", Eq. `hull`. If `y`
equals, on span `s = [t_s, t_s + h]` (`t_s = s h`), the quintic
`y(t) = Σᵢ (t - t_s)ⁱ cᵢ` (`i = 0 … 5`, `cᵢ ∈ ℝ³`), then on that span `u = ÿ + g₀ e_z`, `u̇`,
`ü` are polynomials of degree 3, 2, 1 in `x = (t - t_s)/h`, and their Bézier control points
raised to degree 3 (`bezier3`, linear in the `cᵢ`) are the control tuples `(U, U₁, U₂)ⱼ`:

* `splineU`, `splineU1`, `splineU2`: the tuples, explicitly;
* `sum_bern3_bezier3`: `Σⱼ Bⱼ(x) bezier3(a₀,a₁,a₂,a₃)ⱼ = a₀ + x a₁ + x² a₂ + x³ a₃`;
* `hull_of_quintic`: the three hull identities on the span, for any `y` that is differentiable
  four times on `ℝ` and equals the quintic on the closed span (the derivatives `y₁ … y₄` of `y` are
  pinned down on the span by uniqueness of one-sided derivatives on `[t_s, t_s + h]`).
-/

open scoped RealInnerProductSpace
open Set

namespace LcvxObstruction.Soundness

/-- Degree-3 Bézier control points of the cubic `a₀ + x a₁ + x² a₂ + x³ a₃`. -/
noncomputable def bezier3 (a0 a1 a2 a3 : E3) : Fin 4 → E3 :=
  ![a0, a0 + (1 / 3 : ℝ) • a1, a0 + (2 / 3 : ℝ) • a1 + (1 / 3 : ℝ) • a2, a0 + a1 + a2 + a3]

theorem sum_bern3_bezier3 (a0 a1 a2 a3 : E3) (x : ℝ) :
    ∑ j, bern3 j x • bezier3 a0 a1 a2 a3 j = a0 + x • a1 + x ^ 2 • a2 + x ^ 3 • a3 := by
  simp only [Fin.sum_univ_four, bern3, bezier3]
  simp
  module

/-- The quintic `Σᵢ (t - a)ⁱ cᵢ` and its first four derivatives. -/
noncomputable def quint0 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) : E3 :=
  c 0 + (t - a) • c 1 + (t - a) ^ 2 • c 2 + (t - a) ^ 3 • c 3 + (t - a) ^ 4 • c 4 +
    (t - a) ^ 5 • c 5
noncomputable def quint1 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) : E3 :=
  c 1 + (2 * (t - a)) • c 2 + (3 * (t - a) ^ 2) • c 3 + (4 * (t - a) ^ 3) • c 4 +
    (5 * (t - a) ^ 4) • c 5
noncomputable def quint2 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) : E3 :=
  (2 : ℝ) • c 2 + (6 * (t - a)) • c 3 + (12 * (t - a) ^ 2) • c 4 + (20 * (t - a) ^ 3) • c 5
noncomputable def quint3 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) : E3 :=
  (6 : ℝ) • c 3 + (24 * (t - a)) • c 4 + (60 * (t - a) ^ 2) • c 5
noncomputable def quint4 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) : E3 :=
  (24 : ℝ) • c 4 + (120 * (t - a)) • c 5

theorem hasDerivAt_powsmul (a : ℝ) (n : ℕ) (k : ℝ) (v : E3) (t : ℝ) :
    HasDerivAt (fun t => (k * (t - a) ^ (n + 1)) • v) ((k * ((n + 1) * (t - a) ^ n)) • v) t := by
  have h := (((hasDerivAt_id t).sub_const a).pow (n + 1)).const_mul k
  have h2 := h.smul_const v
  refine h2.congr_deriv ?_
  simp

theorem hasDerivAt_quint0 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) :
    HasDerivAt (quint0 a c) (quint1 a c t) t := by
  have h := ((((((hasDerivAt_const t (c 0)).add (hasDerivAt_powsmul a 0 1 (c 1) t)).add
    (hasDerivAt_powsmul a 1 1 (c 2) t)).add (hasDerivAt_powsmul a 2 1 (c 3) t)).add
    (hasDerivAt_powsmul a 3 1 (c 4) t)).add (hasDerivAt_powsmul a 4 1 (c 5) t))
  have e : quint0 a c = fun t => c 0 + (1 * (t - a) ^ (0 + 1)) • c 1 +
      (1 * (t - a) ^ (1 + 1)) • c 2 + (1 * (t - a) ^ (2 + 1)) • c 3 +
      (1 * (t - a) ^ (3 + 1)) • c 4 + (1 * (t - a) ^ (4 + 1)) • c 5 := by
    funext t; simp [quint0]
  rw [e]
  refine h.congr_deriv ?_
  simp only [quint1]; push_cast; module

theorem hasDerivAt_quint1 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) :
    HasDerivAt (quint1 a c) (quint2 a c t) t := by
  have h := (((((hasDerivAt_const t (c 1)).add (hasDerivAt_powsmul a 0 2 (c 2) t)).add
    (hasDerivAt_powsmul a 1 3 (c 3) t)).add (hasDerivAt_powsmul a 2 4 (c 4) t)).add
    (hasDerivAt_powsmul a 3 5 (c 5) t))
  have e : quint1 a c = fun t => c 1 + (2 * (t - a) ^ (0 + 1)) • c 2 +
      (3 * (t - a) ^ (1 + 1)) • c 3 + (4 * (t - a) ^ (2 + 1)) • c 4 +
      (5 * (t - a) ^ (3 + 1)) • c 5 := by
    funext t; simp [quint1]
  rw [e]
  refine h.congr_deriv ?_
  simp only [quint2]; push_cast; module

theorem hasDerivAt_quint2 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) :
    HasDerivAt (quint2 a c) (quint3 a c t) t := by
  have h := ((((hasDerivAt_const t ((2 : ℝ) • c 2)).add (hasDerivAt_powsmul a 0 6 (c 3) t)).add
    (hasDerivAt_powsmul a 1 12 (c 4) t)).add (hasDerivAt_powsmul a 2 20 (c 5) t))
  have e : quint2 a c = fun t => (2 : ℝ) • c 2 + (6 * (t - a) ^ (0 + 1)) • c 3 +
      (12 * (t - a) ^ (1 + 1)) • c 4 + (20 * (t - a) ^ (2 + 1)) • c 5 := by
    funext t; simp [quint2]
  rw [e]
  refine h.congr_deriv ?_
  simp only [quint3]; push_cast; module

theorem hasDerivAt_quint3 (a : ℝ) (c : Fin 6 → E3) (t : ℝ) :
    HasDerivAt (quint3 a c) (quint4 a c t) t := by
  have h := (((hasDerivAt_const t ((6 : ℝ) • c 3)).add (hasDerivAt_powsmul a 0 24 (c 4) t)).add
    (hasDerivAt_powsmul a 1 60 (c 5) t))
  have e : quint3 a c = fun t => (6 : ℝ) • c 3 + (24 * (t - a) ^ (0 + 1)) • c 4 +
      (60 * (t - a) ^ (1 + 1)) • c 5 := by
    funext t; simp [quint3]
  rw [e]
  refine h.congr_deriv ?_
  simp only [quint4]; push_cast; module

/-- Equal functions on `[a, b]` (`a < b`) have equal derivatives there. -/
theorem eqOn_deriv_of_eqOn {f g f' g' : ℝ → E3} {a b : ℝ} (hab : a < b)
    (hf : ∀ t, HasDerivAt f (f' t) t) (hg : ∀ t, HasDerivAt g (g' t) t)
    (h : EqOn f g (Icc a b)) : EqOn f' g' (Icc a b) := fun t ht =>
  (uniqueDiffOn_Icc hab t ht).eq_deriv _ (hf t).hasDerivWithinAt
    ((hg t).hasDerivWithinAt.congr (fun _ hx => h hx) (h ht))

/-- Control tuples of span `s` for the quintic with coefficients `c` (in powers of `t - s h`):
`u = (2c₂ + g₀ e_z) + x (6h c₃) + x² (12h² c₄) + x³ (20h³ c₅)`, `x = (t - s h)/h`. -/
noncomputable def splineU (g₀ h : ℝ) (c : Fin 6 → E3) : Fin 4 → E3 :=
  bezier3 ((2 : ℝ) • c 2 + g₀ • ez) ((6 * h) • c 3) ((12 * h ^ 2) • c 4) ((20 * h ^ 3) • c 5)
/-- `u̇ = 6c₃ + x (24h c₄) + x² (60h² c₅)`, raised to degree 3. -/
noncomputable def splineU1 (h : ℝ) (c : Fin 6 → E3) : Fin 4 → E3 :=
  bezier3 ((6 : ℝ) • c 3) ((24 * h) • c 4) ((60 * h ^ 2) • c 5) 0
/-- `ü = 24c₄ + x (120h c₅)`, raised to degree 3. -/
noncomputable def splineU2 (h : ℝ) (c : Fin 6 → E3) : Fin 4 → E3 :=
  bezier3 ((24 : ℝ) • c 4) ((120 * h) • c 5) 0 0

/-- **Eq. `hull` for a piecewise quintic.** If `y` (with derivatives `y₁ … y₄` on `ℝ`) equals the
quintic with coefficients `c` on span `s`, then on that span `(u, u̇, ü)` are the cubic-Bernstein
combinations of `splineU`, `splineU1`, `splineU2`. -/
theorem hull_of_quintic {g₀ h : ℝ} (hh : 0 < h) {s : ℕ} {c : Fin 6 → E3}
    {y y1 y2 y3 y4 : ℝ → E3}
    (dy : ∀ t, HasDerivAt y (y1 t) t) (dy1 : ∀ t, HasDerivAt y1 (y2 t) t)
    (dy2 : ∀ t, HasDerivAt y2 (y3 t) t) (dy3 : ∀ t, HasDerivAt y3 (y4 t) t)
    (hpoly : EqOn y (quint0 (s * h) c) (Icc (s * h) ((s + 1) * h))) {t : ℝ}
    (ht : t ∈ Icc ((s : ℝ) * h) ((s + 1) * h)) :
    y2 t + g₀ • ez = ∑ j, bernSpan h s j t • splineU g₀ h c j ∧
    y3 t = ∑ j, bernSpan h s j t • splineU1 h c j ∧
    y4 t = ∑ j, bernSpan h s j t • splineU2 h c j := by
  have hab : (s : ℝ) * h < (s + 1) * h := by nlinarith
  have e1 := eqOn_deriv_of_eqOn hab dy (hasDerivAt_quint0 _ c) hpoly
  have e2 := eqOn_deriv_of_eqOn hab dy1 (hasDerivAt_quint1 _ c) e1
  have e3 := eqOn_deriv_of_eqOn hab dy2 (hasDerivAt_quint2 _ c) e2
  have e4 := eqOn_deriv_of_eqOn hab dy3 (hasDerivAt_quint3 _ c) e3
  set x := t / h - s with hx
  have htx : t - s * h = h * x := by rw [hx]; field_simp
  simp only [bernSpan, splineU, splineU1, splineU2, sum_bern3_bezier3, ← hx]
  refine ⟨?_, ?_, ?_⟩
  · rw [e2 ht, quint2, htx]; module
  · rw [e3 ht, quint3, htx]; module
  · rw [e4 ht, quint4, htx]; module

end LcvxObstruction.Soundness
