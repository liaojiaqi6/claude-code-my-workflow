# Liao and Zhang (2024) employment sample, independently rebuilt on final GY.
# Project research workflow / Codex, November 2026.
# Run from the repository root. Publishes a new directory only after verification.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(jsonlite)
})
setDTthreads(4L)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")

stream_sha256 <- function(path) {
  input <- file(path, open = "rb")
  on.exit(close(input), add = TRUE)
  as.vector(as.character(openssl::sha256(input)), mode = "character")
}

build_sample <- function() {
  base_dir <- "output/liao_zhang_2024_employment_run"
  destination <- file.path(base_dir, "sample")
  stopifnot(!dir.exists(destination))
  dir.create(base_dir, recursive = TRUE, showWarnings = FALSE)
  work <- tempfile(".sample-", tmpdir = base_dir)
  stopifnot(dir.create(work))
  input <- "Data/ASIF_final.dta"
  release <- read_json("output/asif_card_gy_final_20261118/published.json", simplifyVector = TRUE)
  pin <- release$outputs$ASIF_final
  stamp <- file.info(input)[, c("size", "mtime"), drop = FALSE]
  stopifnot(isTRUE(release$passed), isTRUE(release$no_KL_inputs), stamp$size == pin$bytes)
  message("Verifying released ASIF file")
  stopifnot(identical(stream_sha256(input), pin$sha256))

  fields <- c(source_row = "source_record_id", firm_id = "firm_id_final", year = "year",
    preferred = "analysis_preferred", raw_year = "统计时间", sector = "行业门类代码",
    region_6 = "省地县码", region_12 = "行政区划代码", cic2_code = "行业大类代码",
    cic3_code = "行业中类代码", cic4_code = "行业小类代码", cic2_name = "行业大类名称",
    emp_avg = "全部从业人员年平均人数人", emp_end = "年末从业人员合计人",
    emp_other = "从业人数合计", gross_output = "工业总产值_当年价格千元", established = "开业成立时间年")
  message("Reading survey fields and preferred identities")
  panel <- as.data.table(zap_labels(read_dta(input, col_select = tidyselect::all_of(unname(fields)))))
  setnames(panel, unname(fields), names(fields))
  stopifnot(nrow(panel) == release$source_rows, uniqueN(panel$firm_id) == release$final_firms,
    identical(as.integer(panel$source_row), seq_len(nrow(panel))),
    identical(as.integer(panel$year), as.integer(panel$raw_year)),
    sum(panel$preferred) == 3977312L, all(panel$preferred %in% 0:1))
  panel <- panel[preferred == 1L & year %between% c(2001L, 2009L)]
  panel[, c("preferred", "raw_year") := NULL]
  panel[, `:=`(firm_id = as.integer(firm_id), year = as.integer(year), source_row = as.integer(source_row))]
  stopifnot(!anyNA(panel$firm_id), !anyDuplicated(panel[, .(firm_id, year)]))

  flow <- list()
  annual_flow <- list()
  record_stage <- function(label) {
    stage_id <- length(flow) + 1L
    flow[[stage_id]] <<- panel[, .(stage_id = stage_id, stage = label, rows = .N,
      firms = uniqueN(firm_id))]
    annual_flow[[stage_id]] <<- panel[, .(stage_id = stage_id, stage = label, rows = .N), by = year]
  }
  record_stage("Preferred final-GY rows, 2001–2009")
  panel <- panel[sector == "C"]
  record_stage("Manufacturing survey rows")
  region_6 <- normalize_region_code(panel$region_6)
  region_6[!grepl("^[0-9]{6}$", region_6)] <- NA_character_
  region_12 <- trimws(as.character(panel$region_12))
  region_12[!grepl("^[0-9]{6}([0-9]{6})?$", region_12)] <- NA_character_
  province_id <- as.integer(substr(fcoalesce(region_12, region_6), 1L, 2L))
  set(panel, j = "province", value = province_id)
  provinces <- c(11:15, 21:23, 31:37, 41:46, 50:53, 61:64)
  fwrite(panel[, .(rows = .N), by = .(year, province)], file.path(work, "province_coverage.csv"))
  panel <- panel[province %in% provinces]
  stopifnot(setequal(unique(panel$year), 2001:2009))
  panel[, c("sector", "region_6", "region_12") := NULL]
  record_stage("Published 29 provinces")

  message("Harmonizing manufacturing division to the 2002 classification")
  assignments <- harmonize_industry_rows(panel[, .(source_row, firm_id, year, cic2_code, cic3_code,
    cic4_code, cic2_name)], "ASIF", load_industry_reference_gate2())
  stopifnot(identical(assignments$source_row, panel$source_row))
  fwrite(assignments[, .(rows = .N), by = .(year, industry_source_vintage, industry_mapping_status,
    industry_source_label_conflict, assigned = !is.na(cic2_2002))],
    file.path(work, "industry_mapping.csv"))
  panel[, industry := assignments$cic2_2002]
  rm(assignments)
  panel[, c("cic2_code", "cic3_code", "cic4_code", "cic2_name") := NULL]
  divisions <- c(13:37, 39:43)
  panel <- panel[industry %in% divisions]
  record_stage("Assigned to one of 30 manufacturing divisions")

  for (field in c("emp_avg", "emp_end", "emp_other", "gross_output", "established")) {
    set(panel, j = field, value = parse_numeric_text(panel[[field]]))
  }
  # Average employment first, then the published final-GY workflow's fallback fields.
  panel[, employment_raw := fcoalesce(emp_avg, emp_end, emp_other)]
  employment_fields <- panel[, .(rows = .N, average_available = sum(is.finite(emp_avg)),
    fallback_year_end = sum(!is.finite(emp_avg) & is.finite(emp_end)),
    fallback_other = sum(!is.finite(emp_avg) & !is.finite(emp_end) & is.finite(emp_other)),
    missing = sum(!is.finite(employment_raw)), zero = sum(employment_raw == 0, na.rm = TRUE),
    negative = sum(employment_raw < 0, na.rm = TRUE)), by = year]
  fwrite(employment_fields[order(year)], file.path(work, "employment_fields.csv"))
  panel[, c("emp_avg", "emp_end", "emp_other") := NULL]

  message("Counting entry, last presence, continuous histories and valid 2005 controls")
  history <- panel[, .(first = min(year), last = max(year), n_year = .N), by = firm_id]
  history <- history[first <= 2004L]
  panel <- panel[firm_id %in% history$firm_id]
  record_stage("First observed year by 2004")
  history <- history[last >= 2007L]
  panel <- panel[firm_id %in% history$firm_id]
  record_stage("Last observed year in 2007 or later")
  history <- history[n_year >= 4L]
  panel <- panel[firm_id %in% history$firm_id]
  record_stage("At least four observed years")
  history <- history[n_year == last - first + 1L]
  panel <- panel[firm_id %in% history$firm_id]
  record_stage("Continuous survey presence between qualifying endpoints")

  employment_eligibility <- panel[, .(rows = .N, missing = sum(!is.finite(employment_raw)),
    zero = sum(employment_raw == 0, na.rm = TRUE),
    negative = sum(employment_raw < 0, na.rm = TRUE)), by = year]
  fwrite(employment_eligibility[order(year)], file.path(work, "employment_eligibility.csv"))
  panel <- panel[is.finite(employment_raw) & employment_raw >= 0]
  record_stage("Observed nonnegative employment")
  # Match Stata's default unweighted percentile definition (type 2).
  # Keep genuine zero values in the percentile distribution, then remove them for logs.
  bounds <- unname(quantile(panel$employment_raw, c(.01, .99), type = 2))
  panel[, employment := pmin(pmax(employment_raw, bounds[1L]), bounds[2L])]
  panel <- panel[employment_raw > 0]
  record_stage("Positive original employment for logarithms")
  panel[, log_employment := log(employment)]
  stopifnot(all(is.finite(panel$log_employment)))

  controls <- panel[year == 2005L, .(firm_id, employment_2005 = employment,
    output_2005 = gross_output, established)]
  # An age of zero is valid for a firm established in 2005. Only a valid year as
  # recorded in the 2005 survey can produce this predetermined control.
  controls[, age_2005 := fifelse(is.finite(established) & established == floor(established) &
    established >= 1000 & established <= 2005, 2005 - established, NA_real_)]
  control_audit <- controls[, .(firms_present_2005 = .N, output_missing = sum(!is.finite(output_2005)),
    output_negative = sum(output_2005 < 0, na.rm = TRUE),
    age_missing_or_invalid = sum(is.na(age_2005)), usable = sum(is.finite(output_2005) & is.finite(age_2005)))]
  fwrite(control_audit, file.path(work, "control_coverage.csv"))
  controls <- controls[is.finite(output_2005) & is.finite(age_2005)]
  stopifnot(!anyDuplicated(controls$firm_id), all(is.finite(controls$employment_2005)))
  breaks <- list()
  variables <- c(emp_decile = "employment_2005", output_decile = "output_2005", age_decile = "age_2005")
  for (name in names(variables)) {
    values <- controls[[variables[[name]]]]
    thresholds <- as.double(quantile(values, seq(.1, .9, by = .1), type = 2))
    # xtile convention: tied observations at a threshold belong to its lower bin.
    set(controls, j = name, value = findInterval(values, thresholds, left.open = TRUE) + 1L)
    breaks[[name]] <- data.table(variable = variables[[name]], percentile = 10L * 1:9,
      threshold = thresholds, tied_at_threshold = vapply(thresholds, function(z) sum(values == z), integer(1)))
  }
  fwrite(rbindlist(breaks), file.path(work, "decile_cutoffs.csv"))
  panel <- merge(panel[, .(firm_id, year, source_row, province, industry, employment_raw, employment,
    log_employment)], controls[, .(firm_id, emp_decile, output_decile, age_decile)], by = "firm_id",
    all = FALSE, sort = FALSE)
  setorder(panel, firm_id, year)
  record_stage("Complete 2005 employment, output and age controls")
  stopifnot(!anyNA(panel), !anyDuplicated(panel[, .(firm_id, year)]), !anyDuplicated(panel$source_row),
    setequal(panel$province, provinces), setequal(panel$industry, divisions),
    setequal(panel$year, 2001:2009),
    all(panel$emp_decile %in% 1:10), all(panel$output_decile %in% 1:10), all(panel$age_decile %in% 1:10))
  flow <- rbindlist(flow)
  annual_flow <- rbindlist(annual_flow)
  setorder(annual_flow, stage_id, year)
  stopifnot(all(annual_flow[, sum(rows), by = stage_id][order(stage_id), V1] == flow$rows),
    all(diff(flow$rows) <= 0), all(diff(flow$firms) <= 0))
  fwrite(flow, file.path(work, "sample_flow.csv"))
  fwrite(annual_flow, file.path(work, "annual_flow.csv"))
  fwrite(panel[, .(rows = .N, firms = uniqueN(firm_id), mean_employment = mean(employment),
    mean_before_winsor = mean(employment_raw), sd_employment = sd(employment)), by = year][order(year)],
    file.path(work, "annual_sample.csv"))
  remaining_history <- panel[, .(years = .N, first = min(year), last = max(year)), by = firm_id]
  summary <- panel[, .(rows = .N, firms = uniqueN(firm_id), province_count = uniqueN(province),
    industry_count = uniqueN(industry), mean_employment = mean(employment), sd_employment = sd(employment),
    mean_before_winsor = mean(employment_raw), lower_winsor = bounds[1L], upper_winsor = bounds[2L],
    gaps_after_outcome_cleaning = sum(remaining_history$years != remaining_history$last - remaining_history$first + 1L))]
  fwrite(summary, file.path(work, "sample_summary.csv"))
  saveRDS(panel, file.path(work, "estimation_panel.rds"), compress = "gzip")
  stopifnot(identical(stamp, file.info(input)[, c("size", "mtime"), drop = FALSE]))
  receipt <- list(input = input, input_sha256 = pin$sha256, rows = nrow(panel), firms = uniqueN(panel$firm_id),
    script_sha256 = hash_file_binary("scripts/R/liao_zhang_2024_sample.R"),
    key_sha256 = digest::digest(as.data.frame(panel[, .(firm_id, year)]), algo = "sha256"),
    rds_sha256 = stream_sha256(file.path(work, "estimation_panel.rds")),
    start_end = "Within eligible 2001-2009 manufacturing and provincial coverage, before outcome cleaning",
    winsor = "Pooled, eligible nonnegative employment, type 2 percentiles, 1/99. Exclude genuine zero before log.",
    controls = "Complete 2005 cutpoint population, year-of-survey fields. Separately, type 2 deciles, ties assigned to lower bin.",
    versions = list(R = R.version.string, data_table = as.character(packageVersion("data.table")),
      haven = as.character(packageVersion("haven"))))
  write_json(receipt, file.path(work, "sample_receipt.json"), pretty = TRUE, auto_unbox = TRUE)
  stopifnot(!dir.exists(destination), file.rename(work, destination))
  print(flow)
  print(summary)
}

build_sample()
