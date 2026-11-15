# Title: Export and fully read back continuity evidence and review files
# Author: Jiaqi Liao / Codex, 2026-11-09
# Purpose: Provide manageable Stata ledgers with original source identities.
# Inputs: Sealed continuity screen and prepared supplemental graph.
# Outputs: Stata ledgers, independent-verifier manifest, native expected counts.
suppressPackageStartupMessages({library(data.table); library(haven); library(jsonlite)})
set.seed(20261109)
setDTthreads(4L)
invisible(Sys.setlocale('LC_CTYPE', '.UTF-8'))
out <- 'output/asif_name_date_continuity_checked_20261109'
stopifnot(!file.exists(file.path(out, 'tables_verified.rds')))
ss <- readRDS(file.path(out, 'screen_verified.rds'))
ps <- readRDS(file.path(out, 'prepared_verified.rds'))
stopifnot(ss$passed, ps$passed,
  identical(ss$code_md5, tools::md5sum(names(ss$code_md5))),
  identical(ps$code_md5, tools::md5sum(names(ps$code_md5))),
  identical(ss$artifact_md5, tools::md5sum(names(ss$artifact_md5))),
  identical(ps$artifact_md5, tools::md5sum(names(ps$artifact_md5))))
checked <- function(z, name) {
  z <- copy(z)
  for (v in names(z)) {
    if (is.logical(z[[v]])) set(z, j=v, value=as.integer(z[[v]]))
    # Stata string storage represents missing text as empty and trims trailing
    # ASCII padding. This affects review text only; panel business bytes are copied.
    if (is.character(z[[v]])) {
      a <- enc2utf8(z[[v]])
      a[is.na(a)] <- ''
      set(z, j=v, value=sub(' +$', '', a))
    }
  }
  stopifnot(all(nchar(names(z), type='bytes') <= 32L), ncol(z) < 2048L)
  path <- file.path(out, paste0(name, '.dta'))
  if (!file.exists(path)) write_dta(z, path, version=14L, strl_threshold=2045L)
  b <- as.data.table(read_dta(path))
  stopifnot(nrow(z) == nrow(b), identical(names(z), names(b)))
  for (v in names(z)) {
    if (is.character(z[[v]])) {
      if (!identical(z[[v]], as.character(b[[v]])))
        stop('Review text readback differs: ', name, ': ', v)
    }
    else stopifnot(identical(as.numeric(z[[v]]), as.numeric(b[[v]])))
  }
  message('Whole-cell readback passed: ', name, ' (', nrow(z), ').')
  data.table(file=path, rows=nrow(z), columns=ncol(z), md5=unname(tools::md5sum(path)))
}
pairs <- readRDS(file.path(out, 'candidate_pairs.rds'))
mapping <- readRDS(file.path(out, 'identity_crosswalk.rds'))
p <- readRDS(file.path(out, 'panel_index.rds'))
raw <- readRDS(file.path(out, 'source_identity.rds'))
raw[, name_key := NULL]
source <- merge(p[, .(record_id, kl_firm_id, pre_name_date_kl_firm_id,
  duplicate_only_keep, nd_merge_applied, nd_code_change, nd_date_noise)], raw,
  by='record_id', sort=FALSE)
in_scope <- unique(c(pairs$firm_a, pairs$firm_b))
held <- pairs[decision != 'accepted_continuity']
held_ids <- unique(c(held$firm_a, held$firm_b))
review <- source[pre_name_date_kl_firm_id %in% held_ids]
review[, `:=`(manual_matched_firm_id='', review_notes='')]
tables <- list(candidate_pairs=pairs,
  representative_witnesses=readRDS(file.path(out, 'witnesses.rds')),
  witness_membership=readRDS(file.path(out, 'witness_membership.rds')),
  code_waiver_witnesses=readRDS(file.path(out, 'code_waiver_witnesses.rds')),
  accepted_continuations=pairs[decision == 'accepted_continuity'],
  unresolved_continuity_pairs=held, unresolved_continuity_records=review,
  identity_crosswalk=mapping,
  accepted_bridges=readRDS(file.path(out, 'accepted_bridges.rds')),
  network_decisions=readRDS(file.path(out, 'network_decisions.rds')),
  continuity_source_records=source[pre_name_date_kl_firm_id %in% in_scope],
  example_histories=source[pre_name_date_kl_firm_id %in% c(133L, 511L, 2302163L, 2359642L)])
manifest <- rbindlist(lapply(names(tables), function(n) checked(tables[[n]], n)))
upstream <- file.path(out, c('screen_verified.rds', 'prepared_verified.rds'))
bound_code <- unique(c(names(ss$code_md5), names(ps$code_md5),
  'scripts/R/screen_name_date_continuity_checked.R',
  'scripts/R/export_name_date_continuity_checked.R'))
write_json(list(passed=TRUE, exports=manifest, inputs=as.list(ss$input_md5),
  parent_receipts=as.list(tools::md5sum(upstream)),
  code_md5=as.list(tools::md5sum(bound_code))),
  file.path(out, 'tables_verified.json'), dataframe='rows', pretty=TRUE, auto_unbox=TRUE)
saveRDS(list(passed=TRUE, exports=manifest,
  input_receipt_md5=tools::md5sum(file.path(out, c('screen_verified.rds', 'prepared_verified.rds'))),
  code_md5=tools::md5sum('scripts/R/export_name_date_continuity_checked.R')),
  file.path(out, 'tables_verified.rds'))
sp <- read_json(file.path(out, 'export_spec.json'), simplifyVector=TRUE)
writeLines(c(paste('local expected_full_histories', sp$full_histories),
  paste('local expected_analysis_histories', sp$analysis_histories)),
  file.path(out, 'stata_expected.do'))
