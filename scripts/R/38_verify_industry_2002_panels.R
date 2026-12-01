# Independent, data-only verification of the separate GB2002 candidate.
# Author: project research workflow / Codex; date: 2026-10-24.
# Inputs: raw cleaned sources, assignments, registers, and recorded hash chains.
# Outputs: scoped Markdown report and aggregate verification RDS/CSV diagnostics.
# Writes aggregate diagnostics only; no builder/helper is sourced or executed.
# Rscript --vanilla scripts/R/38_verify_industry_2002_panels.R --run [panel_dir]
library(data.table)
library(haven)
library(jsonlite)
library(digest)
set.seed(20261024)

#' Compare values exactly, allowing numeric storage differences but not NA/NaN.
#' @param x,y Vectors.
#' @return Elementwise logical equality.
iv_equal <- function(x, y) {
  if (length(x) != length(y)) return(FALSE)
  if (is.factor(x)) x <- as.character(x)
  if (is.factor(y)) y <- as.character(y)
  if (!((is.numeric(x) && is.numeric(y)) || identical(typeof(x), typeof(y)))) {
    return(rep(FALSE, max(1L, length(x))))
  }
  same <- (is.na(x) & is.na(y)) | (!is.na(x) & !is.na(y) & x == y)
  same[is.na(same)] <- FALSE
  if (is.numeric(x) && is.numeric(y)) same <- same & (is.nan(x) == is.nan(y))
  same
}

#' Normalize codes without truncating malformed numbers.
#' @param x Supplied codes.
#' @return Positive integers or NA.
iv_code <- function(x) {
  z <- suppressWarnings(as.numeric(as.character(x)))
  good <- is.finite(z) & z > 0 & z == trunc(z) & z <= .Machine$integer.max
  out <- rep(NA_integer_, length(z))
  out[good] <- as.integer(z[good])
  out
}

#' Independently derive firm flags at the specified R34 filtering stage.
#' @param x Compact keys with firm_id/year/city/prov/cic2.
#' @param dataset ASIF after joins; CESD before any sector/target filtering.
#' @return In-memory firm flags, never exported at row level.
iv_flags <- function(x, dataset) {
  if (dataset == "ASIF") {
    z <- x[, .(n_industries = length(unique(cic2)), n_cities = length(unique(city)),
      observed_years = .N, first_year = min(year), last_year = max(year)), by = firm_id]
    z[, `:=`(industry_switch = n_industries > 1L, city_switch = n_cities > 1L)]
    labels <- c("No observed switch", "City only", "Industry only", "Both industry and city")
    z[, exclusion := labels[1L + 2L * industry_switch + city_switch]]
  } else {
    z <- x[, .(invalid_assignment = any(is.na(cic2) | is.na(city) | is.na(prov) |
        (!is.na(city) & !is.na(prov) & city %/% 100L != prov)),
      unresolved_industry = anyNA(cic2), industry_switch = length(unique(cic2)) > 1L,
      resolved_industry_switch = length(unique(cic2[!is.na(cic2)])) > 1L,
      city_switch = length(unique(city)) > 1L), by = firm_id]
    z[, eligible_firm := !(invalid_assignment | industry_switch | city_switch)]
  }
  z
}

#' Exercise verifier primitives using synthetic data only, without any writes.
#' @return TRUE or error.
industry_2002_verifier_selftest <- function() {
  stopifnot(all(iv_equal(c(1, NA_real_, NaN, Inf), c(1L, NA_real_, NaN, Inf))),
    !all(iv_equal(NA_real_, NaN)), !all(iv_equal(1, "1")),
    identical(iv_code(c("13", "13.1", "0", "-2", NA, "Inf")),
      c(13L, NA_integer_, NA_integer_, NA_integer_, NA_integer_, NA_integer_)))
  x <- data.table(firm_id = rep(letters[1:4], each = 2L), year = rep(c(2001L, 2006L), 4L),
    city = 1101L, prov = 11L, cic2 = c(13L, NA, NA, NA, 13L, 14L, 13L, 13L))
  f <- iv_flags(x, "CESD")
  stopifnot(identical(f$industry_switch, c(TRUE, FALSE, TRUE, FALSE)),
    identical(f$resolved_industry_switch, c(FALSE, FALSE, TRUE, FALSE)),
    identical(f$eligible_firm, c(FALSE, FALSE, FALSE, TRUE)))
  a <- iv_flags(x[!is.na(cic2)], "ASIF")
  stopifnot(!a[firm_id == "a", industry_switch], a[firm_id == "c", industry_switch],
    a[firm_id == "a", observed_years] == 1L)
  y <- data.table(firm_id = "m", year = c(2001L, 2006L), city = c(1101L, 1102L),
    prov = 11L, cic2 = 13L, target = c(.1, NA_real_))
  stopifnot(iv_flags(y, "ASIF")$city_switch,
    !iv_flags(y[is.finite(target)], "ASIF")$city_switch)
  z <- data.table(firm_id = "sector", year = c(2001L, 2006L), city = 1101L,
    prov = 11L, cic2 = c(45L, 13L))
  stopifnot(iv_flags(z, "CESD")$resolved_industry_switch,
    !iv_flags(z[cic2 == 13L], "CESD")$industry_switch)
  TRUE
}

#' Independently verify a completed candidate, conditional on bound references.
#' @param panel_dir Published candidate or completed staging bundle, read-only.
#' @return Aggregate report invisibly; writes failure diagnostics and stops on error.
verify_industry_2002_panels <- function(panel_dir = "Data/derived/industry_2002_20261024") {
  if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
  old_threads <- getDTthreads()
  on.exit(setDTthreads(old_threads), add = TRUE)
  setDTthreads(4L)
  out_dir <- "output/industry_harmonization/verification"
  report_path <- "quality_reports/industry_harmonization_verification.md"
  script_path <- "scripts/R/38_verify_industry_2002_panels.R"
  parent_dir <- "Data/derived/geography_2005_20261023"
  geo_dir <- "Data/derived/geography_2005_audit"
  ref_dir <- "Data/reference/industry_2002"
  activity_path <- paste0("Data/derived/industry_harmonization_work/",
    "asif_activity_approved_decisions.rds")
  files <- c("asif_analysis_sample.rds", "asif_stayer_sample.rds",
    "asif_firm_switch_flags.rds", "cesd_stayer_panel.rds", "cesd_zero_missing_panel.rds",
    "cesd_firm_switch_flags.rds", "asif_industry_assignments.rds",
    "cesd_industry_assignments.rds")
  geo_fields <- c("region_original", "county_2005", "city_2005", "mapping_status",
    "mapping_source", "mapping_note", "province_2005", "county_verified", "city_resolved",
    "geography_reference", "reported_city_conflict", "reported_county_conflict",
    "prov_original", "code_valid_in_recorded_year", "code_vintage_status")
  measures <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov", "so2_remov",
    "ww_num", "exhaust_num", "output_CESD", "coal_use", "ww_emis", "water_use",
    "ww_cap", "desulfur_num", "desulfur_cap", "cod_remov_new")
  price_fields <- c("pj", "ipj", "ph", "rva", "rprofit", "rfixed", "routput", "rsales")
  tests <- list()
  tables <- list()
  protected <- character()
  section <- "initialization"
  started <- format(Sys.time(), tz = "UTC", usetz = TRUE)
  manifest_path <- file.path(panel_dir, "manifest.rds")
  manifest <- NULL
  failure <- NULL
  check <- function(id, ok, examined = NA_real_, failures = NA_real_) {
    passed <- isTRUE(ok)
    tests[[length(tests) + 1L]] <<- data.table(section = section, test = id,
      passed = passed, examined = as.numeric(examined), failures = as.numeric(failures))
    if (!passed) stop(paste0("Verification failed: ", id), call. = FALSE)
    invisible(NULL)
  }
  eq <- function(id, actual, expected) {
    same <- iv_equal(actual, expected)
    check(id, length(actual) == length(expected) && all(same),
      max(length(actual), length(expected)), sum(!same))
  }
  cols <- function(x, fields, label) {
    check(paste0(label, ".schema"), is.data.frame(x) && !anyDuplicated(names(x)) &&
      all(fields %in% names(x)), length(fields), length(setdiff(fields, names(x))))
  }
  protect <- function(paths) {
    check("input_files_exist", length(paths) > 0L && all(file.exists(paths)), length(paths))
    fresh <- setdiff(unique(paths), names(protected))
    if (length(fresh)) {
      h <- tools::md5sum(fresh)
      check("input_files_hashable", !anyNA(h), length(h))
      protected <<- c(protected, h)
    }
    invisible(NULL)
  }
  read_rds <- function(path) { protect(path); readRDS(path) }
  read_dta <- function(path) { protect(path); as.data.table(zap_labels(haven::read_dta(path))) }
  read_csv <- function(path) { protect(path); fread(path, encoding = "UTF-8") }
  hashes <- function(h, label, required = character(), rebase = NULL, algo = "md5") {
    h <- unlist(h, use.names = TRUE)
    width <- if (algo == "md5") 32L else 64L
    check(paste0(label, ".hash_schema"), is.character(h) && length(h) > 0L &&
      !is.null(names(h)) && !anyDuplicated(names(h)) && all(nzchar(names(h))) &&
      !anyNA(h) && all(grepl(paste0("^[a-fA-F0-9]{", width, "}$"), h)) &&
      all(required %in% names(h)), length(h))
    paths <- if (is.null(rebase)) names(h) else file.path(rebase, basename(names(h)))
    protect(paths)
    actual <- if (algo == "md5") unname(protected[paths]) else
      vapply(paths, function(p) digest::digest(file = p, algo = "sha256"), character(1))
    eq(paste0(label, ".hash_values"), tolower(unname(actual)), tolower(unname(h)))
  }
  aggregate_only <- function(name, value) {
    forbidden <- c("firm_id", "firm_CESD", "source_row", "analysis_row", "gqid",
      "product1", "evidence_text", "matched_text")
    check(paste0(name, ".aggregate_schema"), is.data.frame(value) &&
      !any(forbidden %in% names(value)))
    tables[[name]] <<- copy(value)
  }
  stage_count <- function(x, stage) data.table(stage = stage, rows = nrow(x),
    firms = uniqueN(x$firm_id), cities = uniqueN(x$city[!is.na(x$city)]))
  compare_flags <- function(actual, expected, label) {
    cols(actual, names(expected), label)
    check(paste0(label, ".exact_firm_set"), !anyDuplicated(actual$firm_id) &&
      nrow(actual) == nrow(expected) && setequal(actual$firm_id, expected$firm_id), nrow(actual))
    k <- match(expected$firm_id, actual$firm_id)
    for (field in names(expected)) eq(paste0(label, ".", field), actual[[field]][k],
      expected[[field]])
  }

  tryCatch({
    check("verifier_primitive_fixtures", industry_2002_verifier_selftest())
    protect(script_path)
    section <- "manifest_and_hash_chains"
    message("Industry verification: binding candidate and reference chains.")
    manifest <- read_rds(manifest_path)
    check("manifest.version", identical(manifest$version, "industry_2002_20261024"))
    check("manifest.reference", identical(manifest$reference_industry, "GB/T4754-2002"))
    check("manifest.candidate_not_baseline", identical(manifest$preparation_status,
      "conservative_candidate; independent_verification_required"))
    check("manifest.no_models", identical(manifest$regression_status,
      "Not rerun; old estimates and slides unchanged"))
    check("manifest.exact_output_files", length(manifest$panels) == length(files) &&
      setequal(basename(names(manifest$panels)), files) &&
      !anyDuplicated(basename(names(manifest$panels))))
    hashes(manifest$panels, "candidate_panels", rebase = panel_dir)
    # Aggregate audit files are part of this release, not a mutable shared log.
    audit_names <- c(paste0(names(manifest$tables), ".csv"), "panel_manifest.csv")
    final_audit_dir <- "Data/derived/industry_2002_20261024/aggregate_audit"
    actual_audit_dir <- file.path(panel_dir, "aggregate_audit")
    check("manifest.audit_schema", is.list(manifest$tables) && length(manifest$tables) > 0L &&
      !is.null(names(manifest$tables)) && !anyDuplicated(names(manifest$tables)) &&
      !anyDuplicated(basename(names(manifest$audit_hashes))) &&
      setequal(names(manifest$audit_hashes), file.path(final_audit_dir, audit_names)))
    check("manifest.audit_exact_csv_inventory", dir.exists(actual_audit_dir) &&
      setequal(list.files(actual_audit_dir, pattern = "[.]csv$"), audit_names))
    hashes(manifest$audit_hashes, "sealed_aggregate_audit", rebase = actual_audit_dir)
    panel_csv <- read_csv(file.path(actual_audit_dir, "panel_manifest.csv"))
    cols(panel_csv, c("path", "md5"), "sealed_panel_manifest")
    check("sealed_panel_manifest.exact_paths", !anyDuplicated(panel_csv$path) &&
      setequal(panel_csv$path, names(manifest$panels)))
    eq("sealed_panel_manifest.hash_values", panel_csv$md5,
      unname(manifest$panels[panel_csv$path]))
    for (name in names(manifest$tables)) {
      tab <- manifest$tables[[name]]
      check(paste0("sealed_aggregate_schema.", name), is.data.frame(tab) &&
        !any(c("firm_id", "firm_CESD", "source_row", "analysis_row", "gqid", "product1",
          "evidence_text") %in% names(tab)))
    }
    if (basename(panel_dir) == "industry_2002_20261024") {
      public_dir <- "output/industry_harmonization/preparation/industry_2002_20261024"
      check("public_aggregate_copy.exact_inventory", dir.exists(public_dir) &&
        setequal(list.files(public_dir, pattern = "[.]csv$"), audit_names))
      hashes(manifest$audit_hashes, "public_aggregate_copy", rebase = public_dir)
    }
    required_inputs <- c("Data/ASIF0109.dta", "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta",
      "Data/pollution.dta", "Data/deflator_long.dta", activity_path,
      file.path(geo_dir, c("asif_row_crosswalk.rds", "cesd_row_crosswalk.rds")),
      file.path(ref_dir, c("validated/gb1994_to_2002_pairs.csv", "validated/manifest.json",
        "gb2002_official_codes.csv")))
    hashes(manifest$inputs, "candidate_inputs", required_inputs)
    code_paths <- c("scripts/R/37_prepare_industry_2002_panels.R",
      "scripts/R/industry_2002_harmonize.R", "scripts/R/geography_2005_cesd_measures.R",
      "scripts/R/industry_activity_approve.R")
    check("candidate_code.exact_four_producers", setequal(names(manifest$code_hashes), code_paths))
    hashes(manifest$code_hashes, "candidate_code", code_paths)
    parent_path <- file.path(parent_dir, "manifest.rds")
    eq("manifest.parent_path", manifest$geography_parent, parent_path)
    hashes(manifest$geography_parent_hash, "parent_manifest", parent_path)
    parent <- read_rds(parent_path)
    historical <- c("Data/analysis_sample.rds",
      "output/stable_firm_benchmarks/stayer_sample.rds",
      "output/cesd_pollution_behavior/cesd_stayer_panel.rds",
      "output/cesd_zero_missing_steps/analysis_panel.rds")
    hashes(parent$panels, "parent_panels", file.path(parent_dir, files[1:6]))
    hashes(parent$inputs, "parent_inputs", required_inputs[c(1:4, 7:8)])
    hashes(parent$historical_outputs_unchanged, "historical_panels", historical)
    hashes(parent$code_hashes, "parent_code", "scripts/R/34_prepare_geography_2005_panels.R")
    hashes(manifest$protected, "builder_protected", c(names(parent$panels), parent_path,
      names(parent$historical_outputs_unchanged)))
    check("manifest.R34_mover_contract", identical(manifest$mover_rules, parent$mover_rules) &&
      identical(unname(parent$mover_rules), c(
        "City/industry switches after existing target-key and industry joins, before finite targets/outcomes",
        "Whole raw 2001-2009 history: any invalid assignment or city/industry switch; then manufacturing, targets, pre/post")))
    mapping <- read_rds("output/geography_2005_audit/mapping/mapping_audit.rds")
    for (field in c("reference_hashes", "ancestor_hashes", "original_source_hashes",
      "row_crosswalk_hashes", "inventory_hash", "exceptions_hash", "code_hashes")) {
      check(paste0("parent.embedded_mapping.", field), identical(parent$mapping[[field]],
        mapping[[field]]))
      hashes(mapping[[field]], paste0("geography_mapping.", field))
    }
    check("geography.row_chain_paths", all(required_inputs[7:8] %in%
      names(mapping$row_crosswalk_hashes)))
    inventory <- read_rds("output/geography_2005_audit/inventory/inventory.rds")
    hashes(inventory$input_hashes, "geography_inventory.inputs")
    hashes(inventory$extract_hashes, "geography_inventory.extracts")
    ancestor <- read_rds(file.path(geo_dir, "asif_ancestor_audit.rds"))
    hashes(ancestor$manifest$input_hashes, "geography_ancestor.inputs")
    ref_manifest_path <- file.path(ref_dir, "validated/manifest.json")
    protect(ref_manifest_path)
    ref_manifest <- jsonlite::fromJSON(ref_manifest_path, simplifyVector = TRUE)
    hashes(ref_manifest$hashes, "industry_reference.sources", algo = "sha256")
    check("industry_reference.scope", identical(ref_manifest$status,
      "validated_printed_manufacturing_pairs_with_explicit_semantic_caveats"))
    pinned_sha256 <- setNames(c(
      "bebc657ee069445fdf7c22bd4509cc87e1a8cea64028addea2c440ebd4a32f97",
      "3c874d1bd20865e44e5b254d4b3bb91dc72652ccee31aacee3ac254891e533f5"),
      file.path(ref_dir, c("validated/gb1994_to_2002_pairs.csv", "gb2002_official_codes.csv")))
    hashes(pinned_sha256, "industry_reference.pinned_release", algo = "sha256")
    pairs <- read_csv(file.path(ref_dir, "validated/gb1994_to_2002_pairs.csv"))
    official <- read_csv(file.path(ref_dir, "gb2002_official_codes.csv"))
    cols(pairs, c("old_code", "new_code", "new_cic2", "new_name", "pdf_pages"), "pairs")
    cols(official, c("code", "level", "name"), "official")
    official[, code := as.integer(code)]
    check("official.complete_level_counts", identical(as.integer(table(official$level)),
      c(95L, 396L, 913L)) && identical(sort(unique(official$level)), 2:4))
    check("official.unique_codes", !anyDuplicated(official[, .(level, code)]))
    check("pairs.unique_and_official", !anyDuplicated(pairs[, .(old_code, new_code)]) &&
      all(pairs$new_code %in% official[level == 4L, code]))
    eq("pairs.target_prefix", pairs$new_cic2, pairs$new_code %/% 100L)
    check("pairs.manufacturing_counts", uniqueN(pairs[old_code >= 1300 & old_code < 4400,
      old_code]) == 544L && uniqueN(pairs[new_code >= 1300 & new_code < 4400,
      new_code]) == 482L && nrow(pairs) == ref_manifest$pair_count)
    check("reference.partial_semantics_recorded", all(c("3420", "3563", "6290") %in%
      names(ref_manifest$semantic_caveats)))
    targets <- read_dta("Data/Target_11FYP.dta")
    pollution <- read_dta("Data/pollution.dta")
    prices <- read_dta("Data/deflator_long.dta")
    cols(targets, c("city", "SO2_Target", "COD_Target"), "targets")
    cols(pollution, c("cic2", "year", "SO2_output_4", "COD_output_4", "SO2_emis_4",
      "COD_emis_4"), "pollution")
    cols(prices, c("ind2", "year", "pj", "ipj", "ph"), "prices")
    check("register_keys_unique", !anyDuplicated(targets$city) &&
      !anyDuplicated(pollution$cic2) && !anyDuplicated(prices[, .(ind2, year)]))
    check("pollution.reference_year", all(pollution$year == 2005))
    industry <- copy(pollution)[, year := NULL]
    for (d in c("I1", "I3")) {
      suffix <- if (d == "I1") "output_4" else "emis_4"
      so2_flag <- as.integer(industry[[paste0("SO2_", suffix)]] == 4L)
      cod_flag <- as.integer(industry[[paste0("COD_", suffix)]] == 4L)
      check(paste0("pollution.", d, ".known_flags"), !anyNA(so2_flag) && !anyNA(cod_flag))
      industry[, (paste0(d, "_so2")) := so2_flag]
      industry[, (paste0(d, "_cod")) := cod_flag]
      industry[, (d) := c("N", "S", "C", "B")[1L + so2_flag + 2L * cod_flag]]
    }
    prices[, price_cic2 := iv_code(ind2)]
    check("prices.normalized_keys_unique", !anyDuplicated(prices[, .(price_cic2, year)]))
    city_ref <- read_csv("output/geography_2005_audit/reference/mca_2005_codes.csv")
    cols(city_ref, "reference_city_code6", "city_reference")
    valid_cities <- unique(as.integer(substr(city_ref$reference_city_code6, 1L, 4L)))

    # Unique tuples are reconstructed from raw codes, never from saved decisions.
    # Set algebra, hierarchy constraints and partial definitions determine the
    # admissible resolution; textual activity judgments remain conditional inputs.
    verify_assignments <- function(raw, a, dataset) {
      required <- c("source_row", "firm_id", "year", "code2", "code3", "code4", "vintage",
        "dataset", "cic2_2002", "cic3_2002", "cic4_2002", "industry_source_vintage",
        "industry_mapping_status", "industry_resolution_level", "industry_candidate_codes",
        "industry_candidate_cic2", "industry_candidate_set_exhaustive", "industry_rule_id",
        "industry_evidence_ref", "industry_mapping_note", "industry_source_name_cic2",
        "industry_source_label_conflict")
      cols(a, required, paste0(dataset, ".assignments"))
      check(paste0(dataset, ".assignments.unique"), !anyDuplicated(a$source_row))
      eq(paste0(dataset, ".assignments.exact_raw_order"), a$source_row, raw$source_row)
      for (field in c("firm_id", "year")) eq(paste0(dataset, ".assignment_key.", field),
        a[[field]], raw[[field]])
      keys <- data.table(code2 = iv_code(raw$cic2_code), code3 = iv_code(raw$cic3_code),
        code4 = iv_code(raw$cic4_code), vintage = ifelse(raw$year >= 2003, "new",
          if (dataset == "ASIF") "old" else "unknown"))
      for (field in names(keys)) eq(paste0(dataset, ".source_code.", field), a[[field]],
        keys[[field]])
      eq(paste0(dataset, ".assignment_dataset"), a$dataset, rep(dataset, nrow(a)))
      tuple_key <- function(x) paste(x$code2, x$code3, x$code4, x$vintage, sep = "|")
      tuples <- unique(keys)
      expected <- rbindlist(lapply(seq_len(nrow(tuples)), function(i) {
        z <- tuples[i]
        result <- data.table(cic2_2002 = NA_integer_, cic3_2002 = NA_integer_,
          cic4_2002 = NA_integer_, industry_source_vintage = z$vintage,
          industry_mapping_status = "unresolved_missing_source_code",
          industry_resolution_level = "none", industry_candidate_codes = "",
          industry_candidate_cic2 = "", industry_candidate_set_exhaustive = TRUE,
          industry_rule_id = "", industry_evidence_ref = "")
        supplied <- c(z$code2, z$code3, z$code4)
        levels <- (2:4)[!is.na(supplied)]
        if (!length(levels)) return(result)
        source_level <- max(levels)
        source <- supplied[source_level - 1L]
        consistent <- all(vapply(levels, function(l) source %/% 10L^(source_level - l) ==
          supplied[l - 1L], logical(1)))
        if (!consistent) {
          result$industry_mapping_status <- "unresolved_source_hierarchy_conflict"
          return(result)
        }
        divisor <- 10L^(4L - source_level)
        old <- pairs[pairs$old_code %/% divisor == source]
        fresh <- if (source %in% official[official$level == source_level, code])
          official[level == 4L & code %/% divisor == source, code] else integer()
        candidates <- sort(unique(c(if (z$vintage != "new") old$new_code,
          if (z$vintage != "old") fresh)))
        sectors <- sort(unique(candidates %/% 100L))
        result$industry_candidate_codes <- paste(sprintf("%04d", candidates), collapse = ";")
        result$industry_candidate_cic2 <- paste(sectors, collapse = ";")
        result$industry_rule_id <- paste0(z$vintage, "_level", source_level, "_", source)
        result$industry_evidence_ref <- if (z$vintage == "new") "gb2002_official_codes.csv"
          else paste0("AppendixB:PDF", paste(unique(old$pdf_pages), collapse = ";"))
        partial <- z$vintage != "new" && any(old$old_code %in% c(3420L, 3563L, 6290L))
        # A few mapped leaves do not certify an entire nonmanufacturing parent.
        outside <- z$vintage != "new" &&
          !(source %/% 10L^(source_level - 2L) %in% 13:43 ||
            (source_level == 4L && nrow(old) > 0L))
        if (partial || outside) {
          result$industry_candidate_set_exhaustive <- FALSE
          result$industry_mapping_status <- if (partial) "unresolved_partial_definition"
            else "unresolved_vintage_outside_validated_scope"
          if (partial && source_level == 4L && source == 3420L)
            result$industry_candidate_cic2 <- "32;35"
          if (partial && source_level == 4L && source == 3563L)
            result$industry_candidate_cic2 <- "29;30;31;35;other_material_dependent"
          return(result)
        }
        if (length(sectors) != 1L) {
          result$industry_mapping_status <- if (!length(candidates))
            "unresolved_invalid_or_unmapped_code" else if (z$vintage == "unknown")
              "unresolved_vintage_or_cross_sector_split" else "unresolved_cross_sector_split"
          return(result)
        }
        result$cic2_2002 <- sectors
        result$industry_resolution_level <- "two_digit"
        result$industry_mapping_status <- c(old = "validated_gb1994_conversion",
          new = "gb2002_supplied_code", unknown = "two_edition_invariant_assignment")[[z$vintage]]
        if (length(unique(candidates %/% 10L)) == 1L) {
          result$cic3_2002 <- candidates[1L] %/% 10L
          result$industry_resolution_level <- "three_digit"
        }
        if (length(candidates) == 1L) {
          result$cic4_2002 <- candidates
          result$industry_resolution_level <- "four_digit"
        }
        result
      }))
      e <- expected[match(tuple_key(keys), tuple_key(tuples))]
      normalize_label <- function(x) gsub("[[:space:]]+", "", as.character(x))
      divisions <- official[level == 2L]
      names_sector <- divisions$code[match(normalize_label(raw$cic2_name),
        normalize_label(divisions$name))]
      conflict <- !is.na(names_sector) & !is.na(e$cic2_2002) & names_sector != e$cic2_2002
      e[, `:=`(industry_source_name_cic2 = names_sector,
        industry_source_label_conflict = conflict)]
      blocked <- which(dataset == "CESD" & raw$year <= 2002 & conflict)
      if (length(blocked)) e[blocked, `:=`(cic2_2002 = NA_integer_, cic3_2002 = NA_integer_,
        cic4_2002 = NA_integer_, industry_resolution_level = "none",
        industry_mapping_status = "unresolved_source_label_conflict",
        industry_candidate_set_exhaustive = FALSE)]
      if (dataset == "ASIF") {
        approval <- read_rds(activity_path)
        proposal_path <- paste0("Data/derived/industry_harmonization_work/",
          "asif_activity_proposed_decisions.rds")
        hashes(attr(approval, "proposal_input_md5"), "activity.approved_proposal", proposal_path)
        eq("activity.explicitly_pinned_proposal", unname(attr(approval, "proposal_input_md5")),
          "6fe4cc26e07e3fc552b6a9fbea80e3ab")
        hashes(attr(approval, "asif_source_md5"), "activity.approved_source", "Data/ASIF0109.dta")
        hashes(attr(approval, "approval_script_md5"), "activity.approval_producer",
          "scripts/R/industry_activity_approve.R")
        eq("activity.approval_code_matches_bundle", unname(attr(approval, "approval_script_md5")),
          unname(manifest$code_hashes["scripts/R/industry_activity_approve.R"]))
        note <- attr(approval, "approval_note")
        check("activity.approval_note", is.character(note) && length(note) == 1L &&
          !is.na(note) && nzchar(trimws(note)))
        d <- as.data.table(approval)
        proposal <- as.data.table(read_rds(proposal_path))
        fields <- c("source_row", "firm_id", "year", "source_code", "proposed_cic2",
          "proposed_cic4", "evidence_text", "evidence_file", "rule_id", "evidence_year",
          "review_status", "secondary_evidence_available", "annual_primary_corroborated",
          "any_secondary_source_conflict", "competing_secondary_evidence",
          "unclassified_secondary_evidence", "proposed_cic2_original", "proposed_cic4_original",
          "unresolved_reason_original", "main_review_hold")
        cols(d, fields, "activity.approved")
        cols(d, names(proposal), "activity.proposal_columns")
        check("activity.unique_rows", !anyDuplicated(d$source_row))
        # These are the two explicitly reviewed descriptions, not inferred
        # semantic recodes. The original proposal remains byte/hash bound.
        review_hold <- !is.na(proposal$proposed_cic2) &
          ((proposal$source_code == 2423L & proposal$evidence_text == "羽毛、球拍") |
           (proposal$source_code == 3387L & proposal$evidence_text == "钼制品触媒片"))
        eq("activity.exact_review_hold_set", d$main_review_hold, review_hold)
        mutable <- c("proposed_cic2", "proposed_cic4", "unresolved_reason")
        for (field in mutable) eq(paste0("activity.original_snapshot.", field),
          d[[paste0(field, "_original")]], proposal[[field]])
        for (field in names(proposal)) {
          value <- proposal[[field]]
          if (field %in% c("proposed_cic2", "proposed_cic4")) value[review_hold] <- NA_integer_
          if (field == "unresolved_reason")
            value[review_hold] <- "main_review_primary_activity_ambiguous"
          eq(paste0("activity.reviewed_snapshot.", field), d[[field]], value)
        }
        ix <- match(d$source_row, raw$source_row)
        check("activity.raw_keys_exist", !anyNA(ix), nrow(d))
        eq("activity.firm_keys", d$firm_id, raw$firm_id[ix])
        eq("activity.year_keys", d$year, raw$year[ix])
        eq("activity.original_code", d$source_code, keys$code4[ix])
        check("activity.early_only", all(d$year %in% 2001:2002))
        used <- which(!is.na(d$proposed_cic2))
        eq("activity.review_status", d$review_status, ifelse(is.na(d$proposed_cic2),
          "not_adopted", "approved_main_activity_review"))
        eq("activity.contemporaneous", d$evidence_year[used], d$year[used])
        eq("activity.source_file", d$evidence_file[used], rep("Data/ASIF0109.dta", length(used)))
        cols(raw, "product1", "activity.raw_product")
        clean_product <- function(x) gsub("[[:space:]\u3000]+", "", as.character(x))
        eq("activity.raw_principal_text", clean_product(d$evidence_text[used]),
          clean_product(raw$product1[ix[used]]))
        for (field in c("secondary_evidence_available", "annual_primary_corroborated"))
          check(paste0("activity.", field), all(d[[field]][used] %in% TRUE), length(used))
        for (field in c("any_secondary_source_conflict", "competing_secondary_evidence",
          "unclassified_secondary_evidence")) check(paste0("activity.", field),
            all(d[[field]][used] %in% FALSE), length(used))
        for (field in c("evidence_text", "evidence_file", "rule_id"))
          check(paste0("activity.nonblank.", field), !anyNA(d[[field]][used]) &&
            all(nzchar(trimws(d[[field]][used]))), length(used))
        valid_activity <- vapply(used, function(i) {
          choices <- pairs$new_code[pairs$old_code == d$source_code[i]]
          d$proposed_cic2[i] %in% (choices %/% 100L) &&
            (is.na(d$proposed_cic4[i]) || (d$proposed_cic4[i] %in% choices &&
              d$proposed_cic4[i] %/% 100L == d$proposed_cic2[i])) &&
            e$industry_mapping_status[ix[i]] %in%
              c("unresolved_cross_sector_split", "unresolved_partial_definition")
        }, logical(1))
        check("activity.admissible_reference_branches", all(valid_activity), length(used))
        e[ix[used], `:=`(cic2_2002 = as.integer(d$proposed_cic2[used]),
          cic3_2002 = as.integer(d$proposed_cic4[used] %/% 10L),
          cic4_2002 = as.integer(d$proposed_cic4[used]),
          industry_mapping_status = "contemporaneous_activity_resolved",
          industry_resolution_level = ifelse(is.na(d$proposed_cic4[used]),
            "two_digit", "four_digit"), industry_rule_id = d$rule_id[used],
          industry_evidence_ref = d$evidence_file[used])]
        eq("activity.assignment_evidence_text", a$industry_mapping_note[ix[used]],
          d$evidence_text[used])
        aggregate_only("ASIF_activity_approval", data.table(proposal_rows = nrow(d),
          proposed_resolved_rows = sum(!is.na(proposal$proposed_cic2)),
          explicit_review_holds = sum(review_hold),
          approved_rows = length(used), unresolved_rows = nrow(d) - length(used),
          four_digit_rows = sum(!is.na(d$proposed_cic4[used])),
          semantic_truth = "Conditional on reviewed product interpretation, not independently certified"))
      }
      # Candidate order is not semantic: the official register appends the
      # supplemented 1320 leaf. Require well-formed, duplicate-free exact sets.
      candidate_sets <- function(values, side) {
        check(paste0(dataset, ".candidate_format.", side), is.character(values) &&
          !anyNA(values) && all(grepl("^([0-9]{4})(;[0-9]{4})*$|^$", values)))
        unique_values <- unique(values)
        pieces <- strsplit(unique_values, ";", fixed = TRUE)
        check(paste0(dataset, ".candidate_no_duplicates.", side),
          !any(vapply(pieces, anyDuplicated, integer(1)) > 0L), length(values))
        canonical <- vapply(pieces, function(z) paste(sort(z), collapse = ";"), character(1))
        canonical[match(values, unique_values)]
      }
      for (field in names(e)) {
        if (field == "industry_candidate_codes") {
          eq(paste0(dataset, ".assignment.", field), candidate_sets(a[[field]], "actual"),
            candidate_sets(e[[field]], "expected"))
        } else eq(paste0(dataset, ".assignment.", field), a[[field]], e[[field]])
      }
      check(paste0(dataset, ".no_unknown_as_cleaner"), all(is.na(a$cic2_2002) ==
        startsWith(a$industry_mapping_status, "unresolved")))
      aggregate_only(paste0(dataset, "_assignment_status"), a[, .(rows = .N,
        firms = uniqueN(firm_id)), by = .(year, industry_source_vintage,
          industry_mapping_status, industry_resolution_level, industry_candidate_set_exhaustive,
          industry_source_label_conflict)])
      invisible(TRUE)
    }

    # Model merge suffixes from source schemas; never search for whichever
    # output column happens to make a comparison pass.
    join_names <- function(left, right, key) {
      shared <- setdiff(intersect(left, right), key)
      l <- setNames(ifelse(left %in% shared, paste0(left, ".x"), left), left)
      r <- setNames(ifelse(right %in% shared, paste0(right, ".y"), right), right)
      list(left = l, right = r, all = c(unname(l), unname(r[setdiff(right, key)])))
    }
    compare_parent <- function(p, filename, label, allowed_changes) {
      old <- as.data.table(read_rds(file.path(parent_dir, filename)))
      cols(old, c("source_row", "firm_id", "year", "city", "prov", "cic2"), label)
      check(paste0(label, ".parent_unique"), !anyDuplicated(old$source_row))
      k <- match(p$source_row, old$source_row)
      common <- which(!is.na(k))
      unchanged <- setdiff(intersect(names(old), names(p)), allowed_changes)
      for (field in unchanged) eq(paste0(label, ".common.", field),
        p[[field]][common], old[[field]][k[common]])
      aggregate_only(paste0(label, "_membership"), data.table(
        membership = c("common", "new_only", "old_only"),
        rows = c(length(common), sum(is.na(k)), sum(!old$source_row %in% p$source_row))))
      aggregate_only(paste0(label, "_common_checks"), data.table(field = unchanged,
        common_rows = length(common), exact_match = TRUE))
      aggregate_only(paste0(label, "_industry_changes"), data.table(
        old_cic2 = old$cic2[k[common]], new_cic2 = p$cic2[common])[, .(rows = .N),
          by = .(old_cic2, new_cic2)])
    }

    # Read one dataset at a time to keep peak memory bounded. Row-level objects
    # stay in memory; no private extracts or sample rows are exported.
    for (dataset in c("ASIF", "CESD")) {
      section <- paste0(dataset, "_raw_assignments_and_geography")
      message("Industry verification: reconstructing ", dataset, " from original rows.")
      raw <- read_dta(if (dataset == "ASIF") "Data/ASIF0109.dta" else "Data/CESD0110_raw.dta")
      original_fields <- names(raw)
      raw[, source_row := .I]
      if (dataset == "CESD") raw[, firm_id := firm_CESD]
      raw <- raw[year %in% 2001:2009]
      cols(raw, c("source_row", "firm_id", "year", "cic2_code", "cic3_code", "cic4_code",
        "cic2_name"), paste0(dataset, ".raw"))
      check(paste0(dataset, ".raw_keys"), nrow(raw) > 0L && !anyNA(raw$firm_id) &&
        all(nzchar(trimws(as.character(raw$firm_id)))) &&
        !anyDuplicated(raw[, .(firm_id, year)]))
      a <- as.data.table(read_rds(file.path(panel_dir,
        paste0(tolower(dataset), "_industry_assignments.rds"))))
      verify_assignments(raw, a, dataset)
      geo <- as.data.table(read_rds(file.path(geo_dir,
        paste0(tolower(dataset), "_row_crosswalk.rds"))))
      cols(geo, c("source_row", "firm_id", "year", geo_fields), paste0(dataset, ".geo"))
      check(paste0(dataset, ".geo_unique"), !anyDuplicated(geo$source_row))
      g <- match(raw$source_row, geo$source_row)
      check(paste0(dataset, ".geo_coverage"), !anyNA(g), nrow(raw))
      eq(paste0(dataset, ".geo_firm"), as.character(geo$firm_id[g]), as.character(raw$firm_id))
      eq(paste0(dataset, ".geo_year"), geo$year[g], raw$year)
      region <- if (dataset == "ASIF") "region_6" else "region6"
      cols(raw, region, paste0(dataset, ".raw_region"))
      eq(paste0(dataset, ".geo_raw_region"), geo$region_original[g], as.character(raw[[region]]))
      x <- raw[, .(source_row, firm_id, year)]
      x[, `:=`(city = as.integer(geo$city_2005[g]), prov = as.integer(geo$province_2005[g]),
        cic2 = a$cic2_2002)]
      x[, `:=`(target_index = match(city, targets$city), industry_index = match(cic2, industry$cic2))]
      flow <- list(stage_count(x, "Raw 2001-2009 before all joins"))
      assignment_fields <- names(a)[grepl("^cic[234]_2002$|^industry_", names(a))]
      raw_map <- setNames(original_fields, original_fields)
      target_map <- setNames(names(targets), names(targets))
      industry_map <- setNames(names(industry), names(industry))
      if (dataset == "ASIF") {
        before <- unique(c(names(raw), "city", "prov", "cic2_prior", "cic2",
          geo_fields, assignment_fields))
        first <- join_names(before, names(targets), "city")
        second <- join_names(first$all, names(industry), "cic2")
        raw_map <- second$left[first$left[original_fields]]
        names(raw_map) <- original_fields
        target_map <- second$left[first$right]
        names(target_map) <- names(targets)
        industry_map <- second$right
      }
      check_panel <- function(p, expected, label) {
        required <- c("source_row", "firm_id", "year", "city", "prov", "cic2", "cic2_prior",
          "SO2Target", "CODTarget", "I1", "I3", "Post", geo_fields, assignment_fields)
        cols(p, required, label)
        check(paste0(label, ".unique_keys"), !anyDuplicated(p$source_row) &&
          !anyDuplicated(p[, .(firm_id, year)]))
        eq(paste0(label, ".exact_membership_order"), p$source_row, sort(expected$source_row))
        k <- match(p$source_row, raw$source_row)
        ag <- match(p$source_row, a$source_row)
        gg <- match(p$source_row, geo$source_row)
        check(paste0(label, ".all_raw_keys"), !anyNA(k) && !anyNA(ag) && !anyNA(gg))
        for (field in c("firm_id", "year")) eq(paste0(label, ".key.", field),
          p[[field]], raw[[field]][k])
        for (field in geo_fields) eq(paste0(label, ".geo.", field), p[[field]], geo[[field]][gg])
        for (field in assignment_fields) eq(paste0(label, ".assignment.", field),
          p[[field]], a[[field]][ag])
        eq(paste0(label, ".canonical_cic2"), p$cic2, a$cic2_2002[ag])
        eq(paste0(label, ".prior_code"), p$cic2_prior,
          as.integer(raw[[if (dataset == "ASIF") "ind2" else "cic2_code"]][k]))
        eq(paste0(label, ".city"), p$city, as.integer(geo$city_2005[gg]))
        eq(paste0(label, ".province"), p$prov, as.integer(geo$province_2005[gg]))
        check(paste0(label, ".official_geography"), all(p$city %in% valid_cities) &&
          all(p$city %/% 100L == p$prov))
        ti <- match(p$city, targets$city)
        ii <- match(p$cic2, industry$cic2)
        check(paste0(label, ".register_keys"), !anyNA(ti) && !anyNA(ii))
        eq(paste0(label, ".SO2Target"), p$SO2Target, targets$SO2_Target[ti])
        eq(paste0(label, ".CODTarget"), p$CODTarget, targets$COD_Target[ti])
        eq(paste0(label, ".Post"), p$Post, as.integer(p$year >= 2006L))
        for (field in c("I1", "I3")) eq(paste0(label, ".", field), p[[field]], industry[[field]][ii])
        overwritten <- c("city", "prov", "cic2")
        if (dataset == "ASIF") overwritten <- c(overwritten, price_fields, asif_derived)
        for (field in setdiff(original_fields, overwritten)) {
          dest <- raw_map[[field]]
          cols(p, dest, paste0(label, ".raw.", field))
          value <- raw[[field]][k]
          if (dataset == "CESD" && field %in% measures) {
            value[!is.finite(value) | value < 0] <- NA_real_
            if (grepl("zero_missing", label) && field %in% c("cod_emis", "so2_emis"))
              value[which(value == 0)] <- NA_real_
          }
          eq(paste0(label, ".raw.", field), p[[dest]], value)
        }
        if (dataset == "ASIF") {
          for (field in names(target_map)) {
            dest <- target_map[[field]]
            cols(p, dest, paste0(label, ".target_register"))
            eq(paste0(label, ".target_register.", field), p[[dest]], targets[[field]][ti])
          }
          for (field in names(industry_map)) {
            dest <- industry_map[[field]]
            cols(p, dest, paste0(label, ".industry_register"))
            eq(paste0(label, ".industry_register.", field), p[[dest]], industry[[field]][ii])
          }
        }
        invisible(k)
      }
      section <- paste0(dataset, "_independent_filters_and_panels")
      if (dataset == "ASIF") {
        history <- x[, .(unresolved_industry_rows = sum(is.na(cic2)),
          original_observed_rows = .N), by = firm_id]
        joined <- x[!is.na(city) & !is.na(target_index) & !is.na(industry_index)]
        flow[[2L]] <- stage_count(joined, "City, target-key and industry joins before movers")
        flags <- iv_flags(joined, "ASIF")
        flags <- merge(flags, history, by = "firm_id", all.x = TRUE, sort = FALSE)
        published_flags <- as.data.table(read_rds(file.path(panel_dir, files[3L])))
        compare_flags(published_flags, flags, "ASIF.flags")
        retained <- joined[firm_id %in% flags[!industry_switch & !city_switch, firm_id]]
        flow[[3L]] <- stage_count(retained, "No observed city/industry switches")
        retained <- retained[is.finite(targets$SO2_Target[target_index]) &
          is.finite(targets$COD_Target[target_index])]
        flow[[4L]] <- stage_count(retained, "Finite target pair; no outcome/pre-post filter")
        static <- c("CODTarget_Post_both", "SO2Target_Post_both",
          "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")
        prefixes <- c("COD_both", "SO2_both", "COD_only", "SO2_only")
        suffixes <- c("pre5", "pre4", "pre3", "pre2", "pre1", "post1", "post2", "post3", "post4")
        event_fields <- as.vector(outer(prefixes, suffixes, paste0))
        asif_derived <- c("Post", "SO2Target", "CODTarget", "SO2", "COD", "COD_only",
          "SO2_only", "both", static, event_fields, paste0("x", 1:9), "year_c", "lnemp",
          "lnoutput", "lnsales", "city_f", "year_f", "cic2_f", "prov_f")
        base <- as.data.table(read_rds(file.path(panel_dir, files[1L])))
        k <- check_panel(base, joined, "ASIF_base")
        cols(base, c(price_fields, paste0(price_fields, "_prior"), asif_derived), "ASIF.repricing")
        cols(raw, c(price_fields, "va_gen", "op_profit", "fixed_assets", "gross_output",
          "sales_revenue", "employment"), "ASIF.raw_repricing")
        pk <- match(paste(base$cic2, base$year, sep = ":"),
          paste(prices$price_cic2, prices$year, sep = ":"))
        check("ASIF.price_key_coverage", !anyNA(pk) &&
          all(is.finite(prices$pj[pk]) & prices$pj[pk] > 0) &&
          all(is.finite(prices$ipj[pk]) & prices$ipj[pk] > 0), nrow(base))
        for (field in price_fields) eq(paste0("ASIF.saved_prior.", field),
          base[[paste0(field, "_prior")]], raw[[field]][k])
        for (field in c("pj", "ipj", "ph")) eq(paste0("ASIF.price_lookup.", field),
          base[[field]], prices[[field]][pk])
        numerator <- c(rva = "va_gen", rprofit = "op_profit", rfixed = "fixed_assets",
          routput = "gross_output", rsales = "sales_revenue")
        for (field in names(numerator)) {
          divisor <- if (field == "rfixed") prices$ipj[pk] else prices$pj[pk]
          eq(paste0("ASIF.nominal_reprice.", field), base[[field]],
            raw[[numerator[[field]]]][k] / divisor * 100)
        }
        eq("ASIF.lnemp", base$lnemp, suppressWarnings(log(raw$employment[k])))
        eq("ASIF.lnoutput", base$lnoutput, suppressWarnings(log(base$routput)))
        eq("ASIF.lnsales", base$lnsales, suppressWarnings(log(base$rsales)))
        eq("ASIF.year_c", base$year_c, base$year - 2001L)
        ii <- match(base$cic2, industry$cic2)
        so2 <- as.integer(industry$SO2_emis_4[ii] == 4L)
        cod <- as.integer(industry$COD_emis_4[ii] == 4L)
        expected_groups <- list(SO2 = so2, COD = cod,
          COD_only = as.integer(cod == 1L & so2 == 0L),
          SO2_only = as.integer(so2 == 1L & cod == 0L), both = as.integer(so2 == 1L & cod == 1L))
        for (field in names(expected_groups)) eq(paste0("ASIF.binary_group.", field),
          base[[field]], expected_groups[[field]])
        target_vars <- c("CODTarget", "SO2Target", "CODTarget", "SO2Target")
        group_vars <- c("both", "both", "COD_only", "SO2_only")
        for (i in seq_along(prefixes)) {
          exposure <- base[[target_vars[i]]] * expected_groups[[group_vars[i]]]
          eq(paste0("ASIF.interaction.", static[i]), base[[static[i]]],
            exposure * as.integer(base$year >= 2006L))
          for (j in 1:9) {
            field <- paste0(prefixes[i], suffixes[j])
            expected_event <- if (j == 5L) rep(0, nrow(base)) else
              exposure * as.integer(base$year == 2000L + j)
            eq(paste0("ASIF.event.", field), base[[field]], expected_event)
          }
        }
        for (j in 1:9) eq(paste0("ASIF.year_indicator.x", j), base[[paste0("x", j)]],
          as.integer(base$year == 2000L + j))
        for (field in c("city", "year", "cic2", "prov")) {
          check(paste0("ASIF.factor_class.", field), is.factor(base[[paste0(field, "_f")]]))
          eq(paste0("ASIF.factor_value.", field), as.character(base[[paste0(field, "_f")]]),
            as.character(base[[field]]))
        }
        affected <- c("cic2", price_fields, "lnoutput", "lnsales", "cic2_f",
          "SO2", "COD", "COD_only", "SO2_only", "both", static, event_fields,
          unname(industry_map))
        compare_parent(base, files[1L], "ASIF_base", affected)
        stayers <- as.data.table(read_rds(file.path(panel_dir, files[2L])))
        check_panel(stayers, retained, "ASIF_stayers")
        cols(stayers, c(names(base), "exclusion", "unresolved_industry_rows"), "ASIF.stayer_subset")
        bk <- match(stayers$source_row, base$source_row)
        check("ASIF.stayers_from_base", !anyNA(bk))
        for (field in names(base)) {
          eq(paste0("ASIF.stayer_subset.", field), stayers[[field]], base[[field]][bk])
          if (is.factor(base[[field]])) check(paste0("ASIF.stayer_factor_levels.", field),
            identical(levels(stayers[[field]]), levels(base[[field]])))
        }
        fk <- match(stayers$firm_id, flags$firm_id)
        eq("ASIF.stayer_exclusion", stayers$exclusion, flags$exclusion[fk])
        eq("ASIF.stayer_unknown_history", stayers$unresolved_industry_rows,
          flags$unresolved_industry_rows[fk])
        compare_parent(stayers, files[2L], "ASIF_stayers", affected)
        aggregate_only("ASIF_unknown_history", flags[, .(firms = .N),
          by = .(has_unknown_rows = unresolved_industry_rows > 0L, industry_switch, city_switch)])
        aggregate_only("ASIF_stayer_period_support", stayers[, .(has_pre = any(year < 2006),
          has_post = any(year >= 2006)), by = firm_id][, .(firms = .N), by = .(has_pre, has_post)])
        aggregate_only("ASIF_repricing", base[, .(rows = .N,
          changed_pj = sum(pj != pj_prior, na.rm = TRUE),
          changed_ipj = sum(ipj != ipj_prior, na.rm = TRUE)), by = .(year, cic2_prior, cic2)])
        rm(base, stayers, flags, published_flags, history, joined, retained)
      } else {
        flags <- iv_flags(x, "CESD")
        published_flags <- as.data.table(read_rds(file.path(panel_dir, files[6L])))
        compare_flags(published_flags, flags, "CESD.flags")
        aggregate_only("CESD_exclusion_semantics", flags[, .(firms = .N),
          by = .(invalid_assignment, unresolved_industry, industry_switch,
            resolved_industry_switch, city_switch, eligible_firm)])
        eligible <- x[firm_id %in% flags[eligible_firm == TRUE, firm_id]]
        flow[[2L]] <- stage_count(eligible, "Whole-history invalid/mover exclusions before joins")
        eligible <- eligible[!is.na(industry_index)]
        flow[[3L]] <- stage_count(eligible, "Manufacturing register membership")
        eligible <- eligible[is.finite(targets$SO2_Target[target_index]) &
          is.finite(targets$COD_Target[target_index])]
        flow[[4L]] <- stage_count(eligible, "Finite target pair")
        periods <- eligible[, .(has_pre = any(year < 2006), has_post = any(year >= 2006),
          observed_years = length(unique(year))), by = firm_id]
        retained <- eligible[firm_id %in% periods[has_pre & has_post, firm_id]]
        flow[[5L]] <- stage_count(retained, "At least one pre and one post year")
        base <- as.data.table(read_rds(file.path(panel_dir, files[4L])))
        k <- check_panel(base, retained, "CESD_base")
        cols(base, c("invalid_assignment", "eligible_firm", "has_pre", "has_post", "observed_years"),
          "CESD.periods")
        check("CESD.valid_retained_flags", all(!base$invalid_assignment & base$eligible_firm))
        for (field in c("has_pre", "has_post", "observed_years"))
          eq(paste0("CESD.period.", field), base[[field]],
            periods[[field]][match(base$firm_id, periods$firm_id)])
        cols(raw, measures, "CESD.raw_measures")
        clean <- lapply(setNames(measures, measures), function(field) {
          v <- raw[[field]][k]
          v[!is.finite(v) | v < 0] <- NA_real_
          v
        })
        check_measures <- function(p, zero = FALSE) {
          values <- list(ww_facility = as.numeric(clean$ww_num > 0),
            exhaust_facility = as.numeric(clean$exhaust_num > 0))
          for (pol in c("cod", "so2")) {
            emission <- clean[[paste0(pol, "_emis")]]
            removed <- clean[[paste0(pol, "_remov")]]
            generated <- clean[[paste0(pol, "_gen")]]
            valid <- is.finite(emission) & is.finite(removed) & is.finite(generated) &
              generated > 0 & removed <= generated &
              abs(generated - emission - removed) <= .01 * pmax(generated, emission + removed, 1)
            share <- rep(NA_real_, length(emission))
            share[which(valid)] <- removed[which(valid)] / generated[which(valid)]
            values[[paste0(pol, "_removal_share")]] <- share
            values[[paste0(pol, "_gen_tons")]] <- generated / 1000
            if (zero) {
              is_zero <- is.finite(emission) & emission == 0
              values[[paste0(pol, "_zero_recoded")]] <- is_zero
              emission[is_zero] <- NA_real_
            }
            values[[paste0(pol, "_emis")]] <- emission
            values[[paste0(pol, "_tons")]] <- emission / 1000
            log_emission <- log_intensity <- intensity <- rep(NA_real_, length(emission))
            positive <- which(emission > 0)
            positive_output <- which(clean$output_CESD > 0)
            both_positive <- which(emission > 0 & clean$output_CESD > 0)
            log_emission[positive] <- log(emission[positive])
            intensity[positive_output] <- emission[positive_output] / clean$output_CESD[positive_output]
            log_intensity[both_positive] <- log(emission[both_positive] /
              clean$output_CESD[both_positive])
            values[[paste0("ln_", pol)]] <- log_emission
            values[[paste0(pol, "_intensity")]] <- intensity
            values[[paste0("ln_", pol, "_intensity")]] <- log_intensity
          }
          label <- if (zero) "CESD_zero_missing" else "CESD_base"
          cols(p, names(values), paste0(label, ".measurements"))
          for (field in names(values)) eq(paste0(label, ".formula.", field), p[[field]], values[[field]])
        }
        check_measures(base)
        compare_parent(base, files[4L], "CESD_base", c("cic2", "I1", "I3"))
        zero <- as.data.table(read_rds(file.path(panel_dir, files[5L])))
        check_panel(zero, retained, "CESD_zero_missing")
        check_measures(zero, zero = TRUE)
        changing <- unlist(lapply(c("cod", "so2"), function(pol)
          c(paste0(pol, c("_emis", "_tons", "_intensity")),
            paste0("ln_", pol, c("", "_intensity")))))
        cols(zero, names(base), "CESD.zero_base_schema")
        for (field in setdiff(names(base), changing)) eq(paste0("CESD.zero_unchanged.", field),
          zero[[field]], base[[field]])
        compare_parent(zero, files[5L], "CESD_zero_missing", c("cic2", "I1", "I3"))
        aggregate_only("CESD_zero_recode", rbindlist(lapply(c("cod", "so2"), function(pol)
          data.table(pollutant = pol, rows = nrow(zero),
            zero_cells = sum(base[[paste0(pol, "_emis")]] == 0, na.rm = TRUE),
            missing_after = sum(is.na(zero[[paste0(pol, "_emis")]]))))))
        rm(base, zero, flags, published_flags, eligible, retained, periods, clean)
      }
      independent_flow <- rbindlist(flow)
      recorded_flow <- manifest$tables[[paste0(dataset, "_sample_flow")]]
      cols(recorded_flow, c("stage", "rows", "firms", "cities"), paste0(dataset, ".sealed_flow"))
      for (field in c("rows", "firms", "cities")) eq(paste0(dataset, ".sealed_flow.", field),
        recorded_flow[[field]], independent_flow[[field]])
      aggregate_only(paste0(dataset, "_independent_sample_flow"), independent_flow)
      rm(raw, a, geo, x)
      invisible(gc())
    }
  }, error = function(e) {
    last <- if (length(tests)) tests[[length(tests)]] else NULL
    failure <<- if (!is.null(last) && !last$passed) last$test else
      paste0("runtime_error_in_", section)
    if (is.null(last) || last$passed) tests[[length(tests) + 1L]] <<- data.table(
      section = section, test = failure, passed = FALSE, examined = NA_real_, failures = NA_real_)
    # Deliberately do not serialize arbitrary errors: some readers print row values.
  })
  section <- "final_immutability"
  message("Industry verification: rechecking all consumed/protected file hashes.")
  after <- if (length(protected)) tools::md5sum(names(protected)) else character()
  unchanged <- length(protected) > 0L && identical(protected, after)
  tests[[length(tests) + 1L]] <- data.table(section = section,
    test = "all_consumed_and_protected_files_unchanged", passed = unchanged,
    examined = length(protected), failures = sum(is.na(after) | after != protected))
  if (!unchanged && is.null(failure)) failure <- "all_consumed_and_protected_files_unchanged"
  checks <- rbindlist(tests)
  passed <- is.null(failure) && all(checks$passed)
  status <- if (passed) "PASS_IMPLEMENTATION_CONDITIONAL_ON_REFERENCES" else "FAIL_NOT_CERTIFIED"
  hash_table <- data.table(path = names(protected), before_md5 = unname(protected),
    after_md5 = unname(after), unchanged = !is.na(after) & after == protected)
  report <- list(status = status, started_utc = started,
    finished_utc = format(Sys.time(), tz = "UTC", usetz = TRUE), panel_dir = panel_dir,
    manifest_md5 = unname(protected[manifest_path]), verifier_md5 = unname(protected[script_path]),
    failure = failure, all_checks_completed = passed, models_run = FALSE,
    assignment_truth = "Conditional on recorded reference and explicitly approved activity judgments",
    historical_identity = "No full CESD historical industry identity claim",
    tests = checks, tables = tables, hashes = hash_table, session = sessionInfo())
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  fwrite(checks, file.path(out_dir, "checks.csv"), bom = TRUE)
  fwrite(hash_table, file.path(out_dir, "hash_bindings.csv"), bom = TRUE)
  for (name in names(tables)) fwrite(tables[[name]], file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
  saveRDS(report, file.path(out_dir, "verification.rds"))
  flow_lines <- character()
  for (dataset in c("ASIF", "CESD")) {
    flow <- tables[[paste0(dataset, "_independent_sample_flow")]]
    if (!is.null(flow)) flow_lines <- c(flow_lines, paste0("### ", dataset), "",
      "| Independently reconstructed stage | Rows | Firms | Cities |",
      "|---|---:|---:|---:|", vapply(seq_len(nrow(flow)), function(i)
        paste0("| ", flow$stage[i], " | ", flow$rows[i], " | ", flow$firms[i],
          " | ", flow$cities[i], " |"), character(1)), "")
  }
  lines <- c("# Independent verification of the industry-2002 candidate panels", "",
    paste0("Status: **", status, "**. Completed ", report$finished_utc, "."), "",
    paste0("Candidate: `", panel_dir, "`. Manifest MD5: `", report$manifest_md5, "`."),
    paste0("Verifier MD5: `", report$verifier_md5, "`."), "",
    paste0(sum(checks$passed), "/", nrow(checks), " executed assertions passed. ",
      if (passed) "All planned check stages completed." else
        paste0("Fail-fast at `", failure, "`; subsequent stages are not certified.")), "",
    "## Independently reconstructed sample counts", "", flow_lines,
    "## Scope and interpretation", "",
    "This is independent implementation verification, conditional on the bound references and",
    "explicitly approved activity judgments. It does not promote the conservative candidate,",
    "freeze a baseline, certify every semantic branch, or establish full historical CESD identity.",
    "No builder/helper was sourced, no canonical data or parent panel was written, and no model was run.", "",
    "## Checks", "",
    "- Bind eight candidate files, sealed aggregate-audit CSVs and their published copies, raw inputs,",
    "  approved activity/proposal/approval-producer attributes, all four producer code hashes, geography",
    "  parent, recorded ancestors/inventory, and pinned reference SHA256 values before reference use.",
    "- Reconstruct every assignment from raw cic2_code/cic3_code/cic4_code and reference candidate sets;",
    "  preserve partial semantic uncertainty and block conflicting exact early-CESD division labels.",
    "- Check approved ASIF evidence against the same raw row/year/product1, approval statuses and",
    "  corroboration/conflict flags. Semantic product interpretation remains conditional, not automated truth.",
    "- Reconstruct ASIF target/industry joins BEFORE mover flags, then finite targets; no pre/post or outcome",
    "  filter. Reconstruct CESD whole-history invalid/mover exclusions BEFORE sectors, targets and pre/post support.",
    "- Check exact row sets/order, raw fields (with documented geography/repricing/measurement exceptions),",
    "  assignment/geography provenance, cic2_prior, target/group registers, all ASIF interactions and factors.",
    "- Verify ASIF saved nominal / new pj * 100 (fixed assets / ipj * 100), saved prior prices/real values,",
    "  logs, CESD nonnegative measures/accounting shares and independent pollutant-zero recoding.",
    "- Compare all unaffected common parent fields and the strict base/stayer and base/zero subset contracts;",
    "  rehash all consumed/protected files after verification. Only aggregate diagnostics are exported.", "",
    "## Unknown assignment is not a confirmed move", "",
    "CESD industry_switch retains R34's legacy unique-count behavior, including NA. A known code plus NA",
    "can therefore set it TRUE; resolved_industry_switch requires at least two distinct nonmissing codes.",
    "Unknown assignments independently trigger invalid-assignment whole-firm exclusion. ASIF unknown rows",
    "leave at the industry join before switch checks; retained firms can have incomplete resolved histories.", "",
    "## Remaining substantive limits", "",
    "Early CESD edition-invariant assignments are conditional on the supplied codes representing GB1994 or",
    "GB2002; possible upstream backfilling cannot be reversed. Official origin does not establish vintage.",
    "ASIF remains the fixed cleaned input population with original clipping/selection; price-table classification",
    "provenance and first-product versus value-added-ranked principal activity are not independently established.",
    "Hash equality proves consistency with recorded bytes, not correctness of all source content.", "",
    "## Verifier self-review", "",
    "R-review checklist applied by the implementing agent; this is not a separate reviewer sign-off.",
    "Synthetic fixtures cover NA versus NaN, malformed codes, unknown versus resolved moves, and",
    "the consequences of applying finite-target filtering before versus after ASIF mover flags.",
    "A preliminary run stopped at an overly strict proposal-equality assertion. The verifier now",
    "checks the pinned original proposal plus only the explicit reviewed hold transformations,",
    "including original-value columns, hold flags, reason text and non-adoption status.", "",
    "## Reproduction and aggregate outputs", "", "```powershell",
    "Rscript --vanilla scripts/R/38_verify_industry_2002_panels.R --run", "```", "",
    "Aggregate checks, hash bindings, flows and outcome comparisons are in",
    "`output/industry_harmonization/verification/`; `verification.rds` binds results to the exact manifest.")
  writeLines(lines, report_path, useBytes = TRUE)
  message("Industry verification: ", status, "; ", sum(checks$passed), "/", nrow(checks), " assertions.")
  if (!passed) stop("Industry candidate not certified; see aggregate verification report: ",
    failure, call. = FALSE)
  invisible(report)
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) && args[1L] == "--run") {
    stopifnot(length(args) <= 2L)
    if (length(args) == 2L) verify_industry_2002_panels(args[2L]) else verify_industry_2002_panels()
  } else if (identical(args, "--self-test")) {
    stopifnot(industry_2002_verifier_selftest())
    message("Verifier synthetic fixtures passed; no candidate data read or written.")
  } else if (length(args)) stop("Use --run [panel_dir] or --self-test.", call. = FALSE)
}
