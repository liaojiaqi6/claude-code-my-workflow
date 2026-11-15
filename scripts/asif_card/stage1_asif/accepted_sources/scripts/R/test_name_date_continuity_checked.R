# Title: Negative fixtures for the corroborated continuity supplement
# Author: Jiaqi Liao / Codex, 2026-11-09
# Purpose: Test invalid names, unknown contacts and stale receipt rejection.
# Inputs: Pure checked helpers; no firm dataset is modified.
# Outputs: Fixture receipt bound to the exact helper and test source.
suppressPackageStartupMessages({library(stringi); library(jsonlite)})
set.seed(20261109)
invisible(Sys.setlocale('LC_CTYPE', '.UTF-8'))
source('scripts/R/guarded_identity_helpers.R', encoding='UTF-8')
source('scripts/R/name_date_continuity_checked_helpers.R', encoding='UTF-8')
out <- 'output/asif_name_date_continuity_checked_20261109'
bad <- c('未公开．', '未知··', '甲...', '123.456', '', 'NONE')
stopifnot(all(name_date_full_name(bad) == ''),
  name_date_full_name('北京韦氏．黛安娜化妆品有限公司') ==
    name_date_full_name('北京韦氏黛安娜化妆品有限公司'),
  name_date_full_name('甲乙公司(分厂)') != name_date_full_name('甲乙公司'),
  name_date_full_name('甲乙第一厂') != name_date_full_name('甲乙第十厂'),
  name_date_full_name('甲乙有限公司') != name_date_full_name('甲乙有限责任公司'))
stopifnot(guarded_phone('61261998', '') == '',
  guarded_phone('12345678', '010') == '',
  guarded_phone('61261998', '010') != '',
  guarded_address('北京市朝阳区') == '',
  name_date_year_conflict(c(1L, 2L, 1L)),
  !name_date_year_conflict(c(1L, 2L, 4L)))
path <- 'scripts/R/name_date_continuity_checked_helpers.R'
valid <- list(passed=TRUE, code_md5=tools::md5sum(path))
stopifnot(name_date_validate_screen(valid))
stale <- valid
stale$code_md5[] <- paste(rep('0', 32L), collapse='')
rejected <- inherits(try(name_date_validate_screen(stale), silent=TRUE), 'try-error')
stopifnot(rejected)
receipt <- list(passed=TRUE, invalid_names_rejected=TRUE, unknown_contacts_rejected=TRUE,
  stale_receipt_rejected=TRUE, branch_and_numerals_preserved=TRUE,
  code_md5=tools::md5sum(c('scripts/R/test_name_date_continuity_checked.R',
    'scripts/R/guarded_identity_helpers.R', path)))
saveRDS(receipt, file.path(out, 'fixtures_verified.rds'))
write_json(receipt, file.path(out, 'fixtures_verified.json'), pretty=TRUE, auto_unbox=TRUE)
message('Checked name/contact/overlap/stale-receipt fixtures PASSED.')
