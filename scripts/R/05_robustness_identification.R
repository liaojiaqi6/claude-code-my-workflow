#=====================================================#
# 05_robustness_identification.R
# Alternative identification strategies
#
# Alt D — Province×Year FE
#   Absorbs province-level time-varying confounders.
#   Identification: within-province variation in
#   city targets × industry pollution type × Post.
#
# Alt E — Continuous emission intensity DDD
#   Replace binary group indicators with industry-level
#   SO2/COD emission intensity (kg per 10k RMB output).
#   Treatment: CityTarget × Post × IndustryIntensity.
#
# Alt F — Ownership heterogeneity
#   Run baseline DDD separately for SOE, private, foreign.
#   Tests whether regulatory response differs by ownership.
#
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/robust/ddd_altD_R.tex
#          ${output}/robust/ddd_altE_R.tex
#          ${output}/robust/ddd_altF_soe_R.tex
#          ${output}/robust/ddd_altF_private_R.tex
#          ${output}/robust/ddd_altF_foreign_R.tex
#          ${output}/robust/pretrend_altD.txt
#          ${output}/robust/ES_*_altD_R.png
#=====================================================#

cat("\n--- 05_robustness_identification.R ---\n")

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))
dir.create(file.path(output, "robust"), showWarnings = FALSE)

outcomes     <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
treat_vars   <- c("CODTarget_Post_both", "SO2Target_Post_both",
                  "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")
fe_base      <- "city^year + cic2^year + city^cic2"
cluster_str  <- ~prov:cic2

coef_labels <- c(
  "CODTarget_Post_both"     = "COD target $\\times$ Post $\\times$ Both",
  "SO2Target_Post_both"     = "SO2 target $\\times$ Post $\\times$ Both",
  "CODTarget_Post_COD_only" = "COD target $\\times$ Post $\\times$ COD only",
  "SO2Target_Post_SO2_only" = "SO2 target $\\times$ Post $\\times$ SO2 only"
)

# ---- Helpers ----

build_ddd_fml <- function(y, fe_str, extra_rhs = NULL) {
  rhs <- paste(treat_vars, collapse = " + ")
  if (!is.null(extra_rhs))
    rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

run_ddd <- function(dt, fe_str, extra_rhs = NULL) {
  lapply(setNames(outcomes, c("ln(Emp)", "ln(Output)", "ln(Sales)",
                              "Real Profit", "Real VA")),
         function(y) feols(build_ddd_fml(y, fe_str, extra_rhs),
                           data = dt, vcov = cluster_str))
}

export_ddd <- function(fits, outfile, title_str, note_extra = NULL) {
  base_notes <- c(
    paste0(note_extra,
           " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry",
           " FEs absorbed. SE clustered at province$\\\\times$industry."),
    "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
  )
  etable(fits,
         keep    = paste0("%", treat_vars),
         dict    = coef_labels,
         se.below = TRUE,
         signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
         fitstat = c("n", "wr2"),
         title   = title_str,
         notes   = base_notes,
         tex     = TRUE,
         file    = outfile,
         replace = TRUE)
  cat("Exported:", outfile, "\n")
}

build_es_fml <- function(y, event_vars, fe_str, extra_rhs = NULL) {
  ev_ref <- event_vars[!grepl("pre1$", event_vars)]
  rhs    <- paste(ev_ref, collapse = " + ")
  if (!is.null(extra_rhs))
    rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

pretrend_p <- function(fit, prefix) {
  pre_vars <- paste0(prefix, "pre", 2:5)
  found    <- pre_vars[pre_vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}

extract_coefs <- function(fit, prefix) {
  var_names <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf <- coef(fit); se_ <- se(fit); ci <- confint(fit)
  ref_row <- data.frame(term = paste0(prefix, "pre1"),
                        estimate = 0, std.error = 0,
                        conf.low = 0, conf.high = 0,
                        t_index = 5, stringsAsFactors = FALSE)
  rows <- lapply(seq_along(var_names), function(i) {
    nm <- var_names[i]
    if (!nm %in% names(cf)) return(NULL)
    data.frame(term = nm, estimate = cf[nm], std.error = se_[nm],
               conf.low = ci[nm, 1], conf.high = ci[nm, 2],
               t_index = c(1:4, 6:9)[i], stringsAsFactors = FALSE)
  })
  rows <- do.call(rbind, c(rows, list(ref_row)))
  rows[order(rows$t_index), ]
}

plot_es <- function(coef_df, group_label, p_val, title_str) {
  ggplot(coef_df, aes(x = t_index, y = estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_vline(xintercept = 5.5, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_ribbon(aes(ymin = conf.low, ymax = conf.high), alpha = 0.15, fill = "steelblue") +
    geom_line(color = "steelblue", linewidth = 0.7) +
    geom_point(color = "steelblue", size = 2) +
    scale_x_continuous(breaks = 1:9,
                       labels = c("2001","2002","2003","2004","2005",
                                  "2006","2007","2008","2009")) +
    labs(title  = paste0(group_label, "  [pre-trend p = ",
                         ifelse(is.na(p_val), "NA", sprintf("%.3f", p_val)), "]"),
         x = NULL, y = "Coefficient") +
    theme_bw(base_size = 9) +
    theme(plot.title = element_text(size = 8))
}

#==============================================================#
# ALT D — Province × Year FE
#==============================================================#
cat("\n--- Alt D: Province x Year FE ---\n")

fe_D <- paste(fe_base, "prov^year", sep = " + ")

fits_D <- run_ddd(dt_base, fe_D)
export_ddd(fits_D,
           outfile    = file.path(output, "robust", "ddd_altD_R.tex"),
           title_str  = "Alt D: Province$\\times$Year FE (Absorbing Province-Level Shocks)",
           note_extra = "Province\\\\times year FE added.")

# ---- Event study for Alt D — construct event dummies first ----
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

dt_D_es <- copy(dt_base)
dt_D_es <- make_event_dummies_dt(dt_D_es, "CODTarget", "both",     "COD_both")
dt_D_es <- make_event_dummies_dt(dt_D_es, "SO2Target", "both",     "SO2_both")
dt_D_es <- make_event_dummies_dt(dt_D_es, "CODTarget", "COD_only", "COD_only")
dt_D_es <- make_event_dummies_dt(dt_D_es, "SO2Target", "SO2_only", "SO2_only")

event_vars_D <- c(
  paste0("COD_both",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("SO2_both",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("COD_only",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("SO2_only",  c(paste0("pre",  5:1), paste0("post", 1:4)))
)

pretrend_lines_D <- character(0)

for (y in outcomes) {
  fml_es <- build_es_fml(y, event_vars_D, fe_D)
  fit_es  <- feols(fml_es, data = dt_D_es, vcov = cluster_str)

  p_cb <- pretrend_p(fit_es, "COD_both")
  p_sb <- pretrend_p(fit_es, "SO2_both")
  p_co <- pretrend_p(fit_es, "COD_only")
  p_so <- pretrend_p(fit_es, "SO2_only")

  pretrend_lines_D <- c(pretrend_lines_D,
    sprintf("%-12s  COD_both=%.3f  SO2_both=%.3f  COD_only=%.3f  SO2_only=%.3f",
            y, p_cb, p_sb, p_co, p_so))

  panels <- list(
    plot_es(extract_coefs(fit_es, "COD_only"), "COD only",    p_co, y),
    plot_es(extract_coefs(fit_es, "SO2_only"), "SO2 only",    p_so, y),
    plot_es(extract_coefs(fit_es, "COD_both"), "Both (COD t.)", p_cb, y),
    plot_es(extract_coefs(fit_es, "SO2_both"), "Both (SO2 t.)", p_sb, y)
  )
  fig <- wrap_plots(panels, ncol = 2) +
    plot_annotation(title = paste0("Alt D Event Study: ", y, " (Province×Year FE)"),
                    theme = theme(plot.title = element_text(size = 10)))
  ggsave(file.path(output, "robust", paste0("ES_", y, "_altD_R.png")),
         fig, width = 9, height = 6, dpi = 150)
  cat("  Saved ES_", y, "_altD_R.png\n", sep = "")
}

writeLines(c("Alt D Pre-trend p-values (Province×Year FE)", "",
             pretrend_lines_D),
           file.path(output, "robust", "pretrend_altD.txt"))
cat("Saved pretrend_altD.txt\n")

#==============================================================#
# ALT E — Continuous emission intensity DDD
#  Treatment: CityTarget × Post × IndustryIntensity
#  industry intensity = SO2_output (kg SO2 per 10k RMB output)
#                      COD_output (kg COD per 10k RMB output)
#==============================================================#
cat("\n--- Alt E: Continuous emission intensity ---\n")

dt_E <- copy(dt_base)
# Industry-level intensity already merged; construct triple interactions
dt_E[, COD_int_Post := CODTarget * Post * COD_output]
dt_E[, SO2_int_Post := SO2Target * Post * SO2_output]

treat_E <- c("COD_int_Post", "SO2_int_Post")

coef_labels_E <- c(
  "COD_int_Post" = "COD target $\\times$ Post $\\times$ COD intensity",
  "SO2_int_Post" = "SO2 target $\\times$ Post $\\times$ SO2 intensity"
)

build_ddd_E <- function(y) {
  rhs <- paste(treat_E, collapse = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_base))
}

fits_E <- lapply(setNames(outcomes, c("ln(Emp)", "ln(Output)", "ln(Sales)",
                                      "Real Profit", "Real VA")),
                 function(y) feols(build_ddd_E(y), data = dt_E, vcov = cluster_str))

etable(fits_E,
       keep    = paste0("%", treat_E),
       dict    = coef_labels_E,
       se.below = TRUE,
       signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
       fitstat = c("n", "wr2"),
       title   = "Alt E: Continuous Emission Intensity DDD",
       notes   = c(
         paste0("Treatment = CityTarget $\\\\times$ Post $\\\\times$ IndustryIntensity",
                " (kg pollutant per 10k RMB output).",
                " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry",
                " FEs absorbed. SE clustered at province$\\\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
       ),
       tex   = TRUE,
       file  = file.path(output, "robust", "ddd_altE_R.tex"),
       replace = TRUE)
cat("Exported: ddd_altE_R.tex\n")

#==============================================================#
# ALT F — Ownership heterogeneity
#  SOE = 国有控股; Private = 私人控股; Foreign = 外商控股 + 港澳台控股
#==============================================================#
cat("\n--- Alt F: Ownership heterogeneity ---\n")

owner_groups <- list(
  soe     = list(label = "SOE (state-controlled)",
                 vals  = "国有控股",
                 file  = "ddd_altF_soe_R.tex"),
  private = list(label = "Private firms",
                 vals  = "私人控股",
                 file  = "ddd_altF_private_R.tex"),
  foreign = list(label = "Foreign and HMT firms",
                 vals  = c("外商控股", "港澳台控股"),
                 file  = "ddd_altF_foreign_R.tex")
)

for (g in names(owner_groups)) {
  og   <- owner_groups[[g]]
  dt_g <- dt_base[ownership %in% og$vals]
  cat(sprintf("  %s: %d obs\n", og$label, nrow(dt_g)))
  if (nrow(dt_g) < 1000) { cat("  Too few obs, skipping\n"); next }

  fits_g <- run_ddd(dt_g, fe_base)
  export_ddd(fits_g,
             outfile    = file.path(output, "robust", og$file),
             title_str  = paste0("Alt F: DDD --- ", og$label),
             note_extra = paste0("Sample: ", og$label, "."))
}

cat("\n05_robustness_identification.R complete.\n")
