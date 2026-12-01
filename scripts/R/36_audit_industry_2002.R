# Read-only audit of industry classifications around the 2002 revision.
# Author: project research workflow / Codex; date: 2026-10-24.
# Purpose: diagnose supplied/harmonized fields and apparent industry switches.
# Inputs: ASIF/CESD source panels, pollution register, sealed geography panels.
# Outputs: aggregate CSV/RDS diagnostics only; no recodes or regressions.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
set.seed(20261024)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
analysis_years <- 2001:2009
old_vintage_last_year <- 2002L
output_dir <- file.path("output", "industry_2002_audit", "diagnostics")
geography_dir <- file.path("Data", "derived", "geography_2005_20261023")
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
inputs <- c("Data/ASIF0109.dta", "Data/CESD0110_raw.dta", "Data/pollution.dta",
  "Data/industry.dta", file.path(geography_dir, c("asif_analysis_sample.rds",
    "asif_stayer_sample.rds", "cesd_stayer_panel.rds", "manifest.rds")))
code_paths <- c("scripts/R/36_audit_industry_2002.R",
  "scripts/Stata/cic4change94-02.do", "scripts/Stata/cic2&3change94-02.do")
input_hashes <- tools::md5sum(c(inputs, code_paths))
stopifnot(!anyNA(input_hashes))
tables <- list()

#' Export aggregate evidence without firm identifiers.
#' @param name Table identifier.
#' @param value Aggregate data.table.
#' @return NULL invisibly.
export_audit <- function(name, value) {
  forbidden <- c("firm_id", "firm_CESD", "source_row", "gqid")
  stopifnot(!any(forbidden %in% names(value)))
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(output_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Identify disagreement only when both readings are present.
#' @param first First vector.
#' @param second Second vector of the same length.
#' @return Logical vector; missing pairs are not classified as a change.
differ_observed <- function(first, second) {
  stopifnot(length(first) == length(second))
  !is.na(first) & !is.na(second) & first != second
}

#' Classify using the existing pollution register, never treating unknown as N.
#' @param code Two-digit industry code.
#' @param definition I1 or I3.
#' @return Character group vector; unmatched codes are explicit.
classify_existing <- function(code, definition = "I1") {
  index <- match(code, pollution$cic2)
  result <- pollution[[definition]][index]
  result[is.na(index)] <- "Unmatched"
  result
}

#' Flag exact-name/code disagreements, without choosing which field is correct.
#' @param panel Compact panel carrying source label and analytical code.
#' @param label Output prefix.
#' @return NULL invisibly. Unrecognized names are not called coding errors.
audit_label_agreement <- function(panel, label = "panel") {
  reference_names <- trimws(as.character(pollution$cic2_name))
  stopifnot(!anyNA(reference_names), !anyDuplicated(reference_names))
  index <- match(trimws(as.character(panel$cic2_name)), reference_names)
  compact <- panel[, .(firm_id, year, analysis_code, cic2_name)]
  compact[, named_code := pollution$cic2[index]]
  compact[, `:=`(matched_name = !is.na(named_code),
    disagreement = differ_observed(analysis_code, named_code))]
  export_audit(paste0(label, "_exact_name_agreement"), compact[, .(rows = .N,
    matched_name_rows = sum(matched_name),
    different_code_rows = sum(disagreement),
    different_code_firms = uniqueN(firm_id[disagreement])), by = year][order(year)])
  export_audit(paste0(label, "_exact_name_conflicts"), compact[disagreement == TRUE,
    .(rows = .N, firms = uniqueN(firm_id)),
    by = .(year, analysis_code, named_code, cic2_name)][order(-rows)])
  for (definition in c("I1", "I3")) {
    export_audit(paste0(label, "_", definition, "_code_vs_name_groups"),
      compact[matched_name == TRUE, .(rows = .N, firms = uniqueN(firm_id)),
        by = .(year, code_group = classify_existing(analysis_code, definition),
          name_group = classify_existing(named_code, definition))])
  }
  invisible(NULL)
}

#' Diagnose observed code transitions, without calling them genuine relocation.
#' @param panel Compact panel containing firm_id, year and the chosen field.
#' @param field Code column.
#' @param label Output prefix.
#' @return NULL invisibly; writes only aggregate tables.
audit_transitions <- function(panel, field = "analysis_code", label = "panel") {
  compact <- panel[, .(firm_id, year, code = get(field))]
  setorder(compact, firm_id, year)
  compact[, `:=`(previous_year = shift(year), previous_code = shift(code)), by = firm_id]
  compact[, `:=`(observed_change = differ_observed(code, previous_code),
    has_pair = !is.na(previous_year),
    cross_boundary_interval = !is.na(previous_year) &
      previous_year <= old_vintage_last_year & year > old_vintage_last_year,
    strict_boundary_pair = !is.na(previous_year) &
      previous_year == old_vintage_last_year & year == old_vintage_last_year + 1L)]
  export_audit(paste0(label, "_transitions"), compact[has_pair == TRUE,
    .(pairs = .N, firms = uniqueN(firm_id),
      missing_code_pairs = sum(is.na(code) | is.na(previous_code)),
      changed_pairs = sum(observed_change)), by = .(previous_year, year)][order(year)])
  export_audit(paste0(label, "_changed_code_pairs"), compact[observed_change == TRUE,
    .(pairs = .N, firms = uniqueN(firm_id)),
    by = .(previous_year, year, previous_code, code)][order(-pairs)])
  firm_flags <- compact[, .(industry_missing = any(is.na(code)),
    codes_including_missing = uniqueN(code), changes = sum(observed_change),
    cross_boundary_changes = sum(observed_change & cross_boundary_interval),
    strict_boundary_changes = sum(observed_change & strict_boundary_pair)), by = firm_id]
  firm_flags[, `:=`(cross_boundary_interval_only_change = !industry_missing &
    changes > 0L & cross_boundary_changes == changes,
    strict_boundary_only_change = !industry_missing & changes > 0L &
      strict_boundary_changes == changes)]
  export_audit(paste0(label, "_firm_switch_profile"), firm_flags[, .(firms = .N),
    by = .(industry_missing, codes_including_missing,
      cross_boundary_interval_only_change, strict_boundary_only_change,
      has_observed_change = changes > 0L)])
  for (definition in c("I1", "I3")) {
    compact[, `:=`(group_before = classify_existing(previous_code, definition),
      group_after = classify_existing(code, definition))]
    export_audit(paste0(label, "_", definition, "_group_transitions"),
      compact[observed_change == TRUE, .(pairs = .N, firms = uniqueN(firm_id)),
        by = .(previous_year, year, group_before, group_after)])
  }
  invisible(NULL)
}

# 1. Source fields and classification register ---------------------------------
pollution <- as.data.table(zap_labels(read_dta("Data/pollution.dta")))
stopifnot(!anyDuplicated(pollution$cic2), all(pollution$year == 2005))
for (definition in c("I1", "I3")) {
  suffix <- if (definition == "I1") "output_4" else "emis_4"
  so2 <- pollution[[paste0("SO2_", suffix)]] == 4L
  cod <- pollution[[paste0("COD_", suffix)]] == 4L
  stopifnot(!anyNA(so2), !anyNA(cod))
  pollution[, (definition) := fcase(so2 & cod, "B", so2, "S", cod, "C", default = "N")]
}
export_audit("pollution_register", pollution)
export_audit("industry_register", as.data.table(zap_labels(read_dta("Data/industry.dta"))))
panels <- list()
for (dataset in c("ASIF", "CESD")) {
  message("Auditing supplied industry fields: ", dataset)
  input <- inputs[if (dataset == "ASIF") 1L else 2L]
  metadata <- read_dta(input, n_max = 0)
  export_audit(paste0(dataset, "_dictionary"), data.table(variable = names(metadata),
    label = vapply(metadata, function(value) {
      label <- attr(value, "label")
      if (is.null(label)) "" else label
    }, character(1)), type = vapply(metadata, function(value) class(value)[1L], character(1))))
  identifier <- if (dataset == "ASIF") "firm_id" else "firm_CESD"
  fields <- c(identifier, "year", "ind_code", "cic2_code", "cic3_code", "cic4_code",
    "cic2_name", "cic3_name", "cic4_name")
  if (dataset == "ASIF") fields <- c(fields, "ind2", "ind3", "ind4")
  stopifnot(all(fields %in% names(metadata)))
  panel <- as.data.table(zap_labels(read_dta(input, col_select = all_of(fields))))
  if (identifier != "firm_id") setnames(panel, identifier, "firm_id")
  panel[, source_row := .I]
  panel <- panel[year %in% analysis_years]
  stopifnot(!anyNA(panel$firm_id), !anyDuplicated(panel[, .(firm_id, year)]))
  panel[, analysis_code := if (dataset == "ASIF") as.integer(ind2) else as.integer(cic2_code)]
  export_audit(paste0(dataset, "_annual_fields"), panel[, .(rows = .N,
    firms = uniqueN(firm_id), source_two_missing = sum(is.na(cic2_code)),
    source_four_missing = sum(is.na(cic4_code)),
    analysis_two_missing = sum(is.na(analysis_code)),
    source_four_two_disagreement = sum(differ_observed(cic4_code %/% 100, cic2_code)),
    source_four_three_disagreement = sum(differ_observed(cic4_code %/% 10, cic3_code)),
    source_analysis_two_disagreement = sum(differ_observed(cic2_code, analysis_code)),
    unmatched_pollution_rows = sum(!analysis_code %in% pollution$cic2)), by = year][order(year)])
  export_audit(paste0(dataset, "_code_year"), panel[, .(rows = .N, firms = uniqueN(firm_id)),
    by = .(year, cic2_code, cic2_name, cic3_code, cic4_code, cic4_name,
      analysis_code, ind_code)][order(year, cic2_code, cic4_code)])
  export_audit(paste0(dataset, "_stored_digit_lengths"), rbindlist(lapply(
    c("cic2_code", "cic3_code", "cic4_code", "analysis_code"), function(field) {
      panel[, .(rows = .N), by = .(year, digits = nchar(as.character(get(field))))][,
        variable := field]
    })))
  if (dataset == "ASIF") {
    export_audit("ASIF_harmonized_hierarchy", panel[, .(rows = .N,
      changed_four = sum(differ_observed(cic4_code, ind4)),
      changed_three = sum(differ_observed(cic3_code, ind3)),
      changed_two = sum(differ_observed(cic2_code, ind2)),
      harmonized_four_two_disagreement = sum(differ_observed(ind4 %/% 100, ind2)),
      harmonized_four_three_disagreement = sum(differ_observed(ind4 %/% 10, ind3))),
      by = year][order(year)])
    export_audit("ASIF_source_to_harmonized", panel[, .(rows = .N, firms = uniqueN(firm_id)),
      by = .(year, cic4_code, ind4, cic3_code, ind3, cic2_code, ind2)][order(year, cic4_code)])
    for (definition in c("I1", "I3")) {
      export_audit(paste0("ASIF_", definition, "_raw_vs_harmonized"), panel[, .(rows = .N,
        firms = uniqueN(firm_id)), by = .(year,
          supplied_group = classify_existing(cic2_code, definition),
          harmonized_group = classify_existing(analysis_code, definition))])
    }
    audit_transitions(panel, "cic2_code", "ASIF_supplied_two_digit")
  }
  audit_transitions(panel, "analysis_code", paste0(dataset, "_analysis_two_digit"))
  audit_label_agreement(panel, paste0(dataset, "_supplied"))
  panels[[dataset]] <- panel
}

# 2. Existing geography-versioned membership, without changing exclusions -------
for (dataset in c("ASIF", "CESD")) {
  file <- if (dataset == "ASIF") "asif_stayer_sample.rds" else "cesd_stayer_panel.rds"
  prepared <- as.data.table(readRDS(file.path(geography_dir, file)))
  raw <- panels[[dataset]]
  index <- match(prepared$source_row, raw$source_row)
  stopifnot(!anyNA(index), all(prepared$firm_id == raw$firm_id[index]),
    all(prepared$year == raw$year[index]), all(prepared$cic2 == raw$analysis_code[index]))
  export_audit(paste0(dataset, "_retained_groups"), prepared[, .(rows = .N,
    firms = uniqueN(firm_id)), by = .(year, cic2, I1, I3)][order(year, cic2)])
  audit_label_agreement(raw[index], paste0(dataset, "_retained"))
  if (dataset == "ASIF") {
    joined <- as.data.table(readRDS(file.path(geography_dir, "asif_analysis_sample.rds")))
    base_index <- match(joined$source_row, raw$source_row)
    stopifnot(!anyNA(base_index), all(joined$firm_id == raw$firm_id[base_index]),
      all(joined$year == raw$year[base_index]))
    compact <- raw[base_index, .(firm_id, year, cic2_code, analysis_code)]
    # Preserve the existing flags but expose missingness-only variation separately.
    flags <- compact[, .(supplied_switch = uniqueN(cic2_code) > 1L,
      harmonized_switch = uniqueN(analysis_code) > 1L,
      supplied_missing = anyNA(cic2_code), harmonized_missing = anyNA(analysis_code),
      supplied_observed_switch = uniqueN(cic2_code, na.rm = TRUE) > 1L,
      harmonized_observed_switch = uniqueN(analysis_code, na.rm = TRUE) > 1L), by = firm_id]
    export_audit("ASIF_available_history_switch_comparison", flags[, .(firms = .N),
      by = .(supplied_switch, harmonized_switch)])
    export_audit("ASIF_available_history_switch_missingness", flags[, .(firms = .N),
      by = .(supplied_switch, harmonized_switch, supplied_missing, harmonized_missing,
        supplied_observed_switch, harmonized_observed_switch)])
    audit_transitions(compact, "analysis_code", "ASIF_joined_analysis_two_digit")
    rm(joined, compact, flags)
  }
  rm(prepared)
  invisible(gc())
}

# 3. Preserve evidence and prove no input was modified --------------------------
stopifnot(identical(input_hashes, tools::md5sum(names(input_hashes))))
saveRDS(list(tables = tables, inputs = input_hashes, analysis_years = analysis_years,
  vintage_boundary_assumption = paste("Only a diagnostic split at 2002/2003;",
    "not proof of a dataset's coding vintage or a proposed recode"),
  interpretation = paste("Code transitions can be reclassification, real activity changes,",
    "or reporting/cleaning error. No automatic causal attribution or sample correction."),
  sample_status = "All current inputs and prepared samples remain unchanged",
  session = sessionInfo()), file.path(output_dir, "industry_diagnostics.rds"))
export_audit("input_fingerprints", data.table(path = names(input_hashes),
  md5 = unname(input_hashes)))
message("Read-only industry diagnostics complete; no panel or regression was changed.")
