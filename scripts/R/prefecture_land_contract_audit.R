# ============================================================
# Prefecture land-contract data audit
# Author: Jiaqi Liao / Codex research workflow
# Last modified: 2026-11-21
# Purpose: Audit partitioned national land-transfer contract records and assess
#          whether they support prefecture-level analysis of government land
#          supply under 11th FYP SO2/COD target pressure.
# Inputs: LAND_DATA_DIR/land1.dta, land2.dta, land3.dta
#         output/prefecture_so2_cod/preflight/analysis_panel.rds
# Outputs: output/prefecture_land_listing/audit/{tables,figures,*.rds}
# ============================================================

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(haven)
})
if (!requireNamespace("digest", quietly = TRUE)) {
  stop("Package 'digest' is required for SHA-256 provenance checks.")
}
if (!requireNamespace("openssl", quietly = TRUE)) {
  stop("Package 'openssl' is required for SHA-256 file provenance checks.")
}

set.seed(42)
options(stringsAsFactors = FALSE)

land_data_dir <- Sys.getenv("LAND_DATA_DIR", unset = "")
if (!nzchar(land_data_dir)) {
  stop("Set LAND_DATA_DIR to the directory containing land1.dta-land3.dta.")
}

input_files <- file.path(land_data_dir, paste0("land", 1:3, ".dta"))
target_panel_path <- file.path(
  "output", "prefecture_so2_cod", "preflight", "analysis_panel.rds"
)
stopifnot(all(file.exists(input_files)), file.exists(target_panel_path))

audit_script_path <- file.path("scripts", "R", "prefecture_land_contract_audit.R")
sha256_file <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  as.character(openssl::sha256(connection))
}

output_dir <- file.path("output", "prefecture_land_listing", "audit")
table_dir <- file.path(output_dir, "tables")
figure_dir <- file.path(output_dir, "figures")
staging_dir <- file.path(output_dir, "staging")
invisible(lapply(c(output_dir, table_dir, figure_dir, staging_dir), dir.create,
  recursive = TRUE, showWarnings = FALSE
))
checkpoint_version <- "2026-11-21-v2"

tables <- list()
export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(table_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

theme_project <- function(base_size = 13) {
  theme_minimal(base_size = base_size) +
    theme(
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      plot.title = element_text(face = "bold", color = "#2c3e50"),
      strip.text = element_text(face = "bold")
    )
}

# Convert UTF-8 bytes that were stored under a Latin-1 Stata encoding back to
# valid UTF-8 strings. The transformation is deterministic and non-mutating.
repair_stata_utf8 <- function(x) {
  output <- iconv(x, from = "UTF-8", to = "latin1", sub = NA_character_)
  Encoding(output[!is.na(output)]) <- "UTF-8"
  output
}

parse_contract_date <- function(x) {
  normalized <- trimws(x)
  normalized <- sub("[[:space:]].*$", "", normalized)
  normalized <- gsub("-", "/", normalized, fixed = TRUE)
  normalized[normalized %in% c("", "1900/1/1", "1900/01/01")] <- NA_character_
  suppressWarnings(as.IDate(normalized, format = "%Y/%m/%d"))
}

classification_patterns <- list(
  listing = "\u6302\u724c\u51fa\u8ba9",
  auction = "\u62cd\u5356\u51fa\u8ba9",
  tender = "\u62db\u6807\u51fa\u8ba9",
  agreement = "\u534f\u8bae\u51fa\u8ba9",
  allocation = "\u5212\u62e8",
  industrial = "\u5de5\u4e1a\u7528\u5730",
  residential = "\u4f4f\u5b85|\u4f4f\u623f",
  commercial = paste0(
    "\u5546\u670d|\u5546\u4e1a|\u5546\u52a1|\u6279\u53d1\u96f6\u552e|",
    "\u4f4f\u5bbf\u9910\u996e"
  )
)

sum_positive <- function(x) sum(fifelse(is.finite(x) & x > 0, x, 0), na.rm = TRUE)

selected_columns <- c(
  "v1", "recorderguid", "code", "supervise_number",
  "landchina_city_code", "district_code", "area", "source", "purpose",
  "supply", "classification", "price", "land_usage_right_id",
  "appointed_deal_date", "approved", "contract_date",
  "purposeclassification", "province_name", "province_code",
  "city_name", "city_code", "district_name", "lat", "lng", "create_time"
)
repair_columns <- c(
  "source", "purpose", "supply", "classification", "approved",
  "purposeclassification", "province_name", "city_name", "district_name"
)

target_panel_sha256 <- sha256_file(target_panel_path)
audit_script_sha256 <- sha256_file(audit_script_path)
transformation_spec_sha256 <- digest::digest(list(
  checkpoint_version = checkpoint_version,
  selected_columns = selected_columns,
  repair_columns = repair_columns,
  repair_function = deparse(body(repair_stata_utf8)),
  date_parser = deparse(body(parse_contract_date)),
  classification_patterns = classification_patterns
), algo = "sha256")
source_sha256 <- setNames(
  vapply(input_files, sha256_file, character(1)),
  basename(input_files)
)

# 1. Sequential file audit and aggregation ----
file_summaries <- list()
missingness_parts <- list()
category_parts <- list()
key_parts <- list()
city_year_parts <- list()
city_lookup_parts <- list()
encoding_parts <- list()
malformed_parts <- list()
schema_parts <- list()

for (file_index in seq_along(input_files)) {
  input_file <- input_files[file_index]
  file_name <- basename(input_file)
  checkpoint_path <- file.path(
    staging_dir, paste0(tools::file_path_sans_ext(file_name), "_audit.rds")
  )
  current_info <- file.info(input_file)
  if (file.exists(checkpoint_path)) {
    checkpoint <- readRDS(checkpoint_path)
    checkpoint_valid <- identical(checkpoint$version, checkpoint_version) &&
      identical(checkpoint$selected_columns, selected_columns) &&
      identical(checkpoint$source_sha256, source_sha256[[file_name]]) &&
      identical(checkpoint$target_panel_sha256, target_panel_sha256) &&
      identical(checkpoint$audit_script_sha256, audit_script_sha256) &&
      identical(
        checkpoint$transformation_spec_sha256,
        transformation_spec_sha256
      ) &&
      identical(as.numeric(checkpoint$bytes), as.numeric(current_info$size)) &&
      identical(as.numeric(checkpoint$modified), as.numeric(current_info$mtime))
    if (checkpoint_valid) {
      message("Loading validated checkpoint for ", file_name, " ...")
      file_summaries[[file_name]] <- checkpoint$file_summary
      missingness_parts[[file_name]] <- checkpoint$missingness
      category_parts[[file_name]] <- checkpoint$categories
      key_parts[[file_name]] <- checkpoint$keys
      city_year_parts[[file_name]] <- checkpoint$city_year
      city_lookup_parts[[file_name]] <- checkpoint$city_lookup
      encoding_parts[[file_name]] <- checkpoint$encoding
      malformed_parts[[file_name]] <- checkpoint$malformed
      schema_parts[[file_name]] <- checkpoint$schema
      next
    }
  }
  message("Reading selected columns from ", file_name, " ...")

  data <- as.data.table(read_dta(
    input_file,
    encoding = "latin1",
    col_select = tidyselect::all_of(selected_columns)
  ))
  stopifnot(all(selected_columns %in% names(data)))

  schema_parts[[file_name]] <- rbindlist(lapply(selected_columns, function(variable) {
    value <- data[[variable]]
    variable_label <- attr(value, "label")
    if (is.null(variable_label)) variable_label <- NA_character_
    data.table(
      file = file_name,
      variable = variable,
      class = class(value)[1],
      storage_type = typeof(value),
      variable_label = as.character(variable_label)
    )
  }))

  data[, source_row := .I]
  data[, v1 := as.character(v1)]
  data[, (repair_columns) := lapply(.SD, repair_stata_utf8),
    .SDcols = repair_columns
  ]

  data[, `:=`(
    contract_date_parsed = parse_contract_date(contract_date),
    appointed_date_parsed = parse_contract_date(appointed_deal_date),
    create_date = as.IDate(
      as.POSIXct(create_time, origin = "1970-01-01", tz = "UTC")
    ),
    city_code6 = as.integer(city_code),
    city_code4 = as.integer(floor(as.numeric(city_code) / 100)),
    landchina_code6 = suppressWarnings(as.integer(as.character(
      landchina_city_code
    ))),
    landchina_code4 = as.integer(floor(suppressWarnings(as.numeric(
      as.character(landchina_city_code)
    )) / 100)),
    province_code6 = as.integer(province_code)
  )]
  data[, `:=`(
    contract_year = as.integer(format(contract_date_parsed, "%Y")),
    contract_month = as.integer(format(contract_date_parsed, "%m")),
    appointed_year = as.integer(format(appointed_date_parsed, "%Y"))
  )]

  combined_purpose <- paste(data$purpose, data$purposeclassification)
  data[, `:=`(
    is_listing_method = grepl(classification_patterns$listing, supply),
    is_auction_method = grepl(classification_patterns$auction, supply),
    is_tender_method = grepl(classification_patterns$tender, supply),
    is_agreement_method = grepl(classification_patterns$agreement, supply),
    is_allocation_method = grepl(classification_patterns$allocation, supply),
    is_industrial_use = grepl(classification_patterns$industrial, combined_purpose),
    is_residential_use = grepl(
      classification_patterns$residential, combined_purpose
    ),
    is_commercial_use = grepl(
      classification_patterns$commercial, combined_purpose
    )
  )]
  data[, is_market_method :=
    is_listing_method | is_auction_method | is_tender_method]

  valid_contract_date <- !is.na(data$contract_date_parsed)
  valid_area <- is.finite(data$area) & data$area > 0
  valid_price <- is.finite(data$price) & data$price >= 0
  positive_price <- is.finite(data$price) & data$price > 0
  data[, `:=`(
    valid_area_flag = valid_area,
    valid_price_flag = valid_price,
    positive_price_flag = positive_price
  )]

  file_info <- file.info(input_file)
  numeric_v1 <- suppressWarnings(as.numeric(data$v1))
  malformed_parts[[file_name]] <- data[
    !is.na(v1) & !is.finite(numeric_v1) & grepl(",", v1, fixed = TRUE),
    .(
      file = file_name,
      source_row,
      raw_payload = v1,
      repaired_payload = repair_stata_utf8(v1),
      exclusion_reason = paste(
        "Full delimited record is embedded in v1; remaining Stata fields are",
        "empty or shifted. Quarantined pending source-schema reconstruction."
      )
    )
  ]
  file_summaries[[file_name]] <- data.table(
    file = file_name,
    source_sha256 = source_sha256[[file_name]],
    target_panel_sha256 = target_panel_sha256,
    audit_script_sha256 = audit_script_sha256,
    transformation_spec_sha256 = transformation_spec_sha256,
    bytes = file_info$size,
    modified = format(file_info$mtime, "%Y-%m-%dT%H:%M:%S%z"),
    rows = nrow(data),
    columns_read = length(selected_columns),
    v1_min = min(numeric_v1, na.rm = TRUE),
    v1_max = max(numeric_v1, na.rm = TRUE),
    v1_non_numeric = sum(!is.na(data$v1) & !is.finite(numeric_v1)),
    malformed_payload_rows = nrow(malformed_parts[[file_name]]),
    contract_date_observed = sum(valid_contract_date),
    contract_year_min = min(data$contract_year, na.rm = TRUE),
    contract_year_max = max(data$contract_year, na.rm = TRUE),
    placeholder_contract_1900 = sum(
      trimws(data$contract_date) %in% c("1900/1/1", "1900/01/01"),
      na.rm = TRUE
    ),
    create_date_min = min(data$create_date, na.rm = TRUE),
    create_date_max = max(data$create_date, na.rm = TRUE),
    distinct_city_codes = uniqueN(data$city_code4, na.rm = TRUE),
    distinct_district_codes = uniqueN(data$district_code, na.rm = TRUE)
  )
  file_summaries[[file_name]][, `:=`(
    city_landchina_both_observed = sum(
      is.finite(data$city_code4) & is.finite(data$landchina_code4)
    ),
    city_landchina_code_disagreements = sum(
      is.finite(data$city_code4) & is.finite(data$landchina_code4) &
        data$city_code4 != data$landchina_code4
    ),
    city_province_prefix_disagreements = sum(
      is.finite(data$city_code6) & is.finite(data$province_code6) &
        floor(data$city_code6 / 10000) != floor(data$province_code6 / 10000)
    )
  )]

  missingness_parts[[file_name]] <- rbindlist(lapply(selected_columns, function(variable) {
    value <- data[[variable]]
    missing <- is.na(value)
    if (is.character(value)) missing <- missing | trimws(value) == ""
    data.table(
      file = file_name,
      variable = variable,
      rows = length(value),
      missing = sum(missing),
      missing_share = mean(missing)
    )
  }))

  encoding_parts[[file_name]] <- rbindlist(lapply(
    intersect(c(
      "source", "purpose", "supply", "classification",
      "purposeclassification", "province_name", "city_name", "district_name"
    ), names(data)),
    function(variable) {
      value <- data[[variable]]
      data.table(
        file = file_name,
        variable = variable,
        observed = sum(!is.na(value) & nzchar(value)),
        replacement_character_rows = sum(grepl("\ufffd", value), na.rm = TRUE)
      )
    }
  ))

  file_categories <- list()
  for (variable in c(
    "supply", "purpose", "source", "classification", "purposeclassification"
  )) {
    file_categories[[variable]] <- data[
      !is.na(get(variable)) & nzchar(get(variable)),
      .N,
      by = .(value = get(variable))
    ][, `:=`(field = variable, file = file_name)]
  }
  category_parts[[file_name]] <- rbindlist(file_categories, fill = TRUE)

  key_parts[[file_name]] <- data[, .(
    file = file_name,
    v1,
    recorderguid,
    code,
    supervise_number
  )]

  city_lookup_parts[[file_name]] <- data[
    is.finite(city_code4),
    .N,
    by = .(
      city_code4, city_code6, city_name, province_code6,
      province_name, district_name
    )
  ]

  analysis_rows <- data[
    valid_contract_date & is.finite(city_code4) &
      contract_year >= 1990L & contract_year <= 2025L
  ]
  city_year_parts[[file_name]] <- analysis_rows[, .(
    contracts = .N,
    total_area = sum_positive(area),
    total_price = sum(fifelse(valid_price_flag, price, 0), na.rm = TRUE),
    positive_price_contracts = sum(positive_price_flag),
    positive_area_contracts = sum(valid_area_flag),
    positive_price_area = sum(fifelse(
      positive_price_flag & valid_area_flag, area, 0
    )),
    positive_price_total = sum(fifelse(
      positive_price_flag & valid_area_flag, price, 0
    )),
    listing_contracts = sum(is_listing_method, na.rm = TRUE),
    listing_area = sum(fifelse(is_listing_method & valid_area_flag, area, 0)),
    market_contracts = sum(is_market_method, na.rm = TRUE),
    market_area = sum(fifelse(is_market_method & valid_area_flag, area, 0)),
    agreement_contracts = sum(is_agreement_method, na.rm = TRUE),
    agreement_area = sum(fifelse(
      is_agreement_method & valid_area_flag, area, 0
    )),
    allocation_contracts = sum(is_allocation_method, na.rm = TRUE),
    allocation_area = sum(fifelse(
      is_allocation_method & valid_area_flag, area, 0
    )),
    industrial_contracts = sum(is_industrial_use, na.rm = TRUE),
    industrial_area = sum(fifelse(
      is_industrial_use & valid_area_flag, area, 0
    )),
    industrial_price_area = sum(fifelse(
      is_industrial_use & positive_price_flag & valid_area_flag, area, 0
    )),
    industrial_price_total = sum(fifelse(
      is_industrial_use & positive_price_flag & valid_area_flag, price, 0
    )),
    residential_contracts = sum(is_residential_use, na.rm = TRUE),
    residential_area = sum(fifelse(
      is_residential_use & valid_area_flag, area, 0
    )),
    commercial_contracts = sum(is_commercial_use, na.rm = TRUE),
    commercial_area = sum(fifelse(
      is_commercial_use & valid_area_flag, area, 0
    )),
    fourth_quarter_contracts = sum(contract_month %in% 10:12, na.rm = TRUE)
  ), by = .(city_code4, contract_year)]

  file_summaries[[file_name]][, `:=`(
    area_missing = sum(!is.finite(data$area)),
    area_nonpositive = sum(is.finite(data$area) & data$area <= 0),
    price_missing = sum(!is.finite(data$price)),
    price_zero = sum(data$price == 0, na.rm = TRUE),
    price_negative = sum(data$price < 0, na.rm = TRUE),
    latitude_outside_china = sum(
      is.finite(data$lat) & (data$lat < 15 | data$lat > 55)
    ),
    longitude_outside_china = sum(
      is.finite(data$lng) & (data$lng < 70 | data$lng > 140)
    )
  )]

  saveRDS(list(
    version = checkpoint_version,
    selected_columns = selected_columns,
    source_sha256 = source_sha256[[file_name]],
    target_panel_sha256 = target_panel_sha256,
    audit_script_sha256 = audit_script_sha256,
    transformation_spec_sha256 = transformation_spec_sha256,
    bytes = current_info$size,
    modified = current_info$mtime,
    file_summary = file_summaries[[file_name]],
    missingness = missingness_parts[[file_name]],
    categories = category_parts[[file_name]],
    keys = key_parts[[file_name]],
    city_year = city_year_parts[[file_name]],
    city_lookup = city_lookup_parts[[file_name]],
    encoding = encoding_parts[[file_name]],
    malformed = malformed_parts[[file_name]],
    schema = schema_parts[[file_name]]
  ), checkpoint_path, compress = FALSE)

  rm(data, analysis_rows, combined_purpose)
  invisible(gc())
}

file_summary <- rbindlist(file_summaries, fill = TRUE)
missingness <- rbindlist(missingness_parts, fill = TRUE)
encoding_audit <- rbindlist(encoding_parts, fill = TRUE)
malformed_rows <- rbindlist(malformed_parts, fill = TRUE)
schema <- rbindlist(schema_parts, fill = TRUE)
categories <- rbindlist(category_parts, fill = TRUE)
categories <- categories[, .(records = sum(N)), by = .(field, value)]
setorder(categories, field, -records)
categories[, rank := seq_len(.N), by = field]

keys <- rbindlist(key_parts, fill = TRUE)
key_fields <- c("v1", "recorderguid", "code", "supervise_number")
duplicate_summary <- rbindlist(lapply(key_fields, function(variable) {
  observed <- keys[!is.na(get(variable)) & nzchar(get(variable)), get(variable)]
  data.table(
    key_name = variable,
    observed_rows = length(observed),
    distinct_values = uniqueN(observed),
    duplicate_rows_beyond_first = length(observed) - uniqueN(observed),
    duplicated_value_count = uniqueN(observed[duplicated(observed)])
  )
}))
rm(keys, key_parts)
invisible(gc())

city_lookup <- rbindlist(city_lookup_parts, fill = TRUE)[
  , .(records = sum(N)),
  by = .(
    city_code4, city_code6, city_name, province_code6,
    province_name, district_name
  )
]

city_code_name_audit <- city_lookup[, .(
  records = sum(records),
  distinct_city_names = uniqueN(city_name[!is.na(city_name) & nzchar(city_name)]),
  distinct_province_names = uniqueN(
    province_name[!is.na(province_name) & nzchar(province_name)]
  ),
  city_names = paste(sort(unique(
    city_name[!is.na(city_name) & nzchar(city_name)]
  )), collapse = " | "),
  province_names = paste(sort(unique(
    province_name[!is.na(province_name) & nzchar(province_name)]
  )), collapse = " | ")
), by = city_code4]
city_code_name_ambiguities <- city_code_name_audit[
  distinct_city_names > 1 | distinct_province_names > 1
][order(-records)]

sum_columns <- setdiff(names(city_year_parts[[1]]), c("city_code4", "contract_year"))
city_year <- rbindlist(city_year_parts, fill = TRUE)[
  , lapply(.SD, sum, na.rm = TRUE),
  by = .(city_code4, contract_year),
  .SDcols = sum_columns
]
setnames(city_year, "contract_year", "year")
city_year[, `:=`(
  unit_price_positive = fifelse(
    positive_price_area > 0,
    positive_price_total / positive_price_area,
    NA_real_
  ),
  industrial_unit_price = fifelse(
    industrial_price_area > 0,
    industrial_price_total / industrial_price_area,
    NA_real_
  ),
  listing_area_share = fifelse(total_area > 0, listing_area / total_area, NA_real_),
  market_area_share = fifelse(total_area > 0, market_area / total_area, NA_real_),
  agreement_area_share = fifelse(
    total_area > 0, agreement_area / total_area, NA_real_
  ),
  allocation_area_share = fifelse(
    total_area > 0, allocation_area / total_area, NA_real_
  ),
  industrial_area_share = fifelse(
    total_area > 0, industrial_area / total_area, NA_real_
  ),
  fourth_quarter_contract_share = fourth_quarter_contracts / contracts
)]

# 2. Exact-code merge to the validated target geography ----
target_panel <- as.data.table(readRDS(target_panel_path))
target_city <- unique(target_panel[complete_targets == TRUE, .(
  city_code_2005,
  city_name_target,
  province,
  so2_target,
  cod_target,
  so2_dose,
  cod_dose,
  boundary_flag
)])
stopifnot(!anyDuplicated(target_city$city_code_2005))

city_year <- merge(
  city_year,
  target_city,
  by.x = "city_code4", by.y = "city_code_2005",
  all.x = TRUE, sort = FALSE
)
city_year[, target_match := is.finite(so2_dose) & is.finite(cod_dose)]

study_city_year <- city_year[year %in% 2001:2010]
target_study_panel <- study_city_year[target_match == TRUE]

target_grid <- CJ(
  city_code4 = target_city$city_code_2005,
  year = 2001:2010,
  unique = TRUE
)
observed_target <- unique(target_study_panel[, .(city_code4, year, contracts)])
target_grid <- merge(
  target_grid, observed_target,
  by = c("city_code4", "year"), all.x = TRUE, sort = FALSE
)
target_grid[, observed := !is.na(contracts) & contracts > 0]
target_coverage <- target_grid[, .(
  target_cities = .N,
  cities_with_contracts = sum(observed),
  coverage_share = mean(observed),
  contracts = sum(contracts, na.rm = TRUE)
), by = year]

merge_summary <- data.table(
  statistic = c(
    "all records with valid contract year",
    "records in 2001-2010",
    "records in 2001-2010 matched to target cities",
    "record-weighted target match share, 2001-2010",
    "land city codes observed in 2001-2010",
    "land city codes matched to target cities, 2001-2010",
    "validated target cities",
    "validated target cities ever observed, 2001-2010"
  ),
  value = c(
    sum(city_year$contracts),
    sum(study_city_year$contracts),
    sum(target_study_panel$contracts),
    sum(target_study_panel$contracts) / sum(study_city_year$contracts),
    uniqueN(study_city_year$city_code4),
    uniqueN(target_study_panel$city_code4),
    nrow(target_city),
    uniqueN(target_study_panel$city_code4)
  )
)

unmatched_codes <- study_city_year[target_match == FALSE, .(
  contracts = sum(contracts),
  total_area = sum(total_area)
), by = city_code4][order(-contracts)]
unmatched_codes <- merge(
  unmatched_codes,
  city_lookup[, .(
    records = sum(records),
    city_name = city_name[which.max(records)],
    province_name = province_name[which.max(records)]
  ), by = city_code4],
  by = "city_code4", all.x = TRUE
)
setorder(unmatched_codes, -contracts)

# 3. Annual descriptive summaries ----
annual_summary <- city_year[, .(
  contracts = sum(contracts),
  total_area = sum(total_area),
  total_price = sum(total_price),
  listing_area = sum(listing_area),
  market_area = sum(market_area),
  agreement_area = sum(agreement_area),
  allocation_area = sum(allocation_area),
  industrial_area = sum(industrial_area),
  residential_area = sum(residential_area),
  commercial_area = sum(commercial_area)
), by = year]
annual_summary[, `:=`(
  listing_area_share = listing_area / total_area,
  market_area_share = market_area / total_area,
  agreement_area_share = agreement_area / total_area,
  allocation_area_share = allocation_area / total_area,
  industrial_area_share = industrial_area / total_area,
  residential_area_share = residential_area / total_area,
  commercial_area_share = commercial_area / total_area
)]
setorder(annual_summary, year)

decision <- data.table(
  gate = c(
    "partition_schema",
    "character_encoding",
    "transaction_date",
    "target_geography",
    "malformed_rows",
    "listing_interpretation",
    "unit_validation",
    "causal_estimation_authorized"
  ),
  status = c(
    "CONDITIONAL",
    if (sum(encoding_audit$replacement_character_rows) == 0) "CONDITIONAL" else "FAIL",
    if (sum(file_summary$contract_date_observed) > 0) "PASS" else "FAIL",
    "OPEN",
    if (nrow(malformed_rows) == 0) "PASS" else "OPEN",
    "FAIL",
    "OPEN",
    "NO"
  ),
  evidence = c(
    paste(
      "Selected variable names agree, but storage types differ across partitions",
      "(including v1); coercions require explicit review."
    ),
    paste0(
      sum(encoding_audit$replacement_character_rows),
      paste(
        " repaired strings retain the Unicode replacement character; broader",
        "round-trip and vocabulary validation remains open."
      )
    ),
    paste0(
      sum(file_summary$contract_date_observed),
      " rows have a parseable non-placeholder contract date."
    ),
    paste0(
      uniqueN(target_study_panel$city_code4), " of ", nrow(target_city),
      paste(
        " validated target cities have an exact four-digit match, but historical",
        "code/name reconciliation and an authorized crosswalk remain open."
      )
    ),
    paste0(
      nrow(malformed_rows),
      paste(
        " malformed delimited payload rows are quarantined and excluded pending",
        "source-schema reconstruction."
      )
    ),
    paste(
      "Records contain completed supply/transfer contracts and supply methods;",
      "they do not observe all listings, failed listings, or reserve prices."
    ),
    "The Stata files contain no variable labels documenting area and price units.",
    paste(
      "Only provisional descriptive aggregation is authorized; causal target estimates require",
      "coverage, unit, geography, and pretrend review."
    )
  )
)

# 4. Export tables ----
export_table("input_manifest", file_summary)
export_table("schema", schema)
export_table("malformed_rows", malformed_rows)
export_table("city_code_name_ambiguities", city_code_name_ambiguities)
export_table("missingness", missingness)
export_table("encoding_audit", encoding_audit)
export_table("duplicate_keys", duplicate_summary)
export_table("category_counts", categories)
export_table("top_supply_categories", categories[field == "supply" & rank <= 30])
export_table("top_purpose_categories", categories[field == "purpose" & rank <= 50])
export_table("annual_summary", annual_summary)
export_table("target_merge_summary", merge_summary)
export_table("target_city_year_coverage", target_coverage)
export_table("top_unmatched_city_codes", head(unmatched_codes, 50))
export_table("audit_decision", decision)

# 5. Diagnostic figures ----
activity_plot_source <- copy(annual_summary[year >= 2000 & year <= 2020])
activity_plot_source[, contracts := as.numeric(contracts)]
activity_plot_data <- melt(
  activity_plot_source,
  id.vars = "year",
  measure.vars = c("contracts", "total_area", "total_price"),
  variable.name = "measure",
  value.name = "value"
)
activity_labels <- c(
  contracts = "Completed contracts (count)",
  total_area = "Recorded contract area (source units)",
  total_price = "Recorded contract price (source units)"
)
activity_plot_data[, measure_label := activity_labels[measure]]
activity_plot <- ggplot(activity_plot_data, aes(year, value)) +
  geom_line(color = "#1a4f8a", linewidth = 0.75) +
  geom_point(color = "#1a4f8a", size = 1.4) +
  facet_wrap(~measure_label, scales = "free_y", ncol = 1) +
  scale_x_continuous(breaks = seq(2000, 2020, 2)) +
  theme_project() +
  labs(
    title = "National land-contract coverage by contract year",
    subtitle = "Completed contract records, not the universe of listing announcements",
    x = NULL,
    y = NULL,
    caption = "Source: land1.dta-land3.dta; source units require documentation."
  )

supply_plot_data <- melt(
  annual_summary[year >= 2000 & year <= 2020],
  id.vars = "year",
  measure.vars = c(
    "listing_area_share", "market_area_share",
    "agreement_area_share", "allocation_area_share"
  ),
  variable.name = "method",
  value.name = "area_share"
)
method_labels <- c(
  listing_area_share = "Listing method",
  market_area_share = "Tender/auction/listing",
  agreement_area_share = "Negotiated transfer",
  allocation_area_share = "Administrative allocation"
)
supply_plot_data[, method_label := method_labels[method]]
supply_plot <- ggplot(supply_plot_data, aes(year, area_share, color = method_label)) +
  geom_line(linewidth = 0.75) +
  scale_y_continuous(labels = scales::label_percent(accuracy = 1)) +
  scale_x_continuous(breaks = seq(2000, 2020, 2)) +
  scale_color_manual(values = c(
    "Listing method" = "#1a4f8a",
    "Tender/auction/listing" = "#2b8c6b",
    "Negotiated transfer" = "#c0392b",
    "Administrative allocation" = "#7f8c8d"
  )) +
  theme_project() +
  labs(
    title = "Recorded land-supply methods over time",
    subtitle = "Share of recorded contract area",
    x = NULL,
    y = "Area share",
    caption = "Market methods combine tender, auction, and listing transfers."
  )

coverage_plot <- ggplot(target_coverage, aes(year, coverage_share)) +
  geom_hline(yintercept = 1, color = "#7f8c8d", linewidth = 0.35) +
  geom_line(color = "#1a4f8a", linewidth = 0.8) +
  geom_point(color = "#1a4f8a", size = 2) +
  scale_y_continuous(limits = c(0, 1), labels = scales::label_percent()) +
  scale_x_continuous(breaks = 2001:2010) +
  theme_project() +
  labs(
    title = "Validated target-city coverage in land contracts",
    subtitle = "Share of 11th FYP target cities with at least one contract record",
    x = NULL,
    y = "Target-city coverage",
    caption = "Exact match on validated four-digit 2005 prefecture codes."
  )

figures <- list(
  annual_activity = activity_plot,
  supply_method_shares = supply_plot,
  target_city_coverage = coverage_plot
)
for (figure_name in names(figures)) {
  figure <- figures[[figure_name]]
  for (extension in c("png", "pdf")) {
    ggsave(
      file.path(figure_dir, paste0(figure_name, ".", extension)),
      figure, width = 10, height = if (figure_name == "annual_activity") 10 else 6.5,
      dpi = 180, bg = "transparent"
    )
  }
  saveRDS(figure, file.path(figure_dir, paste0(figure_name, ".rds")))
}

# 6. Serialization ----
saveRDS(city_year, file.path(output_dir, "city_year_land_contracts.rds"))
saveRDS(target_study_panel, file.path(output_dir, "target_city_year_2001_2010.rds"))
saveRDS(list(
  input_files = input_files,
  file_summary = file_summary,
  missingness = missingness,
  encoding_audit = encoding_audit,
  duplicate_summary = duplicate_summary,
  categories = categories,
  target_coverage = target_coverage,
  merge_summary = merge_summary,
  malformed_rows = malformed_rows,
  city_code_name_ambiguities = city_code_name_ambiguities,
  decision = decision
), file.path(output_dir, "land_audit_bundle.rds"))
writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

message(
  "Land-contract audit complete: ", sum(file_summary$rows),
  " records; ", uniqueN(target_study_panel$city_code4),
  " validated target cities observed in 2001-2010."
)
