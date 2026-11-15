# Helpers for the exact full-name CARD rematch; no file writes.

#' Preserve a full legal name, removing exterior whitespace and sentinel labels.
#' @param x Raw current/historical enterprise names.
#' @return Exact full-name keys; substantive words and punctuation are retained.
full_registry_name <- function(x) {
  z <- gsub('^[\\s\\p{Z}]+|[\\s\\p{Z}]+$', '', as.character(x), perl=TRUE)
  missing <- c('', '.', '-', '--', '***', 'NA', 'N/A', 'NULL', 'NONE',
    '无', '暂无', '未公开', '暂未公开', '未知', '不详', '未提供')
  z[is.na(z) | toupper(z) %in% missing] <- ''
  z
}

#' Parse explicit former-name lists without folding punctuation or splitting prose.
#' @param x Raw 曾用名 field; parser is the audited strict quoted-list tokenizer.
#' @return Literal former full names with only exterior whitespace removed.
full_former_names <- function(x) {
  parser <- former_name_tokens
  local <- new.env(parent=environment(parser))
  local$identity_name <- full_registry_name
  environment(parser) <- local
  parser(x)
}

#' Canonicalize observed organization codes using the preceding release's rule.
#' @param x Observed organization-code strings, never generic missingness labels.
#' @return Format-screened key; USCC body substituted only if itself admissible.
exact_registry_org <- function(x) {
  z <- validated_registry_org(x)
  body <- substr(z,9L,17L)
  take <- valid_uscc_code(z) & validated_registry_org(body)!=''
  z[take] <- body[take]
  z
}

#' Refine only targeted strong reservations when paired full-name/code proof exists.
#' @param strong All preceding protected firm/entity code claims.
#' @param joint Unique exact same-record name/code firm/entity candidates.
#' @return Unchanged outside claims and joint-proof reservations for target IDs.
refine_full_name_claims <- function(strong, joint) {
  unique(rbindlist(list(strong[!firm_id %in% joint$firm_id],
    joint[,.(firm_id,entity_id)])))
}
