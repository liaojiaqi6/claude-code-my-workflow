#=====================================================#
# 13_publication_output.R
# Publication-ready comparison outputs across all specs
#
# Collects results from scripts 02 (baseline), 11 (alt samples),
# and 12 (alt classifications) and produces:
#
#   (1) coef_comparison_R.tex   — coefficient comparison table
#       Rows = 9 specs; Cols = 5 outcomes
#       Shows COD and SO2 single-group treatment effects + SEs
#
#   (2) forest_cod_R.png        — forest plot, COD treatment
#       forest_so2_R.png        — forest plot, SO2 treatment
#       Point estimates + 95% CI across all 9 specs, by outcome
#
#   (3) pretrend_summary_R.tex  — pre-trend F-test p-value table
#       All 9 specs, COD-group and SO2-group tests
#
# Inputs:  ${data}/analysis_sample.rds   (baseline re-run)
#          ${output}/alt_samples/results_*.rds
#          ${output}/alt_class/results_*.rds
# Outputs: ${output}/comparison/*.tex, *.png
#          ${figs}/forest_cod_R.png, forest_so2_R.png
#=====================================================#

cat("\n--- 13_publication_output.R ---\n")
t0 <- proc.time()

dir.create(file.path(output, "comparison"), showWarnings = FALSE, recursive = TRUE)

# ---- Color palette ----
primary_blue   <- "#1a4f8a"
secondary_red  <- "#c0392b"
dark_gray      <- "#2c3e50"
neutral_gray   <- "#95a5a6"
accent_green   <- "#27ae60"

outcomes   <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
out_labels <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")
fe_str     <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

treat_vars_4g <- c("CODTarget_Post_both", "SO2Target_Post_both",
                   "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")
trends_4g     <- c("factor(prov):year_c:both",
                   "factor(prov):year_c:COD_only",
                   "factor(prov):year_c:SO2_only")

# ======================================================
# STEP 1: Re-run baseline DDD (with trends) to get
#         structured RDS comparable to scripts 11/12
# ======================================================
cat("  Re-running baseline DDD for structured extraction...\n")

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))

build_fml_base <- function(y) {
  rhs <- paste(c(treat_vars_4g, trends_4g), collapse = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}
fits_base <- lapply(setNames(outcomes, out_labels),
                    function(y) feols(build_fml_base(y), data = dt_base, vcov = cluster_str))

# Extract baseline pre-trend p-values
ev_all <- c(paste0("COD_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
            paste0("SO2_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
            paste0("COD_only",  c(paste0("pre", 5:1), paste0("post", 1:4))),
            paste0("SO2_only",  c(paste0("pre", 5:1), paste0("post", 1:4))))
ev_ref <- ev_all[!grepl("pre1$", ev_all)]

pretrend_p_fn <- function(fit, prefix) {
  pre_vars <- paste0(prefix, "pre", 2:5)
  found    <- pre_vars[pre_vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}

base_pretrend <- list()
for (y in outcomes) {
  fml <- as.formula(paste0(y, " ~ ", paste(ev_ref, collapse = " + "),
                            " + ", paste(trends_4g, collapse = " + "),
                            " | ", fe_str))
  fit_es <- feols(fml, data = dt_base, vcov = cluster_str)
  for (pfx in c("COD_both", "SO2_both", "COD_only", "SO2_only")) {
    base_pretrend[[length(base_pretrend) + 1]] <-
      data.frame(outcome = y, group = pfx,
                 pvalue  = pretrend_p_fn(fit_es, pfx),
                 spec    = "baseline", stringsAsFactors = FALSE)
  }
}

# Build baseline structured result
extract_coefs_fn <- function(fits, tvars) {
  do.call(rbind, lapply(seq_along(fits), function(i) {
    fit <- fits[[i]]; nm <- names(fits)[i]
    cf <- coef(fit); ci <- confint(fit); se_ <- se(fit); pv <- fixest::pvalue(fit)
    matched <- tvars[tvars %in% names(cf)]
    if (!length(matched)) return(NULL)
    do.call(rbind, lapply(matched, function(tm) {
      data.frame(outcome = nm, term = tm, estimate = cf[[tm]], se = se_[[tm]],
                 ci_low = ci[tm, 1], ci_high = ci[tm, 2],
                 pvalue = pv[[tm]], stringsAsFactors = FALSE)
    }))
  }))
}

baseline_rds <- list(
  spec_name  = "Baseline (Top Quartile)",
  spec_label = "baseline",
  spec_type  = "baseline",
  coefs      = extract_coefs_fn(fits_base, treat_vars_4g),
  pretrend   = do.call(rbind, base_pretrend)
)

# ======================================================
# STEP 2: Load RDS files from scripts 11 and 12
# ======================================================
cat("  Loading saved results from scripts 11 and 12...\n")

load_rds_dir <- function(dir_path) {
  files <- list.files(dir_path, pattern = "^results_.*\\.rds$", full.names = TRUE)
  lapply(files, readRDS)
}

results_samples <- load_rds_dir(file.path(output, "alt_samples"))
results_class   <- load_rds_dir(file.path(output, "alt_class"))

all_results <- c(list(baseline_rds), results_samples, results_class)
cat(sprintf("  Total specs loaded: %d\n", length(all_results)))

# Ordered spec list for display
spec_order <- c("baseline",
                "balanced", "no_soe", "large", "no_outlier",
                "tercile", "median", "binary", "reg_list")
spec_labels <- c(
  "baseline"   = "Baseline (top quartile)",
  "balanced"   = "Balanced panel",
  "no_soe"     = "Excl. SOEs",
  "large"      = "Large firms (emp\u226550)",
  "no_outlier" = "Excl. high-target cities",
  "tercile"    = "Tercile cutoff",
  "median"     = "Median split",
  "binary"     = "Binary (any polluter)",
  "reg_list"   = "Regulatory list (SEPA)"
)
spec_type_map <- c(
  "baseline"   = "baseline",
  "balanced"   = "sample", "no_soe"   = "sample",
  "large"      = "sample", "no_outlier" = "sample",
  "tercile"    = "classification", "median" = "classification",
  "binary"     = "classification", "reg_list" = "classification"
)

# Re-order all_results by spec_order
order_idx <- match(spec_order,
                   sapply(all_results, function(r) r$spec_label))
order_idx <- order_idx[!is.na(order_idx)]
all_results <- all_results[order_idx]

cat(sprintf("  Ordered specs: %s\n",
            paste(sapply(all_results, `[[`, "spec_label"), collapse = ", ")))

# ======================================================
# STEP 3: Build flat data frame of all coefficients
# ======================================================
all_coefs <- do.call(rbind, lapply(all_results, function(r) {
  if (is.null(r$coefs) || nrow(r$coefs) == 0) return(NULL)
  cbind(r$coefs,
        spec_label = r$spec_label,
        spec_name  = r$spec_name,
        spec_type  = r$spec_type,
        stringsAsFactors = FALSE)
}))

all_pretrend <- do.call(rbind, lapply(all_results, function(r) {
  if (is.null(r$pretrend) || nrow(r$pretrend) == 0) return(NULL)
  cbind(r$pretrend,
        spec_name  = r$spec_name,
        spec_type  = r$spec_type,
        stringsAsFactors = FALSE)
}))

# Map outcome labels
out_label_map <- setNames(out_labels, outcomes)
# all_coefs$outcome stores label names ("ln(Emp)") since fits are named by out_labels
# all_pretrend$outcome stores raw variable names ("lnemp") from scripts 11/12
all_coefs$outcome_label    <- all_coefs$outcome          # already a label
all_pretrend$outcome_label <- out_label_map[all_pretrend$outcome]  # raw → label

# ======================================================
# STEP 4: Coefficient comparison table (LaTeX)
# For each spec, show the COD-group and SO2-group effects
# We select one representative term per group:
#   COD effect = CODTarget_Post_COD_only (or CODTarget_Post_poll for binary)
#   SO2 effect = SO2Target_Post_SO2_only (or SO2Target_Post_poll for binary)
# ======================================================
cat("  Building coefficient comparison table...\n")

cod_terms <- c("CODTarget_Post_COD_only", "CODTarget_Post_poll")
so2_terms <- c("SO2Target_Post_SO2_only", "SO2Target_Post_poll")

get_coef_cell <- function(spec_lbl, outcome_nm, term_choices) {
  # outcome_nm is raw ("lnemp"); all_coefs$outcome stores label ("ln(Emp)")
  outcome_lbl <- out_label_map[outcome_nm]
  rows <- all_coefs[all_coefs$spec_label == spec_lbl &
                    all_coefs$outcome == outcome_lbl &
                    all_coefs$term %in% term_choices, ]
  if (nrow(rows) == 0) return(list(est = NA_real_, se = NA_real_))
  list(est = rows$estimate[1], se = rows$se[1])
}

fmt_cell <- function(est, se, digits = 3) {
  if (is.na(est)) return("---")
  paste0(sprintf(paste0("%.", digits, "f"), est),
         "\\\\ (",
         sprintf(paste0("%.", digits, "f"), se),
         ")")
}

build_panel_matrix <- function(term_choices, panel_label) {
  mat <- matrix("", nrow = length(spec_order), ncol = length(outcomes))
  rownames(mat) <- spec_order
  colnames(mat) <- outcomes
  for (sp in spec_order) {
    for (oc in outcomes) {
      cell <- get_coef_cell(sp, oc, term_choices)
      mat[sp, oc] <- fmt_cell(cell$est, cell$se)
    }
  }
  mat
}

# Build the two panels
panel_cod <- build_panel_matrix(cod_terms, "COD")
panel_so2 <- build_panel_matrix(so2_terms, "SO2")

# Write LaTeX table manually (kableExtra-style)
tex_lines <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  paste0("\\caption{DDD Coefficient Comparison Across Sample and Classification Specifications",
         " (Province$\\times$Group Trends Specification)}"),
  "\\label{tab:coef_comparison}",
  "\\begin{threeparttable}",
  "\\begin{tabular}{l ccccc}",
  "\\toprule",
  paste0("Specification & ln(Emp) & ln(Output) & ln(Sales) & Real Profit & Real VA \\\\"),
  "\\midrule",
  "\\multicolumn{6}{l}{\\textit{Panel A: COD target $\\times$ Post $\\times$ COD-intensive}} \\\\",
  "\\addlinespace[2pt]"
)

for (i in seq_along(spec_order)) {
  sp  <- spec_order[i]
  lbl <- spec_labels[[sp]]
  # Add separator before classification section
  if (sp == "tercile") {
    tex_lines <- c(tex_lines,
                   "\\addlinespace[4pt]",
                   "\\multicolumn{6}{l}{\\textit{\\quad --- Alternative Classifications ---}} \\\\",
                   "\\addlinespace[2pt]")
  } else if (sp == "balanced") {
    tex_lines <- c(tex_lines,
                   "\\addlinespace[4pt]",
                   "\\multicolumn{6}{l}{\\textit{\\quad --- Alternative Samples ---}} \\\\",
                   "\\addlinespace[2pt]")
  }
  cells <- paste(panel_cod[sp, ], collapse = " & ")
  tex_lines <- c(tex_lines, paste0("\\quad ", lbl, " & ", cells, " \\\\"))
}

tex_lines <- c(tex_lines,
  "\\midrule",
  "\\multicolumn{6}{l}{\\textit{Panel B: SO2 target $\\times$ Post $\\times$ SO2-intensive}} \\\\",
  "\\addlinespace[2pt]"
)

for (i in seq_along(spec_order)) {
  sp  <- spec_order[i]
  lbl <- spec_labels[[sp]]
  if (sp == "tercile") {
    tex_lines <- c(tex_lines,
                   "\\addlinespace[4pt]",
                   "\\multicolumn{6}{l}{\\textit{\\quad --- Alternative Classifications ---}} \\\\",
                   "\\addlinespace[2pt]")
  } else if (sp == "balanced") {
    tex_lines <- c(tex_lines,
                   "\\addlinespace[4pt]",
                   "\\multicolumn{6}{l}{\\textit{\\quad --- Alternative Samples ---}} \\\\",
                   "\\addlinespace[2pt]")
  }
  cells <- paste(panel_so2[sp, ], collapse = " & ")
  tex_lines <- c(tex_lines, paste0("\\quad ", lbl, " & ", cells, " \\\\"))
}

tex_lines <- c(tex_lines,
  "\\bottomrule",
  "\\end{tabular}",
  "\\begin{tablenotes}[flushleft]",
  "\\small",
  "\\item Notes: Each cell shows the point estimate with standard error in parentheses.",
  "\\item SE clustered at province$\\times$industry.",
  "\\item Province$\\times$pollution-group linear trends included in all specifications.",
  "\\item City$\\times$year, industry$\\times$year, city$\\times$industry FEs absorbed.",
  "\\item $^*p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$.",
  "\\end{tablenotes}",
  "\\end{threeparttable}",
  "\\end{table}"
)

writeLines(tex_lines,
           file.path(output, "comparison", "coef_comparison_R.tex"))
cat("  Exported coef_comparison_R.tex\n")

# ======================================================
# STEP 5: Forest plots
# ======================================================
cat("  Building forest plots...\n")

build_forest_df <- function(term_choices, trt_label) {
  rows_list <- list()
  for (i in seq_along(spec_order)) {
    sp  <- spec_order[i]
    lbl <- spec_labels[[sp]]
    typ <- spec_type_map[[sp]]
    for (oc in outcomes) {
      sub <- all_coefs[all_coefs$spec_label == sp &
                       all_coefs$outcome == out_label_map[oc] &
                       all_coefs$term %in% term_choices, ]
      if (nrow(sub) > 0) {
        rows_list[[length(rows_list) + 1]] <- data.frame(
          spec_label    = sp,
          spec_name     = lbl,
          spec_type     = typ,
          spec_rank     = i,
          outcome       = oc,
          outcome_label = out_label_map[oc],
          estimate      = sub$estimate[1],
          ci_low        = sub$ci_low[1],
          ci_high       = sub$ci_high[1],
          treatment     = trt_label,
          stringsAsFactors = FALSE
        )
      }
    }
  }
  if (length(rows_list) == 0) stop("No matching coefficients found for forest plot.")
  do.call(rbind, rows_list)
}

df_cod <- build_forest_df(cod_terms, "COD")
df_so2 <- build_forest_df(so2_terms, "SO2")

# ---- Forest plot function ----
make_forest_plot <- function(df, title_str, color_baseline, color_sample, color_class) {
  df$spec_name    <- factor(df$spec_name,
                            levels = rev(spec_labels[spec_order[spec_order %in% df$spec_label]]))
  df$outcome_label <- factor(df$outcome_label, levels = out_labels)
  df$group_color  <- ifelse(df$spec_type == "baseline", "Baseline",
                     ifelse(df$spec_type == "sample", "Alt. Sample", "Alt. Classification"))
  df$group_color  <- factor(df$group_color,
                            levels = c("Baseline", "Alt. Sample", "Alt. Classification"))

  ggplot(df, aes(x = estimate, y = spec_name, color = group_color)) +
    geom_vline(xintercept = 0, linetype = "dashed", color = neutral_gray, linewidth = 0.4) +
    geom_errorbarh(aes(xmin = ci_low, xmax = ci_high), height = 0.3, linewidth = 0.6) +
    geom_point(size = 2.2) +
    scale_color_manual(
      values = c("Baseline"          = color_baseline,
                 "Alt. Sample"       = color_sample,
                 "Alt. Classification" = color_class),
      name = NULL
    ) +
    facet_wrap(~outcome_label, scales = "free_x", nrow = 1) +
    labs(title = title_str,
         x     = "DDD Coefficient (with 95% CI)",
         y     = NULL) +
    theme_bw(base_size = 10) +
    theme(
      plot.title       = element_text(face = "bold", color = dark_gray, size = 11),
      axis.text.y      = element_text(size = 8, color = dark_gray),
      axis.text.x      = element_text(size = 8),
      strip.text       = element_text(face = "bold", size = 9),
      legend.position  = "bottom",
      legend.text      = element_text(size = 9),
      panel.grid.minor = element_blank(),
      panel.grid.major.y = element_line(color = "#eeeeee")
    )
}

p_cod <- make_forest_plot(
  df_cod,
  title_str      = "Sensitivity: COD Target \u00d7 Post \u00d7 COD-Intensive Industries",
  color_baseline = dark_gray,
  color_sample   = primary_blue,
  color_class    = secondary_red
)
ggsave(file.path(output, "comparison", "forest_cod_R.png"),
       plot = p_cod, width = 14, height = 5, dpi = 150, bg = "white")
file.copy(file.path(output, "comparison", "forest_cod_R.png"),
          file.path(figs, "forest_cod_R.png"), overwrite = TRUE)
cat("  Exported forest_cod_R.png\n")

p_so2 <- make_forest_plot(
  df_so2,
  title_str      = "Sensitivity: SO2 Target \u00d7 Post \u00d7 SO2-Intensive Industries",
  color_baseline = dark_gray,
  color_sample   = primary_blue,
  color_class    = secondary_red
)
ggsave(file.path(output, "comparison", "forest_so2_R.png"),
       plot = p_so2, width = 14, height = 5, dpi = 150, bg = "white")
file.copy(file.path(output, "comparison", "forest_so2_R.png"),
          file.path(figs, "forest_so2_R.png"), overwrite = TRUE)
cat("  Exported forest_so2_R.png\n")

# ======================================================
# STEP 6: Pre-trend summary table (LaTeX)
# ======================================================
cat("  Building pre-trend summary table...\n")

# Select COD and SO2 representative groups per spec
# 4-group specs: COD_only and SO2_only are the "pure" single-pollutant groups
# Binary spec: COD_poll and SO2_poll
cod_groups <- c("COD_only", "COD_poll")
so2_groups <- c("SO2_only", "SO2_poll")

get_pretrend <- function(spec_lbl, outcome_nm, group_choices) {
  rows <- all_pretrend[all_pretrend$spec == spec_lbl &
                       all_pretrend$outcome == outcome_nm &
                       all_pretrend$group %in% group_choices, ]
  if (nrow(rows) == 0) return(NA_real_)
  rows$pvalue[1]
}

fmt_pval <- function(p) {
  if (is.na(p)) return("---")
  stars <- if (p < 0.01) "***" else if (p < 0.05) "**" else if (p < 0.10) "*" else ""
  paste0(sprintf("%.3f", p), stars)
}

# Build table: rows = specs, cols = (COD p-val, SO2 p-val) for each outcome
# Show one outcome (lnemp) COD + SO2 p-values across all specs for conciseness
# Plus summary across all outcomes

ptex <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  "\\caption{Pre-Trend F-Test P-Values Across Specifications}",
  "\\label{tab:pretrend_summary}",
  "\\begin{threeparttable}",
  paste0("\\begin{tabular}{l",
         paste(rep(" cc", length(outcomes)), collapse = ""),
         "}"),
  "\\toprule",
  paste0("& \\multicolumn{2}{c}{ln(Emp)} & \\multicolumn{2}{c}{ln(Output)} ",
         "& \\multicolumn{2}{c}{ln(Sales)} & \\multicolumn{2}{c}{Real Profit} ",
         "& \\multicolumn{2}{c}{Real VA} \\\\"),
  paste0("\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}\\cmidrule(lr){6-7}",
         "\\cmidrule(lr){8-9}\\cmidrule(lr){10-11}"),
  paste0("Specification ",
         paste(rep("& COD & SO2 ", length(outcomes)), collapse = ""),
         "\\\\"),
  "\\midrule"
)

for (i in seq_along(spec_order)) {
  sp  <- spec_order[i]
  lbl <- spec_labels[[sp]]
  if (sp == "tercile") {
    ptex <- c(ptex, "\\addlinespace[3pt]",
              "\\multicolumn{11}{l}{\\textit{Alternative Classifications}} \\\\",
              "\\addlinespace[2pt]")
  } else if (sp == "balanced") {
    ptex <- c(ptex, "\\addlinespace[3pt]",
              "\\multicolumn{11}{l}{\\textit{Alternative Samples}} \\\\",
              "\\addlinespace[2pt]")
  }
  cells <- paste(sapply(outcomes, function(oc) {
    p_cod <- get_pretrend(sp, oc, cod_groups)
    p_so2 <- get_pretrend(sp, oc, so2_groups)
    paste(fmt_pval(p_cod), "&", fmt_pval(p_so2))
  }), collapse = " & ")
  ptex <- c(ptex, paste0("\\quad ", lbl, " & ", cells, " \\\\"))
}

ptex <- c(ptex,
  "\\bottomrule",
  "\\end{tabular}",
  "\\begin{tablenotes}[flushleft]",
  "\\small",
  "\\item Notes: $p$-values from joint $F$-test on pre-period coefficients",
  "\\item (2001--2004, relative to reference year 2005).",
  "\\item Province$\\times$pollution-group linear trends included.",
  "\\item $^*p<0.10$: marginal evidence against parallel trends.",
  "\\end{tablenotes}",
  "\\end{threeparttable}",
  "\\end{table}"
)

writeLines(ptex,
           file.path(output, "comparison", "pretrend_summary_R.tex"))
cat("  Exported pretrend_summary_R.tex\n")

cat(sprintf("\n13_publication_output.R complete (%.1f s)\n",
            (proc.time() - t0)["elapsed"]))
