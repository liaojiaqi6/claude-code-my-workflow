# CESD industry vintage, supplied labels, and early-history evidence.
# Author: project research workflow / Codex; date: 2026-10-24.
# Purpose: diagnose membership and histories without assigning replacement codes.
# Inputs: CESD source; validated-complete GB2002 list; unvalidated candidate pairs.
# Outputs: aggregate CSV/RDS in output/industry_harmonization/cesd_activity/;
#          record-level working evidence only in Data/derived/industry_harmonization_work/.
# Run from the repository root: Rscript --vanilla scripts/R/industry_cesd_activity_probe.R

# 0. Setup and constrained output contracts ------------------------------------
library(data.table)
library(haven)
library(stringi)

set.seed(20261024)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
early_years <- 2001:2002
boundary_year <- 2003L
output_dir <- file.path("output", "industry_harmonization", "cesd_activity")
work_dir <- file.path("Data", "derived", "industry_harmonization_work")
input_paths <- c(
  cesd = "Data/CESD0110_raw.dta",
  official = "Data/reference/industry_2002/gb2002_official_codes.csv",
  candidate = "Data/reference/industry_2002/candidate_crosswalk_mirror.csv",
  pollution = "Data/pollution.dta",
  probe = "scripts/R/industry_cesd_activity_probe.R"
)
stopifnot(all(file.exists(input_paths)))
input_hashes <- tools::md5sum(input_paths)
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(work_dir, recursive = TRUE, showWarnings = FALSE)
tables <- list()
checks <- list()

#' Keep whitespace cleanup distinct from semantic normalization.
#' @param value Character vector, including possible missing or blank labels.
#' @return Character vector with whitespace removed; empty strings become NA.
normalize_label <- function(value) {
  result <- stri_replace_all_regex(as.character(value), "\\p{White_Space}+", "")
  result[!is.na(result) & result == ""] <- NA_character_
  result
}

#' Identify usable observations without counting blank text as a named activity.
#' @param value Numeric or character source values.
#' @return Logical vector.
has_value <- function(value) {
  if (is.numeric(value)) is.finite(value) else !is.na(normalize_label(value))
}

#' Compare observed pairs; a missing observation is not an observed change.
#' @param before Earlier vector.
#' @param after Later vector of equal length.
#' @return Logical vector.
observed_change <- function(before, after) {
  stopifnot(length(before) == length(after))
  has_value(before) & has_value(after) & before != after
}

#' Export aggregates only, with a guard against identifier or source-row leakage.
#' @param name Descriptive table name.
#' @param value Aggregated data.table without row identifiers.
#' @return NULL invisibly.
export_aggregate <- function(name, value) {
  forbidden <- c("firm_id", "firm_CESD", "source_row", "region6", "record_id")
  stopifnot(!any(forbidden %in% names(value)))
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(output_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Record a check and stop on an accounting or preservation failure.
#' @param name Check identifier.
#' @param passed One logical result.
#' @param detail Short description of the invariant.
#' @return NULL invisibly.
check_probe <- function(name, passed, detail = "") {
  checks[[length(checks) + 1L]] <<- data.table(check = name,
    passed = isTRUE(passed), detail = detail)
  if (!isTRUE(passed)) stop("Probe check failed: ", name)
  invisible(NULL)
}

# 1. Reference status and source-field inventory -------------------------------
message("Inspecting CESD fields and reference membership.")
official <- fread(input_paths[["official"]], colClasses = c(code = "character"))
stopifnot(all(c("code", "level", "name") %in% names(official)))
official[, `:=`(code_number = as.integer(code), name_clean = normalize_label(name))]
check_probe("official_code_unique", !anyDuplicated(official[, .(level, code_number)]))
check_probe("official_levels_match_width", all(nchar(official$code) == official$level))
expected_counts <- data.table(level = 2:4, expected = c(95L, 396L, 913L))
reference_counts <- merge(expected_counts, official[, .(observed = .N), by = level])
check_probe("official_complete_counts", all(reference_counts$expected ==
  reference_counts$observed), "User/main validated 95 divisions, 396 groups, 913 classes.")
export_aggregate("official_reference_counts", reference_counts)
export_aggregate("official_2002_reference_snapshot", official)

candidate <- fread(input_paths[["candidate"]])
stopifnot(all(c("GB02", "GB94") %in% names(candidate)))
candidate <- unique(candidate[is.finite(GB02) & is.finite(GB94),
  .(GB02 = as.integer(GB02), GB94 = as.integer(GB94))])
candidate[, target_present_in_official_2002 :=
  GB02 %in% official[level == 4L, code_number]]
export_aggregate("candidate_reference_audit", candidate[, .(
  candidate_pairs = .N, distinct_old_codes = uniqueN(GB94),
  distinct_new_codes = uniqueN(GB02)), by = target_present_in_official_2002])
export_aggregate("candidate_invalid_target_pairs",
  candidate[target_present_in_official_2002 == FALSE])
export_aggregate("reference_status", data.table(
  reference = c("GB2002 official list", "Candidate GB94/GB02 pairs", "CESD source"),
  use = c("Code presence and absence; exact labels at the same level",
    "Descriptive old-side membership ONLY; no crosswalk is applied",
    "Observed codes, labels, identifiers and survey years"),
  limitation = c("Membership never proves a firm's true activity or edition",
    "Unvalidated; includes invalid 2002 target(s); old-side completeness unverified",
    "Official origin accepted; field vintage and ID construction not documented")
))

metadata <- read_dta(input_paths[["cesd"]], n_max = 0)
dictionary <- data.table(variable = names(metadata),
  label = vapply(metadata, function(value) {
    label <- attr(value, "label")
    if (is.null(label)) "" else label
  }, character(1)),
  type = vapply(metadata, function(value) class(value)[1L], character(1)))
label_fields <- c("ind_name", "cic2_name", "cic3_name", "cic4_name")
dictionary[, role := fcase(variable %in% label_fields, "supplied_classification_label",
  variable == "firm_CESD", "supplied_identifier_not_firm_name",
  variable %in% c("ind_code", "cic2_code", "cic3_code", "cic4_code"),
    "supplied_classification_code",
  variable %in% c("prov", "prov_name", "region6", "city_name"), "geography",
  variable %in% c("year", "setup_year"), "date",
  default = "quantitative_output_resource_or_emission_measure")]
export_aggregate("field_dictionary", dictionary)
# Require manual reassessment if a later file version adds possible activity text.
activity_pattern <- paste(c("主营", "主要活动", "主要业务", "经营范围", "产品名称",
  "企业名称", "单位名称", "principal", "activity", "product", "firm_name"), collapse = "|")
activity_candidates <- dictionary[grepl(activity_pattern,
  paste(variable, label), ignore.case = TRUE)]
check_probe("no_unreviewed_activity_fields", nrow(activity_candidates) == 0L)
export_aggregate("activity_availability", data.table(
  item = c("principal_activity_text", "product_name_or_product_breakdown",
    "firm_name_or_business_scope", "classification_names", "aggregate_physical_measures"),
  available = c(FALSE, FALSE, FALSE, TRUE, TRUE),
  implication = c("No independent contemporaneous principal-activity description",
    "No product-specific value-added, sales, output, or employment shares",
    "No name-based activity corroboration or independent firm linkage here",
    "Four supplied labels; these are classification evidence, not independent activity",
    "Total output, water, fuel and emissions do not identify principal activity")
))

fields <- c("firm_CESD", "year", "ind_code", label_fields, "cic2_code", "cic3_code",
  "cic4_code", "setup_year", "output_CESD", "water_use", "coal_use", "cod_emis", "so2_emis")
stopifnot(all(fields %in% names(metadata)))
panel <- as.data.table(zap_labels(read_dta(input_paths[["cesd"]],
  col_select = all_of(fields))))
panel[, source_row := .I]
check_probe("firm_year_unique", !anyDuplicated(panel[, .(firm_CESD, year)]))
check_probe("identifiers_observed", all(has_value(panel$firm_CESD)))
check_probe("expected_year_range", setequal(unique(panel$year), 2001:2010))
for (field in paste0("cic", 2:4, "_code")) {
  check_probe(paste0(field, "_integer_valued"),
    all(is.na(panel[[field]]) | panel[[field]] == floor(panel[[field]])))
}
export_aggregate("annual_coverage", panel[, .(rows = .N, firms = uniqueN(firm_CESD),
  four_digit_missing = sum(!has_value(cic4_code)),
  source_four_two_disagreements = sum(observed_change(cic4_code %/% 100, cic2_code)),
  source_four_three_disagreements = sum(observed_change(cic4_code %/% 10, cic3_code)),
  source_three_two_disagreements = sum(observed_change(cic3_code %/% 10, cic2_code)),
  positive_output_rows = sum(output_CESD > 0, na.rm = TRUE)), by = year][order(year)])
export_aggregate("identifier_shapes", panel[, .(rows = .N,
  firms = uniqueN(firm_CESD)), by = .(year, length = nchar(firm_CESD),
    digits_only = grepl("^[0-9]+$", firm_CESD))][order(year, length)])
export_aggregate("section_code_name_by_year", panel[, .(rows = .N,
  firms = uniqueN(firm_CESD)), by = .(year, ind_code, ind_name, cic2_code, cic2_name)])
export_aggregate("division_99_coverage", panel[cic2_code == 99L, .(rows = .N,
  three_digit_observed = sum(has_value(cic3_code)),
  four_digit_observed = sum(has_value(cic4_code))), by = .(year, cic2_name)][order(year)])
export_aggregate("field_coverage", rbindlist(lapply(fields[-1L], function(field) {
  result <- panel[, .(rows = .N, observed = sum(has_value(get(field))),
    distinct_observed = uniqueN(get(field)[has_value(get(field))])), by = year]
  result[, variable := field]
  result
})))

pollution <- as.data.table(zap_labels(read_dta(input_paths[["pollution"]])))
pollution[, name_clean := normalize_label(cic2_name)]
stopifnot(!anyDuplicated(pollution$name_clean), all(pollution$year == 2005))
panel[, pollution_name_code := pollution$cic2[
  match(normalize_label(cic2_name), pollution$name_clean)]]
panel[, pollution_name_conflict := observed_change(cic2_code, pollution_name_code)]
export_aggregate("pollution_register_exact_name_check", panel[, .(rows = .N,
  matched_names = sum(!is.na(pollution_name_code)),
  different_code_rows = sum(pollution_name_conflict),
  different_code_firms = uniqueN(firm_CESD[pollution_name_conflict])), by = year][order(year)])

# 2. Numeric membership and exact name comparisons at every level --------------
# Candidate membership never confers a validated 1994 interpretation.
membership_tables <- list()
name_tables <- list()
code_profiles <- list()
code_label_tables <- list()
later_name_tables <- list()
for (industry_level in 2:4) {
  code_field <- paste0("cic", industry_level, "_code")
  name_field <- paste0("cic", industry_level, "_name")
  reference <- official[level == industry_level]
  candidate_old <- unique(candidate$GB94 %/% 10^(4L - industry_level))
  index <- match(panel[[code_field]], reference$code_number)
  reference_by_name <- reference[, .(
    named_codes = paste(sort(unique(code_number)), collapse = ";")), by = name_clean]
  source_names <- normalize_label(panel[[name_field]])
  name_index <- match(source_names, reference_by_name$name_clean)
  compact <- panel[, .(firm_CESD, year, code = get(code_field),
    supplied_name = get(name_field))]
  compact[, `:=`(level = industry_level,
    official_2002_member = !is.na(index),
    unvalidated_candidate_1994_member = code %in% candidate_old,
    official_2002_name = reference$name[index],
    exact_name_2002_codes = reference_by_name$named_codes[name_index])]
  compact[, membership := fcase(is.na(code), "missing",
    official_2002_member & unvalidated_candidate_1994_member,
      "official_2002_and_unvalidated_candidate_1994",
    official_2002_member, "official_2002_only_relative_to_candidate",
    unvalidated_candidate_1994_member, "candidate_1994_only_absent_official_2002",
    default = "absent_both_reference_sets")]
  compact[, name_status := fcase(is.na(source_names), "missing_label",
    is.na(code), "code_missing_label_present",
    !is.na(index) & source_names == reference$name_clean[index],
      "exact_official_name_at_stored_code",
    !is.na(name_index), "exact_official_name_at_different_code",
    default = "label_not_exactly_in_official_2002")]
  panel[, (paste0("membership_cic", industry_level)) := compact$membership]
  panel[, (paste0("name_status_cic", industry_level)) := compact$name_status]
  membership_tables[[length(membership_tables) + 1L]] <- compact[, .(
    rows = .N, firms = uniqueN(firm_CESD)), by = .(year, level, membership)]
  name_tables[[length(name_tables) + 1L]] <- compact[, .(
    rows = .N, firms = uniqueN(firm_CESD)), by = .(year, level, name_status)]
  code_profiles[[length(code_profiles) + 1L]] <- compact[, .(
    rows = .N, firms = uniqueN(firm_CESD),
    distinct_nonblank_names = uniqueN(supplied_name[has_value(supplied_name)])),
    by = .(year, level, code, membership, official_2002_name)]
  code_label_tables[[length(code_label_tables) + 1L]] <- compact[, .(
    rows = .N, firms = uniqueN(firm_CESD)), by = .(year, level, code,
      supplied_name, membership, official_2002_name, name_status, exact_name_2002_codes)]
  later_name_tables[[length(later_name_tables) + 1L]] <- compact[year >= boundary_year,
    .(rows = .N, firms = uniqueN(firm_CESD), first_year = min(year), last_year = max(year)),
    by = .(level, code, supplied_name, official_2002_name, name_status)]
}
export_aggregate("numeric_membership_by_year", rbindlist(membership_tables))
export_aggregate("name_status_by_year", rbindlist(name_tables))
export_aggregate("code_membership_by_year", rbindlist(code_profiles))
export_aggregate("code_name_membership_by_year", rbindlist(code_label_tables))
export_aggregate("later_code_name_dictionary", rbindlist(later_name_tables))
export_aggregate("numeric_membership_overview", rbindlist(code_profiles)[, .(
  rows = sum(rows), distinct_codes = uniqueN(code, na.rm = TRUE)),
  by = .(year, level, membership)][order(level, year, membership)])
check_probe("membership_accounts_all_rows_levels",
  sum(tables$numeric_membership_by_year$rows) == nrow(panel) * 3L)
check_probe("names_account_all_rows_levels",
  sum(tables$name_status_by_year$rows) == nrow(panel) * 3L)

# 3. Observed histories; no stayer filter, no assumed economic continuity -------
message("Tracing supplied identifiers and labels through the early boundary.")
setorder(panel, firm_CESD, year)
history <- panel[, .(first_year = min(year), last_year = max(year),
  observed_years = .N, has_2003 = any(year == boundary_year),
  has_later = any(year >= boundary_year)), by = firm_CESD]
history_index <- match(panel$firm_CESD, history$firm_CESD)
panel[, `:=`(first_year = history$first_year[history_index],
  last_year = history$last_year[history_index],
  has_2003 = history$has_2003[history_index],
  has_later = history$has_later[history_index])]
export_aggregate("firm_history_coverage", history[, .(firms = .N),
  by = .(first_year, last_year, observed_years, has_2003, has_later)])
transition_summaries <- list()
early_pair_tables <- list()
for (field in c("ind_code", "ind_name", "cic2_code", "cic3_code", "cic4_code",
  "cic2_name", "cic3_name", "cic4_name", "setup_year")) {
  pairs <- panel[, .(firm_CESD, year, value = get(field))]
  if (is.character(pairs$value)) pairs[, value := normalize_label(value)]
  pairs[, `:=`(previous_year = shift(year), previous_value = shift(value)), by = firm_CESD]
  pairs <- pairs[!is.na(previous_year)]
  check_probe(paste0(field, "_pair_count"),
    nrow(pairs) == nrow(panel) - nrow(history))
  pairs[, `:=`(both_observed = has_value(value) & has_value(previous_value),
    changed = observed_change(previous_value, value))]
  result <- pairs[, .(pairs = .N, both_observed_pairs = sum(both_observed),
    changed_observed_pairs = sum(changed),
    observed_to_missing = sum(has_value(previous_value) & !has_value(value)),
    missing_to_observed = sum(!has_value(previous_value) & has_value(value)),
    both_missing = sum(!has_value(previous_value) & !has_value(value))),
    by = .(previous_year, year)]
  result[, field := field]
  transition_summaries[[length(transition_summaries) + 1L]] <- result
  if (field != "setup_year") {
    detail <- pairs[previous_year <= boundary_year & year <= boundary_year + 1L,
      .(pairs = .N, firms = uniqueN(firm_CESD)),
      by = .(previous_year, year, previous_value, value, both_observed, changed)]
    detail[, `:=`(field = field, previous_value = as.character(previous_value),
      value = as.character(value))]
    early_pair_tables[[length(early_pair_tables) + 1L]] <- detail
  }
}
export_aggregate("all_field_transition_summary", rbindlist(transition_summaries))
export_aggregate("early_transition_details", rbindlist(early_pair_tables, use.names = TRUE))

early <- copy(panel[year %in% early_years])
boundary <- panel[year == boundary_year]
first_later <- panel[year >= boundary_year, .SD[1L], by = firm_CESD]
later_index <- match(early$firm_CESD, first_later$firm_CESD)
boundary_index <- match(early$firm_CESD, boundary$firm_CESD)
early[, `:=`(first_later_year = first_later$year[later_index],
  has_2003 = !is.na(boundary_index), has_later = !is.na(later_index))]
for (field in c("ind_code", "ind_name", "cic2_code", "cic2_name", "cic3_code",
  "cic3_name", "cic4_code", "cic4_name", "setup_year")) {
  early[, (paste0("later_", field)) := first_later[[field]][later_index]]
  early[, (paste0("at_2003_", field)) := boundary[[field]][boundary_index]]
}
for (industry_level in 2:4) {
  code_field <- paste0("cic", industry_level, "_code")
  early[, (paste0("same_cic", industry_level, "_first_later")) :=
    has_later & has_value(get(code_field)) & has_value(get(paste0("later_", code_field))) &
      get(code_field) == get(paste0("later_", code_field))]
}
early[, same_cic4_name_first_later := has_later & has_value(cic4_name) &
  has_value(later_cic4_name) & normalize_label(cic4_name) == normalize_label(later_cic4_name)]
export_aggregate("early_membership_by_later_presence", early[, .(rows = .N,
  firms = uniqueN(firm_CESD), same_two_digit_first_later = sum(same_cic2_first_later),
  same_three_digit_first_later = sum(same_cic3_first_later),
  same_four_digit_first_later = sum(same_cic4_first_later),
  same_four_digit_name_first_later = sum(same_cic4_name_first_later),
  pollution_name_conflicts = sum(pollution_name_conflict)),
  by = .(year, membership_cic4, has_2003, has_later)])
export_aggregate("early_linkage_summary", early[, .(rows = .N,
  four_digit_observed = sum(has_value(cic4_code)),
  same_two_digit_first_later = sum(same_cic2_first_later),
  same_three_digit_first_later = sum(same_cic3_first_later),
  same_four_digit_first_later = sum(same_cic4_first_later),
  same_four_digit_name_first_later = sum(same_cic4_name_first_later),
  pollution_name_conflicts = sum(pollution_name_conflict)),
  by = .(year, has_2003, has_later)][order(year, -has_2003, -has_later)])
export_aggregate("early_name_status_by_later_presence", early[, .(rows = .N,
  firms = uniqueN(firm_CESD)),
  by = .(year, name_status_cic2, name_status_cic4, has_2003, has_later)])
export_aggregate("early_code_name_followup", early[, .(rows = .N,
  firms = uniqueN(firm_CESD)), by = .(year, cic2_code, cic2_name, cic3_code, cic3_name,
    cic4_code, cic4_name, membership_cic4, has_2003, first_later_year,
    later_cic2_code, later_cic2_name, later_cic3_code, later_cic3_name,
    later_cic4_code, later_cic4_name)])
export_aggregate("early_two_digit_name_conflict_followup", early[pollution_name_conflict == TRUE,
  .(rows = .N, firms = uniqueN(firm_CESD)), by = .(year, cic2_code, cic2_name,
    pollution_name_code, cic4_code, cic4_name, has_2003, first_later_year,
    later_cic2_code, later_cic2_name, later_cic4_code, later_cic4_name)])
check_probe("early_linkage_accounts_all_rows",
  sum(tables$early_membership_by_later_presence$rows) == nrow(early))
check_probe("early_detail_accounts_all_rows",
  sum(tables$early_code_name_followup$rows) == nrow(early))

# Balanced three-year histories expose stability without confusing exits with switches.
balanced_ids <- panel[year %in% 2001:2003, .N, by = firm_CESD][N == 3L, firm_CESD]
balanced <- panel[firm_CESD %in% balanced_ids & year %in% 2001:2003,
  .(code2_distinct = uniqueN(cic2_code), code3_distinct = uniqueN(cic3_code),
    code4_observed_distinct = uniqueN(cic4_code, na.rm = TRUE),
    code4_missing = anyNA(cic4_code),
    name2_observed_distinct = uniqueN(normalize_label(cic2_name), na.rm = TRUE),
    name4_observed_distinct = uniqueN(normalize_label(cic4_name), na.rm = TRUE)),
  by = firm_CESD]
export_aggregate("balanced_2001_2003_history", balanced[, .(firms = .N),
  by = setdiff(names(balanced), "firm_CESD")])

# 4. Narrow documented examples; no semantic mapping assigned to any record ----
# NBS Table 3 verifies oil/sugar correspondence. The probe only displays records
# carrying those numbers or literal supplied labels; it never chooses a code.
anchor_url <- paste0("https://www.stats.gov.cn/english/18round/papers/200501/",
  "t20050114_44579.html")
anchor_codes <- c(1321L, 1322L, 1331L, 1332L, 1334L, 1340L)
anchor_labels <- c("食用植物油加工业", "非食用植物油加工业", "甘蔗糖业", "甜菜糖业", "加工糖业")
anchor_rows <- panel[cic4_code %in% anchor_codes | cic4_name %in% anchor_labels]
export_aggregate("oil_sugar_code_label_examples", anchor_rows[, .(rows = .N,
  firms = uniqueN(firm_CESD)), by = .(year, cic2_code, cic2_name, cic3_code, cic3_name,
    cic4_code, cic4_name, membership_cic4, has_2003, has_later)][order(year, cic4_code)])
export_aggregate("oil_sugar_early_followup", early[
  cic4_code %in% anchor_codes | cic4_name %in% anchor_labels,
  .(rows = .N, firms = uniqueN(firm_CESD)), by = .(year, cic4_code, cic4_name,
    has_2003, first_later_year, later_cic4_code, later_cic4_name)])
export_aggregate("documented_example_context", data.table(
  evidence = c("NBS Table 3", "NBS Table 3", "NBS Table 3"),
  old_code_fact = c("1321", "1322", "1331;1332;1334"),
  new_code_fact = c("1331", "1332", "1340"),
  activity_fact = c("edible vegetable oil", "non-edible vegetable oil",
    "cane sugar; beet sugar; processed sugar"),
  source_url = anchor_url,
  use = "Illustrative documented facts only; no row-level assignment or conversion"
))

# 5. Save isolated evidence and validate preservation --------------------------
# Numeric membership and names are evidence columns, never replacement industries.
row_file <- file.path(work_dir, "cesd_activity_early_histories.rds")
saveRDS(list(rows = early, identifier_definition = "supplied firm_CESD, unverified recipe",
  source_row_definition = "one-based supplied DTA record order, before any sorting",
  method = "first observed same-ID year >= 2003; not an activity anchor or backfill rule"),
  row_file)
check_probe("source_and_reference_hashes_unchanged",
  identical(input_hashes, tools::md5sum(input_paths)),
  "Hashes checked before/after; concurrent reference edits require rerunning the probe.")
check_probe("missing_pairs_not_changes",
  identical(observed_change(c(NA, 1, 2), c(1, NA, 3)), c(FALSE, FALSE, TRUE)))
check_probe("blank_names_not_activity",
  identical(has_value(c(NA, "", " ", "a")), c(FALSE, FALSE, FALSE, TRUE)))
check_probe("aggregate_tables_no_identifiers", all(vapply(tables, function(value) {
  !any(c("firm_CESD", "firm_id", "source_row", "region6") %in% names(value))
}, logical(1))))
export_aggregate("verification_checks", rbindlist(checks))
export_aggregate("input_fingerprints", data.table(role = names(input_paths),
  path = unname(input_paths), md5 = unname(input_hashes)))
export_aggregate("probe_scope", data.table(
  source_rows = nrow(panel), source_firms = nrow(history),
  earliest_year = min(panel$year), latest_year = max(panel$year),
  early_rows = nrow(early), early_firms = uniqueN(early$firm_CESD),
  balanced_2001_2003_firms = nrow(balanced),
  canonical_recode = FALSE, baseline_freeze = FALSE,
  independent_activity_available = FALSE, regressions_run = FALSE
))
export_aggregate("runtime", data.table(item = c("R", "data.table", "haven", "stringi"),
  version = c(R.version.string, as.character(packageVersion("data.table")),
    as.character(packageVersion("haven")), as.character(packageVersion("stringi")))))
saveRDS(list(tables = tables, input_hashes = input_hashes,
  assumptions = c("Full 2002 code-list validation supplied by main/user",
    "Candidate 1994 membership is not validated official membership",
    "Same supplied ID is not independent proof of economic continuity",
    "Classification labels are not independent principal-activity observations"),
  session = sessionInfo()), file.path(output_dir, "cesd_activity_diagnostics.rds"))
message("CESD probe complete: aggregates and isolated early histories saved; no recode.")
