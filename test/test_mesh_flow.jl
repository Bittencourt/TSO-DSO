# Seam: powerflow/MeshedFlow.jl.
@testitem "MeshedFlow solves the loop fixture via solve_welfare on both impedance profiles" setup =
    [MeshFixtures] begin
    using TSODSO, Test

    for profile in (:uniform, :heterogeneous)
        feeder = MeshFixtures.mesh_feeder(profile)
        aggs = MeshFixtures.mesh_aggregators()
        λ₀ = MeshFixtures.mesh_lambda0()

        # solve_welfare returns without throwing (assert_solved! + assert_socp_exact! both
        # pass on BOTH impedance profiles -- the existing cone-tightness gate cannot tell
        # them apart; that is exactly what the
        # angle-recoverability certificate is for).
        ctx, w, dadp =
            solve_welfare(feeder, MeshedFlow(), aggs; T = MeshFixtures.T_MESH, λ₀ = λ₀)

        @test ctx.meta[:formulation] == :MeshedFlow
        @test length(dadp) == MeshFixtures.T_MESH
        @test isfinite(w)
    end

    # Defense-in-depth check at the FLOW level (mirrors the regression at the
    # DATA level in test_mesh_feeder.jl): the SAME 4-branch diamond edge list that MeshedFeeder
    # accepts (nB=4 > N-1=3, a genuine loop) still makes `Feeder` throw `ArgumentError` --
    # the radial gate is untouched, even after MeshedFlow has been exercised through
    # solve_welfare above.
    diamond_buses = [
        TSODSO.Bus(1, 0.95, 1.05, true),
        TSODSO.Bus(2, 0.90, 1.10, false),
        TSODSO.Bus(3, 0.90, 1.10, false),
        TSODSO.Bus(4, 0.90, 1.10, false),
    ]
    diamond_branches = [
        TSODSO.Branch(1, 2, 0.01, 0.02, TSODSO.SMAX_NO_LIMIT),
        TSODSO.Branch(1, 3, 0.01, 0.02, TSODSO.SMAX_NO_LIMIT),
        TSODSO.Branch(2, 4, 0.01, 0.02, TSODSO.SMAX_NO_LIMIT),
        TSODSO.Branch(3, 4, 0.01, 0.02, TSODSO.SMAX_NO_LIMIT),
    ]
    @test_throws ArgumentError TSODSO.Feeder(diamond_buses, diamond_branches, 1)
end

@testitem "MeshedFlow: no spurious loop identity -- odd cycles are feasible, stored orientation is irrelevant" setup =
    [MeshFixtures] begin
    using TSODSO, JuMP, Test

    # Regression for the meshed exactness copy. Delegating the radial copy v̂ to a mesh forced
    # Σ_b σ_b (r_b²+x_b²) l_b = 0 around every cycle: a consistently oriented triangle was
    # INFEASIBLE (l = P = Q = 0 forced) and flipping ONE stored branch of the diamond changed
    # the optimum (a structural cone gap the exactness gate refused). MeshedFlow now omits
    # the copy, so neither happens.
    λ₀ = MeshFixtures.mesh_lambda0()
    aggs() = MeshFixtures.mesh_aggregators()
    br(f, t) = TSODSO.Branch(f, t, 0.01, 0.02, TSODSO.SMAX_NO_LIMIT)

    # (1) The literal 3-bus triangle (every branch oriented the same way round the cycle).
    tri = TSODSO.MeshedFeeder(
        [
            TSODSO.Bus(1, 0.95, 1.05, true),
            TSODSO.Bus(2, 0.90, 1.10, false),
            TSODSO.Bus(3, 0.90, 1.10, false),
        ],
        [br(1, 2), br(2, 3), br(3, 1)],
        1,
    )
    ctx_tri, _, _ = solve_welfare(
        tri,
        MeshedFlow(),
        filter(a -> a.bus in (2, 3), aggs());
        T = MeshFixtures.T_MESH,
        λ₀ = λ₀,
    )
    @test all(>(1e-4), value.(ctx_tri.pf_vars.l))   # current flows on every loop branch
    @test !haskey(ctx_tri.pf_vars, :v̂)               # no exactness copy on a mesh
    @test certify_angle_recoverable!(ctx_tri; report = true).status === :angle_certified

    # (2) The diamond with ONE branch's stored orientation flipped is the same physical
    # network, so it must reach the same optimum and still pass the exactness gate.
    base = MeshFixtures.mesh_feeder(:uniform)
    flipped = TSODSO.MeshedFeeder(
        base.buses,
        [
            b == 3 ? TSODSO.Branch(x.to, x.from, x.r, x.x, x.smax) : x for
            (b, x) in enumerate(base.branches)
        ],
        base.root,
    )
    _, obj_base, _ =
        solve_welfare(base, MeshedFlow(), aggs(); T = MeshFixtures.T_MESH, λ₀ = λ₀)
    _, obj_flip, _ =
        solve_welfare(flipped, MeshedFlow(), aggs(); T = MeshFixtures.T_MESH, λ₀ = λ₀)
    @info "MeshedFlow orientation invariance" obj_base obj_flip
    @test isapprox(obj_flip, obj_base; atol = 1e-7)
end
