# Title: Verify the accepted relationships and complete exported registry payloads
# Author: Jiaqi Liao / Codex, 2026-11-10
# Read-only with respect to accepted/raw inputs; does not perform any matching.
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite)})
set.seed(20261110);setDTthreads(4L)
args<-commandArgs(TRUE);stopifnot(length(args)==2L)
setwd(args[1]);phase<-args[2];stopifnot(phase%in%c('before','after'))
source('scripts/asif_card/common/paths.R',encoding='UTF-8')
cfg<-read_matching_config();root<-cfg$card
idx<-readRDS(file.path(cfg$stage1,'panel_index.rds'))
l<-readRDS(file.path(root,'firm_registry_links.rds'))
rows<-readRDS(file.path(root,'firm_year_link_status.rds'))
stopifnot(nrow(idx)==3977347L,identical(as.integer(idx$record_id),seq_len(nrow(idx))),
 !anyDuplicated(idx[,.(kl_firm_id,year)]),uniqueN(idx$kl_firm_id)==891402L,
 !anyDuplicated(l$firm_id),nrow(l)==876197L,nrow(rows)==3954113L,
 !anyDuplicated(rows$record_id),!anyDuplicated(rows[,.(firm_id,year)]))
keep<-idx$duplicate_only_keep==1L
stopifnot(identical(as.integer(rows$record_id),as.integer(idx$record_id[keep])),
 identical(as.integer(rows$firm_id),as.integer(idx$kl_firm_id[keep])),
 identical(as.integer(rows$year),as.integer(idx$year[keep])))
mi<-match(rows$firm_id,l$firm_id);stopifnot(!anyNA(mi))
fields<-c('usable_link','final_reason','match_stage','selected_newgcid',
 'reg_status_raw','reg_approval_date','registry_shared')
for(v in fields)stopifnot(identical(rows[[v]],l[[v]][mi]))
stopifnot(identical(rows$status,l$status[mi]),identical(rows$entity_id,l$entity_id[mi]),
 all(l$usable_link==(l$status=='matched')),
 all(is.na(l[usable_link==FALSE,entity_id])),
 all(is.na(l[usable_link==FALSE,selected_newgcid])),
 all(is.na(l[usable_link==FALSE,reg_status_raw])),
 all(is.na(l[usable_link==FALSE,reg_approval_date])))
actual<-l[,.(histories=.N,observations=sum(retained_rows)),by=status]
expected<-data.table(status=c('matched','ambiguous','unmatched'),
 histories=c(740971L,14796L,120430L),observations=c(3570360L,54070L,329683L))
stopifnot(fsetequal(actual,expected))
entities<-readRDS(resolve_matching_path(
 'output/asif_card_missing_establishment_20261108/registry_entities.rds',cfg))
take<-which(l$usable_link);em<-match(l$entity_id[take],entities$entity_id)
stopifnot(!anyNA(em),nrow(entities)==908929L)
payload_fields<-intersect(names(entities),names(l))
for(v in payload_fields)stopifnot(identical(l[[v]][take],entities[[v]][em]))
rm(entities);invisible(gc())
presence<-readRDS(file.path(root,'registry_source_presence.rds'))
fm<-match(idx$kl_firm_id,l$firm_id)
expected_records<-idx$record_id[!is.na(fm)&l$usable_link[fm]]
stopifnot(setequal(presence$record_id,expected_records),!anyDuplicated(presence$record_id),
 !anyDuplicated(presence[,.(entity_id,year)]),
 identical(as.integer(presence$firm_id),as.integer(idx$kl_firm_id[presence$record_id])),
 identical(as.integer(presence$year),as.integer(idx$year[presence$record_id])),
 identical(presence$entity_id,l$entity_id[match(presence$firm_id,l$firm_id)]))
rm(presence,idx);invisible(gc())
checked<-list()
# Complete cell readbacks, including all raw status/date/identifier strings.
for(name in c('firm_registry_links','firm_year_link_status')) {
 z<-copy(if(name=='firm_registry_links')l else rows)
 setnames(z,'firm_id','kl_firm_id',skip_absent=TRUE)
 for(v in names(z)) {
  if(is.logical(z[[v]]))set(z,j=v,value=as.integer(z[[v]]))
  if(is.character(z[[v]])) {
   a<-enc2utf8(z[[v]]);a[is.na(a)]<-'';set(z,j=v,value=sub(' +$','',a))
  }
 }
 b<-as.data.table(read_dta(file.path(root,paste0(name,'.dta'))))
 stopifnot(identical(names(z),names(b)),nrow(z)==nrow(b))
 for(v in names(z)) {
  if(is.character(z[[v]]))stopifnot(identical(as.character(z[[v]]),as.character(b[[v]])))
  else stopifnot(identical(as.numeric(z[[v]]),as.numeric(b[[v]])))
 }
 checked[[name]]<-list(rows=nrow(z),columns=ncol(z),every_cell_equal=TRUE)
 rm(z,b);invisible(gc())
 message('Complete accepted export readback passed: ',name)
}
out<-file.path(cfg$report,paste0('relationships_',phase))
receipt<-list(passed=TRUE,phase=phase,expected=actual,
 all_record_history_entity_relationships_equal=TRUE,
 all_selected_registry_payloads_source_intact=TRUE,
 ambiguous_and_unmatched_endpoints_blank=TRUE,full_source_registry_year_unique=TRUE,
 exports=checked,full_matching_executed=FALSE,
 code_md5=tools::md5sum('scripts/asif_card/verify/relationships.R'))
saveRDS(receipt,paste0(out,'.rds'));write_json(receipt,paste0(out,'.json'),
 pretty=TRUE,auto_unbox=TRUE,dataframe='rows')
message('Accepted ASIF/CARD relationship and payload verification PASSED.')
