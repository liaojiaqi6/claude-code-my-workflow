# Audit ASIF's preserved ancestor administrative codes; never correct a panel.
# Inputs: selected raw/cleaned ASIF columns, current R sample, local 2005 reference.
# Private outputs: Data/derived/geography_2005_audit/asif_ancestor_*.rds.
# Aggregate outputs: output/geography_2005_audit/ancestor/ (no firm identifiers).
# Run from repository root; --self-test exercises ambiguity/reference guards only.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(jsonlite)
})
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))

valid_id <- function(x) !is.na(x) & nzchar(x) & x != "."
normal_name <- function(x) {
  x <- gsub("[[:space:]\u3000]+", "", as.character(x))
  x[!valid_id(x)] <- NA_character_
  x
}
valid_code <- function(x, digits) !is.na(x) & grepl(paste0("^[0-9]{", digits, "}$"), x)
different_known <- function(x, y) !is.na(x) & !is.na(y) & x != y
same_known <- function(x, y) !is.na(x) & !is.na(y) & x == y

# Resolve by firm/year, using a nonmissing exact gqid only to disambiguate.
# Even identical duplicate raw rows remain ambiguous; no first/last-row selection.
resolve_ancestors <- function(query, raw_keys) {
  q <- copy(query[, .(analysis_row, firm_id, year, gqid)])
  stopifnot(!anyDuplicated(q$analysis_row), !anyDuplicated(raw_keys$raw_row))
  q[, analysis_pair_count := .N, by = .(firm_id, year)]
  r <- raw_keys[valid_id(firm_id) & is.finite(year),
                .(firm_id, year, raw_row, ancestor_gqid = gqid)]
  pairs <- merge(q, r, by = c("firm_id", "year"), all.x = TRUE,
                 allow.cartesian = TRUE, sort = FALSE)
  pairs[, `:=`(
    gqid_exact = valid_id(gqid) & valid_id(ancestor_gqid) & gqid == ancestor_gqid,
    gqid_conflict = valid_id(gqid) & valid_id(ancestor_gqid) & gqid != ancestor_gqid)]
  counts <- pairs[, .(raw_pair_count = sum(!is.na(raw_row)),
                      gqid_match_count = sum(gqid_exact),
                      gqid_conflict_count = sum(gqid_conflict)), by = analysis_row]
  decision <- merge(q, counts, by = "analysis_row", sort = FALSE)
  decision[, join_status := fcase(
    !valid_id(firm_id) | !is.finite(year), "invalid_analysis_key",
    analysis_pair_count > 1L, "unresolved_duplicate_analysis_pair",
    raw_pair_count == 0L, "unmatched_firm_year",
    raw_pair_count == 1L & gqid_conflict_count > 0L, "unresolved_gqid_conflict",
    raw_pair_count == 1L, "unique_firm_year",
    gqid_match_count == 1L, "unique_with_gqid",
    gqid_match_count > 1L, "unresolved_duplicate_gqid",
    default = "unresolved_multiple_raw_pairs")]
  pairs <- merge(pairs, decision[, .(analysis_row, join_status)],
                 by = "analysis_row", sort = FALSE)
  selected <- pairs[join_status == "unique_firm_year" |
                      (join_status == "unique_with_gqid" & gqid_exact),
                    .(analysis_row, selected_raw_row = raw_row)]
  stopifnot(!anyDuplicated(selected$analysis_row), !anyNA(selected$selected_raw_row))
  decision <- merge(decision, selected, by = "analysis_row", all.x = TRUE, sort = FALSE)
  setorder(decision, analysis_row)
  unresolved <- pairs[!join_status %in% c("unique_firm_year", "unique_with_gqid")]
  stopifnot(nrow(decision) == nrow(query),
            sum(!is.na(decision$selected_raw_row)) == nrow(selected))
  list(matches = decision, unresolved = unresolved)
}

prepare_reference <- function(reference) {
  needed <- c("code6", "name", "level", "province_code6", "province_name",
              "reference_city_code6", "reference_city_name")
  stopifnot(all(needed %in% names(reference)), !anyDuplicated(reference$code6),
            all(valid_code(reference$code6, 6L)))
  ref <- copy(reference[, ..needed])
  for (nm in names(ref)) ref[!valid_id(get(nm)), (nm) := NA_character_]
  ref[, `:=`(ref_prov = as.integer(substr(province_code6, 1L, 2L)),
              ref_city = suppressWarnings(as.integer(substr(reference_city_code6, 1L, 4L))),
              norm_prov = normal_name(province_name), norm_city = normal_name(reference_city_name),
              norm_county = normal_name(name))]
  counties <- ref[level == "county"]
  by_prov <- counties[, .(name_matches = .N,
    name_code = if (.N == 1L) code6 else NA_character_), by = .(norm_prov, norm_county)]
  by_city <- counties[!is.na(norm_city), .(name_matches = .N,
    name_code = if (.N == 1L) code6 else NA_character_),
    by = .(norm_prov, norm_city, norm_county)]
  by_prov[, lookup := paste(norm_prov, norm_county, sep = "\034")]
  by_city[, lookup := paste(norm_prov, norm_city, norm_county, sep = "\034")]
  list(all = ref, by_prov = by_prov, by_city = by_city,
       provinces = ref[level == "province", .(norm_prov, ref_prov)])
}

# Exact 2005 snapshot lookups only. Unknown historical codes remain unresolved;
# the historical territorial crosswalk is owned by a separate workflow.
annotate_geography <- function(d, reference) {
  ref <- reference$all
  d[, `:=`(admin_is_12_digits = valid_code(ancestor_admin_code, 12L),
            working_is_6_digits = valid_code(ancestor_working_region6, 6L))]
  d[, ancestor_admin6 := fifelse(admin_is_12_digits,
                                 substr(ancestor_admin_code, 1L, 6L), NA_character_)]
  d[, `:=`(norm_prov = normal_name(ancestor_prov_name),
            norm_city = normal_name(ancestor_city_name),
            norm_county = normal_name(ancestor_county_name))]
  for (kind in c("admin", "working")) {
    code <- if (kind == "admin") d$ancestor_admin6 else d$ancestor_working_region6
    index <- match(code, ref$code6)
    d[, (paste0(kind, "_ref_", c("level", "name", "prov", "city", "city_name"))) :=
        list(ref$level[index], ref$name[index], ref$ref_prov[index],
             ref$ref_city[index], ref$reference_city_name[index])]
  }
  pi <- match(paste(d$norm_prov, d$norm_county, sep = "\034"), reference$by_prov$lookup)
  ci <- match(paste(d$norm_prov, d$norm_city, d$norm_county, sep = "\034"),
              reference$by_city$lookup)
  prov_code <- reference$by_prov$name_code[pi]
  city_code <- reference$by_city$name_code[ci]
  d[, named_county2005 := fifelse(!is.na(city_code), city_code, prov_code)]
  d[, name_match_method := fcase(!is.na(city_code), "exact_province_city_county",
                                !is.na(prov_code), "exact_unique_province_county",
                                default = "unresolved_names")]
  ni <- match(d$named_county2005, ref$code6)
  d[, `:=`(named_ref_prov = ref$ref_prov[ni], named_ref_city = ref$ref_city[ni],
            named_ref_city_name = ref$reference_city_name[ni],
            reported_prov = reference$provinces$ref_prov[
              match(norm_prov, reference$provinces$norm_prov)])]
  known_provinces <- reference$provinces$ref_prov
  admin_prov <- suppressWarnings(as.integer(substr(d$ancestor_admin6, 1L, 2L)))
  working_prov <- suppressWarnings(as.integer(substr(d$ancestor_working_region6, 1L, 2L)))
  admin_prov[!admin_prov %in% known_provinces] <- NA_integer_
  working_prov[!d$working_is_6_digits | !working_prov %in% known_provinces] <- NA_integer_
  d[, `:=`(admin_prefix_prov = admin_prov, working_prefix_prov = working_prov,
    upstream_code_changed = admin_is_12_digits & working_is_6_digits &
      different_known(ancestor_admin6, ancestor_working_region6),
    admin_working_cross_province = different_known(admin_prov, working_prov),
    admin_working_cross_2005_city = different_known(admin_ref_city, working_ref_city),
    reported_name_working_cross_province = different_known(reported_prov, working_prov),
    named_working_cross_2005_city = different_known(named_ref_city, working_ref_city),
    admin_county_name_disagreement = admin_ref_level %in% "county" &
      !is.na(norm_county) & !same_known(norm_county, normal_name(admin_ref_name)),
    keshan_430105 = norm_county %in% "克山县" & ancestor_working_region6 %in% "430105")]
  city_unspecified <- is.na(d$norm_city) | d$norm_city %in% c("市辖区", "县", "市辖县")
  admin_supported <- d$admin_ref_level %in% "county" &
    same_known(d$norm_county, normal_name(d$admin_ref_name)) &
    same_known(d$reported_prov, d$admin_ref_prov) &
    (city_unspecified | same_known(d$norm_city, normal_name(d$admin_ref_city_name)))
  # Name-derived suggestions are strong only if the actual administrative field
  # supplies an agreeing recognized province/prefecture aggregate, not an unknown code.
  name_supported <- !is.na(d$named_county2005) &
    d$admin_ref_level %in% c("province", "prefecture") &
    same_known(d$admin_prefix_prov, d$named_ref_prov) &
    (is.na(d$admin_ref_city) | same_known(d$admin_ref_city, d$named_ref_city)) &
    (city_unspecified | same_known(d$norm_city, normal_name(d$named_ref_city_name)))
  d[, candidate_county2005 := fcase(admin_supported, ancestor_admin6,
    name_supported, named_county2005, default = NA_character_)]
  candidate_index <- match(d$candidate_county2005, ref$code6)
  d[, `:=`(candidate_city2005 = ref$ref_city[candidate_index],
    candidate_county_name = ref$name[candidate_index],
    candidate_city_name = ref$reference_city_name[candidate_index],
    candidate_evidence = fcase(admin_supported, "admin12_county_and_exact_names",
      name_supported, "admin12_aggregate_and_unique_exact_names", default = "not_corroborated"))]
  d[, strong_working_code_candidate := !is.na(candidate_county2005) &
      (!working_is_6_digits | different_known(candidate_county2005, ancestor_working_region6))]
  d[, c("norm_prov", "norm_city", "norm_county") := NULL]
  invisible(d)
}

run_self_tests <- function() {
  q <- data.table(analysis_row = 1:8, firm_id = c("a", "b", "c", "d", "e", "f", "z", "z"),
                  year = 2005L, gqid = c("A", "B2", "C", "D", "E", "", "Z", "Z"))
  r <- data.table(raw_row = 1:9, firm_id = c("a", "b", "b", "c", "c", "d", "f", "z", "z"),
                  year = 2005L, gqid = c("A", "B1", "B2", "C", "C", "OTHER", "", "Z", "Z"))
  m <- resolve_ancestors(q, r)
  stopifnot(identical(m$matches$selected_raw_row, c(1L, 3L, NA_integer_, NA_integer_,
    NA_integer_, 7L, NA_integer_, NA_integer_)),
    m$matches[analysis_row == 3L, join_status] == "unresolved_duplicate_gqid",
    m$matches[analysis_row == 4L, join_status] == "unresolved_gqid_conflict",
    nrow(m$unresolved[analysis_row == 3L & !is.na(raw_row)]) == 2L,
    !valid_code("230229", 12L), valid_code("230229000000", 12L))
  fixture <- data.table(code6 = c("230000", "230200", "230229", "430000", "430100", "430105"),
    name = c("黑龙江省", "齐齐哈尔市", "克山县", "湖南省", "长沙市", "开福区"),
    level = rep(c("province", "prefecture", "county"), 2L),
    province_code6 = rep(c("230000", "430000"), each = 3L),
    province_name = rep(c("黑龙江省", "湖南省"), each = 3L),
    reference_city_code6 = c("", "230200", "230200", "", "430100", "430100"),
    reference_city_name = c("", "齐齐哈尔市", "齐齐哈尔市", "", "长沙市", "长沙市"))
  d <- data.table(ancestor_admin_code = c("230229000000", "230000000000", "230229", "230299000000"),
    ancestor_working_region6 = "430105", ancestor_prov_name = "黑龙江省",
    ancestor_city_name = "齐齐哈尔市", ancestor_county_name = "克山县")
  annotate_geography(d, prepare_reference(fixture))
  stopifnot(identical(d$strong_working_code_candidate, c(TRUE, TRUE, FALSE, FALSE)),
    identical(d$candidate_county2005, c("230229", "230229", NA_character_, NA_character_)),
    all(d$keshan_430105), d$admin_working_cross_2005_city[1])
  message("PASS: exact keys, duplicate preservation, gqid conflicts, actual 12-digit field, and candidate guards.")
}

arguments <- commandArgs(trailingOnly = TRUE)
stopifnot(all(arguments %in% "--self-test"))
run_self_tests()
if (!"--self-test" %in% arguments) {
  out_dir <- "output/geography_2005_audit/ancestor"
  private_dir <- "Data/derived/geography_2005_audit"
  inputs <- c(raw = "Data/ASIF9809_raw.dta", cleaned = "Data/ASIF0109.dta",
    current = "Data/analysis_sample.rds",
    reference = "output/geography_2005_audit/reference/mca_2005_codes.csv",
    upstream_code = "scripts/Stata/matchPK.do",
    audit_code = "scripts/R/31_asif_geography_ancestor_audit.R")
  stopifnot(all(file.exists(inputs)))
  before <- file.info(inputs)[, c("size", "mtime")]
  initial_small_hashes <- tools::md5sum(inputs[c("reference", "upstream_code", "audit_code")])
  reference <- prepare_reference(fread(inputs[["reference"]], colClasses = "character",
                                       na.strings = ""))
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(private_dir, recursive = TRUE, showWarnings = FALSE)
  tables <- list()
  export_aggregate <- function(name, value) {
    value <- as.data.table(value)
    # Count columns such as gqid_match_count contain no identifiers.
    stopifnot(!any(grepl("(^|_)(firm_id|gqid|raw_row|source_row|analysis_row|legal_id)$", names(value))))
    tables[[name]] <<- value
    fwrite(value, file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
  }
  message("Reading cleaned ASIF keys/geography and current-analysis assignment.")
  needed <- c("firm_id", "year", "gqid", "region_6", "prov", "prov_name", "city_name", "county_name")
  analysis <- as.data.table(zap_labels(read_dta(inputs[["cleaned"]], col_select = all_of(needed))))
  analysis[, analysis_row := .I]
  setnames(analysis, c("prov", "prov_name", "city_name", "county_name"),
           c("analysis_prov", "analysis_prov_name", "analysis_city_name", "analysis_county_name"))
  current_full <- readRDS(inputs[["current"]])
  current <- as.data.table(current_full)[, .(firm_id, year, current_gqid = gqid,
    current_region6 = region_6, current_city = city, current_prov = prov, current_present = TRUE)]
  rm(current_full)
  invisible(gc())
  stopifnot(!anyDuplicated(current[, .(firm_id, year)]))
  current_rows <- nrow(current)
  analysis <- merge(analysis, current, by = c("firm_id", "year"), all.x = TRUE, sort = FALSE)
  analysis[, current_gqid_conflict := valid_id(gqid) & valid_id(current_gqid) & gqid != current_gqid]
  analysis[, in_current_analysis := current_present %in% TRUE & !current_gqid_conflict]
  stopifnot(!anyDuplicated(analysis$analysis_row), sum(analysis$in_current_analysis) == current_rows)
  setorder(analysis, analysis_row)
  rm(current)
  invisible(gc())

  message("Reading all raw observations, selecting only identifiers and location fields.")
  raw_columns <- c(firm_id = "工业企业标识码", year = "统计时间", gqid = "企业匹配唯一标识码",
    ancestor_working_region6 = "省地县码", ancestor_admin_code = "行政区划代码",
    ancestor_prov_name = "省自治区直辖市", ancestor_city_name = "地区市州盟",
    ancestor_county_name = "县区市旗", ancestor_township = "乡镇")
  metadata <- read_dta(inputs[["raw"]], n_max = 0)
  stopifnot(all(unname(raw_columns[names(raw_columns) != "ancestor_township"]) %in% names(metadata)))
  available <- raw_columns[raw_columns %in% names(metadata)]
  raw <- as.data.table(zap_labels(read_dta(inputs[["raw"]], col_select = all_of(unname(available)))))
  setnames(raw, unname(available), names(available))
  township_present <- "ancestor_township" %in% names(raw)
  if (!township_present) raw[, ancestor_township := NA_character_]
  raw[, raw_row := .I]
  stopifnot(is.character(raw$firm_id), is.character(raw$gqid), is.character(raw$ancestor_admin_code),
            all(raw$year[is.finite(raw$year)] == as.integer(raw$year[is.finite(raw$year)])))
  raw_rows <- nrow(raw)
  message("Raw selected fields loaded: ", format(raw_rows, big.mark = ","), " rows. Annotating candidate flags.")
  # Names/codes repeat across firm-years. Resolve each distinct geography once,
  # then broadcast flags; row keys and duplicate records are never collapsed.
  geography_fields <- c("ancestor_admin_code", "ancestor_working_region6", "ancestor_prov_name",
                        "ancestor_city_name", "ancestor_county_name")
  geography <- unique(raw[, ..geography_fields])
  geography[, geography_index := .I]
  raw[geography, geography_index := i.geography_index, on = geography_fields]
  stopifnot(!anyNA(raw$geography_index))
  annotate_geography(geography, reference)
  annotated_fields <- setdiff(names(geography), c(geography_fields, "geography_index"))
  raw[, (annotated_fields) := lapply(annotated_fields, function(nm) geography[[nm]][geography_index])]
  raw[, geography_index := NULL]
  rm(geography)
  invisible(gc())

  # Recognize the legacy name-repair signatures without executing the Stata code.
  # This tests consistency with the source, not proof of a particular historical run.
  code_lines <- readLines(inputs[["upstream_code"]], encoding = "UTF-8", warn = FALSE)
  pattern <- '^replace\\s+省地县码\\s*=\\s*"([0-9]{6})"\\s+if\\s+wh2\\s*==\\s*"00"\\s*&\\s*(县区市旗|乡镇)\\s*==\\s*"([^"]+)"'
  parsed <- regmatches(code_lines, regexec(pattern, code_lines, perl = TRUE))
  line_numbers <- which(lengths(parsed) == 4L)
  rules <- rbindlist(lapply(line_numbers, function(i) data.table(source_line = i,
    replacement = parsed[[i]][2], field = parsed[[i]][3], name = parsed[[i]][4])))
  stopifnot(nrow(rules) > 0L, any(rules$name == "克山县" & rules$replacement == "430105"))
  raw[, `:=`(source_rule_signature = NA_character_, rule_expected_working6 = ancestor_admin6)]
  eligible_prefix <- raw$admin_is_12_digits & substr(raw$ancestor_admin6, 3L, 4L) == "00"
  for (i in seq_len(nrow(rules))) {
    field <- if (rules$field[i] == "县区市旗") "ancestor_county_name" else "ancestor_township"
    rows <- which(eligible_prefix & raw[[field]] == rules$name[i])
    raw[rows, `:=`(source_rule_signature = paste0(rules$field[i], ":", rules$name[i], "->", rules$replacement[i]),
                  rule_expected_working6 = rules$replacement[i])]
  }
  raw[, `:=`(legacy_rule_signature_agrees = !is.na(source_rule_signature) &
      same_known(rule_expected_working6, ancestor_working_region6),
    keshan_override_signature = keshan_430105 & admin_is_12_digits &
      substr(ancestor_admin6, 3L, 4L) %in% "00",
    admin_prefix_construction_documented = year >= 2004 & year <= 2009)]
  export_aggregate("legacy_rule_definitions", rules)
  export_aggregate("raw_admin_formats", raw[, .(rows = .N, firms = uniqueN(firm_id)),
    by = .(year, admin_characters = nchar(ancestor_admin_code), admin_is_12_digits)][order(year, admin_characters)])

  base_flags <- c("upstream_code_changed", "admin_working_cross_province", "admin_working_cross_2005_city",
    "reported_name_working_cross_province", "named_working_cross_2005_city",
    "admin_county_name_disagreement", "strong_working_code_candidate", "legacy_rule_signature_agrees",
    "keshan_430105", "keshan_override_signature")
  flag_counts <- function(d, scope, flags) rbindlist(lapply(flags, function(flag) {
    selected <- which(d[[flag]] %in% TRUE)
    data.table(scope = scope, flag = flag, rows = length(selected), firms = uniqueN(d$firm_id[selected]))
  }))
  raw_flag_counts <- flag_counts(raw, "raw_all_years", base_flags)
  export_aggregate("raw_flag_counts", raw_flag_counts)
  pattern_fields <- c("ancestor_admin6", "ancestor_working_region6", "ancestor_prov_name",
    "ancestor_city_name", "ancestor_county_name", "admin_ref_level", "admin_ref_name",
    "admin_ref_city", "working_ref_name", "working_ref_city", "source_rule_signature",
    "legacy_rule_signature_agrees", "admin_working_cross_province", "admin_working_cross_2005_city")
  export_aggregate("raw_code_change_patterns", raw[upstream_code_changed == TRUE,
    .(rows = .N, firms = uniqueN(firm_id), first_year = min(year), last_year = max(year)),
    by = pattern_fields][order(-rows)])
  keshan_fields <- c("year", "ancestor_admin6", "ancestor_working_region6", "ancestor_prov_name",
    "ancestor_city_name", "ancestor_county_name", "keshan_430105", "keshan_override_signature",
    "candidate_county2005", "candidate_evidence")
  export_aggregate("raw_keshan", raw[normal_name(ancestor_county_name) %in% c("克山县", "克山"),
    .(rows = .N, firms = uniqueN(firm_id)), by = keshan_fields][order(year)])
  message("Raw flags: ", toJSON(raw_flag_counts, dataframe = "rows", auto_unbox = TRUE))

  message("Resolving cleaned-ASIF firm/year joins, retaining every ambiguous raw candidate.")
  matching <- resolve_ancestors(analysis, raw[, .(raw_row, firm_id, year, gqid)])
  export_aggregate("join_status", matching$matches[, .(rows = .N, firms = uniqueN(firm_id)),
    by = .(join_status, raw_pair_count, gqid_match_count)][order(join_status)])
  duplicate_pairs <- raw[, .N, by = .(firm_id, year)][N > 1L]
  export_aggregate("raw_duplicate_key_counts", duplicate_pairs[, .(pairs = .N, rows = sum(N)), by = N])
  rm(duplicate_pairs)
  # All unresolved alternatives, including their exact location fields, stay private.
  unresolved_locations <- merge(matching$unresolved,
    raw[, c("raw_row", setdiff(names(raw), c("raw_row", "firm_id", "year", "gqid"))), with = FALSE],
    by = "raw_row", all.x = TRUE, sort = FALSE)
  saveRDS(unresolved_locations, file.path(private_dir, "asif_ancestor_unresolved.rds"))
  selected_rows <- sort(unique(na.omit(matching$matches$selected_raw_row)))
  ancestor_selected <- raw[match(selected_rows, raw_row)]
  setnames(ancestor_selected, c("raw_row", "gqid"), c("selected_raw_row", "ancestor_gqid"))
  ancestor_selected[, c("firm_id", "year") := NULL]
  source <- merge(analysis, matching$matches[, setdiff(names(matching$matches), c("firm_id", "year", "gqid")),
    with = FALSE], by = "analysis_row", all.x = TRUE, sort = FALSE)
  source <- merge(source, ancestor_selected, by = "selected_raw_row", all.x = TRUE, sort = FALSE)
  rm(raw, ancestor_selected, unresolved_locations, matching)
  invisible(gc())
  setorder(source, analysis_row)
  stopifnot(nrow(source) == nrow(analysis), identical(source$analysis_row, analysis$analysis_row))
  source[, `:=`(ancestor_uniquely_matched = !is.na(selected_raw_row),
    raw_working_equals_cleaned_region = same_known(ancestor_working_region6, region_6),
    raw_working_differs_cleaned_region = different_known(ancestor_working_region6, region_6))]
  current_index <- match(paste0(source$current_city, "00"), reference$all$code6)
  source[, current_city2005_exact := reference$all$ref_city[current_index]]
  source[, `:=`(
    current_city_not_in_2005_reference = in_current_analysis & is.na(current_city2005_exact),
    admin_current_cross_province = in_current_analysis &
      different_known(admin_prefix_prov, current_prov),
    admin_current_cross_2005_city = in_current_analysis &
      different_known(admin_ref_city, current_city2005_exact),
    strong_current_city_candidate = in_current_analysis & !is.na(candidate_county2005) &
      different_known(candidate_city2005, current_city2005_exact),
    strong_current_province_candidate = in_current_analysis & !is.na(candidate_county2005) &
      different_known(as.integer(substr(candidate_county2005, 1L, 2L)), current_prov))]
  extra_flags <- c("ancestor_uniquely_matched", "raw_working_equals_cleaned_region",
    "raw_working_differs_cleaned_region", "current_city_not_in_2005_reference",
    "admin_current_cross_province", "admin_current_cross_2005_city",
    "strong_current_city_candidate", "strong_current_province_candidate")
  counts <- rbindlist(list(raw_flag_counts,
    flag_counts(source, "cleaned_ASIF0109", c(base_flags, extra_flags)),
    flag_counts(source[in_current_analysis == TRUE], "current_analysis", c(base_flags, extra_flags))))
  export_aggregate("flag_counts", counts)
  export_aggregate("current_join_status", source[in_current_analysis == TRUE,
    .(rows = .N, firms = uniqueN(firm_id)), by = join_status])
  export_aggregate("matched_keshan", source[normal_name(ancestor_county_name) %in% c("克山县", "克山"),
    .(rows = .N, firms = uniqueN(firm_id)), by = c("in_current_analysis", keshan_fields)][order(year)])
  candidate_fields <- c("ancestor_admin6", "ancestor_working_region6", "ancestor_prov_name",
    "ancestor_city_name", "ancestor_county_name", "candidate_county2005", "candidate_county_name",
    "candidate_city2005", "candidate_city_name", "candidate_evidence", "current_city",
    "strong_working_code_candidate", "strong_current_city_candidate", "strong_current_province_candidate",
    "source_rule_signature", "keshan_430105")
  export_aggregate("strong_candidates", source[strong_working_code_candidate %in% TRUE |
      strong_current_city_candidate %in% TRUE | strong_current_province_candidate %in% TRUE,
    .(rows = .N, firms = uniqueN(firm_id), first_year = min(year), last_year = max(year)),
    by = c("in_current_analysis", candidate_fields)][order(-strong_current_province_candidate,
      -strong_current_city_candidate, -rows)])
  conflict_fields <- c("ancestor_admin6", "ancestor_working_region6", "ancestor_prov_name",
    "ancestor_city_name", "ancestor_county_name", "admin_ref_level", "admin_ref_name",
    "admin_ref_city", "working_ref_city", "current_city", "named_county2005", "named_ref_city",
    "admin_current_cross_province", "admin_current_cross_2005_city", "candidate_evidence")
  export_aggregate("current_conflict_patterns", source[in_current_analysis == TRUE &
      (admin_current_cross_province %in% TRUE | admin_current_cross_2005_city %in% TRUE |
       reported_name_working_cross_province %in% TRUE | named_working_cross_2005_city %in% TRUE),
    .(rows = .N, firms = uniqueN(firm_id), first_year = min(year), last_year = max(year)),
    by = conflict_fields][order(-admin_current_cross_province, -rows)])
  export_aggregate("coverage", data.table(scope = c("raw_all_years", "cleaned_ASIF0109", "current_analysis"),
    rows = c(raw_rows, nrow(source), sum(source$in_current_analysis)),
    uniquely_matched = c(NA_integer_, sum(source$ancestor_uniquely_matched),
      sum(source$ancestor_uniquely_matched & source$in_current_analysis))))
  message("Matched-analysis flags: ", toJSON(counts[scope == "current_analysis"],
                                             dataframe = "rows", auto_unbox = TRUE))
  saveRDS(source, file.path(private_dir, "asif_ancestor_source.rds"))

  message("Checking provenance and completing aggregate/private audit bundles.")
  stopifnot(identical(before, file.info(inputs)[, c("size", "mtime")]),
    identical(initial_small_hashes, tools::md5sum(inputs[c("reference", "upstream_code", "audit_code")])))
  hashes <- tools::md5sum(inputs)
  stopifnot(!anyNA(hashes), identical(before, file.info(inputs)[, c("size", "mtime")]))
  manifest <- list(created_at = format(Sys.time(), tz = "UTC", usetz = TRUE),
    input_hashes = hashes, input_metadata = before, township_present = township_present,
    private_source = file.path(private_dir, "asif_ancestor_source.rds"),
    private_unresolved = file.path(private_dir, "asif_ancestor_unresolved.rds"),
    identity = "Primary firm/year; exact nonmissing gqid disambiguates; unresolved duplicates retained.",
    administrative_field = "ancestor_admin6 is the first six characters ONLY of the actual 12-digit administrative field.",
    limitations = c("Raw working region6 is inherited by the cleaned panel, not independent evidence.",
      "Reference matches are end-2005 snapshot candidates, not territorial succession or corrections.",
      "Strong flags require exact administrative/name corroboration; unknown historical codes are not assigned.",
      "Name-repair signatures establish consistency, not execution provenance of the June-2025 build.",
      "No panels, targets, industry/mover exclusions, outcomes, or regression results were changed."))
  saveRDS(list(manifest = manifest, tables = tables, session = sessionInfo()),
          file.path(private_dir, "asif_ancestor_audit.rds"))
  write_json(list(manifest = manifest, coverage = tables$coverage, flag_counts = counts,
    join_status = tables$join_status), file.path(out_dir, "summary.json"), pretty = TRUE,
    auto_unbox = TRUE, na = "null")
  writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
  # Verify the deliverable can be reopened; public tables were already identifier-guarded.
  check <- readRDS(file.path(private_dir, "asif_ancestor_source.rds"))
  stopifnot(nrow(check) == nrow(source), identical(check$analysis_row, source$analysis_row),
    identical(check$selected_raw_row, source$selected_raw_row),
    all(is.na(check$selected_raw_row[!check$ancestor_uniquely_matched])))
  message("Completed ancestor audit: ", out_dir, "; private firm-year source: ", manifest$private_source)
}
