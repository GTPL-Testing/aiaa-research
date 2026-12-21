import LcvxObstruction.Soundness.Hull
import LcvxObstruction.Soundness.Boundary
import LcvxObstruction.Soundness.MassRows
import LcvxObstruction.Soundness.Uniqueness

/-!
# Soundness of CoP-SOCP: the program and the flat-map trajectory

Paper `aiaa-2027-algorithm/main.tex`, Sections "Vehicle Model" (Eq. `eom`), "A Sound Convex
Program" (Eqs. `flat`, `hull`, `prog`, `bc0`, `bcf`, `tilt`, `gimbal`, `sigma`, `mass`, `z`).

* `Consts`: `g₀`, `ε` (constant: assumption CoP), `α`, `θ_max`, `δ_max`, `φ`, `ℓ_b`, `T_min`,
  `T_max`, `m_dry`, the span length `h` and the number of spans `S` (`t_f = S h`).
* `InitData`: `r₀, v₀, b₀, ḃ₀, β₀, m₀`; the target is the origin.
* `Plan`: a candidate solution of the program: the curve `y` with derivatives `y₁ … y₄`, the
  control tuples `(U, U₁, U₂)_{s,j}`, the auxiliaries `q, k, G, σ`, the Bernstein weights `B_{s,j}`
  and the mass-row constants `z_min,s`, `z_max,s`, `ẑ_s`. Spans are indexed by `s : ℕ`, `s < S`,
  span `s` is `[s h, (s+1) h]`, tuples by `j : Fin 4`.
* `Standing`: the standing assumptions on the constants and initial data.
* `Feasible`: the hypothesis that the plan is feasible for the program (all rows), that `y` is
  `C⁴`, and the hull property `hull` of the Bernstein weights (stated abstractly).
* the flat-map trajectory: `Plan.bF`, `Plan.massF`, `Plan.thrustF`, `Plan.posF`, … (paper
  Eq. `flat`).
-/

open scoped RealInnerProductSpace
open LcvxObstruction.TVC (cross3)
open Set

namespace LcvxObstruction.Soundness

/-- Constants of the vehicle and of the program. -/
structure Consts where
  /-- gravity `g₀` -/
  g₀ : ℝ
  /-- centre-of-percussion offset `ε = J_t/(m L)`, constant (assumption CoP) -/
  ε : ℝ
  /-- mass flow per unit thrust -/
  α : ℝ
  θmax : ℝ
  δmax : ℝ
  φ : ℝ
  ℓb : ℝ
  Tmin : ℝ
  Tmax : ℝ
  mdry : ℝ
  /-- span length -/
  h : ℝ
  /-- number of spans -/
  S : ℕ

/-- Initial state: position, velocity, body axis, body-axis rate, lateral angular acceleration
`β₀ = Π_b b̈(0)` produced by the present gimbal deflection, mass. -/
structure InitData where
  r0 : E3
  v0 : E3
  b0 : E3
  bd0 : E3
  β0 : E3
  m0 : ℝ

/-- A candidate solution of the program. -/
structure Plan where
  y : ℝ → E3
  y1 : ℝ → E3
  y2 : ℝ → E3
  y3 : ℝ → E3
  y4 : ℝ → E3
  U : ℕ → Fin 4 → E3
  U1 : ℕ → Fin 4 → E3
  U2 : ℕ → Fin 4 → E3
  q : ℕ → Fin 4 → ℝ
  k : ℕ → Fin 4 → ℝ
  G : ℕ → Fin 4 → ℝ
  σ : ℕ → Fin 4 → ℝ
  B : ℕ → Fin 4 → ℝ → ℝ
  zmin : ℕ → ℝ
  zmax : ℕ → ℝ
  zhat : ℕ → ℝ

namespace Consts

variable (C : Consts)

/-- Final time `t_f = S h`. -/
def tf : ℝ := C.S * C.h

/-- Span `s`: `[s h, (s+1) h]`. -/
def span (s : ℕ) : Set ℝ := Icc (s * C.h) ((s + 1) * C.h)

/-- Clamp to `[0, t_f]`. -/
noncomputable def clamp (t : ℝ) : ℝ := max 0 (min t C.tf)

end Consts

namespace Plan

variable (C : Consts) (D : InitData) (P : Plan)

/-- `u = ÿ + g₀ e_z`. -/
noncomputable def u (t : ℝ) : E3 := P.y2 t + C.g₀ • ez

/-- `z_lo,s = ln m₀ - α (h/4) Σ_{spans ≤ s} Σⱼ σⱼ` (paper Eq. `z`). -/
noncomputable def zlo (s : ℕ) : ℝ :=
  Real.log D.m0 - C.α * (C.h / 4 * ∑ k ∈ Finset.range (s + 1), ∑ j, P.σ k j)

/-- `z_up,s = ln m₀ - α (ẏ_z(t_s) - ẏ_z(0) + g₀ t_s)` (paper Eq. `z`). -/
noncomputable def zup (s : ℕ) : ℝ :=
  Real.log D.m0 - C.α * (⟪ez, P.y1 (s * C.h)⟫ - ⟪ez, P.y1 0⟫ + C.g₀ * (s * C.h))

/-- The total `Σ σ` over all tuples (the objective is `(h/4) Σ σ`). -/
def sigmaSum : ℝ := ∑ k ∈ Finset.range C.S, ∑ j, P.σ k j

/-- Interpolated `σ(t) = Σⱼ Bⱼ(t) σⱼ` on span `s`. -/
def sigmaT (s : ℕ) (t : ℝ) : ℝ := ∑ j, P.B s j t * P.σ s j

/-! ### The flat-map trajectory (paper Eq. `flat`) -/

noncomputable def bF (t : ℝ) : E3 := bOf (P.u C t)
noncomputable def bdF (t : ℝ) : E3 := bdOf (P.u C t) (P.y3 t)
/-- `Π_b b̈` -/
noncomputable def wF (t : ℝ) : E3 := wOf (P.u C t) (P.y3 t) (P.y4 t)
noncomputable def aF (t : ℝ) : ℝ := aOf C.ε (P.u C t) (P.y3 t)
noncomputable def tauF (t : ℝ) : ℝ := tauOf C.ε (P.u C t) (P.y3 t) (P.y4 t)
/-- `τ` extended continuously outside `[0, t_f]` (only used to write the quadrature). -/
noncomputable def tauE (t : ℝ) : ℝ := P.tauF C (C.clamp t)
/-- `m(t) = m₀ exp(-α ∫₀ᵗ τ)`. -/
noncomputable def massF (t : ℝ) : ℝ := D.m0 * Real.exp (-(C.α * ∫ s in (0 : ℝ)..t, P.tauE C s))
/-- `Ω = b × ḃ`. -/
noncomputable def omegaF (t : ℝ) : E3 := omegaOf (P.u C t) (P.y3 t)
/-- `Ω̇ = b × Π_b b̈`. -/
noncomputable def omegaDotF (t : ℝ) : E3 := cross3 (P.bF C t) (P.wF C t)
/-- `T_a = m a`. -/
noncomputable def taF (t : ℝ) : ℝ := P.massF C D t * P.aF C t
/-- `T_⊥ = -m ε Π_b b̈`. -/
noncomputable def tperpF (t : ℝ) : E3 := tperpOf C.ε (P.massF C D t) (P.u C t) (P.y3 t) (P.y4 t)
/-- `T = T_a b + T_⊥`. -/
noncomputable def thrustF (t : ℝ) : E3 :=
  thrustOf C.ε (P.massF C D t) (P.u C t) (P.y3 t) (P.y4 t)
/-- `r = y - ε b`. -/
noncomputable def posF (t : ℝ) : E3 := P.y t - C.ε • P.bF C t
/-- `ṙ = ẏ - ε ḃ`. -/
noncomputable def velF (t : ℝ) : E3 := P.y1 t - C.ε • P.bdF C t
/-- `r̈ = ÿ - ε b̈`, `b̈ = Π_b b̈ - ‖ḃ‖² b`. -/
noncomputable def accF (t : ℝ) : E3 :=
  P.y2 t - C.ε • (P.wF C t - ‖P.bdF C t‖ ^ 2 • P.bF C t)

end Plan

/-- Standing assumptions. `θ_max, δ_max ∈ [0, π/2)`, `ε, ℓ_b, h, m₀ > 0`, `α, T_min, T_max ≥ 0`,
`‖b₀‖ = 1` and `⟪e_z, b₀⟫ > 0` (weaker than the paper's `∠(b₀, e_z) ≤ θ_max`; independent check
point 3). -/
structure Standing (C : Consts) (D : InitData) : Prop where
  h_pos : 0 < C.h
  S_pos : 0 < C.S
  ε_pos : 0 < C.ε
  α_nonneg : 0 ≤ C.α
  m0_pos : 0 < D.m0
  θ_nonneg : 0 ≤ C.θmax
  θ_lt : C.θmax < Real.pi / 2
  δ_nonneg : 0 ≤ C.δmax
  δ_lt : C.δmax < Real.pi / 2
  ℓb_pos : 0 < C.ℓb
  Tmin_nonneg : 0 ≤ C.Tmin
  Tmax_nonneg : 0 ≤ C.Tmax
  b0_unit : ‖D.b0‖ = 1
  b0_up : 0 < ⟪ez, D.b0⟫

/-- **Feasibility for the program** (paper Eqs. `prog`, `bc0`, `bcf`, `tilt`, `gimbal`, `sigma`,
`mass`), together with the facts about the spline that the paper takes from its
parametrization: `y ∈ C⁴` (`dy … cy4`) and the hull property, Eq. `hull` (`B_* , hull_*`). -/
structure Feasible (C : Consts) (D : InitData) (P : Plan) : Prop where
  /-- `y` is four times differentiable with `y⁗` continuous. -/
  dy : ∀ t, HasDerivAt P.y (P.y1 t) t
  dy1 : ∀ t, HasDerivAt P.y1 (P.y2 t) t
  dy2 : ∀ t, HasDerivAt P.y2 (P.y3 t) t
  dy3 : ∀ t, HasDerivAt P.y3 (P.y4 t) t
  cy4 : Continuous P.y4
  /-- Eq. `hull`: on span `s`, `(u, u̇, ü)(t) = Σⱼ Bⱼ(t) (U, U₁, U₂)ⱼ`, `Bⱼ ≥ 0`, `Σ Bⱼ = 1`,
  `∫_span Bⱼ = h/4`, `Bⱼ` continuous. -/
  B_nonneg : ∀ s < C.S, ∀ t ∈ C.span s, ∀ j, 0 ≤ P.B s j t
  B_sum : ∀ s < C.S, ∀ t ∈ C.span s, ∑ j, P.B s j t = 1
  hull_u : ∀ s < C.S, ∀ t ∈ C.span s, P.u C t = ∑ j, P.B s j t • P.U s j
  hull_u1 : ∀ s < C.S, ∀ t ∈ C.span s, P.y3 t = ∑ j, P.B s j t • P.U1 s j
  hull_u2 : ∀ s < C.S, ∀ t ∈ C.span s, P.y4 t = ∑ j, P.B s j t • P.U2 s j
  B_cont : ∀ s < C.S, ∀ j, ContinuousOn (P.B s j) (C.span s)
  B_int : ∀ s < C.S, ∀ j, ∫ t in (s * C.h)..((s + 1) * C.h), P.B s j t = C.h / 4
  /-- Eq. `bc0`. -/
  bc_y : P.y 0 = D.r0 + C.ε • D.b0
  bc_y1 : P.y1 0 = D.v0 + C.ε • D.bd0
  bc_u : P.u C 0 = ⟪D.b0, P.u C 0⟫ • D.b0
  bc_u1 : proj D.b0 (P.y3 0) = ⟪D.b0, P.u C 0⟫ • D.bd0
  bc_u2 : proj D.b0 (P.y4 0) = ⟪D.b0, P.u C 0⟫ • D.β0 + (2 * ⟪D.b0, P.y3 0⟫) • D.bd0
  /-- Eq. `bcf` (target at the origin; `proj ez` is the horizontal part). -/
  bcf_y : P.y C.tf = C.ε • ez
  bcf_y1 : P.y1 C.tf = 0
  bcf_u : proj ez (P.u C C.tf) = 0
  bcf_u1 : proj ez (P.y3 C.tf) = 0
  bcf_u2 : proj ez (P.y4 C.tf) = 0
  /-- Eqs. `tilt`, `gimbal`, `sigma` on every control tuple. -/
  rows : ∀ s < C.S, ∀ j, Rows C.θmax C.δmax C.ε C.φ C.ℓb (P.U s j) (P.U1 s j) (P.U2 s j)
    (P.q s j) (P.k s j) (P.G s j) (P.σ s j)
  /-- Eq. `mass`: `z_lo,s` confined to `[z_min,s, z_max,s]` (the two further linear rows) -/
  z_int : ∀ s < C.S, P.zmin s < P.zmax s ∧ P.zmin s ≤ P.zlo C D s ∧ P.zlo C D s ≤ P.zmax s
  /-- Eq. `mass`: `p ≥ T_min c_s(z_lo,s)` -/
  mass_lo : ∀ s < C.S, ∀ j, C.Tmin * chordExp (P.zmin s) (P.zmax s) (P.zlo C D s) ≤ ⟪ez, P.U s j⟫
  /-- Eq. `mass`: `σ ≤ T_max τ_s(z_up,s)` -/
  mass_up : ∀ s < C.S, ∀ j, P.σ s j ≤ C.Tmax * tangentExp (P.zhat s) (P.zup C D s)
  /-- dry-mass row `z_lo,S ≥ ln m_dry` -/
  dry : Real.log C.mdry ≤ P.zlo C D (C.S - 1)

end LcvxObstruction.Soundness
