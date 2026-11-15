# Title: Stata evidence and verifier inputs for scoped full-name continuations
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Export complete proposal/scope/source membership with cell readbacks.
# Inputs: Sealed full-name screen and stage-9 preparation.
# Outputs: Small Stata review/verification tables and authenticated manifest.
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite)})
set.seed(20261110)
setDTthreads(4L)
out<-'output/asif_fullname_code_only_20261110'
stopifnot(!file.exists(file.path(out,'tables_verified.rds')))
s<-readRDS(file.path(out,'screen_verified.rds'));p<-readRDS(file.path(out,'prepared_verified.rds'))
for(seal in list(s,p))stopifnot(seal$passed,
 identical(seal$code_md5,tools::md5sum(names(seal$code_md5))),
 identical(seal$artifact_md5,tools::md5sum(names(seal$artifact_md5))))
tables<-c('history','target_population','full_name_support','representative_witnesses',
 'candidate_pairs','guard_network_members','guard_network_decisions','identity_crosswalk',
 'target_results','accepted_bridges')
manifest<-list()
# Export compact raw-name dictionary/index so the independent Python replay can
# rebuild the entire target-related name universe without scanning financial bytes.
raw_path<-'output/asif_kou_liu_20261103/raw_identity.rds'
stopifnot(length(s$input_md5[raw_path])==1L,!is.na(s$input_md5[raw_path]),
 unname(tools::md5sum(raw_path))==unname(s$input_md5[raw_path]))
raw<-readRDS(raw_path)
old_path<-'output/asif_name_date_continuity_checked_20261109/export_metadata.dta'
old<-as.data.table(read_dta(old_path,col_select=c('record_id','year','kl_firm_id','duplicate_only_keep')))
stopifnot(identical(as.integer(raw$record_id),as.integer(old$record_id)))
dictionary<-unique(raw[,.(name_raw)])
dictionary[,name_index:=seq_len(.N)]
fwrite(dictionary[,.(name_index,name_raw)],file.path(out,'raw_names.csv'),
 quote=TRUE,na='',eol='\n')
name_index<-data.table(record_id=raw$record_id,firm_id=old$kl_firm_id,year=old$year,
 keep=old$duplicate_only_keep,name_index=match(raw$name_raw,dictionary$name_raw))
write_dta(name_index,file.path(out,'record_name_index.dta'),version=14L)
nb<-read_dta(file.path(out,'record_name_index.dta'))
stopifnot(all(vapply(names(name_index),function(v)
 identical(as.numeric(name_index[[v]]),as.numeric(nb[[v]])),logical(1))))
manifest[['record_name_index']]<-data.table(file=file.path(out,'record_name_index.dta'),
 rows=nrow(name_index),columns=ncol(name_index),md5=unname(tools::md5sum(file.path(out,'record_name_index.dta'))))
rm(raw,old,nb,name_index,dictionary);invisible(gc())
for(name in tables) {
 path<-file.path(out,paste0(name,'.rds'))
 known<-if(name=='accepted_bridges')p$artifact_md5 else s$artifact_md5
 stopifnot(length(known[path])==1L,!is.na(known[path]),
  unname(tools::md5sum(path))==unname(known[path]))
 x<-copy(readRDS(path))
 for(v in names(x)) {
  if(is.logical(x[[v]]))set(x,j=v,value=as.integer(x[[v]]))
  if(is.character(x[[v]])) {
   z<-enc2utf8(x[[v]]);z[is.na(z)]<-'';set(x,j=v,value=sub(' +$','',z))
  }
 }
 stopifnot(all(nchar(names(x),type='bytes')<=32L),ncol(x)<2048L)
 dest<-file.path(out,paste0(name,'.dta'));write_dta(x,dest,version=14L,strl_threshold=2045L)
 back<-as.data.table(read_dta(dest))
 stopifnot(nrow(x)==nrow(back),identical(names(x),names(back)))
 for(v in names(x)) {
  if(is.character(x[[v]]))stopifnot(identical(as.character(x[[v]]),as.character(back[[v]])))
  else stopifnot(identical(as.numeric(x[[v]]),as.numeric(back[[v]])))
 }
 manifest[[name]]<-data.table(file=dest,rows=nrow(x),columns=ncol(x),md5=unname(tools::md5sum(dest)))
 message('Full-name evidence readback PASS: ',name,' (',nrow(x),').')
}
inputs<-c(file.path(out,c('screen_verified.rds','prepared_verified.rds','raw_names.csv')),
 'output/asif_name_date_continuity_checked_20261109/export_metadata.dta',
 'output/asif_card_ambiguity_20261110/firm_blocker_classification.dta')
saveRDS(list(passed=TRUE,code_md5=tools::md5sum('scripts/R/export_fullname_evidence.R'),
 input_md5=tools::md5sum(inputs),exports=rbindlist(manifest)),file.path(out,'tables_verified.rds'))
write_json(list(passed=TRUE,exports=rbindlist(manifest),input_md5=as.list(tools::md5sum(inputs)),
 code_md5=as.list(c(s$code_md5,p$code_md5,
 tools::md5sum('scripts/R/export_fullname_evidence.R')))),file.path(out,'tables_verified.json'),
 pretty=TRUE,dataframe='rows',auto_unbox=TRUE)
