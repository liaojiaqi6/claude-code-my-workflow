# Rscript supplies the launcher's location. Interactive use starts at the project root.
launcher <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
root <- if (length(launcher) == 1L && basename(launcher) == "run_robustness.R") {
  normalizePath(file.path(dirname(launcher), "..", ".."), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(".", winslash = "/", mustWork = TRUE)
}
stopifnot(file.exists(file.path(root, "scripts", "R", "01_sample_prep.R")))

data    <- file.path(root, "Data")
scripts <- file.path(root, "scripts", "R")
output  <- file.path(root, "output")
logs    <- file.path(root, "logs")
figs    <- file.path(root, "Figures")

pkgs <- c("haven", "data.table", "fixest", "ggplot2",
          "patchwork", "modelsummary", "kableExtra",
          "stringr", "scales")
to_install <- pkgs[!pkgs %in% installed.packages()[, "Package"]]
if (length(to_install)) install.packages(to_install, repos = "https://cloud.r-project.org")
invisible(lapply(pkgs, library, character.only = TRUE))

for (d in c(file.path(output, "baseline"), file.path(output, "robust"), logs, figs))
  dir.create(d, showWarnings = FALSE, recursive = TRUE)

source(file.path(scripts, "01_sample_prep.R"))
source(file.path(scripts, "04_robustness_pollution.R"))
