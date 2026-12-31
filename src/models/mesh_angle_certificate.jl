# src/models/mesh_angle_certificate.jl
#
# SEAM: angle-recoverability a-posteriori certificate.
#
# A NEW sibling to models/ac_oracle.jl (NOT a modification of it — the earlier analysis's own
# "Critical codebase finding": `recover_voltage_angles` is SILENTLY loop-blind, its
# `visited[j] && continue` BFS guard drops the exact branch that would close a cycle with
# no error). This file generalizes that BFS with EXPLICIT chord tracking plus a per-chord
# closure-residual check — the direct phasor-domain operationalization of Farivar-Low's
# angle-recovery condition ("the implied angle differences sum to zero mod 2π around each
# cycle," arXiv:1204.4865) — the ONLY mechanism that can distinguish a genuine AC operating
# point from a loop-inconsistent one on a meshed context, since both pass the EXISTING
# per-branch cone gate (`assert_socp_exact!`) identically (empirically
# reproduced on this fixture).
#
# `certify_angle_recoverable!` is REPORT-BY-DEFAULT (`report::Bool = true`), a DELIBERATE,
# DOCUMENTED divergence from this codebase's certificate-family convention
# (`assert_socp_exact!`, `assert_ac_exact!`, `assert_restriction_exact!` all throw by
# default) — because "unrecoverable" is a first-class SCIENTIFIC FINDING here, not a
# defect to refuse by default the way a strict SOC cone is. An opt-in `report = false`
# strict/throw mode still exists for a caller that wants the family's usual hard gate.
#
using JuMP

"""
    certify_angle_recoverable!(ctx::ModelContext; atol::Real = 0.01, rtol::Real = 0.01,
                                report::Bool = true)
        -> (; recoverable::Bool, worst_residual::Float64, status::Symbol,
             angles::Union{Matrix{ComplexF64},Nothing})

Certify that a solved meshed branch-flow `ModelContext`'s implied voltage-ANGLE field is
RECOVERABLE — i.e. that the magnitude-only `(v,P,Q,l)` SOCP solution corresponds to a
genuine, angle-consistent AC operating point (Farivar-Low's angle-recovery condition,
Gan-Low's operationalization), not merely a per-branch-cone-tight but globally
loop-inconsistent point. This is the ONLY certificate in this
codebase that checks LOOP consistency — `assert_socp_exact!` (models/exactness.jl) is
necessary but NOT sufficient on a mesh: both a genuine AC point and a loop-inconsistent one
pass its per-branch cone gate identically (empirically confirmed on
`MeshFixtures.mesh_feeder`: cone gaps `~5.4e-9` (`:uniform`) and `~1.2e-9`
(`:heterogeneous`, the magnitude-scaled literals — see "Tolerance provenance" below) — BOTH
comfortably tight, yet only `:uniform` is angle-recoverable).

# Report-by-default (the deliberate family divergence)

Every OTHER certificate in this codebase (`assert_socp_exact!`, `assert_ac_exact!`,
`assert_restriction_exact!`) THROWS by default: a strict SOC cone, an AC-vs-SOCP mismatch
handled elsewhere, or a physically-infeasible restricted point are treated as DEFECTS to
refuse. Here, "unrecoverable" is not a defect — the SOCP relaxation is provably ALWAYS
conic-feasible on a mesh (Low, arXiv:1405.0814: "for mesh networks, the conic relaxation is
always exact but the angle relaxation may not be exact") and an unrecoverable verdict is
itself the finding: the solved objective remains a valid UPPER BOUND on the true AC
welfare optimum (see the Output contract below), worth reporting,
not an error worth aborting a run over. `report::Bool = true` therefore `@warn`s (never throws) on an unrecoverable verdict by default; passing
`report = false` restores the family's usual throw-by-default contract for a caller that
wants a hard gate.

# Algorithm (genuine cycle-consistency, never the per-branch cone alone)

Generalizes [`recover_voltage_angles`](@ref)'s traversal (`src/models/ac_oracle.jl:66-112`
— a DFS, despite that file's "BFS" label: `pop!` on a `Vector` is LIFO; any spanning tree
suffices) with EXPLICIT chord tracking, mirroring its signed bidirectional
adjacency (`children[i]` = list of `(neighbor, ±branch_index)`) and its phasor recursion
for a tree edge `i → j` carrying branch `b` (impedance `z = r+jx`, complex power `S`
flowing toward `j`): `V_j = V_i − z·conj(S)/conj(V_i)`. A branch traversed WITH its stored
orientation contributes its own sending-end flow, `S = S_b = P_b + jQ_b` (measured at
`br.from`). A branch traversed AGAINST its stored orientation (`bsigned < 0`) contributes
the negated RECEIVING-end flow `S = −(S_b − z·ℓ_b)` — the flow toward the child, measured
at the parent, which here is the branch's own `to` end where this project charges the loss
(`ConvexBranchFlow`'s KCL convention). A bare sign flip `−S_b` alone would be off by the
branch's own `|z|²·ℓ_b/|V|` per backward edge — the same bug class as
[`recover_lossfree_shadow_voltage`](@ref)'s "Branch orientation" note (fixed in both this
function and [`recover_voltage_angles`](@ref)). The chord-tracking addition: the instant a
branch `b` is used to reach an unvisited bus, `tree_edges[b]` is marked `true`. Any branch
never so marked is a **chord** — for the committed `MeshFixtures.mesh_feeder` diamond
(`nB=4`, `N-1=3`) there is exactly one.

For every chord `b` (endpoints `(from, to)`, impedance `z_b`) and every hour `t`: using the
chord's OWN solved `(P_b, Q_b)` (never traversal-sign-flipped — this evaluates the branch's
OWN defining equation, not a tree traversal), predict `V_to,predicted = V_from,tree − z_b·conj(S_b)/conj(V_from,tree)` where `V_from,tree` is the phasor the traversal already
assigned to the chord's `from` bus, and compare to `V_to,tree` (the traversal-assigned
phasor at the chord's `to` bus — both chord endpoints are on the tree, since the whole graph is
connected). `residual = |V_to,predicted − V_to,tree|`. This operationalizes Farivar-Low's
"the implied angle differences sum to zero mod 2π around each cycle" DIRECTLY in the phasor
domain: a zero residual means the accumulated rotation walking the loop via the tree path
vs. via the chord is exactly the identity.

`worst_residual = maximum(residual over every chord, every t)` (`0.0` if the context is
radial and has no chords at all — a degenerate but well-defined certification: a radial
context handed to this function trivially certifies, since there is nothing to check).
`scale = maximum(abs, Vphasor)` (a magnitude reference over ALL bus phasors, all `t`).
`recoverable = worst_residual <= atol + rtol*scale` — the SAME scale-free `atol + rtol·magnitude` combined-bound SHAPE every certificate in this codebase uses,
copied for STYLE consistency only; the VALUES below are measured fresh on
`MeshFixtures`, never reused from a sibling certificate.

# Output contract

  - **Recoverable** (`status = :angle_certified`): `angles` is the full `(N,T)`
    `Matrix{ComplexF64}` of traversal-recovered voltage phasors, certified consistent with every
    chord. The solved objective is a genuine AC-operating-point value.
  - **Unrecoverable** (`status = :angle_unrecoverable`): `angles === nothing` (this
    certificate's job is ONLY to correctly LABEL the verdict via `status`; it never
    duplicates the objective — a caller reads `objective_value(ctx.model)` itself, which
    remains a valid UPPER BOUND on the true AC welfare optimum: `solve_welfare` MAXIMIZES
    welfare, and the relaxation's feasible set CONTAINS every genuine AC operating point, so
    the maximum over the larger set can only be ≥ the true AC maximum, `W_SOCP ≥ W_AC` — the
    welfare-maximization mirror of Low's minimization statement (arXiv:1405.0814), where a
    relaxation's optimum lower-bounds the true minimum cost. An earlier
    revision stated "lower bound", the exactly wrong direction for a maximization).

`ctx.meta[:price_provenance]` is stashed UNCONDITIONALLY (both paths), scrubbing any stale
marker FIRST (mirrors `restriction_exactness.jl`'s discipline — before anything
that can throw):

    ctx.meta[:price_provenance] = (; formulation = get(ctx.meta, :formulation, :unknown),
        certificate = :certify_angle_recoverable!, status)

`formulation` is READ from `ctx.meta[:formulation]` (never hardcoded) — the marker
`MeshedFlow.contribute!` stashed for exactly this purpose; a context whose formulation
never stashed the marker (e.g. a plain `ConvexBranchFlow` context) honestly reports
`formulation = :unknown`, never a fabricated `:MeshedFlow`.

# Tolerance provenance (measured fresh, never copied from a sibling certificate)

Measured on `MeshFixtures.mesh_feeder` (`test/fixtures_mesh.jl`, the committed 4-bus
diamond), both impedance profiles, solved via `MeshedFlow()` + `solve_welfare` (Julia 1.12,
Clarabel): the `:uniform` profile's raw `worst_residual` is `≈1.09e-6` (cone gap
`≈5.4e-9`; the reversed-orientation encoding of the same diamond gives `≈1.19e-6` and the
same objective to `1e-11`); the `:heterogeneous` profile's raw `worst_residual` is
`≈0.1026` (reversed encoding `≈0.1005`; cone gap `≈1.2e-9`) — a separation of roughly five
orders of magnitude, on physical grounds.

**Historical note.** An earlier `MeshedFlow` kept the radial LinDistFlow exactness copy
(`v̂`, thesis 3.43/3.45). On a loop that copy forces the non-physical identity
`Σ_b σ_b (r_b²+x_b²) l_b = 0` around every cycle (see [`MeshedFlow`](@ref)); with it, the
`:uniform` residual was `≈6.27e-3` — largely an artifact of that spurious constraint, not
of the network — and the separation from `:heterogeneous` was only about one order of
magnitude. The copy is no longer built on meshed contexts.

**Why `:heterogeneous` uses magnitude-scaled impedances:** its literals are the R/X ratios
4.0/~0.167/1.0/2.0 at 8× a smaller original magnitude. Sweeps on this diamond found the
residual grows with impedance MAGNITUDE (and chord-flow size) far more than with R/X ratio
spread, so the scale is the lever that makes the unrecoverable branch unambiguous while the
per-branch cone stays tight (see `test/fixtures_mesh.jl`'s header comment).

Defaults: `atol = 0.01` and `rtol = 0.01`. The fixture's phasor `scale ≈ 1.0` per-unit, so
the combined decision bound `atol + rtol·scale ≈ 0.02` (the decision variable is the
COMBINED bound, never each addend individually). With the measured floors above, the
`:uniform` profile certifies roughly `2×10⁴` below the bound and the `:heterogeneous`
profile sits `≈5×` above it, so either verdict survives ordinary solver drift (version
bump, MOI bridge change, Clarabel tolerance change). `recoverable = false` on
`:heterogeneous` is the honest structural gap, shipped as the finding, never chased away
by further parameter tuning.

Reads `ctx.feeder`, `ctx.T`, `ctx.pf_vars` — only the `v`, `P`, `Q` and `l` fields, so it
works with both the radial `(; v, v̂, P, Q, l)` stash and the meshed `(; v, P, Q, l)` stash
`MeshedFlow.contribute!` populates (no `v̂` on a mesh) — identical inputs to
[`recover_voltage_angles`](@ref). Uses an explicit
`CertificateError`/`@warn(...)` (never `@assert`, elided under `-O`), per project convention
(`src/core/status.jl`).
"""
function certify_angle_recoverable!(
    ctx::ModelContext;
    atol::Real = 0.01,
    rtol::Real = 0.01,
    report::Bool = true,
)
    # Same discipline as `restriction_exactness.jl`: scrub any stale provenance marker FIRST,
    # before anything that can throw.
    delete!(ctx.meta, :price_provenance)

    feeder = _require_feeder(ctx)
    T = _require_T(ctx)
    pv = _require_pf_vars(ctx)
    N = length(feeder.buses)
    nB = length(feeder.branches)

    # Signed bidirectional adjacency -- mirrors ac_oracle.jl's recover_voltage_angles
    # verbatim (children[i] = list of (neighbor_bus, signed_branch_index)).
    children = [Tuple{Int, Int}[] for _ in 1:N]
    for (b, br) in enumerate(feeder.branches)
        push!(children[br.from], (br.to, b))
        push!(children[br.to], (br.from, -b))
    end

    # Recover phasors along a DFS spanning tree (pop! on a Vector is LIFO -- a depth-first
    # walk; any spanning tree suffices) using recover_voltage_angles's exact recursion
    # (including the backward-edge receiving-end flow −(S_b − z·l_b)) PLUS chord tracking:
    # `tree_edges[b] = true` is marked the instant branch `b` is used to reach an unvisited
    # bus. `tree_edges` is purely topological (independent of `t`), so re-marking it on
    # every `t` is harmless.
    tree_edges = falses(nB)
    Vphasor = Matrix{ComplexF64}(undef, N, T)
    for t in 1:T
        Vphasor[feeder.root, t] = sqrt(value(pv.v[feeder.root, t])) + 0.0im

        visited = falses(N)
        visited[feeder.root] = true
        queue = [feeder.root]
        while !isempty(queue)
            i = pop!(queue)
            for (j, bsigned) in children[i]
                visited[j] && continue
                b = abs(bsigned)
                tree_edges[b] = true   # chord tracking: the ONE addition vs. ac_oracle.jl
                br = feeder.branches[b]
                z = Complex(br.r, br.x)
                S = if bsigned > 0
                    Complex(value(pv.P[b, t]), value(pv.Q[b, t]))
                else
                    # Receiving-end flow at the parent (the loss z·l is charged at the
                    # branch's own `to` end), negated toward the child: −(S_b − z·l_b).
                    # A bare sign flip −S_b alone would be off by the branch's own
                    # |z|²·l_b/|V| — the same lesson as in `ac_oracle.jl`
                    # (recover_lossfree_shadow_voltage's "Branch orientation" note), here
                    # in the phasor domain.
                    -(Complex(value(pv.P[b, t]), value(pv.Q[b, t])) - z * value(pv.l[b, t]))
                end
                Vphasor[j, t] = Vphasor[i, t] - z * conj(S) / conj(Vphasor[i, t])
                visited[j] = true
                push!(queue, j)
            end
        end
    end

    # Chords: every branch never used as a tree edge. For the committed diamond (nB=4,
    # N-1=3) there is exactly one; the algorithm generalizes to nB-(N-1) chords for a
    # future multi-loop fixture.
    chords = findall(!, tree_edges)

    # Per-chord closure residual (genuine cycle-consistency check): evaluate the
    # chord's OWN defining branch-flow equation using its OWN solved (P,Q) -- never
    # traversal-sign-flipped, this is the branch's own (from -> to) direction by
    # construction -- from the tree-recovered phasor at its `from` endpoint, and compare to
    # the tree-recovered phasor already assigned to its `to` endpoint.
    worst = 0.0
    worst_chord = 0
    worst_t = 0
    for b in chords, t in 1:T
        br = feeder.branches[b]
        z = Complex(br.r, br.x)
        S_b = Complex(value(pv.P[b, t]), value(pv.Q[b, t]))
        V_from = Vphasor[br.from, t]
        V_to_predicted = V_from - z * conj(S_b) / conj(V_from)
        residual = abs(V_to_predicted - Vphasor[br.to, t])
        if residual > worst
            worst = residual
            worst_chord = b
            worst_t = t
        end
    end

    # Magnitude reference over ALL bus phasors, all t (scale-free philosophy).
    scale = maximum(abs, Vphasor)
    recoverable = worst <= atol + rtol * scale
    status = recoverable ? :angle_certified : :angle_unrecoverable
    angles = recoverable ? Vphasor : nothing

    # Provenance, stashed UNCONDITIONALLY (both the pass and fail path), keyed
    # on the recoverability verdict. formulation is READ, never hardcoded.
    ctx.meta[:price_provenance] = (;
        formulation = get(ctx.meta, :formulation, :unknown),
        certificate = :certify_angle_recoverable!,
        status,
    )

    if !recoverable
        chord_br = feeder.branches[worst_chord]
        msg =
            "Meshed SOCP angle-recovery FAILED (worst_residual=$worst at chord branch " *
            "b=$worst_chord, bus $(chord_br.from)->$(chord_br.to), hour t=$worst_t; " *
            "atol=$atol, rtol=$rtol, scale=$scale): the SOCP welfare objective is a valid " *
            "UPPER BOUND on the true AC welfare optimum only (the relaxation maximizes " *
            "over a superset of the AC-feasible points, so W_SOCP >= W_AC), NOT a " *
            "certified AC operating point (Gan-Low angle-recovery condition)."
        report ? (@warn msg) : throw(CertificateError(msg; kind = :angle))
    end

    return (; recoverable, worst_residual = worst, status, angles)
end

export certify_angle_recoverable!
