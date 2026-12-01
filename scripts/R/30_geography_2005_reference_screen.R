# Screen observed ASIF/CESD codes against the official end-2005 snapshot.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: geography inventory and official MCA reference; read-only firm data.
# Outputs: aggregate discrepancy tables; this screen never assigns treatment.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(jsonlite)
set.seed(20261023)
setDTthreads(4L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "geography_2005_audit", "screen")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
inventory_dir <- file.path("output", "geography_2005_audit", "inventory")
reference_path <- file.path("output", "geography_2005_audit", "reference",
  "mca_2005_codes.csv")
reference <- fread(reference_path, colClasses = "character", na.strings = "")
stopifnot(!anyDuplicated(reference$code6))
reference[, city_2005 := as.integer(substr(reference_city_code6, 1L, 4L))]
targets <- fread(file.path(inventory_dir, "target_register.csv"))
tables <- list()

# 1. Preserve names and code disagreements for independent investigation --------
for (dataset in c("ASIF", "CESD")) {
  observed <- fread(file.path(inventory_dir, paste0(dataset, "_county_year.csv")),
    colClasses = c(region_original = "character"))
  observed <- observed[, .(rows = sum(rows), first_year = min(year),
    last_year = max(year), reported_provinces = paste(sort(unique(prov)), collapse = ";"),
    reported_cities = paste(sort(unique(city_name)), collapse = ";"),
    reported_counties = paste(sort(unique(county_name)), collapse = ";")),
    by = region_original]
  observed[, prefix := substr(region_original, 1L, 4L)]
  index <- match(observed$region_original, reference$code6)
  observed[, `:=`(in_2005_reference = !is.na(index),
    reference_name = reference$name[index], reference_level = reference$level[index],
    reference_city = reference$city_2005[index],
    reference_city_name = reference$reference_city_name[index])]
  observed[, target_key_exists := reference_city %in% targets$city]
  tables[[dataset]] <- observed[order(region_original)]
  fwrite(tables[[dataset]], file.path(out_dir, paste0(dataset, "_code_screen.csv")),
    bom = TRUE)
  fwrite(observed[in_2005_reference == FALSE][order(-rows)],
    file.path(out_dir, paste0(dataset, "_non2005_codes.csv")), bom = TRUE)
}

# 2. Verify target code/name identity separately from target values -------------
target_index <- match(paste0(targets$city, "00"), reference$code6)
target_audit <- copy(targets)
target_audit[, `:=`(reference_city_name = reference$name[target_index],
  reference_level = reference$level[target_index],
  exact_name_match = city_name == reference$name[target_index],
  complete_targets = is.finite(SO2_Target) & is.finite(COD_Target))]
fwrite(target_audit, file.path(out_dir, "target_identity_screen.csv"), bom = TRUE)
tables$target_audit <- target_audit
tables$coverage <- rbindlist(lapply(c("ASIF", "CESD"), function(dataset) {
  tables[[dataset]][, .(dataset = dataset, codes = .N, rows = sum(rows)),
    by = in_2005_reference]
}))
fwrite(tables$coverage, file.path(out_dir, "coverage.csv"), bom = TRUE)
saveRDS(list(tables = tables, reference_hash = tools::md5sum(reference_path),
  session = sessionInfo()), file.path(out_dir, "screen.rds"))
message(toJSON(list(coverage = tables$coverage,
  target_name_disagreements = target_audit[is.na(exact_name_match) | !exact_name_match]),
  pretty = TRUE, na = "null"))
