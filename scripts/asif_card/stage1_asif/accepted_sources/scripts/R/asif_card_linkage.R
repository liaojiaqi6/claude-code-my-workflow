# Shared deterministic helpers for the ASIF/CARD exit linkage.
# Author: project research workflow / Codex; 2026-10-27.
# Functions only; package loading and random seeds belong to entry scripts.

#' Recognize nonempty identifiers without interpreting generic placeholders as keys.
#' @param x Character vector.
#' @return Logical vector, never missing.
valid_link_text <- function(x) {
  !is.na(x) & nzchar(x) & !x %in% c(".", "NA", "N/A", "NULL", "NONE", "无", "暂无")
}

#' Validate organization-code check digits on normalized nine-character codes.
#' @param x Codes with whitespace and display hyphens removed.
#' @return Logical vector; placeholder and malformed codes are false.
valid_org_code <- function(x) {
  result <- rep(FALSE, length(x))
  take <- which(!is.na(x) & grepl("^[0-9A-Z]{8}[0-9X]$", x) &
                  !grepl("^(.)\\1{8}$", x))
  if (!length(take)) return(result)
  alphabet <- c(as.character(0:9), LETTERS)
  weights <- c(3L, 7L, 9L, 10L, 5L, 8L, 4L, 2L)
  score <- rep(0L, length(take))
  for (j in seq_len(8L)) {
    score <- score + (match(substr(x[take], j, j), alphabet) - 1L) * weights[[j]]
  }
  check <- 11L - score %% 11L
  expected <- ifelse(check == 10L, "X", ifelse(check == 11L, "0", as.character(check)))
  result[take] <- substr(x[take], 9L, 9L) == expected
  result
}

#' Validate the complete 18-character unified social credit code checksum.
#' @param x Conservatively normalized USCC strings.
#' @return Logical vector; this checks format/checksum, not registry authenticity.
valid_uscc_code <- function(x) {
  alphabet <- strsplit("0123456789ABCDEFGHJKLMNPQRTUWXY", "", fixed = TRUE)[[1L]]
  weights <- c(1L, 3L, 9L, 27L, 19L, 26L, 16L, 17L, 20L, 29L, 25L, 13L,
               8L, 24L, 10L, 30L, 28L)
  result <- rep(FALSE, length(x))
  take <- which(!is.na(x) & grepl("^[0-9A-HJ-NPQRTUWXY]{18}$", x) &
    !grepl("^(.)\\1{17}$", x))
  if (!length(take)) return(result)
  score <- rep(0L, length(take))
  for (j in 1:17) score <- score +
    (match(substr(x[take], j, j), alphabet) - 1L) * weights[[j]]
  result[take] <- substr(x[take], 18L, 18L) == alphabet[(31L - score %% 31L) %% 31L + 1L]
  result
}

#' Recognize plausible registration identifiers; no claim of checksum validation.
#' @param x Normalized registration codes.
#' @return Logical vector.
valid_reg_code <- function(x) {
  !is.na(x) & grepl("^([0-9]{13}|[0-9]{15}|[0-9A-Z]{18})$", x) &
    !grepl("^(.)\\1+$", x)
}

#' Require a substantive name without deleting legal-form or branch text.
#' @param x Conservatively normalized name.
#' @return Logical vector.
valid_firm_name <- function(x) {
  valid_link_text(x) & nchar(x, type = "chars", allowNA = TRUE) >= 4L &
    !grepl("^[0-9]+$", x)
}

#' Return a unique observed value or explicit missingness for conflicting values.
#' @param x Atomic vector of one field within a group.
#' @return Scalar with the input type.
unique_known <- function(x) {
  y <- unique(x[!is.na(x) & as.character(x) != ""])
  if (length(y) == 1L) y[[1L]] else x[NA_integer_][[1L]]
}

#' Quarantine possible changed-ID continuations without silently merging firms.
#' @param cohort Pre-policy incumbent roster with original_candidate flag.
#' @param raw ASIF identity history, including normalized keys.
#' @param presence Union of ancestor and annual-source firm-year presence.
#' @return Cohort with separate organization/name review flags and original last year.
flag_asif_continuations <- function(cohort, raw, presence) {
  result <- copy(cohort)
  result[, `:=`(last_year = last_year_id, shared_org_key = FALSE,
    last_year_org_evidence = NA_integer_, last_year_name_evidence = NA_integer_,
    org_continuation_review = FALSE, name_continuation_review = FALSE)]
  endpoints <- presence[, .(member_last = max(year)), by = firm_id]
  members <- unique(raw[valid_link_text(firm_id) & org_valid,
                        .(firm_id, org_key)])
  members <- merge(members, endpoints, by = "firm_id", all.x = TRUE)
  org_history <- members[, .(org_latest = max(member_last), n_ids = uniqueN(firm_id)),
                          by = org_key]
  org_evidence <- merge(members[firm_id %chin% result[original_candidate == TRUE, firm_id]],
                        org_history, by = "org_key")
  org_evidence <- org_evidence[, .(latest = max(org_latest), shared = any(n_ids > 1L)),
                                by = firm_id]
  result[org_evidence, `:=`(last_year_org_evidence = as.integer(i.latest),
    shared_org_key = i.shared, org_continuation_review = i.shared), on = "firm_id"]
  name_members <- unique(raw[valid_link_text(firm_id) & name_valid & !is.na(estab_year) &
    valid_link_text(province_key), .(firm_id, name_key, estab_year, province_key)])
  name_members <- merge(name_members, endpoints, by = "firm_id", all.x = TRUE)
  name_history <- name_members[, .(latest = max(member_last)),
                               by = .(name_key, estab_year, province_key)]
  name_evidence <- merge(name_members[firm_id %chin% result[original_candidate == TRUE, firm_id]],
    name_history, by = c("name_key", "estab_year", "province_key"))
  name_evidence <- name_evidence[, .(latest = max(latest)), by = firm_id]
  result[name_evidence, `:=`(last_year_name_evidence = as.integer(i.latest),
    name_continuation_review = i.latest > last_year_id), on = "firm_id"]
  result[, org_continuation_found := !is.na(last_year_org_evidence) &
           last_year_org_evidence > last_year_id]
  result[, continuation_review := org_continuation_review | name_continuation_review]
  result[, candidate := original_candidate & !continuation_review]
  result[, asif_state := fcase(last_year_id == 2009L, "present_at_endpoint",
    org_continuation_review, "shared_org_identity_review",
    name_continuation_review, "possible_name_continuation_review",
    last_year_id <= 2005L, "disappeared_by_2006",
    candidate, "post_2006_disappearance", default = "review")]
  stopifnot(all(result$last_year == result$last_year_id))
  result
}

#' Compile the shared, read-only bounded reader to a task-owned cache.
#' @param out_dir Task output directory.
#' @return Nothing; exported reader functions become available globally.
load_card_reader <- function(out_dir) {
  Rcpp::sourceCpp("scripts/R/asif_card_reader.cpp",
                  cacheDir = file.path(out_dir, "cpp_cache"), showOutput = FALSE)
}

#' Load only the schema-reader function definitions from the existing audited probe.
#' @return Environment containing read_schema and decode_uint, without executing its run.
load_schema_reader <- function() {
  definitions <- parse("scripts/R/42_probe_asif_card_exit.R", encoding = "UTF-8")
  env <- new.env(parent = globalenv())
  wanted <- c("decode_uint", "read_schema")
  for (expr in definitions) {
    if (is.call(expr) && identical(expr[[1L]], as.name("<-")) &&
        is.symbol(expr[[2L]]) && as.character(expr[[2L]]) %in% wanted) eval(expr, env)
  }
  stopifnot(all(vapply(wanted, exists, logical(1L), envir = env, inherits = FALSE)))
  env
}

#' Retrieve fixed-width offsets and enforce supported field types/date units.
#' @param info Structurally checked Stata schema.
#' @param fields Named vector: output name = source variable.
#' @return Data table of validated selected fields.
select_fixed_schema <- function(info, fields) {
  s <- as.data.table(info$schema)
  s[, offset := c(0L, head(cumsum(width), -1L))]
  stopifnot(all(unname(fields) %in% s$variable))
  selected <- s[match(unname(fields), variable)]
  selected[, output_name := names(fields)]
  stopifnot(!any(selected$stata_type == 32768L))
  date_rows <- selected$variable %in% c("成立日期", "核准日期")
  stopifnot(all(startsWith(selected$stata_format[date_rows], "%td")),
            all(selected$stata_type[date_rows] %in% 65526:65530))
  selected
}

#' Save a new RDS without overwriting a previous result.
#' @param object Serializable computed object.
#' @param path New destination path.
#' @return Destination invisibly.
save_new_rds <- function(object, path) {
  stopifnot(!file.exists(path))
  staging <- tempfile(paste0(basename(path), ".partial_"), tmpdir = dirname(path))
  saveRDS(object, staging, compress = "gzip")
  stopifnot(file.info(staging)$size > 0L, !file.exists(path), file.rename(staging, path))
  stopifnot(file.info(path)$size > 0L)
  invisible(path)
}

#' Classify the registry status by explicit dictionary, not a substring for 注销.
#' @param x Original registry status.
#' @return Classification string for each record.
classify_card_status <- function(x) {
  status <- normalize_link_keys(as.character(x), FALSE)
  fcase(status %chin% c("注销", "已注销", "注销企业", "吊销,已注销", "吊销(已注销)"),
        "cancelled",
        status %chin% c("吊销", "已吊销", "吊销企业", "吊销,未注销", "吊销(未注销)"),
        "revoked_not_cancelled",
        status %chin% c("存续", "在业", "开业", "正常", "在营", "在营(开业)企业",
                        "存续(在营、开业、在册)", "在营(开业)", "在册"), "active_registration",
        status %chin% c("迁出", "已迁出"), "relocated",
        !valid_link_text(status) | status %chin% c("未公开", "未知"), "unknown_status",
        default = "other_status_review")
}

#' Assign the requested five-calendar-year outcome while preserving unresolved cases.
#' @param last_year Last ASIF year after continuation checks.
#' @param status_group Dictionary-based status.
#' @param approval_date Stata approval day converted to Date.
#' @param establishment_date CARD establishment date.
#' @return Data table with classification, boundaries, and positive-event indicator.
classify_exit_window <- function(last_year, status_group, approval_date, establishment_date) {
  status_group[is.na(status_group) | !nzchar(status_group)] <- "unknown_status"
  low <- as.Date(paste0(last_year + 1L, "-01-01"))
  high <- as.Date(paste0(last_year + 5L, "-12-31"))
  last_start <- as.Date(paste0(last_year, "-01-01"))
  impossible <- !is.na(approval_date) & !is.na(establishment_date) &
    approval_date < establishment_date
  group <- fcase(
    impossible, "approval_before_establishment",
    status_group != "cancelled", paste0("matched_", status_group),
    is.na(approval_date), "cancelled_date_missing",
    approval_date < last_start, "cancelled_before_last_asif_year",
    approval_date < low, "cancelled_in_last_asif_year",
    approval_date <= high, "confirmed_exit_within_five_years",
    default = "cancelled_after_five_years")
  data.table(window_start = low, window_end = high, exit_category = group,
             confirmed_exit = fifelse(group == "confirmed_exit_within_five_years", 1L,
                                       NA_integer_))
}
