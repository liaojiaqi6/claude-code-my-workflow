# Audit the Liao and Zhang author-supplied employment inputs and their overlap
# with previously reconstructed industry flags, provincial targets and counts.
# Run from the repository root after copying the unmodified package and manifest.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(jsonlite)
})
setDTthreads(4L)

run <- "output/liao_zhang_author_20261127"
source_dir <- file.path(run, "source")
out <- file.path(run, "audit")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
published <- "output/liao_zhang_2024_reconstruction_20261127/preflight/provincial_targets.csv"
previous <- "output/liao_zhang_2024_employment_run"

fields <- c("firm_id", "year", "prov", "cic2", "employment", "setup_year", "setup", "age",
            "year_min", "year_max", "t", "t1", "t2", "output", "employment_decile",
            "output_decile", "age_decile")
panel <- as.data.table(read_dta(file.path(source_dir, "Data/ASIF0109.dta"),
                                col_select = all_of(fields)))
stopifnot(!anyDuplicated(panel, by = c("firm_id", "year")), setequal(panel$year, 2001:2009))
history <- panel[, .(observed = .N, first = min(year), last = max(year),
                      divisions = uniqueN(cic2), provinces = uniqueN(prov),
                      recorded_first = uniqueN(year_min) == 1L && year_min[1L] == min(year),
                      recorded_last = uniqueN(year_max) == 1L && year_max[1L] == max(year),
                      stored_count = all(t == .N & t1 == .N & t2 == 0)), by = firm_id]
stopifnot(all(history$recorded_first), all(history$recorded_last), all(history$stored_count),
          all(history$first <= 2004 & history$last >= 2007 & history$observed >= 4),
          all(history$last - history$first + 1 == history$observed),
          all(history$divisions == 1L))
base <- panel[year == 2005]
deciles <- rbindlist(lapply(c("employment", "output", "age"), function(v) {
  breaks <- quantile(base[[v]], 1:9 / 10, type = 2, names = FALSE, na.rm = TRUE)
  calculated <- findInterval(base[[v]], breaks, left.open = TRUE) + 1L
  data.table(variable = v, threshold = 1:9 / 10, value = breaks,
             different_from_stored = sum(calculated != base[[paste0(v, "_decile")]],
                                         na.rm = TRUE))
}))
stopifnot(all(deciles$different_from_stored == 0L))
fwrite(deciles, file.path(out, "decile_check.csv"))

policy <- as.data.table(read_dta(file.path(source_dir, "Data/emission.dta")))
author_provinces <- unique(panel[, .(prov)])
pp <- merge(author_provinces, policy[, .(prov, so2_target, cod_target)], by = "prov", all.x = TRUE)
official <- fread(published, encoding = "UTF-8")
pp <- merge(pp, official, by.x = "prov", by.y = "province_code", all = TRUE)
stopifnot(nrow(pp) == 29L, !anyNA(pp), all(abs(pp$so2_reduction_pp - pp$so2_target) < 1e-4),
          all(abs(pp$cod_reduction_pp - pp$cod_target) < 1e-4))
pp[, `:=`(so2_log_as_coded = log(fifelse(so2_target == 0, 1, so2_target)),
          cod_log_as_coded = log(fifelse(cod_target == 0, 1, cod_target)))]
fwrite(pp, file.path(out, "province_targets.csv"))

so2 <- as.data.table(read_dta(file.path(source_dir, "Data/so2_cic2.dta")))
cod <- as.data.table(read_dta(file.path(source_dir, "Data/cod_cic2.dta")))
ind <- merge(so2[, .(cic2, so2_ind, so2_emis_4)], cod, by = "cic2")
previous_ind <- fread(file.path(previous, "exposure/industry_exposure.csv"), encoding = "UTF-8")
ind <- merge(ind, previous_ind[, .(cic2 = ind2, industry_zh, so2_high7, cod_high7,
                                   so2_2003_2005_mean_10k_t, cod_2003_2005_mean_t)], by = "cic2")
ind[, `:=`(author_so2_high = as.integer(so2_emis_4 == 4), author_cod_high = as.integer(cod_emis_4 == 4),
          author_cod_mean_tonnes = cod_emis * 10000)]
ind[, group := c("N", "S", "C", "B")[1 + author_so2_high + 2 * author_cod_high]]
stopifnot(nrow(ind) == 30L, setequal(ind$cic2, panel$cic2),
          all(ind$author_so2_high == ind$so2_high7), all(ind$author_cod_high == ind$cod_high7))
fwrite(ind, file.path(out, "industry_flags.csv"))

joined <- merge(panel, pp[, .(prov, so2_target, cod_target)], by = "prov", all.x = TRUE)
joined <- merge(joined, ind[, .(cic2, group, author_so2_high, author_cod_high)], by = "cic2", all.x = TRUE)
required <- c("year", "prov", "cic2", "employment", "so2_target", "cod_target",
              "employment_decile", "output_decile", "age_decile", "group")
stopifnot(nrow(joined) == nrow(panel), !anyNA(joined[, ..required]), min(joined$employment) > 0)
groups <- joined[, .(divisions = uniqueN(cic2), firms = uniqueN(firm_id), firm_years = .N,
                     firms_2005 = sum(year == 2005), provinces = uniqueN(prov)), by = group]
fwrite(groups[order(group)], file.path(out, "group_counts.csv"))
detail <- joined[, .(author_rows = .N, author_firms = uniqueN(firm_id),
                     author_employment_mean = mean(employment),
                     author_employment_sd = sd(employment)), by = year][order(year)]
final_counts <- fread(file.path(previous, "sample/annual_sample.csv"))
detail <- merge(detail, final_counts[, .(year, final_gy_before_fe = rows,
                                        final_gy_employment_mean = mean_employment)], by = "year")
detail[, final_gy_minus_author := final_gy_before_fe - author_rows]
fwrite(detail, file.path(out, "annual_counts.csv"))
ct <- joined[, .N, by = .(prov, cic2)][, .(clusters = .N, singleton_clusters = sum(N == 1L))]
audit <- list(
  prepared = list(firm_years = nrow(panel), firms = nrow(history), provinces = nrow(pp),
    industries = nrow(ind), duplicates = sum(duplicated(panel, by = c("firm_id", "year"))),
    log_eligible_with_complete_controls = nrow(joined), employment_mean = mean(panel$employment),
    employment_sd = sd(panel$employment), employment_min = min(panel$employment),
    employment_max = max(panel$employment), province_industry_clusters = ct$clusters,
    industry_singletons_within_province = ct$singleton_clusters, noncontiguous_firms = 0L,
    industry_movers_on_final_cic2 = sum(history$divisions > 1L),
    province_movers = sum(history$provinces > 1L)),
  source_comparison = list(
    paper_firm_years = 859267L, paper_firms = 115154L,
    national_table_vs_cesd_group_disagreements = sum(ind$author_cod_high != ind$cod_high7),
    state_council_policy_pairs_agree_to_0_0001 = TRUE,
    target_transform_in_dated_do_files = "ln(positive percentage reduction); zero targets assigned zero",
    cod_source_in_dated_code = "CESD0110_raw.dta, summed within industry and year then averaged over 2003-2005",
    identity = "Original GY code, recoded by egen group before distribution; no crosswalk released here.",
    dates = "Prepared panel shows continuous 2001–2009 histories spanning 2004–2007.",
    age = "2005 minus minimum recorded establishment year in firm history.",
    industry = "Last observed firm division copied to all years.",
    employment = "Average headcount with year-end fallback; pooled 1/99 winsorization before the final continuity filter.",
    chunk_2004 = "The raw cleaning do-file imports chunks 1–56 for 2004 and appends chunks 1–37. The source CSV chunks are absent from the supplied package. Its quantitative contribution cannot be isolated from prepared rows."
  ))
stopifnot(nrow(panel) == 859267L, nrow(history) == 115154L,
          round(audit$prepared$employment_mean, 2) == 285.61,
          round(audit$prepared$employment_sd, 2) == 466.93,
          detail[year == 2008, author_rows] == 91837L)
write_json(audit, file.path(out, "sample_audit.json"), pretty = TRUE, auto_unbox = TRUE, digits = 10)
print(audit$prepared)
