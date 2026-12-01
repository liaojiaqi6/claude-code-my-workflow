# ============================================================
# ASIF first2004 employment-threshold bridge report
# Author: Jiaqi Liao / project research workflow
# Purpose: Compare strict, emp30/no-last, and emp8/no-last ASIF I1 results.
# Inputs: Three verified releases, emp30 COD events, and gate diagnostics.
# Outputs: Standalone HTML, reusable tables, PNG/PDF figures, manifest.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(42)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
})
setDTthreads(4L)

new_root <- "output/i1_latest_20261110/asif_first2004_emp30_nolast"
new_results_root <- file.path(new_root, "results")
new_gate_root <- file.path(new_root, "gate")
cod_root <- file.path(new_root, "cod_ladder_events", "phase1")
old_root <- "output/i1_latest_20261110/asif_strict_2004_output"
old_results_root <- file.path(old_root, "results")
old_gate_root <- file.path(old_root, "gate")
bridge_root <- "output/i1_latest_20261110/asif_first2004_emp8"
bridge_results_root <- file.path(bridge_root, "results")
bridge_gate_root <- file.path(bridge_root, "gate")
work_root <- file.path(new_root, ".report_work")
final_root <- file.path(new_root, "report")
if (dir.exists(final_root)) stop("Final first2004/emp30_nolast report exists.")
if (dir.exists(work_root)) stop("First2004/emp30/no-last report work directory exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

manifest_paths <- c(
  new_results = file.path(new_results_root, "manifest.rds"),
  new_gate = file.path(new_gate_root, "manifest.rds"),
  cod_events = file.path(cod_root, "manifest.rds"),
  old_results = file.path(old_results_root, "manifest.rds"),
  old_gate = file.path(old_gate_root, "manifest.rds"),
  bridge_results = file.path(bridge_results_root, "manifest.rds"),
  bridge_gate = file.path(bridge_gate_root, "manifest.rds")
)
expected_manifest_md5 <- c(
  new_results = "f3ee70a8b75abf1d5cee4e2edff972f2",
  new_gate = "65df64dd8c6a05934858325028cd72bc",
  cod_events = "ac0fe19381faf32a5d9d33a4e8271de8",
  old_results = "aeb0201a8e5b00cd16356965c9599a93",
  old_gate = "e4df01e843719c20902e1e7aaea3b71e",
  bridge_results = "087a8e38dd46288bfc9cc8f31a9def9f",
  bridge_gate = "aaa9a06fe2ae4337a2097ad686915ee9"
)
stopifnot(identical(
  unname(tools::md5sum(manifest_paths)),
  unname(expected_manifest_md5)
))
manifests <- lapply(manifest_paths, readRDS)
stopifnot(all(vapply(manifests, function(value) {
  value$status %chin% c("complete", "gate_complete; no_regressions_run")
}, logical(1))))

read_result_rds <- function(root, manifest, relative_path) {
  path <- file.path(root, relative_path)
  stopifnot(
    file.exists(path),
    identical(
      unname(tools::md5sum(path)),
      unname(manifest$artifact_md5[relative_path])
    )
  )
  readRDS(path)
}
read_gate_rds <- function(root, manifest, stem) {
  path <- file.path(root, paste0(stem, ".rds"))
  stopifnot(
    file.exists(path),
    identical(
      unname(tools::md5sum(path)),
      unname(manifest$gate_artifact_md5[paste0(stem, ".rds")])
    )
  )
  readRDS(path)
}

new_metadata <- as.data.table(read_result_rds(
  new_results_root, manifests$new_results, "tables/metadata.rds"
))
new_coefficients <- as.data.table(read_result_rds(
  new_results_root, manifests$new_results, "tables/coefficients.rds"
))
new_tests <- as.data.table(read_result_rds(
  new_results_root, manifests$new_results, "tables/tests.rds"
))
old_tests <- as.data.table(read_result_rds(
  old_results_root, manifests$old_results, "tables/tests.rds"
))
bridge_tests <- as.data.table(read_result_rds(
  bridge_results_root, manifests$bridge_results, "tables/tests.rds"
))
cod_metadata <- as.data.table(read_result_rds(
  cod_root, manifests$cod_events, "tables/metadata.rds"
))
cod_coefficients <- as.data.table(read_result_rds(
  cod_root, manifests$cod_events, "tables/coefficients.rds"
))
cod_tests <- as.data.table(read_result_rds(
  cod_root, manifests$cod_events, "tables/tests.rds"
))
sample_flow <- as.data.table(read_gate_rds(
  new_gate_root, manifests$new_gate, "strict_sample_flow"
))
firm_timing <- as.data.table(read_gate_rds(
  new_gate_root, manifests$new_gate, "firm_timing_support"
))
employment_bands <- as.data.table(read_gate_rds(
  new_gate_root, manifests$new_gate, "employment_threshold_diagnostic"
))
new_winsorization <- as.data.table(read_gate_rds(
  new_gate_root, manifests$new_gate, "winsorization_diagnostics"
))
old_winsorization <- as.data.table(read_gate_rds(
  old_gate_root, manifests$old_gate, "winsorization_diagnostics"
))
bridge_winsorization <- as.data.table(read_gate_rds(
  bridge_gate_root, manifests$bridge_gate, "winsorization_diagnostics"
))
bridge_flow <- as.data.table(read_gate_rds(
  bridge_gate_root, manifests$bridge_gate, "strict_sample_flow"
))
bridge_timing <- as.data.table(read_gate_rds(
  bridge_gate_root, manifests$bridge_gate, "firm_timing_support"
))

stopifnot(
  nrow(new_metadata) == 90L,
  nrow(new_coefficients) == 754L,
  nrow(new_tests) == 234L,
  nrow(old_tests) == 234L,
  nrow(bridge_tests) == 234L,
  nrow(cod_metadata) == 6L,
  nrow(cod_coefficients) == 48L,
  nrow(cod_tests) == 18L,
  nrow(new_winsorization) == 6L,
  nrow(old_winsorization) == 6L,
  nrow(bridge_winsorization) == 6L,
  sample_flow[.N, rows] == 889731L,
  sample_flow[.N, firms] == 132894L,
  firm_timing[support_class == "Pre only", firms] == 8730L,
  firm_timing[support_class == "Pre and post", firms] == 124164L,
  bridge_flow[.N, rows] == 1028741L,
  bridge_flow[.N, firms] == 155565L,
  bridge_timing[support_class == "Pre only", firms] == 10362L,
  bridge_timing[support_class == "Pre and post", firms] == 145203L
)

# 1. Labels and helpers --------------------------------------------------

outcome_labels <- c(
  ln_employment = "Employment (log)",
  ln_real_output = "Real output (log)",
  ln_real_sales = "Real sales (log)",
  asinh_real_profit = "Real profit (asinh)",
  asinh_real_va = "Real value added (asinh)",
  ln_real_fixed_capital = "Real fixed capital (log)",
  asinh_real_investment = "Real investment (asinh)",
  investment_rate_change_w005 = "Investment-rate change (winsorized)",
  investment_rate_change_raw = "Investment-rate change (raw)"
)
path_labels <- c(
  so2_S = "SO2×S", so2_C = "SO2×C", so2_B = "SO2×B",
  cod_S = "COD×S", cod_C = "COD×C", cod_B = "COD×B"
)
cod_spec_labels <- c(
  broad = "1 Broad: C+B vs S+N",
  drop_other = "2 Remove SO2-only: C+B vs N",
  exclusive = "3 Remove both-high: C vs N"
)
label_outcome <- function(value) {
  result <- unname(outcome_labels[value])
  result[is.na(result)] <- value[is.na(result)]
  result
}
fmt_int <- function(value) format(round(value), big.mark = ",", scientific = FALSE)
fmt_number <- function(value, digits = 4L) {
  ifelse(is.na(value), "", formatC(value, digits = digits, format = "f"))
}
fmt_p <- function(value) {
  fifelse(
    is.na(value), "",
    fifelse(value < 0.001, format(value, scientific = TRUE, digits = 2),
      sprintf("%.3f", value))
  )
}
html_escape <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  value <- gsub(">", "&gt;", value, fixed = TRUE)
  gsub('"', "&quot;", value, fixed = TRUE)
}
html_table <- function(data, columns, headers) {
  if (!nrow(data)) return("<p>No rows.</p>")
  body <- apply(data[, ..columns], 1L, function(row) {
    paste0("<tr>", paste0("<td>", html_escape(row), "</td>", collapse = ""), "</tr>")
  })
  paste0(
    '<div class="table-wrap"><table><thead><tr>',
    paste0("<th>", html_escape(headers), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste0(body, collapse = "\n"),
    "</tbody></table></div>"
  )
}
theme_project <- function(base_size = 10) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title = element_text(face = "bold", color = "#263746"),
      plot.subtitle = element_text(color = "#52616b"),
      axis.text = element_text(color = "#52616b"),
      axis.title = element_text(color = "#263746"),
      strip.text = element_text(face = "bold"),
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank()
    )
}
save_figure <- function(figure, stem, width, height) {
  paths <- file.path(work_root, "figures", paste0(stem, c(".png", ".pdf")))
  ggsave(paths[1L], figure, width = width, height = height, dpi = 180, bg = "white")
  ggsave(paths[2L], figure, width = width, height = height, bg = "white")
  paths
}

# 2. Comparison tables --------------------------------------------------

new_pre <- new_tests[dynamic & test == "pre_all", .(
  outcome, path_model, emp30_f = f_statistic,
  emp30_p = p_value, emp30_holm = p_holm
)]
bridge_pre <- bridge_tests[dynamic & test == "pre_all", .(
  outcome, path_model, emp8_f = f_statistic,
  emp8_p = p_value, emp8_holm = p_holm
)]
old_pre <- old_tests[dynamic & test == "pre_all", .(
  outcome, path_model, old_f = f_statistic,
  old_p = p_value, old_holm = p_holm
)]
pretrend_comparison <- merge(
  merge(old_pre, new_pre, by = c("outcome", "path_model"), all = TRUE),
  bridge_pre, by = c("outcome", "path_model"), all = TRUE
)
pretrend_comparison[, `:=`(
  outcome_label = label_outcome(outcome),
  old_raw_pass = old_p >= 0.05,
  emp30_raw_pass = emp30_p >= 0.05,
  emp8_raw_pass = emp8_p >= 0.05,
  emp30_minus_old = emp30_p - old_p,
  emp8_minus_emp30 = emp8_p - emp30_p
)]
setorder(pretrend_comparison, outcome, path_model)

sample_overview <- data.table(
  sample = c(
    "Accepted strict: employment>=30, last>=2007",
    "First<=2004, employment>=30, no last restriction",
    "First<=2004, employment>=8, no last restriction"
  ),
  firm_years = c(821206L, 889731L, 1028741L),
  firms = c(118616L, 132894L, 155565L),
  pre_only_firms = c(0L, 8730L, 10362L)
)

cod_pretrend <- cod_tests[test == "pre_all", .(
  outcome,
  outcome_label = label_outcome(outcome),
  ladder_stage,
  comparison,
  f_statistic,
  df_num,
  df_denom,
  p_value,
  p_holm,
  raw_result = fifelse(p_value >= 0.05, "Pass", "Reject"),
  holm_result = fifelse(p_holm >= 0.05, "Pass", "Reject")
)]
new_static_significant <- new_coefficients[
  !dynamic & p_value < 0.05,
  .(
    outcome,
    outcome_label = label_outcome(outcome),
    model_type,
    path_model,
    ladder_stage,
    pollutant_arm,
    path,
    estimate,
    std_error,
    p_value,
    p_holm
  )
]
winsor_bound_comparison <- merge(
  old_winsorization[, .(
    variable,
    old_lower_bound = lower_bound,
    old_upper_bound = upper_bound,
    old_finite_rows = finite_rows
  )],
  new_winsorization[, .(
    variable,
    emp30_lower_bound = lower_bound,
    emp30_upper_bound = upper_bound,
    emp30_finite_rows = finite_rows
  )],
  by = "variable",
  all = TRUE,
  sort = FALSE
)
winsor_bound_comparison <- merge(
  winsor_bound_comparison,
  bridge_winsorization[, .(
    variable,
    emp8_lower_bound = lower_bound,
    emp8_upper_bound = upper_bound,
    emp8_finite_rows = finite_rows
  )],
  by = "variable",
  all = TRUE,
  sort = FALSE
)
headline_holm <- rbindlist(list(
  new_tests[
    dynamic & test == "pre_all" &
      outcome %chin% c("ln_real_output", "ln_real_sales"),
    .(
      key = paste("joint", outcome, path_model, sep = "__"),
      p_holm
    )
  ],
  cod_tests[test == "pre_all", .(
    key = paste("cod_ladder", outcome, ladder_stage, sep = "__"),
    p_holm
  )]
))

stopifnot(
  nrow(pretrend_comparison) == 18L,
  nrow(cod_pretrend) == 6L,
  nrow(headline_holm) == 10L,
  !anyDuplicated(headline_holm$key),
  all(is.finite(headline_holm$p_holm)),
  all(headline_holm$p_holm >= 0.05),
  pretrend_comparison[outcome == "ln_real_output" & path_model == "Six",
    emp30_p > 0.27 & emp30_p < 0.28],
  pretrend_comparison[outcome == "ln_real_sales" & path_model == "Six",
    emp30_p > 0.19 & emp30_p < 0.20],
  cod_pretrend[outcome == "ln_real_output" & ladder_stage == "drop_other",
    p_value > 0.24 & p_value < 0.25],
  cod_pretrend[outcome == "ln_real_sales" & ladder_stage == "drop_other",
    p_value > 0.13 & p_value < 0.14]
)

# 3. Figures ------------------------------------------------------------

pretrend_plot <- rbindlist(list(
  old_pre[, .(outcome, path_model, sample = "Accepted strict", p_value = old_p)],
  new_pre[, .(outcome, path_model, sample = "No last restriction, employment≥30", p_value = emp30_p)],
  bridge_pre[, .(outcome, path_model, sample = "No last restriction, employment≥8", p_value = emp8_p)]
))
pretrend_plot[, `:=`(
  outcome_label = factor(label_outcome(outcome), levels = unname(outcome_labels)),
  plot_p = pmax(p_value, 1e-12)
)]
pretrend_figure <- ggplot(
  pretrend_plot,
  aes(x = outcome_label, y = plot_p, color = sample, group = outcome_label)
) +
  geom_hline(yintercept = 0.05, linetype = "dashed", color = "#b5483a") +
  geom_line(position = position_dodge(width = 0.28), color = "#9aa6ae") +
  geom_point(aes(shape = sample), position = position_dodge(width = 0.28), size = 2.2) +
  facet_wrap(~path_model, ncol = 1) +
  scale_y_log10(
    limits = c(1e-12, 1),
    breaks = c(1e-12, 1e-10, 1e-8, 1e-6, 1e-4, 0.01, 0.05, 0.1, 1),
    labels = function(value) format(value, scientific = TRUE, digits = 1)
  ) +
  scale_color_manual(values = c(
    "Accepted strict" = "#8c9aa5",
    "No last restriction, employment≥30" = "#2468a2",
    "No last restriction, employment≥8" = "#b5483a"
  )) +
  labs(
    title = "Joint pretrend tests across the three ASIF samples",
    subtitle = "Raw all-lead p-values; values below the dashed 5% line reject",
    x = NULL,
    y = "Joint lead-test p-value (log scale)"
  ) +
  theme_project(10) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))
pretrend_files <- save_figure(
  pretrend_figure, "joint_pretrend_three_samples", 13, 8
)

joint_event <- new_coefficients[
  model_type == "Joint" & dynamic & outcome %chin% c(
    "ln_real_output", "ln_real_sales"
  )
]
joint_event[, `:=`(
  outcome_label = factor(
    label_outcome(outcome),
    levels = c("Real output (log)", "Real sales (log)")
  ),
  path_label = factor(unname(path_labels[path]), levels = unname(path_labels))
)]
joint_reference <- unique(joint_event[, .(
  outcome, outcome_label, path_model, path, path_label
)])
joint_reference[, `:=`(
  year = 2005L, estimate = 0, conf_low = 0, conf_high = 0
)]
joint_plot <- rbindlist(list(
  joint_event[, .(
    outcome, outcome_label, path_model, path, path_label,
    year, estimate, conf_low, conf_high
  )],
  joint_reference
), fill = TRUE)
setorder(joint_plot, outcome_label, path_label, path_model, year)
joint_files <- character()
for (outcome_value in c("ln_real_output", "ln_real_sales")) {
  value <- joint_plot[outcome == outcome_value]
  figure <- ggplot(
    value,
    aes(year, estimate, color = path_model, group = path_model)
  ) +
    geom_hline(yintercept = 0, color = "#9aa6ae", linewidth = 0.35) +
    geom_vline(xintercept = 2005.5, color = "#b5483a", linetype = "dashed") +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = 0, alpha = 0.45) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.35) +
    facet_wrap(~path_label, scales = "free_y", ncol = 6) +
    scale_color_manual(values = c(Six = "#2468a2", Four = "#b5483a")) +
    scale_x_continuous(breaks = 2001:2009) +
    labs(
      title = paste0(
        label_outcome(outcome_value),
        ": full-six and restricted-four event studies"
      ),
      subtitle = "Revised sample; 2005 omitted; city-clustered 95% intervals",
      x = NULL,
      y = "Coefficient per 10pp target"
    ) +
    theme_project(10) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1))
  joint_files <- c(joint_files, save_figure(
    figure, paste0("joint_events_", outcome_value, "_emp30_nolast"), 16, 4.8
  ))
}

cod_plot <- copy(cod_coefficients)
cod_plot[, `:=`(
  outcome_label = factor(
    label_outcome(outcome),
    levels = c("Real output (log)", "Real sales (log)")
  ),
  specification_label = factor(
    unname(cod_spec_labels[ladder_stage]),
    levels = unname(cod_spec_labels)
  )
)]
cod_reference <- unique(cod_plot[, .(
  outcome, outcome_label, ladder_stage, specification_label
)])
cod_reference[, `:=`(
  year = 2005L, estimate = 0, conf_low = 0, conf_high = 0
)]
cod_plot <- rbindlist(list(cod_plot, cod_reference), fill = TRUE)
setorder(cod_plot, outcome_label, specification_label, year)
cod_figure <- ggplot(cod_plot, aes(year, estimate)) +
  geom_hline(yintercept = 0, color = "#9aa6ae", linewidth = 0.35) +
  geom_vline(xintercept = 2005.5, color = "#b5483a", linetype = "dashed") +
  geom_ribbon(aes(ymin = conf_low, ymax = conf_high), fill = "#6baed6", alpha = 0.22) +
  geom_line(color = "#2468a2", linewidth = 0.65) +
  geom_point(color = "#2468a2", size = 1.5) +
  facet_grid(outcome_label ~ specification_label, scales = "free_y") +
  scale_x_continuous(breaks = 2001:2009) +
  labs(
    title = "Revised-sample COD ladder event studies",
    subtitle = "2005 omitted; coefficients per 10pp COD target; city-clustered 95% intervals",
    x = NULL,
    y = "Coefficient"
  ) +
  theme_project(10) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))
cod_files <- save_figure(cod_figure, "cod_ladder_events_emp30_nolast", 13.5, 7.5)

# 4. Export tables and HTML ---------------------------------------------

report_tables <- list(
  sample_overview = sample_overview,
  sample_flow = sample_flow,
  firm_timing_support = firm_timing,
  employment_threshold_diagnostic = employment_bands,
  winsor_bound_comparison = winsor_bound_comparison,
  joint_pretrend_comparison = pretrend_comparison,
  cod_ladder_pretrends = cod_pretrend,
  revised_static_significant_raw05 = new_static_significant,
  revised_metadata = new_metadata,
  revised_coefficients = new_coefficients,
  revised_tests = new_tests,
  cod_ladder_coefficients = cod_coefficients,
  cod_ladder_tests = cod_tests
)
for (name in names(report_tables)) {
  saveRDS(report_tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(report_tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")),
    bom = TRUE)
}
saveRDS(
  list(manifests = manifests, tables = report_tables),
  file.path(work_root, "report_bundle.rds")
)

flow_display <- copy(sample_flow)
flow_display[, `:=`(
  rows = fmt_int(rows), firms = fmt_int(firms),
  cities = fmt_int(cities), industries = fmt_int(industries)
)]
timing_display <- copy(firm_timing)
timing_display[, `:=`(firms = fmt_int(firms), firm_years = fmt_int(firm_years))]
overview_display <- copy(sample_overview)
overview_display[, `:=`(
  firm_years = fmt_int(firm_years),
  firms = fmt_int(firms),
  pre_only_firms = fmt_int(pre_only_firms)
)]
pretrend_display <- pretrend_comparison[, .(
  outcome = outcome_label,
  model = path_model,
  old_p = fmt_p(old_p),
  emp30_p = fmt_p(emp30_p),
  emp8_p = fmt_p(emp8_p),
  old_result = fifelse(old_raw_pass, "Pass", "Reject"),
  emp30_result = fifelse(emp30_raw_pass, "Pass", "Reject"),
  emp8_result = fifelse(emp8_raw_pass, "Pass", "Reject")
)]
cod_display <- cod_pretrend[, .(
  outcome = outcome_label,
  specification = unname(cod_spec_labels[ladder_stage]),
  raw_p = fmt_p(p_value),
  holm_p = fmt_p(p_holm),
  raw_result,
  holm_result
)]
static_display <- new_static_significant[, .(
  outcome = outcome_label,
  model = fifelse(model_type == "Joint", path_model, paste(ladder_stage, pollutant_arm)),
  path = fifelse(path %chin% names(path_labels), unname(path_labels[path]), path),
  estimate = fmt_number(estimate),
  se = fmt_number(std_error),
  raw_p = fmt_p(p_value),
  holm_p = fmt_p(p_holm)
)]
winsor_display <- winsor_bound_comparison[, .(
  variable,
  old_lower = fmt_number(old_lower_bound, 2L),
  emp30_lower = fmt_number(emp30_lower_bound, 2L),
  emp8_lower = fmt_number(emp8_lower_bound, 2L),
  old_upper = fmt_number(old_upper_bound, 2L),
  emp30_upper = fmt_number(emp30_upper_bound, 2L),
  emp8_upper = fmt_number(emp8_upper_bound, 2L),
  old_rows = fmt_int(old_finite_rows),
  emp30_rows = fmt_int(emp30_finite_rows),
  emp8_rows = fmt_int(emp8_finite_rows)
)]

overview_table <- html_table(overview_display, names(overview_display),
  c("Sample", "Firm-years", "Firms", "Pre-only firms"))
flow_table <- html_table(flow_display, names(flow_display),
  c("Stage", "Firm-years", "Firms", "Cities", "Industries"))
timing_table <- html_table(timing_display, names(timing_display),
  c("Support", "Firms", "Firm-years", "First min", "First max", "Last min", "Last max"))
pretrend_table <- html_table(pretrend_display, names(pretrend_display),
  c("Outcome", "Model", "Strict raw p", "Emp30 raw p", "Emp8 raw p",
    "Strict 5%", "Emp30 5%", "Emp8 5%"))
cod_table <- html_table(cod_display, names(cod_display),
  c("Outcome", "Specification", "Raw p", "Holm p", "Raw 5%", "Holm 5%"))
static_table <- html_table(static_display, names(static_display),
  c("Outcome", "Model", "Path", "Estimate", "SE", "Raw p", "Holm p"))
winsor_table <- html_table(winsor_display, names(winsor_display),
  c("Variable", "Strict lower", "Emp30 lower", "Emp8 lower",
    "Strict upper", "Emp30 upper", "Emp8 upper",
    "Strict rows", "Emp30 rows", "Emp8 rows"))

css <- paste(
  "body{font-family:Arial,sans-serif;color:#263746;margin:0;background:#f4f6f8;line-height:1.5}",
  ".page{max-width:1250px;margin:auto;background:#fff;padding:42px 58px 70px}",
  "h1{font-size:30px;margin:0 0 8px;color:#1e3850}h2{font-size:22px;margin-top:38px;color:#1e3850}",
  ".lede{font-size:17px;color:#52616b;max-width:1000px}.meta{font-size:13px;color:#6b7b86;margin-bottom:28px}",
  ".metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:22px 0}",
  ".metric{border:1px solid #d7dee3;padding:14px}.metric strong{display:block;font-size:24px;color:#1e3850}",
  ".metric span{font-size:12px;color:#6b7b86}.callout{background:#edf4f8;border-left:5px solid #2468a2;padding:16px 20px;margin:22px 0}",
  ".warning{background:#f8efec;border-left-color:#b5483a}.table-wrap{overflow-x:auto;margin:14px 0 24px}",
  "table{border-collapse:collapse;width:100%;font-size:12px}th{background:#e9eef2;text-align:left;padding:8px;border:1px solid #d7dee3}",
  "td{padding:7px 8px;border:1px solid #e1e6ea;vertical-align:top}img{width:100%;height:auto;border:1px solid #d7dee3;margin:12px 0}",
  "a{color:#2468a2}.foot{font-size:12px;color:#6b7b86;margin-top:40px;border-top:1px solid #d7dee3;padding-top:18px}",
  "@media(max-width:800px){.page{padding:24px}.metrics{grid-template-columns:repeat(2,1fr)}}",
  sep = ""
)
html <- paste0(
  "<!doctype html><html><head><meta charset='utf-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>ASIF first2004/emp30_nolast rerun</title><style>", css, "</style></head>",
  "<body><main class='page'><h1>ASIF I1 rerun: first year ≤ 2004 and employment ≥ 30</h1>",
  "<p class='lede'>This bridge keeps employment ≥ 30 and removes only the last-year ≥ 2007 requirement. It is compared with both the accepted strict sample and the employment ≥ 8 no-last sample. All other cleaning rules, the completed 2004 output formula, outcome construction, fixed effects and inference are retained.</p>",
  "<p class='meta'>Generated 2026-11-12 · 2005 event reference · city-clustered inference · city×year, industry×year and city×industry fixed effects</p>",
  "<div class='metrics'><div class='metric'><strong>889,731</strong><span>revised firm-years</span></div>",
  "<div class='metric'><strong>132,894</strong><span>revised firms</span></div>",
  "<div class='metric'><strong>90 + 6</strong><span>verified core and COD-event models</span></div>",
  "<div class='metric'><strong>8,730</strong><span>pre-only firms</span></div></div>",
  "<div class='callout'><strong>Main production result—raw tests.</strong> All ten headline pretrend tests pass at 5%. Full-six joint p-values are 0.274 for log output and 0.199 for log sales; restricted-four p-values are 0.185 and 0.107. COD-ladder raw p-values range from 0.083 to 0.245. All ten also pass after the predeclared Holm correction.</div>",
  "<div class='callout warning'><strong>Interpretation boundary.</strong> The revised sample contains 8,730 firms observed only before treatment. They supply no post-policy outcome observations, but they can still affect fixed-effect residualization and clustered inference. Better pretrends do not by themselves establish that this sample is the preferred causal estimand. The pooled winsor bounds are also re-estimated on the revised sample, so strict-to-revised differences combine membership and outcome-transformation changes.</div>",
  "<h2>Three-sample bridge</h2>", overview_table,
  "<h2>Emp30/no-last sample flow</h2>", flow_table,
  "<h2>Pre-only and pre/post support</h2>", timing_table,
  "<h2>Joint pretrend comparison</h2>",
  "<img src='figures/joint_pretrend_three_samples.png' alt='Three-sample joint pretrend comparison'>",
  "<p><a href='figures/joint_pretrend_three_samples.pdf'>Download PDF</a></p>",
  pretrend_table,
  "<h2>Outcome-transformation comparison</h2>",
  "<p>The same 0.5/99.5 probabilities are used, but the pooled bounds are recomputed after the sample changes.</p>",
  winsor_table,
  "<h2>Full-six and restricted-four event studies</h2>",
  "<img src='figures/joint_events_ln_real_output_emp30_nolast.png' alt='Joint output event studies'>",
  "<p><a href='figures/joint_events_ln_real_output_emp30_nolast.pdf'>Download output PDF</a></p>",
  "<img src='figures/joint_events_ln_real_sales_emp30_nolast.png' alt='Joint sales event studies'>",
  "<p><a href='figures/joint_events_ln_real_sales_emp30_nolast.pdf'>Download sales PDF</a></p>",
  "<h2>COD ladder event studies</h2>",
  "<img src='figures/cod_ladder_events_emp30_nolast.png' alt='COD ladder event studies'>",
  "<p><a href='figures/cod_ladder_events_emp30_nolast.pdf'>Download PDF</a></p>",
  cod_table,
  "<h2>Static coefficients with raw p&lt;0.05</h2>", static_table,
  "<p>Raw significance is shown for inventory; Holm-adjusted p-values and pretrend diagnostics govern interpretation.</p>",
  "<h2>Downloads</h2><ul>",
  paste0("<li><a href='tables/", names(report_tables), ".csv'>", names(report_tables), "</a></li>", collapse = ""),
  "</ul><p><a href='report_bundle.rds'>Complete RDS bundle</a></p>",
  "<p class='foot'>No sample or specification was selected based on its estimated post-policy coefficient. The accepted strict release remains unchanged. CESD, CARD, and EXIT were not rerun.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(work_root, "results.html"), useBytes = TRUE)

# 5. Seal, publish, and read back ---------------------------------------

artifact_files <- gsub("\\\\", "/", c(
  "results.html", "report_bundle.rds",
  file.path("figures", c(
    "joint_pretrend_three_samples.png", "joint_pretrend_three_samples.pdf",
    "joint_events_ln_real_output_emp30_nolast.png", "joint_events_ln_real_output_emp30_nolast.pdf",
    "joint_events_ln_real_sales_emp30_nolast.png", "joint_events_ln_real_sales_emp30_nolast.pdf",
    "cod_ladder_events_emp30_nolast.png", "cod_ladder_events_emp30_nolast.pdf"
  )),
  file.path("tables", unlist(lapply(names(report_tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE))
))
stopifnot(
  length(artifact_files) == 36L,
  !anyDuplicated(artifact_files),
  setequal(gsub("\\\\", "/", list.files(work_root, recursive = TRUE)), artifact_files),
  all(file.info(c(pretrend_files, joint_files, cod_files))$size > 0)
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- artifact_files
input_files <- c(
  manifest_paths,
  new_coefficients = file.path(new_results_root, "tables", "coefficients.rds"),
  new_tests = file.path(new_results_root, "tables", "tests.rds"),
  new_metadata = file.path(new_results_root, "tables", "metadata.rds"),
  old_tests = file.path(old_results_root, "tables", "tests.rds"),
  bridge_tests = file.path(bridge_results_root, "tables", "tests.rds"),
  cod_coefficients = file.path(cod_root, "tables", "coefficients.rds"),
  cod_tests = file.path(cod_root, "tables", "tests.rds"),
  cod_metadata = file.path(cod_root, "tables", "metadata.rds"),
  sample_flow = file.path(new_gate_root, "strict_sample_flow.rds"),
  firm_timing = file.path(new_gate_root, "firm_timing_support.rds"),
  employment_bands = file.path(new_gate_root, "employment_threshold_diagnostic.rds"),
  new_winsorization = file.path(new_gate_root, "winsorization_diagnostics.rds"),
  old_winsorization = file.path(old_gate_root, "winsorization_diagnostics.rds"),
  bridge_winsorization = file.path(bridge_gate_root, "winsorization_diagnostics.rds"),
  bridge_flow = file.path(bridge_gate_root, "strict_sample_flow.rds"),
  bridge_timing = file.path(bridge_gate_root, "firm_timing_support.rds")
)
report_manifest <- list(
  version = "i1_asif_first2004_emp30_nolast_report_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  input_md5 = tools::md5sum(input_files),
  code_md5 = tools::md5sum("scripts/R/122_i1_asif_first2004_emp30_nolast_report.R"),
  artifact_md5 = artifact_md5,
  table_count = length(report_tables),
  figure_count = 4L,
  session = sessionInfo()
)
saveRDS(report_manifest, file.path(work_root, "manifest.rds"))
if (!file.rename(work_root, final_root)) stop("Failed to publish revised ASIF report.")

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  actual_md5 <- tools::md5sum(file.path(final_root, names(published$artifact_md5)))
  names(actual_md5) <- names(published$artifact_md5)
  html_readback <- paste(readLines(
    file.path(final_root, "results.html"), warn = FALSE, encoding = "UTF-8"
  ), collapse = "\n")
  stopifnot(
    identical(published$status, "complete"),
    identical(actual_md5, published$artifact_md5),
    identical(published$input_md5, tools::md5sum(names(published$input_md5))),
    identical(published$code_md5, tools::md5sum(names(published$code_md5))),
    published$table_count == 13L,
    published$figure_count == 4L,
    grepl("889,731", html_readback, fixed = TRUE),
    grepl("8,730", html_readback, fixed = TRUE),
    grepl("0.274", html_readback, fixed = TRUE),
    grepl("1,028,741", html_readback, fixed = TRUE),
    length(list.files(final_root, recursive = TRUE)) == 37L
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  stopifnot(file.rename(final_root, work_root))
  stop(
    "Revised ASIF report verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published revised ASIF report to ", final_root, ".")
