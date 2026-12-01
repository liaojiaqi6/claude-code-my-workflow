# ============================================================
# October versus strict-ASIF summary-statistics comparison
# Author: Jiaqi Liao / project research workflow
# Purpose: Compare exact saved October and current strict ASIF samples.
# Inputs: October stayer sample and verified strict-2004 panel.
# Outputs: Sealed CSV/RDS tables, figures and offline HTML report.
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

old_path <- "output/stable_firm_benchmarks/stayer_sample.rds"
new_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/",
  "asif_strict_2004_panel.rds"
)
new_manifest_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/manifest.rds"
)
root <- paste0(
  "output/i1_latest_20261110/asif_strict_2004_output/",
  "october_sample_comparison"
)
work_root <- file.path(root, ".work")
final_root <- file.path(root, "report")
if (dir.exists(final_root)) stop("Final October/strict comparison already exists.")
if (dir.exists(work_root)) stop("Comparison work directory already exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

primary_blue <- "#1a4f8a"
secondary_red <- "#c0392b"
neutral_gray <- "#95a5a6"
dark_gray <- "#2c3e50"

#' Apply the project journal-neutral plotting theme.
#' @param base_size Base font size in points.
#' @return A ggplot2 theme object.
theme_custom <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title = element_text(face = "bold", color = dark_gray),
      plot.subtitle = element_text(color = dark_gray),
      axis.title = element_text(color = dark_gray),
      axis.text = element_text(color = dark_gray),
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      strip.text = element_text(face = "bold", color = dark_gray)
    )
}

#' Summarize one numeric vector using finite observations.
#' @param value Numeric vector.
#' @return One-row data.table of standard distribution statistics.
summarize_vector <- function(value) {
  finite <- value[is.finite(value)]
  stopifnot(length(finite) > 1L)
  quantiles <- quantile(
    finite,
    probs = c(0.10, 0.25, 0.50, 0.75, 0.90),
    names = FALSE,
    type = 7
  )
  data.table(
    total_rows = length(value),
    finite_n = length(finite),
    missing_n = length(value) - length(finite),
    mean = mean(finite),
    sd = sd(finite),
    p10 = quantiles[1L],
    p25 = quantiles[2L],
    median = quantiles[3L],
    p75 = quantiles[4L],
    p90 = quantiles[5L],
    min = min(finite),
    max = max(finite)
  )
}

#' Escape values for safe HTML display.
#' @param value Values coercible to character.
#' @return Escaped character vector.
html_escape <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  value <- gsub(">", "&gt;", value, fixed = TRUE)
  gsub('"', "&quot;", value, fixed = TRUE)
}

#' Render a compact HTML table.
#' @param data Source data.table.
#' @param columns Columns to display.
#' @param headers Human-readable column headers.
#' @return HTML table string.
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

#' Format a number for the presentation report.
#' @param value Numeric vector.
#' @param digits Decimal places.
#' @return Character vector.
format_number <- function(value, digits = 3L) {
  ifelse(
    is.na(value), "",
    formatC(value, digits = digits, format = "f", big.mark = ",")
  )
}

# 1. Load and verify exact samples -----------------------------------------

old <- as.data.table(readRDS(old_path))
new <- as.data.table(readRDS(new_path))
new_manifest <- readRDS(new_manifest_path)
old_hash <- tools::md5sum(old_path)
new_hash <- tools::md5sum(new_path)
new_manifest_hash <- tools::md5sum(new_manifest_path)
expected_input_md5 <- c(
  "output/stable_firm_benchmarks/stayer_sample.rds" =
    "8b9a54c20275f150ec264fa2123cc94e",
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/asif_strict_2004_panel.rds" =
    "0cb6c57cdb7b61e693501ac55d5a44a0",
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/manifest.rds" =
    "e4df01e843719c20902e1e7aaea3b71e"
)
observed_input_md5 <- c(old_hash, new_hash, new_manifest_hash)

required_old <- c(
  "firm_id", "year", "city", "cic2", "Post", "SO2Target", "CODTarget",
  "lnemp", "lnoutput", "lnsales", "rprofit", "rva", "I1"
)
required_new <- c(
  "firm_id", "year", "city", "cic2", "Post", "SO2Target_10pp",
  "CODTarget_10pp", "ln_employment", "ln_real_output", "ln_real_sales",
  "rprofit_strict", "rva_strict", "I1"
)
stopifnot(
  identical(observed_input_md5, expected_input_md5),
  identical(
    unname(new_hash),
    unname(new_manifest$artifact_md5[["asif_strict_2004_panel.rds"]])
  ),
  all(required_old %in% names(old)),
  all(required_new %in% names(new)),
  nrow(old) == 839292L,
  uniqueN(old$firm_id) == 120218L,
  uniqueN(old$city) == 305L,
  uniqueN(old$cic2) == 30L,
  nrow(new) == 821206L,
  uniqueN(new$firm_id) == 118616L,
  uniqueN(new$city) == 305L,
  uniqueN(new$cic2) == 30L,
  !anyDuplicated(old[, .(firm_id, year)]),
  !anyDuplicated(new[, .(firm_id, year)]),
  identical(new_manifest$status, "gate_complete; no_regressions_run"),
  all(old$I1 %chin% c("S", "C", "B", "N")),
  all(new$I1 %chin% c("S", "C", "B", "N")),
  all(is.finite(old$SO2Target)),
  all(is.finite(old$CODTarget)),
  all(is.finite(new$SO2Target_10pp)),
  all(is.finite(new$CODTarget_10pp))
)

# 2. Harmonize comparable variables ---------------------------------------

variable_dictionary <- data.table(
  variable = c(
    "ln_employment", "ln_real_output", "ln_real_sales", "real_profit",
    "real_value_added", "so2_target_10pp", "cod_target_10pp"
  ),
  label = c(
    "Employment (log)", "Real output (log)", "Real sales (log)",
    "Real operating profit", "Real generated value added",
    "SO2 city target (per 10pp)", "COD city target (per 10pp)"
  ),
  unit = c(
    "log persons", "log real thousand RMB", "log real thousand RMB",
    "real thousand RMB", "real thousand RMB", "10 percentage points",
    "10 percentage points"
  ),
  old_field = c(
    "lnemp", "lnoutput", "lnsales", "rprofit", "rva", "SO2Target",
    "CODTarget"
  ),
  new_field = c(
    "ln_employment", "ln_real_output", "ln_real_sales", "rprofit_strict",
    "rva_strict", "SO2Target_10pp", "CODTarget_10pp"
  ),
  old_multiplier = c(1, 1, 1, 1, 1, 0.1, 0.1),
  new_multiplier = 1
)

summary_long <- rbindlist(lapply(seq_len(nrow(variable_dictionary)), function(index) {
  row <- variable_dictionary[index]
  old_value <- old[[row$old_field]] * row$old_multiplier
  new_value <- new[[row$new_field]] * row$new_multiplier
  rbindlist(list(
    summarize_vector(old_value)[, `:=`(
      sample = "October",
      variable = row$variable,
      label = row$label,
      unit = row$unit
    )],
    summarize_vector(new_value)[, `:=`(
      sample = "Current strict",
      variable = row$variable,
      label = row$label,
      unit = row$unit
    )]
  ), use.names = TRUE)
}))
setcolorder(
  summary_long,
  c("sample", "variable", "label", "unit", "total_rows", "finite_n",
    "missing_n", "mean", "sd", "p10", "p25", "median", "p75", "p90",
    "min", "max")
)

summary_comparison <- merge(
  summary_long[sample == "October", .(
    variable, label, unit,
    october_n = finite_n,
    october_mean = mean,
    october_sd = sd,
    october_p25 = p25,
    october_median = median,
    october_p75 = p75
  )],
  summary_long[sample == "Current strict", .(
    variable,
    current_n = finite_n,
    current_mean = mean,
    current_sd = sd,
    current_p25 = p25,
    current_median = median,
    current_p75 = p75
  )],
  by = "variable",
  all = TRUE,
  sort = FALSE
)
summary_comparison[, `:=`(
  mean_change = current_mean - october_mean,
  standardized_difference =
    (current_mean - october_mean) /
      sqrt((october_sd^2 + current_sd^2) / 2)
)]
summary_comparison <- merge(
  variable_dictionary[, .(variable, dictionary_order = .I)],
  summary_comparison,
  by = "variable",
  sort = FALSE
)[order(dictionary_order)]
summary_comparison[, dictionary_order := NULL]

# 3. Compare panel, year and I1 composition --------------------------------

sample_metadata <- rbindlist(list(
  old[, .(
    sample = "October",
    rows = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    industries = uniqueN(cic2),
    first_year = min(year),
    last_year = max(year),
    pre_rows = sum(Post == 0L),
    post_rows = sum(Post == 1L)
  )],
  new[, .(
    sample = "Current strict",
    rows = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    industries = uniqueN(cic2),
    first_year = min(year),
    last_year = max(year),
    pre_rows = sum(Post == 0L),
    post_rows = sum(Post == 1L)
  )]
))
sample_metadata[, `:=`(
  pre_share = pre_rows / rows,
  post_share = post_rows / rows
)]

i1_composition <- rbindlist(list(
  old[, .(rows = .N, firms = uniqueN(firm_id)), by = I1][, sample := "October"],
  new[, .(rows = .N, firms = uniqueN(firm_id)), by = I1][, sample := "Current strict"]
))
i1_composition[, `:=`(
  row_share = rows / sum(rows),
  firm_share = firms / sum(firms)
), by = sample]
group_order <- c("S", "C", "B", "N")
i1_composition[, I1 := factor(I1, levels = group_order)]
setorder(i1_composition, sample, I1)

year_composition <- rbindlist(list(
  old[, .(rows = .N, firms = uniqueN(firm_id)), by = year][, sample := "October"],
  new[, .(rows = .N, firms = uniqueN(firm_id)), by = year][, sample := "Current strict"]
))
year_composition[, row_share := rows / sum(rows), by = sample]
setorder(year_composition, sample, year)

stopifnot(
  nrow(summary_long) == 14L,
  nrow(summary_comparison) == 7L,
  nrow(sample_metadata) == 2L,
  nrow(i1_composition) == 8L,
  nrow(year_composition) == 18L,
  all(is.finite(summary_comparison$standardized_difference)),
  all(abs(i1_composition[, sum(row_share), by = sample]$V1 - 1) < 1e-12),
  all(abs(year_composition[, sum(row_share), by = sample]$V1 - 1) < 1e-12)
)

# 4. Figures ---------------------------------------------------------------

balance_plot <- ggplot(
  summary_comparison,
  aes(standardized_difference, reorder(label, standardized_difference))
) +
  geom_vline(xintercept = 0, color = neutral_gray) +
  geom_vline(
    xintercept = c(-0.1, 0.1),
    color = neutral_gray,
    linetype = "dashed"
  ) +
  geom_segment(
    aes(x = 0, xend = standardized_difference, yend = label),
    linewidth = 0.6,
    color = primary_blue
  ) +
  geom_point(size = 2.3, color = primary_blue) +
  labs(
    title = "Current strict sample relative to October sample",
    subtitle = "Mean difference divided by the pooled cross-sample standard deviation",
    x = "Standardized mean difference (current minus October)",
    y = NULL,
    caption = "Descriptive comparison of separately constructed samples; not matched-firm changes."
  ) +
  theme_custom(11)

year_plot <- ggplot(
  year_composition,
  aes(year, row_share, color = sample, group = sample)
) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 2) +
  scale_color_manual(values = c(
    "October" = secondary_red,
    "Current strict" = primary_blue
  )) +
  scale_x_continuous(breaks = 2001:2009) +
  scale_y_continuous(labels = function(value) paste0(round(value * 100, 1), "%")) +
  labs(
    title = "Firm-year composition by calendar year",
    x = "Year",
    y = "Share of sample firm-years",
    caption = "Each line sums to 100% within sample."
  ) +
  theme_custom(11)

figure_files <- c(
  file.path(work_root, "figures", c(
    "standardized_differences.png", "standardized_differences.pdf",
    "year_composition.png", "year_composition.pdf"
  ))
)
ggsave(
  figure_files[1L], balance_plot,
  width = 10, height = 5.5, dpi = 180, bg = "transparent"
)
ggsave(
  figure_files[2L], balance_plot,
  width = 10, height = 5.5, bg = "transparent"
)
ggsave(
  figure_files[3L], year_plot,
  width = 10, height = 5.5, dpi = 180, bg = "transparent"
)
ggsave(
  figure_files[4L], year_plot,
  width = 10, height = 5.5, bg = "transparent"
)

# 5. Export tables and report ---------------------------------------------

table_objects <- list(
  sample_metadata = sample_metadata,
  summary_statistics_long = summary_long,
  summary_statistics_comparison = summary_comparison,
  i1_composition = i1_composition,
  year_composition = year_composition
)
for (name in names(table_objects)) {
  saveRDS(table_objects[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(table_objects[[name]], file.path(work_root, "tables", paste0(name, ".csv")), bom = TRUE)
}
saveRDS(table_objects, file.path(work_root, "comparison_bundle.rds"))

comparison_display <- summary_comparison[, .(
  variable = label,
  october_n = format(october_n, big.mark = ",", scientific = FALSE),
  october_mean = format_number(october_mean),
  october_sd = format_number(october_sd),
  current_n = format(current_n, big.mark = ",", scientific = FALSE),
  current_mean = format_number(current_mean),
  current_sd = format_number(current_sd),
  standardized_difference = format_number(standardized_difference)
)]
comparison_table <- html_table(
  comparison_display,
  names(comparison_display),
  c(
    "Variable", "October N", "October mean", "October SD", "Current N",
    "Current mean", "Current SD", "Standardized difference"
  )
)
metadata_display <- copy(sample_metadata)
for (name in c("rows", "firms", "cities", "industries", "pre_rows", "post_rows")) {
  metadata_display[, (name) := format(get(name), big.mark = ",", scientific = FALSE)]
}
metadata_display[, `:=`(
  pre_share = paste0(format_number(as.numeric(pre_share) * 100, 1L), "%"),
  post_share = paste0(format_number(as.numeric(post_share) * 100, 1L), "%")
)]
metadata_table <- html_table(
  metadata_display,
  names(metadata_display),
  c(
    "Sample", "Rows", "Firms", "Cities", "Industries", "First year",
    "Last year", "Pre rows", "Post rows", "Pre share", "Post share"
  )
)

css <- paste(
  "body{font-family:Arial,sans-serif;color:#263746;margin:0;background:#f4f6f8;line-height:1.5}",
  ".page{max-width:1180px;margin:auto;background:#fff;padding:42px 58px 70px}",
  "h1{font-size:30px;margin:0 0 8px;color:#1e3850}h2{font-size:22px;margin-top:36px;color:#1e3850}",
  ".lede{font-size:17px;color:#52616b;max-width:920px}.meta{font-size:13px;color:#6b7b86;margin-bottom:28px}",
  ".callout{background:#edf4f8;border-left:5px solid #1a4f8a;padding:16px 20px;margin:22px 0}",
  ".table-wrap{overflow-x:auto;margin:14px 0 24px}table{border-collapse:collapse;width:100%;font-size:12px}",
  "th{background:#e9eef2;text-align:left;padding:8px;border:1px solid #d7dee3}",
  "td{padding:7px 8px;border:1px solid #e1e6ea;vertical-align:top}",
  "img{width:100%;height:auto;border:1px solid #d7dee3;margin:12px 0}",
  "a{color:#1a4f8a}.foot{font-size:12px;color:#6b7b86;margin-top:40px;border-top:1px solid #d7dee3;padding-top:18px}",
  "@media(max-width:800px){.page{padding:24px}}",
  sep = ""
)
html <- paste0(
  "<!doctype html><html><head><meta charset='utf-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>October and strict-ASIF summary comparison</title><style>", css,
  "</style></head><body><main class='page'>",
  "<h1>October versus current strict-ASIF samples</h1>",
  "<p class='lede'>Descriptive comparison of the exact saved 839,292-row October sample and the verified 821,206-row current strict sample.</p>",
  "<p class='meta'>Generated 2026-11-12 · I1 sample composition and harmonized production variables</p>",
  "<div class='callout'><strong>Interpretation.</strong> These are separately constructed panel distributions, not matched-firm changes. Targets are shown per 10 percentage points in both samples. October profit and value added were winsorized before its final continuity screen; current strict values were winsorized after the final screen.</div>",
  "<h2>Panel composition</h2>", metadata_table,
  "<h2>Comparable summary statistics</h2>", comparison_table,
  "<img src='figures/standardized_differences.png' alt='Standardized differences between samples'>",
  "<p><a href='figures/standardized_differences.pdf'>Download standardized-difference PDF</a></p>",
  "<h2>Calendar-year composition</h2>",
  "<img src='figures/year_composition.png' alt='Year composition of both samples'>",
  "<p><a href='figures/year_composition.pdf'>Download year-composition PDF</a></p>",
  "<h2>Downloadable tables</h2><ul>",
  paste0("<li><a href='tables/", names(table_objects), ".csv'>", names(table_objects), "</a></li>", collapse = ""),
  "</ul><p><a href='comparison_bundle.rds'>Download complete RDS bundle</a></p>",
  "<p class='foot'>Inputs are read-only saved releases. Direct firm-ID matching is not attempted because the October and current panels use different identity systems.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(work_root, "results.html"), useBytes = TRUE)

# 6. Seal, publish and independently read back ----------------------------

expected_table_names <- c(
  "sample_metadata", "summary_statistics_long",
  "summary_statistics_comparison", "i1_composition", "year_composition"
)
expected_figure_names <- c(
  "standardized_differences.png", "standardized_differences.pdf",
  "year_composition.png", "year_composition.pdf"
)
expected_artifacts <- gsub("\\\\", "/", c(
  "results.html",
  "comparison_bundle.rds",
  file.path("tables", unlist(lapply(expected_table_names, function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE)),
  file.path("figures", expected_figure_names)
))
stopifnot(
  identical(names(table_objects), expected_table_names),
  length(expected_artifacts) == 16L,
  !anyDuplicated(expected_artifacts),
  setequal(
    gsub("\\\\", "/", list.files(work_root, recursive = TRUE, all.files = TRUE, no.. = TRUE)),
    expected_artifacts
  )
)
artifact_md5 <- tools::md5sum(file.path(work_root, expected_artifacts))
names(artifact_md5) <- expected_artifacts
manifest <- list(
  version = "october_strict_asif_summary_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  input_md5 = observed_input_md5,
  code_md5 = tools::md5sum(
    "scripts/R/105_compare_october_strict_asif_summary.R"
  ),
  artifact_md5 = artifact_md5,
  sample_counts = sample_metadata,
  variable_dictionary = variable_dictionary,
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
if (!file.rename(work_root, final_root)) stop("Failed to publish sample comparison.")

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  expected_files <- c("manifest.rds", expected_artifacts)
  actual_files <- gsub("\\\\", "/", list.files(
    final_root, recursive = TRUE, all.files = TRUE, no.. = TRUE
  ))
  published_md5 <- tools::md5sum(
    file.path(final_root, names(published$artifact_md5))
  )
  names(published_md5) <- names(published$artifact_md5)
  stopifnot(
    identical(published$status, "complete"),
    setequal(actual_files, expected_files),
    setequal(names(published$artifact_md5), expected_artifacts),
    identical(published_md5, published$artifact_md5),
    identical(published$input_md5, tools::md5sum(names(published$input_md5))),
    identical(published$code_md5, tools::md5sum(names(published$code_md5))),
    identical(published$sample_counts$rows, c(839292L, 821206L)),
    identical(published$sample_counts$firms, c(120218L, 118616L))
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  stopifnot(file.rename(final_root, work_root))
  stop(
    "Sample-comparison verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published verified October/strict ASIF summary comparison to ", final_root, ".")
