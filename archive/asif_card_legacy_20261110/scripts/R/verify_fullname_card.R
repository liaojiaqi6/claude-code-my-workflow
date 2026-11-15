# Independent source/payload/claim and stage replay checks for guarded CARD links.
suppressPackageStartupMessages({library(data.table);library(jsonlite)})
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'));setDTthreads(4L)
for(f in c('asif_card_linkage.R','unique_registry_merge_helpers.R','registry_duplicate_helpers.R',
 'kl_card_rebuild_helpers.R','registry_name_province_helpers.R','registry_municipality_location.R',
 'card_exact_name_helpers.R','card_temporal_helpers.R','guarded_card_helpers.R'))
 source(file.path('scripts/R',f),encoding='UTF-8')
out<-'output/asif_card_fullname_20261110';base<-'output/asif_fullname_code_only_20261110'
registry<-'output/asif_card_missing_establishment_20261108'
s<-readRDS(file.path(out,'matching_verified.rds'));stopifnot(s$passed,
 identical(s$artifact_md5,tools::md5sum(names(s$artifact_md5))),
 identical(s$input_md5,tools::md5sum(names(s$input_md5))),
 identical(s$code_md5,tools::md5sum(names(s$code_md5))))
get<-function(n)readRDS(file.path(out,paste0(n,'.rds')))
l<-get('firm_registry_links');p<-get('asif_histories');h<-get('history_diagnostics')
sourcep<-readRDS('output/asif_card_relaxed_20261107/asif_histories.rds')
for(v in c('record_id','year','org_raw','name_raw','prov_name','city_name','county_name'))
 stopifnot(identical(p[[v]],sourcep[[v]]))
rm(sourcep);invisible(gc())
idx<-readRDS(file.path(base,'panel_index.rds'))
stopifnot(nrow(p)==3954113L,identical(p$record_id,idx[duplicate_only_keep==1L,record_id]),
 identical(p$firm_id,idx$kl_firm_id[p$record_id]),!anyDuplicated(p[,.(firm_id,year)]),
 nrow(l)==uniqueN(p$firm_id),sum(l$retained_rows)==nrow(p))
entities<-readRDS(file.path(registry,'registry_entities.rds'))
org<-readRDS(file.path(registry,'registry_org_aliases.rds'))
rf<-readRDS(file.path(registry,'registry_full_name_aliases.rds'))
rf[,`:=`(full_name=full_registry_name(full_name),org_key=guarded_card_org(reg_org))]
obs<-p[,.(firm_id,record_id,full_name=full_registry_name(name_raw),org_key=guarded_card_org(org_raw))]
expected<-unique(merge(unique(obs[org_key!='',.(firm_id,org_key)]),org,
 by='org_key',allow.cartesian=TRUE)[,.(firm_id,entity_id)])
stopifnot(fsetequal(expected,get('original_code_claims')))
expected_joint<-merge(obs[full_name!=''&org_key!=''],unique(rf[full_name!=''&org_key!='',
 .(entity_id,newgcid,registry_source_row,full_name,org_key)]),
 by=c('full_name','org_key'),allow.cartesian=TRUE)
j<-get('joint_name_code_evidence')
stopifnot(fsetequal(expected_joint[,names(j),with=FALSE],j))
jp<-merge(unique(expected_joint[,.(firm_id,entity_id)]),expected,by=c('firm_id','entity_id'))
strong<-unique(rbindlist(list(expected[!firm_id%in%jp$firm_id],jp)))
stopifnot(fsetequal(strong,get('protected_code_claims')))
sourcek<-readRDS('output/asif_kou_liu_20261103/raw_identity.rds')
stopifnot(identical(as.integer(sourcek$record_id),as.integer(idx$record_id)))
known<-unique(data.table(firm_id=idx$kl_firm_id,
 org_key=guarded_card_org(sourcek$org_raw)))[org_key!='']
stopifnot(fsetequal(known,get('full_history_codes')))
rm(sourcek);invisible(gc())
codes<-list2env(split(known$org_key,known$firm_id),
 hash=TRUE,parent=emptyenv());ec<-list2env(split(org$org_key,org$entity_id),hash=TRUE,parent=emptyenv())
full<-idx[,.(firm_id=kl_firm_id,year)]
ym<-full[,.(year_mask=as.integer(sum(bitwShiftL(1L,unique(year)-1998L)))),by=firm_id]
stopifnot(identical(h$year_mask,ym$year_mask[match(h$firm_id,ym$firm_id)]))
eh<-p[,.(retained_rows=.N,first_year=min(year),last_year=max(year),
 incumbent=any(year%in%2001:2005)),by=firm_id]
fh<-full[,.(source_history_n=.N,source_first_year=min(year),source_last_year=max(year)),by=firm_id]
eh<-merge(eh,fh,by='firm_id')
stopifnot(fsetequal(eh,h[,names(eh),with=FALSE]))
cp<-get('candidate_stages');dec<-get('stage_decisions')
# Independently rebuild all non-code candidate universes from actual source aliases.
raw<-readRDS(file.path(registry,'registry_source_records.rds'))
aa<-unique(p[!firm_id%in%strong$firm_id,.(firm_id,full_name=full_registry_name(name_raw),
 name_key=validated_registry_name(name_raw),prov_name,city_name,county_name)])
aa[,province_key:=province_name_key(prov_name)]
rr<-merge(rf,raw[,.(newgcid,rp=reg_province,rc=reg_city,rd=reg_county)],by='newgcid')
rr[,`:=`(name_key=validated_registry_name(full_name),province_key=province_name_key(rp))]
fp<-unique(merge(unique(aa[full_name!='',.(firm_id,full_name)]),
 unique(rr[full_name!='',.(entity_id,full_name)]),by='full_name',allow.cartesian=TRUE)[,.(firm_id,entity_id)])
names<-merge(aa[name_key!=''],unique(rr[name_key!='',.(entity_id,name_key,rp,rc,rd,
 rp_key=province_key)]),by='name_key',allow.cartesian=TRUE)
observed<-function(x)!is.na(x)&nzchar(trimws(x))
generic<-c('','市辖区','城区','郊区','矿区','新区','县','东区','西区',
 '市中区','新市区','南郊区','北郊区','西市区','东市区')
pa<-observed(names$prov_name)&observed(names$rp)&names$prov_name==names$rp
city<-pa&observed(names$city_name)&observed(names$rc)&names$city_name==names$rc
county<-pa&!names$county_name%in%generic&observed(names$county_name)&observed(names$rd)&
 names$county_name==names$rd&!(observed(names$city_name)&observed(names$rc)&names$city_name!=names$rc)
muni<-municipality_location_support(names$prov_name,names$city_name,names$county_name,
 names$rp,names$rc,names$rd)$municipality_supported
universes<-list(organization_code=strong,full_name=fp,
 name_location=unique(names[which(city|county|muni),.(firm_id,entity_id)]),
 name_province=unique(names[province_key!=''&province_key==rp_key,.(firm_id,entity_id)]),
 name_only=unique(names[,.(firm_id,entity_id)]))
# A separate resolver: do not call the production assess_temporal_stage function.
pair_proof<-function(z) {
 z<-unique(z[,.(firm_id,holder_id,entity_id)])
 z[,overlap:=bitwAnd(ym$year_mask[match(firm_id,ym$firm_id)],
   ym$year_mask[match(holder_id,ym$firm_id)])>0L]
 z[,code_conflict:=vapply(seq_len(.N),function(i) {
  a<-codes[[as.character(firm_id[i])]];b<-codes[[as.character(holder_id[i])]]
  registered<-ec[[as.character(entity_id[i])]]
  length(a)>0L&&length(b)>0L&&!length(intersect(a,b))&&length(setdiff(c(a,b),registered))>0L
 },logical(1))];z
}
resolve<-function(candidates,active,accepted) {
 candidates<-unique(candidates[firm_id%in%active,.(firm_id,entity_id)])
 owners<-unique(rbindlist(list(accepted[,.(firm_id,entity_id)],strong)))
 holders<-merge(candidates,owners,by='entity_id',allow.cartesian=TRUE,suffixes=c('','_holder'))[
  firm_id!=firm_id_holder,.(firm_id,holder_id=firm_id_holder,entity_id)]
 hc<-pair_proof(holders)
 bad<-unique(hc[overlap|code_conflict,.(firm_id,entity_id)])
 eligible<-fsetdiff(candidates,bad)
 d<-data.table(firm_id=active,raw_candidates=0L,eligible_candidates=0L,entity_id=NA_integer_)
 d[candidates[,.N,by=firm_id],on='firm_id',raw_candidates:=i.N]
 d[eligible[,.N,by=firm_id],on='firm_id',eligible_candidates:=i.N]
 d[eligible[firm_id%in%d[eligible_candidates==1L,firm_id]],on='firm_id',entity_id:=i.entity_id]
 d[,result:=as.character(ifelse(raw_candidates==0L,'no_candidate',ifelse(eligible_candidates==0L,
  'blocked_by_existing_or_strong_history',ifelse(eligible_candidates>1L,
   'multiple_temporally_eligible_entities','proposed'))))]
 d[result=='proposed'&entities$payload_ambiguous[match(entity_id,entities$entity_id)],
  result:='ambiguous_registry_payload']
 proposed<-d[result=='proposed',.(firm_id,entity_id)]
 sc<-pair_proof(merge(proposed,proposed,by='entity_id',allow.cartesian=TRUE,
  suffixes=c('','_holder'))[firm_id<firm_id_holder,.(firm_id,holder_id=firm_id_holder,entity_id)])
 badids<-unique(c(sc[overlap|code_conflict,firm_id],sc[overlap|code_conflict,holder_id]))
 d[firm_id%in%badids,result:='conflicting_new_claimants'];d[result=='proposed',result:='matched_temporal']
 list(decisions=d,accepted=d[result=='matched_temporal',.(firm_id,entity_id)],hc=hc,sc=sc,cp=candidates)
}
accepted<-data.table(firm_id=integer(),entity_id=integer(),match_stage=character())
code_n<-strong[,.N,by=firm_id]
for(st in c('organization_code','full_name','name_location','name_province','name_only')) {
 active<-if(st=='organization_code')code_n[N==1L,firm_id] else
  setdiff(setdiff(h$firm_id,strong$firm_id),accepted$firm_id)
 z<-resolve(universes[[st]],active,accepted)
 stopifnot(fsetequal(cp[candidate_stage==st&firm_id%in%active,.(firm_id,entity_id)],z$cp))
 actual<-dec[match_stage==st&firm_id%in%active,
  .(firm_id,eligible_candidates,raw_candidates,entity_id,result)]
 stopifnot(fsetequal(actual,z$decisions[,names(actual),with=FALSE]))
 stopifnot(fsetequal(get('holder_checks')[match_stage==st,.(firm_id,holder_id,entity_id,overlap,code_conflict)],z$hc),
  fsetequal(get('sibling_checks')[match_stage==st,.(firm_id,holder_id,entity_id,overlap,code_conflict)],z$sc))
 accepted<-rbindlist(list(accepted,z$accepted[,match_stage:=st]))
}
stopifnot(fsetequal(accepted,l[usable_link==TRUE,.(firm_id,entity_id,match_stage)]))
stopifnot(all(l[organization_candidates>1L,!usable_link]))
stopifnot(all(is.na(dec[result=='multiple_unresolved_code_entities',eligible_candidates])),
 all(!dec[result=='multiple_unresolved_code_entities',candidate_evaluated]))
# Reconstruct every current status/reason independently, including zero candidates.
ex<-h[,.(firm_id,status='unmatched',final_reason='no_registry_candidate')]
ex[firm_id%in%cp$firm_id,`:=`(status='ambiguous',final_reason='unresolved_name_candidates')]
for(st in c('organization_code','full_name','name_location','name_province','name_only'))
 ex[dec[match_stage==st],on='firm_id',final_reason:=paste0(st,':',i.result)]
ex[code_n[N>1L],on='firm_id',final_reason:='multiple_organization_code_entities']
ex[accepted,on='firm_id',`:=`(status='matched',final_reason=paste0('matched_',i.match_stage))]
stopifnot(fsetequal(ex,l[,.(firm_id,status,final_reason)]))
# Bind every accepted endpoint field to the unchanged frozen selected payload.
mi<-match(l[usable_link==TRUE,entity_id],entities$entity_id)
ii<-which(l$usable_link)
for(v in setdiff(names(entities),'entity_id'))
 stopifnot(identical(l[[v]][ii],entities[[v]][mi]))
stopifnot(all(is.na(l[usable_link==FALSE,selected_newgcid])),
 all(is.na(l[usable_link==FALSE,reg_approval_date])))
# Simultaneous accepted histories and unresolved strong owners may not overlap.
owners<-unique(rbindlist(list(accepted[,.(firm_id,entity_id)],strong)))
pairs<-merge(accepted[,.(firm_id,entity_id)],owners,by='entity_id',allow.cartesian=TRUE,
 suffixes=c('','_holder'))[firm_id!=firm_id_holder,
 .(firm_id,holder_id=firm_id_holder,entity_id)]
checks<-temporal_pair_check(pairs,h,codes,ec)
stopifnot(!any(checks$overlap|checks$code_conflict))
presence<-get('registry_source_presence')
stopifnot(!anyDuplicated(presence[,.(entity_id,year)]))
# Source-record status comparison covers exactly the same retained observations.
previous<-'output/asif_card_name_date_20261109'
rec<-get('record_status_crosswalk');old<-readRDS(file.path(previous,'firm_registry_links.rds'))
stopifnot(identical(rec$record_id,p$record_id),
 identical(rec$old_status,old$status[match(p$pre_fullname_kl_firm_id,old$firm_id)]),
 identical(rec$status,l$status[match(p$firm_id,l$firm_id)]),
 identical(rec$entity_id,l$entity_id[match(p$firm_id,l$firm_id)]),
 identical(rec$old_entity_id,old$entity_id[match(p$pre_fullname_kl_firm_id,old$firm_id)]))
rows<-get('firm_year_link_status');mi<-match(rows$firm_id,l$firm_id)
stopifnot(identical(rows$record_id,p$record_id),identical(rows$firm_id,p$firm_id),identical(rows$year,p$year))
for(v in c('usable_link','final_reason','match_stage','selected_newgcid','reg_status_raw',
 'reg_approval_date','registry_shared')) {
 if(is.character(rows[[v]]))stopifnot(identical(as.character(rows[[v]]),as.character(l[[v]][mi])))
 else stopifnot(identical(as.numeric(rows[[v]]),as.numeric(l[[v]][mi])))
}
expected_coverage<-rbindlist(lapply(c('previous_name_date','fullname'),function(release) {
 z<-if(release=='fullname')l else old
 rbindlist(lapply(c('full_panel','incumbents'),function(scope) {
  zz<-if(scope=='full_panel')z else z[incumbent==TRUE]
  zz[,.(firms=.N,observations=sum(retained_rows)),by=status][,`:=`(scope=scope,release=release)]
 }))
}))
stopifnot(fsetequal(expected_coverage,get('coverage')),
 fsetequal(rec[,.(observations=.N),by=.(old_status,status)],get('observation_status_changes')),
 fsetequal(l[status!='matched',.(firms=.N,observations=sum(retained_rows)),by=.(status,final_reason)],
  get('reason_counts')))
# Explain lost old matches without inheriting or forcing the old assignment.
loss<-rec[old_status=='matched'&status!='matched']
loss<-merge(loss,p[,.(record_id,name_raw,org_raw,prov_name,city_name,county_name)],by='record_id')
loss[,org_key:=guarded_card_org(org_raw)]
own<-unique(merge(loss[org_key!='',.(record_id,old_entity_id,org_key)],org,
 by='org_key',allow.cartesian=TRUE)[old_entity_id==entity_id,record_id])
old_claim_path<-file.path(previous,'protected_code_claims.rds')
oldseal<-readRDS(file.path(previous,'matching_verified.rds'))
stopifnot(unname(tools::md5sum(old_claim_path))==unname(oldseal$artifact_md5[old_claim_path]))
oldclaims<-readRDS(old_claim_path)
loss[,`:=`(own_row_old_code=record_id%in%own,
 old_history_code_claim=paste(pre_fullname_kl_firm_id,old_entity_id)%in%
  paste(oldclaims$firm_id,oldclaims$entity_id),
 current_history_old_code_candidate=paste(firm_id,old_entity_id)%in%
  paste(expected$firm_id,expected$entity_id),
 final_reason=l$final_reason[match(firm_id,l$firm_id)],
 old_registry_name=entities$reg_name_raw[match(old_entity_id,entities$entity_id)])]
loss[,loss_case:=fcase(current_history_old_code_candidate,'current_code_claim_held_or_refined',
 old_history_code_claim,'old_history_code_witness_outside_new_history',
 default='old_name_or_location_route')]
stopifnot(!any(loss$status=='unmatched'&loss$current_history_old_code_candidate))
loss_summary<-loss[,.(observations=.N,histories=uniqueN(firm_id)),by=.(loss_case,status,final_reason)]
saveRDS(loss,file.path(out,'lost_match_review.rds'),compress=FALSE)
saveRDS(loss_summary,file.path(out,'lost_match_summary.rds'),compress=FALSE)
saveRDS(list(passed=TRUE,source_rows=nrow(p),histories=nrow(l),
 registry_entities=nrow(entities),candidate_claims_complete=TRUE,stage_replay_passed=TRUE,
 accepted_payloads_identical=TRUE,global_strong_reservations_passed=TRUE,
 code_md5=tools::md5sum('scripts/R/verify_fullname_card.R'),
 input_md5=tools::md5sum(old_claim_path),
 artifact_md5=tools::md5sum(file.path(out,c('lost_match_review.rds','lost_match_summary.rds'))),
 matching_receipt_md5=tools::md5sum(file.path(out,'matching_verified.rds'))),
 file.path(out,'independent_verified.rds'))
message('Independent guarded CARD source, replay, payload and global claim checks PASSED.')
