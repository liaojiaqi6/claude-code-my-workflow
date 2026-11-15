# Title: Exact full-name continuations for the 27,593 diagnosed code-only cases
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Apply the user's name-only continuity permission despite code changes.
# Inputs: Current name/date index, source names, sealed ambiguity classification.
# Outputs: Scoped proposals, complete-year competition decisions and ID mapping.
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite);library(digest)})
set.seed(20261110)
setDTthreads(4L)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
source('scripts/R/guarded_identity_helpers.R',encoding='UTF-8')
source('scripts/R/registry_duplicate_helpers.R',encoding='UTF-8')
source('scripts/R/fullname_code_only_helpers.R',encoding='UTF-8')
out<-'output/asif_fullname_code_only_20261110'
base<-'output/asif_name_date_continuity_checked_20261109'
audit<-'output/asif_card_ambiguity_20261110'
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(!file.exists(file.path(out,'screen_verified.rds')))
codepaths<-c('scripts/R/screen_fullname_code_only.R','scripts/R/guarded_identity_helpers.R',
 'scripts/R/registry_duplicate_helpers.R','scripts/R/fullname_code_only_helpers.R')
code_md5<-tools::md5sum(codepaths)
nav<-c('Data/MAIN_ANALYSIS_DATA.txt','Data/CURRENT_ASIF_CARD_LINKAGE.txt',
 'scripts/Stata/asif_analysis/use_analysis_panel.do')
nav_md5<-tools::md5sum(nav)
prep<-readRDS(file.path(base,'prepared_verified.rds'))
keys<-readRDS('output/asif_kou_liu_20261103/keys_verified.rds')
stopifnot(prep$passed,keys$passed)
check_md5<-function(path,known) {
 i<-match(gsub('\\','/',path,fixed=TRUE),gsub('\\','/',names(known),fixed=TRUE))
 stopifnot(length(i)==1L,!is.na(i),length(known[i])==1L,
  unname(tools::md5sum(path))==unname(known[i]))
}
idx_path<-file.path(base,'panel_index.rds')
raw_path<-'output/asif_kou_liu_20261103/raw_identity.rds'
check_md5(idx_path,prep$artifact_md5);check_md5(raw_path,keys$input_md5)
as<-read_json(file.path(audit,'delivery_verified.json'),simplifyVector=TRUE)
export_path<-file.path(audit,'exports_verified.json')
known_sha<-unlist(as$artifact_sha256,use.names=TRUE)
i<-match(gsub('\\','/',export_path,fixed=TRUE),gsub('\\','/',names(known_sha),fixed=TRUE))
stopifnot(as$passed,length(i)==1L,!is.na(i),digest(file=export_path,algo='sha256')==known_sha[i])
exports<-read_json(export_path,simplifyVector=TRUE)$exports
target_path<-file.path(audit,'firm_blocker_classification.dta')
j<-match(target_path,gsub('\\','/',exports$file,fixed=TRUE))
stopifnot(length(j)==1L,!is.na(j),unname(tools::md5sum(target_path))==exports$md5[j])
target<-as.data.table(read_dta(target_path))[blocker_type=='recorded_code_conflict_only']
stopifnot(nrow(target)==27593L,!anyDuplicated(target$kl_firm_id))
p<-readRDS(idx_path);raw<-readRDS(raw_path)
stopifnot(identical(as.integer(raw$record_id),as.integer(p$record_id)),
 nrow(p)==3977347L,sum(p$duplicate_only_keep)==3954113L)
names_table<-unique(raw[,.(name_raw)])
names_table[,full_name:=guarded_full_name(name_raw)]
raw[names_table,on='name_raw',full_name:=i.full_name]
x<-data.table(record_id=p$record_id,firm_id=p$kl_firm_id,year=p$year,
 keep=p$duplicate_only_keep,full_name=raw$full_name)
x[,year_bit:=bitwShiftL(1L,year-1998L)]
history<-x[,.(full_rows=.N,analysis_rows=sum(keep),year_mask=sum(year_bit)),by=firm_id]
history[,targeted:=firm_id%in%target$kl_firm_id]
stopifnot(!anyDuplicated(x[,.(firm_id,year)]),sum(history$targeted)==27593L)
support<-x[keep==1L&full_name!='',.(firm_id,record_id,full_name)]
target_names<-unique(support[firm_id%in%target$kl_firm_id,full_name])
support<-support[full_name%in%target_names]
representatives<-support[,.(record_id=min(record_id)),by=.(firm_id,full_name)]
counts<-representatives[,.N,by=full_name][N>1L]
representatives<-merge(representatives,counts[,.(full_name)],by='full_name')
support<-support[full_name%in%counts$full_name]
stopifnot(sum(as.double(counts$N)^2)<=2e7)
w<-merge(representatives,representatives,by='full_name',allow.cartesian=TRUE,
 suffixes=c('_a','_b'))[firm_id_a<firm_id_b]
setnames(w,c('firm_id_a','firm_id_b','record_id_a','record_id_b'),
 c('firm_a','firm_b','record_a','record_b'))
w[,scope_edge:=firm_a%in%target$kl_firm_id|firm_b%in%target$kl_firm_id]
setorder(w,firm_a,firm_b,full_name,record_a,record_b)
pairs<-w[!duplicated(w[,.(firm_a,firm_b)])]
pairs[,`:=`(pair_id=.I,pair_source_overlap=bitwAnd(
 history$year_mask[match(firm_a,history$firm_id)],
 history$year_mask[match(firm_b,history$firm_id)])!=0L)]
# Guard-only edges expose alternative histories even if neither is a target.
# They may veto scoped merges but can never authorize an out-of-scope merge.
guards<-fullname_guard_groups(history,pairs)
pairs<-guards$pairs;members<-guards$members;checks<-guards$checks
approved<-pairs[decision=='accepted_full_name']
merge_nodes<-sort(unique(c(approved$firm_a,approved$firm_b)))
merge_components<-registry_components(length(merge_nodes),match(approved$firm_a,merge_nodes),
 match(approved$firm_b,merge_nodes))
mapping<-history[,.(pre_fullname_kl_firm_id=firm_id,kl_firm_id=firm_id,
 full_rows,analysis_rows,targeted,fn_merge_applied=0L)]
applied<-data.table(pre_fullname_kl_firm_id=merge_nodes,kl_firm_id=merge_nodes[merge_components])
mapping[applied,on='pre_fullname_kl_firm_id',`:=`(kl_firm_id=i.kl_firm_id,fn_merge_applied=1L)]
target_result<-mapping[targeted==TRUE]
has_pair<-unique(c(pairs[scope_edge==TRUE,firm_a],pairs[scope_edge==TRUE,firm_b]))
target_result[,result:=fcase(fn_merge_applied==1L,'merged_full_name',
 !pre_fullname_kl_firm_id%in%has_pair,'no_other_full_name_history',default='held_source_year_competition')]
summary<-list(source_rows=nrow(p),analysis_rows=sum(p$duplicate_only_keep),target_histories=nrow(target),
 target_histories_merged=target_result[fn_merge_applied==1L,.N],
 old_full_histories=nrow(history),new_full_histories=uniqueN(mapping$kl_firm_id),
 old_analysis_histories=sum(history$analysis_rows>0L),
 new_analysis_histories=uniqueN(mapping[analysis_rows>0L,kl_firm_id]),
 approved_pairs=nrow(approved),approved_groups=applied[,uniqueN(kl_firm_id)],
 target_results=target_result[,.N,by=result],
 scope_pairs=pairs[scope_edge==TRUE,.N],guard_only_pairs=pairs[scope_edge==FALSE,.N])
objects<-list(source_name_keys=x,history=history,target_population=target,
 full_name_support=support,representative_witnesses=w,candidate_pairs=pairs,
 guard_network_members=members,guard_network_decisions=checks,
 identity_crosswalk=mapping,target_results=target_result,summary=summary)
for(n in names(objects))saveRDS(objects[[n]],file.path(out,paste0(n,'.rds')),compress=FALSE)
write_json(summary,file.path(out,'summary.json'),pretty=TRUE,auto_unbox=TRUE,dataframe='rows')
stopifnot(identical(code_md5,tools::md5sum(codepaths)),identical(nav_md5,tools::md5sum(nav)))
inputs<-c(idx_path,raw_path,target_path,export_path,file.path(audit,'delivery_verified.json'))
saveRDS(list(passed=TRUE,code_md5=code_md5,input_md5=tools::md5sum(inputs),navigation_md5=nav_md5,
 artifact_md5=tools::md5sum(c(file.path(out,paste0(names(objects),'.rds')),file.path(out,'summary.json')))),
 file.path(out,'screen_verified.rds'))
message('Exact full-name screen: ',summary$target_histories_merged,' of27593targets joined; ',
 summary$old_analysis_histories-summary$new_analysis_histories,' retained ID reductions.')
