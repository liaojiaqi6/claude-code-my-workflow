# Title: Prepare and match candidates from the CURRENT ASIF9813 source revision
# Author: Jiaqi Liao / Codex, 2026-11-14
# Purpose: Rebuild all GY/row identities after the user changed the raw file.
# Inputs: Current raw Stata file and frozen CARD dictionary; prior GY rosters only
#   identify the previously approved registration-search/comparison population.
# Outputs: Fresh identities, candidates and registration proof in an isolated root.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(jsonlite)
  library(digest)
  library(stringi)
})
set.seed(20261114)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/asif_card/common/paths.R", encoding = "UTF-8")
cfg <- read_matching_config()
helpers <- load_matching_helpers()
out <- "output/asif9813_card_GY_current_20261114"
old <- "output/asif9813_card_20261114"
source_path <- "Data/ASIF9813_raw.dta"
stopifnot(!dir.exists(out))
code_paths <- c("scripts/R/prepare_asif9813_card_GY_current.R",
  "scripts/asif_card/common/paths.R", file.path("scripts/R", helpers))
code_md5 <- tools::md5sum(code_paths)
before <- file.info(source_path)[, c("size", "mtime"), drop = FALSE]
fields <- c(gy_id = "工业企业标识码", sz_id = "企业匹配唯一标识码",
  year = "统计时间", org_raw = "组织机构代码", name_raw = "企业名称",
  prov_name = "省自治区直辖市", city_name = "地区市州盟", county_name = "县区市旗",
  countycode_raw = "省地县码", admin_raw = "行政区划代码",
  estab_year = "开业成立时间年", estab_month = "开业成立时间月", legalrep_raw = "法定代表人",
  phone_raw = "固定电话", area_raw = "区号", address_raw = "详细地址",
  registration_raw = "登记注册号_工商行政管理部门")
message("Reading the current raw file and rebuilding original-row indices.")
p <- as.data.table(read_dta(source_path, col_select = tidyselect::all_of(unname(fields))))
setnames(p, unname(fields), names(fields))
p[, ':='(record_id = seq_len(.N), year = as.integer(year),
  gy_id = as.character(gy_id), sz_id = as.character(sz_id))]
stopifnot(all(!is.na(p$gy_id) & nzchar(p$gy_id)),
  all(p$year %in% c(1998:2009, 2011:2013)))
index <- unique(p[, .(gy_id)])
setorder(index, gy_id)
index[, firm_id := seq_len(.N)]
p[index, on = "gy_id", firm_id := i.firm_id]
history <- p[, .(gy_id = gy_id[1L], retained_rows = .N,
  first_year = min(year), last_year = max(year),
  source_first_year = min(year), source_last_year = max(year),
  source_history_n = .N, source_observed_years = uniqueN(year),
  incumbent = any(year %in% 2001:2005),
  year_mask = as.integer(sum(bitwShiftL(1L, unique(year) - 1998L)))), by = firm_id]

#' Read a frozen registry input with an explicit scalar checksum requirement.
#' @param name Historical basename.
#' @return Named path/data list.
registry <- function(name) {
  original <- paste0("output/asif_card_missing_establishment_20261108/", name, ".rds")
  path <- resolve_matching_path(original, cfg)
  expected <- cfg$scientific_inputs_md5[[original]]
  actual <- unname(tools::md5sum(path))
  stopifnot(length(expected) == 1L, !is.na(expected),
    identical(actual, unname(expected)))
  list(path = path, data = readRDS(path))
}
er <- registry("registry_entities")
cr <- registry("registry_org_aliases")
nr <- registry("registry_full_name_aliases")
rr <- registry("registry_source_records")
entities <- er$data
aliases <- nr$data
raw <- rr$data
code_rows <- unique(p[, .(firm_id, record_id, org_key = guarded_card_org(org_raw))])[
  org_key != ""]
code_evidence <- complete_registry_join(code_rows, cr$data, "org_key")
name_rows <- unique(p[, .(firm_id, record_id, full_name = full_registry_name(name_raw))])[
  full_name != ""]
registry_names <- unique(aliases[,
  .(entity_id, full_name = full_registry_name(full_name))])[full_name != ""]
name_evidence <- complete_registry_join(name_rows, registry_names, "full_name")
strict <- unique(rbindlist(list(
  unique(code_evidence[, .(firm_id, entity_id)])[, candidate_stage := "organization_code"],
  unique(name_evidence[, .(firm_id, entity_id)])[, candidate_stage := "full_name"])))
normalized_evidence <- complete_registry_join(
  unique(p[!firm_id %in% strict$firm_id,
    .(firm_id, record_id, key = validated_registry_name(name_raw))])[key != ""],
  unique(aliases[, .(entity_id, key = validated_registry_name(full_name))])[key != ""],
  "key")
candidate_stages <- unique(rbindlist(list(strict,
  unique(normalized_evidence[, .(firm_id, entity_id)])[
    , candidate_stage := "normalized_name"])))

# Old statuses are joined by the authoritative GY text, never by old numeric IDs.
old_baseline <- readRDS(file.path(old, "firm_registry_links.rds"))
search_gy <- old_baseline[usable_link == FALSE, gy_id]
baseline_roster <- merge(index, old_baseline[, .(gy_id, usable_link)], by = "gy_id", all.x = TRUE)
baseline_roster[is.na(usable_link), usable_link := FALSE]
reg_rows <- p[gy_id %in% search_gy | !gy_id %in% old_baseline$gy_id,
  .(firm_id, record_id, gy_id, year, registration_key = normalized_registry_id(registration_raw),
    full_name = full_registry_name(name_raw), province_key = province_name_key(prov_name),
    estab_year, estab_month)]
registry_reg <- raw[, .(entity_id, newgcid, registry_source_row,
  registration_key = normalized_registry_id(reg_registration),
  registry_province = province_name_key(reg_province),
  registry_estab_year = as.integer(format(reg_establishment_date, "%Y")),
  registry_estab_month = as.integer(format(reg_establishment_date, "%m")))]
z <- merge(reg_rows[valid_reg_code(registration_key)],
  registry_reg[valid_reg_code(registration_key)], by = "registration_key",
  allow.cartesian = TRUE)
former <- unique(aliases[, .(newgcid, full_name = full_registry_name(full_name))])[
  full_name != ""]
named <- merge(z[full_name != ""], former, by = c("newgcid", "full_name"))
tokens <- unique(named[, .(record_id, entity_id, newgcid)])
z[, name_support := paste(record_id, entity_id, newgcid) %in%
  paste(tokens$record_id, tokens$entity_id, tokens$newgcid)]
z[, date_place_support := !is.na(estab_year) & !is.na(estab_month) &
  estab_year >= 1800L & estab_year <= year & estab_month %in% 1:12 &
  !is.na(registry_estab_year) & !is.na(registry_estab_month) &
  estab_year == registry_estab_year & estab_month == registry_estab_month &
  province_key != "" & registry_province != "" & province_key == registry_province]
proof <- z[name_support | date_place_support]
previous <- readRDS(file.path(old, "final", "firm_registry_links.rds"))
previous <- merge(index, previous[, .(gy_id, status, entity_id, final_reason)],
  by = "gy_id", all.x = TRUE)
previous[is.na(status), ':='(status = "not_in_previous", final_reason = "new_GY")]
setorder(previous, firm_id)

dir.create(file.path(out, "registration_screen"), recursive = TRUE)
dir.create(file.path(out, "final"))
objects <- list(source_identity = p, firm_index = index, firm_history = history,
  code_evidence = code_evidence, name_evidence = name_evidence,
  normalized_evidence = normalized_evidence, candidate_stages = candidate_stages,
  candidate_pairs = unique(candidate_stages[, .(firm_id, entity_id)]))
for (name in names(objects)) saveRDS(objects[[name]],
  file.path(out, paste0(name, ".rds")), compress = FALSE)
proof_path <- file.path(out, "registration_screen", "proof.rds")
saveRDS(proof, proof_path, compress = FALSE)
saveRDS(baseline_roster, file.path(out, "registration_screen", "baseline_roster.rds"))
saveRDS(previous, file.path(out, "final", "firm_registry_links.rds"))
saveRDS(list(passed = TRUE, artifact_md5 = tools::md5sum(proof_path)),
  file.path(out, "registration_screen", "screen_verified.rds"))
source_sha <- digest(file = source_path, algo = "sha256")
stopifnot(identical(before, file.info(source_path)[, c("size", "mtime"), drop = FALSE]),
  identical(code_md5, tools::md5sum(code_paths)))
profile <- list(source_rows = nrow(p), firms = nrow(index),
  source_sha256 = source_sha, source_metadata = before,
  strict_candidate_firms = uniqueN(strict$firm_id),
  candidate_firms = uniqueN(candidate_stages$firm_id),
  registration_candidate_firms = uniqueN(proof$firm_id),
  extra_firm_year_rows = nrow(p) - nrow(unique(p[, .(firm_id, year)])))
saveRDS(profile, file.path(out, "source_profile.rds"))
write_json(profile, file.path(out, "source_profile.json"), pretty = TRUE, auto_unbox = TRUE)
saveRDS(list(passed = TRUE, source_sha256 = source_sha, code_md5 = code_md5,
  input_md5 = tools::md5sum(c(file.path(out, "source_identity.rds"),
    er$path, cr$path, nr$path, rr$path, file.path(out, "firm_history.rds"))),
  artifact_md5 = tools::md5sum(file.path(out, paste0(names(objects), ".rds")))),
  file.path(out, "candidates_verified.rds"))
message("Current source authenticated: ", nrow(p), " rows / ", nrow(index),
  " GY histories. Fresh candidates and registration proof saved.")
