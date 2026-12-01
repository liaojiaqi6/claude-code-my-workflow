# ============================================================
# Latest-ASIF I1 technical report: read-only verifier
# Inputs: output/i1_latest_20261110/report/
# Outputs: Console pass/fail only.
# ============================================================

root <- "output/i1_latest_20261110/report"
stopifnot(dir.exists(root))
manifest <- readRDS(file.path(root, "manifest.rds"))
artifact_paths <- file.path(root, names(manifest$artifact_md5))
artifact_md5 <- tools::md5sum(artifact_paths)
names(artifact_md5) <- names(manifest$artifact_md5)
html <- paste(readLines(file.path(root, "results.html"), encoding = "UTF-8"), collapse = "\n")
expected_artifacts <- c(
  "results.html",
  paste0("tables/", c(
    "asif_preferred_static.csv", "cesd_base_static.csv", "exit_w5_six_four.csv",
    "exit_all_windows_raw_p_lt_010.csv", "joint_pretrend_tests.csv"
  )),
  paste0("figures/", c(
    "asif_preferred_static_forest.png", "exit_w5_six_four_forest.png",
    "joint_pretrend_overview.png"
  ))
)
disk_artifacts <- list.files(root, recursive = TRUE, full.names = FALSE)
disk_artifacts <- gsub("\\\\", "/", disk_artifacts)
disk_artifacts <- setdiff(disk_artifacts, "manifest.rds")

stopifnot(
  identical(manifest$status, "complete"),
  manifest$model_count == 114L,
  manifest$coefficient_count == 2300L,
  manifest$test_count == 730L,
  identical(sort(names(manifest$artifact_md5)), sort(expected_artifacts)),
  identical(sort(disk_artifacts), sort(expected_artifacts)),
  identical(artifact_md5, manifest$artifact_md5),
  identical(manifest$code_md5, tools::md5sum(names(manifest$code_md5))),
  identical(manifest$input_md5, tools::md5sum(names(manifest$input_md5))),
  grepl("注销", html, fixed = TRUE),
  grepl("吊销", html, fixed = TRUE),
  grepl("four-term", html, fixed = TRUE),
  grepl("Holm", html, fixed = TRUE),
  grepl("no historical-estimate comparison", html, fixed = TRUE),
  !grepl("October", html, fixed = TRUE),
  !grepl("November 5", html, fixed = TRUE)
)
message("Technical report verification passed: 9 artifacts plus manifest.")
