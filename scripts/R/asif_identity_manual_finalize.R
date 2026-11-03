# Title: Finalize the reviewed manual/corroborated ASIF identity release
# Author: Jiaqi Liao / Codex, 2026-11-03
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite)})
set.seed(20261103)
root<-'output/asif_identity_manual_20261103'
v<-readRDS(file.path(root,'verification_passed.rds'))
seal<-readRDS(file.path(root,'decisions_verified.rds'))
b<-read_json(file.path(root,'build_verified.json'),simplifyVector=TRUE)
stopifnot(v$passed,seal$passed,b$passed,
  identical(v$decision_md5,tools::md5sum(names(v$decision_md5))),
  identical(v$code_md5,tools::md5sum(names(v$code_md5))))
native<-readLines(file.path(root,'stata_verify.log'),warn=FALSE)
stopifnot(any(grepl('^ALL MANUAL IDENTITY NATIVE CHECKS PASSED',native,useBytes=TRUE)))
report_path<-'quality_reports/asif_identity_manual_review.md'
report<-readLines(report_path,warn=FALSE,encoding='UTF-8')
score_line<-grep('^Score: [0-9]+/100',report,value=TRUE)
stopifnot(length(score_line)==1L,any(grepl('^Decision: APPROVED',report)),
  any(grepl('^Open critical/high findings: 0',report)))
score<-as.integer(sub('^Score: ([0-9]+)/100.*','\\1',score_line))
stopifnot(score>=80L)
review<-as.data.table(read_dta(file.path(root,'competing_SZ3_review.dta')))
expected<-readRDS(file.path(root,'competing_SZ3_review.rds'))
canon<-function(a) {
  a<-as.vector(a)
  if(is.numeric(a)||is.logical(a)) a<-as.double(a)
  if(is.character(a)) {a[is.na(a)]<-'';a<-sub(' +$','',a)}
  unname(a)
}
stopifnot(identical(names(review),names(expected)),nrow(review)==nrow(expected))
for(nm in names(review)) stopifnot(identical(canon(review[[nm]]),canon(expected[[nm]])))
before<-readRDS(file.path(root,'preservation_before.rds'))
stopifnot(identical(before,file.info(rownames(before))[,c('size','mtime'),drop=FALSE]))
s<-v$summary
fmt<-function(x) format(x,big.mark=',',scientific=FALSE,trim=TRUE)
text<-c('# Updated ASIF identities and SZ3 links','',
  paste0('Updated main: **',fmt(s$main_rows),' firm-years / ',fmt(s$main_firms),' firm IDs**.'),
  'File: ASIF1998_2013_main.dta. All 200 original fields are retained.',
  'The firm-ID field contains the corrected identities. All financial values are unchanged.',
  'Only the two organization-code corrections explicitly noted in the user do-file are applied.',
  'Available years remain 1998–2009 and 2011–2013; there is no 2010 source.','',
  '## Decisions applied','',
  paste0('- All **6,349** unique_candidate_review identities accepted; **',fmt(s$unique_6349_added),
    '** enter the main panel. The remaining **',fmt(s$unique_6349_linked-s$unique_6349_added),
    '** share a target firm-year with another accepted SZ3 record and remain separate pending a survivor decision.'),
  '- The exact Desktop Untitled.do is preserved as scripts/Stata/asif_identity_manual/Untitled_user_original.do.',
  '- Its 43 edited rows were replayed in native Stata and translated into stable source record IDs.',
  '- The five drop notes are set aside; their original records are retained. The two code notes set 183854737.',
  '- Mingyang: SZ10776678 is normalized to SZ10518404. Its extra SZ3 observation in 2009 remains separately reviewable because a main-panel row already occupies that firm-year.',
  '- Boge motor company retains SZ10810947; heat-exchanger records use SZ40000005. The SZ3 motor-company observation joins its motor-company history.',
  paste0('- Corroborated automatic merges: ',fmt(s$automatic_merge_ids),' IDs in ',
    fmt(s$automatic_merge_components),' components. Additional automatic splits: ',fmt(s$automatic_split_ids),'.'),
  paste0('- Total SZ3 records added, including previously supported links: ',fmt(s$sz3_added),'.'),'',
  '## Files for inspection','',
  '- identity_changes.dta: old/new IDs, stable record IDs, reason, original name/code, new code, and original physical row. Unchanged main records are omitted.',
  '- SZ3_linkage_updated.dta: all 73,848 SZ3 records, original status, accepted matched ID, decision basis, and whether its observation enters the panel.',
  '- firm_presence.dta: unique corrected firm-ID/year backbone with stable source record IDs.',
  paste0('- competing_SZ3_review.dta: ',fmt(v$competing_rows),' full original records in ',fmt(v$competing_groups),
    ' competing firm-year groups. matched_firm_id is already assigned. Fill retain_this_record with yes, no, or uncertain and explain in review_notes.'),
  '- SZ3_candidates_updated.dta: candidate IDs after the reviewed splits and mergers; this updates the existing candidate universe, not a new fuzzy search.',
  '- automatic_merge_edges.dta / automatic_merge_map.dta / automatic_merge_components.dta: witnesses, applied map and accepted/held component safeguards.',
  '- automatic_merge_edge_holds.dta: name/phone/county proposals held because valid establishment years conflict.',
  '- automatic_split_evidence.dta / automatic_split_map.dta: corroboration and record-level assignments.',
  paste0('- ASIF_manual_set_aside.dta: ',fmt(s$set_aside),' original records (manual exclusions and accepted same-year overlaps), retaining original raw IDs.'),
  paste0('- SZ3_unresolved.dta: ',fmt(s$unresolved),' source observations not appended, retaining original raw IDs. This includes unmatched cases, unresolved identities, and accepted identities with competing financial records.'),
  '- SZ3_remaining_review_index.dta: status/target index for records requiring inspection or separately retained as same-year overlaps.','',
  '## Automatic-rule limits','',
  'Merges require an exact usable code plus full name/county or phone/county, or an exact full name/phone/county pair without a valid establishment-year conflict. An entire connected component is held if it contains more than one usable code, multiple provinces, a province conflict, or overlapping main-panel years. Canonical ID is the earliest observed ID, breaking ties lexically.',
  'Additional splits require a contemporaneous SZ3 observation corroborating one historical entity while a distinct name/code, establishment year and phone identify the other entity in that same year. All records must be assignable to two code/name groups. Ordinary code or name changes alone do not trigger a split.',
  'Explicit user edits and named examples take priority. Original IDs and source locations remain in the reversible crosswalk.','',
  'Previous main panels, manual-review template, SZ3 releases, regressions and source files are unchanged.',
  'This is an identity/presence update; it does not redefine firm exits or rerun regressions.',
  paste0('Verified every output byte against authorized source edits, all main IDs/years, ',fmt(v$checks),
    ' independent checks, and native Stata 16/IC compatibility. Independent code-review score: ',score,'/100.'))
writeLines(text,file.path(root,'README.md'),useBytes=TRUE)
writeLines(text,'quality_reports/asif_identity_manual_delivery.md',useBytes=TRUE)
files<-c(list.files(root,pattern='\\.(rds|json|do)$',full.names=TRUE),
  file.path(root,c('README.md','stata_verify.log','manual_import.log')),
  'scripts/Stata/asif_identity_manual/Untitled_user_original.do',
  'scripts/Stata/asif_identity_manual/00_master.do',
  'scripts/Stata/asif_identity_manual/verify.do',
  paste0('scripts/R/asif_identity_manual_',c('inspect','decide','verify','finalize'),'.R'),
  'scripts/asif_identity_manual_build.py',report_path,
  'quality_reports/plans/2026-11-03_asif_manual_identity.md')
files<-setdiff(files,file.path(root,'delivery_verified.rds'))
saveRDS(list(passed=TRUE,summary=s,checks=v$checks,review_score=score,
  original_files_unchanged=TRUE,full_output_sha256=b$output_sha256,
  file_md5=tools::md5sum(files)),file.path(root,'delivery_verified.rds'))
message('Final identity release accepted: ',fmt(s$main_rows),' rows')
