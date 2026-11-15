param(
 [ValidateSet('fixture_prepare','fixture_verify','main')][string]$Phase,
 [string]$WorkDirectory='output/asif9813_card_GY_current_20261114'
)
$ErrorActionPreference='Stop'
$taskRoot=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
$taskBase=Join-Path $taskRoot 'output\asif9813_card_GY_current_20261114'
$taskWork=(Resolve-Path -LiteralPath (Join-Path $taskRoot $WorkDirectory)).Path
if($taskWork -ne $taskBase -and -not $taskWork.StartsWith($taskBase+'\')){throw 'Validation path escaped new release'}
$taskSummaryPath=Join-Path $taskWork 'summary.json'
$taskSummary=Get-Content -LiteralPath $taskSummaryPath -Raw -Encoding UTF8 | ConvertFrom-Json
$taskExpected=[Collections.Generic.List[string]]::new()
$taskExpected.Add('local expected_n '+[string]$taskSummary.total_observations)
$taskExpected.Add('local expected_firms '+[string]$taskSummary.total_firms)
foreach($taskStatus in @('matched','ambiguous','unmatched')){
 $taskExpected.Add('local expected_'+$taskStatus+'_rows '+[string]$taskSummary.($taskStatus+'_observations'))
 $taskExpected.Add('local expected_'+$taskStatus+'_firms '+[string]$taskSummary.($taskStatus+'_firms'))
}
$taskExpected.Add('local expected_shared_entity_years '+[string]$taskSummary.shared_entity_years_allowed)
$taskExpectedPath=Join-Path $taskWork 'stata_expected.do'
$taskExpectedText=[string]::Join([Environment]::NewLine,$taskExpected)+[Environment]::NewLine
if(Test-Path -LiteralPath $taskExpectedPath){
 if([IO.File]::ReadAllText($taskExpectedPath) -ne $taskExpectedText){throw 'Native counts disagree with final summary'}
}else{
 [IO.File]::WriteAllText($taskExpectedPath,$taskExpectedText,[Text.UTF8Encoding]::new($false))
}
$taskReceipt=Join-Path $taskWork ('native_'+$Phase+'.json')
if(Test-Path -LiteralPath $taskReceipt){throw 'Native receipt already exists'}
$taskScript=Join-Path $taskRoot 'scripts\Stata\asif9813_card_GY_current\00_master.do'
$taskExe='D:\Stata16SE Win64\Stata\StataSE-64.exe'
$taskInvocation=Join-Path $taskWork ('native_'+$Phase+'.do')
$taskText='do "'+$taskScript.Replace('\','/')+'" "'+$taskRoot.Replace('\','/')+'" "'+$Phase+'" "'+$taskWork.Replace('\','/')+'"'+"`n"
[IO.File]::WriteAllText($taskInvocation,$taskText,[Text.UTF8Encoding]::new($false))
$taskBindings=[ordered]@{}
foreach($taskInput in @($taskScript,$PSCommandPath,$taskInvocation)){
 $taskBindings[$taskInput]=(Get-FileHash -LiteralPath $taskInput -Algorithm SHA256).Hash.ToLower()
}
$taskDataBindings=[ordered]@{}
$taskDataStamp=$null
if($Phase -eq 'main'){
 $taskProofPath=Join-Path $taskWork 'binary_verified.json'
 $taskProof=Get-Content -LiteralPath $taskProofPath -Raw -Encoding UTF8 | ConvertFrom-Json
 if(-not $taskProof.passed){throw 'Missing independent binary verification'}
 $taskData=Join-Path $taskRoot 'Data\ASIF9813_CARD_GY_current_20261114.partial.dta'
 $taskDataSha=(Get-FileHash -LiteralPath $taskData -Algorithm SHA256).Hash.ToLower()
 if($taskDataSha -ne $taskProof.output_sha256){throw 'Native input does not match verified dataset'}
 $taskDataBindings[$taskData]=$taskDataSha
 foreach($taskExtra in @($taskProofPath,$taskSummaryPath,(Join-Path $taskWork 'stata_expected.do'),(Join-Path $taskWork 'registry_source_years.dta'))){
  $taskDataBindings[$taskExtra]=(Get-FileHash -LiteralPath $taskExtra -Algorithm SHA256).Hash.ToLower()
 }
 $taskDataStamp=Get-Item -LiteralPath $taskData | Select-Object Length,LastWriteTimeUtc
}
$taskStarted=Get-Date
$taskProcess=Start-Process -FilePath $taskExe -ArgumentList ('/e do "'+$taskInvocation.Replace('\','/')+'"') -WorkingDirectory $taskRoot -WindowStyle Hidden -PassThru -Wait
$taskFinished=Get-Date
foreach($taskInput in $taskBindings.Keys){
 if((Get-FileHash -LiteralPath $taskInput -Algorithm SHA256).Hash.ToLower() -ne $taskBindings[$taskInput]){throw 'Native tested source changed'}
}
if($Phase -eq 'main'){
 $taskAfter=Get-Item -LiteralPath $taskData
 if($taskAfter.Length -ne $taskDataStamp.Length -or $taskAfter.LastWriteTimeUtc -ne $taskDataStamp.LastWriteTimeUtc){throw 'Native dataset changed during validation'}
 foreach($taskExtra in $taskDataBindings.Keys){
  if($taskExtra -ne $taskData -and (Get-FileHash -LiteralPath $taskExtra -Algorithm SHA256).Hash.ToLower() -ne $taskDataBindings[$taskExtra]){throw 'Native data dependency changed'}
 }
}
$taskLog=Join-Path $taskWork ('stata_'+$Phase+'.log')
$taskLogText=Get-Content -LiteralPath $taskLog -Raw
$taskPass=($taskProcess.ExitCode -eq 0) -and ((Get-Item -LiteralPath $taskLog).LastWriteTime -ge $taskStarted) -and ($taskLogText -match '(?m)^ASIF9813 CARD NATIVE VALIDATION PASSED\s*$') -and ($taskLogText -match '(?m)^\s*closed on:')
$taskResult=[ordered]@{passed=$taskPass;phase=$Phase;exit_code=$taskProcess.ExitCode;started=$taskStarted.ToString('o');finished=$taskFinished.ToString('o');input_sha256=$taskBindings;data_sha256=$taskDataBindings;log_sha256=(Get-FileHash -LiteralPath $taskLog -Algorithm SHA256).Hash.ToLower()}
[IO.File]::WriteAllText($taskReceipt,($taskResult|ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
if(-not $taskPass){throw 'Actual native validation failed'}
'Actual native validation PASSED: '+$Phase
