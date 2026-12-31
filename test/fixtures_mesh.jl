# test/fixtures_mesh.jl
#
# Shared test fixture module for the meshed-network tests. A TestItems
# `@testmodule` that every meshed-network `@testitem` consumes via
# `setup=[MeshFixtures]`. It provides the ONE committed CI loop fixture: a
# 4-bus "diamond" (single independent cycle, nB=4 > N-1=3) with a TOGGLABLE impedance
# profile -- `:uniform` and `:heterogeneous` on the SAME topology -- exercising both the
# angle-recoverability certificate's recoverable and unrecoverable branches
# without any knife-edge parameter search.
#
# SEAM: meshed-network CI fixture (prerequisite for the angle-recoverability certificate tests).
#
# CONTRACT (mirrors fixtures_stochastic.jl's discipline): this module is SELF-CONTAINED, i.e. it
# makes NO top-level call to any symbol that may be defined later. Every feeder-
# consuming builder takes arguments (`profile::Symbol`), so nothing here evaluates a
# not-yet-defined symbol at module-load time.
#
# TOPOLOGY CHOICE (a design choice, not a mathematical necessity):
#
# The fixture is a 4-bus DIAMOND (root=1 branching to 2 and 3, both merging at 4; cycle
# 1→2→4→3→1): two PARALLEL paths from the root to the merge bus, with asymmetric loads on
# the two path buses so the loop carries a genuine circulating (chord) flow. That makes it a
# natural minimal stress test for loop consistency. A literal 3-bus triangle works too:
# branches (1,2),(2,3),(3,1) with r=0.01, x=0.02 and these same loads at buses 2/3 solve
# (objective ≈ -1.40287876), certify as `:angle_certified` (worst_residual ≈ 5.5e-6), and
# carry nonzero losses on every branch (l ≈ [0.0472, 0.00696, 0.0178]).
#
# Historical note: an earlier `MeshedFlow` delegated to the full radial `ConvexBranchFlow`
# body, INCLUDING the LinDistFlow exactness copy (`v̂`, thesis 3.43/3.45). On a loop both
# `v` and `v̂` must close; subtracting the two drop recursions (3.33 vs 3.43) around a cycle
# cancels the `2(rP+xQ)` terms and leaves `Σ_b σ_b·(r_b²+x_b²)·l_b = 0`, where `σ_b = ±1` is
# the branch's orientation relative to the traversal. AC physics does NOT imply this: KVL
# around a loop constrains complex voltage drops (i.e. angles), not a balance of `|z|²·l`
# terms. That spurious identity forced `l = 0` (hence `P = Q = 0`) on every branch of a
# consistently oriented cycle -- which is why the triangle was then INFEASIBLE -- and
# imposed an artificial loss balance between the diamond's two paths. `MeshedFlow` now omits
# the copy (the standard angle-relaxed SOC branch-flow relaxation of a meshed network), so
# neither artifact exists any more.
#
# Cone tightness stays UNINFORMATIVE on a mesh: with the default `rtol_exact = 1e-4`, the
# measured cone gaps are ≈5.4e-9 (`:uniform`) and ≈1.2e-9 (`:heterogeneous`) -- both pass
# `assert_socp_exact!` cleanly -- and the TRUE discriminator is the angle-recoverability
# certificate, never the existing cone gate alone.
#
# FIXTURE DESIGN: buses 1 (root), 2, 3 (the two parallel-path buses), 4 (the merge bus that
# closes the loop); branches (1,2), (1,3), (2,4), (3,4). Asymmetric pinned loads at buses 2
# and 3 (P2_LOAD=0.30, P3_LOAD=0.05 -- the spike's own Case-A/A2 asymmetric pair) keep the
# chord flow strictly nonzero -- never the degenerate symmetric case. Two impedance profiles
# on the SAME topology:
#   - :uniform        -- all four branches r=0.01,x=0.02 (R/X ratio 0.5 everywhere) --
#                        the RECOVERABLE case (the certificate measures worst_residual
#                        ≈1.09e-6 on this exact fixture, certified; the reversed-orientation
#                        encoding gives ≈1.19e-6 and the same objective, ≈-1.40308918850).
#   - :heterogeneous  -- branch(1,2) r=0.32,x=0.08 (ratio 4.0), branch(1,3) r=0.08,x=0.48
#                        (ratio ~0.167), branch(2,4) r=0.16,x=0.16 (ratio 1.0), branch(3,4)
#                        r=0.24,x=0.12 (ratio 2.0) -- exercising the certificate's
#                        UNRECOVERABLE branch (worst_residual ≈0.1026; reversed encoding
#                        ≈0.1005).
# All branches carry smax = SMAX_NO_LIMIT (this fixture is about the LOOP, not congestion).
# Bus voltage bounds at 2/3/4 are wide (0.90-1.10 pu) so the small pinned loads never bind a
# voltage constraint -- isolating the loop/angle question from the overvoltage question.
#
# HETEROGENEOUS_RX MAGNITUDE (8x the original literals, ratios unchanged):
#
# The original heterogeneous literals were `(0.04,0.01),(0.01,0.06),(0.02,0.02),
# (0.03,0.015)`. Sweeps of R/X ratio spread, load asymmetry and impedance scale on this
# diamond (cone kept tight throughout) showed the angle-recovery residual grows with
# impedance MAGNITUDE and chord-flow size far more than with R/X RATIO spread, so ratio
# spread alone does not make the unrecoverable case unambiguous on this parallel-two-path
# topology. The committed literals scale the originals' common magnitude by 8x, preserving
# the ratios 4.0/~0.167/1.0/2.0. Note: those sweeps (and the 8x choice) were made while
# `MeshedFlow` still carried the exactness copy described above, when the `:uniform`
# residual was ≈6.27e-3 -- largely an artifact of that copy -- and the separation was only
# about one order of magnitude. After the fix the separation is ≈1.09e-6 vs ≈0.1026,
# roughly five orders of magnitude, so the 8x scale is now a comfortable rather than a
# necessary margin. The scale is a single broad lever, not a knife-edge parameter search.

@testmodule MeshFixtures begin
    using TSODSO

    # Single-hour CI horizon -- this fixture is about the LOOP, not the horizon.
    const T_MESH = 1
    const LAMBDA0_MESH = 4.0

    # Asymmetric pinned loads (the spike's own Case-A/A2 asymmetric pair) -- chosen so the
    # chord flow stays strictly nonzero, never the degenerate symmetric case.
    const P2_LOAD = 0.30
    const P3_LOAD = 0.05

    # Per-branch (r, x) literals for BOTH impedance profiles, ordered (1,2), (1,3), (2,4),
    # (3,4) -- see file header for why this 4-bus diamond is the committed topology.
    # Ratios: uniform = 0.5 everywhere; heterogeneous = 4.0, ~0.167, 1.0, 2.0 at 8x the
    # original MAGNITUDE -- impedance magnitude, not ratio spread, is the lever that
    # separates the certificate's two branches; see the file header's
    # "HETEROGENEOUS_RX MAGNITUDE" note.
    const UNIFORM_RX = [(0.01, 0.02), (0.01, 0.02), (0.01, 0.02), (0.01, 0.02)]
    const HETEROGENEOUS_RX = [(0.32, 0.08), (0.08, 0.48), (0.16, 0.16), (0.24, 0.12)]

    """
        mesh_feeder(profile::Symbol) -> MeshedFeeder

    The phase's ONE committed CI loop fixture: a 4-bus diamond (root=1 branching to 2 and 3,
    both merging at 4; branches (1,2), (1,3), (2,4), (3,4), nB=4 > N-1=3, a genuine single
    independent loop with two parallel paths -- see file header for why this topology is
    the committed choice). `profile` selects the per-branch impedance literals: `:uniform`
    (all four branches share R/X ratio 0.5, the angle-recoverability certificate's
    RECOVERABLE case, worst_residual ≈1.09e-6) or `:heterogeneous` (differing R/X ratios
    4.0/~0.167/1.0/2.0 at larger magnitude, the certificate's UNRECOVERABLE/structural-gap
    case, worst_residual ≈0.1026). Throws `ArgumentError` for any other
    `profile` symbol.

    Root bus 1 has irrelevant voltage bounds (fixed at 1.0 by `ConvexBranchFlow.contribute!`
    regardless); buses 2/3/4 have wide bounds (0.90-1.10 pu) so the small pinned loads never
    bind a voltage constraint -- this fixture isolates the loop/angle question from the
    overvoltage question. Every branch carries `smax = SMAX_NO_LIMIT` (no thermal limit --
    this fixture is about the LOOP, not congestion).
    """
    function mesh_feeder(profile::Symbol)
        rx =
            profile == :uniform ? UNIFORM_RX :
            profile == :heterogeneous ? HETEROGENEOUS_RX :
            throw(
                ArgumentError(
                    "mesh_feeder profile must be :uniform or :heterogeneous; got $(repr(profile))",
                ),
            )
        buses = [
            Bus(1, 0.95, 1.05, true),    # root / MEM frontier (irrelevant -- fixed at 1.0)
            Bus(2, 0.90, 1.10, false),
            Bus(3, 0.90, 1.10, false),
            Bus(4, 0.90, 1.10, false),   # the merge bus that closes the loop
        ]
        branches = [
            Branch(1, 2, rx[1]..., SMAX_NO_LIMIT),
            Branch(1, 3, rx[2]..., SMAX_NO_LIMIT),
            Branch(2, 4, rx[3]..., SMAX_NO_LIMIT),
            Branch(3, 4, rx[4]..., SMAX_NO_LIMIT),
        ]
        return MeshedFeeder(buses, branches, 1)
    end

    """
        mesh_aggregators() -> Vector{<:Aggregator}

    Two aggregators on the [`mesh_feeder`](@ref) diamond, at the two parallel-path buses
    (2 and 3): bus 2 draws a PINNED (`Pmin == Pmax == P2_LOAD`), deterministic asymmetric
    load via a single `Thermostatic` device whose comfort band is collapsed to a point
    (`Tmin == Tmax == Tin0`, a no-op recursion at `T=1`); bus 3 is the asymmetric analog with
    `P3_LOAD`. With no device utility curvature doing any work (loads are pinned, not chosen
    by the optimizer) and `Pdc = [0.0]` at both aggregators, `solve_welfare`'s objective
    reduces to minimizing the cost of imported power at `feeder.root` -- a genuine
    LOSS-MINIMIZING SOCP over the loop.

    Both `Thermostatic` members PIN their own power factor to `φ = 1.0` (thesis eq. 3.23's
    per-device override) -- i.e. UNITY power factor, zero reactive draw --
    overriding the aggregators' own `φ = 0.95`. This is a later correction
    restoring this fixture's ORIGINAL
    intent: isolating the angle-recoverability certificate from any reactive-power
    effect. That original intent was implicit (Thermostatic loads drew no reactive power at
    all before `is_flexible_load(::Thermostatic) == true` was made
    unconditionally); the `φ = 1.0` pin here makes it explicit and permanent instead of
    leaving it as an accident of the earlier device contract.

    **Historical note:** while `MeshedFlow` still carried the radial exactness copy (see the
    file header), the `:uniform` profile at the aggregators' native `φ = 0.95` (WITHOUT this
    pin) was measured SOC-inexact on this diamond (cone ratio ≈2711, gap ≈0.0147). That was
    an artifact of the copy's spurious loop identity: with the copy removed, the same solve
    is cone-tight (measured gap ≈3.4e-8). The pin is kept for the fixture's original
    isolation intent, not because `φ = 0.95` breaks exactness.
    """
    function mesh_aggregators()
        therm2 = Thermostatic(
            2,
            0.0,
            1.0,
            20.0,
            20.0,
            20.0,
            P2_LOAD,
            P2_LOAD,
            0.5,
            [20.0];
            φ = 1.0,
        )
        therm3 = Thermostatic(
            3,
            0.0,
            1.0,
            20.0,
            20.0,
            20.0,
            P3_LOAD,
            P3_LOAD,
            0.5,
            [20.0];
            φ = 1.0,
        )
        return [Aggregator(2, 0.95, [therm2], [0.0]), Aggregator(3, 0.95, [therm3], [0.0])]
    end

    """
        mesh_aggregators_phi(φ::Real; bess::Bool = false) -> Vector{Aggregator}

    Same two pinned-load Thermostatic aggregators as [`mesh_aggregators`](@ref) (buses 2 and 3,
    loads `P2_LOAD` / `P3_LOAD`) but with the reactive power factor `φ` as a parameter, and with
    an optional `FourQuadBESS` (bus 2) appended to the bus-2 aggregator when `bess = true`.

    Note: `φ = 0.95` is used ONLY with the `:heterogeneous` profile -- it gives a
    clearly non-degenerate centralized reactive price (`dual(:balance_q)` ≈ 0.256 / 0.139 at
    buses 2/3), whereas `φ = 1.0` pins the reactive price to ~0. (Uniform `φ = 0.95` was
    once unusable because the old copy-carrying formulation made it SOC-inexact; it is
    cone-tight now, but the tests keep the heterogeneous pairing.)
    """
    function mesh_aggregators_phi(φ::Real; bess::Bool = false)
        therm2 = Thermostatic(
            2,
            0.0,
            1.0,
            20.0,
            20.0,
            20.0,
            P2_LOAD,
            P2_LOAD,
            0.5,
            [20.0];
            φ = φ,
        )
        therm3 = Thermostatic(
            3,
            0.0,
            1.0,
            20.0,
            20.0,
            20.0,
            P3_LOAD,
            P3_LOAD,
            0.5,
            [20.0];
            φ = φ,
        )
        devs2 = AbstractDevice[therm2]
        bess && push!(
            devs2,
            FourQuadBESS(2, 0.95, 1.0, 0.05, 0.05, 0.08, 0.0, 0.2, 0.1, 3.8, 6.2, 8.9),
        )
        return [Aggregator(2, 0.95, devs2, [0.0]), Aggregator(3, 0.95, [therm3], [0.0])]
    end

    """
        mesh_lambda0() -> Vector{Float64}

    The flat MEM/wholesale price `λ₀ = LAMBDA0_MESH` over the fixture's single-hour horizon.
    """
    mesh_lambda0() = [LAMBDA0_MESH]

    export T_MESH,
        LAMBDA0_MESH,
        P2_LOAD,
        P3_LOAD,
        UNIFORM_RX,
        HETEROGENEOUS_RX,
        mesh_feeder,
        mesh_aggregators,
        mesh_aggregators_phi,
        mesh_lambda0
end
