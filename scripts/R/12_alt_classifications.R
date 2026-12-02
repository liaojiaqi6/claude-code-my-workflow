#=====================================================#
# 12_alt_classifications.R
# Robustness — alternative pollution industry classifications
#
# Tests whether baseline DDD results hold under:
#   (1) tercile   — top 1/3 of sectoral emissions (vs top 1/4 baseline)
#   (2) median    — above-median emissions (broadest threshold)
#   (3) binary    — union SO2|COD = single "polluting" indicator
#   (4) reg_list  — SEPA/MEP regulatory heavy-pollution sector list
#
# All four use the FULL analysis sample; only group assignment changes.
#
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/alt_class/ddd_[label]_R.tex
#          ${output}/alt_class/ES_[outcome]_[label].png
#          ${output}/alt_class/pretrend_[label].txt
#          ${output}/alt_class/results_[label].rds
#=====================================================#

cat("\n--- 12_alt_classifications.R ---\n")
t0 <- proc.time()

dir.create(file.path(output, "alt_class"), showWarnings = FALSE, recursive = TRUE)

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes    <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2
out_labels  <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")

primary_blue  <- "#1a4f8a"
dark_gray     <- "#2c3e50"

# ---- Unique industry-level emission values for cutoff computation ----
# SO2_emis and COD_emis are sector-level totals (constant within cic2, vary by year due to merge)
# Use 2005 values (baseline year) to match the quartile construction in 01_sample_prep
poll_cic2 <- unique(dt_base[, .(cic2, SO2_emis, COD_emis)])
cat(sprintf("  Industries in dataset: %d unique cic2 codes\n", nrow(poll_cic2)))

# Baseline quartile thresholds (for reference)
q4_so2 <- quantile(poll_cic2$SO2_emis, 0.75, na.rm = TRUE)
q4_cod <- quantile(poll_cic2$COD_emis, 0.75, na.rm = TRUE)
cat(sprintf("  Baseline (Q4) SO2 threshold: %.1f  COD threshold: %.1f\n", q4_so2, q4_cod))

# Tercile thresholds (top 1/3)
q3_so2 <- quantile(poll_cic2$SO2_emis, 2/3, na.rm = TRUE)
q3_cod <- quantile(poll_cic2$COD_emis, 2/3, na.rm = TRUE)
cat(sprintf("  Tercile (Q3) SO2 threshold: %.1f  COD threshold: %.1f\n", q3_so2, q3_cod))

# Median thresholds
med_so2 <- quantile(poll_cic2$SO2_emis, 0.50, na.rm = TRUE)
med_cod <- quantile(poll_cic2$COD_emis, 0.50, na.rm = TRUE)
cat(sprintf("  Median       SO2 threshold: %.1f  COD threshold: %.1f\n", med_so2, med_cod))

# ---- Shared helpers ----

make_event_dummies_dt <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]; G <- dt[[grp_var]]
  dt[[paste0(prefix, "pre5")]]  <- T * dt$x1 * G
  dt[[paste0(prefix, "pre4")]]  <- T * dt$x2 * G
  dt[[paste0(prefix, "pre3")]]  <- T * dt$x3 * G
  dt[[paste0(prefix, "pre2")]]  <- T * dt$x4 * G
  dt[[paste0(prefix, "pre1")]]  <- 0
  dt[[paste0(prefix, "post1")]] <- T * dt$x6 * G
  dt[[paste0(prefix, "post2")]] <- T * dt$x7 * G
  dt[[paste0(prefix, "post3")]] <- T * dt$x8 * G
  dt[[paste0(prefix, "post4")]] <- T * dt$x9 * G
  dt
}

pretrend_p <- function(fit, prefix) {
  pre_vars <- paste0(prefix, "pre", 2:5)
  found    <- pre_vars[pre_vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}

extract_coefs_es <- function(fit, prefix) {
  var_names <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf <- coef(fit); se_ <- se(fit); ci <- confint(fit)
  ref <- data.frame(term = paste0(prefix, "pre1"), year = 2005L,
                    estimate = 0, std.error = NA_real_,
                    conf.low = 0, conf.high = 0, is_ref = TRUE)
  rows <- lapply(var_names, function(v) {
    yr <- if (grepl("pre5",  v)) 2001L else if (grepl("pre4",  v)) 2002L else
          if (grepl("pre3",  v)) 2003L else if (grepl("pre2",  v)) 2004L else
          if (grepl("post1", v)) 2006L else if (grepl("post2", v)) 2007L else
          if (grepl("post3", v)) 2008L else 2009L
    if (!v %in% names(cf)) return(NULL)
    data.frame(term = v, year = yr, estimate = cf[[v]], std.error = se_[[v]],
               conf.low = ci[v, 1], conf.high = ci[v, 2], is_ref = FALSE)
  })
  rbind(ref, do.call(rbind, Filter(Negate(is.null), rows)))
}

plot_es_panel <- function(coef_df, title_str, p_val) {
  p_label <- if (is.na(p_val)) "NA" else
             if (p_val < 0.001) "<0.001" else sprintf("%.3f", p_val)
  ggplot(coef_df, aes(x = year, y = estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_vline(xintercept = 2005.5, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_ribbon(data = subset(coef_df, !is_ref),
                aes(ymin = conf.low, ymax = conf.high), alpha = 0.15, fill = primary_blue) +
    geom_line(linewidth = 0.5, color = primary_blue) +
    geom_point(aes(shape = is_ref), size = 2, color = primary_blue, show.legend = FALSE) +
    scale_shape_manual(values = c("TRUE" = 1, "FALSE" = 16)) +
    scale_x_continuous(breaks = 2001:2009) +
    labs(title = paste0(title_str, "  (p-pre = ", p_label, ")"),
         x = "Year", y = "Coefficient") +
    theme_bw(base_size = 9) +
    theme(panel.grid.minor = element_blank(), plot.title = element_text(size = 8))
}

extract_ddd_coefs_rds <- function(fits, treat_vars) {
  do.call(rbind, lapply(seq_along(fits), function(i) {
    fit <- fits[[i]]; nm <- names(fits)[i]
    cf <- coef(fit); ci <- confint(fit); se_ <- se(fit); pv <- fixest::pvalue(fit)
    matched <- treat_vars[treat_vars %in% names(cf)]
    if (length(matched) == 0) return(NULL)
    do.call(rbind, lapply(matched, function(tm) {
      data.frame(outcome = nm, term = tm, estimate = cf[[tm]], se = se_[[tm]],
                 ci_low = ci[tm, 1], ci_high = ci[tm, 2],
                 pvalue = pv[[tm]], stringsAsFactors = FALSE)
    }))
  }))
}

run_4group_spec <- function(dt, treat_vars, trends_terms, ev_vars, label, short, note_extra) {
  # ---- DDD with trends ----
  build_fml <- function(y) {
    rhs <- paste(c(treat_vars, trends_terms), collapse = " + ")
    as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
  }
  fits <- lapply(setNames(outcomes, out_labels),
                 function(y) feols(build_fml(y), data = dt, vcov = cluster_str))

  coef_lab_4g <- setNames(
    c("COD target $\\times$ Post $\\times$ Both",
      "SO2 target $\\times$ Post $\\times$ Both",
      "COD target $\\times$ Post $\\times$ COD only",
      "SO2 target $\\times$ Post $\\times$ SO2 only"),
    treat_vars
  )
  # Only keep labels that exist
  coef_lab_use <- coef_lab_4g[treat_vars %in% names(coef_lab_4g)]

  etable(fits,
         keep      = paste0("%", treat_vars),
         dict      = coef_lab_use,
         se.below  = TRUE,
         signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
         fitstat   = c("n", "wr2"),
         title     = paste0("DDD — ", label),
         notes     = c(paste0(note_extra, " Province$\\\\times$group trends. ",
                              "City$\\\\times$year, industry$\\\\times$year, ",
                              "city$\\\\times$industry FEs absorbed. ",
                              "SE clustered at province$\\\\times$industry."),
                       "$^*p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$."),
         tex    = TRUE,
         file   = file.path(output, "alt_class", paste0("ddd_", short, "_R.tex")),
         replace = TRUE)
  cat("    Exported ddd_", short, "_R.tex\n", sep = "")

  # ---- Event study + pre-trend tests ----
  ev_ref <- ev_vars[!grepl("pre1$", ev_vars)]
  build_es_fml <- function(y, extra = NULL) {
    rhs <- paste(ev_ref, collapse = " + ")
    if (!is.null(extra)) rhs <- paste(rhs, paste(extra, collapse = " + "), sep = " + ")
    as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
  }

  prefixes <- unique(sub("(pre|post).*", "", ev_vars))

  sink(file.path(output, "alt_class", paste0("pretrend_", short, ".txt")))
  cat(sprintf("Pre-trend F-test — %s\n", label))
  cat(note_extra, "\n")
  cat(strrep("=", 56), "\n")
  sink()

  pretrend_rows <- list()
  for (y in outcomes) {
    fit <- feols(build_es_fml(y, trends_terms), data = dt, vcov = cluster_str)
    p_vals <- sapply(prefixes, function(pfx) pretrend_p(fit, pfx))

    sink(file.path(output, "alt_class", paste0("pretrend_", short, ".txt")), append = TRUE)
    cat(sprintf("\n[%s — with trends]\n", y))
    for (pfx in prefixes)
      cat(sprintf("  %-14s p = %.4f\n", pfx, p_vals[[pfx]]))
    sink()

    for (pfx in prefixes) {
      pretrend_rows[[length(pretrend_rows) + 1]] <-
        data.frame(outcome = y, group = pfx, pvalue = p_vals[[pfx]],
                   spec = short, stringsAsFactors = FALSE)
    }

    panels <- lapply(prefixes, function(pfx)
      plot_es_panel(extract_coefs_es(fit, pfx), pfx, p_vals[[pfx]]))

    ncols <- min(2L, length(panels))
    combined <- wrap_plots(panels, ncol = ncols) +
      plot_annotation(title = paste0(y, " — ", label),
                      theme = theme(plot.title = element_text(size = 10, color = dark_gray)))
    ggsave(file.path(output, "alt_class", paste0("ES_", y, "_", short, ".png")),
           plot = combined, width = 10, height = if (length(panels) <= 2) 4 else 7,
           dpi = 150, bg = "white")
  }
  cat("    Event study figures saved.\n")

  # ---- Structured RDS ----
  coef_df <- extract_ddd_coefs_rds(fits, treat_vars)
  pre_df  <- do.call(rbind, pretrend_rows)
  saveRDS(list(spec_name = label, spec_label = short, spec_type = "classification",
               coefs = coef_df, pretrend = pre_df),
          file.path(output, "alt_class", paste0("results_", short, ".rds")))
  cat("    Saved results_", short, ".rds\n", sep = "")
}


#==============================================================#
# (1) TERCILE: top 1/3 of sectoral emissions
#==============================================================#
cat("\n  Classification 1: Tercile (top 1/3)\n")

dt <- copy(dt_base)
dt[, SO2     := as.integer(SO2_emis >= q3_so2)]
dt[, COD     := as.integer(COD_emis >= q3_cod)]
dt[, both     := as.integer(COD == 1L & SO2 == 1L)]
dt[, COD_only := as.integer(COD == 1L & SO2 == 0L)]
dt[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]

cat(sprintf("    Groups: both={%s} COD_only={%s} SO2_only={%s}\n",
            paste(sort(unique(dt[both==1, cic2])), collapse=","),
            paste(sort(unique(dt[COD_only==1, cic2])), collapse=","),
            paste(sort(unique(dt[SO2_only==1, cic2])), collapse=",")))

dt[, CODTarget_Post_both     := CODTarget * Post * both]
dt[, SO2Target_Post_both     := SO2Target * Post * both]
dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

dt <- make_event_dummies_dt(dt, "CODTarget", "both",     "COD_both")
dt <- make_event_dummies_dt(dt, "SO2Target", "both",     "SO2_both")
dt <- make_event_dummies_dt(dt, "CODTarget", "COD_only", "COD_only")
dt <- make_event_dummies_dt(dt, "SO2Target", "SO2_only", "SO2_only")

run_4group_spec(
  dt         = dt,
  treat_vars = c("CODTarget_Post_both", "SO2Target_Post_both",
                 "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only"),
  trends_terms = c("factor(prov):year_c:both",
                   "factor(prov):year_c:COD_only",
                   "factor(prov):year_c:SO2_only"),
  ev_vars    = c(paste0("COD_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("COD_only",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_only",  c(paste0("pre", 5:1), paste0("post", 1:4)))),
  label      = "Tercile Classification (Top 1/3 Emissions)",
  short      = "tercile",
  note_extra = paste0("SO2 industries: those above 2/3 quantile of total sectoral SO2 (2005).",
                      " COD industries: above 2/3 quantile of total sectoral COD (2005).")
)


#==============================================================#
# (2) MEDIAN: above-median emissions
#==============================================================#
cat("\n  Classification 2: Median split\n")

dt <- copy(dt_base)
dt[, SO2     := as.integer(SO2_emis >= med_so2)]
dt[, COD     := as.integer(COD_emis >= med_cod)]
dt[, both     := as.integer(COD == 1L & SO2 == 1L)]
dt[, COD_only := as.integer(COD == 1L & SO2 == 0L)]
dt[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]

cat(sprintf("    Groups: both={%s} COD_only={%s} SO2_only={%s}\n",
            paste(sort(unique(dt[both==1, cic2])), collapse=","),
            paste(sort(unique(dt[COD_only==1, cic2])), collapse=","),
            paste(sort(unique(dt[SO2_only==1, cic2])), collapse=",")))

dt[, CODTarget_Post_both     := CODTarget * Post * both]
dt[, SO2Target_Post_both     := SO2Target * Post * both]
dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

dt <- make_event_dummies_dt(dt, "CODTarget", "both",     "COD_both")
dt <- make_event_dummies_dt(dt, "SO2Target", "both",     "SO2_both")
dt <- make_event_dummies_dt(dt, "CODTarget", "COD_only", "COD_only")
dt <- make_event_dummies_dt(dt, "SO2Target", "SO2_only", "SO2_only")

run_4group_spec(
  dt         = dt,
  treat_vars = c("CODTarget_Post_both", "SO2Target_Post_both",
                 "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only"),
  trends_terms = c("factor(prov):year_c:both",
                   "factor(prov):year_c:COD_only",
                   "factor(prov):year_c:SO2_only"),
  ev_vars    = c(paste0("COD_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("COD_only",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_only",  c(paste0("pre", 5:1), paste0("post", 1:4)))),
  label      = "Median Split (Above-Median Emissions)",
  short      = "median",
  note_extra = paste0("SO2 industries: above-median total sectoral SO2 (2005).",
                      " COD industries: above-median total sectoral COD (2005).",
                      " Broadest classification threshold.")
)


#==============================================================#
# (3) BINARY: any polluter — union of baseline SO2|COD top-quartile
#==============================================================#
cat("\n  Classification 3: Binary (any polluter)\n")

dt <- copy(dt_base)
# Use baseline quartile (SO2_emis_4 and COD_emis_4 already in analysis_sample)
dt[, polluting := as.integer(SO2_emis_4 == 4L | COD_emis_4 == 4L)]

cat(sprintf("    Polluting industries: {%s}\n",
            paste(sort(unique(dt[polluting == 1L, cic2])), collapse = ",")))
cat(sprintf("    Polluting share of obs: %.1f%%\n",
            100 * mean(dt$polluting)))

dt[, CODTarget_Post_poll := CODTarget * Post * polluting]
dt[, SO2Target_Post_poll := SO2Target * Post * polluting]

dt <- make_event_dummies_dt(dt, "CODTarget", "polluting", "COD_poll")
dt <- make_event_dummies_dt(dt, "SO2Target", "polluting", "SO2_poll")

run_4group_spec(
  dt         = dt,
  treat_vars = c("CODTarget_Post_poll", "SO2Target_Post_poll"),
  trends_terms = "factor(prov):year_c:polluting",
  ev_vars    = c(paste0("COD_poll", c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_poll", c(paste0("pre", 5:1), paste0("post", 1:4)))),
  label      = "Binary Classification (Any Polluter)",
  short      = "binary",
  note_extra = paste0("Polluting = union of baseline top-quartile SO2 and COD industries.",
                      " Single binary group, 2 treatment terms.")
)


#==============================================================#
# (4) REGULATORY LIST: SEPA/MEP official heavy-pollution sectors
#   SO2: {25,26,31,32,33}  (chemicals, petroleum/coking, ferrous, non-ferrous, cement)
#   COD: {13,14,15,17,19,22,26,27,28}  (food+bev, textiles, leather, paper, petroleum,
#                                        pharma, chemical fibers)
#   Overlap: {26}
#==============================================================#
cat("\n  Classification 4: Regulatory list (SEPA/MEP)\n")

so2_reg <- c(25L, 26L, 31L, 32L, 33L)
cod_reg  <- c(13L, 14L, 15L, 17L, 19L, 22L, 26L, 27L, 28L)

dt <- copy(dt_base)
dt[, SO2     := as.integer(cic2 %in% so2_reg)]
dt[, COD     := as.integer(cic2 %in% cod_reg)]
dt[, both     := as.integer(COD == 1L & SO2 == 1L)]
dt[, COD_only := as.integer(COD == 1L & SO2 == 0L)]
dt[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]

cat(sprintf("    Groups: both={%s} COD_only={%s} SO2_only={%s}\n",
            paste(sort(unique(dt[both==1, cic2])), collapse=","),
            paste(sort(unique(dt[COD_only==1, cic2])), collapse=","),
            paste(sort(unique(dt[SO2_only==1, cic2])), collapse=",")))

dt[, CODTarget_Post_both     := CODTarget * Post * both]
dt[, SO2Target_Post_both     := SO2Target * Post * both]
dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

dt <- make_event_dummies_dt(dt, "CODTarget", "both",     "COD_both")
dt <- make_event_dummies_dt(dt, "SO2Target", "both",     "SO2_both")
dt <- make_event_dummies_dt(dt, "CODTarget", "COD_only", "COD_only")
dt <- make_event_dummies_dt(dt, "SO2Target", "SO2_only", "SO2_only")

run_4group_spec(
  dt         = dt,
  treat_vars = c("CODTarget_Post_both", "SO2Target_Post_both",
                 "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only"),
  trends_terms = c("factor(prov):year_c:both",
                   "factor(prov):year_c:COD_only",
                   "factor(prov):year_c:SO2_only"),
  ev_vars    = c(paste0("COD_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("COD_only",  c(paste0("pre", 5:1), paste0("post", 1:4))),
                 paste0("SO2_only",  c(paste0("pre", 5:1), paste0("post", 1:4)))),
  label      = "Regulatory List (SEPA/MEP Official Sectors)",
  short      = "reg_list",
  note_extra = paste0("SO2 industries: \\{25,26,31,32,33\\} (chemicals, petroleum, metals, cement).",
                      " COD industries: \\{13,14,15,17,19,22,26,27,28\\}",
                      " (food, textiles, leather, paper, petroleum, pharma, chemical fibers).",
                      " Based on China SEPA/MEP heavy-pollution sector classification.")
)

cat(sprintf("\n12_alt_classifications.R complete (%.1f s)\n",
            (proc.time() - t0)["elapsed"]))
