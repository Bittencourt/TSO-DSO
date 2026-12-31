# # Rung 10 — Meshed Networks + Live Reactive Price
#
# Every prior "Models" page in this manual — every rung from Rung 0's toy DC feeder through
# Rung 9's stochastic extensive form — solves a genuinely RADIAL feeder: `Feeder`/`assert_radial`
# admit only a tree (`nB == N-1`). This page fills the meshed slot with a
# genuine LOOP topology, solved by [`MeshedFlow`](@ref): the standard angle-relaxed SOC
# branch-flow relaxation of a meshed network (Farivar & Low 2013), built from the SAME
# shared `ConvexBranchFlow` body (KCL, true voltage drop, rotated cone, apparent-power cone)
# with the radial LinDistFlow exactness copy switched OFF — why that copy must go on a loop
# is derived just below. What
# genuinely IS new is validation: a meshed relaxation's SOCP is provably ALWAYS conic-feasible
# (Low, arXiv:1405.0814), so the existing per-branch cone gate (`assert_socp_exact!`) cannot,
# by itself, tell a genuine AC operating point apart from a loop-inconsistent one (a known
# pitfall of meshed relaxations) — that is exactly the gap [`certify_angle_recoverable!`](@ref) closes.
# Section 3 then combines this meshed loop with the 4Q-BESS device to read a LIVE
# reactive price directly off the meshed network's own centralized `:balance_q` dual,
# then runs the decomposed meshed ADMM (`solve_admm(feeder, MeshedFlow(), aggs;
# reactive_consensus = ReactiveMode.LIVE, ...)`) next to it and cross-validates the two live — closing the
# earlier advisory that no meshed ADMM existed.
#
# Every number shown below is RECOMPUTED live during this page's build, exactly like every
# prior rung page in this manual.

using TSODSO, JuMP

# ## Building the 4-bus diamond loop fixture
#
# **Why the exactness copy is omitted on a mesh — an honest correction.** An earlier version
# of `MeshedFlow` delegated to the full radial `ConvexBranchFlow` body, INCLUDING the
# LinDistFlow exactness copy `v̂` (thesis 3.43, with its bounds 3.45). On a tree that copy
# is harmless; on a loop it is not. Both `v` and `v̂` are fixed to the same value at the
# root and must each "return to themselves" around any closed cycle. Subtracting the `v`
# drop recursion (3.33) from the `v̂` recursion (3.43) cancels the `2(r_b P_b + x_b Q_b)`
# terms and leaves
#
# ```math
# \sum_{b \in \text{cycle}} \sigma_b \,(r_b^2 + x_b^2)\, l_b = 0,
# ```
#
# with `σ_b = ±1` the orientation of branch `b` relative to the traversal. AC physics does
# NOT imply this: Kirchhoff's voltage law around a loop is a statement about complex voltage
# drops (i.e. angles), not a balance of `|z|²·l` terms. On a consistently oriented cycle
# (every `σ_b = +1`, e.g. the triangle `(1,2),(2,3),(3,1)`) the identity forces `l_b = 0`,
# hence `P_b = Q_b = 0`, on every loop branch — the old model declared the triangle
# INFEASIBLE under any nonzero load — and on a diamond it imposed an artificial loss balance
# between the two parallel paths. `MeshedFlow` therefore builds the shared body with
# `exactness_copy = false`: no `v̂`, no `cpydrop`, and `ctx.pf_vars = (; v, P, Q, l)`. Loop
# consistency is certified only a posteriori, by the angle certificate of Section 2.
#
# The page's main fixture is a 4-bus **diamond** — root 1 branching to buses 2 and 3, both
# merging at bus 4 (cycle `1→2→4→3→1`). This is a design choice, not a necessity: two
# parallel paths with asymmetric loads carry a genuine circulating flow around the loop, a
# minimal but meaningful stress test for loop consistency. The literal triangle is solved
# live just below to show the corrected formulation handles it too.

const T_MESH = 1
const LAMBDA0_MESH = [4.0]

## Asymmetric pinned loads (never the degenerate symmetric case) — chosen so the
## diamond's chord flow stays strictly nonzero, exactly `MeshFixtures`'s own committed
## values.
const P2_LOAD = 0.30
const P3_LOAD = 0.05

## Per-branch `(r, x)` literals, ordered `(1,2), (1,3), (2,4), (3,4)` — bit-for-bit identical to
## `test/fixtures_mesh.jl`'s committed `MeshFixtures` module (reconstructed inline here,
## never `include()`d, mirroring every prior rung page's own self-contained construction).
## `:uniform` — R/X ratio 0.5 on all four branches. `:heterogeneous` — ratios
## 4.0 / ~0.167 / 1.0 / 2.0 (the ratios of the original spike), at 8x their original spike
## MAGNITUDE — measurement showed that ratio spread ALONE does not separate the certificate's
## two branches on this diamond's parallel-two-path topology; impedance MAGNITUDE is the
## genuine, cone-exactness-preserving lever (see Section 2 below).
const UNIFORM_RX = [(0.01, 0.02), (0.01, 0.02), (0.01, 0.02), (0.01, 0.02)]
const HETEROGENEOUS_RX = [(0.32, 0.08), (0.08, 0.48), (0.16, 0.16), (0.24, 0.12)]

function diamond_feeder(profile::Symbol)
    rx = profile == :uniform ? UNIFORM_RX : HETEROGENEOUS_RX
    buses = [
        Bus(1, 0.95, 1.05, true),   # root — fixed at 1.0 by ConvexBranchFlow.contribute! regardless
        Bus(2, 0.90, 1.10, false),
        Bus(3, 0.90, 1.10, false),
        Bus(4, 0.90, 1.10, false),  # the merge bus that closes the loop
    ]
    branches = [
        Branch(1, 2, rx[1]..., SMAX_NO_LIMIT),
        Branch(1, 3, rx[2]..., SMAX_NO_LIMIT),
        Branch(2, 4, rx[3]..., SMAX_NO_LIMIT),
        Branch(3, 4, rx[4]..., SMAX_NO_LIMIT),
    ]
    return MeshedFeeder(buses, branches, 1)
end

## Unity power-factor pin: both loads pin their OWN power
## factor to phi=1.0 (unity, zero reactive draw), overriding the aggregators' own phi=0.95,
## restoring this fixture's original zero-reactive-draw intent (isolating the angle
## certificate from reactive effects) -- see `test/fixtures_mesh.jl`'s `mesh_aggregators()`
## docstring for the identical pin. (An SOC inexactness once seen at phi=0.95 on `:uniform`
## was an artifact of the exactness copy and is gone with it.)
therm2 = Thermostatic(2, 0.0, 1.0, 20.0, 20.0, 20.0, P2_LOAD, P2_LOAD, 0.5, [20.0]; φ = 1.0)
therm3 = Thermostatic(3, 0.0, 1.0, 20.0, 20.0, 20.0, P3_LOAD, P3_LOAD, 0.5, [20.0]; φ = 1.0)

# The consistently oriented triangle — infeasible under the old copy-carrying formulation —
# now solves and is angle-certified, shown live so the claim is never a hand-typed
# assertion:

triangle_buses =
    [Bus(1, 0.95, 1.05, true), Bus(2, 0.90, 1.10, false), Bus(3, 0.90, 1.10, false)]
triangle_branches = [
    Branch(1, 2, 0.01, 0.02, SMAX_NO_LIMIT),
    Branch(2, 3, 0.01, 0.02, SMAX_NO_LIMIT),
    Branch(3, 1, 0.01, 0.02, SMAX_NO_LIMIT),
]
triangle_feeder = MeshedFeeder(triangle_buses, triangle_branches, 1)
ctx_tri, obj_tri, _ = try
    solve_welfare(
        triangle_feeder,
        MeshedFlow(),
        [Aggregator(2, 0.95, [therm2], [0.0]), Aggregator(3, 0.95, [therm3], [0.0])];
        T = T_MESH,
        λ₀ = LAMBDA0_MESH,
    )
catch e
    error(
        "Rung 10 doc regression: the 3-bus triangle no longer solves under MeshedFlow " *
        "(the loop identity may be back): $(sprint(showerror, e))",
    )
end
r_tri = certify_angle_recoverable!(ctx_tri; report = true)
l_tri = value.(ctx_tri.pf_vars.l[:, 1])

(
    status = termination_status(ctx_tri.model),
    objective = obj_tri,
    angle_status = r_tri.status,
    worst_residual = r_tri.worst_residual,
    l = l_tri,
)

#-

## Self-checking page: the prose below states these values as fact, so the docs build must
## FAIL, loudly, if the triangle stops solving, stops certifying, or loses its losses.
(
    termination_status(ctx_tri.model) == OPTIMAL &&
    r_tri.status == :angle_certified &&
    all(>(1e-4), l_tri) &&
    !haskey(ctx_tri.pf_vars, :v̂)
) || error(
    "Rung 10 doc regression: the triangle is not solved + angle-certified with nonzero " *
    "losses (status = $(termination_status(ctx_tri.model)), angle = $(r_tri.status), " *
    "l = $l_tri)",
);

# The triangle solves `OPTIMAL`, certifies `:angle_certified` (its `worst_residual` is many
# orders of magnitude below the certificate's default bound of about `0.02`), and carries a
# strictly positive loss `l_b` on EVERY branch — exactly what the old loop identity ruled
# out. The meshed stash carries no `v̂` field. The guard just executed turns any regression
# of these claims into a docs-build failure.

# ## 1. Solving via MeshedFlow
#
# Both impedance profiles solve `OPTIMAL` on the diamond. Both ALSO pass the EXISTING
# per-branch cone gate (`assert_socp_exact!`, stashed at `ctx.meta[:socp_maxgap]`) — the
# known pitfall made concrete: this gate alone cannot distinguish the two profiles, since it is
# tight for both alike.

aggregators_plain =
    [Aggregator(2, 0.95, [therm2], [0.0]), Aggregator(3, 0.95, [therm3], [0.0])]

ctx_u, obj_u, dadp_u = solve_welfare(
    diamond_feeder(:uniform),
    MeshedFlow(),
    aggregators_plain;
    T = T_MESH,
    λ₀ = LAMBDA0_MESH,
)

(termination_status(ctx_u.model), obj_u, ctx_u.meta[:socp_maxgap])

#-

ctx_h, obj_h, dadp_h = solve_welfare(
    diamond_feeder(:heterogeneous),
    MeshedFlow(),
    aggregators_plain;
    T = T_MESH,
    λ₀ = LAMBDA0_MESH,
)

(termination_status(ctx_h.model), obj_h, ctx_h.meta[:socp_maxgap])

# Both `socp_maxgap`s above are comfortably under `assert_socp_exact!`'s default
# `rtol_exact = 1e-4` gate — tight for BOTH profiles alike, matching the expectation
# that cone-tightness is uninformative on a mesh. Something else is needed to tell them apart.

# ## 2. The angle-recoverability certificate
#
# [`certify_angle_recoverable!`](@ref) is that "something else": a chord-aware, a-posteriori
# check of Farivar-Low's angle-recovery condition, operationalized directly on the diamond's
# ONE chord. Report-by-default (`report = true`, the DELIBERATE family divergence) — an
# unrecoverable verdict is a scientific finding here, never a defect to abort a run over.

r_u = certify_angle_recoverable!(ctx_u; report = true)

(r_u.status, r_u.recoverable, r_u.worst_residual)

#-

r_h = certify_angle_recoverable!(ctx_h; report = true)

(r_h.status, r_h.recoverable, r_h.worst_residual)

#-

## Self-checking page: the "Stated plainly" paragraph and the Finding section
## below state both verdicts as fact -- enforce them, never merely display them.
r_u.status == :angle_certified || error(
    "Rung 10 doc regression: the :uniform profile no longer certifies (status = $(r_u.status))",
)
r_h.status == :angle_unrecoverable || error(
    "Rung 10 doc regression: the :heterogeneous profile is no longer unrecoverable (status = $(r_h.status))",
);

# Stated plainly: `:uniform` is a genuine AC-RECOVERABLE operating point — its full
# voltage-phasor field (`r_u.angles`) is returned and certified consistent with the diamond's
# one chord. `:heterogeneous` is NOT — `r_h.angles === nothing`, and `objective_value(ctx_h.model)`
# (`obj_h` above) remains a valid UPPER BOUND on the true AC welfare optimum only, never a
# certified AC point: `solve_welfare` MAXIMIZES welfare, and the relaxation's feasible set
# contains every genuine AC operating point, so its maximum can only be ≥ the true AC maximum
# (`W_SOCP ≥ W_AC` — the welfare-maximization mirror of Low's minimization statement,
# arXiv:1405.0814, where a relaxation's optimum lower-bounds the true minimum cost). The
# `@warn` printed above (not an `error`) is exactly this report-don't-throw contract in
# action.

# ## 3. Live reactive price on the meshed loop
#
# Rebuild the bus-2 aggregator with a [`FourQuadBESS`](@ref) ADDED alongside its existing
# `Thermostatic` (the project's standard battery price triple, bit-for-bit identical to
# `test/fixtures_four_quad_bess.jl`'s own committed values), then re-solve the `:uniform` profile via
# `MeshedFlow`:

bess = FourQuadBESS(2, 0.95, 1.0, 0.05, 0.05, 0.08, 0.0, 0.2, 0.1, 3.8, 6.2, 8.9)
agg2_with_bess = Aggregator(2, 0.95, [therm2, bess], [0.0])
aggregators_bess = [agg2_with_bess, Aggregator(3, 0.95, [therm3], [0.0])]

ctx_bess, obj_bess, dadp_bess = solve_welfare(
    diamond_feeder(:uniform),
    MeshedFlow(),
    aggregators_bess;
    T = T_MESH,
    λ₀ = LAMBDA0_MESH,
)

(termination_status(ctx_bess.model), dadp_bess)

# The angle-recoverability certificate still certifies with the 4Q-BESS present (its presence
# only adds device-level variables/constraints, never network-level ones):

bess_status = certify_angle_recoverable!(ctx_bess; report = true).status

#-

## Self-checking page: enforced, not just displayed.
bess_status == :angle_certified || error(
    "Rung 10 doc regression: the :uniform + 4Q-BESS solve no longer certifies (status = $bess_status)",
);

# The reactive DADP at bus 2 is read directly off the meshed network's own `:balance_q`
# constraint dual — the genuine convex dual of the SOLVED meshed SOCP:

q_dadp_bus2 = dual.(ctx_bess.constraints[:balance_q][2, :])

# This is the CENTRALIZED reference for the LIVE radial μ-ascent. The decomposed
# counterpart now exists on the mesh too: `solve_admm(feeder, MeshedFlow(), aggs;
# reactive_consensus = ReactiveMode.LIVE, ...)` iterates the reactive dual `μ_j[t]` to consensus, and it is
# cross-validated against the centralized `dual.(ctx_bess.constraints[:balance_q][2, :])` just
# computed, closing the earlier advisory that no meshed ADMM existed:

r_admm = solve_admm(
    diamond_feeder(:uniform),
    MeshedFlow(),
    aggregators_bess;
    T = T_MESH,
    λ₀ = LAMBDA0_MESH,
    ρ = 10.0,
    ε_abs = 1e-6,
    ε_rel = 1e-5,
    reactive_consensus = ReactiveMode.LIVE,
    maxiter = 500,
)

p_central = [dual(ctx_bess.constraints[:balance_p][j, 1]) for j in (2, 3)]
q_central = [dual(ctx_bess.constraints[:balance_q][j, 1]) for j in (2, 3)]
gap_p = maximum(abs.(vec(r_admm.λ) .- p_central))
gap_q = maximum(abs.(vec(r_admm.mu_q) .- q_central))
gap_w = abs(r_admm.welfare - obj_bess) / max(abs(obj_bess), 1.0)

(
    status = r_admm.status,
    iters = r_admm.iters,
    gap_p = gap_p,
    gap_q = gap_q,
    rel_gap_welfare = gap_w,
)

#-

## Self-checking page: the claim "meshed live ADMM reproduces the centralized duals and
## welfare" is enforced with the tolerances (5e-4 price, rtol 1e-4 welfare).
(r_admm.status == :converged && gap_p < 5e-4 && gap_q < 5e-4 && gap_w < 1e-4) || error(
    "Rung 10 doc regression: meshed live ADMM no longer matches the centralized solve " *
    "(status = $(r_admm.status), gap_p = $gap_p, gap_q = $gap_q, rel gap_w = $gap_w)",
);

# **Honest caveat.** On THIS page's diamond (uniform impedance, unity-power-factor loads) the
# centralized reactive price is near-degenerate (`q_central` above is essentially zero), so
# the agreement printed above certifies the quantities shown, not a well-conditioned
# reactive price. The non-degenerate check (heterogeneous profile, `φ = 0.95`, centralized
# reactive prices `≈0.26 / 0.14`) lives in `test/test_admm_meshed.jl`, run for
# `ρ₀ ∈ {1, 10, 100}`. See the [status & exception policy](@ref status-policy) for the
# status vocabulary of `solve_admm`.

# ## Finding
#
# **The structural gap is real, not a tuned knife-edge:** Section 2's live residuals
# separate the two profiles by orders of magnitude (`r_u.worst_residual` is of order `1e-6`,
# `r_h.worst_residual` of order `1e-1`; measured values are printed above), while both pass
# the per-branch cone gate. The `:heterogeneous` profile scales `HETEROGENEOUS_RX`'s
# impedance MAGNITUDE 8x while holding its R/X RATIOS fixed — impedance magnitude, not ratio
# spread, is the main lever on this parallel-two-path topology (`test/fixtures_mesh.jl`'s
# header comment documents the sweep). Under the earlier copy-carrying formulation the
# `:uniform` residual was about `6.3e-3` and the separation only about one order of
# magnitude; most of that residual was an artifact of the spurious loop identity, and with
# the copy removed the certificate discriminates the two profiles on physical grounds. With
# the 4Q-BESS additionally present (Section 3) the certificate still certifies — the gap is
# a property of the network's impedance structure, not of one device configuration. Every
# `worst_residual` on this page is measured FRESH on its own live solve, never copied from
# an earlier run's notes.
#
# **The anti-feature is honored:** no IEEE-1547 Volt-VAR droop controller is built
# anywhere on this page, or anywhere in this codebase. The reactive dispatch the SOCP itself
# chose (`bess`'s `q[t]`, buried inside `ctx_bess`) is read and reported here POST-HOC only —
# never a control law imposed on the network. The reactive DADP measured above
# (`q_dadp_bus2`) is genuinely small relative to the active DADP (`dadp_bess`, close to
# `LAMBDA0_MESH`) — an honest finding, reported plainly rather than dressed up: on this small,
# lightly-loaded, primarily-resistive fixture, reactive power carries very little marginal
# value at the SOCP optimum, and the centralized `:balance_q` dual reflects that directly,
# right down to the solver's own numerical floor.
#
# **Scope note:** the earlier advisory (no meshed ADMM) is closed above. A meshed-IEEE-13-with-tie-switch quarantined variant
# was NOT built — it remains deferred. The small diamond fixture with its two impedance
# profiles (plus the triangle cross-check above), demonstrated live on this page, is the
# committed meshed evidence, sufficient for the criterion "at least one
# committed meshed fixture."
