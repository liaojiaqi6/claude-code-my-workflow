# Independent numerical and sample-contract checks for the four-term comparison.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: script-27 datasets, original panels and cached benchmark metadata.
# Outputs: aggregate verification CSV/RDS; no refitting or input changes.

# 0. Setup and assertion helpers -----------------------------------------------
library(data.table)
library(fixest)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
root_dir <- "output/four_term_comparison"
checks <- list()

#' Record a verification assertion and stop on failure.
#' @param label Descriptive check name.
#' @param condition Logical scalar/vector.
#' @return NULL invisibly.
check_guard <- function(label, condition) {
  passed <- isTRUE(all(condition))
  checks[[length(checks) + 1L]] <<- data.table(check = label, passed = passed)
  if (!passed) stop("Four-term guard failed: ", label)
  invisible(NULL)
}

#' Independently reconstruct a Wald F statistic using Cholesky whitening.
#' @param b Named coefficients.
#' @param v Named covariance matrix.
#' @param selected Exact null coefficients.
#' @param row Reported one-row test.
#' @return TRUE if F statistic and its finite-cluster p-value match.
verify_wald <- function(b, v, selected, row) {
  whitened <- forwardsolve(t(chol(v[selected, selected, drop = FALSE])), b[selected])
  f_statistic <- sum(whitened ^ 2) / length(selected)
  length(selected) == row$df_num && abs(f_statistic - row$f_statistic) < 1e-7 &&
    abs(pf(f_statistic, row$df_num, row$df_denom, lower.tail = FALSE) - row$p_value) < 1e-10
}

# 1. Independently validate every model against the original panel and benchmark -
for (dataset_name in c("CESD", "ASIF")) {
  out_dir <- file.path(root_dir, dataset_name)
  bundle <- readRDS(file.path(out_dir, "results.rds"))
  completion <- readRDS(file.path(out_dir, "completion.rds"))
  check_guard(paste(dataset_name, "successful final-artifact manifest"),
    identical(completion$provenance, bundle$provenance) &
      identical(completion$outputs, tools::md5sum(names(completion$outputs))))
  samples <- readRDS(file.path(out_dir, "estimation_samples.rds"))
  panel <- as.data.table(readRDS(bundle$cfg$panel))
  models <- bundle$tables$model_samples
  coefficients <- bundle$tables$coefficients
  prior <- readRDS(bundle$cfg$static)
  prior_event <- readRDS(bundle$cfg$event)
  historical_hashes <- if (dataset_name == "CESD") c(prior$input_hashes,
    prior$original_source_hashes, prior$provenance$panel, prior$provenance$code) else
      c(prior$input_hashes, prior$source_hashes, prior_event$input_hashes, prior_event$source_hashes)
  check_guard(paste(dataset_name, "all historical hash claims agree before deduplication"),
    vapply(split(unname(historical_hashes), names(historical_hashes)), function(x)
      !anyNA(x) && length(unique(x)) == 1L, logical(1)))
  for (hashes in bundle$provenance[c("inputs", "source_hashes", "code")])
    check_guard(paste(dataset_name, "unchanged hashes", names(hashes)[1]),
      identical(hashes, tools::md5sum(names(hashes))))
  check_guard(paste(dataset_name, "expected model counts"),
    models[dynamic == FALSE, .N] == if (dataset_name == "CESD") 24L else 10L)
  check_guard(paste(dataset_name, "expected event counts"),
    models[dynamic == TRUE, .N] == if (dataset_name == "CESD") 4L else 10L)
  check_guard(paste(dataset_name, "full numerical rank"), all(models$rank == models$terms))
  check_guard(paste(dataset_name, "no estimation warnings"), nrow(bundle$tables$warnings) == 0L)
  check_guard(paste(dataset_name, "finite coefficient inference"),
    is.finite(coefficients$estimate) & is.finite(coefficients$std_error) &
      coefficients$std_error > 0 & is.finite(coefficients$p_value) &
      coefficients$p_value >= 0 & coefficients$p_value <= 1)
  check_guard(paste(dataset_name, "four terms retain B and omit cross paths"),
    identical(bundle$four_terms, c("so2_S", "so2_B", "cod_C", "cod_B")))
  if (dataset_name == "ASIF") {
    prior_samples <- readRDS(bundle$cfg$static_samples)$sample_rows
    prior_samples <- prior_samples[endsWith(names(prior_samples), "_Full_six")]
    prior_event_samples <- readRDS(bundle$cfg$event_samples)$sample_rows
  }
  for (id in models$model_id) {
    record <- readRDS(file.path(out_dir, "models", paste0(id, ".rds")))
    model <- models[model_id == id]
    actual <- panel[match(samples[[id]], source_row)]
    b <- coefficients[model_id == id & model_type == "Four"]
    old_b <- coefficients[model_id == id & model_type == "Six"]
    four_b <- setNames(b$estimate, b$term)
    six_b <- setNames(old_b$estimate, old_b$term)
    eligible <- panel[is.finite(get(model$outcome))]
    setorder(eligible, source_row)
    check_guard(paste(id, "provenance and eligible input rows"),
      identical(record$signature$provenance, bundle$provenance) &
        identical(record$signature$eligible_rows, eligible$source_row))
    check_guard(paste(id, "exact same rows as six-term benchmark"),
      identical(samples[[id]], record$sample_rows) &
        identical(samples[[id]], record$benchmark$sample_rows) &
        length(samples[[id]]) == model$nobs & nobs(record$fit) == model$nobs &
        !anyNA(actual$source_row) & !anyDuplicated(actual$source_row))
    check_guard(paste(id, "actual sample accounting"),
      uniqueN(actual[[bundle$cfg$firm_column]]) == model$firms &
        uniqueN(actual$city) == model$cities & nrow(eligible) == model$eligible_rows &
        sum(actual$year < 2006L) == model$pre_rows &
        sum(actual$year >= 2006L) == model$post_rows &
        setequal(actual[[model$definition]], c("S", "C", "B", "N")) &
        all(is.finite(actual[[model$outcome]])))
    check_guard(paste(id, "compact-fit coefficient/covariance identity"),
      identical(unname(coef(record$fit)[b$term]), b$estimate) &
        identical(vcov(record$fit), record$covariance) &
        identical(record$covariance, bundle$covariances[[id]]) &
        isTRUE(all.equal(b$std_error, unname(sqrt(diag(record$covariance))[b$term]))))
    check_guard(paste(id, "benchmark covariance identity"),
      identical(record$benchmark$covariance, bundle$benchmark_covariances[[id]]))
    check_guard(paste(id, "pointwise confidence intervals"),
      all(b$conf_low <= b$estimate & b$estimate <= b$conf_high) &
        isTRUE(all.equal(unname(confint(record$fit)[b$term, 1]), b$conf_low)) &
        isTRUE(all.equal(unname(confint(record$fit)[b$term, 2]), b$conf_high)))
    if (model$estimator == "PPML") {
      check_guard(paste(id, "PPML convergence and percent transformation"),
        isTRUE(record$fit$convStatus) & all(actual[[model$outcome]] >= 0) &
          max(abs(b$pct_change - 100 * expm1(b$estimate))) < 1e-10 &
          all(is.na(b$standardized_effect)))
    } else check_guard(paste(id, "OLS scale transformation"),
      isTRUE(all.equal(b$standardized_effect, b$estimate / sd(actual[[model$outcome]]))))
    if (dataset_name == "CESD" & model$outcome %in% c("cod_tons", "so2_tons")) {
      opposite <- if (model$outcome == "cod_tons") "so2_tons" else "cod_tons"
      check_guard(paste(id, "independent zero-missing rule retained"),
        all(actual[[model$outcome]] > 0) & any(!is.finite(actual[[opposite]])))
    }
    if (dataset_name == "CESD") {
      old_id <- paste(model$definition, model$outcome,
        if (model$dynamic) "Full_event" else "Full_six", sep = "_")
      original_record <- readRDS(file.path("output/cesd_zero_missing_steps/models",
        paste0(old_id, ".rds")))
      original_coefficients <- original_record$coefficients
      check_guard(paste(id, "original CESD benchmark rows"),
        identical(samples[[id]], original_record$sample_rows))
      original_covariance <- original_record$covariance
    } else {
      old_id <- paste(model$definition, model$outcome, sep = "_")
      if (model$dynamic) {
        original_coefficients <- prior_event$tables$event_coefficients[model_id == old_id]
        original_covariance <- prior_event$covariance_matrices[[old_id]]
        check_guard(paste(id, "original ASIF event rows"),
          identical(samples[[id]], prior_event_samples[[old_id]]))
      } else {
        old_id <- paste0(old_id, "_Full_six")
        original_coefficients <- prior$tables$coefficients[model_id == old_id]
        original_fit <- readRDS(prior$model_paths[[old_id]])
        original_covariance <- vcov(original_fit)
        check_guard(paste(id, "original ASIF static rows"),
          identical(samples[[id]], prior_samples[[old_id]]))
        rm(original_fit)
      }
    }
    check_guard(paste(id, "unaltered original six-term estimates/covariance"),
      identical(old_b$estimate, original_coefficients$estimate[
        match(old_b$term, original_coefficients$term)]) &
        identical(record$benchmark$covariance, original_covariance))
    cross <- old_b[path %in% c("so2_C", "cod_S"), term]
    row <- bundle$tables$restriction[model_id == id]
    check_guard(paste(id, "independent cross-restriction Wald test"),
      nrow(row) == 1L & row$df_denom == model$cities - 1L &
        verify_wald(six_b, original_covariance, cross, row))
    if (model$dynamic) {
      expected_years <- setdiff(sort(unique(actual$year)), 2005L)
      check_guard(paste(id, "dynamic coverage and reference"),
        setequal(b$year, expected_years) & nrow(b[year < 2005]) == 16L &
          setequal(b$path, bundle$four_terms) & model$terms == 4L * length(expected_years))
      static_id <- sub("Four_event$", "Four_static", id)
      check_guard(paste(id, "static/event row equality"),
        identical(samples[[id]], samples[[static_id]]))
      for (test_name in c("Four_all_16", "Six_all_24", "Six_retained_16")) {
        row <- bundle$tables$pretrends[model_id == id & test == test_name]
        selected <- if (test_name == "Six_all_24") old_b[year < 2005, term] else
          b[year < 2005, term]
        check_guard(paste(id, test_name, "independent Wald test"), nrow(row) == 1L &
          row$df_denom == model$cities - 1L & verify_wald(
            if (test_name == "Four_all_16") four_b else six_b,
            if (test_name == "Four_all_16") record$covariance else original_covariance,
            selected, row))
      }
    } else check_guard(paste(id, "static restriction is exactly two omitted paths"),
      identical(b$term, bundle$four_terms) & setequal(cross, c("so2_C", "cod_S")))
    if (dataset_name == "ASIF" & model$outcome == "rva")
      check_guard(paste(id, "short value-added horizon preserved"), model$last_year == 2007L)
    rm(record, actual, eligible)
  }
  # Each predeclared family is tested separately; no pooling across datasets.
  for (table_name in c("restriction", "pretrends")) {
    x <- bundle$tables[[table_name]]
    for (test_name in unique(x$test)) {
      selected <- x[test == test_name]
      check_guard(paste(dataset_name, test_name, "Holm correction"),
        isTRUE(all.equal(selected$p_holm, p.adjust(selected$p_value, "holm"))))
    }
  }
  x <- bundle$tables$static_coefficients
  for (family_name in unique(x$family)) for (model_name in c("Four", "Six")) {
    selected <- x[family == family_name & model_type == model_name]
    expected <- switch(family_name, CESD_primary = 4L, CESD_secondary = 20L, ASIF_all = 10L) *
      if (model_name == "Four") 4L else 6L
    check_guard(paste(dataset_name, family_name, model_name, "Holm family and size"),
      nrow(selected) == expected &
        isTRUE(all.equal(selected$p_holm, p.adjust(selected$p_value, "holm"))))
  }
  rm(panel, bundle, samples)
  invisible(gc())
}

# 2. Check delivered artifacts and disclosures ---------------------------------
report <- readRDS(file.path(root_dir, "report_data.rds"))
check_guard("Report uses the completed current model bundles and reporting code",
  identical(report$source_hashes, tools::md5sum(names(report$source_hashes))) &
    identical(report$report_code, tools::md5sum(names(report$report_code))))
check_guard("All 48 model summaries present", nrow(report$tables$model_samples) == 48L)
check_guard("136 retained static slope comparisons", nrow(report$comparison) == 136L)
check_guard("340 static coefficients and 1080 dynamic coefficients",
  report$tables$coefficients[dynamic == FALSE, .N] == 340L &
    report$tables$coefficients[dynamic == TRUE, .N] == 1080L)
check_guard("17 HTML and 17 TeX regression tables",
  length(list.files(file.path(root_dir, "tables"), pattern = "[.]html$")) == 17L &
    length(list.files(file.path(root_dir, "tables"), pattern = "[.]tex$")) == 17L)
for (extension in c("png", "pdf", "rds")) check_guard(paste("Nine figures", extension),
  length(list.files(file.path(root_dir, "figures"), pattern = paste0("[.]", extension, "$"))) == 9L)
html <- paste(readLines(file.path(root_dir, "overview.html"), warn = FALSE), collapse = "\n")
links <- regmatches(html, gregexpr("(?<=href=')[^']+|(?<=src=')[^']+", html, perl = TRUE))[[1]]
check_guard("All overview links resolve", all(file.exists(file.path(root_dir, links))))
check_guard("Report discloses imposed and stronger dynamic restrictions",
  grepl("imposed restrictions", html, fixed = TRUE) &
    grepl("stronger than the static restriction", html, fixed = TRUE) &
    grepl("not improved identification", html, fixed = TRUE) &
    grepl("not the earlier no-B", html, fixed = TRUE))
result <- rbindlist(checks)
fwrite(result, file.path(root_dir, "tables", "verification_checks.csv"))
saveRDS(result, file.path(root_dir, "verification_checks.rds"))
message("Passed ", nrow(result), " four-term comparison verification checks.")
