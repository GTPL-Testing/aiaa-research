import LcvxObstruction.Soundness.Vec

/-!
# Soundness of CoP-SOCP, Step 3: pointwise bounds

Paper `aiaa-2027-algorithm/main.tex`, Section "Soundness", proof of Theorem `thm:sound`, Step 3
(math/10 Lemma 4 with `ρ = κ = 0`, which is the form printed in the paper).

At one instant, from `u = ÿ + g₀ e_z`, `u̇`, `ü` the flat map (paper Eq. `flat`) gives
`f = ‖u‖`, `b = u/f`, `ḃ = Π_b u̇ / f`, `Π_b b̈ = (Π_b ü - 2 ⟪b, u̇⟫ ḃ)/f` (`wOf`),
`a = f + ε ‖ḃ‖²`, `τ = √(a² + ε² ‖Π_b b̈‖²)`.

`Rows θ δ ε φ ℓb U U₁ U₂ q k G σ` are the rows `tilt`, `gimbal`, `sigma` of the program (paper
Eqs. `tilt`, `gimbal`, `sigma`) on a tuple `(U, U₁, U₂)` with auxiliaries `q, k, G, σ`.

`pointwise_bounds`: if the rows hold at `(u, u̇, ü)`, then the tilt is at most `θ`, the gimbal
angle at most `δ` (`ε ‖Π_b b̈‖ ≤ tan δ · a`), and `p ≤ τ ≤ σ` with `p = u_z`.
-/

open scoped RealInnerProductSpace

namespace LcvxObstruction.Soundness

/-! ### The flat map at one instant -/

/-- `b = u / ‖u‖`. -/
noncomputable def bOf (u : E3) : E3 := ‖u‖⁻¹ • u

/-- `ḃ = Π_b u̇ / ‖u‖`. -/
noncomputable def bdOf (u u1 : E3) : E3 := ‖u‖⁻¹ • proj (bOf u) u1

/-- `Π_b b̈ = (Π_b ü - 2 ⟪b, u̇⟫ ḃ) / ‖u‖`. -/
noncomputable def wOf (u u1 u2 : E3) : E3 :=
  ‖u‖⁻¹ • (proj (bOf u) u2 - (2 * ⟪bOf u, u1⟫) • bdOf u u1)

/-- Axial specific thrust `a = f + ε ‖ḃ‖²`. -/
noncomputable def aOf (ε : ℝ) (u u1 : E3) : ℝ := ‖u‖ + ε * ‖bdOf u u1‖ ^ 2

/-- Specific thrust magnitude `τ = √(a² + ε² ‖Π_b b̈‖²)`. -/
noncomputable def tauOf (ε : ℝ) (u u1 u2 : E3) : ℝ :=
  √(aOf ε u u1 ^ 2 + (ε * ‖wOf u u1 u2‖) ^ 2)

/-- The rows `tilt`, `gimbal`, `sigma` of the program on a tuple `(U, U₁, U₂, q, k, G, σ)`:
`‖U_h‖ ≤ tan θ · p`, `p ≥ ℓ_b`, `‖U₁‖² ≤ q p`, `‖U₂ - k e_z‖ + sin θ |k| + q ≤ G`,
`ε G ≤ tan δ (2 φ p - φ²)`, `‖(‖U‖ + ε q/ℓ_b, ε G/ℓ_b)‖ ≤ σ`, with `p = ⟪e_z, U⟫`. -/
structure Rows (θ δ ε φ ℓb : ℝ) (U U1 U2 : E3) (q k G σ : ℝ) : Prop where
  tilt : ‖proj ez U‖ ≤ Real.tan θ * ⟪ez, U⟫
  lower : ℓb ≤ ⟪ez, U⟫
  rate : ‖U1‖ ^ 2 ≤ q * ⟪ez, U⟫
  accel : ‖U2 - k • ez‖ + Real.sin θ * |k| + q ≤ G
  gimbal : ε * G ≤ Real.tan δ * (2 * φ * ⟪ez, U⟫ - φ ^ 2)
  sigma : √((‖U‖ + ε * q / ℓb) ^ 2 + (ε * G / ℓb) ^ 2) ≤ σ

/-! ### Elementary facts -/

theorem inner_ez_le_norm (u : E3) : ⟪ez, u⟫ ≤ ‖u‖ := by
  have := real_inner_le_norm ez u
  rwa [norm_ez, one_mul] at this

theorem norm_bOf {u : E3} (hu : u ≠ 0) : ‖bOf u‖ = 1 := by
  rw [bOf, norm_smul, norm_inv, norm_norm, inv_mul_cancel₀ (norm_ne_zero_iff.2 hu)]

theorem smul_bOf {u : E3} (hu : u ≠ 0) : ‖u‖ • bOf u = u := by
  rw [bOf, smul_smul, mul_inv_cancel₀ (norm_ne_zero_iff.2 hu), one_smul]

theorem inner_bOf_bdOf {u : E3} (hu : u ≠ 0) (u1 : E3) : ⟪bOf u, bdOf u u1⟫ = 0 := by
  rw [bdOf, real_inner_smul_right, inner_proj (norm_bOf hu), mul_zero]

theorem inner_bOf_wOf {u : E3} (hu : u ≠ 0) (u1 u2 : E3) : ⟪bOf u, wOf u u1 u2⟫ = 0 := by
  rw [wOf, real_inner_smul_right, inner_sub_right, real_inner_smul_right, inner_proj (norm_bOf hu),
    inner_bOf_bdOf hu]
  ring

/-! ### Step 3 -/

section Step3

variable {θ δ ε φ ℓb q k G σ : ℝ} {u u1 u2 : E3}

/-- Tilt (first row of `tilt`): `‖u_h‖ ≤ tan θ · u_z` gives `⟪e_z, b⟫ ≥ cos θ`. -/
theorem cos_le_inner_ez_bOf (hθ0 : 0 ≤ θ) (hθ : θ < Real.pi / 2) (hp : 0 < ⟪ez, u⟫)
    (htilt : ‖proj ez u‖ ≤ Real.tan θ * ⟪ez, u⟫) : Real.cos θ ≤ ⟪ez, bOf u⟫ := by
  have hc : 0 < Real.cos θ := Real.cos_pos_of_mem_Ioo ⟨by linarith [Real.pi_pos], hθ⟩
  have hu : u ≠ 0 := by rintro rfl; simp at hp
  have hf : 0 < ‖u‖ := norm_pos_iff.2 hu
  have hpy := norm_proj_sq (norm_ez) u
  have ht : Real.tan θ = Real.sin θ / Real.cos θ := Real.tan_eq_sin_div_cos θ
  have hsc := Real.sin_sq_add_cos_sq θ
  -- `‖u‖ cos θ ≤ p`
  have h1 : ‖proj ez u‖ * Real.cos θ ≤ Real.sin θ * ⟪ez, u⟫ := by
    have := mul_le_mul_of_nonneg_right htilt hc.le
    rw [ht] at this
    calc ‖proj ez u‖ * Real.cos θ ≤ Real.sin θ / Real.cos θ * ⟪ez, u⟫ * Real.cos θ := this
      _ = Real.sin θ * ⟪ez, u⟫ := by field_simp
  have hs : 0 ≤ Real.sin θ := Real.sin_nonneg_of_nonneg_of_le_pi hθ0 (by linarith)
  have h2 : (‖u‖ * Real.cos θ) ^ 2 ≤ ⟪ez, u⟫ ^ 2 := by
    have e : (‖u‖ * Real.cos θ) ^ 2 =
        (‖proj ez u‖ * Real.cos θ) ^ 2 + ⟪ez, u⟫ ^ 2 * Real.cos θ ^ 2 := by
      rw [mul_pow, ← hpy]; ring
    rw [e]
    have : (‖proj ez u‖ * Real.cos θ) ^ 2 ≤ (Real.sin θ * ⟪ez, u⟫) ^ 2 :=
      pow_le_pow_left₀ (by positivity) h1 2
    nlinarith
  have h3 : ‖u‖ * Real.cos θ ≤ ⟪ez, u⟫ :=
    (pow_le_pow_iff_left₀ (by positivity) hp.le two_ne_zero).1 h2
  rw [bOf, real_inner_smul_right, inv_mul_eq_div, le_div_iff₀ hf]
  linarith

/-- `‖Π_b e_z‖ ≤ sin θ` when `⟪e_z, b⟫ ≥ cos θ` (the sine of the tilt). -/
theorem norm_proj_ez_le_sin (hθ0 : 0 ≤ θ) (hθ : θ < Real.pi / 2) {b : E3} (hb : ‖b‖ = 1)
    (hcos : Real.cos θ ≤ ⟪ez, b⟫) : ‖proj b ez‖ ≤ Real.sin θ := by
  have hc : 0 < Real.cos θ := Real.cos_pos_of_mem_Ioo ⟨by linarith [Real.pi_pos], hθ⟩
  have hs : 0 ≤ Real.sin θ := Real.sin_nonneg_of_nonneg_of_le_pi hθ0 (by linarith)
  have h := norm_proj_sq hb ez
  rw [norm_ez, real_inner_comm] at h
  have hsc := Real.sin_sq_add_cos_sq θ
  have : ‖proj b ez‖ ^ 2 ≤ Real.sin θ ^ 2 := by nlinarith
  exact (pow_le_pow_iff_left₀ (norm_nonneg _) hs two_ne_zero).1 this

/-- **Step 3 (paper), Lemma 4 (math/10, `ρ = κ = 0`).** If the rows `tilt`, `gimbal`, `sigma` hold
at `(u, u̇, ü)` with auxiliaries `q, k, G, σ`, then, with `p = u_z`, `b = u/‖u‖`:

1. tilt: `cos θ ≤ ⟪e_z, b⟫`;
2. `f ‖ḃ‖² ≤ q` and `f ‖Π_b b̈‖ ≤ G`;
3. gimbal: `ε ‖Π_b b̈‖ ≤ tan δ · a` (that is, `tan μ ≤ tan δ`);
4. throttle: `p ≤ τ ≤ σ`. -/
theorem pointwise_bounds (hℓ : 0 < ℓb) (hε : 0 ≤ ε) (hθ0 : 0 ≤ θ) (hθ : θ < Real.pi / 2)
    (hδ0 : 0 ≤ δ) (hδ : δ < Real.pi / 2) (h : Rows θ δ ε φ ℓb u u1 u2 q k G σ) :
    Real.cos θ ≤ ⟪ez, bOf u⟫ ∧
    ‖u‖ * ‖bdOf u u1‖ ^ 2 ≤ q ∧
    ‖u‖ * ‖wOf u u1 u2‖ ≤ G ∧
    ε * ‖wOf u u1 u2‖ ≤ Real.tan δ * aOf ε u u1 ∧
    ⟪ez, u⟫ ≤ tauOf ε u u1 u2 ∧ tauOf ε u u1 u2 ≤ σ := by
  set p := ⟪ez, u⟫ with hp_def
  have hp : 0 < p := lt_of_lt_of_le hℓ h.lower
  have hu : u ≠ 0 := by rintro rfl; simp [hp_def] at hp
  set f := ‖u‖ with hf_def
  have hf : 0 < f := norm_pos_iff.2 hu
  have hpf : p ≤ f := inner_ez_le_norm u
  have hb := norm_bOf hu
  set b := bOf u with hb_def
  have hcos := cos_le_inner_ez_bOf hθ0 hθ hp h.tilt
  have hsin := norm_proj_ez_le_sin hθ0 hθ hb hcos
  have hs : 0 ≤ Real.sin θ := Real.sin_nonneg_of_nonneg_of_le_pi hθ0 (by linarith)
  -- `q ≥ ‖u̇‖² / p ≥ 0`
  have hq1 : ‖u1‖ ^ 2 / p ≤ q := by rw [div_le_iff₀ hp]; exact h.rate
  have hq0 : 0 ≤ q := le_trans (by positivity) hq1
  have hq2 : ‖u1‖ ^ 2 / f ≤ q :=
    le_trans (div_le_div_of_nonneg_left (sq_nonneg _) hp hpf) hq1
  -- `‖ḃ‖ = ‖Π_b u̇‖ / f`
  have hbd : ‖bdOf u u1‖ = ‖proj b u1‖ / f := by
    rw [bdOf, norm_smul, norm_inv, norm_norm, inv_mul_eq_div]
  have hP1 := norm_proj_le hb u1
  -- (B2) `f ‖ḃ‖² ≤ q`
  have hB2 : f * ‖bdOf u u1‖ ^ 2 ≤ q := by
    rw [hbd]
    calc f * (‖proj b u1‖ / f) ^ 2 = ‖proj b u1‖ ^ 2 / f := by field_simp
      _ ≤ ‖u1‖ ^ 2 / f := by gcongr
      _ ≤ q := hq2
  -- (B3) `f ‖Π_b b̈‖ ≤ G`
  have hfw : f • wOf u u1 u2 =
      (proj b (u2 - k • ez) + k • proj b ez) - (2 * ⟪b, u1⟫ / f) • proj b u1 := by
    rw [wOf, smul_smul, mul_inv_cancel₀ hf.ne', one_smul, proj_sub, proj_smul, bdOf, smul_smul]
    congr 1
    rw [← hb_def]; abel
  have hcross : ‖(2 * ⟪b, u1⟫ / f) • proj b u1‖ ≤ q := by
    rw [norm_smul, Real.norm_eq_abs, abs_div, abs_mul, abs_two, abs_of_pos hf]
    calc 2 * |⟪b, u1⟫| / f * ‖proj b u1‖ = (2 * |⟪b, u1⟫| * ‖proj b u1‖) / f := by ring
      _ ≤ ‖u1‖ ^ 2 / f := by gcongr; exact two_mul_inner_mul_proj_le hb u1
      _ ≤ q := hq2
  have hB3 : f * ‖wOf u u1 u2‖ ≤ G := by
    have e : f * ‖wOf u u1 u2‖ = ‖f • wOf u u1 u2‖ := by
      rw [norm_smul, Real.norm_eq_abs, abs_of_pos hf]
    rw [e, hfw]
    refine le_trans (norm_sub_le _ _) ?_
    refine le_trans (add_le_add (norm_add_le _ _) hcross) ?_
    have h1 : ‖proj b (u2 - k • ez)‖ ≤ ‖u2 - k • ez‖ := norm_proj_le hb _
    have h2 : ‖k • proj b ez‖ ≤ Real.sin θ * |k| := by
      rw [norm_smul, Real.norm_eq_abs, mul_comm]
      exact mul_le_mul_of_nonneg_right hsin (abs_nonneg k)
    linarith [h.accel]
  have hG0 : 0 ≤ G := by
    have := h.accel; have : 0 ≤ Real.sin θ * |k| := by positivity
    linarith [norm_nonneg (u2 - k • ez)]
  -- `a ≥ f`
  have ha : f ≤ aOf ε u u1 := by
    rw [aOf]; have : 0 ≤ ε * ‖bdOf u u1‖ ^ 2 := by positivity
    linarith
  -- gimbal
  have htd : 0 ≤ Real.tan δ := Real.tan_nonneg_of_nonneg_of_le_pi_div_two hδ0 hδ.le
  have hgim : ε * ‖wOf u u1 u2‖ ≤ Real.tan δ * aOf ε u u1 := by
    have h5 : 2 * φ * p - φ ^ 2 ≤ f ^ 2 := by nlinarith [sq_nonneg (p - φ)]
    have h6 : ε * G ≤ Real.tan δ * f ^ 2 :=
      le_trans h.gimbal (mul_le_mul_of_nonneg_left h5 htd)
    have h7 : f * (ε * ‖wOf u u1 u2‖) ≤ f * (Real.tan δ * f) := by
      have := mul_le_mul_of_nonneg_left hB3 hε
      nlinarith
    have h8 := le_of_mul_le_mul_left h7 hf
    exact le_trans h8 (mul_le_mul_of_nonneg_left ha htd)
  -- throttle
  have hτa : aOf ε u u1 ≤ tauOf ε u u1 u2 := by
    rw [tauOf]; apply Real.le_sqrt_of_sq_le; nlinarith [sq_nonneg (ε * ‖wOf u u1 u2‖)]
  have hA : aOf ε u u1 ≤ ‖u‖ + ε * q / ℓb := by
    rw [aOf]
    have : ε * ‖bdOf u u1‖ ^ 2 ≤ ε * q / ℓb := by
      have e1 : ‖bdOf u u1‖ ^ 2 ≤ q / f := by
        rw [le_div_iff₀ hf]; linarith
      have e2 : q / f ≤ q / ℓb := div_le_div_of_nonneg_left hq0 hℓ (le_trans h.lower hpf)
      rw [mul_div_assoc]; exact mul_le_mul_of_nonneg_left (le_trans e1 e2) hε
    linarith
  have hW : ε * ‖wOf u u1 u2‖ ≤ ε * G / ℓb := by
    have e1 : ‖wOf u u1 u2‖ ≤ G / f := by rw [le_div_iff₀ hf]; linarith
    have e2 : G / f ≤ G / ℓb := div_le_div_of_nonneg_left hG0 hℓ (le_trans h.lower hpf)
    rw [mul_div_assoc]; exact mul_le_mul_of_nonneg_left (le_trans e1 e2) hε
  have hτσ : tauOf ε u u1 u2 ≤ σ := by
    refine le_trans ?_ h.sigma
    rw [tauOf]
    apply Real.sqrt_le_sqrt
    have a0 : 0 ≤ aOf ε u u1 := le_trans hf.le ha
    have w0 : 0 ≤ ε * ‖wOf u u1 u2‖ := by positivity
    have := pow_le_pow_left₀ a0 hA 2
    have := pow_le_pow_left₀ w0 hW 2
    linarith
  exact ⟨hcos, hB2, hB3, hgim, le_trans hpf (le_trans ha hτa), hτσ⟩

end Step3

end LcvxObstruction.Soundness
