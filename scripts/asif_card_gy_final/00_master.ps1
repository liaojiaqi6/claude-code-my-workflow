param(
 [ValidateSet('plan','init','authenticate','metadata','verify-metadata','preflight','export','verify-binaries','native','publish','verify-preservation')][string]$Mode='plan',
 [switch]$Execute,
 [string]$Config='config/asif_card_gy_final.json',
 [string]$Python='C:/Users/liaoj/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe',
 [string]$Rscript='C:/Program Files/R/R-4.5.2/bin/x64/Rscript.exe'
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
if($Mode -eq 'plan'){
 Write-Output 'GY-only approved-decision replay: init -> authenticate -> metadata -> verify-metadata -> preflight -> export -> verify-binaries -> native -> publish -> verify-preservation'
 Write-Output 'No legacy matching, KL data, source deletion, or existing-release overwrite.'
 return
}
if(-not $Execute){throw 'Execution requires an approved run and -Execute.'}
$oldConfig=$env:GY_FINAL_CONFIG
$oldLibrary=$env:R_LIBS_USER
$oldLocale=$env:LC_ALL
Push-Location -LiteralPath $root
try{
 $env:GY_FINAL_CONFIG=(Resolve-Path -LiteralPath $Config).Path
 if($Mode -in @('metadata','export')){
  $settings=Get-Content -LiteralPath $env:GY_FINAL_CONFIG -Raw -Encoding UTF8 | ConvertFrom-Json
  $run=Join-Path $root $settings.run
  $source=if($Mode -eq 'metadata'){Join-Path $root 'scripts/R/assemble_gy_final_metadata.R'}else{Join-Path $PSScriptRoot 'binary.py'}
  $snapshot=Join-Path $run $(if($Mode -eq 'metadata'){'assembler_as_run.R'}else{'binary_as_run.py'})
  if(Test-Path -LiteralPath $snapshot){
   if((Get-FileHash -LiteralPath $snapshot -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash){throw 'Preserve the existing executed-source snapshot; source revision needs an explicit receipt.'}
  }else{Copy-Item -LiteralPath $source -Destination $snapshot}
 }
 if($Mode -eq 'metadata'){
  $env:R_LIBS_USER='C:/Users/liaoj/AppData/Local/R/win-library/4.5'
  $env:LC_ALL='C'
  & $Rscript scripts/R/assemble_gy_final_metadata.R
 }elseif($Mode -eq 'native'){
  & (Join-Path $PSScriptRoot 'native_validation.ps1') -Config $Config
 }else{
  & $Python -B (Join-Path $PSScriptRoot 'driver.py') $Mode
 }
 # The native PowerShell helper throws on failure; Start-Process does not set LASTEXITCODE.
 if($Mode -ne 'native' -and $LASTEXITCODE -ne 0){throw ('GY final phase failed: '+$Mode)}
}finally{
 $env:GY_FINAL_CONFIG=$oldConfig
 $env:R_LIBS_USER=$oldLibrary
 $env:LC_ALL=$oldLocale
 Pop-Location
}
