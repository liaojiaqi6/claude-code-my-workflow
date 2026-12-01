# Post-estimation guards for the joint event studies; never reestimates models.
# Author: project research workflow / Codex; date: 2026-10-21.
# Inputs: script-19 sample, script-20/21 membership, script-21 results/report.
# Outputs: output/joint_event_pretrends/validation.csv and validation.rds.
library(data.table)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "joint_event_pretrends")
bundle <- readRDS(file.path(out_dir, "results.rds"))
members <- readRDS(file.path(out_dir, "estimation_samples.rds"))$sample_rows
static <- readRDS(file.path("output", "industry_ladder_joint", "estimation_samples.rds"))
static <- static$sample_rows[endsWith(names(static$sample_rows), "_Full_six")]
panel <- as.data.table(readRDS(file.path("output", "stable_firm_benchmarks", "stayer_sample.rds")))
checks <- list()

#' Require a named guard and record its successful execution.
#' @param label Descriptive test name.
#' @param passed Logical assertion(s).
#' @return NULL, invisibly.
check_guard <- function(label, passed) {
  if (!isTRUE(all(passed))) stop("Validation failed: ", label)
  checks[[length(checks) + 1L]] <<- data.table(check = label, passed = TRUE)
  invisible(NULL)
}

# 1. Unchanged inputs, all models, and exact actual rows --------------------------
check_guard("Input artifacts unchanged",
  identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))))
check_guard("Canonical sources unchanged",
  identical(bundle$source_hashes, tools::md5sum(names(bundle$source_hashes))))
check_guard("Ten saved fits and membership lists",
  length(bundle$model_paths) == 10L && length(members) == 10L &&
    all(file.exists(unlist(bundle$model_paths))))
for (checked_id in names(members)) {
  used_ids <- members[[checked_id]]
  audit <- bundle$tables$model_samples[model_id == checked_id]
  actual <- panel[match(used_ids, source_row)]
  check_guard(paste(checked_id, "exact static-model row equality"),
    identical(used_ids, static[[paste0(checked_id, "_Full_six")]]))
  check_guard(paste(checked_id, "sample counts and outcome coverage"),
    !anyNA(actual$source_row) && !anyDuplicated(used_ids) &&
      nrow(actual) == audit$nobs && uniqueN(actual$firm_id) == audit$firms &&
      uniqueN(actual$city) == audit$cities && uniqueN(actual$cic2) == audit$industries &&
      all(is.finite(actual[[audit$outcome]])) &&
      min(actual$year) == audit$first_year && max(actual$year) == audit$last_year)
  coef_rows <- bundle$tables$event_coefficients[model_id == checked_id]
  map <- bundle$term_maps[[checked_id]]
  check_guard(paste(checked_id, "all six complete pre paths; reference omitted"),
    setequal(unique(map$path_id), bundle$paths$path_id) &&
      !any(map$year == bundle$reference_year) &&
      all(map[year < bundle$reference_year, .N, by = path_id]$N == 4L) &&
      setequal(map[year < bundle$reference_year, year], bundle$pre_years) &&
      nrow(map) == audit$terms && setequal(coef_rows$term, map$term))
  check_guard(paste(checked_id, "actual-year design and full rank"),
    setequal(map$year, setdiff(unique(actual$year), bundle$reference_year)) &&
      bundle$tables$residualized_design[model_id == checked_id, rank] == audit$terms)
  summary <- bundle$model_summaries[[checked_id]]$tidy
  matched <- coef_rows[match(summary$term, term)]
  check_guard(paste(checked_id, "compact report summary matches numerical exports"),
    isTRUE(all.equal(summary$estimate, matched$estimate)) &&
      isTRUE(all.equal(summary$std.error, matched$std_error)) &&
      isTRUE(all.equal(summary$conf.low, matched$conf_low)) &&
      isTRUE(all.equal(summary$conf.high, matched$conf_high)))
}

# 2. Test-family dimensions and deterministic p-value adjustment -----------------
tests <- bundle$tables$pretrend_tests
check_guard("90 tests in the declared 10/20/60 families", nrow(tests) == 90L &&
  tests[family == "overall_10", .N] == 10L &&
  tests[family == "pollutant_20", .N] == 20L && tests[family == "path_60", .N] == 60L)
check_guard("Correct 24/12/4 restrictions and actual cluster df", with(tests,
  all(df_num[family == "overall_10"] == 24L) &&
    all(df_num[family == "pollutant_20"] == 12L) &&
    all(df_num[family == "path_60"] == 4L) && all(df_denom == 304L)))
check_guard("Saved p-values use the reported finite-cluster F reference",
  isTRUE(all.equal(tests$p_value,
    pf(tests$f_statistic, tests$df_num, tests$df_denom, lower.tail = FALSE))))
for (test_family in unique(tests$family)) {
  subset <- tests[family == test_family]
  check_guard(paste(test_family, "Holm adjustment reproduced"),
    isTRUE(all.equal(subset$p_holm, p.adjust(subset$p_value, method = "holm"))))
}

# 3. Reference markers, outcome horizons, output accounting and exact HTML counts -
plot_data <- bundle$tables$event_plot_data
check_guard("456 estimated coefficients and 60 normalized reference markers",
  nrow(bundle$tables$event_coefficients) == 456L && nrow(plot_data) == 516L &&
    plot_data[is_reference == TRUE, .N] == 60L)
check_guard("Reference markers are normalized, not estimates with standard errors",
  plot_data[is_reference == TRUE,
    all(year == bundle$reference_year & estimate == 0 & is.na(std_error) & is.na(p_value))])
check_guard("No artificial 2008-2009 value-added coefficients",
  plot_data[outcome == "rva", all(year <= 2007L)])
check_guard("Group-year accounting sums to model observations",
  bundle$tables$group_year_support[, .(rows = sum(nobs)), by = model_id][
    bundle$tables$model_samples, on = "model_id", all(rows == nobs)])
overview <- paste(readLines(file.path(out_dir, "overview.html"), warn = FALSE), collapse = "\n")
for (count in unique(c(bundle$tables$model_samples$nobs, bundle$tables$model_samples$firms))) {
  check_guard(paste("Overview preserves exact count", count),
    grepl(paste0("<td>", count, "</td>"), overview, fixed = TRUE))
}
expected_files <- c(
  file.path(out_dir, "tables", paste0(bundle$outcomes, "_event_study.html")),
  file.path(out_dir, "tables", paste0(bundle$outcomes, "_event_study.tex")),
  file.path(out_dir, "figures", paste0(bundle$outcomes, "_joint_event.png")),
  file.path(out_dir, "figures", paste0(bundle$outcomes, "_joint_event.pdf")),
  file.path(out_dir, "figures", paste0(bundle$outcomes, "_joint_event.rds")))
check_guard("Five complete coefficient-table and figure exports", all(file.exists(expected_files)))
validation <- rbindlist(checks)
fwrite(validation, file.path(out_dir, "validation.csv"), bom = TRUE)
saveRDS(list(checks = validation, source_hashes = bundle$source_hashes,
             session_info = sessionInfo()), file.path(out_dir, "validation.rds"))
message("Passed ", nrow(validation), " joint event-study guards; no models reestimated.")
