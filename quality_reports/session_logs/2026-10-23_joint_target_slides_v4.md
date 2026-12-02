# CESD OLS results presentation, preserved v4

## Request and scope
Present CESD log-OLS in ASIF-style tables, extending beyond emitted COD/SO2 to intensity, generation, removal and facilities. Include every dependent variable in event-study reporting. Preserve old versions and the user's established theme/navigation/model numbering.

## Implementation
- Added `scripts/R/28_cesd_ols_presentation.R` and separate `output/cesd_ols_presentation/` outputs. Kept targets, I1/I3 classification, FE, city clustering, timing and independent zero-emission-to-missing rule unchanged.
- Reused 160 verified static OLS records; fitted 60 missing static OLS models and 40 joint event studies. Added positive-log generation, excluding 83,741 COD and 73,714 SO2 zero-generation base observations. Valid zero shares and facilities remain.
- Defined ten-outcome CESD Holm families before reading new findings: 120/80 static slopes and 20 tests per joint-test version. Historical CESD and all ASIF families/results preserved in their original outputs.
- Generated model-by-model tables and comparisons, ten-outcome diagnostics, 60 complete event pages/300 paths, summary findings and caveats. Main editable v4 plus four supporting TeX files is authoritative; source ZIP contains active TeX/DAT inputs and the logo.
- Added numerical/package QA and a read-only R release guard. Review prompted a six-caption escape fix, clearer intensity wording, the retained-lead comparison, and larger/aligned event figures.

## Verification and substantive results
207 pages; 680 coefficient displays, 240 joint-test p-values, 841 links verified. 383 protected files unchanged. Main and isolated ZIP builds compile without warnings and reproduce identical page text. Full visual baseline inspection and targeted final rechecks documented in review reports. Automated source score 100; R review 93; static visual reviews 92/94; final enlarged event-layout and propagation review 95. All release checks complete.

CESD full-six has one Holm-significant slope (I1 SO2 target x B, log COD generation); restricted-four has four (three I1, one I3). No removal/facility slope survives the specified static Holm families. Lead tests reject in 17/20 cases for all six-model leads, 3/20 for retained leads in that same fit, and 6/20 after restricted refitting. These are not clean causal estimates.

## Execution notes
Initial estimation stopped on a data.table scalar/column-name collision after saving two single-regressor records. Corrected the scalar conditional, and restarted the new output run without resume because code hashes changed. Completed caches match corrected code. No historical model/data overwrite. User-installed R packages required the permitted full-library runtime; startup locale notices did not produce estimation warnings.

Rendering used a six-page derived plot probe before the last full build; it is private QA, not a delivered artifact. No Git commit, remote write, or master-pipeline modification was made. Project memory records the user's updated presentation preference.

## Deliverables
`Slides/separating_so2_cod_v4.pdf` and `Slides/separating_so2_cod_v4_source.zip`.
