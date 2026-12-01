# Verify, compare, and publish the final-GY I1 five-year exit estimates.
suppressPackageStartupMessages({
  library(fixest)
  library(ggplot2)
})
source("scripts/R/final_gy_i1_hazard_cox.R", encoding = "UTF-8")
setFixest_nthreads(4L)

clog_dir <- file.path(hazard_root, "cloglog")
cox_dir <- file.path(hazard_root, "cox")
clog_manifest <- verify_hazard_stage(clog_dir)
cox_manifest <- verify_hazard_stage(cox_dir)
stopifnot(identical(clog_manifest$input_md5, tools::md5sum(names(clog_manifest$input_md5))),
  identical(cox_manifest$cloglog_manifest_md5, tools::md5sum(file.path(clog_dir, "manifest.rds"))))
clog <- readRDS(file.path(clog_dir, "models.rds"))
cox <- readRDS(file.path(cox_dir, "models.rds"))
d <- readRDS(file.path(clog_dir, "estimation_panel.rds"))
risk <- readRDS(file.path(cox_dir, "risk_sets.rds"))
zero <- readRDS(file.path(cox_dir, "zero_weight_rows.rds"))
removed <- readRDS(file.path(clog_dir, "dropped_rows.rds"))
root <- file.path(hazard_root, "report")
stopifnot(!dir.exists(root))
work <- tempfile(".report_", tmpdir = hazard_root)
dir.create(work)
sources <- c("scripts/R/final_gy_i1_hazard_report.R", names(cox_manifest$code_md5),
  names(clog_manifest$code_md5))
code_md5 <- tools::md5sum(unique(sources))

risk_check <- d[, .(at_risk = .N, events = sum(event)), by = .(city, year)]
limit <- d[!transition_id %in% zero$transition_id]
limit_check <- limit[, .(limit_at_risk = .N, limit_events = sum(event)), by = .(city, year)]
checked <- risk_check[risk, on = .(city, year)][limit_check, on = .(city, year)]
stopifnot(nrow(risk) == nrow(checked), !anyNA(checked),
  all(checked$at_risk == checked$i.at_risk & checked$events == checked$i.events &
    checked$events == checked$limit_events & checked$limit_at_risk == checked$i.limit_at_risk),
  nrow(zero) == nrow(d) - nrow(limit), nrow(removed) + nrow(d) == clog$flow$transitions[1L],
  sum(removed$event) + sum(d$event) == clog$flow$events[1L])
#' Recalculate each Wald F statistic from its published covariance submatrix.
check_fit <- function(fit, ids, expected) {
  b <- fit$coefficients
  stopifnot(identical(fit$transition_ids, ids), nrow(b) == expected,
    !anyDuplicated(b$term), identical(b$term, colnames(fit$covariance)),
    all(is.finite(as.matrix(b[, .(estimate, std_error, conf_low, conf_high, p_value)]))),
    isTRUE(all.equal(b$std_error, unname(sqrt(diag(fit$covariance))))))
  if (!is.null(fit$projected_city_scores)) {
    stopifnot(isTRUE(all.equal(unname(crossprod(fit$projected_city_scores)),
      unname(fit$covariance), tolerance = 1e-9)))
  }
  if (expected == 6L) return(invisible(NULL))
  terms <- b[year %in% 2002:2004]
  blocks <- c(list(pre_all = terms$term, pre_SO2 = terms[pollutant == "SO2", term],
    pre_COD = terms[pollutant == "COD", term]),
    split(terms$term, paste0("pre_path_", terms$path)))
  stopifnot(nrow(fit$tests) == 9L, all(fit$tests$covariance_rank == fit$tests$df_num))
  for (k in seq_len(nrow(fit$tests))) {
    a <- fit$tests[k]
    z <- blocks[[a$test]]
    v <- fit$covariance[z, z]
    p <- b$estimate[match(z, b$term)]
    stat <- drop(crossprod(p, solve(v, p))) / length(z)
    stopifnot(a$df_num == length(z),
      isTRUE(all.equal(stat, a$f_statistic, tolerance = 1e-8)),
      isTRUE(all.equal(pf(stat, a$df_num, a$df_denom, lower.tail = FALSE), a$p_value)))
  }
  invisible(NULL)
}

preferred <- list(
  static = c(clog$static, list(cox = cox$static)),
  event = c(clog$event, list(cox = cox$event))
)
for (spec in names(preferred)) {
  fits <- preferred[[spec]]
  for (method in names(fits)) {
    ids <- if (method == "cox") limit$transition_id else d$transition_id
    check_fit(fits[[method]], ids, if (spec == "static") 6L else 42L)
  }
}

# A common finite-MLE sample excludes just the cities with local separation.
sensitivity <- d[!city %in% unique(zero$city)]
stopifnot(uniqueN(zero$city) == 4L, nrow(sensitivity) == 1001578L,
  sum(sensitivity$event) == 15649L, uniqueN(sensitivity$city) == 294L,
  identical(prune_hazard_fe(sensitivity)$used, seq_len(nrow(sensitivity))))
cells <- group_cox_rows(sensitivity)
stopifnot(!any(local_monotone_cells(cells)$monotone))
ssc_exit <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")

fit_sensitivity <- function(dynamic) {
  message("Fitting the common four-city exclusion comparison, dynamic = ", dynamic)
  design <- make_i1_design(sensitivity, hazard_paths, dynamic)
  x <- design$data
  terms <- design$term_map$term
  rhs <- paste(terms, collapse = " + ")
  formula <- function(outcome) as.formula(paste(outcome, "~", rhs, "|", hazard_fe))
  warnings <- character()
  bin <- withCallingHandlers(feglm(formula("event"), data = x,
    family = binomial(link = "cloglog"), vcov = ~city, ssc = ssc_exit, fixef.rm = "none",
    glm.iter = 200L, glm.tol = 1e-9, fixef.tol = 1e-9, fixef.iter = 10000L,
    notes = FALSE, mem.clean = TRUE), warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  stopifnot(isTRUE(bin$convStatus), !length(warnings), nobs(bin) == nrow(x),
    identical(as.integer(obs(bin)), seq_len(nrow(x))))
  x[, event_pp := 100 * event]
  linear <- feols(formula("event_pp"), data = x, vcov = ~city, ssc = ssc_exit,
    fixef.rm = "none", fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE, mem.clean = TRUE)
  stopifnot(nobs(linear) == nrow(x), identical(as.integer(obs(linear)), seq_len(nrow(x))))
  cox_fit <- fit_grouped_cox(cells, dynamic)
  cox_result <- hazard_record(x, design$term_map, cox_fit$beta[terms], cox_fit$vcov,
    "City-stratified Cox", dynamic)
  cox_result$projected_city_scores <- cox_fit$projected_scores
  result <- list(
    cloglog = hazard_record(x, design$term_map, coef(bin), vcov(bin),
      "Complementary log-log", dynamic),
    matched_ols = hazard_record(x, design$term_map, coef(linear), vcov(linear),
      "OLS (hazard rows)", dynamic),
    cox = cox_result
  )
  result
}

# Allow a render retry from completed fits, subject to the same readback checks.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
resume_md5 <- if (length(args)) tools::md5sum(args) else NULL
common <- if (length(args)) readRDS(args) else {
  list(static = fit_sensitivity(FALSE), event = fit_sensitivity(TRUE))
}
stopifnot(identical(names(common), c("static", "event")))
for (spec in names(common)) {
  stopifnot(identical(names(common[[spec]]), c("cloglog", "matched_ols", "cox")))
  for (fit in common[[spec]]) {
    check_fit(fit, sensitivity$transition_id, if (spec == "static") 6L else 42L)
    stopifnot(fit$summary$transitions == nrow(sensitivity),
      fit$summary$firms == uniqueN(sensitivity$firm_id),
      fit$summary$cities == uniqueN(sensitivity$city), fit$summary$events == sum(sensitivity$event))
  }
}
saveRDS(common, file.path(work, "four_city_exclusion_models.rds"))

preferred_name <- "Main analysis"
common_name <- "Four-city exclusion"
bench <- clog$prior
bench_coef <- copy(bench$benchmark_coefficients)[, estimator := "OLS (archived rows)"]
bench_tests <- copy(bench$benchmark_tests)[grepl("^pre_", test)][, `:=`(
  estimator = "OLS (archived rows)", family = paste0("Archived ", family_type)
)]
path_labels <- setNames(paste(hazard_paths$pollutant, hazard_paths$group, sep = "×"),
  hazard_paths$path)
test_labels <- c(pre_all = "All leads", pre_SO2 = "SO2 leads", pre_COD = "COD leads",
  setNames(path_labels, paste0("pre_path_", names(path_labels))))
collect_coef <- function(spec) rbindlist(lapply(spec, `[[`, "coefficients"), use.names = TRUE, fill = TRUE)
collect_tests <- function(spec) rbindlist(lapply(spec, `[[`, "tests"), use.names = TRUE)
main_coef <- rbindlist(list(collect_coef(preferred$static), collect_coef(preferred$event), bench_coef),
  use.names = TRUE, fill = TRUE)[, analysis := preferred_name]
main_tests <- rbindlist(list(collect_tests(preferred$event), bench_tests),
  use.names = TRUE, fill = TRUE)[, analysis := preferred_name]
common_coef <- rbindlist(lapply(common, collect_coef))[, analysis := common_name]
common_tests <- collect_tests(common$event)[, analysis := common_name]
coef <- rbindlist(list(main_coef, common_coef), use.names = TRUE, fill = TRUE)
tests <- rbindlist(list(main_tests, common_tests), use.names = TRUE, fill = TRUE)
coef[, `:=`(comparison = path_labels[path], scale = ifelse(grepl("^OLS", estimator),
  "percentage points", "log hazard ratio"))]
tests[, comparison := test_labels[test]]
stopifnot(nrow(coef) == 336L, nrow(tests) == 63L, !anyNA(coef$comparison),
  !anyNA(tests$comparison), !anyDuplicated(tests[, .(analysis, estimator, test)]),
  !anyDuplicated(coef[, .(analysis, estimator, dynamic, term)]))
fwrite(coef[dynamic == FALSE], file.path(work, "static_coefficients.csv"))
fwrite(coef[dynamic == TRUE], file.path(work, "event_coefficients.csv"))
fwrite(tests, file.path(work, "pretrend_tests.csv"))

counts <- rbindlist(list(clog$flow,
  limit[, .(stage = "Cox risk rows with positive limiting weight", transitions = .N,
    firms = uniqueN(firm_id), cities = uniqueN(city), events = sum(event))],
  sensitivity[, .(stage = "Common four-city exclusion", transitions = .N,
    firms = uniqueN(firm_id), cities = uniqueN(city), events = sum(event))]))
fwrite(counts, file.path(work, "sample_counts.csv"))
fwrite(cox$static$diagnostics_limit, file.path(work, "static_cox_limit_check.csv"))
fwrite(cox$event$diagnostics_limit, file.path(work, "event_cox_limit_check.csv"))

plot_event <- function(estimators, hazard, name) {
  z <- main_coef[dynamic & estimator %chin% estimators]
  reference <- unique(z[, .(path, estimator)])[, `:=`(year = 2005L, estimate = 0,
    conf_low = 0, conf_high = 0)]
  z <- rbindlist(list(z, reference), use.names = TRUE, fill = TRUE)
  z[, `:=`(path = factor(path, levels = hazard_paths$path, labels = path_labels),
    estimator = factor(estimator, levels = estimators))]
  if (hazard) z[, `:=`(estimate = exp(estimate), conf_low = exp(conf_low), conf_high = exp(conf_high))]
  p <- ggplot(z, aes(year, estimate, colour = estimator, shape = estimator, group = estimator)) +
    geom_hline(yintercept = if (hazard) 1 else 0, linewidth = 0.4, colour = "grey60") +
    geom_vline(xintercept = 2005.5, linetype = "dashed", linewidth = 0.4, colour = "grey60") +
    geom_line(position = position_dodge(width = 0.30), linewidth = 0.5) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = 0.13, linewidth = 0.44,
      position = position_dodge(width = 0.30)) +
    geom_point(position = position_dodge(width = 0.30), size = 2) +
    facet_wrap(vars(path), ncol = 3, scales = "fixed") +
    scale_colour_manual(values = c("#1B5376", "#AD542C")) +
    scale_x_continuous(breaks = 2002:2009, labels = function(x) format(x, trim = TRUE)) +
    labs(x = "Transition year", y = if (hazard) "Hazard ratio per 10 target points" else
      "Exit probability (percentage points per 10 target points)", colour = NULL, shape = NULL) +
    theme_minimal(base_size = 12) +
    theme(legend.position = "bottom", panel.grid.minor = element_blank(),
      strip.text = element_text(face = "bold"), axis.text.x = element_text(size = 8))
  if (hazard) p <- p + scale_y_log10()
  ggsave(file.path(work, paste0(name, ".png")), p, width = 11, height = 6, dpi = 180,
    bg = "transparent")
  ggsave(file.path(work, paste0(name, ".pdf")), p, device = grDevices::cairo_pdf,
    width = 11, height = 6, bg = "transparent")
}
plot_event(c("Complementary log-log", "City-stratified Cox (limit)"), TRUE, "event_hazards")
plot_event(c("OLS (archived rows)", "OLS (hazard rows)"), FALSE, "event_linear")

fmt_n <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)
fmt <- function(x) ifelse(is.na(x), "&mdash;", formatC(x, format = "f", digits = 3L))
fmt_p <- function(x) ifelse(!is.na(x) & x < 0.001, "&lt;0.001", fmt(x))
range95 <- function(x, lo, hi) paste0(fmt(x), " [", fmt(lo), ", ", fmt(hi), "]")
html_table <- function(x, caption) {
  header <- paste0("<th scope='col'>", names(x), "</th>", collapse = "")
  rows <- vapply(seq_len(nrow(x)), function(i) paste0("<tr><th scope='row'>", x[[1L]][i],
    "</th>", paste0("<td>", unlist(x[i, -1L, with = FALSE]), "</td>", collapse = ""), "</tr>"),
    character(1L))
  paste0("<div class='table'><table><caption>", caption, "</caption><thead><tr>", header,
    "</tr></thead><tbody>", paste(rows, collapse = "\n"), "</tbody></table></div>")
}
estimator_order <- c("Complementary log-log", "City-stratified Cox (limit)",
  "City-stratified Cox", "OLS (hazard rows)", "OLS (archived rows)")
static_display <- function(analysis_name) {
  values <- coef[!dynamic & analysis == analysis_name, .(comparison, estimator,
    interval = range95(fifelse(is.na(hazard_ratio), estimate, hazard_ratio),
      fifelse(is.na(hr_low), conf_low, hr_low), fifelse(is.na(hr_high), conf_high, hr_high)))]
  wide <- dcast(values, comparison ~ estimator, value.var = "interval")
  setcolorder(wide, c("comparison", intersect(estimator_order, names(wide))))
  setnames(wide, "comparison", "Path")
  wide[match(path_labels, Path)]
}
lead_display <- function(block) {
  values <- block[, .(comparison = test_labels[test], estimator,
    raw = fmt_p(p_value), adjusted = fmt_p(p_holm))]
  values[, p := fifelse(adjusted == "&mdash;", raw, paste0(raw, " (", adjusted, ")"))]
  wide <- dcast(values, comparison ~ estimator, value.var = "p")
  setcolorder(wide, c("comparison", intersect(estimator_order, names(wide))))
  setnames(wide, "comparison", "Lead block")
  wide[match(test_labels, get("Lead block"))]
}
flow_display <- counts[, .(Stage = stage, Transitions = fmt_n(transitions), Firms = fmt_n(firms),
  Cities = fmt_n(cities), Exits = fmt_n(events))]

main_p <- main_tests[test == "pre_all", setNames(p_value, estimator)]
check_p <- common_tests[test == "pre_all", setNames(p_value, estimator)]
lead_sentence <- function(p, cox_name) sprintf(
  "The 18-lead omnibus p-values are %s for complementary log–log, %s for city-stratified Cox, and %s for the matched-row linear DDD.",
  fmt_p(p[["Complementary log-log"]]), fmt_p(p[[cox_name]]), fmt_p(p[["OLS (hazard rows)"]]))
ties <- risk[, .(sets = .N, tied = sum(events > 1L), tied_events = sum(events[events > 1L]),
  max_ties = max(events), constant = sum(limit_at_risk == events & limit_industries == 1L))]
stopifnot(nrow(risk) > 0L, ties$tied > 0L, ties$constant == 1L)

html <- c(
  "<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width, initial-scale=1'>",
  "<title>Final-GY firm exit | I1 hazard models</title>",
  "<style>body{margin:0;background:#fff;color:#172937;font:16px/1.55 system-ui,sans-serif}main{max-width:1080px;margin:auto;padding:3.5rem 1.5rem 4rem}h1{font-size:clamp(2rem,5vw,3.2rem);line-height:1.04;letter-spacing:-.045em;margin:.4rem 0 1rem}h2{font-size:1.42rem;margin:2.6rem 0 .6rem;color:#153f5a}p{max-width:82ch}header{border-bottom:3px solid #153f5a;padding-bottom:1.1rem}.small,figcaption,caption{color:#435463;font-size:.9rem}a{color:#1b5376;text-underline-offset:.2em}.table{overflow-x:auto;margin:1rem 0 1.35rem}table{width:100%;border-collapse:collapse;font-size:.9rem;font-variant-numeric:tabular-nums}caption{text-align:left;padding-bottom:.5rem}td,th{padding:.57rem .68rem;border-bottom:1px solid #dbe2e7;text-align:right;white-space:nowrap}th:first-child{text-align:left}thead{background:#eff4f8}tbody th{font-weight:600}figure{margin:1.4rem 0 1.8rem}img{display:block;width:100%;height:auto}figcaption{margin-top:.4rem}li{margin:.45rem 0}</style></head><body><main>",
  "<header><p class='small'>11th Five-Year Plan · ASIF–CARD · 19 November 2026</p><h1>Final-GY firm exit under the I1 specification</h1>",
  "<p>Complementary log–log and city-stratified Cox estimates for five-year confirmed administrative exits, with the same six SO2 and COD paths and lead tests.</p></header>",
  "<section><h2>Estimation sample</h2>",
  "<p>An exit is assigned to the transition after the firm's last observed ASIF year. The published rule requires no later ASIF presence in its usable CARD group and CARD confirmation of 注销 or 吊销 in one of the next five calendar years. The models use observed 2002–2009 annual intervals and carry forward the nonmover, geography, industry, target, and confirmation rules. The policy period starts in 2006. Event studies use 2005 as their reference year.</p>",
  html_table(flow_display, "Firm transitions, final firm IDs, cities, and confirmed exits"),
  sprintf("<p>The binomial support screen recursively removed fixed-effect levels with no variation in exit status. It removed %s transitions and %s exits in %s rounds. The archived and matched linear fits isolate the contribution of this sample change to differences across results.</p>",
    fmt_n(nrow(removed)), fmt_n(sum(removed$event)), fmt_n(max(removed$iteration))),
  "<p>S denotes SO2-only high-intensity industries, C denotes COD-only, B denotes both-high, and N is the neither-high reference. The model interacts each signed city target with S, C, and B. Each estimate is scaled to a 10-percentage-point increase in that pollutant's target.</p></section>",
  "<section><h2>Pre-trend tests</h2><p>", lead_sentence(main_p, "City-stratified Cox (limit)"),
  sprintf(" The archived linear benchmark gives %s. Tests jointly evaluate the 2002–2004 lead coefficients. All new covariance blocks have full rank.</p>", fmt_p(main_p[["OLS (archived rows)"]])),
  html_table(lead_display(main_tests), "Raw p-values with Holm-adjusted p-values in parentheses"),
  "<p class='small'>New fits adjust within two pollutant tests and six path tests, separately for each estimator. The new omnibus tests use their raw p-values. The archived linear model retains the original Holm families of 16 omnibus, 32 pollutant, and 96 path tests.</p></section>",
  "<section><h2>Static estimates</h2>",
  html_table(static_display(preferred_name), "Hazard ratios for the two hazard models and percentage-point estimates for the linear models. Brackets give city-clustered 95% confidence intervals."),
  "<p>Each hazard ratio is the multiplier on the group-versus-N, post-versus-pre hazard contrast per 10 target points. The complementary log–log estimates describe the integrated annual hazard. Cox estimates describe the calendar-time hazard. Static confidence intervals are pointwise.</p>",
  "<p>Complementary log–log includes city × year, industry × year, and city × industry fixed effects. Cox stratifies by city in calendar time and includes industry × year and city × industry effects. Both use city-clustered inference. The linear models use the complementary log–log fixed effects.</p></section>",
  "<section><h2>Event studies</h2>",
  "<figure><img src='event_hazards.png' alt='Six event-study panels of hazard ratios and confidence intervals for complementary log-log and city-stratified Cox'><figcaption>Annual hazard ratios with 95% intervals on a log axis. Each panel sets 2005 to one. The dashed line marks the start of the 2006 policy period. <a href='event_hazards.pdf'>Hazard figure (PDF)</a></figcaption></figure>",
  "<figure><img src='event_linear.png' alt='Six event-study panels of archived and matched-sample linear exit probability estimates'><figcaption>Archived and matched-row linear estimates in percentage points, with 95% intervals and a zero reference in 2005. <a href='event_linear.pdf'>Linear figure (PDF)</a></figcaption></figure></section>",
  "<section><h2>Cox separation and sensitivity</h2>",
  sprintf("<p>The original Cox panel has %s city-year risk sets. %s sets have tied failures, comprising %s failures with up to %s in a single set. The fit uses the unweighted Efron partial likelihood on annual risk sets.</p>",
    fmt_n(ties$sets), fmt_n(ties$tied), fmt_n(ties$tied_events), fmt_n(ties$max_ties)),
  sprintf("<p>Four cities contain local separation in the Cox model. The diverging city–industry effects send the relative risk of %s non-exit transitions in %s risk cells to zero. The reported Cox coefficients are finite contrasts at this verified likelihood limit. All events stay in their original annual risk sets. One singleton event set contributes a constant at the limit. The reported covariance comes from the finite fit at the limit.</p>",
    fmt_n(nrow(zero)), fmt_n(uniqueN(zero[, .(city, year, cic2)]))),
  "<p>For a common finite-fit comparison, all three estimators were also refit after excluding the four cities with separation.",
  lead_sentence(check_p, "City-stratified Cox"), "</p>",
  html_table(lead_display(common_tests), "Four-city exclusion, raw and Holm-adjusted lead-test p-values"),
  html_table(static_display(common_name), "Four-city exclusion, static hazard ratios and linear percentage-point estimates with 95% intervals"),
  "</section><section><h2>Results and diagnostics</h2><ul>",
  "<li><a href='static_coefficients.csv'>Static coefficients and intervals</a> · <a href='event_coefficients.csv'>Event-study coefficients and intervals</a> · <a href='pretrend_tests.csv'>Lead tests with degrees of freedom and covariance rank</a></li>",
  "<li><a href='sample_counts.csv'>Sample counts</a> · <a href='../cloglog/dropped_by_year_group.csv'>Binomial support exclusions</a> · <a href='../cloglog/support_by_year_group.csv'>Support by transition year and I1 group</a></li>",
  "<li><a href='../cox/risk_sets.csv'>Cox risk-set and tie counts</a> · <a href='../cox/zero_weight_risk_cells.csv'>Zero-weight Cox risk cells</a> · <a href='../cox/efron_validation.csv'>Comparison with ordinary unweighted Efron Cox</a> · <a href='../cox/limit_validation.csv'>Likelihood-limit validation</a></li>",
  "</ul></section></main></body></html>"
)
writeLines(enc2utf8(html), file.path(work, "results.html"), useBytes = TRUE)
stopifnot(file.info(file.path(work, "event_hazards.png"))$size > 10000,
  file.info(file.path(work, "event_linear.png"))$size > 10000,
  identical(code_md5, tools::md5sum(names(code_md5))),
  identical(clog_manifest, verify_hazard_stage(clog_dir)), identical(cox_manifest, verify_hazard_stage(cox_dir)))
print(counts)
print(coef[!dynamic & analysis == preferred_name, .(comparison, estimator, estimate, hazard_ratio, p_value)])
print(tests[test %chin% c("pre_all", "pre_SO2", "pre_COD", "pre_path_cod_B"),
  .(analysis, estimator, test, p_value, p_holm)])
print(ties)
seal_hazard_stage(work, root, list(passed = TRUE, code_md5 = code_md5,
  cloglog_manifest_md5 = tools::md5sum(file.path(clog_dir, "manifest.rds")),
  cox_manifest_md5 = tools::md5sum(file.path(cox_dir, "manifest.rds")),
  sensitivity_checkpoint_md5 = unname(resume_md5), session = sessionInfo()))
