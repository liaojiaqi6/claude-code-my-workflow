# ============================================================
# Verify provisional prefecture land-contract estimates, 2007-2010
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Verify provenance, samples, model inventory, coefficient tables,
#          figures, HTML rendering, and the non-causal interpretation boundary.
# Inputs: output/prefecture_land_listing/estimates_2007_2010/*
#         quality_reports/prefecture_land_contract_estimates_2007_2010.html
# Outputs: output/prefecture_land_listing/estimates_2007_2010/verification/*
# ============================================================

suppressPackageStartupMessages({
  library(data.table)
  library(openssl)
})

set.seed(42)
options(stringsAsFactors = FALSE)

output_dir <- file.path(
  "output", "prefecture_land_listing", "estimates_2007_2010"
)
model_dir <- file.path(output_dir, "models")
table_dir <- file.path(output_dir, "tables")
figure_dir <- file.path(output_dir, "figures")
verification_dir <- file.path(output_dir, "verification")
report_path <- file.path(
  "quality_reports", "prefecture_land_contract_estimates_2007_2010.html"
)
report_source_path <- file.path(
  "quality_reports", "prefecture_land_contract_estimates_2007_2010.qmd"
)
dir.create(verification_dir, recursive = TRUE, showWarnings = FALSE)

sha256_file <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  as.character(openssl::sha256(connection))
}

required_files <- c(
  file.path(output_dir, "analysis_panel.rds"),
  file.path(output_dir, "cumulative_panel.rds"),
  file.path(output_dir, "coefficient_bundle.rds"),
  file.path(output_dir, "run_manifest.rds"),
  file.path(model_dir, "all_models.rds"),
  file.path(table_dir, "input_manifest.csv"),
  file.path(table_dir, "sample_summary.csv"),
  file.path(table_dir, "selection_diagnostics.csv"),
  file.path(table_dir, "outcome_dictionary.csv"),
  file.path(table_dir, "model_registry.csv"),
  file.path(table_dir, "dynamic_coefficients.csv"),
  file.path(table_dir, "cumulative_coefficients.csv"),
  file.path(table_dir, "heterogeneity_dynamic_coefficients.csv"),
  file.path(table_dir, "heterogeneity_cumulative_coefficients.csv"),
  file.path(table_dir, "result_decision.csv"),
  file.path(table_dir, "measurement_warnings.csv"),
  file.path(table_dir, "cumulative_models.html"),
  file.path(table_dir, "cumulative_models.tex"),
  file.path(table_dir, "headline_cumulative_adjusted_table.csv"),
  report_source_path,
  report_path
)

for (figure_name in c(
  "dynamic_scale", "dynamic_composition", "cumulative_associations"
)) {
  required_files <- c(
    required_files,
    file.path(figure_dir, paste0(figure_name, c(".png", ".pdf", ".rds")))
  )
}

manifest <- readRDS(file.path(output_dir, "run_manifest.rds"))
analysis_panel <- as.data.table(readRDS(file.path(output_dir, "analysis_panel.rds")))
cumulative_panel <- as.data.table(readRDS(file.path(
  output_dir, "cumulative_panel.rds"
)))
models <- readRDS(file.path(model_dir, "all_models.rds"))
input_manifest <- fread(file.path(table_dir, "input_manifest.csv"))
outcome_dictionary <- fread(file.path(table_dir, "outcome_dictionary.csv"))
model_registry <- fread(file.path(table_dir, "model_registry.csv"))
dynamic <- fread(file.path(table_dir, "dynamic_coefficients.csv"))
cumulative <- fread(file.path(table_dir, "cumulative_coefficients.csv"))
heterogeneity_dynamic <- fread(file.path(
  table_dir, "heterogeneity_dynamic_coefficients.csv"
))
heterogeneity_cumulative <- fread(file.path(
  table_dir, "heterogeneity_cumulative_coefficients.csv"
))
decision <- fread(file.path(table_dir, "result_decision.csv"))
analysis_model_counts_match <- all(vapply(
  names(models),
  function(model_name) {
    nobs(models[[model_name]]) ==
      model_registry[model == model_name, observations]
  },
  logical(1)
))
province_rows <- rbindlist(list(
  dynamic[inference == "province_cluster"],
  cumulative[inference == "province_cluster"],
  heterogeneity_dynamic[inference == "province_cluster"],
  heterogeneity_cumulative[inference == "province_cluster"]
), fill = TRUE)
headline_html <- paste(readLines(
  file.path(table_dir, "cumulative_models.html"), warn = FALSE
), collapse = "\n")
headline_tex <- paste(readLines(
  file.path(table_dir, "cumulative_models.tex"), warn = FALSE
), collapse = "\n")

current_hashes <- vapply(input_manifest$path, sha256_file, character(1))
actual_model_files <- sort(list.files(model_dir, pattern = "\\.rds$"))
expected_model_files <- sort(manifest$expected_model_files)

report_size <- file.info(report_path)$size
report_text <- paste(readLines(report_path, warn = FALSE), collapse = "\n")

checks <- data.table(
  check = c(
    "required outputs exist and are nonempty",
    "all declared input SHA-256 hashes match",
    "primary panel has 1,020 unique city-years for 255 cities",
    "each primary city contributes all four years",
    "cumulative panel has one row per primary city",
    "model inventory exactly matches the 64-model manifest",
    "model registry matches serialized model names",
    "model registry observation counts equal serialized model observations",
    "dynamic coefficient table has the expected 192 rows",
    "cumulative coefficient table has the expected 64 rows",
    "dynamic heterogeneity table has the expected 192 rows",
    "cumulative heterogeneity table has the expected 64 rows",
    "all focal estimates and adjusted p-values are finite and bounded",
    "province-cluster rows contain finite Webb score-bootstrap p-values",
    "VAT moderator uses four pre-years and retains secondary-sector adjustment",
    "headline tables use adjusted p-values without raw significance stars",
    "no price or revenue outcome enters the model registry",
    "dynamic models include city and province-year fixed effects",
    "result decision retains provisional and non-causal gates",
    "completed-contract selection and left-censoring remain blocking warnings",
    "HTML report is self-contained and repeats the non-causal warning",
    "run manifest excludes price outcomes and causal authorization"
  ),
  passed = c(
    all(file.exists(required_files)) && all(file.info(required_files)$size > 0),
    identical(unname(current_hashes), input_manifest$sha256),
    nrow(analysis_panel) == 1020L &&
      uniqueN(analysis_panel$city_code4) == 255L &&
      uniqueN(analysis_panel$province) == 23L &&
      !anyDuplicated(analysis_panel[, .(city_code4, year)]),
    analysis_panel[, all(.N == 4L), by = city_code4][, all(V1)] &&
      identical(sort(unique(analysis_panel$year)), 2007:2010),
    nrow(cumulative_panel) == 255L &&
      !anyDuplicated(cumulative_panel$city_code4),
    length(models) == 64L &&
      identical(actual_model_files, expected_model_files),
    identical(sort(names(models)), sort(model_registry$model)) &&
      nrow(model_registry) == 64L,
    analysis_model_counts_match,
    nrow(dynamic) == 192L,
    nrow(cumulative) == 64L,
    nrow(heterogeneity_dynamic) == 192L,
    nrow(heterogeneity_cumulative) == 64L,
    all(is.finite(c(
      dynamic$estimate, cumulative$estimate,
      heterogeneity_dynamic$estimate, heterogeneity_cumulative$estimate
    ))) &&
      all(c(
        dynamic$p_value_holm, cumulative$p_value_holm,
        heterogeneity_dynamic$p_value_holm,
        heterogeneity_cumulative$p_value_holm
      ) >= 0) &&
      all(c(
        dynamic$p_value_holm, cumulative$p_value_holm,
        heterogeneity_dynamic$p_value_holm,
        heterogeneity_cumulative$p_value_holm
      ) <= 1),
    nrow(province_rows) > 0L &&
      all(is.finite(province_rows$p_value_wild_score)) &&
      all(is.finite(province_rows$p_value_wild_holm)) &&
      all(province_rows$p_value_wild_score > 0 &
        province_rows$p_value_wild_score <= 1) &&
      all(province_rows$p_value_wild_holm > 0 &
        province_rows$p_value_wild_holm <= 1),
    analysis_panel[vat_pressure_eligible == TRUE,
      all(pre_vat_years == 4L)
    ] &&
      all(grepl(
        "z_pre_secondary",
        model_registry[pressure == "z_pre_vat_gdp", formula]
      )),
    grepl("Holm-adjusted p", headline_html, fixed = TRUE) &&
      grepl("Webb + Holm p", headline_html, fixed = TRUE) &&
      grepl("Holm-adjusted p", headline_tex, fixed = TRUE) &&
      !grepl("Signif|stars", paste(headline_html, headline_tex),
        ignore.case = TRUE
      ),
    !any(grepl(
      "price|revenue", paste(outcome_dictionary$outcome, model_registry$formula),
      ignore.case = TRUE
    )),
    all(grepl(
      "city_code4[[:space:]]*\\+[[:space:]]*province\\^year",
      model_registry[grepl("within_plan", design), formula]
    )),
    decision[dimension == "data_object", status] == "PROVISIONAL" &&
      decision[dimension == "causal_authorization", status] == "NO" &&
      decision[dimension == "listing_universe", status] == "NOT_OBSERVED",
    all(c("left-censored pre-period", "completed-contract selection") %in%
      fread(file.path(table_dir, "measurement_warnings.csv"))[
        status == "BLOCKING", issue
      ]),
    is.finite(report_size) && report_size > 500000 &&
      grepl("data:image/png;base64", report_text, fixed = TRUE) &&
      grepl("provisional associations", report_text, ignore.case = TRUE) &&
      grepl("not causal", report_text, ignore.case = TRUE),
    identical(manifest$causal_authorization, "NO") &&
      identical(manifest$completed_contracts_only, TRUE) &&
      identical(manifest$price_outcomes_included, FALSE)
  )
)

verification_summary <- data.table(
  dimension = c(
    "mechanical_and_provenance_verification",
    "scientific_interpretation"
  ),
  status = c(if (all(checks$passed)) "PASS" else "FAIL", "PROVISIONAL_ONLY"),
  interpretation = c(
    paste(
      "Inputs, samples, model inventory, coefficients, figures, and HTML",
      "reconcile with the frozen design."
    ),
    paste(
      "Stable pre-policy land coverage and the listing universe are absent;",
      "causal authorization remains NO."
    )
  )
)

fwrite(
  checks,
  file.path(verification_dir, "verification_checks.csv"),
  bom = TRUE
)
fwrite(
  verification_summary,
  file.path(verification_dir, "verification_summary.csv"),
  bom = TRUE
)
saveRDS(list(
  checks = checks,
  verification_summary = verification_summary,
  input_hashes = input_manifest[, .(input, path, sha256)],
  actual_model_files = actual_model_files
), file.path(verification_dir, "verification_bundle.rds"))
writeLines(capture.output(sessionInfo()), file.path(verification_dir, "session_info.txt"))

if (!all(checks$passed)) {
  print(checks[passed == FALSE])
  stop("Provisional land-estimate verification failed.")
}

message(
  "Land-estimate verification passed: ", nrow(checks), "/", nrow(checks),
  "; scientific status: PROVISIONAL_ONLY; causal authorization: NO."
)
