Joint-target presentation: CESD OLS and complete event-study outcomes
23 October 2026

Main editable source: Slides/separating_so2_cod.tex
Compile with XeLaTeX three times from Slides/. No live bibliography; citations/provenance are TeX comments.
Sections: _models.tex, _I1.tex, _I3.tex and _events.tex.
Tables and charts are editable TeX and DAT inputs in generated/joint_targets_v4/.
Ten CESD outcomes: six log outcomes and four level outcomes (shares/indicators).
Level share/indicator coefficients and intervals are scaled by 100 to percentage points for display.
All ten CESD and five ASIF outcomes have model 4 and 4R event pages for both I1/I3.
One page per outcome/model/definition includes all target-group paths.
CESD inference families: 120/80 static slopes and 20 joint tests per version.
Models 1a--3b are static exploratory benchmarks; event studies diagnose the joint models 4/4R.
Log generation drops zero generation: COD 83,741 and SO2 73,714 base observations.
Valid zero removal shares and facility indicators remain. Outcome samples differ.
No raw microdata included. Requires XeLaTeX/PGFPlots; Lato preferred, TeX Gyre Heros fallback.

Rebuild tables and event charts from saved aggregate results

Work in a fresh copy of the presentation sources and table builders. Preserve the original relative paths when supplying the following 19 local aggregate CSV files.

output/cesd_ols_presentation/tables/
    coefficients.csv, generation_audit.csv, model_samples.csv, outcome_definitions.csv, wald_tests.csv
output/cesd_zero_missing_steps/tables/
    coefficients.csv
output/four_term_comparison/tables/
    coefficients.csv, model_samples.csv, pretrends.csv, restriction.csv, static_coefficients.csv
output/industry_ladder_joint/tables/
    coefficients.csv, ladder_comparison.csv, model_samples.csv, wald_tests.csv
output/stable_firm_benchmarks/tables/
    city_targets.csv, coefficients.csv, model_samples.csv, single_vs_joint.csv

From the project root, run the four table builders in this order. Each version supplies inputs needed by the next version.

node scripts/build_joint_target_slide_tables.mjs
node scripts/build_joint_target_v2_tables.mjs
node scripts/build_joint_target_v3_tables.mjs
node scripts/build_joint_target_v4_tables.mjs

From Slides/, run the following command three times. The final PDF is separating_so2_cod.pdf.

xelatex -interaction=nonstopmode -halt-on-error separating_so2_cod.tex
