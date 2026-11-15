# Rebuild every ASIF identity from original records, preserving sample selection.
suppressPackageStartupMessages({library(data.table);library(Rcpp);library(haven);library(jsonlite)})
setDTthreads(4L);set.seed(20261109)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
out<-'output/asif_KL_guarded_20261109'
stopifnot(!file.exists(file.path(out,'matching_verified.rds')))
prep<-readRDS(file.path(out,'prepared_verified.rds'))
stopifnot(prep$passed,identical(prep$artifact_md5,tools::md5sum(names(prep$artifact_md5))))
codepaths<-c('scripts/R/match_guarded_asif.R','scripts/asif_kl_guarded_graph.cpp','scripts/asif_kl_graph.cpp')
code_md5<-tools::md5sum(codepaths)
k<-readRDS(file.path(out,'guarded_keys.rds'))
p<-readRDS(file.path(out,'source_index.rds'))
cert<-readRDS(file.path(out,'continuity_certificates.rds'))
all_proofs<-readRDS(file.path(out,'raw_continuity_witnesses.rds'))
all_proofs[,proof_rank:=match(rule,c('same_raw_registration',
 'raw_former_name_phone_address','raw_former_name_full_founding'))]
setorder(all_proofs,a,b,proof_rank,witness_newgcid)
best<-all_proofs[!duplicated(all_proofs[,.(a,b)])]
cert[best,on=.(a,b),`:=`(rule=i.rule,witness_newgcid=i.witness_newgcid,witness_key=i.witness_key)]
prior<-readRDS(file.path(out,'approved_pairs.rds'))
sourceCpp(codepaths[2],cacheDir=file.path(out,'cpp_cache'))
sourceCpp(codepaths[3],cacheDir=file.path(out,'orient_cpp_cache'))
go<-function(ct,ap,maximum=5L)guarded_asif_match(k$year,k$code_id,k$full_founding,
 k$strict_name_id,k$short_name_id,k$phone_id,k$address_id,k$county_id,
 lapply(paste0('g',1:5),function(v)k[[v]]),as.integer(ct$a),as.integer(ct$b),
 as.integer(ct$certificate_id),as.integer(ap$record_id_1),as.integer(ap$record_id_2),
 as.integer(ap$pair_id),maximum)
emptyc<-cert[0];emptyp<-prior[0]
message('Building strong-code and unique strict-name pilot components.')
pilot<-go(emptyc,emptyp,2L)
saveRDS(pilot,file.path(out,'pilot_graph.rds'),compress=FALSE)

# Whole pilot histories, rather than cherry-picked supporting years, certify changes.
pc<-data.table(record_id=k$record_id,component=pilot$component,
 bit=bitwShiftL(1L,k$year-1998L),date=k$full_founding)
ph<-pc[,.(mask=sum(bit)),by=component]
dates<-unique(pc[date>0L,.(component,date)])
dates<-dates[,.(date_count=.N,stable_date=min(date)),by=component]
ph[,`:=`(date_count=0L,stable_date=0L)]
ph[dates,on='component',`:=`(date_count=i.date_count,stable_date=i.stable_date)]
ph[date_count>1L,stable_date:=0L]
cert[,`:=`(pilot_a=pilot$component[a],pilot_b=pilot$component[b])]
cert[,scope_reason:='eligible']
cert[pilot_a==pilot_b,scope_reason:='already_supported_by_strong_or_full_name']
cert[rule=='raw_former_name_full_founding' &
 (ph$date_count[match(pilot_a,ph$component)]!=1L |
  ph$date_count[match(pilot_b,ph$component)]!=1L |
  ph$stable_date[match(pilot_a,ph$component)]!=ph$stable_date[match(pilot_b,ph$component)]),
 scope_reason:='unstable_or_conflicting_full_founding']
# Pilot component network: no partial acceptance of a conflicting certificate group.
nodes<-unique(c(cert[scope_reason=='eligible',pilot_a],cert[scope_reason=='eligible',pilot_b]))
par<-seq_along(nodes)
find<-function(x){while(par[x]!=x)x<-par[x];x}
if(length(nodes)) {
 ca<-match(cert$pilot_a,nodes);cb<-match(cert$pilot_b,nodes)
 for(i in which(cert$scope_reason=='eligible')) {
  a<-find(ca[i]);b<-find(cb[i]);par[max(a,b)]<-min(a,b)
 }
 ng<-vapply(seq_along(nodes),find,integer(1))
 nh<-ph[match(nodes,component)];nh[,group:=ng]
 bad<-nh[,.(overlap={bits<-integer();for(m in mask)bits<-c(bits,which(as.logical(
  intToBits(as.integer(m)))));anyDuplicated(bits)>0L}),by=group][overlap==TRUE,group]
 cert[scope_reason=='eligible' & ng[match(pilot_a,nodes)]%in%bad,
   scope_reason:='complete_pilot_network_year_overlap']
}
network_components<-if(length(nodes))nh else data.table(component=integer(),mask=integer(),
 date_count=integer(),stable_date=integer(),group=integer())
safe<-cert[scope_reason=='eligible']
message('Raw continuity proposals: ',nrow(safe),' eligible / ',nrow(cert),' total.')
rm(pc,ph,pilot);invisible(gc())
g<-go(safe,prior)
edges<-as.data.table(g$edges);held<-as.data.table(g$held)
reason<-c('already_supported','accepted','full_source_year_overlap',
 'conflicting_known_valid_codes','conflicting_or_mixed_founding','insufficient_corroboration',
 'equal_strength_component_competition')
held[,reason:=reason[reason_code+1L]]
safe[,engine_status:=g$certificate_status]
cert[safe,on='certificate_id',engine_status:=i.engine_status]
prior[,`:=`(guarded_status=g$approved_pair_status,
 guarded_decision=reason[g$approved_pair_status+1L],
 guarded_id_1=g$component[record_id_1],guarded_id_2=g$component[record_id_2])]
p[,pre_guarded_kl_firm_id:=kl_firm_id]
p[,`:=`(kl_firm_id=g$component,component_root=g$component,
 guarded_code_class=g$code_class,guarded_founding_profile=g$founding_profile,
 guarded_code_quality=k$code_quality,guarded_build=1L)]
o<-kl_orient(p$year,rep(TRUE,nrow(p)),p$kl_firm_id,edges$a,edges$b,edges$stage)
p[,`:=`(link_record_id=o$link_record_id,link_stage=o$link_stage,link_year_gap=o$link_year_gap)]
p[,`:=`(history_n=.N,first_year=min(year),last_year=max(year)),by=kl_firm_id]
p[,`:=`(source_history_n=history_n,source_first_year=first_year,source_last_year=last_year)]
mh<-p[duplicate_only_keep==1L,.(analysis_history_n=.N,analysis_first_year=min(year),
 analysis_last_year=max(year)),by=kl_firm_id]
p[,`:=`(analysis_history_n=0L,analysis_first_year=NA_integer_,analysis_last_year=NA_integer_)]
p[mh,on='kl_firm_id',`:=`(analysis_history_n=i.analysis_history_n,
 analysis_first_year=i.analysis_first_year,analysis_last_year=i.analysis_last_year)]
p[,link_witness_dropped:=as.integer(link_record_id>0L&
 !link_record_id%in%p[duplicate_only_keep==1L,record_id])]
p[,guarded_review:=as.integer(kl_firm_id%in%unique(g$component[unique(c(held$a,held$b))]))]
stopifnot(nrow(p)==3977347L,sum(p$duplicate_only_keep)==3954113L,
 !anyDuplicated(p[,.(kl_firm_id,year)]),nrow(edges)==nrow(p)-uniqueN(p$kl_firm_id),
 all(diff(edges$priority_phase)>=0L))
cross<-p[,.(record_id,year,pre_guarded_kl_firm_id,kl_firm_id,duplicate_only_keep)]
hx<-cross[,.(full_rows=.N,analysis_rows=sum(duplicate_only_keep)),
 by=.(pre_guarded_kl_firm_id,kl_firm_id)]
oldh<-p[,.(old_first=min(year),old_last=max(year),new_histories=uniqueN(kl_firm_id)),
 by=pre_guarded_kl_firm_id]
newh<-p[,.(full_rows=.N,analysis_rows=sum(duplicate_only_keep),first_year=min(year),
 last_year=max(year),old_histories=uniqueN(pre_guarded_kl_firm_id)),by=kl_firm_id]
summary<-list(full_rows=nrow(p),analysis_rows=sum(p$duplicate_only_keep),
 full_histories=uniqueN(p$kl_firm_id),analysis_histories=nrow(mh),
 old_full_histories=842517L,old_analysis_histories=827974L,
 old_histories_split=oldh[new_histories>1L,.N],new_histories_multiple_old=newh[old_histories>1L,.N],
 approved_pairs_already=sum(prior$guarded_status==0L),approved_pairs_applied=sum(prior$guarded_status==1L),
 approved_pairs_held=sum(prior$guarded_status>1L),held_proposals=nrow(held))
updated<-c('kl_firm_id','link_record_id','link_stage','link_year_gap','history_n','first_year',
 'last_year','source_history_n','source_first_year','source_last_year','link_witness_dropped')
appended<-c('pre_guarded_kl_firm_id','guarded_code_quality','guarded_code_class',
 'guarded_founding_profile','guarded_review','guarded_build')
fields<-unique(c('record_id','year',updated,appended,'duplicate_only_keep',
 'analysis_history_n','analysis_first_year','analysis_last_year'))
m<-p[,..fields]
for(v in fields)attr(m[[v]],'label')<-switch(v,
 kl_firm_id='Guarded KL ID: minimum original source record ID; old IDs are reference only',
 link_stage='Guarded stage: 0 root; 1 code; 2 full name; 3-5 guarded weak; 6 approved; 7 raw proof',
 guarded_review='History has held proposals; no additional sample exclusion',
 guarded_code_quality='Source code: 0 missing/malformed; 1 auxiliary; 2 checksum valid',
 pre_guarded_kl_firm_id='Reference ID in preserved relaxed 20261107 release',
 guarded_code_class='Strong code class, joined only by independently witnessed raw continuity',
 guarded_founding_profile='Whole-history founding YYYYMM; 0 unknown; -1 mixed',
 guarded_build='Guarded identity reconstruction 20261109',v)
write_dta(m,file.path(out,'export_metadata.dta'),version=14L)
back<-read_dta(file.path(out,'export_metadata.dta'))
stopifnot(all(vapply(names(m),function(v)identical(as.numeric(m[[v]]),
 as.numeric(back[[v]])),logical(1))))
rm(back)
objects<-list(panel_index=p,accepted_edges=edges,held_edges=held,assessed_continuity_certificates=cert,
 certificate_network_components=network_components,
 approved_pair_decisions=prior,record_id_crosswalk=cross,old_new_history_crosswalk=hx,
 old_history_summary=oldh,new_history_summary=newh,stage_counts=as.data.table(g$stage_counts),summary=summary)
for(n in names(objects))saveRDS(objects[[n]],file.path(out,paste0(n,'.rds')),compress=FALSE)
pub<-read_json('output/asif_KL_relaxed_applied_20261107/published.json',simplifyVector=TRUE)
spec<-c(list(source='Data/ASIF1998_2013_KL_panel_relaxed_20261107.dta',
 source_sha256=pub$outputs$sha256[1L],source_columns=234L,
 metadata=file.path(out,'export_metadata.dta'),metadata_md5=unname(tools::md5sum(file.path(out,'export_metadata.dta'))),
 full='Data/ASIF1998_2013_KL_panel_guarded_20261109.dta',
 analysis='Data/ASIF1998_2013_KL_analysis_guarded_20261109.dta',updated_fields=updated,
 appended_fields=appended),summary[c('full_rows','analysis_rows','full_histories','analysis_histories')])
write_json(spec,file.path(out,'export_spec.json'),auto_unbox=TRUE,pretty=TRUE)
write_json(summary,file.path(out,'summary.json'),auto_unbox=TRUE,pretty=TRUE)
stopifnot(identical(code_md5,tools::md5sum(codepaths)))
saveRDS(list(passed=TRUE,code_md5=code_md5,upstream_md5=tools::md5sum(file.path(out,'prepared_verified.rds')),
 artifact_md5=tools::md5sum(c(file.path(out,paste0(names(objects),'.rds')),
 file.path(out,c('export_metadata.dta','export_spec.json','summary.json'))))),file.path(out,'matching_verified.rds'))
message('Guarded panel metadata complete: ',summary$analysis_histories,' retained histories.')
