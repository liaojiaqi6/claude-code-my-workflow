# Independent verification of nearest pre-policy industry imputation.
# Author: project research workflow / Codex; 2026-10-26.
# Inputs: raw source keys/outcomes, conservative and new bundles, 2005 registers.
# Outputs: new aggregate verification files and a scoped project report.
# No imputation, preparation, or measurement helper is sourced or run.
# Run: Rscript --vanilla scripts/R/41_verify_industry_nearest_prepolicy.R
# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
set.seed(20261026)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
candidate_dir <- "Data/derived/industry_nearest_prepolicy_20261026"
parent_dir <- "Data/derived/industry_2002_20261024"
out_dir <- "output/industry_nearest_prepolicy_20261026"
report_path <- "quality_reports/industry_nearest_prepolicy_20261026.md"
script_path <- "scripts/R/41_verify_industry_nearest_prepolicy.R"
verifier_hash <- tools::md5sum(script_path)
manifest_path <- file.path(candidate_dir, "manifest.rds")
manifest <- readRDS(manifest_path)
parent <- readRDS(file.path(parent_dir, "manifest.rds"))
stopifnot(!dir.exists(out_dir), !file.exists(report_path))
checks <- list()
summaries <- list()

#' Record a named scalar assertion and stop immediately on failure.
#' @param name Assertion identity.
#' @param value Logical condition.
#' @return NULL invisibly.
check <- function(name, value) {
  passed <- isTRUE(value)
  checks[[length(checks) + 1L]] <<- data.table(test = name, passed = passed)
  if (!passed) stop("Verification failed: ", name, call. = FALSE)
  invisible(NULL)
}

#' Compare values, allowing storage attributes but not NA/NaN substitution.
#' @param name Assertion identity.
#' @param actual,expected Vectors with equal length and order.
#' @return NULL invisibly.
equal <- function(name, actual, expected) {
  if (is.factor(actual)) actual <- as.character(actual)
  if (is.factor(expected)) expected <- as.character(expected)
  check(name, isTRUE(all.equal(actual, expected, check.attributes = FALSE, tolerance = 0)) &&
    identical(is.na(actual), is.na(expected)) && identical(is.nan(actual), is.nan(expected)))
}

#' Verify a complete named hash set.
#' @param hashes Named MD5 vector.
#' @param label Assertion prefix.
#' @return NULL invisibly.
verify_hashes <- function(hashes, label) {
  check(paste0(label, ".schema"), length(hashes) > 0L && !is.null(names(hashes)) &&
    !anyDuplicated(names(hashes)) && !anyNA(hashes))
  check(paste0(label, ".bytes"), identical(hashes, tools::md5sum(names(hashes))))
}

# 1. Bind all inputs, original verification, and executed guard checks. ----------
for (field in c("inputs", "panels", "audit_hashes", "code_hashes", "protected")) {
  verify_hashes(manifest[[field]], paste0("candidate.", field))
}
verify_hashes(manifest$conservative_parent_hash, "conservative_parent")
for (field in c("panels", "inputs", "code_hashes", "audit_hashes", "protected")) {
  verify_hashes(parent[[field]], paste0("parent.", field))
}
check("recipient_years", identical(manifest$imputation_rule$recipient_years, 2001:2002))
check("donor_years", identical(manifest$imputation_rule$donor_years, 2001:2005))
check("mover_contract_unchanged", identical(manifest$mover_rules, parent$mover_rules))
guard <- readRDS(file.path(candidate_dir, "synthetic_test_results.rds"))
check("executed_guard_pass", guard$tests$status == "PASS" && all(guard$tests$checks$passed))
equal("guard_bound_to_executed_producers", guard$code_hashes, manifest$code_hashes)
verified <- readRDS("output/industry_harmonization/verification/verification.rds")
check("conservative_parent_verified", verified$status ==
  "PASS_IMPLEMENTATION_CONDITIONAL_ON_REFERENCES" && verified$all_checks_completed &&
  all(verified$tests$passed))
equal("parent_verification_bound", verified$manifest_md5,
  unname(tools::md5sum(file.path(parent_dir, "manifest.rds"))))
official <- fread("Data/reference/industry_2002/gb2002_official_codes.csv")
targets <- as.data.table(zap_labels(read_dta("Data/Target_11FYP.dta")))
industries <- as.data.table(zap_labels(read_dta("Data/pollution.dta")))
prices <- as.data.table(zap_labels(read_dta("Data/deflator_long.dta")))
prices[, cic2 := as.integer(ind2)]
check("register_keys", !anyDuplicated(targets$city) && !anyDuplicated(industries$cic2) &&
  !anyDuplicated(prices[, .(cic2, year)]))
for (definition in c("I1", "I3")) {
  so2 <- if (definition == "I1") industries$SO2_output_4 == 4 else industries$SO2_emis_4 == 4
  cod <- if (definition == "I1") industries$COD_output_4 == 4 else industries$COD_emis_4 == 4
  industries[, (definition) := ifelse(so2, ifelse(cod, "B", "S"), ifelse(cod, "C", "N"))]
}

#' Reconstruct nearest donors using independently indexed original histories.
#' @param dataset ASIF or CESD.
#' @return Verified new assignments; summary tables are aggregated separately.
verify_assignments <- function(dataset) {
  prefix <- tolower(dataset)
  basename <- paste0(prefix, "_industry_assignments.rds")
  original <- as.data.table(readRDS(file.path(parent_dir, basename)))
  actual <- as.data.table(readRDS(file.path(candidate_dir, basename)))
  equal(paste0(dataset, ".assignment_keys"), actual$source_row, original$source_row)
  check(paste0(dataset, ".unique_keys"), !anyDuplicated(actual$source_row) &&
    !anyDuplicated(actual[, .(firm_id, year)]))
  recipients <- which(original$year %in% c(2001, 2002) & is.na(original$cic2_2002))
  pool_rows <- which(original$year >= 2001 & original$year <= 2005 &
    !is.na(original$cic2_2002))
  pool_by_id <- split(pool_rows, as.character(original$firm_id[pool_rows]))
  expected <- lapply(2:4, function(level) original[[paste0("cic", level, "_2002")]])
  names(expected) <- paste0("cic", 2:4, "_2002")
  donor_records <- vector("list", length(recipients))
  metadata <- data.table(source_row = original$source_row[recipients],
    firm_id = original$firm_id[recipients], recipient_year = original$year[recipients],
    decision = "unresolved_no_prepolicy_donor", gap = NA_integer_, nearest_n = 0L,
    donor_years = "", donor_source_rows = "")
  for (j in seq_along(recipients)) {
    i <- recipients[j]
    candidates <- pool_by_id[[as.character(original$firm_id[i])]]
    if (!length(candidates)) next
    distances <- abs(original$year[candidates] - original$year[i])
    nearest <- candidates[distances == min(distances)]
    nearest <- nearest[order(original$year[nearest], original$source_row[nearest])]
    metadata[j, `:=`(gap = as.integer(min(distances)), nearest_n = length(nearest),
      donor_years = paste(original$year[nearest], collapse = ";"),
      donor_source_rows = paste(original$source_row[nearest], collapse = ";"))]
    if (length(unique(original$cic2_2002[nearest])) != 1L) {
      metadata[j, decision := "unresolved_equal_distance_industry_conflict"]
    } else {
      metadata[j, decision := "imputed_nearest_prepolicy"]
      for (field in names(expected)) {
        values <- original[[field]][nearest]
        if (anyNA(values) || length(unique(values)) != 1L) break
        expected[[field]][i] <- values[1L]
      }
    }
    donor_records[[j]] <- data.table(source_row = original$source_row[i],
      firm_id = original$firm_id[i], recipient_year = original$year[i],
      donor_source_row = original$source_row[nearest], donor_year = original$year[nearest],
      donor_cic2 = original$cic2_2002[nearest], donor_cic3 = original$cic3_2002[nearest],
      donor_cic4 = original$cic4_2002[nearest], donor_status = original$industry_mapping_status[nearest],
      gap = as.integer(min(distances)), decision = metadata$decision[j])
  }
  adopted <- metadata$decision == "imputed_nearest_prepolicy"
  imputed_rows <- recipients[adopted]
  for (field in names(expected)) equal(paste0(dataset, ".", field),
    actual[[field]], expected[[field]])
  equal(paste0(dataset, ".imputed_flags"), actual$industry_imputed,
    seq_len(nrow(actual)) %in% imputed_rows)
  expected_status <- original$industry_mapping_status
  expected_status[imputed_rows] <- "nearest_prepolicy_imputed"
  equal(paste0(dataset, ".mapping_status"), actual$industry_mapping_status, expected_status)
  expected_detail <- original$industry_resolution_level
  expected_detail[imputed_rows] <- ifelse(!is.na(expected$cic4_2002[imputed_rows]),
    "four_digit", ifelse(!is.na(expected$cic3_2002[imputed_rows]), "three_digit", "two_digit"))
  equal(paste0(dataset, ".resolution_detail"), actual$industry_resolution_level, expected_detail)
  mutable <- c(names(expected), "industry_mapping_status", "industry_resolution_level",
    "industry_rule_id", "industry_evidence_ref", "industry_mapping_note")
  for (field in setdiff(names(original), mutable)) {
    equal(paste0(dataset, ".immutable.", field), actual[[field]], original[[field]])
  }
  untouched <- setdiff(seq_len(nrow(original)), imputed_rows)
  for (field in mutable) {
    equal(paste0(dataset, ".untouched.", field), actual[[field]][untouched],
      original[[field]][untouched])
    snapshot <- paste0("industry_conservative_", sub("^industry_", "", field))
    equal(paste0(dataset, ".snapshot.", field), actual[[snapshot]], original[[field]])
  }
  for (level in 2:4) {
    values <- actual[[paste0("cic", level, "_2002")]]
    valid_codes <- official$code[official$level == level]
    check(paste0(dataset, ".valid_imputed_codes.", level),
      all(is.na(values[imputed_rows]) | values[imputed_rows] %in% valid_codes))
  }
  stored <- as.data.table(readRDS(file.path(candidate_dir,
    paste0(prefix, "_imputation_decisions.rds"))))
  setorder(stored, source_row)
  setorder(metadata, source_row)
  for (field in names(metadata)) equal(paste0(dataset, ".decisions.", field),
    stored[[field]], metadata[[field]])
  idx <- match(stored$source_row, actual$source_row)
  fields <- c(industry_imputation_status = "decision", industry_donor_gap = "gap",
    industry_nearest_donors = "nearest_n", industry_donor_years = "donor_years",
    industry_donor_source_rows = "donor_source_rows")
  for (field in names(fields)) equal(paste0(dataset, ".donor_metadata.", field),
    actual[[field]][idx], stored[[fields[[field]]]])
  nonrecipients <- setdiff(seq_len(nrow(actual)), idx)
  check(paste0(dataset, ".metadata_scope"),
    all(actual$industry_imputation_status[nonrecipients] == "not_requested") &&
    all(actual$industry_nearest_donors[nonrecipients] == 0L) &&
    all(is.na(actual$industry_donor_gap[nonrecipients])))
  for (level in 2:4) equal(paste0(dataset, ".decision_code.", level),
    stored[[paste0("new_cic", level)]], actual[[paste0("cic", level, "_2002")]][idx])
  equal(paste0(dataset, ".conservative_reason"), stored$conservative_status,
    original$industry_mapping_status[idx])
  equal(paste0(dataset, ".candidate_provenance"), stored$candidate_cic2,
    original$industry_candidate_cic2[idx])
  equal(paste0(dataset, ".candidate_exhaustiveness_provenance"),
    stored$candidate_set_exhaustive, original$industry_candidate_set_exhaustive[idx])
  outside <- vapply(seq_len(nrow(stored)), function(i) {
    if (stored$decision[i] != "imputed_nearest_prepolicy") return(NA)
    codes <- suppressWarnings(as.integer(strsplit(stored$candidate_cic2[i], ";",
      fixed = TRUE)[[1L]]))
    codes <- codes[!is.na(codes)]
    if (!length(codes)) return(NA)
    !stored$new_cic2[i] %in% codes
  }, logical(1))
  equal(paste0(dataset, ".candidate_conflicts"), stored$outside_listed_candidates, outside)
  equal(paste0(dataset, ".exhaustive_conflicts"), stored$conflicts_exhaustive_candidates,
    !is.na(outside) & outside & original$industry_candidate_set_exhaustive[idx])
  equal(paste0(dataset, ".assignment_candidate_flag"),
    actual$industry_outside_listed_candidates[idx], stored$outside_listed_candidates)
  equal(paste0(dataset, ".assignment_exhaustive_flag"),
    actual$industry_conflicts_exhaustive_candidates[idx], stored$conflicts_exhaustive_candidates)
  expected_donors <- if (any(lengths(donor_records) > 0L)) rbindlist(donor_records) else
    data.table(source_row = original$source_row[integer()],
      firm_id = original$firm_id[integer()], recipient_year = original$year[integer()],
      donor_source_row = original$source_row[integer()], donor_year = original$year[integer()],
      donor_cic2 = integer(), donor_cic3 = integer(), donor_cic4 = integer(),
      donor_status = character(), gap = integer(), decision = character())
  setorder(expected_donors, source_row, donor_year, donor_source_row)
  actual_donors <- as.data.table(readRDS(file.path(candidate_dir,
    paste0(prefix, "_nearest_donors.rds"))))
  setorder(actual_donors, source_row, donor_year, donor_source_row)
  for (field in names(expected_donors)) equal(paste0(dataset, ".donors.", field),
    actual_donors[[field]], expected_donors[[field]])
  summaries[[paste0(dataset, "_imputation")]] <<- stored[,
    .(rows = .N, firms = uniqueN(firm_id)), by = decision]
  summaries[[paste0(dataset, "_donor_gaps")]] <<- stored[,
    .(rows = .N, firms = uniqueN(firm_id)), by = .(decision, gap)]
  summaries[[paste0(dataset, "_conflicts")]] <<- stored[,
    .(rows = .N, firms = uniqueN(firm_id)),
    by = .(decision, outside_listed_candidates, conflicts_exhaustive_candidates)]
  actual
}

#' Reconstruct keys/geography from the unchanged source files.
#' @param dataset ASIF or CESD.
#' @param assignments Independently verified imputed assignments.
#' @return Minimal source panel before the unchanged sample filters.
read_source_keys <- function(dataset, assignments) {
  columns <- if (dataset == "ASIF") c("firm_id", "year", "cic2_code", "cic3_code",
    "cic4_code", "employment", "va_gen", "op_profit", "gross_output", "sales_revenue",
    "fixed_assets") else c("firm_CESD", "year", "cic2_code", "cic3_code", "cic4_code",
      "cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov", "so2_remov", "ww_num",
      "exhaust_num", "output_CESD", "coal_use", "ww_emis", "water_use", "ww_cap",
      "desulfur_num", "desulfur_cap", "cod_remov_new")
  path <- if (dataset == "ASIF") "Data/ASIF0109.dta" else "Data/CESD0110_raw.dta"
  raw <- as.data.table(zap_labels(read_dta(path, col_select = tidyselect::all_of(columns))))
  raw[, source_row := .I]
  if (dataset == "CESD") raw[, firm_id := firm_CESD]
  raw <- raw[year %in% 2001:2009]
  ai <- match(raw$source_row, assignments$source_row)
  check(paste0(dataset, ".complete_source_assignment_keys"), !anyNA(ai) &&
    nrow(raw) == nrow(assignments))
  equal(paste0(dataset, ".source_firm"), raw$firm_id, assignments$firm_id[ai])
  equal(paste0(dataset, ".source_year"), raw$year, assignments$year[ai])
  for (level in 2:4) {
    value <- suppressWarnings(as.numeric(as.character(raw[[paste0("cic", level, "_code")]])))
    value[!is.finite(value) | value <= 0 | value != trunc(value) |
      value > .Machine$integer.max] <- NA_real_
    equal(paste0(dataset, ".raw_codes.", level), as.integer(value),
      assignments[[paste0("code", level)]][ai])
  }
  geo <- as.data.table(readRDS(file.path("Data/derived/geography_2005_audit",
    paste0(tolower(dataset), "_row_crosswalk.rds"))))
  gi <- match(raw$source_row, geo$source_row)
  check(paste0(dataset, ".complete_geography_keys"), !anyNA(gi))
  equal(paste0(dataset, ".geo_firm"), raw$firm_id, geo$firm_id[gi])
  equal(paste0(dataset, ".geo_year"), raw$year, geo$year[gi])
  raw[, `:=`(city = as.integer(geo$city_2005[gi]), prov = as.integer(geo$province_2005[gi]),
    cic2 = assignments$cic2_2002[ai])]
  raw
}

#' Verify a panel's exact membership, assignments, targets, and unchanged common fields.
#' @param basename Candidate and conservative panel filename.
#' @param expected Independently reconstructed rows after filtering.
#' @param assignments Full candidate assignments.
#' @param dataset ASIF or CESD.
#' @return NULL invisibly; only aggregate comparisons are retained.
verify_panel <- function(basename, expected, assignments, dataset) {
  actual <- as.data.table(readRDS(file.path(candidate_dir, basename)))
  setorder(expected, source_row)
  equal(paste0(basename, ".membership"), actual$source_row, expected$source_row)
  check(paste0(basename, ".unique_firm_year"), !anyDuplicated(actual[, .(firm_id, year)]))
  for (field in c("firm_id", "year", "city", "prov", "cic2")) {
    equal(paste0(basename, ".", field), actual[[field]], expected[[field]])
  }
  ti <- match(actual$city, targets$city)
  ii <- match(actual$cic2, industries$cic2)
  ai <- match(actual$source_row, assignments$source_row)
  check(paste0(basename, ".register_matches"), !anyNA(ti) && !anyNA(ii) && !anyNA(ai))
  equal(paste0(basename, ".so2_target"), actual$SO2Target, targets$SO2_Target[ti])
  equal(paste0(basename, ".cod_target"), actual$CODTarget, targets$COD_Target[ti])
  expected_post <- as.integer(expected$year >= 2006L)
  equal(paste0(basename, ".policy_timing"), actual$Post, expected_post)
  for (definition in c("I1", "I3")) equal(paste0(basename, ".", definition),
    actual[[definition]], industries[[definition]][ii])
  provenance <- names(assignments)[grepl("^industry_|^cic[234]_2002$", names(assignments))]
  for (field in provenance) equal(paste0(basename, ".provenance.", field),
    actual[[field]], assignments[[field]][ai])
  if (dataset == "ASIF") {
    equal(paste0(basename, ".year_c"), actual$year_c, expected$year - 2001L)
    so2 <- as.integer(industries$SO2_emis_4[ii] == 4L)
    cod <- as.integer(industries$COD_emis_4[ii] == 4L)
    group_values <- list(SO2 = so2, COD = cod,
      both = as.integer(so2 == 1L & cod == 1L),
      SO2_only = as.integer(so2 == 1L & cod == 0L),
      COD_only = as.integer(cod == 1L & so2 == 0L))
    for (field in names(group_values)) equal(paste0(basename, ".legacy_group.", field),
      actual[[field]], group_values[[field]])
    for (definition in c("I1", "I3")) {
      for (pollutant in c("so2", "cod")) {
        field <- paste0(definition, "_", pollutant)
        quantile <- paste0(toupper(pollutant), if (definition == "I1")
          "_output_4" else "_emis_4")
        equal(paste0(basename, ".group_flag.", field), actual[[field]],
          as.integer(industries[[quantile]][ii] == 4L))
      }
    }
    for (field in c("city", "year", "cic2", "prov")) {
      equal(paste0(basename, ".factor.", field), as.character(actual[[paste0(field, "_f")]]),
        as.character(expected[[field]]))
    }
    for (year in 2001:2009) equal(paste0(basename, ".year_indicator.", year),
      actual[[paste0("x", year - 2000L)]], as.integer(expected$year == year))
    specifications <- list(
      list(target = targets$COD_Target[ti], group = group_values$both,
        static = "CODTarget_Post_both", prefix = "COD_both"),
      list(target = targets$SO2_Target[ti], group = group_values$both,
        static = "SO2Target_Post_both", prefix = "SO2_both"),
      list(target = targets$COD_Target[ti], group = group_values$COD_only,
        static = "CODTarget_Post_COD_only", prefix = "COD_only"),
      list(target = targets$SO2_Target[ti], group = group_values$SO2_only,
        static = "SO2Target_Post_SO2_only", prefix = "SO2_only"))
    suffixes <- c("pre5", "pre4", "pre3", "pre2", "pre1", "post1", "post2", "post3", "post4")
    for (specification in specifications) {
      exposure <- specification$target * specification$group
      equal(paste0(basename, ".static.", specification$static),
        actual[[specification$static]], exposure * expected_post)
      for (k in seq_along(suffixes)) {
        field <- paste0(specification$prefix, suffixes[k])
        event_value <- if (k == 5L) rep(0, nrow(actual)) else
          exposure * as.integer(expected$year == 2000L + k)
        equal(paste0(basename, ".event.", field), actual[[field]], event_value)
      }
    }
    pi <- prices[actual, on = .(cic2, year), which = TRUE]
    check(paste0(basename, ".price_match"), !anyNA(pi))
    for (field in c("pj", "ipj", "ph")) equal(paste0(basename, ".price.", field),
      actual[[field]], prices[[field]][pi])
    numerators <- c(rva = "va_gen", rprofit = "op_profit", rfixed = "fixed_assets",
      routput = "gross_output", rsales = "sales_revenue")
    for (field in names(numerators)) {
      price <- if (field == "rfixed") prices$ipj[pi] else prices$pj[pi]
      equal(paste0(basename, ".real.", field), actual[[field]],
        expected[[numerators[[field]]]] / price * 100)
      equal(paste0(basename, ".nominal.", field), actual[[numerators[[field]]]],
        expected[[numerators[[field]]]])
    }
    equal(paste0(basename, ".lnemp"), actual$lnemp, log(expected$employment))
    equal(paste0(basename, ".lnsales"), actual$lnsales, log(actual$rsales))
    equal(paste0(basename, ".lnoutput"), actual$lnoutput, log(actual$routput))
  } else {
    history <- expected[, .(observed_years = uniqueN(year), has_pre = any(year < 2006L),
      has_post = any(year >= 2006L)), by = firm_id]
    hi <- match(expected$firm_id, history$firm_id)
    for (field in c("observed_years", "has_pre", "has_post")) {
      equal(paste0(basename, ".history.", field), actual[[field]], history[[field]][hi])
    }
    check(paste0(basename, ".eligible_flags"), all(actual$eligible_firm) &&
      !any(actual$invalid_assignment))
    raw_fields <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov", "so2_remov",
      "ww_num", "exhaust_num", "output_CESD", "coal_use", "ww_emis", "water_use", "ww_cap",
      "desulfur_num", "desulfur_cap", "cod_remov_new")
    clean <- lapply(raw_fields, function(field) {
      value <- expected[[field]]
      value[!is.finite(value) | value < 0] <- NA_real_
      value
    })
    names(clean) <- raw_fields
    recode <- basename == "cesd_zero_missing_panel.rds"
    for (pollutant in c("cod", "so2")) {
      emitted <- clean[[paste0(pollutant, "_emis")]]
      removed <- clean[[paste0(pollutant, "_remov")]]
      generated <- clean[[paste0(pollutant, "_gen")]]
      valid_share <- is.finite(emitted) & is.finite(removed) & is.finite(generated) &
        generated > 0 & abs(generated - emitted - removed) <=
        0.01 * pmax(generated, emitted + removed, 1) & removed <= generated
      equal(paste0(basename, ".", pollutant, ".removal_share"),
        actual[[paste0(pollutant, "_removal_share")]],
        ifelse(valid_share, removed / generated, NA_real_))
      if (recode) {
        zero <- is.finite(emitted) & emitted == 0
        equal(paste0(basename, ".", pollutant, ".zero_flag"),
          actual[[paste0(pollutant, "_zero_recoded")]], zero)
        emitted[zero] <- NA_real_
        clean[[paste0(pollutant, "_emis")]] <- emitted
      }
      value <- clean$output_CESD
      derived <- list(emis = emitted, tons = emitted / 1000, gen_tons = generated / 1000,
        intensity = ifelse(value > 0, emitted / value, NA_real_))
      for (field in names(derived)) equal(paste0(basename, ".", pollutant, ".", field),
        actual[[paste0(pollutant, "_", field)]], derived[[field]])
      equal(paste0(basename, ".ln_", pollutant), actual[[paste0("ln_", pollutant)]],
        log(ifelse(emitted > 0, emitted, NA_real_)))
      equal(paste0(basename, ".ln_", pollutant, "_intensity"),
        actual[[paste0("ln_", pollutant, "_intensity")]],
        log(ifelse(emitted > 0 & value > 0, emitted / value, NA_real_)))
    }
    for (field in raw_fields) equal(paste0(basename, ".measure.", field),
      actual[[field]], clean[[field]])
    equal(paste0(basename, ".ww_facility"), actual$ww_facility,
      as.numeric(clean$ww_num > 0))
    equal(paste0(basename, ".exhaust_facility"), actual$exhaust_facility,
      as.numeric(clean$exhaust_num > 0))
  }
  old <- as.data.table(readRDS(file.path(parent_dir, basename)))
  common <- which(actual$source_row %in% old$source_row)
  oi <- match(actual$source_row[common], old$source_row)
  exceptions <- "unresolved_industry_rows"
  for (field in setdiff(names(old), exceptions)) equal(paste0(basename, ".common.", field),
    actual[[field]][common], old[[field]][oi])
  summaries[[paste0(basename, "_counts")]] <<- data.table(
    sample = c("Conservative", "Nearest pre-policy"), rows = c(nrow(old), nrow(actual)),
    firms = c(uniqueN(old$firm_id), uniqueN(actual$firm_id)),
    cities = c(uniqueN(old$city), uniqueN(actual$city)))
  summaries[[paste0(basename, "_membership")]] <<- data.table(
    group = c("Common", "Conservative only", "Nearest only"),
    rows = c(length(common), sum(!old$source_row %in% actual$source_row),
      sum(!actual$source_row %in% old$source_row)))
  summaries[[paste0(basename, "_imputed")]] <<- actual[,
    .(rows = .N, firms = uniqueN(firm_id)), by = industry_imputed]
  invisible(NULL)
}

# 2. ASIF: join before checking moves, then finite targets. ----------------------
message("Verifying ASIF donor selection and complete panel membership.")
a <- verify_assignments("ASIF")
x <- read_source_keys("ASIF", a)
unknown <- x[, .(unresolved_industry_rows = sum(is.na(cic2))), by = firm_id]
x <- x[!is.na(city) & city %in% targets$city & cic2 %in% industries$cic2]
flags <- x[, .(n_industries = length(unique(cic2)), n_cities = length(unique(city)),
  observed_years = .N, first_year = min(year), last_year = max(year)), by = firm_id]
flags[, `:=`(industry_switch = n_industries > 1L, city_switch = n_cities > 1L)]
labels <- c("No observed switch", "City only", "Industry only", "Both industry and city")
flags[, exclusion := labels[1L + 2L * industry_switch + city_switch]]
actual_flags <- as.data.table(readRDS(file.path(candidate_dir, "asif_firm_switch_flags.rds")))
fi <- match(flags$firm_id, actual_flags$firm_id)
check("ASIF.flag_set", !anyNA(fi) && nrow(flags) == nrow(actual_flags))
for (field in names(flags)) equal(paste0("ASIF.flags.", field),
  actual_flags[[field]][fi], flags[[field]])
equal("ASIF.unknown_history_counts", actual_flags$unresolved_industry_rows[fi],
  unknown$unresolved_industry_rows[match(flags$firm_id, unknown$firm_id)])
verify_panel("asif_analysis_sample.rds", copy(x), a, "ASIF")
x <- x[firm_id %in% flags[exclusion == "No observed switch", firm_id]]
ti <- match(x$city, targets$city)
x <- x[is.finite(targets$SO2_Target[ti]) & is.finite(targets$COD_Target[ti])]
verify_panel("asif_stayer_sample.rds", x, a, "ASIF")
rm(a, x, flags, actual_flags, unknown)
invisible(gc())

# 3. CESD: full-history flags before sector, targets and pre/post support. --------
message("Verifying CESD donor selection and full-history sample exclusions.")
a <- verify_assignments("CESD")
x <- read_source_keys("CESD", a)
flags <- x[, .(invalid_assignment = any(is.na(cic2) | is.na(city) | is.na(prov) |
    (!is.na(city) & !is.na(prov) & city %/% 100L != prov)),
  unresolved_industry = anyNA(cic2), industry_switch = length(unique(cic2)) > 1L,
  resolved_industry_switch = length(unique(cic2[!is.na(cic2)])) > 1L,
  city_switch = length(unique(city)) > 1L), by = firm_id]
flags[, eligible_firm := !(invalid_assignment | industry_switch | city_switch)]
actual_flags <- as.data.table(readRDS(file.path(candidate_dir, "cesd_firm_switch_flags.rds")))
fi <- match(flags$firm_id, actual_flags$firm_id)
check("CESD.flag_set", !anyNA(fi) && nrow(flags) == nrow(actual_flags))
for (field in names(flags)) equal(paste0("CESD.flags.", field),
  actual_flags[[field]][fi], flags[[field]])
x <- x[firm_id %in% flags[eligible_firm == TRUE, firm_id] & cic2 %in% industries$cic2]
ti <- match(x$city, targets$city)
x <- x[is.finite(targets$SO2_Target[ti]) & is.finite(targets$COD_Target[ti])]
periods <- x[, .(both = any(year < 2006) && any(year >= 2006)), by = firm_id]
x <- x[firm_id %in% periods[both == TRUE, firm_id]]
verify_panel("cesd_stayer_panel.rds", copy(x), a, "CESD")
verify_panel("cesd_zero_missing_panel.rds", x, a, "CESD")
rm(a, x, flags, actual_flags)
invisible(gc())

# 4. Preserve protected bytes and save verification plus a readable scoped report.
for (field in c("inputs", "panels", "audit_hashes", "code_hashes", "protected")) {
  verify_hashes(manifest[[field]], paste0("after.", field))
}
verify_hashes(verifier_hash, "verifier_unchanged")
result <- list(status = "PASS_IMPLEMENTATION_CONDITIONAL_ON_CONTINUITY_ASSUMPTION",
  manifest_md5 = tools::md5sum(manifest_path), verifier_md5 = verifier_hash,
  tests = rbindlist(checks), summaries = summaries, models_run = FALSE,
  finished = format(Sys.time(), tz = "UTC", usetz = TRUE), session = sessionInfo())
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(result, file.path(out_dir, "verification.rds"))
fwrite(result$tests, file.path(out_dir, "checks.csv"), bom = TRUE)
for (name in names(summaries)) fwrite(summaries[[name]],
  file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
count_lines <- unlist(lapply(c("asif_stayer_sample.rds", "cesd_stayer_panel.rds"), function(name) {
  t <- summaries[[paste0(name, "_counts")]]
  paste0("- ", name, ": ", format(t$rows[1L], big.mark = ","), " to ",
    format(t$rows[2L], big.mark = ","), " firm-years; ",
    format(t$firms[1L], big.mark = ","), " to ", format(t$firms[2L], big.mark = ","), " firms.")
}))
imputation_lines <- unlist(lapply(c("ASIF", "CESD"), function(dataset) {
  t <- summaries[[paste0(dataset, "_imputation")]]
  paste0("- ", dataset, " / ", t$decision, ": ", format(t$rows, big.mark = ","),
    " rows on ", format(t$firms, big.mark = ","), " distinct supplied IDs.")
}))
conflict_lines <- unlist(lapply(c("ASIF", "CESD"), function(dataset) {
  t <- summaries[[paste0(dataset, "_conflicts")]]
  paste0("- ", dataset, ": ", sum(t$rows[t$conflicts_exhaustive_candidates]),
    " imputed rows conflict with an exhaustive original two-digit candidate set; ",
    sum(t$rows[!is.na(t$outside_listed_candidates) & t$outside_listed_candidates]),
    " are outside the listed two-digit candidates in total (including nonexhaustive lists).")
}))
lines <- c("# Nearest pre-policy industry imputation", "", "Date: 2026-10-26.", "",
  "## Rule and interpretation", "",
  "Only previously unresolved 2001-2002 industries are imputed. Donors are the same",
  "supplied firm's original supported harmonized assignments in 2001-2005, minimizing",
  "absolute year distance. Imputed rows never become donors. Equally near donors must",
  "agree at two digits; otherwise the recipient remains unresolved. Only common code",
  "detail is retained. Every original code, conservative decision and donor is preserved.", "",
  "This assumes industry continuity over the donor gap. It is not verified contemporaneous",
  "activity evidence and can conceal an early real switch. Known industries in 2001-2002",
  "and all 2003-2009 assignments remain unchanged. No post-policy donor, whole-panel",
  "industry freeze, regression rerun, administrative-type exclusion, or slide edit is made.", "",
  "## Imputation counts", "", imputation_lines, "",
  "Counts refer to source observations across the original input populations, not necessarily",
  "manufacturing observations retained in estimation. Firms can appear in multiple reason",
  "categories; do not sum distinct-firm counts across categories.", "",
  "## Candidate-set conflicts", "", conflict_lines, "",
  "These flags indicate tension between the borrowed industry and the original code's",
  "supported two-digit interpretations. They do not establish which field is economically correct.",
  "These are two-digit conflict flags, not an audit of disagreements within a two-digit industry.",
  "The user-authorized nearest-record rule is applied, but these cases must not be described",
  "as confirmed harmonization corrections. Their imputation may conceal a genuine switch.", "",
  "## Final sample comparison", "", count_lines, "",
  "ASIF preserves mover checks after target/industry joins, followed by finite targets.",
  "CESD preserves whole-history invalid-assignment and mover exclusions, then manufacturing,",
  "finite targets and pre/post support. Zero-to-missing outcome definitions remain unchanged.", "",
  "Only early industry assignments change. Reapplying firm-level exclusions can nevertheless",
  "change which later-year observations enter the analytical samples.", "",
  "## Audit trail and limitations", "",
  "Private assignment, recipient-decision and nearest-donor RDS files are in",
  "`Data/derived/industry_nearest_prepolicy_20261026/`, alongside the rebuilt panels.",
  "`industry_imputed`, donor years/gap, conservative snapshots and candidate-conflict flags",
  "distinguish imputation from a verified conversion. Candidate conflicts are flagged, not",
  "silently removed under a different rule. The conservative release and manual-review",
  "exports remain unchanged. ASIF upstream cleaning and price-series provenance limits,",
  "and CESD supplied-ID and upstream coding limitations, are not resolved by imputation.", "",
  "## Verification", "",
  paste0(nrow(result$tests), " independent assertions and ", nrow(guard$tests$checks),
    " synthetic helper checks passed. ", length(manifest$protected),
    " protected files matched their pre-run hashes."),
  "The verifier reconstructs donors and sample membership without sourcing the producer",
  "or imputation helper, checks code scope, raw keys, assignments, target/group joins,",
  "policy timing on every row, ASIF static/event interactions, and candidate-flag provenance,",
  "ASIF repricing, CESD outcome construction and unchanged common-panel fields.",
  "This verifies implementation, not",
  "the assumption of historical activity continuity. Aggregate diagnostics and the bound",
  "verification object are in `output/industry_nearest_prepolicy_20261026/`.", "",
  paste0("Candidate manifest MD5: `", unname(result$manifest_md5), "`."))
writeLines(lines, report_path, useBytes = TRUE)
message("Nearest-prepolicy verification: ", nrow(result$tests), " assertions passed.")
