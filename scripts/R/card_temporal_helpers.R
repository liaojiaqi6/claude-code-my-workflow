# Pure temporal reuse checks; ASIF identities are never merged here.

#' Evaluate full-year and known-code compatibility for each ordered history pair.
temporal_pair_check <- function(pairs,history,codes,entity_codes) {
  z <- unique(pairs[,.(firm_id,holder_id,entity_id)])
  z[,overlap:=bitwAnd(history$year_mask[match(firm_id,history$firm_id)],
    history$year_mask[match(holder_id,history$firm_id)])!=0L]
  flags <- logical(nrow(z))
  for(i in seq_len(nrow(z))) {
    a <- codes[[as.character(z$firm_id[i])]]
    b <- codes[[as.character(z$holder_id[i])]]
    registered <- entity_codes[[as.character(z$entity_id[i])]]
    flags[i] <- length(a)>0L && length(b)>0L &&
      !length(intersect(a,b)) && !all(union(a,b)%in%registered)
  }
  z[,code_conflict:=flags]
  z
}

#' Assess one complete stage simultaneously; preserve strong unresolved claims.
assess_temporal_stage <- function(cp,active,accepted,strong,entities,history,codes,entity_codes) {
  cp <- unique(cp[firm_id%in%active,.(firm_id,entity_id)])
  occupied <- unique(rbindlist(list(accepted[,.(firm_id,entity_id)],strong)))
  holders <- merge(cp,occupied,by='entity_id',allow.cartesian=TRUE,
    suffixes=c('','_holder'))[firm_id!=firm_id_holder,
      .(firm_id,holder_id=firm_id_holder,entity_id)]
  checks <- temporal_pair_check(holders,history,codes,entity_codes)
  bad <- unique(checks[overlap|code_conflict,.(firm_id,entity_id)])
  eligible <- cp[!bad,on=.(firm_id,entity_id)]
  counts <- eligible[,.(eligible_candidates=.N),by=firm_id]
  d <- merge(data.table(firm_id=active),counts,by='firm_id',all.x=TRUE)
  raw_n <- cp[,.(raw_candidates=.N),by=firm_id]
  d[raw_n,on='firm_id',raw_candidates:=i.raw_candidates]
  d[is.na(eligible_candidates),eligible_candidates:=0L]
  d[is.na(raw_candidates),raw_candidates:=0L]
  d[,entity_id:=NA_integer_]
  d[eligible[firm_id%in%d[eligible_candidates==1L,firm_id]],on='firm_id',entity_id:=i.entity_id]
  d[,result:=fcase(raw_candidates==0L,'no_candidate',eligible_candidates==0L,
    'blocked_by_existing_or_strong_history',eligible_candidates>1L,
    'multiple_temporally_eligible_entities',default='proposed')]
  d[result=='proposed'&entities$payload_ambiguous[match(entity_id,entities$entity_id)],
    result:='ambiguous_registry_payload']
  proposals <- d[result=='proposed',.(firm_id,entity_id)]
  siblings <- merge(proposals,proposals,by='entity_id',allow.cartesian=TRUE,
    suffixes=c('','_holder'))[firm_id<firm_id_holder,
      .(firm_id,holder_id=firm_id_holder,entity_id)]
  sibling_checks <- temporal_pair_check(siblings,history,codes,entity_codes)
  bad_ids <- unique(c(sibling_checks[overlap|code_conflict,firm_id],
    sibling_checks[overlap|code_conflict,holder_id]))
  d[firm_id%in%bad_ids,result:='conflicting_new_claimants']
  d[result=='proposed',result:='matched_temporal']
  list(decisions=d,accepted=d[result=='matched_temporal',.(firm_id,entity_id)],
    candidate_pairs=cp,holder_checks=checks,sibling_checks=sibling_checks)
}
