# Historical geography inventory for a fixed end-2005 reference map.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: original ASIF/CESD panels, current prepared panels, city targets.
# Outputs: aggregate audit tables and private derived RDS; no source overwrites.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
library(jsonlite)
set.seed(20261023)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "geography_2005_audit", "inventory")
private_dir <- file.path("Data", "derived", "geography_2005_audit")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(private_dir, recursive = TRUE, showWarnings = FALSE)
analysis_years <- 2001:2009
inputs <- c(ASIF = "Data/ASIF0109.dta", CESD = "Data/CESD0110_raw.dta",
  targets = "Data/Target_11FYP.dta", ASIF_current = "Data/analysis_sample.rds",
  CESD_current = "output/cesd_pollution_behavior/cesd_stayer_panel.rds",
  CESD_zero = "output/cesd_zero_missing_steps/analysis_panel.rds")
results <- list()
input_hashes <- tools::md5sum(unname(inputs))
stopifnot(!anyNA(input_hashes))

#' Save aggregate evidence without firm identifiers.
#' @param name Table stem.
#' @param value Aggregate data frame.
#' @return NULL invisibly.
export_inventory <- function(name, value) {
  results[[name]] <<- as.data.table(value)
  fwrite(value, file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

# 1. Raw source geography before downstream sample restrictions -----------------
for (dataset in c("ASIF", "CESD")) {
  message("Reading original geography: ", dataset)
  metadata <- read_dta(inputs[[dataset]], n_max = 0)
  export_inventory(paste0(dataset, "_dictionary"), data.table(
    variable = names(metadata), label = vapply(metadata, function(x) {
      value <- attr(x, "label")
      if (is.null(value)) "" else value
    }, character(1)), type = vapply(metadata, function(x) class(x)[1], character(1))))
  needed <- if (dataset == "ASIF") {
    c("firm_id", "year", "region_6", "prov", "prov_name", "city_name",
      "county_name", "ind2")
  } else {
    c("firm_CESD", "year", "region6", "prov", "prov_name", "city_name",
      "county_name", "cic2_code", "ind_code")
  }
  needed <- intersect(needed, names(metadata))
  panel <- as.data.table(zap_labels(read_dta(inputs[[dataset]], col_select = all_of(needed))))
  panel[, source_row := .I]
  panel <- panel[year %in% analysis_years]
  if (dataset == "CESD") setnames(panel, c("firm_CESD", "region6", "cic2_code"),
    c("firm_id", "region_original", "industry_original"))
  if (dataset == "ASIF") setnames(panel, c("region_6", "ind2"),
    c("region_original", "industry_original"))
  for (field in c("prov_name", "city_name", "county_name")) {
    if (!field %in% names(panel)) panel[, (field) := NA_character_]
  }
  panel[, region_original := as.character(region_original)]
  export_inventory(paste0(dataset, "_coverage"), panel[, .(rows = .N,
    firms = uniqueN(firm_id), county_codes = uniqueN(region_original),
    malformed_codes = sum(is.na(region_original) | !grepl("^[0-9]{6}$", region_original))),
    by = year][order(year)])
  export_inventory(paste0(dataset, "_county_year"), panel[, .(rows = .N,
    firms = uniqueN(firm_id)), by = .(year, region_original, prov, prov_name,
      city_name, county_name)][order(region_original, year)])
  saveRDS(panel, file.path(private_dir, paste0(tolower(dataset), "_raw_geography.rds")))
  rm(panel)
  invisible(gc())
}

# 2. Target register and current prepared assignment ----------------------------
targets <- as.data.table(zap_labels(read_dta(inputs[["targets"]])))
export_inventory("target_register", targets)
for (dataset in c("ASIF_current", "CESD_current", "CESD_zero")) {
  message("Summarizing prepared assignments: ", dataset)
  panel <- as.data.table(readRDS(inputs[[dataset]]))
  region <- if ("region_6" %in% names(panel)) "region_6" else "region6"
  identifier <- if ("firm_id" %in% names(panel)) "firm_id" else "firm_CESD"
  export_inventory(paste0(dataset, "_county_year"), panel[, .(rows = .N,
    firms = uniqueN(get(identifier))), by = .(year, region_original = get(region),
      city, prov, SO2Target, CODTarget)][order(region_original, year)])
  results[[paste0(dataset, "_columns")]] <- names(panel)
  rm(panel)
  invisible(gc())
}

# 3. Provenance and preserved inventory ----------------------------------------
stopifnot(identical(input_hashes, tools::md5sum(unname(inputs))))
extract_paths <- file.path(private_dir,
  c("asif_raw_geography.rds", "cesd_raw_geography.rds"))
extract_hashes <- tools::md5sum(extract_paths)
stopifnot(!anyNA(extract_hashes))
saveRDS(list(tables = results, input_hashes = input_hashes,
  extract_hashes = extract_hashes,
  analysis_years = analysis_years, session = sessionInfo()),
  file.path(out_dir, "inventory.rds"))
export_inventory("input_hashes", data.table(path = names(input_hashes),
  md5 = unname(input_hashes)))
message(toJSON(list(raw_ASIF = results$ASIF_coverage,
  raw_CESD = results$CESD_coverage, target_rows = nrow(targets)), pretty = TRUE))
