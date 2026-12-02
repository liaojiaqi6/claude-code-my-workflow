launcher <- grep("^--file=", commandArgs(), value = TRUE)
root <- if (length(launcher) == 1L && basename(sub("^--file=", "", launcher)) == "_run15.R") {
  normalizePath(file.path(dirname(sub("^--file=", "", launcher)), "..", ".."), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(".", winslash = "/", mustWork = TRUE)
}
stopifnot(file.exists(file.path(root, "scripts", "R", "_run15.R")))
data    <- file.path(root, "Data")
output  <- file.path(root, "output")
figures <- file.path(root, "Figures")
dir.create(figures, recursive = TRUE, showWarnings = FALSE)
library(data.table)
library(fixest)
library(ggplot2)
library(patchwork)
source(file.path(root, "scripts", "R", "15_binary_intensity_ddd.R"))
