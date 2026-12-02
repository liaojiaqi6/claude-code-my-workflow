#=====================================================#
# 04_robustness_pollution.R
# Robustness — alternative pollution industry definitions
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/robust/pretrend_altA.txt
#          ${output}/robust/pretrend_altB.txt
#          ${output}/robust/pretrend_altC.txt
#          ${output}/robust/ES_*_altA/B/C.png
#          ${output}/robust/ddd_altA_R.tex
#          ${output}/robust/ddd_altC_R.tex
#=====================================================#
# Motivation:
#   Baseline "Both" group = only ind2=26. Province×group trend controls
#   collapse to province×ind26 trends, nearly collinear with cic2#year FEs.
#   Three alternatives:
#   Alt A — ind26 → COD only; SO2 = {25,31,32,33}; no overlap
#   Alt B — exclude ind26 entirely from all pollution groups
#   Alt C — COD-only design; single treatment CODTarget×Post×COD
#=====================================================#

cat("\n--- 04_robustness_pollution.R ---\n")

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))
dir.create(file.path(output, "robust"), showWarnings = FALSE)

outcomes <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")

fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

# ---- Shared helpers ----

make_event_dummies_dt <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]
  G <- dt[[grp_var]]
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

extract_coefs <- function(fit, prefix) {
  var_names <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf  <- coef(fit)
  se_ <- se(fit)
  ci  <- confint(fit)
  ref_row <- data.frame(
    term = paste0(prefix, "pre1"), year = 2005L,
    estimate = 0, std.error = NA_real_,
    conf.low = 0, conf.high = 0, is_ref = TRUE
  )
  rows <- lapply(var_names, function(v) {
    yr <- if (grepl("pre5",  v)) 2001L else
          if (grepl("pre4",  v)) 2002L else
          if (grepl("pre3",  v)) 2003L else
          if (grepl("pre2",  v)) 2004L else
          if (grepl("post1", v)) 2006L else
          if (grepl("post2", v)) 2007L else
          if (grepl("post3", v)) 2008L else 2009L
    if (!v %in% names(cf)) return(NULL)
    data.frame(
      term = v, year = yr,
      estimate = cf[[v]], std.error = se_[[v]],
      conf.low = ci[v, 1], conf.high = ci[v, 2],
      is_ref = FALSE
    )
  })
  rbind(ref_row, do.call(rbind, Filter(Negate(is.null), rows)))
}

plot_es_rob <- function(coef_df, title_str, p_val) {
  p_label <- if (is.na(p_val)) "NA" else
             if (p_val < 0.001) "<0.001" else sprintf("%.3f", p_val)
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

build_es_fml <- function(y, event_vars, extra_rhs = NULL) {
  ev_ref <- event_vars[!grepl("pre1$", event_vars)]
  rhs    <- paste(ev_ref, collapse = " + ")
  if (!is.null(extra_rhs)) rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

coef_labels_2grp <- c(
  "CODTarget_Post_COD_only" = "COD target $\\times$ Post $\\times$ COD only",
  "SO2Target_Post_SO2_only" = "SO2 target $\\times$ Post $\\times$ SO2 only"
)

coef_labels_1grp <- c(
  "CODTarget_Post_COD" = "COD target $\\times$ Post $\\times$ COD-intensive"
)


#==================================================================#
# ALT A: Non-overlapping — ind26 → COD only; SO2 = {25,31,32,33}
#==================================================================#

cat("  Alt A: non-overlapping groups\n")

dt <- copy(dt_base)

dt[, SO2     := as.integer(cic2 %in% c(25L, 31L, 32L, 33L))]
dt[, COD     := as.integer(cic2 %in% c(13L, 14L, 15L, 17L, 22L, 26L, 27L))]
dt[, both     := as.integer(COD == 1L & SO2 == 1L)]   # zero
dt[, COD_only := as.integer(COD == 1L & SO2 == 0L)]
dt[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]

stopifnot(sum(dt$both) == 0)

dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

dt <- make_event_dummies_dt(dt, "CODTarget", "COD_only", "COD_only")
dt <- make_event_dummies_dt(dt, "SO2Target", "SO2_only", "SO2_only")

event_vars_A  <- c(paste0("COD_only", c(paste0("pre", 5:1), paste0("post", 1:4))),
                   paste0("SO2_only", c(paste0("pre", 5:1), paste0("post", 1:4))))
trends_A      <- c("factor(prov):year_c:COD_only", "factor(prov):year_c:SO2_only")
treat_vars_A  <- c("CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")

sink(file.path(output, "robust", "pretrend_altA.txt"))
cat("Alt A: Non-overlapping groups (ind26 → COD-only)\n")
cat("SO2 = {25,31,32,33}; COD = {13,14,15,17,22,26,27}; no overlap\n")
cat("Province x group trends. Reference: 2005. Test: 2001-2004.\n")
cat(strrep("=", 56), "\n")
sink()

for (y in outcomes) {
  for (spec in c("notrend", "trend")) {
    extra <- if (spec == "trend") trends_A else NULL
    fml   <- build_es_fml(y, event_vars_A, extra)
    fit   <- feols(fml, data = dt, vcov = cluster_str)

    p_cod <- pretrend_p(fit, "COD_only")
    p_so2 <- pretrend_p(fit, "SO2_only")
    slabel <- if (spec == "notrend") "No trends" else "Prov x group trends"

    sink(file.path(output, "robust", "pretrend_altA.txt"), append = TRUE)
    cat(sprintf("\n[%s — %s]\n", y, slabel))
    cat(sprintf("  COD only:  p = %.4f\n", p_cod))
    cat(sprintf("  SO2 only:  p = %.4f\n", p_so2))
    sink()

    if (spec == "trend") {
      p1 <- plot_es_rob(extract_coefs(fit, "COD_only"), "COD only", p_cod)
      p2 <- plot_es_rob(extract_coefs(fit, "SO2_only"), "SO2 only", p_so2)
      combined <- (p1 | p2) +
        plot_annotation(
          title = paste0(y, " [Alt A — non-overlapping]"),
          theme = theme(plot.title = element_text(size = 10))
        )
      ggsave(
        filename = file.path(output, "robust", paste0("ES_", y, "_altA.png")),
        plot = combined, width = 10, height = 4, dpi = 150
      )
    }
  }
}

# DDD table for Alt A (with trends)
fits_A <- lapply(outcomes, function(y) {
  fml <- as.formula(paste0(y, " ~ ", paste(treat_vars_A, collapse = " + "),
                            " + ", paste(trends_A, collapse = " + "),
                            " | ", fe_str))
  feols(fml, data = dt, vcov = cluster_str)
})
names(fits_A) <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")

etable(fits_A,
       keep      = paste0("%", treat_vars_A),
       dict      = coef_labels_2grp,
       se.below  = TRUE,
       signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
       fitstat   = c("n", "wr2"),
       title     = "Alt A: Non-overlapping Groups (ind26 $\\to$ COD-only)",
       notes     = c("Province\\\\times group linear trends included.",
                     "City\\\\times year, industry\\\\times year, city\\\\times industry FEs absorbed.",
                     "SE clustered at province\\\\times industry.",
                     "$^*p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$."),
       tex  = TRUE,
       file = file.path(output, "robust", "ddd_altA_R.tex"),
       replace = TRUE)
cat("  Exported ddd_altA_R.tex\n")

# Copy preferred-spec figures to Figures/
for (y in outcomes) {
  file.copy(
    file.path(output, "robust", paste0("ES_", y, "_altA.png")),
    file.path(figs,   paste0("ES_", y, "_altA_R.png")),
    overwrite = TRUE
  )
}


#==================================================================#
# ALT B: Exclude ind26 from all pollution groups
#==================================================================#

cat("  Alt B: exclude ind26\n")

dt <- copy(dt_base)

dt[, SO2     := as.integer(cic2 %in% c(25L, 31L, 32L, 33L))]
dt[, COD     := as.integer(cic2 %in% c(13L, 14L, 15L, 17L, 22L, 27L))]  # no 26
dt[, both     := as.integer(COD == 1L & SO2 == 1L)]   # zero
dt[, COD_only := as.integer(COD == 1L & SO2 == 0L)]
dt[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]

dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

dt <- make_event_dummies_dt(dt, "CODTarget", "COD_only", "COD_only")
dt <- make_event_dummies_dt(dt, "SO2Target", "SO2_only", "SO2_only")

event_vars_B <- event_vars_A   # same variable names
trends_B     <- trends_A
treat_vars_B <- treat_vars_A

sink(file.path(output, "robust", "pretrend_altB.txt"))
cat("Alt B: Exclude ind26 from all pollution groups\n")
cat("SO2 = {25,31,32,33}; COD = {13,14,15,17,22,27}; ind26 → neither\n")
cat("Province x group trends. Reference: 2005. Test: 2001-2004.\n")
cat(strrep("=", 56), "\n")
sink()

for (y in outcomes) {
  for (spec in c("notrend", "trend")) {
    extra <- if (spec == "trend") trends_B else NULL
    fml   <- build_es_fml(y, event_vars_B, extra)
    fit   <- feols(fml, data = dt, vcov = cluster_str)

    p_cod <- pretrend_p(fit, "COD_only")
    p_so2 <- pretrend_p(fit, "SO2_only")
    slabel <- if (spec == "notrend") "No trends" else "Prov x group trends"

    sink(file.path(output, "robust", "pretrend_altB.txt"), append = TRUE)
    cat(sprintf("\n[%s — %s]\n", y, slabel))
    cat(sprintf("  COD only (excl. ind26):  p = %.4f\n", p_cod))
    cat(sprintf("  SO2 only:                p = %.4f\n", p_so2))
    sink()

    if (spec == "trend") {
      p1 <- plot_es_rob(extract_coefs(fit, "COD_only"), "COD only (excl. ind26)", p_cod)
      p2 <- plot_es_rob(extract_coefs(fit, "SO2_only"), "SO2 only", p_so2)
      combined <- (p1 | p2) +
        plot_annotation(
          title = paste0(y, " [Alt B — excl. ind26]"),
          theme = theme(plot.title = element_text(size = 10))
        )
      ggsave(
        filename = file.path(output, "robust", paste0("ES_", y, "_altB.png")),
        plot = combined, width = 10, height = 4, dpi = 150
      )
    }
  }
}

for (y in outcomes) {
  file.copy(
    file.path(output, "robust", paste0("ES_", y, "_altB.png")),
    file.path(figs,   paste0("ES_", y, "_altB_R.png")),
    overwrite = TRUE
  )
}


#==================================================================#
# ALT C: COD-only design — single treatment, drop SO2 dimension
#==================================================================#

cat("  Alt C: COD-only design\n")

dt <- copy(dt_base)

dt[, COD_only := as.integer(cic2 %in% c(13L, 14L, 15L, 17L, 22L, 26L, 27L))]
dt[, CODTarget_Post_COD := CODTarget * Post * COD_only]

dt <- make_event_dummies_dt(dt, "CODTarget", "COD_only", "COD_only")

event_vars_C <- paste0("COD_only", c(paste0("pre", 5:1), paste0("post", 1:4)))
trends_C     <- "factor(prov):year_c:COD_only"
treat_vars_C <- "CODTarget_Post_COD"

sink(file.path(output, "robust", "pretrend_altC.txt"))
cat("Alt C: COD-only design (single treatment, no SO2 dimension)\n")
cat("COD = {13,14,15,17,22,26,27}; treatment = CODTarget x Post x COD\n")
cat("Province x COD_only trends (30 params). Reference: 2005. Test: 2001-2004.\n")
cat(strrep("=", 56), "\n")
sink()

for (y in outcomes) {
  for (spec in c("notrend", "trend")) {
    extra <- if (spec == "trend") trends_C else NULL
    fml   <- build_es_fml(y, event_vars_C, extra)
    fit   <- feols(fml, data = dt, vcov = cluster_str)

    p_cod  <- pretrend_p(fit, "COD_only")
    slabel <- if (spec == "notrend") "No trends" else "Prov x COD trends"

    sink(file.path(output, "robust", "pretrend_altC.txt"), append = TRUE)
    cat(sprintf("\n[%s — %s]\n", y, slabel))
    cat(sprintf("  COD-intensive:  p = %.4f\n", p_cod))
    sink()

    if (spec == "trend") {
      p1 <- plot_es_rob(extract_coefs(fit, "COD_only"), "COD-intensive", p_cod)
      combined <- p1 +
        plot_annotation(
          title = paste0(y, " [Alt C — COD-only design]"),
          theme = theme(plot.title = element_text(size = 10))
        )
      ggsave(
        filename = file.path(output, "robust", paste0("ES_", y, "_altC.png")),
        plot = combined, width = 6, height = 4, dpi = 150
      )
    }
  }
}

# DDD table for Alt C (with trends)
fits_C <- lapply(outcomes, function(y) {
  fml <- as.formula(paste0(y, " ~ CODTarget_Post_COD + ", trends_C, " | ", fe_str))
  feols(fml, data = dt, vcov = cluster_str)
})
names(fits_C) <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")

etable(fits_C,
       keep      = paste0("%", treat_vars_C),
       dict      = coef_labels_1grp,
       se.below  = TRUE,
       signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
       fitstat   = c("n", "wr2"),
       title     = "Alt C: COD-Only Design",
       notes     = c("Province\\\\times COD-group linear trends included.",
                     "City\\\\times year, industry\\\\times year, city\\\\times industry FEs absorbed.",
                     "SE clustered at province\\\\times industry.",
                     "$^*p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$."),
       tex  = TRUE,
       file = file.path(output, "robust", "ddd_altC_R.tex"),
       replace = TRUE)
cat("  Exported ddd_altC_R.tex\n")

for (y in outcomes) {
  file.copy(
    file.path(output, "robust", paste0("ES_", y, "_altC.png")),
    file.path(figs,   paste0("ES_", y, "_altC_R.png")),
    overwrite = TRUE
  )
}

cat("04_robustness_pollution.R complete.\n")
