# ============================================================
# Latest-ASIF I1 technical results report
# Author: Jiaqi Liao / project research workflow
# Purpose: Present the verified I1 release without historical comparisons.
# Inputs: Verified Gate 2 and 114-model regression release.
# Outputs: Transactional HTML report, CSV tables and PNG figures.
# ============================================================

set.seed(20261110)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  # The sealed regression verifier records these package versions. On the
  # Windows user library, packageVersion() requires the namespaces to be loaded.
  library(digest)
  library(fixest)
})

result_root <- "output/i1_latest_20261110/results"
gate_root <- "output/i1_latest_20261110/gate2"
output_parent <- "output/i1_latest_20261110"
work_root <- file.path(output_parent, ".report_work")
final_root <- file.path(output_parent, "report")
if (dir.exists(final_root)) stop("Final report release already exists.")
if (dir.exists(work_root)) stop("Report work directory already exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/94_i1_latest_regression_verify.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)

metadata <- readRDS(file.path(result_root, "tables", "metadata.rds"))
coefficients <- readRDS(file.path(result_root, "tables", "coefficients.rds"))
tests <- readRDS(file.path(result_root, "tables", "tests.rds"))
transformations <- readRDS(file.path(result_root, "tables", "transformations.rds"))
exit_support <- readRDS(file.path(gate_root, "exit_window_support.rds"))
asif_flow <- readRDS(file.path(gate_root, "asif_assignment_flow.rds"))
preferred_flow <- readRDS(file.path(gate_root, "preferred_sample_flow.rds"))
replication_flow <- readRDS(file.path(gate_root, "replication_sample_flow.rds"))
exit_flow <- readRDS(file.path(gate_root, "exit_sample_flow.rds"))

outcome_labels <- c(
  ln_employment = "Employment (log)",
  ln_real_output = "Real output (log)",
  ln_real_sales = "Real sales (log)",
  asinh_real_profit = "Real profit (asinh)",
  asinh_real_va = "Real value added (asinh)",
  ln_real_fixed_capital = "Real fixed capital (log)",
  asinh_real_investment = "Real investment (asinh)",
  investment_rate_change_w005 = "Investment rate (winsorized)",
  investment_rate_change_raw = "Investment rate (raw)",
  ln_cod = "COD emissions (log)",
  ln_so2 = "SO2 emissions (log)",
  ln_cod_intensity = "COD intensity (log)",
  ln_so2_intensity = "SO2 intensity (log)",
  asinh_cod_generation = "COD generation (asinh)",
  asinh_so2_generation = "SO2 generation (asinh)",
  cod_removal_share = "COD removal share",
  so2_removal_share = "SO2 removal share",
  ww_facility = "Wastewater facility",
  exhaust_facility = "Exhaust-gas facility",
  cod_tons = "COD emissions (PPML level)",
  so2_tons = "SO2 emissions (PPML level)",
  asif_disappearance = "ASIF disappearance",
  admin_exit_w5 = "Administrative exit: 注销 or 吊销 (5y)",
  cancel_exit_w5 = "注销 (5y)",
  revoke_exit_w5 = "吊销 (5y)"
)
path_labels <- c(
  so2_S = "SO2 target × SO2-only",
  so2_C = "SO2 target × COD-only",
  so2_B = "SO2 target × both-high",
  cod_S = "COD target × SO2-only",
  cod_C = "COD target × COD-only",
  cod_B = "COD target × both-high"
)
path_order <- names(path_labels)

label_outcome <- function(value) {
  labelled <- unname(outcome_labels[value])
  labelled[is.na(labelled)] <- value[is.na(labelled)]
  labelled
}

fmt_number <- function(value, digits = 3L) {
  ifelse(
    is.na(value), "",
    formatC(value, digits = digits, format = "f", big.mark = ",")
  )
}

fmt_p <- function(value) {
  ifelse(
    is.na(value), "",
    ifelse(value < 0.001, "<0.001", formatC(value, digits = 3L, format = "f"))
  )
}

html_escape <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  value <- gsub(">", "&gt;", value, fixed = TRUE)
  value <- gsub('"', "&quot;", value, fixed = TRUE)
  value
}

html_table <- function(data, columns, headers, class = "data-table") {
  body <- apply(data[, ..columns], 1L, function(row) {
    paste0("<tr>", paste0("<td>", html_escape(row), "</td>", collapse = ""), "</tr>")
  })
  paste0(
    '<div class="table-wrap"><table class="', class, '"><thead><tr>',
    paste0("<th>", html_escape(headers), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste0(body, collapse = "\n"),
    "</tbody></table></div>"
  )
}

add_display_columns <- function(data, exit_units = FALSE) {
  result <- copy(data)
  result[, outcome_label := label_outcome(outcome)]
  result[, path_label := unname(path_labels[path])]
  result[, estimate_display := fmt_number(estimate, if (exit_units) 3L else 4L)]
  result[, ci_display := paste0(
    "[", fmt_number(conf_low, if (exit_units) 3L else 4L), ", ",
    fmt_number(conf_high, if (exit_units) 3L else 4L), "]"
  )]
  result[, p_display := fmt_p(p_value)]
  result[, holm_display := fmt_p(p_holm)]
  result
}

asif_static <- coefficients[
  dataset == "ASIF" & sample == "preferred" & !dynamic & estimator == "OLS"
]
asif_static[, outcome_label := label_outcome(outcome)]
asif_static[, path_label := unname(path_labels[path])]
asif_pretrends <- tests[
  dataset == "ASIF" & sample == "preferred" & dynamic & test == "pre_all",
  .(outcome, p_value, p_holm)
]
asif_pretrends[, `:=`(
  outcome_label = label_outcome(outcome),
  raw_result = fifelse(p_value >= 0.05, "Pass", "Reject"),
  p_display = fmt_p(p_value),
  holm_display = fmt_p(p_holm)
)]

cesd_static <- coefficients[
  dataset == "CESD" & sample == "base" & !dynamic
]
cesd_static[, outcome_label := label_outcome(outcome)]
cesd_static[, path_label := unname(path_labels[path])]
cesd_pretrends <- tests[
  dataset == "CESD" & sample == "base" & dynamic & test == "pre_all",
  .(outcome, p_value, p_holm)
]
cesd_pretrends[, `:=`(
  outcome_label = label_outcome(outcome),
  raw_result = fifelse(p_value >= 0.05, "Pass", "Reject"),
  p_display = fmt_p(p_value),
  holm_display = fmt_p(p_holm)
)]

exit_w5 <- coefficients[
  dataset == "EXIT" & !dynamic &
    outcome %chin% c(
      "asif_disappearance", "admin_exit_w5", "cancel_exit_w5", "revoke_exit_w5"
    )
]
exit_w5[, outcome_label := label_outcome(outcome)]
exit_w5[, path_label := unname(path_labels[path])]
exit_all_signals <- coefficients[
  dataset == "EXIT" & !dynamic & p_value < 0.10,
  .(outcome, path_model, path, estimate, std_error, conf_low, conf_high, p_value, p_holm)
]
exit_all_signals[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]
exit_pretrends <- tests[
  dataset == "EXIT" & dynamic & test == "pre_all",
  .(outcome, path_model, p_value, p_holm)
]
exit_pretrends[, `:=`(
  outcome_label = label_outcome(outcome),
  raw_result = fifelse(p_value >= 0.05, "Pass", "Reject"),
  p_display = fmt_p(p_value),
  holm_display = fmt_p(p_holm)
)]

asif_static_export <- asif_static[, .(
  outcome, outcome_label, path, path_label, estimate, std_error,
  conf_low, conf_high, p_value, p_holm
)]
cesd_static_export <- cesd_static[, .(
  outcome, outcome_label, estimator, path, path_label, estimate, std_error,
  conf_low, conf_high, p_value, p_holm
)]
exit_w5_export <- exit_w5[, .(
  outcome, outcome_label, path_model, path, path_label, estimate_pp = estimate,
  std_error_pp = std_error, conf_low_pp = conf_low, conf_high_pp = conf_high,
  p_value, p_holm
)]
pretrend_export <- rbindlist(list(
  asif_pretrends[, .(dataset = "ASIF", outcome, outcome_label, path_model = "Six", p_value, p_holm, raw_result)],
  cesd_pretrends[, .(dataset = "CESD", outcome, outcome_label, path_model = "Six", p_value, p_holm, raw_result)],
  exit_pretrends[, .(dataset = "EXIT", outcome, outcome_label, path_model, p_value, p_holm, raw_result)]
), fill = TRUE)

fwrite(asif_static_export, file.path(work_root, "tables", "asif_preferred_static.csv"), bom = TRUE)
fwrite(cesd_static_export, file.path(work_root, "tables", "cesd_base_static.csv"), bom = TRUE)
fwrite(exit_w5_export, file.path(work_root, "tables", "exit_w5_six_four.csv"), bom = TRUE)
fwrite(exit_all_signals, file.path(work_root, "tables", "exit_all_windows_raw_p_lt_010.csv"), bom = TRUE)
fwrite(pretrend_export, file.path(work_root, "tables", "joint_pretrend_tests.csv"), bom = TRUE)

draw_forest_panel <- function(data, title, xlab) {
  data <- data[match(path_order, path)]
  y <- rev(seq_len(nrow(data)))
  x_range <- range(c(data$conf_low, data$conf_high, 0), na.rm = TRUE)
  plot(
    data$estimate, y, xlim = x_range, ylim = c(0.5, nrow(data) + 0.5),
    yaxt = "n", ylab = "", xlab = xlab, pch = 19, col = "#145DA0",
    main = title, cex.main = 0.95
  )
  segments(data$conf_low, y, data$conf_high, y, col = "#145DA0", lwd = 1.5)
  abline(v = 0, lty = 2, col = "#5B6573")
  axis(2, at = y, labels = data$path, las = 2, cex.axis = 0.72)
}

png(
  file.path(work_root, "figures", "asif_preferred_static_forest.png"),
  width = 1900, height = 1600, res = 180
)
par(mfrow = c(3, 3), mar = c(4.2, 5.2, 2.5, 1.2), oma = c(1, 0, 3, 0))
for (outcome_name in unique(asif_static$outcome)) {
  draw_forest_panel(
    asif_static[outcome == outcome_name],
    label_outcome(outcome_name),
    "Coefficient per 10pp target"
  )
}
mtext(
  "Preferred ASIF static I1 estimates with city-clustered 95% CIs",
  outer = TRUE, side = 3, line = 1, cex = 1.25, font = 2
)
dev.off()

png(
  file.path(work_root, "figures", "exit_w5_six_four_forest.png"),
  width = 1800, height = 1300, res = 180
)
par(mfrow = c(2, 2), mar = c(4.2, 8.0, 2.8, 1.2), oma = c(1, 0, 3, 0))
for (outcome_name in c(
  "asif_disappearance", "admin_exit_w5", "cancel_exit_w5", "revoke_exit_w5"
)) {
  panel <- exit_w5[outcome == outcome_name]
  panel[, display := paste(path_model, path)]
  panel <- panel[order(path_model, match(path, path_order))]
  y <- rev(seq_len(nrow(panel)))
  x_range <- range(c(panel$conf_low, panel$conf_high, 0), na.rm = TRUE)
  colors <- ifelse(panel$path_model == "Six", "#145DA0", "#A64B2A")
  plot(
    panel$estimate, y, xlim = x_range, ylim = c(0.5, nrow(panel) + 0.5),
    yaxt = "n", ylab = "", xlab = "Percentage points per 10pp target",
    pch = ifelse(panel$path_model == "Six", 19, 17), col = colors,
    main = label_outcome(outcome_name), cex.main = 0.9
  )
  segments(panel$conf_low, y, panel$conf_high, y, col = colors, lwd = 1.5)
  abline(v = 0, lty = 2, col = "#5B6573")
  axis(2, at = y, labels = panel$display, las = 2, cex.axis = 0.65)
}
mtext(
  "Five-year exit estimates: six-term and four-term specifications",
  outer = TRUE, side = 3, line = 1, cex = 1.2, font = 2
)
dev.off()

png(
  file.path(work_root, "figures", "joint_pretrend_overview.png"),
  width = 1900, height = 1200, res = 180
)
pretrend_plot <- pretrend_export[
  !(dataset == "EXIT" & !grepl("(_w5$|disappearance$)", outcome))
]
pretrend_plot[, display := paste(dataset, outcome_label, path_model, sep = " · ")]
pretrend_plot[, score := pmin(-log10(p_value), 12)]
pretrend_plot <- pretrend_plot[order(dataset, score)]
colors <- ifelse(pretrend_plot$p_value < 0.05, "#A64B2A", "#145DA0")
par(mar = c(5, 15, 3, 1))
barplot(
  pretrend_plot$score,
  names.arg = pretrend_plot$display,
  horiz = TRUE,
  las = 1,
  col = colors,
  border = NA,
  xlab = expression(-log[10]("joint all-lead p-value")),
  main = "Joint pre-trend diagnostics (selected primary models)",
  cex.names = 0.72
)
abline(v = -log10(0.05), lty = 2, col = "#5B6573", lwd = 1.5)
dev.off()

asif_signals <- add_display_columns(asif_static[p_value < 0.05])
cesd_signals <- add_display_columns(cesd_static[p_value < 0.05])
exit_w5_display <- add_display_columns(exit_w5, exit_units = TRUE)
asif_pretrend_passes <- sum(asif_pretrends$p_value >= 0.05)
cesd_pretrend_passes <- sum(cesd_pretrends$p_value >= 0.05)
exit_registry_pretrend_passes <- exit_pretrends[
  outcome != "asif_disappearance", sum(p_value >= 0.05)
]
exit_registry_pretrend_total <- exit_pretrends[outcome != "asif_disappearance", .N]

one_row <- function(data, description) {
  if (nrow(data) != 1L) stop("Expected one row for ", description, "; found ", nrow(data), ".")
  data[1L]
}
accepted_stage <- one_row(
  asif_flow[stage == "Accepted ASIF, 2001-2009"], "accepted ASIF stage"
)
preferred_stage <- one_row(
  preferred_flow[stage == "Retain unbalanced observed firms; no pre/post survival screen"],
  "preferred sample stage"
)
replication_stage <- one_row(
  replication_flow[stage == "Confirmed observed city/industry nonmovers"],
  "replication sample stage"
)
exit_stage <- one_row(
  exit_flow[stage == "Observed 2001-2008 risk origins"], "exit risk stage"
)

asif_output_cod_c <- one_row(
  asif_static[outcome == "ln_real_output" & path == "cod_C"], "ASIF output cod_C"
)
asif_sales_cod_c <- one_row(
  asif_static[outcome == "ln_real_sales" & path == "cod_C"], "ASIF sales cod_C"
)
asif_va_cod_c <- one_row(
  asif_static[outcome == "asinh_real_va" & path == "cod_C"], "ASIF value added cod_C"
)
employment_significant_paths <- asif_static[
  outcome == "ln_employment" & p_value < 0.05, path
]
asif_fixed_pretrend <- one_row(
  asif_pretrends[outcome == "ln_real_fixed_capital"], "ASIF fixed-capital pretrend"
)
cesd_ppml_so2_b <- one_row(
  cesd_static[outcome == "so2_tons" & estimator == "PPML" & path == "so2_B"],
  "CESD PPML SO2 so2_B"
)
admin_w1_six_pretrend <- one_row(
  exit_pretrends[outcome == "admin_exit_w1" & path_model == "Six"],
  "one-year combined-exit Six pretrend"
)
cancel_w5_four_so2_b <- one_row(
  exit_w5[outcome == "cancel_exit_w5" & path_model == "Four" & path == "so2_B"],
  "five-year cancellation Four so2_B"
)
admin_w5_four_so2_b <- one_row(
  exit_w5[outcome == "admin_exit_w5" & path_model == "Four" & path == "so2_B"],
  "five-year combined exit Four so2_B"
)
disappearance_six_pretrend <- one_row(
  exit_pretrends[outcome == "asif_disappearance" & path_model == "Six"],
  "ASIF disappearance Six pretrend"
)
asif_pretrend_pass_labels <- paste(
  asif_pretrends[p_value >= 0.05, outcome_label], collapse = ", "
)
stopifnot(
  setequal(employment_significant_paths, c("so2_C", "cod_C")),
  nrow(asif_static[p_holm < 0.05]) == 0L,
  nrow(cesd_static[p_holm < 0.05]) == 0L,
  asif_output_cod_c$p_value < 0.05,
  asif_sales_cod_c$p_value < 0.05,
  asif_va_cod_c$p_value < 0.05,
  asif_fixed_pretrend$p_value < 0.05,
  asif_fixed_pretrend$p_holm >= 0.05,
  cesd_ppml_so2_b$p_value < 0.05,
  admin_w1_six_pretrend$p_value < 0.05,
  admin_w1_six_pretrend$p_holm >= 0.05,
  cancel_w5_four_so2_b$p_value < 0.05,
  admin_w5_four_so2_b$p_value >= 0.05,
  disappearance_six_pretrend$p_holm < 0.05
)

asif_signal_table <- html_table(
  asif_signals,
  c("outcome_label", "path_label", "estimate_display", "ci_display", "p_display", "holm_display"),
  c("Outcome", "Treatment path", "Estimate", "95% CI", "Raw p", "Holm p")
)
cesd_signal_table <- html_table(
  cesd_signals,
  c("outcome_label", "estimator", "path_label", "estimate_display", "ci_display", "p_display", "holm_display"),
  c("Outcome", "Estimator", "Treatment path", "Estimate", "95% CI", "Raw p", "Holm p")
)
asif_pretrend_table <- html_table(
  asif_pretrends[order(outcome_label)],
  c("outcome_label", "raw_result", "p_display", "holm_display"),
  c("Outcome", "Raw 5% decision", "Raw p", "Holm p")
)
cesd_pretrend_table <- html_table(
  cesd_pretrends[order(outcome_label)],
  c("outcome_label", "raw_result", "p_display", "holm_display"),
  c("Outcome", "Raw 5% decision", "Raw p", "Holm p")
)
exit_w5_table <- html_table(
  exit_w5_display[order(outcome_label, path_model, match(path, path_order))],
  c("outcome_label", "path_model", "path_label", "estimate_display", "ci_display", "p_display", "holm_display"),
  c("Outcome", "Model", "Treatment path", "Estimate (pp)", "95% CI", "Raw p", "Holm p")
)

css <- paste(
  "body{font-family:Arial,sans-serif;color:#1f2933;margin:0;background:#f5f7fa;line-height:1.5}",
  ".page{max-width:1180px;margin:auto;background:#fff;padding:42px 58px 70px}",
  "h1{font-size:30px;margin:0 0 8px;color:#17324d}h2{font-size:22px;margin-top:38px;color:#17324d}",
  "h3{font-size:17px;margin-top:28px;color:#294861}.lede{font-size:17px;color:#465867;max-width:900px}",
  ".meta{font-size:13px;color:#667784;margin-bottom:28px}.callout{background:#eef5fa;border-left:5px solid #145da0;padding:16px 20px;margin:22px 0}",
  ".warning{background:#fbf3ed;border-left-color:#a64b2a}.metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:22px 0}",
  ".metric{border:1px solid #d8e0e7;padding:14px}.metric strong{display:block;font-size:24px;color:#17324d}.metric span{font-size:12px;color:#667784}",
  ".table-wrap{overflow-x:auto;margin:14px 0 24px}.data-table{border-collapse:collapse;width:100%;font-size:12px}.data-table th{background:#e9eff4;text-align:left;padding:8px;border:1px solid #d4dde5}.data-table td{padding:7px 8px;border:1px solid #e0e6eb;vertical-align:top}",
  "img.figure{width:100%;height:auto;border:1px solid #d8e0e7;margin:12px 0}.caption{font-size:12px;color:#667784;margin-top:-6px}",
  "code{background:#eef1f4;padding:2px 4px}a{color:#145da0}details{margin:16px 0}summary{font-weight:bold;cursor:pointer}.foot{font-size:12px;color:#667784;margin-top:40px;border-top:1px solid #d8e0e7;padding-top:18px}",
  "@media(max-width:800px){.page{padding:24px}.metrics{grid-template-columns:repeat(2,1fr)}}",
  sep = ""
)

html <- paste0(
  "<!doctype html><html><head><meta charset='utf-8'><title>I1 latest-ASIF results</title><style>",
  css, "</style></head><body><main class='page'>",
  "<h1>11th FYP firm responses: I1 latest-data release</h1>",
  "<p class='lede'>Production, investment, pollution behavior and exit using the accepted 2026-11-10 ASIF–CARD release, with SO2 and COD treatment paths estimated separately.</p>",
  "<p class='meta'>Generated 2026-11-10 · I1 only · 10-percentage-point target scale · city-clustered inference · no historical-estimate comparison</p>",
  "<div class='metrics'>",
  "<div class='metric'><strong>114</strong><span>verified models</span></div>",
  "<div class='metric'><strong>", format(accepted_stage$rows, big.mark = ","), "</strong><span>accepted ASIF 2001–2009 rows</span></div>",
  "<div class='metric'><strong>", format(preferred_stage$rows, big.mark = ","), "</strong><span>preferred nonmover firm-years</span></div>",
  "<div class='metric'><strong>", format(exit_stage$rows, big.mark = ","), "</strong><span>exit risk origins</span></div>",
  "</div>",
  "<div class='callout'><strong>Bottom line.</strong> The latest-data I1 release does not support a broad, robust causal response across firm outcomes. Several preferred-ASIF static coefficients are conventionally significant, but none survives the prespecified static-coefficient Holm correction. Output, sales and value added have non-rejected joint pre-trends; many other ASIF and most CESD outcomes do not. Registry-confirmed exit models have substantially cleaner pre-trends, yet their effects are small and do not survive multiplicity correction.</div>",
  "<h2>Design and data</h2>",
  "<p>The joint-target specification includes six interactions: each city SO2 or COD target (scaled per 10 percentage points) interacted with Post and the SO2-only, COD-only or both-high I1 industry group. The omitted group is neither-high. Fixed effects are city×year, two-digit industry×year and city×industry; standard errors are clustered by city with the frozen small-sample correction.</p>",
  "<ul><li>Preferred ASIF: ", format(preferred_stage$rows, big.mark = ","), " firm-years and ", format(preferred_stage$firms, big.mark = ","), " firms before outcome-specific missingness.</li>",
  "<li>Replication ASIF: ", format(replication_stage$rows, big.mark = ","), " firm-years and ", format(replication_stage$firms, big.mark = ","), " firms.</li>",
  "<li>Exit: combined exact-status endpoint includes <code>注销</code> and <code>吊销</code>; components remain separate. Five-year events are ",
  format(exit_support[outcome == "admin_exit_w5", events], big.mark = ","), " combined, ",
  format(exit_support[outcome == "cancel_exit_w5", events], big.mark = ","), " 注销 and ",
  format(exit_support[outcome == "revoke_exit_w5", events], big.mark = ","), " 吊销.</li></ul>",
  "<h2>ASIF production and investment</h2>",
  "<p>At the raw 5% level, the preferred sample yields ", nrow(asif_signals), " static path coefficients. The main negative patterns are concentrated in COD-target exposure for COD-only industries: real output ", fmt_number(100 * asif_output_cod_c$estimate, 2L), "%, real sales ", fmt_number(100 * asif_sales_cod_c$estimate, 2L), "%, and value added ", fmt_number(asif_va_cod_c$estimate, 4L), " asinh units per 10pp higher target. Employment is positive on SO2-target×COD-only and COD-target×COD-only paths; fixed capital is positive for SO2-target exposure in COD-only industries. Real investment is positive on COD-target exposure in SO2-only industries. These are exploratory because no preferred static coefficient has Holm-adjusted p&lt;0.05.</p>",
  asif_signal_table,
  "<img class='figure' src='figures/asif_preferred_static_forest.png' alt='Preferred ASIF static coefficient forest plots'>",
  "<p class='caption'>All six paths for nine preferred-ASIF outcomes. Horizontal bars are city-clustered 95% confidence intervals. Coefficients are per 10pp target; log outcomes are approximately proportional changes, while asinh and rate outcomes remain in their transformed/native units.</p>",
  "<h3>ASIF dynamic diagnostics</h3>",
  "<p>", asif_pretrend_passes, " of ", nrow(asif_pretrends), " preferred outcome families do not reject the joint pre-2006 leads at the raw 5% level: ", asif_pretrend_pass_labels, ". Fixed capital rejects at the raw level (p=", fmt_p(asif_fixed_pretrend$p_value), ") but not after the pretrend-family Holm adjustment (p=", fmt_p(asif_fixed_pretrend$p_holm), ").</p>",
  asif_pretrend_table,
  "<h2>CESD pollution behavior</h2>",
  "<p>Static OLS estimates show several raw negative SO2-target×both-high associations for emissions, intensity and generation, and the PPML SO2 level estimate is ", fmt_number(cesd_ppml_so2_b$estimate, 4L), " (raw p=", fmt_p(cesd_ppml_so2_b$p_value), "). None of the CESD static coefficients survives the prespecified Holm correction. Only ", cesd_pretrend_passes, " of ", nrow(cesd_pretrends), " CESD outcome families passes the raw joint all-lead test, so these patterns should be treated as descriptive rather than causal.</p>",
  cesd_signal_table,
  cesd_pretrend_table,
  "<h2>Firm exit: combined and component endpoints</h2>",
  "<p>The combined administrative endpoint includes exact normalized status <code>注销</code> or <code>吊销</code>. Both the six-term model and the requested four-term model are estimated on identical rows for every outcome and confirmation window. Among registry outcomes, ", exit_registry_pretrend_passes, " of ", exit_registry_pretrend_total, " six/four outcome-window models pass the raw joint pretrend test; the only rejection is the one-year combined endpoint under the six-term model (raw p=", fmt_p(admin_w1_six_pretrend$p_value), ", Holm p=", fmt_p(admin_w1_six_pretrend$p_holm), ").</p>",
  "<div class='callout warning'><strong>Exit interpretation.</strong> At five years, no six-term combined or component coefficient reaches raw 5% significance. The four-term model gives a +", fmt_number(cancel_w5_four_so2_b$estimate, 4L), " percentage-point SO2-target×both-high estimate for 注销 (raw p=", fmt_p(cancel_w5_four_so2_b$p_value), ") and +", fmt_number(admin_w5_four_so2_b$estimate, 4L), " pp for the combined endpoint (raw p=", fmt_p(admin_w5_four_so2_b$p_value), "); neither survives Holm adjustment. The 吊销 component is imprecisely estimated. ASIF disappearance has larger COD-path coefficients, but the six-term event study rejects pre-trends (Holm p=", fmt_p(disappearance_six_pretrend$p_holm), "), so it is not credible as a clean causal exit result.</div>",
  "<img class='figure' src='figures/exit_w5_six_four_forest.png' alt='Five-year exit coefficient forest plots'>",
  "<p class='caption'>Five-year ASIF disappearance, combined administrative exit, 注销 and 吊销. Units are percentage points per 10pp higher target. Six-term and four-term models use identical estimation rows within each endpoint.</p>",
  "<details><summary>Full five-year exit coefficient table</summary>", exit_w5_table, "</details>",
  "<h2>Pretrend overview and inference discipline</h2>",
  "<img class='figure' src='figures/joint_pretrend_overview.png' alt='Joint pretrend p-value overview'>",
  "<p class='caption'>Bars to the right of the dashed 5% threshold indicate raw rejection of the joint all-lead null. The plot caps −log10(p) at 12 for readability.</p>",
  "<p>Raw p-values describe each coefficient or joint test. Holm p-values control the prespecified familywise error rate within dataset/sample/estimator/model/dynamic families. A non-rejected pretrend is a necessary diagnostic, not proof of parallel trends. A rejected pretrend downgrades causal language even if a static coefficient is significant.</p>",
  "<h2>Measurement and scope notes</h2>",
  "<ul><li>Gross output is structurally missing in 2004 and is not imputed.</li>",
  "<li>Primary investment is the consecutive-year change in original fixed assets, deflated, with no gap interpolation; the rate is reported raw and winsorized at the observed 0.5/99.5 percent bounds (", fmt_number(transformations[outcome == "investment_rate_change_w005", lower_bound], 3L), ", ", fmt_number(transformations[outcome == "investment_rate_change_w005", upper_bound], 3L), ").</li>",
  "<li>Registry-unmatched or ambiguous histories are unknown for registry-confirmed exit, not coded as survivors.</li>",
  "<li>I1 membership is fixed from 2005 pollution intensity. This release does not estimate I3 and does not compare with earlier releases.</li></ul>",
  "<h2>Downloadable result tables</h2><ul>",
  "<li><a href='tables/asif_preferred_static.csv'>Preferred ASIF static estimates</a></li>",
  "<li><a href='tables/cesd_base_static.csv'>CESD static OLS and PPML estimates</a></li>",
  "<li><a href='tables/exit_w5_six_four.csv'>Five-year exit six/four estimates</a></li>",
  "<li><a href='tables/exit_all_windows_raw_p_lt_010.csv'>Exit signals across all windows (raw p&lt;0.10)</a></li>",
  "<li><a href='tables/joint_pretrend_tests.csv'>Joint pretrend tests</a></li></ul>",
  "<p class='foot'>Source: verified I1 latest-data release under <code>output/i1_latest_20261110/results</code>. Exact model objects, samples, coefficients, tests, transformations, hashes and runtime metadata are preserved in the regression release.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(work_root, "results.html"), useBytes = TRUE)

code_paths <- c(
  "scripts/R/95_i1_latest_results_report.R",
  "scripts/R/96_i1_latest_results_report_verify.R"
)
input_paths <- c(
  metadata = file.path(result_root, "tables", "metadata.rds"),
  coefficients = file.path(result_root, "tables", "coefficients.rds"),
  tests = file.path(result_root, "tables", "tests.rds"),
  transformations = file.path(result_root, "tables", "transformations.rds"),
  regression_manifest = file.path(result_root, "manifest.rds"),
  exit_support = file.path(gate_root, "exit_window_support.rds"),
  asif_flow = file.path(gate_root, "asif_assignment_flow.rds"),
  preferred_flow = file.path(gate_root, "preferred_sample_flow.rds"),
  replication_flow = file.path(gate_root, "replication_sample_flow.rds"),
  exit_flow = file.path(gate_root, "exit_sample_flow.rds")
)
code_md5 <- tools::md5sum(code_paths)
input_md5 <- tools::md5sum(input_paths)
artifact_files <- c(
  "results.html",
  file.path("tables", c(
    "asif_preferred_static.csv", "cesd_base_static.csv", "exit_w5_six_four.csv",
    "exit_all_windows_raw_p_lt_010.csv", "joint_pretrend_tests.csv"
  )),
  file.path("figures", c(
    "asif_preferred_static_forest.png", "exit_w5_six_four_forest.png",
    "joint_pretrend_overview.png"
  ))
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- gsub("\\\\", "/", artifact_files)
manifest <- list(
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  code_md5 = code_md5,
  input_md5 = input_md5,
  artifact_md5 = artifact_md5,
  model_count = nrow(metadata),
  coefficient_count = nrow(coefficients),
  test_count = nrow(tests),
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
stopifnot(
  identical(code_md5, tools::md5sum(code_paths)),
  identical(input_md5, tools::md5sum(input_paths)),
  !dir.exists(final_root)
)
if (!file.rename(work_root, final_root)) stop("Failed to publish report release.")

verification_environment <- new.env(parent = globalenv())
verification_error <- tryCatch({
  sys.source(
    "scripts/R/96_i1_latest_results_report_verify.R",
    envir = verification_environment,
    keep.source = FALSE
  )
  NULL
}, error = function(condition) condition)
rm(verification_environment)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop("Report verification failed; publication rolled back: ", conditionMessage(verification_error))
}
message("Published verified technical report to ", file.path(final_root, "results.html"), ".")
