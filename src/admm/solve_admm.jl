# src/admm/solve_admm.jl
#
# SEAM: solve_admm — the hand-rolled dual-ascent ADMM loop.
# Declares its own `export`s per the include-graph convention.
#
# THE OUTER ORCHESTRATOR (thesis eq. 3.31 dual update, 3.46/3.47 blocks).
# Builds the per-node AGR-OPT[j] (thesis 3.46) and the whole-network DSO-OPT
# (thesis 3.47) subproblems ONCE, then alternates their coefficient-update solves
# and takes one gradient-ascent step on the coupling price each iteration (hand-rolled per
# CLAUDE.md — no Coluna/StructJuMP):
#
#     (1) AGR-OPT[j]:  solve with linear coeff −λ_j − ρ·c_j     → a_j = value(pag_j)   (thesis 3.46)
#     (2) DSO-OPT   :  solve with linear coeff −λ_j − ρ·a_j     → pag_dso_j            (thesis 3.47)
#     (3) primal residual  R_{p,j}[t] = value(pag_j[t]) − value(pag_dso_j[t])         (consensus → 0)
#         netflow target   c_j[t]     = netflow_j[t] = −value(pag_dso_j[t])           (for next AGR)
#         dual ascent      λ_j[t] ←  λ_j[t] + ρ·R_{p,j}[t]                            (thesis: λ ← λ + ρ·R)
#
# SIGN DERIVATION (the ONE augmented Lagrangian, NOT the
# thesis-3.47 printed sign). From the single MAX augmented Lagrangian of the centralized GLB-CVX
#     L_ρ = Σ_j U_ag,j − λ₀ᵀp_import − Σ_j λ_jᵀ R_{p,j} − (ρ/2) Σ_j ‖R_{p,j}‖²,
#           R_{p,j} = netflow_j + pag_j        (the physical balance 3.31)
# the AGR block fixes netflow_j = c_j (→ penalty −(ρ/2)(c_j+pag_j)², coeff −λ_j−ρ·c_j), and the
# DSO block renames pag_dso_j := −netflow_j (→ R_{p,j} = a_j − pag_dso_j, MIN penalty
# +(ρ/2)(pag_dso_j−a_j)², coeff −λ_j−ρ·a_j). Hence c_j = netflow_j = −value(pag_dso_j) (the
# network injection carries the OPPOSITE sign of the coupling variable — the digest-diagram
# "c_j = value(pag_dso_j)" is sign-ambiguous; this derivation is the authority). At the DSO
# optimum the internal balance dual β_j satisfies β_j = λ_j at consensus (pag_dso_j = a_j), so
# the recovered λ_j equals the centralized DADP `dual(balance_p[j])` with the SAME sign — pinned
# strictly-POSITIVE on the near-lossless uncongested 2-bus fixture.
#
# BUILD-ONCE / RE-SOLVE: AGR-OPT and DSO-OPT are built
# ONCE outside the loop; the loop mutates ONLY scalar objective coefficients via
# `set_objective_coefficient` (inside `solve_agr!`/`solve_dso!`) — NO JuMP model is constructed
# inside the loop, so num_variables/num_constraints are iteration-count-independent. (Clarabel is
# copy_to-only, so the per-iteration re-copy still happens and warm starts are a no-op —
# the win is eliminating the JuMP-side REBUILD, not solver warm starts.)
#
# STOPPING / FAIL-LOUD: stop on BOTH the Boyd 2-norm PRIMAL
# residual ‖r‖₂ = ‖a − pag_dso‖₂ ≤ ε_pri AND the z-block DUAL residual ‖s‖₂ = ρ·‖Δ(pag_dso)‖₂ ≤
# ε_dual, with per-unit-normalized thresholds ε_pri = √p·ε_abs + ε_rel·max(‖a‖,‖pag_dso‖) / ε_dual
# = √p·ε_abs + ε_rel·‖λ‖ (p = n = n_load_nodes·T). A primal-only stop is the textbook
# false-convergence bug — the dual side (the price has stopped moving) is MANDATORY. Hitting
# `maxiter` WITHOUT both residuals below threshold THROWS loudly (naming ‖r‖/ε_pri/‖s‖/ε_dual) —
# NEVER returns the last iterate silently. The centralized cross-validation is the
# outer false-convergence net.
#
# CONVERGENCE OUTPUTS: at convergence a FINAL DSO solve runs the SOC exactness gate
# (`solve_dso!(...; check_exact=true)` → `assert_socp_exact!`), welfare is recomputed from PRIMAL
# values (Σ value(U_ag) − Σ_t λ₀[t]·value(p_import) — NOT the penalized subproblem objective,
# as the penalized objective is not the welfare), and the converged coupling price is returned as the DADP.

using JuMP
using LinearAlgebra: BLAS

"""
    solve_admm(feeder, pf::AbstractPowerFlow, aggregators;
               T::Int = 24, λ₀, ρ, maxiter::Int = 200, tol::Real = 1e-5,
               ε_abs::Real = 1e-4, ε_rel::Real = 1e-3,
               τ::Real = 2.0, μ::Real = 10.0, ρ_min::Real = 1e-2, ρ_max::Real = 1e4,
               allow_export::Bool = true, reactive_consensus = ReactiveMode.OFF, ρ_q::Real = ρ,
               time_limit_s::Union{Nothing,Real} = nothing,
               atol_exact::Union{Nothing,Real} = nothing, rtol_exact::Real = 1e-4,
               agr_optimizer = nothing,
               parallel::Bool = false)
        -> (; welfare, dadp, λ, iters, residuals, dso_ctx, exact_maxgap, mu_q, q_devices,
              reactive_consensus_mode, status)

Solve the operational GLB-CVX social-welfare problem by hand-rolled 2-block ADMM (thesis
eqs. 3.46/3.47), the DECOMPOSED counterpart of the centralized [`solve_welfare`](@ref).
Recovers the SAME welfare AND the SAME day-ahead dynamic prices (DADPs) as the monolithic
optimum — the load-bearing correctness gate, since the transactive prices ARE the
duals of the nodal balance.

# Algorithm

 1. BUILD ONCE (outside the loop): one [`build_agr_opt`](@ref) per aggregator and one
    [`build_dso_opt`](@ref); initialize the coupling price `λ_j` (per load node) to `λ₀` (a
    physical warm start — the DADP is `λ₀` plus small loss/congestion/voltage terms), the netflow
    target `c_j` and the AGR-consensus target `a_j` to zeros, and an [`AdmmResiduals`](@ref).
 2. Iterate `k = 1:maxiter`: solve each [`solve_agr!`](@ref) with coeff `−λ_j − ρ·c_j` collecting
    `a_j = pag_j`; solve [`solve_dso!`](@ref) with coeff `−λ_j − ρ·a_j` (mid-loop `check_exact = false`) collecting `pag_dso_j`; compute the Boyd PRIMAL residual `‖r‖₂ = ‖a − pag_dso‖₂` and the
    z-block DUAL residual `‖s‖₂ = ρ·‖pag_dso − pag_dso_prev‖₂`, the per-unit
    thresholds `ε_pri`/`ε_dual` (Pattern 3), and the price move `‖Δλ‖₂`; [`record!`](@ref) the
    extended trace tuple; take the UNSCALED dual step `λ_j ← λ_j + ρ·R_{p,j}` (λ is NEVER rescaled on
    a ρ change), refresh the netflow target `c_j = −pag_dso_j`, and snapshot `pag_dso_prev = pag_dso`.
    Stop when [`converged`](@ref)`(residuals, ε_pri, ε_dual)` — BOTH `‖r‖ ≤ ε_pri` AND `‖s‖ ≤ ε_dual`
    (a primal-only stop is the textbook false-convergence bug).
    After the step, ADAPT ρ by residual balancing (Boyd §3.4.1): `ρ ← τ·ρ` if
    the primal lags (`‖r‖ > μ‖s‖`), `ρ ← ρ/τ` if the dual lags (`‖s‖ > μ‖r‖`), clamped to
    `[ρ_min, ρ_max]`; on an actual change call [`set_rho!`](@ref) on the DSO-OPT and every AGR-OPT so
    the quadratic penalty tracks ρ WITHOUT a rebuild (build-once preserved). ρ FREEZES once both
    residuals fall within `10×` their thresholds (Boyd's fixed-ρ convergence tail).
 3. On convergence: a FINAL [`solve_dso!`](@ref)`(...; check_exact = true)` runs the SOC exactness gate
    [`assert_socp_exact!`](@ref) (`exact_maxgap`); recompute `welfare = Σ_j value(U_ag,j) − Σ_t λ₀[t]·value(p_import[t])` from PRIMALS; set `dadp = λ`.

# Adaptive ρ (replaces a fixed ρ)

The `ρ` keyword is now the INITIAL penalty ρ₀ (call sites written for a fixed ρ keep working). ρ then adapts
by per-unit residual balancing (`τ`, `μ`) and is clamped to `[ρ_min, ρ_max]`, so the SAME
`(ε_abs, ε_rel, τ, μ, ρ_min, ρ_max)` converge the 2-bus, IEEE-13 AND IEEE-123 cases WITHOUT any
hard-coded scale-specific penalty (per-unit scale-invariance). λ is the UNSCALED physical
price and is NEVER rescaled on a ρ change. The `tol` keyword is RETAINED for call-site
compatibility but is superseded by the per-unit two-residual stop (`ε_abs`/`ε_rel`).

# Reactive consensus (`reactive_consensus`)

Threaded straight into [`build_dso_opt`](@ref) — its OWN default is IDENTICAL to
`build_dso_opt`'s: `_any_flexible_reactive(aggregators) ? LIVE : OFF`, applied BEFORE `normalize_reactive_mode` ever sees a bare sentinel, so a direct
`solve_admm` caller who omits `reactive_consensus` gets the smart default too (`build_dso_opt`'s
own smart default never fires for `solve_admm` callers, since this function always passes an
already-normalized `mode` — see below). At the FALLBACK `OFF` (no flexible-load/FourQuadBESS
member present), bit-for-bit identical to the behavior without reactive consensus: the per-load-node reactive
draw stays the constant `q_draw` and NO extra certificate runs. At `CERTIFIED` (an EXPLICIT caller
choice, since the smart default only ever resolves to `LIVE` or `OFF`),
`build_dso_opt` promotes it to the pinned coupling variable `qag_dso[j,t]`
(`ctx.meta[:qag_dso]`), and after the final consolidation solve this function additionally
certifies `:balance_q` via [`assert_no_slack`](@ref) — mirroring the `:balance_p` certificate —
so its dual becomes trustworthy/publishable (e.g. as a reactive DLMP component). This is a
ONE-SHOT certified dual read, NOT a live μ dual-ascent loop (thesis A3: `qag_dso` is pinned to a
fixed target that never moves, so convergence speed is materially unaffected).

# Live reactive dual-ascent (`reactive_consensus = ReactiveMode.LIVE`, `ρ_q::Real = ρ`)

`reactive_consensus` now accepts a 3-state [`ReactiveMode`](@ref) (a
`ReactiveMode.T`; `Bool` and `Symbol` values throw `ArgumentError`). The `LIVE` state makes `qag_dso[j,t]` a genuinely OPEN coupling variable — unpinned, unlike
`CERTIFIED` — and drives it with a SECOND, jointly-converging dual-ascent block on the SAME
outer loop, in EXACT mirror of the ACTIVE `λ`/`pag_dso` machinery above:

  - A reactive coupling multiplier `μ` (NEVER named bare `μ`/`mu`/`MU` internally — that
    identifier is the adaptive-ρ residual-balancing imbalance band, `μ::Real = 10.0` above; the
    internal state uses the distinct name `μq`) is dual-ascended alongside `λ`, with its OWN
    penalty weight `ρ_q` (defaults to tracking `ρ`, adapted independently thereafter).
  - JOINT STACKED STOPPING RULE (Boyd §3.3's multi-block caveat): the primal/
    dual residuals and per-unit thresholds are computed as ONE stacked norm over BOTH the active
    (`λ`/`pag_dso`) and reactive (`μ`/`qag_dso`) coupling axes, feeding a SINGLE
    [`record!`](@ref)/[`converged`](@ref) call — NEVER two independent per-block checks (a
    textbook false-convergence bug on a two-block ADMM). `ρ` and `ρ_q` adapt INDEPENDENTLY of
    each other (each block balances its OWN normalized residuals), since a shared ρ would be
    badly scaled for the typically much-smaller reactive channel.
  - SIGN CONVENTION (empirically verified on a 2-bus + `FourQuadBESS` fixture with
    REAL — non-near-lossless — impedance, mirroring EXACTLY how `λ`'s sign was originally pinned
    above): the internal `μq` converges to the NEGATED `dual(:balance_q[j])` — the SAME
    relationship `λ` has to `dual(:balance_p[j])` — consistent with the P↔Q structural symmetry
    of the single augmented Lagrangian (the reactive block is built by the IDENTICAL
    AGR-fixes-target / DSO-renames-coupling-variable construction, merely on the `Rq`/`qag_dso`
    axis). The reported `mu_q` (see Returns) is therefore the NEGATED internal `μq`, mirroring
    `λ_mat = -λ` exactly. (`mu_q` is the return-key handle the naming audit of the reactive tests RESERVED
    for exactly this quantity — `test_admm_reactive.jl`'s grep-audit header; a bare-`μ` return
    key would collide with the `μ::Real = 10.0` adaptive-ρ band kwarg in this very signature,
    as a review of the reactive mode found.)
  - The final consolidation block ALSO wires the NEW 4Q complementarity certificate
    ([`assert_4q_complementarity!`](@ref) via `solve_agr!`'s `check_4q` kwarg) for any aggregator
    whose devices genuinely include a `FourQuadBESS` — INDEPENDENT of `reactive_consensus`, since
    the App. C-style `p_ch·p_dch ≈ 0` property is a property of the DEVICE, not of whether its
    reactive coupling happens to be pinned or live.
  - CROSS-VALIDATION SCOPE: comparing a `LIVE` run against the centralized [`solve_welfare`](@ref)
    compares welfare, `λ`, AND `μ` — but NEVER an individual `FourQuadBESS`'s `q` trajectory. When
    the reactive nodal dual `μ ≈ 0` (a near-lossless/uncongested reactive channel, an HONEST
    feature of the model, not a bug), a device's own P-Q split inside its apparent-power cone can
    be non-unique/degenerate — pinning a non-unique quantity would be meaningless.

# Wall-clock budget (`time_limit_s::Union{Nothing,Real} = nothing`)

An OPTIONAL wall-clock budget for the WHOLE consensus loop, checked once per iteration
immediately AFTER the convergence check and BEFORE the dual-ascent update. The DEFAULT
`nothing` preserves the pre-existing unbounded behavior BYTE-FOR-BYTE — this is purely
additive. When a finite `time_limit_s` elapses before convergence, the loop breaks
HONESTLY: it does NOT throw (unlike the `maxiter` fail-loud cap below, which still fires
for a genuine non-convergence with NO time budget set) and it does NOT run the final
consolidation pass (which assumes a converged, certified iterate — meaningless on a
mid-loop point). Instead it returns EARLY with `status = :budget_exceeded` and
`welfare = dadp = λ = exact_maxgap = mu_q = nothing`, `q_devices = Dict{Int,Vector{Float64}}()`
— a `nothing` price is a deliberate signal that no certified transactive price exists yet,
never a plausible-but-uncertified number silently returned as if it were the DADP.

# Exactness-gate override seam (2026-08-22 follow-up —

`atol_exact::Union{Nothing, Real} = nothing, rtol_exact::Real = 1e-4`)

An ADDITIVE override onto [`assert_socp_exact!`](@ref)'s own `atol`/`rtol` kwargs, threaded
ONLY into the FINAL consolidation [`solve_dso!`](@ref) call (the mid-loop `check_exact = false`
call never reaches the gate, so there is nothing to thread there). The defaults (`nothing`/`1e-4`)
equal `assert_socp_exact!`'s own defaults, following this project's `rtol_exact` naming precedent
(`solve_welfare`, `stochastic_welfare.jl`, `subproblem.jl`).

`atol_exact = nothing` selects the gate's HYBRID per-branch/hour floor
`atol_b = max(TAU_SOLVER_EXACT, MEASURED_REL_TOL_EXACT·ref_b)` = `max(2e-7, 1e-9·ref_b)` (`ref_b = smax²`
for a thermally limited branch, else the head-branch `P²+Q²`); previously the ADMM default was
a FLAT `1e-6`. The verdict therefore CHANGED for existing callers relying on the default — it is
NOT bit-for-bit identical:

  - STRICTER where `ref_b < 1000` (smax below ≈ 31.6 pu, or an unlimited branch in an hour where
    the head-branch |S| is below ≈ 31.6 pu): the floor drops toward `2e-7`, so a consolidation
    gap in `(2e-7, 1e-6]` now raises `CertificateError`;
  - LOOSER where `ref_b > 1000`: up to ≈ `9.8e-6` on a limited branch with smax just below
    `SMAX_NO_LIMIT = 99`, and unbounded in principle on an unlimited branch whose hour's head
    flow exceeds ≈ 31.6 pu.

An explicit `Real` `atol_exact` is a FLAT per-branch floor that bypasses the hybrid computation.
The value that reached the gate is recorded in `dso_ctx.meta[:socp_atol_exact]`.
This is a SEAM, not a default weakening (certificate-laundering): it must never be
used to manufacture a passing verdict for a point that would otherwise be inexact under the
project's own default gate. A caller overriding it is asserting they have their OWN
independently measured noise floor for the tolerance they pass, mirroring how
`scripts/benchmark_ieee8500.jl`'s `IEEE8500_MV_EXACT_ATOL`/`IEEE8500_EXACT_ATOL` were derived.

# Aggregator solver-precision seam (`agr_optimizer = nothing`)

An ADDITIVE kwarg threading a caller-supplied optimizer factory into EVERY AGR-OPT
subproblem of this call (via [`_admm_build`](@ref) → [`build_agr_opt`](@ref)'s `optimizer`
kwarg). The default `nothing` resolves to the plain `select_optimizer(QP())` factory —
IDENTICAL to the pre-seam behavior (golden policy; the knife-edge canary is never
re-pinned). UNTYPED, mirroring `reactive_consensus` in the same signature.

Purpose: answer a certificate-NOISE refusal at the final consolidation by tightening the
SOLVER's convergence precision — NEVER by touching a gate. Measured case (POP-04): the
converged 784-house full-population ADMM point is refused by the battery-complementarity
certificate, whose product sits 0.04% over the ~1e-12 relative band at the
per-house-divided battery scale (`agreement.csv`). The intended
override shape is a tighter Clarabel factory:
`agr_optimizer = select_optimizer(QP(); tol_gap_abs = …, tol_gap_rel = …)`.
The factory is applied at BUILD time and AGR models are built ONCE, so the seam covers
ALL AGR solves of the call — the mid-loop coefficient-update solves AND the certify
re-solves. It does NOT touch the ADMM consensus knobs (ρ, ε_abs/ε_rel, maxiter — the
locked no-re-tuning configuration stays the default and is not overridden by this kwarg's
existence), mirroring [`solve_welfare`](@ref)'s `optimizer` kwarg and the
`atol_exact`/`rtol_exact` seam's caller-measured-floor discipline: the caller overriding
is asserting their own independently measured basis for the tolerance values they pass.

# Threaded executor (`parallel::Bool = false`)

An OPT-IN threaded executor for the aggregator subproblems (one `Threads.@spawn` task per
aggregator per iteration, joined in `load_nodes` order before the λ/dual update — the
aggregators are independent given λ). The DEFAULT `false` keeps the serial executor
BYTE-FOR-BYTE — this is purely additive (golden policy; the knife-edge canary is never
re-pinned). Under `parallel = true` the shared consensus region (DSO solve, residual
accumulation in the fixed `j, t` order, dual step, adaptive ρ) stays SERIAL, so the executed
float order per iteration is identical to the serial executor's; only the AGR-OPT solves are
dispatched concurrently, on a task-safe solve-only grain with all `AdmmState` writes applied
in the serial join region. The threaded path pins `BLAS.set_num_threads(1)` at executor entry
(process-global state, saved and restored on EVERY exit path) and
`MOI.NumberOfThreads() = 1` on each AGR model — threaded path ONLY, the solver factory
defaults are untouched. An error raised inside a parallel task surfaces after the join as the
ORIGINAL exception object (`CertificateError`/`SolveFailedError`/`ConvergenceError` with
serial's node attribution) — never a `TaskFailedException`/`CompositeException` wrapper.
The executor choice is deliberately NOT part of `Scenario` identity: scenario `==`, `hash`
and saved filenames are unchanged.

# Returns

`(; welfare, dadp, λ, iters, residuals, dso_ctx, exact_maxgap, mu_q, q_devices, reactive_consensus_mode, status, agr_dispatch, agr_utility, agr_import, agr_prices)` where
`status` is `:converged` on the normal path (ADDITIVE new field — every other field is
UNCHANGED from the earlier return value) or `:budget_exceeded` on the new early-exit path above
(see "Wall-clock budget"). `reactive_consensus_mode::ReactiveMode` is
the RESOLVED mode this call actually ran with — ALWAYS present on both the `:converged` and
`:budget_exceeded` paths, so a caller relying on the smart default (`reactive_consensus`
omitted) can recover which mode fired without re-deriving `_any_flexible_reactive` itself.
`λ == dadp`
is the `(n_load_nodes, T)` converged DADP matrix (row `i` ↔ the `i`-th load node in ascending bus
order, matching `extract_dlmp(centralized)[load_buses, :]`), `dso_ctx` is the converged DSO-OPT
[`ModelContext`](@ref) (its `.model` shape is iteration-count-independent), and
`exact_maxgap` the certified SOC cone residual. `mu_q`/`q_devices` are STABLE keys, ALWAYS
present in the returned `NamedTuple`: under `OFF`/`CERTIFIED`
both are `nothing` (mirrors this file's own `exact_maxgap` convention — always a key, `nothing`
until populated); under `LIVE`, `mu_q` is the `(n_load_nodes, T)` converged reactive-price matrix
(SAME ascending-bus-order convention as `λ_mat`, sign-corrected per the empirical finding above)
and `q_devices::Dict{Int,Vector{Float64}}` holds each `FourQuadBESS`'s converged length-`T` `q`
trajectory, keyed by bus. The key is `mu_q`, NEVER bare `μ`: the same signature carries the
`μ::Real = 10.0` adaptive-ρ residual-balancing band kwarg, and the naming audit
(`test_admm_reactive.jl`'s header) reserves `mu_q` as THE code handle for the extracted reactive
price. `agr_dispatch`/`agr_utility`/`agr_import`/`agr_prices` are ADDITIVE per-aggregator
keys (PAR-05, appended TRAILING on the converged path only): per-bus `Dict`s keyed over the
ascending `load_nodes` — the solved `pag` dispatch, the aggregator utility, the per-slot
frontier import profile, and the PUBLISHED per-slot prices (`agr_prices[j]` equals the bus-j
row of `dadp`); see `_agr_result_keys`.

# Throws

  - `ArgumentError` on empty `aggregators`, a `λ₀` shape mismatch, a non-positive `maxiter`
    (`maxiter < 1` cannot even attempt consensus), or more than one aggregator per load node
    when `actors = nothing` (the legacy 1:1 node↔aggregator coupling; pass `actors` to place
    several sites at one bus).
  - `ArgumentError` (via [`build_dso_opt`](@ref) — guards against silently dropping device-level reactive decisions;
    widened to flexible-load devices) when any aggregator carries a `q_inject`-bearing device
    (`FourQuadBESS`) OR an `is_flexible_load` member (Thermostatic/Deferrable/Interruptible,
    reactive draw) while `reactive_consensus` is EXPLICITLY forced to something other than `ReactiveMode.LIVE`:
    under `OFF`/`CERTIFIED` the DSO reactive closure is the inelastic `−Pdc·tanφ` draw alone, so
    the device's reactive decision would be silently dropped from the network model (and, under
    `CERTIFIED`, the certified `dual(:balance_q)` would be priced against a closure that no
    longer matches the centralized model's). This only fires on an EXPLICIT
    override — `reactive_consensus`'s own default already resolves to `ReactiveMode.LIVE` whenever such a
    member is present.
  - A loud `ConvergenceError` if `maxiter` is reached WITHOUT convergence AND WITHOUT the
    `time_limit_s` wall-clock budget having been exceeded first — the fail-loud cap that
    refuses to return a non-consensus iterate. When `time_limit_s` IS
    exceeded first, this throw is SKIPPED — the honest `status = :budget_exceeded` return
    (see "Wall-clock budget" above) replaces it; that path is not itself a genuine
    non-convergence, so it is not fail-loud.
  - `ArgumentError` when `parallel = true` and `Threads.nthreads() == 1` — the threaded executor
    requires restarting Julia with `julia -t N` (`N > 1`). There is NO silent serial fallback
    (project fail-loud policy).
  - `CertificateError` when a final-consolidation certificate (SOC exactness, battery, 4Q,
    no-slack) refuses the CONVERGED point; its `iterations` field carries the ADMM iteration
    count reached before the refusal.

# Actor objectives

`actors` (optional `Vector{Portfolio}` partitioning `aggregators`) applies each portfolio's
objective to its sites; a [`ProfitObjective`](@ref) adds a retail margin to the AGR-OPT `pag`
coefficient (a weighted objective inside the same price-taking equilibrium, not a strategic
aggregator). When some objective is
non-default the converged result gains a trailing `actor` key
`(; social_welfare, actor_objective_value, profit_by_actor, retail_wedge)`; `welfare` always
stays SOCIAL welfare. `actors = nothing` is identical to before.

Several actors/sites at ONE bus (ACTOR-03): when `actors` is given and any bus carries more
than one site, the solve routes automatically to the slot branch. Each site is one consensus pair
keyed by a slot id (the first site at a bus keeps id = bus, the k-th further one gets N + k) and
injects into its bus, so all slots at a bus share the nodal price. `dadp`/`λ`/`mu_q` stay
`(n_load_nodes, T)` per BUS (the primary slot's row); per-slot results (`agr_*`, `q_devices`)
are keyed by slot id. Additive keys appear on such a run only: `lambda_slots` (per-slot price),
`slot_lambda_gap` (`max_s |λ_s − λ_primary(bus(s))|`, the PRIMARY slot's multiplier) and `slot_lambda_agree` (`gap ≤ SLOT_LAMBDA_AGREE_TOL = 1e-12`, independent of `tol`), a REPORTED
certificate that is never thrown, and `slot_bus`/`slot_actor` (slot id to bus / portfolio index).
The adaptive-ρ normaliser counts slots (`p = n_slots·T`, the legacy value when 1:1). Iteration
counts may differ from the merged single-aggregator problem; no parity is claimed. With
`actors = nothing` a shared bus still throws the legacy guard.

`_force_slot_path` is a TEST SEAM (not API): it forces the slot-indexed build (ids, AGR-OPTs and
DSO-OPT coupling variables keyed by (actor, bus) slot) onto a population with at most one site
per bus, where slot id == bus id and the result is bitwise the legacy one.

# Status and exceptions

The returned `status` is `:converged` or `:budget_exceeded` (the caller-set
`time_limit_s` budget). Invalid inputs throw `ArgumentError`; solver failures throw
`SolveFailedError`; genuine non-convergence throws `ConvergenceError`. See the
[status & exception policy](@ref status-policy).
"""
function solve_admm(
    feeder::AbstractFeeder,
    pf::AbstractPowerFlow,
    aggregators::AbstractVector{<:Aggregator};
    T::Int = 24,
    λ₀,
    ρ::Real,
    maxiter::Int = 200,
    tol::Real = 1e-5,
    ε_abs::Real = 1e-4,
    ε_rel::Real = 1e-3,
    τ::Real = 2.0,
    μ::Real = 10.0,
    ρ_min::Real = 1e-2,
    ρ_max::Real = 1e4,
    allow_export::Bool = true,
    reactive_consensus = _default_reactive_consensus(aggregators),
    ρ_q::Real = ρ,
    time_limit_s::Union{Nothing, Real} = nothing,
    atol_exact::Union{Nothing, Real} = nothing,
    rtol_exact::Real = 1e-4,
    agr_optimizer = nothing,
    parallel::Bool = false,
    actors::Union{Nothing, AbstractVector{Portfolio}} = nothing,
    _force_slot_path::Bool = false,
)
    # ---- Boundary guards (fail here, not deep in the loop) -------------------------------------
    _check_admm_pair!(:solve_admm, feeder, pf)
    isempty(aggregators) && throw(ArgumentError("solve_admm needs at least one aggregator"))
    # Threaded executor opt-in is fail-loud: parallel=true on a 1-thread runtime is a caller
    # error, never a silent serial fallback (fail-loud policy).
    parallel &&
        Threads.nthreads() == 1 &&
        throw(
            ArgumentError(
                "solve_admm: parallel=true requires Threads.nthreads() > 1 — restart Julia with " *
                "julia -t N. No silent serial fallback (fail-loud policy).",
            ),
        )
    # A degenerate horizon (T = 0, with a length-0 λ₀ that would pass the shape guard below) makes
    # the coupling-entry count p = length(load_nodes)·T == 0, so ε_pri = ε_dual = 0 AND every
    # residual sum is 0 — `converged` then returns true on iteration 1 and the loop reports a
    # NONSENSICAL "converged" result for an empty problem. Reject it up front.
    T >= 1 || throw(ArgumentError("solve_admm needs T ≥ 1 (got T=$T)"))
    length(λ₀) == T || throw(ArgumentError("λ₀ has length $(length(λ₀)), expected T=$T"))
    # A non-positive iteration budget never enters the loop, so the residual trace stays empty and
    # the fail-loud cap below would itself throw an opaque BoundsError on `last(...)`. Reject
    # it here with a CLEAR message instead — maxiter ≥ 1 is the minimum to even attempt consensus.
    maxiter >= 1 ||
        throw(ArgumentError("solve_admm needs maxiter ≥ 1 (got maxiter=$maxiter)"))
    allow_export || throw(
        ArgumentError(
            "solve_admm requires allow_export=true (the free-sign priced frontier is the " *
            "SOC-exactness enabler; import-only is not supported)",
        ),
    )

    # Actors: validate the partition and every wedge BEFORE any model build. The
    # per-bus objective Dict is valid on the legacy 1:1 path (one aggregator per bus); a bus
    # carrying several sites (ACTOR-03) is routed to the slot branch, where objectives are
    # per SITE (`site_objectives`), never per bus.
    objectives = nothing
    actor_info = nothing
    shared_bus = false
    ex_all = nothing
    if actors !== nothing
        ex_all = _expand_actors(actors, aggregators)
        shared_bus = length(Set(a.bus for a in aggregators)) < length(aggregators)
        for obj in ex_all.site_objective
            obj isa ProfitObjective && _wedge_vec(obj, T)
        end
        if any(!is_default_objective, ex_all.site_objective)
            if !shared_bus
                objectives = Dict{Int, AbstractActorObjective}(
                    aggregators[k].bus => ex_all.site_objective[k] for
                    k in eachindex(aggregators)
                )
            end
            actor_info = ex_all
        end
    end

    # Slot branch: the (actor, bus) slot table replaces the load-node axis. Reached
    #  (a) AUTOMATICALLY when `actors` is given and any bus carries more than one site
    #      (ACTOR-03: several actors/sites at one bus share the nodal price), or
    #  (b) via the TEST SEAM `_force_slot_path` on a population with at most one site per bus
    #      (slot id == bus id, bitwise the legacy result).
    # `actors = nothing` with a shared bus still reaches the legacy guard and its message.
    slots = nothing
    site_objectives = nothing
    if shared_bus ||
       (_force_slot_path && length(Set(a.bus for a in aggregators)) == length(aggregators))
        site_actor =
            actors === nothing ? collect(eachindex(aggregators)) : ex_all.site_actor
        slots =
            build_slot_table([a.bus for a in aggregators], site_actor, length(feeder.buses))
        if actor_info !== nothing
            site_objectives = AbstractActorObjective[
                ex_all.site_objective[k] for k in eachindex(aggregators)
            ]
        end
    end
    site_slot = slots === nothing ? nothing : Dict(v => s for (s, v) in slots.site)

    ρf = Float64(ρ)
    ρ_qf = Float64(ρ_q)
    # Normalize ONCE — the SINGLE source of truth for OFF/CERTIFIED/LIVE threaded
    # symmetrically into build_dso_opt AND every build_agr_opt. The reactive coupling multiplier is
    # `μq` inside the state, NEVER bare `μ` (the adaptive-ρ band kwarg; test_admm_reactive grep audit).
    mode = normalize_reactive_mode(reactive_consensus)
    rmode = _react_mode(mode)

    # Resolve the aggregator solver-precision seam ONCE, before the build: `nothing`
    # (the default) selects the plain QP factory — identical to the pre-seam
    # behavior. A caller-supplied factory (a tighter Clarabel configuration) governs
    # every AGR solve of this call (build-once: mid-loop AND certify re-solves).
    agr_factory = agr_optimizer === nothing ? select_optimizer(QP()) : agr_optimizer

    # ---- BUILD ONCE + ITERATE (named phases; see admm_phases.jl) --------------
    st = _admm_build(
        feeder,
        pf,
        aggregators,
        T,
        λ₀,
        ρf,
        ρ_qf,
        mode,
        rmode;
        agr_optimizer = agr_factory,
        objectives = objectives,
        slots = slots,
        site_objectives = site_objectives,
    )
    # Threaded executor (parallel = true): snapshot the process-global BLAS thread count so it
    # can be restored on EVERY exit path in the `finally` below — the executor itself pins
    # `BLAS.set_num_threads(1)` at its entry (admm_phases.jl) and LBT state is process-global.
    # Serial path (parallel = false): no new statement runs beyond the flag checks.
    if parallel
        blas0 = BLAS.get_num_threads()
    end
    local result
    try
        _admm_iterate!(
            st,
            rmode,
            maxiter,
            ε_abs,
            ε_rel,
            τ,
            μ,
            ρ_min,
            ρ_max,
            time_limit_s,
            parallel,
        )

        dso = st.dso
        load_nodes = st.load_nodes
        residuals = st.residuals
        agr_by_bus = st.agr_by_bus
        λ, a, util = st.λ, st.a, st.util

        # ---- FAIL LOUD on the maxiter cap — never return a non-consensus point.
        # Fires ONLY on genuine non-convergence — NEITHER converged NOR an honest
        # wall-clock budget exit.
        if !st.converged_flag && !st.budget_exceeded_flag
            throw(
                ConvergenceError(
                    "solve_admm FAILED to converge: hit maxiter=$maxiter without BOTH the primal residual " *
                    "‖r‖ ≤ ε_pri AND the dual residual ‖s‖ ≤ ε_dual (last ‖r‖ = $(last(residuals.primal_trace)) " *
                    "vs ε_pri = $(last(residuals.eps_pri_trace)); last ‖s‖ = $(last(residuals.dual_trace)) vs " *
                    "ε_dual = $(last(residuals.eps_dual_trace)); ρ=$(st.ρf)). Retune the adaptive-ρ config " *
                    "(ε_abs/ε_rel/τ/μ/ρ_min/ρ_max) or raise maxiter — the last iterate is NOT a consensus " *
                    "optimum and is refused (thesis §2.6).";
                    iterations = maxiter,
                ),
            )
        elseif st.budget_exceeded_flag
            # ---- HONEST early exit on the wall-clock budget. SKIPS the final
            # consolidation pass below — it assumes a converged iterate and runs the battery/4Q/
            # exactness certificates, which are meaningless on a mid-loop, non-consensus point.
            # `welfare`/`dadp`/`λ`/`exact_maxgap`/`mu_q` are `nothing` BY DESIGN: a `:budget_exceeded`
            # result never carries a plausible-but-uncertified price — a caller cannot silently
            # mistake this mid-loop iterate for a certified DADP.
            result = (;
                welfare = nothing,
                dadp = nothing,
                λ = nothing,
                iters = residuals.iters,
                residuals = residuals,
                dso_ctx = dso.ctx,
                exact_maxgap = nothing,
                mu_q = nothing,
                q_devices = Dict{Int, Vector{Float64}}(),
                reactive_consensus_mode = mode,   # resolved mode recoverable even on early exit
                status = :budget_exceeded,
            )
        else
            # A certificate refused at the final consolidation (e.g. the SOC exactness
            # gate) comes AFTER the loop converged; attach that iteration count to the error so callers can
            # still report it. Same message and `kind` — the refusal itself is unchanged.
            result = try
                _admm_certify(
                    st,
                    rmode,
                    mode,
                    aggregators,
                    λ₀,
                    atol_exact,
                    rtol_exact,
                    parallel,
                )
            catch err
                (err isa CertificateError && err.iterations === nothing) || rethrow()
                throw(
                    CertificateError(
                        err.msg;
                        kind = err.kind,
                        iterations = residuals.iters,
                    ),
                )
            end
        end
    finally
        if parallel
            BLAS.set_num_threads(blas0)
        end
    end
    if actor_info !== nothing && result.status === :converged
        result = (;
            result...,
            actor = _actor_report(result, aggregators, actors, actor_info, T, site_slot),
        )
    end
    return result
end

# Actor-side report appended to a converged result. `welfare` is already SOCIAL
# (utilities minus λ₀ᵀp_import); the actor objective value and per-portfolio profit are
# separate fields, computed from each site's published dispatch (net INJECTION, load < 0).
function _actor_report(result, aggregators, actors, ex, T, site_slot = nothing)
    np = length(actors)
    profit_by_actor = zeros(np)
    retail_wedge = Vector{Any}(nothing, np)
    for k in eachindex(aggregators)
        obj = ex.site_objective[k]
        obj isa ProfitObjective || continue
        m = _wedge_vec(obj, T)
        pag = result.agr_dispatch[site_slot === nothing ? aggregators[k].bus : site_slot[k]]
        a = ex.site_actor[k]
        profit_by_actor[a] -= sum(m[t] * pag[t] for t in 1:T)
        retail_wedge[a] = m
    end
    return (;
        social_welfare = result.welfare,
        actor_objective_value = result.welfare - sum(profit_by_actor),
        profit_by_actor,
        retail_wedge,
    )
end

export solve_admm
