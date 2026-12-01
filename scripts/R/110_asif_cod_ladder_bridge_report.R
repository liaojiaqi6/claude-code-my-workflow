# ============================================================
# ASIF COD ladder and sample-bridge report
# Author: Jiaqi Liao / project research workflow
# Purpose: Present COD ladder event studies and nested sample effects.
# Inputs: Authenticated Phase 1 and Phase 2 releases.
# Outputs: Standalone HTML, PNG/PDF figures, CSV/RDS tables, manifest.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(42)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(scales)
})
setDTthreads(4L)

release_root <-
  "output/i1_latest_20261110/asif_cod_ladder_events_20261112"
phase1_root <- file.path(release_root, "phase1")
phase2_root <- file.path(release_root, "phase2_sample_bridge")
phase1_manifest_path <- file.path(phase1_root, "manifest.rds")
phase2_manifest_path <- file.path(phase2_root, "manifest.rds")
report_work <- file.path(release_root, ".report_work")
report_final <- file.path(release_root, "report")
if (dir.exists(report_final)) stop("Final COD ladder bridge report exists.")
if (dir.exists(report_work)) stop("COD ladder bridge report work directory exists.")
dir.create(file.path(report_work, "figures"), recursive = TRUE)
dir.create(file.path(report_work, "tables"), recursive = TRUE)

expected_manifest_md5 <- c(
  phase1 = "5d60316c4da37c44ad2486435e2cc2fb",
  phase2 = "63ba6422f02143a60d72b76c6448ab58"
)
manifest_paths <- c(
  phase1 = phase1_manifest_path,
  phase2 = phase2_manifest_path
)
stopifnot(identical(
  unname(tools::md5sum(manifest_paths)),
  unname(expected_manifest_md5)
))
phase1_manifest <- readRDS(phase1_manifest_path)
phase2_manifest <- readRDS(phase2_manifest_path)
stopifnot(
  identical(phase1_manifest$status, "complete"),
  identical(phase2_manifest$status, "complete")
)

read_verified_csv <- function(root, manifest, relative_path) {
  path <- file.path(root, relative_path)
  stopifnot(
    file.exists(path),
    identical(
      unname(tools::md5sum(path)),
      unname(manifest$artifact_md5[relative_path])
    )
  )
  fread(path)
}

phase1_coefficients <- read_verified_csv(
  phase1_root, phase1_manifest, "tables/coefficients.csv"
)
phase1_tests <- read_verified_csv(
  phase1_root, phase1_manifest, "tables/tests.csv"
)
bridge_tests <- read_verified_csv(
  phase2_root, phase2_manifest, "tables/tests.csv"
)
stage_flow <- read_verified_csv(
  phase2_root, phase2_manifest, "tables/stage_flow.csv"
)
endpoint_samples <- read_verified_csv(
  phase2_root, phase2_manifest, "tables/endpoint_sample_metadata.csv"
)
strict_endpoint_tests <- read_verified_csv(
  phase2_root, phase2_manifest, "tables/strict_endpoint_tests.csv"
)
sample_nesting <- read_verified_csv(
  phase2_root, phase2_manifest, "tables/sample_nesting.csv"
)

stopifnot(
  nrow(phase1_coefficients) == 48L,
  nrow(phase1_tests) == 18L,
  nrow(bridge_tests) == 120L,
  nrow(stage_flow) == 5L,
  nrow(endpoint_samples) == 8L,
  nrow(strict_endpoint_tests) == 24L,
  sample_nesting[stage_order > 1L, all(candidate_nested_in_previous)],
  sample_nesting[stage_order > 1L, all(used_nested_in_previous)]
)

# 1. Labels, formats, and theme -----------------------------------------

stage_labels <- c(
  current_identity = "1 Current identity base",
  add_span = "2 Add 2004–2007 span",
  add_core_employment = "3 Add core + employment",
  add_accounting = "4 Add accounting checks",
  strict_final = "5 Add ≥4 years + no gaps",
  sealed_strict_transformations = "6 Sealed strict endpoint"
)
spec_labels <- c(
  broad = "1 Broad: C+B vs S+N",
  drop_other = "2 Remove SO2-only: C+B vs N",
  exclusive = "3 Remove both-high: C vs N",
  restricted_four = "4 Restricted four-term"
)
outcome_labels <- c(
  ln_real_output = "Log real output",
  ln_real_sales = "Log real sales",
  ln_real_output_bridge = "Log real output",
  ln_real_sales_bridge = "Log real sales"
)
stage_colors <- c(
  "1 Current identity base" = "#1b9e77",
  "2 Add 2004–2007 span" = "#7570b3",
  "3 Add core + employment" = "#d95f02",
  "4 Add accounting checks" = "#e7298a",
  "5 Add ≥4 years + no gaps" = "#1f78b4",
  "6 Sealed strict endpoint" = "#222222"
)

theme_project <- function(base_size = 11) {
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

fmt_int <- function(value) format(round(value), big.mark = ",", scientific = FALSE)
fmt_p <- function(value) {
  fifelse(
    value < 0.001,
    format(value, scientific = TRUE, digits = 2),
    sprintf("%.3f", value)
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
save_figure <- function(figure, stem, width, height) {
  png_path <- file.path(report_work, "figures", paste0(stem, ".png"))
  pdf_path <- file.path(report_work, "figures", paste0(stem, ".pdf"))
  ggsave(png_path, figure, width = width, height = height, dpi = 180, bg = "white")
  ggsave(pdf_path, figure, width = width, height = height, bg = "white")
  c(png_path, pdf_path)
}

# 2. Phase 1 event-study figure -----------------------------------------

event_plot_data <- copy(phase1_coefficients)
event_plot_data[, `:=`(
  outcome_label = factor(
    unname(outcome_labels[outcome]),
    levels = c("Log real output", "Log real sales")
  ),
  specification_label = factor(
    unname(spec_labels[ladder_stage]),
    levels = unname(spec_labels[c("broad", "drop_other", "exclusive")])
  )
)]
reference_rows <- unique(event_plot_data[, .(
  outcome, outcome_label, ladder_stage, specification_label, comparison
)])
reference_rows[, `:=`(
  year = 2005L,
  estimate = 0,
  conf_low = 0,
  conf_high = 0,
  term = "reference_2005"
)]
event_plot_data <- rbindlist(
  list(event_plot_data, reference_rows),
  use.names = TRUE,
  fill = TRUE
)
setorder(event_plot_data, outcome_label, specification_label, year)
event_figure <- ggplot(
  event_plot_data,
  aes(x = year, y = estimate, group = specification_label)
) +
  geom_hline(yintercept = 0, color = "#8c9aa5", linewidth = 0.35) +
  geom_vline(xintercept = 2005.5, color = "#b5483a", linetype = "dashed") +
  geom_ribbon(
    aes(ymin = conf_low, ymax = conf_high),
    fill = "#6baed6", alpha = 0.22, color = NA
  ) +
  geom_line(color = "#2468a2", linewidth = 0.65) +
  geom_point(color = "#2468a2", size = 1.6) +
  facet_grid(outcome_label ~ specification_label, scales = "free_y") +
  scale_x_continuous(breaks = 2001:2009) +
  labs(
    title = "COD ladder event studies on the strict ASIF sample",
    subtitle = "Coefficients per 10 percentage-point COD target; 2005 omitted; 95% city-clustered intervals",
    x = NULL,
    y = "Coefficient"
  ) +
  theme_project(10) +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))
event_files <- save_figure(event_figure, "cod_ladder_event_studies", 13.5, 7.5)

# 3. Nested-sample pretrend figure -------------------------------------

pretrend_plot <- bridge_tests[test == "pre_all", .(
  stage_order,
  stage,
  outcome,
  specification,
  p_value,
  source = "Fixed broad-sample outcomes"
)]
endpoint_plot <- strict_endpoint_tests[test == "pre_all", .(
  stage_order,
  stage,
  outcome,
  specification,
  p_value,
  source = "Sealed strict endpoint"
)]
pretrend_plot <- rbindlist(list(pretrend_plot, endpoint_plot))
pretrend_plot[, `:=`(
  stage_label = factor(
    unname(stage_labels[stage]),
    levels = unname(stage_labels)
  ),
  outcome_label = factor(
    unname(outcome_labels[outcome]),
    levels = c("Log real output", "Log real sales")
  ),
  specification_label = factor(
    unname(spec_labels[specification]),
    levels = unname(spec_labels)
  ),
  plot_p = pmax(p_value, 1e-12)
)]
pretrend_figure <- ggplot(
  pretrend_plot,
  aes(x = stage_label, y = plot_p, group = source, color = stage_label)
) +
  geom_hline(yintercept = 0.05, color = "#b5483a", linetype = "dashed") +
  geom_line(color = "#8c9aa5", linewidth = 0.45) +
  geom_point(aes(shape = source), size = 2.1, stroke = 0.8) +
  facet_grid(outcome_label ~ specification_label) +
  scale_y_log10(
    limits = c(1e-12, 1),
    breaks = c(1e-12, 1e-10, 1e-8, 1e-6, 1e-4, 0.01, 0.05, 0.1, 1),
    labels = function(value) format(value, scientific = TRUE, digits = 1)
  ) +
  scale_color_manual(values = stage_colors, guide = "none") +
  scale_shape_manual(values = c(
    "Fixed broad-sample outcomes" = 16,
    "Sealed strict endpoint" = 17
  )) +
  labs(
    title = "Joint pretrend p-values across nested sample restrictions",
    subtitle = "Values below the dashed 5% line reject; stage 6 changes both transformation and a small number of rows",
    x = NULL,
    y = "Joint lead-test p-value (log scale)"
  ) +
  theme_project(9) +
  theme(
    axis.text.x = element_text(angle = 55, hjust = 1),
    legend.position = "bottom"
  )
pretrend_files <- save_figure(
  pretrend_figure, "cod_pretrend_sample_bridge", 15, 8.5
)

# 4. Report tables and HTML ---------------------------------------------

flow_display <- stage_flow[, .(
  stage = unname(stage_labels[stage]),
  rows = fmt_int(rows),
  firms = fmt_int(firms),
  cities = fmt_int(cities),
  industries = fmt_int(industries)
)]
pretrend_display <- bridge_tests[test == "pre_all", .(
  stage = unname(stage_labels[stage]),
  outcome = unname(outcome_labels[outcome]),
  specification = unname(spec_labels[specification]),
  raw_p = fmt_p(p_value),
  holm_p = fmt_p(p_holm),
  raw_result = fifelse(p_value >= 0.05, "Pass", "Reject"),
  holm_result = fifelse(p_holm >= 0.05, "Pass", "Reject")
)][order(stage, outcome, specification)]
endpoint_display <- endpoint_samples[, .(
  outcome = unname(outcome_labels[outcome]),
  specification = unname(spec_labels[specification]),
  bridge_rows = fmt_int(bridge_candidate_rows),
  sealed_rows = fmt_int(sealed_candidate_rows),
  difference = fmt_int(candidate_row_difference),
  scope = "Not same-row: transformation-induced log availability"
)]

report_tables <- list(
  sample_flow = stage_flow,
  joint_pretrend_tests = bridge_tests[test == "pre_all"],
  strict_endpoint_tests = strict_endpoint_tests[test == "pre_all"],
  endpoint_sample_metadata = endpoint_samples,
  event_coefficients = phase1_coefficients,
  sample_nesting = sample_nesting
)
for (name in names(report_tables)) {
  saveRDS(report_tables[[name]], file.path(report_work, "tables", paste0(name, ".rds")))
  fwrite(report_tables[[name]], file.path(report_work, "tables", paste0(name, ".csv")),
    bom = TRUE)
}
bundle <- list(
  source_manifests = list(phase1 = phase1_manifest, phase2 = phase2_manifest),
  tables = report_tables,
  plot_data = list(event = event_plot_data, pretrend = pretrend_plot)
)
saveRDS(bundle, file.path(report_work, "report_bundle.rds"))

flow_table <- html_table(
  flow_display,
  names(flow_display),
  c("Stage", "Firm-years", "Firms", "Cities", "Industries")
)
pretrend_table <- html_table(
  pretrend_display,
  names(pretrend_display),
  c("Stage", "Outcome", "Specification", "Raw p", "Holm p", "Raw 5%", "Holm 5%")
)
endpoint_table <- html_table(
  endpoint_display,
  names(endpoint_display),
  c("Outcome", "Specification", "Bridge rows", "Sealed rows", "Difference", "Interpretation")
)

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
  "<title>ASIF COD ladder and sample bridge</title><style>", css, "</style></head>",
  "<body><main class='page'><h1>ASIF COD ladder event studies and sample-construction bridge</h1>",
  "<p class='lede'>Pre-specified COD industry comparisons for production and sales, followed by a nested bridge that holds the current full-name identity base and broad-sample outcome construction fixed while adding the approved ASIF restrictions.</p>",
  "<p class='meta'>Generated 2026-11-12 · I1 intensity · 2005 reference year · city-clustered inference · city×year, industry×year and city×industry fixed effects</p>",
  "<div class='metrics'><div class='metric'><strong>6</strong><span>strict ladder event models</span></div>",
  "<div class='metric'><strong>40</strong><span>nested bridge models</span></div>",
  "<div class='metric'><strong>5</strong><span>nested construction stages</span></div>",
  "<div class='metric'><strong>40/40</strong><span>model payloads verified; 32/32 stage transitions nested</span></div></div>",
  "<div class='callout'><strong>Main finding.</strong> The full current-identity base has acceptable raw joint pretrends for all three COD ladder comparisons in both outcomes (the restricted four-term output model is the exception). The pretrends deteriorate after imposing the 2004–2007 span and especially the core finite-value/employment restriction. The final no-gap restriction partly improves output, with C+B vs N reaching p=0.056, but sales continues to reject.</div>",
  "<div class='callout warning'><strong>Interpretation boundary.</strong> Better pretrends in the broad identity sample do not justify selecting a looser sample for significance. They identify sample construction—rather than the 2004 output formula alone—as an important source of the strict-sample pretrend problem. The sealed strict endpoint also differs by 607–827 candidate rows because fixed broad-sample zero bounds leave some bridge logs unavailable; it is explicitly not a same-row transformation-only comparison.</div>",
  "<h2>COD ladder event studies</h2>",
  "<img src='figures/cod_ladder_event_studies.png' alt='COD ladder event studies'>",
  "<p><a href='figures/cod_ladder_event_studies.pdf'>Download PDF</a></p>",
  "<h2>Where the pretrends change</h2>",
  "<img src='figures/cod_pretrend_sample_bridge.png' alt='Joint pretrend p-values across sample stages'>",
  "<p><a href='figures/cod_pretrend_sample_bridge.pdf'>Download PDF</a></p>",
  "<h2>Nested sample flow</h2>", flow_table,
  "<h2>Joint all-lead tests at each bridge stage</h2>", pretrend_table,
  "<h2>Sealed endpoint sample discontinuity</h2>", endpoint_table,
  "<h2>Downloads</h2><ul>",
  paste0("<li><a href='tables/", names(report_tables), ".csv'>", names(report_tables), "</a></li>", collapse = ""),
  "</ul><p><a href='report_bundle.rds'>Complete RDS bundle</a></p>",
  "<p class='foot'>No model or sample was chosen based on its p-value. All ladder definitions, five sample stages, outcomes and tests were declared before estimation. Phase 1 and Phase 2 releases are immutable and authenticated; prior project releases were not overwritten.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(report_work, "results.html"), useBytes = TRUE)

# 5. Seal, publish, and read back ---------------------------------------

artifact_files <- gsub("\\\\", "/", c(
  "results.html",
  "report_bundle.rds",
  file.path("figures", c(
    "cod_ladder_event_studies.png", "cod_ladder_event_studies.pdf",
    "cod_pretrend_sample_bridge.png", "cod_pretrend_sample_bridge.pdf"
  )),
  file.path("tables", unlist(lapply(names(report_tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE))
))
stopifnot(
  length(artifact_files) == 18L,
  !anyDuplicated(artifact_files),
  setequal(
    gsub("\\\\", "/", list.files(report_work, recursive = TRUE)),
    artifact_files
  ),
  all(file.info(event_files)$size > 0),
  all(file.info(pretrend_files)$size > 0)
)
artifact_md5 <- tools::md5sum(file.path(report_work, artifact_files))
names(artifact_md5) <- artifact_files
input_files <- c(
  manifest_paths,
  phase1_coefficients = file.path(phase1_root, "tables", "coefficients.csv"),
  phase1_tests = file.path(phase1_root, "tables", "tests.csv"),
  bridge_tests = file.path(phase2_root, "tables", "tests.csv"),
  stage_flow = file.path(phase2_root, "tables", "stage_flow.csv"),
  endpoint_samples = file.path(phase2_root, "tables", "endpoint_sample_metadata.csv"),
  strict_endpoint_tests = file.path(phase2_root, "tables", "strict_endpoint_tests.csv"),
  sample_nesting = file.path(phase2_root, "tables", "sample_nesting.csv")
)
report_manifest <- list(
  version = "asif_cod_ladder_bridge_report_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  input_md5 = tools::md5sum(input_files),
  code_md5 = tools::md5sum("scripts/R/110_asif_cod_ladder_bridge_report.R"),
  artifact_md5 = artifact_md5,
  table_count = length(report_tables),
  figure_count = 2L,
  session = sessionInfo()
)
saveRDS(report_manifest, file.path(report_work, "manifest.rds"))
if (!file.rename(report_work, report_final)) stop("Failed to publish COD bridge report.")

verification_error <- tryCatch({
  published <- readRDS(file.path(report_final, "manifest.rds"))
  actual_md5 <- tools::md5sum(file.path(
    report_final, names(published$artifact_md5)
  ))
  names(actual_md5) <- names(published$artifact_md5)
  html_readback <- paste(readLines(
    file.path(report_final, "results.html"), warn = FALSE, encoding = "UTF-8"
  ), collapse = "\n")
  stopifnot(
    identical(published$status, "complete"),
    identical(actual_md5, published$artifact_md5),
    identical(published$input_md5, tools::md5sum(names(published$input_md5))),
    identical(published$code_md5, tools::md5sum(names(published$code_md5))),
    published$table_count == 6L,
    published$figure_count == 2L,
    grepl("40/40</strong><span>model payloads verified", html_readback, fixed = TRUE),
    grepl("32/32 stage transitions nested", html_readback, fixed = TRUE),
    grepl("not a same-row", html_readback, fixed = TRUE),
    length(list.files(report_final, recursive = TRUE)) == 19L
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(report_final, report_work)
  stopifnot(rolled_back)
  stop(
    "COD bridge report verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published COD ladder bridge report to ", report_final, ".")
