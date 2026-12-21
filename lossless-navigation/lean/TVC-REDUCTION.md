# TVC-1: formalizing the analytic reduction (`TVC1Reduction`)

Project `lean/LcvxObstruction` (Lean `v4.36.0-rc2`, Mathlib pinned). All new files are in
`LcvxObstruction/TVCReduction/`, namespace `LcvxObstruction.TVC`. They are imported from the root `LcvxObstruction.lean` and audited by `Verify.lean`. No `sorry`, no `axiom`, no `native_decide`. `#print axioms` for every theorem below
(`lake env lean LcvxObstruction/TVCReduction/Axioms.lean`) gives only `[propext, Classical.choice, Quot.sound]`.

Build: `lake build LcvxObstruction.TVCReduction.Final` (this builds all the modules below).

## 0. Summary

`TVC/Certificate.lean` had the whole analysis of math/06 §4 as one opaque hypothesis, `TVC1Reduction`.
This development replaces it, for the concrete model of `TVC/Model.lean`, with proved Lean lemmas plus
two explicit, sharper hypotheses:

| | before (`tvc1_model`) | now (`tvc1_concrete`) |
|---|---|---|
| analysis §4.1–4.5, §4.7 (majorants, torque remainders, moments, separability, absorption, bathtub) | in `TVC1Reduction` | **proved** (`density_le`, `gain_le_of_contCert`) |
| CoP identity / landing identity along a trajectory (Lemma 2.1, 2.3), zero-lateral moments | in `TVC1Reduction` | **proved** (`Wz_eq_f`, `lateral_moments_zero`) |
| regularity of admissible controls (`∇ḃ` integrand integrable, `⟪ḃ,b⟫ = 0`) | implicit | **proved** (`tvcRegular`, `inner_bd_b`) |
| Lemma 4.0 localization | in `TVC1Reduction` | hypothesis `TVCLocalized` |
| Lemma 4.6′ (finite SDP ⇒ continuous inequality (C)) | in `TVC1Reduction` | field `TVCContCert.cont` |
| certified numerics | `TVC1Certificate` | the fields `coeff_*`, `cont`, `scalar` of `TVCContCert` |

**Why `TVC1Reduction` is not produced from `TVC1Certificate`.** `TVC1Certificate` holds *abstract* matrices
`Q, G_k, m_j` and numbers `c_k, M^v_j, shift_j`. Nothing in it says that they are the Galerkin matrices of the
math/06 quadratic forms. For an arbitrary term of `TVC1Certificate` (for example `Q = 0`, `c_k = 0`) the
statement `TVC1Reduction` is false. So no theorem can derive `TVC1Reduction` from `TVC1Certificate` alone. A
link would have to assert that the matrices are the discretized forms. That is Lemma 4.6′ plus a matrix-
assembly specification, and it is not formalized. Instead the bound `gain ≤ U` is proved directly from a
**continuous-level** certificate (`TVCContCert`, math/06 Def. 4.5 in its continuous form (C)). The finite SDP
of `exact_cert.py`, via Lemma 4.6′, is what supplies that certificate.

## 1. Files

| File | Content |
|---|---|
| `TVCReduction/PointwiseCert.lean` | R2: pointwise certificate inequalities, early and late (pure real algebra) |
| `TVCReduction/Trajectory.lean` | R1: trajectory identities for `TVCAdmissible` controls (given `G` integrable) |
| `TVCReduction/Integrals.lean` | bounded-measurable bookkeeping `BM`, 2D Minkowski (separability of moments), bathtub (LP-dual form) |
| `TVCReduction/Chain.lean` | `TVCContCert`, `TVCRegular`, `TVCLocalized`, `Pen`; R3 `density_le` |
| `TVCReduction/Bound.lean` | R4–R5: `moment_pt`, **`gain_le_of_contCert`** |
| `TVCReduction/Theorem.lean` | `J0_eq`, `zero_lateral_bound`, `tvc1_model_contCert(_ctrl)` |
| `TVCReduction/Regularity.lean` | R0: `sq_primitive`, `energy_bound`, `integrableOn_Gacc`, **`tvcRegular`** |
| `TVCReduction/Final.lean` | **`tvc_gain_le`, `tvc1_concrete`, `tvc1_concrete_ctrl`** (regularity discharged) |
| `TVCReduction/Axioms.lean` | `#print axioms` |

## 2. Lean ↔ math/06 map

Notation of the model (`TVC/Model.lean`): `b`, `ḃ = bd`, `u ∈ relaxedSet a₁ a₂ δ (b)`,
`ḃ(t) = ∫₀ᵗ G`, `G = Gacc ε b bd u = -(1/ε)(u - ⟪u,b⟫b) - ‖ḃ‖² b`, and `f = fdens = ⟪u,b⟫ - ε‖ḃ‖²`.
Further: `k₁ = a₁ cos δ`, `T = tan δ`, `f₀ = fref` (`k₁` on `E = [0,s*]`, `a₂` on `L`), `J₀ = ∫ (s-s*) f₀`
(`J0_eq`: `= -k₁ s*²/2 + a₂(tf-s*)²/2`), and `h = (b₀, b₁)`, `n = (G₀, G₁) = ḧ`.

| Lean | Statement | math/06 |
|---|---|---|
| `integrableOn_Gacc`, `tvcRegular` | every `TVCAdmissible` control has `G ∈ L¹(0,tf)` (sup-argument plus energy bound) | implicit in §1 (well-posedness) |
| `energy_bound` | `G ∈ L¹(0,t)` ⇒ `‖ḃ(τ)‖ ≤ (2/ε)∫₀^T‖u‖` on `[0,t]` (from `‖ḃ‖² = 2∫⟪ḃ,G⟫ = -(2/ε)∫⟪ḃ,u⟫`) | Lemma 2.2 (integral form, crude) |
| `sq_primitive` | `(∫₀^τ φ)² = 2∫₀^τ(∫₀^s φ)φ` | product rule (AC) |
| `inner_bd_b`, `inner_bd_b_gen` | `⟪ḃ,b⟫ = 0` on `(0,t)` | `‖b‖ = 1` |
| `u_decomp` | `u = f b - ε G` | Lemma 2.1 (`ÿ = f b - g₀e_z`) |
| `ibp_weight` | `∫₀^T (s-c)φ = (T-c)∫φ - ∫₀^T∫₀^tφ` | integration by parts |
| `integral_inner_u`, `integral_weight_inner_u` | `∫⟪u,e⟫ = ∫ f⟪b,e⟫`, `∫(s-c)⟪u,e⟫ = ∫(s-c) f⟪b,e⟫` (uses `ḃ(tf)=0`, `b(tf)=e_z`) | Lemma 2.3 |
| `Wz_eq_f` | `W_z(u) = ∫(s-s*) f b_z` | Lemma 2.3, `ℓ = W_z + κ` |
| `lateral_moments_zero` | landing + `R_π θ = θ` ⇒ `∫ f bᵢ = 0`, `∫(s-s*) f bᵢ = 0` (`i = 0,1`) | §2 (`v_{0h} = -∫fh`, `Λ_h = ∫wfh`), §4.4 |
| `coord_repr` | `x = bᵢ`: `ẋ = ∫₀ᵗ Gᵢ`, `x = ∫₀ᵗ ẋ`, `x(tf) = ẋ(tf) = 0` | `h` is clamped; input of (C) |
| `speed_bz_sq_le` | `v² b_z² ≤ |ḣ|²` | §4.2 early |
| `torque_upper`, `torque_lower` | `|ḧ|² ≤ (1+κ)|q_h|²/ε² + (1+1/κ)V²|h|²`; `|q_h|² ≥ ε²[(1-ϑ)|ḧ|² - (1/ϑ-1)V²|h|²]` (R0: `εḧ = -q_h - εv²h`) | §4.3 remainders |
| `early_q_bound`, `q_le_K2` | `|q|²/ε² ≤ K₁² + κ_D Δp`, `κ_D = (k₁+a₂)T²/ε²`; `|q| ≤ a₂ sin δ` | §4.3 early / late |
| `late_Pi_lower`, `late_pen_le` | `Π ≥ C₂|q_h|² + (a₂/2)|h|² + εc|ḣ|²`; `ω_L|a₂-f| ≤ Π` (`ω_L ≤ c`, or `ω_L ≤ 1` under (A2)) | §4.2 late, §5.6 |
| `early_density_le`, `late_density_le` (R2) | gain density `≤ α|h|² + β|ḣ|² - (λ+μ)|ḧ|² + λ(1+κ)N̄² - pen` under the coefficient conditions | §4.2, §4.3, Def. 4.5 (i) |
| `density_le` (R3) | the same along a competitor, at every `s ∈ (0,tf)` with `b_z(s) ≥ c̄(s)`, `‖ḃ(s)‖² ≤ V̄(s)` | §4.1–4.3 |
| `sq_add_sq_integral_le` | `(∫φx₀)² + (∫φx₁)² ≤ (∫|φ|√(x₀²+x₁²))²` | §4.5 separability (vector moment = scalar bound) |
| `bathtub_pointwise` | `σD ≤ θωD + max(σ-θω,0)D_max` for `0 ≤ D ≤ D_max` | §4.7 bathtub, LP-dual form (`moment_check.py`) |
| `moment_pt` | `|f₀-f||h| ≤ m0dens + s̄ D`, `0 ≤ D ≤ D_max = a₂-k₁+εV̄` | §4.4, §4.7 |
| `gain_le_of_contCert` (R4–R5) | `W_z(u) - J₀ ≤ max U 0` for every relaxed admissible control landing from zero lateral data | §4.5 "Use" + §4.7 |
| `tvc_gain_le` | the same with `J₀` in closed form and regularity discharged | Thm TVC-1, competitor bound |
| `zero_lateral_bound` | `ℓ(θ) - (J₀ + g₀tf(s*-tf/2)) ≤ max U 0` on `F^rel ∩ Fix R_π` | §4 opening |
| `tvc1_concrete`, `tvc1_concrete_ctrl` | witness with `G_w > max U 0` ⇒ `θ_m ∉ F^rel`, `¬Convex F^X`, no uniform convex relaxation is lossless | **Theorem TVC-1** |

## 3. What remains a hypothesis (precisely)

`tvc1_concrete` has exactly these non-proved inputs.

**(H1) `CC : TVCContCert a₁ a₂ δ ε tf sS`.** This is data (`α β λ μ N̄² c̄ V̄ s̄ ω_L ϑ : ℝ → ℝ`;
`κ ξ ζ ρ₀ ρ_w c_w Pen_max U`) with measurability, boundedness on `[0,tf]`, signs, and three numerical facts:

* `coeff_all`, `coeff_early`, `coeff_late`: pointwise coefficient inequalities. Early (`s ≤ s*`, `W = s*-s`):
  `W k₁/(1+c̄) + λ(1+1/κ)V̄² ≤ α`, `W ε/c̄ ≤ β`, `μ ≤ 0`, `s̄ ≤ c_w ξ c̄`, and either
  (`k₁²T² ≤ N̄²ε²` and `λ(1+κ)κ_D ≤ (1-ξ)W c̄`) or (`a₂²T² ≤ ε²N̄²(1+T²)` and `ξ ≤ 1`). Late (`w = s-s*`):
  `0 < ϑ ≤ 1`, `-(1-ζ)w(a₂/2 - C₂ε²(1/ϑ-1)V̄²) + λ(1+1/κ)V̄² ≤ α`, `-(1-ζ)w ε c̄ ≤ β`,
  `μ ≤ (1-ζ)w C₂ε²(1-ϑ)`, `a₂²T² ≤ ε²N̄²(1+T²)`, (`ω_L ≤ c̄` or (`ω_L ≤ 1` and `εV̄ ≤ k₁`)), and `s̄ ≤ c_w ζ ω_L`.
  Throughout, `C₂ = c̄²/(2a₂)`, `s̄² ≥ 1 - c̄²`, `c̄ > 0`, and `λ, ω_L, s̄ ≥ 0`. These are the math/06 coefficient
  definitions written as inequalities. The coefficients in `certificate2.py` are at least as conservative:
  `1/cos²` instead of `1/cos`, and remainder factor `2(…)` instead of `(…)`.
* `cont` **= math/06 (C)**, restricted to clamped functions. For all `x, ẋ, n` with `n, n² ∈ L¹`,
  `ẋ = ∫₀ᵗ n`, `x = ∫₀ᵗ ẋ`, and `x(tf) = ẋ(tf) = 0`:
  `∫(αx² + βẋ² - (λ+μ)n²) ≤ ρ₀(∫f₀x)² + ρ_w(∫(s-s*)f₀x)²`.
  **This is Lemma 4.6′ applied to the externally certified finite SDP (`exact_cert.py`). It is not formalized.**
  Only its cell-level analytic inputs are in Lean (`TVC/Discretization.lean`).
* `scalar` (§4.7): for every `P ∈ [0, Pen_max]` there is `θ` with
  `V_λ + ρ₀(A₀(θ) + θP)² + ρ_w(A_w + c_wP)² - P ≤ U`, where
  `V_λ = ∫λ(1+κ)N̄²`, `A₀(θ) = ∫_E s̄εV̄ + ∫max(s̄ - θω_D|w|, 0)(a₂-k₁+εV̄)`, `A_w = ∫_E|w|s̄εV̄`, and
  `ω_D = ξc̄` on `E`, `ζω_L` on `L`. By LP duality this is equivalent to the math/06 `U_tot` with `μ₀^max(Pen)`.

**(H2) `TVCLocalized g₀ CC`** (math/06 Lemma 4.0). For every relaxed admissible control that lands from a
`θ` with `R_π θ = θ` and has `J₀ ≤ W_z(u)`:
`∀ s ∈ [0,tf], c̄(s) ≤ b_z(s) ∧ ‖ḃ(s)‖² ≤ V̄(s)` and `Pen(b,ḃ,u) ≤ Pen_max`, where
`Pen = ∫|s-s*| ω_D D` and `D = ⟪u,b⟫ - k₁` on `E`, `|a₂ - f|` on `L`.
**Not formalized.** It needs Agmon's inequality, the `E₀` and `c_abs` estimates, and the numerical step
functions of `localize.py`.

**(H3) The witness**: `θ_w ∈ F^X` with gain `≥ G_w > max U 0`. It is certified in Arb by `witness_check.py`;
not formalized.

`TVCRegular` is **not** a hypothesis any more (`tvcRegular`).

### Pipeline status

To turn (H1)–(H2) into checked facts for the GTPL instance, three steps remain. Each is outside this
development.

1. A Lean (or certified-export) specification of the cellwise-linear Galerkin matrices, and a formal
   Lemma 4.6′. The analytic cell lemmas already exist in `TVC/Discretization.lean`.
2. The pointwise coefficient checks of `coeff_*` for the stored certificate. These are numerical; they are
   checked conservatively in `exact_cert.py` but not against these exact Lean inequalities.
3. Lemma 4.0.

## 4. Errors in math/06

**None found.** Every step of §4.1–4.5 and §4.7 that was formalized goes through as written. Some steps go
through with *weaker* requirements than math/06 states:

* Early speed term (§4.2): `B₁ = ε/cos φ̄` suffices; math/06 uses `ε/cos²φ̄`. [verify-tvc] noted the same.
* R0 remainders (§4.3): the factor 2 in `2(v̄⁴|h|² + c₃²|ḣ|²)` is not needed when `c₃ = 0`.
* (A2) is used **only** to take the late penalty weight `ζ` instead of `ζ cos φ̄` (`late_pen_le`).
  (A1) enters only through `c̄ > 0` in `TVCLocalized`.
* The relaxed-set description in Lean (`⟪u,b⟫ ≥ a₁cos δ`, `‖u‖ ≤ a₂`, `‖Π_b u‖ ≤ ⟪u,b⟫tan δ`) is all §4 uses.
* (C) is used only for clamped `x` (`x(tf) = ẋ(tf) = 0`), so the `ρ_c` clamp terms play no role in the
  continuous argument; they matter only inside Lemma 4.6′.

The regularity of `TVCAdmissible` controls is not discussed in math/06. It holds in general
(`integrableOn_Gacc`): the integrand `G` is always integrable, by an energy estimate. It is not an extra
assumption.

## 5. `#print axioms`

`lake env lean LcvxObstruction/TVCReduction/Axioms.lean` prints, for each of `early_density_le`,
`late_density_le`, `Wz_eq_f`, `lateral_moments_zero`, `coord_repr`, `inner_bd_b`, `energy_bound`,
`integrableOn_Gacc`, `tvcRegular`, `sq_add_sq_integral_le`, `bathtub_pointwise`, `moment_pt`, `density_le`,
`gain_le_of_contCert`, `J0_eq`, `zero_lateral_bound`, `tvc1_model_contCert`, `tvc1_model_contCert_ctrl`,
`tvc_gain_le`, `tvc1_concrete` and `tvc1_concrete_ctrl`:
`depends on axioms: [propext, Classical.choice, Quot.sound]`.
