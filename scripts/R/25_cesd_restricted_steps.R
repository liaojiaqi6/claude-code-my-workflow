# CESD observation-restricted research steps 1–3.
# Author: project research workflow / Codex; date: 2026-10-22.
# Purpose: rerun the predeclared industry ladder on the user-selected sample.
# Inputs: saved CESD panel/results and independently verified raw-reading flags.
# Outputs: output/cesd_restricted_steps/; all prior data/results remain unchanged.
# Options: --prepare-only, --models-only, --resume, --report-only.

# 0. Setup and fixed design ----------------------------------------------------
library(data.table)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4L)
setFixest_nthreads(1L)
arguments <- commandArgs(trailingOnly = TRUE)
out_dir <- "output/cesd_restricted_steps"
invisible(lapply(file.path(out_dir, c("tables", "models", "figures")), dir.create,
  recursive = TRUE, showWarnings = FALSE))
input_files <- c(panel = "output/cesd_pollution_behavior/cesd_stayer_panel.rds",
  results = "output/cesd_pollution_behavior/results.rds",
  flags = "output/cesd_observation_count/counts.rds")
previous <- readRDS(input_files[["results"]])
definitions <- previous$definitions
outcomes <- copy(previous$outcomes)
outcomes[, label := gsub("; zeros retained", "; restricted sample", label, fixed = TRUE)]
analysis_years <- previous$analysis_years
policy_year <- previous$policy_year
reference_year <- previous$reference_year
target_scale <- previous$target_scale
fe_string <- previous$fixed_effects
small_sample <- previous$small_sample
paths <- copy(previous$paths)
full_terms <- paths$term
expected_outcomes <- c("cod_tons", "so2_tons", "cod_gen_tons", "so2_gen_tons", "ln_cod",
  "ln_so2", "ln_cod_intensity", "ln_so2_intensity", "cod_removal_share",
  "so2_removal_share", "ww_facility", "exhaust_facility")
stopifnot(identical(definitions, c("I1", "I3")),
  identical(outcomes$outcome, expected_outcomes),
  identical(outcomes$estimator, c(rep("PPML", 4), rep("OLS", 8))),
  identical(full_terms, c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B")),
  identical(paths$pollutant, rep(c("SO2", "COD"), each = 3)),
  identical(paths$group, rep(c("S", "C", "B"), 2)),
  target_scale == 10, policy_year == 2006L, reference_year == 2005L,
  identical(analysis_years, 2001:2009),
  identical(fe_string, "city^year + cic2^year + city^cic2"),
  identical(small_sample, ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
    G.adj = TRUE, G.df = "min", t.df = "min")))
all_groups <- c("S", "C", "B", "N")
specs <- list(
  SO2_broad = list(step = 1L, groups = all_groups, terms = "so2_broad"),
  COD_broad = list(step = 1L, groups = all_groups, terms = "cod_broad"),
  Both_broad = list(step = 1L, groups = all_groups, terms = c("so2_broad", "cod_broad")),
  SO2_drop_C = list(step = 2L, groups = c("S", "B", "N"), terms = "so2_broad"),
  SO2_exclusive = list(step = 2L, groups = c("S", "N"), terms = "so2_S"),
  SO2_exclusive_joint = list(step = 2L, groups = c("S", "N"),
    terms = c("so2_S", "cod_S")),
  COD_drop_S = list(step = 2L, groups = c("C", "B", "N"), terms = "cod_broad"),
  COD_exclusive = list(step = 2L, groups = c("C", "N"), terms = "cod_C"),
  COD_exclusive_joint = list(step = 2L, groups = c("C", "N"),
    terms = c("so2_C", "cod_C")),
  NoB_four = list(step = 3L, groups = c("S", "C", "N"),
    terms = c("so2_S", "so2_C", "cod_S", "cod_C")),
  Full_SO2_three = list(step = 3L, groups = all_groups, terms = full_terms[1:3]),
  Full_COD_three = list(step = 3L, groups = all_groups, terms = full_terms[4:6]),
  Full_six = list(step = 3L, groups = all_groups, terms = full_terms))

#' Save an aggregate table in both the working bundle and CSV.
#' @param name Filename stem.
#' @param value Aggregate data frame.
#' @return NULL invisibly.
export_table <- function(name, value) {
  tables[[name]] <<- as.data.table(value)
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Count a sample stage, separating firms from observations.
#' @param data CESD panel rows.
#' @param stage Descriptive stage label.
#' @return A one-row data.table.
count_stage <- function(data, stage) {
  data.table(stage = stage, rows = nrow(data), firms = uniqueN(data$firm_CESD),
    cities = uniqueN(data$city))
}

# 1. Reconstruct the exact requested starting sample ---------------------------
if (!any(c("--models-only", "--report-only") %in% arguments)) {
  message("Reconstructing and verifying the 153,580-row CESD sample.")
  input_hashes <- tools::md5sum(unname(input_files))
  flags_bundle <- readRDS(input_files[["flags"]])
  stopifnot(identical(previous$input_hashes,
    tools::md5sum(names(previous$input_hashes))),
    identical(flags_bundle$input_hashes, tools::md5sum(names(flags_bundle$input_hashes))))
  panel <- as.data.table(readRDS(input_files[["panel"]]))
  flags <- flags_bundle$existing_sample_flags
  stopifnot(!anyDuplicated(panel[, .(firm_CESD, year)]),
    !anyDuplicated(flags[, .(firm_CESD, year)]))
  tables <- list()
  flow <- list(count_stage(panel, "Existing CESD regression base panel"))
  panel <- merge(panel, flags, by = c("firm_CESD", "year"), all.x = TRUE, sort = FALSE)
  stopifnot(nrow(panel) == flow[[1]]$rows, !anyNA(panel$keep_literal))
  panel <- panel[keep_literal == TRUE]
  flow[[2]] <- count_stage(panel, "Drop only raw zero/missing-emission observations")
  support <- panel[, .(has_pre = any(year < policy_year),
    has_post = any(year >= policy_year), observed_years = .N), by = firm_CESD]
  panel[, c("has_pre", "has_post", "observed_years") := NULL]
  panel <- merge(panel, support[has_pre & has_post], by = "firm_CESD", sort = FALSE)
  setorder(panel, source_row)
  expected <- flags_bundle$counts[population == "Existing CESD regression base panel" &
    rule == "keep_literal"]
  stopifnot(nrow(expected) == 1L, nrow(panel) == expected$firm_years_with_pre_and_post,
    uniqueN(panel$firm_CESD) == expected$firms_with_pre_and_post,
    nrow(panel) == 153580L, uniqueN(panel$firm_CESD) == 24815L,
    all(panel$keep_literal), sum(!panel$keep_positive) == 1L,
    all(is.na(panel[keep_positive == FALSE, so2_tons])),
    all(is.na(panel[keep_positive == FALSE, ln_so2])),
    all(is.na(panel[keep_positive == FALSE, so2_removal_share])),
    all(is.finite(panel[keep_positive == FALSE, cod_tons])),
    all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_CESD]$V1),
    !anyDuplicated(panel$source_row), all(panel$year %in% analysis_years),
    all(panel$Post == as.integer(panel$year >= policy_year)))
  flow[[3]] <- count_stage(panel, "Require retained pre-policy and post-policy observations")
  export_table("sample_flow", rbindlist(flow))
  export_table("outcome_definitions", outcomes)
  export_table("industry_definitions", previous$tables$industry_definitions)
  export_table("specification_manifest", rbindlist(lapply(names(specs), function(id) {
    data.table(specification = id, step = specs[[id]]$step,
      groups = paste(specs[[id]]$groups, collapse = "+"),
      terms = paste(specs[[id]]$terms, collapse = "+"))
  })))
  export_table("annual_support", panel[, .(rows = .N, firms = uniqueN(firm_CESD),
    cities = uniqueN(city)), by = year][order(year)])
  export_table("group_support", rbindlist(lapply(definitions, function(definition) {
    panel[, .(rows = .N, firms = uniqueN(firm_CESD), cities = uniqueN(city),
      pre_rows = sum(Post == 0L), post_rows = sum(Post == 1L)),
      by = .(group = get(definition))][, definition := definition]
  })))
  export_table("outcome_availability", rbindlist(lapply(outcomes$outcome, function(variable) {
    panel[, .(rows = .N, valid = sum(is.finite(get(variable))),
      missing = sum(!is.finite(get(variable))), zero = sum(get(variable) == 0, na.rm = TRUE)),
      by = year][, outcome := variable]
  })))
  export_table("metadata_caveat", data.table(
    early_sector_label_conflicts = panel[!is.na(ind_code) & ind_code != "C", .N],
    raw_negative_nonzero_rows_retained = sum(!panel$keep_positive),
    missing_cod_outcomes = sum(!is.finite(panel$cod_tons)),
    missing_so2_outcomes = sum(!is.finite(panel$so2_tons))))
  saveRDS(panel, file.path(out_dir, "analysis_panel.rds"))
  saveRDS(list(tables = tables, input_hashes = input_hashes,
    preparation_code = tools::md5sum("scripts/R/25_cesd_restricted_steps.R"),
    panel_hash = tools::md5sum(file.path(out_dir, "analysis_panel.rds")),
    original_source_hashes = previous$input_hashes,
    raw_flag_source_hashes = flags_bundle$input_hashes),
    file.path(out_dir, "preparation.rds"))
}
if ("--prepare-only" %in% arguments) quit(save = "no", status = 0)

# 2. Estimation and reporting are separate to avoid needless refits -------------
if (!"--report-only" %in% arguments)
  source("scripts/R/25_cesd_restricted_estimation.R", local = TRUE)
source("scripts/R/25_cesd_restricted_report.R", local = TRUE)
