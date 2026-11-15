# Functions for the repaired-registry / global-priority KL linkage release.

#' Normalize presentation and admit plausible codes, excluding placeholder keys.
#' @param x Original organization-code strings, preserved separately.
#' @return Exact key or empty string; nine-character keys are not checksum certified.
validated_registry_org <- function(x) {
  x <- toupper(gsub('^[\\s\\p{Z}]+|[\\s\\p{Z}]+$', '', x, perl=TRUE))
  x <- clean_registry_org(x)
  nine <- !is.na(x) & grepl('^[0-9A-Z]{8}[0-9X]$', x) &
    !grepl('^(.)\\1{8}$', x) & !grepl('^0{8}[0-9X]$',x) &
    !x%in%c('123456789','12345678X')
  credit <- valid_uscc_code(x)
  x[!(nine | credit)] <- ''
  x
}

#' Apply the agreed name cleaning while excluding exact missing-value labels.
#' @param x Raw current or former firm names.
#' @return Cleaned literal key, empty for names that only encode missingness.
validated_registry_name <- function(x) {
  z <- clean_registry_name(identity_name(x))
  missing <- c('','暂无','未公开','暂未公开','未知','无','不详','未提供',
    'NA','N/A','NULL','NONE','.','-','--','***')
  bad <- is.na(z)|toupper(identity_name(z))%in%missing
  z[bad] <- '';z
}

#' Normalize outer whitespace only for other identifier comparisons.
#' @param x Raw identifier strings.
#' @return Normalized strings with missing values represented by empty strings.
normalized_registry_id <- function(x) {
  z <- toupper(gsub('^[\\s\\p{Z}]+|[\\s\\p{Z}]+$', '', x, perl=TRUE))
  z[is.na(z)] <- ''
  z
}

#' Count a full exact join before allocating it; never truncate candidates.
#' @param a,b Data tables, keys join columns, max_rows memory guard.
#' @return All join rows or a diagnostic failure before allocation.
complete_registry_join <- function(a,b,keys,max_rows=1e7) {
  sizes <- merge(a[,.(na=.N),by=keys],b[,.(nb=.N),by=keys],by=keys)
  expected <- sum(as.double(sizes$na)*sizes$nb)
  stopifnot(is.finite(expected),expected<=max_rows)
  z <- merge(a,b,by=keys,allow.cartesian=TRUE)
  stopifnot(nrow(z)==expected)
  z
}

#' Count firm and retained-observation coverage for a clearly labelled scope.
#' @param links One row per history with status/retained_rows/incumbent columns.
#' @param release Label for the comparison table.
#' @return Full-panel and incumbent counts.
count_registry_coverage <- function(links,release) {
  rbindlist(lapply(c('full_panel','incumbents'),function(scope) {
    z <- if(scope=='incumbents') links[incumbent==TRUE] else links
    z[,.(firms=.N,observations=sum(retained_rows)),by=status][,
      `:=`(scope=scope,release=release)]
  }))
}
