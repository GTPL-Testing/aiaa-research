import LcvxObstruction.Soundness.Pointwise

/-!
# Soundness of CoP-SOCP, Step 4: every instant (convex hull)

Paper `aiaa-2027-algorithm/main.tex`, proof of Theorem `thm:sound`, Step 4 (math/10 Lemma 5).

* `rowSet θ δ ε φ ℓb ⊆ E3 × E3 × E3 × ℝ × ℝ × ℝ × ℝ` is the set of tuples
  `(U, U₁, U₂, q, k, G, σ)` satisfying the rows `tilt`, `gimbal`, `sigma` (`Rows`).
* `convex_rowSet`: it is convex (for `0 ≤ θ < π/2`, `ε ≥ 0`, `ℓ_b > 0`). The `sigma` row by itself
  is not convex in `(U, q)` for `q < 0`; convexity uses `q ≥ 0`, which the row `‖U₁‖² ≤ q p`,
  `p ≥ ℓ_b > 0` implies.
* `rows_combo`: a convex combination (nonnegative weights summing to one, e.g. the cubic
  Bernstein weights of a span) of tuples satisfying the rows satisfies the rows.
* `le_combo`, `combo_le`: the same for the half-planes `p ≥ c`, `σ ≤ d` with constant `c`, `d`
  (the mass rows, Eq. `mass`, once the feasible point is fixed: independent check point 2).
-/

open scoped RealInnerProductSpace

namespace LcvxObstruction.Soundness

/-- Tuples `(U, U₁, U₂, q, k, G, σ)`. -/
abbrev Tuple := E3 × E3 × E3 × ℝ × ℝ × ℝ × ℝ

/-- The set cut out by the rows `tilt`, `gimbal`, `sigma`. -/
def rowSet (θ δ ε φ ℓb : ℝ) : Set Tuple :=
  {x | Rows θ δ ε φ ℓb x.1 x.2.1 x.2.2.1 x.2.2.2.1 x.2.2.2.2.1 x.2.2.2.2.2.1 x.2.2.2.2.2.2}

/-- Minkowski in `ℝ²`. -/
theorem sqrt_sq_add_sq_add_le (x1 y1 x2 y2 : ℝ) :
    √((x1 + x2) ^ 2 + (y1 + y2) ^ 2) ≤ √(x1 ^ 2 + y1 ^ 2) + √(x2 ^ 2 + y2 ^ 2) := by
  rw [Real.sqrt_le_iff]
  refine ⟨by positivity, ?_⟩
  have h1 := Real.sq_sqrt (by positivity : (0 : ℝ) ≤ x1 ^ 2 + y1 ^ 2)
  have h2 := Real.sq_sqrt (by positivity : (0 : ℝ) ≤ x2 ^ 2 + y2 ^ 2)
  have hcs : |x1 * x2 + y1 * y2| ≤ √(x1 ^ 2 + y1 ^ 2) * √(x2 ^ 2 + y2 ^ 2) := by
    rw [← Real.sqrt_mul (by positivity)]
    apply Real.abs_le_sqrt
    nlinarith [sq_nonneg (x1 * y2 - x2 * y1)]
  have := le_abs_self (x1 * x2 + y1 * y2)
  nlinarith

theorem sqrt_sq_add_sq_smul {c : ℝ} (hc : 0 ≤ c) (x y : ℝ) :
    √((c * x) ^ 2 + (c * y) ^ 2) = c * √(x ^ 2 + y ^ 2) := by
  rw [show (c * x) ^ 2 + (c * y) ^ 2 = c ^ 2 * (x ^ 2 + y ^ 2) by ring, Real.sqrt_mul (sq_nonneg c),
    Real.sqrt_sq hc]

theorem sqrt_sq_add_sq_mono {x x' y : ℝ} (hx : 0 ≤ x) (hxx : x ≤ x') :
    √(x ^ 2 + y ^ 2) ≤ √(x' ^ 2 + y ^ 2) := by
  apply Real.sqrt_le_sqrt
  have := pow_le_pow_left₀ hx hxx 2
  linarith

/-- The rotated cone `‖x‖² ≤ q p` (with `p > 0`) is convex. -/
theorem rotcone_combo {a b A B q q' p p' : ℝ} (ha : 0 ≤ a) (hb : 0 ≤ b) (hA : 0 ≤ A) (hB : 0 ≤ B)
    (hp : 0 < p) (hp' : 0 < p') (h1 : A ^ 2 ≤ q * p) (h2 : B ^ 2 ≤ q' * p') :
    (a * A + b * B) ^ 2 ≤ (a * q + b * q') * (a * p + b * p') := by
  have hq : 0 ≤ q := by
    by_contra hq; rw [not_le] at hq; nlinarith [sq_nonneg A]
  have hq' : 0 ≤ q' := by
    by_contra hq; rw [not_le] at hq; nlinarith [sq_nonneg B]
  set X := q * p' with hX
  set Y := q' * p with hY
  have hXY : (A * B) ^ 2 ≤ X * Y := by
    rw [mul_pow]
    calc A ^ 2 * B ^ 2 ≤ (q * p) * (q' * p') :=
          mul_le_mul h1 h2 (sq_nonneg _) (by positivity)
      _ = X * Y := by rw [hX, hY]; ring
  have hX0 : 0 ≤ X := by positivity
  have hY0 : 0 ≤ Y := by positivity
  have h2AB : 2 * (A * B) ≤ X + Y := by
    have : (2 * (A * B)) ^ 2 ≤ (X + Y) ^ 2 := by nlinarith [sq_nonneg (X - Y)]
    exact (pow_le_pow_iff_left₀ (by positivity) (by positivity) two_ne_zero).1 this
  have e : (a * q + b * q') * (a * p + b * p') = a ^ 2 * (q * p) + a * b * (X + Y)
      + b ^ 2 * (q' * p') := by rw [hX, hY]; ring
  rw [e]
  have hab : 0 ≤ a * b := mul_nonneg ha hb
  nlinarith [mul_le_mul_of_nonneg_left h1 (sq_nonneg a), mul_le_mul_of_nonneg_left h2 (sq_nonneg b),
    mul_le_mul_of_nonneg_left h2AB hab]

/-- **Step 4, the convex set.** The rows `tilt`, `gimbal`, `sigma` cut out a convex set. -/
theorem convex_rowSet {θ δ ε φ ℓb : ℝ} (hℓ : 0 < ℓb) (hε : 0 ≤ ε) (hθ0 : 0 ≤ θ)
    (hθ : θ < Real.pi / 2) : Convex ℝ (rowSet θ δ ε φ ℓb) := by
  rintro ⟨U, U1, U2, q, k, G, σ⟩ hx ⟨V, V1, V2, q', k', G', σ'⟩ hy a b ha hb hab
  simp only [rowSet, Set.mem_ofPred_eq] at hx hy ⊢
  simp only [Prod.smul_mk, Prod.mk_add_mk, smul_eq_mul]
  have hs : 0 ≤ Real.sin θ := Real.sin_nonneg_of_nonneg_of_le_pi hθ0 (by linarith)
  have hpU : 0 < ⟪ez, U⟫ := lt_of_lt_of_le hℓ hx.lower
  have hpV : 0 < ⟪ez, V⟫ := lt_of_lt_of_le hℓ hy.lower
  have hp : ⟪ez, a • U + b • V⟫ = a * ⟪ez, U⟫ + b * ⟪ez, V⟫ := by
    rw [inner_add_right, real_inner_smul_right, real_inner_smul_right]
  have hq : 0 ≤ q := by
    have := hx.rate; by_contra h; rw [not_le] at h; nlinarith [sq_nonneg ‖U1‖]
  have hq' : 0 ≤ q' := by
    have := hy.rate; by_contra h; rw [not_le] at h; nlinarith [sq_nonneg ‖V1‖]
  constructor
  · -- tilt
    rw [proj_add, proj_smul, proj_smul, hp]
    refine le_trans (norm_add_le _ _) ?_
    rw [norm_smul, norm_smul, Real.norm_eq_abs, Real.norm_eq_abs, abs_of_nonneg ha,
      abs_of_nonneg hb]
    nlinarith [mul_le_mul_of_nonneg_left hx.tilt ha, mul_le_mul_of_nonneg_left hy.tilt hb]
  · -- lower
    rw [hp]
    have : ℓb = a * ℓb + b * ℓb := by rw [← add_mul, hab, one_mul]
    rw [this]
    exact add_le_add (mul_le_mul_of_nonneg_left hx.lower ha) (mul_le_mul_of_nonneg_left hy.lower hb)
  · -- rate
    rw [hp]
    have hn : ‖a • U1 + b • V1‖ ≤ a * ‖U1‖ + b * ‖V1‖ := by
      refine le_trans (norm_add_le _ _) ?_
      rw [norm_smul, norm_smul, Real.norm_eq_abs, Real.norm_eq_abs, abs_of_nonneg ha,
        abs_of_nonneg hb]
    refine le_trans (pow_le_pow_left₀ (norm_nonneg _) hn 2) ?_
    exact rotcone_combo ha hb (norm_nonneg _) (norm_nonneg _) hpU hpV hx.rate hy.rate
  · -- accel
    have e : a • U2 + b • V2 - (a * k + b * k') • ez = a • (U2 - k • ez) + b • (V2 - k' • ez) := by
      rw [add_smul, smul_sub, smul_sub, smul_smul, smul_smul]; abel
    rw [e]
    have h1 : ‖a • (U2 - k • ez) + b • (V2 - k' • ez)‖ ≤
        a * ‖U2 - k • ez‖ + b * ‖V2 - k' • ez‖ := by
      refine le_trans (norm_add_le _ _) ?_
      rw [norm_smul, norm_smul, Real.norm_eq_abs, Real.norm_eq_abs, abs_of_nonneg ha,
        abs_of_nonneg hb]
    have h2 : |a * k + b * k'| ≤ a * |k| + b * |k'| := by
      refine le_trans (abs_add_le _ _) ?_
      rw [abs_mul, abs_mul, abs_of_nonneg ha, abs_of_nonneg hb]
    have h3 := mul_le_mul_of_nonneg_left h2 hs
    nlinarith [mul_le_mul_of_nonneg_left hx.accel ha, mul_le_mul_of_nonneg_left hy.accel hb]
  · -- gimbal
    rw [hp]
    have e : Real.tan δ * (2 * φ * (a * ⟪ez, U⟫ + b * ⟪ez, V⟫) - φ ^ 2) =
        a * (Real.tan δ * (2 * φ * ⟪ez, U⟫ - φ ^ 2)) +
          b * (Real.tan δ * (2 * φ * ⟪ez, V⟫ - φ ^ 2)) := by
      have : φ ^ 2 = a * φ ^ 2 + b * φ ^ 2 := by rw [← add_mul, hab, one_mul]
      conv_lhs => rw [this]
      ring
    rw [e]
    nlinarith [mul_le_mul_of_nonneg_left hx.gimbal ha, mul_le_mul_of_nonneg_left hy.gimbal hb]
  · -- sigma
    set X1 := ‖U‖ + ε * q / ℓb
    set X2 := ‖V‖ + ε * q' / ℓb
    have hX1 : 0 ≤ X1 := by positivity
    have hX2 : 0 ≤ X2 := by positivity
    have hn : ‖a • U + b • V‖ ≤ a * ‖U‖ + b * ‖V‖ := by
      refine le_trans (norm_add_le _ _) ?_
      rw [norm_smul, norm_smul, Real.norm_eq_abs, Real.norm_eq_abs, abs_of_nonneg ha,
        abs_of_nonneg hb]
    have hX : ‖a • U + b • V‖ + ε * (a * q + b * q') / ℓb ≤ a * X1 + b * X2 := by
      have : ε * (a * q + b * q') / ℓb = a * (ε * q / ℓb) + b * (ε * q' / ℓb) := by ring
      rw [this]; simp only [X1, X2]; nlinarith
    have hG : ε * (a * G + b * G') / ℓb = a * (ε * G / ℓb) + b * (ε * G' / ℓb) := by ring
    rw [hG]
    refine le_trans (sqrt_sq_add_sq_mono (by positivity) hX) ?_
    refine le_trans (sqrt_sq_add_sq_add_le _ _ _ _) ?_
    rw [sqrt_sq_add_sq_smul ha, sqrt_sq_add_sq_smul hb]
    nlinarith [mul_le_mul_of_nonneg_left hx.sigma ha, mul_le_mul_of_nonneg_left hy.sigma hb]

/-- **Step 4.** A convex combination of tuples satisfying the rows `tilt`, `gimbal`, `sigma`
satisfies them. With `w = (B₀(t), …, B₃(t))` the Bernstein weights of a span and `(U, U₁, U₂)ⱼ` its
control tuples, `Σⱼ wⱼ (U, U₁, U₂)ⱼ = (u, u̇, ü)(t)` (paper Eq. `hull`). -/
theorem rows_combo {ι : Type*} (s : Finset ι) {θ δ ε φ ℓb : ℝ} (hℓ : 0 < ℓb) (hε : 0 ≤ ε)
    (hθ0 : 0 ≤ θ) (hθ : θ < Real.pi / 2) (w : ι → ℝ) (hw0 : ∀ j ∈ s, 0 ≤ w j)
    (hw1 : ∑ j ∈ s, w j = 1) (U U1 U2 : ι → E3) (q k G σ : ι → ℝ)
    (hrows : ∀ j ∈ s, Rows θ δ ε φ ℓb (U j) (U1 j) (U2 j) (q j) (k j) (G j) (σ j)) :
    Rows θ δ ε φ ℓb (∑ j ∈ s, w j • U j) (∑ j ∈ s, w j • U1 j) (∑ j ∈ s, w j • U2 j)
      (∑ j ∈ s, w j * q j) (∑ j ∈ s, w j * k j) (∑ j ∈ s, w j * G j) (∑ j ∈ s, w j * σ j) := by
  have h := (convex_rowSet (δ := δ) (φ := φ) hℓ hε hθ0 hθ).sum_mem hw0 hw1
    (z := fun j => ((U j, U1 j, U2 j, q j, k j, G j, σ j) : Tuple)) (fun j hj => hrows j hj)
  simp only [rowSet, Set.mem_ofPred_eq, Prod.fst_sum, Prod.snd_sum, Prod.smul_mk,
    smul_eq_mul] at h
  exact h

/-- A convex combination of numbers `≥ c` is `≥ c`. -/
theorem le_combo {ι : Type*} (s : Finset ι) (w : ι → ℝ) (hw0 : ∀ j ∈ s, 0 ≤ w j)
    (hw1 : ∑ j ∈ s, w j = 1) (x : ι → ℝ) {c : ℝ} (hx : ∀ j ∈ s, c ≤ x j) :
    c ≤ ∑ j ∈ s, w j * x j := by
  calc c = ∑ j ∈ s, w j * c := by rw [← Finset.sum_mul, hw1, one_mul]
    _ ≤ ∑ j ∈ s, w j * x j :=
      Finset.sum_le_sum fun j hj => mul_le_mul_of_nonneg_left (hx j hj) (hw0 j hj)

/-- A convex combination of numbers `≤ d` is `≤ d`. -/
theorem combo_le {ι : Type*} (s : Finset ι) (w : ι → ℝ) (hw0 : ∀ j ∈ s, 0 ≤ w j)
    (hw1 : ∑ j ∈ s, w j = 1) (x : ι → ℝ) {d : ℝ} (hx : ∀ j ∈ s, x j ≤ d) :
    ∑ j ∈ s, w j * x j ≤ d := by
  calc ∑ j ∈ s, w j * x j ≤ ∑ j ∈ s, w j * d :=
      Finset.sum_le_sum fun j hj => mul_le_mul_of_nonneg_left (hx j hj) (hw0 j hj)
    _ = d := by rw [← Finset.sum_mul, hw1, one_mul]

theorem inner_ez_sum {ι : Type*} (s : Finset ι) (w : ι → ℝ) (U : ι → E3) :
    ⟪ez, ∑ j ∈ s, w j • U j⟫ = ∑ j ∈ s, w j * ⟪ez, U j⟫ := by
  rw [inner_sum]; simp [real_inner_smul_right]

end LcvxObstruction.Soundness
