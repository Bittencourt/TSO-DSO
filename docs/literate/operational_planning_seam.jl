# # The Operational ↔ Planning Seam
#
# The two layers of this framework — the v1 operational transactive-energy core (rungs
# 0–5) and the v2 Stackelberg–Nash planning game (rungs 6–7) — communicate through
# **exactly one variable going down and exactly one dual coming back up**. Everything
# else is insulated: the planning layer never reaches inside the power-flow model, and
# the operational layer never learns that an investment game exists.
#
# This page is the executable specification of that interface. It solves the real
# [`build_planning_oracle`](@ref TSODSO.build_planning_oracle) /
# [`solve_planning_oracle!`](@ref TSODSO.solve_planning_oracle!) /
# [`build_follower`](@ref TSODSO.build_follower) /
# [`build_master`](@ref TSODSO.build_master) entry points live during the
# Documenter build, so every number below is a genuine solve — and it *verifies* the
# seam's documented invariants (the pin dual's monotonicity, its identity with the
# value function's gradient, the supporting-hyperplane property of the resulting cut)
# rather than asserting them in prose.
#
# [Rung 6 — Stackelberg-Benders (Planning)](@ref) shows the loop that *consumes* this seam;
# this page opens up the seam itself.
#
# ## The interface is two lines of JuMP
#
# Inside `src/planning/subproblem.jl`, the whole contract is two lines:
#
# ```julia
# @variable(model, z[t = 1:T] in Parameter(0.0))          # planning's ask
# @constraint(model, pin[t = 1:T], p_import[t] == z[t])   # pinned to the frontier
# ```
#
# | Direction | Object | Meaning |
# |:----------|:-------|:--------|
# | **down** | `z[1:T]`, a JuMP `Parameter` | the hourly TSO↔DSO frontier import profile the planning layer wants delivered |
# | **up** | `π = dual.(pin)` | the marginal welfare value of relaxing that pin — the interconnection price, and literally the Benders optimality-cut gradient |
#
# `z` is pinned onto `p_import`, the *free-sign* root-bus exchange the operational model
# already carries (`src/planning/subproblem.jl`). Two consequences follow immediately, and
# both are load-bearing later on this page:
#
#  1. Because `z` is a `Parameter`, a Benders trial is `set_parameter_value.(o.z, z_trial)`
#     followed by a re-solve — the model is built **once**, never rebuilt inside a loop.
#  2. Because the pin is an *equality* on the frontier, it **removes the priced-export
#     degree of freedom** that `solve_welfare` identifies as the SOC-exactness enabler.
#     That is why `TSODSO.solve_planning_oracle!` runs the exactness gate *before* reading
#     any dual, and why the Benders loop consults the follower for deliverability before it
#     ever hands a trial `z` to the oracle.
#
# ## What the oracle reuses, and what it adds
#
# [`build_planning_oracle`](@ref TSODSO.build_planning_oracle) does **not** call
# [`solve_welfare`](@ref). It re-runs the *same builders* into a fresh JuMP model —
# `contribute!(pf, ctx, feeder)` for the power flow, `contribute!(agg, ctx)` per
# aggregator, the `balance_p` nodal balance, and the identical thesis-3.38 objective
# (`src/planning/subproblem.jl`):
#
# ```julia
# @objective(model, Max, ctx.objective - sum(λ₀[t] * p_import[t] for t in 1:T))
# ```
#
# Same physics, same devices, same welfare — plus the pin. The operational layer's
# source stays untouched by the planning layer.
#
# ## A minimal instance
#
# A two-bus, near-lossless feeder with one `Deferrable` load and a single-hour horizon.
# `T = 1` makes `z` a scalar, so the value function and its dual are ordinary 1-D curves
# we can sweep and plot. This is the same public-API fixture the Rung 6 page uses, so the
# two pages are directly comparable.

using TSODSO
using TSODSO: Bus, Branch, Feeder

buses = [Bus(1, 0.95, 1.05, true), Bus(2, 0.95, 1.05, false)]
branches = [Branch(1, 2, 1e-3, 1e-3, SMAX_NO_LIMIT)]
feeder = Feeder(buses, branches, 1)

T = 1
dev = Deferrable(2, 1, 1, 6.0, 10.0, 1.0)
agg = Aggregator(2, 0.9, [dev], fill(0.0, T))
λ₀ = [4.0]

# Build the oracle ONCE. Every trial below only mutates the `z` Parameter.

oracle = TSODSO.build_planning_oracle(feeder, LinDistFlow(), [agg]; λ₀ = λ₀, T = T)

# ## Sweeping the seam: the value function `W(z)` and the pin dual `π(z)`
#
# Each call re-solves the build-once oracle at one trial `z` and returns
# `(; cost, π, π_s, dadp, ctx)`. We sweep a grid and collect the welfare optimum
# `W(z) = cost`, the pin dual `π`, and — for the comparison in the next section — the
# distribution price `dadp` at the aggregator's own bus.
#
# The sweep starts at `z = 0.25`, deliberately *inside* the oracle's feasible domain;
# the boundary point `z = 0` gets its own section below, because it behaves differently
# and that difference is worth understanding rather than hiding.

zs = collect(0.25:0.25:4.0)
Ws = Float64[]
πs = Float64[]
dadps = Float64[]

for z in zs
    r = TSODSO.solve_planning_oracle!(oracle, [z])
    push!(Ws, r.cost)
    push!(πs, r.π[1])
    push!(dadps, r.dadp[1])
end

# On this instance the value function is exactly quadratic and the dual exactly affine —
# `W(z) = −16 − ½(z−2)²` and `π(z) = z − 2` — which makes every invariant below checkable
# to solver precision rather than merely "plausible":

[(z, W, π) for (z, W, π) in zip(zs, Ws, πs)]

# ### Invariant 1 — `π` is monotonically non-decreasing in `z`
#
# This is the sign convention [`solve_planning_oracle!`](@ref TSODSO.solve_planning_oracle!)
# documents: it was pinned by a hand-derived toy-case monotonicity argument, **not** assumed
# from a docstring formula. Welfare is concave in the frontier ask, so its negation is
# convex and its subgradient must increase. If this test ever fails, the seam's sign
# convention has silently inverted and every Benders cut built from it is wrong:

issorted(πs)

# ### Invariant 2 — `π` is the gradient of the *negated* value function
#
# This is the identity that makes `π` a legitimate Benders cut gradient. The master is a
# MIN-sense cost-to-go problem, so it consumes `−W`; the cut gradient must therefore be
# `−dW/dz`. We check it against a central finite difference of the swept `W`, which needs
# no knowledge of the analytic form:

fd = [-(Ws[i + 1] - Ws[i]) / (zs[i + 1] - zs[i]) for i in 1:(length(zs) - 1)]
π_mid = [(πs[i] + πs[i + 1]) / 2 for i in 1:(length(zs) - 1)]
maximum(abs.(fd .- π_mid))

# Agreement to solver precision. This is why `src/planning/benders.jl` passes
# `grad_k = oracle_res.π` **unnegated** while negating only the level:
# `cost_k = -oracle_res.cost`. The dual already carries the Max sense; negating it too
# would flip the cut and break the loop.
#
# ### Invariant 3 — `π` crosses zero at the unconstrained frontier optimum
#
# Where `π = 0`, the pin costs nothing: the planning layer's ask coincides with what the
# operational layer would have imported on its own. Below it the DSO is being asked to
# import less than it wants (`π < 0`); above it, more (`π > 0`). That zero-crossing is
# the economic meaning of the seam.
#
# We locate it by bracketing and linear interpolation rather than by taking the first grid
# point with `π ≥ 0` — on a 0.25-wide grid the dual at `z = 2.0` sits a few 1e-10 *below*
# zero, so a naive `findfirst` would report the neighbouring node `2.25` and overstate the
# crossing by a full grid step. Interpolating recovers the true crossing (`z* = 2.0` on
# this instance, where `π(z) = z − 2`) independently of grid resolution:

i_hi = findfirst(>=(0.0), πs)
z_star = zs[i_hi - 1] - πs[i_hi - 1] * (zs[i_hi] - zs[i_hi - 1]) / (πs[i_hi] - πs[i_hi - 1])

# ## `π` is not the DADP
#
# Both come back from the same solve and they are deliberately distinct quantities.
# `π` is the dual of the *pin* at the frontier; `dadp` is the dual of `balance_p` at the
# aggregator's bus — the distribution price the v1 operational layer already reports.
# They move in opposite directions here, and confusing them would silently corrupt either
# the planning cuts or the reported prices:

[(z, π, dadp) for (z, π, dadp) in zip(zs, πs, dadps)]

# There is a third quantity, `π_s = Σ_t Δt·π[t]`, the duration-weighted reconciliation.
# It is **reporting-only**: it exists for interpretation and is never fed back into any
# optimization. On this `T = 1` instance it coincides with `π[1]`, which is exactly why
# a multi-hour instance is the honest place to reason about it:

r_mid = TSODSO.solve_planning_oracle!(oracle, [2.5])
(r_mid.π, r_mid.π_s)

# ## The boundary at `z = 0`: a degenerate dual, made safe by the master's box
#
# `z = 0` is not an interior point of the oracle's feasible domain — it is its left edge.
# With a non-exporting `Deferrable` load and positive losses, a *negative* frontier import
# is physically undeliverable, and the oracle says so by refusing to solve:

z_infeasible_throws = try
    TSODSO.solve_planning_oracle!(oracle, [-0.1])
    false
catch e
    e isa TSODSOError || rethrow()
    true
end

# At `z = 0` exactly, the primal stays on the smooth quadratic — `W(0) = −18`, precisely
# `−16 − ½(0−2)²` — but the dual is degenerate, because the pin binds simultaneously with
# the device's own lower bound. The interior gradient there would be `−2`; the returned
# `π` is far larger in magnitude:

r0 = TSODSO.solve_planning_oracle!(oracle, [0.0])
r_eps = TSODSO.solve_planning_oracle!(oracle, [0.01])
(W_at_0 = r0.cost, π_at_0 = r0.π[1], π_just_inside = r_eps.π[1])

# This is a boundary subgradient, not a defect: on the feasible domain `z ≥ 0` it still
# yields a *valid* (merely very loose) underestimator, and the Benders master
# structurally cannot propose `z < 0` — `src/planning/master.jl` declares
# `box_lo[t]: z[t] >= 0`. The box is what makes the boundary dual harmless. Worth knowing
# before reading a surprising `π` at a corner and concluding the seam is broken.
#
# ## From `π` to a Benders cut
#
# The master carries two epigraph variables, `α_op` (operational cost-to-go) and `α_x`
# (transmission-reinforcement cost-to-go). An optimality cut is appended by
# [`add_optimality_cut!`](@ref TSODSO.add_optimality_cut!) as:
#
# ```julia
# α ≥ cost_k + Σ_t grad_k[t] * (z[t] - z_k[t])
# ```
#
# With `cost_k = -W(z_k)` and `grad_k = π(z_k)`, that is the supporting hyperplane of the
# convex `-W` at `z_k`. Let us build the cut at one trial point and verify — against the
# whole swept curve — that it never overestimates, which is precisely the property that
# makes Benders' lower bound valid:

k = findfirst(==(1.0), zs)
z_k, cost_k, grad_k = zs[k], -Ws[k], πs[k]
cut(z) = cost_k + grad_k * (z - z_k)
maximum(cut.(zs) .- (-Ws))

# A non-positive maximum: the cut lies weakly below `-W` at every sampled point and is
# tight at `z_k` itself. That is a genuine supporting hyperplane, produced entirely from
# one pin dual.
#
# ## The other half of the seam: the follower's own coupling row
#
# The same trial `z` also goes to the transmission-reinforcement follower, which owns an
# independent coupling constraint `coupling[t]: x_op[t] == z[t]`
# (`src/planning/follower.jl`). Its deliverable capacity is `corridor_cap * x_inv`, so
# with `corridor_cap = 2` and `x_inv_max = 2` this corridor can deliver at most `4.0`:

follower = TSODSO.build_follower(;
    corridor_cap = 2.0,
    x_inv_max = 2.0,
    c_inv = 1.0,
    c_op = [0.5],
    T = T,
)
r_feas = TSODSO.solve_follower!(follower, [3.0])
(feasible = r_feas.feasible, cost = r_feas.cost, π_s = r_feas.π_s)

# On the feasible branch the follower returns its own coupling dual, which enters the
# master as the `:x` epigraph's cut gradient — used **as-is**, with no sign
# transformation, unlike the oracle's level term.
#
# ### The infeasible branch returns a genuine Farkas certificate
#
# Ask for more than the corridor can deliver and the follower does not get retried into
# submission — the infeasibility is *observed*, and HiGHS' dual ray is returned. This is
# why `src/planning/benders.jl` calls [`solve_follower!`](@ref TSODSO.solve_follower!)
# **directly** rather than through [`solve_with_retry!`](@ref TSODSO.solve_with_retry!):
# a retry ladder would discard the certificate the feasibility cut requires.

r_infeas = TSODSO.solve_follower!(follower, [5.0])
(feasible = r_infeas.feasible, v = r_infeas.v, u = r_infeas.u)

# The feasibility cut `v_k + Σ_t u_k[t]·(z[t] − z_k[t]) ≤ 0`
# ([`add_feasibility_cut!`](@ref TSODSO.add_feasibility_cut!)) built from that
# certificate is `0.5 + 0.5·(z − 5) ≤ 0`, i.e. exactly `z ≤ 4` — the true corridor
# limit, recovered from the dual ray rather than hardcoded anywhere:

z_max_implied = 5.0 - r_infeas.v / r_infeas.u[1]

# ## Assembling one full round trip
#
# Master proposes, both subproblems answer, cuts accumulate, the lower bound rises. The
# zero-cut master sits at its epigraph floors (`α_op_lb + α_x_lb = -5.0`, a finite bound
# declared at build time so the very first solve is `OPTIMAL`, never `DUAL_INFEASIBLE`):

master = TSODSO.build_master(; T = T, c_y = 0.3, y_max = 8.0, α_op_lb = -5.0, α_x_lb = 0.0)
lb0 = TSODSO.solve_master!(master)
(y = lb0.y, z = lb0.z, LB = lb0.LB)

# Now feed it one cut pair from the trial `z_k = 1.0`, with the exact sign convention
# `src/planning/benders.jl` uses — negated level for the oracle, verbatim for the follower:

z_trial = [1.0]
orc = TSODSO.solve_planning_oracle!(oracle, z_trial)
fol = TSODSO.solve_follower!(follower, z_trial)

TSODSO.add_optimality_cut!(master, :op, -orc.cost, orc.π, z_trial)
TSODSO.add_optimality_cut!(master, :x, fol.cost, fol.π_s, z_trial)

lb1 = TSODSO.solve_master!(master)
(LB_before = lb0.LB, LB_after = lb1.LB, n_cuts = length(master.cuts))

# The lower bound has risen from its floor to a genuinely informed relaxation value. That
# is one Benders iteration, and [`solve_stackelberg!`](@ref) is this round trip in a loop
# until `(UB − LB)/max(1, |UB|) ≤ tol`.
#
# ## A picture of the seam
#
# The negated value function `-W(z)` (what the master must underestimate), the pin dual
# `π(z)` with its zero-crossing, and the supporting hyperplane built at `z_k = 1.0`.

using CairoMakie

fig = Figure(size = (900, 380))

ax_W = Axis(
    fig[1, 1];
    xlabel = "coupling flow z",
    ylabel = "−W(z)  (master's cost-to-go)",
    title = "Value function and the cut built from one pin dual",
)
lines!(ax_W, zs, -Ws; label = "−W(z) (oracle)", color = :dodgerblue, linewidth = 2)
lines!(ax_W, zs, cut.(zs); label = "cut at z_k = 1.0", color = :crimson, linestyle = :dash)
scatter!(ax_W, [z_k], [-Ws[k]]; color = :crimson, markersize = 12)
axislegend(ax_W; position = :rt)

ax_π = Axis(
    fig[1, 2];
    xlabel = "coupling flow z",
    ylabel = "π(z) = dual(pin)",
    title = "Pin dual: monotone, crossing zero at the free optimum",
)
lines!(ax_π, zs, πs; color = :purple, linewidth = 2)
hlines!(ax_π, [0.0]; color = :black, linestyle = :dash)
vlines!(ax_π, [z_star]; color = :seagreen, linestyle = :dot, label = "z* (π = 0)")
axislegend(ax_π; position = :rb)

fig

# ## What deliberately does *not* cross the seam
#
# Four boundaries are worth stating explicitly, because each is a place a reader could
# reasonably assume more coupling than exists:
#
#  1. **ADMM is not in the planning loop.** The planning layer always queries the
#     *centralized* monolithic operational solve. [`solve_admm`](@ref) (`AGR-OPT`/
#     `DSO-OPT`, rung 5) is a cross-validation path for the operational layer alone. A
#     Benders loop over an ADMM-solved oracle is not implemented — the two decompositions
#     do not currently compose.
#  2. **`operational_oracle` is a different, earlier seam and refuses to fake this one.**
#     `src/models/oracle.jl`'s [`operational_oracle`](@ref) is the early extension stub.
#     Pass it a non-`nothing` `z` and it throws, rather than return an *unpinned* frontier
#     dual that would look like a coupling price but price the wrong thing. Production
#     planning uses [`build_planning_oracle`](@ref TSODSO.build_planning_oracle).
#  3. **`π_s` never re-enters the optimization.** It is a reporting-only reconciliation,
#     as demonstrated above.
#  4. **No dual is read before the trust gates pass.**
#     [`solve_planning_oracle!`](@ref TSODSO.solve_planning_oracle!) runs
#     [`assert_socp_exact!`](@ref) (on formulations that stash `:l` — SOCP, not the
#     `LinDistFlow` used here) and [`assert_battery_complementarity!`](@ref) *between* the
#     solve and `dual.(o.pin)`. Because the pin removes the priced-export exactness
#     enabler, that gate is more load-bearing at a pinned off-optimal `z` than at the free
#     welfare optimum, not less. A `π` from an inexact relaxation is thrown, never returned
#     as a cut gradient.
#
# ## N distributors share the same seam
#
# [`run_nash!`](@ref) wraps this entire round trip: per sweep, per distributor, one full
# [`solve_stackelberg!`](@ref) best-response, with the single `FollowerLP` replaced by a
# `DistributorView` onto a `SharedTransmission` corridor — `N` independent `coupling[i,t]`
# rows over one pooled `capacity[t]` row. The seam itself is unchanged; only the follower
# behind it becomes shared. Each best-response starts with an **empty** cut store, because
# a cut derived at an old `z_{-i}` can be actively non-supporting for the new value
# function rather than merely loose. See [Rung 7 — Nash Diagonalization & Shared Corridor](@ref)
# and `src/planning/coupling.jl`'s header for the full cut-invalidation argument.
