# Build incumbent exit transitions from the verified row-level final GY release.
# Inputs: ASIF_CARD_final.dta and the November assignment reference tables.
# Outputs: source-bound transition panel, endpoint and eligibility diagnostics.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(Rcpp)
  library(jsonlite)
  library(digest)
})
set.seed(20261119)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))

source("scripts/R/asif_card_linkage.R", encoding = "UTF-8")
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/geography_2005_crosswalk.R", encoding = "UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")

root <- "output/exit_final_GY_20261119"
final_file <- "Data/ASIF_CARD_final.dta"
receipt_file <- "output/asif_card_gy_final_20261118/published.json"
targets_file <- "Data/Target_11FYP.dta"
pollution_file <- "Data/pollution.dta"
prices_file <- "Data/deflator_long.dta"
transfers_file <- "scripts/config/geography_2005_partial_transfers.csv"
report_dir <- file.path(root, "gate")
stopifnot(!length(list.files(report_dir, all.files = TRUE, no.. = TRUE)))
receipt <- read_json(receipt_file, simplifyVector = TRUE)
pin <- receipt$outputs$ASIF_CARD_final
source_stamp <- file.info(final_file)[, c("size", "mtime")]
stopifnot(isTRUE(receipt$passed), isTRUE(receipt$no_KL_inputs),
  source_stamp$size == pin$bytes)
message("Authenticating the final GY dataset.")
stopifnot(identical(digest(final_file, "sha256", file = TRUE), pin$sha256))
dir.create(report_dir, recursive = TRUE, showWarnings = FALSE)

# Extract the required fields with the audited bounded Stata reader.
fields <- c(
  source_row = "source_record_id", firm_id = "firm_id_final", year = "year",
  preferred = "analysis_preferred", raw_year = "统计时间",
  region_primary = "省地县码", region_secondary = "行政区划代码",
  city_name = "地区市州盟", county_name = "县区市旗", sector = "行业门类代码",
  cic2_code = "行业大类代码", cic3_code = "行业中类代码",
  cic4_code = "行业小类代码", cic2_name = "行业大类名称",
  usable = "card_link_usable", link_status = "card_link_status",
  entity = "card_entity_id", card_group = "card_reg_group_id",
  status_raw = "card_status_raw", approval = "card_approval_date",
  establishment = "card_estab_date", supplier_id = "card_newgcid"
)
code_paths <- c("scripts/R/final_gy_exit_prepare.R", "scripts/R/asif_card_linkage.R",
  "scripts/R/42_probe_asif_card_exit.R", "scripts/R/registry_subset_reader.cpp",
  "scripts/R/prematched_dta_decode.h", "scripts/R/i1_latest_helpers.R",
  "scripts/R/geography_2005_crosswalk.R", "scripts/R/industry_2002_harmonize.R")
input_paths <- c(receipt_file, targets_file, pollution_file, prices_file, transfers_file)
code_md5 <- tools::md5sum(code_paths)
input_md5 <- tools::md5sum(input_paths)
stopifnot(!anyNA(c(code_md5, input_md5)))
schema <- load_schema_reader()$read_schema(final_file)
spec <- as.data.table(schema$schema)
spec[, offset := c(0L, head(cumsum(width), -1L))]
stopifnot(schema$release == "118", schema$endian == "LSF",
  schema$rows == receipt$source_rows, schema$columns == 244L,
  all(fields %in% spec$variable))
spec <- spec[match(unname(fields), variable)]
stopifnot(all(spec[variable %chin% fields[c("approval", "establishment")],
  stata_format] == "%td"))
sourceCpp("scripts/R/registry_subset_reader.cpp", cacheDir = file.path(root, "cpp_cache"),
  showOutput = FALSE)
message("Extracting full presence and origin fields from the delivered DTA.")
decoded <- read_registry_subset118(final_file, schema$map[[10L]] + 6, schema$rows,
  schema$row_width, as.integer(spec$offset), as.integer(spec$width),
  as.integer(spec$stata_type), seq_len(schema$rows), schema$map[[11L]], schema$map[[12L]])
all_rows <- as.data.table(decoded$values)
setnames(all_rows, names(fields))
rm(decoded)
for (name in c("source_row", "firm_id", "year", "preferred", "raw_year",
    "usable", "card_group")) set(all_rows, j = name, value = as.integer(all_rows[[name]]))
stopifnot(identical(all_rows$source_row, seq_len(schema$rows)),
  identical(all_rows$year, all_rows$raw_year),
  uniqueN(all_rows$firm_id) == receipt$final_firms, !anyNA(all_rows$firm_id),
  setequal(all_rows$year, c(1998:2009, 2011:2013)),
  all(all_rows$preferred %in% 0:1), sum(all_rows$preferred) == 3977312L,
  !anyDuplicated(all_rows[preferred == 1L, .(firm_id, year)]),
  all(all_rows$usable %in% 0:1), sum(all_rows$usable) == receipt$matched_rows,
  all(trimws(all_rows$link_status) == ifelse(all_rows$usable == 1L, "matched", "unmatched")),
  all(is.finite(all_rows[usable == 1L, card_group])),
  all(is.finite(all_rows[usable == 1L, entity])),
  all(is.na(all_rows[usable == 0L, card_group])),
  all(is.na(all_rows[usable == 0L, entity])))

# Full source presence is independent of outcome and sample restrictions.
presence <- all_rows[, .(firm_last_year = max(year),
  preferred_last_year = max(c(0L, year[preferred == 1L])),
  incumbent = any(preferred == 1L & year %between% c(2001L, 2005L))),
  by = firm_id]
group_presence <- all_rows[usable == 1L, .(group_last_year = max(year),
  group_firms = uniqueN(firm_id)), by = card_group]
p <- all_rows[preferred == 1L & year %between% c(2001L, 2009L) &
  firm_id %in% presence[incumbent == TRUE, firm_id]]
rm(all_rows)
invisible(gc())

# Reuse the latest approved assignment and mover rules, with both I1 and I3.
p[, region_primary := normalize_region_code(region_primary)]
p[, region_secondary := trimws(as.character(region_secondary))]
p[!grepl("^[0-9]{6}([0-9]{6})?$", region_secondary), region_secondary := NA_character_]
p[, region_original := fcoalesce(substr(region_secondary, 1L, 6L), region_primary)]
geo_reference <- load_geography_2005_reference()
geo_lookup <- build_geography_2005_lookup(p$region_original, geo_reference)
partial <- fread(transfers_file, colClasses = c(code = "character"))
geography <- resolve_geography_2005(p[, .(region_original, year,
  prov = suppressWarnings(as.integer(substr(region_original, 1L, 2L))),
  city_name, county_name)], geo_lookup, geo_reference, partial)
stopifnot(nrow(geography) == nrow(p))
industry <- harmonize_industry_rows(p, "ASIF", load_industry_reference_gate2())
stopifnot(identical(industry$source_row, p$source_row))
p[, `:=`(city = as.integer(geography$city_2005), cic2 = industry$cic2_2002,
  geography_status = geography$mapping_status,
  industry_status = industry$industry_mapping_status)]
rm(geography, industry)

targets <- as.data.table(zap_labels(read_dta(targets_file)))
pollution <- as.data.table(zap_labels(read_dta(pollution_file)))
prices <- as.data.table(zap_labels(read_dta(prices_file)))
targets[, city := as.integer(city)]
pollution[, cic2 := as.integer(cic2)]
prices[, `:=`(ind2 = as.integer(ind2), year = as.integer(year))]
stopifnot(!anyDuplicated(targets$city), !anyDuplicated(pollution$cic2),
  !anyDuplicated(prices[, .(ind2, year)]), all(pollution$year == 2005L))
groups <- function(so2, cod) {
  stopifnot(!anyNA(so2), !anyNA(cod))
  fcase(so2 & cod, "B", so2, "S", cod, "C", default = "N")
}
pollution[, `:=`(I1 = groups(SO2_output_4 == 4L, COD_output_4 == 4L),
  I3 = groups(SO2_emis_4 == 4L, COD_emis_4 == 4L))]
p[targets, on = "city", `:=`(SO2 = i.SO2_Target / 10, COD = i.COD_Target / 10)]
p[pollution, on = "cic2", `:=`(I1 = i.I1, I3 = i.I3)]
p[prices, on = .(cic2 = ind2, year), reference_ok :=
  is.finite(i.pj) & i.pj > 0 & is.finite(i.ipj) & i.ipj > 0]
assignment_counts <- p[, .(rows = .N), by = .(year, geography_status, industry_status)]
assigned <- p[sector == "C" & !is.na(city) & !is.na(cic2) &
  is.finite(SO2) & is.finite(COD) & !is.na(I1) & !is.na(I3) & reference_ok == TRUE]
movers <- assigned[, .(city_count = uniqueN(city), industry_count = uniqueN(cic2)),
  by = firm_id]
stable <- assigned[firm_id %in% movers[city_count == 1L & industry_count == 1L, firm_id]]
t <- stable[year %between% c(2001L, 2008L),
  .(firm_id, origin_record_id = source_row, origin_year = year, city, cic2,
    I1, I3, SO2, COD, usable, link_status, entity, card_group, supplier_id,
    status_raw, approval, establishment)]
flow <- rbindlist(list(
  count_i1_stage(p, "Preferred observations for incumbents, 2001–2009"),
  count_i1_stage(assigned, "Manufacturing with complete assignments"),
  count_i1_stage(stable, "Observed city and industry nonmovers"),
  count_i1_stage(t, "Eligible transition origins, 2001–2008")
))
rm(p, assigned, stable)
invisible(gc())

t[presence, on = "firm_id", `:=`(firm_last_year = i.firm_last_year,
  preferred_last_year = i.preferred_last_year)]
t[group_presence, on = "card_group", `:=`(group_last_year = i.group_last_year,
  group_firms = i.group_firms)]
t[, `:=`(year = origin_year + 1L, Post = as.integer(origin_year >= 2005L),
  last_presence = pmax(firm_last_year, group_last_year, na.rm = TRUE),
  status = normalize_registry_status(status_raw),
  approval_year = as.integer(format(as.Date(approval, origin = "1960-01-01"), "%Y")))]
t[, `:=`(observed_status = usable == 1L & !is.na(status) &
    !status %chin% c("暂无", "未公开", "暂未公开", "未知"),
  invalid_chronology = !is.na(approval) & !is.na(establishment) & approval < establishment,
  asif_disappearance = as.integer(origin_year == last_presence))]
t[, registry_known := observed_status & !invalid_chronology]
components <- list(admin = c("注销", "吊销"), cancel = "注销", revoke = "吊销")
for (prefix in names(components)) {
  is_status <- t$status %chin% components[[prefix]]
  known <- t$registry_known & (!is_status | !is.na(t$approval_year))
  for (w in 1:5) {
    event <- t$asif_disappearance == 1L & is_status &
      !is.na(t$approval_year) & t$approval_year >= t$origin_year + 1L &
      t$approval_year <= t$origin_year + w
    set(t, j = paste0(prefix, "_exit_w", w), value = fifelse(known, as.integer(event), NA_integer_))
  }
}
setorder(t, firm_id, year)
t[, transition_id := .I]
outcomes <- c("asif_disappearance",
  unlist(lapply(names(components), function(prefix) paste0(prefix, "_exit_w", 1:5))))

# Check terminal protection and full reconstruction of the window partitions.
stopifnot(!anyDuplicated(t[, .(firm_id, year)]), !anyDuplicated(t$origin_record_id),
  setequal(t$year, 2002:2009), all(t$firm_last_year >= t$origin_year),
  all(t[!is.na(group_last_year), group_last_year >= origin_year]),
  identical(t$asif_disappearance, as.integer(!(t$firm_last_year > t$origin_year |
    fcoalesce(t$group_last_year > t$origin_year, FALSE)))),
  all(t[usable == 0L, is.na(admin_exit_w5)]),
  all(t[invalid_chronology == TRUE, is.na(admin_exit_w5)]))
for (prefix in names(components)) {
  base <- t[[paste0(prefix, "_exit_w5")]]
  earlier <- t[[paste0(prefix, "_exit_w1")]]
  for (w in 2:5) {
    later <- t[[paste0(prefix, "_exit_w", w)]]
    stopifnot(identical(is.na(earlier), is.na(later)),
      all(earlier <= later, na.rm = TRUE))
    earlier <- later
  }
  stopifnot(all(base <= t$asif_disappearance, na.rm = TRUE))
}
for (w in 1:5) {
  complete <- !is.na(t[[paste0("admin_exit_w", w)]])
  stopifnot(all(t[[paste0("admin_exit_w", w)]][complete] ==
    t[[paste0("cancel_exit_w", w)]][complete] + t[[paste0("revoke_exit_w", w)]][complete]))
}

outcome_support <- rbindlist(lapply(outcomes, function(outcome) {
  t[, .(outcome = outcome, origins = .N, known = sum(!is.na(get(outcome))),
    events = sum(get(outcome), na.rm = TRUE)), by = year]
}))
design_support <- rbindlist(lapply(c("I1", "I3"), function(definition) {
  rbindlist(lapply(outcomes, function(outcome) {
    t[!is.na(get(outcome)), .(definition = definition, outcome = outcome,
      origins = .N, cities = uniqueN(city), so2_sd = sd(SO2), cod_sd = sd(COD)),
      by = .(year, group = get(definition))]
  }))
}))
stopifnot(nrow(design_support) == 2L * length(outcomes) * 8L * 4L,
  all(design_support$cities > 1L & design_support$so2_sd > 0 & design_support$cod_sd > 0))
endpoint_counts <- t[, .(origins = .N), by = .(year, usable, observed_status,
  invalid_chronology, own_terminal = origin_year == firm_last_year,
  shared_group_veto = origin_year == firm_last_year & last_presence > origin_year,
  preferred_end_veto = origin_year == preferred_last_year & firm_last_year > origin_year,
  admin_information = !is.na(admin_exit_w5))]
objects <- list(sample_flow = flow, assignment_counts = assignment_counts,
  mover_flags = movers, outcome_support = outcome_support, design_support = design_support,
  endpoint_counts = endpoint_counts)
for (name in names(objects)) {
  saveRDS(objects[[name]], file.path(report_dir, paste0(name, ".rds")))
  if (name != "mover_flags") fwrite(objects[[name]],
    file.path(report_dir, paste0(name, ".csv")), bom = TRUE)
}
saveRDS(presence, file.path(report_dir, "firm_presence.rds"))
saveRDS(group_presence, file.path(report_dir, "card_group_presence.rds"))
saveRDS(t, file.path(report_dir, "transitions.rds"))
stopifnot(identical(code_md5, tools::md5sum(code_paths)),
  identical(input_md5, tools::md5sum(input_paths)),
  identical(source_stamp, file.info(final_file)[, c("size", "mtime")]))
artifacts <- list.files(report_dir, full.names = TRUE)
saveRDS(list(passed = TRUE, source_sha256 = pin$sha256, source_stamp = source_stamp,
  code_md5 = code_md5, input_md5 = input_md5, geography_md5 = geo_reference$hashes,
  artifacts = tools::md5sum(artifacts), fields = fields, outcomes = outcomes),
  file.path(report_dir, "manifest.rds"))
print(flow)
print(outcome_support[, .(origins = sum(origins), known = sum(known),
  events = sum(events)), by = outcome])
