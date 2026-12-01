# R review of prefecture work report availability

Reviewed on 2026-11-27 by the R reviewer. **Score 97/100.** One low-priority issue remains. Critical, high and medium issues total zero.

The availability diagnostic uses one observation per city in each window. Each coefficient is the change in the percentage of city-years with a candidate document per ten percentage points of assigned reduction, conditional on the other target and province. The code includes verified recoveries in coverage. The estimates describe sample composition. The pre-period spans 2003–05 and the follow-up spans 2007–10. Each model has 275 cities across 23 provinces with multiple cities and clusters the standard errors by province.

I ran the revised R estimation and joins while suppressing writes to project outputs. A separate calculation demeaned both doses and the outcome within province and reproduced the two coefficient pairs on the same input snapshot. The city-year grid contains 2,538 distinct rows. The independent source joins give 153 Henan grant observations and 2,216 fiscal-ratio observations, including city-years without reports. The original receipt and recovery status remain distinguishable. Across 282 cities, dividing by all three or four year slots keeps missing reports in the availability denominator. The R checks now verify exact calendar coverage, stable targets, finite target values and retention of both model terms.

## Remaining issue

**Low · Structure and header.** Lines 1–3 describe the outcome and upstream dependency. The overview could name the exported files and responsible project team, for example with `# Outputs: report_land_panel.csv, availability_slopes.csv, availability_models.rds` and a project authorship line. This would make the standalone entry point easier to locate in a replication package.

## Checklist

| Category | Assessment |
|---|---|
| Structure and header | One minor documentation issue |
| Console output, reproducibility, comments, error checks and polish | Pass |
| Domain correctness and model serialization | Pass |
| Functions and figures | No custom functions or figures in this script |

Source reviewed in [the R entry point](../scripts/R/prefecture_work_reports_availability.R). The upstream routine creates the output directory while writing the input panel, so no additional directory initialization is required here.
