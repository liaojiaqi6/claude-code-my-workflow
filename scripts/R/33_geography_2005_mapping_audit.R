# Apply the shared historical-geography resolver to original ASIF/CESD locations.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: original-location extracts, official snapshots, documented exceptions.
# Outputs: private row crosswalks and aggregate audit tables; no regressions.
# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(jsonlite)
set.seed(20261023)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/geography_2005_crosswalk.R", encoding = "UTF-8")
root <- "output/geography_2005_audit"
private_dir <- "Data/derived/geography_2005_audit"
out_dir <- file.path(root, "mapping")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
ref <- load_geography_2005_reference()
inventory <- readRDS(file.path(root, "inventory/inventory.rds"))
original_sources <- c("Data/ASIF0109.dta", "Data/CESD0110_raw.dta", "Data/Target_11FYP.dta")
stopifnot(identical(unname(inventory$input_hashes[original_sources]),
  unname(tools::md5sum(original_sources))))
extract_paths <- file.path(private_dir,
  c("asif_raw_geography.rds", "cesd_raw_geography.rds"))
stopifnot(length(inventory$extract_hashes) == 2L,
  setequal(names(inventory$extract_hashes), extract_paths),
  identical(inventory$extract_hashes, tools::md5sum(names(inventory$extract_hashes))))
# 1. Resolve original row locations and corroborated ancestor repairs -----------
panels <- lapply(c("asif", "cesd"), function(dataset) {
  readRDS(file.path(private_dir, paste0(dataset, "_raw_geography.rds")))
})
names(panels) <- c("ASIF", "CESD")
lookup <- build_geography_2005_lookup(unique(unlist(lapply(panels, `[[`, "region_original"))), ref)
exceptions_path <- "scripts/config/geography_2005_partial_transfers.csv"
exceptions <- if (file.exists(exceptions_path)) fread(exceptions_path,
  colClasses = c(code = "character")) else NULL
fwrite(lookup, file.path(out_dir, "code_identity_crosswalk.csv"), bom = TRUE)
tables <- list()
ancestor_path <- file.path(private_dir, "asif_ancestor_source.rds")
ancestor_audit_path <- file.path(private_dir, "asif_ancestor_audit.rds")
stopifnot(file.exists(ancestor_path), file.exists(ancestor_audit_path))
ancestor_audit <- readRDS(ancestor_audit_path)
stopifnot(identical(ancestor_audit$manifest$input_hashes,
  tools::md5sum(names(ancestor_audit$manifest$input_hashes))))
ancestor <- readRDS(ancestor_path)
ancestor <- ancestor[strong_working_code_candidate == TRUE,
  .(analysis_row, firm_id, year, region_6, ancestor_uniquely_matched,
    ancestor_admin6, ancestor_prov_name, ancestor_county_name,
    candidate_county2005, candidate_city2005, candidate_evidence,
    keshan_override_signature)]
for (dataset in names(panels)) {
  panel <- resolve_geography_2005(panels[[dataset]], lookup, ref, exceptions)
  panel[, prov_original := prov]
  if (dataset == "ASIF") {
    index <- match(ancestor$analysis_row, panel$source_row)
    stopifnot(!anyNA(index), all(ancestor$ancestor_uniquely_matched),
      identical(as.character(panel$firm_id[index]), as.character(ancestor$firm_id)),
      all(panel$year[index] == ancestor$year),
      identical(as.character(panel$region_original[index]), as.character(ancestor$region_6)),
      all(ancestor$candidate_county2005 %in% ref$reference[level == "county", code6]))
    old_city <- panel$city_2005[index]
    new_city <- ancestor$candidate_city2005
    # Only the precisely corroborated Keshan typo is allowed to cross cities.
    cross_city <- is.na(old_city) | old_city != new_city
    stopifnot(all(!cross_city | ancestor$keshan_override_signature),
      all(!cross_city | (ancestor$ancestor_admin6 == "230000" &
        ancestor$ancestor_prov_name == "黑龙江省" & ancestor$ancestor_county_name == "克山县" &
        ancestor$candidate_county2005 == "230229")),
      !any(panel$mapping_status[index] == "unresolved_partial_transfer"))
    panel[index, `:=`(county_2005 = ancestor$candidate_county2005,
      city_2005 = ancestor$candidate_city2005,
      province_2005 = as.integer(substr(ancestor$candidate_county2005, 1L, 2L)),
      mapping_status = fifelse(cross_city, "corroborated_upstream_typo", "corroborated_aggregate_county"),
      mapping_source = "Data/ASIF9809_raw.dta: original administrative code + province/county names; official MCA 2005 reference",
      mapping_note = ancestor$candidate_evidence, county_verified = TRUE, city_resolved = TRUE)]
    tables$ASIF_ancestor_repairs <- panel[index, .(rows = .N, firms = uniqueN(firm_id)),
      by = .(region_original, county_2005, prov_original, province_2005, city_2005, mapping_status)]
    fwrite(tables$ASIF_ancestor_repairs, file.path(out_dir, "ASIF_ancestor_repairs.csv"), bom = TRUE)
  }
  # An exact, non-generic recorded county name outside the assigned city is an
  # audit flag, not permission to overwrite an otherwise valid numeric code.
  county_names <- ref$reference[level == "county" &
    !name %in% c("城区", "郊区", "矿区", "市辖区", "新区", "东区", "西区"),
    .(county_name = name, named_county = code6, named_city = city_2005)]
  county_names <- county_names[, if (.N == 1L) .SD, by = county_name]
  named_city <- county_names$named_city[match(panel$county_name, county_names$county_name)]
  panel[, reported_county_conflict := !is.na(named_city) & !is.na(city_2005) & named_city != city_2005]
  tables[[dataset]] <- panel[, .(rows = .N, firms = uniqueN(firm_id),
    codes = uniqueN(region_original)), by = .(mapping_status, city_resolved, county_verified)]
  fwrite(tables[[dataset]], file.path(out_dir, paste0(dataset, "_resolution.csv")), bom = TRUE)
  fwrite(panel[city_resolved == FALSE, .(rows = .N, firms = uniqueN(firm_id)),
    by = .(region_original, year, prov, city_name, county_name, mapping_status, mapping_note)]
    [order(region_original, year)], file.path(out_dir, paste0(dataset, "_unresolved.csv")), bom = TRUE)
  fwrite(panel[reported_county_conflict == TRUE | reported_city_conflict == TRUE,
    .(rows = .N, firms = uniqueN(firm_id)), by = .(region_original, year, prov,
      city_name, county_name, city_2005, mapping_status, reported_county_conflict,
      reported_city_conflict)][order(region_original, year)],
    file.path(out_dir, paste0(dataset, "_name_conflicts.csv")), bom = TRUE)
  saveRDS(panel, file.path(private_dir, paste0(tolower(dataset), "_row_crosswalk.rds")))
  message(dataset, ": ", toJSON(tables[[dataset]], pretty = TRUE))
}
# 2. Seal reproducible mapping evidence ----------------------------------------
saveRDS(list(tables = tables, lookup = lookup, reference_hashes = ref$hashes,
  ancestor_hashes = tools::md5sum(c(ancestor_path, ancestor_audit_path)),
  original_source_hashes = tools::md5sum(original_sources),
  row_crosswalk_hashes = tools::md5sum(file.path(private_dir,
    c("asif_row_crosswalk.rds", "cesd_row_crosswalk.rds"))),
  inventory_hash = tools::md5sum(file.path(root, "inventory/inventory.rds")),
  exceptions_hash = if (file.exists(exceptions_path)) tools::md5sum(exceptions_path) else NULL,
  code_hashes = tools::md5sum(c("scripts/R/geography_2005_crosswalk.R",
    "scripts/R/33_geography_2005_mapping_audit.R")), session = sessionInfo()),
  file.path(out_dir, "mapping_audit.rds"))
