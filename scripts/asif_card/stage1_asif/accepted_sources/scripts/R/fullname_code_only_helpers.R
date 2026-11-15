# Pure group checks for the user-authorized scoped full-name continuation rule.

#' Keep every same-name competitor in the complete source-year guard graph.
#' @param history One row per old complete history, with firm_id and year_mask.
#' @param pairs Full same-name pair graph, with scope_edge and pair_source_overlap.
#' @return Pair decisions, complete guard members and competition checks.
fullname_guard_groups<-function(history,pairs) {
 pairs<-data.table::copy(pairs)
 nodes<-sort(unique(c(pairs$firm_a,pairs$firm_b)))
 components<-registry_components(length(nodes),match(pairs$firm_a,nodes),match(pairs$firm_b,nodes))
 members<-history[match(nodes,firm_id)]
 members[,guard_group:=nodes[components]]
 checks<-members[,.(histories=.N,source_overlap={
  count<-integer(16L)
  for(mask in year_mask)count<-count+as.integer(as.logical(intToBits(as.integer(mask))))[1:16]
  any(count>1L)}),by=guard_group]
 pairs[,guard_group:=members$guard_group[match(firm_a,members$firm_id)]]
 pairs[checks,on='guard_group',guard_overlap:=i.source_overlap]
 pairs[,decision:='guard_only']
 pairs[scope_edge==TRUE,decision:=data.table::fcase(
  pair_source_overlap,'full_source_year_overlap',
  guard_overlap,'competing_complete_source_years',default='accepted_full_name')]
 list(pairs=pairs,members=members,checks=checks)
}
