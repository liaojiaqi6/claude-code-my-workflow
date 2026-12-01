# ============================================================
# Strict-cleaning ASIF I1 results report
# Author: Jiaqi Liao / project research workflow
# Purpose: Present the verified strict-2004 ASIF rerun.
# Inputs: Verified 90-model results and strict gate diagnostics.
# Outputs: Transactional HTML, tables, event studies and ladders.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(20261112)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(ggplot2)
})

result_root <- "output/i1_latest_20261110/asif_strict_2004_output/results"
gate_root <- "output/i1_latest_20261110/asif_strict_2004_output/gate"
output_root <- "output/i1_latest_20261110/asif_strict_2004_output"
work_root <- file.path(output_root, ".report_work")
final_root <- file.path(output_root, "report")
if (dir.exists(final_root)) stop("Final strict-ASIF report already exists.")
if (dir.exists(work_root)) stop("Strict-ASIF report work directory already exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/103_i1_asif_strict_2004_verify_results.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)
invisible(gc(full = TRUE))

# 1. Inputs and presentation dictionaries --------------------------------

manifest <- readRDS(file.path(result_root, "manifest.rds"))
gate_manifest <- readRDS(file.path(gate_root, "manifest.rds"))
metadata <- as.data.table(readRDS(file.path(result_root, "tables", "metadata.rds")))
coefficients <- as.data.table(readRDS(
  file.path(result_root, "tables", "coefficients.rds")
))
tests <- as.data.table(readRDS(file.path(result_root, "tables", "tests.rds")))
contracts <- as.data.table(readRDS(
  file.path(result_root, "tables", "sample_contracts.rds")
))
comparisons <- as.data.table(readRDS(
  file.path(result_root, "tables", "joint_comparisons.rds")
))
sample_flow <- as.data.table(readRDS(file.path(gate_root, "strict_sample_flow.rds")))
formula_2004 <- as.data.table(readRDS(
  file.path(gate_root, "formula_2004_diagnostic.rds")
))
winsorization <- as.data.table(readRDS(
  file.path(gate_root, "winsorization_diagnostics.rds")
))

input_paths <- c(
  results_manifest = file.path(result_root, "manifest.rds"),
  metadata = file.path(result_root, "tables", "metadata.rds"),
  coefficients = file.path(result_root, "tables", "coefficients.rds"),
  tests = file.path(result_root, "tables", "tests.rds"),
  contracts = file.path(result_root, "tables", "sample_contracts.rds"),
  comparisons = file.path(result_root, "tables", "joint_comparisons.rds"),
  gate_manifest = file.path(gate_root, "manifest.rds"),
  sample_flow = file.path(gate_root, "strict_sample_flow.rds"),
  formula_2004 = file.path(gate_root, "formula_2004_diagnostic.rds"),
  winsorization = file.path(gate_root, "winsorization_diagnostics.rds")
)
input_md5 <- tools::md5sum(input_paths)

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
  so2_S = "SO2 target × SO2-only",
  so2_C = "SO2 target × COD-only",
  so2_B = "SO2 target × both-high",
  cod_S = "COD target × SO2-only",
  cod_C = "COD target × COD-only",
  cod_B = "COD target × both-high",
  so2_pooled = "SO2 pooled comparison",
  cod_pooled = "COD pooled comparison"
)
stage_labels <- c(
  broad = "1 Broad comparison",
  drop_other = "2 Remove other-only",
  exclusive = "3 Remove both-high",
  Six = "4 Full six-term",
  Four = "4 Restricted four-term"
)

label_outcome <- function(value) {
  labelled <- unname(outcome_labels[value])
  labelled[is.na(labelled)] <- value[is.na(labelled)]
  labelled
}

fmt_number <- function(value, digits = 4L) {
  ifelse(is.na(value), "", formatC(value, digits = digits, format = "f", big.mark = ","))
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
  gsub('"', "&quot;", value, fixed = TRUE)
}

html_table <- function(data, columns, headers) {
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
      axis.title = element_text(color = "#263746"),
      axis.text = element_text(color = "#52616b"),
      legend.position = "bottom",
      legend.title = element_blank(),
      strip.text = element_text(face = "bold"),
      panel.grid.minor = element_blank()
    )
}

save_figure <- function(figure, stem, width, height) {
  paths <- file.path(
    work_root, "figures", paste0(stem, c(".png", ".pdf"))
  )
  ggsave(paths[1L], figure, width = width, height = height, dpi = 180, bg = "white")
  ggsave(paths[2L], figure, width = width, height = height, bg = "white")
  paths
}

# 2. Build report tables ---------------------------------------------------

static_ladder <- copy(coefficients[dynamic == FALSE])
static_ladder[, `:=`(
  stage = fifelse(model_type == "Ladder", ladder_stage, path_model),
  stage_label = unname(stage_labels[
    fifelse(model_type == "Ladder", ladder_stage, path_model)
  ]),
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]
static_ladder[, display_label := fifelse(
  model_type == "Ladder",
  stage_label,
  paste(stage_label, path_label, sep = ": ")
)]

joint_static <- coefficients[model_type == "Joint" & dynamic == FALSE]
joint_static[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]
event_coefficients <- coefficients[model_type == "Joint" & dynamic]
event_coefficients[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]
pretrend_tests <- tests[dynamic & test %chin% c("pre_all", "pre_SO2", "pre_COD")]
pretrend_tests[, `:=`(
  outcome_label = label_outcome(outcome),
  raw_result = fifelse(is.na(p_value), "Not defined", fifelse(p_value >= 0.05, "Pass", "Reject")),
  holm_result = fifelse(is.na(p_holm), "Not defined", fifelse(p_holm >= 0.05, "Pass", "Reject"))
)]
key_static <- coefficients[dynamic == FALSE & p_holm < 0.10]
key_static[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]
key_event <- coefficients[dynamic & p_holm < 0.05]
key_event[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]
model_inventory <- metadata[, .(
  models = .N,
  n_min = min(nobs),
  n_max = max(nobs),
  firms_min = min(firms),
  firms_max = max(firms),
  cities_min = min(cities),
  cities_max = max(cities)
), by = .(model_type, path_model, dynamic)]

stopifnot(
  nrow(static_ladder) == 144L,
  nrow(joint_static) == 90L,
  nrow(event_coefficients) == 610L,
  nrow(pretrend_tests) == 54L,
  nrow(key_static) == 2L,
  nrow(key_event) == 3L,
  nrow(contracts) == 18L,
  all(contracts$same_rows),
  nrow(comparisons) == 280L
)

# Fail closed if any headline scientific identity changes.
expected_static_keys <- data.table(
  outcome = c("ln_real_fixed_capital", "asinh_real_investment"),
  model_type = "Joint",
  path_model = "Six",
  path = "cod_S"
)
expected_event_keys <- data.table(
  outcome = c("ln_real_output", "ln_real_output", "ln_real_sales"),
  path_model = "Six",
  path = "so2_C",
  year = c(2006L, 2008L, 2008L)
)
observed_static_keys <- key_static[, .(outcome, model_type, path_model, path)]
observed_event_keys <- key_event[, .(outcome, path_model, path, year)]
all_lead <- pretrend_tests[test == "pre_all"]
final_flow <- sample_flow[
  stage == "At least four years and no within-span gaps after cleaning"
]
stopifnot(
  identical(
    as.data.frame(observed_static_keys[order(outcome)]),
    as.data.frame(expected_static_keys[order(outcome)])
  ),
  all(key_static$estimate > 0),
  identical(
    as.data.frame(observed_event_keys[order(outcome, year)]),
    as.data.frame(expected_event_keys[order(outcome, year)])
  ),
  all_lead[path_model == "Six", sum(p_holm < 0.05)] == 8L,
  all_lead[path_model == "Four", sum(p_holm < 0.05)] == 6L,
  all_lead[
    outcome == "investment_rate_change_raw",
    all(p_holm >= 0.05)
  ],
  all_lead[
    outcome != "investment_rate_change_raw" & path_model == "Six",
    all(p_holm < 0.05)
  ],
  nrow(final_flow) == 1L,
  final_flow$rows == 821206L,
  final_flow$firms == 118616L,
  formula_2004$accepted_2004_rows == 278984L,
  formula_2004$finite_formula_inputs == 278984L,
  formula_2004$reported_gross_output_finite == 0L,
  gate_manifest$formula$expression %chin% c(
    "主营业务产品销售收入千元 - 年初存货千元 + 存货千元",
    paste0(
      "<U+4E3B><U+8425><U+4E1A><U+52A1><U+4EA7><U+54C1>",
      "<U+9500><U+552E><U+6536><U+5165><U+5343><U+5143> - ",
      "<U+5E74><U+521D><U+5B58><U+8D27><U+5343><U+5143> + ",
      "<U+5B58><U+8D27><U+5343><U+5143>"
    )
  )
)

# 3. Figures ---------------------------------------------------------------

figure_files <- character()
for (pollutant_name in c("SO2", "COD")) {
  prefix <- tolower(pollutant_name)
  value <- static_ladder[startsWith(path, prefix)]
  value[, display_label := factor(display_label, levels = rev(unique(display_label)))]
  figure <- ggplot(value, aes(estimate, display_label, color = stage_label)) +
    geom_vline(xintercept = 0, linetype = "dashed", color = "#8795a1") +
    geom_errorbar(
      aes(xmin = conf_low, xmax = conf_high),
      orientation = "y", width = 0, linewidth = 0.42
    ) +
    geom_point(size = 1.5) +
    facet_wrap(~outcome_label, scales = "free_x", ncol = 2) +
    scale_color_manual(values = c(
      "1 Broad comparison" = "#8795a1",
      "2 Remove other-only" = "#d17b0f",
      "3 Remove both-high" = "#20866b",
      "4 Full six-term" = "#2468a2",
      "4 Restricted four-term" = "#b5483a"
    )) +
    labs(
      title = paste("ASIF", pollutant_name, "industry-comparison ladder"),
      subtitle = "Strict panel with completed 2004 output; coefficients per 10pp city target",
      x = "Coefficient with city-clustered 95% CI",
      y = NULL,
      caption = paste(
        "Stages 1–3 change industry populations; stage 4 reports separate paths.",
        "Fixed effects: city×year, industry×year, city×industry."
      )
    ) +
    theme_project(9)
  figure_files <- c(
    figure_files,
    save_figure(figure, paste0("ladder_asif_", prefix), 13, 15)
  )
}

event_index <- unique(event_coefficients[, .(outcome, outcome_label)])
event_links <- vector("list", nrow(event_index))
for (index in seq_len(nrow(event_index))) {
  row <- event_index[index]
  value <- event_coefficients[outcome == row$outcome]
  reference_rows <- unique(value[, .(path_model, path, path_label)])
  reference_rows[, `:=`(
    year = 2005L,
    estimate = 0,
    conf_low = 0,
    conf_high = 0
  )]
  plot_value <- rbindlist(list(
    value[, .(path_model, path, path_label, year, estimate, conf_low, conf_high)],
    reference_rows
  ), fill = TRUE)
  setorder(plot_value, path, path_model, year)
  figure <- ggplot(
    plot_value,
    aes(year, estimate, color = path_model, fill = path_model, group = path_model)
  ) +
    geom_hline(yintercept = 0, color = "#8795a1") +
    geom_vline(xintercept = 2005, linetype = "dashed", color = "#8795a1") +
    geom_ribbon(aes(ymin = conf_low, ymax = conf_high), alpha = 0.12, color = NA) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.35) +
    facet_wrap(~path_label, scales = "free_y", ncol = 3) +
    scale_color_manual(values = c(Six = "#2468a2", Four = "#b5483a")) +
    scale_fill_manual(values = c(Six = "#2468a2", Four = "#b5483a")) +
    scale_x_continuous(breaks = sort(unique(plot_value$year))) +
    labs(
      title = paste(row$outcome_label, "event study"),
      subtitle = "Full six-term and restricted four-term models; omitted 2005 normalized to zero",
      x = "Year",
      y = "Coefficient per 10pp target",
      caption = "Shaded bands are city-clustered 95% confidence intervals; Six/Four rows are identical."
    ) +
    theme_project(9) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1))
  stem <- paste0("event_asif_", row$outcome)
  figure_files <- c(figure_files, save_figure(figure, stem, 12, 7.5))
  event_links[[index]] <- data.table(
    outcome = row$outcome,
    outcome_label = row$outcome_label,
    stem = stem
  )
}
event_link_table <- rbindlist(event_links)
stopifnot(
  nrow(event_link_table) == 9L,
  length(figure_files) == 22L,
  !anyDuplicated(basename(figure_files))
)

# 4. Export tables and HTML -----------------------------------------------

report_tables <- list(
  sample_flow = sample_flow,
  formula_2004_diagnostic = formula_2004,
  winsorization_diagnostics = winsorization,
  model_inventory = model_inventory,
  static_ladder = static_ladder,
  joint_static = joint_static,
  event_coefficients = event_coefficients,
  pretrend_tests = pretrend_tests,
  key_static_holm10 = key_static,
  key_event_holm05 = key_event,
  sample_contracts = contracts,
  joint_comparisons = comparisons,
  event_figure_index = event_link_table
)
expected_report_table_names <- c(
  "sample_flow", "formula_2004_diagnostic", "winsorization_diagnostics",
  "model_inventory", "static_ladder", "joint_static", "event_coefficients",
  "pretrend_tests", "key_static_holm10", "key_event_holm05",
  "sample_contracts", "joint_comparisons", "event_figure_index"
)
expected_figure_stems <- c(
  "ladder_asif_so2", "ladder_asif_cod",
  paste0("event_asif_", names(outcome_labels))
)
stopifnot(
  identical(names(report_tables), expected_report_table_names),
  setequal(tools::file_path_sans_ext(basename(figure_files)), expected_figure_stems)
)
for (name in names(report_tables)) {
  saveRDS(report_tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(report_tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")), bom = TRUE)
}
saveRDS(report_tables, file.path(work_root, "report_bundle.rds"))

flow_display <- copy(sample_flow)
for (name in intersect(c("rows", "firms"), names(flow_display))) {
  flow_display[, (name) := format(get(name), big.mark = ",", scientific = FALSE)]
}
flow_table <- html_table(
  flow_display,
  names(flow_display),
  gsub("_", " ", tools::toTitleCase(names(flow_display)))
)
pretrend_display <- pretrend_tests[test == "pre_all", .(
  outcome = outcome_label,
  model = path_model,
  raw_p = fmt_p(p_value),
  holm_p = fmt_p(p_holm),
  raw_result,
  holm_result
)]
pretrend_table <- html_table(
  pretrend_display,
  names(pretrend_display),
  c("Outcome", "Model", "Raw p", "Holm p", "Raw 5%", "Holm 5%")
)
static_display <- key_static[, .(
  outcome = outcome_label,
  model = path_model,
  path = path_label,
  estimate = fmt_number(estimate),
  standard_error = fmt_number(std_error),
  raw_p = fmt_p(p_value),
  holm_p = fmt_p(p_holm)
)]
static_table <- html_table(
  static_display,
  names(static_display),
  c("Outcome", "Model", "Path", "Estimate", "SE", "Raw p", "Holm p")
)
event_details <- paste(vapply(seq_len(nrow(event_link_table)), function(index) {
  row <- event_link_table[index]
  paste0(
    "<details><summary>", html_escape(row$outcome_label), "</summary>",
    "<img src='figures/", row$stem, ".png' alt='ASIF event study for ",
    html_escape(row$outcome_label), "'>",
    "<p><a href='figures/", row$stem, ".pdf'>Download PDF</a></p></details>"
  )
}, character(1)), collapse = "\n")

css <- paste(
  "body{font-family:Arial,sans-serif;color:#263746;margin:0;background:#f4f6f8;line-height:1.5}",
  ".page{max-width:1200px;margin:auto;background:#fff;padding:42px 58px 70px}",
  "h1{font-size:30px;margin:0 0 8px;color:#1e3850}h2{font-size:22px;margin-top:38px;color:#1e3850}",
  ".lede{font-size:17px;color:#52616b;max-width:950px}.meta{font-size:13px;color:#6b7b86;margin-bottom:28px}",
  ".metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:22px 0}",
  ".metric{border:1px solid #d7dee3;padding:14px}.metric strong{display:block;font-size:24px;color:#1e3850}",
  ".metric span{font-size:12px;color:#6b7b86}.callout{background:#edf4f8;border-left:5px solid #2468a2;padding:16px 20px;margin:22px 0}",
  ".warning{background:#f8efec;border-left-color:#b5483a}.table-wrap{overflow-x:auto;margin:14px 0 24px}",
  "table{border-collapse:collapse;width:100%;font-size:12px}th{background:#e9eef2;text-align:left;padding:8px;border:1px solid #d7dee3}",
  "td{padding:7px 8px;border:1px solid #e1e6ea;vertical-align:top}img{width:100%;height:auto;border:1px solid #d7dee3;margin:12px 0}",
  "a{color:#2468a2}details{margin:16px 0}summary{font-weight:bold;cursor:pointer}.foot{font-size:12px;color:#6b7b86;margin-top:40px;border-top:1px solid #d7dee3;padding-top:18px}",
  "@media(max-width:800px){.page{padding:24px}.metrics{grid-template-columns:repeat(2,1fr)}}",
  sep = ""
)
html <- paste0(
  "<!doctype html><html><head><meta charset='utf-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>Strict ASIF I1 rerun</title><style>", css, "</style></head>",
  "<body><main class='page'><h1>Strict ASIF I1 rerun with completed 2004 output</h1>",
  "<p class='lede'>Production and investment results after imposing the approved firm-history, accounting-consistency, employment, continuity and pooled winsorization restrictions. Gross output in 2004 is constructed as main-business product sales minus beginning inventory plus ending inventory.</p>",
  "<p class='meta'>Generated 2026-11-12 · I1 only · OLS · coefficients per 10pp target · city-clustered inference</p>",
  "<div class='metrics'><div class='metric'><strong>821,206</strong><span>strict panel rows</span></div>",
  "<div class='metric'><strong>118,616</strong><span>strict panel firms</span></div>",
  "<div class='metric'><strong>90</strong><span>verified models</span></div>",
  "<div class='metric'><strong>18/18</strong><span>identical Six/Four row contracts</span></div></div>",
  "<div class='callout'><strong>Headline.</strong> Only two static coefficients remain below 10% after Holm correction: positive COD-target cross-path estimates for fixed capital and real investment in the full six-term model. Neither should be read causally because the joint event-study pre-trend tests reject for those outcomes.</div>",
  "<div class='callout warning'><strong>Event-study warning.</strong> At the 5% Holm-adjusted level, the joint all-lead test rejects for eight of nine outcomes in the full six-term model and six of nine outcomes in the restricted four-term model. The raw investment-rate change is the only outcome that passes in both models. Static estimates are therefore descriptive unless supported by a narrower credible specification.</div>",
  "<h2>Strict sample flow</h2>", flow_table,
  "<h2>Static estimates surviving Holm correction at 10%</h2>", static_table,
  "<h2>Joint all-lead pre-trend tests</h2>", pretrend_table,
  "<h2>SO2 industry-comparison ladder</h2>",
  "<img src='figures/ladder_asif_so2.png' alt='ASIF SO2 industry comparison ladder'>",
  "<p><a href='figures/ladder_asif_so2.pdf'>Download SO2 ladder PDF</a></p>",
  "<h2>COD industry-comparison ladder</h2>",
  "<img src='figures/ladder_asif_cod.png' alt='ASIF COD industry comparison ladder'>",
  "<p><a href='figures/ladder_asif_cod.pdf'>Download COD ladder PDF</a></p>",
  "<h2>Full-six and restricted-four event studies</h2>",
  "<p>Every Six/Four comparison uses identical rows within outcome and static/event status. The four-term model omits SO2×COD-only and COD×SO2-only paths; those facets therefore show only the full model.</p>",
  event_details,
  "<h2>Downloadable tables</h2><ul>",
  paste0("<li><a href='tables/", names(report_tables), ".csv'>", names(report_tables), "</a></li>", collapse = ""),
  "</ul><p><a href='report_bundle.rds'>Download complete RDS bundle</a></p>",
  "<p class='foot'>Source: verified strict-2004 ASIF release. Fixed effects are city×year, industry×year and city×industry; small-sample correction and Holm families match the accepted I1 workflow. Historical releases were not overwritten.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(work_root, "results.html"), useBytes = TRUE)

# 5. Seal, publish and read back ------------------------------------------

expected_artifact_files <- gsub("\\\\", "/", c(
  "results.html",
  "report_bundle.rds",
  file.path("tables", unlist(lapply(expected_report_table_names, function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE)),
  file.path("figures", unlist(lapply(expected_figure_stems, function(stem) {
    paste0(stem, c(".png", ".pdf"))
  }), use.names = FALSE))
))
stopifnot(
  length(expected_artifact_files) == 50L,
  !anyDuplicated(expected_artifact_files),
  setequal(
    gsub("\\\\", "/", list.files(work_root, recursive = TRUE, all.files = TRUE, no.. = TRUE)),
    expected_artifact_files
  )
)
artifact_md5 <- tools::md5sum(file.path(work_root, expected_artifact_files))
names(artifact_md5) <- expected_artifact_files
report_manifest <- list(
  version = "i1_asif_strict_2004_report_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  source_manifest_md5 = tools::md5sum(file.path(result_root, "manifest.rds")),
  input_md5 = input_md5,
  report_code_md5 = tools::md5sum("scripts/R/104_i1_asif_strict_2004_report.R"),
  artifact_md5 = artifact_md5,
  table_count = length(report_tables),
  figure_stem_count = length(figure_files) / 2L,
  session = sessionInfo()
)
saveRDS(report_manifest, file.path(work_root, "manifest.rds"))
if (!file.rename(work_root, final_root)) stop("Failed to publish strict-ASIF report.")

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  actual_files <- gsub("\\\\", "/", list.files(
    final_root, recursive = TRUE, all.files = TRUE, no.. = TRUE
  ))
  expected_files <- c("manifest.rds", expected_artifact_files)
  published_md5 <- tools::md5sum(
    file.path(final_root, names(published$artifact_md5))
  )
  names(published_md5) <- names(published$artifact_md5)
  published_html <- paste(
    readLines(file.path(final_root, "results.html"), encoding = "UTF-8"),
    collapse = "\n"
  )
  stopifnot(
    identical(published$status, "complete"),
    published$table_count == 13L,
    published$figure_stem_count == 11L,
    length(published$artifact_md5) == 50L,
    setequal(actual_files, expected_files),
    setequal(names(published$artifact_md5), expected_artifact_files),
    identical(published_md5, published$artifact_md5),
    identical(published$input_md5, tools::md5sum(names(input_md5))),
    identical(
      published$source_manifest_md5,
      tools::md5sum(file.path(result_root, "manifest.rds"))
    ),
    identical(
      published$report_code_md5,
      tools::md5sum(names(published$report_code_md5))
    ),
    grepl("completed 2004 output", published_html, fixed = TRUE),
    grepl("Event-study warning", published_html, fixed = TRUE)
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  stopifnot(file.rename(final_root, work_root))
  stop(
    "Strict-ASIF report verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published verified strict-ASIF report to ", final_root, ".")
