# Soundness of CoP-SOCP: Lean ↔ paper map

Project `lean/LcvxObstruction` (Lean 4 `v4.36.0-rc2`, Mathlib pinned). Namespace `LcvxObstruction.Soundness`, files under
`LcvxObstruction/Soundness/`. They are imported from the root `LcvxObstruction.lean` and audited by `Verify.lean`. No `sorry`, no `axiom`, no
`native_decide`. `#print axioms` for every theorem listed here (`lake build LcvxObstruction.Soundness.Axioms`) gives only
`[propext, Classical.choice, Quot.sound]`.

Build: `cd lean/LcvxObstruction && lake build LcvxObstruction.Soundness.Axioms` (builds every module below).

What is formalized is **Theorem 1 (`thm:sound`) of `aiaa-2027-algorithm/main.tex`, Steps 1–5 of its proof, and the uniqueness
claim at the end of Step 1** (math/10 Theorem F, Lemmas 2–6; Lemma 1 is `TVC.cop_identity`, reused in `flat_cop`). The program
is the one printed in the paper (Eqs. `tilt`, `gimbal`, `sigma`, i.e. math/10's (R1)–(R6) with ρ = κ = 0).

| File | Content | Paper |
|---|---|---|
| `Vec.lean` | `E3 = EuclideanSpace ℝ (Fin 3)`, `ez`, `proj b x = Π_b x`, cross-product identities on `TVC.cross3`, `‖x×y‖ ≤ ‖x‖‖y‖`, product rule `HasDerivAt.cross3` | notation |
| `Pointwise.lean` | flat map at one instant (`bOf`, `bdOf`, `wOf` = `Π_b b̈`, `aOf`, `tauOf`), the rows `Rows`, **`pointwise_bounds`** | Eq. `flat`; Step 3 |
| `Hull.lean` | `rowSet`, **`convex_rowSet`**, **`rows_combo`**, `le_combo`, `combo_le` | Step 4 |
| `FlatMap.lean` | derivatives of `‖u‖`, `b`, `ḃ`, `Ω`; `newton_flat`, `euler_flat`, `norm_thrustOf` | Step 1 |
| `Boundary.lean` | **`boundary_initial`**, **`boundary_final`** | Step 2 |
| `MassRows.lean` | `chordExp`, `tangentExp`, chord above / tangent below `e^{-z}` | Eq. `mass`, Step 5 |
| `Uniqueness.lean` | `attRhs_lipschitz`, **`attitude_unique`** (Gronwall, `ODE_solution_unique_of_mem_Icc_right`) | end of Step 1 |
| `Setup.lean` | `Consts`, `InitData`, `Plan`, `Standing`, **`Feasible`**, the flat-map trajectory `Plan.bF … Plan.accF`, `zlo`, `zup` | Eqs. `eom`, `flat`, `hull`, `prog`–`mass`, `z` |
| `Instant.lean` | `exists_span`, `rows_at`, `bounds_at` (Steps 3+4 along the plan), continuity of `τ`, `hasDerivAt_massF` | Steps 3, 4 |
| `Mass.lean` | `intTau_upper`, `intTau_span`, `intTau_lower`, **`logMass_le_zup`**, **`zlo_le_logMass`**, **`throttle_at`**, **`fuel_bound`** | Step 5 |
| `Theorem.lean` | **`flat_eom`**, **`flat_initial`**, **`flat_final`**, **`flat_limits`**, **`flat_unique`**, `flat_cop`, **`soundness`** | Theorem 1 |
| `Bernstein.lean` | cubic Bernstein weights: nonnegative, sum 1, continuous, `∫_span Bⱼ = h/4` (`bernSpan_props`) | Eq. `hull` |
| `Spline.lean` | quintic on a span (`quint0 … quint4`), Bézier points raised to degree 3 (`bezier3`, `splineU`, `splineU1`, `splineU2`), **`hull_of_quintic`** | Sec. "Spline Parametrization", Eq. `hull` |
| `SplineTheorem.lean` | `FeasibleSpline`, `FeasibleSpline.toFeasible`, **`soundness_spline`** | Theorem 1 for the planner's parametrization |
| `Axioms.lean` | `#print axioms` | — |

## 1. Objects

Vectors are `E3 = EuclideanSpace ℝ (Fin 3)` (Euclidean norm `‖·‖`, inner product `⟪·,·⟫`); `ez = e_z`; `proj b x = x − ⟪b,x⟫ b`
is `Π_b x`, and `proj ez x` is the horizontal part `x_h`. The cross product is `TVC.cross3` (Mathlib's `⨯₃` transported).

**Data** (`Setup.lean`). `Consts`: `g₀, ε, α, θmax, δmax, φ, ℓb, Tmin, Tmax, mdry, h, S`, with `tf = S h` and span `s` (`s : ℕ`,
`s < S`) equal to `[s h, (s+1) h]`. `InitData`: `r0, v0, b0, bd0 (ḃ₀), β0, m0`; the target is the origin. `Plan`: the curve `y`
with derivative functions `y1 … y4`, control tuples `U, U1, U2 : ℕ → Fin 4 → E3`, auxiliaries `q, k, G, σ`, weights
`B : ℕ → Fin 4 → ℝ → ℝ`, and the mass-row constants `zmin, zmax, zhat` (the interval of the chord and the point of the
tangent). `u t = y2 t + g₀ ez`. `zlo s = ln m₀ − α (h/4) Σ_{k ≤ s} Σⱼ σ_{k,j}`, `zup s = ln m₀ − α(⟪ez, y1(s h)⟫ − ⟪ez, y1 0⟫ + g₀ s h)`
(Eq. `z`). `sigmaT s t = Σⱼ B_{s,j}(t) σ_{s,j}`; `sigmaSum = Σ_{k<S} Σⱼ σ_{k,j}`.

**Flat map** (Eq. `flat`): `bF = u/‖u‖`, `bdF = Π_b u̇/‖u‖`, `wF = (Π_b ü − 2⟪b,u̇⟫ ḃ)/‖u‖` (the paper's `Π_b b̈`), `aF = ‖u‖ + ε‖ḃ‖²`,
`tauF = √(a² + ε²‖Π_b b̈‖²)`, `massF t = m₀ exp(−α ∫₀ᵗ τ)`, `omegaF = b × ḃ`, `omegaDotF = b × Π_b b̈`, `taF = m a`,
`tperpF = −m ε Π_b b̈`, `thrustF = T_a b + T_⊥`, `posF = y − ε b`, `velF = ẏ − ε ḃ`, `accF = ÿ − ε (Π_b b̈ − ‖ḃ‖² b)`.
(`tauE` is `τ` composed with the clamp to `[0, t_f]`; it only serves to write the quadrature, and equals `τ` on `[0, t_f]`.)

**Rows** (`Pointwise.lean`). `Rows θ δ ε φ ℓb U U₁ U₂ q k G σ` is exactly Eqs. `tilt`, `gimbal`, `sigma` with `p = ⟪ez, U⟫`:
`‖proj ez U‖ ≤ tan θ · p`, `ℓb ≤ p`, `‖U₁‖² ≤ q p`, `‖U₂ − k ez‖ + sin θ |k| + q ≤ G`, `ε G ≤ tan δ (2φp − φ²)`,
`√((‖U‖ + εq/ℓb)² + (εG/ℓb)²) ≤ σ`.

## 2. The main theorem

`soundness (hC : Standing C D) (hP : Feasible C D P)` (Theorem.lean) concludes, for the flat-map trajectory:

| Conclusion (Lean) | Paper |
|---|---|
| ∀ t ∈ [0,t_f]: `HasDerivAt posF (velF t) t`, `HasDerivAt velF (accF t) t`, `m • accF = T − (m g₀) • ez` | Eq. `eom`, `m r̈ = T − m g₀ e_z` (Step 1) |
| `HasDerivAt bF (Ω × b) t`, `⟪Ω, b⟫ = 0` | `ḃ = Ω × b`, `Ω ⊥ b` (Step 1) |
| `HasDerivAt omegaF (omegaDotF t) t` and `∀ Jt L, Jt = m ε L → Jt • Ω̇ = (−L b) × T` | `J_t Ω̇ = (−L b) × T` with `m ε L = J_t` (Step 1) |
| `HasDerivAt massF (−α ‖T‖) t` | `ṁ = −α ‖T‖` (Step 1) |
| `T = T_a b + T_⊥`, `⟪b, T_⊥⟫ = 0` | thrust decomposition |
| `posF 0 = r₀`, `velF 0 = v₀`, `bF 0 = b₀`, `bdF 0 = ḃ₀`, `omegaF 0 = b₀ × ḃ₀`, `massF 0 = m₀` | "started from `(r₀,v₀,b₀,ḃ₀,m₀)`" (Step 2) |
| `tperpF 0 = −(m₀ ε) β₀` | conclusion 1 (Step 2) |
| `posF t_f = 0`, `velF t_f = 0`, `bF t_f = ez`, `bdF t_f = 0`, `omegaF t_f = 0`, `tperpF t_f = 0` | conclusion 2 (Step 2) |
| ∀ t ∈ [0,t_f]: `Tmin ≤ ‖T‖ ≤ Tmax`, `0 < T_a`, `‖T_⊥‖ ≤ tan δmax · T_a`, `arctan(‖T_⊥‖/T_a) ≤ δmax`, `angle b ez ≤ θmax` | conclusion 3 (Steps 3–5; `tan μ = ‖T_⊥‖/T_a`) |
| `m₀ − m(t_f) ≤ m₀ (1 − exp(−α (h/4) Σσ))`, `mdry ≤ m(t_f)` | conclusion 4 (Step 5) |

`flat_unique` is the uniqueness half of "have the unique solution `r = y − ε b`": any `(r', v', b', Ω', m')`, continuous on
`[0,t_f]` with right derivatives on `[0,t_f)`, satisfying `ṙ' = v'`, `m' v̇' = T − m' g₀ e_z`, `ḃ' = Ω' × b'`,
`(m' ε L) Ω̇' = (−L b') × T` (any `L(t) ≠ 0`), `ṁ' = −α ‖T‖` with the same thrust history `T`, and initial data
`r'(0) = r₀`, `v'(0) = v₀`, `b'(0) = b₀`, `⟪Ω'(0), b₀⟫ = 0`, `Ω'(0) × b₀ = ḃ₀`, `m'(0) = m₀`, equals `(posF, velF, bF, omegaF, massF)`
on `[0, t_f]`. Proof: mass first (same derivative), then `(b, Ω)` by Gronwall (`attitude_unique`: bilinear right-hand side,
Lipschitz on a ball that contains both solutions by compactness, with `|1/(mε)| ≤ 1/(m(t_f) ε)` and `‖T‖ ≤ T_max`), then `v`,
then `r`. `omega0_eq` shows that zero roll and `ḃ₀` fix `Ω₀ = b₀ × ḃ₀`.

`flat_cop` applies Lemma 1 (`TVC.cop_identity_E3`) to the solution: `ÿ = (T_a/m − ε‖Ω‖²) b − g₀ e_z`, a consistency check.

### Theorem 1 for the piecewise-quintic plan: `soundness_spline`

`soundness_spline (hC : Standing C D) (hF : FeasibleSpline C D P c)` has exactly the conclusions of `soundness`.
`FeasibleSpline C D P c` (coefficients `c : ℕ → Fin 6 → E3`) replaces the hull fields `hull_u, hull_u1, hull_u2` and the weight
fields `B_nonneg, B_sum, B_cont, B_int` of `Feasible` by:

* `poly`: on every span `s < S`, `y(t) = Σᵢ₌₀⁵ (t − s h)ⁱ c_{s,i}` (`EqOn P.y (quint0 (s*h) (c s)) (C.span s)`);
* `B_eq`: `P.B = bernSpan C.h` (the cubic Bernstein weights of each span);
* `U_eq, U1_eq, U2_eq`: the control tuples are `splineU g₀ h (c s)`, `splineU1 h (c s)`, `splineU2 h (c s)`, the degree-3 Bézier
  points of `u = (2c₂ + g₀e_z) + x(6h c₃) + x²(12h² c₄) + x³(20h³ c₅)`, `u̇ = 6c₃ + x(24h c₄) + x²(60h² c₅)`,
  `ü = 24c₄ + x(120h c₅)`, `x = (t − s h)/h` (`bezier3 a₀ a₁ a₂ a₃ = (a₀, a₀ + a₁/3, a₀ + 2a₁/3 + a₂/3, a₀+a₁+a₂+a₃)`;
  linear in the coefficients).

All other fields (smoothness `dy … cy4`, `bc_*`, `bcf_*`, `rows`, `z_int`, `mass_lo`, `mass_up`, `dry`) are those of `Feasible`.
`hull_of_quintic` proves the three hull identities: the derivatives `y₁ … y₄` of `y` equal those of the quintic on the closed span
by uniqueness of one-sided derivatives on `[s h, (s+1) h]` (`eqOn_deriv_of_eqOn`), and `sum_bern3_bezier3` is the
Bernstein–Bézier identity. Coefficients are in powers of `t − s h` (Taylor data at the span start); the B-spline basis is not
needed: the theorem holds for any `C⁴` curve that is a quintic on each span, which a clamped quintic B-spline with uniform spans is.

## 3. Step by step

| Step | Lean | Statement |
|---|---|---|
| 1 | `hasDerivAt_norm_of`, `hasDerivAt_bOf`, `hasDerivAt_bdOf` | `f' = ⟪b,u̇⟫`; `b' = Π_b u̇/f`; `ḃ' = Π_b b̈ − ‖ḃ‖² b` with `Π_b b̈ = (Π_b ü − 2⟪b,u̇⟫ḃ)/f` (needs `u(t) ≠ 0` only) |
| 1 | `hasDerivAt_omegaOf`, `inner_omegaOf`, `cross3_omegaOf` | `Ω = b × ḃ`: `Ω̇ = b × Π_b b̈`, `Ω ⊥ b`, `Ω × b = ḃ` |
| 1 | `newton_flat`, `euler_flat`, `norm_thrustOf`, `norm_tperpOf` | force and torque balance; `‖T‖ = m τ`; `‖T_⊥‖ = m ε ‖Π_b b̈‖` |
| 1 | `hasDerivAt_massF` | `ṁ = −α m τ` (FTC on the continuous `τ`) |
| 2 | `boundary_initial` | `u = f₀b₀`, `Π₀u̇ = f₀ḃ₀`, `Π₀ü = f₀β₀ + 2⟪b₀,u̇⟫ḃ₀`, `‖b₀‖ = 1`, `⟪e_z,b₀⟫ > 0`, `u_z > 0` ⇒ `f₀ > 0`, `b = b₀`, `ḃ = ḃ₀`, `Π_b b̈ = β₀`, and `ḃ₀ ⊥ b₀`, `β₀ ⊥ b₀` (derived, not assumed) |
| 2 | `boundary_final` | `u_h = u̇_h = ü_h = 0`, `u_z > 0` ⇒ `b = e_z`, `ḃ = 0`, `Π_b b̈ = 0` |
| 3 | `cos_le_inner_ez_bOf`, `norm_proj_ez_le_sin`, `pointwise_bounds` | rows at `(u,u̇,ü)` ⇒ `cos θ ≤ ⟪e_z,b⟫`, `f‖ḃ‖² ≤ q`, `f‖Π_b b̈‖ ≤ G`, `ε‖Π_b b̈‖ ≤ tan δ · a`, `p ≤ τ ≤ σ` |
| 4 | `convex_rowSet`, `rows_combo`, `le_combo`, `combo_le` | the rows cut out a convex set; Bernstein-weighted combinations of feasible tuples are feasible; same for the half-planes of Eq. `mass` once the feasible point is fixed |
| 4 | `rows_at`, `bounds_at`, `exists_span` | along the plan, at every `t ∈ [0, t_f]` |
| 5 | `exp_neg_le_chordExp`, `tangentExp_le_exp_neg` | chord above, tangent below `e^{−z}` |
| 5 | `intTau_upper`, `logMass_le_zup` | `z(t) ≤ z(t_s) ≤ ln m₀ − α∫₀^{t_s} u_z = z_up,s` |
| 5 | `intTau_span`, `intTau_lower`, `zlo_le_logMass` | `z(t) ≥ z(t_{s+1}) ≥ ln m₀ − α∫₀^{t_{s+1}} σ = z_lo,s` |
| 5 | `throttle_at`, `fuel_bound` | `Tmin ≤ m p ≤ m τ ≤ m σ ≤ Tmax`; `z(t_f) ≥ z_lo,S` |

## 4. Hypotheses

### Standing assumptions (`Standing`)

`0 < h`, `0 < S`, `0 < ε`, `0 ≤ α`, `0 < m₀`, `0 ≤ θmax < π/2`, `0 ≤ δmax < π/2`, `0 < ℓb`, `0 ≤ Tmin`, `0 ≤ Tmax`, `‖b₀‖ = 1`,
`0 < ⟪e_z, b₀⟫`. Assumption CoP (`ε` constant) is built in: `ε` is a constant of `Consts`.

### Feasibility (`Feasible`), mapped to the paper

| Field | Paper |
|---|---|
| `rows` | Eqs. `tilt`, `gimbal`, `sigma` on every control tuple |
| `z_int` | the "two further linear constraints" confining `z_lo,s` to `[z_min,s, z_max,s]`, with `z_min,s < z_max,s` |
| `mass_lo`, `mass_up` | Eq. `mass` (with `c_s = chordExp`, `τ_s = tangentExp`) |
| `dry` | `z_lo,S ≥ ln m_dry` |
| `bc_y, bc_y1, bc_u, bc_u1, bc_u2` | Eq. `bc0` |
| `bcf_y, bcf_y1, bcf_u, bcf_u1, bcf_u2` | Eq. `bcf` (target at the origin) |
| `dy, dy1, dy2, dy3, cy4` | `y` four times continuously differentiable ("clamped quintic B-spline … four times continuously differentiable") |
| `B_nonneg, B_sum, B_cont, B_int` | Eq. `hull`, properties of the weights; **proved** for the cubic Bernstein weights by `bernSpan_props` |
| `hull_u, hull_u1, hull_u2` | Eq. `hull`, `(u,u̇,ü)(t) = Σⱼ Bⱼ(t)(U,U₁,U₂)ⱼ` on each span |

### Hypotheses that are not in the paper's statement, and why

1. **`dy … cy4` as `HasDerivAt` on all of `ℝ`.** The paper has `y ∈ C⁴` on `[0, t_f]`. Lean's `HasDerivAt` at the endpoints
   needs `y` on a neighbourhood; a spline extends polynomially past its ends, so this is harmless.
2. **`hull_u, hull_u1, hull_u2`** (in `soundness` only). In `soundness_spline` they are proved (`hull_of_quintic`) from "`y` is a
   quintic on each span" with the explicit tuples `splineU*` and the Bernstein weights `bernSpan`. What remains is that `y` is
   `C⁴` and piecewise quintic, which is what a clamped quintic B-spline with uniform spans is; the B-spline basis (and the map
   from its `S + 5` coefficients per axis to the span coefficients `c`) is not formalized.
3. **`⟪e_z, b₀⟫ > 0` instead of `∠(b₀, e_z) ≤ θmax`.** Weaker than the paper (independent check, point 3); `ḃ₀ ⊥ b₀`, `β₀ ⊥ b₀`
   are derived from `bc_u1`, `bc_u2`.
4. **Sign conditions** `0 ≤ θmax < π/2`, `0 ≤ δmax < π/2`, `0 ≤ α`, `0 ≤ Tmin`, `0 ≤ Tmax`, `0 < ε`, `0 < m₀`, `0 < h`, `0 < S`.
   Implicit in the paper. Each is used: `sin θmax ≥ 0` (Step 3 and Step 4's convexity of the `accel` row), `tan δmax ≥ 0`
   (Step 3, gimbal), `ε ≥ 0` (`a ≥ f`), `α ≥ 0` (mass brackets), `Tmin, Tmax ≥ 0` (multiplying the chord/tangent inequalities).
5. **`z_min,s < z_max,s` and `z_lo,s ∈ [z_min,s, z_max,s]`** (`z_int`): the paper's "two further linear constraints", made explicit.
6. **Euler equation with variable mass.** The conclusion is `J_t Ω̇ = (−L b) × T` for every `L` and `J_t = m(t) ε L`, i.e. the
   paper's `m ε L = J_t` read at each instant. With depleting mass and constant `ε`, `J_t` and/or `L` must vary in time (paper
   §2: "`J_t` scales with `m L`"); the model `J_t Ω̇ = τ` is then the paper's equation as written, without a `J̇_t Ω` term.
   The Lean statement is exactly that model.
7. **Uniqueness**: the competitor solves Eq. `eom` with the **same thrust history** `T(t)` (open loop, as in the paper), with
   `J_t = m' ε L(t)`, `L(t) ≠ 0`, zero roll rate at `t = 0` (`⟪Ω'(0), b₀⟫ = 0`; the model has `Ω ⊥ b`), and is continuous on
   `[0,t_f]` with right derivatives on `[0,t_f)`. Zero roll is only assumed at `t = 0`; that it persists follows from uniqueness.

### Not formalized

* The B-spline basis itself (item 2; the piecewise-quintic form is enough), and the SOCP form of the rows (the Lean rows are the inequalities).
* The altitude floor and glide slope (sampled, soft; outside the theorem in the paper too), slew rates, and Proposition `prop:inc`.
* Numerical (inexact) feasibility: the theorem is for exactly feasible points (independent check, point 1).

## 5. Findings on the paper proof

No step is wrong. Points to state more precisely:

* **Step 4, convexity.** The `sigma` row alone, `√((‖U‖ + εq/ℓb)² + (εG/ℓb)²) ≤ σ`, is not convex in `(U, q)` when `q < 0`
  (e.g. `ε/ℓb = 1`, `q = −1`, `G = 0`, `σ = 0`: `U = ±e_x` satisfy it, `U = 0` does not). The set cut out by all rows is convex
  because `‖U₁‖² ≤ q p` with `p ≥ ℓb > 0` forces `q ≥ 0` (`convex_rowSet` uses this). "Eqs. (tilt–sigma) describe a convex set" is
  therefore true for the rows together, not row by row; a solver that models the row with an epigraph variable `s ≥ ‖U‖` is fine.
* **Step 4 applied to Eq. `mass`**: needs the feasible point fixed first (`z_lo,s` contains the `σ` of the same span); the paper's
  text now says so, and the Lean proof does it that way (`le_combo`, `combo_le` with constant bounds).
* **Theorem hypothesis on `b₀`**: `∠(b₀,e_z) ≤ θmax` can be weakened to `⟪e_z,b₀⟫ > 0` (Lean uses the weaker one).
* **Euler equation**: see item 6 above; the theorem should say `J_t(t) = m(t) ε L(t)` rather than constant `J_t`, `L`.
* **Uniqueness**: "locally Lipschitz, so the solution is unique" needs the solutions to be bounded on `[0, t_f]` (true for
  continuous solutions by compactness), `m` bounded away from zero (true: `m ≥ m(t_f) > 0`), and the initial `Ω` fixed by zero
  roll; all three are supplied in `flat_unique`.
