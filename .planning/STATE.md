---
gsd_state_version: 1.0
milestone: v5.0
milestone_name: Aggregator Layer at Scale
status: Awaiting next milestone
stopped_at: Milestone v5.0 completed and archived
last_updated: "2026-11-07T12:06:44.837Z"
last_activity: 2026-11-07 — Quick task 261107-qzn (exactness-copy re-documentation, debug Option A)
progress:
  total_phases: 9
  completed_phases: 9
  total_plans: 48
  completed_plans: 48
  percent: 100
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-11-07)

**Core value:** A researcher expresses a scenario and model variant declaratively, runs it end-to-end with an open-source solver, and gets trustworthy, reproducible results and prices — every assumption documented, every layer swappable.
**Current focus:** Planning next milestone (v5.0 shipped 2026-11-07)

## Current Position

Phase: Milestone v5.0 complete
Plan: —
Status: Awaiting next milestone
Last activity: 2026-11-07 — Milestone v5.0 completed and archived

### Carry-over backlog — ALL CLOSED 2026-08-26 (see Quick Tasks table)

- B1 — repo-wide soft-scope sweep (grep the suite for Julia's own
  "Assignment to X in soft scope is ambiguous" warning; 2 instances of this class found so far)

- B2 — audit remaining solver-derived goldens pinned at default `≈` tolerance, and add a
  formatter content-loss guard to the CI format job (see below)

- ~~C3 — retire/repair `test/fixtures_retry.jl`~~ **CLOSED 2026-08-26 by quick task 260825-w5a**:
  deleted the module and unwrapped all three call sites; measured on Julia 1.10 (a genuinely
  failing toolchain) in a clean detached worktree that the production `solve_with_retry!` ladder
  alone rescues all three (30154 pass / 0 fail / 0 error, 13 production-ladder escalations fired
  and rescued).

- C4 — knife-edge canary: assert IEEE-13 ADMM converges with recorded iters/welfare, so a
  future codegen-level flip is attributable to a commit instead of surfacing as a mystery flake

- ~~NEW — `test/Manifest.toml` resolves only on Julia 1.12 (PrecompileTools `StaticData`
  UndefVarError on 1.10/1.11), so there is no working local path to the test suite on the
  declared 1.10 compat floor~~ **CLOSED**: split into per-minor `test/Manifest-v1.10.toml`,
  `test/Manifest-v1.11.toml`, and `test/Manifest-v1.12.toml` (matching the root manifest
  convention) and verified across Julia 1.10.14, 1.11.9, and 1.12.7. **UPDATE 2026-12-30**:
  Julia compat floor raised to 1.11 (CI dropped 1.10 after a marginal Clarabel cone ratio on the
  MPC happy-path fixture); `Manifest-v1.10.toml` and `test/Manifest-v1.10.toml` removed.

### Standing hazard — JuliaFormatter docstring data loss

JuliaFormatter 2.10.2 with `format_docstrings = true` SILENTLY DELETES text when an inline code
span wraps a line and the continuation line begins with `|` (CommonMark reads it as a table
row). Cost 148 characters of `src/models/restriction_exactness.jl`'s docstring before it was
caught. `format_docstrings` is deliberately kept `true`, so the hazard is live for any future
docstring using wrapped absolute-value notation. Detector:
`python3 <scratchpad>/check_content_loss.py <git-ref>` — compares every tracked .jl file
ignoring whitespace and commas. Promoting it into the CI format job is task B2.

### Quick Tasks Completed

| # | Description | Date | Commit | Directory |
|---|-------------|------|--------|-----------|
| 260726-mo7 | Add optimizer kwarg to fit_baseline | 2026-07-26 | c099ee6 | [260726-mo7-add-optimizer-kwarg-to-fit-baseline](./quick/260726-mo7-add-optimizer-kwarg-to-fit-baseline/) |
| 260726-n7l | Correct the refuted sign_flip_survives claim in findings.txt and 18-01-SUMMARY | 2026-07-26 | b251f55 | [260726-n7l-correct-the-refuted-sign-flip-survives-c](./quick/260726-n7l-correct-the-refuted-sign-flip-survives-c/) |
| 260726-plf | Correct the 18-03 assumptions page — Section 8 refuted, Phase-17 re-tune premise undermined | 2026-07-26 | 2ac0089 | [260726-plf-correct-the-18-03-assumptions-page-secti](./quick/260726-plf-correct-the-18-03-assumptions-page-secti/) |
| 260726-pta | Publish the SOCP applicability maps + sweep experiments on the Documenter site | 2026-07-26 | (this commit) | [260726-pta-publish-the-socp-applicability-maps-and-](./quick/260726-pta-publish-the-socp-applicability-maps-and-/) |
| 260726-vn2 | Quarantine flaky IEEE-13 ADMM tests with a bounded solve retry | 2026-07-27 | e015529 | [260726-vn2-quarantine-flaky-ieee-13-admm-tests-with](./quick/260726-vn2-quarantine-flaky-ieee-13-admm-tests-with/) |
| 260728-co0 | Author the Stackelberg vs PSR N1-N2 note term-by-term mapping writeup | 2026-07-28 | 6b8b166 | [260728-co0-create-a-typst-writeup-like-thesis-casea](./quick/260728-co0-create-a-typst-writeup-like-thesis-casea/) |
| 260728-fast | Fix scrambled table rendering in stackelberg_vs_psr_n1n2.typ (auto-width Etiqueta column collapsed the fr columns to zero width) | 2026-07-28 | — | — |
| 260806-ujj | Showcase example app: PV-boom case study (scripts/pv_boom_case_study.jl) + self-contained HTML report (scripts/pv_boom_report.jl) | 2026-08-07 | 96688aa | [260806-ujj-showcase-example-app-pv-boom-case-study-](./quick/260806-ujj-showcase-example-app-pv-boom-case-study-/) |
| 260807-7nz | Rewrite PV-boom HTML report as rich educational walkthrough (MathML equations, model/experiment/results narrative) | 2026-08-07 | 7d41053 | [260807-7nz-rewrite-pv-boom-html-report-as-rich-educ](./quick/260807-7nz-rewrite-pv-boom-html-report-as-rich-educ/) |
| 260807-bv8 | PV-boom report v2 (scripts/pv_boom_report_v2.jl): review-hardened — source citations, provenance tags, notation table, SVG architecture diagram, limitations section; v1 kept byte-identical | 2026-08-07 | f7487fa | [260807-bv8-pv-boom-report-v2-review-hardened-educat](./quick/260807-bv8-pv-boom-report-v2-review-hardened-educat/) |
| 260822-f0b | Phase-25 follow-up — clarabel-tol flag, ADMM exactness-gate override seam, harness time-limit raise | 2026-08-22 | 8673cc1 | [260822-f0b-phase-25-followup-clarabel-tol-flag-admm](./quick/260822-f0b-phase-25-followup-clarabel-tol-flag-admm/) |
| 260822-hld | Thread the ADMM exactness atol seam into the harness + point-appropriate noise-floor calibration | 2026-08-23 | b1e42ef | [260822-hld-phase-25-round2-thread-admm-exactness-at](./quick/260822-hld-phase-25-round2-thread-admm-exactness-at/) |
| 260822-oi7 | Per-branch SOCP cone-residual diagnostic — pin the IEEE-8500 inexactness mechanism (verdict: STRUCTURAL) | 2026-08-23 | 55c5d39 | [260822-oi7-pin-ieee-8500-socp-inexactness-mechanism](./quick/260822-oi7-pin-ieee-8500-socp-inexactness-mechanism/) |
| 260822-pxb | Zero-length bus-merge reduction replacing impedance fabrication (3 merges) | 2026-08-23 | eeabcbe | [260822-pxb-ieee-8500-zero-length-bus-merge-replacin](./quick/260822-pxb-ieee-8500-zero-length-bus-merge-replacin/) |
| 260822-rle | Widen bus-merge threshold to sub-metre (6 more merges) — SOCP exactness recovered on all 3 points | 2026-08-23 | 8e804f7 | [260822-rle-widen-ieee-8500-bus-merge-threshold-to-s](./quick/260822-rle-widen-ieee-8500-bus-merge-threshold-to-s/) |
| 260822-tyf | Typst academic report: IEEE-8500 SOCP-exactness investigation (pt-BR) | 2026-08-23 | f360b50 | [260822-tyf-typst-academic-report-ieee-8500-socp-exa](./quick/260822-tyf-typst-academic-report-ieee-8500-socp-exa/) |
| 260823-gea | Phase-18 owed corrections — per-stage try/catch + optimizer kwarg in repro_stability_check.jl (item 5 CLOSED); golden-band re-derivation left OPEN, fit_baseline hits ALMOST_OPTIMAL at 3/5 points | 2026-08-23 | 56f007f | [260823-gea-close-the-two-owed-v2-1-phase-18-correct](./quick/260823-gea-close-the-two-owed-v2-1-phase-18-correct/) |
| 260824-vct | Fix Julia soft-scope bug in test_stochastic_welfare.jl's D-06 PF-04 gate scan (let-wrapped scan state; verified gate trips at pv_scale=2.0, 2/2 consecutive runs, 0 soft-scope warnings) | 2026-08-24 | d8e8999 | [260824-vct-fix-julia-soft-scope-bug-in-test-stochas](./quick/260824-vct-fix-julia-soft-scope-bug-in-test-stochas/) |
| 260825-w5a | Retire the no-op AdmmRetryFixtures test-level retry wrapper (deleted test/fixtures_retry.jl, unwrapped all 3 call sites, measured on Julia 1.10 that the production solve_with_retry! ladder alone rescues all 3) | 2026-08-26 | 5725f7f | [260825-w5a-retire-or-repair-the-no-op-admmretryfixt](./quick/260825-w5a-retire-or-repair-the-no-op-admmretryfixt/) |
| 260829-jzz | Fix CI red after f44ada4 — restore CairoMakie weakdep + revert Manifest-v1.12 (kills 1.10/1.11 buildpkg manifest error AND 1.12 Aqua stale-deps/persistent-tasks failures; verified locally on all three Julia versions) | 2026-08-29 | bed47c6 | [260829-jzz-fix-ci-restore-cairomakie-weakdep-and-re](./quick/260829-jzz-fix-ci-restore-cairomakie-weakdep-and-re/) |

## Deferred Items

Acknowledged at the v3.0 milestone close (2026-08-24). Recorded accurately rather than as
blanket "deferred work" — most of what `audit-open` flagged is not open work at all:

| Category | Item | Reality |
|----------|------|---------|
| quick_task | 16 tasks, all reported `status: missing` | **NOT open work.** All 16 have committed SUMMARY.md files and appear in the Quick Tasks Completed table above with commit hashes. `audit-open` flags them only because this repo's quick-task SUMMARY frontmatter carries `quick_id`/`subsystem`/`tags`/dependency-graph fields but no `status:` field, which the audit expects. A frontmatter-convention gap in the tooling contract, not unfinished work. Worth fixing in the template rather than in 16 files. |
| verification_gap | Phase 25 `25-VERIFICATION.md` status `gaps_found` | **Accurate and deliberately left as-is.** SCALE-04 was closed 2026-08-24 (see `25-SCALE-04-CLOSURE.md`), but SCALE-05 genuinely remains: the ~40x headline IEEE-8500 fixture was OOM-killed at every density, so solve time / ADMM iterations / exactness at headline scale were never measured. The researcher ACCEPTED this as an honest non-measurement at milestone close. The status field is not being edited to look clean — the gap is real, it is simply accepted. |
| verification_gap (Phase 35 update, 2026-10-04) | SCALE-05 headline | Superseded/updated by Phase 35 (2026-10-04, ARCH-10): after the v4.0 refactor the ADMM final-consolidation gate defaults to the hybrid floor; the ADMM-only headline point (IEEE-8500 d=0.1 T=10) now converges in 8 iterations and is REFUSED by the gate (CertificateError, hybrid ratio 568.95, worst branch L2916620->N1136366 gap 1.21e-4, loss impact ~4.4e-9 pu; genuine, no tolerance raised); d=0.1 T=24 completes (CertificateError, ratio 223.68, 11.52 GiB peak, 678 s ADMM / 728 s process); d=0.25 T=24 is earlyoom-killed (VmRSS 10641 MiB = 10.4 GiB). Phase 25's OOM kills were at T=24 in combined centralized+ADMM processes. Memory wall now between d=0.1 and 0.25 at T=24 (15.9 GB host). One DSO build+first solve adds ~1.1 GiB; the remaining ~3.4 GiB of the T=10 solve_admm delta is UNATTRIBUTED (per-hour DSO solver state is a hypothesis; growth ~linear in T from the T=10/T=24 pair). Units GiB (corrected in the Phase 35 code review). Data: results/ieee8500_benchmark/{hybrid_diagnostic,point_resources,memory_wall_recharacterization}.csv; docs: 'Post-refactor measured results (Phase 35)' in docs/literate/ieee8500_scaling.jl. The original status above is unchanged. |

Genuinely open, carried past v3.0 (not blocking the close):

All three items below are now IN SCOPE for v4.0 (no longer deferred):

- **SCALE-STRETCH** -> ARCH-10, Phase 35 (IEEE-8500 Scale After Refactor).
- **Phase-18 `fit_baseline` convergence** -> FIX-09, Phase 27 (Integer Planning & Pricing
  Certificate Correctness).

- **MESH-06 advisory** -> ARCH-06, Phase 34 (ADMM Decomposition, Meshed Reactive & Status/
  Exception Policy).

Still genuinely open past v4.0: the large-lattice integer termination criterion (no rigorous
`δ_min` derivable) — see ROADMAP.md Deferred / Future-Milestone Notes.

## Performance Metrics

**Velocity:**

- Total plans completed: 271 (v1.0: 43, v2.0: 13, v2.1: 14)
- Average duration: —
- Total execution time: 0 hours (v3.0)

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 1-9 (v1.0) | 43 | - | - |
| 10-14 (v2.0) | 13 | - | - |
| 15-18 (v2.1) | 14 | - | - |
| 19. 4Q-BESS + Live Reactive Dual-Ascent | TBD | - | - |
| 20. Overvoltage-Capable Relaxation | TBD | - | - |
| 21. MPC / Rolling-Horizon / RTP | TBD | - | - |
| 22. Stochastic PV/Demand Uncertainty | TBD | - | - |
| 23. Meshed Networks | TBD | - | - |
| 24. Discrete/Integer Investment Expansion | TBD | - | - |
| 25 (v3.0) | 8 | - | - |
| 26. Network & Device Model Correctness (v4.0) | TBD | - | - |
| 27. Integer Planning & Pricing Certificate Correctness (v4.0) | TBD | - | - |
| 28. Goldens Re-Derivation & Thesis Reproduction Restatement (v4.0) | TBD | - | - |
| 29. Genuine Bilevel TSO-DSO Variant (v4.0) | TBD | - | - |
| 30. SOCP-in-the-Loop Benders on a Multi-Bus Feeder (v4.0) | TBD | - | - |
| 31. GNE Nash Fixture, Integer N>1 & Planning Docs Refresh (v4.0) | TBD | - | - |
| 32. Declarative Power-Flow & Strategy Dispatch (v4.0) | TBD | - | - |
| 33. Shared Abstractions — Feeder, Balance, Model Context (v4.0) | TBD | - | - |
| 34. ADMM Decomposition, Meshed Reactive & Status/Exception Policy (v4.0) | TBD | - | - |
| 35. IEEE-8500 Scale After Refactor (v4.0) | TBD | - | - |
| 36. Code & Export Cleanup (v4.0) | TBD | - | - |
| 37. Test Infrastructure & Repo Hygiene (v4.0) | TBD | - | - |
| 19 | 8 | - | - |
| 20 | 5 | - | - |
| 21 | 6 | - | - |
| 22 | 5 | - | - |
| 23 | 4 | - | - |
| 260824-vc0 | Pin JuliaFormatter to 2.10 in the CI format-check job | 2026-08-25 | d369f5c | [260824-vc0-pin-juliaformatter-to-2-10-in-ci-workflo](./quick/260824-vc0-pin-juliaformatter-to-2-10-in-ci-workflo/) |
| 260824-vct | Fix Julia soft-scope bug in the D-06 PF-04 gate scan | 2026-08-25 | d8e8999 | [260824-vct-fix-julia-soft-scope-bug-in-test-stochas](./quick/260824-vct-fix-julia-soft-scope-bug-in-test-stochas/) |
| 260824-vdh | Give the D-11 welfare_gap golden a measured rtol=1e-4 | 2026-08-25 | ff8f71f | [260824-vdh-give-the-d-11-run-stochastic-welfare-gap](./quick/260824-vdh-give-the-d-11-run-stochastic-welfare-gap/) |
| 260824-vxn | Reformat 48 drifted files to pinned JuliaFormatter 2.10.2 (+ docstring rewrap) | 2026-08-25 | 0debac9 | [260824-vxn-reformat-48-drifted-files-under-pinned-j](./quick/260824-vxn-reformat-48-drifted-files-under-pinned-j/) |
| 260825-eme | Reset DSO-OPT conditioning ladder before the final solve (published solve runs at as-built baseline) | 2026-08-25 | d099821 | [260825-eme-reset-ladder-attributes-before-the-final](./quick/260825-eme-reset-ladder-attributes-before-the-final/) |
| 260825-w58 | Add formatter content-loss guard to the CI format job (if: always()) | 2026-08-26 | 3ba4b6f | [260825-w58-add-formatter-content-loss-guard-to-the-](./quick/260825-w58-add-formatter-content-loss-guard-to-the-/) |
| 260825-w5a | Retire the no-op AdmmRetryFixtures test-level retry wrapper (3 call sites) | 2026-08-26 | 5725f7f | [260825-w5a-retire-or-repair-the-no-op-admmretryfixt](./quick/260825-w5a-retire-or-repair-the-no-op-admmretryfixt/) |
| 260826-0y4 | Fix the vacuous `caught` soft-scope gate in INT-03; record detection method | 2026-08-26 | 79c1107 | [260826-0y4-fix-vacuous-caught-assertion-soft-scope-](./quick/260826-0y4-fix-vacuous-caught-assertion-soft-scope-/) |
| 260825-w5b | Add IEEE-13 ADMM knife-edge canary (pinned iters/welfare, ladder reported) | 2026-08-26 | 2648dfb | [260825-w5b-add-ieee-13-admm-knife-edge-canary-test](./quick/260825-w5b-add-ieee-13-admm-knife-edge-canary-test/) |
| 260826-8gb | Document the ADMM conditioning ladder + knife-edge and the CI docs-integrity guard in the Documenter site | 2026-08-26 | 362e745 | [260826-8gb-document-the-admm-conditioning-ladder-an](./quick/260826-8gb-document-the-admm-conditioning-ladder-an/) |
| 260826-cjh | Replace the fragile `iters >= 50` load-test bound with an intent-shaped structural floor (measured spread 47-66) | 2026-08-26 | c2b95a6 | [260826-cjh-replace-the-fragile-iters-50-bound-in-th](./quick/260826-cjh-replace-the-fragile-iters-50-bound-in-th/) |
| 261008-aeg | Close v4.0 re-audit tech debt (socp_gap_report hybrid floor, persisted MPC/stochastic status, NaN refusal text, ladder-restore test) | 2026-10-08 | ec1403e | [261008-aeg-close-v4-0-re-audit-tech-debt](./quick/261008-aeg-close-v4-0-re-audit-tech-debt/) |
| 261008-clo | Fix FRAMEWORK_GUIDE and compare_default_stochastic writeup review findings (DLMP cone/drop names, 3.37 dual, copy-tightness wording, MPC knobs; stale numbers, planning IDs) | 2026-10-08 | bb257cb | [261008-clo-fix-guide-and-compare-writeup-review-fin](./quick/261008-clo-fix-guide-and-compare-writeup-review-fin/) |
| 261008-duh | Update README to reflect the v4.0 project stage | 2026-10-08 | 806d527 | [261008-duh-update-readme-to-reflect-v4-0-project-st](./quick/261008-duh-update-readme-to-reflect-v4-0-project-st/) |
| 261008-tu1 | 6-node hybrid SDP-SOCP T&D case study backing the draft convexification paper (baseline, AC-OPF check, TSO-DSO ADMM + rho/eps sweeps, congestion, inexact regimes) | 2026-10-09 | 6963b0f | [261008-tu1-td-hybrid-6node-paper-case-study](./quick/261008-tu1-td-hybrid-6node-paper-case-study/) |
| 261107-qzn | Re-document the default ConvexBranchFlow exactness copy as a per-branch inner approximation (not Gan–Low OPF-m, not exact by theorem); fix stale relaxation/sign wording (debug lindistflow-vmax-reverse-flow, Option A) | 2026-11-07 | 880e34d | [261107-qzn-re-document-default-convexbranchflow-exa](./quick/261107-qzn-re-document-default-convexbranchflow-exa/) |
| 26 | 20 | - | - |
| 27 | 9 | - | - |
| 28 | 6 | - | - |
| 29 | 4 | - | - |
| 30 | 6 | - | - |
| 32 | 7 | - | - |
| 33 | 11 | - | - |
| 34 | 12 | - | - |
| 35 | 5 | - | - |
| 36 | 22 | - | - |
| 37 | 13 | - | - |
| 38 | 10 | - | - |
| 39 | 5 | - | - |
| 40 | 6 | - | - |
| 41 | 4 | - | - |
| 42 | 6 | - | - |
| 43 | 5 | - | - |
| 44 | 7 | - | - |
| 45 | 7 | - | - |
| 46 | 5 | - | - |
| 47 | 3 | - | - |

**Recent Trend:**

- Last 5 plans: —
- Trend: —

*Updated after each plan completion*
| Phase 29 P01 | 25min | 2 tasks | 5 files |
| Phase 29 P02 | 25min | 2 tasks | 2 files |
| Phase 29 P04 | 33min | 2 tasks | 1 files |
| Phase 29 P03 | 90min | 2 tasks | 2 files |
| Phase 30 P01 | 55min | 3 tasks | 6 files |
| Phase 30 P02 | 75min | 3 tasks | 5 files |
| Phase 30 P04 | 95min | 3 tasks | 5 files |
| Phase 30 P05 | 50min | 2 tasks | 2 files |
| Phase 30 P06 | 15min | 2 tasks | 1 files |
| Phase 31 P01 | 100min | 1 tasks | 2 files |
| Phase 31 P04 | 95min | 2 tasks | 3 files |
| Phase 31 P05 | 20min | 2 tasks | 8 files |
| Phase 31 P06 | 35min | 2 tasks | 1 files |
| Phase 35 P02 | 40m | 3 tasks | 4 files |
| Phase 35 P05 | ~1h (+27m suite) | 3 tasks | 7 files |
| Phase 38 P01 | 10min | 2 tasks | 3 files |
| Phase 38 P02 | 45min | 3 tasks | 3 files |
| Phase 38 P04 | 50min | 3 tasks | 7 files |
| Phase 38 P05 | 40min | 2 tasks | 15 files |
| Phase 38 P06 | 15min | 2 tasks | 3 files |
| Phase 38 P09 | 30min | 2 tasks | 1 files |
| Phase 38 P10 | 80min | 3 tasks | 2 files |
| Phase 39 P01 | 9min | 2 tasks | 4 files |
| Phase 39 P03 | 37min | 2 tasks | 6 files |
| Phase 39 P02 | 35min | 3 tasks | 3 files |
| Phase 39 P04 | 40min | 3 tasks | 5 files |
| Phase 39 P05 | 51min | 3 tasks | 21 files |
| Phase 40 P01 | 29min | 3 tasks | 3 files |
| Phase 40 P02 | 74min | 2 tasks | 7 files |
| Phase 40 P03 | 32min | 2 tasks | 5 files |
| Phase 40 P04 | 52min | 2 tasks | 4 files |
| Phase 40 P05 | 31min | 2 tasks | 6 files |
| Phase 40 P06 | ~1h55m (incl. operator pause) | 3 tasks | 6 files |
| Phase 41 P01 | 27min | 3 tasks | 5 files |
| Phase 41 P04 | ~2h05m | 3 tasks | 12 files |
| Phase 43 P02 | 75min | 3 tasks | 10 files |
| Phase 43 P04 | 45min | 3 tasks | 4 files |
| Phase 44 P02 | 75min | 3 tasks | 7 files |
| Phase 44 P04 | 110min | 2 tasks | 9 files |
| Phase 44 P03 | 2h | 3 tasks | 6 files |
| Phase 44 P05 | 2h | 2 tasks | 4 files |
| Phase 44 P06 | 1h | 2 tasks | 3 files |
| Phase 44 P07 | 180m | 3 tasks | 9 files |
| Phase 45 P01 | 18min | 2 tasks | 7 files |
| Phase 45 P02 | 24min | 2 tasks | 7 files |
| Phase 45 P03 | 35min | 2 tasks | 4 files |
| Phase 45 P04 | 27min | 2 tasks | 5 files |
| Phase 45 P05 | 28min | 2 tasks | 4 files |
| Phase 45 P06 | 36min | 2 tasks | 6 files |
| Phase 45 P07 | 14min | 2 tasks | 4 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent decisions affecting current work:

- Quick task 260728-co0: found and documented that `THEORY-papers.md`'s N1/N2-to-side paraphrase
  was reversed relative to the PSR primary source (correct reading: N1 = transmission, N2 =
  distributor) — the primary PDF and the `src/planning/` implementation are mutually consistent;
  only the digest's introductory prose had the labels backwards. Documented in
  `docs/writeups/stackelberg_vs_psr_n1n2.typ`'s game-structure section rather than silently
  picking a reading.

- Roadmap (v3.0): Phases derived from the 5 research axes but the MESH axis is SPLIT across two
  phases per the flagged PROJECT.md interdependency — Phase 19 ships 4Q-BESS device + live reactive
  dual-ascent (MESH-04/05, dependency-free, lowest risk) first; Phase 23 ships the meshed topology/
  formulation/certificate (MESH-01/02/03) plus the combined literate page (MESH-06) later, after
  Phase 20 (Overvoltage) establishes the reusable restriction/certificate pattern it reuses.

- Roadmap (v3.0): Phase 20 (Overvoltage) is sequenced before Phase 21 (MPC) — not just before Phase 23
  — because a rolling-horizon window can legitimately drift into the same high-PV overvoltage regime;
  resolving Phase 20 first gives MPC a defined fallback instead of an undefined catch-and-continue.

- Roadmap (v3.0): MPC (Phase 21) and Stochastic (Phase 22) are kept as two separate, tightly
  sequenced phases (not merged into one) per the "fine" granularity setting — but their identical
  `Scenario.jl` schema-extension blast radius means both axes' schema diffs should land as one
  coordinated, tightly-reviewed pair rather than two independently-reviewed changes to the same
  schema-fragile, golden-hash-bearing file.

- Roadmap (v3.0): Phase 24 (Integer investment expansion) is sequenced last — structurally
  independent of Phases 19-23 (touches only `src/planning/`) but carries the highest algorithmic
  risk in the milestone (integer-cut correctness, weaker Laporte-Louveaux convergence theory);
  ordering it last keeps the other four validated rungs unblocked while its correctness concerns
  are resolved. Its correctness argument depends on the v2.0 continuous Benders baseline
  (PVAL-02..04 goldens) staying stable to diff against.

- Roadmap (v3.0): All 22 v3.0 REQ-IDs mapped 1:1 to exactly one of Phases 19-24 — full coverage,
  no orphans. See REQUIREMENTS.md Traceability table.

- Roadmap (v2.1): Phases derived 1:1 from the research SUMMARY.md's dependency-ordered 4-phase
  structure — Phase 15 (AC-exactness oracle) and Phase 16 (reactive-μ consensus) are code-independent
  of each other, sequenced 15-then-16 because Phase 16 is the more invasive change to an
  already-shipped/cross-validated ADMM path and its goldens need re-validation before Phases 17-18
  build on `admm/`.

- Roadmap (v2.1): Phase 18 (directional thesis reproduction) is the only phase with a genuine
  hard dependency — strictly depends on Phase 16 (reactive pricing) + Phase 17 (real impedances)
  both landing, since the thesis's voltage-driven Case B result is not credible on synthetic
  impedances or without priced reactive power.

- [Phase 29]: Measured SOS1 bounds must include both named-constraint duals AND variable-bound reduced costs -- the research's illustrative probe (named-constraint duals only) silently underestimates on a fixture whose follower optimum is a degenerate corner at both probe extremes
- [Phase 29]: Phase 29 P02: BILEV_GAP_FLOOR derived as 10x the production MILP's measured mip_feasibility_tolerance=1e-9 (never as a fraction of the observed bilevel-vs-joint gap); stacked JULIA_LOAD_PATH="test:.:@stdlib" verification idiom resolves both main-env TSODSO and test-only BilevelJuMP/Ipopt without Pkg.develop mutation
- [Phase 29]: Phase 29 P04 (BILEV-02 BLOCKER-1): closed the fixture-adequacy gap with a second, non-degenerate (q_op=1.0) interior certification fixture in test/test_planning_certification_bilevel_interior.jl, self-contained (no edits to test/fixtures_planning.jl); GAP_FLOOR_INTERIOR/Z_GAP_FLOOR_INTERIOR set to 1e-6 (looser than plan 29-02's 1e-8) from this fixture's own measured cross-solver (HiGHS-MILP-KKT vs Clarabel-QP) residual ~3.7e-5
- [Phase 29]: P03 (phase close): audit_goldens.py scoped --base to the recorded Phase-28 close commit (3d4beb0), isolating exactly what Phase 29 changed; zero flagged golden moves across the whole phase at both pre-review (990b51c) and post-review (a5e9900) HEADs
- [Phase 29]: P03 close: full suite certified 30871/0/0/5 (+168 over Phase-28's 30703/0/0/5, fully attributed: +166 bilevel test files incl. a 3-iteration code-review hardening cycle, +2 PVAL-04 build_bilevel_kkt registration); zero goldens re-pinned, zero worktree contamination
- [Phase 30-01]: Feasibility-cut gradient sign empirically re-derived as u=+dual.(pin) (un-negated), opposite convention from solve_planning_oracle!'s own pi -- verified against the full measured feasible/infeasible map on ieee13_modified()
- [Phase 30-01]: Voltage-infeasible fixture uses a thermally-widened (smax=90) IEEE-13 variant with an ample-battery population, not the unmodified feeder -- thermal always binds first as z grows on the real feeder
- [Phase 30]: ALPHA_LB_MARGIN=ALPHA_LB_REJECTION_TOL=1e-6, measured on the toy two-bus/ToyElasticDevice fixture at T=1 — Single shared probe sufficient: oracle gap ~2.85e-9, follower gap 0.0; max(1e-6,10*gap) dominated by the floor
- [Phase 30]: Repo-wide T>1 alpha-bound audit (test/ and src/) found no previously-unknown invalid bound — Only T>1 site is test_planning_hardening.jl's T=8 fixture (alpha_op_lb=-50.0), already fixed in-repo and accepted by the new derivation formula
- [Phase 30]: Phase 30-04: genuine-infeasibility routing (BILEV-04a) is unconditional regardless of inexact_policy; only the exactness-class throw is policy-dispatched
- [Phase 30]: Phase 30-04: :reject's deterministic stall confirmed empirically (no cut appended on a rejected trial => identical master LP re-proposes the same trial forever) -- accepted per T-30-09, not engineered around
- [Phase 30]: Phase 30-04: W2 overhead measured -- derive_alpha_op_lb ~13.1ms vs ~695.5ms full solve_stackelberg! best-response (~1.9%) on the toy two-bus fixture, now paid unconditionally through every solve_stackelberg!/run_nash! best-response; carried to Phase 31 FINDINGS
- [Phase 30]: Extended the BILEV-03 cross-check tolerance formula to a THIRD source (Benders loop's own converged |UB-LB| absolute gap) beyond the two solver-precision duality gaps the plan named — found necessary by direct measurement (the two-source formula fails the cross-check by ~53x).
- [Phase 30]: T=24 Literate IEEE-13 demonstration tightens follower/master investment-ceiling kwargs vs the T=4 headline test, after a live probe found the T=4-scale kwargs throw a genuine assert_battery_complementarity! violation under the full 24-hour price swing.
- [Phase 30]: Phase 30-06: golden-audit base corrected to the TRUE Phase-29 close commit e5dc782 (not the plan's own flawed tail-1-grep result 990b51c, an intermediate Phase-29 commit) -- exit 0, zero flagged moves, re-confirmed after the post-handoff code review
- [Phase 30]: Phase 30 certified complete: 31091 pass / 0 fail / 0 error / 5 broken (+220 over Phase-29 baseline, zero new broken); 3-iteration code review left 3 open Laporte-Louveaux integer-recourse warnings (unconfirmed ALMOST_INFEASIBLE handling, unenforced Q_nu>=L cut precondition, unwidened convergence certificate under accepted bound slack), carried forward as Phase 31/BILEV-07 input
- [Phase 31-01]: WR-01 (confirmed ALMOST_INFEASIBLE via feas_oracle) fixed and committed (986aa4b); WR-03 (widen convergence certificate by _accepted_lb_slack) NOT implemented — the plan's directed fix (30-REVIEW.md Option B) breaks pre-existing pinned Benders goldens (test_planning_benders.jl flagship N=1 case) because build_master's WR-05 lb_slack (~2e-6) already exceeds the project's standard tol=1e-6 for ANY explicit-bound solve_stackelberg! call, not just near-the-edge bounds; reverted rather than move a golden or touch master.jl (Option A's fix) outside this plan's file scope -- recommended as follow-up (candidate 31-02)
- [Phase 31-04]: run_nash! integer kwarg: fresh build_master_integer per best response via solve_stackelberg!'s master= keyword; exact-binary-state Dict cycle detection (never tolerance); found+fixed a Rule-1 bug in solve_follower!(::DistributorView) -- a confirmed MOI.INFEASIBLE without a Farkas ray was previously an unrecoverable error, now returns feasible=false (v=NaN,u=NaN) since corner_recourse's own ternary search only reads .feasible
- [Phase 31]: 31-05 docs refresh: integer-extension deviation documented as two independent axes (target variable y_inv/N2 vs x_inv/N1; mechanism Laporte-Louveaux vs Lagrangian relaxation)
- [Phase 31]: User force-added (git add -f) the two refreshed writeup PDFs despite the project-wide .gitignore convention (track .typ source, regenerate PDF); .gitignore itself left untouched
- [Phase 31]: 31-06 (phase close): golden-move audit exit 0 (base 36e3c1e); consolidated 31-FINDINGS.md; orchestrator certified full suite 31190/0/0/5 (+99 over Phase-30, zero regressions, zero new broken); post-certification code review found 2 OPEN critical findings (CR-01 integer cycle-detection false positive, CR-02 vacuous VE selection on the shipped interior-cap fixture) -- user stopped autonomous mode before a fix round, so phase is test-certified but explicitly NOT marked verified **(SUPERSEDED: CR-01/CR-02 fixed 2026-10-03 -- see Blockers/Concerns below)**
- [Phase 35]: 35-02: harness ADMM gate = hybrid floor; --admm-atol finite only; Inf only in labelled DIAGNOSTIC_BYPASS
- [Phase 38]: 38-01: _socp_cone_check is the single non-throwing cone-exactness kernel; assert_socp_exact! delegates to it (verdict/message/return unchanged)
- [Phase 38]: 38-02: MPC first tier = _socp_cone_check(o.ctx).maxratio (hybrid floor); shortfall-fixture t=4 escalation on 1.12.7 accepted as a measured explained move (no test asserts it); happy-path worst ratio 0.938 kept, tau not raised
- [Phase 38]: 38-09: guide model-text fixes carry "(Changed in vX.Y: ...)" notes; 5.1 derivation kept (thesis-literal) with one corrective paragraph; gate constants written as math, not internal names
- [Phase 38]: Phase 38 gate: 1.12.5 Pass 32304 / 1.12.7 Pass 32299 (0/0/Broken 5) = Phase 37 baseline + 80, every unit itemized in 38-FINAL-GATES.md; count-sets all=517 fast=480 slow=37 files=99
- [Phase 38]: Phase 38: on 1.12.7 the MPC shortfall fixture (scenario B, t=4) escalates to the restricted tier under the hybrid floor (ratio 1.165); re-price only, no asserted value moves; documented explained move
- [Phase 39-01]: Spike 005 verdict PASS — threaded @spawn Clarabel solves bitwise-equal to serial on the 10-aggregator IEEE-13 fixture under the production configuration (julia -t 4, BLAS.set_num_threads(1), MOI.NumberOfThreads()=1, Clarabel 0.11.1/JuMP 1.30.1); PAR-02 gate artifact complete
- [Phase 39-01]: direct_model settled — constructs on JuMP 1.30.1 but fails at first @variable with MathOptInterface.AddVariableNotAllowed (refines factory.jl's 2026-07-18 note; Clarabel stays copy_to-only; ADMM build-once/set_objective_coefficient loop impossible on a direct model)
- [Phase 39-01]: negative-control design fact — a 1-ulp (+eps()) coupling-price perturbation is solver-absorbed (bit-identical output); the comparator proof needed eps()*2^1, recorded as data in sweep.csv
- [Phase 39-03]: PAR-04 provenance keys julia_threads/blas_threads land as process-level additives beside :julia_version in result_to_dict (live-measured at save time, every strategy, never missing); executor-blind identity pinned by test — _scenario_identity record dict carries no executor keys, :admm Scenario ==/hash/filename scenario-pure — D-10 live measurement; golden policy: no filename or identity churn
- [Phase 39-03]: LinearAlgebra stdlib declared in root Project.toml (+compat 1, Manifest-v1.12 deps array) and as a direct test-env dep — Julia 1.12 loads stdlibs as regular packages and hard-errored on the undeclared use; Pkg.add stripped test/Project.toml's [compat] comment block, restored verbatim — matches the existing SparseArrays declaration convention
- [Phase 39]: threaded executor landed as planned — split step in admm_phases.jl (_agr_solve_step! serves mid-loop AND certify AGR re-solves), no new module; BLAS pin ownership split: solve_admm.jl finally restores, helper sets BLAS=1+MOI pins once per call; -t 2 smoke bitwise-equal to serial (iters 56, welfare -4823.66604824162)
- [Phase 39]: Rule-1 fix from the -t 2 smoke — spawn comprehension's has_4q index gated on final (mid-loop passes has_4q_by_bus = nothing); plan's single-line call-site greps replaced by semantic verification (pinned JuliaFormatter 92-col reflows both calls multi-line); anti-pattern greps (zero @sync/threadid()) pass literally
- [Phase 39-04]: PAR-02 proven behaviorally — threaded == serial BITWISE at -t 4 on the 10-aggregator minimal scenario (both legs iters 56 / welfare -4823.66604824162; traces, welfare, dadp and all four additive keys literal ==; isequal only for the NaN-bearing exact_maxgap); guard item 1-thread-safe
- [Phase 39-04]: PAR-03 proven — CertificateError (atol_exact=1e-30), ConvergenceError (maxiter=1) and poisoned-task (contradictory pag constraint → INFEASIBLE → SolveFailedError) legs all type+message parity across executors, never TaskFailedException/CompositeException; battery/4Q bus-naming poisons probed UNREACHABLE (PV-limited charge bound, thesis 3.7/A6, makes forced co-charge infeasible before any certificate fires)
- [Phase 39-04]: PAR-05 additive keys land (agr_dispatch/agr_utility/agr_import/agr_prices, trailing on the converged path); agr_prices[j] == dadp row pinned by test; agr_import keyed to the SHARED root frontier profile (st.p_import is network-level — no per-bus decomposition exists); canary-after-parallel proven under the DANGEROUS ordering via a scratch same-process driver (committed combined command's walk order puts the canary FIRST — measured fact, recorded in 39-04-SUMMARY)
- [Phase 39-05]: SCALE-06 T=10 attribution — anchor delta 4.339 GiB (CertificateError iters=8, ratio 568.95 reproduced exactly); components: AgrOpt builds +1.724, first iterate +1.370, per-iterate +0.318 (~0.045 GiB/iter — per-hour DSO solver-state hypothesis refuted as dominant), certify −0.100; Σ 3.720±0.237, residual 0.620±0.237 GiB. T=24 full run earlyoom-killed at the anchor (recorded evidence, no retry); build-only run: +0.922/+4.024 GiB (~2.3× T=10 for 2.4× T — the models scale with T); loop attribution honestly NOT ESTABLISHED
- [Phase ?]: Per-house calibration (A1): :case_a_784 divides :default scales by houses-per-bus — bus aggregates stay at the validated solve regime
- [Phase ?]: Rebuild reproducibility for device structs asserted structurally (Vector fields make default == reference-true); anti-Pitfall-2 threshold pinned with measured pv-path entropy rationale
- [Phase 40]: rho sourced from ADMM().rho at every solve_admm call site (required kwarg; executor default shared identically — the locked no-re-tuning config)
- [Phase 40]: Full-population ADMM certificate refusal (battery complementarity, ~1e-12 band at per-house-divided battery scale) recorded as data in results/case_a_population/*.csv — escalation signal for 40-03, never tuned away
- [Phase 40]: POP-05 measured: ADMM iters 2,4,5,5,91,80 across 10..784 houses (blow-up lands between 390-584 houses); threads sweep 1.44x at -t 4 (593.4s serial / 410.8s parallel), modest positive speedup
- [Phase 40]: Plan 40-03: agreement band NOT pinned — ADMM at executor defaults refused at the battery-complementarity certificate (no certified agreement point); gate-then-golden forbids invented constants, so the missing pin is a loud tracked skip citing agreement.csv
- [Phase 40]: Plan 40-03: centralized 784-house leg — default optimizer refused kind=:socp_exact (research Pitfall 4); SOLVER tightened tol_gap 1e-10, gates untouched, path recorded in agreement.csv centralized_optimizer; welfare -378163.58894571784
- [Phase 40]: Plan 40-03: dual-sign anchor re-derived for the full population — positive-price invariant falsifies on solver noise at the ZERO price floor of midday PV saturation (16/240 elements in [-1.9893e-6, -1e-7]); pinned as noise-band 1.99e-5 (10x measured deepest) + congestion-hour positivity
- [Phase 40]: Phase 40 gap closure: POP-04 closed by measurement — bounded solver-precision ladder certified the 784-house ADMM point at rung gap_1e-10 (through solve_admm agr_optimizer); band pinned gate-then-golden from agreement.csv (welfare rtol 6.217147850629488e-7, price atol/rtol 1.7819846607479022 = 10x observed deltas floored at solver noise); tracked skip lifted, allowance deleted; src/ byte-identical
- [Phase 41-04]: the FIT leg on the congestion-calibrated IEEE-13 fixtures is genuinely PRIMAL_INFEASIBLE — the batteryless (A4) FIT dispatch cannot clear the head-branch thermal rating; attributed by probe 2026-10-26 (lifting ONLY the head smax to SMAX_NO_LIMIT makes fit_baseline converge: welfare -4822.1488652716525, SITE-2 LOCALLY_SOLVED); recorded as honest status rows, never dropped
- [Phase 41-04]: seed-42 default population's centralized run is refused at the battery-complementarity certificate (bus 5, t=16, product 5.78648310574336e-8 vs tau*Pmax^2 6.25e-9) — recorded as an (run) status row; the ieee13-ground smoke mode pins the ground-fixture regression seed 20260718 (thesis seed 42 stays locked on case-a-784)
- [Phase 41-04]: the case-a-784 ADMM leg at executor defaults (rho=100, no tol changes) converged at iters=80 and was refused at the final battery-complementarity certificate — the Phase-40 measured precedent reproduced; the status row IS the committed artifact (tariff_comparison.csv), per-tariff 784 rows honestly absent (no certified run to settle)
- [Phase 43]: 43-02: TAU_EV=2e-7 measured (floor 1.75e-8 of Pmax^2); check_ev default false, final-only under ADMM — measured provenance
- [Phase 43]: SmartInverterPV crossval bands pinned at measured maxima; OFF/CERTIFIED fail loud so routing proof uses LIVE no-slack :balance_q
- [Phase 44]: [44-02] Wedge added in solve_welfare from ctx.meta[:agg_net] (local objective only), not via Aggregator.contribute!; welfare return is SOCIAL on actor path
- [Phase 44]: [44-04] Behavioural baseline is a per-device FIT flat-price solve (not fit_baseline); tie-break 1e-6 measured; storage wrapped only with include_storage
- [Phase ?]: [44-03] DsoOpt gets no new field; slot_bus in ctx.meta[:slot_bus]; AdmmState.slot_bus trailing with 18-arg constructor; _force_slot_path test seam
- [Phase 44]: 44-05: published per-bus DADP/mu_q row is the primary slot (slot id == bus); slot additive keys only on shared-bus runs; slot_lambda_agree reported, never thrown
- [Phase 44]: 44-06: WelfareObjective portfolios emit no actor wedge rows; centralized actor_wedge_rows takes the aggregators vector; adapters sum per bus
- [Phase 44-07]: Behavioural dW is relative to unwrapped W_ref and reported with sign; impossible_dW applies only to wedge block; 8 pre-phase JET reports recorded in justified groups
- [Phase 45]: P01: default compare_tariffs/ledger fence captured at ea30313 with src clean; 5 goldens gated on Julia 1.12.5, never re-pinned
- [Phase 45]: P01: FlexMarket keyword constructor type-checks (ArgumentError, Bool rejected) and stores beta -0.0 as 0.0; _flex_row_name injective over the 36-element grid
- [Phase 45]: Absent flex bid blocks store width 0.0 and price 0.0 (never NaN); V0 = NaN only when the baseline solve fails — stage-2 pseudo-device multiplies prices by bounded variables; a NaN would poison the objective
- [Phase 45]: A failed bid probe drops its block and the next secant spans from the last good point; probes never throw — keeps the offered quantity, honours the status-gate honesty policy
- [Phase 45]: 45-03: FlexBidDevice creates JuMP variables only for offered blocks, so all-zero bids give Δ == 0 exactly — avoids degenerate [0,0] IPM bounds; the zero-width test asserts ==
- [Phase 45]: 45-03: congested hour iff max_j(|congestion|+|drop|)/λ₀[t] > κ = 1e-2, robustness interval [kappa_lo, kappa_hi) reported — measured about [1e-9, 0.09) on the tight fixture; the β rows in 45-04 use it
- [Phase 45]: 45-03: delivery weight w = 10·max(max|π|, max λ₀, max|price|) is fixed; a 10w re-delivery only reports shortfall_10w_total — an L1 exact penalty needs w above every tracking multiplier; w and 10w nets agree within 1.26e-10
- [Phase 45]: clear_flex_market settles one physics record on the shared ledger; payment rule and β build rows only, so physics is == across them
- [Phase 45]: β/money tests use a peaked market fixture (the flat baseline down-activates the tight fixture's congested hour, so the phantom would be 0); liveness keeps the tight fixture
- [Phase 45]: 45-05: welfare_optimizer conditions the centralized DADP solve and every flex redispatch; with engine = :admm it throws ArgumentError before any solve (flex_market itself is allowed under :admm at the default SOCP optimizer)
- [Phase 45]: 45-05: compare_tariffs flex rows are appended via vcat(...; cols = :union) with 34 FLEX_EXTRA_COLUMNS; physics and AC run once per (baseline_tariff, n_blocks), money per FlexMarket
- [Phase 45]: 45-06: ieee13-ground --flex-market writes only flex_ rows after a bitwise CSV-round-trip check of the in-run dadp row; base rows never back-filled; run_wall_s only on the new paths
- [Phase 45]: 45-06: IEEE-13 TOU-baseline flex redispatch is ALMOST_OPTIMAL at the default optimizer, recorded as error:SolveFailedError rows (never re-tuned); IEEE-123 beta overpayment is 0.0 (the one congested hour is reverse-flow export)
- [Phase 45]: 45-07: flex_market page derives the flat level as tariff_on_activation/(up-down) and mean λ₀ from the script's own generators; the CSV has no run-date column, so provenance columns are printed instead
- [Phase 45]: 45-07: api.md export gap closed (actors, EV, HeatPump, SmartInverterPV, Behavioural, complementarity_ev); reduced checkdocs passes, negative control on the pre-edit api.md fails with 15 missing docstrings

### Roadmap Evolution

- Phase 38 added 2026-10-07: Close v4.0 Audit Gaps (MPC first-tier certificate on the hybrid
  exactness floor, orphan ADMM timeout test, stale prose) after the milestone audit found gaps.

- Roadmap (v4.0) added 2026-09-28: 12 phases (26-37), continuing numbering from v3.0's Phase 25.
  All 37 v4.0 REQ-IDs (FIX-01..11, BILEV-01..08, ARCH-01..10, HYG-01..08) mapped 1:1 to exactly one
  phase — full coverage, no orphans. See REQUIREMENTS.md Traceability table.

  Sequencing (user-approved): Correctness -> Planning depth -> Architecture -> Hygiene.

  - FIX-01 (thesis 3.43 verdict) precedes FIX-02 within Phase 26; FIX-11 (goldens/repro
    restatement) is its own capstone Phase 28, strictly after all other FIX items land.

  - FIX-06 (integer LL T>1 fix) sits in Phase 27 with the pricing/certificate fixes — a
    planning-code fix kept in the correctness track because it must precede BILEV-07 (Phase 31).

  - BILEV-03/04/05 (Phase 30) depend on the corrected network model (FIX-01..03, Phase 26).
    BILEV-01/02 (Phase 29, genuine bilevel) is sequenced before Phase 30 as a distinct concern.
    BILEV-08 (docs refresh) closes out Phase 31, the last planning-depth phase.

  - ARCH-01/02 (Phase 32) is one coherent declarative-Scenario phase. ARCH-05 precedes ARCH-06
    within Phase 34 (solve_admm split before meshed+live-reactive composition). ARCH-10
    (Phase 35) runs after all architecture refactors (Phases 32-34).

  - [Phase 35-05]: ARCH-10 Complete. ADMM gate defaults to hybrid floor; IEEE-8500 d=0.1 T=10 refused (ratio 568.95, genuine); memory wall between d=0.1 and 0.25 at T=24. Stale --quick golden re-pinned 137258/274570 (cause: P26 cfa7e6e soc T+1, 30f53e4 smax_rev). Phase-gate suite 32157/0/0/5.

  - HYG-01..03/07 (Phase 36, code/export cleanup) is sequenced after every refactor phase so
    comment/dead-code cleanup isn't redone; HYG-04..06/08 (Phase 37, test infra & repo hygiene)
    is kept as a separate phase per the user's split.

  - Absorbed into v4.0 (removed from ROADMAP.md's Deferred notes): SCALE-STRETCH -> ARCH-10,
    Phase-18 `fit_baseline` convergence -> FIX-09, MESH-06 composition -> ARCH-06, integer N>1
    Nash -> BILEV-07.

- Phase 25 added 2026-08-20: IEEE-8500 Scale Benchmark. Requirements SCALE-01..05 added to
  REQUIREMENTS.md (v3.0 now 27 requirements, all mapped). User-chosen scope: scalability benchmark
  (not a pricing case study), **full MV + LV secondary** (not MV-only), landed as a v3.0 phase.
  Structurally independent of Phase 24 — either order, or parallel.

  Scoping already done at add time (feed this to /gsd-discuss-phase 25, do not re-derive):

  - Source data is public and available: `dss-extensions/electricdss-tst`,
    `Version8/Distrib/IEEETestCases/8500-Node/`. The feeder ships its own **balanced load case**
    `Master.dss`, which matches the standing balanced-positive-sequence project scope — no
    unbalanced-to-balanced conversion needed.

  - `Master.dss` redirects `LoadXfmrCodes.dss` and comments out `LoadXfmrs.dss` because
    `LoadXfmrCodes.dss` contains BOTH the 9 XfmrCodes AND all 1177 service-transformer instances.
    The balanced case is fully connected: MV `L*` -> center-tap service xfmr -> `X*` LV -> triplex
    -> `SX*` load bus. Do not conclude the secondaries are disconnected.

  - Inventory: ~2526 MV line records, 1177 triplex secondaries, 1177 balanced loads (0.208 kV,
    pf 0.97), 1177 service transformers (9 XfmrCode sizes, 5-100 kVA, Xhl~2.04%, %Rs=[0.6 1.2 1.2]),
    4 capacitor banks (3x300 + 400 + 900 kvar), 3 single-phase FEEDER_REG regulators + substation
    115/12.47 kV transformer. Impedances are Ohm matrices in `LineCodes2.DSS` (units=km) —
    Fortescue-reducible by the same method as `scripts/reduce_ieee123_impedances.jl`.

  - "8500-node" counts per-phase nodes. After positive-sequence collapse expect **~4.9k buses**, not
    8500. Same IN-02 naming caveat already carried by `ieee13.jl`/`ieee123.jl`.
  - Two known scope risks, both load-bearing for the plan: (a) **no shunt/capacitor support exists
    anywhere in `src/`** — the 4 cap banks need fixed-Q injection or a documented omission;
    (b) **`IMPEDANCE_PU_MAX = 5.0`** (`src/units/PerUnit.jl:58`) will be crowded — a 5 kVA service
    transformer at Xhl=2.04% is ~4.1 pu on a 1 MVA base before %Rs, while 0.001 km MV stubs sit at
    ~1e-5 pu. That ~6-orders-of-magnitude spread, not raw bus count, is the suspected conditioning
    wall, which makes the `S_base` choice a real decision rather than a formality.

  - `Feeder`/`Branch` store per-unit only, so multi-voltage-base ingestion needs no core struct
    change — just the right `PerUnitBase` per voltage level at ingestion time.

### Pending Todos

Open todos in `.planning/todos/pending/` (updated 2026-12-31 at the v5.0 merge into main):
- `2026-10-06-fit-baseline-almost-optimal-julia-1-12-7.md`
- `2026-10-06-investigate-demo-seed-42-battery-complementarity.md`
- `2026-11-02-ev-overnight-cyclic-soc-model.md`
- `2026-11-03-actor-delta-w-in-result.md`
- `2026-11-06-ieee8500-point-script-rerun-hardening.md`
- `2026-11-06-v5-integration-check-backlog.md`

The fit_baseline ALMOST_OPTIMAL status is also observed on Julia 1.11.9 (2026-12-30).

### Blockers/Concerns

- [v4.0 Phase 31 — RESOLVED 2026-10-03, `31-FINDINGS.md` "Post-review fix cycle" / `31-REVIEW.md`]:
  the two critical findings that blocked verification are fixed — CR-01 integer cycle detection now
  keys on the full committed state (binaries + (z, x_inv) within ω·tol_outer/2) and requires a
  strictly non-decreasing residual (live damped ω=0.5 run converges; sign-flipping −0.9 history not
  flagged); CR-02 VE non-uniqueness on the symmetric fixture documented (VE = whole split segment,
  GNE set strictly larger incl. free-riding equilibria) plus a new asymmetric fixture
  (`c_inv=[1.0,1.4]`) with a unique hand-derived VE `x_inv=(0.7,0)`, `z=(0.7,0.7)`. WR-01..WR-06
  fixed. Open (info only): docstring/writeup precision — "residual strictly decreases" holds for
  potential games only; free-riding range should read `p ∈ [0, 0.5)`; the writeup's "não ciclam"
  sentence omits the ties caveat. Human full read of the two writeup PDFs still pending.

- [v4.0 Phase 28 restatement — `.planning/phases/28-goldens-re-derivation-thesis-reproduction-restatement/28-RESTATEMENT-SUMMARY.md`]:
  every golden moved in Phases 26–27 is attributed (audit script: 13 attributed / 1 allowlisted / 0
  unattributed). REPRO-01 DSO-surplus sign flip STILL reproduces; fit_dso ≈−196.22→≈−286.11;
  aggregate welfare gap ≈+0.045%→≈+0.263% (thesis +25% magnitude still NOT reproduced); stability
  flake 13/20→1/20, sign-flip survival 2/5→5/5 (v2.1 "knife-edge-fragile" no longer holds).
  EXACT-04: gate-1 (cone) exact under both copies; gate-2 (AC dispatch) inexact under default
  (restriction suboptimality), exact under thesis_literal. Default NOT unconditionally cone-exact
  (3/150 high-PV sweep points). MPC: 3/19 settled hours genuinely overload thermally.

- [v4.0 Phase 27 findings — full text in `.planning/phases/27-integer-planning-pricing-certificate-correctness/27-FINDINGS.md`]:
  (1) Exactness gate is now a HYBRID per-branch floor `atol_b = max(τ_solver=2e-7, ε·ref_b)`, ε=1e-9
  (pure relative floor was infeasible: WR-01 needs ε<5e-8, IEEE-13 ground ≳5e-5). Margins only ~2.4x;
  IEEE-8500 NOT swept — re-measure in Phase 35. At DEFAULT Clarabel tol_gap the gate's detectability
  floor is solver precision (~1e-6): several fixtures now carry measured tighter tol_gap.
  (2) Fixed-dispatch SOCP re-solves (MPC truth import, FIT SITE-2 AC-PF) are STRUCTURALLY inexact (loss
  current free; gap 211 on REPRO-01, 18/20 MPC seeds). Both now settle via AC power flow, PHYSICS ONLY
  (`ACPowerFlow(; limits=false)`), limit violations reported as diagnostics. Realized MPC dispatch under
  5% forecast error genuinely overloads the IEEE-13 head branch (seed=1).
  (3) FIT SITE-3 `ALMOST_OPTIMAL` at tol_gap=1e-10 is a genuine Clarabel conditioning wall (max_iter
  refuted); bounded by measured `FIT_SITE3_ALMOST_GAP_TOL`. Repro population point's SOCP exactness has
  drifted since Phase 18 — Phase 28 must re-check.
  (4) corner_recourse T>1 is a joint Kelley cutting-plane (T=1 byte-identical); pre-existing
  `solve_follower!`/HiGHS certificate-loss fragility logged (F-27-01-2), unscheduled.
  (5) Phase 28 restatement items: MPC realized_welfare/regret semantics changed (docs/literate/
  mpc_rolling_horizon.jl, scripts/demo_mpc_plots.jl); DLMP `loss`/`voltage` → `cone`/`drop` (aliases
  until Phase 36).

- [v4.0 Phase 26 findings — full text in `.planning/phases/26-network-device-model-correctness/26-FINDINGS.md`]:
  (1) The corrected `ConvexBranchFlow` default (Gan–Low copy, v̂ ≥ v) is Gan–Low's *modified* OPF —
  a conservative RESTRICTION on the upper voltage band, exact by theorem (EXACT-04: SOCP −921.754 vs
  AC −921.277, ≈0.05%); the old `thesis_literal=true` copy restricts the LOWER band. Neither is a
  genuine relaxation. The thesis's own eq. 3.43 algebra contradicts its adjacent redundancy claim.
  (2) The v2.1 "SOCP knife-edge under high-PV reverse flow" finding no longer reproduces under the
  default; it still reproduces under `thesis_literal=true` (escalation tests re-forced that way).
  (3) App. C battery: with η < 1 simultaneous charge/discharge is NOT strictly dominated
  ((λ_med − DLMP)(1 − η²) > 0) — affects every PVBattery result; AC oracle now reports instead of
  throwing. BACKLOG (unscheduled): proper complementarity treatment / η-aware re-parametrisation.
  (4) Uniform mesh diamond loses cone exactness once loads draw reactive power (pf 0.95); fixture
  pinned φ = 1.0. (5) Headline goldens moved (IEEE-13 h16 DADP 1.402→0.394, |V₉[16]| 1.0436→1.0360
  farther from thesis, FIT ratio 0.643→0.772, exporter surplus 65.6→47.4) — see
  `26-GOLDEN-AUDIT.md`; restate in Phase 28.

- [v3.0 Phase 23 research flag — RESOLVED 2026-08-10]: `.planning/phases/23-meshed-networks/23-RESEARCH.md`
  resolves the non-radial formulation question: `ConvexBranchFlow`'s existing KCL/v-drop/cone
  constraints are ALREADY graph-generic (verified by direct code read, `src/powerflow/ConvexBranchFlow.jl`) —
  `MeshedFlow` delegates to them near-verbatim (no bus-injection/loop-constraint reformulation
  needed); explicit "cycle/loop consistency" (MESH-02) is realized as the NEW a-posteriori
  angle-recoverability certificate (MESH-03), never a hard convex constraint (angle closure is a
  nonconvex trig identity, cannot be a JuMP constraint on angle-eliminated branch-flow variables —
  matches Farivar-Low's own BFM treatment). The fixture question is also resolved: a live Julia/
  Clarabel spike this session shows a clean, 3-order-of-magnitude separation between a
  uniform-R/X-ratio loop (angle-recoverable, residual ~1e-5) and a heterogeneous-R/X-ratio loop
  (structurally unrecoverable, residual ~1e-3 to 6e-3) on the SAME small topology — the committed
  fixture should toggle impedance profile to exercise BOTH certificate branches (Pitfall 15
  respected: no knife-edge sweep, a qualitative topology choice).

- [v3.0 Phase 24 research flag]: whether standard Benders optimality cuts remain valid at the chosen
  binary-expansion granularity, and whether BilevelJuMP's KKT/SOS1/Fortuny-Amat modes support any
  mixed-integer follower at all, are both open questions the research explicitly could not resolve
  without implementation-time verification — check HiGHS/BilevelJuMP docs directly at Phase 24 start;
  fall back to brute-force enumeration for small-instance validation if BilevelJuMP's modes don't apply.

- [v3.0 Phase 22 flag]: no empirical measurement yet exists of Clarabel's scenario-count ceiling on
  the stochastic extensive form — must be established on IEEE-13/123 fixtures before scaling scenario
  count (Pitfall 11).

- [v3.0 cross-cutting standing bar]: every new mathematical regime in this milestone gets its OWN new
  certificate/gate — never a reused tolerance ("certificate laundering" is the dominant risk flagged
  across Phases 19/20/23/24 in research PITFALLS.md). Byte-identical default paths when new flags are
  off; gate-then-golden ordering; measurement-before-golden for any pinned economic/numeric band;
  honest-finding-as-deliverable if a genuine negative result surfaces.

- [v2.1 Phase 17 unresolved]: whether the real-impedance IEEE-123 case remains voltage-binding after
  the impedance swap is unverified (no real impedance data exists yet) — Phase 17's acceptance
  criteria must include an explicit binding-constraint check and be prepared to re-tune the
  aggregator/PV population if the property doesn't transfer.

- [v2.0 Phase 10 target]: CI-flaky, version-independent, intermittent Clarabel `NUMERICAL_ERROR`
  on the IEEE-13 ADMM solve (root cause: cone-slack numerical sensitivity, per-unit-base
  dependent; never fixed in v1.0) is expected to be AMPLIFIED once new outer loops (rolling-horizon,
  extensive-form scenarios, meshed SOCP) re-solve it repeatedly. Re-measure empirically per phase,
  don't assume prior milestones' rates hold.

- [v2.0, no general guarantee]: Gauss-Seidel Nash diagonalization (Phase 13) has no general
  uniqueness/convergence guarantee — every reported equilibrium must carry a multi-seed/
  multi-order probe (NASH-04); never present one run as "the" equilibrium.

- [carried from v1.0]: thesis welfare-headline figure digitization and `sub_seed` cross-version
  hash stability remain deferred, unaffected by v3.0 scope. See `milestones/v1.0-MILESTONE-AUDIT.md`.

- [v2.1 Phase 18 REFUTED — corrections owed]: the recorded `sign_flip_survives: false` is **wrong**.
  Spikes 002/003 plus quick task 260726-mo7 showed the ±2-5% "population-scale fragility" was a
  solver-tolerance artifact: `assert_socp_exact!`'s `atol = 1e-6` sits at Clarabel's achievable cone
  residual on the 122-branch IEEE-123 feeder at the default `tol_gap = 1e-8`. At `tol_gap = 1e-10`
  `solve_welfare`'s SOCP-exactness gate resolves **5/5** — but see (4): the FULL sign-flip
  confirmation does **not** hold at every point, so the original "5/5 everywhere" wording was
  too strong.
  **Outstanding corrections:** (4) ✅ CLOSED by quick task 260823-gea — golden band re-derived
  and re-pinned: `DSO_BAND_HI` **5.58855710237937 → 7.211125525764296**. The band rule
  `1.5 × max|dso|` ranges over `dso` (from `solve_welfare` + `welfare_accounting`), NOT over
  `fit_baseline`, which yields only `fit_dso` for the sign-flip check. `repro_stability_check.jl`
  had conflated the two — gating the band on all-three-stages success AND discarding `acct.dso`
  as NaN on any `fit_baseline` throw. Both fixed; `dso` is trustworthy at **5/5** swept points
  (2/5 clear all three stages), so the fixed script's own `RECOMMENDED BAND:` line now reads
  `1.5 × 4.807417 = 7.211125525764296`. Numerically the long-flagged "7.211", but reached by
  this decoupling argument rather than the refuted "sweep solves 5/5 everywhere" assumption it
  was originally projected from. Band widens; `DSO_BAND_LO = 0.0` and every other assertion
  unchanged; pinned point `|dso| = 3.7257` inside both old and new bands, so no verdict moves.
  (5) ✅ split `repro_stability_check.jl`'s try/catch per stage and thread the new `optimizer`
  kwarg — DONE by 260823-gea (commit `f913dbb`).
  **Still live (NOT part of items 4/5):** `fit_baseline`'s nested solve does not converge at
  `tol_gap=1e-10` — discrete flake rate **13/20 = 0.650**, all 13 at that stage, 0 at
  `solve_welfare`/`welfare_accounting`, reproduced across 3 runs; `sign_flip_survives: false`,
  with only 2/5 points fully confirming the flip. This is a solver-convergence issue distinct
  from SOCP inexactness and wants its own follow-up.
  Evidence: `.planning/spikes/003-phase18-fragility-tolerance/`,
  `.planning/quick/260823-gea-*/`, `results/repro_stability_check/findings.txt`.

- [v2.1 Phase 17 premise REFUTED 2026-07-26]: the page-documented justification for the Phase-17
  population re-tune is a solver-tolerance artifact (passes at `tol_gap=1e-10` without the re-tune).
  The re-tuned point remains valid; OWED: re-measure Phase 17's population-scale search at tight
  tolerance if that page is revisited.

- [test-invocation hazard, cost a misdiagnosis 2026-07-26]: **never run the suite via
  `julia --project=test -e '... @run_package_tests ...'`** — sibling-worktree contamination via cwd
  resolution, plus `Pkg.develop(path=".")` mutating the pinned test env. **Use
  `julia --project=. -e 'import Pkg; Pkg.test()'`** instead — the real `test/runtests.jl` entrypoint,
  immune to the walk, mutates nothing. Verified good state: 2358 pass / 1 fail / 3 broken (the known
  Aqua CairoMakie stale-deps drift).

- [measurement hygiene, project-wide]: residual-based classification must be calibrated against the
  **solver noise floor per feeder**. On IEEE-123 at default tolerance this produced a **48%
  false-positive** inexactness rate (`.planning/spikes/002-ieee123-validity-map/`). A cone-gap ratio
  near 1 is not evidence — genuine structural gaps were 1e3-1e4.

- [RESOLVED by 31-07, Option A build-time clamp] [Phase 31 plan 01] WR-03 convergence-certificate widening (30-REVIEW.md Option B, _accepted_lb_slack) breaks pre-existing pinned Benders goldens at the project's standard tol=1e-6 -- build_master's WR-05 lb_slack is nonzero (~2e-6) for ANY explicit-bound solve_stackelberg! call since Phase 30's unconditional bounds_ctx wiring, not just near-the-edge bounds. Measured on test_planning_benders.jl's flagship N=1 golden + test_planning_alpha_bounds_stackelberg.jl; very likely affects test_planning_goldens.jl/test_planning_nash.jl/test_planning_certification.jl/test_planning_noninteger.jl too (same fixture pattern, not individually re-run). Reverted, not committed. WR-01 (same plan) IS fixed and committed. Recommended: Option A (build-time clamp in master.jl, out of this plan's file scope) in a follow-up plan (candidate 31-02).
- POP-04 agreement-within-tolerance BLOCKED (plan 40-03): full-population ADMM point refused at the battery-complementarity certificate (error:CertificateError, 80 iters) at executor defaults; centralized side certified at tol_gap_1e-10 (welfare -378163.58894571784). Recorded in results/case_a_population/agreement.csv; band pin shipped as a tracked skip. Candidate fixes for a follow-up: consolidation battery-gate precision investigation or the Phase-26 eta<1 KKT round-trip backlog item — never a tolerance loosening

## Deferred Items

Items acknowledged and carried forward:

| Category | Item | Status | Deferred At |
|----------|------|--------|-------------|
| v3.0 stretch | Convex-hull/QC tightening for overvoltage (`OVR-STRETCH`) | Deferred past Phase 20 | v3.0 requirements definition |
| v3.0 stretch | Economic-MPC terminal value function / robust-tube MPC (`MPC-STRETCH`) | Deferred past Phase 21 | v3.0 requirements definition |
| v3.0 stretch | Formal scenario reduction, SAA/DRO/chance-constraints (`STOCH-STRETCH`) | Deferred past Phase 22 | v3.0 requirements definition |
| v3.0 stretch | QC/SDP tightening, phase-shifter convexification for meshed (`MESH-STRETCH`) | Deferred past Phase 23 | v3.0 requirements definition |
| v2.1+ extension | Exact-figure thesis reproduction (`REPRO-STRETCH-01`) | Deferred — contingent on IP-blocked thesis Appendix E | v2.1 requirements definition |
| quick_task | 31 quick tasks reported `status: missing` by `audit-open` | Not open work — same frontmatter-convention gap as at the v3.0 close; all have committed SUMMARYs | v4.0 close (2026-10-08) |
| todo | Todo: demo seed-42 battery-complementarity failure (`scripts/run_scenario.jl`) | Open todo, carried forward | v4.0 close (2026-10-08) |
| todo | Todo: `fit_baseline` ALMOST_OPTIMAL on Julia 1.12.7 (gated `@test_broken`) | Open todo, carried forward | v4.0 close (2026-10-08) |
| todo | Todo: LinDistFlow-copy vmax bound breaks the relaxation under reverse flow | Open research decision, carried forward | v4.0 close (2026-10-08) |
| verification_gap | Phases 37/38 `human_needed` | Guide prose + compare writeup checked and fixed (quick 261008-clo); GitHub CI checked by the v4.0 tag run | v4.0 close (2026-10-08) |
| tech_debt | W3 literate pages (bilevel / VE / integer Nash); Phase 29 WR-01/IN-01; held-out tol_gap 1e-8 vs 5e-10 (documented); `/gsd-secure-phase` not run for 29–38 | Deferred (see milestones/v4.0-MILESTONE-AUDIT.md) | v4.0 close (2026-10-08) |
| quick_task | 32 quick tasks reported `status: missing` by `audit-open` | Not open work — same frontmatter-convention gap as at the v3.0/v4.0 closes; all have committed SUMMARYs | v5.0 close (2026-11-07) |
| todo | Todo: EV overnight (wrap-session) cyclic-SOC model (`2026-11-02-ev-overnight-cyclic-soc-model.md`) | Open todo, carried forward | v5.0 close (2026-11-07) |
| todo | Todo: actor ΔW as a result field (`2026-11-03-actor-delta-w-in-result.md`) | Open todo, carried forward | v5.0 close (2026-11-07) |
| todo | Todo: IEEE-8500 point-script rerun hardening, WR-01/WR-02 (`2026-11-06-ieee8500-point-script-rerun-hardening.md`) | Open todo, carried forward | v5.0 close (2026-11-07) |
| todo | Todo: v5.0 integration backlog — W1, W4–W9, N1–N4, Phase 47 review IN-01..09, two docs `@ref` warnings (`2026-11-06-v5-integration-check-backlog.md`) | Open todo, carried forward | v5.0 close (2026-11-07) |
| todo | The three v4.0-close todos above (seed-42 demo, 1.12.7 `fit_baseline`, LinDistFlow-copy vmax) | Still open, carried forward again | v5.0 close (2026-11-07) |
| future_req | SETL-F2 actor-aware flex market / tariff comparison; IEEE-8500 T=24 GO (memory levers); reactive q in flex stage 2 | Deferred to a future milestone (see milestones/v5.0-REQUIREMENTS.md) | v5.0 close (2026-11-07) |
| tech_debt | Nyquist: VALIDATION.md missing for phases 42–43, partial for 44 | Discovery only; `/gsd-validate-phase` not run | v5.0 close (2026-11-07) |

*(Removed from this table 2026-09-28: `INT-STRETCH` integer Nash diagonalization is now in scope as BILEV-07, v4.0 Phase 31.)*

## Session Continuity

Last session: 2026-11-07
Stopped at: Milestone v5.0 completed and archived
Resume file: None

## Operator Next Steps

- Start the next milestone with /gsd-new-milestone
