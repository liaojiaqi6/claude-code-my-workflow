# Expanded cancellation labels for the supplied ASIF/registry extract.
# Author: project research workflow / Codex; 2026-10-27.
# Functions only. Previous status helper and its verified outputs remain unchanged.

#' Identify labels explicitly indicating completed cancellation.
#' @param status Character registry-status labels (original or normalized).
#' @return Data table with normalized/core labels, decision and cancellation flags.
classify_expanded_status <- function(status) {
  normalized <- chartr("，（）", ",()", as.character(status))
  normalized <- gsub("[[:space:]\u3000]+", "", normalized)
  core <- sub("^公司状态[:：]?", "", normalized)
  present <- !is.na(core) & nzchar(core)
  negative <- present & grepl(
    "未.*注销|不予注销|非注销|待注销|拟注销|注销中|申请注销|注销申请|撤销注销|取消注销",
    core
  )
  completed <- c("注销", "已注销", "注销企业", "企业已注销", "该单位已注销",
    "吊销,已注销", "吊销(已注销)", "吊销后注销", "迁出注销")
  dated <- present & grepl(
    "^注销\\(注销日期[0-9]{4}年[0-9]{1,2}月[0-9]{1,2}日\\)$", core
  )
  cancelled <- present & !negative & (core %in% completed | dated)
  revoked <- core %in% c("吊销", "已吊销", "被吊销", "吊销企业")
  mentions_cancellation <- present & grepl("注销", core, fixed = TRUE)
  decision <- data.table::fcase(
    !present, "missing_status",
    negative, "excluded_not_completed_cancellation",
    cancelled, "included_completed_cancellation",
    revoked, "excluded_revoked_only",
    mentions_cancellation, "review_cancellation_label",
    default = "not_cancellation_status"
  )
  data.table::data.table(status_key = normalized, status_core = core,
    status_decision = decision, expanded_cancelled = cancelled,
    relocation_cancellation = cancelled & core == "迁出注销")
}

#' Apply the calendar-year rule without assigning outcomes to identity holds.
#' @param labels Output of classify_expanded_status with one row per candidate.
#' @param approval_date Date vector from the unchanged approval field.
#' @param window_start Inclusive January 1 of L+1, preserved from the prior run.
#' @param window_end Inclusive December 31 of L+5, preserved from the prior run.
#' @param resolved Logical vector; FALSE means identity/payload hold, not nonexit.
#' @return Logical predicate, NA for holds, FALSE for an unevaluable missing date.
#' Missing-date cases retain separate classifications; FALSE is not verified survival.
apply_expanded_window <- function(labels, approval_date, window_start, window_end,
                                  resolved) {
  stopifnot(nrow(labels) == length(approval_date),
    length(window_start) == length(approval_date),
    length(window_end) == length(approval_date),
    length(resolved) == length(approval_date), !anyNA(resolved),
    all(!is.na(window_start[resolved])), all(!is.na(window_end[resolved])))
  result <- rep(NA, length(resolved))
  result[resolved] <- labels$expanded_cancelled[resolved] &
    !is.na(approval_date[resolved]) &
    approval_date[resolved] >= window_start[resolved] &
    approval_date[resolved] <= window_end[resolved]
  result
}
