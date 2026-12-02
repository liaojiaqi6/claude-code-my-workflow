#=====================================================#
# 07_binary_target_did.R
# Binary city-target DiD
#   Replace continuous CODTarget/SO2Target with binary
#   "high target" = above provincial median.
#   Removes linearity assumption; within-province comparison.
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/robust/ddd_binary_R.tex
#          ${output}/robust/pretrend_binary.txt
#          ${output}/robust/ES_*_binary.png
#=====================================================#

cat("\n--- 07_binary_target_did.R ---\n")
t0 <- proc.time()

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes    <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

# ---- Shared helpers ----
make_evt <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]; G <- dt[[grp_var]]
  dt[[paste0(prefix,"pre5")]]  <- T * dt$x1 * G
  dt[[paste0(prefix,"pre4")]]  <- T * dt$x2 * G
  dt[[paste0(prefix,"pre3")]]  <- T * dt$x3 * G
  dt[[paste0(prefix,"pre2")]]  <- T * dt$x4 * G
  dt[[paste0(prefix,"pre1")]]  <- 0
  dt[[paste0(prefix,"post1")]] <- T * dt$x6 * G
  dt[[paste0(prefix,"post2")]] <- T * dt$x7 * G
  dt[[paste0(prefix,"post3")]] <- T * dt$x8 * G
  dt[[paste0(prefix,"post4")]] <- T * dt$x9 * G
  dt
}
pretrend_p <- function(fit, prefix) {
  vars <- paste0(prefix, "pre", 2:5)
  found <- vars[vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}
extract_coefs <- function(fit, prefix) {
  nms <- paste0(prefix, c(paste0("pre",5:2), paste0("post",1:4)))
  cf <- coef(fit); se_ <- se(fit); ci <- confint(fit)
  ref <- data.frame(term=paste0(prefix,"pre1"), estimate=0, std.error=0,
                    conf.low=0, conf.high=0, t_index=5, stringsAsFactors=FALSE)
  rows <- lapply(seq_along(nms), function(i) {
    nm <- nms[i]
    if (!nm %in% names(cf)) return(NULL)
    data.frame(term=nm, estimate=cf[nm], std.error=se_[nm],
               conf.low=ci[nm,1], conf.high=ci[nm,2],
               t_index=c(1:4,6:9)[i], stringsAsFactors=FALSE)
  })
  rows <- do.call(rbind, c(rows, list(ref)))
  rows[order(rows$t_index), ]
}
plot_es <- function(df, label, p_val, main="") {
  p_str <- ifelse(is.na(p_val), "NA", sprintf("%.3f", p_val))
  ggplot(df, aes(x=t_index, y=estimate)) +
    geom_hline(yintercept=0, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_vline(xintercept=5.5, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_ribbon(aes(ymin=conf.low, ymax=conf.high), alpha=0.15, fill="steelblue") +
    geom_line(color="steelblue", linewidth=0.7) +
    geom_point(color="steelblue", size=2) +
    scale_x_continuous(breaks=1:9, labels=c("2001","2002","2003","2004","2005",
                                             "2006","2007","2008","2009")) +
    labs(title=paste0(label,"  [p=",p_str,"]"), x=NULL, y="Coefficient") +
    theme_bw(base_size=9) + theme(plot.title=element_text(size=8))
}

#==============================================================#
# Build binary treatment variables
#==============================================================#
dt <- copy(dt_base)

# Binary: above provincial median = "high target"
dt[, HighCOD := as.integer(CODTarget > median(CODTarget, na.rm=TRUE)), by = prov]
dt[, HighSO2 := as.integer(SO2Target > median(SO2Target, na.rm=TRUE)), by = prov]

cat(sprintf("HighCOD: %d high-target cities; HighSO2: %d high-target cities\n",
            dt[, uniqueN(city[HighCOD==1])],
            dt[, uniqueN(city[HighSO2==1])]))

# Treatment interactions (4 groups)
dt[, HighCOD_Post_both     := HighCOD * Post * both]
dt[, HighCOD_Post_COD_only := HighCOD * Post * COD_only]
dt[, HighSO2_Post_both     := HighSO2 * Post * both]
dt[, HighSO2_Post_SO2_only := HighSO2 * Post * SO2_only]

# Falsification: cross-pollutant
dt[, HighCOD_Post_SO2_only := HighCOD * Post * SO2_only]  # should ≈ 0
dt[, HighSO2_Post_COD_only := HighSO2 * Post * COD_only]  # should ≈ 0

treat_vars_main <- c("HighCOD_Post_both", "HighSO2_Post_both",
                     "HighCOD_Post_COD_only", "HighSO2_Post_SO2_only")
treat_vars_falsif <- c("HighCOD_Post_SO2_only", "HighSO2_Post_COD_only")

coef_labels <- c(
  "HighCOD_Post_both"     = "High COD city $\\times$ Post $\\times$ Both",
  "HighSO2_Post_both"     = "High SO2 city $\\times$ Post $\\times$ Both",
  "HighCOD_Post_COD_only" = "High COD city $\\times$ Post $\\times$ COD only",
  "HighSO2_Post_SO2_only" = "High SO2 city $\\times$ Post $\\times$ SO2 only",
  "HighCOD_Post_SO2_only" = "High COD city $\\times$ Post $\\times$ SO2 only [placebo]",
  "HighSO2_Post_COD_only" = "High SO2 city $\\times$ Post $\\times$ COD only [placebo]"
)

build_fml <- function(y, tvars) {
  as.formula(paste0(y, " ~ ", paste(tvars, collapse=" + "), " | ", fe_str))
}

#==============================================================#
# Main DDD table
#==============================================================#
cat("--- Binary DiD: main table ---\n")
fits_main <- lapply(setNames(outcomes, c("ln(Emp)","ln(Output)","ln(Sales)","Real Profit","Real VA")),
                    function(y) feols(build_fml(y, treat_vars_main), data=dt, vcov=cluster_str))

etable(fits_main,
       keep    = paste0("%", treat_vars_main),
       dict    = coef_labels,
       se.below = TRUE,
       signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title   = "Binary City-Target DiD: High vs.~Low Target Cities",
       notes   = c(
         paste0("High target = above provincial median of city target intensity.",
                " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry",
                " FEs. SE clustered at province$\\\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
       ),
       tex = TRUE,
       file = file.path(output, "robust", "ddd_binary_R.tex"),
       replace = TRUE)
cat("Exported: ddd_binary_R.tex\n")

#==============================================================#
# Falsification table
#==============================================================#
cat("--- Binary DiD: falsification table ---\n")
fits_falsif <- lapply(setNames(outcomes, c("ln(Emp)","ln(Output)","ln(Sales)","Real Profit","Real VA")),
                      function(y) feols(build_fml(y, c(treat_vars_main, treat_vars_falsif)),
                                        data=dt, vcov=cluster_str))

etable(fits_falsif,
       keep    = paste0("%", treat_vars_falsif),
       dict    = coef_labels,
       se.below = TRUE,
       signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title   = "Binary DiD: Falsification (Cross-Pollutant --- Should Be Zero)",
       notes   = c(
         paste0("Placebo: High-COD-target city $\\\\times$ Post $\\\\times$ SO2-only industry",
                " (and vice versa). If identification is valid, these should be near zero.",
                " SE clustered at province$\\\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
       ),
       tex = TRUE,
       file = file.path(output, "robust", "ddd_binary_falsif_R.tex"),
       replace = TRUE)
cat("Exported: ddd_binary_falsif_R.tex\n")

#==============================================================#
# Pre-trend tests + Event studies
#==============================================================#
cat("--- Binary DiD: pre-trend tests ---\n")

dt <- make_evt(dt, "HighCOD", "both",     "HighCOD_both")
dt <- make_evt(dt, "HighSO2", "both",     "HighSO2_both")
dt <- make_evt(dt, "HighCOD", "COD_only", "HighCOD_CODonly")
dt <- make_evt(dt, "HighSO2", "SO2_only", "HighSO2_SO2only")

event_vars_all <- c(
  paste0("HighCOD_both",    c(paste0("pre",5:1), paste0("post",1:4))),
  paste0("HighSO2_both",    c(paste0("pre",5:1), paste0("post",1:4))),
  paste0("HighCOD_CODonly", c(paste0("pre",5:1), paste0("post",1:4))),
  paste0("HighSO2_SO2only", c(paste0("pre",5:1), paste0("post",1:4)))
)

sink(file.path(output, "robust", "pretrend_binary.txt"))
cat("Binary City-Target DiD: Pre-trend F-test p-values\n")
cat("High target = above provincial median. Reference: 2005. Test: 2001-2004.\n")
cat(strrep("=", 60), "\n")
sink()

for (y in outcomes) {
  ev_ref <- event_vars_all[!grepl("pre1$", event_vars_all)]
  fml_es <- as.formula(paste0(y, " ~ ", paste(ev_ref, collapse=" + "), " | ", fe_str))
  fit_es <- feols(fml_es, data=dt, vcov=cluster_str)

  p_cb <- pretrend_p(fit_es, "HighCOD_both")
  p_sb <- pretrend_p(fit_es, "HighSO2_both")
  p_co <- pretrend_p(fit_es, "HighCOD_CODonly")
  p_so <- pretrend_p(fit_es, "HighSO2_SO2only")

  sink(file.path(output, "robust", "pretrend_binary.txt"), append=TRUE)
  cat(sprintf("\n[%s]\n  HighCOD x Both:  p = %.4f\n  HighSO2 x Both:  p = %.4f\n  HighCOD x COD_only: p = %.4f\n  HighSO2 x SO2_only: p = %.4f\n",
              y, p_cb, p_sb, p_co, p_so))
  sink()

  if (y %in% c("lnemp","lnoutput","rprofit","rva")) {
    panels <- list(
      plot_es(extract_coefs(fit_es,"HighCOD_CODonly"), "HighCOD x COD_only", p_co, y),
      plot_es(extract_coefs(fit_es,"HighSO2_SO2only"), "HighSO2 x SO2_only", p_so, y),
      plot_es(extract_coefs(fit_es,"HighCOD_both"),    "HighCOD x Both",     p_cb, y),
      plot_es(extract_coefs(fit_es,"HighSO2_both"),    "HighSO2 x Both",     p_sb, y)
    )
    fig <- wrap_plots(panels, ncol=2) +
      plot_annotation(title=paste0("Binary DiD Event Study: ",y),
                      theme=theme(plot.title=element_text(size=10)))
    ggsave(file.path(output, "robust", paste0("ES_",y,"_binary.png")),
           fig, width=9, height=6, dpi=150)
    cat("  Saved ES_",y,"_binary.png\n", sep="")
  }
}

cat("Saved pretrend_binary.txt\n")
cat(sprintf("\n07_binary_target_did.R complete (%.1f s)\n", (proc.time()-t0)["elapsed"]))
