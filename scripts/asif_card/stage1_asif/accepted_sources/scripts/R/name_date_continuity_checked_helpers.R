# Pure helpers for an explicitly corroborated ASIF continuity extension.

#' Fold dot presentation in otherwise complete legal enterprise names.
#' @param x Raw enterprise names.
#' @return Full-name candidate key; legal/branch words and numerals are retained.
name_date_full_name <- function(x) {
  z <- guarded_full_name(x)
  z <- stringi::stri_replace_all_regex(z, '[.\u00b7\u2022\u2027\u2219\u22c5\u30fb]', '')
  guarded_full_name(z)
}

#' Count complete source years in a proposed history component.
#' @param masks Nonoverlapping within-history observed-year bitmasks.
#' @return Logical whole-component year conflict.
name_date_year_conflict <- function(masks) {
  counts <- integer(16L)
  for (mask in masks) counts <- counts + as.integer(as.logical(intToBits(mask)))[1:16]
  any(counts > 1L)
}

# Reject stale screening sources before creating downstream metadata.
name_date_validate_screen <- function(seal) {
  stopifnot(isTRUE(seal$passed),
    identical(seal$code_md5, tools::md5sum(names(seal$code_md5))))
  TRUE
}
