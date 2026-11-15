param(
 [ValidateSet('validate','plan','stage1','stage2','all')][string]$Mode='validate',
 [switch]$ExecuteMatching,
 [switch]$HashData,
 [ValidateSet('before','after')][string]$Phase='after',
 [string]$RunDirectory,
 [string]$PanelIndex,
 [string]$Python='C:\Users\liaoj\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe',
 [string]$Rscript='C:\Program Files\R\R-4.5.2\bin\x64\Rscript.exe'
)
$ErrorActionPreference='Stop'
$taskRoot=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if($Mode -in @('stage1','stage2','all') -and -not $ExecuteMatching){
 throw 'Matching is expensive and requires separate approval plus -ExecuteMatching. Use -Mode plan.'
}
$taskArgs=@((Join-Path $PSScriptRoot 'driver.py'),$Mode,'--rscript',$Rscript,'--phase',$Phase)
if($ExecuteMatching){$taskArgs+='--execute-matching'}
if($HashData){$taskArgs+='--hash-data'}
if($RunDirectory){$taskArgs+=@('--run-directory',$RunDirectory)}
if($PanelIndex){$taskArgs+=@('--panel-index',$PanelIndex)}
& $Python @taskArgs
if($LASTEXITCODE -ne 0){throw 'ASIF/CARD master failed with exit code '+$LASTEXITCODE}
