# Title: Apply user-authorized exact full-name bridges despite code changes
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Add stage-9 edges without changing original business values or sample.
# Inputs: Sealed scoped name screen and adopted name/date panel forest.
# Outputs: Separate metadata/index/forest and lossless export specification.
suppressPackageStartupMessages({library(data.table);library(haven);library(Rcpp);library(jsonlite)})
set.seed(20261110)
setDTthreads(4L)
out<-'output/asif_fullname_code_only_20261110'
base<-'output/asif_name_date_continuity_checked_20261109'
stopifnot(!file.exists(file.path(out,'prepared_verified.rds')))
codes<-c('scripts/R/apply_fullname_code_only.R','scripts/asif_kl_graph.cpp')
code_md5<-tools::md5sum(codes)
s<-readRDS(file.path(out,'screen_verified.rds'))
b<-readRDS(file.path(base,'prepared_verified.rds'))
stopifnot(s$passed,b$passed,identical(s$code_md5,tools::md5sum(names(s$code_md5))),
 identical(s$artifact_md5,tools::md5sum(names(s$artifact_md5))),
 identical(b$artifact_md5,tools::md5sum(names(b$artifact_md5))))
p<-readRDS(file.path(base,'panel_index.rds'))
edges<-readRDS(file.path(base,'accepted_edges.rds'))[,.(a,b,stage)]
mapping<-readRDS(file.path(out,'identity_crosswalk.rds'))
pairs<-readRDS(file.path(out,'candidate_pairs.rds'))
summary<-readRDS(file.path(out,'summary.rds'))
pp<-pairs[decision=='accepted_full_name']
nodes<-sort(unique(c(pp$firm_a,pp$firm_b)));parent<-seq_along(nodes)
root<-function(i){while(parent[i]!=i)i<-parent[i];i}
chosen<-logical(nrow(pp))
for(i in seq_len(nrow(pp))) {
 a<-root(match(pp$firm_a[i],nodes));b<-root(match(pp$firm_b[i],nodes))
 if(a!=b){parent[max(a,b)]<-min(a,b);chosen[i]<-TRUE}
}
bridges<-pp[chosen]
stopifnot(nrow(bridges)==summary$old_full_histories-summary$new_full_histories)
all_edges<-rbind(edges,bridges[,.(a=record_a,b=record_b,stage=9L)])
p[,pre_fullname_kl_firm_id:=kl_firm_id]
p[mapping,on='pre_fullname_kl_firm_id',`:=`(kl_firm_id=i.kl_firm_id,
 fn_merge_applied=i.fn_merge_applied)]
p[,component_root:=kl_firm_id]
stopifnot(!anyNA(p$kl_firm_id),!anyDuplicated(p[,.(kl_firm_id,year)]))
sourceCpp('scripts/asif_kl_graph.cpp',cacheDir=file.path(out,'orient_cache'))
o<-kl_orient(p$year,rep(TRUE,nrow(p)),p$kl_firm_id,all_edges$a,all_edges$b,all_edges$stage)
p[,`:=`(link_record_id=o$link_record_id,link_stage=o$link_stage,link_year_gap=o$link_year_gap)]
p[,`:=`(history_n=.N,first_year=min(year),last_year=max(year)),by=kl_firm_id]
p[,`:=`(source_history_n=history_n,source_first_year=first_year,source_last_year=last_year)]
ah<-p[duplicate_only_keep==1L,.(analysis_history_n=.N,analysis_first_year=min(year),
 analysis_last_year=max(year)),by=kl_firm_id]
p[,`:=`(analysis_history_n=0L,analysis_first_year=NA_integer_,analysis_last_year=NA_integer_)]
p[ah,on='kl_firm_id',`:=`(analysis_history_n=i.analysis_history_n,
 analysis_first_year=i.analysis_first_year,analysis_last_year=i.analysis_last_year)]
p[,link_witness_dropped:=as.integer(link_record_id>0L&
 !link_record_id%in%p[duplicate_only_keep==1L,record_id])]
profiles<-unique(p[,.(kl_firm_id,guarded_founding_profile)])
profiles<-profiles[,.(profile={d<-unique(guarded_founding_profile[guarded_founding_profile!=0L]);
 if(any(d<0L)||length(d)>1L)-1L else if(length(d))d[1L] else 0L}),by=kl_firm_id]
p[profiles,on='kl_firm_id',guarded_founding_profile:=i.profile]
classes<-unique(p[guarded_code_class>0L,.(kl_firm_id,guarded_code_class)])
multi<-classes[,.N,by=kl_firm_id][N>1L,kl_firm_id]
p[,`:=`(nd_code_change=as.integer(kl_firm_id%in%multi),
 nd_date_noise=as.integer(guarded_founding_profile<0L),fn_build=1L)]
stopifnot(nrow(p)==3977347L,sum(p$duplicate_only_keep)==3954113L,
 uniqueN(p$kl_firm_id)==summary$new_full_histories,nrow(ah)==summary$new_analysis_histories,
 nrow(all_edges)==nrow(p)-uniqueN(p$kl_firm_id))
updated<-c('kl_firm_id','link_record_id','link_stage','link_year_gap','history_n',
 'first_year','last_year','source_history_n','source_first_year','source_last_year',
 'link_witness_dropped','guarded_founding_profile','guarded_code_class','nd_code_change',
 'nd_date_noise','nd_merge_applied')
appended<-c('pre_fullname_kl_firm_id','fn_merge_applied','fn_build')
fields<-unique(c('record_id','year',updated,appended,'duplicate_only_keep',
 'analysis_history_n','analysis_first_year','analysis_last_year'))
m<-p[,..fields]
for(v in fields)attr(m[[v]],'label')<-switch(v,
 kl_firm_id='KL ID after scoped full-name continuations; minimum source record ID',
 link_stage='0 root;1 code;2 full name;3-5 guarded;6 approved;7 raw proof;8 date/name;9 name-only',
 pre_fullname_kl_firm_id='Reference ID in adopted name/date 20261109 release',
 fn_merge_applied='Current history participates in scoped exact full-name merging',
 fn_build='User-authorized full-name despite code changes, 20261110',
 nd_merge_applied='Prior name/date merge participation of this source row; reference only',
 nd_code_change='Current complete history spans multiple prior guarded code classes',
 nd_date_noise='Current complete history has inconsistent reported founding months',
 guarded_code_class='Prior guarded code class; approved later stages may span classes',
 guarded_founding_profile='Current full-source founding YYYYMM;0 unknown;-1 mixed',v)
write_dta(m,file.path(out,'export_metadata.dta'),version=14L)
back<-read_dta(file.path(out,'export_metadata.dta'))
stopifnot(all(vapply(names(m),function(v)identical(as.numeric(m[[v]]),
 as.numeric(back[[v]])),logical(1))))
objects<-list(panel_index=p,accepted_edges=all_edges,accepted_bridges=bridges,
 analysis_history_summary=ah)
for(n in names(objects))saveRDS(objects[[n]],file.path(out,paste0(n,'.rds')),compress=FALSE)
pub<-read_json(file.path(base,'published.json'),simplifyVector=TRUE)
spec<-list(source='Data/ASIF1998_2013_KL_panel_name_date_checked_20261109.dta',
 source_sha256=pub$outputs$sha256[1L],source_columns=245L,
 metadata=file.path(out,'export_metadata.dta'),
 metadata_md5=unname(tools::md5sum(file.path(out,'export_metadata.dta'))),
 full='Data/ASIF1998_2013_KL_panel_fullname_20261110.dta',
 analysis='Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta',
 updated_fields=updated,appended_fields=appended,full_rows=nrow(p),
 analysis_rows=sum(p$duplicate_only_keep),full_histories=uniqueN(p$kl_firm_id),
 analysis_histories=nrow(ah))
write_json(spec,file.path(out,'export_spec.json'),pretty=TRUE,auto_unbox=TRUE)
stopifnot(identical(code_md5,tools::md5sum(codes)),
 identical(s$navigation_md5,tools::md5sum(names(s$navigation_md5))))
saveRDS(list(passed=TRUE,code_md5=code_md5,
 upstream_md5=tools::md5sum(file.path(out,'screen_verified.rds')),
 artifact_md5=tools::md5sum(c(file.path(out,paste0(names(objects),'.rds')),
 file.path(out,c('export_metadata.dta','export_spec.json'))))),file.path(out,'prepared_verified.rds'))
message('Stage-9 metadata ready; original sample and all source business values retained.')
