# Independent, data-only verification of the versioned end-2005 panels.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: private original-geography extracts, audited crosswalks, source registers,
#         six versioned panels, provenance manifests, and historical panels.
# Outputs: aggregate RDS/CSV ONLY in output/geography_2005_audit/verification/.
# No preparation scripts are sourced, no models are loaded/fitted, and no canonical
# data/results are written. Run only after 31/33/34 finish and upstream is frozen:
# Rscript --vanilla scripts/R/35_verify_geography_2005_panels.R --run

# 0. Dependencies and entry point ----------------------------------------------
library(data.table)
library(haven)

#' Independently verify the sealed panels without changing any input file.
#' @return Aggregate report invisibly; writes aggregate reports and stops on error.
#'   Membership is reconstructed from original extracts, never from new flags.
verify_geography_2005_panels <- function() {
  version <- "geography_2005_20261023"
  private_dir <- "Data/derived/geography_2005_audit"
  panel_dir <- file.path("Data/derived", version)
  audit_root <- "output/geography_2005_audit"
  report_dir <- file.path(audit_root, "verification")
  script_path <- "scripts/R/35_verify_geography_2005_panels.R"
  manifest_path <- file.path(panel_dir, "manifest.rds")
  mapping_path <- file.path(audit_root, "mapping/mapping_audit.rds")
  inventory_path <- file.path(audit_root, "inventory/inventory.rds")
  reference_path <- file.path(audit_root, "reference/mca_2005_codes.csv")
  ancestor_path <- file.path(private_dir, "asif_ancestor_source.rds")
  ancestor_audit_path <- file.path(private_dir, "asif_ancestor_audit.rds")
  exceptions_path <- "scripts/config/geography_2005_partial_transfers.csv"
  panel_files <- file.path(panel_dir, c("asif_analysis_sample.rds",
    "asif_stayer_sample.rds", "asif_firm_switch_flags.rds", "cesd_stayer_panel.rds",
    "cesd_zero_missing_panel.rds", "cesd_firm_switch_flags.rds"))
  historical_files <- c("Data/analysis_sample.rds",
    "output/stable_firm_benchmarks/stayer_sample.rds",
    "output/cesd_pollution_behavior/cesd_stayer_panel.rds",
    "output/cesd_zero_missing_steps/analysis_panel.rds")
  analysis_years <- 2001:2009
  policy_year <- 2006L
  reference_year <- 2005L
  tests <- list()
  tables <- list()
  protected_hashes <- character()
  manifest_version <- NA_character_
  section <- "initialization"
  started_at <- format(Sys.time(), tz = "UTC", usetz = TRUE)

  #' Record a named, aggregate assertion; fail before using suspect inputs.
  #' @param name Stable test identifier, never a firm identifier.
  #' @param passed Scalar logical result.
  #' @param examined Number of units examined, not an expected sample size.
  #' @param failures Number of mismatches, when available.
  #' @return NULL invisibly, or an error after recording the failure.
  check <- function(name, passed, examined = NA_real_, failures = NA_real_) {
    ok <- isTRUE(passed)
    tests[[length(tests) + 1L]] <<- data.table(test = name, section = section,
      passed = ok, examined = as.numeric(examined), failures = as.numeric(failures))
    if (!ok) stop("Verification failed: ", name, call. = FALSE)
    invisible(NULL)
  }

  #' Compare vectors exactly, allowing only integer/double storage differences.
  #' @param actual Observed vector.
  #' @param expected Independently reconstructed vector.
  #' @return Logical equality vector; NA and NaN are distinguished for numerics.
  equal_values <- function(actual, expected) {
    if (length(actual) != length(expected)) return(FALSE)
    if (is.factor(actual)) actual <- as.character(actual)
    if (is.factor(expected)) expected <- as.character(expected)
    compatible <- (is.numeric(actual) && is.numeric(expected)) ||
      identical(typeof(actual), typeof(expected))
    if (!compatible) return(rep(FALSE, length(actual)))
    same <- (is.na(actual) & is.na(expected)) |
      (!is.na(actual) & !is.na(expected) & actual == expected)
    same[is.na(same)] <- FALSE
    if (is.numeric(actual) && is.numeric(expected)) {
      same <- same & (is.nan(actual) == is.nan(expected))
    }
    same
  }

  #' Assert vector equality without exporting differing observations.
  #' @param name Test identifier.
  #' @param actual Observed vector.
  #' @param expected Independent expected vector.
  #' @return NULL invisibly.
  check_values <- function(name, actual, expected) {
    same <- equal_values(actual, expected)
    check(name, length(actual) == length(expected) && all(same),
      max(length(actual), length(expected)), sum(!same))
  }

  #' Require columns before accessing them (NULL must not pass an empty test).
  #' @param x Data frame.
  #' @param fields Required column names.
  #' @param label Test prefix.
  #' @return NULL invisibly.
  check_columns <- function(x, fields, label) {
    check(paste0(label, ".schema"), is.data.frame(x) &&
      all(fields %in% names(x)) && !anyDuplicated(names(x)), length(fields),
      length(setdiff(fields, names(x))))
  }

  #' Fingerprint files BEFORE reading; retain the first hash for the final check.
  #' @param paths Input paths, relative to the project root.
  #' @return NULL invisibly.
  protect_files <- function(paths) {
    paths <- unique(paths)
    check("input_files_exist", all(file.exists(paths)), length(paths),
      sum(!file.exists(paths)))
    fresh <- setdiff(paths, names(protected_hashes))
    if (length(fresh)) {
      hashes <- tools::md5sum(fresh)
      check("input_files_hashable", !anyNA(hashes), length(hashes), sum(is.na(hashes)))
      protected_hashes <<- c(protected_hashes, hashes)
    }
    invisible(NULL)
  }

  #' Read an RDS after registering a nonmutation fingerprint.
  #' @param path Input file.
  #' @return Deserialized object; no source/preparation code is executed.
  read_rds <- function(path) {
    protect_files(path)
    readRDS(path)
  }

  #' Validate one sealed, nonempty named hash vector against the actual files.
  #' @param hashes Expected named MD5 vector.
  #' @param label Manifest scope.
  #' @param required Paths that must appear in this hash set.
  #' @return NULL invisibly.
  check_hashes <- function(hashes, label, required = character()) {
    valid <- is.character(hashes) && length(hashes) > 0L &&
      !is.null(names(hashes)) && !anyNA(hashes) && !anyNA(names(hashes)) &&
      !anyDuplicated(names(hashes)) && all(nzchar(names(hashes))) &&
      all(grepl("^[[:xdigit:]]{32}$", hashes)) && all(required %in% names(hashes))
    check(paste0(label, ".hash_schema"), valid)
    protect_files(names(hashes))
    actual <- unname(protected_hashes[names(hashes)])
    check_values(paste0(label, ".hashes"), actual, unname(hashes))
    tables[[paste0("hash_", label)]] <<- data.table(scope = label,
      files = length(hashes), matching_hashes = sum(actual == unname(hashes)))
    invisible(NULL)
  }

  #' Inventory historical artifacts for an actual verification-interval guard.
  #' @return Paths only. This is NOT evidence of their pre-preparation hashes.
  historical_inventory <- function() {
    paths <- unlist(lapply(c("output", "Figures", "Slides", "Paper"), function(root) {
      list.files(root, recursive = TRUE, full.names = TRUE, all.files = TRUE)
    }), use.names = FALSE)
    paths <- paths[!startsWith(paths, paste0(audit_root, "/"))]
    paths <- c(paths, list.files("Data", pattern = "\\.rds$", full.names = TRUE))
    sort(unique(paths[!dir.exists(paths)]))
  }

  #' Validate unique, nonmissing firm-year and source-row keys.
  #' @param panel Panel or original extract.
  #' @param label Test prefix.
  #' @return NULL invisibly.
  check_keys <- function(panel, label) {
    check_columns(panel, c("firm_id", "year", "source_row"), label)
    check(paste0(label, ".nonempty"), nrow(panel) > 0L, nrow(panel))
    check(paste0(label, ".firm_year_keys"), !anyNA(panel$firm_id) &&
      all(nzchar(trimws(as.character(panel$firm_id)))) &&
      all(panel$year %in% analysis_years) &&
      !anyDuplicated(panel[, .(firm_id, year)]), nrow(panel))
    check(paste0(label, ".source_row_keys"), is.numeric(panel$source_row) &&
      !anyNA(panel$source_row) && all(is.finite(panel$source_row)) &&
      all(panel$source_row > 0 & panel$source_row == floor(panel$source_row)) &&
      !anyDuplicated(panel$source_row), nrow(panel))
  }

  provenance <- c("region_original", "county_2005", "city_2005", "mapping_status",
    "mapping_source", "mapping_note", "province_2005", "county_verified", "city_resolved",
    "geography_reference", "reported_city_conflict", "reported_county_conflict", "prov_original",
    "code_valid_in_recorded_year", "code_vintage_status")

  #' Link original extracts to audited rows, retaining an independent raw copy.
  #' @param dataset ASIF or CESD.
  #' @return Original extract, audited crosswalk, and compact expected geography.
  reconstruct_geography <- function(dataset) {
    stem <- tolower(dataset)
    raw <- as.data.table(read_rds(file.path(private_dir, paste0(stem, "_raw_geography.rds"))))
    crosswalk <- as.data.table(read_rds(file.path(private_dir,
      paste0(stem, "_row_crosswalk.rds"))))
    check_keys(raw, paste0(dataset, ".raw"))
    check_keys(crosswalk, paste0(dataset, ".crosswalk"))
    check_columns(raw, c("region_original", "industry_original", "prov",
      "prov_name", "city_name", "county_name"), paste0(dataset, ".raw_geography"))
    check_columns(crosswalk, c(names(raw), provenance), paste0(dataset, ".crosswalk"))
    check(paste0(dataset, ".crosswalk_row_set"),
      setequal(raw$source_row, crosswalk$source_row), nrow(raw))
    index <- match(raw$source_row, crosswalk$source_row)
    for (field in names(raw)) {
      check_values(paste(dataset, "source_unchanged", field, sep = "."),
        crosswalk[[field]][index], raw[[field]])
    }
    check_values(paste0(dataset, ".prov_original_is_raw"),
      as.character(crosswalk$prov_original[index]), as.character(raw$prov))
    expected <- raw[, .(source_row, firm_id, year, cic2 = as.integer(industry_original))]
    # Raw province is evidence only; corrected province governs ALL consistency
    # and membership checks, including corroborated cross-province repairs.
    expected[, `:=`(city = as.integer(crosswalk$city_2005[index]),
      prov = as.integer(crosswalk$province_2005[index]))]
    check_values(paste0(dataset, ".city_resolution_flag"),
      crosswalk$city_resolved, !is.na(crosswalk$city_2005))
    check_values(paste0(dataset, ".county_verification_flag"),
      crosswalk$county_verified, !is.na(crosswalk$county_2005))
    check(paste0(dataset, ".reference_date"),
      all(crosswalk$geography_reference == "2005-12-31"))
    known_city <- !is.na(expected$city)
    check(paste0(dataset, ".corrected_city_province"),
      all(!is.na(expected$prov[known_city]) &
        expected$city[known_city] %/% 100L == expected$prov[known_city]), sum(known_city))
    check(paste0(dataset, ".official_city_membership"),
      all(expected$city[known_city] %in% reference_cities), sum(known_city))
    county_rows <- which(!is.na(crosswalk$county_2005))
    county_index <- match(crosswalk$county_2005[county_rows], reference$code6)
    check(paste0(dataset, ".official_county_membership"), !anyNA(county_index) &&
      all(reference$level[county_index] == "county"), length(county_rows))
    check_values(paste0(dataset, ".county_city_consistency"),
      as.integer(crosswalk$city_2005[county_rows]),
      as.integer(substr(reference$reference_city_code6[county_index], 1L, 4L)))
    # Territorial exceptions override an apparently valid county identity. Check
    # their affected row sets directly without invoking the preparation resolver.
    partial_rows <- rep(FALSE, nrow(crosswalk))
    for (rule_index in seq_len(nrow(exceptions))) {
      rule <- exceptions[rule_index]
      affected <- which(crosswalk$region_original == rule$code &
        crosswalk$year >= rule$year_min & crosswalk$year <= rule$year_max)
      partial_rows[affected] <- TRUE
      check(paste0(dataset, ".partial_transfer_unassigned"),
        all(is.na(crosswalk$city_2005[affected])) &&
        all(is.na(crosswalk$county_2005[affected])) &&
        all(!crosswalk$county_verified[affected]) &&
        all(!crosswalk$city_resolved[affected]), length(affected))
    }
    tables[[paste0(dataset, "_partial_transfer_coverage")]] <<- data.table(
      rules = nrow(exceptions), affected_rows = sum(partial_rows),
      affected_firms = uniqueN(crosswalk$firm_id[partial_rows]))
    tables[[paste0(dataset, "_province_repairs")]] <<- crosswalk[, .(rows = .N,
      firms = uniqueN(firm_id)), by = .(mapping_status,
        province_changed = !is.na(prov_original) & !is.na(province_2005) &
          as.integer(prov_original) != as.integer(province_2005))]
    list(raw = raw, crosswalk = crosswalk, expected = expected)
  }

  #' Verify flags against independently reconstructed histories.
  #' @param actual Published firm-level flags.
  #' @param expected Independent firm-level flags.
  #' @param label Test prefix.
  #' @return NULL invisibly.
  check_flags <- function(actual, expected, label) {
    check_columns(actual, names(expected), label)
    check(paste0(label, ".firm_set"), !anyNA(actual$firm_id) &&
      !anyDuplicated(actual$firm_id) && setequal(actual$firm_id, expected$firm_id),
      nrow(expected))
    index <- match(expected$firm_id, actual$firm_id)
    for (field in setdiff(names(expected), "firm_id")) {
      check_values(paste(label, field, sep = "."), actual[[field]][index], expected[[field]])
    }
  }

  #' Reconstruct ASIF switch flags after the legacy joins, before finite targets.
  #' @param panel Joined ASIF geography (not outcome-selected).
  #' @return Firm-level flags, kept only in memory.
  asif_flags <- function(panel) {
    flags <- panel[, .(n_industries = uniqueN(cic2), n_cities = uniqueN(city),
      observed_years = .N, first_year = min(year), last_year = max(year)), by = firm_id]
    flags[, `:=`(industry_switch = n_industries > 1L, city_switch = n_cities > 1L)]
    flags[, exclusion := "No observed switch"]
    flags[industry_switch == TRUE, exclusion := "Industry only"]
    flags[city_switch == TRUE, exclusion := "City only"]
    flags[industry_switch & city_switch, exclusion := "Both industry and city"]
    flags
  }

  #' Count a reconstructed selection stage without exporting firm-level keys.
  #' @param panel Compact expected panel.
  #' @param stage Stage label.
  #' @return Aggregate one-row table.
  count_stage <- function(panel, stage) {
    data.table(stage = stage, rows = nrow(panel), firms = uniqueN(panel$firm_id),
      cities = uniqueN(panel$city[!is.na(panel$city)]))
  }

  #' Check exact panel membership, source fields, corrected geography, and targets.
  #' @param panel Published panel.
  #' @param expected Independently reconstructed selected rows.
  #' @param geo Original extracts and audited crosswalk from reconstruct_geography.
  #' @param dataset ASIF or CESD.
  #' @param label Test prefix.
  #' @return NULL invisibly.
  check_panel <- function(panel, expected, geo, dataset, label) {
    check_keys(panel, label)
    check_columns(panel, c(provenance, "city", "prov", "cic2", "Post",
      "SO2Target", "CODTarget", "I1", "I3"), label)
    check_values(paste0(label, ".ordered_row_membership"),
      panel$source_row, sort(expected$source_row))
    index <- match(panel$source_row, expected$source_row)
    for (field in c("firm_id", "year", "city", "prov", "cic2")) {
      check_values(paste(label, "expected", field, sep = "."),
        panel[[field]], expected[[field]][index])
    }
    cross_index <- match(panel$source_row, geo$crosswalk$source_row)
    for (field in provenance) {
      check_values(paste(label, "provenance", field, sep = "."),
        panel[[field]], geo$crosswalk[[field]][cross_index])
    }
    raw_index <- match(panel$source_row, geo$raw$source_row)
    source_fields <- c(region_original = if (dataset == "ASIF") "region_6" else "region6",
      industry_original = if (dataset == "ASIF") "ind2" else "cic2_code",
      prov = "prov_original", prov_name = "prov_name",
      city_name = if (dataset == "ASIF") "city_name.x" else "city_name")
    # CESD has no raw county_name: inventory 29 adds an NA placeholder only for
    # crosswalk auditing. ASIF's genuine source county field remains mandatory.
    if (dataset == "ASIF") source_fields <- c(source_fields, county_name = "county_name")
    check_columns(panel, unname(source_fields), paste0(label, ".raw_fields"))
    for (field in names(source_fields)) {
      check_values(paste(label, "raw", field, sep = "."),
        as.character(panel[[source_fields[[field]]]]), as.character(geo$raw[[field]][raw_index]))
    }
    if (dataset == "CESD") {
      check_columns(panel, c("firm_CESD", "ind_code"), paste0(label, ".CESD_aliases"))
      check_values(paste0(label, ".firm_id_alias"), panel$firm_id, panel$firm_CESD)
      check_values(paste0(label, ".raw_ind_code"), panel$ind_code, geo$raw$ind_code[raw_index])
    }
    target_index <- match(panel$city, targets$city)
    check(paste0(label, ".target_keys"), !anyNA(target_index), nrow(panel))
    check_values(paste0(label, ".SO2_target_exact"),
      panel$SO2Target, targets$SO2_Target[target_index])
    check_values(paste0(label, ".COD_target_exact"),
      panel$CODTarget, targets$COD_Target[target_index])
    check(paste0(label, ".city_province"), !anyNA(panel$prov) &&
      all(panel$city %/% 100L == panel$prov), nrow(panel))
    check_values(paste0(label, ".Post"), panel$Post, as.integer(panel$year >= policy_year))
    industry_index <- match(panel$cic2, industry$cic2)
    check(paste0(label, ".industry_keys"), !anyNA(industry_index), nrow(panel))
    for (definition in c("I1", "I3")) {
      check_values(paste(label, definition, sep = "."),
        panel[[definition]], industry[[definition]][industry_index])
    }
  }

  #' Verify every static and event alias against legacy ASIF formulas.
  #' @param panel Published ASIF panel.
  #' @param label Test prefix.
  #' @return NULL invisibly.
  check_asif_aliases <- function(panel, label) {
    fields <- c("SO2_Target", "COD_Target", "city_name.y", "SO2", "COD", "both",
      "COD_only", "SO2_only", "year_c", "employment", "routput", "rsales",
      "lnemp", "lnoutput", "lnsales", "city_f", "year_f", "cic2_f", "prov_f",
      "I1_so2", "I1_cod", "I3_so2", "I3_cod", paste0("x", seq_along(analysis_years)))
    check_columns(panel, fields, paste0(label, ".aliases"))
    target_index <- match(panel$city, targets$city)
    check_values(paste0(label, ".target_city_name"),
      panel$city_name.y, targets$city_name[target_index])
    for (pollutant in c("SO2", "COD")) {
      check_values(paste(label, pollutant, "target_alias", sep = "."),
        panel[[paste0(pollutant, "_Target")]], panel[[paste0(pollutant, "Target")]])
    }
    industry_index <- match(panel$cic2, industry$cic2)
    for (field in setdiff(names(industry), c("year", "cic2", "I1", "I3"))) {
      # Legacy merge retains raw-ASIF collisions as .x and classification values
      # as .y (notably cic2_name). Require that pair and compare the industry side.
      collision <- field %in% asif_source_fields
      joined_field <- if (collision) paste0(field, ".y") else field
      required <- if (collision) paste0(field, c(".x", ".y")) else field
      check_columns(panel, required, paste(label, "industry_fields", field, sep = "."))
      check_values(paste(label, "industry", joined_field, sep = "."),
        panel[[joined_field]], industry[[field]][industry_index])
    }
    so2 <- as.integer(industry$SO2_emis_4[industry_index] == 4L)
    cod <- as.integer(industry$COD_emis_4[industry_index] == 4L)
    groups <- list(SO2 = so2, COD = cod, both = as.integer(so2 == 1L & cod == 1L),
      COD_only = as.integer(cod == 1L & so2 == 0L),
      SO2_only = as.integer(so2 == 1L & cod == 0L))
    for (field in names(groups)) {
      check_values(paste(label, field, sep = "."), panel[[field]], groups[[field]])
    }
    for (j in seq_along(analysis_years)) {
      check_values(paste(label, paste0("x", j), sep = "."),
        panel[[paste0("x", j)]], as.integer(panel$year == analysis_years[j]))
    }
    arms <- list(COD_both = c("CODTarget", "both"), SO2_both = c("SO2Target", "both"),
      COD_only = c("CODTarget", "COD_only"), SO2_only = c("SO2Target", "SO2_only"))
    suffixes <- c("pre5", "pre4", "pre3", "pre2", "pre1", "post1", "post2", "post3", "post4")
    for (prefix in names(arms)) {
      target <- panel[[arms[[prefix]][1L]]]
      group <- groups[[arms[[prefix]][2L]]]
      static <- paste0(arms[[prefix]][1L], "_Post_", arms[[prefix]][2L])
      check_columns(panel, c(static, paste0(prefix, suffixes)), paste(label, prefix, sep = "."))
      check_values(paste(label, static, sep = "."), panel[[static]], target * panel$Post * group)
      for (j in seq_along(analysis_years)) {
        field <- paste0(prefix, suffixes[j])
        value <- if (analysis_years[j] == reference_year) rep(0, nrow(panel)) else
          target * as.integer(panel$year == analysis_years[j]) * group
        check_values(paste(label, field, sep = "."), panel[[field]], value)
      }
    }
    check_values(paste0(label, ".year_c"), panel$year_c, panel$year - min(analysis_years))
    for (field in c("city", "year", "cic2", "prov")) {
      check(paste(label, field, "factor_type", sep = "."), is.factor(panel[[paste0(field, "_f")]]))
      check_values(paste(label, field, "factor_values", sep = "."),
        as.character(panel[[paste0(field, "_f")]]), as.character(panel[[field]]))
    }
    log_sources <- c(lnemp = "employment", lnoutput = "routput", lnsales = "rsales")
    for (field in names(log_sources)) {
      check_values(paste(label, field, sep = "."), panel[[field]],
        suppressWarnings(log(panel[[log_sources[[field]]]])))
    }
  }

  #' Aggregate old/new firm and firm-year membership, never positional ASIF IDs.
  #' @param old Historical panel with canonical firm_id alias.
  #' @param new New panel with canonical firm_id.
  #' @param label Aggregate-table prefix.
  #' @return NULL invisibly.
  compare_membership <- function(old, new, label) {
    check_columns(old, c("firm_id", "year"), paste0(label, ".historical"))
    check(paste0(label, ".historical_keys"), !anyNA(old$firm_id) &&
      !anyNA(old$year) && !anyDuplicated(old[, .(firm_id, year)]), nrow(old))
    old_firms <- unique(old$firm_id)
    new_firms <- unique(new$firm_id)
    tables[[paste0(label, "_firm_membership")]] <<- data.table(
      membership = c("old_only", "common", "new_only"), firms = c(
        length(setdiff(old_firms, new_firms)), length(intersect(old_firms, new_firms)),
        length(setdiff(new_firms, old_firms))))
    rows <- merge(old[, .(firm_id, year, in_old = TRUE)],
      new[, .(firm_id, year, in_new = TRUE)], by = c("firm_id", "year"), all = TRUE)
    tables[[paste0(label, "_row_membership")]] <<- rows[, .(rows = .N,
      firms = uniqueN(firm_id)), by = .(membership = fifelse(is.na(in_new), "old_only",
        fifelse(is.na(in_old), "new_only", "common")))]
  }

  #' Check base formulas and the independent script-26 zero-cell recode.
  #' @param base Published CESD base panel.
  #' @param zero Published zero-missing panel in the same row order.
  #' @return NULL invisibly.
  check_cesd_measurements <- function(base, zero) {
    raw_fields <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov",
      "so2_remov", "ww_num", "exhaust_num", "output_CESD", "coal_use", "ww_emis",
      "water_use", "ww_cap", "desulfur_num", "desulfur_cap", "cod_remov_new")
    check_columns(base, c(raw_fields, "ww_facility", "exhaust_facility"), "CESD.base_measures")
    flags <- paste0(c("cod", "so2"), "_zero_recoded")
    check("CESD.zero_schema", setequal(names(zero), c(names(base), flags)) &&
      !any(flags %in% names(base)), ncol(zero))
    check_values("CESD.base_zero_row_identity", zero$source_row, base$source_row)
    changed_fields <- unlist(lapply(c("cod", "so2"), function(p) {
      c(paste0(p, c("_emis", "_tons", "_intensity")), paste0("ln_", p),
        paste0("ln_", p, "_intensity"))
    }), use.names = FALSE)
    for (field in setdiff(names(base), changed_fields)) {
      check(paste0("CESD.zero_unchanged.", field), identical(zero[[field]], base[[field]]),
        nrow(base))
    }
    for (field in raw_fields) {
      value <- base[[field]]
      check(paste0("CESD.base_clean.", field), is.numeric(value) &&
        all(is.na(value) | (is.finite(value) & value >= 0)) && !any(is.nan(value)), length(value))
    }
    for (field in c("ww", "exhaust")) {
      check_values(paste0("CESD.base_facility.", field), base[[paste0(field, "_facility")]],
        as.numeric(base[[paste0(field, "_num")]] > 0))
    }
    for (pollutant in c("cod", "so2")) {
      emission <- base[[paste0(pollutant, "_emis")]]
      generation <- base[[paste0(pollutant, "_gen")]]
      removal <- base[[paste0(pollutant, "_remov")]]
      is_zero <- is.finite(emission) & emission == 0
      check_values(paste0("CESD.zero_flag.", pollutant),
        zero[[paste0(pollutant, "_zero_recoded")]], is_zero)
      expected_zero <- emission
      expected_zero[is_zero] <- NA_real_
      check_values(paste0("CESD.zero_emission.", pollutant),
        zero[[paste0(pollutant, "_emis")]], expected_zero)
      for (variant in c("base", "zero")) {
        observed <- if (variant == "base") base else zero
        emitted <- if (variant == "base") emission else expected_zero
        output <- base$output_CESD
        intensity <- rep(NA_real_, nrow(base))
        valid_output <- which(!is.na(output) & output > 0)
        intensity[valid_output] <- emitted[valid_output] / output[valid_output]
        log_emitted <- rep(NA_real_, nrow(base))
        positive <- which(!is.na(emitted) & emitted > 0)
        log_emitted[positive] <- log(emitted[positive])
        log_intensity <- rep(NA_real_, nrow(base))
        positive_pair <- which(!is.na(emitted) & emitted > 0 & !is.na(output) & output > 0)
        log_intensity[positive_pair] <- log(emitted[positive_pair] / output[positive_pair])
        values <- list(emitted / 1000, log_emitted, intensity, log_intensity)
        names(values) <- c(paste0(pollutant, "_tons"), paste0("ln_", pollutant),
          paste0(pollutant, "_intensity"), paste0("ln_", pollutant, "_intensity"))
        check_columns(observed, names(values), paste0("CESD.", variant, ".measurements"))
        for (field in names(values)) {
          check_values(paste("CESD", variant, field, sep = "."), observed[[field]], values[[field]])
        }
      }
      # Shares deliberately use the BASE emissions, including recorded zeros.
      share <- rep(NA_real_, nrow(base))
      valid <- which(is.finite(emission) & is.finite(removal) & is.finite(generation) &
        generation > 0 & removal <= generation & abs(generation - emission - removal) <=
        .01 * pmax(generation, emission + removal, 1))
      share[valid] <- removal[valid] / generation[valid]
      check_columns(base, paste0(pollutant, c("_gen_tons", "_removal_share")),
        "CESD.base_generation_share")
      check_values(paste0("CESD.base_generation.", pollutant),
        base[[paste0(pollutant, "_gen_tons")]], generation / 1000)
      check_values(paste0("CESD.base_share.", pollutant),
        base[[paste0(pollutant, "_removal_share")]], share)
      tables[[paste0("CESD_zero_", pollutant)]] <<- data.table(pollutant = pollutant,
        rows = nrow(base), original_missing = sum(is.na(emission)),
        zeros_recoded = sum(is_zero), missing_after = sum(is.na(expected_zero)),
        positive_readings = sum(is.finite(expected_zero)))
    }
  }

  historical_before <- character()
  failure <- tryCatch({
    # 1. Freeze inputs and validate independent provenance ----------------------
    section <- "provenance"
    historical_before <- historical_inventory()
    protect_files(c(script_path, manifest_path, historical_before))
    manifest <- read_rds(manifest_path)
    check("manifest.version", identical(manifest$version, version))
    manifest_version <- manifest$version
    check("manifest.reference_date", identical(manifest$reference_date, "2005-12-31"))
    check("manifest.exact_six_panel_paths", setequal(names(manifest$panels), panel_files))
    check_hashes(manifest$panels, "published_panels", panel_files)
    check_hashes(manifest$inputs, "preparation_inputs", c("Data/ASIF0109.dta",
      "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta", "Data/pollution.dta",
      file.path(private_dir, c("asif_row_crosswalk.rds", "cesd_row_crosswalk.rds"))))
    check_hashes(manifest$code_hashes, "preparation_code",
      c("scripts/R/34_prepare_geography_2005_panels.R",
        "scripts/R/geography_2005_crosswalk.R", "scripts/R/geography_2005_cesd_measures.R"))
    check_hashes(manifest$historical_outputs_unchanged, "historical_baseline", historical_files)
    mapping <- read_rds(mapping_path)
    for (field in c("reference_hashes", "ancestor_hashes", "original_source_hashes",
      "row_crosswalk_hashes", "inventory_hash", "exceptions_hash", "code_hashes")) {
      check(paste0("manifest.embedded_mapping.", field),
        identical(manifest$mapping[[field]], mapping[[field]]))
      check_hashes(mapping[[field]], paste0("mapping_", field))
    }
    check("mapping.required_ancestor_paths",
      all(c(ancestor_path, ancestor_audit_path) %in% names(mapping$ancestor_hashes)))
    check("mapping.required_reference", reference_path %in% names(mapping$reference_hashes))
    check("mapping.required_inventory", inventory_path %in% names(mapping$inventory_hash))
    check("mapping.required_exceptions", exceptions_path %in% names(mapping$exceptions_hash))
    check("mapping.required_original_sources", all(c("Data/ASIF0109.dta",
      "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta") %in% names(mapping$original_source_hashes)))
    check("mapping.required_code", all(c("scripts/R/geography_2005_crosswalk.R",
      "scripts/R/33_geography_2005_mapping_audit.R") %in% names(mapping$code_hashes)))
    check("mapping.required_crosswalks", all(file.path(private_dir,
      c("asif_row_crosswalk.rds", "cesd_row_crosswalk.rds")) %in% names(mapping$row_crosswalk_hashes)))
    inventory <- read_rds(inventory_path)
    check_hashes(inventory$input_hashes, "inventory_baseline", c("Data/ASIF0109.dta",
      "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta", historical_files[c(1L, 3L, 4L)]))
    check_hashes(inventory$extract_hashes, "inventory_extracts", file.path(private_dir,
      c("asif_raw_geography.rds", "cesd_raw_geography.rds")))
    ancestor_audit <- read_rds(ancestor_audit_path)
    check_hashes(ancestor_audit$manifest$input_hashes, "ancestor_inputs")
    tables$historical_hash_coverage <- data.table(
      scope = c("Recorded preparation baseline", "Recorded inventory baseline",
        "Historical files protected during verification only"),
      files = c(length(manifest$historical_outputs_unchanged),
        sum(names(inventory$input_hashes) %in% historical_before), length(historical_before)))

    protect_files(c("Data/Target_11FYP.dta", "Data/pollution.dta", reference_path, exceptions_path))
    targets <- as.data.table(zap_labels(read_dta("Data/Target_11FYP.dta")))
    industry <- as.data.table(zap_labels(read_dta("Data/pollution.dta")))
    asif_source_fields <- names(read_dta("Data/ASIF0109.dta", n_max = 0))
    reference <- fread(reference_path, colClasses = "character", na.strings = "")
    exceptions <- fread(exceptions_path, colClasses = c(code = "character"))
    check_columns(exceptions, c("code", "year_min", "year_max", "source_url", "note"),
      "partial_transfers")
    check("partial_transfers.valid_intervals", !anyNA(exceptions$code) &&
      all(grepl("^[0-9]{6}$", exceptions$code)) &&
      all(is.finite(exceptions$year_min) & is.finite(exceptions$year_max)) &&
      all(exceptions$year_min <= exceptions$year_max), nrow(exceptions))
    check_columns(targets, c("city", "city_name", "SO2_Target", "COD_Target"), "targets")
    check_columns(industry, c("cic2", "year", "SO2_output_4", "COD_output_4",
      "SO2_emis_4", "COD_emis_4"), "industry")
    check_columns(reference, c("code6", "level", "reference_date", "reference_city_code6"),
      "reference")
    check("targets.unique_keys", !anyNA(targets$city) && !anyDuplicated(targets$city))
    check("industry.unique_2005_keys", !anyNA(industry$cic2) &&
      !anyDuplicated(industry$cic2) && all(industry$year == reference_year))
    check("reference.unique_2005_keys", !anyNA(reference$code6) &&
      !anyDuplicated(reference$code6) && all(reference$reference_date == "2005-12-31"))
    reference_cities <- unique(as.integer(substr(reference$reference_city_code6, 1L, 4L)))
    reference_cities <- reference_cities[!is.na(reference_cities)]
    check("targets.official_2005_city_keys", all(targets$city %in% reference_cities))
    for (definition in c("I1", "I3")) {
      suffix <- if (definition == "I1") "output_4" else "emis_4"
      so2 <- as.integer(industry[[paste0("SO2_", suffix)]] == 4L)
      cod <- as.integer(industry[[paste0("COD_", suffix)]] == 4L)
      group <- rep("N", nrow(industry))
      group[which(cod == 1L)] <- "C"
      group[which(so2 == 1L)] <- "S"
      group[which(so2 == 1L & cod == 1L)] <- "B"
      industry[, (definition) := group]
      industry[, (paste0(definition, "_so2")) := so2]
      industry[, (paste0(definition, "_cod")) := cod]
    }

    # 2. ASIF: target-key/industry joins -> switches -> finite targets ------------
    section <- "ASIF_membership_and_aliases"
    message("Verifying ASIF membership and aliases from original geography rows.")
    geo <- reconstruct_geography("ASIF")
    expected <- copy(geo$expected)
    flow <- list(count_stage(expected, "Original 2001-2009 history"))
    expected <- expected[!is.na(city) & city %in% targets$city & cic2 %in% industry$cic2]
    flow[[2L]] <- count_stage(expected, "Target-register key and industry joins")
    flags <- asif_flags(expected)
    check_flags(as.data.table(read_rds(panel_files[3L])), flags, "ASIF.flags")
    tables$ASIF_switch_flags <- flags[, .(firms = .N, rows = sum(observed_years)),
      by = .(industry_switch, city_switch, exclusion)]
    base <- as.data.table(read_rds(panel_files[1L]))
    check_panel(base, expected, geo, "ASIF", "ASIF.base")
    check_asif_aliases(base, "ASIF.base")

    # Ancestor candidates are a separately audited evidence source, not constants.
    ancestor <- as.data.table(read_rds(ancestor_path))
    check_columns(ancestor, c("strong_working_code_candidate", "analysis_row", "firm_id",
      "year", "region_6", "ancestor_uniquely_matched", "candidate_county2005",
      "candidate_city2005", "candidate_evidence"), "ASIF.ancestor")
    repaired <- ancestor[strong_working_code_candidate == TRUE]
    check("ASIF.ancestor.unique_candidates", !anyDuplicated(repaired$analysis_row) &&
      all(repaired$ancestor_uniquely_matched))
    ancestor_index <- match(repaired$analysis_row, geo$crosswalk$source_row)
    check("ASIF.ancestor.crosswalk_keys", !anyNA(ancestor_index), nrow(repaired))
    for (pair in list(c("firm_id", "firm_id"), c("year", "year"),
      c("region_original", "region_6"), c("county_2005", "candidate_county2005"),
      c("city_2005", "candidate_city2005"), c("mapping_note", "candidate_evidence"))) {
      check_values(paste0("ASIF.ancestor.", pair[1L]),
        geo$crosswalk[[pair[1L]]][ancestor_index], repaired[[pair[2L]]])
    }
    check_values("ASIF.ancestor.corrected_province",
      geo$crosswalk$province_2005[ancestor_index],
      as.integer(substr(repaired$candidate_county2005, 1L, 2L)))
    check("ASIF.ancestor.provenance_status", all(geo$crosswalk$mapping_status[ancestor_index] %in%
      c("corroborated_upstream_typo", "corroborated_aggregate_county")), nrow(repaired))
    tables$ASIF_ancestor_panel_coverage <- data.table(stage = c("Audited candidates", "ASIF base"),
      rows = c(nrow(repaired), sum(base$source_row %in% repaired$analysis_row)))

    no_switch <- flags$firm_id[!flags$industry_switch & !flags$city_switch]
    expected_stayers <- expected[firm_id %in% no_switch]
    flow[[3L]] <- count_stage(expected_stayers, "No observed city or industry switch")
    target_index <- match(expected_stayers$city, targets$city)
    expected_stayers <- expected_stayers[is.finite(targets$SO2_Target[target_index]) &
      is.finite(targets$COD_Target[target_index])]
    flow[[4L]] <- count_stage(expected_stayers, "Both finite targets; no pre/post restriction")
    stayers <- as.data.table(read_rds(panel_files[2L]))
    check_panel(stayers, expected_stayers, geo, "ASIF", "ASIF.stayers")
    check_asif_aliases(stayers, "ASIF.stayers")
    check_columns(stayers, c(names(base), "exclusion"), "ASIF.stayers_subset")
    check_values("ASIF.stayers_exclusion", stayers$exclusion,
      rep("No observed switch", nrow(stayers)))
    base_index <- match(stayers$source_row, base$source_row)
    for (field in names(base)) {
      check_values(paste0("ASIF.stayers_subset.", field), stayers[[field]], base[[field]][base_index])
    }
    tables$ASIF_sample_flow <- rbindlist(flow)
    tables$ASIF_stayer_period_support <- stayers[, .(has_pre = any(year < policy_year),
      has_post = any(year >= policy_year)), by = firm_id][, .(firms = .N), by = .(has_pre, has_post)]
    old <- as.data.table(read_rds(historical_files[1L]))
    compare_membership(old, base, "ASIF_base")
    old_flags <- asif_flags(old)
    old_flag_path <- "output/stable_firm_benchmarks/firm_switch_flags.rds"
    if (file.exists(old_flag_path)) {
      check_flags(as.data.table(read_rds(old_flag_path)), old_flags, "ASIF.historical_flags")
    }
    transition <- merge(old_flags[, .(firm_id, old_industry = industry_switch,
      old_city = city_switch, old_present = TRUE)], flags[, .(firm_id,
      new_industry = industry_switch, new_city = city_switch, new_present = TRUE)],
      by = "firm_id", all = TRUE)
    tables$ASIF_switch_transitions <- transition[, .(firms = .N),
      by = .(membership = fifelse(is.na(new_present), "old_only",
        fifelse(is.na(old_present), "new_only", "common")),
        old_industry, new_industry, old_city, new_city)]
    old_stayers <- as.data.table(read_rds(historical_files[2L]))
    compare_membership(old_stayers, stayers, "ASIF_stayers")
    rm(geo, expected, expected_stayers, flags, base, stayers, ancestor, repaired,
      old, old_flags, old_stayers, transition)
    invisible(gc())

    # 3. CESD: raw full-history exclusions -> industry -> targets -> pre/post -----
    section <- "CESD_membership_and_measurements"
    message("Verifying CESD full-history selection and independent zero-cell semantics.")
    geo <- reconstruct_geography("CESD")
    expected <- copy(geo$expected)
    flow <- list(count_stage(expected, "Original 2001-2009 history; all sectors"))
    expected[, invalid_assignment := is.na(city) | is.na(prov) | is.na(cic2) |
      fcoalesce(city %/% 100L != prov, TRUE)]
    flags <- expected[, .(invalid_assignment = any(invalid_assignment),
      industry_switch = uniqueN(cic2) > 1L, city_switch = uniqueN(city) > 1L), by = firm_id]
    flags[, eligible_firm := !invalid_assignment & !industry_switch & !city_switch]
    check_flags(as.data.table(read_rds(panel_files[6L])), flags, "CESD.flags")
    tables$CESD_firm_exclusions <- flags[, .(firms = .N),
      by = .(invalid_assignment, industry_switch, city_switch, eligible_firm)]
    expected <- expected[firm_id %in% flags$firm_id[flags$eligible_firm]]
    flow[[2L]] <- count_stage(expected, "Whole-firm invalid/city/industry exclusions")
    expected <- expected[cic2 %in% industry$cic2]
    flow[[3L]] <- count_stage(expected, "Known manufacturing industry")
    target_index <- match(expected$city, targets$city)
    expected <- expected[is.finite(targets$SO2_Target[target_index]) &
      is.finite(targets$COD_Target[target_index])]
    flow[[4L]] <- count_stage(expected, "Both finite targets")
    periods <- expected[, .(has_pre = any(year < policy_year),
      has_post = any(year >= policy_year), observed_years = uniqueN(year)), by = firm_id]
    expected <- expected[firm_id %in% periods$firm_id[periods$has_pre & periods$has_post]]
    flow[[5L]] <- count_stage(expected, "At least one pre and one post year")
    base <- as.data.table(read_rds(panel_files[4L]))
    zero <- as.data.table(read_rds(panel_files[5L]))
    for (variant in c("base", "zero")) {
      panel <- if (variant == "base") base else zero
      check_panel(panel, expected, geo, "CESD", paste0("CESD.", variant))
      check_columns(panel, c("has_pre", "has_post", "observed_years", "eligible_firm",
        "invalid_assignment"), paste0("CESD.", variant, ".selection_aliases"))
      period_index <- match(panel$firm_id, periods$firm_id)
      for (field in c("has_pre", "has_post", "observed_years")) {
        check_values(paste("CESD", variant, field, sep = "."),
          panel[[field]], periods[[field]][period_index])
      }
      check(paste0("CESD.", variant, ".eligibility"), all(panel$eligible_firm) &&
        !any(panel$invalid_assignment) && all(panel$has_pre & panel$has_post))
    }
    check_cesd_measurements(base, zero)
    tables$CESD_sample_flow <- rbindlist(flow)
    for (variant in c("base", "zero")) {
      old_path <- if (variant == "base") historical_files[3L] else historical_files[4L]
      old <- as.data.table(read_rds(old_path))
      if (!"firm_id" %in% names(old)) {
        check_columns(old, "firm_CESD", paste0("CESD.", variant, ".historical"))
        old[, firm_id := firm_CESD]
      }
      compare_membership(old, if (variant == "base") base else zero, paste0("CESD_", variant))
    }
    rm(geo, expected, flags, periods, panel, base, zero, old)
    invisible(gc())
    NULL
  }, error = function(error) {
    # Preserve the failing section without exporting a possibly row-bearing
    # arbitrary condition message. Named failed assertions already identify it.
    if (!any(vapply(tests, function(x) !x$passed, logical(1)))) {
      tests[[length(tests) + 1L]] <<- data.table(test = "unexpected_runtime_error",
        section = section, passed = FALSE, examined = NA_real_, failures = NA_real_)
    }
    error
  })

  # 4. Final nonmutation proof, including an error-path check --------------------
  # Only aggregate data and manifest metadata leave this function. An unrecorded
  # historical file's pre-34 integrity cannot be inferred from a post-34 snapshot.
  section <- "nonmutation"
  guard_failure <- tryCatch({
    after <- tools::md5sum(names(protected_hashes))
    check_values("all_inputs_unchanged_during_verification", unname(after),
      unname(protected_hashes))
    historical_after <- historical_inventory()
    check("historical_file_inventory_unchanged_during_verification",
      identical(historical_before, historical_after), length(historical_before))
    tables$nonmutation <- data.table(scope = c("All consumed/protected files",
      "Historical inventory"), files = c(length(protected_hashes), length(historical_before)),
      unchanged = c(identical(unname(after), unname(protected_hashes)),
        identical(historical_before, historical_after)))
    NULL
  }, error = function(error) error)
  if (is.null(failure)) failure <- guard_failure
  if (!is.null(failure) && !any(vapply(tests, function(x) !x$passed, logical(1)))) {
    tests[[length(tests) + 1L]] <- data.table(test = "unexpected_runtime_error",
      section = section, passed = FALSE, examined = NA_real_, failures = NA_real_)
  }
  # Validate the disclosure boundary before serializing even the RDS report.
  forbidden <- c("firm_id", "firm_CESD", "source_row", "analysis_row", "gqid")
  stopifnot(all(vapply(tables, function(value) is.data.frame(value) &&
    !any(forbidden %in% names(value)), logical(1))))
  status <- if (is.null(failure)) "passed" else "failed"
  report <- list(manifest_version = manifest_version, expected_version = version,
    reference_date = "2005-12-31", status = status, started_at = started_at,
    finished_at = format(Sys.time(), tz = "UTC", usetz = TRUE),
    manifest_path = manifest_path, manifest_md5 = unname(protected_hashes[manifest_path]),
    verifier_path = script_path, verifier_md5 = unname(protected_hashes[script_path]),
    tests = rbindlist(tests, fill = TRUE), tables = tables,
    historical_coverage_note = paste("Pre-preparation integrity is tested only for files",
      "with a recorded manifest/inventory baseline. Other historical results, figures,",
      "slides and paper files are guarded for the verification interval only."),
    measurement_scope = paste("Independent script-23 formulas on cleaned base measurements;",
      "script-26 zero-only differences across every column. Original measurement-value",
      "preservation on common historical rows is also checked by script 34."),
    models_run = FALSE, session = sessionInfo())
  dir.create(report_dir, recursive = TRUE, showWarnings = FALSE)
  saveRDS(report, file.path(report_dir, "verification_report.rds"))
  fwrite(report$tests, file.path(report_dir, "verification_tests.csv"), bom = TRUE)
  fwrite(data.table(manifest_version = manifest_version, status = status,
    manifest_md5 = report$manifest_md5, verifier_md5 = report$verifier_md5,
    tests = nrow(report$tests), failed_tests = sum(!report$tests$passed)),
    file.path(report_dir, "verification_summary.csv"), bom = TRUE)
  # Table names originate only in this script, not in source data or manifests.
  for (name in names(tables)) {
    fwrite(tables[[name]], file.path(report_dir, paste0(name, ".csv")), bom = TRUE)
  }
  if (!is.null(failure)) {
    stop("Verification failed; see aggregate verification_report.rds and verification_tests.csv.",
      call. = FALSE)
  }
  message("Independent data-only verification passed; historical results were not rerun.")
  invisible(report)
}

if (sys.nframe() == 0L) {
  if (!identical(commandArgs(trailingOnly = TRUE), "--run")) {
    stop("Execution is opt-in: use --run only after upstream completion is confirmed.", call. = FALSE)
  }
  verify_geography_2005_panels()
}
