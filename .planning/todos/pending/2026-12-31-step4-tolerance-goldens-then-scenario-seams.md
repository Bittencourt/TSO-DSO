---
title: Step 4 — tolerance-based goldens (4b), then open Scenario seams (4a)
created: 2026-12-31
source: post-v5.0-merge project evaluation (PR #1 follow-up)
area: test-robustness, experiments-api
---

Two structural follow-ups agreed after merging v5.0 (PR #1). Do **4b before 4a**: 4a will
touch the default paths the digest fences guard, so the fences must first be meaningful on
every supported Julia (1.11, 1.12.x) instead of only on 1.12.5.

## 4b — replace the 1.12.5-only digest fences with tolerance-based goldens

Today two fences are bitwise FNV-1a digests that are only valid on Julia 1.12.5 and are
`@test_skip` everywhere else (CI runs 1.11 and 1.12.7), so they guard nothing in practice:

- `test/test_actor_default_fence.jl` — "actor objective: default fence (admm + welfare +
  canary, byte-identity)", digests `(da2, dw2, da, dw)`.
- `test/test_flex_market_fence.jl` — "flex market: default fence (digests)", digests of
  summary / bills / breakouts / rebound / ledger.
- Allowlisted in `test/expected_broken.txt` (the two `digest goldens valid only on Julia
  1.12.5` lines).

Plan:
1. For each fence, record the underlying numbers (welfare, λ vectors, bills, ledger
   lines…) as explicit goldens instead of a hash, measured on 1.11 and 1.12.7 (macOS and
   Linux CI), with bands at 10× the worst cross-platform drift (same convention as the
   settlement re-pins in PR #1).
2. Keep any truly exact identities exact (e.g. `ledger_residual == 0.0`, mirror pairs).
3. Remove the `VERSION == v"1.12.5"` gates and the two `expected_broken.txt` lines.
4. Show the new fences fail when a default path is perturbed (one deliberate mutation per
   fence, reverted), so they are not vacuous.

## 4a — open the `Scenario` seams

`src/experiments/Scenario.jl` validates selectors against closed tuples
(`SCENARIO_VALID_FEEDERS`, `_STRATEGIES`, `_PFS`, `_PRICES`, `_POPULATIONS`) and
`src/experiments/materialize.jl` dispatches on them with `if`-chains (`build_feeder(sym)`,
`_powerflow_from_selector`, population builders). A researcher cannot add a feeder,
formulation, population or device mix without editing src.

Plan:
1. Replace the closed tuples with registries (`register_feeder!`, `register_powerflow!`,
   `register_population!`, …) pre-populated with today's entries, so validation messages
   and defaults stay identical.
2. Add `devices` and `solver` fields to `Scenario` (defaults reproduce current behaviour;
   `solver` goes through `select_optimizer`, never a hard-coded optimizer).
3. Route the v5.0 aggregator-at-scale runs through `Scenario`/`run_scenario` instead of
   bespoke script plumbing.
4. Keep `sub_seed` and every population/profile seed unchanged (pinned by the seed canary
   test from PR #1).
5. The 4b goldens and the full suite must stay green with no golden changes.

Start with `/gsd-quick` per sub-step or plan as a phase.
