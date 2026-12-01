# Data-only preparation using end-2005 geography; no estimator is called.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: original ASIF/CESD, audited row crosswalks, unchanged targets/industries.
# Outputs: separate corrected panels in Data/derived/geography_2005_20261023/.
# Historical preparation, estimation outputs, and slides are never overwritten.
# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
library(jsonlite)
set.seed(20261023)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/geography_2005_crosswalk.R", encoding = "UTF-8")
source("scripts/R/geography_2005_cesd_measures.R", encoding = "UTF-8")
private_dir <- "Data/derived/geography_2005_audit"
final_dir <- "Data/derived/geography_2005_20261023"
if (dir.exists(final_dir)) stop("Corrected version already exists; do not overwrite a published bundle.")
out_dir <- tempfile(".geography_2005_staging_", tmpdir = "Data/derived")
audit_dir <- "output/geography_2005_audit/preparation"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(audit_dir, recursive = TRUE, showWarnings = FALSE)
inputs <- c("Data/ASIF0109.dta", "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta",
  "Data/pollution.dta", file.path(private_dir, c("asif_row_crosswalk.rds", "cesd_row_crosswalk.rds")))
historical_paths <- c("Data/analysis_sample.rds",
  "output/stable_firm_benchmarks/stayer_sample.rds",
  "output/cesd_pollution_behavior/cesd_stayer_panel.rds",
  "output/cesd_zero_missing_steps/analysis_panel.rds")
input_hashes <- tools::md5sum(inputs)
historical_hashes <- tools::md5sum(historical_paths)
mapping_audit <- readRDS("output/geography_2005_audit/mapping/mapping_audit.rds")
stopifnot(identical(mapping_audit$reference_hashes,
  tools::md5sum(names(mapping_audit$reference_hashes))),
  identical(mapping_audit$original_source_hashes, tools::md5sum(names(mapping_audit$original_source_hashes))),
  identical(mapping_audit$row_crosswalk_hashes, tools::md5sum(names(mapping_audit$row_crosswalk_hashes))),
  identical(mapping_audit$ancestor_hashes, tools::md5sum(names(mapping_audit$ancestor_hashes))),
  identical(mapping_audit$code_hashes, tools::md5sum(names(mapping_audit$code_hashes))),
  length(mapping_audit$exceptions_hash) > 0L,
  identical(mapping_audit$exceptions_hash, tools::md5sum(names(mapping_audit$exceptions_hash))))
ref <- load_geography_2005_reference()
targets <- as.data.table(zap_labels(read_dta("Data/Target_11FYP.dta")))
industry <- as.data.table(zap_labels(read_dta("Data/pollution.dta")))
stopifnot(!anyDuplicated(targets$city), !anyDuplicated(industry$cic2),
  all(industry$year == 2005))
industry[, year := NULL]
industry[, `:=`(I1_so2 = as.integer(SO2_output_4 == 4L),
  I1_cod = as.integer(COD_output_4 == 4L), I3_so2 = as.integer(SO2_emis_4 == 4L),
  I3_cod = as.integer(COD_emis_4 == 4L))]
for (definition in c("I1", "I3")) industry[, (definition) := fcase(
  get(paste0(definition, "_so2")) == 1L & get(paste0(definition, "_cod")) == 1L, "B",
  get(paste0(definition, "_so2")) == 1L, "S",
  get(paste0(definition, "_cod")) == 1L, "C", default = "N")]
tables <- list()
checks <- list()

#' Save aggregate audit output, never firm identifiers.
#' @param name Table name.
#' @param value Aggregate data.table.
#' @return NULL invisibly.
export_audit <- function(name, value) {
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(audit_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Summarize one preparation stage.
#' @param panel Panel with canonical firm_id and city fields.
#' @param stage Stage label.
#' @return One-row count table.
count_stage <- function(panel, stage) data.table(stage = stage, rows = nrow(panel),
  firms = uniqueN(panel$firm_id), cities = uniqueN(panel$city[!is.na(panel$city)]))

#' Attach an audited row crosswalk without reordering or editing raw fields.
#' @param panel Original data with source_row, firm_id, year, and raw region code.
#' @param dataset ASIF or CESD.
#' @param region Raw county code field.
#' @return Panel copy carrying explicit geography provenance and corrected city.
attach_crosswalk <- function(panel, dataset, region) {
  crosswalk <- readRDS(file.path(private_dir, paste0(tolower(dataset), "_row_crosswalk.rds")))
  index <- match(panel$source_row, crosswalk$source_row)
  stopifnot(!anyDuplicated(crosswalk$source_row), !anyNA(index),
    identical(as.character(panel[[region]]), crosswalk$region_original[index]),
    identical(as.character(panel$firm_id), as.character(crosswalk$firm_id[index])),
    all(panel$year == crosswalk$year[index]))
  fields <- c("region_original", "county_2005", "city_2005", "mapping_status", "mapping_source",
    "mapping_note", "province_2005", "county_verified", "city_resolved", "geography_reference",
    "reported_city_conflict", "reported_county_conflict", "prov_original",
    "code_valid_in_recorded_year", "code_vintage_status")
  for (field in fields) panel[, (field) := crosswalk[[field]][index]]
  panel[, `:=`(city = as.integer(city_2005), prov = as.integer(province_2005))]
  panel
}

#' Assert exact agreement with the unchanged source target register.
#' @param panel Prepared panel with target aliases.
#' @return TRUE or an error.
verify_targets <- function(panel) {
  index <- match(panel$city, targets$city)
  stopifnot(!anyNA(index), all(panel$city %/% 100L == panel$prov),
    isTRUE(all.equal(panel$SO2Target, targets$SO2_Target[index], check.attributes = FALSE)),
    isTRUE(all.equal(panel$CODTarget, targets$COD_Target[index], check.attributes = FALSE)))
  TRUE
}

#' Compare row membership and assignment to a historical panel by firm-year key.
#' @param panel New panel with canonical firm_id.
#' @param old_path Historical panel file, read-only.
#' @param dataset Label for aggregate audit tables.
#' @param old_id Historical identifier column.
#' @param outcomes Non-geographic values required to remain unchanged.
#' @return NULL invisibly; throws on an unintended non-geography change.
compare_historical <- function(panel, old_path, dataset, old_id, outcomes) {
  old <- as.data.table(readRDS(old_path))
  if (old_id != "firm_id") setnames(old, old_id, "firm_id")
  stopifnot(!anyDuplicated(old[, .(firm_id, year)]), !anyDuplicated(panel[, .(firm_id, year)]))
  keep <- c("firm_id", "year", "city", "prov", "cic2", "SO2Target", "CODTarget", outcomes)
  old <- old[, ..keep]
  comparison <- merge(panel[, ..keep], old, by = c("firm_id", "year"),
    all = TRUE, suffixes = c("_new", "_old"), sort = FALSE)
  comparison[, membership := fcase(is.na(city_new), "old_only", is.na(city_old),
    "new_only", default = "common")]
  export_audit(paste0(dataset, "_membership"), comparison[, .(rows = .N,
    firms = uniqueN(firm_id)), by = membership])
  common <- comparison[membership == "common"]
  export_audit(paste0(dataset, "_assignment_changes"), common[, .(rows = .N,
    firms = uniqueN(firm_id)), by = .(city_old, city_new,
      SO2Target_old, SO2Target_new, CODTarget_old, CODTarget_new)][
        city_old != city_new | !fcoalesce(SO2Target_old == SO2Target_new, TRUE) |
        !fcoalesce(CODTarget_old == CODTarget_new, TRUE)])
  for (field in c("cic2", outcomes)) stopifnot(isTRUE(all.equal(common[[paste0(field, "_new")]],
    common[[paste0(field, "_old")]], check.attributes = FALSE)))
  checks[[paste0(dataset, "_unchanged_common_outcomes")]] <<- TRUE
  invisible(NULL)
}

# 1. Target identity: geographic keys, names, and values are separate checks ----
target_audit <- merge(targets, ref$cities, by.x = "city", by.y = "city_2005", all.x = TRUE)
stopifnot(!anyNA(target_audit$city_name_2005), nrow(target_audit) == nrow(targets))
target_audit[, `:=`(identity_status = fifelse(city_name == city_name_2005,
  "exact_2005_city_name", fifelse(city == 5308L & city_name == "普洱市" &
    city_name_2005 == "思茅市", "documented_name_only_change", "unresolved_name")),
  complete_target_pair = is.finite(SO2_Target) & is.finite(COD_Target),
  territorial_scope_status = "City identity checked; original target-document territorial footnotes not independently re-audited")]
target_audit[city == 5308L, source_url := "https://www.ynrd.gov.cn/html/2007/jueyijueding_0330/224.html?show=2025new"]
stopifnot(!any(target_audit$identity_status == "unresolved_name"))
export_audit("target_register_verified", target_audit)

# 2. ASIF: retain the existing order of the city/industry joins and mover rule ---
message("Preparing a separate ASIF 2005-geography panel; historical files stay unchanged.")
panel <- as.data.table(zap_labels(read_dta("Data/ASIF0109.dta")))
panel[, source_row := .I]
panel <- panel[year %in% 2001:2009]
stopifnot(!anyDuplicated(panel[, .(firm_id, year)]))
panel <- attach_crosswalk(panel, "ASIF", "region_6")
panel[, cic2 := as.integer(ind2)]
flow <- list(count_stage(panel, "Original ASIF 2001-2009"))
export_audit("ASIF_unassigned_rows", panel[is.na(city), .(rows = .N, firms = uniqueN(firm_id)),
  by = .(mapping_status, region_original)])
panel <- panel[!is.na(city)]
panel <- merge(panel, targets, by = "city", all = FALSE)
panel <- merge(panel, industry, by = "cic2", all = FALSE)
setorder(panel, source_row)
flow[[2]] <- count_stage(panel, "Resolved city with target-register key and known industry")
panel[, `:=`(Post = as.integer(year >= 2006), SO2Target = SO2_Target, CODTarget = COD_Target,
  SO2 = as.integer(SO2_emis_4 == 4L), COD = as.integer(COD_emis_4 == 4L))]
panel[, `:=`(COD_only = as.integer(COD == 1L & SO2 == 0L),
  SO2_only = as.integer(SO2 == 1L & COD == 0L), both = as.integer(SO2 == 1L & COD == 1L))]
interactions <- data.table(target = c("CODTarget", "SO2Target", "CODTarget", "SO2Target"),
  group = c("both", "both", "COD_only", "SO2_only"),
  static = c("CODTarget_Post_both", "SO2Target_Post_both", "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only"),
  prefix = c("COD_both", "SO2_both", "COD_only", "SO2_only"))
for (i in seq_len(nrow(interactions))) {
  row <- interactions[i]
  exposure <- panel[[row$target]] * panel[[row$group]]
  panel[, (row$static) := exposure * Post]
  for (j in seq_along(2001:2009)) {
    suffix <- c("pre5", "pre4", "pre3", "pre2", "pre1", "post1", "post2", "post3", "post4")[j]
    panel[, (paste0("x", j)) := as.integer(year == 2000L + j)]
    panel[, (paste0(row$prefix, suffix)) := if (j == 5L) 0 else exposure * as.integer(year == 2000L + j)]
  }
}
panel[, `:=`(year_c = year - 2001L, lnemp = log(employment), lnoutput = log(routput),
  lnsales = log(rsales), city_f = factor(city), year_f = factor(year),
  cic2_f = factor(cic2), prov_f = factor(prov))]
stopifnot(verify_targets(panel))
saveRDS(panel, file.path(out_dir, "asif_analysis_sample.rds"))
outcomes_asif <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
compare_historical(panel, historical_paths[1], "ASIF_base", "firm_id", outcomes_asif)
switches <- panel[, .(n_industries = uniqueN(cic2), n_cities = uniqueN(city),
  observed_years = .N, first_year = min(year), last_year = max(year)), by = firm_id]
switches[, `:=`(industry_switch = n_industries > 1L, city_switch = n_cities > 1L)]
switches[, exclusion := fcase(industry_switch & city_switch, "Both industry and city",
  industry_switch, "Industry only", city_switch, "City only", default = "No observed switch")]
panel <- merge(panel, switches[, .(firm_id, exclusion)], by = "firm_id", all.x = TRUE)
export_audit("ASIF_switcher_attrition", panel[, .(rows = .N, firms = uniqueN(firm_id)), by = exclusion])
stayers <- panel[exclusion == "No observed switch"]
flow[[3]] <- count_stage(stayers, "Existing rule: exclude observed city or industry movers")
stayers <- stayers[is.finite(SO2Target) & is.finite(CODTarget)]
flow[[4]] <- count_stage(stayers, "Both finite continuous targets")
setorder(stayers, source_row)
stopifnot(all(stayers[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_id]$V1),
  verify_targets(stayers))
compare_historical(stayers, historical_paths[2], "ASIF_stayers", "firm_id", outcomes_asif)
export_audit("ASIF_sample_flow", rbindlist(flow))
export_audit("ASIF_stayer_period_support", stayers[, .(has_pre = any(year < 2006),
  has_post = any(year >= 2006)), by = firm_id][, .(firms = .N), by = .(has_pre, has_post)])
saveRDS(stayers, file.path(out_dir, "asif_stayer_sample.rds"))
saveRDS(switches, file.path(out_dir, "asif_firm_switch_flags.rds"))
rm(panel, stayers, switches)
invisible(gc())

# 3. CESD: full-history invalid/city/industry exclusions precede sector/target ----
message("Preparing separate CESD base and pollutant-specific zero-missing panels.")
panel <- as.data.table(zap_labels(read_dta("Data/CESD0110_raw.dta")))
panel[, `:=`(source_row = .I, firm_id = firm_CESD, cic2 = as.integer(cic2_code))]
panel <- panel[year %in% 2001:2009]
stopifnot(!anyNA(panel$firm_id), all(nzchar(trimws(panel$firm_id))),
  !anyDuplicated(panel[, .(firm_id, year)]))
panel <- attach_crosswalk(panel, "CESD", "region6")
flow <- list(count_stage(panel, "Original CESD 2001-2009, all sectors"))
panel[, invalid_assignment := is.na(city) | is.na(prov) | is.na(cic2) |
  fcoalesce(city %/% 100L != prov, TRUE)]
switches <- panel[, .(invalid_assignment = any(invalid_assignment),
  industry_switch = uniqueN(cic2) > 1L, city_switch = uniqueN(city) > 1L), by = firm_id]
switches[, eligible_firm := !invalid_assignment & !industry_switch & !city_switch]
export_audit("CESD_firm_exclusions", switches[, .(firms = .N),
  by = .(invalid_assignment, industry_switch, city_switch, eligible_firm)])
saveRDS(switches, file.path(out_dir, "cesd_firm_switch_flags.rds"))
panel <- merge(panel, switches[, .(firm_id, eligible_firm)], by = "firm_id")
panel <- panel[eligible_firm == TRUE]
flow[[2]] <- count_stage(panel, "Existing rule: exclude whole firms with invalid assignment or observed switches")
panel <- merge(panel, industry[, .(cic2, I1, I3)], by = "cic2")
flow[[3]] <- count_stage(panel, "Known manufacturing industry")
panel <- merge(panel, targets[, .(city, SO2Target = SO2_Target, CODTarget = COD_Target)],
  by = "city", all.x = TRUE)
export_audit("CESD_missing_targets", panel[!is.finite(SO2Target) | !is.finite(CODTarget),
  .(rows = .N, firms = uniqueN(firm_id)), by = city])
panel <- panel[is.finite(SO2Target) & is.finite(CODTarget)]
flow[[4]] <- count_stage(panel, "Both finite continuous targets")
periods <- panel[, .(has_pre = any(year < 2006), has_post = any(year >= 2006),
  observed_years = uniqueN(year)), by = firm_id]
panel <- merge(panel, periods, by = "firm_id")
panel <- panel[has_pre & has_post]
panel[, Post := as.integer(year >= 2006)]
setorder(panel, source_row)
flow[[5]] <- count_stage(panel, "Existing requirement: at least one pre and one post year")
stopifnot(!anyDuplicated(panel$source_row), verify_targets(panel),
  all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_id]$V1))
panel <- cesd_measure_base(panel)
outcomes_cesd <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov", "so2_remov",
  "cod_tons", "so2_tons", "cod_gen_tons", "so2_gen_tons", "ln_cod", "ln_so2",
  "ln_cod_intensity", "ln_so2_intensity", "cod_removal_share", "so2_removal_share", "ww_facility", "exhaust_facility")
compare_historical(panel, historical_paths[3], "CESD_base", "firm_CESD", outcomes_cesd)
saveRDS(panel, file.path(out_dir, "cesd_stayer_panel.rds"))
zero <- cesd_measure_zero_missing(panel)
stopifnot(identical(zero$source_row, panel$source_row), verify_targets(zero),
  identical(zero$city, panel$city), identical(zero$cic2, panel$cic2))
compare_historical(zero, historical_paths[4], "CESD_zero_missing", "firm_CESD", outcomes_cesd)
export_audit("CESD_sample_flow", rbindlist(flow))
export_audit("CESD_zero_recode", rbindlist(lapply(c("cod", "so2"), function(pollutant) {
  emission <- paste0(pollutant, "_emis")
  data.table(pollutant = pollutant, rows = nrow(zero),
    zeros_recoded = sum(panel[[emission]] == 0, na.rm = TRUE),
    missing_after = sum(!is.finite(zero[[emission]])), positive_readings = sum(is.finite(zero[[emission]])))
})))
saveRDS(zero, file.path(out_dir, "cesd_zero_missing_panel.rds"))
rm(panel, zero, switches)
invisible(gc())

# 4. Seal data-only provenance; do not claim that historical estimates were refit -
stopifnot(identical(input_hashes, tools::md5sum(inputs)),
  identical(historical_hashes, tools::md5sum(historical_paths)))
panel_paths <- file.path(out_dir, c("asif_analysis_sample.rds", "asif_stayer_sample.rds",
  "asif_firm_switch_flags.rds", "cesd_stayer_panel.rds", "cesd_zero_missing_panel.rds",
  "cesd_firm_switch_flags.rds"))
manifest <- list(version = "geography_2005_20261023", reference_date = "2005-12-31",
  preparation_status = "prepared_with_automated_checks; independent_review_required",
  inputs = input_hashes, historical_outputs_unchanged = historical_hashes,
  mapping = mapping_audit, panels = setNames(unname(tools::md5sum(panel_paths)),
    file.path(final_dir, basename(panel_paths))),
  code_hashes = tools::md5sum(c("scripts/R/34_prepare_geography_2005_panels.R",
    "scripts/R/geography_2005_crosswalk.R", "scripts/R/geography_2005_cesd_measures.R")),
  mover_rules = c(ASIF = "City/industry switches after existing target-key and industry joins, before finite targets/outcomes",
    CESD = "Whole raw 2001-2009 history: any invalid assignment or city/industry switch; then manufacturing, targets, pre/post"),
  interpretation = "Spatial harmonization only; firms are NOT frozen at 2005 locations",
  regression_status = "Not rerun. All pre-existing model results/slides retain historical geography.",
  source_row_note = "ASIF source_row refers to original ASIF0109 row, not old post-merge positional model IDs; match versions by firm/year",
  checks = checks, tables = tables, session = sessionInfo())
saveRDS(manifest, file.path(out_dir, "manifest.rds"))
# Atomically publish the new directory after validation. Resolve both paths
# inside the specifically intended derived-data directory before the move.
allowed_parent <- normalizePath("Data/derived", winslash = "/", mustWork = TRUE)
staging_absolute <- normalizePath(out_dir, winslash = "/", mustWork = TRUE)
final_parent <- normalizePath(dirname(final_dir), winslash = "/", mustWork = TRUE)
stopifnot(identical(dirname(staging_absolute), allowed_parent),
  identical(final_parent, allowed_parent),
  startsWith(basename(staging_absolute), ".geography_2005_staging_"),
  basename(final_dir) == "geography_2005_20261023", !file.exists(final_dir),
  file.rename(staging_absolute, file.path(final_parent, basename(final_dir))))
fwrite(data.table(path = names(manifest$panels), md5 = unname(manifest$panels)),
  file.path(audit_dir, "corrected_panel_manifest.csv"), bom = TRUE)
message("Data-only preparation complete. Independent review and final audit report remain.")
