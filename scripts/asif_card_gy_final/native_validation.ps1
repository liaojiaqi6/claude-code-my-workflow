param(
 [string]$Config='config/asif_card_gy_final.json',
 [string]$Stata='D:/Stata16SE Win64/Stata/StataSE-64.exe'
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$configPath=if([IO.Path]::IsPathRooted($Config)){$Config}else{Join-Path $root $Config}
$c=Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
$run=Join-Path $root $c.run
$proof=Get-Content -LiteralPath (Join-Path $run 'binary_independently_verified.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if(-not $proof.passed){throw 'Independent binary verification is required before native readback'}
$accepted=Join-Path $run 'native_passed.json'
if(Test-Path -LiteralPath $accepted){throw 'Preserve the completed native verification'}
$attempt=1
do{
 $stem='native_readback_{0:d2}' -f $attempt
 $log=Join-Path $run ('native_assertions_{0:d2}.log' -f $attempt)
 $do=Join-Path $run ($stem+'.do')
 $batchLog=Join-Path $run ($stem+'.log')
 $receipt=Join-Path $run ($stem+'_verified.json')
 $occupied=@($log,$do,$batchLog,$receipt) | Where-Object {Test-Path -LiteralPath $_}
 $attempt++
}while($occupied.Count -gt 0)
$asif=(Join-Path $c.staging 'ASIF_final.dta.staging').Replace('\','/')
$card=(Join-Path $c.staging 'ASIF_CARD_final.dta.staging').Replace('\','/')
$lines=@(
 'clear all', 'set more off', 'capture log close _all',
 ('log using "'+$log.Replace('\','/')+'", text'),
 ('describe using "'+$asif+'"'),
 ('use source_record_id year 统计时间 firm_id_final manual_excluded overlap_preferred analysis_preferred using "'+$asif+'", clear'),
 'assert _N == 3977346', 'assert source_record_id == _n', 'isid source_record_id',
 'assert year == 统计时间', 'egen byte __final_tag = tag(firm_id_final)',
 'count if __final_tag', 'assert r(N) == 921430',
 'count if analysis_preferred == 1', 'assert r(N) == 3977312',
 'count if manual_excluded == 1', 'assert r(N) == 20',
 'count if overlap_preferred == 0', 'assert r(N) == 14',
 'keep if analysis_preferred == 1', 'isid firm_id_final year',
 ('describe using "'+$card+'"'),
 ('use source_record_id year 统计时间 firm_id_final analysis_preferred card_newgcid card_link_usable card_link_status card_manual_override card_date_available card_approval_date using "'+$card+'", clear'),
 'assert _N == 3977346', 'assert source_record_id == _n',
 'assert year == 统计时间',
 'confirm string variable card_newgcid',
 'count if card_link_usable == 1', 'assert r(N) == 3673398',
 'count if card_link_status == "unmatched"', 'assert r(N) == 303948',
 'count if card_manual_override == 1', 'assert r(N) == 104',
 'assert card_link_status == "matched" if card_link_usable == 1',
 'assert !missing(card_newgcid) if card_link_usable == 1',
 'assert card_date_available == 0 if missing(card_approval_date)',
 'keep if analysis_preferred == 1', 'isid firm_id_final year',
 'display "GY FINAL NATIVE READBACK PASSED"', 'log close', 'exit 0'
)
[IO.File]::WriteAllText($do,([string]::Join("`r`n",$lines)+"`r`n"),[Text.UTF8Encoding]::new($false))
$before=@{}
foreach($p in @($asif,$card)){$before[$p]=Get-Item -LiteralPath $p | Select-Object Length,LastWriteTimeUtc}
$start=Get-Date
$process=Start-Process -FilePath $Stata -ArgumentList ('/e do "'+$do.Replace('\','/')+'"') -WorkingDirectory $run -WindowStyle Hidden -Wait -PassThru
$content=Get-Content -LiteralPath $log -Raw -Encoding UTF8
$passed=($process.ExitCode -eq 0) -and ($content -match '(?m)^GY FINAL NATIVE READBACK PASSED\s*$') -and ($content -match 'closed on:')
foreach($p in @($asif,$card)){
 $after=Get-Item -LiteralPath $p
 if($after.Length -ne $before[$p].Length -or $after.LastWriteTimeUtc -ne $before[$p].LastWriteTimeUtc){throw 'Native readback changed an input binary'}
}
$result=[ordered]@{passed=$passed;exit_code=$process.ExitCode;start=$start.ToString('o');finish=(Get-Date).ToString('o');log_path=$log;do_path=$do;log_sha256=(Get-FileHash -LiteralPath $log -Algorithm SHA256).Hash.ToLower();do_sha256=(Get-FileHash -LiteralPath $do -Algorithm SHA256).Hash.ToLower();binary_proof_sha256=(Get-FileHash -LiteralPath (Join-Path $run 'binary_independently_verified.json') -Algorithm SHA256).Hash.ToLower();readback='All rows of identity/registry fields; complete variable metadata described; original business values independently byte-verified';matching_or_regressions_run=$false}
[IO.File]::WriteAllText($receipt,($result|ConvertTo-Json),[Text.UTF8Encoding]::new($false))
if(-not $passed){throw 'STOP: native Stata readback failed; no publication'}
Copy-Item -LiteralPath $receipt -Destination $accepted
Write-Output 'Native Stata readback passed on both complete staged datasets.'
