# Standalone HTML report for the approved final-GY continuous I1 run.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: sealed raw, log, Cox and preflight outputs; no microdata shown.
# Outputs: complete shareable HTML, exported figures and aggregate tables.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(digest)
  library(base64enc)
  library(jsonlite)
  library(xml2)
})
source("scripts/R/final_gy_i1_continuous_design.R", encoding = "UTF-8")
set.seed(20261126)

outcomes <- c(ln_employment = "Log employment", ln_real_output = "Log real output",
  ln_real_sales = "Log real sales", asinh_real_profit = "IHS real operating profit",
  asinh_real_va = "IHS real value added", ln_real_fixed_capital = "Log real fixed capital",
  asinh_real_investment = "IHS real investment", investment_rate_change_w005 = "Investment rate",
  investment_rate_change_raw = "Investment rate, unwinsorized", ln_cod = "Log COD emissions",
  ln_so2 = "Log SO2 emissions", ln_cod_intensity = "Log COD per unit of output",
  ln_so2_intensity = "Log SO2 per unit of output", asinh_cod_generation = "IHS COD generation",
  asinh_so2_generation = "IHS SO2 generation", cod_removal_share = "COD removal share",
  so2_removal_share = "SO2 removal share", ww_facility = "Wastewater treatment facility",
  exhaust_facility = "Exhaust treatment facility", cod_tons = "COD emissions in tonnes (PPML)",
  so2_tons = "SO2 emissions in tonnes (PPML)", asif_disappearance = "Terminal ASIF disappearance")
for (k in 1:5) for (p in c("admin", "cancel", "revoke")) {
  outcomes[paste0(p, "_exit_w", k)] <- paste(switch(p, admin = "Administrative exit",
    cancel = "Cancellation only", revoke = "Revocation only"), paste0("(", k, "-year window)"))
}

path_labels <- c(so2_S = "SO2 x SO2 intensity", so2_C = "SO2 x COD intensity",
  cod_S = "COD x SO2 intensity", cod_C = "COD x COD intensity",
  so2_both = "SO2 x both intensities", cod_both = "COD x both intensities")
shape_labels <- c(main4 = "Main four-term", joint6 = "Full six-term",
  restricted4 = "Restricted four-term")
scenario_labels <- c(primary = "Full industrial coverage", primary_cesd = "Main CESD (excludes 44)",
  including44 = "CESD including observed division 44", without44 = "Excluding division 44",
  without22 = "Excluding division 22 (paper)", without22_cesd = "Excluding divisions 44 and 22",
  without3681 = "Excluding division 44 and class 3681", common_endpoints = "Common endpoint rows",
  disappearance_wider = "Wider disappearance rows")
role_labels <- c(eligible = "Eligible outcome rows", binomial = "Binomial support",
  cox_finite = "Finite Cox support", poisson = "Poisson support")
methods <- c(OLS = "OLS", PPML = "PPML", cloglog = "Complementary log-log", Cox = "City-stratified Cox")
scales_label <- c(raw = "Raw", log = "Log")
palette <- c(Raw = "#1a4f8a", Log = "#c0392b")

escape <- function(x) {
  x <- enc2utf8(ifelse(is.na(x), "", as.character(x)))
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub("'", "&#39;", x, fixed = TRUE)
  gsub('"', "&quot;", x, fixed = TRUE)
}
num <- function(x, n = 3L) ifelse(is.na(x), "-", formatC(x, digits = n, format = "f"))
int <- function(x) ifelse(is.na(x), "-", format(x, big.mark = ",", trim = TRUE, scientific = FALSE))
pv <- function(x) ifelse(is.na(x), "-", ifelse(x < .001, formatC(x, format = "e", digits = 2L), num(x)))
ci <- function(lo, hi) paste0("[", num(lo), ", ", num(hi), "]")

table_html <- function(x, title) {
  stopifnot(nrow(x) > 0L)
  keys <- paste0("<th scope='col'>", escape(names(x)), "</th>", collapse = "")
  body <- apply(as.data.frame(x), 1L, function(y) {
    paste0("<tr><td>", paste(escape(y), collapse = "</td><td>"), "</td></tr>")
  })
  paste0("<div class='table-wrap'><table><caption>", escape(title),
    "</caption><thead><tr>", keys, "</tr></thead><tbody>",
    paste(body, collapse = "\n"), "</tbody></table></div>")
}
details <- function(summary, value, open = FALSE) paste0("<details", if (open) " open" else "",
  "><summary>", escape(summary), "</summary>", value, "</details>")

#' Express first slopes at the other pollutant's median and scale product terms.
report_contrasts <- function(c, ref_scales, all_shapes = FALSE) {
  p <- if (all_shapes) copy(c) else copy(c[shape == "main4"])
  stopifnot(all(p$exposure %chin% c("S", "C", "both")))
  row <- ifelse(p$exposure == "S", 1L, 2L)
  multiplier <- ifelse(p$scale == "raw", ref_scales$raw_contrast[row],
    ref_scales$log_contrast[row])
  both <- p$exposure == "both"
  multiplier[both] <- ifelse(p$scale[both] == "raw", prod(ref_scales$raw_contrast),
    prod(ref_scales$log_contrast))
  p[, `:=`(delta = estimate * multiplier, delta_se = std_error * multiplier,
    delta_lo = conf_low * multiplier, delta_hi = conf_high * multiplier)]
  p[, `:=`(display_value = delta, display_lo = delta_lo, display_hi = delta_hi)]
  p[estimator %chin% c("cloglog", "Cox"), `:=`(display_value = exp(delta),
    display_lo = exp(delta_lo), display_hi = exp(delta_hi))]
  p[estimator == "PPML" | startsWith(outcome, "ln_"), `:=`(
    display_value = 100 * expm1(delta), display_lo = 100 * expm1(delta_lo),
    display_hi = 100 * expm1(delta_hi))]
  p[outcome %chin% c("investment_rate_change_w005", "investment_rate_change_raw",
    "cod_removal_share", "so2_removal_share", "ww_facility", "exhaust_facility"), `:=`(
    display_value = 100 * delta, display_lo = 100 * delta_lo, display_hi = 100 * delta_hi)]
  p
}

display_units <- function(y, est) {
  if (est %chin% c("cloglog", "Cox")) return("Hazard ratio")
  if (est == "PPML" || startsWith(y, "ln_")) return("Percent")
  if (startsWith(y, "asinh_")) return("IHS units")
  "Percentage points"
}

comparison_table <- function(d, title, all_paths = FALSE) {
  if (!all_paths) d <- d[own == TRUE]
  l <- d[scale == "raw", .(job_id, path, outcome, scenario, estimator, role,
    Raw = paste(num(display_value), ci(display_lo, display_hi)), `Raw p` = pv(p_value))]
  r <- d[scale == "log", .(job_id, path,
    Log = paste(num(display_value), ci(display_lo, display_hi)), `Log p` = pv(p_value))]
  v <- merge(l, r, by = c("job_id", "path"), sort = FALSE)
  stopifnot(nrow(v) == nrow(l), nrow(l) == nrow(r))
  table_html(v[, .(Outcome = outcomes[outcome], `Target x intensity` = path_labels[path],
    Unit = mapply(display_units, outcome, estimator), Raw, `Raw p`, Log, `Log p`)], title)
}

samples_table <- function(d, title) {
  table_html(d[, .(Outcome = outcomes[outcome], Method = methods[estimator],
    Estimation = role_labels[role], Years = paste(first_year, last_year, sep = "-"),
    Rows = int(nobs), Firms = int(firms), Cities = int(cities), Divisions = int(industries),
    Events = int(events), `Within R2` = num(within_r2))], title)
}

native_table <- function(d, title) {
  stopifnot(uniqueN(d$outcome) == 1L)
  d <- copy(d)
  d[, power := as.integer(path %chin% c("so2_both", "cod_both")) + 1L]
  d[, unit := fifelse(scale == "raw", "Raw: 100 tonnes per RMB 100m", "Log: one doubling")]
  d[power == 2L, unit := paste(unit, "(product)")]
  table_html(d[, .(Specification = shape_labels[shape], Scale = unit,
    `Target x intensity` = path_labels[path], Coefficient = num(estimate, 5L),
    `City SE` = num(std_error, 5L), `95% interval` = ci(conf_low, conf_high),
    `p value` = pv(p_value))], title)
}

pretrend_table <- function(data, title, include_model = FALSE) {
  t <- data[test %chin% c("pre_all", "pre_SO2", "pre_COD")]
  t[, test := fcase(test == "pre_all", "All leads", test == "pre_SO2", "SO2 leads",
    default = "COD leads")]
  t[, `:=`(Outcome = outcomes[outcome], Method = methods[estimator], Scale = scales_label[scale],
    Specification = shape_labels[shape], `Null` = test, Terms = restrictions,
    F = num(F_stat), `p value` = pv(p_value), `Holm p` = pv(p_holm))]
  columns <- c("Outcome", "Method", "Scale", if (include_model) "Specification", "Null", "Terms",
    "F", "p value", "Holm p")
  table_html(t[, ..columns], title)
}

#' Plot each specification in the same physical intensity contrast.
event_plot <- function(d, slug, work, gallery) {
  d <- copy(d)
  stopifnot(!anyNA(d$year), all(d$dynamic), uniqueN(d$outcome) == 1L,
    uniqueN(d$estimator) == 1L, uniqueN(d$shape) == 1L)
  hazard <- d$estimator[1L] %chin% c("cloglog", "Cox")
  baseline <- as.integer(hazard)
  unit <- display_units(d$outcome[1L], d$estimator[1L])
  g <- d[, .(year, scale, path, estimate = display_value, low = display_lo, high = display_hi)]
  reference <- unique(g[, .(scale, path)])[, `:=`(year = reference_year,
    estimate = baseline, low = baseline, high = baseline)]
  g <- rbindlist(list(g, reference), use.names = TRUE)
  g[, series := factor(scales_label[scale], levels = c("Raw", "Log"))]
  g[, panel := factor(path_labels[path], levels = unname(path_labels))]
  dodge <- position_dodge(width = .25)
  fig <- ggplot(g, aes(year, estimate, color = series, shape = series, group = series)) +
    geom_hline(yintercept = baseline, color = "#95a5a6", linewidth = .32) +
    geom_vline(xintercept = 2005.5, color = "#95a5a6", linetype = "dashed", linewidth = .35) +
    geom_line(linewidth = .42, position = dodge) +
    geom_errorbar(aes(ymin = low, ymax = high), width = .12, linewidth = .36, position = dodge) +
    geom_point(size = 1.55, position = dodge) +
    facet_wrap(vars(panel), ncol = 2L, scales = "free_y") +
    scale_color_manual(values = palette) +
    scale_x_continuous(breaks = seq.int(min(g$year), max(g$year))) +
    labs(x = "Year", y = unit, color = NULL, shape = NULL) +
    theme_minimal(base_size = 11) + theme(plot.title = element_text(face = "bold", color = "#2c3e50"),
      axis.title = element_text(color = "#2c3e50"), legend.position = "bottom",
      panel.grid.minor = element_blank(), strip.text = element_text(face = "bold"))
  if (hazard && all(g$low > 0)) fig <- fig + scale_y_log10()
  path <- file.path(work, "figures", paste0(slug, ".png"))
  ggsave(path, fig, width = 9.4, height = 5.1, dpi = 126, bg = "transparent")
  ggsave(sub("png$", "pdf", path), fig, width = 9.4, height = 5.1, bg = "transparent")
  label <- paste(outcomes[d$outcome[1L]], methods[d$estimator[1L]], shape_labels[d$shape[1L]],
    paste0("(", role_labels[d$role[1L]], ")"))
  gallery[[length(gallery) + 1L]] <- data.table(figure = slug, outcome = d$outcome[1L],
    estimator = d$estimator[1L], role = d$role[1L], shape = d$shape[1L],
    years = paste(range(g$year), collapse = "-"))
  # SVG/PNG payload is inline so opening or emailing one HTML keeps all figures.
  markup <- paste0("<figure><img loading='lazy' alt='", escape(paste(label, "event study")),
    "' src='data:image/png;base64,", base64encode(path), "'><figcaption>", escape(label),
    ". Pointwise 95% intervals; 2005 reference; vertical line marks the start of 2006.",
    " Comparisons are on the same physical intensity scale within each panel.</figcaption></figure>")
  list(html = markup, gallery = gallery)
}

read_release <- function() {
  inputs <- file.path(continuous_root, c("preflight", "raw", "log", "cox"))
  manifests <- setNames(lapply(inputs, read_continuous_stage), basename(inputs))
  h <- hash_sha(file.path(inputs, "manifest.rds"))
  stopifnot(identical(manifests$raw$signature$preflight, h[1L]),
    identical(manifests$log$signature$raw, h[2L]), identical(manifests$log$signature$preflight, h[1L]),
    identical(manifests$cox$signature$input_manifests, h[1:3]))
  stages <- lapply(inputs[-1L], function(p) readRDS(file.path(p, "tables.rds")))
  names(stages) <- basename(inputs[-1L])
  pre <- readRDS(file.path(inputs[1L], "preflight.rds"))
  b <- rbindlist(lapply(stages, `[[`, "coefficients"))
  t <- rbindlist(lapply(stages, `[[`, "tests"))
  s <- rbindlist(lapply(stages, `[[`, "samples"), fill = TRUE)
  support <- s[, .(scales = .N, sample_hash = uniqueN(sample_hash)), by = job_id]
  stopifnot(all(support$scales == 2L & support$sample_hash == 1L),
    !anyDuplicated(b[, .(job_id, scale, term)]), !anyDuplicated(t[, .(job_id, scale, test)]))
  list(samples = s, coefficients = b, tests = t, contrasts = report_contrasts(b, pre$exposure_contrasts),
    pre = pre, manifest_sha = h)
}

report_css <- paste0(
  "*{box-sizing:border-box}body{margin:0;background:#f5f7f9;color:#203449;",
  "font:16px/1.55 system-ui,-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif}",
  "main{max-width:1260px;margin:auto;padding:0 32px 60px}header{background:#fff;border-bottom:",
  "1px solid #dce5ec}header .wrap{max-width:1260px;margin:auto;padding:38px 32px 27px}",
  "h1{font-size:clamp(28px,4.8vw,50px);line-height:1.05;margin:.3em 0}h2{line-height:1.14;",
  "margin:0 0 14px}h3{margin:1.2em 0 .45em}p{margin:.55em 0 1em;max-width:100ch}",
  "small,.eyebrow{color:#50677e}.eyebrow{font-size:.8rem;letter-spacing:.1em;text-transform:uppercase;",
  "font-weight:650}.lead{color:#456179;font-size:1.06rem}",
  "nav{position:sticky;top:0;z-index:2;background:#f5f7f9;border-bottom:1px solid #d8e2eb;",
  "display:flex;gap:14px;padding:12px 0;flex-wrap:wrap;font-size:.9rem}",
  "a{color:#194f86;text-underline-offset:3px}section{margin-top:32px;scroll-margin-top:95px}",
  "aside,.note{padding:12px 16px;border-left:4px solid #1a4f8a;background:#eaf1f8;margin:14px 0}",
  ".warn{border-left-color:#9b4e29;background:#fbf0e8}.stats{display:grid;",
  "grid-template-columns:repeat(auto-fit,minmax(165px,1fr));gap:10px;margin:20px 0}",
  ".stats>div{border-top:2px solid #9bb2c9;background:white;padding:9px 12px}",
  ".stats b{display:block;font-size:1.13rem}details{margin:8px 0;background:#fff;",
  "border:1px solid #dce5ed;padding:10px 14px}summary{cursor:pointer;color:#234d75;font-weight:650}",
  "details>summary:not(:only-child){padding-bottom:5px}.table-wrap{overflow:auto;margin:8px 0 16px}",
  "table{border-collapse:collapse;width:100%;background:#fff;font-size:.88rem;font-variant-numeric:tabular-nums}",
  "caption{text-align:left;font-weight:650;margin:.45em 0;color:#304d66}th{text-align:left;",
  "background:#eaf1f8}td,th{padding:7px 10px;border-bottom:1px solid #dce5ed;vertical-align:top}",
  "td:not(:first-child){white-space:nowrap}tbody tr:hover{background:#f1f6fa}",
  "figure{margin:12px 0;background:#fff;padding:10px;border:1px solid #dce5ed}",
  "figure img{width:100%;max-width:1190px;height:auto;display:block;margin:auto}",
  "figcaption{font-size:.83rem;color:#52687c;padding:.5rem 1rem}",
  "code{font-family:ui-monospace,Consolas,monospace;font-size:.9em;overflow-wrap:anywhere}",
  "@media(max-width:670px){main,header .wrap{padding-left:14px;padding-right:14px}",
  "nav{position:static;padding:9px 0}table{font-size:.82rem}section{scroll-margin-top:5px}}",
  "@media print{nav{position:static}body{background:white}details{break-inside:avoid}}")

#' Build the portable main artifact and the aggregate release bundle.
run_continuous_report <- function() {
  a <- read_release()
  pre <- a$pre
  s <- a$samples
  c <- a$contrasts
  b <- a$coefficients
  tests <- a$tests
  work <- tempfile(".report_", tmpdir = continuous_root)
  final <- file.path(continuous_root, "report")
  stopifnot(!file.exists(final), !file.exists(work))
  dir.create(file.path(work, "figures"), recursive = TRUE)
  for (nm in c("samples", "coefficients", "tests", "contrasts")) {
    fwrite(a[[nm]], file.path(work, paste0(nm, ".csv")), bom = TRUE)
  }
  gallery <- list()
  all_events <- report_contrasts(b[dynamic == TRUE], pre$exposure_contrasts, all_shapes = TRUE)
  plot_set <- function(d, slug) {
    selected <- shapes[shapes %chin% d$shape]
    markup <- character()
    for (spec in selected) {
      fig <- event_plot(d[shape == spec], paste(slug, spec, sep = "_"), work, gallery)
      gallery <<- fig$gallery
      markup <- c(markup, if (spec == "main4") fig$html else details(shape_labels[spec], fig$html))
    }
    paste(markup, collapse = "\n")
  }
  flash <- c[!dynamic & own & ((dataset == "ASIF" & scenario == "primary" &
      outcome %chin% c("ln_real_output", "asinh_real_investment")) |
    (dataset == "CESD" & scenario == "primary_cesd" & estimator == "OLS" &
      ((outcome == "ln_so2" & path == "so2_S") | (outcome == "ln_cod" & path == "cod_C"))) |
    (dataset == "EXIT" & scenario == "primary" & role == "binomial" & estimator == "cloglog" &
      outcome == "admin_exit_w5"))]
  needs <- flash[, unique(job_id)]
  preflash <- tests[shape == "main4" & dynamic & test == "pre_all" &
    ((dataset == "ASIF" & scenario == "primary" & outcome %chin% c("ln_real_output", "asinh_real_investment")) |
    (dataset == "CESD" & scenario == "primary_cesd" & outcome %chin% c("ln_so2", "ln_cod")) |
    (dataset == "EXIT" & scenario == "primary" & role == "binomial" & estimator == "cloglog"))]
  fwrite(flash, file.path(work, "headline_contrasts.csv"), bom = TRUE)
  fwrite(preflash, file.path(work, "headline_pretrends.csv"), bom = TRUE)
  saveRDS(list(samples = s, coefficients = b, tests = tests, contrasts = c,
    baseline = pre$exposure_contrasts), file.path(work, "report_data.rds"))
  main_exit <- s[dataset == "EXIT" & scale == "raw" & shape == "main4" & !dynamic &
    estimator == "cloglog" & scenario == "primary" & role == "binomial"]
  raw_log <- function(z, title) comparison_table(z, title, TRUE)
  cox_rows <- pre$cox_exclusions[, .(Rows = sum(n), Events = sum(total)), by = city][order(city)]
  stopifnot(nrow(main_exit) == 1L, length(needs) == 5L)
  asif_so2 <- c[outcome == "ln_real_output" & path == "so2_S" & !dynamic &
    scenario %chin% c("primary", "without44")]
  output_pre <- preflash[outcome == "ln_real_output"]
  output_story <- sprintf(paste0("<p>The SO2-output contrast is %s%% using raw intensity and %s%%",
    " using log intensity. The joint pre-policy lead p-values are %s and %s, respectively.",
    " Excluding electricity and heat, the estimates shrink to %s%% and %s%%;",
    " both confidence intervals include zero.</p>"),
    num(asif_so2[scale == "raw" & scenario == "primary", display_value], 2L),
    num(asif_so2[scale == "log" & scenario == "primary", display_value], 2L),
    pv(output_pre[scale == "raw", p_value]), pv(output_pre[scale == "log", p_value]),
    num(asif_so2[scale == "raw" & scenario == "without44", display_value], 2L),
    num(asif_so2[scale == "log" & scenario == "without44", display_value], 2L))
  headline <- paste0("<section id='highlights'><h2>Key estimates</h2>",
    comparison_table(flash, "Same intensity contrast in the raw and log specifications"),
    "<p>For both models, these comparisons hold the other industry intensity and city target fixed.",
    " Each row uses a 10-percentage-point tighter target under the project's coding and",
    " the fixed 2005 25th-to-75th percentile contrast for the stated pollutant.</p>", output_story,
    "<p>Own-pollutant estimates for logged CESD emissions and five-year exit are imprecise",
    " in both forms. The omnibus leads reject for both CESD emissions series. For five-year exit",
    " they do not reject in the main complementary log-log and finite-support Cox fits.</p>",
    details("Joint pre-policy lead tests for these outcomes", pretrend_table(preflash,
      "Omnibus city-clustered tests (all four slope paths)")), "</section>")

  anchor <- pre$exposure_contrasts[, .(Pollutant = pollutant, `25th percentile` = num(low),
    Median = num(median), `75th percentile` = num(high))]
  intro <- paste0("<section id='design'><h2>Design and units</h2>",
    "<p>Exposure is fixed at the 2005 national division level. The primary regression uses the raw",
    " pollution-to-output ratio. One exposure unit is 100 tonnes per RMB 100 million of industrial",
    " output. A unit in the log robustness specification is a doubling. No quartile grouping,",
    " weighting of the intensity distribution, trimming of city targets, or I3 specification.</p>",
    table_html(anchor, "Fixed NBS intensity benchmarks, tonnes per RMB 100 million (39 divisions)"),
    details("Regression equations and coefficient interpretation", paste0(
      "<p><code>g(E[Y]) = A(city,year) + L(industry,year) + M(city,industry) + Post &times; ",
      "[bSS TS S + bSC TS C + bCS TC S + bCC TC C]</code></p>",
      "<p>TS and TC are signed city targets divided by 10. S and C are the raw industry intensities",
      " divided by 100, or log base 2 of those physical intensities. OLS uses the identity link; PPML",
      " uses the log mean. Exit cloglog uses <code>log[-log(1 - p)]</code>. City-stratified Cox",
      " replaces the city-year fixed effect with a city-specific baseline hazard and handles",
      " same-year ties with Efron's method. Linear exit uses 100 times the binary outcome.</p>",
      "<p>The full six-term model adds each target times the product of the two scores' deviations",
      " from their fixed 39-division medians, interacted with Post. The restricted four-term model",
      " retains both product terms and both own slopes, constraining cross slopes to zero when",
      " the target's own intensity is at its median. That differs from the main four-term model.</p>",
      "<p>Dynamic specifications replace Post with individual year indicators and omit 2005.",
      " Confidence intervals and Wald tests use city-clustered covariance. Holm adjusts the paired",
      " SO2 and COD lead tests within a model. A pre-trend rejection qualifies the policy interpretation.</p>",
      "<p>For logged outcomes, the percent contrast is <code>100[exp(b &times; change)-1]</code>",
      " on the ratio-of-changes scale. Hazard ratios are for the same relative contrast; they",
      " are different from changes in annual exit probability. IHS outcomes remain in IHS units.</p>",
      "<p>In extended-model figures, each single-intensity slope is evaluated at the other",
      " intensity's median. Each product panel is the interaction contrast for a 25th-to-75th",
      " percentile shift in both intensities; it isolates the fitted interaction component.</p>")),
    details("Reading the continuous policy contrast", paste0("<p>Compare two cities whose SO2",
      " targets differ by 10 points and two divisions whose SO2 intensities differ by the values",
      " in the table, holding COD exposure and the COD target fixed. The estimate is the",
      " difference between the resulting post-versus-pre responses, net of the fixed effects.",
      " It is not a total citywide policy effect. The cross slopes let either target's response",
      " vary with the other pollutant's industrial intensity.</p>")), "</section>")

  make_behavior <- function(src, scenario_main, title, scope_title) {
    d <- c[dataset == src & scenario == scenario_main]
    main <- d[!dynamic & estimator == "OLS"]
    blocks <- character()
    for (y in unique(d$outcome)) {
      st <- raw_log(d[outcome == y & !dynamic], "Main four slopes, same physical contrast")
      p <- plot_set(all_events[dataset == src & scenario == scenario_main & outcome == y],
        paste(src, y, sep = "_"))
      ns <- samples_table(s[dataset == src & scenario == scenario_main & scale == "raw" &
        !dynamic & outcome == y & shape == "main4"], "Identical row membership in raw and log")
      lead <- pretrend_table(tests[dataset == src & scenario == scenario_main & outcome == y],
        "Lead tests after the event studies", TRUE)
      nt <- native_table(b[dataset == src & scenario == scenario_main & !dynamic & outcome == y],
        "Native coefficient scale (before contrast conversion)")
      blocks <- c(blocks, details(outcomes[y], paste0(st, p, lead, ns,
        details("All static coefficients by model", nt))))
    }
    paste0("<section id='", tolower(src), "'><h2>", title, "</h2><p>", scope_title, "</p>",
      comparison_table(main, "Main specification, own-pollutant intensity slopes"),
      "<h3>Outcome details, event studies and pre-trend tests</h3>", paste(blocks, collapse = "\n"),
      "</section>")
  }
  production <- make_behavior("ASIF", "primary", "ASIF production and investment",
    paste0("Final-GY firm years with the existing accounting and industry restrictions. Employment",
      " is at least 30 and each firm starts by 2004; no mandatory last year of 2007. The 2004 output",
      " proxy equals product sales minus beginning inventories plus ending inventories. Mining,",
      " manufacturing and utilities enter where the outcome and deflators are available."))
  emissions <- make_behavior("CESD", "primary_cesd", "CESD pollution behavior",
    paste0("The main sample removes electricity and heat (division 44) in every year because the",
      " thermal generation reporting series breaks at 2006. Gas and water remain. Observed division",
      " 44 rows appear in coverage sensitivity only; unreported emissions were not imputed. PPML",
      " uses the emissions mass in tonnes and keeps observed zeros with estimable fixed effects."))

  x <- c[dataset == "EXIT" & outcome == "admin_exit_w5" & scenario == "primary"]
  exit_cases <- unique(x[, .(role, estimator)])
  exit_cases[, ordering := match(paste(role, estimator), c("binomial cloglog", "cox_finite Cox",
    "cox_finite cloglog", "cox_finite OLS", "binomial OLS", "eligible OLS"))]
  setorder(exit_cases, ordering)
  cases_html <- vapply(seq_len(nrow(exit_cases)), function(i) {
    pair <- exit_cases[i]
    part <- x[role == pair$role & estimator == pair$estimator]
    event <- plot_set(all_events[dataset == "EXIT" & outcome == "admin_exit_w5" &
      scenario == "primary" & role == pair$role & estimator == pair$estimator],
      paste("exit", pair$role, pair$estimator, sep = "_"))
    label <- paste(methods[pair$estimator], "-", role_labels[pair$role])
    lead <- pretrend_table(tests[dataset == "EXIT" & scenario == "primary" &
      outcome == "admin_exit_w5" & role == pair$role & estimator == pair$estimator],
      "Lead tests after the event study", TRUE)
    nat <- native_table(b[dataset == "EXIT" & scenario == "primary" & !dynamic &
      outcome == "admin_exit_w5" & role == pair$role & estimator == pair$estimator],
      "Native static coefficient scale")
    details(label, paste0(raw_log(part[dynamic == FALSE], "Main slopes on identical rows"), event,
      lead, details("All static coefficients by model", nat)), i == 1L)
  }, character(1))
  endpoint_summary <- s[dataset == "EXIT" & scenario == "primary" & role == "eligible" &
    !dynamic & scale == "raw" & estimator == "OLS" & shape == "main4" &
    grepl("^admin_exit_w", outcome)]
  setorder(endpoint_summary, outcome)
  confirm <- c[dataset == "EXIT" & scenario == "primary" & role == "eligible" & !dynamic &
    grepl("^admin_exit_w", outcome)]
  other_exit <- c[dataset == "EXIT" & scenario %chin% c("common_endpoints", "disappearance_wider") &
    !dynamic & own]
  exit_robust <- rbindlist(lapply(unique(other_exit$job_id), function(nm) {
    part <- other_exit[job_id == nm]
    data.table(Case = scenario_labels[part$scenario[1L]], Endpoint = outcomes[part$outcome[1L]],
      Method = methods[part$estimator[1L]], `Target x intensity` = path_labels[part[scale == "raw", path]],
      Raw = num(part[scale == "raw", display_value]), Log = num(part[scale == "log", display_value]))
  }))
  exit <- paste0("<section id='exit'><h2>Final-GY firm exit</h2><p>First use five-year administrative",
    " confirmation. An event requires terminal disappearance, a qualifying cancellation or",
    " revocation status, and a registry date within five years of the ASIF origin year.",
    " Later final-GY or eligible CARD-group appearances preclude declaring disappearance.",
    " An unknown administrative endpoint never becomes a non-exit. The regression year is",
    " the destination year of the ASIF transition (2002-2009).</p>",
    raw_log(x[!dynamic & estimator == "cloglog" & role == "binomial"],
      "Primary complementary log-log contrasts (hazard ratios)"),
    samples_table(s[dataset == "EXIT" & scenario == "primary" & outcome == "admin_exit_w5" &
      shape == "main4" & scale == "raw" & !dynamic], "Estimation rows by model"),
    "<p>The Cox comparison uses the same finite risk-set support as its matched log-log and linear",
    " fits. It uses city-specific baselines, with ties handled by Efron's method.</p>",
    if (nrow(cox_rows)) details("Local separation: cities excluded on finite Cox support",
      table_html(cox_rows[, .(City = city, `Removed transitions` = int(Rows),
        `Removed events` = int(Events))], "Changes from complementary log-log support")) else "",
    "<h3>Event studies and pre-trend tests by estimator</h3>", paste(cases_html, collapse = "\n"),
    details("One- through five-year administrative confirmation windows", paste0(
      samples_table(endpoint_summary, "Linear models, outcome-defined support"),
      comparison_table(confirm, "Administrative exit: confirmation-window contrasts"))),
    details("Terminal disappearance compared with administrative exit", table_html(exit_robust,
      "Own slopes on common rows and in the wider disappearance sample. HR for cloglog; pp for OLS.")),
    "</section>")

  sens <- c[!dynamic & own & !(scenario %chin% c("primary", "primary_cesd", "common_endpoints",
    "disappearance_wider"))]
  sx <- join_sens(sens)
  hat <- pre$rank[!dynamic & shape == "main4" & group_id %chin% c(
    "ASIF__primary__ln_real_output__eligible", "CESD__primary_cesd__ln_so2__eligible",
    "CESD__primary_cesd__ln_cod__eligible", "EXIT__primary__admin_exit_w5__binomial")]
  leverage <- rbindlist(lapply(seq_len(nrow(hat)), function(i) {
    row <- hat[i]
    path <- file.path(continuous_root, "preflight", "groups",
      paste0(row$group_id, "__", row$scale, "__hat.csv"))
    z <- fread(path)
    v <- z[order(-share), head(.SD, 2L), by = kind]
    v[, `:=`(dataset = sub("__.*", "", row$group_id),
      outcome = strsplit(row$group_id, "__", fixed = TRUE)[[1L]][3L], scale = row$scale)]
    v
  }))
  fwrite(leverage, file.path(work, "leverage_top.csv"))
  sens_html <- paste0("<section id='robustness'><h2>Coverage and leverage checks</h2>",
    "<p>Compare the main sections with these coverage changes. Paper is division 22; electricity",
    " and heat is division 44. Class 3681 is medical diagnostic and treatment equipment.</p>",
    details("Static own-slope estimates for every coverage change", table_html(sx,
      "Raw and log use the same rows within each coverage scenario")),
    "<p>High design leverage means a city or division provides a large share of the four slopes'",
    " identifying variation after absorbing the fixed effects. It is not an outcome effect. The",
    " exit measure below uses the preflight design weights, not the fitted hazard Hessian.</p>",
    details("Largest two sources of leverage by outcome and scale", table_html(leverage[, .(
      Dataset = dataset, Outcome = outcomes[outcome], Scale = scales_label[scale],
      Level = fifelse(kind == "cic2", "Industry division", "City"), Code = unit,
      `Design leverage (%)` = num(100 * share, 1L))], "Share of residualized four-path design leverage")),
    "</section>")

  # Aggregate data are embedded as hidden CSV payloads; no raw IDs or sidecars.
  names_down <- c("samples", "coefficients", "tests", "contrasts")
  download <- paste(vapply(names_down, function(nm) paste0("<li><a download='", nm,
    ".csv' href='data:text/csv;base64,", base64encode(file.path(work, paste0(nm, ".csv"))), "'>",
    escape(toupper(substr(nm, 1L, 1L))), escape(substring(nm, 2L)), " (CSV)</a></li>"), character(1)),
    collapse = "")
  closing <- paste0("<section id='downloads'><h2>Aggregate results</h2><p>Download annual terms,",
    " lead and nested tests, confidence intervals, and estimation counts. The HTML embeds its",
    " figures and aggregate tables for offline sharing. It contains no firm-level records.</p>",
    "<ul>", download, "</ul><p><small>Data: 2005 NBS industrial reference and the industrial",
    " final-GY release prepared November 23, 2026; November 24 CESD coverage audit.",
    " Numerical validation uses individual-row fixed-effect and Cox fixtures.</small></p></section>")
  cards <- paste0("<div class='stats'><div><small>Model order</small><b>Raw, then log</b></div>",
    "<div><small>Fixed intensity reference</small><b>39 industrial divisions</b></div>",
    "<div><small>Cox and fixed-effect fits</small><b>", int(nrow(s)), "</b></div>",
    "<div><small>Main exit transitions</small><b>", int(main_exit$nobs), "</b></div></div>")
  nav_ids <- c("highlights", "design", "asif", "cesd", "exit", "robustness", "downloads")
  nav_names <- c("Key estimates", "Design", "ASIF", "CESD", "Exit", "Robustness", "Downloads")
  nav <- paste0("<nav aria-label='Report sections'>", paste0("<a href='#", nav_ids, "'>", nav_names,
    "</a>", collapse = ""), "</nav>")
  title <- "11th Five-Year Plan: continuous I1 industry exposure"
  html <- c("<!doctype html>", "<html lang='en'><head><meta charset='utf-8'>",
    "<meta name='viewport' content='width=device-width,initial-scale=1'>",
    paste0("<title>", title, "</title><style>", report_css, "</style></head><body>"),
    paste0("<header><div class='wrap'><p class='eyebrow'>Policy evaluation / November 26, 2026",
      "</p><h1>", title, "</h1><p class='lead'>SO2 and COD city targets interacted with baseline",
      " pollution intensity. Raw levels are primary; logs are the same-sample robustness check.</p>",
      cards, "</div></header><main>"), nav, headline, intro, production, emissions, exit, sens_html,
    closing, "</main></body></html>")
  report <- file.path(work, "index.html")
  writeLines(enc2utf8(html), report, useBytes = TRUE)
  fig <- rbindlist(gallery)
  fwrite(fig, file.path(work, "figure_index.csv"))
  doc <- read_html(report)
  imgs <- xml_attr(xml_find_all(doc, ".//img"), "src")
  stopifnot(length(imgs) == nrow(fig), all(startsWith(imgs, "data:image/png;base64,")),
    identical(html_id_order(doc), nav_ids), length(xml_find_all(doc, ".//a[@download]")) == 4L,
    !length(xml_find_all(doc, ".//link[@href] | .//script[@src]")),
    identical(a$manifest_sha, hash_sha(names(a$manifest_sha))))
  signature <- list(stage = "report", input_manifests = a$manifest_sha,
    code = hash_sha(file.path("scripts/R", c("final_gy_i1_continuous_report.R",
      "final_gy_i1_continuous_design.R"))))
  publish_continuous(work, final, signature, list(figures = nrow(fig), models = nrow(s)))
  message("Verified standalone report with ", nrow(fig), " embedded figures: ", file.path(final, "index.html"))
}

join_sens <- function(sens) {
  raw <- sens[scale == "raw", .(job_id, path, dataset, scenario, outcome, estimator,
    Raw = paste(num(display_value), ci(display_lo, display_hi)))]
  log <- sens[scale == "log", .(job_id, path, Log = paste(num(display_value), ci(display_lo, display_hi)))]
  a <- merge(raw, log, by = c("job_id", "path"), sort = FALSE)
  a[, .(Dataset = dataset, Scenario = scenario_labels[scenario], Outcome = outcomes[outcome],
    `Target x intensity` = path_labels[path], Unit = mapply(display_units, outcome, estimator), Raw, Log)]
}

html_id_order <- function(doc) xml_attr(xml_find_all(doc, ".//main/section"), "id")

if (sys.nframe() == 0L) run_continuous_report()
