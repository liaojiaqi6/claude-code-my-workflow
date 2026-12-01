# Read the official legacy Word reference with macros disabled and preserve it.
# The downloaded source is never saved; only a separate DOCX conversion is made.
$ErrorActionPreference = 'Stop'
$industrySource = Join-Path $PSScriptRoot '..\Data\reference\industry_2002\gb4754_2002_beijing.doc'
$industryTarget = Join-Path $PSScriptRoot '..\Data\reference\industry_2002\gb4754_2002_beijing.docx'
$industrySource = (Resolve-Path -LiteralPath $industrySource).Path
$industryTarget = [System.IO.Path]::GetFullPath($industryTarget)
if (Test-Path -LiteralPath $industryTarget) { throw 'Converted reference already exists.' }
$industrySourceHash = (Get-FileHash -LiteralPath $industrySource -Algorithm SHA256).Hash
$industryWord = $null
$industryDocument = $null
try {
    $industryWord = New-Object -ComObject Word.Application
    $industryWord.Visible = $false
    $industryWord.DisplayAlerts = 0
    $industryWord.AutomationSecurity = 3
    $industryWord.Options.UpdateLinksAtOpen = $false
    $industryDocument = $industryWord.Documents.Open($industrySource, $false, $true, $false)
    $industryDocument.SaveAs2($industryTarget, 12)
    Write-Output ('Tables: ' + $industryDocument.Tables.Count)
    Write-Output ('Characters: ' + $industryDocument.Characters.Count)
} finally {
    if ($null -ne $industryDocument) { $industryDocument.Close(0) }
    if ($null -ne $industryWord) { $industryWord.Quit(0) }
}
if ((Get-FileHash -LiteralPath $industrySource -Algorithm SHA256).Hash -ne $industrySourceHash) {
    throw 'Original standard changed unexpectedly.'
}
Get-Item -LiteralPath $industryTarget | Select-Object FullName, Length
