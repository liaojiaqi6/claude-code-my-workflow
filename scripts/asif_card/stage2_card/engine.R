# Accepted CARD engine, extracted without changing the matching core.
# Author: Jiaqi Liao / Codex, 2026-11-10
# Inputs: all source IDs/years, retained raw aliases, frozen registry dictionary.
# Outputs: proposed and accepted identities; no file writes or pointer changes.
# Entry points load data.table/stringi and the shared deterministic helpers.
run_card_engine <- function(idx, k, p, entities, org, rf, raw) {
 p <- data.table::copy(p)
 rf <- data.table::copy(rf)
fc<-unique(data.table(firm_id=idx$kl_firm_id,org_key=guarded_card_org(k$org_raw)))[org_key!='']
rm(k);invisible(gc())
stopifnot(identical(p$record_id,idx[duplicate_only_keep==1L,record_id]),nrow(p)==3954113L)
p[,pre_fullname_kl_firm_id:=firm_id]
stopifnot(identical(as.integer(p$pre_fullname_kl_firm_id),
 as.integer(idx$pre_fullname_kl_firm_id[p$record_id])))
p[,firm_id:=idx$kl_firm_id[record_id]]
for(v in c('source_first_year','source_last_year','source_history_n'))set(p,j=v,value=idx[[v]][p$record_id])
history<-p[,.(retained_rows=.N,first_year=min(year),last_year=max(year)),by=firm_id]
hs<-unique(p[,.(firm_id,source_first_year,source_last_year,source_history_n)])
stopifnot(!anyDuplicated(hs$firm_id))
history<-merge(history,hs,by='firm_id',sort=FALSE)
history[,incumbent:=firm_id%in%unique(p[year%in%2001:2005,firm_id])]
full<-idx[,.(firm_id=kl_firm_id,record_id,year)]
stopifnot(!anyDuplicated(full[,.(firm_id,year)]))
full[,year_bit:=bitwShiftL(1L,year-1998L)]
hm<-full[,.(year_mask=sum(year_bit)),by=firm_id]
full[,year_bit:=NULL]
history[hm,on='firm_id',year_mask:=i.year_mask]
last_order<-order(p$firm_id,-p$year)
last_rows<-last_order[!duplicated(p$firm_id[last_order])]
latest<-p[last_rows,.(firm_id,name_raw,org_raw,prov_name,city_name,county_name)]
setnames(latest,setdiff(names(latest),'firm_id'),paste0('asif_',setdiff(names(latest),'firm_id'),'_latest'))
stopifnot(nrow(entities)==908929L,nrow(raw)==920945L,all(!is.na(entities$payload_ambiguous)))
stopifnot(identical(as.character(org$org_key),as.character(guarded_card_org(org$org_key))))
rf[,`:=`(full_name=full_registry_name(full_name),org_key=guarded_card_org(reg_org))]
rn<-merge(rf,raw[,.(newgcid,province_raw=reg_province,city_raw=reg_city,county_raw=reg_county)],
 by='newgcid',allow.cartesian=TRUE)
rn[,`:=`(name_key=validated_registry_name(full_name),province_key=province_name_key(province_raw))]
a<-unique(p[,.(firm_id,record_id,name_raw,org_raw,prov_name,city_name,county_name)])
a[,`:=`(org_key=guarded_card_org(org_raw),full_name=full_registry_name(name_raw),
 name_key=validated_registry_name(name_raw),province_key=province_name_key(prov_name))]
# Full-source codes only protect compatibility; duplicate-excluded rows add no positive aliases.
codes<-list2env(split(fc$org_key,fc$firm_id),hash=TRUE,parent=emptyenv())
ecodes<-list2env(split(org$org_key,org$entity_id),hash=TRUE,parent=emptyenv())

# BEGIN UNCHANGED ACCEPTED CORE
# 1. Global organization-code claims and same-record raw full-name/code refinement.
ce<-complete_registry_join(unique(a[org_key!='',.(firm_id,org_key)]),org,'org_key')
strong0<-unique(ce[,.(firm_id,entity_id)])
joint<-complete_registry_join(unique(a[full_name!=''&org_key!='',
 .(firm_id,record_id,full_name,org_key)]),unique(rf[full_name!=''&org_key!='',
 .(entity_id,newgcid,registry_source_row,full_name,org_key)]),c('full_name','org_key'))
jp<-unique(joint[,.(firm_id,entity_id)])
jp<-merge(jp,strong0,by=c('firm_id','entity_id'))
strong<-unique(rbindlist(list(strong0[!firm_id%in%jp$firm_id],jp)))
accepted<-data.table(firm_id=integer(),entity_id=integer(),match_stage=character())
ledgers<-list();checks<-list();siblings<-list();candidates<-list()
apply_stage<-function(cp,active,stage) {
 result<-assess_temporal_stage(cp,active,accepted,strong,entities,history,codes,ecodes)
 result$decisions[,match_stage:=stage]
 ledgers[[stage]]<<-result$decisions;checks[[stage]]<<-result$holder_checks
 siblings[[stage]]<<-result$sibling_checks
 candidates[[stage]]<<-result$candidate_pairs[,candidate_stage:=stage]
 ac<-result$accepted[,match_stage:=stage]
 accepted<<-rbindlist(list(accepted,ac))
 message('CARD ',stage,': ',nrow(ac),' accepted; ',length(active),' histories evaluated.')
 invisible(result)
}
code_n<-strong[,.N,by=firm_id]
apply_stage(strong,code_n[N==1L,firm_id],'organization_code')
multi_code<-code_n[N>1L,firm_id]
if(length(multi_code)) {
 ledgers[['organization_code']]<-rbindlist(list(ledgers[['organization_code']],
  code_n[N>1L,.(firm_id,eligible_candidates=N,raw_candidates=N,
   entity_id=NA_integer_,result='multiple_unresolved_code_entities',match_stage='organization_code')]),fill=TRUE)
 ledgers[['organization_code']][firm_id%in%multi_code,eligible_candidates:=NA_integer_]
 candidates[['organization_code']]<-unique(rbindlist(list(candidates[['organization_code']],
  strong[firm_id%in%multi_code][,candidate_stage:='organization_code'])))
}
no_code<-setdiff(history$firm_id,strong$firm_id)
fp<-complete_registry_join(unique(a[firm_id%in%no_code&full_name!='',.(firm_id,full_name)]),
 unique(rf[full_name!='',.(entity_id,full_name)]),'full_name')
apply_stage(fp,setdiff(no_code,accepted$firm_id),'full_name')

# 2. All normalized name candidates tied to observed alias-specific location.
ne<-complete_registry_join(unique(a[firm_id%in%no_code&name_key!='',
 .(firm_id,name_key,prov_name,city_name,county_name,province_key)]),
 unique(rn[name_key!='',.(entity_id,name_key,province_raw,city_raw,county_raw,
 registry_province_key=province_key)]),'name_key')
generic<-c('','市辖区','城区','郊区','矿区','新区','县','东区','西区',
 '市中区','新市区','南郊区','北郊区','西市区','东市区')
ne[,province_agrees:=registry_observed(prov_name)&registry_observed(province_raw)&prov_name==province_raw]
ne[,city_agrees:=province_agrees&registry_observed(city_name)&registry_observed(city_raw)&city_name==city_raw]
ne[,city_conflicts:=registry_observed(city_name)&registry_observed(city_raw)&city_name!=city_raw]
ne[,county_agrees:=province_agrees&!city_conflicts&!county_name%in%generic&
 registry_observed(county_name)&registry_observed(county_raw)&county_name==county_raw]
ne<-cbind(ne,municipality_location_support(ne$prov_name,ne$city_name,ne$county_name,
 ne$province_raw,ne$city_raw,ne$county_raw))
ne[,location_support:=city_agrees|county_agrees|municipality_supported]
apply_stage(unique(ne[location_support==TRUE,.(firm_id,entity_id)]),
 setdiff(no_code,accepted$firm_id),'name_location')
apply_stage(unique(ne[province_key!=''&province_key==registry_province_key,.(firm_id,entity_id)]),
 setdiff(no_code,accepted$firm_id),'name_province')
apply_stage(unique(ne[,.(firm_id,entity_id)]),setdiff(no_code,accepted$firm_id),'name_only')

# 3. New decisions, attach payloads only after identity acceptance.
links<-merge(history,accepted,by='firm_id',all.x=TRUE)
links[,`:=`(status='unmatched',final_reason='no_registry_candidate',usable_link=FALSE,
 organization_candidates=0L,original_organization_candidates=0L)]
links[strong[,.N,by=firm_id],on='firm_id',organization_candidates:=i.N]
links[strong0[,.N,by=firm_id],on='firm_id',original_organization_candidates:=i.N]
allcp<-rbindlist(candidates,use.names=TRUE,fill=TRUE)
links[firm_id%in%allcp$firm_id,`:=`(status='ambiguous',final_reason='unresolved_name_candidates')]
for(stage in names(ledgers))links[ledgers[[stage]],on='firm_id',
 final_reason:=paste0(i.match_stage,':',i.result)]
links[organization_candidates>1L,final_reason:='multiple_organization_code_entities']
links[!is.na(entity_id),`:=`(status='matched',usable_link=TRUE,
 final_reason=paste0('matched_',match_stage))]
links[,link_category:=status]
links[,other_code_claims:=0L]
other<-strong0[!accepted,on=.(firm_id,entity_id)][firm_id%in%accepted$firm_id,
 .(other_code_claims=.N),by=firm_id]
links[other,on='firm_id',other_code_claims:=i.other_code_claims]
links<-merge(links,entities,by='entity_id',all.x=TRUE)
links<-merge(links,latest,by='firm_id',all.x=TRUE);setorder(links,firm_id)
shared<-links[usable_link==TRUE,.(registry_histories=.N),by=entity_id]
links[,`:=`(registry_histories=0L,registry_shared=FALSE)]
links[shared,on='entity_id',`:=`(registry_histories=i.registry_histories,registry_shared=i.registry_histories>1L)]
members<-links[registry_shared==TRUE,.(firm_id,entity_id)]
sp<-merge(members,members,by='entity_id',allow.cartesian=TRUE,suffixes=c('','_holder'))[
 firm_id<firm_id_holder,.(firm_id,holder_id=firm_id_holder,entity_id)]
group_checks<-temporal_pair_check(sp,history,codes,ecodes)
stopifnot(!any(group_checks$overlap|group_checks$code_conflict),!anyDuplicated(links$firm_id),
 nrow(links)==nrow(history),sum(links$retained_rows)==3954113L,
 all(is.na(links[usable_link==FALSE,selected_newgcid])),all(links[usable_link==TRUE,!payload_ambiguous]))

# END UNCHANGED ACCEPTED CORE
review<-merge(unique(allcp),links[,.(firm_id,status,final_reason,asif_name_raw_latest)],by='firm_id')
review<-merge(review,entities,by='entity_id');review[,`:=`(manual_registry_id='',review_notes='')]

 list(firm_registry_links=links, history_diagnostics=history, asif_histories=p,
      all_candidates=review, ambiguous_candidates=review[status=='ambiguous'],
      protected_code_claims=strong, original_code_claims=strong0,
      organization_code_evidence=ce, joint_name_code_evidence=joint,
      exact_name_evidence=fp, normalized_name_evidence=ne,
      candidate_stages=allcp, stage_decisions=rbindlist(ledgers,fill=TRUE)[,
         candidate_evaluated:=result!='multiple_unresolved_code_entities'],
      holder_checks=rbindlist(checks,idcol='match_stage',fill=TRUE),
      sibling_checks=rbindlist(siblings,idcol='match_stage',fill=TRUE),
      registry_shared_members=members, registry_group_pair_checks=group_checks,
      registry_source_presence=merge(full,links[usable_link==TRUE,.(firm_id,entity_id)],by='firm_id'),
      full_history_codes=fc)
}
