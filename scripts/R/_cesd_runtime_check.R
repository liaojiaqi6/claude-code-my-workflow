# Bounded execution diagnostic for unchanged CESD PPML mathematics.
# Author: project research workflow / Codex; date: 2026-10-22.
# Input: saved requested panel; output: timing and coefficient-equivalence RDS/CSV.
library(data.table)
library(fixest)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(1L)
panel <- as.data.table(readRDS("output/cesd_restricted_steps/analysis_panel.rds"))
record <- readRDS("output/cesd_restricted_steps/models/I1_cod_tons_SO2_broad.rds")
panel[, so2_broad := SO2Target / 10 * Post * as.integer(I1 %in% c("S", "B"))]
elapsed <- system.time(fit <- fepois(cod_tons ~ so2_broad | city^year + cic2^year + city^cic2,
  data = panel, vcov = ~city, ssc = record$signature$ssc, glm.iter = 200, glm.tol = 1e-8,
  notes = FALSE, data.save = FALSE, mem.clean = FALSE, nthreads = 1L))
comparison <- data.table(elapsed_seconds = unname(elapsed[["elapsed"]]),
  maximum_coefficient_difference = max(abs(coef(fit) - coef(record$fit))),
  maximum_vcov_difference = max(abs(vcov(fit) - vcov(record$fit))),
  identical_sample = identical(panel$source_row[obs(fit)], record$sample_rows))
stopifnot(comparison$maximum_coefficient_difference < 1e-8,
  comparison$maximum_vcov_difference < 1e-8, comparison$identical_sample)
fwrite(comparison, "output/cesd_restricted_steps/runtime_check.csv")
saveRDS(list(comparison = comparison, timing = elapsed),
  "output/cesd_restricted_steps/runtime_check.rds")
