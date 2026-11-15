# Export review ledgers and verifier inputs, comparing every saved Stata cell.
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite)})
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'));setDTthreads(4L)
args<-commandArgs(TRUE);kind<-if(length(args))args[1L] else 'panel'
out<-if(kind=='panel')'output/asif_KL_guarded_20261109' else 'output/asif_card_guarded_20261109'
s<-readRDS(file.path(out,'matching_verified.rds'));stopifnot(s$passed)
known<-s$artifact_md5
checked<-function(z,name) {
 z<-copy(z)
 if('firm_id'%in%names(z))setnames(z,'firm_id','kl_firm_id')
 stopifnot(ncol(z)<2048L,all(nchar(names(z),type='bytes')<=32L))
 for(v in names(z)) {
  if(is.logical(z[[v]]))set(z,j=v,value=as.integer(z[[v]]))
  if(is.character(z[[v]])) {a<-enc2utf8(z[[v]]);a[is.na(a)]<-'';
   a<-sub(' +$','',a);set(z,j=v,value=a)}
 }
 dest<-file.path(out,paste0(name,'.dta'))
 if(!file.exists(dest))write_dta(z,dest,version=14L,strl_threshold=2045L)
 b<-as.data.table(read_dta(dest));stopifnot(nrow(b)==nrow(z),identical(names(z),names(b)))
 for(v in names(z)) {
  if(is.character(z[[v]])) {
   if(!identical(as.character(z[[v]]),as.character(b[[v]])))
    stop('String cell readback differs in ',name,': ',v)
  }
  else stopifnot(identical(as.numeric(z[[v]]),as.numeric(b[[v]])))
 }
 message('Verified ',name,': ',nrow(z),' rows.')
 data.table(file=dest,rows=nrow(z),columns=ncol(z),md5=unname(tools::md5sum(dest)))
}
tables<-if(kind=='panel')c('accepted_edges','held_edges','continuity_certificates',
 'approved_pair_decisions','record_id_crosswalk','old_new_history_crosswalk',
 'old_history_summary','new_history_summary','stage_counts','certificate_network_components') else
 c('firm_registry_links','firm_year_link_status','matched_firms','ambiguous_firms','unmatched_firms',
 'incumbent_registry_links','ambiguous_incumbents','unmatched_incumbents','ambiguous_candidates',
 'protected_code_claims','original_code_claims','stage_decisions','holder_checks','sibling_checks',
 'registry_shared_members','registry_group_pair_checks','registry_source_presence','coverage',
 'observation_status_changes','record_status_crosswalk','reason_counts','history_diagnostics')
exports<-list()
for(n in tables) {
 source_name<-if(kind=='panel'&&n=='continuity_certificates')'assessed_continuity_certificates' else n
 p<-file.path(out,paste0(source_name,'.rds'))
 stopifnot(unname(tools::md5sum(p))==unname(known[p]))
 exports[[n]]<-checked(readRDS(p),n)
}
if(kind=='panel') {
 prep<-readRDS(file.path(out,'prepared_verified.rds'))
 p<-file.path(out,'guarded_keys.rds');stopifnot(unname(tools::md5sum(p))==unname(prep$artifact_md5[p]))
 k<-readRDS(p)
 cols<-c('record_id','year','code_id','full_founding','strict_name_id','short_name_id',
  'phone_id','address_id','county_id',paste0('g',1:5))
 exports[['graph_verifier_keys']]<-checked(k[,..cols],'graph_verifier_keys')
 held<-readRDS(file.path(out,'held_edges.rds'))
 idx<-readRDS(file.path(out,'panel_index.rds'))
 ids<-unique(c(held$a,held$b))
 rv<-merge(idx[record_id%in%ids,.(record_id,kl_firm_id,pre_guarded_kl_firm_id,duplicate_only_keep)],
  k[record_id%in%ids,.(record_id,year,name_raw,org_raw,legalrep_raw,admin_raw,
   phone_raw,address_raw,estab_year_raw,estab_month_raw)],by='record_id')
 rv[,`:=`(manual_firm_id='',review_notes='')]
 exports[['ambiguous_record_review']]<-checked(rv,'ambiguous_record_review')
}
manifest<-rbindlist(exports)
saveRDS(list(passed=TRUE,input_receipt_md5=tools::md5sum(file.path(out,'matching_verified.rds')),
 code_md5=tools::md5sum('scripts/R/export_guarded_tables.R'),exports=manifest),
 file.path(out,'tables_exported_verified.rds'))
write_json(manifest,file.path(out,'tables_exported_verified.json'),pretty=TRUE,dataframe='rows')
