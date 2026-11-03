# Title: Independent acceptance checks and review exports for updated ASIF identity
# Author: Jiaqi Liao / Codex, 2026-11-03
# Inputs: record decisions, raw build receipt, current native review edits.
# Outputs: validation table, residual collision review, native check expectations.
suppressPackageStartupMessages({library(data.table); library(haven); library(jsonlite); library(digest)})
set.seed(20261103)
setDTthreads(4L)
root <- 'output/asif_identity_manual_20261103'
parent <- 'output/asif_sz3_rematch_20261102'
checks <- list()
#' Record an independent scalar assertion.
#' @param name Check description.
#' @param condition Scalar logical condition.
check <- function(name,condition) {
  if(length(condition)!=1L || is.na(condition) || !condition) stop(name)
  checks[[length(checks)+1L]] <<- data.table(check=name,passed=TRUE)
}
seal <- readRDS(file.path(root,'decisions_verified.rds'))
for(field in c('input_md5','code_md5','output_md5')) {
  h<-seal[[field]];check(paste('decision seal',field),identical(h,tools::md5sum(names(h))))
}
b <- read_json(file.path(root,'build_verified.json'),simplifyVector=TRUE)
check('all raw output bytes checked',b$passed && b$all_output_bytes_verified && b$columns==200L)
check('writer/spec/helper unchanged',
  b$code_sha256==digest(file='scripts/asif_identity_manual_build.py',algo='sha256') &&
  b$spec_sha256==digest(file=file.path(root,'build_spec.json'),algo='sha256') &&
  b$helper_sha256==digest(file='scripts/asif_main_dedup_partition.py',algo='sha256'))
d<-readRDS(file.path(root,'decisions.rds'))
z<-readRDS(file.path(root,'updated_SZ3_links.rds'))
k<-readRDS(file.path(parent,'matching_keys.rds'))
index<-readRDS(file.path(parent,'index.rds'))
e<-readRDS(file.path(root,'manual_edits.rds'))
old<-readRDS(file.path(parent,'SZ3_linkage_results.rds'))
check('complete original universe',identical(d$record_id,index$record_id) && !anyDuplicated(d$record_id))
check('row partition reconciles',nrow(d)==sum(unlist(b$counts)))
check('main firm-years unique',!anyDuplicated(d[action=='main',.(new_id,year)]))
check('all6349 identities accepted',setequal(
  z[decision_basis=='user_accepts_6349_unique' & identity_accepted,record_id],
  old[link_status=='unique_candidate_review',record_id]))
check('accepted target supplied by candidate',all(
  z[decision_basis=='user_accepts_6349_unique',matched_id] %in% d[action=='main',new_id]))
check('all exact manual IDs applied',all(d$new_id[match(
  e[matched_firm_id!='',record_id],d$record_id)]==e[matched_firm_id!='',matched_firm_id]))
check('all manual exclusions separate',all(d$action[match(
  e[review_notes=='drop it',record_id],d$record_id)]=='set_aside'))
check('two explicit code corrections only',d[new_org!='',.N]==2L &&
  all(d[new_org!='',new_org]=='183854737'))
check('named Mingyang merge',all(d[old_id %in% c('SZ10518404','SZ10776678'),new_id]=='SZ10518404'))
# Named Boge row memberships are checked against actual retained names/codes.
bg<-k[sid=='SZ10810947']
check('Boge motor unchanged ID',all(d$new_id[match(bg[grepl('电机电器',name),record_id],d$record_id)]=='SZ10810947'))
check('Boge heat exchanger separate ID',all(d$new_id[match(bg[grepl('热交换器',name),record_id],d$record_id)]=='SZ40000005'))
check('Boge source joins motor entity',z[record_id==2231605L,included_in_main & matched_id=='SZ10810947'])

# Independently inspect auto-merge witness rows and component year/code restrictions.
edges<-readRDS(file.path(root,'automatic_merge_edges.rds'))
components<-readRDS(file.path(root,'automatic_merge_components.rds'))
mm<-readRDS(file.path(root,'automatic_merge_map.rds'))
sm<-readRDS(file.path(root,'automatic_split_map.rds'))
se<-readRDS(file.path(root,'automatic_split_evidence.rds'))
ka<-k[match(edges$witness_a,record_id)];kb<-k[match(edges$witness_b,record_id)]
eq_name<-ka$name!='' & ka$name==kb$name
eq_org<-ka$org_usable & kb$org_usable & ka$org==kb$org
eq_phone<-ka$phone_usable & kb$phone_usable & ka$phone==kb$phone
check('all merge edges corroborated',all(ka$province==kb$province & ka$county_key==kb$county_key &
  ((edges$route=='org_name_county' & eq_org & eq_name) |
  (edges$route=='org_phone_county' & eq_org & eq_phone) |
  (edges$route=='name_phone_county' & eq_name & eq_phone))))
date_conflict<-!is.na(ka$estab_year) & !is.na(kb$estab_year) &
  ka$estab_year>=1800L & ka$estab_year<=ka$year &
  kb$estab_year>=1800L & kb$estab_year<=kb$year & ka$estab_year!=kb$estab_year
check('secondary merge evidence has no establishment conflict',
  !any(edges$route=='name_phone_county' & date_conflict))
review_pairs<-list(c('SZ10255275','SZ10310876'),c('SZ10257292','SZ10417456'),
  c('SZ10034666','SZ10481693'),c('SZ10512857','SZ10571211'),c('SZ10031266','SZ10235562'))
for(ids in review_pairs) check(paste('reviewed conflict held',paste(ids,collapse='/')),
  length(unique(d[old_id %in% ids & action=='main',new_id]))>=2L)
check('accepted merge components pass safeguards',all(components[accepted==TRUE,
  valid_codes<=1L & provinces==1L & !province_problem & !year_collision]))
if(nrow(mm)) {
  pre<-copy(d[!is_sz3 & action=='main'])
  pre[,component_id:=old_id]
  if(nrow(sm)) pre[sm,on='record_id',component_id:=i.new_id]
  pre[mm,on=.(component_id=old_component_id),component:=i.component]
  pre<-pre[!is.na(component)]
  at<-match(pre$record_id,k$record_id)
  pre[,`:=`(org=k$org[at],org_usable=k$org_usable[at])]
  independent<-pre[,.(valid=!anyDuplicated(year) &&
    uniqueN(org[org_usable])<=1L && uniqueN(new_id)==1L && .N>0L),by=component]
  check('all accepted components covered',setequal(independent$component,mm$component))
  for(j in seq_len(nrow(independent))) check(paste('independent merge component',
    independent$component[j]),independent$valid[j])
}
if(nrow(sm)) {
  for(id in unique(sm$old_id)) {
    h<-sm[old_id==id]
    ev<-se[old_id==id]
    check(paste('split complete history',id),setequal(h$record_id,k[sid==id,record_id]) &&
      uniqueN(h$new_id)==2L && nrow(ev)>0L)
  }
}

# Full ID/year read is independent of the byte-patching writer's implementation.
ordered<-d[order(is_sz3,partition_row)]
ordered[,output_row:=seq_len(.N),by=action]
saveRDS(ordered,file.path(root,'output_row_crosswalk.rds'),compress=FALSE)
actual<-as.data.table(read_dta(file.path(root,'ASIF1998_2013_main.dta'),
  col_select=c('企业匹配唯一标识码','year')))
expected<-ordered[action=='main']
check('every final main ID',identical(as.vector(actual[['企业匹配唯一标识码']]),expected$new_id))
check('every final main year',all(actual$year==expected$year))
check('main ID/year physical order',!anyDuplicated(actual))

# The 479 competing observations (count computed, never imposed) retain full raw
# fields with their already accepted identity and a blank survivor decision.
held<-z[new_status=='matched_competing_review']
raw<-as.data.table(read_dta(file.path(root,'SZ3_unresolved.dta')))
at<-match(held$sz3_id,raw[['企业匹配唯一标识码']])
check('all competing rows accessible',!anyNA(at) && !anyDuplicated(at))
review<-cbind(held[,.(record_id,sz3_id,matched_firm_id=matched_id,year,
  decision_basis,review_notes='',retain_this_record='')],raw[at,setdiff(names(raw),'year'),with=FALSE])
review[,competing_group:=.GRP,by=.(matched_firm_id,year)]
setorder(review,competing_group,record_id)
setcolorder(review,c('competing_group','matched_firm_id','year','sz3_id',
  '企业名称','组织机构代码','retain_this_record','review_notes',
  setdiff(names(review),c('competing_group','matched_firm_id','year','sz3_id',
  '企业名称','组织机构代码','retain_this_record','review_notes'))))
saveRDS(review,file.path(root,'competing_SZ3_review.rds'),compress=FALSE)
write_dta(review,file.path(root,'competing_SZ3_review.dta'),version=14)
# Publish diagnostic rows for proposed auto-merges that were deliberately not applied.
for(nm in c('automatic_split_map','automatic_split_evidence','automatic_merge_map',
  'automatic_merge_components','automatic_merge_edges','automatic_merge_edge_holds')) {
  a<-readRDS(file.path(root,paste0(nm,'.rds')))
  if(nrow(a)) write_dta(a,file.path(root,paste0(nm,'.dta')),version=14)
}
unresolved_links<-z[!included_in_main & new_status!='user_set_aside']
write_dta(unresolved_links,file.path(root,'SZ3_remaining_review_index.dta'),version=14)
for(name in c('identity_changes','SZ3_linkage_updated','SZ3_candidates_updated',
  'firm_presence','competing_SZ3_review','SZ3_remaining_review_index')) {
  a<-read_dta(file.path(root,paste0(name,'.dta')))
  check(paste('readable Stata export',name),nrow(a)>0L && ncol(a)<2048L)
}
before<-readRDS(file.path(root,'preservation_before.rds'))
check('prior files preserved',identical(before,file.info(rownames(before))[,c('size','mtime'),drop=FALSE]))
files<-list.files(root,pattern='\\.dta$',full.names=TRUE)
meta<-rbindlist(lapply(files,function(f) {
  a<-read_dta(f,n_max=0L)
  data.table(path=f,columns=ncol(a))
}))
# Header N is checked by native Stata, including all large files, without loading them in full.
expected_counts<-c(ASIF1998_2013_main=seal$summary$main_rows,
  ASIF_manual_set_aside=seal$summary$set_aside,SZ3_unresolved=seal$summary$unresolved)
native_lines<-c('version 16','set more off')
for(name in names(expected_counts)) native_lines<-c(native_lines,
  sprintf('quietly describe using "%s/%s.dta"',root,name),
  sprintf('assert r(N)==%d & r(k)==200',expected_counts[[name]]),
  sprintf('quietly use "%s/%s.dta" in 1/1, clear',root,name),
  sprintf('quietly use "%s/%s.dta" in %d/%d, clear',root,name,
    expected_counts[[name]],expected_counts[[name]]))
writeLines(native_lines,file.path(root,'native_full_expectations.do'),useBytes=TRUE)
saveRDS(rbindlist(checks),file.path(root,'validation_checks.rds'))
saveRDS(list(passed=TRUE,checks=length(checks),summary=seal$summary,
  competing_rows=nrow(review),competing_groups=uniqueN(review$competing_group),
  decision_md5=tools::md5sum(file.path(root,'decisions_verified.rds')),
  code_md5=tools::md5sum('scripts/R/asif_identity_manual_verify.R')),
  file.path(root,'verification_passed.rds'))
message('Independent verification passed: ',length(checks),' checks')
