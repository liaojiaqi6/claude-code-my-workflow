#=====================================================#
# 02_ddd_baseline.R
# Baseline DDD regressions
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/baseline/ddd_baseline.tex       (no trends)
#          ${output}/baseline/ddd_baseline_trends.tex (province×group trends)
#=====================================================#

cat("\n--- 02_ddd_baseline.R ---\n")

dt <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes  <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
treat_vars <- c("CODTarget_Post_both", "SO2Target_Post_both",
                "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")

# ---- Fixed effects and clustering ----
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

# ---- Province × group linear trends ----
# Equivalent to Stata: i.prov#c.year_c#i.both etc.
# factor(prov):year_c:group creates province-specific slopes for each group
trends_terms <- c("factor(prov):year_c:both",
                  "factor(prov):year_c:COD_only",
                  "factor(prov):year_c:SO2_only")

build_formula <- function(y, extra_rhs = NULL) {
  rhs <- paste(treat_vars, collapse = " + ")
  if (!is.null(extra_rhs)) rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

coef_labels <- c(
  "CODTarget_Post_both"     = "COD target $\\times$ Post $\\times$ Both",
  "SO2Target_Post_both"     = "SO2 target $\\times$ Post $\\times$ Both",
  "CODTarget_Post_COD_only" = "COD target $\\times$ Post $\\times$ COD only",
  "SO2Target_Post_SO2_only" = "SO2 target $\\times$ Post $\\times$ SO2 only"
)

run_and_export <- function(extra_rhs, outfile, title_str) {
  fits <- lapply(outcomes, function(y) {
    feols(build_formula(y, extra_rhs), data = dt, vcov = cluster_str)
  })
  names(fits) <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")

  etable(fits,
         keep = paste0("%", treat_vars),
         dict = coef_labels,
         se.below = TRUE,
         signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
         fitstat = c("n", "wr2"),
         title = title_str,
         notes = c(
           paste0(ifelse(is.null(extra_rhs),
                         "No province\\\\times group trends.",
                         "Province\\\\times pollution-group linear trends included."),
                  " City\\\\times year, industry\\\\times year, city\\\\times industry",
                  " FEs absorbed. SE clustered at province\\\\times industry."),
           "$^*p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$."
         ),
         tex = TRUE,
         file = outfile,
         replace = TRUE)

  cat("Exported:", outfile, "\n")
  fits
}

# ---- (A) No province trends ----
fits_no_trend <- run_and_export(
  extra_rhs = NULL,
  outfile   = file.path(output, "baseline", "ddd_baseline_R.tex"),
  title_str = "Baseline DDD: Effects of 11th FYP Environmental Targets on Firm Outcomes"
)

# ---- (B) Province × group trends ----
fits_trends <- run_and_export(
  extra_rhs = trends_terms,
  outfile   = file.path(output, "baseline", "ddd_baseline_trends_R.tex"),
  title_str = "DDD with Province $\\times$ Group Linear Trends"
)

cat("02_ddd_baseline.R complete.\n")
