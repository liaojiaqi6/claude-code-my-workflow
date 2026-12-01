# CESD: pollutant-specific zero emissions as missing, research steps 1–3.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: original CESD base panel/results and the last three-step model manifest.
# Outputs: output/cesd_zero_missing_steps/; raw data and all prior outputs unchanged.
# Options: --prepare-only, --models-only, --resume, --report-only.

# 0. Fixed design and output setup ---------------------------------------------
library(data.table)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4L)
setFixest_nthreads(1L)
arguments <- commandArgs(trailingOnly = TRUE)
out_dir <- "output/cesd_zero_missing_steps"
invisible(lapply(file.path(out_dir, c("tables", "models", "figures")), dir.create,
  recursive = TRUE, showWarnings = FALSE))
input_files <- c(panel = "output/cesd_pollution_behavior/cesd_stayer_panel.rds",
  original = "output/cesd_pollution_behavior/results.rds",
  restricted = "output/cesd_restricted_steps/results.rds")
previous <- readRDS(input_files[["original"]])
design <- readRDS(input_files[["restricted"]])
definitions <- design$definitions
outcomes <- copy(design$outcomes)
outcomes[outcome == "cod_tons", label := "COD emitted (tonnes; zeros set missing)"]
outcomes[outcome == "so2_tons", label := "SO2 emitted (tonnes; zeros set missing)"]
outcomes[outcome == "cod_gen_tons", label := "COD generated (tonnes; recorded values unchanged)"]
outcomes[outcome == "so2_gen_tons", label := "SO2 generated (tonnes; recorded values unchanged)"]
analysis_years <- design$analysis_years
policy_year <- design$policy_year
reference_year <- design$reference_year
target_scale <- design$target_scale
fe_string <- design$fixed_effects
small_sample <- design$small_sample
paths <- copy(design$paths)
full_terms <- paths$term
specs <- design$specs
all_groups <- c("S", "C", "B", "N")
expected_outcomes <- c("cod_tons", "so2_tons", "cod_gen_tons", "so2_gen_tons", "ln_cod",
  "ln_so2", "ln_cod_intensity", "ln_so2_intensity", "cod_removal_share",
  "so2_removal_share", "ww_facility", "exhaust_facility")
stopifnot(identical(definitions, c("I1", "I3")), identical(outcomes$outcome, expected_outcomes),
  identical(outcomes$estimator, c(rep("PPML", 4), rep("OLS", 8))), length(specs) == 13L,
  sum(vapply(specs, function(spec) length(spec$terms), integer(1))) == 28L,
  identical(full_terms, c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B")),
  identical(paths$pollutant, rep(c("SO2", "COD"), each = 3)),
  identical(paths$group, rep(c("S", "C", "B"), 2)),
  target_scale == 10, policy_year == 2006L, reference_year == 2005L,
  identical(analysis_years, 2001:2009),
  identical(fe_string, "city^year + cic2^year + city^cic2"),
  identical(small_sample, ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
    G.adj = TRUE, G.df = "min", t.df = "min")))

#' Save an aggregate table and retain it for reporting.
#' @param name Filename stem.
#' @param value Aggregate data frame.
#' @return NULL invisibly.
export_table <- function(name, value) {
  tables[[name]] <<- as.data.table(value)
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

# 1. Recode cells in a new copy; do not drop observations or whole histories ----
if (!any(c("--models-only", "--report-only") %in% arguments)) {
  message("Recoding zero emissions independently in the original CESD base panel.")
  input_hashes <- tools::md5sum(unname(input_files))
  stopifnot(identical(previous$input_hashes,
    tools::md5sum(names(previous$input_hashes))),
    identical(design$input_hashes, tools::md5sum(names(design$input_hashes))))
  panel <- as.data.table(readRDS(input_files[["panel"]]))
  original <- copy(panel)
  setorder(panel, source_row)
  setorder(original, source_row)
  stopifnot(nrow(panel) == 318926L, uniqueN(panel$firm_CESD) == 48048L,
    uniqueN(panel$city) == 305L, !anyDuplicated(panel$source_row),
    !anyDuplicated(panel[, .(firm_CESD, year)]), all(panel$year %in% analysis_years),
    all(panel[, any(year < policy_year) & any(year >= policy_year), by = firm_CESD]$V1))
  tables <- list()
  audit <- list()
  for (pollutant in c("cod", "so2")) {
    emission <- paste0(pollutant, "_emis")
    zero <- is.finite(panel[[emission]]) & panel[[emission]] == 0
    panel[, (paste0(pollutant, "_zero_recoded")) := zero]
    panel[zero, (emission) := NA_real_]
    emitted <- panel[[emission]]
    panel[, (paste0(pollutant, "_tons")) := emitted / 1000]
    panel[, (paste0("ln_", pollutant)) := log(fifelse(emitted > 0, emitted, NA_real_))]
    panel[, (paste0(pollutant, "_intensity")) :=
      fifelse(output_CESD > 0, emitted / output_CESD, NA_real_)]
    panel[, (paste0("ln_", pollutant, "_intensity")) :=
      log(fifelse(emitted > 0 & output_CESD > 0, emitted / output_CESD, NA_real_))]
    audit[[pollutant]] <- data.table(pollutant = toupper(pollutant), rows = nrow(panel),
      original_missing = sum(!is.finite(original[[emission]])), zeros_recoded = sum(zero),
      missing_after = sum(!is.finite(emitted)), positive_readings = sum(is.finite(emitted)),
      firms_with_reading = uniqueN(panel$firm_CESD[is.finite(emitted)]))
    stopifnot(all(emitted[is.finite(emitted)] > 0),
      identical(is.na(emitted), is.na(original[[emission]]) | zero),
      isTRUE(all.equal(emitted[!zero], original[[emission]][!zero])))
  }
  # Raw generation/removal/facility measures and prevalidated removed/generated
  # ratios are not emission-derived quantities; their zero values remain meaningful.
  unchanged <- c("cod_gen", "so2_gen", "cod_remov", "so2_remov", "cod_gen_tons",
    "so2_gen_tons", "cod_removal_share", "so2_removal_share", "ww_facility", "exhaust_facility")
  stopifnot(identical(panel$source_row, original$source_row))
  for (variable in unchanged) stopifnot(identical(panel[[variable]], original[[variable]]))
  export_table("zero_recode_audit", rbindlist(audit))
  export_table("sample_flow", data.table(stage = c("Original CESD base panel",
    "Zeros recoded independently; no base-panel rows removed"), rows = nrow(panel),
    firms = uniqueN(panel$firm_CESD), cities = uniqueN(panel$city)))
  export_table("outcome_definitions", outcomes)
  export_table("industry_definitions", previous$tables$industry_definitions)
  export_table("specification_manifest", design$tables$specification_manifest)
  export_table("annual_support", panel[, .(rows = .N, firms = uniqueN(firm_CESD),
    cities = uniqueN(city)), by = year][order(year)])
  export_table("group_support", rbindlist(lapply(definitions, function(definition) {
    panel[, .(rows = .N, firms = uniqueN(firm_CESD), cities = uniqueN(city),
      pre_rows = sum(Post == 0L), post_rows = sum(Post == 1L)),
      by = .(group = get(definition))][, definition := definition]
  })))
  export_table("outcome_availability", rbindlist(lapply(outcomes$outcome, function(variable) {
    available <- panel[is.finite(get(variable))]
    support <- available[, .(pre = any(year < policy_year),
      post = any(year >= policy_year)), by = firm_CESD]
    data.table(outcome = variable, eligible_rows = nrow(available),
      firms = uniqueN(available$firm_CESD), cities = uniqueN(available$city),
      firms_with_both_periods = sum(support$pre & support$post),
      missing_rows = nrow(panel) - nrow(available))
  })))
  export_table("pollutant_availability", panel[, .(rows = .N, firms = uniqueN(firm_CESD)),
    by = .(cod_available = is.finite(cod_emis), so2_available = is.finite(so2_emis))])
  export_table("metadata_caveat", data.table(
    early_sector_label_conflicts = panel[!is.na(ind_code) & ind_code != "C", .N]))
  saveRDS(panel, file.path(out_dir, "analysis_panel.rds"))
  saveRDS(list(tables = tables, input_hashes = input_hashes,
    preparation_code = tools::md5sum("scripts/R/26_cesd_zero_missing_steps.R"),
    panel_hash = tools::md5sum(file.path(out_dir, "analysis_panel.rds")),
    original_source_hashes = previous$input_hashes), file.path(out_dir, "preparation.rds"))
  rm(panel, original)
  invisible(gc())
}
if ("--prepare-only" %in% arguments) quit(save = "no", status = 0)

# 2. Fit and report using separate cached-result companions --------------------
if (!"--report-only" %in% arguments)
  source("scripts/R/26_cesd_zero_missing_estimation.R", local = TRUE)
source("scripts/R/26_cesd_zero_missing_report.R", local = TRUE)
