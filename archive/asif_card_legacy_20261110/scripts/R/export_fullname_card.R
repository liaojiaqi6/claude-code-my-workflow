# Title: Stata delivery for fresh ASIF–CARD name/date-panel matching
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Export decisions/reviews and verify every saved value.
# Inputs: Sealed fresh CARD matching artifacts.
# Outputs: Separate Stata files and authenticated export manifest.
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite)})
set.seed(20261110)
setDTthreads(4L)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
out<-'output/asif_card_fullname_20261110'
stopifnot(!file.exists(file.path(out,'tables_exported_verified.rds')))
s<-readRDS(file.path(out,'matching_verified.rds'))
stopifnot(s$passed,identical(s$code_md5,tools::md5sum(names(s$code_md5))))
checked<-function(z,name) {
 z<-copy(z)
 setnames(z,'firm_id','kl_firm_id',skip_absent=TRUE)
 stopifnot(ncol(z)<2048L,all(nchar(names(z),type='bytes')<=32L))
 for(v in names(z)) {
  if(is.logical(z[[v]]))set(z,j=v,value=as.integer(z[[v]]))
  if(is.character(z[[v]])) {
   a<-enc2utf8(as.character(z[[v]]));a[is.na(a)]<-''
   set(z,j=v,value=sub(' +$','',a))
  }
 }
 path<-file.path(out,paste0(name,'.dta'))
 if(!file.exists(path))write_dta(z,path,version=14L,strl_threshold=2045L)
 b<-as.data.table(read_dta(path))
 stopifnot(nrow(z)==nrow(b),identical(names(z),names(b)))
 for(v in names(z)) {
  if(is.character(z[[v]]))stopifnot(identical(as.character(z[[v]]),as.character(b[[v]])))
  else stopifnot(identical(as.numeric(z[[v]]),as.numeric(b[[v]])))
 }
 message('Whole-cell readback: ',name,' (',nrow(z),').')
 data.table(file=path,rows=nrow(z),columns=ncol(z),md5=unname(tools::md5sum(path)))
}
tables<-c('firm_registry_links','firm_year_link_status','matched_firms','ambiguous_firms',
 'unmatched_firms','incumbent_registry_links','ambiguous_incumbents','unmatched_incumbents',
 'ambiguous_candidates','protected_code_claims','original_code_claims','stage_decisions',
 'holder_checks','sibling_checks','registry_shared_members','registry_group_pair_checks',
 'registry_source_presence','coverage','observation_status_changes','record_status_crosswalk',
 'reason_counts','history_diagnostics')
exports<-list()
for(name in tables) {
 path<-file.path(out,paste0(name,'.rds'))
 stopifnot(unname(tools::md5sum(path))==unname(s$artifact_md5[path]))
 exports[[name]]<-checked(readRDS(path),name)
}
links<-readRDS(file.path(out,'firm_registry_links.rds'))
ids<-as.data.table(read_dta('output/asif_fullname_code_only_20261110/identity_crosswalk.dta'))[
 pre_fullname_kl_firm_id%in%c(120L,133L,511L,1431L),unique(kl_firm_id)]
exports[['example_registry_links']]<-checked(links[firm_id%in%ids],
 'example_registry_links')
manifest<-rbindlist(exports)
saveRDS(list(passed=TRUE,input_receipt_md5=tools::md5sum(file.path(out,'matching_verified.rds')),
 code_md5=tools::md5sum('scripts/R/export_fullname_card.R'),exports=manifest),
 file.path(out,'tables_exported_verified.rds'))
write_json(manifest,file.path(out,'tables_exported_verified.json'),pretty=TRUE,dataframe='rows')
summary<-read_json(file.path(out,'summary.json'),simplifyVector=TRUE)
expected<-c(histories=summary$total_firms,matched=summary$matched_firms,
 ambiguous=summary$ambiguous_firms,unmatched=summary$unmatched_firms)
spec<-read_json('output/asif_fullname_code_only_20261110/export_spec.json',simplifyVector=TRUE)
expected<-c(expected,full_histories=spec$full_histories)
writeLines(sprintf('local expected_%s %d',names(expected),expected),file.path(out,'stata_expected.do'))
