# Title: Apply corroborated continuations to a separate guarded KL panel
# Author: Jiaqi Liao / Codex, 2026-11-09
# Purpose: Preserve the existing forest and add witnessed stage-8 bridges only.
# Inputs: Sealed continuity screen and adopted guarded graph.
# Outputs: Separate metadata, forest, export specification and decision ledgers.
suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(Rcpp)
  library(jsonlite)
})
set.seed(20261109)
setDTthreads(4L)
source('scripts/R/name_date_continuity_checked_helpers.R', encoding='UTF-8')
out <- 'output/asif_name_date_continuity_checked_20261109'
base <- 'output/asif_KL_guarded_20261109'
stopifnot(!file.exists(file.path(out, 'prepared_verified.rds')))
codes <- c('scripts/R/apply_name_date_continuity_checked.R', 'scripts/asif_kl_graph.cpp',
  'scripts/R/name_date_continuity_checked_helpers.R')
code_md5 <- tools::md5sum(codes)
screen <- readRDS(file.path(out, 'screen_verified.rds'))
old <- readRDS(file.path(base, 'matching_verified.rds'))
name_date_validate_screen(screen)
stopifnot(screen$passed, old$passed,
  identical(screen$artifact_md5, tools::md5sum(names(screen$artifact_md5))),
  identical(old$artifact_md5, tools::md5sum(names(old$artifact_md5))))
p <- readRDS(file.path(base, 'panel_index.rds'))
edges <- readRDS(file.path(base, 'accepted_edges.rds'))[, .(a, b, stage)]
mapping <- readRDS(file.path(out, 'identity_crosswalk.rds'))
pairs <- readRDS(file.path(out, 'candidate_pairs.rds'))
x <- readRDS(file.path(out, 'source_features.rds'))
s <- readRDS(file.path(out, 'summary.rds'))
stopifnot(identical(as.integer(p$record_id), seq_len(nrow(p))),
  identical(as.integer(p$kl_firm_id), x$firm_id))

# Select a spanning forest of the approved history networks. Source-row witnesses
# are preserved; original IDs are grouping/provenance, never identity evidence.
pp <- pairs[decision == 'accepted_continuity']
nodes <- sort(unique(c(pp$firm_a, pp$firm_b)))
parent <- seq_along(nodes)
root <- function(i) {
  while (parent[i] != i) i <- parent[i]
  i
}
chosen <- logical(nrow(pp))
for (i in seq_len(nrow(pp))) {
  a <- root(match(pp$firm_a[i], nodes))
  b <- root(match(pp$firm_b[i], nodes))
  if (a != b) {
    parent[max(a, b)] <- min(a, b)
    chosen[i] <- TRUE
  }
}
bridges <- pp[chosen]
stopifnot(nrow(bridges) == s$previous_full_histories - s$proposed_full_histories)
all_edges <- rbind(edges, bridges[, .(a=record_a, b=record_b, stage=8L)])
p[, pre_name_date_kl_firm_id := kl_firm_id]
p[mapping, on=c(pre_name_date_kl_firm_id='pre_name_date_kl_firm_id'),
  `:=`(kl_firm_id=i.kl_firm_id, nd_merge_applied=i.nd_merge_applied)]
p[, component_root := kl_firm_id]
stopifnot(!anyNA(p$kl_firm_id), !anyDuplicated(p[, .(kl_firm_id, year)]))
sourceCpp('scripts/asif_kl_graph.cpp', cacheDir=file.path(out, 'orient_cache'))
o <- kl_orient(p$year, rep(TRUE, nrow(p)), p$kl_firm_id,
  all_edges$a, all_edges$b, all_edges$stage)
p[, `:=`(link_record_id=o$link_record_id, link_stage=o$link_stage,
  link_year_gap=o$link_year_gap)]
p[, `:=`(history_n=.N, first_year=min(year), last_year=max(year)), by=kl_firm_id]
p[, `:=`(source_history_n=history_n, source_first_year=first_year,
  source_last_year=last_year)]
ah <- p[duplicate_only_keep == 1L,
  .(analysis_history_n=.N, analysis_first_year=min(year), analysis_last_year=max(year)),
  by=kl_firm_id]
p[, `:=`(analysis_history_n=0L, analysis_first_year=NA_integer_,
  analysis_last_year=NA_integer_)]
p[ah, on='kl_firm_id', `:=`(analysis_history_n=i.analysis_history_n,
  analysis_first_year=i.analysis_first_year, analysis_last_year=i.analysis_last_year)]
p[, link_witness_dropped := as.integer(link_record_id > 0L &
  !link_record_id %in% p[duplicate_only_keep == 1L, record_id])]
dates <- unique(data.table(kl_firm_id=p$kl_firm_id, founding=x$founding)[founding > 0L])
dates <- dates[, .(profile=if (.N == 1L) founding[1L] else -1L), by=kl_firm_id]
p[, guarded_founding_profile := 0L]
p[dates, on='kl_firm_id', guarded_founding_profile := i.profile]
classes <- unique(p[guarded_code_class > 0L, .(kl_firm_id, guarded_code_class)])
multi <- classes[, .N, by=kl_firm_id][N > 1L, kl_firm_id]
p[, `:=`(nd_code_change=as.integer(kl_firm_id %in% multi),
  nd_date_noise=as.integer(guarded_founding_profile < 0L), nd_build=1L)]
stopifnot(nrow(p) == s$source_rows, sum(p$duplicate_only_keep) == s$analysis_rows,
  uniqueN(p$kl_firm_id) == s$proposed_full_histories,
  nrow(ah) == s$proposed_analysis_histories,
  nrow(all_edges) == nrow(p) - uniqueN(p$kl_firm_id))
updated <- c('kl_firm_id', 'link_record_id', 'link_stage', 'link_year_gap',
  'history_n', 'first_year', 'last_year', 'source_history_n', 'source_first_year',
  'source_last_year', 'link_witness_dropped', 'guarded_founding_profile',
  'guarded_code_class')
appended <- c('pre_name_date_kl_firm_id', 'nd_merge_applied', 'nd_code_change',
  'nd_date_noise', 'nd_build')
fields <- unique(c('record_id', 'year', updated, appended, 'duplicate_only_keep',
  'analysis_history_n', 'analysis_first_year', 'analysis_last_year'))
m <- p[, ..fields]
for (v in fields) attr(m[[v]], 'label') <- switch(v,
  kl_firm_id='KL ID after corroborated name/date continuity; minimum source record ID',
  link_stage='0 root; 1 code; 2 full name; 3-5 guarded; 6 approved; 7 raw proof; 8 name/date',
  guarded_code_class='Prior guarded code class; stage-8 continuations may span these classes',
  guarded_founding_profile='Current full-source founding YYYYMM; 0 unknown; -1 mixed',
  pre_name_date_kl_firm_id='Reference ID in preserved guarded 20261109 release',
  nd_merge_applied='History participates in a verified name/date continuation group',
  nd_code_change='Current history spans multiple prior known code classes',
  nd_date_noise='Current complete history contains multiple reported founding months',
  nd_build='Corroborated name/date continuity supplement 20261109', v)
write_dta(m, file.path(out, 'export_metadata.dta'), version=14L)
back <- read_dta(file.path(out, 'export_metadata.dta'))
stopifnot(all(vapply(names(m), function(v)
  identical(as.numeric(m[[v]]), as.numeric(back[[v]])), logical(1))))
rm(back, m)
objects <- list(panel_index=p, accepted_edges=all_edges, accepted_bridges=bridges,
  analysis_history_summary=ah)
for (name in names(objects)) saveRDS(objects[[name]],
  file.path(out, paste0(name, '.rds')), compress=FALSE)
published <- read_json(file.path(base, 'published.json'), simplifyVector=TRUE)
spec <- list(source='Data/ASIF1998_2013_KL_panel_guarded_20261109.dta',
  source_sha256=published$outputs$sha256[1L], source_columns=240L,
  metadata=file.path(out, 'export_metadata.dta'),
  metadata_md5=unname(tools::md5sum(file.path(out, 'export_metadata.dta'))),
  full='Data/ASIF1998_2013_KL_panel_name_date_checked_20261109.dta',
  analysis='Data/ASIF1998_2013_KL_analysis_name_date_checked_20261109.dta',
  updated_fields=updated, appended_fields=appended,
  full_rows=nrow(p), analysis_rows=sum(p$duplicate_only_keep),
  full_histories=uniqueN(p$kl_firm_id), analysis_histories=nrow(ah))
write_json(spec, file.path(out, 'export_spec.json'), pretty=TRUE, auto_unbox=TRUE)
stopifnot(identical(code_md5, tools::md5sum(codes)),
  identical(screen$navigation_md5, tools::md5sum(names(screen$navigation_md5))))
saveRDS(list(passed=TRUE, code_md5=code_md5,
  upstream_md5=tools::md5sum(file.path(out, 'screen_verified.rds')),
  artifact_md5=tools::md5sum(c(file.path(out, paste0(names(objects), '.rds')),
    file.path(out, c('export_metadata.dta', 'export_spec.json'))))),
  file.path(out, 'prepared_verified.rds'))
message('Supplemental stage-8 metadata ready; no production pointer changed.')
