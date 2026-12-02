#=====================================================#
# 03_event_study.R
# Event study + pre-trend F-tests
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/baseline/ES_*.png   (no trends)
#          ${output}/baseline/ES_*_trends.png (with trends)
#          ${output}/baseline/ES_pretrend_R.txt
#=====================================================#

cat("\n--- 03_event_study.R ---\n")

dt <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")

fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2
trends_terms <- c("factor(prov):year_c:both",
                  "factor(prov):year_c:COD_only",
                  "factor(prov):year_c:SO2_only")

# ---- All 36 event-study regressors ----
event_vars <- c(
  paste0("COD_both",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("SO2_both",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("COD_only",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("SO2_only",  c(paste0("pre",  5:1), paste0("post", 1:4)))
)
# pre1 = reference period (zero), drop from regression
event_vars_reg <- event_vars[!grepl("pre1$", event_vars)]

build_es_formula <- function(y, extra_rhs = NULL) {
  rhs <- paste(event_vars_reg, collapse = " + ")
  if (!is.null(extra_rhs)) rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

# ---- Pre-trend joint F-test (equivalent to Stata testparm) ----
pretrend_test <- function(fit, prefix) {
  # Test pre2 through pre5 jointly = 0
  pre_vars <- paste0(prefix, "pre", 2:5)
  pre_vars_found <- pre_vars[pre_vars %in% names(coef(fit))]
  if (length(pre_vars_found) < 2) return(NA_real_)
  w <- wald(fit, pre_vars_found)
  # wald() returns a named list with 'p' element
  as.numeric(w["p"])
}

# ---- Helper: extract event study coefficients for one group ----
extract_es_coefs <- function(fit, prefix) {
  # coefficient names: prefix + pre5..pre2 + post1..post4
  # pre1 is the omitted reference (set to 0)
  var_names <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf  <- coef(fit)
  se_ <- se(fit)
  ci  <- confint(fit)

  # Reference period (pre1 = 2005) gets 0
  ref_row <- data.frame(
    term     = paste0(prefix, "pre1"),
    year     = 2005L,
    estimate = 0,
    std.error = NA_real_,
    conf.low = 0,
    conf.high = 0,
    is_ref   = TRUE
  )

  rows <- lapply(var_names, function(v) {
    yr <- if (grepl("pre5", v)) 2001L else
          if (grepl("pre4", v)) 2002L else
          if (grepl("pre3", v)) 2003L else
          if (grepl("pre2", v)) 2004L else
          if (grepl("post1", v)) 2006L else
          if (grepl("post2", v)) 2007L else
          if (grepl("post3", v)) 2008L else 2009L
    if (!v %in% names(cf)) return(NULL)
    data.frame(
      term      = v,
      year      = yr,
      estimate  = cf[[v]],
      std.error = se_[[v]],
      conf.low  = ci[v, 1],
      conf.high = ci[v, 2],
      is_ref    = FALSE
    )
  })
  rbind(ref_row, do.call(rbind, Filter(Negate(is.null), rows)))
}

# ---- Event study plot for one group ----
plot_es <- function(coef_df, title_str, p_val) {
  p_label <- if (is.na(p_val)) "NA" else
             if (p_val < 0.001) "<0.001" else
             sprintf("%.3f", p_val)

  ggplot(coef_df, aes(x = year, y = estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_vline(xintercept = 2005.5, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_ribbon(data = subset(coef_df, !is_ref),
                aes(ymin = conf.low, ymax = conf.high), alpha = 0.15) +
    geom_line(linewidth = 0.5) +
    geom_point(aes(shape = is_ref), size = 2, show.legend = FALSE) +
    scale_shape_manual(values = c("TRUE" = 1, "FALSE" = 16)) +
    scale_x_continuous(breaks = 2001:2009) +
    labs(title = paste0(title_str, "  (p-pre = ", p_label, ")"),
         x = "Year", y = "Coefficient") +
    theme_bw(base_size = 9) +
    theme(panel.grid.minor = element_blank(),
          plot.title = element_text(size = 8))
}

# ---- Main loop ----
sink(file.path(output, "baseline", "ES_pretrend_R.txt"))
cat("Pre-trend joint F-test (H0: all pre-period coefs = 0)\n")
cat("Reference: 2005 (t=-1). Test window: 2001-2004 (t=-5 to t=-2).\n")
cat(strrep("=", 56), "\n")
sink()

for (y in outcomes) {
  cat("  Event study:", y, "\n")
  for (spec in c("notrend", "trend")) {

    extra <- if (spec == "trend") trends_terms else NULL
    fml   <- build_es_formula(y, extra)

    fit <- feols(fml, data = dt, vcov = cluster_str)

    # Pre-trend p-values
    p_cb <- pretrend_test(fit, "COD_both")
    p_sb <- pretrend_test(fit, "SO2_both")
    p_co <- pretrend_test(fit, "COD_only")
    p_so <- pretrend_test(fit, "SO2_only")

    spec_label <- if (spec == "notrend") "No province trends" else "Province x group trends"

    sink(file.path(output, "baseline", "ES_pretrend_R.txt"), append = TRUE)
    cat(sprintf("\n[%s — %s]\n", y, spec_label))
    cat(sprintf("  COD x Both:  p = %.4f\n", p_cb))
    cat(sprintf("  SO2 x Both:  p = %.4f\n", p_sb))
    cat(sprintf("  COD only:    p = %.4f\n", p_co))
    cat(sprintf("  SO2 only:    p = %.4f\n", p_so))
    sink()

    # Build 4-panel combined figure
    pfx   <- if (spec == "notrend") "" else "_trends"

    p1 <- plot_es(extract_es_coefs(fit, "COD_both"),  "COD \u00d7 Both",  p_cb)
    p2 <- plot_es(extract_es_coefs(fit, "SO2_both"),  "SO2 \u00d7 Both",  p_sb)
    p3 <- plot_es(extract_es_coefs(fit, "COD_only"),  "COD only",         p_co)
    p4 <- plot_es(extract_es_coefs(fit, "SO2_only"),  "SO2 only",         p_so)

    combined <- (p1 | p2) / (p3 | p4) +
      plot_annotation(
        title = paste0(y, " [", spec_label, "]"),
        theme = theme(plot.title = element_text(size = 10))
      )

    ggsave(
      filename = file.path(output, "baseline", paste0("ES_", y, pfx, ".png")),
      plot     = combined,
      width    = 10, height = 7, dpi = 150
    )
  }
}

# Copy preferred-spec figures to Figures/ for slides
for (y in outcomes) {
  file.copy(
    file.path(output, "baseline", paste0("ES_", y, "_trends.png")),
    file.path(figs,   paste0("ES_", y, "_trends_R.png")),
    overwrite = TRUE
  )
}

cat("03_event_study.R complete.\n")
