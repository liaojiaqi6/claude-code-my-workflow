# Four-digit industry coverage around the 11th Five-Year Plan
# Author: project research workflow / Codex, 2026-11-24.
# Purpose: audit source, prepared and fitted-row coverage without estimation.
# Inputs: final-GY ASIF, CESD source, official GB2002 classes, sealed I1 results.
# Outputs: aggregate coverage and firm transitions with authenticated provenance.

# 0. Setup --------------------------------------------------------------------
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(haven)
  library(jsonlite)
})
set.seed(20261124)
setDTthreads(4L)
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

prior <- "output/final_gy_i1_industrial_20261123"
final <- "output/final_gy_i1_four_digit_coverage_20261124"
work <- tempfile(".four_digit_coverage_", tmpdir = dirname(final))
stopifnot(!dir.exists(final))
dir.create(work)
years <- 2003:2009
policy_year <- 2006L
minimum_base <- 30L
remaining_share <- 0.50

gate_path <- file.path(prior, "gate")
gate <- verify_hazard_stage(gate_path)
invisible(lapply(file.path(prior, c("asif", "cesd")), verify_hazard_stage))
paths <- c(
  asif = "Data/ASIF_final.dta",
  cesd = "Data/CESD0110_raw.dta",
  receipt = "output/asif_card_gy_final_20261118/published.json",
  official = "Data/reference/industry_2002/gb2002_official_codes.csv",
  divisions = file.path(gate_path, "industry_reference.csv"),
  prior_coverage = file.path(gate_path, "coverage_by_division_year.csv")
)
receipt_sha <- "3a6ee5e07966440f257fb6d5c5c891ccf037c9e82fc15b58fa178143dc07ee00"
asif_sha <- "fa78625a66eb50aaf031f41feae92e8776bc8f87550fd2070941f933944d404b"
stopifnot(identical(digest(file = paths[["receipt"]], algo = "sha256"), receipt_sha))
receipt <- read_json(paths[["receipt"]], simplifyVector = TRUE)
stopifnot(isTRUE(receipt$passed), identical(receipt$outputs$ASIF_final$sha256, asif_sha),
  file.size(paths[["asif"]]) == receipt$outputs$ASIF_final$bytes)
stamps <- file.info(unname(paths[c("asif", "cesd")]))[, c("size", "mtime")]
input_md5 <- tools::md5sum(unname(paths[names(paths) != "asif"]))
stopifnot(!anyNA(input_md5),
  identical(gate$inputs[paths[["cesd"]]], input_md5[paths[["cesd"]]]),
  identical(gate$inputs[paths[["official"]]], input_md5[paths[["official"]]]))
code_files <- file.path("scripts/R", c("final_gy_i1_four_digit_coverage.R",
  "industry_2002_harmonize.R", "final_gy_i1_hazard_helpers.R", "i1_latest_regression_helpers.R"))
code_md5 <- tools::md5sum(code_files)
stopifnot(!anyNA(code_md5))
prior_stage_md5 <- tools::md5sum(file.path(prior, c("gate", "asif", "cesd"), "manifest.rds"))

divisions <- fread(paths[["divisions"]])
official <- fread(paths[["official"]], colClasses = c(code = "integer"))
classes <- official[level == 4L & code %/% 100L %in% divisions$cic2,
  .(code, label = name, cic2 = code %/% 100L)]
classes <- divisions[, .(cic2, sector, I1, price_years)][classes, on = "cic2"]
setorder(classes, code)
stopifnot(!anyDuplicated(classes$code), setequal(classes$cic2, divisions$cic2))
known_codes <- classes$code
official_codes <- official[level == 4L, code]
prior_coverage <- fread(paths[["prior_coverage"]])

# 1. Reconcile source, prepared and actual fitted rows -------------------------
#' Attach standard four-digit codes and record conflicts in reported hierarchy.
mark_codes <- function(d) {
  for (field in c("reported_division", "reported_group", "reported_class")) {
    set(d, j = field, value = normalize_industry_code(d[[field]]))
  }
  d[, official_class := fifelse(reported_class %in% official_codes, reported_class, NA_integer_)]
  d[, class := fifelse(official_class %in% known_codes, official_class, NA_integer_)]
  d[, hierarchy_ok := !is.na(official_class) &
    (is.na(reported_division) | reported_division == official_class %/% 100L) &
    (is.na(reported_group) | reported_group == official_class %/% 10L)]
  d
}

#' Read preferred source firm-years with row IDs from the published ASIF file.
read_asif <- function() {
  message("Authenticating and reading the final-GY ASIF industry fields.")
  stopifnot(identical(digest(file = paths[["asif"]], algo = "sha256"), asif_sha))
  map <- c(row_id = "source_record_id", firm_id = "firm_id_final",
    preferred = "analysis_preferred", year = "year", sector = "行业门类代码",
    reported_division = "行业大类代码", reported_group = "行业中类代码",
    reported_class = "行业小类代码")
  d <- as.data.table(zap_labels(read_dta(paths[["asif"]],
    col_select = tidyselect::all_of(unname(map)))))
  setnames(d, unname(map), names(map))
  stopifnot(nrow(d) == receipt$source_rows, all(d$preferred %in% 0:1),
    sum(d$preferred) == 3977312L, identical(as.integer(d$row_id), seq_len(nrow(d))))
  d[, c("row_id", "firm_id", "year") := lapply(.SD, as.integer),
    .SDcols = c("row_id", "firm_id", "year")]
  mark_codes(d[preferred == 1L & year %in% years])
}

#' Read CESD in original source-row order. The 2010 source wave is retained.
read_cesd <- function() {
  message("Reading the original CESD industry fields, including 2010.")
  map <- c(firm_id = "firm_CESD", year = "year", sector = "ind_code",
    reported_division = "cic2_code", reported_group = "cic3_code", reported_class = "cic4_code")
  d <- as.data.table(zap_labels(read_dta(paths[["cesd"]],
    col_select = tidyselect::all_of(unname(map)))))
  setnames(d, unname(map), names(map))
  d[, row_id := .I]
  mark_codes(d[year %in% c(years, 2010L)])
}

#' Reattach four-digit source evidence to the published two-digit panel.
attach_prepared <- function(raw, dataset_name) {
  panel_file <- if (dataset_name == "ASIF") "asif_panel.rds" else "cesd_stayer_panel.rds"
  panel <- readRDS(file.path(gate_path, panel_file))
  if (dataset_name == "ASIF") setnames(panel, "record_id", "row_id") else
    setnames(panel, "source_row", "row_id")
  p <- panel[, .(row_id, firm_id, year, cic2)]
  stopifnot(!anyDuplicated(p$row_id), !anyDuplicated(p[, .(firm_id, year)]))
  in_window <- which(p$year %in% years)
  match_row <- match(p$row_id[in_window], raw$row_id)
  stopifnot(!anyNA(match_row),
    identical(as.character(p$firm_id[in_window]), as.character(raw$firm_id[match_row])),
    identical(as.integer(p$year[in_window]), as.integer(raw$year[match_row])))
  p[in_window, `:=`(class = raw$class[match_row], hierarchy_ok = raw$hierarchy_ok[match_row])]
  p[hierarchy_ok != TRUE | class %/% 100L != cic2, class := NA_integer_]
  stage_name <- if (dataset_name == "ASIF") "06 Production and investment panel" else
    "05 Pollution behavior panel"
  expected <- prior_coverage[dataset == dataset_name & stage == stage_name & year %in% years,
    .(expected = sum(rows)), by = .(year, cic2)]
  actual <- p[year %in% years, .(actual = .N), by = .(year, cic2)]
  joined <- merge(actual, expected, by = c("year", "cic2"), all = TRUE)
  stopifnot(!anyNA(joined), all(joined$actual == joined$expected))
  p
}

#' Read exact observation IDs for a published six-term OLS model.
read_fitted <- function(p, dataset, variable) {
  sample_name <- if (dataset == "ASIF") "final_gy" else "base"
  file <- paste0(paste(dataset, sample_name, variable, "OLS", "six", "Joint", "static",
    sep = "__"), ".rds")
  fit <- readRDS(file.path(prior, tolower(dataset), "models", file))
  ids <- fit$sample_rows
  stopifnot(length(ids) == fit$metadata$nobs, !anyDuplicated(ids))
  found <- match(ids, p$row_id)
  stopifnot(!anyNA(found), !anyDuplicated(found))
  p[found][year %in% years]
}

#' Enumerate class counts. Out-of-window years remain missing for each stage.
count_classes <- function(d, column, years_for_stage) {
  out <- CJ(year = years_for_stage, code = known_codes)
  found <- d[year %in% years_for_stage & !is.na(class), .N, by = .(year, code = class)]
  out[found, on = .(year, code), (column) := i.N]
  out[is.na(get(column)), (column) := 0L]
  out
}

#' Count year-to-year changes in source firm identities and reported classes.
count_transitions <- function(raw, dataset) {
  x <- raw[year %in% years & !is.na(firm_id),
    .(firm_id, year, code = class, official_class, hierarchy_ok, reported_division)]
  stopifnot(!anyDuplicated(x[, .(firm_id, year)]))
  x[hierarchy_ok != TRUE, `:=`(code = NA_integer_, official_class = NA_integer_)]
  totals <- list()
  destinations <- list()
  for (y in years[-length(years)]) {
    origin <- x[year == y & !is.na(code), .(firm_id, origin = code)]
    next_wave <- x[year == y + 1L,
      .(firm_id, destination = official_class, destination_division = reported_division, present = TRUE)]
    bridge <- next_wave[origin, on = "firm_id"]
    bridge[, status := fcase(
      is.na(present), "Absent from next source wave",
      !is.na(destination) & destination == origin, "Same class",
      !is.na(destination) & destination %/% 100L == origin %/% 100L, "Different class, same division",
      !is.na(destination), "Different division",
      default = "Present with unresolved class"
    )]
    origin_counts <- bridge[, .(firm_years = .N), by = .(code = origin, status)]
    origin_counts[, `:=`(dataset = dataset, from_year = y, to_year = y + 1L)]
    totals[[length(totals) + 1L]] <- origin_counts
    destination_counts <- bridge[
      status %chin% c("Different class, same division", "Different division",
        "Present with unresolved class"),
      .(firm_years = .N), by = .(code = origin, destination, destination_division)]
    destination_counts[, `:=`(dataset = dataset, from_year = y, to_year = y + 1L)]
    destinations[[length(destinations) + 1L]] <- destination_counts
    stopifnot(nrow(bridge) == nrow(origin))
  }
  list(transitions = rbindlist(totals), destinations = rbindlist(destinations))
}

audit_one <- function(raw, dataset) {
  source_years <- sort(unique(as.integer(raw$year)))
  stopifnot(setequal(source_years, if (dataset == "ASIF") years else c(years, 2010L)),
    !anyNA(raw$row_id), !anyDuplicated(raw$row_id), !anyNA(raw[year %in% years, firm_id]))
  prepared <- attach_prepared(raw, dataset)
  fits <- if (dataset == "ASIF") c(log_real_output = "ln_real_output") else
    c(log_so2 = "ln_so2", log_cod = "ln_cod")
  yearly <- count_classes(raw, "source_rows", source_years)
  consistent <- count_classes(raw[hierarchy_ok == TRUE], "consistent_source_rows", source_years)
  yearly[consistent, on = .(year, code), consistent_source_rows := i.consistent_source_rows]
  prepared_counts <- count_classes(prepared, "prepared_rows", years)
  yearly[prepared_counts, on = .(year, code), prepared_rows := i.prepared_rows]
  totals <- raw[, .(source_all = .N, reported_industrial_sector = sum(sector %chin% c("B", "C", "D")),
    valid_industrial_class = sum(!is.na(class)),
    consistent_industrial_class = sum(hierarchy_ok & !is.na(class)),
    distinct_classes = uniqueN(class, na.rm = TRUE)), by = year]
  prep_support <- prepared[year %in% years, .(prepared_all = .N, prepared_class_known = sum(!is.na(class)),
    prepared_distinct = uniqueN(class, na.rm = TRUE)), by = year]
  totals[prep_support, on = "year", `:=`(prepared_all = i.prepared_all,
    prepared_class_known = i.prepared_class_known, prepared_distinct = i.prepared_distinct)]
  for (name in names(fits)) {
    d <- read_fitted(prepared, dataset, fits[[name]])
    fit_counts <- count_classes(d, name, years)
    yearly[fit_counts, on = .(year, code), (name) := fit_counts[[name]]]
    fit_totals <- d[, .(fit_all = .N, fit_class_known = sum(!is.na(class))), by = year]
    totals[fit_totals, on = "year", c(paste0(name, "_all"), paste0(name, "_class_known")) :=
      .(i.fit_all, i.fit_class_known)]
    stopifnot(all(yearly[year %in% years, get(name) <= prepared_rows]))
  }
  stopifnot(all(yearly$source_rows >= yearly$consistent_source_rows),
    all(yearly[year %in% years, consistent_source_rows >= prepared_rows]))
  mass <- yearly[, .(source = sum(source_rows), consistent = sum(consistent_source_rows),
    prepared = sum(prepared_rows)), by = year]
  check <- totals[mass, on = "year"]
  stopifnot(all(check$source == check$valid_industrial_class),
    all(check$consistent == check$consistent_industrial_class),
    all(check[year %in% years, prepared == prepared_class_known]))
  yearly[, dataset := dataset]
  totals[, dataset := dataset]
  transitions <- count_transitions(raw, dataset)
  c(list(yearly = yearly, totals = totals), transitions)
}

asif <- read_asif()
asif_audit <- audit_one(asif, "ASIF")
rm(asif)
invisible(gc())
cesd <- read_cesd()
cesd_audit <- audit_one(cesd, "CESD")
rm(cesd)
invisible(gc())
tables <- lapply(names(asif_audit), function(name) {
  rbindlist(list(asif_audit[[name]], cesd_audit[[name]]), use.names = TRUE, fill = TRUE)
})
names(tables) <- names(asif_audit)
yearly <- classes[tables$yearly, on = "code"]
stopifnot(!anyDuplicated(yearly[, .(dataset, year, code)]),
  nrow(yearly) == nrow(classes) * (2L * length(years) + 1L))

# 2. Screen discontinuities and check cross-dataset support --------------------
#' Summarize the 2006 boundary for one count series of the comparable years.
boundary_screen <- function(yearly, stage) {
  n <- yearly[year %in% years, .(year, code, dataset, n = get(stage))]
  stopifnot(!anyNA(n))
  n <- n[order(year)]
  result <- n[, {
    pre <- n[year < policy_year]
    post <- n[year >= policy_year]
    before <- n[year == policy_year - 1L]
    after <- n[year == policy_year]
    pre_median <- median(pre)
    .(n2005 = before, n2006 = after, n2009 = post[length(post)],
      pre_median = pre_median, post_median = median(post),
      immediate_drop = before >= minimum_base && after <= remaining_share * before,
      persistent_drop = before >= minimum_base && after <= remaining_share * before &&
        median(post) <= remaining_share * pre_median &&
        post[length(post)] <= remaining_share * pre_median,
      disappears_after_2005 = all(pre > 0L) && all(post == 0L))
  }, by = .(dataset, code)]
  result[, stage := stage]
  result[, pct_change := fifelse(n2005 > 0L, 100 * (n2006 / n2005 - 1), NA_real_)]
  result
}
boundary <- rbindlist(lapply(c("source_rows", "consistent_source_rows", "prepared_rows"),
  function(stage) boundary_screen(yearly, stage)))
boundary <- classes[boundary, on = "code"]
other_source <- boundary[stage == "source_rows",
  .(dataset = fifelse(dataset == "ASIF", "CESD", "ASIF"), code,
    other_n2005 = n2005, other_n2006 = n2006, other_n2009 = n2009)]
boundary[other_source, on = .(dataset, code),
  `:=`(other_n2005 = i.other_n2005, other_n2006 = i.other_n2006, other_n2009 = i.other_n2009)]
setorder(boundary, dataset, stage, code)

annual <- yearly[year %in% years,
  .(dataset, code, year, label, cic2, source_rows, prepared_rows)]
setorder(annual, dataset, code, year)
annual[, `:=`(source_previous = shift(source_rows), prepared_previous = shift(prepared_rows)),
  by = .(dataset, code)]
annual[, `:=`(
  source_drop = source_previous >= minimum_base & source_rows <= remaining_share * source_previous,
  prepared_drop = prepared_previous >= minimum_base &
    prepared_rows <= remaining_share * prepared_previous)]
annual <- annual[year > min(years)]

transitions <- tables$transitions
start_totals <- transitions[, .(firms = sum(firm_years)), by = .(dataset, code, from_year)]
expected <- yearly[year < max(years), .(dataset, code, from_year = year,
  expected = consistent_source_rows)]
checked <- expected[start_totals, on = .(dataset, code, from_year)]
stopifnot(all(checked$firms == checked$expected),
  sum(checked$firms) == sum(expected$expected))
setorder(yearly, dataset, code, year)
setorder(tables$totals, dataset, year)
setorder(transitions, dataset, from_year, code, status)
setorder(tables$destinations, dataset, from_year, code, -firm_years)

tables$yearly <- yearly
tables$classes <- classes
tables$boundary <- boundary
tables$annual <- annual
tables$transitions <- transitions
for (name in names(tables)) fwrite(tables[[name]], file.path(work, paste0(name, ".csv")), bom = TRUE)
saveRDS(tables, file.path(work, "audit_tables.rds"))
stopifnot(identical(stamps, file.info(unname(paths[c("asif", "cesd")]))[, c("size", "mtime")]),
  identical(input_md5, tools::md5sum(names(input_md5))),
  identical(code_md5, tools::md5sum(names(code_md5))),
  identical(prior_stage_md5, tools::md5sum(names(prior_stage_md5))))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, inputs = input_md5,
  prior_stage_md5 = prior_stage_md5, asif_sha256 = asif_sha, comparable_years = years,
  cesd_source_through = 2010L, minimum_base = minimum_base, remaining_share = remaining_share,
  official_classes = nrow(classes), session = sessionInfo()))
message("Verified coverage for ", nrow(classes), " four-digit industry classes.")
message("Material 2006 declines and exact source disappearances:")
print(boundary[(persistent_drop | disappears_after_2005) & stage == "source_rows",
  .(dataset, code, label, n2005, n2006, n2009, persistent_drop, disappears_after_2005)])
