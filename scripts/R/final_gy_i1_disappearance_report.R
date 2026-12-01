# Report the common-sample and wider-ASIF terminal-disappearance checks.
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(jsonlite)
})
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")
root <- "output/exit_final_GY_I1_disappearance_20261121"
estimate_dir <- file.path(root, "estimates")
final <- file.path(root, "report")
estimate <- verify_hazard_stage(estimate_dir)
stopifnot(!dir.exists(final), estimate$models == 18L,
  identical(estimate$sources, tools::md5sum(names(estimate$sources))))
tab <- readRDS(file.path(estimate_dir, "tables.rds"))
work <- tempfile(".report_", tmpdir = root)
dir.create(file.path(work, "figures"), recursive = TRUE)
code <- c("scripts/R/final_gy_i1_disappearance_report.R", "scripts/R/final_gy_i1_hazard_helpers.R",
  "scripts/R/i1_latest_regression_helpers.R")
code_md5 <- tools::md5sum(code)

endpoints <- c(common_admin = "Administrative exit, common rows",
  common_disappearance = "ASIF disappearance, common rows",
  wider_disappearance = "ASIF disappearance, wider panel")
methods <- c(cloglog = "Complementary log-log", cox = "City-stratified Cox", linear = "Linear DDD")
path_name <- setNames(paste(hazard_paths$pollutant, hazard_paths$group, sep = intToUtf8(215L)), hazard_paths$path)
st <- tab$coefficients[form == "static"]
stopifnot(nrow(st) == 54L, nrow(tab$pretrend_tests) == 81L)
fit <- tab$fit_samples[form == "static"]
wide_cox <- fit[study == "wider_disappearance" & method == "cox"]
wide_bin <- fit[study == "wider_disappearance" & method == "cloglog"]
zero_weight <- wide_bin$transitions - wide_cox$transitions
stopifnot(zero_weight >= 0L, wide_bin$events == wide_cox$events)
boundary <- fread(file.path(estimate_dir, "common_separating_cells.csv"))
city_path <- "output/geography_2005_audit/reference/mca_2005_codes.csv"
city_md5 <- tools::md5sum(city_path)
city_names <- fread(city_path, encoding = "UTF-8")
names_2005 <- city_names[reference_city_code6 %in% paste0(sort(unique(boundary$city)), "00") &
  code6 == reference_city_code6, .(city = as.integer(substr(code6, 1L, 4L)), name)]
setorder(names_2005, city)
stopifnot(setequal(names_2005$city, boundary$city))
archive_p <- readRDS(file.path(archived_root, "results", "tables", "tests.rds"))
archive_p <- archive_p[definition == "I1" & outcome == "asif_disappearance" & test == "pre_all", p_value]
stopifnot(length(archive_p) == 1L)

fmt_n <- function(x) format(x, big.mark = ",", trim = TRUE, scientific = FALSE)
fmt <- function(x) formatC(x, format = "f", digits = 3L)
fmt_p <- function(x) ifelse(is.na(x), "&mdash;", ifelse(x < 0.001,
  formatC(x, format = "e", digits = 2L), formatC(x, format = "f", digits = 4L)))
wider_support <- if (zero_weight) {
  sprintf("The Cox fit retains %s exits and gives %s non-exit transitions zero weight at its likelihood limit.",
    fmt_n(wide_cox$events), fmt_n(zero_weight))
} else {
  sprintf("The wider Cox fit has finite local fixed effects. All three estimators use the same %s transitions and %s exits after the support screen.",
    fmt_n(wide_cox$transitions), fmt_n(wide_cox$events))
}

html_table <- function(value, caption) {
  header <- paste0("<th scope='col'>", names(value), "</th>", collapse = "")
  body <- vapply(seq_len(nrow(value)), function(i) paste0("<tr><th scope='row'>", value[[1L]][i],
    "</th>", paste0("<td>", unlist(value[i, -1L, with = FALSE]), "</td>", collapse = ""),
    "</tr>"), character(1L))
  paste0("<div class='table'><table><caption>", caption, "</caption><thead><tr>", header,
    "</tr></thead><tbody>", paste(body, collapse = "\n"), "</tbody></table></div>")
}

static_table <- function(method_id) {
  v <- copy(st[method == method_id])
  if (method_id == "linear") {
    v[, `:=`(display = estimate, lower = conf_low, upper = conf_high)]
  } else {
    v[, `:=`(display = hazard_ratio, lower = hr_low, upper = hr_high)]
  }
  v[, cell := paste0(fmt(display), " [", fmt(lower), ", ", fmt(upper),
    "]<small>p = ", fmt_p(p_value), "</small>")]
  wide <- dcast(v, path ~ study, value.var = "cell")
  wide <- wide[match(names(path_name), path)]
  wide[, path := path_name[path]]
  setcolorder(wide, c("path", names(endpoints)))
  setnames(wide, c("Path", unname(endpoints)))
  scale <- if (method_id == "linear") "percentage points of annual exit probability" else "hazard ratios"
  html_table(wide, paste0(methods[[method_id]], " &middot; ", scale, ", city-clustered 95% intervals, and raw p-values"))
}

plot_events <- function(method_id) {
  v <- copy(tab$coefficients[method == method_id & form == "event"])
  reference <- unique(v[, .(path, study)])[, `:=`(year = 2005L, estimate = 0, conf_low = 0, conf_high = 0)]
  v <- rbindlist(list(v, reference), use.names = TRUE, fill = TRUE)
  v[, `:=`(path = factor(path, levels = names(path_name), labels = path_name),
    series = factor(study, levels = names(endpoints), labels = endpoints))]
  if (method_id != "linear") v[, `:=`(estimate = exp(estimate), conf_low = exp(conf_low), conf_high = exp(conf_high))]
  offset <- position_dodge(width = 0.38)
  plot <- ggplot(v, aes(year, estimate, colour = series, shape = series, group = series)) +
    geom_hline(yintercept = if (method_id == "linear") 0 else 1, linewidth = 0.4, colour = "#95a5a6") +
    geom_vline(xintercept = 2005.5, linetype = "dashed", linewidth = 0.4, colour = "#95a5a6") +
    geom_line(position = offset, linewidth = 0.48) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), position = offset, width = 0.12, linewidth = 0.44) +
    geom_point(position = offset, size = 1.8) + facet_wrap(vars(path), ncol = 3) +
    scale_x_continuous(breaks = 2002:2009) + scale_colour_manual(values = c("#1a4f8a", "#b0472f", "#49735e")) +
    labs(x = "Transition year", y = if (method_id == "linear") "Percentage points per 10 target points" else
      "Hazard ratio per 10 target points", colour = NULL, shape = NULL) +
    theme_minimal(base_size = 12) + theme(legend.position = "bottom", panel.grid.minor = element_blank(),
      strip.text = element_text(face = "bold", colour = "#2c3e50"), axis.text.x = element_text(size = 8))
  if (method_id != "linear") plot <- plot + scale_y_log10()
  file <- paste0("figures/", method_id, "_event_study")
  png <- file.path(work, paste0(file, ".png"))
  pdf <- file.path(work, paste0(file, ".pdf"))
  ggsave(png, plot, width = 11, height = 6, dpi = 180, bg = "transparent")
  ggsave(pdf, plot, width = 11, height = 6, device = grDevices::cairo_pdf, bg = "transparent")
  data <- base64_enc(readBin(png, "raw", n = file.info(png)$size))
  paste0("<figure><img src='data:image/png;base64,", data, "' alt='", methods[[method_id]],
    " event-study estimates with city-clustered intervals'><figcaption>", methods[[method_id]],
    " &middot; 2005 reference and 95% intervals. <a href='", file, ".pdf'>Figure PDF</a></figcaption></figure>")
}

counts <- tab$sample_flow[, .(Endpoint = endpoints[study], Stage = stage, Transitions = fmt_n(transitions),
  Firms = fmt_n(firms), Cities = fmt_n(cities), Events = fmt_n(events))]
tests <- copy(tab$pretrend_tests)
test_names <- c(pre_all = "All 18 leads", pre_SO2 = "All 9 SO2 leads", pre_COD = "All 9 COD leads",
  setNames(path_name, paste0("pre_path_", names(path_name))))
setorder(tests, study, method)
tests <- tests[order(match(study, names(endpoints)), match(method, names(methods)), match(test, names(test_names)))]
omnibus <- tests[test == "pre_all", .(Endpoint = endpoints[study], Model = methods[method],
  `F statistic` = fmt(f_statistic), DF = paste(df_num, df_denom, sep = ", "), `Raw p` = fmt_p(p_value))]
details <- tests[test != "pre_all", .(Endpoint = endpoints[study], Model = methods[method],
  Test = test_names[test], DF = paste(df_num, df_denom, sep = ", "), `Raw p` = fmt_p(p_value), `Holm p` = fmt_p(p_holm))]
stopifnot(nrow(omnibus) == 9L, nrow(details) == 72L)
common_p <- tests[study %chin% names(endpoints)[1:2] & method == "cloglog" & test == "pre_all", fmt_p(p_value)]
wide_p <- tests[study == "wider_disappearance" & method == "cloglog" & test == "pre_all", fmt_p(p_value)]
stopifnot(length(common_p) == 2L, length(wide_p) == 1L)

html <- c(
  "<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width, initial-scale=1'>",
  "<title>Final-GY I1 exit robustness | Terminal ASIF disappearance</title>",
  paste0("<style>body{margin:0;background:#fff;color:#172937;font:16px/1.55 system-ui,sans-serif}",
    "main{max-width:1110px;margin:auto;padding:3rem 1.35rem 4rem}h1{font-size:clamp(2rem,5vw,3.15rem);line-height:1.08;letter-spacing:-.04em;margin:.4rem 0 1rem}",
    "h2{color:#173c5d;font-size:1.45rem;margin:2.35rem 0 .55rem}p{max-width:83ch}header{padding-bottom:1.1rem;border-bottom:3px solid #1a4f8a}",
    "small,caption,figcaption,.meta{color:#435463;font-size:.89em}a{color:#1a4f8a; text-underline-offset:.2em}.table{overflow-x:auto;margin:1rem 0 1.3rem}",
    "table{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums;font-size:.88rem}caption{text-align:left;padding-bottom:.5rem}td,th{padding:.52rem .62rem;text-align:right;white-space:nowrap;border-bottom:1px solid #dbe2e7}",
    "th:first-child{text-align:left}thead{background:#eff4f8}td small{display:block}figure{margin:1rem 0 1.5rem}img{display:block;width:100%;height:auto}figcaption{margin-top:.4rem}",
    "details{margin:.6rem 0}summary{cursor:pointer;color:#173c5d;font-weight:650}summary:focus-visible{outline:2px solid #1a4f8a;outline-offset:3px}</style></head><body><main>"),
  "<header><p class='meta'>11th Five-Year Plan &middot; Final-GY &middot; 21 November 2026</p><h1>Terminal disappearance from ASIF</h1>",
  "<p>Six-term I1 exit robustness with complementary log-log, city-stratified Cox, and linear DDD.</p></header>",
  "<section><h2>Outcome and estimation samples</h2>",
  paste0("<p>An ASIF disappearance is assigned to the transition after the last observed ASIF year. Later presence through 2013 under the final firm ID ",
    "or a usable shared CARD group vetoes the event. Administrative exit also requires CARD confirmation of cancellation or revocation within five years. ",
    "Disappearance can capture survey attrition and firms falling below the ASIF reporting threshold as well as closure.</p>"),
  html_table(counts, "Starting and retained transition counts for both exit definitions"),
  sprintf(paste0("<p>The common sample uses registry-observed starting rows with finite binomial support for both endpoints. ",
    "The support check also excludes %s cities where either endpoint exhibits local Cox separation (%s). ",
    "Both endpoints and all three estimators use the exact same rows in the common comparison.</p>"),
    fmt_n(nrow(names_2005)), paste(paste0(names_2005$name, " (", names_2005$city, ")"), collapse = ", ")),
  paste0("<p>The wider sample starts from all eligible ASIF disappearance rows in the archived linear DDD. ", wider_support, "</p>"),
  paste0("<p>All models use the six I1 target-by-industry interactions, the 2006 policy start, and 2005 as the event-study reference. ",
    "Complementary log-log and linear DDD use city-by-year, industry-by-year, and city-by-industry effects. Cox uses city strata over calendar time, ",
    "industry-by-year and city-by-industry effects, and Efron ties. Inference is clustered by city.</p></section>"),
  "<section><h2>Static estimates</h2><p>All estimates are scaled to a 10-percentage-point increase in the city target. The two common columns isolate the change in outcome definition.</p>",
  unlist(lapply(names(methods), static_table), use.names = FALSE), "</section>",
  "<section><h2>Event studies</h2>", unlist(lapply(names(methods), plot_events), use.names = FALSE), "</section>",
  "<section><h2>Pre-trend tests</h2>",
  sprintf(paste0("<p>For complementary log-log, the common-row omnibus p-values are %s for administrative exit and %s for disappearance. ",
    "For wider-panel disappearance, the p-value is %s. The archived linear DDD on all eligible disappearance rows gave a raw p-value of %s.</p>"),
    common_p[1L], common_p[2L], wide_p, fmt_p(archive_p)),
  html_table(omnibus, "Joint Wald tests of all 18 lead coefficients for 2002 through 2004"),
  "<details><summary>Pollutant and path pre-trend tests</summary>",
  html_table(details, "Raw and Holm-adjusted p-values within the two pollutant and six path families"), "</details></section>",
  "<section><h2>Downloads</h2><ul>",
  "<li><a href='../estimates/coefficients.csv'>Model coefficients</a> &middot; <a href='../estimates/pretrend_tests.csv'>Lead tests</a> &middot; <a href='../estimates/fit_samples.csv'>Fit sample sizes</a></li>",
  "<li><a href='../estimates/sample_flow.csv'>Sample flow</a> &middot; <a href='../estimates/support_exclusions.csv'>Support exclusions</a> &middot; <a href='../estimates/common_separating_cells.csv'>Common-sample Cox separation</a></li>",
  "<li><a href='../estimates/cox_risk_sets_wider_disappearance.csv'>Wider Cox risk sets</a> &middot; <a href='../estimates/cox_zero_weight_cells_wider_disappearance.csv'>Wider Cox zero-weight cells</a></li>",
  "</ul></section></main></body></html>"
)
writeLines(enc2utf8(html), file.path(work, "results.html"), useBytes = TRUE)
stopifnot(length(list.files(file.path(work, "figures"))) == 6L,
  identical(estimate, verify_hazard_stage(estimate_dir)), identical(code_md5, tools::md5sum(names(code_md5))),
  identical(city_md5, tools::md5sum(city_path)))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5,
  estimate_manifest_md5 = tools::md5sum(file.path(estimate_dir, "manifest.rds")),
  city_reference_md5 = city_md5, session = sessionInfo()))
invisible(verify_hazard_stage(final))
message("Published the terminal ASIF disappearance report.")
