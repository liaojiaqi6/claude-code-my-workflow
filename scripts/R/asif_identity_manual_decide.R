# Title: Apply reviewed ASIF identities and conservative corroborated corrections
# Author: Jiaqi Liao / Codex, 2026-11-03
# Inputs: corrected main/SZ3 index, retained keys, witnesses, native user edits.
# Outputs: reversible record decisions, refreshed candidates and binary build plan.
suppressPackageStartupMessages({library(data.table); library(haven); library(jsonlite)})
set.seed(20261103)
setDTthreads(4L)
root <- 'output/asif_identity_manual_20261103'
parent <- 'output/asif_sz3_rematch_20261102'
original <- 'output/asif_append_sz3_20261031'
corrected <- 'output/asif_identity_dedup_20261101'
stopifnot(!file.exists(file.path(root, 'decisions_verified.rds')))
inputs <- file.path(parent, c('index.rds','matching_keys.rds',
  'SZ3_linkage_results.rds','SZ3_candidate_pairs.rds','all_candidate_witnesses.rds'))
input_hash <- tools::md5sum(inputs)
code_hash <- tools::md5sum('scripts/R/asif_identity_manual_decide.R')
index <- readRDS(inputs[1]); k <- readRDS(inputs[2])
links <- readRDS(inputs[3]); pairs <- readRDS(inputs[4]); w <- readRDS(inputs[5])
e <- readRDS(file.path(root,'manual_edits.rds'))
stopifnot(nrow(e)==43L, !anyDuplicated(e$record_id),
  identical(k$record_id,index$record_id))
protected_files <- c(unlist(lapply(c(parent,corrected),list.files,
  full.names=TRUE,recursive=TRUE)), file.path(original,'ASIF1998_2013_sz3.dta'),
  'output/asif_sz3_manual_review_20261103/SZ3_manual_review.dta',
  'C:/Users/liaoj/Desktop/Untitled.do')
saveRDS(file.info(protected_files)[,c('size','mtime'),drop=FALSE],
  file.path(root,'preservation_before.rds'))
d <- index[,.(record_id,year,source_row,is_sz3,partition_row,old_id=sid)]
d[,`:=`(new_id=old_id, new_org='', action=fifelse(is_sz3,'unresolved','main'),
  reason=fifelse(is_sz3,'pending_SZ3','unchanged_main'), manual_line=NA_integer_)]

# 1. Exact user decisions. Positional edits were already resolved in native Stata.
d[e,on='record_id',manual_line:=i.manual_line]
manual_ids <- e[matched_firm_id!='',.(record_id,new_id=matched_firm_id)]
d[manual_ids,on='record_id',`:=`(new_id=i.new_id,reason='user_do_file_ID')]
drop_ids <- e[review_notes=='drop it',record_id]
d[record_id %in% drop_ids,`:=`(action='set_aside',reason='user_do_file_drop')]
org_edits <- e[grepl('^replace 组织机构代码==[A-Z0-9]+$',review_notes),
  .(record_id,new_org=sub('^replace 组织机构代码==','',review_notes))]
stopifnot(nrow(org_edits)==2L,length(drop_ids)==5L)
d[org_edits,on='record_id',`:=`(new_org=i.new_org,reason='user_do_file_org')]
stopifnot(!any(grepl('^SZ4',k$sid)))

# Named examples: preserve the earliest main ID for each reviewed entity.
mingyang_ids <- c('SZ10518404','SZ10776678')
mingyang <- k[!is_sz3 & sid %in% mingyang_ids]
stopifnot(all(mingyang$org %in% c('','745675862')),
  all(grepl('博兴县名扬',mingyang$name)))
d[record_id %in% mingyang$record_id,`:=`(new_id='SZ10518404',reason='user_named_Mingyang_merge')]
boge <- k[!is_sz3 & sid=='SZ10810947']
heat <- boge[grepl('热交换器',name)]
motor <- boge[grepl('电机电器',name)]
stopifnot(nrow(heat)+nrow(motor)==nrow(boge),nrow(heat)>0L,nrow(motor)>0L,
  all(heat$org %in% c('','760540114')),all(motor$org=='730705934'))
d[record_id %in% heat$record_id,`:=`(new_id='SZ40000005',reason='user_named_Boge_split')]
protected_ids <- unique(c(e[['企业匹配唯一标识码']],e$matched_firm_id,mingyang_ids,'SZ10810947'))
protected_ids <- setdiff(protected_ids,'')
message('Applied exact user edits and named identity examples')

# 2. Conservative splits: contemporaneous source/main evidence, not code change alone.
# Do not change a main history used by a previously accepted/6349 batch link.
accepted_orig <- links[accepted_link | link_status=='unique_candidate_review',proposed_main_sid]
overlap_ids <- links[link_status=='sameyear_overlap_review',proposed_main_sid]
split_pool <- setdiff(overlap_ids,c(protected_ids,accepted_orig))
km <- merge(k[!is_sz3 & sid %in% split_pool],
  d[action=='main',.(record_id,new_id)],by='record_id')
two <- km[org_usable==TRUE,.(n_org=uniqueN(org)),by=sid][n_org==2L,sid]
sw <- w[main_sid %in% two & strong_witness & same_name &
  s_year==source_year & m_org_usable]
contemporary <- km[,.(main_sid=sid,source_year=year,c_record_id=record_id,
  c_org=org,c_org_ok=org_usable,c_name=name,c_county=county_key,c_province=province,
  c_phone=phone,c_phone_ok=phone_usable,c_estab=estab_year)]
sw <- merge(sw,contemporary,by=c('main_sid','source_year'),allow.cartesian=TRUE)
sw <- sw[c_org_ok & m_org!=c_org & m_name!=c_name &
  m_province==c_province & m_county_key==c_county &
  grepl('^[0-9]{6}$',c_county) & !grepl('00$',c_county) &
  m_phone_usable & c_phone_ok & m_phone!=c_phone &
  !is.na(m_estab_year) & !is.na(c_estab) &
  m_estab_year>=1800 & m_estab_year<=m_year &
  c_estab>=1800 & c_estab<=source_year & m_estab_year!=c_estab]
split_evidence <- unique(sw[,.(sz3_record_id=record_id,old_id=main_sid,
  witness_record_id=m_record_id,contemporary_record_id=c_record_id,
  org_a=m_org,org_b=c_org)])
split_map <- list(); split_holds <- list(); next_new_id <- 6L
for (id in sort(unique(split_evidence$old_id))) {
  h <- km[sid==id]
  name_org <- unique(h[org_usable==TRUE,.(name,org)])
  # A shared name across codes could be an ordinary registration-code change.
  if (any(name_org[,uniqueN(org),by=name]$V1>1L)) {
    split_holds[[id]] <- data.table(old_id=id,reason='name_shared_across_codes'); next
  }
  h[,group_org:=fifelse(org_usable,org,NA_character_)]
  name_org[,org_for_name:=org]
  h[org_usable==FALSE,group_org:=name_org$org_for_name[match(name,name_org$name)]]
  if (anyNA(h$group_org)) {
    split_holds[[id]] <- data.table(old_id=id,reason='unassignable_missing_code_row'); next
  }
  order_org <- h[,.(first_year=min(year)),by=group_org][order(first_year,group_org)]
  order_org[,assigned_id:=c(id,sprintf('SZ4%07d',next_new_id))]
  next_new_id <- next_new_id+1L
  h[order_org,on='group_org',assigned_id:=i.assigned_id]
  split_map[[id]] <- h[,.(record_id,old_id=sid,new_id=assigned_id,group_org)]
}
split_map <- rbindlist(split_map,fill=TRUE)
split_holds <- rbindlist(split_holds,fill=TRUE)
if (nrow(split_map)) d[split_map,on='record_id',`:=`(new_id=i.new_id,reason='corroborated_concurrent_split')]
message('Evaluated corroborated concurrent splits')

# 3. Merge existing candidate histories only with corroboration and no year collision.
candidate_old <- unique(pairs$main_sid)
mc <- merge(k[!is_sz3 & sid %in% candidate_old],
  d[action=='main',.(record_id,new_id,new_org)],by='record_id')
mc[new_org!='',org:=new_org]
# Manual identities retain priority; automatic splitting yields reviewed components.
mc <- mc[!sid %in% protected_ids]
route_rows <- list(
  mc[org_usable & name_usable & grepl('^[0-9]{6}$',county_key) & !grepl('00$',county_key),
    .(new_id,record_id,route='org_name_county',key=paste(org,province,county_key,name,sep='|'))],
  mc[org_usable & phone_usable & grepl('^[0-9]{6}$',county_key) & !grepl('00$',county_key),
    .(new_id,record_id,route='org_phone_county',key=paste(org,province,county_key,phone,sep='|'))],
  mc[name_usable & phone_usable & grepl('^[0-9]{6}$',county_key) & !grepl('00$',county_key),
    .(new_id,record_id,route='name_phone_county',key=paste(province,county_key,name,phone,sep='|'))])
rr <- rbindlist(route_rows)
rr <- rr[,if(uniqueN(new_id)>1L) .SD,by=.(route,key)]
edge_lists <- rr[,{
  u <- .SD[!duplicated(new_id)][order(new_id)]
  .(id_a=u$new_id[1L],id_b=u$new_id[-1L],
    witness_a=u$record_id[1L],witness_b=u$record_id[-1L])
},by=.(route,key)]
edges <- unique(edge_lists[,.(id_a,id_b,witness_a,witness_b,route)])
# Secondary name/phone evidence must not override a known establishment-year
# conflict. Exact usable-code routes remain subject to component safeguards.
edge_dates <- mc[,.(record_id,observed_year=year,established=estab_year)]
edges[edge_dates,on=.(witness_a=record_id),`:=`(year_a=i.observed_year,estab_a=i.established)]
edges[edge_dates,on=.(witness_b=record_id),`:=`(year_b=i.observed_year,estab_b=i.established)]
edges[,estab_conflict:=!is.na(estab_a) & !is.na(estab_b) &
  estab_a>=1800L & estab_a<=year_a & estab_b>=1800L & estab_b<=year_b & estab_a!=estab_b]
merge_edge_holds <- edges[route=='name_phone_county' & estab_conflict==TRUE]
edges <- edges[!(route=='name_phone_county' & estab_conflict==TRUE)]
# Union components are accepted only as a whole, avoiding order-dependent mergers.
nodes <- sort(unique(c(edges$id_a,edges$id_b)))
uf <- seq_along(nodes)
find_root <- function(i) { while(uf[i]!=i) i<-uf[i]; i }
if(nrow(edges)) for(j in seq_len(nrow(edges))) {
  a<-find_root(match(edges$id_a[j],nodes)); b<-find_root(match(edges$id_b[j],nodes))
  if(a!=b) uf[b]<-a
}
components <- data.table(new_id=nodes,component=vapply(seq_along(nodes),find_root,integer(1)))
mc[components,on='new_id',component:=i.component]
merge_review <- mc[!is.na(component),.(
  ids=uniqueN(new_id),valid_codes=uniqueN(org[org_usable]),
  year_collision=anyDuplicated(year)>0L,
  provinces=uniqueN(province[province!='']),
  province_problem=any(province_conflict)),by=component]
merge_review[,accepted:=valid_codes<=1L & provinces==1L & !province_problem & !year_collision]
merge_map <- list()
for(cmp in merge_review[accepted==TRUE,component]) {
  h <- mc[component==cmp]
  canon <- h[order(year,new_id),new_id][1L]
  merge_map[[as.character(cmp)]] <- unique(h[,.(old_component_id=new_id,
    new_id=canon,component=cmp)])
}
merge_map <- rbindlist(merge_map,fill=TRUE)
if(nrow(merge_map)) d[action=='main',new_id:=
  fcoalesce(merge_map$new_id[match(new_id,merge_map$old_component_id)],new_id)]
# Preserve provenance of automatic ID changes rather than labelling them unchanged.
d[!is_sz3 & new_id!=old_id & reason=='unchanged_main',reason:='corroborated_cross_ID_merge']
message('Evaluated automatic merges: ',merge_review[accepted==TRUE,.N],' accepted components')

# 4. Current candidate identities and explicit/previously supported SZ3 links.
mw <- merge(w,d[action=='main',.(m_record_id=record_id,current_id=new_id)],
  by='m_record_id')
current_pairs <- mw[,.(strong=any(strong_witness),
  best_witness=m_record_id[order(-strong_witness,-score,year_distance,-m_year,m_record_id)][1L]),
  by=.(record_id,current_id)]
main_presence <- d[action=='main',.(current_id=new_id,source_year=year)]
stopifnot(!anyDuplicated(main_presence))
current_pairs[links[,.(record_id,source_year=year)],on='record_id',source_year:=i.source_year]
current_pairs[,same_year:=FALSE]
current_pairs[main_presence,on=c('current_id','source_year'),same_year:=TRUE]
inventory <- current_pairs[,.(current_candidates=.N),by=record_id]
z <- links[,.(record_id,sz3_id=sz3_sid,year,old_status=link_status,
  n_candidates,proposed_main_sid,old_accepted=accepted_link)]
z[inventory,on='record_id',current_candidates:=i.current_candidates]
z[is.na(current_candidates),current_candidates:=0L]
z[,`:=`(matched_id='',decision_basis='',identity_accepted=FALSE)]
# Existing supported links remain approved. Their targets have not been auto split.
original_accept <- links[accepted_link==TRUE | link_status=='unique_candidate_review',
  .(record_id,target=proposed_main_sid,was_accepted=accepted_link)]
target_map <- unique(d[action=='main',.(old_id,new_id)])
target_map <- target_map[old_id %in% original_accept$target]
stopifnot(!anyDuplicated(target_map$old_id))
original_accept[,target:=target_map$new_id[match(target,target_map$old_id)]]
stopifnot(!anyNA(original_accept$target))
z[original_accept,on='record_id',`:=`(matched_id=i.target,identity_accepted=TRUE,
  decision_basis=fifelse(i.was_accepted,'previously_supported','user_accepts_6349_unique'))]
stopifnot(z[decision_basis=='user_accepts_6349_unique',.N]==6349L)
explicit <- e[row_role=='SZ3_source' & matched_firm_id!='',.(record_id,target=matched_firm_id)]
z[explicit,on='record_id',`:=`(matched_id=i.target,identity_accepted=TRUE,
  decision_basis='user_do_file_source')]
boge_source <- k[is_sz3 & name %in% motor$name & province=='P32',record_id]
stopifnot(identical(boge_source,2231605L))
z[record_id %in% boge_source,`:=`(matched_id='SZ10810947',identity_accepted=TRUE,
  decision_basis='user_named_Boge_source')]
# The split-triggering source belongs to the independently corroborated historical
# entity. Require all qualifying witness rows to identify one resulting component.
split_sources <- copy(split_evidence[old_id %in% split_map$old_id])
if(nrow(split_sources)) {
  split_sources[,target:=d$new_id[match(witness_record_id,d$record_id)]]
  split_targets <- split_sources[,if(uniqueN(target)==1L)
    .(target=target[1L]),by=.(record_id=sz3_record_id)]
  split_targets <- split_targets[!record_id %in% z[identity_accepted==TRUE,record_id]]
  alternatives <- merge(split_targets,current_pairs[strong==TRUE],by='record_id')
  split_targets <- split_targets[!record_id %in% alternatives[current_id!=target,record_id]]
  z[split_targets,on='record_id',`:=`(matched_id=i.target,identity_accepted=TRUE,
    decision_basis='corroborated_concurrent_source')]
}
# Newly unique, strongly corroborated cases can use the prior supported-link rule.
fresh <- current_pairs[inventory[current_candidates==1L],on='record_id'][strong==TRUE & !same_year]
fresh <- fresh[!record_id %in% z[identity_accepted==TRUE,record_id] & !record_id %in% drop_ids]
z[fresh,on='record_id',`:=`(matched_id=i.current_id,identity_accepted=TRUE,
  decision_basis='supported_after_identity_correction')]
# Named Mingyang identifies the entity, but its duplicate 2009 row needs a survivor decision.
ming_source <- k[is_sz3 & grepl('博兴县名扬',name) & province=='P37',record_id]
z[record_id %in% ming_source,`:=`(matched_id='SZ10518404',identity_accepted=TRUE,
  decision_basis='user_named_Mingyang_source')]
z[record_id %in% drop_ids,`:=`(matched_id='',identity_accepted=FALSE,
  decision_basis='user_do_file_drop')]
stopifnot(all(z[identity_accepted==TRUE,matched_id] %in% d[action=='main',new_id]))
z[,main_sameyear:=FALSE]
z[main_presence,on=.(matched_id=current_id,year=source_year),main_sameyear:=TRUE]
z[,competing_sources:=FALSE]
collisions <- z[identity_accepted & !main_sameyear, .N,by=.(matched_id,year)][N>1L]
z[collisions,on=c('matched_id','year'),competing_sources:=TRUE]
z[,included_in_main:=identity_accepted & !main_sameyear & !competing_sources]
z[,new_status:=fifelse(included_in_main,'matched_added',
  fifelse(decision_basis=='user_do_file_drop','user_set_aside',
  fifelse(identity_accepted & main_sameyear,'matched_sameyear_set_aside',
  fifelse(identity_accepted & competing_sources,'matched_competing_review',
  fifelse(current_candidates==0L,'no_current_candidate',
  fifelse(current_candidates>1L,'multiple_current_candidates_review','one_current_candidate_review'))))))]
d[z[included_in_main==TRUE],on='record_id',`:=`(new_id=i.matched_id,action='main',reason=i.decision_basis)]
d[z[new_status %in% c('matched_sameyear_set_aside','user_set_aside')],on='record_id',
  `:=`(action='set_aside',reason=i.new_status)]
# Keep all other SZ3 rows in their original form; the linkage table records proposed identities.
stopifnot(!anyDuplicated(d[action=='main',.(new_id,year)]),
  z[decision_basis=='user_accepts_6349_unique' & identity_accepted==TRUE,.N]==6349L,
  sum(d$action=='main')+sum(d$action=='set_aside')+sum(d$action=='unresolved')==nrow(index))
message('SZ3 identities assigned; exporting reversible decisions')

# 5. Export reversible decisions and complete build instructions.
objects <- list(decisions=d,updated_SZ3_links=z,current_candidate_pairs=current_pairs,
  automatic_split_evidence=split_evidence,automatic_split_map=split_map,
  automatic_split_holds=split_holds,automatic_merge_edges=edges,
  automatic_merge_edge_holds=merge_edge_holds,
  automatic_merge_components=merge_review,automatic_merge_map=merge_map)
for(nm in names(objects)) saveRDS(objects[[nm]],file.path(root,paste0(nm,'.rds')),compress=FALSE)
changed <- d[old_id!=new_id | new_org!='' | action=='set_aside']
changed <- merge(changed,k[,.(record_id,name,org,province,county_key)],by='record_id')
saveRDS(changed,file.path(root,'identity_changes.rds'))
write_dta(changed,file.path(root,'identity_changes.dta'),version=14)
write_dta(z,file.path(root,'SZ3_linkage_updated.dta'),version=14)
write_dta(current_pairs,file.path(root,'SZ3_candidates_updated.dta'),version=14)
presence <- d[action=='main',.(record_id,firm_id=new_id,year,is_sz3)]
saveRDS(presence,file.path(root,'firm_presence.rds'),compress=FALSE)
write_dta(presence,file.path(root,'firm_presence.dta'),version=14)
for(flag in c(FALSE,TRUE)) {
  segment <- d[is_sz3==flag][order(partition_row)]
  stopifnot(identical(segment$partition_row,seq_len(nrow(segment))))
  con<-file(file.path(root,if(flag)'sz3_actions.bin' else 'main_actions.bin'),'wb')
  writeBin(as.raw(match(segment$action,c('main','set_aside','unresolved'))),con);close(con)
}
mods <- d[action=='main' & (new_id!=old_id | new_org!=''),
  .(is_sz3,partition_row,record_id,old_id,new_id,new_org)]
cp<-readRDS(file.path(corrected,'delivery_verified.rds'))
op<-readRDS(file.path(original,'delivery_verified.rds'))
counts<-d[,.(rows=.N),by=action]
summary<-list(main_rows=d[action=='main',.N],main_firms=uniqueN(d[action=='main',new_id]),
  main_source_rows=d[!is_sz3 & action=='main',.N],sz3_added=d[is_sz3 & action=='main',.N],
  set_aside=d[action=='set_aside',.N],unresolved=d[action=='unresolved',.N],
  unique_6349_linked=z[decision_basis=='user_accepts_6349_unique' & identity_accepted==TRUE,.N],
  unique_6349_added=d[reason=='user_accepts_6349_unique' & action=='main',.N],
  automatic_split_ids=if(nrow(split_map)) uniqueN(split_map$old_id) else 0L,
  automatic_merge_components=merge_review[accepted==TRUE,.N],
  automatic_merge_ids=if(nrow(merge_map)) nrow(merge_map) else 0L,
  main_id_changes=d[!is_sz3 & action=='main' & old_id!=new_id,.N],
  organization_corrections=nrow(org_edits),manual_edit_rows=nrow(e))
saveRDS(summary,file.path(root,'summary.rds'))
write_json(list(main_path=file.path(corrected,'ASIF1998_2013_main.dta'),
  sz3_path=file.path(original,'ASIF1998_2013_sz3.dta'),
  main_sha256=unname(cp$full_output_sha256['main']),sz3_sha256=op$full_append_sha256$sz3,
  counts=counts,modifications=mods),file.path(root,'build_spec.json'),auto_unbox=TRUE,pretty=TRUE)
stopifnot(identical(input_hash,tools::md5sum(inputs)),identical(code_hash,tools::md5sum(names(code_hash))))
saveRDS(list(passed=TRUE,input_md5=input_hash,code_md5=code_hash,summary=summary,
  output_md5=tools::md5sum(file.path(root,c('decisions.rds','build_spec.json',
    'main_actions.bin','sz3_actions.bin','updated_SZ3_links.rds','current_candidate_pairs.rds')))),
  file.path(root,'decisions_verified.rds'))
print(summary);print(z[, .N,by=.(decision_basis,new_status)])
