# Historical comparisons are reporting only; never positive identity evidence.
add_card_reporting <- function(result, old) {
 p<-result$asif_histories;links<-result$firm_registry_links
# Comparison is on identical source observations; old statuses are never inputs to decisions.
records<-p[,.(record_id,year,firm_id,pre_fullname_kl_firm_id)]
records[,`:=`(old_status=old$status[match(pre_fullname_kl_firm_id,old$firm_id)],
 old_entity_id=old$entity_id[match(pre_fullname_kl_firm_id,old$firm_id)],
 status=links$status[match(firm_id,links$firm_id)],entity_id=links$entity_id[match(firm_id,links$firm_id)])]
stopifnot(!anyNA(records$old_status),!anyNA(records$status))
row_changes<-records[,.(observations=.N),by=.(old_status,status)]
coverage<-rbindlist(list(count_registry_coverage(old,'previous_name_date'),
 count_registry_coverage(links,'fullname')))
rowlinks<-merge(records,links[,.(firm_id,usable_link,final_reason,match_stage,selected_newgcid,
 reg_status_raw,reg_approval_date,registry_shared)],by='firm_id');setorder(rowlinks,record_id)

 result$firm_year_link_status<-rowlinks
 result$record_status_crosswalk<-records
 result$observation_status_changes<-row_changes
 result$coverage<-coverage
 result$matched_firms<-links[status=='matched']
 result$ambiguous_firms<-links[status=='ambiguous']
 result$unmatched_firms<-links[status=='unmatched']
 result$incumbent_registry_links<-links[incumbent==TRUE]
 result$ambiguous_incumbents<-links[incumbent==TRUE&status=='ambiguous']
 result$unmatched_incumbents<-links[incumbent==TRUE&status=='unmatched']
 result$reason_counts<-links[status!='matched',.(firms=.N,observations=sum(retained_rows)),
   by=.(status,final_reason)]
 shared<-links[usable_link==TRUE,.(registry_histories=.N),by=entity_id]
summary<-list(total_firms=nrow(links),total_observations=sum(links$retained_rows),
 matched_firms=links[status=='matched',.N],matched_observations=links[status=='matched',sum(retained_rows)],
 ambiguous_firms=links[status=='ambiguous',.N],ambiguous_observations=links[status=='ambiguous',sum(retained_rows)],
 unmatched_firms=links[status=='unmatched',.N],unmatched_observations=links[status=='unmatched',sum(retained_rows)],
 shared_entities=nrow(shared[registry_histories>1L]),
 matched_row_gains=records[old_status!='matched'&status=='matched',.N],
 matched_row_losses=records[old_status=='matched'&status!='matched',.N],
 both_matched_endpoint_changed=records[old_status=='matched'&status=='matched'&
  old_entity_id!=entity_id,.N],regressions_rerun=FALSE)

 result$summary<-summary
 result
}
