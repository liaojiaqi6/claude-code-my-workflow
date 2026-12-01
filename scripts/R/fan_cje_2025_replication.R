# Verify the Fan et al. (2025) benchmark estimates across Stata and R.
# Run from the project root with the isolated run directory as the only argument.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(fixest)

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
run_dir <- normalizePath(args[1L], winslash = "/", mustWork = TRUE)
source_dir <- file.path(run_dir, "sources")
benchmark_dir <- file.path(run_dir, "benchmarks")
stata_dir <- "scripts/Stata/fan_cje_2025_replication"
setFixest_nthreads(2)

# Manifest MD5 values come from the Borealis v1.1 file records.
deposit_md5 <- c(
  "firm_reg.dta" = "935a8091e22d7bd5e0a6ad2da6c9cf86",
  "README.pdf" = "c32b9f4778ba8123f4999fe085b9208f",
  "stata_main.do" = "627ca2fff44a47c34ba49f2efb15da3a",
  "stata_figure.do" = "1d9c00a699d83d97c8f6ed52ce5ad13b",
  "stata_appendix.do" = "22cb68ade0aa13c091077ca52e6e3d25",
  "stata_build.do" = "d0f374f56b99918a17328bb05ce7cd70",
  "stata_setup.do" = "884ef8219a5db55af646334151238a2f"
)
source_files <- file.path(source_dir, names(deposit_md5))
stopifnot(identical(unname(tools::md5sum(source_files)), unname(deposit_md5)))
manifest <- data.table(
  file = c(names(deposit_md5), "article.pdf", "figure2_published.csv"),
  sha256 = unname(tools::sha256sum(c(
    source_files, file.path(source_dir, "article.pdf"),
    file.path(stata_dir, "figure2_published.csv")
  )))
)
stopifnot(!anyNA(manifest$sha256))

panel <- as.data.table(haven::read_dta(
  source_files[1L],
  col_select = c(year, firm_id, city_id, region_id, cic4_id, post,
                 rc, rcso2, lncod, lnso2, lnoutput)
))
stopifnot(
  !anyDuplicated(panel, by = c("firm_id", "year")),
  identical(sort(unique(panel$year)), as.numeric(2001:2010)),
  !anyNA(panel[, .(firm_id, city_id, region_id, cic4_id, post, rc, rcso2, lncod)]),
  all(panel$post == (panel$year >= 2006))
)
city_profile <- panel[, .(cod = uniqueN(rc), so2 = uniqueN(rcso2)), by = city_id]
firm_profile <- panel[, .(cities = uniqueN(city_id)), by = firm_id]
stopifnot(all(city_profile$cod == 1L), all(city_profile$so2 == 1L),
          all(firm_profile$cities == 1L))
sample_flow <- panel[, .(
  deposited_rows = .N, both_targets = sum(complete.cases(rc, rcso2)),
  log_cod = sum(!is.na(lncod)), log_so2 = sum(!is.na(lnso2)),
  log_output = sum(!is.na(lnoutput))
), by = year][order(year)]

# Year is redundant with industry-by-year and region-by-year fixed effects.
static_fit <- feols(
  lncod ~ rc * post | firm_id + cic4_id^year + region_id^year,
  data = panel, cluster = ~city_id, fixef.rm = "singletons", notes = FALSE
)
event_fit <- feols(
  lncod ~ i(year, rc, ref = 2005) | firm_id + cic4_id^year + region_id^year,
  data = panel, cluster = ~city_id, fixef.rm = "singletons", notes = FALSE
)
stopifnot(identical(obs(static_fit), obs(event_fit)), nobs(static_fit) == nrow(panel))

native_static <- fread(file.path(benchmark_dir, "table1_col4.csv"))
native_event <- fread(file.path(benchmark_dir, "figure2.csv"))
native_leads <- fread(file.path(benchmark_dir, "figure2_lead_test.csv"))
native_appendix <- fread(file.path(benchmark_dir, "appendix_table_d1.csv"))
published_event <- fread(file.path(stata_dir, "figure2_published.csv"))
stopifnot(
  nrow(native_static) == 1L, nrow(native_leads) == 1L,
  identical(native_event$year, 2001:2010),
  identical(native_event$year, published_event$year),
  native_static$firm_years == nobs(static_fit),
  native_static$full_rows == nrow(panel), native_static$singletons == 0L,
  native_static$firms == nrow(firm_profile), native_static$cities == nrow(city_profile),
  native_static$cluster_df == nrow(city_profile) - 1L,
  all(unlist(native_event[year == 2005, .(estimate, se, lower, upper)]) == 0)
)

static_error <- abs(c(
  estimate = native_static$estimate - coef(static_fit)[["rc:post"]],
  se = native_static$se - se(static_fit)[["rc:post"]],
  adjusted_r2 = native_static$adjusted_r2 - as.numeric(r2(static_fit, "ar2"))
))
event_terms <- sprintf("year::%s:rc", native_event[year != 2005, year])
event_beta <- coef(event_fit)[event_terms]
event_se <- se(event_fit)[event_terms]
event_coef_error <- max(abs(native_event[year != 2005, estimate] - event_beta))
event_se_error <- max(abs(native_event[year != 2005, se] - event_se))
lead_terms <- sprintf("year::%s:rc", 2001:2004)
lead_beta <- coef(event_fit)[lead_terms]
lead_vcov <- vcov(event_fit)[lead_terms, lead_terms]
lead_f <- as.numeric(crossprod(lead_beta, solve(lead_vcov, lead_beta))) / length(lead_terms)
lead_p <- pf(lead_f, length(lead_terms), native_static$cluster_df, lower.tail = FALSE)
stopifnot(
  !anyNA(c(event_beta, event_se)),
  static_error["estimate"] <= 1e-6, static_error["se"] <= 1e-5,
  static_error["adjusted_r2"] <= 1e-5,
  event_coef_error <= 1e-6, event_se_error <= 1e-5,
  native_leads$numerator_df == 4L, native_leads$denominator_df == native_static$cluster_df,
  abs(native_leads$p_value - lead_p) <= 1e-4
)

appendix_fe <- c(
  "firm_id + year", "firm_id + region_id^year", "firm_id + cic4_id^year",
  "firm_id + cic4_id^year + region_id^year"
)
stopifnot(identical(native_appendix$column, seq_along(appendix_fe)))
preferred_formula <- as.formula(paste("lnso2 ~ rcso2 * post |", appendix_fe[4L]))
preferred_fit <- feols(preferred_formula, data = panel, cluster = ~city_id,
                      fixef.rm = "singletons", notes = FALSE)
appendix_panel <- panel[obs(preferred_fit)]
appendix_checks <- rbindlist(lapply(seq_along(appendix_fe), function(column) {
  rhs <- as.formula(paste("lnso2 ~ rcso2 * post |", appendix_fe[column]))
  model <- feols(rhs, data = appendix_panel, cluster = ~city_id, fixef.rm = "singletons", notes = FALSE)
  stata <- native_appendix[column]
  model_rows <- obs(model)
  stopifnot(
    identical(model_rows, seq_len(nrow(appendix_panel))),
    stata$firm_years == length(model_rows), stata$full_rows == sum(!is.na(panel$lnso2)),
    stata$firm_years + stata$singletons == stata$full_rows,
    stata$cities == uniqueN(appendix_panel$city_id),
    stata$firms == uniqueN(appendix_panel$firm_id), stata$cluster_df == stata$cities - 1L
  )
  data.table(
    column = column,
    coefficient_error = abs(stata$estimate - coef(model)[["rcso2:post"]]),
    se_error = abs(stata$se - se(model)[["rcso2:post"]])
  )
}))
stopifnot(all(appendix_checks$coefficient_error <= 1e-6), all(appendix_checks$se_error <= 1e-5))

table_comparison <- data.table(
  quantity = c("Coefficient", "City-clustered SE", "Firm-years", "Adjusted R²"),
  published = c(-0.089, 0.023, 436269, 0.802),
  reproduced = unlist(native_static[, .(estimate, se, firm_years, adjusted_r2)]),
  decimals = c(3L, 3L, 0L, 3L)
)
table_comparison[, pass := round(reproduced, decimals) == published]
figure_comparison <- merge(native_event, published_event, by = "year",
                           suffixes = c("", "_published"), sort = TRUE)
figure_comparison[, discrepancy := pmax(
  abs(estimate - estimate_published), abs(lower - lower_published),
  abs(upper - upper_published)
)]
table_pass <- all(table_comparison$pass)
figure_pass <- all(figure_comparison$discrepancy <= 0.0015)

checks <- data.table(
  benchmark = c("Table 1(4)", "Figure 2", "Appendix Table D1"),
  status = c(if (table_pass) "Passed" else "Mismatch",
             if (figure_pass) "Passed" else "Mismatch",
             "Awaiting published table"),
  verification = c("Published rounding and exact firm-year count",
                   "All ten plotted estimates and confidence limits within 0.0015",
                   "Four columns rerun and checked across Stata and R. Published values pending.")
)
fwrite(checks, file.path(benchmark_dir, "benchmark_checks.csv"))
fwrite(table_comparison, file.path(benchmark_dir, "table1_comparison.csv"))
fwrite(figure_comparison, file.path(benchmark_dir, "figure2_comparison.csv"))
fwrite(sample_flow, file.path(benchmark_dir, "deposited_panel_coverage.csv"))
fwrite(manifest, file.path(benchmark_dir, "source_hashes.csv"))
fwrite(appendix_checks, file.path(benchmark_dir, "appendix_table_d1_engine_checks.csv"))
fwrite(data.table(
  table_coefficient_error = static_error[["estimate"]],
  table_se_error = static_error[["se"]], table_adj_r2_error = static_error[["adjusted_r2"]],
  max_figure_coefficient_error = event_coef_error, max_figure_se_error = event_se_error,
  r_lead_p_value = lead_p, fixest_version = as.character(packageVersion("fixest")),
  r_version = as.character(getRversion())
), file.path(benchmark_dir, "engine_comparison.csv"))
print(checks)
stopifnot(table_pass, figure_pass)
