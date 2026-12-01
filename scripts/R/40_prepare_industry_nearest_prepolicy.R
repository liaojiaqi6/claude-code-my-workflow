# Nearest pre-policy industry imputation and unchanged sample reconstruction.
# Author: project research workflow / Codex; 2026-10-26.
# Inputs: verified conservative industry release, same raw inputs and 2005 geography.
# Outputs: separate private version; assignments, donor ledger, panels, aggregates.
# Run: Rscript --vanilla scripts/R/40_prepare_industry_nearest_prepolicy.R
# No regressions, industry freeze, raw-data edits, or overwrite of prior outputs.
# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
library(digest)
set.seed(20261026)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
code_paths <- c("scripts/R/40_prepare_industry_nearest_prepolicy.R",
  "scripts/R/industry_nearest_prepolicy.R", "scripts/R/test_industry_nearest_prepolicy.R",
  "scripts/R/industry_2002_harmonize.R", "scripts/R/geography_2005_cesd_measures.R")
code_hashes <- tools::md5sum(code_paths)
stopifnot(!anyNA(code_hashes))
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")
source("scripts/R/industry_nearest_prepolicy.R", encoding = "UTF-8")
source("scripts/R/test_industry_nearest_prepolicy.R", encoding = "UTF-8")
source("scripts/R/geography_2005_cesd_measures.R", encoding = "UTF-8")
guard <- test_industry_nearest_prepolicy()

version <- "industry_nearest_prepolicy_20261026"
final_dir <- file.path("Data/derived", version)
parent_dir <- "Data/derived/industry_2002_20261024"
geo_dir <- "Data/derived/geography_2005_audit"
parent_manifest <- file.path(parent_dir, "manifest.rds")
verification_path <- "output/industry_harmonization/verification/verification.rds"
parent <- readRDS(parent_manifest)
verified <- readRDS(verification_path)
stopifnot(!dir.exists(final_dir), guard$status == "PASS",
  verified$status == "PASS_IMPLEMENTATION_CONDITIONAL_ON_REFERENCES",
  isTRUE(verified$all_checks_completed), all(verified$tests$passed),
  identical(unname(tools::md5sum(parent_manifest)), verified$manifest_md5))
for (field in c("panels", "inputs", "code_hashes", "audit_hashes", "protected")) {
  stopifnot(identical(parent[[field]], tools::md5sum(names(parent[[field]]))))
}
protected_paths <- unique(c(names(parent$panels), names(parent$inputs),
  names(parent$code_hashes), names(parent$audit_hashes), names(parent$protected),
  parent_manifest, verification_path,
  list.files(c("Slides", "Figures", "output",
    "Data/derived/industry_manual_review_20261026",
    "Data/derived/administrative_type_robustness_20261026"),
    recursive = TRUE, full.names = TRUE)))
protected_paths <- protected_paths[file.exists(protected_paths) &
  !dir.exists(protected_paths)]
# Excel owns this transient lock while the user's review workbook is open.
# Preserve the workbook itself; never read, edit or remove its owner-lock file.
transient_lock_files <- intersect(protected_paths,
  "Data/derived/industry_manual_review_20261026/~$industry_unresolved_manual_review.xlsx")
protected_paths <- setdiff(protected_paths, transient_lock_files)
protected_hashes <- tools::md5sum(protected_paths)
stopifnot(!anyNA(protected_hashes))
input_paths <- c("Data/ASIF0109.dta", "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta",
  "Data/pollution.dta", "Data/deflator_long.dta", parent_manifest, verification_path,
  file.path(parent_dir, c("asif_industry_assignments.rds", "cesd_industry_assignments.rds")),
  file.path(geo_dir, c("asif_row_crosswalk.rds", "cesd_row_crosswalk.rds")),
  "Data/reference/industry_2002/gb2002_official_codes.csv")
input_hashes <- tools::md5sum(input_paths)
out_dir <- tempfile(".industry_nearest_staging_", tmpdir = "Data/derived")
audit_dir <- file.path(out_dir, "aggregate_audit")
dir.create(audit_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(list(tests = guard, code_hashes = code_hashes),
  file.path(out_dir, "synthetic_test_results.rds"))
official <- fread("Data/reference/industry_2002/gb2002_official_codes.csv")
official[, code := as.integer(code)]
targets <- as.data.table(zap_labels(read_dta("Data/Target_11FYP.dta")))
industry <- as.data.table(zap_labels(read_dta("Data/pollution.dta")))
prices <- as.data.table(zap_labels(read_dta("Data/deflator_long.dta")))
prices[, cic2 := normalize_industry_code(ind2)]
stopifnot(!anyDuplicated(targets$city), !anyDuplicated(industry$cic2),
  !anyDuplicated(prices[, .(cic2, year)]), all(industry$year == 2005))
industry[, year := NULL]
for (definition in c("I1", "I3")) {
  so2 <- if (definition == "I1") industry$SO2_output_4 == 4 else industry$SO2_emis_4 == 4
  cod <- if (definition == "I1") industry$COD_output_4 == 4 else industry$COD_emis_4 == 4
  stopifnot(!anyNA(so2), !anyNA(cod))
  industry[, (paste0(definition, "_so2")) := as.integer(so2)]
  industry[, (paste0(definition, "_cod")) := as.integer(cod)]
  industry[, (definition) := fcase(so2 & cod, "B", so2, "S", cod, "C", default = "N")]
}
tables <- list()

#' Load the immutable conservative decisions, impute once, and save audit objects.
#' @param dataset ASIF or CESD; donor selection is independent within each dataset.
#' @return Full assignments; row evidence is saved only under the private data root.
prepare_nearest_assignments <- function(dataset) {
  prefix <- tolower(dataset)
  original <- as.data.table(readRDS(file.path(parent_dir,
    paste0(prefix, "_industry_assignments.rds"))))
  result <- impute_nearest_prepolicy(original, official)
  save_decisions(result$assignments, dataset)
  saveRDS(result$decisions, file.path(out_dir, paste0(prefix, "_imputation_decisions.rds")))
  saveRDS(result$donors, file.path(out_dir, paste0(prefix, "_nearest_donors.rds")))
  export_audit(paste0(dataset, "_imputation_summary"), result$decisions[,
    .(rows = .N, firms = uniqueN(firm_id)), by = .(recipient_year, decision)])
  export_audit(paste0(dataset, "_imputation_reasons"), result$decisions[,
    .(rows = .N, firms = uniqueN(firm_id)), by = .(conservative_status, decision)])
  export_audit(paste0(dataset, "_donor_gap_summary"), result$decisions[,
    .(rows = .N, firms = uniqueN(firm_id)), by = .(decision, gap, nearest_n, donor_years)])
  export_audit(paste0(dataset, "_candidate_conflicts"), result$decisions[,
    .(rows = .N, firms = uniqueN(firm_id)),
    by = .(decision, outside_listed_candidates, conflicts_exhaustive_candidates)])
  export_audit(paste0(dataset, "_imputed_industries"), result$decisions[,
    .(rows = .N, firms = uniqueN(firm_id)), by = .(decision, new_cic2)])
  result$assignments
}

#' Export only aggregate diagnostics, never row evidence or identifiers.
#' @param name Table basename.
#' @param x Aggregate data.table.
#' @return NULL invisibly.
export_audit <- function(name, x) {
  stopifnot(!any(c("firm_id", "firm_CESD", "source_row", "product1") %in% names(x)))
  tables[[name]] <<- copy(x)
  fwrite(x, file.path(audit_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Count one stage in the unchanged filtering sequence.
#' @param panel Data.table with canonical IDs and geography.
#' @param stage Human-readable label.
#' @return One-row aggregate table.
count_stage <- function(panel, stage) data.table(stage = stage, rows = nrow(panel),
  firms = uniqueN(panel$firm_id), cities = uniqueN(panel$city[!is.na(panel$city)]))

#' Reuse the certified 2005 geography row assignments exactly.
#' @param panel Original source rows with canonical identity.
#' @param dataset ASIF or CESD.
#' @param region Name of original county field.
#' @return The panel with geography provenance attached.
attach_geography <- function(panel, dataset, region) {
  x <- readRDS(file.path(geo_dir, paste0(tolower(dataset), "_row_crosswalk.rds")))
  index <- match(panel$source_row, x$source_row)
  stopifnot(!anyDuplicated(x$source_row), !anyNA(index),
    identical(as.character(panel[[region]]), x$region_original[index]),
    identical(as.character(panel$firm_id), as.character(x$firm_id[index])),
    all(panel$year == x$year[index]))
  fields <- c("region_original", "county_2005", "city_2005", "mapping_status",
    "mapping_source", "mapping_note", "province_2005", "county_verified", "city_resolved",
    "geography_reference", "reported_city_conflict", "reported_county_conflict",
    "prov_original", "code_valid_in_recorded_year", "code_vintage_status")
  for (field in fields) panel[, (field) := x[[field]][index]]
  panel[, `:=`(city = as.integer(city_2005), prov = as.integer(province_2005))]
  panel
}

#' Check targets without imposing finite-value filtering early.
#' @param panel Panel with target aliases.
#' @return TRUE or error.
verify_targets <- function(panel) {
  k <- match(panel$city, targets$city)
  stopifnot(!anyNA(k), all(panel$city %/% 100L == panel$prov),
    isTRUE(all.equal(panel$SO2Target, targets$SO2_Target[k], check.attributes = FALSE)),
    isTRUE(all.equal(panel$CODTarget, targets$COD_Target[k], check.attributes = FALSE)))
  TRUE
}

#' Compare membership and assignments to the preserved conservative-industry version.
#' @param panel New panel.
#' @param basename Old panel filename.
#' @param dataset Table prefix.
#' @return NULL; unaffected common-row outcomes must match exactly.
compare_parent <- function(panel, basename, dataset) {
  old <- as.data.table(readRDS(file.path(parent_dir, basename)))
  new_ids <- panel[, .(source_row, firm_id)]
  old_ids <- old[, .(source_row, firm_id)]
  membership <- merge(new_ids, old_ids, by = "source_row", all = TRUE,
    suffixes = c("_new", "_old"))
  membership[, status := fcase(is.na(firm_id_new), "old_only",
    is.na(firm_id_old), "new_only", default = "common")]
  membership[, firm_id := fcoalesce(as.character(firm_id_new), as.character(firm_id_old))]
  export_audit(paste0(dataset, "_membership"), membership[, .(rows = .N,
    firms = uniqueN(firm_id)), by = status])
  common <- panel[source_row %in% old$source_row]
  old <- old[match(common$source_row, source_row)]
  for (field in c("firm_id", "year", "city", "prov", "SO2Target", "CODTarget")) {
    stopifnot(isTRUE(all.equal(common[[field]], old[[field]], check.attributes = FALSE)))
  }
  changes <- data.table(cic2_old = old$cic2, cic2_new = common$cic2,
    I1_old = old$I1, I1_new = common$I1, I3_old = old$I3, I3_new = common$I3)
  export_audit(paste0(dataset, "_industry_changes"), changes[, .(rows = .N),
    by = .(cic2_old, cic2_new, I1_old, I1_new, I3_old, I3_new)])
  unaffected <- if (startsWith(dataset, "ASIF")) c("employment", "lnemp",
    "va_gen", "op_profit", "gross_output", "sales_revenue", "fixed_assets") else
    c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov", "so2_remov",
      "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
      "cod_removal_share", "so2_removal_share", "ww_facility", "exhaust_facility")
  for (field in unaffected) stopifnot(isTRUE(all.equal(common[[field]], old[[field]],
    check.attributes = FALSE, tolerance = 0)))
  invisible(NULL)
}

#' Save private row decisions and aggregate status counts.
#' @param assignments Complete decisions.
#' @param dataset Prefix.
#' @return NULL invisibly.
save_decisions <- function(assignments, dataset) {
  saveRDS(assignments, file.path(out_dir, paste0(tolower(dataset),
    "_industry_assignments.rds")))
  export_audit(paste0(dataset, "_assignment_status"), assignments[, .(rows = .N,
    firms = uniqueN(firm_id)), by = .(year, industry_mapping_status,
      industry_resolution_level)])
  export_audit(paste0(dataset, "_unresolved_codes"), assignments[is.na(cic2_2002),
    .(rows = .N, firms = uniqueN(firm_id)), by = .(year, code2, code3, code4,
      industry_mapping_status, industry_candidate_cic2)])
  invisible(NULL)
}

# 1. ASIF: harmonize surviving cleaned inputs, then apply existing joins/movers.
message("ASIF: nearest valid 2001-2005 donors for unresolved 2001-2002 rows only.")
panel <- as.data.table(zap_labels(read_dta("Data/ASIF0109.dta")))
panel[, `:=`(source_row = .I, cic2_prior = as.integer(ind2))]
panel <- panel[year %in% 2001:2009]
stopifnot(!anyDuplicated(panel[, .(firm_id, year)]))
panel <- attach_geography(panel, "ASIF", "region_6")
flow <- list(count_stage(panel, "Original cleaned ASIF 2001-2009"))
assignments <- prepare_nearest_assignments("ASIF")
panel <- attach_industry_assignments(panel, assignments)
full_history <- panel[, .(unresolved_industry_rows = sum(is.na(cic2)),
  original_observed_rows = .N), by = firm_id]
panel <- panel[!is.na(city)]
panel <- merge(panel, targets, by = "city")
panel <- merge(panel, industry, by = "cic2")
setorder(panel, source_row)
flow[[2]] <- count_stage(panel, "Resolved city, target-register key and known harmonized industry")

# Fixed-cleaned-base repricing: original clipping and upstream selection remain.
pk <- prices[panel, on = .(cic2, year), which = TRUE]
stopifnot(!anyNA(pk), all(is.finite(prices$pj[pk]) & prices$pj[pk] > 0),
  all(is.finite(prices$ipj[pk]) & prices$ipj[pk] > 0))
for (field in c("pj", "ipj", "ph", "rva", "rprofit", "rfixed", "routput", "rsales")) {
  panel[, (paste0(field, "_prior")) := get(field)]
}
for (field in c("pj", "ipj", "ph")) panel[, (field) := prices[[field]][pk]]
panel[, `:=`(rva = va_gen / pj * 100, rprofit = op_profit / pj * 100,
  rfixed = fixed_assets / ipj * 100, routput = gross_output / pj * 100,
  rsales = sales_revenue / pj * 100, Post = as.integer(year >= 2006),
  SO2Target = SO2_Target, CODTarget = COD_Target,
  SO2 = as.integer(SO2_emis_4 == 4L), COD = as.integer(COD_emis_4 == 4L))]
panel[, `:=`(COD_only = as.integer(COD == 1 & SO2 == 0),
  SO2_only = as.integer(SO2 == 1 & COD == 0), both = as.integer(SO2 == 1 & COD == 1))]
interactions <- data.table(target = c("CODTarget", "SO2Target", "CODTarget", "SO2Target"),
  group = c("both", "both", "COD_only", "SO2_only"),
  static = c("CODTarget_Post_both", "SO2Target_Post_both",
    "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only"),
  prefix = c("COD_both", "SO2_both", "COD_only", "SO2_only"))
for (i in seq_len(nrow(interactions))) {
  rule <- interactions[i]
  exposure <- panel[[rule$target]] * panel[[rule$group]]
  panel[, (rule$static) := exposure * Post]
  for (j in seq_along(2001:2009)) {
    suffix <- c("pre5", "pre4", "pre3", "pre2", "pre1", "post1", "post2", "post3", "post4")[j]
    panel[, (paste0("x", j)) := as.integer(year == 2000L + j)]
    panel[, (paste0(rule$prefix, suffix)) := if (j == 5L) 0 else
      exposure * as.integer(year == 2000L + j)]
  }
}
panel[, `:=`(year_c = year - 2001L, lnemp = log(employment), lnoutput = log(routput),
  lnsales = log(rsales), city_f = factor(city), year_f = factor(year),
  cic2_f = factor(cic2), prov_f = factor(prov))]
stopifnot(verify_targets(panel))
export_audit("ASIF_repricing", panel[, .(rows = .N,
  changed_price_rows = sum(pj != pj_prior), changed_capital_price_rows = sum(ipj != ipj_prior)),
  by = .(year, cic2_prior, cic2)])
saveRDS(panel, file.path(out_dir, "asif_analysis_sample.rds"))
compare_parent(panel, "asif_analysis_sample.rds", "ASIF_base")
switches <- panel[, .(n_industries = uniqueN(cic2), n_cities = uniqueN(city),
  observed_years = .N, first_year = min(year), last_year = max(year)), by = firm_id]
switches[, `:=`(industry_switch = n_industries > 1L, city_switch = n_cities > 1L)]
switches[, exclusion := fcase(industry_switch & city_switch, "Both industry and city",
  industry_switch, "Industry only", city_switch, "City only", default = "No observed switch")]
switches <- merge(switches, full_history, by = "firm_id", all.x = TRUE)
panel <- merge(panel, switches[, .(firm_id, exclusion, unresolved_industry_rows)],
  by = "firm_id", all.x = TRUE)
export_audit("ASIF_switcher_attrition", panel[, .(rows = .N, firms = uniqueN(firm_id)),
  by = exclusion])
stayers <- panel[exclusion == "No observed switch"]
flow[[3]] <- count_stage(stayers, "Existing city/industry mover rule after joins")
stayers <- stayers[is.finite(SO2Target) & is.finite(CODTarget)]
flow[[4]] <- count_stage(stayers, "Both finite continuous targets")
setorder(stayers, source_row)
stopifnot(verify_targets(stayers),
  all(stayers[, uniqueN(cic2) == 1L & uniqueN(city) == 1L, by = firm_id]$V1))
compare_parent(stayers, "asif_stayer_sample.rds", "ASIF_stayers")
export_audit("ASIF_sample_flow", rbindlist(flow))
export_audit("ASIF_partial_industry_histories", stayers[, .(rows = .N,
  firms = uniqueN(firm_id)), by = .(unresolved_earlier_rows = unresolved_industry_rows > 0)])
saveRDS(stayers, file.path(out_dir, "asif_stayer_sample.rds"))
saveRDS(switches, file.path(out_dir, "asif_firm_switch_flags.rds"))
rm(panel, stayers, assignments, switches)
invisible(gc())

# 2. CESD: impute early unknowns, then reapply the unchanged whole-history rules.
message("CESD: same pre-policy donor rule, then existing whole-history exclusions.")
panel <- as.data.table(zap_labels(read_dta("Data/CESD0110_raw.dta")))
panel[, `:=`(source_row = .I, firm_id = firm_CESD, cic2_prior = as.integer(cic2_code))]
panel <- panel[year %in% 2001:2009]
stopifnot(!anyDuplicated(panel[, .(firm_id, year)]), !anyNA(panel$firm_id),
  all(nzchar(trimws(as.character(panel$firm_id)))))
panel <- attach_geography(panel, "CESD", "region6")
flow <- list(count_stage(panel, "Original CESD 2001-2009, all sectors"))
assignments <- prepare_nearest_assignments("CESD")
panel <- attach_industry_assignments(panel, assignments)
panel[, invalid_assignment := is.na(city) | is.na(prov) | is.na(cic2) |
  fcoalesce(city %/% 100L != prov, TRUE)]
switches <- panel[, .(invalid_assignment = any(invalid_assignment),
  unresolved_industry = any(is.na(cic2)), industry_switch = uniqueN(cic2) > 1L,
  resolved_industry_switch = uniqueN(cic2[!is.na(cic2)]) > 1L,
  city_switch = uniqueN(city) > 1L), by = firm_id]
switches[, eligible_firm := !invalid_assignment & !industry_switch & !city_switch]
export_audit("CESD_firm_exclusions", switches[, .(firms = .N),
  by = .(invalid_assignment, unresolved_industry, industry_switch,
    resolved_industry_switch, city_switch, eligible_firm)])
saveRDS(switches, file.path(out_dir, "cesd_firm_switch_flags.rds"))
panel <- merge(panel, switches[, .(firm_id, eligible_firm)], by = "firm_id")
panel <- panel[eligible_firm == TRUE]
flow[[2]] <- count_stage(panel, "Existing whole-history invalid-assignment and mover rules")
panel <- merge(panel, industry[, .(cic2, I1, I3)], by = "cic2")
flow[[3]] <- count_stage(panel, "Known manufacturing industry")
panel <- merge(panel, targets[, .(city, SO2Target = SO2_Target, CODTarget = COD_Target)],
  by = "city", all.x = TRUE)
panel <- panel[is.finite(SO2Target) & is.finite(CODTarget)]
flow[[4]] <- count_stage(panel, "Both finite continuous targets")
periods <- panel[, .(has_pre = any(year < 2006), has_post = any(year >= 2006),
  observed_years = uniqueN(year)), by = firm_id]
panel <- merge(panel, periods, by = "firm_id")
panel <- panel[has_pre & has_post]
panel[, Post := as.integer(year >= 2006)]
setorder(panel, source_row)
flow[[5]] <- count_stage(panel, "Existing at-least-one-pre/one-post requirement")
stopifnot(verify_targets(panel),
  all(panel[, uniqueN(cic2) == 1L & uniqueN(city) == 1L, by = firm_id]$V1))
panel <- cesd_measure_base(panel)
compare_parent(panel, "cesd_stayer_panel.rds", "CESD_base")
saveRDS(panel, file.path(out_dir, "cesd_stayer_panel.rds"))
zero <- cesd_measure_zero_missing(panel)
stopifnot(identical(zero$source_row, panel$source_row), verify_targets(zero))
compare_parent(zero, "cesd_zero_missing_panel.rds", "CESD_zero_missing")
saveRDS(zero, file.path(out_dir, "cesd_zero_missing_panel.rds"))
export_audit("CESD_sample_flow", rbindlist(flow))
rm(panel, zero, assignments, switches)
invisible(gc())

# 3. Seal a separate imputation candidate; conservative release stays unchanged.
stopifnot(identical(input_hashes, tools::md5sum(input_paths)),
  identical(protected_hashes, tools::md5sum(protected_paths)),
  identical(code_hashes, tools::md5sum(code_paths)))
panel_paths <- list.files(out_dir, pattern = "[.]rds$", full.names = TRUE)
panel_hashes <- setNames(unname(tools::md5sum(panel_paths)),
  file.path(final_dir, basename(panel_paths)))
fwrite(data.table(path = names(panel_hashes), md5 = unname(panel_hashes)),
  file.path(audit_dir, "panel_manifest.csv"), bom = TRUE)
audit_paths <- list.files(audit_dir, pattern = "[.]csv$", full.names = TRUE)
audit_hashes <- setNames(unname(tools::md5sum(audit_paths)),
  file.path(final_dir, "aggregate_audit", basename(audit_paths)))
stopifnot(!anyNA(audit_hashes))
manifest <- list(version = version, reference_industry = "GB/T4754-2002",
  conservative_parent = parent_manifest,
  conservative_parent_hash = tools::md5sum(parent_manifest),
  preparation_status = "nearest_prepolicy_candidate; independent_verification_required",
  inputs = input_hashes, protected = protected_hashes,
  excluded_transient_owner_locks = transient_lock_files,
  panels = panel_hashes, audit_hashes = audit_hashes, code_hashes = code_hashes,
  mover_rules = parent$mover_rules, unresolved_semantics = parent$unresolved_semantics,
  imputation_rule = list(recipient_years = 2001:2002, donor_years = 2001:2005,
    donor_pool = "Original conservative supported assignments; same supplied firm ID",
    distance = "Absolute year difference; never use an imputed donor",
    ties = "Require two-digit agreement; retain only detail common to all closest donors",
    candidate_conflicts = "Flag explicitly; do not silently add an unrequested restriction"),
  limitations = c(
    "Assumption-based continuity, not observed early activity or verified conversion",
    "Imputation can conceal early industry moves; observed moves still trigger exclusions",
    "No post-2005 donors; no changes to resolved early or any later industry assignments",
    "Original classification conflicts and uncertainty retained in provenance columns",
    "ASIF fixed cleaned population and original clipping/selection unchanged",
    "ASIF deflator classification provenance remains unverified",
    "Supplied CESD IDs and possible upstream backfilling remain substantive limitations"),
  regression_status = "Not rerun; old estimates and slides unchanged",
  tables = tables, session = sessionInfo())
saveRDS(manifest, file.path(out_dir, "manifest.rds"))
allowed_parent <- normalizePath("Data/derived", winslash = "/", mustWork = TRUE)
staging_absolute <- normalizePath(out_dir, winslash = "/", mustWork = TRUE)
stopifnot(identical(dirname(staging_absolute), allowed_parent),
  identical(normalizePath(dirname(final_dir), winslash = "/"), allowed_parent),
  startsWith(basename(staging_absolute), ".industry_nearest_staging_"),
  basename(final_dir) == version, !file.exists(final_dir),
  file.rename(staging_absolute, file.path(allowed_parent, version)))
message("Separate nearest-prepolicy candidate prepared; independent verification remains.")

