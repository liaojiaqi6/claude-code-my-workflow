#=====================================================#
# 11_alt_samples.R
# Robustness — alternative sample restrictions
#
# Tests whether baseline DDD results hold under:
#   (1) balanced  — firms present all 9 years
#   (2) no_soe    — drop state-controlled firms
#   (3) large     — employment >= 50 (above-scale threshold)
#   (4) no_outlier — drop cities with SO2Target>20 | CODTarget>20
#
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/alt_samples/ddd_[label]_R.tex
#          ${output}/alt_samples/ES_[outcome]_[label].png
#          ${output}/alt_samples/pretrend_[label].txt
#          ${output}/alt_samples/results_[label].rds
#=====================================================#

cat("\n--- 11_alt_samples.R ---\n")
t0 <- proc.time()

dir.create(file.path(output, "alt_samples"), showWarnings = FALSE, recursive = TRUE)

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes    <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2
treat_vars  <- c("CODTarget_Post_both", "SO2Target_Post_both",
                 "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")
trends_terms <- c("factor(prov):year_c:both",
                  "factor(prov):year_c:COD_only",
                  "factor(prov):year_c:SO2_only")
event_vars_all <- c(
  paste0("COD_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
  paste0("SO2_both",  c(paste0("pre", 5:1), paste0("post", 1:4))),
  paste0("COD_only",  c(paste0("pre", 5:1), paste0("post", 1:4))),
  paste0("SO2_only",  c(paste0("pre", 5:1), paste0("post", 1:4)))
)
coef_labels <- c(
  "CODTarget_Post_both"     = "COD target $\\times$ Post $\\times$ Both",
  "SO2Target_Post_both"     = "SO2 target $\\times$ Post $\\times$ Both",
  "CODTarget_Post_COD_only" = "COD target $\\times$ Post $\\times$ COD only",
  "SO2Target_Post_SO2_only" = "SO2 target $\\times$ Post $\\times$ SO2 only"
)

# ---- Color palette (r-code-conventions.md) ----
primary_blue  <- "#1a4f8a"
secondary_red <- "#c0392b"
dark_gray     <- "#2c3e50"

# ---- Shared helpers ----

pretrend_p <- function(fit, prefix) {
  pre_vars <- paste0(prefix, "pre", 2:5)
  found    <- pre_vars[pre_vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}

extract_coefs_es <- function(fit, prefix) {
  # Returns data.frame with year + estimate + CI for event-study plot
  var_names <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf  <- coef(fit)
  se_ <- se(fit)
  ci  <- confint(fit)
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

build_es_fml <- function(y, ev_vars, extra_rhs = NULL) {
  ev_ref <- ev_vars[!grepl("pre1$", ev_vars)]
  # Keep only event vars that exist in the data
  rhs <- paste(ev_ref, collapse = " + ")
  if (!is.null(extra_rhs)) rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

extract_ddd_coefs <- function(fits, treat_term) {
  # Extract one treatment coef + SE + CI across all outcomes — for RDS storage
  do.call(rbind, lapply(seq_along(fits), function(i) {
    fit <- fits[[i]]
    cf  <- coef(fit)
    ci  <- confint(fit)
    se_ <- se(fit)
    pv  <- fixest::pvalue(fit)
    nm  <- names(fits)[i]
    # Find matching term (may vary if binary spec)
    matched <- treat_term[treat_term %in% names(cf)]
    if (length(matched) == 0) return(NULL)
    do.call(rbind, lapply(matched, function(tm) {
      data.frame(outcome = nm, term = tm,
                 estimate = cf[[tm]], se = se_[[tm]],
                 ci_low = ci[tm, 1], ci_high = ci[tm, 2],
                 pvalue = pv[[tm]], stringsAsFactors = FALSE)
    }))
  }))
}

# ---- Sample definitions ----
samples <- list(
  balanced   = list(
    label    = "Balanced Panel",
    short    = "balanced",
    filter   = function(d) d[, .SD[.N == 9L], by = firm_id],
    note     = "Sample: firms observed in all 9 years (2001--2009). Province$\\\\times$group trends."
  ),
  no_soe     = list(
    label    = "Exclude SOEs",
    short    = "no_soe",
    filter   = function(d) d[ownership != "\u56fd\u6709\u63a7\u80a1"],
    note     = "Sample: private, foreign, and other non-state firms. Province$\\\\times$group trends."
  ),
  large      = list(
    label    = "Large Firms (emp >= 50)",
    short    = "large",
    filter   = function(d) d[employment >= 50L],
    note     = "Sample: above-scale firms with employment $\\geq$ 50. Province$\\\\times$group trends."
  ),
  no_outlier = list(
    label    = "Exclude High-Target Cities",
    short    = "no_outlier",
    filter   = function(d) d[SO2Target <= 20 & CODTarget <= 20],
    note     = "Sample: cities with SO2 and COD targets $\\leq$ 20\\%. Province$\\\\times$group trends."
  )
)

# ---- Main loop ----
for (s_id in names(samples)) {
  s <- samples[[s_id]]
  cat(sprintf("\n  Sample: %s\n", s$label))

  dt <- s$filter(dt_base)
  cat(sprintf("    N = %d obs (%.1f%% of full sample)\n",
              nrow(dt), 100 * nrow(dt) / nrow(dt_base)))

  # --- DDD with province×group trends ---
  build_fml <- function(y) {
    rhs <- paste(c(treat_vars, trends_terms), collapse = " + ")
    as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
  }
  fits <- lapply(setNames(outcomes, c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")),
                 function(y) feols(build_fml(y), data = dt, vcov = cluster_str))

  etable(fits,
         keep      = paste0("%", treat_vars),
         dict      = coef_labels,
         se.below  = TRUE,
         signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
         fitstat   = c("n", "wr2"),
         title     = paste0("DDD — ", s$label),
         notes     = c(s$note,
                       "City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry FEs absorbed.",
                       "SE clustered at province$\\\\times$industry.",
                       "$^*p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$."),
         tex    = TRUE,
         file   = file.path(output, "alt_samples", paste0("ddd_", s$short, "_R.tex")),
         replace = TRUE)
  cat("    Exported ddd_", s$short, "_R.tex\n", sep = "")

  # --- Event study (trends spec) ---
  pretrend_rows <- list()

  sink(file.path(output, "alt_samples", paste0("pretrend_", s$short, ".txt")))
  cat(sprintf("Pre-trend F-test — %s\n", s$label))
  cat(sprintf("N = %d obs\n", nrow(dt)))
  cat(strrep("=", 56), "\n")
  sink()

  for (y in outcomes) {
    fml <- build_es_fml(y, event_vars_all, trends_terms)
    fit <- feols(fml, data = dt, vcov = cluster_str)

    p_cb <- pretrend_p(fit, "COD_both")
    p_sb <- pretrend_p(fit, "SO2_both")
    p_co <- pretrend_p(fit, "COD_only")
    p_so <- pretrend_p(fit, "SO2_only")

    sink(file.path(output, "alt_samples", paste0("pretrend_", s$short, ".txt")), append = TRUE)
    cat(sprintf("\n[%s — with trends]\n", y))
    cat(sprintf("  COD x Both:  p = %.4f\n", p_cb))
    cat(sprintf("  SO2 x Both:  p = %.4f\n", p_sb))
    cat(sprintf("  COD only:    p = %.4f\n", p_co))
    cat(sprintf("  SO2 only:    p = %.4f\n", p_so))
    sink()

    for (grp_lbl in c("both", "COD only", "SO2 only")) {
      pv <- switch(grp_lbl, "both" = p_cb, "COD only" = p_co, "SO2 only" = p_so)
      pretrend_rows[[length(pretrend_rows) + 1]] <-
        data.frame(outcome = y, group = grp_lbl, pvalue = pv,
                   spec = s$short, stringsAsFactors = FALSE)
    }

    p1 <- plot_es_panel(extract_coefs_es(fit, "COD_both"),  "COD \u00d7 Both",  p_cb)
    p2 <- plot_es_panel(extract_coefs_es(fit, "SO2_both"),  "SO2 \u00d7 Both",  p_sb)
    p3 <- plot_es_panel(extract_coefs_es(fit, "COD_only"),  "COD only",         p_co)
    p4 <- plot_es_panel(extract_coefs_es(fit, "SO2_only"),  "SO2 only",         p_so)

    combined <- (p1 | p2) / (p3 | p4) +
      plot_annotation(title = paste0(y, " — ", s$label),
                      theme = theme(plot.title = element_text(size = 10, color = dark_gray)))
    ggsave(file.path(output, "alt_samples", paste0("ES_", y, "_", s$short, ".png")),
           plot = combined, width = 10, height = 7, dpi = 150, bg = "white")
  }
  cat("    Event study figures saved.\n")

  # --- Save structured RDS ---
  coef_df  <- extract_ddd_coefs(fits, treat_vars)
  pre_df   <- do.call(rbind, pretrend_rows)
  saveRDS(list(spec_name = s$label, spec_label = s$short, spec_type = "sample",
               coefs = coef_df, pretrend = pre_df),
          file.path(output, "alt_samples", paste0("results_", s$short, ".rds")))
  cat("    Saved results_", s$short, ".rds\n", sep = "")
}

cat(sprintf("\n11_alt_samples.R complete (%.1f s)\n",
            (proc.time() - t0)["elapsed"]))
