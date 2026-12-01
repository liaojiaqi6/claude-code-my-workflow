# Historical-code candidate inventory; no treatment or panel changes.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: official MCA snapshots and aggregate observed-code inventory.
# Outputs: aggregate candidate tables used for source-based adjudication.
# 0. Setup ---------------------------------------------------------------------
library(data.table)
set.seed(20261023)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
root <- "output/geography_2005_audit"
# 1. Compare observed identities with dated references --------------------------
history <- fread(file.path(root, "reference/mca_2000_2009_code_history.csv"),
                 colClasses = "character", na.strings = "")
reference <- history[year == "2005"]
observed <- rbindlist(lapply(c("ASIF", "CESD"), function(dataset) {
  fread(file.path(root, "inventory", paste0(dataset, "_county_year.csv")),
        colClasses = c(region_original = "character"))[, dataset := dataset]
}), fill = TRUE)
codes <- observed[, .(rows = sum(rows), datasets = paste(unique(dataset), collapse = ";"),
  reported_counties = paste(sort(unique(county_name[!is.na(county_name)])), collapse = ";"),
  reported_cities = paste(sort(unique(city_name)), collapse = ";")), by = region_original]
histories <- history[, .(official_names = paste(unique(name), collapse = ";"),
  official_cities = paste(unique(reference_city_code6), collapse = ";"),
  first_year = min(as.integer(year)), last_year = max(as.integer(year))), by = code6]
codes <- merge(codes, histories, by.x = "region_original", by.y = "code6", all.x = TRUE)
codes[, in_2005 := region_original %in% reference$code6]
codes[, in_history := !is.na(first_year)]
generic_names <- c("城区", "郊区", "市辖区", "矿区", "新区", "县", "东区", "西区",
  "市中区", "新市区", "南郊区", "北郊区", "西市区", "东市区")
name_candidates <- merge(unique(history[!code6 %in% reference$code6 & !name %in% generic_names,
  .(old_code = code6, name, province_code6, old_city = reference_city_code6)]),
  reference[, .(name, province_code6, candidate_code = code6,
                 candidate_city = reference_city_code6)],
  by = c("name", "province_code6"), allow.cartesian = TRUE)
name_candidates <- merge(name_candidates, codes, by.x = "old_code", by.y = "region_original")
out_dir <- file.path(root, "candidates")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(codes[order(-rows)], file.path(out_dir, "code_history_coverage.csv"), bom = TRUE)
fwrite(codes[in_history == FALSE][order(-rows)], file.path(out_dir, "codes_outside_2000_2009.csv"), bom = TRUE)
fwrite(name_candidates[order(-rows)], file.path(out_dir, "historical_name_candidates.csv"), bom = TRUE)
fwrite(name_candidates[old_city != candidate_city][order(-rows)],
  file.path(out_dir, "cross_city_candidates.csv"), bom = TRUE)
# 2. Compare non-generic identity candidates with legacy assignments ------------
# Compare identity candidates to the legacy recodes, without trusting those recodes.
expressions <- parse("scripts/R/01_sample_prep.R", encoding = "UTF-8")
legacy_expression <- Filter(function(x) is.call(x) && identical(x[[1]], as.name("<-")) &&
  identical(x[[2]], as.name("city_recode")), as.list(expressions))
legacy_map <- eval(legacy_expression[[1]][[3]], baseenv())
name_candidates[, prior_city := as.integer(substr(old_code, 1L, 4L))]
name_candidates[as.character(prior_city) %in% names(legacy_map),
  prior_city := legacy_map[as.character(prior_city)]]
name_candidates[, proposed_city := as.integer(substr(candidate_city, 1L, 4L))]
# City names like 城区 are not unique county identities; do not treat these as matches.
unique_candidates <- name_candidates[, if (uniqueN(candidate_code) == 1L) .SD,
  by = old_code]
changes <- unique_candidates[prior_city != proposed_city | is.na(proposed_city)]
fwrite(changes[order(old_code)], file.path(out_dir, "legacy_city_disagreements.csv"), bom = TRUE)
# 3. Seal diagnostic provenance; candidates are not treatment assignments --------
candidate_inputs <- c(file.path(root, "reference/mca_2000_2009_code_history.csv"),
  file.path(root, "inventory", c("ASIF_county_year.csv", "CESD_county_year.csv")),
  "scripts/R/01_sample_prep.R", "scripts/R/32_geography_2005_candidates.R")
saveRDS(list(code_coverage = codes, name_candidates = name_candidates,
  unique_candidates = unique_candidates, legacy_disagreements = changes,
  legacy_map = legacy_map, generic_names = generic_names,
  input_hashes = tools::md5sum(candidate_inputs), session = sessionInfo()),
  file.path(out_dir, "historical_geography_candidates.rds"))
message("Candidate audit saved: ", nrow(codes), " observed codes; ",
  uniqueN(changes$old_code), " candidate legacy disagreements.")
