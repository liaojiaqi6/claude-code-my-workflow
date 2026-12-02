# Bounded, read-only ASIF deflator dependency probe (2026-10-24).
# Run from repository root with Rscript --vanilla scripts/R/industry_deflator_probe.R.
# Reads raw/annual DTA headers only, the small deflator table, and one selected-
# column pass over cleaned ASIF. Writes aggregate diagnostics only below the
# explicitly authorized output/industry_harmonization/deflators directory.
# Does not source the pipeline, estimate models, recode firms, or save microdata.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
})
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
out_dir <- "output/industry_harmonization/deflators"
stopifnot(file.exists("scripts/Stata/clean_ASIF.do"))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

export_aggregate <- function(name, value) {
  stopifnot(!any(c("firm_id", "gqid", "firm_name", "source_row", "product1") %in%
    names(value)))
  fwrite(value, file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
}

# Read only 4096 bytes for XML-format DTA row counts and file-save metadata.
dta_header <- function(path) {
  if (!file.exists(path)) return(list(release = NA_character_, rows = NA_real_,
    timestamp = NA_character_))
  con <- file(path, "rb")
  on.exit(close(con))
  bytes <- readBin(con, "raw", n = 4096L)
  start_after <- function(tag) {
    target <- charToRaw(tag)
    hits <- which(bytes == target[1L])
    hits <- hits[hits + length(target) - 1L <= length(bytes)]
    hits <- hits[vapply(hits, function(i)
      identical(bytes[seq.int(i, length.out = length(target))], target), logical(1))]
    if (length(hits) == 0L) NA_integer_ else hits[1L] + length(target)
  }
  xml_text <- function(tag, size) {
    i <- start_after(tag)
    if (is.na(i)) NA_character_ else rawToChar(bytes[seq.int(i, length.out = size)])
  }
  release <- xml_text("<release>", 3L)
  if (!release %in% c("117", "118", "119"))
    return(list(release = release, rows = NA_real_, timestamp = NA_character_))
  n_start <- start_after("<N>")
  n_bytes <- if (release == "117") 4L else 8L
  n_raw <- as.numeric(bytes[seq.int(n_start, length.out = n_bytes)])
  if (xml_text("<byteorder>", 3L) == "MSF") n_raw <- rev(n_raw)
  rows <- sum(n_raw * 256^(0:(n_bytes - 1L)))
  t_start <- start_after("<timestamp>")
  t_length <- as.integer(bytes[t_start])
  stamp <- if (t_length == 0L) "" else
    rawToChar(bytes[seq.int(t_start + 1L, length.out = t_length)])
  list(release = release, rows = rows, timestamp = stamp)
}

core <- c("Data/ASIFtfp9809_raw.dta", "Data/ASIF9809_raw.dta",
  "Data/ASIF0109.dta", "Data/deflator_long.dta", "Data/tfp-to-jiaqi.dta",
  "Data/i&k_9809.dta", "Data/gdzcyzzzl.dta", "Data/unmatch.hand.9809.xlsx")
annual <- c(sprintf("Data/m%d.dta", 1998:2009),
  sprintf("Data/gq%d.dta", 1998:2009))
tracked <- c(core, annual, "scripts/Stata/clean_ASIF.do",
  "scripts/Stata/cic4change94-02.do", "logs/s25Mar2026_cleanASIF.log")
before <- file.info(tracked)[, c("size", "mtime")]
inventory <- rbindlist(lapply(c(core, annual), function(path) {
  info <- file.info(path)
  h <- if (grepl("[.]dta$", path)) dta_header(path) else
    list(release = NA_character_, rows = NA_real_, timestamp = NA_character_)
  data.table(path, exists = file.exists(path), bytes = info$size,
    modified_utc = format(info$mtime, tz = "UTC", usetz = TRUE),
    dta_release = h$release, header_rows = h$rows, dta_saved_at = h$timestamp)
}))
export_aggregate("input_inventory", inventory)

metadata_paths <- c(core[1:4], "Data/m2001.dta", "Data/m2002.dta",
  "Data/m2003.dta", "Data/m2009.dta", "Data/gq2001.dta", "Data/i&k_9809.dta")
metadata <- setNames(lapply(metadata_paths, read_dta, n_max = 0), metadata_paths)
field_inventory <- rbindlist(lapply(names(metadata), function(path) {
  d <- metadata[[path]]
  data.table(path, field = names(d), r_type = vapply(d, typeof, character(1)),
    label = vapply(d, function(x) {
      value <- attr(x, "label")
      if (is.null(value)) "" else value
    }, character(1)), stata_format = vapply(d, function(x) {
      value <- attr(x, "format.stata")
      if (is.null(value)) "" else value
    }, character(1)))
}))
export_aggregate("field_inventory", field_inventory)
cleaner <- readLines("scripts/Stata/clean_ASIF.do", encoding = "UTF-8")
keep_line <- grep("^keep 统计时间 ", cleaner, value = TRUE)
stopifnot(length(keep_line) == 1L)
keep_fields <- strsplit(sub("^keep ", "", keep_line), "\\s+")[[1L]]
generated <- c("prov", "employment", "va_gen", "wage", "union")
required <- unique(c(setdiff(keep_fields, generated), "全部从业人员年平均人数人",
  "年末从业人员合计人", "从业人数合计", "工会成立情况"))
availability <- rbindlist(lapply(names(metadata)[1:2], function(path)
  data.table(path, field = required, available = required %in% names(metadata[[path]]))))
export_aggregate("cleaner_raw_field_availability", availability)

deflator <- as.data.table(read_dta("Data/deflator_long.dta"))
stopifnot(!anyDuplicated(deflator[, .(ind2, year)]))
export_aggregate("deflator_values", deflator)
export_aggregate("deflator_year_coverage", deflator[, .(rows = .N,
  codes = paste(sort(ind2), collapse = ";"),
  missing_ph = sum(is.na(ph)), missing_pj = sum(is.na(pj)),
  missing_ipj = sum(is.na(ipj)), nonpositive_pj = sum(pj <= 0, na.rm = TRUE),
  nonpositive_ipj = sum(ipj <= 0, na.rm = TRUE),
  pj_min = min(pj), pj_max = max(pj), ipj_min = min(ipj), ipj_max = max(ipj)),
  by = year][order(year)])
chain <- copy(deflator)
setorder(chain, ind2, year)
chain[, lag_pj := shift(pj), by = ind2]
chain[, chain_error := pj - lag_pj * ph / 100]
export_aggregate("deflator_chain_checks", chain[!is.na(lag_pj),
  .(comparisons = .N, max_absolute_error = max(abs(chain_error)),
    max_relative_error = max(abs(chain_error) / pmax(1, abs(pj))),
    outside_1e_6_relative = sum(abs(chain_error) / pmax(1, abs(pj)) > 1e-6)),
  by = year])

# Exactly one full cleaned-ASIF pass, selecting only fields needed for algebra
# and aggregate histories. Raw firm observations are never loaded.
fields <- c("firm_id", "year", "ind2", "ph", "pj", "ipj", "employment",
  "va_gen", "op_profit", "fixed_assets", "gross_output", "sales_revenue",
  "rva", "rprofit", "rfixed", "routput", "rsales", "t")
stopifnot(all(fields %in% names(metadata[["Data/ASIF0109.dta"]])))
message("Reading selected cleaned-ASIF columns; raw inputs remain header-only.")
panel <- as.data.table(read_dta("Data/ASIF0109.dta", col_select = all_of(fields)))
stopifnot(!anyDuplicated(panel[, .(firm_id, year)]))
export_aggregate("cleaned_year_counts", panel[, .(rows = .N,
  firms = uniqueN(firm_id), industries = uniqueN(ind2)), by = year][order(year)])
export_aggregate("cleaned_summary", data.table(rows = nrow(panel),
  firms = uniqueN(panel$firm_id), selected_columns = ncol(panel),
  first_year = min(panel$year), last_year = max(panel$year)))
index <- match(paste(panel$ind2, panel$year), paste(deflator$ind2, deflator$year))
stopifnot(!anyNA(index))
deflator_checks <- rbindlist(lapply(c("ph", "pj", "ipj"), function(field) {
  actual <- panel[[field]]
  expected <- deflator[[field]][index]
  data.table(field, rows = length(actual), missing = sum(is.na(actual)),
    exact_mismatches = sum(actual != expected, na.rm = TRUE),
    max_absolute_difference = max(abs(actual - expected), na.rm = TRUE))
}))
export_aggregate("cleaned_deflator_checks", deflator_checks)
formula <- data.table(real = c("rva", "rprofit", "rfixed", "routput", "rsales"),
  nominal = c("va_gen", "op_profit", "fixed_assets", "gross_output", "sales_revenue"),
  price = c("pj", "pj", "ipj", "pj", "pj"))
formula_checks <- rbindlist(lapply(seq_len(nrow(formula)), function(i) {
  spec <- formula[i]
  actual <- panel[[spec$real]]
  expected <- panel[[spec$nominal]] / panel[[spec$price]] * 100
  valid <- is.finite(actual) & is.finite(expected)
  error <- actual[valid] - expected[valid]
  # Stata gen uses float by default; report errors, do not call float rounding
  # exact real-number equality or a defect.
  rounded <- readBin(writeBin(expected[valid], raw(), size = 4L),
    "double", n = sum(valid), size = 4L)
  data.table(spec, rows = nrow(panel), finite_pairs = sum(valid),
    missing_actual = sum(is.na(actual)), missing_expected = sum(is.na(expected)),
    missingness_mismatches = sum(is.na(actual) != is.na(expected)),
    exact_double_mismatches = sum(error != 0),
    exact_float32_mismatches = sum(actual[valid] != rounded),
    max_absolute_error = max(abs(error)),
    max_scaled_error = max(abs(error) / pmax(1, abs(expected[valid]))),
    outside_float32_relative = sum(abs(error) / pmax(1, abs(expected[valid])) > 6e-8))
}))
export_aggregate("cleaned_formula_checks", formula_checks)
nominal_fields <- c("employment", "va_gen", "op_profit", "fixed_assets",
  "gross_output", "sales_revenue")
export_aggregate("saved_nominal_support", rbindlist(lapply(nominal_fields, function(field) {
  x <- panel[[field]]
  data.table(field, finite = sum(is.finite(x)), missing = sum(is.na(x)),
    zero = sum(x == 0, na.rm = TRUE), negative = sum(x < 0, na.rm = TRUE),
    minimum = min(x, na.rm = TRUE), maximum = max(x, na.rm = TRUE),
    at_minimum = sum(x == min(x, na.rm = TRUE), na.rm = TRUE),
    at_maximum = sum(x == max(x, na.rm = TRUE), na.rm = TRUE))
})))
histories <- panel[, .(n = .N, span = max(year) - min(year) + 1,
  first = min(year), last = max(year), stored_t_ok = all(t == .N)), by = firm_id]
export_aggregate("cleaned_history_checks", histories[, .(firms = .N,
  fewer_than_four_rows = sum(n < 4), nonconsecutive = sum(n != span),
  first_after_2004 = sum(first > 2004), last_before_2007 = sum(last < 2007),
  wrong_stored_t = sum(!stored_t_ok))])

# Illustrative lookup ratios only: these are NOT adopted recodes or counts of
# misclassified firms. They quantify the dependency if independently adjudicated.
examples <- CJ(year = 2001:2002, change = c("26_to_20", "33_to_25", "40_to_39", "43_to_42"))
examples[, `:=`(old_ind2 = sub("_to_.*", "", change),
  new_ind2 = sub(".*_to_", "", change))]
old_index <- match(paste(examples$old_ind2, examples$year), paste(deflator$ind2, deflator$year))
new_index <- match(paste(examples$new_ind2, examples$year), paste(deflator$ind2, deflator$year))
examples[, `:=`(old_pj = deflator$pj[old_index], new_pj = deflator$pj[new_index],
  old_ipj = deflator$ipj[old_index], new_ipj = deflator$ipj[new_index])]
examples[, `:=`(output_multiplier = old_pj / new_pj,
  fixed_asset_multiplier = old_ipj / new_ipj, delta_log_output = log(old_pj / new_pj))]
export_aggregate("illustrative_repricing_factors", examples)

after <- file.info(tracked)[, c("size", "mtime")]
unchanged <- (is.na(before$size) & is.na(after$size)) |
  (!is.na(before$size) & !is.na(after$size) & before$size == after$size &
    as.numeric(before$mtime) == as.numeric(after$mtime))
export_aggregate("read_boundary_checks", data.table(path = tracked,
  bytes_before = before$size, bytes_after = after$size,
  size_and_mtime_unchanged = unchanged))
stopifnot(all(unchanged))
# Hash only small inputs/source text; no repeated whole-ancestor I/O.
small <- c("Data/deflator_long.dta", "scripts/Stata/clean_ASIF.do",
  "scripts/Stata/cic4change94-02.do", "scripts/R/industry_deflator_probe.R",
  "logs/s25Mar2026_cleanASIF.log")
export_aggregate("small_input_md5", data.table(path = small,
  md5 = unname(tools::md5sum(small))))
export_aggregate("runtime", data.table(r = R.version.string,
  haven = as.character(packageVersion("haven")),
  data_table = as.character(packageVersion("data.table")),
  raw_observation_reads = 0L, full_cleaned_passes = 1L,
  run_utc = format(Sys.time(), tz = "UTC", usetz = TRUE)))
message("Completed aggregate-only deflator probe: ", out_dir)
