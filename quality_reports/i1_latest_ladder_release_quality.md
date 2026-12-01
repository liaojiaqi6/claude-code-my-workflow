# Quality report: I1 ladder/event/window extension

Date: 2026-11-11

Overall score: **94/100 — PR-ready**

| Dimension | Score | Evidence |
|---|---:|---|
| Scope fidelity | 20/20 | All requested ladders, six/four event studies, and W1–W5 EXIT comparisons; no historical comparison. |
| Data/provenance | 19/20 | Frozen accepted inputs, exact hashes, atomic publication, preserved prior outputs. Host package-build minor-version warning documented. |
| Econometric contracts | 19/20 | Exact 194 schedule, fixed estimands, city clustering, rank/conditioning checks, OLS row equality, PPML diagnostics, restriction tests. |
| Reproducibility | 19/20 | Independent verifier, model signatures, manifests, 114 artifact hashes, report-code hash, final-path readback. Host locale startup warnings documented. |
| Reporting/visual QA | 17/20 | Complete HTML/CSV/RDS/PNG/PDF bundle; representative figures inspected and clipping corrected. Results are dense and should be distilled before paper/slide use. |

## Gate decision

**PASS.** The release exceeds the 90-point PR threshold. Substantive claims must
retain the multiple-testing, pretrend, changing-estimand, and cross-window
comparison cautions recorded in the report.
