# Bounded ASIF activity evidence probe. Run from the repository root.
# Diagnostic only: never recode an industry, freeze assignments, or run models.
# Public outputs contain metadata/aggregates; all firm-level evidence is private.
# Usage: Rscript scripts/R/industry_asif_activity_probe.R
# --inventory-only reads headers; --scan-only caches selected early fields.
# Re-runs reuse private caches only when file metadata and field/scope agree.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
})
setDTthreads(2L)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- "output/industry_harmonization/asif_activity"
private_dir <- "Data/derived/industry_harmonization_work"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(private_dir, recursive = TRUE, showWarnings = FALSE)
files <- file.path("Data", paste0(c("ASIF0109", "ASIF9809_raw",
  "ASIFtfp9809_raw", paste0("gq", 1998:2002), paste0("m", 1998:2002)), ".dta"))
stopifnot(all(file.exists(files)))
headers <- setNames(lapply(files, function(p) read_dta(p, n_max = 0)), files)
dictionary <- rbindlist(lapply(files, function(p) {
  h <- headers[[p]]
  data.table(file = p, variable = names(h),
    label = vapply(h, function(x) {
      z <- attr(x, "label"); if (is.null(z)) "" else z
    }, character(1)),
    type = vapply(h, function(x) paste(class(x), collapse = ";"), character(1)))
}))
dictionary[, activity_candidate := grepl("产品|业务|活动|名称|firm_name|product",
  paste(variable, label), ignore.case = TRUE)]
fwrite(dictionary, file.path(out_dir, "field_dictionary.csv"), bom = TRUE)
if ("--inventory-only" %in% commandArgs(trailingOnly = TRUE)) {
  message("Header-only activity inventory complete; no firm rows read.")
  quit(save = "no", status = 0L)
}

export <- function(name, x) {
  stopifnot(!any(c("firm_id", "gqid", "legal_id", "firm_name", "source_row",
    "product1", "product2", "product3", "text", "row_index", "probe_row",
    "ancestor_probe_row", "annual_m_row", "annual_gq_row", "exact_id") %in% names(x)))
  fwrite(x, file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
}
normal_text <- function(x) {
  x <- gsub("[[:space:]\u3000]+", "", as.character(x))
  x[is.na(x) | x %in% c("", ".", "-", "--", "0", "无", "不详", "未知", "NA", "N/A")] <- NA_character_
  x
}
valid <- function(x) !is.na(x) & nzchar(x)

# Parse every replacement; fail closed if the local syntax changes.
crosswalk <- "scripts/Stata/cic4change94-02.do"
source_lines <- readLines(crosswalk, encoding = "UTF-8", warn = FALSE)
rule_lines <- which(grepl("^replace ind4", source_lines))
rx <- "^replace ind4=([0-9]+) if cic4_code==([0-9]+) & year <=2002(?: & cic4_2003 == ([0-9]+))?\\s*$"
parts <- regmatches(source_lines[rule_lines], regexec(rx, source_lines[rule_lines], perl = TRUE))
stopifnot(all(lengths(parts) == 4L))
rules <- rbindlist(lapply(seq_along(parts), function(i) data.table(
  line = rule_lines[i], source_code = as.integer(parts[[i]][3]),
  destination = as.integer(parts[[i]][2]),
  anchor = suppressWarnings(as.integer(parts[[i]][4])))))
rule_summary <- rules[, .(destinations = paste(sort(unique(destination)), collapse = ";"),
  destination_sectors = paste(sort(unique(destination %/% 100L)), collapse = ";"),
  n_destinations = uniqueN(destination), n_sectors = uniqueN(destination %/% 100L),
  n_unconditional = sum(is.na(anchor)), n_conditional = sum(!is.na(anchor)),
  source_sector_changes = any(destination %/% 100L != source_code[1L] %/% 100L),
  lines = paste(line, collapse = ";")), by = source_code]
rule_summary[, destination_cross_sector_split := n_sectors > 1L]
rule_summary[, in_probe := destination_cross_sector_split |
  (source_sector_changes & n_conditional > 0L) |
  source_code %in% c(2673L, 3387L, 3626L, 4041L, 4391L, 4392L)]
target_codes <- rule_summary[in_probe == TRUE, source_code]
export("stata_rules", rules)
export("stata_source_summary", rule_summary)
export("probe_scope", rule_summary[in_probe == TRUE][order(source_code)])

aliases <- c(year = "统计时间", firm_id = "工业企业标识码",
  gqid = "企业匹配唯一标识码", legal_id = "组织机构代码",
  firm_name = "企业名称", cic4_code = "行业小类代码", cic4_name = "行业小类名称",
  product1 = "主要业务活动或主要产品1", product2 = "主要业务活动或主要产品2",
  product3 = "主要业务活动或主要产品3", ind4 = "ind4")
read_files <- setdiff(files, "Data/ASIF9809_raw.dta")
signature <- function(p) {
  info <- file.info(p)
  data.table(file = p, bytes = info$size, mtime = as.numeric(info$mtime))
}
before <- signature(files)
source_hashes <- tools::md5sum(c(crosswalk, "scripts/Stata/clean_ASIF.do",
  "scripts/Stata/matchPK.do", "scripts/Stata/merge_tfp_ASIF_name.do",
  "scripts/R/industry_asif_activity_probe.R"))

# Reads only the keys, industry fields, activity slots and name. Retains no
# post-2002 firm records. No later industry code enters an evidence rule.
extract_file <- function(p) {
  h <- headers[[p]]
  mapping <- vapply(names(aliases), function(nm) {
    if (nm %in% names(h)) nm else if (aliases[[nm]] %in% names(h)) aliases[[nm]] else NA_character_
  }, character(1))
  fields <- unname(mapping[!is.na(mapping)])
  cache_path <- file.path(private_dir, paste0("asif_activity_", tools::file_path_sans_ext(basename(p)), ".rds"))
  if (file.exists(cache_path)) {
    cache <- readRDS(cache_path)
    if (identical(as.data.frame(cache$signature), as.data.frame(signature(p))) && identical(cache$fields, fields) &&
        identical(cache$target_codes, target_codes)) {
      message("Reusing validated selected-field cache: ", basename(p))
      return(cache)
    }
    stop("Existing private cache does not match the input/selection: ", cache_path,
      "; metadata=", paste(all.equal(as.data.frame(cache$signature), as.data.frame(signature(p))), collapse = ";"),
      "; fields=", identical(cache$fields, fields), "; scope=", identical(cache$target_codes, target_codes))
  }
  message("Reading selected activity fields: ", basename(p))
  x <- as.data.table(zap_labels(read_dta(p, col_select = all_of(fields))))
  setnames(x, fields, names(mapping)[!is.na(mapping)])
  x[, source_row := .I]
  for (nm in setdiff(names(aliases), names(x))) x[, (nm) := NA_character_]
  x[, year := as.integer(year)]
  x <- x[year %in% 1998:2002]
  x[, cic4_code := suppressWarnings(as.integer(cic4_code))]
  x[, ind4 := suppressWarnings(as.integer(ind4))]
  for (nm in c("firm_id", "gqid", "legal_id", "firm_name", "product1", "product2", "product3"))
    x[, (nm) := normal_text(get(nm))]
  availability <- rbindlist(lapply(c("firm_name", "product1", "product2", "product3"), function(nm)
    x[, .(rows = .N, nonblank_rows = sum(valid(get(nm)))), by = year][,
      `:=`(file = p, field = nm, field_present = !is.na(mapping[[nm]]))]))
  coverage <- x[, .(rows = .N, product1_nonblank = sum(valid(product1)),
    any_product_nonblank = sum(valid(product1) | valid(product2) | valid(product3)),
    extra_slots_only = sum(!valid(product1) & (valid(product2) | valid(product3))),
    firm_name_nonblank = sum(valid(firm_name))), by = .(year, cic4_code)]
  coverage[, file := p]
  # All early keys are unnecessary outside the suspect-code queue.
  selected <- x[cic4_code %in% target_codes]
  selected[, file := p]
  cache <- list(signature = signature(p), fields = fields, target_codes = target_codes,
    availability = availability, coverage = coverage, evidence = selected)
  saveRDS(cache, cache_path)
  rm(x); invisible(gc())
  cache
}
extracts <- setNames(lapply(read_files, extract_file), read_files)
export("field_nonblank_by_year", rbindlist(lapply(extracts, `[[`, "availability")))
all_coverage <- rbindlist(lapply(extracts, `[[`, "coverage"))
export("all_early_code_coverage", all_coverage)
export("suspect_code_coverage", all_coverage[cic4_code %in% target_codes])
stopifnot(identical(before, signature(files)),
  identical(source_hashes, tools::md5sum(names(source_hashes))))
export("input_file_inventory", before)
export("source_fingerprints", data.table(path = names(source_hashes), md5 = unname(source_hashes)))
if ("--scan-only" %in% commandArgs(trailingOnly = TRUE)) {
  message("Selected-field scan complete. Private evidence remains in Data/derived/industry_harmonization_work/.")
  quit(save = "no", status = 0L)
}

# No ambiguous duplicate is selected, even if its strings happen to be identical.
# Code is part of each key: these are exact same-year/same-source-code links,
# not a claim that a firm/year has only one observation in the whole file.
link_exact <- function(query, evidence, id) {
  key <- function(x) {
    k <- paste(x[[id]], x$year, x$cic4_code, sep = "\034")
    k[!valid(x[[id]]) | is.na(x$year) | is.na(x$cic4_code)] <- NA_character_
    k
  }
  qk <- key(query); ek <- key(evidence)
  counts <- data.table(link_key = ek, index = seq_len(nrow(evidence)))[!is.na(link_key),
    .(n = .N, index = if (.N == 1L) index else NA_integer_), by = link_key]
  j <- match(qk, counts$link_key)
  n <- counts$n[j]; n[is.na(n)] <- 0L
  index <- counts$index[j]
  data.table(n_matches = n, index = index,
    status = fifelse(is.na(qk), "invalid_key", fifelse(n == 0L, "no_exact_code_key",
      fifelse(n > 1L, "ambiguous_duplicate_key", "unique_exact_code_key"))))
}
same_text <- function(a, b) valid(a) & valid(b) & a == b
different_text <- function(a, b) valid(a) & valid(b) & a != b

# These are PROVISIONAL lexical screens, not an official correspondence table.
# Terms are documented explicitly and must be reviewed against the original
# classification by Main. No negation-of-keyword/default branch is permitted.
# A source label or a firm name alone is never a qualifying product hit.
lexicon <- rbindlist(list(
  data.table(source_code = 2423L, branch = c("sports_equipment", "recreation_boats"),
    sector = c(24L, 37L), candidates = c("2422", "3753"),
    positive = c("体育器材|运动器材|健身|体操|举重|哑铃|杠铃|球架|球网|篮板|乒乓|滑雪",
      "游艇|赛艇|皮划艇|划艇|运动船|娱乐船|帆船"), negative = ""),
  data.table(source_code = 2673L, branch = c("cork_products", "forest_chemicals"),
    sector = c(20L, 26L), candidates = c("2039", "2663"),
    positive = c("软木", "松香|松节油|松脂|樟脑|栲胶|木焦油|木醋|林产化工|林产化学"), negative = ""),
  data.table(source_code = 3349L, branch = c("nuclear_fuel", "non_nuclear_rare_metals"),
    sector = c(25L, 33L), candidates = c("2530", "3332;3339"),
    positive = c("核燃料|铀|钚", "稀土|稀有金属|钨|钼|钽|铌"), negative = ""),
  data.table(source_code = 3387L, branch = c("nuclear_fuel", "rare_metal_working"),
    sector = c(25L, 33L), candidates = c("2530", "3353"),
    positive = c("核燃料|铀|钚", "(?:稀土|稀有|钨|钼|钽|铌).*(?:材|丝|棒|板|带|管|箔|压延|加工)"), negative = ""),
  data.table(source_code = 3626L, branch = c("wood_processing_machinery", "forestry_machinery"),
    sector = 36L, candidates = c("3624", "3673"),
    positive = c("木工|木材加工|锯板|木材切削|木片机|胶合板设备|旋切机", "营林|采伐|伐木|油锯|链锯|集材|装木|割灌"), negative = ""),
  data.table(source_code = 4041L, branch = c("electric_wire_cable", "optical_fibre_cable"),
    sector = 39L, candidates = c("3931", "3932"),
    positive = c("电线|电缆", "光纤|光缆"), negative = c("光电缆", "")),
  # Main verified 4240 = 核辐射加工. Brushes belong to 4222, which is not
  # a listed 4391 branch; a brush string must NOT become evidence for 4240.
  data.table(source_code = 4391L, branch = c("boats_repair", "nuclear_radiation_processing"),
    sector = c(37L, 42L), candidates = c("3752;3755", "4240"),
    positive = c("船舶|造船|修船|拆船|木船|水泥船|玻璃钢船", "核辐射加工|辐照加工|辐射加工"), negative = ""),
  data.table(source_code = 4392L, branch = "coal_products", sector = 42L,
    candidates = "4230", positive = "蜂窝煤|煤球|型煤|煤饼|煤砖|民用煤|煤制品", negative = "")
))
lexicon[, screen_status := "provisional_activity_screen_not_adjudicated_assignment"]
export("candidate_activity_rules", lexicon)

screen <- function(d) {
  # Evaluate each field independently; unknown secondary content does not
  # prove agreement. Recognized conflicting sectors block the candidate.
  fields <- c("product1", "product2", "product3", "firm_name")
  hits <- rbindlist(lapply(seq_len(nrow(lexicon)), function(j) {
    rule <- lexicon[j]
    idx <- which(d$cic4_code == rule$source_code)
    rbindlist(lapply(fields, function(nm) {
      txt <- d[[nm]][idx]
      ok <- valid(txt) & grepl(rule$positive, txt, perl = TRUE)
      if (nzchar(rule$negative)) ok <- ok & !grepl(rule$negative, txt, perl = TRUE)
      if (!any(ok)) return(NULL)
      data.table(row_index = idx[which(ok)], field = nm, branch = rule$branch,
        sector = rule$sector, candidates = rule$candidates)
    }))
  }))
  if (!nrow(hits)) hits <- data.table(row_index = integer(), field = character(),
    branch = character(), sector = integer(), candidates = character())
  result <- data.table(row_index = seq_len(nrow(d)))
  for (kind in c("primary", "secondary", "name", "activity")) {
    field_set <- switch(kind, primary = "product1", secondary = c("product2", "product3"),
      name = "firm_name", activity = c("product1", "product2", "product3"))
    h <- hits[field %in% field_set, .(sectors = paste(sort(unique(sector)), collapse = ";"),
      n_sectors = uniqueN(sector), branches = uniqueN(branch)), by = row_index]
    setnames(h, c("sectors", "n_sectors", "branches"), paste0(kind, c("_sectors", "_n", "_branches")))
    result <- merge(result, h, by = "row_index", all.x = TRUE, sort = FALSE)
  }
  setorder(result, row_index)
  for (nm in grep("_n$|_branches$", names(result), value = TRUE)) set(result, which(is.na(result[[nm]])), nm, 0L)
  result[, primary_present := valid(d$product1)]
  result[, category_label_repeat := same_text(d$product1, normal_text(d$cic4_name))]
  result[, unclassified_secondary := FALSE]
  for (slot in c("product2", "product3")) {
    covered <- hits[field == slot, unique(row_index)]
    result[, unclassified_secondary := unclassified_secondary |
      (valid(d[[slot]]) & !same_text(d[[slot]], d$product1) & !row_index %in% covered)]
  }
  result[, excluded_context := valid(d$product1) &
    grepl("经销|批发|零售|贸易|不生产|停止生产|非生产", d$product1)]
  result[, name_conflict := name_n > 0L & primary_n == 1L & name_sectors != primary_sectors]
  result[, text_screen_status := fcase(
    excluded_context, "review_nonproduction_context",
    activity_n > 1L, "conflicting_product_sectors",
    name_conflict, "review_name_product_disagreement",
    category_label_repeat, "industry_label_repeat_not_independent_activity",
    primary_n == 1L & unclassified_secondary, "review_unclassified_secondary_activity",
    primary_n == 1L, "primary_sector_candidate",
    secondary_n > 0L, "secondary_only_not_principal_proof",
    name_n > 0L, "name_only_not_activity_proof",
    !primary_present, "missing_primary_activity",
    default = "no_specific_primary_signal")]
  result[, candidate_sector := fifelse(text_screen_status == "primary_sector_candidate",
    suppressWarnings(as.integer(primary_sectors)), NA_integer_)]
  result[, four_digit_text_candidate := text_screen_status == "primary_sector_candidate" &
    primary_branches == 1L & activity_branches == 1L]
  # A branch can itself contain multiple possible four-digit destinations.
  one <- hits[field == "product1", .(n_candidates = uniqueN(unlist(strsplit(candidates, ";", fixed = TRUE)))), by = row_index]
  result <- merge(result, one, by = "row_index", all.x = TRUE, sort = FALSE)
  result[, four_digit_text_candidate := four_digit_text_candidate & !is.na(n_candidates) & n_candidates == 1L]
  setorder(result, row_index)
  list(summary = result, hits = hits)
}

# Guard tests exercise evidence failure modes, not a reimplementation of a
# correction. They use invented strings/keys and do not print private records.
fixture <- data.table(cic4_code = c(2673L, 2673L, 2673L, 2673L, 3349L, 4392L, 2673L, 2673L),
  product1 = c(NA, "松香", "软木", "松香", "稀土金属", "其他产品", "林产化学产品制造", "松香"),
  product2 = c(NA, "软木", NA, "樟脑", NA, NA, NA, "未识别副业"), product3 = NA_character_,
  firm_name = c("软木", rep("测试", 7)),
  cic4_name = c(rep("测试行业", 6), "林产化学产品制造", "测试行业"))
guard <- screen(fixture)$summary
stopifnot(is.na(guard$candidate_sector[1]), is.na(guard$candidate_sector[2]),
  guard$candidate_sector[3] == 20L, guard$candidate_sector[4] == 26L,
  guard$candidate_sector[5] == 33L, !guard$four_digit_text_candidate[5],
  is.na(guard$candidate_sector[6]), is.na(guard$candidate_sector[7]),
  is.na(guard$candidate_sector[8]))
unknown_fixture <- copy(fixture[6])
unknown_fixture[, `:=`(cic4_code = 4160L, firm_name = "测试")]
stopifnot(is.na(screen(unknown_fixture)$summary$candidate_sector))
brush_fixture <- copy(unknown_fixture)
brush_fixture[, `:=`(cic4_code = 4391L, product1 = "毛刷", cic4_name = "测试行业")]
stopifnot(is.na(screen(brush_fixture)$summary$candidate_sector))
radiation_fixture <- copy(brush_fixture)
radiation_fixture[, product1 := "核辐射加工"]
stopifnot(screen(radiation_fixture)$hits[field == "product1", candidates] == "4240")
fake_query <- data.table(firm_id = c("A", "B", NA_character_), year = 2002L, cic4_code = 2673L)
fake_evidence <- data.table(firm_id = c("A", "A", "B"), year = c(2002L, 2002L, 2003L), cic4_code = 2673L)
guard_link <- link_exact(fake_query, fake_evidence, "firm_id")
stopifnot(identical(guard_link$status, c("ambiguous_duplicate_key", "no_exact_code_key", "invalid_key")),
  all(is.na(guard_link$index)))
export("guard_checks", data.table(check = c("name_only_rejected", "conflicting_products_rejected",
  "same_sector_specific_products_allowed", "multiple_four_digit_branches_remain_unresolved",
  "no_absence_based_default", "industry_label_repeat_rejected", "unknown_secondary_blocks",
  "no_keyword_case_supported", "duplicate_link_rejected", "later_year_link_rejected", "missing_id_rejected"),
  passed = TRUE))
export("semantic_guard_checks", data.table(check = c("brushes_not_4391_to_4240_evidence",
  "explicit_nuclear_radiation_processing_matches_provisional_4240"), passed = TRUE))

raw <- copy(extracts[["Data/ASIFtfp9809_raw.dta"]]$evidence)
annual_m <- rbindlist(lapply(extracts[grepl("/m[0-9]", names(extracts))], `[[`, "evidence"))
annual_gq <- rbindlist(lapply(extracts[grepl("/gq[0-9]", names(extracts))], `[[`, "evidence"))
raw[, probe_row := .I]
m_link <- link_exact(raw, annual_m, "gqid")
g_link <- link_exact(raw, annual_gq, "firm_id")
raw[, `:=`(annual_m_status = m_link$status, annual_gq_status = g_link$status,
  annual_m_row = annual_m$source_row[m_link$index], annual_gq_row = annual_gq$source_row[g_link$index])]
raw[, `:=`(m_name_same = same_text(firm_name, annual_m$firm_name[m_link$index]),
  m_name_conflict = different_text(firm_name, annual_m$firm_name[m_link$index]),
  m_product1_same = same_text(product1, annual_m$product1[m_link$index]),
  gq_product1_same = same_text(product1, annual_gq$product1[g_link$index]),
  m_product1_conflict = different_text(product1, annual_m$product1[m_link$index]),
  gq_product1_conflict = different_text(product1, annual_gq$product1[g_link$index]))]
raw[, annual_primary_corroborated :=
  ((m_name_same & m_product1_same) | gq_product1_same) &
  !m_name_conflict & !m_product1_conflict & !gq_product1_conflict]
for (slot in c("product2", "product3")) {
  raw[, (paste0(slot, "_m_conflict")) := different_text(get(slot), annual_m[[slot]][m_link$index])]
  raw[, (paste0(slot, "_gq_conflict")) := different_text(get(slot), annual_gq[[slot]][g_link$index])]
}
raw[, any_secondary_source_conflict := product2_m_conflict | product3_m_conflict |
  product2_gq_conflict | product3_gq_conflict]
raw_screen <- screen(raw)
raw <- cbind(raw, raw_screen$summary[, !"row_index"])
raw[, annual_text_candidate := text_screen_status == "primary_sector_candidate" &
  annual_primary_corroborated & !any_secondary_source_conflict]
raw[, raw_key_unique := .N == 1L, by = .(firm_id, year, cic4_code, gqid)]
raw[, review_candidate := annual_text_candidate & raw_key_unique]
saveRDS(list(rows = raw, hits = raw_screen$hits, m_links = m_link, gq_links = g_link),
  file.path(private_dir, "asif_activity_ancestor_evidence.rds"))

clean <- copy(extracts[["Data/ASIF0109.dta"]]$evidence)
stopifnot(!anyDuplicated(clean[, .(firm_id, year)]))
# Require the cleaner's preserved gqid as well as firm, year and source code.
join_key <- function(x) paste(x$firm_id, x$gqid, sep = "\035")
clean[, exact_id := fifelse(valid(firm_id) & valid(gqid), join_key(clean), NA_character_)]
raw[, exact_id := fifelse(valid(firm_id) & valid(gqid), join_key(raw), NA_character_)]
ancestor_link <- link_exact(clean, raw, "exact_id")
idx <- ancestor_link$index
clean[, `:=`(ancestor_status = ancestor_link$status, ancestor_probe_row = raw$probe_row[idx],
  primary_ancestor_same = same_text(product1, raw$product1[idx]),
  name_ancestor_same = same_text(firm_name, raw$firm_name[idx]),
  primary_ancestor_conflict = different_text(product1, raw$product1[idx]))]
for (nm in c("product2", "product3", "annual_primary_corroborated", "any_secondary_source_conflict",
  "annual_m_status", "annual_gq_status", "m_name_same", "m_product1_same", "gq_product1_same"))
  clean[, (nm) := raw[[nm]][idx]]
clean_screen <- screen(clean)
clean <- cbind(clean, clean_screen$summary[, !"row_index"])
clean[, review_candidate := text_screen_status == "primary_sector_candidate" &
  ancestor_status == "unique_exact_code_key" & primary_ancestor_same & name_ancestor_same &
  annual_primary_corroborated %in% TRUE & !any_secondary_source_conflict %in% TRUE]
saveRDS(list(rows = clean, hits = clean_screen$hits, ancestor_links = ancestor_link),
  file.path(private_dir, "asif_activity_cleaned_evidence.rds"))

summarize <- function(d, scope) {
  x <- merge(d, rule_summary[, .(source_code, n_sectors, destinations, destination_sectors,
    destination_cross_sector_split)], by.x = "cic4_code", by.y = "source_code", all.x = TRUE, sort = FALSE)
  x[, scope_name := scope]
  export(paste0(scope, "_by_code_year"), x[, .(rows = .N,
    firms = uniqueN(firm_id[valid(firm_id)]),
    product1_nonblank = sum(valid(product1)), product2_nonblank = sum(valid(product2)),
    product3_nonblank = sum(valid(product3)),
    all_activity_missing = sum(!valid(product1) & !valid(product2) & !valid(product3)),
    annual_primary_corroborated = sum(annual_primary_corroborated %in% TRUE),
    primary_text_candidates = sum(text_screen_status == "primary_sector_candidate"),
    review_candidates = sum(review_candidate),
    four_digit_text_candidates = sum(review_candidate & four_digit_text_candidate),
    same_sector_concordance_candidates = if (n_sectors[1] == 1L) .N else 0L,
    cross_sector_review_candidates = sum(review_candidate & n_sectors > 1L),
    cross_sector_unresolved = sum(!review_candidate & n_sectors > 1L),
    four_digit_unresolved_by_text = sum(!(review_candidate & four_digit_text_candidate))),
    by = .(cic4_code, year, destinations, destination_sectors)][order(cic4_code, year)])
  export(paste0(scope, "_screen_status"), x[, .(rows = .N),
    by = .(cic4_code, year, text_screen_status, review_candidate)])
  export(paste0(scope, "_candidate_sectors"), x[review_candidate == TRUE,
    .(rows = .N, firms = uniqueN(firm_id[valid(firm_id)])), by = .(cic4_code, year, candidate_sector)])
  export(paste0(scope, "_linkage"), x[, .(rows = .N), by = .(year, cic4_code,
    annual_m_status, annual_gq_status, m_name_same, m_product1_same, gq_product1_same,
    annual_primary_corroborated, any_secondary_source_conflict)])
}
summarize(raw, "ancestor_1998_2002")
summarize(clean, "cleaned_2001_2002")
for (scope in c("ancestor_1998_2002", "cleaned_2001_2002")) {
  d <- if (scope == "ancestor_1998_2002") raw else clean
  h <- if (scope == "ancestor_1998_2002") raw_screen$hits else clean_screen$hits
  accepted <- which(d$review_candidate & d$four_digit_text_candidate)
  detail <- copy(h[field == "product1" & row_index %in% accepted])
  detail[, `:=`(cic4_code = d$cic4_code[row_index], year = d$year[row_index])]
  stopifnot(!anyDuplicated(detail$row_index), nrow(detail) == length(accepted))
  export(paste0(scope, "_four_digit_candidates"), detail[, .(rows = .N),
    by = .(cic4_code, year, branch, candidates, sector)])
}
for (scope in c("ancestor_1998_2002", "cleaned_2001_2002")) {
  yearly <- fread(file.path(out_dir, paste0(scope, "_by_code_year.csv")))
  columns <- setdiff(names(yearly), c("year", "firms", "cic4_code", "destinations", "destination_sectors"))
  pooled <- yearly[, lapply(.SD, sum), by = .(cic4_code, destinations, destination_sectors), .SDcols = columns]
  pooled <- merge(rule_summary[in_probe == TRUE, .(cic4_code = source_code, destinations, destination_sectors)],
    pooled, by = c("cic4_code", "destinations", "destination_sectors"), all.x = TRUE)
  for (nm in columns) pooled[is.na(get(nm)), (nm) := 0L]
  export(paste0(scope, "_pooled"), pooled[order(cic4_code)])
}
export("cleaned_ancestor_linkage", clean[, .(rows = .N), by = .(year, cic4_code,
  ancestor_status, primary_ancestor_same, primary_ancestor_conflict, name_ancestor_same)])
export("cleaned_saved_destination_exposure", clean[, .(rows = .N),
  by = .(year, cic4_code, ind4, text_screen_status, review_candidate, candidate_sector)])

# Explicit zero counts keep codes absent from the cleaned panel visible.
scope_totals <- rbindlist(lapply(list(ancestor_1998_2002 = raw, cleaned_2001_2002 = clean),
  function(d) d[, .(rows = .N, unique_firms = uniqueN(firm_id[valid(firm_id)]),
    review_candidates = sum(review_candidate)), by = cic4_code]), idcol = "scope")
scope_totals <- merge(CJ(scope = c("ancestor_1998_2002", "cleaned_2001_2002"),
  cic4_code = target_codes), scope_totals, by = c("scope", "cic4_code"), all.x = TRUE)
for (nm in c("rows", "unique_firms", "review_candidates")) scope_totals[is.na(get(nm)), (nm) := 0L]
export("scope_totals", scope_totals)
overview <- rbindlist(lapply(list(ancestor_1998_2002 = raw, cleaned_2001_2002 = clean), function(d) {
  sectors <- rule_summary$n_sectors[match(d$cic4_code, rule_summary$source_code)]
  data.table(rows = nrow(d), unique_firms = uniqueN(d$firm_id[valid(d$firm_id)]),
    product1_nonblank = sum(valid(d$product1)), product2_nonblank = sum(valid(d$product2)),
    product3_nonblank = sum(valid(d$product3)),
    any_secondary_nonblank = sum(valid(d$product2) | valid(d$product3)),
    secondary_only = sum(!valid(d$product1) & (valid(d$product2) | valid(d$product3))),
    annual_m_unique = sum(d$annual_m_status == "unique_exact_code_key"),
    annual_gq_unique = sum(d$annual_gq_status == "unique_exact_code_key"),
    annual_primary_corroborated = sum(d$annual_primary_corroborated %in% TRUE),
    secondary_source_conflicts = sum(d$any_secondary_source_conflict %in% TRUE),
    same_sector_concordance_candidates = sum(sectors == 1L),
    cross_sector_rows = sum(sectors > 1L),
    cross_sector_review_candidates = sum(sectors > 1L & d$review_candidate),
    cross_sector_unresolved_by_screen = sum(sectors > 1L & !d$review_candidate),
    four_digit_review_candidates = sum(d$review_candidate & d$four_digit_text_candidate),
    adopted_assignments = 0L)
}), idcol = "scope")
export("overview", overview)
export("cross_sector_unresolved_reasons", rbindlist(lapply(
  list(ancestor_1998_2002 = raw, cleaned_2001_2002 = clean), function(d) {
    cross_codes <- rule_summary[destination_cross_sector_split == TRUE, source_code]
    d[cic4_code %in% cross_codes & !review_candidate, .(rows = .N),
      by = .(cic4_code, text_screen_status, annual_primary_corroborated,
        any_secondary_source_conflict)]
  }), idcol = "scope"))
export("screen_coverage", rule_summary[in_probe == TRUE,
  .(source_code, activity_screen_defined = source_code %in% lexicon$source_code,
    destination_cross_sector_split, candidate_only = TRUE)])

# Main's later semantic queue is separate from the original split inventory.
# Supply the fixed cleaned-base evidence for these codes; do not replay raw
# cleaning or infer the unresolved official/material-specific correspondence.
semantic_codes <- c(3420L, 3563L)
semantic_path <- file.path(private_dir, "asif_activity_semantic_queue.rds")
semantic_fields <- c("firm_id", "gqid", "year", "firm_name", "product1",
  "cic4_code", "cic4_name", "ind4")
if (file.exists(semantic_path)) {
  semantic <- readRDS(semantic_path)
  stopifnot(identical(as.data.frame(semantic$signature), as.data.frame(signature("Data/ASIF0109.dta"))),
    identical(semantic$fields, semantic_fields), identical(semantic$codes, semantic_codes))
} else {
  s <- as.data.table(zap_labels(read_dta("Data/ASIF0109.dta", col_select = all_of(semantic_fields))))
  s[, source_row := .I]
  s <- s[year %in% 2001:2002 & cic4_code %in% semantic_codes]
  for (nm in c("firm_name", "product1")) s[, (nm) := normal_text(get(nm))]
  s[, `:=`(candidate_sector = NA_integer_,
    unresolved_reason = fifelse(cic4_code == 3420L, "official_heading_transfer_semantics_pending",
      "metal_vs_nonmetal_material_correspondence_pending"))]
  semantic <- list(signature = signature("Data/ASIF0109.dta"), fields = semantic_fields,
    codes = semantic_codes, rows = s)
  saveRDS(semantic, semantic_path)
}
export("supplemental_semantic_queue", semantic$rows[, .(rows = .N,
  product1_nonblank = sum(valid(product1)), firm_name_nonblank = sum(valid(firm_name)),
  unresolved = .N), by = .(cic4_code, year, unresolved_reason)])

# Private preparation for Main's explicitly requested proposed adjudication.
# Only the fixed cleaned-base row index/keys and contemporaneous activity text
# are used. The source/saved code is never carried forward from a later year.
decision_codes <- c(2423L, 2673L, 3349L, 3387L, 4391L)
decision_rows <- copy(clean[cic4_code %in% decision_codes])
extra_3782_path <- file.path(private_dir, "asif_activity_3782_cleaned.rds")
if (file.exists(extra_3782_path)) {
  extra_3782 <- readRDS(extra_3782_path)
  stopifnot(identical(as.data.frame(extra_3782$signature), as.data.frame(signature("Data/ASIF0109.dta"))))
} else {
  e <- as.data.table(zap_labels(read_dta("Data/ASIF0109.dta", col_select = all_of(semantic_fields))))
  e[, source_row := .I]
  e <- e[year %in% 2001:2002 & cic4_code == 3782L]
  e[, product1 := normal_text(product1)]
  e[, `:=`(product2 = NA_character_, product3 = NA_character_, review_candidate = FALSE,
    secondary_evidence_available = FALSE)]
  extra_3782 <- list(signature = signature("Data/ASIF0109.dta"), rows = e)
  saveRDS(extra_3782, extra_3782_path)
}
decision_rows[, secondary_evidence_available := TRUE]
decision_rows <- rbindlist(list(decision_rows, extra_3782$rows), fill = TRUE)
if ("--review-unique" %in% commandArgs(trailingOnly = TRUE)) {
  review <- decision_rows[, .(rows = .N, screened_candidates = sum(review_candidate),
    secondary2 = paste(sort(unique(product2[valid(product2)])), collapse = " / "),
    secondary3 = paste(sort(unique(product3[valid(product3)])), collapse = " / ")),
    by = .(source_code = cic4_code, product1)][order(source_code, product1)]
  saveRDS(review, file.path(private_dir, "asif_activity_unique_product_review.rds"))
  # Aggregate product strings only: never firm IDs, firm names or source-row IDs.
  fwrite(review, file = "", sep = "\t")
}

# Manual review of the unique contemporaneous product1 strings in the fixed
# 2026-10-24 source snapshot informed these deliberately bounded patterns.
# This is a separate PROPOSAL, not promotion of the earlier lexical screen.
# Non-nuclear rare-metal material can support sector 33 under source-code
# context; it does not by itself establish smelting/rolling at four digits.
manual_rules <- rbindlist(list(
  data.table(source_code = 2423L, rule_id = c("M2423_specific_sports", "M2423_recreation_boat"),
    sector = c(24L, 37L), four = c(NA_integer_, 3753L),
    positive = c("乒乓|健身|健腹|台球|撞球|桌球|杠铃|棒球|球拍|壁拍|冲浪板|滑水板|滑雪板|溜冰鞋|排轮冰鞋|竹剑|羽毛球|跑步机|运动护具|运动滑板|高尔夫球",
      "游艇|赛艇|皮划艇|划艇|运动船|娱乐船|帆船"), negative = ""),
  data.table(source_code = 2673L, rule_id = c("M2673_cork", "M2673_forest_chemical", "M2673_activated_carbon_sector_only"),
    sector = c(20L, 26L, 26L), four = c(2039L, NA_integer_, NA_integer_),
    positive = c("软木", "松香|松脂|松节油|松油醇|松焦油|栲胶", "活性炭|活性碳"), negative = ""),
  data.table(source_code = 3349L, rule_id = "M3349_non_nuclear_metal_sector_only",
    sector = 33L, four = NA_integer_,
    positive = "稀土|氧化钇|氧化钕|氧化铈|金属钕|金属锂|锗锭|金属硅",
    negative = "精矿|永磁|磁体|抛光|钕铁硼|冶炼业"),
  data.table(source_code = 3387L, rule_id = "M3387_non_nuclear_metal_sector_only",
    sector = 33L, four = NA_integer_,
    positive = "稀土|氧化钇|钨丝|钼|钛铸件|贵金属",
    negative = "磁体|永磁|压延加工$"),
  data.table(source_code = 4391L, rule_id = c("M4391_ship_dismantling", "M4391_nuclear_radiation"),
    sector = c(37L, 42L), four = c(3755L, 4240L),
    positive = c("^拆船$|[（(]拆船[)）]|船舶修理|修船", "核辐射加工|辐照加工|辐射加工"),
    negative = "")
))
export("manual_proposal_rules", manual_rules)

manual_secondary <- function(code, txt, sector) {
  if (!valid(txt)) return("absent")
  if (code == 2423L) {
    sports <- "乒乓|健身|健腹|球拍|网拍|羽拍|壁拍|羽球拍|球台|球桌|台球|撞球|杠铃|铃片|棒球|垒球|曲棍球|足球|高尔夫球|滑雪|羽毛球|武道|竹剑|举重床|跳床|运动护|划船器|滑板车|雪鞋固定器|滑水板|冲浪板"
    if (sector == 24L && grepl(sports, txt)) return("same_sector_signal")
    if (sector == 37L && grepl("艇|运动船|娱乐船|帆船", txt)) return("same_sector_signal")
    if (grepl("船|艇|鞋帽服装|运动包袋|服装|自行车架|车架|电池|密封件|便器盖|家具|茶几|铁管", txt)) return("competing_secondary_signal")
  }
  if (code == 2673L) {
    if (sector == 20L && grepl("软木", txt)) return("same_sector_signal")
    if (sector == 26L && grepl("松香|松脂|松节油|松油醇|樟脑|栲胶|单宁酸|施胶剂|塔尔油|活性炭|活性碳", txt)) return("same_sector_signal")
    if (grepl("木材|胶合板|木地板|软木|饮料|钢圈|再生胶", txt)) return("competing_secondary_signal")
  }
  if (code %in% c(3349L, 3387L)) {
    if (grepl("耐火|打火石|磁体|永磁|荣光|荧光|仲钨酸铵|灯丝", txt)) return("competing_or_process_ambiguous_secondary")
    if (grepl("稀土|金属钕|金属锂|氧化钕|氧化钇|氧化铈|氧化镝|氧化铽|钐|铕|钆|钨丝|钼|锗锭|锗片|高纯铟", txt)) return("same_sector_signal")
  }
  if (code == 4391L && sector == 37L && grepl("拆船|船舶修理|修船", txt)) return("same_sector_signal")
  if (code == 4391L && sector == 42L && grepl("核辐射加工|辐照加工|辐射加工", txt)) return("same_sector_signal")
  "unclassified_secondary"
}

proposed <- decision_rows[, .(source_row, firm_id, year, source_code = as.integer(cic4_code),
  proposed_cic2 = NA_integer_, proposed_cic4 = NA_integer_,
  evidence_text = product1, rule_id = NA_character_, evidence_file = "Data/ASIF0109.dta",
  secondary_product2 = product2, secondary_product3 = product3,
  secondary_evidence_available, annual_primary_corroborated,
  any_secondary_source_conflict,
  primary_industry_label_repeat = same_text(product1, normal_text(cic4_name)))]
proposed[, `:=`(evidence_year = as.integer(year), matched_text = NA_character_,
  match_ref = paste0("Data/ASIF0109.dta#source_row=", source_row, ";field=product1"),
  secondary_evidence_file = fifelse(secondary_evidence_available,
    "Data/ASIFtfp9809_raw.dta", NA_character_),
  secondary2_flag = "not_evaluated", secondary3_flag = "not_evaluated",
  competing_secondary_evidence = FALSE, unclassified_secondary_evidence = FALSE,
  proposed_status = "unsupported_NA", unresolved_reason = "no_specific_reviewed_product_rule")]
for (i in seq_len(nrow(proposed))) {
  p <- proposed[i]
  if (p$source_code == 3782L) {
    proposed[i, unresolved_reason := "repair_type_or_manufacturing_scope_not_proven_secondary_not_recovered"]
    next
  }
  if (!valid(p$evidence_text)) {
    proposed[i, unresolved_reason := "missing_contemporaneous_product1"]
    next
  }
  rr <- manual_rules[source_code == p$source_code]
  ok <- vapply(seq_len(nrow(rr)), function(j)
    grepl(rr$positive[j], p$evidence_text, perl = TRUE) &&
      (!nzchar(rr$negative[j]) || !grepl(rr$negative[j], p$evidence_text, perl = TRUE)), logical(1))
  hit <- rr[ok]
  if (!nrow(hit)) next
  proposed[i, `:=`(rule_id = paste(hit$rule_id, collapse = ";"),
    matched_text = paste(vapply(hit$positive, function(rx)
      regmatches(p$evidence_text, regexpr(rx, p$evidence_text, perl = TRUE)), character(1)), collapse = ";"))]
  if (uniqueN(hit$sector) != 1L || nrow(hit) != 1L) {
    proposed[i, unresolved_reason := "competing_or_multiple_primary_rules"]
    next
  }
  sector <- hit$sector[1L]
  secondary_flags <- vapply(c(p$secondary_product2, p$secondary_product3), function(t) {
    if (same_text(t, p$evidence_text)) "same_primary_text" else manual_secondary(p$source_code, t, sector)
  }, character(1))
  competing <- any(grepl("competing", secondary_flags))
  unknown <- any(secondary_flags == "unclassified_secondary")
  proposed[i, `:=`(secondary2_flag = secondary_flags[1L], secondary3_flag = secondary_flags[2L],
    competing_secondary_evidence = competing, unclassified_secondary_evidence = unknown)]
  reason <- if (p$primary_industry_label_repeat) "source_industry_label_repeated" else
    if (p$source_code == 2423L && grepl("铸件", p$evidence_text)) "casting_vs_equipment_manufacture_not_proven" else
    if (p$source_code == 2673L && grepl("软木橡胶制品", p$evidence_text)) "mixed_cork_rubber_material_classification_not_proven" else
    if (!isTRUE(p$annual_primary_corroborated)) "same_year_annual_primary_not_corroborated" else
    if (isTRUE(p$any_secondary_source_conflict)) "annual_secondary_text_conflict" else
    if (competing) "competing_or_process_ambiguous_secondary" else
    if (unknown) "unclassified_secondary_activity" else NA_character_
  if (!is.na(reason)) {
    proposed[i, unresolved_reason := reason]
    next
  }
  four <- hit$four[1L]
  proposed[i, `:=`(proposed_cic2 = sector, proposed_cic4 = four,
    proposed_status = "PROPOSED_MAIN_VALIDATION_REQUIRED", unresolved_reason = NA_character_)]
}
ancestor_index <- match(decision_rows$ancestor_probe_row, raw$probe_row)
proposed[, `:=`(annual_m_evidence_file = fifelse(secondary_evidence_available,
  paste0("Data/m", year, ".dta"), NA_character_),
  annual_m_source_row = raw$annual_m_row[ancestor_index],
  annual_gq_evidence_file = fifelse(secondary_evidence_available,
    paste0("Data/gq", year, ".dta"), NA_character_),
  annual_gq_source_row = raw$annual_gq_row[ancestor_index],
  manual_review_date = "2026-10-24",
  manual_review_basis = "Unique same-year product1 strings read locally; no outcomes or subsequent-year codes used")]
stopifnot(!anyDuplicated(proposed$source_row), all(proposed$year %in% 2001:2002),
  all(is.na(proposed$proposed_cic4) | proposed$proposed_cic4 %/% 100L == proposed$proposed_cic2),
  !any(!is.na(proposed$proposed_cic2) & (proposed$competing_secondary_evidence |
    proposed$unclassified_secondary_evidence | proposed$primary_industry_label_repeat)),
  all(is.na(proposed[source_code == 3782L, proposed_cic2])),
  !any(proposed$source_code == 4391L & grepl("刷", proposed$evidence_text) &
    !is.na(proposed$proposed_cic4) & proposed$proposed_cic4 == 4240L))
setorder(proposed, source_row)
manual_exclusions <- proposed[evidence_text %in% c("健身器铸件", "软木橡胶制品")]
stopifnot(nrow(manual_exclusions) == 3L,
  all(is.na(manual_exclusions$proposed_cic2)), all(is.na(manual_exclusions$proposed_cic4)),
  all(!is.na(manual_exclusions$unresolved_reason)),
  all(is.na(proposed[source_code %in% c(3349L, 3387L) |
    (source_code == 2673L & proposed_cic2 == 26L), proposed_cic4])),
  nrow(proposed) == 930L, sum(!is.na(proposed$proposed_cic2)) == 253L,
  sum(!is.na(proposed$proposed_cic4)) == 8L,
  all(proposed[!is.na(proposed_cic2), annual_primary_corroborated]),
  all(proposed[!is.na(proposed_cic2), secondary_evidence_available]),
  !any(proposed[!is.na(proposed_cic2), any_secondary_source_conflict]),
  identical(before, signature(files)),
  identical(source_hashes, tools::md5sum(names(source_hashes))))
principal_activity_assumption <- paste(
  "Operational assumption: product1 (主要业务活动或主要产品1) describes principal activity.",
  "No inspected header or assembly/cleaning script documents a value-added ranking of slots 1-3.",
  "This is not a certified ranking; competing, process-ambiguous or unclassified secondary activity",
  "and same-year source disagreement block a proposal. Missing secondary text is not proof of absence.")
attr(proposed, "status") <- "PROPOSED ONLY: Main must validate concordance, vintage and semantics; no assignments applied."
attr(proposed, "input_signature") <- as.data.frame(signature("Data/ASIF0109.dta"))
attr(proposed, "principal_activity_assumption") <- principal_activity_assumption
attr(proposed, "finalized_proposal") <- TRUE
attr(proposed, "finalized_date") <- "2026-10-24"
proposed_path <- file.path(private_dir, "asif_activity_proposed_decisions.rds")
if (file.exists(proposed_path) && isTRUE(attr(readRDS(proposed_path), "finalized_proposal"))) {
  previous_proposal <- readRDS(proposed_path)
  if (!identical(lapply(previous_proposal, identity), lapply(proposed, identity)) ||
      !identical(attr(previous_proposal, "input_signature"), attr(proposed, "input_signature")) ||
      !identical(attr(previous_proposal, "principal_activity_assumption"), principal_activity_assumption)) {
    stop("Finalized proposed decisions differ: existing private RDS preserved; explicit re-review required.")
  }
  message("Finalized proposed RDS verified identical; existing file bytes preserved.")
} else {
  saveRDS(proposed, proposed_path)
}
export("proposed_artifact_fingerprint", data.table(path = proposed_path,
  md5 = unname(tools::md5sum(proposed_path)), bytes = file.info(proposed_path)$size,
  finalized_proposal = TRUE, applied_assignments = 0L))
export("proposed_decision_summary", proposed[, .(rows = .N,
  proposed_two_digit = sum(!is.na(proposed_cic2)), proposed_four_digit = sum(!is.na(proposed_cic4)),
  unresolved_two_digit = sum(is.na(proposed_cic2)),
  competing_secondary = sum(competing_secondary_evidence),
  unclassified_secondary = sum(unclassified_secondary_evidence)), by = source_code][order(source_code)])
export("proposed_decision_destinations", proposed[!is.na(proposed_cic2), .(rows = .N),
  by = .(source_code, proposed_cic2, proposed_cic4, rule_id)])
export("proposed_decision_unresolved", proposed[is.na(proposed_cic2), .(rows = .N),
  by = .(source_code, unresolved_reason)])
export("manual_review_coverage", proposed[, .(rows = .N,
  unique_nonblank_product1 = uniqueN(evidence_text[valid(evidence_text)]),
  missing_product1 = sum(!valid(evidence_text))), by = source_code][order(source_code)])
if ("--review-proposed" %in% commandArgs(trailingOnly = TRUE)) {
  fwrite(proposed[!is.na(rule_id), .(rows = .N), by = .(source_code, evidence_text,
    proposed_cic2, proposed_cic4, unresolved_reason)][order(source_code, evidence_text)], file = "", sep = "\t")
}
stopifnot(identical(before, signature(files)),
  identical(source_hashes, tools::md5sum(names(source_hashes))),
  all(clean$year %in% 2001:2002), all(raw$year %in% 1998:2002),
  all(lexicon$source_code %in% target_codes),
  all(is.na(clean$candidate_sector) | clean$candidate_sector %in% 13:43))
saveRDS(list(scope = target_codes, lexicon = lexicon, inputs = before,
  source_hashes = source_hashes, session = sessionInfo(),
  principal_activity_assumption = principal_activity_assumption,
  ordering_documentation_found_in_inspected_material = FALSE,
  ordering_documentation_scope = "DTA headers and local ASIF assembly/cleaning scripts; no survey instruction manual establishing value-added ordering inspected",
  secondary_evidence_gate = "Competing, process-ambiguous or unclassified secondary activities and same-year source conflicts block proposals; absent slots do not certify exclusivity",
  proposed_artifact = proposed_path, proposed_md5 = unname(tools::md5sum(proposed_path)),
  finalized_proposal = TRUE, applied_assignments = 0L,
  qualification = "Provisional screens only; official definitions, vintage and completeness require Main validation. No assignments changed."),
  file.path(out_dir, "probe_manifest.rds"))
message("Bounded ASIF activity probe complete: aggregates public, row-level evidence private; no assignments changed.")
