# Verification guards for the CESD pollution analysis.
# Author: project research workflow / Codex; date: 2026-10-22.
# Purpose: check saved data, transformations, model support and report consistency.
# Inputs: script-22/23 saved outputs; outputs: aggregate guard results (CSV/RDS).

# 0. Setup ---------------------------------------------------------------------
library(data.table)
set.seed(20261022)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4)
out_dir <- file.path("output", "cesd_pollution_behavior")
bundle <- readRDS(file.path(out_dir, "results.rds"))
panel <- as.data.table(readRDS(file.path(out_dir, "cesd_stayer_panel.rds")))
samples <- readRDS(file.path(out_dir, "estimation_samples.rds"))
checks <- list()

#' Record a reproducibility condition, stopping on any failed contract.
#' @param name Descriptive check label.
#' @param condition Logical scalar/vector; missing is failure.
#' @return NULL invisibly.
check_guard <- function(name, condition) {
  passed <- isTRUE(all(condition))
  checks[[length(checks) + 1L]] <<- data.table(check = name, passed = passed)
  if (!passed) stop("CESD guard failed: ", name)
  invisible(NULL)
}

# 1. Preparation and transformations -------------------------------------------
check_guard("Input hashes unchanged", identical(bundle$input_hashes,
  tools::md5sum(names(bundle$input_hashes))))
check_guard("Unique firm-year keys", !anyDuplicated(panel[, .(firm_CESD, year)]))
check_guard("Unique raw-row identities", !anyDuplicated(panel$source_row))
check_guard("Only prespecified years", all(panel$year %in% bundle$analysis_years))
check_guard("Province-consistent assignments", panel$city %/% 100L == panel$prov)
check_guard("Every firm has pre and post observations", panel[, any(year < 2006) &
  any(year >= 2006), by = firm_CESD]$V1)
check_guard("Industry and prefecture stayers", panel[, uniqueN(city) == 1L &
  uniqueN(cic2) == 1L, by = firm_CESD]$V1)
check_guard("Both targets finite", is.finite(panel$SO2Target) & is.finite(panel$CODTarget))
check_guard("Signed targets preserved", any(panel$SO2Target < 0) | any(panel$CODTarget < 0))
check_guard("Correct policy start", panel$Post == as.integer(panel$year >= 2006))
for (pollutant in c("cod", "so2")) {
  emitted <- panel[[paste0(pollutant, "_emis")]]
  share <- panel[[paste0(pollutant, "_removal_share")]]
  generated <- panel[[paste0(pollutant, "_gen")]]
  removed <- panel[[paste0(pollutant, "_remov")]]
  intensity <- panel[[paste0(pollutant, "_intensity")]]
  check_guard(paste(pollutant, "tonne conversion"), isTRUE(all.equal(
    panel[[paste0(pollutant, "_tons")]], emitted / 1000)))
  check_guard(paste(pollutant, "no negative emissions"), all(emitted >= 0, na.rm = TRUE))
  check_guard(paste(pollutant, "positive-only log"),
    is.finite(panel[[paste0("ln_", pollutant)]]) == (is.finite(emitted) & emitted > 0))
  check_guard(paste(pollutant, "bounded removal share"),
    all(share >= 0 & share <= 1, na.rm = TRUE))
  check_guard(paste(pollutant, "removal-share accounting"), isTRUE(all.equal(
    share[is.finite(share)], (removed / generated)[is.finite(share)])))
  check_guard(paste(pollutant, "intensity positive denominator"),
    all(panel$output_CESD[is.finite(intensity)] > 0))
}
check_guard("No fabricated post-policy desulfur data",
  all(is.na(panel[year >= 2004, desulfur_num])))
check_guard("No desulfur facility policy regression", !any(grepl("desulfur", bundle$outcomes$outcome)))

# 2. Estimation and inference --------------------------------------------------
models <- bundle$tables$model_samples
coefficients <- bundle$tables$coefficients
check_guard("28 planned models", nrow(models) == 28L)
check_guard("144 static coefficients", coefficients[dynamic == FALSE, .N] == 144L)
check_guard("192 event coefficients", coefficients[dynamic == TRUE, .N] == 192L)
check_guard("Full design rank for every fit", models$rank == models$terms)
check_guard("No undefined coefficients or standard errors",
  is.finite(coefficients$estimate) & is.finite(coefficients$std_error) &
    coefficients$std_error > 0)
check_guard("Ordered confidence intervals", coefficients$conf_low <= coefficients$estimate &
  coefficients$estimate <= coefficients$conf_high)
check_guard("Four primary pretrend tests", nrow(bundle$tables$primary_pretrends) == 4L)
check_guard("24 restrictions for every pretrend test",
  bundle$tables$primary_pretrends$restrictions == 24L)
for (id in models$model_id) {
  model_row <- models[model_id == id]
  rows <- samples[[id]]
  actual <- panel[match(rows, source_row)]
  check_guard(paste(id, "valid sample identities"), !anyNA(actual$source_row) &
    !anyDuplicated(rows) & length(rows) == model_row$nobs)
  check_guard(paste(id, "cluster count"), uniqueN(actual$city) == model_row$cities)
  check_guard(paste(id, "finite outcome"), is.finite(actual[[model_row$outcome]]))
  b <- coefficients[model_id == id]
  check_guard(paste(id, "coefficient-covariance alignment"),
    setequal(b$term, rownames(bundle$covariances[[id]])))
  check_guard(paste(id, "standard error covariance identity"), isTRUE(all.equal(
    b$std_error, sqrt(diag(bundle$covariances[[id]]))[b$term], check.attributes = FALSE)))
  if (model_row$estimator == "PPML") check_guard(paste(id, "nonnegative PPML outcome"),
    actual[[model_row$outcome]] >= 0)
  if (model_row$dynamic) {
    selected <- b[year < bundle$reference_year]
    covariance <- bundle$covariances[[id]][selected$term, selected$term, drop = FALSE]
    # Independent Cholesky implementation of the same covariance-weighted restriction.
    whitened <- forwardsolve(t(chol(covariance)), selected$estimate)
    statistic <- sum(whitened ^ 2) / nrow(selected)
    saved <- bundle$tables$primary_pretrends[model_id == id]
    check_guard(paste(id, "joint Wald statistic"),
      abs(statistic - saved$f_statistic) < 1e-7)
    check_guard(paste(id, "joint Wald p-value"), abs(saved$p_value -
      pf(statistic, nrow(selected), model_row$cities - 1L, lower.tail = FALSE)) < 1e-10)
  }
}
pre <- bundle$tables$primary_pretrends
check_guard("Pretrend Holm family", isTRUE(all.equal(pre$p_holm, p.adjust(pre$p_value, "holm"))))
static <- bundle$tables$static_coefficients
for (family_name in unique(static$family)) {
  data <- static[family == family_name]
  check_guard(paste("Static Holm family", family_name),
    isTRUE(all.equal(data$p_holm, p.adjust(data$p_value, "holm"))))
}
primary <- static[outcome %in% c("cod_tons", "so2_tons")]
check_guard("Primary family contains 24 tests", nrow(primary) == 24L)
check_guard("Exact PPML percentage conversion",
  isTRUE(all.equal(primary$pct_change, 100 * expm1(primary$estimate))))

# 3. Report assets -------------------------------------------------------------
html <- paste(readLines(file.path(out_dir, "overview.html"), encoding = "UTF-8"), collapse = "\n")
links <- regmatches(html, gregexpr("(?:href|src)='([^']+)'", html, perl = TRUE))[[1]]
links <- sub("^[^=]+='(.*)'$", "\\1", links)
check_guard("Every report asset resolves", file.exists(file.path(out_dir, links)))
for (stem in c("emission_trends", "joint_emission_coefficients", "cod_tons_event",
  "so2_tons_event", "emission_distributions", "joint_pollution_distribution"))
  check_guard(paste("Figure exports", stem),
    file.exists(file.path(out_dir, "figures", paste0(stem, c(".png", ".pdf", ".rds")))))
guards <- rbindlist(checks)
fwrite(guards, file.path(out_dir, "tables", "verification_checks.csv"), bom = TRUE)
saveRDS(guards, file.path(out_dir, "verification_checks.rds"))
message("CESD verification passed: ", nrow(guards), " checks.")
