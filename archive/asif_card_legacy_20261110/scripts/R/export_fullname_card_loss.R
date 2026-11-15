# Export independently verified lost-match evidence without changing prior producers.
suppressPackageStartupMessages({library(data.table);library(haven)})
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
out<-'output/asif_card_fullname_20261110'
s<-readRDS(file.path(out,'independent_verified.rds'));stopifnot(s$passed)
manifest<-list()
for(name in c('lost_match_review','lost_match_summary')) {
 src<-file.path(out,paste0(name,'.rds'))
 stopifnot(unname(tools::md5sum(src))==unname(s$artifact_md5[src]))
 z<-copy(readRDS(src));setnames(z,'firm_id','kl_firm_id',skip_absent=TRUE)
 setnames(z,'current_history_old_code_candidate','cur_history_old_code_candidate',skip_absent=TRUE)
 stopifnot(all(nchar(names(z),type='bytes')<=32L))
 for(v in names(z)) {
  if(is.logical(z[[v]]))set(z,j=v,value=as.integer(z[[v]]))
  if(is.character(z[[v]])){a<-as.character(z[[v]]);a[is.na(a)]<-'';
   set(z,j=v,value=enc2utf8(sub(' +$','',a)))}
 }
 dest<-file.path(out,paste0(name,'.dta'));write_dta(z,dest,version=14L)
 b<-as.data.table(read_dta(dest));stopifnot(identical(names(z),names(b)),nrow(z)==nrow(b))
 for(v in names(z)) {
  if(is.character(z[[v]]))stopifnot(identical(as.character(z[[v]]),as.character(b[[v]])))
  else stopifnot(identical(as.numeric(z[[v]]),as.numeric(b[[v]])))
 }
 manifest[[name]]<-data.table(file=dest,rows=nrow(z),columns=ncol(z),md5=unname(tools::md5sum(dest)))
 message('Verified lost-match export ',name,': ',nrow(z),' rows.')
}
saveRDS(list(passed=TRUE,input_receipt_md5=tools::md5sum(file.path(out,'independent_verified.rds')),
 code_md5=tools::md5sum('scripts/R/export_fullname_card_loss.R'),exports=rbindlist(manifest)),
 file.path(out,'extra_tables_exported_verified.rds'))
