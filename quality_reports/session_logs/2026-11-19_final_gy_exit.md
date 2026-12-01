## 2026-11-19 — Final GY firm exits and hazard-model discussion

- Reconstructed 1,324,712 eligible annual transitions from
  `Data/ASIF_CARD_final.dta` using `firm_id_final` and the preferred ASIF
  rows as origins. Kept origin-row CARD status and dates. Full-source firm
  presence and later observations linked to the same CARD group were used to
  verify disappearance. The shared-group check ruled out 29,885 apparent
  disappearances.
- Estimated and verified 64 I1 and I3 six-term DDD models. The outcomes cover
  combined `注销` or `吊销`, their separate one- through five-year windows,
  and ASIF disappearance. The common five-year combined sample has 1,210,914
  transitions, 271,737 firms, 305 cities and 15,678 exits. The 18-lead raw
  p-values are 0.0901 (I1) and 0.1348 (I3), with Holm p = 1.000 for both.
  The nine COD leads reject at raw 5% for both definitions and have adjusted
  p-values of 0.644 (I1) and 0.695 (I3). No five-year static coefficient
  survives Holm adjustment at 5%.
- Published the [results report](../../output/exit_final_GY_20261119/results/results.html)
  and verified the preserved historical fingerprints. The
  [analysis plan](../plans/2026-11-19_final_gy_exit.md) records the sample
  rules and verification.
- Discussed complementary log–log as the natural annual hazard comparison
  and a city-stratified start–stop Cox model with Efron ties as a robustness
  check. With the calendar-year clock, joint city-by-industry stratification
  absorbs the six treatment interactions. The five-year confirmation rule
  uses the CARD approval year. Day and month support chronology checks and
  would define event timing for a separate analysis of registry approval.
  No hazard models were fitted.
