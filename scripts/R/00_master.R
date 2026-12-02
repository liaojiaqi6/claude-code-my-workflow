#=====================================================#
# 00_master.R
# Entry point for full R replication of the analysis
# Environmental Regulations and Firm Behavior — 11th FYP
# Author: Jiaqi Liao, Renmin University of China
#=====================================================#

# Rscript supplies the launcher's location. Interactive use starts at the project root.
launcher <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
root <- if (length(launcher) == 1L && basename(launcher) == "00_master.R") {
  normalizePath(file.path(dirname(launcher), "..", ".."), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(".", winslash = "/", mustWork = TRUE)
}
stopifnot(file.exists(file.path(root, "scripts", "R", "01_sample_prep.R")))

# --- Packages (install if missing) ---
pkgs <- c("haven", "data.table", "fixest", "ggplot2",
          "patchwork", "modelsummary", "kableExtra",
          "stringr", "scales")
to_install <- pkgs[!pkgs %in% installed.packages()[, "Package"]]
if (length(to_install)) install.packages(to_install)
invisible(lapply(pkgs, library, character.only = TRUE))

# --- Paths ---
data   <- file.path(root, "Data")
scripts <- file.path(root, "scripts", "R")
output <- file.path(root, "output")
logs   <- file.path(root, "logs")
figs   <- file.path(root, "Figures")

for (d in c(file.path(output, "baseline"),
            file.path(output, "robust"),
            logs, figs)) {
  dir.create(d, showWarnings = FALSE, recursive = TRUE)
}

# --- Pipeline ---
source(file.path(scripts, "01_sample_prep.R"))
source(file.path(scripts, "02_ddd_baseline.R"))
source(file.path(scripts, "03_event_study.R"))
source(file.path(scripts, "04_robustness_pollution.R"))
source(file.path(scripts, "05_robustness_identification.R"))
source(file.path(scripts, "06_compare_definitions.R"))
source(file.path(scripts, "07_binary_target_did.R"))
source(file.path(scripts, "08_strict_cod_only.R"))
source(file.path(scripts, "09_dose_response.R"))
source(file.path(scripts, "10_prov_ind_trends.R"))
source(file.path(scripts, "11_alt_samples.R"))
source(file.path(scripts, "12_alt_classifications.R"))
source(file.path(scripts, "13_publication_output.R"))
