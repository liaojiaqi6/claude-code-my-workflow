# Helpers for evidence-based registry duplicate/alias auditing, 2026-10-30.

#' Normalize only name presentation, without removing substantive/legal words.
#' @param x Raw names or aliases.
#' @return Names with outer whitespace removed and full-width parentheses folded.
identity_name <- function(x) {
  x <- chartr("（）", "()", x)
  gsub("^[\\s\\p{Z}]+|[\\s\\p{Z}]+$", "", x, perl = TRUE)
}

#' Read a complete literal name or a strictly quoted list without punctuation splitting.
#' @param x A raw 曾用名 field.
#' @return Complete former-name tokens; source text remains separately preserved.
former_name_tokens <- function(x) {
  if (is.na(x) || !nzchar(x)) return(character())
  x <- identity_name(x)
  # Plain separators can be part of a legal name (e.g. Alpha, Inc.). An
  # unstructured field is one literal entry; concatenation is not token evidence.
  if (!startsWith(x, "[") || !endsWith(x, "]")) return(x)
  chars <- strsplit(substr(x, 2L, nchar(x) - 1L), "", fixed = TRUE)[[1L]]
  n <- length(chars); pos <- 1L; parts <- character()
  skip_space <- function(pos) {
    while (pos <= n && grepl("^[\\s\\p{Z}]$", chars[[pos]], perl = TRUE)) pos <- pos + 1L
    pos
  }
  pos <- skip_space(pos)
  if (pos > n) return(character())
  repeat {
    if (pos > n || !chars[[pos]] %in% c("'", "\"")) return(x)
    quote <- chars[[pos]]; pos <- pos + 1L; value <- character(); closed <- FALSE
    while (pos <= n) {
      ch <- chars[[pos]]
      if (ch == quote) { closed <- TRUE; pos <- pos + 1L; break }
      if (ch == "\\") {
        pos <- pos + 1L
        if (pos > n || !chars[[pos]] %in% c(quote, "\\")) return(x)
        ch <- chars[[pos]]
      }
      value <- c(value, ch); pos <- pos + 1L
    }
    if (!closed) return(x)
    parts <- c(parts, identity_name(paste0(value, collapse = "")))
    pos <- skip_space(pos)
    if (pos > n) break
    if (!chars[[pos]] %in% c(",", ";")) return(x)
    pos <- skip_space(pos + 1L)
    if (pos > n) return(x)
  }
  unique(parts[nzchar(parts)])
}

#' Collapse explicit status synonyms only; other observed labels remain distinct.
#' @param x Original status text.
#' @return Semantic comparison key, not a newly observed historical status.
registry_status_key <- function(x) {
  status <- classify_expanded_status(x)
  active <- c("存续", "开业", "在业", "在营", "在营企业", "存续(在营、开业、在册)",
    "在营(开业)", "在营(开业)企业", "在营、开业、在册", "存续(在营,开业,在册)")
  result <- paste0("literal:", status$status_key)
  result[status$status_core %in% active] <- "active"
  result[status$expanded_cancelled] <- "cancelled"
  result[status$relocation_cancellation] <- "relocation_cancelled"
  result[status$status_core %in% c("吊销", "已吊销", "被吊销", "吊销企业",
    "吊销,未注销", "吊销(未注销)")] <- "revoked_not_cancelled"
  result[status$status_decision == "missing_status"] <- NA_character_
  result[status$status_core %in% c("暂无", "未公开")] <- NA_character_
  result
}

#' Connected components of supported identity edges.
#' @param n Number of registry nodes.
#' @param left/right One-based integer node indices.
#' @return Stable numeric component label for each node.
registry_components <- function(n, left, right) {
  parent <- seq_len(n)
  root <- function(x) {
    while (parent[[x]] != x) x <- parent[[x]]
    x
  }
  for (k in seq_along(left)) {
    a <- root(left[[k]]); b <- root(right[[k]])
    if (a != b) parent[[max(a, b)]] <- min(a, b)
  }
  vapply(seq_len(n), root, integer(1L))
}

#' Return true where both values are observed and different.
#' @param a/b Atomic fields with identical type.
#' @return Pairwise disagreement, false if either value is absent.
registry_conflict <- function(a, b) {
  registry_observed(a) & registry_observed(b) & !is.na(a != b) & a != b
}

#' Count observed distinct values within groups without interpreted group loops.
#' @param data Data table, group name and field name.
#' @return Group/count table, including only groups with an observed value.
observed_group_counts <- function(data, group, field) {
  x <- unique(data[registry_observed(data[[field]]), c(group, field), with = FALSE])
  x[, .(values = .N), by = group]
}
