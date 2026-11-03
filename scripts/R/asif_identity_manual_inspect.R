# Title: Inspect user-authored SZ3 decisions and named identity examples
# Author: Jiaqi Liao / Codex, 2026-11-03
# Inputs: native Stata edits, retained identity keys and current link decisions.
# Outputs: stable manual-edit table and complete retained affected histories.
suppressPackageStartupMessages({library(data.table); library(haven)})
set.seed(20261103)
setDTthreads(4L)
root <- 'output/asif_identity_manual_20261103'
parent <- 'output/asif_sz3_rematch_20261102'
e <- as.data.table(read_dta(file.path(root, 'manual_edits_only.dta')))
ref <- as.data.table(read_dta(file.path(root, 'sorted_reference.dta')))
stopifnot(!anyDuplicated(e$manual_line),
  all(e$record_id == ref$record_id[match(e$manual_line, ref$manual_line)]))
saveRDS(e, file.path(root, 'manual_edits.rds'))
print(e[, .(line = manual_line, record_id, role = row_role, year,
  old_id = 企业匹配唯一标识码, name = 企业名称,
  org = 组织机构代码, new_id = matched_firm_id, note = review_notes)], nrows = 100)
k <- readRDS(file.path(parent, 'matching_keys.rds'))
message('KEY FIELDS: ', paste(names(k), collapse = ', '))
ids <- unique(c(e[['企业匹配唯一标识码']], e$matched_firm_id, 'SZ10810947'))
example <- k[org %in% c('745675862', '730705934', '760540114') |
  grepl('博兴县名扬|博格思众', name)]
ids <- unique(c(ids, example$sid))
hist <- k[sid %in% ids]
saveRDS(hist, file.path(root, 'affected_identity_histories.rds'))
saveRDS(example, file.path(root, 'named_example_rows.rds'))
print(example[, intersect(c('record_id','sid','year','name','name_key','org','org_key',
  'province','county','rep','phone','estab_year','estab_month'), names(example)), with=FALSE], nrows=100)
