import Mathlib

set_option linter.style.longLine false
set_option linter.unusedVariables false

/-!
# TVC-1 reduction, link R2: the pointwise certificate inequality (math/06 §4.2, §4.3, §4.5 (i))

At one instant `s`, in scalar coordinates:

* `h₀, h₁, b_z`: the unit body axis `b = (h₀, h₁, b_z)` (`h = b_h` the horizontal tilt);
* `d₀, d₁, d_z`: its rate `ḃ`, with `⟪ḃ, b⟫ = 0`; `v² = d₀² + d₁² + d_z²`;
* `p = ⟪u, b⟫`, `q₀, q₁` the horizontal components of `q = Π_b u`, `Q = ‖q‖²`
  (so `q₀² + q₁² ≤ Q` and `p² + Q = ‖u‖²`);
* `n₀, n₁`: the horizontal components of `∇ḃ`-equation's acceleration `ḧ`, with
  `ε nᵢ = -qᵢ - ε v² hᵢ` (math/06 §4.3, roll held, R0);
* `f = p - ε v²`; `k₁ = a₁ cos δ`, `T = tan δ`.

The relaxed control set `𝒞(b)` gives `k₁ ≤ p`, `p² + Q ≤ a₂²`, `Q ≤ p² T²`.

`early_density_le` (`s ≤ s*`, weight `W = s* - s ≥ 0`) and `late_density_le` (`s > s*`, weight
`w = s - s* ≥ 0`) bound the **gain density** by the **certificate density**:

`gain density ≤ α |h|² + β |ḣ|² - (λ + μ) |ḧ|² + λ (1+κ) N̄² - pen density`,

under explicit pointwise conditions on the certificate coefficients `α, β, λ, μ, N̄²` in terms of the
a-priori (localized) bounds `c ≤ b_z` (`c = cos φ̄`) and `v² ≤ V` (`V = v̄²`). These conditions are
the math/06 coefficient definitions (§4.2 `A₁, B₁, A₂, B₂, C₂`, §4.3 remainders, Def. 4.5 (i)), stated
as inequalities (the certified coefficients satisfy them; see `TVC-REDUCTION.md`).
No integration is involved; this is pure real algebra.
-/

namespace LcvxObstruction.TVC

/-- Two-dimensional Cauchy–Schwarz. -/
theorem cs2 (a b c d : ℝ) : (a * c + b * d) ^ 2 ≤ (a ^ 2 + b ^ 2) * (c ^ 2 + d ^ 2) := by
  nlinarith [sq_nonneg (a * d - b * c)]

/-- `v² b_z² ≤ |ḣ|²` for a unit axis with `ḃ ⊥ b` (math/06 §4.2, P1). -/
theorem speed_bz_sq_le {h0 h1 bz d0 d1 dz : ℝ} (hunit : h0 ^ 2 + h1 ^ 2 + bz ^ 2 = 1)
    (horth : h0 * d0 + h1 * d1 + bz * dz = 0) :
    (d0 ^ 2 + d1 ^ 2 + dz ^ 2) * bz ^ 2 ≤ d0 ^ 2 + d1 ^ 2 := by
  have e1 : (bz * dz) ^ 2 = (h0 * d0 + h1 * d1) ^ 2 := by
    have : bz * dz = -(h0 * d0 + h1 * d1) := by linarith
    rw [this, neg_sq]
  have e2 := cs2 h0 h1 d0 d1
  have e3 : (d0 ^ 2 + d1 ^ 2 + dz ^ 2) * bz ^ 2 = (d0 ^ 2 + d1 ^ 2) * bz ^ 2 + (bz * dz) ^ 2 := by
    ring
  have e4 : (h0 ^ 2 + h1 ^ 2) = 1 - bz ^ 2 := by linarith
  rw [e3, e1]; rw [e4] at e2
  nlinarith [e2]

/-- Splitting `(x + y)² ≤ (1+κ) x² + (1 + 1/κ) y²`. -/
theorem sq_add_split (x y : ℝ) {κ : ℝ} (hκ : 0 < κ) :
    (x + y) ^ 2 ≤ (1 + κ) * x ^ 2 + (1 + 1 / κ) * y ^ 2 := by
  have : 0 ≤ (κ * x - y) ^ 2 / κ := by positivity
  have e : (1 + κ) * x ^ 2 + (1 + 1 / κ) * y ^ 2 - (x + y) ^ 2 = (κ * x - y) ^ 2 / κ := by
    field_simp; ring
  linarith

/-- Splitting `(x - y)² ≥ (1-ϑ) x² - (1/ϑ - 1) y²`. -/
theorem sq_sub_split (x y : ℝ) {ϑ : ℝ} (hϑ : 0 < ϑ) :
    (1 - ϑ) * x ^ 2 - (1 / ϑ - 1) * y ^ 2 ≤ (x - y) ^ 2 := by
  have : 0 ≤ (ϑ * x - y) ^ 2 / ϑ := by positivity
  have e : (x - y) ^ 2 - ((1 - ϑ) * x ^ 2 - (1 / ϑ - 1) * y ^ 2) = (ϑ * x - y) ^ 2 / ϑ := by
    field_simp; ring
  linarith

/-- **Torque remainder, upper form** (math/06 §4.3): `|ḧ|² ≤ (1+κ)(q₀²+q₁²)/ε² + (1+1/κ) V² |h|²`. -/
theorem torque_upper {h0 h1 q0 q1 n0 n1 ε v2 V κ : ℝ} (hε : 0 < ε) (hκ : 0 < κ)
    (hv0 : 0 ≤ v2) (hvV : v2 ≤ V)
    (hn0 : ε * n0 = -q0 - ε * v2 * h0) (hn1 : ε * n1 = -q1 - ε * v2 * h1) :
    n0 ^ 2 + n1 ^ 2 ≤ (1 + κ) * ((q0 ^ 2 + q1 ^ 2) / ε ^ 2) + (1 + 1 / κ) * V ^ 2 * (h0 ^ 2 + h1 ^ 2) := by
  have e0 : n0 = -(q0 / ε) + -(v2 * h0) := by field_simp; linarith
  have e1 : n1 = -(q1 / ε) + -(v2 * h1) := by field_simp; linarith
  have s0 := sq_add_split (-(q0 / ε)) (-(v2 * h0)) hκ
  have s1 := sq_add_split (-(q1 / ε)) (-(v2 * h1)) hκ
  rw [← e0] at s0; rw [← e1] at s1
  have hV2 : v2 ^ 2 ≤ V ^ 2 := pow_le_pow_left₀ hv0 hvV 2
  have hk : 0 ≤ 1 + 1 / κ := by positivity
  have t0 : (1 + 1 / κ) * (-(v2 * h0)) ^ 2 ≤ (1 + 1 / κ) * V ^ 2 * h0 ^ 2 := by
    rw [neg_sq, mul_pow, mul_assoc]
    exact mul_le_mul_of_nonneg_left (mul_le_mul_of_nonneg_right hV2 (sq_nonneg _)) hk
  have t1 : (1 + 1 / κ) * (-(v2 * h1)) ^ 2 ≤ (1 + 1 / κ) * V ^ 2 * h1 ^ 2 := by
    rw [neg_sq, mul_pow, mul_assoc]
    exact mul_le_mul_of_nonneg_left (mul_le_mul_of_nonneg_right hV2 (sq_nonneg _)) hk
  have eq : (1 + κ) * ((q0 ^ 2 + q1 ^ 2) / ε ^ 2) =
      (1 + κ) * (-(q0 / ε)) ^ 2 + (1 + κ) * (-(q1 / ε)) ^ 2 := by
    rw [neg_sq, neg_sq, div_pow, div_pow]; ring
  nlinarith [s0, s1, t0, t1, eq]

/-- **Torque remainder, lower form** (math/06 §4.3, late):
`q₀² + q₁² ≥ ε² [(1-ϑ)|ḧ|² - (1/ϑ - 1) V² |h|²]`. -/
theorem torque_lower {h0 h1 q0 q1 n0 n1 ε v2 V ϑ : ℝ} (hε : 0 < ε) (hϑ : 0 < ϑ) (hϑ1 : ϑ ≤ 1)
    (hv0 : 0 ≤ v2) (hvV : v2 ≤ V)
    (hn0 : ε * n0 = -q0 - ε * v2 * h0) (hn1 : ε * n1 = -q1 - ε * v2 * h1) :
    ε ^ 2 * ((1 - ϑ) * (n0 ^ 2 + n1 ^ 2) - (1 / ϑ - 1) * V ^ 2 * (h0 ^ 2 + h1 ^ 2)) ≤
      q0 ^ 2 + q1 ^ 2 := by
  have e0 : q0 = -ε * (n0 - -(v2 * h0)) := by linarith
  have e1 : q1 = -ε * (n1 - -(v2 * h1)) := by linarith
  have s0 := sq_sub_split n0 (-(v2 * h0)) hϑ
  have s1 := sq_sub_split n1 (-(v2 * h1)) hϑ
  have hV2 : v2 ^ 2 ≤ V ^ 2 := pow_le_pow_left₀ hv0 hvV 2
  have hk : 0 ≤ 1 / ϑ - 1 := by rw [sub_nonneg, le_div_iff₀ hϑ]; linarith
  have t0 : (1 / ϑ - 1) * (-(v2 * h0)) ^ 2 ≤ (1 / ϑ - 1) * V ^ 2 * h0 ^ 2 := by
    rw [neg_sq, mul_pow, mul_assoc]
    exact mul_le_mul_of_nonneg_left (mul_le_mul_of_nonneg_right hV2 (sq_nonneg _)) hk
  have t1 : (1 / ϑ - 1) * (-(v2 * h1)) ^ 2 ≤ (1 / ϑ - 1) * V ^ 2 * h1 ^ 2 := by
    rw [neg_sq, mul_pow, mul_assoc]
    exact mul_le_mul_of_nonneg_left (mul_le_mul_of_nonneg_right hV2 (sq_nonneg _)) hk
  have hq : q0 ^ 2 + q1 ^ 2 = ε ^ 2 * ((n0 - -(v2 * h0)) ^ 2 + (n1 - -(v2 * h1)) ^ 2) := by
    rw [e0, e1]; ring
  rw [hq]
  apply mul_le_mul_of_nonneg_left _ (sq_nonneg ε)
  nlinarith [s0, s1, t0, t1]

/-- Early torque bound (math/06 §4.3): `Q/ε² ≤ k₁²T²/ε² + κ_D Δp` with `κ_D = (k₁ + a₂) T²/ε²`. -/
theorem early_q_bound {p Q a2 k1 T ε : ℝ} (hε : 0 < ε) (hk1 : 0 ≤ k1) (hp : k1 ≤ p)
    (hpa : p ≤ a2) (hqT : Q ≤ p ^ 2 * T ^ 2) :
    Q / ε ^ 2 ≤ k1 ^ 2 * T ^ 2 / ε ^ 2 + (k1 + a2) * T ^ 2 / ε ^ 2 * (p - k1) := by
  have hε2 : 0 < ε ^ 2 := by positivity
  rw [div_le_iff₀ hε2]
  have : (k1 ^ 2 * T ^ 2 / ε ^ 2 + (k1 + a2) * T ^ 2 / ε ^ 2 * (p - k1)) * ε ^ 2 =
      k1 ^ 2 * T ^ 2 + (k1 + a2) * T ^ 2 * (p - k1) := by field_simp
  rw [this]
  have h1 : p ^ 2 ≤ k1 ^ 2 + (k1 + a2) * (p - k1) := by nlinarith
  nlinarith [sq_nonneg T, mul_le_mul_of_nonneg_right h1 (sq_nonneg T)]

/-- Full-cone torque bound: `Q (1 + T²) ≤ a₂² T²`, i.e. `‖q‖ ≤ a₂ sin δ`. -/
theorem q_le_K2 {p Q a2 T : ℝ} (hpQ : p ^ 2 + Q ≤ a2 ^ 2) (hqT : Q ≤ p ^ 2 * T ^ 2) :
    Q * (1 + T ^ 2) ≤ a2 ^ 2 * T ^ 2 := by
  nlinarith [mul_le_mul_of_nonneg_right hpQ (sq_nonneg T)]

/-- Core of the early inequality, on aggregated quantities `H = |h|²`, `D2 = |ḣ|²`, `v2 = v²`,
`N2 = |ḧ|²`, `Qh = q₀² + q₁²`. -/
theorem early_core {bz p Q Qh H D2 v2 N2 ε k1 a2 T W lam κ ξ c V α β Nb2 : ℝ}
    (hH : H = 1 - bz ^ 2) (hH0 : 0 ≤ H) (hD0 : 0 ≤ D2) (hv0 : 0 ≤ v2) (hspeed : v2 * bz ^ 2 ≤ D2)
    (hε : 0 < ε) (hk1 : 0 ≤ k1) (hp : k1 ≤ p) (hpa : p ≤ a2) (hqQ : Qh ≤ Q)
    (hpQ : p ^ 2 + Q ≤ a2 ^ 2) (hqT : Q ≤ p ^ 2 * T ^ 2)
    (hN : N2 ≤ (1 + κ) * (Qh / ε ^ 2) + (1 + 1 / κ) * V ^ 2 * H)
    (hW : 0 ≤ W) (hlam : 0 ≤ lam) (hκ : 0 < κ) (hc : 0 < c) (hcb : c ≤ bz)
    (hα : W * k1 / (1 + c) + lam * (1 + 1 / κ) * V ^ 2 ≤ α) (hβ : W * ε / c ≤ β)
    (hmode : (k1 ^ 2 * T ^ 2 ≤ Nb2 * ε ^ 2 ∧
        lam * (1 + κ) * ((k1 + a2) * T ^ 2 / ε ^ 2) ≤ (1 - ξ) * W * c) ∨
      (a2 ^ 2 * T ^ 2 ≤ ε ^ 2 * Nb2 * (1 + T ^ 2) ∧ ξ ≤ 1)) :
    W * (k1 - (p - ε * v2) * bz) ≤
      α * H + β * D2 - lam * N2 + lam * (1 + κ) * Nb2 - ξ * W * c * (p - k1) := by
  have hbz : 0 < bz := lt_of_lt_of_le hc hcb
  -- (a) tilt term
  have ha : k1 * (1 - bz) ≤ k1 * H / (1 + c) := by
    have e : 1 - bz = H / (1 + bz) := by
      rw [eq_div_iff (by linarith), hH]; ring
    rw [e, mul_div_assoc]
    apply mul_le_mul_of_nonneg_left _ hk1
    exact div_le_div_of_nonneg_left hH0 (by linarith) (by linarith)
  -- (b) speed term
  have hb : ε * v2 * bz ≤ ε * D2 / c := by
    have : v2 * bz ≤ D2 / c := by
      rw [le_div_iff₀ hc]
      calc v2 * bz * c ≤ v2 * bz * bz := mul_le_mul_of_nonneg_left hcb (by positivity)
        _ = v2 * bz ^ 2 := by ring
        _ ≤ D2 := hspeed
    rw [mul_assoc, mul_div_assoc]; exact mul_le_mul_of_nonneg_left this hε.le
  -- (c) throttle term
  have hΔ : 0 ≤ p - k1 := by linarith
  have hcp : c * (p - k1) ≤ bz * (p - k1) := mul_le_mul_of_nonneg_right hcb hΔ
  have hgain : W * (k1 - (p - ε * v2) * bz) ≤
      W * k1 / (1 + c) * H + W * ε / c * D2 - W * c * (p - k1) := by
    have e : k1 - (p - ε * v2) * bz = k1 * (1 - bz) + ε * v2 * bz - bz * (p - k1) := by ring
    rw [e]
    have : k1 * (1 - bz) + ε * v2 * bz - bz * (p - k1) ≤
        k1 * H / (1 + c) + ε * D2 / c - c * (p - k1) := by linarith
    calc W * (k1 * (1 - bz) + ε * v2 * bz - bz * (p - k1))
        ≤ W * (k1 * H / (1 + c) + ε * D2 / c - c * (p - k1)) :=
          mul_le_mul_of_nonneg_left this hW
      _ = _ := by ring
  -- (d) torque
  have hqq : Qh / ε ^ 2 ≤ Q / ε ^ 2 := div_le_div_of_nonneg_right hqQ (by positivity)
  have h1κ : (0 : ℝ) ≤ 1 + κ := by linarith
  have htorque : lam * N2 ≤ lam * (1 + κ) * Nb2 + lam * (1 + 1 / κ) * V ^ 2 * H +
      (1 - ξ) * W * c * (p - k1) := by
    rcases hmode with ⟨hN1, hab⟩ | ⟨hN1, hξ⟩
    · have hq := early_q_bound hε hk1 hp hpa hqT
      have hNb : k1 ^ 2 * T ^ 2 / ε ^ 2 ≤ Nb2 := by
        rw [div_le_iff₀ (by positivity)]; linarith
      have hQN : Qh / ε ^ 2 ≤ Nb2 + (k1 + a2) * T ^ 2 / ε ^ 2 * (p - k1) := by linarith
      have h1 := mul_le_mul_of_nonneg_left hQN h1κ
      have h1' : N2 ≤ (1 + κ) * Nb2 + (1 + 1 / κ) * V ^ 2 * H +
          (1 + κ) * ((k1 + a2) * T ^ 2 / ε ^ 2) * (p - k1) := by
        have e : (1 + κ) * (Nb2 + (k1 + a2) * T ^ 2 / ε ^ 2 * (p - k1)) =
            (1 + κ) * Nb2 + (1 + κ) * ((k1 + a2) * T ^ 2 / ε ^ 2) * (p - k1) := by ring
        linarith
      have h2 := mul_le_mul_of_nonneg_left h1' hlam
      have h3 := mul_le_mul_of_nonneg_right hab hΔ
      have e2 : lam * ((1 + κ) * Nb2 + (1 + 1 / κ) * V ^ 2 * H +
          (1 + κ) * ((k1 + a2) * T ^ 2 / ε ^ 2) * (p - k1)) =
          lam * (1 + κ) * Nb2 + lam * (1 + 1 / κ) * V ^ 2 * H +
          lam * (1 + κ) * ((k1 + a2) * T ^ 2 / ε ^ 2) * (p - k1) := by ring
      linarith
    · have hq := q_le_K2 hpQ hqT
      have hNb : Q / ε ^ 2 ≤ Nb2 := by
        rw [div_le_iff₀ (by positivity)]
        have hT : 0 < 1 + T ^ 2 := by positivity
        have : Q * (1 + T ^ 2) ≤ Nb2 * ε ^ 2 * (1 + T ^ 2) := by linarith
        exact le_of_mul_le_mul_right this hT
      have h1 := mul_le_mul_of_nonneg_left (hqq.trans hNb) h1κ
      have h2 := mul_le_mul_of_nonneg_left (show N2 ≤ (1 + κ) * Nb2 + (1 + 1 / κ) * V ^ 2 * H by
        linarith) hlam
      have h3 : 0 ≤ (1 - ξ) * W * c * (p - k1) :=
        mul_nonneg (mul_nonneg (mul_nonneg (by linarith) hW) hc.le) hΔ
      have e2 : lam * ((1 + κ) * Nb2 + (1 + 1 / κ) * V ^ 2 * H) =
          lam * (1 + κ) * Nb2 + lam * (1 + 1 / κ) * V ^ 2 * H := by ring
      linarith
  have hαH : (W * k1 / (1 + c) + lam * (1 + 1 / κ) * V ^ 2) * H ≤ α * H :=
    mul_le_mul_of_nonneg_right hα hH0
  have hβD : W * ε / c * D2 ≤ β * D2 := mul_le_mul_of_nonneg_right hβ hD0
  have e3 : (W * k1 / (1 + c) + lam * (1 + 1 / κ) * V ^ 2) * H =
      W * k1 / (1 + c) * H + lam * (1 + 1 / κ) * V ^ 2 * H := by ring
  have e4 : (1 - ξ) * W * c * (p - k1) = W * c * (p - k1) - ξ * W * c * (p - k1) := by ring
  linarith

/-- **Early pointwise certificate inequality** (math/06 §4.2 early majorant, §4.3 early torque,
Def. 4.5 (i) absorption), in coordinates. `W = s* - s ≥ 0`. Torque mode: either
`N̄² ε² ≥ k₁² T²` (i.e. `N̄ ≥ K₁`) with absorption `λ(1+κ)κ_D ≤ (1-ξ) W c`,
`κ_D = (k₁ + a₂)T²/ε²`, or `ε² N̄² (1+T²) ≥ a₂² T²` (`N̄ ≥ K₂`, the last cells) with `ξ ≤ 1`. -/
theorem early_density_le {h0 h1 bz d0 d1 dz p q0 q1 Q n0 n1 ε k1 a2 T W lam κ ξ c V α β Nb2 : ℝ}
    (hunit : h0 ^ 2 + h1 ^ 2 + bz ^ 2 = 1) (horth : h0 * d0 + h1 * d1 + bz * dz = 0)
    (hε : 0 < ε) (hk1 : 0 ≤ k1) (ha2 : 0 ≤ a2) (hp : k1 ≤ p) (hqQ : q0 ^ 2 + q1 ^ 2 ≤ Q)
    (hpQ : p ^ 2 + Q ≤ a2 ^ 2) (hqT : Q ≤ p ^ 2 * T ^ 2)
    (hn0 : ε * n0 = -q0 - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2) * h0)
    (hn1 : ε * n1 = -q1 - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2) * h1)
    (hW : 0 ≤ W) (hlam : 0 ≤ lam) (hκ : 0 < κ) (hc : 0 < c) (hcb : c ≤ bz)
    (hV : d0 ^ 2 + d1 ^ 2 + dz ^ 2 ≤ V)
    (hα : W * k1 / (1 + c) + lam * (1 + 1 / κ) * V ^ 2 ≤ α) (hβ : W * ε / c ≤ β)
    (hmode : (k1 ^ 2 * T ^ 2 ≤ Nb2 * ε ^ 2 ∧
        lam * (1 + κ) * ((k1 + a2) * T ^ 2 / ε ^ 2) ≤ (1 - ξ) * W * c) ∨
      (a2 ^ 2 * T ^ 2 ≤ ε ^ 2 * Nb2 * (1 + T ^ 2) ∧ ξ ≤ 1)) :
    W * (k1 - (p - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2)) * bz) ≤
      α * (h0 ^ 2 + h1 ^ 2) + β * (d0 ^ 2 + d1 ^ 2) - lam * (n0 ^ 2 + n1 ^ 2) +
        lam * (1 + κ) * Nb2 - ξ * W * c * (p - k1) := by
  have hQ0 : 0 ≤ Q := le_trans (by positivity) hqQ
  have hpa : p ≤ a2 := (abs_le_of_sq_le_sq' (show p ^ 2 ≤ a2 ^ 2 by linarith) ha2).2
  have hv0 : 0 ≤ d0 ^ 2 + d1 ^ 2 + dz ^ 2 := by positivity
  exact early_core (by linarith) (by positivity) (by positivity) hv0
    (speed_bz_sq_le hunit horth) hε hk1 hp hpa hqQ hpQ hqT
    (torque_upper hε hκ hv0 hV hn0 hn1) hW hlam hκ hc hcb hα hβ hmode

/-- Late majorant (math/06 §4.2): `Π = a₂ - f b_z ≥ C₂ Qh + (a₂/2) H + ε c D2`, `C₂ = c²/(2a₂)`. -/
theorem late_Pi_lower {bz p Q Qh H D2 v2 ε a2 c : ℝ}
    (hH : H = 1 - bz ^ 2) (hD0 : 0 ≤ D2) (hDv : D2 ≤ v2)
    (hε : 0 < ε) (ha2 : 0 < a2) (hQh0 : 0 ≤ Qh) (hqQ : Qh ≤ Q)
    (hpQ : p ^ 2 + Q ≤ a2 ^ 2) (hc : 0 < c) (hcb : c ≤ bz) :
    c ^ 2 / (2 * a2) * Qh + a2 / 2 * H + ε * c * D2 ≤ a2 - (p - ε * v2) * bz := by
  have hv0 : 0 ≤ v2 := le_trans hD0 hDv
  have hmaj : (Q * bz ^ 2 + a2 ^ 2 * H) / (2 * a2) ≤ a2 - p * bz := by
    rw [div_le_iff₀ (by positivity)]
    have h1 : p ^ 2 * bz ^ 2 ≤ (a2 ^ 2 - Q) * bz ^ 2 :=
      mul_le_mul_of_nonneg_right (by linarith) (sq_nonneg bz)
    have h2 := sq_nonneg (a2 - p * bz)
    have e : (a2 - p * bz) * (2 * a2) - (Q * bz ^ 2 + a2 ^ 2 * H) =
        (a2 - p * bz) ^ 2 + ((a2 ^ 2 - Q) * bz ^ 2 - p ^ 2 * bz ^ 2) := by rw [hH]; ring
    linarith
  have hcb2 : c ^ 2 ≤ bz ^ 2 := pow_le_pow_left₀ hc.le hcb 2
  have hQc : Qh * c ^ 2 ≤ Q * bz ^ 2 :=
    mul_le_mul hqQ hcb2 (sq_nonneg c) (le_trans hQh0 hqQ)
  have hCQ : c ^ 2 / (2 * a2) * Qh ≤ (Q * bz ^ 2) / (2 * a2) := by
    rw [div_mul_eq_mul_div, mul_comm (c ^ 2) Qh]
    exact div_le_div_of_nonneg_right hQc (by positivity)
  have hsp : ε * c * D2 ≤ ε * v2 * bz := by
    have h := mul_le_mul_of_nonneg_left (mul_le_mul hDv hcb hc.le hv0) hε.le
    calc ε * c * D2 = ε * (D2 * c) := by ring
      _ ≤ ε * (v2 * bz) := h
      _ = ε * v2 * bz := by ring
  have hsplit : (Q * bz ^ 2 + a2 ^ 2 * H) / (2 * a2) = (Q * bz ^ 2) / (2 * a2) + a2 / 2 * H := by
    field_simp
  have e : a2 - (p - ε * v2) * bz = (a2 - p * bz) + ε * v2 * bz := by ring
  rw [e]
  linarith only [hmaj, hCQ, hsp, hsplit]

/-- Late penalty bound (math/06 §4.2, §5.6): `ω_L |a₂ - f| ≤ a₂ - f b_z`. -/
theorem late_pen_le {bz p v2 ε k1 a2 c V ωL : ℝ} (hε : 0 < ε) (hv0 : 0 ≤ v2) (hvV : v2 ≤ V)
    (ha2 : 0 ≤ a2) (hp : k1 ≤ p) (hpa : p ≤ a2) (hcb : c ≤ bz) (hbz1 : bz ≤ 1)
    (hωL : ωL ≤ c ∨ (ωL ≤ 1 ∧ ε * V ≤ k1)) :
    ωL * |a2 - (p - ε * v2)| ≤ a2 - (p - ε * v2) * bz := by
  have hev : 0 ≤ ε * v2 := mul_nonneg hε.le hv0
  have hA0 : 0 ≤ a2 - (p - ε * v2) := by linarith
  rw [abs_of_nonneg hA0]
  rcases hωL with h | ⟨h1, h2⟩
  · have h3 := mul_le_mul_of_nonneg_right h hA0
    have h4 := mul_le_mul_of_nonneg_right hcb hA0
    have h5 : bz * (a2 - (p - ε * v2)) ≤ a2 - (p - ε * v2) * bz := by
      have := mul_nonneg ha2 (by linarith : 0 ≤ 1 - bz)
      linarith only [this]
    linarith only [h3, h4, h5]
  · have hf0 : 0 ≤ p - ε * v2 := by
      have : ε * v2 ≤ ε * V := mul_le_mul_of_nonneg_left hvV hε.le
      linarith
    have h3 := mul_le_mul_of_nonneg_right h1 hA0
    have h5 : a2 - (p - ε * v2) ≤ a2 - (p - ε * v2) * bz := by
      have := mul_nonneg hf0 (by linarith : 0 ≤ 1 - bz)
      linarith only [this]
    linarith only [h3, h5]

/-- Core of the late inequality on aggregated quantities. `C₂ = c²/(2a₂)`. -/
theorem late_core {bz p Q Qh H D2 v2 N2 ε k1 a2 T w lam μ κ ζ ϑ c V α β Nb2 ωL : ℝ}
    (hH : H = 1 - bz ^ 2) (hH0 : 0 ≤ H) (hD0 : 0 ≤ D2) (hDv : D2 ≤ v2) (hN20 : 0 ≤ N2)
    (hε : 0 < ε) (ha2 : 0 < a2) (hp : k1 ≤ p) (hpa : p ≤ a2) (hQh0 : 0 ≤ Qh) (hqQ : Qh ≤ Q)
    (hpQ : p ^ 2 + Q ≤ a2 ^ 2) (hqT : Q ≤ p ^ 2 * T ^ 2)
    (hN : N2 ≤ (1 + κ) * (Qh / ε ^ 2) + (1 + 1 / κ) * V ^ 2 * H)
    (hlow : ε ^ 2 * ((1 - ϑ) * N2 - (1 / ϑ - 1) * V ^ 2 * H) ≤ Qh)
    (hw : 0 ≤ w) (hlam : 0 ≤ lam) (hκ : 0 < κ) (hζ0 : 0 ≤ ζ) (hζ1 : ζ ≤ 1)
    (hc : 0 < c) (hcb : c ≤ bz) (hbz1 : bz ≤ 1) (hvV : v2 ≤ V)
    (hα : -((1 - ζ) * w * (a2 / 2 - c ^ 2 / (2 * a2) * ε ^ 2 * (1 / ϑ - 1) * V ^ 2)) +
      lam * (1 + 1 / κ) * V ^ 2 ≤ α)
    (hβ : -((1 - ζ) * w * (ε * c)) ≤ β)
    (hμ : μ ≤ (1 - ζ) * w * (c ^ 2 / (2 * a2) * ε ^ 2 * (1 - ϑ)))
    (hNb : a2 ^ 2 * T ^ 2 ≤ ε ^ 2 * Nb2 * (1 + T ^ 2))
    (hωL : ωL ≤ c ∨ (ωL ≤ 1 ∧ ε * V ≤ k1)) :
    -(w * (a2 - (p - ε * v2) * bz)) ≤
      α * H + β * D2 - (lam + μ) * N2 + lam * (1 + κ) * Nb2 -
        ζ * w * ωL * |a2 - (p - ε * v2)| := by
  have hv0 : 0 ≤ v2 := le_trans hD0 hDv
  obtain ⟨C, hC⟩ : ∃ C, C = c ^ 2 / (2 * a2) := ⟨_, rfl⟩
  have hC0 : 0 ≤ C := by rw [hC]; positivity
  obtain ⟨Pi, hPi⟩ : ∃ Pi, Pi = a2 - (p - ε * v2) * bz := ⟨_, rfl⟩
  have hPi1 : C * Qh + a2 / 2 * H + ε * c * D2 ≤ Pi := by
    rw [hC, hPi]; exact late_Pi_lower hH hD0 hDv hε ha2 hQh0 hqQ hpQ hc hcb
  have hPi2 : C * (ε ^ 2 * ((1 - ϑ) * N2 - (1 / ϑ - 1) * V ^ 2 * H)) + a2 / 2 * H + ε * c * D2 ≤
      Pi := by
    have := mul_le_mul_of_nonneg_left hlow hC0
    linarith only [this, hPi1]
  have hpen : ωL * |a2 - (p - ε * v2)| ≤ Pi := by
    rw [hPi]; exact late_pen_le hε hv0 hvV ha2.le hp hpa hcb hbz1 hωL
  -- torque: λ N2 ≤ λ(1+κ)N̄² + λ(1+1/κ)V²H
  have hq := q_le_K2 hpQ hqT
  have hQN : Qh / ε ^ 2 ≤ Nb2 := by
    rw [div_le_iff₀ (by positivity)]
    have hT : 0 < 1 + T ^ 2 := by positivity
    have : Qh * (1 + T ^ 2) ≤ Nb2 * ε ^ 2 * (1 + T ^ 2) := by
      have h1 := mul_le_mul_of_nonneg_right hqQ hT.le
      have e : Nb2 * ε ^ 2 * (1 + T ^ 2) = ε ^ 2 * Nb2 * (1 + T ^ 2) := by ring
      linarith only [h1, hq, hNb, e]
    exact le_of_mul_le_mul_right this hT
  have h1κ : (0 : ℝ) ≤ 1 + κ := by linarith
  have ht1 := mul_le_mul_of_nonneg_left hQN h1κ
  have ht2 := mul_le_mul_of_nonneg_left
    (show N2 ≤ (1 + κ) * Nb2 + (1 + 1 / κ) * V ^ 2 * H by linarith only [ht1, hN]) hlam
  -- combine
  have hz1 : 0 ≤ (1 - ζ) * w := mul_nonneg (by linarith) hw
  have hz2 : 0 ≤ ζ * w := mul_nonneg hζ0 hw
  have hA := mul_le_mul_of_nonneg_left hPi2 hz1
  have hB := mul_le_mul_of_nonneg_left hpen hz2
  have hαH := mul_le_mul_of_nonneg_right hα hH0
  have hβD := mul_le_mul_of_nonneg_right hβ hD0
  have hμN := mul_le_mul_of_nonneg_right hμ hN20
  rw [← hPi]
  have e1 : -(w * Pi) = -((1 - ζ) * w * Pi) - ζ * w * Pi := by ring
  have e2 : (1 - ζ) * w * (C * (ε ^ 2 * ((1 - ϑ) * N2 - (1 / ϑ - 1) * V ^ 2 * H)) + a2 / 2 * H +
      ε * c * D2) = (1 - ζ) * w * (C * ε ^ 2 * (1 - ϑ)) * N2 -
      (1 - ζ) * w * (C * ε ^ 2 * (1 / ϑ - 1) * V ^ 2) * H + (1 - ζ) * w * (a2 / 2) * H +
      (1 - ζ) * w * (ε * c) * D2 := by ring
  have e3 : (-((1 - ζ) * w * (a2 / 2 - c ^ 2 / (2 * a2) * ε ^ 2 * (1 / ϑ - 1) * V ^ 2)) +
      lam * (1 + 1 / κ) * V ^ 2) * H = -((1 - ζ) * w * (a2 / 2)) * H +
      (1 - ζ) * w * (C * ε ^ 2 * (1 / ϑ - 1) * V ^ 2) * H + lam * (1 + 1 / κ) * V ^ 2 * H := by
    rw [hC]; ring
  have e4 : -((1 - ζ) * w * (ε * c)) * D2 = -((1 - ζ) * w * (ε * c) * D2) := by ring
  have e5 : lam * ((1 + κ) * Nb2 + (1 + 1 / κ) * V ^ 2 * H) =
      lam * (1 + κ) * Nb2 + lam * (1 + 1 / κ) * V ^ 2 * H := by ring
  have e6 : (lam + μ) * N2 = lam * N2 + μ * N2 := by ring
  have e7 : ζ * w * (ωL * |a2 - (p - ε * v2)|) = ζ * w * ωL * |a2 - (p - ε * v2)| := by ring
  have e8 : (1 - ζ) * w * (C * ε ^ 2 * (1 - ϑ)) * N2 =
      (1 - ζ) * w * (c ^ 2 / (2 * a2) * ε ^ 2 * (1 - ϑ)) * N2 := by rw [hC]
  have e9 : -((1 - ζ) * w * (a2 / 2)) * H = -((1 - ζ) * w * (a2 / 2) * H) := by ring
  linarith only [hA, hB, hαH, hβD, hμN, ht2, e1, e2, e3, e4, e5, e6, e7, e8, e9]

/-- **Late pointwise certificate inequality** (math/06 §4.2 late majorant, §4.3 late torque with
splitting parameter `ϑ`), in coordinates. `w = s - s* ≥ 0`. The penalty weight `ω_L` is either
`≤ c` (always valid, §5.6 `Π ≥ b_z|a₂ - f|`) or `≤ 1` under (A2) `ε V ≤ k₁` (so `f ≥ 0`). -/
theorem late_density_le {h0 h1 bz d0 d1 dz p q0 q1 Q n0 n1 ε k1 a2 T w lam μ κ ζ ϑ c V α β Nb2 ωL : ℝ}
    (hunit : h0 ^ 2 + h1 ^ 2 + bz ^ 2 = 1)
    (hε : 0 < ε) (ha2 : 0 < a2) (hp : k1 ≤ p) (hqQ : q0 ^ 2 + q1 ^ 2 ≤ Q)
    (hpQ : p ^ 2 + Q ≤ a2 ^ 2) (hqT : Q ≤ p ^ 2 * T ^ 2)
    (hn0 : ε * n0 = -q0 - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2) * h0)
    (hn1 : ε * n1 = -q1 - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2) * h1)
    (hw : 0 ≤ w) (hlam : 0 ≤ lam) (hκ : 0 < κ) (hζ0 : 0 ≤ ζ) (hζ1 : ζ ≤ 1)
    (hϑ : 0 < ϑ) (hϑ1 : ϑ ≤ 1) (hc : 0 < c) (hcb : c ≤ bz)
    (hV : d0 ^ 2 + d1 ^ 2 + dz ^ 2 ≤ V)
    (hα : -((1 - ζ) * w * (a2 / 2 - c ^ 2 / (2 * a2) * ε ^ 2 * (1 / ϑ - 1) * V ^ 2)) +
      lam * (1 + 1 / κ) * V ^ 2 ≤ α)
    (hβ : -((1 - ζ) * w * (ε * c)) ≤ β)
    (hμ : μ ≤ (1 - ζ) * w * (c ^ 2 / (2 * a2) * ε ^ 2 * (1 - ϑ)))
    (hNb : a2 ^ 2 * T ^ 2 ≤ ε ^ 2 * Nb2 * (1 + T ^ 2))
    (hωL : ωL ≤ c ∨ (ωL ≤ 1 ∧ ε * V ≤ k1)) :
    -(w * (a2 - (p - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2)) * bz)) ≤
      α * (h0 ^ 2 + h1 ^ 2) + β * (d0 ^ 2 + d1 ^ 2) - (lam + μ) * (n0 ^ 2 + n1 ^ 2) +
        lam * (1 + κ) * Nb2 - ζ * w * ωL * |a2 - (p - ε * (d0 ^ 2 + d1 ^ 2 + dz ^ 2))| := by
  have hQ0 : 0 ≤ Q := le_trans (by positivity) hqQ
  have hpa : p ≤ a2 := (abs_le_of_sq_le_sq' (show p ^ 2 ≤ a2 ^ 2 by linarith) ha2.le).2
  have hv0 : 0 ≤ d0 ^ 2 + d1 ^ 2 + dz ^ 2 := by positivity
  have hbz1 : bz ≤ 1 := by nlinarith [sq_nonneg h0, sq_nonneg h1]
  exact late_core (by linarith) (by positivity) (by positivity) (by nlinarith [sq_nonneg dz])
    (by positivity) hε ha2 hp hpa (by positivity) hqQ hpQ hqT
    (torque_upper hε hκ hv0 hV hn0 hn1) (torque_lower hε hϑ hϑ1 hv0 hV hn0 hn1)
    hw hlam hκ hζ0 hζ1 hc hcb hbz1 hV hα hβ hμ hNb hωL

end LcvxObstruction.TVC
