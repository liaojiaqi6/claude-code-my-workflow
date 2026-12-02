# Build the dissertation PDF into Paper/build with XeLaTeX and BibTeX.
$ErrorActionPreference = 'Stop'
$paper = Split-Path -Parent $PSScriptRoot
$out = Join-Path $paper 'build'
New-Item -ItemType Directory -Force -Path $out | Out-Null
Push-Location $paper
try {
    $tex = @('-interaction=nonstopmode', '-halt-on-error', "-output-directory=$out", 'main.tex')
    xelatex @tex | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "xelatex pass 1 failed; see $out\main.log" }
    $env:BIBINPUTS = "$paper;$env:BIBINPUTS"
    Push-Location $out
    try { bibtex main } finally { Pop-Location }
    if ($LASTEXITCODE -gt 1) { throw "bibtex failed; see $out\main.blg" }
    foreach ($pass in 2, 3) {
        xelatex @tex | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "xelatex pass $pass failed; see $out\main.log" }
    }
    Write-Output "Built $out\main.pdf"
}
finally {
    Pop-Location
}
