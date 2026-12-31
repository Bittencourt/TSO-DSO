# src/powerflow/MeshedFlow.jl
#
# SEAM: meshed SOCP branch-flow formulation.
#
# `MeshedFlow <: AbstractPowerFlow` -- the standard ANGLE-RELAXED SOC branch-flow relaxation
# of a meshed network (Farivar & Low 2013, arXiv:1204.4865). It reuses the shared SOCP body
# of `ConvexBranchFlow` (`_contribute_convex!`) with `exactness_copy = false`: rotated cone
# (thesis 3.39), true voltage drop (3.33), per-bus KCL (3.31/3.32), squared-voltage bounds
# on `v`, and the apparent-power cones (3.36) -- but NO LinDistFlow exactness copy (no `v̂`,
# no `v̂` bounds 3.45, no `cpydrop` 3.43). That body is graph-generic: every loop iterates
# `1:nB` and accumulates via `br.to == j` / `br.from == j` predicates, with no tree-order or
# parent/child assumption, so a `MeshedFeeder` (nB > N-1, gated by `assert_connected`
# instead of `assert_radial`) is handled without any mesh-specific constraint code.
#
# WHY the exactness copy is omitted: the copy is a radial device. On a loop BOTH `v` and
# `v̂` must close, and subtracting the two drop recursions (3.33 vs 3.43) around any cycle
# cancels the `2(rP+xQ)` terms and leaves `Σ_b σ_b (r_b²+x_b²) l_b = 0` (σ_b = ±1, the
# branch orientation relative to the traversal). AC physics does NOT imply this: KVL around
# a loop is a statement about complex voltage drops (i.e. angles), not a balance of
# `|z|²·l` terms. An earlier version delegated the full radial body, copy included; that
# spurious identity forced `l = 0` (hence `P = Q = 0`) on any consistently oriented cycle
# -- the literal 3-bus triangle was INFEASIBLE -- and imposed an artificial loss balance
# between the two paths of the diamond fixture. Without the copy both topologies solve.
#
# WHY there is no new model-time loop constraint here (the resolution): a genuine
# loop-closure
# condition ("the implied voltage-angle differences sum to zero mod 2π around every
# independent cycle" -- Farivar-Low's angle recovery condition, arXiv:1204.4865) is a
# NONCONVEX trigonometric identity in angles this branch-flow model has ALREADY eliminated
# (the "angle relaxation" step, thesis eq. 3.33's `v = |V|²` magnitude-only variable set).
# Writing it as a JuMP constraint would require reintroducing angle variables and a
# nonconvex sine/cosine relation, defeating the entire point of the branch-flow relaxation.
# The literature's own mechanism defers loop-consistency to a
# POST-SOLVE a-posteriori angle-recoverability certificate
# (`certify_angle_recoverable!`) -- never a hard convex constraint at model-build time.
# `ConvexBranchFlow.contribute!`'s existing per-branch cone-tightness gate
# (`assert_socp_exact!`) is necessary but NOT sufficient on a mesh:
# it cannot distinguish a genuine AC operating point from a loop-inconsistent one, both of
# which can pass the per-branch cone identically. That certificate is the ONLY thing
# that catches this -- it is a SEPARATE, later deliverable, not something `MeshedFlow`
# itself must build.

using JuMP

"""
    MeshedFlow <: AbstractPowerFlow

The meshed SOCP branch-flow formulation: a peer [`AbstractPowerFlow`](@ref)
subtype, drop-in interchangeable with [`ConvexBranchFlow`](@ref)/[`RestrictedBranchFlow`](@ref)
by dispatch alone (swapping it as the `pf` argument to [`solve_welfare`](@ref) touches
neither device nor assembly code -- there is no `if formulation ==` branching anywhere).

**Mechanism:** [`contribute!`](@ref) calls the shared SOCP body of
[`ConvexBranchFlow`](@ref) with `exactness_copy = false`, i.e. the standard angle-relaxed
SOC branch-flow relaxation of a meshed network (Farivar & Low 2013): rotated cone (3.39),
true voltage drop (3.33), per-bus KCL (3.31/3.32), squared-voltage bounds on `v`, and the
apparent-power cone (3.36). The KCL loop is a full signed-incidence Kirchhoff sum over
EVERY branch, correct for any graph (tree or not) -- no BFS, no parent/child recursion.

**Why the LinDistFlow exactness copy (`v̂`, 3.43/3.45) is omitted:** on a loop both `v` and
`v̂` must close, and subtracting the two drop recursions around any cycle forces
`Σ_b σ_b (r_b²+x_b²) l_b = 0` (σ_b = ±1, branch orientation around the cycle). AC physics
does not imply this -- KVL around a loop constrains complex voltage drops (angles), not a
balance of `|z|²·l` terms. Keeping the copy (as an earlier version did) forced `l = 0`,
hence `P = Q = 0`, on any consistently oriented cycle (the literal 3-bus triangle was
infeasible) and imposed an artificial loss balance on the parallel paths of a diamond.
Consequently no `:cpydrop` constraint is registered on a meshed context, and the radial-only
`decompose_dlmp` refuses one with an `ArgumentError`.

**Why "explicit cycle/loop consistency" (a hard design constraint) is NOT a
constraint added here:** a genuine loop-closure condition is a nonconvex trigonometric
identity in voltage ANGLES -- and this branch-flow model has already eliminated angles as
decision variables (the angle-relaxation step every Baran-Wu/DistFlow SOCP formulation
performs, magnitude-only `v = |V|²`). There is no way to write that identity as a JuMP
constraint on this model's own variables without reintroducing angles and a nonconvex
sine/cosine relation. Loop-consistency is instead realized as the NEW a-posteriori
angle-recoverability certificate -- a genuinely separate, post-solve
deliverable this formulation's `contribute!` never needs to build.

Stashes `ctx.meta[:formulation] = :MeshedFlow` (the provenance read by the
angle-recoverability certificate) and routes to `problem_class(::MeshedFlow) = SOCP()` -- the SAME
tight-gap Clarabel factory `ConvexBranchFlow`/`RestrictedBranchFlow` already use.
"""
struct MeshedFlow <: AbstractPowerFlow end

"""
    contribute!(pf::MeshedFlow, ctx::ModelContext, feeder; T::Int=1)

Write the angle-relaxed SOC branch-flow terms of a meshed network through the shared SOCP
body of [`contribute!(::ConvexBranchFlow, …)`](@ref), called with `exactness_copy = false`:
KCL, true voltage drop, rotated cone, `v` bounds and apparent-power cone, with no
LinDistFlow exactness copy (see [`MeshedFlow`](@ref)'s docstring for why the copy is wrong
on a loop). Stashes `ctx.pf_vars = (; v, P, Q, l)` (no `v̂`) and the provenance marker
`ctx.meta[:formulation] = :MeshedFlow`; no `:cpydrop` constraint is registered. Loop
consistency is certified only a posteriori by [`certify_angle_recoverable!`](@ref). Returns
`ctx`.
"""
function contribute!(pf::MeshedFlow, ctx::ModelContext, feeder::AbstractFeeder; T::Int = 1)
    # No exactness copy on a mesh: the radial copy imposes a non-physical loop identity
    # (see `_contribute_convex!`).
    _contribute_convex!(ConvexBranchFlow(), ctx, feeder; T = T, exactness_copy = false)
    ctx.meta[:formulation] = :MeshedFlow   # provenance for the angle-recoverability certificate
    ctx.pf = pf
    return ctx
end

# Route the meshed formulation to the SAME tight-gap Clarabel factory ConvexBranchFlow/
# RestrictedBranchFlow already use (a MORE-SPECIFIC method on the `problem_class` trait;
# multiple dispatch, no solver change, no `if formulation ==` branching ).
problem_class(::MeshedFlow) = SOCP()

export MeshedFlow

has_branch_current(::MeshedFlow) = true  # carries the branch-current variable l
