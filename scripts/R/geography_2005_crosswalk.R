# Shared end-2005 geography resolver for ASIF and CESD.
# Author: project research workflow / Codex; date: 2026-10-23.
# This module defines functions only. It never changes an input panel in place.
# Administrative identity is not proof of unchanged territory: documented
# cross-city partial transfers take precedence over an exact six-digit match.

#' Load dated official administrative-code snapshots.
#' @param root Directory containing the audited MCA reference files.
#' @return List with reference, history, official city names, and fingerprints.
load_geography_2005_reference <- function(root =
    "output/geography_2005_audit/reference") {
  paths <- file.path(root, c("mca_2000_2009_code_history.csv", "mca_2005_codes.csv"))
  history <- data.table::fread(paths[1], colClasses = "character", na.strings = "")
  reference <- data.table::fread(paths[2], colClasses = "character", na.strings = "")
  extra_path <- file.path(root, "mca_pre2000_codes.csv")
  if (file.exists(extra_path)) {
    history <- data.table::rbindlist(list(history, data.table::fread(extra_path,
      colClasses = "character", na.strings = "")), fill = TRUE)
    paths <- c(paths, extra_path)
  }
  additional_path <- "scripts/config/geography_2005_documented_city_changes.csv"
  additional <- NULL
  if (file.exists(additional_path)) {
    additional <- data.table::fread(additional_path,
      colClasses = c(code = "character", county_2005 = "character"), na.strings = c("", "NA"))
    stopifnot(!anyDuplicated(additional$code))
    paths <- c(paths, additional_path)
  }
  stopifnot(!anyDuplicated(reference$code6),
    all(reference$reference_date == "2005-12-31"),
    reference[level == "province", .N] == 31L,
    reference[level == "prefecture", .N] == 333L,
    reference[level == "county", .N] == 2862L)
  reference[, city_2005 := as.integer(substr(reference_city_code6, 1L, 4L))]
  cities <- reference[level == "prefecture" |
    code6 %in% c("110000", "120000", "310000", "500000"),
    .(city_2005, city_name_2005 = name, source_url)]
  stopifnot(!anyNA(cities$city_2005), !anyDuplicated(cities$city_2005))
  list(reference = reference, history = history, cities = cities, additional = additional,
       hashes = tools::md5sum(paths))
}

#' Build a code-identity lookup, before year-specific territory exceptions.
#' @param codes Six-digit source codes; malformed codes are retained unresolved.
#' @param ref Output of load_geography_2005_reference().
#' @return One row per source code, with no invented county identities.
build_geography_2005_lookup <- function(codes, ref) {
  reference <- ref$reference
  history <- ref$history
  lookup <- data.table::data.table(
    region_original = sort(unique(as.character(codes)), na.last = TRUE))
  lookup[, `:=`(county_2005 = NA_character_, city_2005 = NA_integer_,
    mapping_status = "unresolved_code", mapping_source = NA_character_,
    mapping_note = "No supported end-2005 city identity")]
  index <- match(lookup$region_original, reference$code6)
  exact <- which(!is.na(index))
  lookup[exact, `:=`(city_2005 = reference$city_2005[index[exact]],
    county_2005 = data.table::fifelse(reference$level[index[exact]] == "county",
      reference$code6[index[exact]], NA_character_),
    mapping_status = data.table::fifelse(reference$level[index[exact]] == "county",
      "exact_2005_county", "official_2005_city_code"),
    mapping_source = reference$source_url[index[exact]],
    mapping_note = "Official end-2005 administrative identity; boundary exceptions checked separately")]
  lookup[!is.na(county_2005) & is.na(city_2005), `:=`(
    mapping_status = "direct_admin_no_prefecture",
    mapping_note = "Province-administered county; do not borrow a neighboring prefecture target")]
  generic_names <- c("城区", "郊区", "市辖区", "矿区", "新区", "县", "东区", "西区",
    "市中区", "新市区", "南郊区", "北郊区", "西市区", "东市区")
  for (row in which(lookup$mapping_status == "unresolved_code")) {
    code <- lookup$region_original[row]
    if (is.na(code) || !grepl("^[0-9]{6}$", code)) next
    old <- unique(history[code6 == code & level == "county",
      .(name, province_code6, reference_city_code6, source_url)])
    prefix <- as.integer(substr(code, 1L, 4L))
    province <- as.integer(substr(code, 1L, 2L))
    if (province %in% c(11L, 12L, 31L, 50L)) prefix <- province * 100L
    # County identity takes precedence over a surviving old city prefix.
    # For example, Guannan moved out of Huaiyin although prefix 3208 survived.
    if (nrow(old)) {
      candidates <- reference[level == "county" &
        province_code6 %in% old$province_code6 & name %in% setdiff(old$name, generic_names)]
      if (nrow(candidates) == 1L) {
        lookup[row, `:=`(city_2005 = candidates$city_2005,
          county_2005 = candidates$code6,
          mapping_status = if (is.na(candidates$city_2005))
            "direct_admin_no_prefecture" else "historical_county_identity",
          mapping_source = paste(unique(c(old$source_url, candidates$source_url)), collapse = " | "),
          mapping_note = "Same non-generic county identity in official historical and 2005 snapshots")]
      }
    }
    # A changed county name has no inferred prefecture-name/prefix fallback.
    # Municipality-internal county reorganizations do retain one city identity.
    if (lookup$mapping_status[row] == "unresolved_code" && nrow(old) &&
        province %in% c(11L, 12L, 31L, 50L)) {
      lookup[row, `:=`(city_2005 = province * 100L,
        mapping_status = "historical_municipality_county",
        mapping_source = paste(unique(c(old$source_url, reference$source_url[1])), collapse = " | "),
        mapping_note = "Historical county within a direct municipality; successor county unresolved")]
    } else if (lookup$mapping_status[row] == "unresolved_code" && nrow(old)) {
      lookup[row, `:=`(mapping_status = "unresolved_historical_county",
        mapping_source = paste(unique(old$source_url), collapse = " | "),
        mapping_note = "County was renamed or divided; no positively supported 2005 parent crosswalk yet")]
    }
    # A nonstandard suffix is not repaired into a fictitious county. City-only
    # use is conditional on record-level name/province checks in the next stage.
    if (lookup$mapping_status[row] == "unresolved_code" && !nrow(old) &&
        prefix %in% ref$cities$city_2005) {
      lookup[row, `:=`(city_2005 = prefix,
        mapping_status = "city_only_nonstandard_county",
        mapping_source = ref$cities$source_url[match(prefix, ref$cities$city_2005)],
        mapping_note = "Recognized 2005 city prefix; suffix not an official county identity")]
    }
  }
  # Explicit whole-unit cases not resolved by literal county-name equality.
  # Detailed legal evidence is in geography_2005_admin_changes_sources.md.
  overrides <- data.table::data.table(
    code = c("452121", "452226", "410881", "640382", "640321", "640322",
             "640421", "642222", "460004"),
    county = c(NA, "451302", "419001", "640181", NA, "640521", "640522", "640522", NA),
    city = c(4501L, 4513L, NA_integer_, 6401L, 6405L, 6405L, 6405L, 6405L, 4601L),
    note = c("Former Yongning territory lies within 2005 Nanning; successor county not unique",
      "Former Laibin county became Xingbin district",
      "Jiyuan is province-administered, not Jiaozuo",
      "Lingwu transferred from Wuzhong to Yinchuan",
      "Former Zhongwei county territory is in 2005 Zhongwei; county successor not unique",
      "Zhongning transferred to Zhongwei; partial-transfer exceptions still apply",
      "Haiyuan transferred to Zhongwei", "Old Haiyuan county code belongs to 2005 Zhongwei",
      "Former Qiongshan incorporated into Haikou; successor county not unique"))
  for (i in seq_len(nrow(overrides))) {
    lookup[region_original == overrides$code[i], `:=`(
      county_2005 = overrides$county[i], city_2005 = overrides$city[i],
      mapping_status = if (is.na(overrides$city[i])) "direct_admin_no_prefecture" else "documented_transfer",
      mapping_source = "quality_reports/geography_2005_admin_changes_sources.md; official MCA annual snapshots",
      mapping_note = overrides$note[i])]
  }
  # Additional explicitly documented changes. County NA deliberately preserves
  # one-to-many county splits whose prefecture destination is nonetheless known.
  documented <- data.table::data.table(
    code = c("452129", "452601", "452701", "452402", "452426", "452427",
      "452501", "452502", "342102", "341281", "640223"),
    county = c("451402", "451002", "451202", "451102", "451102", NA,
      NA, NA, "341602", "341602", "640205"),
    city = c(4514L, 4510L, 4512L, 4511L, 4511L, 4511L, 4509L, 4508L, 3416L, 3416L, 6402L),
    source = c("https://www.gov.cn/gongbao/content/2003/content_62553.htm",
      "https://www.gov.cn/gongbao/content/2002/content_61537.htm",
      "https://www.gov.cn/gongbao/content/2002/content_61631.htm",
      "https://www.gov.cn/gongbao/content/2002/content_61630.htm",
      "https://www.gov.cn/gongbao/shuju/1997/gwyb199712.pdf",
      "https://www.gov.cn/gongbao/content/2002/content_61630.htm",
      "https://www.gov.cn/gongbao/shuju/1997/gwyb199715.pdf",
      "https://www.gov.cn/gongbao/shuju/1995/gwyb199527.pdf",
      "https://zrzyj.bozhou.gov.cn/XxgkContent/show/2475579.html",
      "https://zrzyj.bozhou.gov.cn/XxgkContent/show/2475579.html",
      "https://www.gov.cn/gongbao/content/2004/content_63116.htm"))
  for (i in seq_len(nrow(documented))) lookup[region_original == documented$code[i],
    `:=`(county_2005 = documented$county[i], city_2005 = documented$city[i],
      mapping_status = "documented_transfer", mapping_source = documented$source[i],
      mapping_note = "Documented administrative reorganization; county NA indicates a non-unique county successor")]
  if (!is.null(ref$additional)) {
    extra <- ref$additional
    stopifnot(all(extra$city_2005 %in% ref$cities$city_2005),
      all(is.na(extra$county_2005) | extra$county_2005 %in% reference[level == "county", code6]))
    for (i in seq_len(nrow(extra))) lookup[region_original == extra$code[i],
      `:=`(county_2005 = extra$county_2005[i], city_2005 = extra$city_2005[i],
        mapping_status = "documented_city_reorganization", mapping_source = extra$source_url[i],
        mapping_note = extra$note[i])]
  }
  lookup
}

#' Resolve record geography without freezing a firm's assignment in time.
#' @param records Data with region_original, year, prov, city_name, county_name.
#' @param lookup Code lookup from build_geography_2005_lookup().
#' @param ref Official reference bundle.
#' @param partial_transfers Table with code, year_min, year_max, source_url, note.
#' @return Copy retaining row order and raw fields; unsupported city is NA.
resolve_geography_2005 <- function(records, lookup, ref, partial_transfers = NULL) {
  result <- data.table::copy(data.table::as.data.table(records))
  stopifnot(all(c("region_original", "year", "prov", "city_name", "county_name") %in% names(result)),
    !anyDuplicated(lookup$region_original))
  index <- match(result$region_original, lookup$region_original)
  stopifnot(!anyNA(index))
  for (field in setdiff(names(lookup), "region_original")) result[, (field) := lookup[[field]][index]]
  result[, `:=`(province_2005 = as.integer(substr(region_original, 1L, 2L)),
    county_verified = !is.na(county_2005), geography_reference = "2005-12-31")]
  code_year <- paste(ref$history$code6, ref$history$year)
  result[, code_valid_in_recorded_year := paste(region_original, year) %in% code_year]
  result[, code_vintage_status := data.table::fcase(code_valid_in_recorded_year,
    "contemporaneous_code_identity", region_original %in% ref$history$code6,
    "retired_or_retrofitted_code", default = "not_in_official_snapshots")]
  # Recorded province is a consistency check, not independent ASIF evidence:
  # ASIF's cleaned province was itself generated from its working county code.
  result[!is.na(city_2005) & (is.na(prov) | city_2005 %/% 100L != as.integer(prov)),
    `:=`(city_2005 = NA_integer_, county_2005 = NA_character_, county_verified = FALSE,
      mapping_status = "unresolved_province_conflict", mapping_note = "Source province disagrees with code-assigned city")]
  # Only an unambiguous official prefecture name can contradict a numeric city.
  # Historical names for a dissolved prefecture are not used as modern cities.
  names_map <- unique(ref$history[level == "prefecture" &
    code6 %in% paste0(ref$cities$city_2005, "00"),
    .(reported_name = name, named_city = as.integer(substr(code6, 1L, 4L)))])
  names_map <- names_map[, if (data.table::uniqueN(named_city) == 1L) .SD[1L], by = reported_name]
  named_city <- names_map$named_city[match(result$city_name, names_map$reported_name)]
  result[, reported_city_conflict := !is.na(named_city) & !is.na(city_2005) & named_city != city_2005]
  # Documented county transfers often carry the OLD parent name. Those are not
  # contradictory evidence. For unsupported suffixes, however, no override is safe.
  result[reported_city_conflict & mapping_status == "city_only_nonstandard_county",
    `:=`(city_2005 = NA_integer_, mapping_status = "unresolved_city_name_conflict",
      mapping_note = "Nonstandard county suffix and conflicting official city name")]
  # Unsupported suffixes require affirmative name corroboration, not merely
  # absence of a contradiction. A blank/unrecognized name does not validate a code.
  corroborated <- !is.na(named_city) & named_city == result$city_2005
  municipality <- result$province_2005 %in% c(11L, 12L, 31L, 50L)
  result[mapping_status == "city_only_nonstandard_county" &
    !(data.table::fcoalesce(corroborated, FALSE) | municipality),
    `:=`(city_2005 = NA_integer_, mapping_status = "unresolved_nonstandard_county",
      mapping_note = "City prefix alone is insufficient; no corroborating official city-name identity")]
  # Exact named counties within the reported province can contradict city-only
  # records. Historical names valid in that city prevent false generic aliases.
  named_counties <- ref$reference[level == "county" &
    !name %in% c("城区", "郊区", "矿区", "市中区", "新市区", "东区", "西区"),
    .(county_name = name, province = as.integer(substr(code6, 1L, 2L)), county_city = city_2005)]
  named_counties <- named_counties[, if (.N == 1L) .SD,
    by = .(county_name, province)]
  name_index <- match(paste(result$county_name, result$province_2005),
    paste(named_counties$county_name, named_counties$province))
  county_city <- named_counties$county_city[name_index]
  result[mapping_status %in% c("city_only_nonstandard_county", "official_2005_city_code") &
    !is.na(name_index) & !is.na(city_2005) & (is.na(county_city) | county_city != city_2005),
    `:=`(city_2005 = NA_integer_, mapping_status = "unresolved_county_name_conflict",
      mapping_note = "City-only code conflicts with a uniquely named county in the same province")]
  if (!is.null(partial_transfers) && nrow(partial_transfers)) {
    for (i in seq_len(nrow(partial_transfers))) {
      rule <- partial_transfers[i]
      result[region_original == rule$code & year >= rule$year_min & year <= rule$year_max,
        `:=`(city_2005 = NA_integer_, county_2005 = NA_character_, county_verified = FALSE,
          mapping_status = if ("status" %in% names(rule)) rule$status else "unresolved_partial_transfer",
          mapping_source = rule$source_url,
          mapping_note = rule$note)]
    }
  }
  result[, city_resolved := !is.na(city_2005)]
  result
}
