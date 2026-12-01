# Four-term restrictions compared with the six-term joint models: CESD and ASIF.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: latest CESD zero-missing fits; ASIF stable-firm static/event fits.
# Outputs: output/four_term_comparison/; no changes to earlier analysis artifacts.
# Options: --dataset=CESD or --dataset=ASIF, --models-only, --resume, --report-only.

# 0. Fixed workflow and configuration ------------------------------------------
library(data.table)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
setFixest_nthreads(1L)
arguments <- commandArgs(trailingOnly = TRUE)
root_dir <- "output/four_term_comparison"
invisible(lapply(file.path(root_dir, c("tables", "figures")), dir.create,
  recursive = TRUE, showWarnings = FALSE))
dataset_argument <- sub("^--dataset=", "", arguments[startsWith(arguments, "--dataset=")])
datasets <- if (length(dataset_argument)) dataset_argument else c("CESD", "ASIF")
stopifnot(length(datasets) <= 2L, !anyDuplicated(datasets),
  all(datasets %in% c("CESD", "ASIF")))
four_terms <- c("so2_S", "so2_B", "cod_C", "cod_B")
six_terms <- c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B")
paths <- data.table(path = six_terms, pollutant = rep(c("SO2", "COD"), each = 3),
  group = rep(c("S", "C", "B"), 2))
definitions <- c("I1", "I3")
target_scale <- 10
policy_year <- 2006L
reference_year <- 2005L
fe_string <- "city^year + cic2^year + city^cic2"
small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")

# 1. Dataset-specific engines can run independently with identical code --------
if (!"--report-only" %in% arguments) for (dataset_name in datasets) {
  source("scripts/R/27_four_term_estimation.R", local = TRUE)
}
if (!"--models-only" %in% arguments)
  source("scripts/R/27_four_term_report.R", local = TRUE)
