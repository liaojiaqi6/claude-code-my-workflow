# Synthetic geography safeguards; no firm data or model outputs are changed.
# Author: project research workflow / Codex; date: 2026-10-23.
library(data.table)
set.seed(20261023)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/geography_2005_crosswalk.R", encoding = "UTF-8")
ref <- load_geography_2005_reference()
codes <- c("533321", "452122", "452128", "452223", "452226", "640382",
  "642222", "410881", "419001", "110101", "441901", "999999", "51022",
  "440602", "640324", "430105", "420983", "341223", "341224", "341227",
  "320822", "321083", "632124", "342102", "341281", "320899", "410899", NA_character_)
lookup <- build_geography_2005_lookup(codes, ref)
stopifnot(!anyDuplicated(lookup$region_original))
city <- setNames(lookup$city_2005, lookup$region_original)
stopifnot(city[["533321"]] == 5333L, city[["452122"]] == 4501L,
  city[["452128"]] == 4514L, city[["452223"]] == 4502L,
  city[["452226"]] == 4513L, city[["640382"]] == 6401L,
  city[["642222"]] == 6405L, is.na(city[["410881"]]), is.na(city[["419001"]]),
  city[["110101"]] == 1100L, city[["441901"]] == 4419L,
  is.na(city[["999999"]]), is.na(city[["51022"]]),
  city[["420983"]] == 4213L, city[["341223"]] == 3416L, city[["341224"]] == 3416L,
  city[["341227"]] == 3416L, city[["320822"]] == 3207L, city[["321083"]] == 3212L,
  city[["632124"]] == 6301L, city[["342102"]] == 3416L, city[["341281"]] == 3416L)
if (is.null(ref$additional) || !"440602" %in% ref$additional$code) {
  stopifnot(is.na(city[["440602"]]))
} else stopifnot(city[["440602"]] == 4406L)
stopifnot(is.na(lookup[region_original == "441901", county_2005]),
  lookup[region_original == "441901", mapping_status] == "city_only_nonstandard_county")
records <- data.table(region_original = c("640324", "640324", "441901", "430105", "452122"),
  year = c(2001L, 2005L, 2005L, 2005L, 2001L), prov = c(64L, 64L, 44L, 23L, 45L),
  city_name = c("吴忠市", "吴忠市", "中山市", "长沙市", "南宁市"),
  county_name = NA_character_)
before <- copy(records)
exceptions <- data.table(code = "640324", year_min = 2001L, year_max = 2004L,
  source_url = "synthetic_test", note = "Test partial cross-city transfer")
result <- resolve_geography_2005(records, lookup, ref, exceptions)
stopifnot(identical(records, before), identical(result$year, records$year),
  is.na(result$city_2005[1]), result$mapping_status[1] == "unresolved_partial_transfer",
  result$city_2005[2] == 6403L, is.na(result$city_2005[3]),
  result$mapping_status[3] == "unresolved_city_name_conflict",
  is.na(result$city_2005[4]), result$mapping_status[4] == "unresolved_province_conflict",
  result$city_2005[5] == 4501L)
unknown <- data.table(region_original = c("320899", "441901", "441901"),
  year = 2001L, prov = c(32L, 44L, 44L), city_name = c("", "", "东莞市"),
  county_name = c("灌南县", NA_character_, NA_character_))
unknown_result <- resolve_geography_2005(unknown, lookup, ref)
stopifnot(is.na(unknown_result$city_2005[1]), is.na(unknown_result$city_2005[2]),
  unknown_result$city_2005[3] == 4419L)
direct_conflict <- resolve_geography_2005(data.table(region_original = "410899",
  year = 2001L, prov = 41L, city_name = "焦作市", county_name = "济源市"), lookup, ref)
stopifnot(is.na(direct_conflict$city_2005),
  direct_conflict$mapping_status == "unresolved_county_name_conflict")
missing_code <- resolve_geography_2005(data.table(region_original = NA_character_,
  year = 2001L, prov = 32L, city_name = NA_character_, county_name = NA_character_), lookup, ref)
stopifnot(nrow(missing_code) == 1L, !missing_code$city_resolved,
  missing_code$mapping_status == "unresolved_code")
message("PASS: historical city, split-prefecture, direct-admin, malformed-code, no-mutation, and partial-transfer safeguards.")
