# Complete synthetic-code decisions and full-source presence checks independently.
suppressPackageStartupMessages({library(data.table)})
setDTthreads(4L)
out<-'output/asif_card_fullname_20261110';base<-'output/asif_fullname_code_only_20261110'
s<-readRDS(file.path(out,'matching_verified.rds'));g<-readRDS(file.path(base,'prepared_verified.rds'))
stopifnot(s$passed,g$passed)
used<-character()
load<-function(root,name,seal) {
 f<-file.path(root,paste0(name,'.rds'));stopifnot(unname(tools::md5sum(f))==unname(seal$artifact_md5[f]))
 used<<-c(used,f);readRDS(f)
}
strong<-load(out,'protected_code_claims',s);cp<-load(out,'candidate_stages',s)
d<-load(out,'stage_decisions',s);n<-strong[,.N,by=firm_id];multi<-n[N>1L]
stopifnot(fsetequal(strong,cp[candidate_stage=='organization_code',.(firm_id,entity_id)]))
expected<-multi[,.(firm_id,eligible_candidates=NA_integer_,raw_candidates=N,
 entity_id=NA_integer_,result='multiple_unresolved_code_entities',match_stage='organization_code',
 candidate_evaluated=FALSE)]
actual<-d[match_stage=='organization_code'&firm_id%in%multi$firm_id,names(expected),with=FALSE]
stopifnot(fsetequal(expected,actual),all(d$candidate_evaluated==
 !(d$match_stage=='organization_code'&d$firm_id%in%multi$firm_id)))
l<-load(out,'firm_registry_links',s);x<-load(base,'panel_index',g)
expected_presence<-merge(x[,.(firm_id=kl_firm_id,record_id,year)],
 l[usable_link==TRUE,.(firm_id,entity_id)],by='firm_id')
actual_presence<-load(out,'registry_source_presence',s)
cols<-c('firm_id','record_id','year','entity_id')
stopifnot(fsetequal(expected_presence[,..cols],actual_presence[,..cols]))
saveRDS(list(passed=TRUE,multiple_code_histories=nrow(multi),
 synthetic_decisions_complete=TRUE,full_source_presence_exact=TRUE,
 input_md5=tools::md5sum(used),code_md5=tools::md5sum('scripts/R/verify_fullname_card_scope.R')),
 file.path(out,'scope_verified.rds'))
message('Synthetic code decisions and exact full-source registry presence PASSED.')
