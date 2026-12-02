# Compare DOI-bearing entries in references/dissertation.bib with Crossref and
# write references/crossref_check.csv. Entries without a DOI are listed as
# "no DOI" and need a manual source check.
$ErrorActionPreference = 'Stop'
$paper = Split-Path -Parent $PSScriptRoot
$bib = [System.IO.File]::ReadAllText((Join-Path $paper 'references\dissertation.bib'), [System.Text.Encoding]::UTF8)

function Get-Field($entry, $name) {
    $m = [regex]::Match($entry, "(?m)^\s*$name\s*=\s*\{(.*)\},?\s*$")
    if ($m.Success) { $m.Groups[1].Value } else { '' }
}
function Normalize($s) { ($s -replace '[{}\\]', '' -replace '[^\p{L}\p{N}]', '').ToLowerInvariant() }

$rows = foreach ($m in [regex]::Matches($bib, '@(\w+)\{([^,]+),[\s\S]*?\n\}')) {
    $entry = $m.Value
    $key = $m.Groups[2].Value
    $doi = Get-Field $entry 'doi'
    $row = [ordered]@{ key = $key; doi = $doi; status = ''; title_match = ''; year_bib = (Get-Field $entry 'year'); year_crossref = ''; volume_bib = (Get-Field $entry 'volume'); volume_crossref = ''; page_bib = (Get-Field $entry 'pages'); page_crossref = ''; crossref_title = '' }
    if (-not $doi) { $row.status = 'no DOI'; [pscustomobject]$row; continue }
    try {
        $r = Invoke-RestMethod -Uri ("https://api.crossref.org/works/" + [uri]::EscapeDataString($doi)) -Headers @{ 'User-Agent' = 'dissertation-bib-check (mailto:none@example.org)' } -TimeoutSec 30
        $w = $r.message
        $ct = ($w.title | Select-Object -First 1)
        $row.crossref_title = $ct
        $row.title_match = [string]((Normalize $ct) -eq (Normalize (Get-Field $entry 'title')))
        $parts = $w.'published-print'.'date-parts'
        if (-not $parts) { $parts = $w.issued.'date-parts' }
        $row.year_crossref = [string]$parts[0][0]
        $row.volume_crossref = [string]$w.volume
        $row.page_crossref = [string]$w.page
        if (-not $row.page_crossref) { $row.page_crossref = [string]$w.'article-number' }
        $row.status = 'checked'
    }
    catch { $row.status = 'lookup failed: ' + $_.Exception.Message }
    [pscustomobject]$row
    Start-Sleep -Milliseconds 150
}
$rows | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $paper 'references\crossref_check.csv')
$rows | Group-Object status | Select-Object Name, Count
