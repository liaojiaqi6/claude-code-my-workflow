# Local-only OCR of the scanned national-standard appendix. Run with Windows PowerShell 5.
param([int]$FirstPage = 57, [int]$LastPage = 89, [switch]$CodeColumns)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -AssemblyName System.Drawing
$null = [Windows.Storage.StorageFile,Windows.Storage,ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType,Windows.Storage.Streams,ContentType=WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder,Windows.Graphics.Imaging,ContentType=WindowsRuntime]
$null = [Windows.Graphics.Imaging.SoftwareBitmap,Windows.Graphics.Imaging,ContentType=WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine,Windows.Foundation,ContentType=WindowsRuntime]
$null = [Windows.Media.Ocr.OcrResult,Windows.Foundation,ContentType=WindowsRuntime]
$null = [Windows.Globalization.Language,Windows.Globalization,ContentType=WindowsRuntime]
$industryAwaitMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.IsGenericMethodDefinition -and
    $_.GetParameters().Count -eq 1 -and $_.GetGenericArguments().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
} | Select-Object -First 1
function Wait-IndustryWinRT($Operation, [Type]$ResultType) {
    $industryTask = $industryAwaitMethod.MakeGenericMethod($ResultType).Invoke($null, @($Operation))
    $industryTask.Wait()
    return $industryTask.Result
}
$industryRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\Data\reference\industry_2002'))
$industryPdf = Join-Path $industryRoot 'gb4754_2002_standard_mirror.pdf'
$industryOcrDir = Join-Path $industryRoot 'ocr'
New-Item -ItemType Directory -Path $industryOcrDir -Force | Out-Null
$industryLanguageTag = if ($CodeColumns) { 'en-US' } else { 'zh-Hans-CN' }
$industryLanguage = New-Object Windows.Globalization.Language($industryLanguageTag)
$industryOcr = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($industryLanguage)
if ($null -eq $industryOcr) { throw 'Chinese OCR is not installed.' }
foreach ($industryPage in $FirstPage..$LastPage) {
    $industryPrefix = Join-Path $industryOcrDir ('page_{0:000}' -f $industryPage)
    if (-not $CodeColumns -and (Test-Path -LiteralPath ($industryPrefix + '.json'))) { continue }
    if (-not (Test-Path -LiteralPath ($industryPrefix + '.png'))) {
        & 'C:\texlive\2026\bin\windows\pdftoppm.exe' -f $industryPage -l $industryPage `
            -scale-to 3000 -png -singlefile $industryPdf $industryPrefix
        if ($LASTEXITCODE -ne 0) { throw 'PDF rendering failed.' }
    }
    $industryViews = @('full')
    if ($CodeColumns) { $industryViews = @('new', 'old') }
    foreach ($industryView in $industryViews) {
    $industryViewPrefix = $industryPrefix
    if ($CodeColumns) {
        $industryViewPrefix = $industryPrefix + '_v2_' + $industryView
        if (Test-Path -LiteralPath ($industryViewPrefix + '.json')) { continue }
        $industryImage = [System.Drawing.Bitmap]::FromFile($industryPrefix + '.png')
        try {
            $industryEvenPage = $industryPage % 2 -eq 0
            $industryStart = if ($industryView -eq 'new') {
                if ($industryEvenPage) { 0.11 } else { 0.07 }
            } else { if ($industryEvenPage) { 0.42 } else { 0.38 } }
            $industryWidth = if ($industryEvenPage) { 0.07 } else { 0.08 }
            $industryRect = New-Object System.Drawing.Rectangle(
                [int]($industryImage.Width * $industryStart), 0,
                [int]($industryImage.Width * $industryWidth), $industryImage.Height)
            $industryCrop = $industryImage.Clone($industryRect, $industryImage.PixelFormat)
            try { $industryCrop.Save($industryViewPrefix + '.png') }
            finally { $industryCrop.Dispose() }
        } finally { $industryImage.Dispose() }
    }
    $industryFile = Wait-IndustryWinRT ([Windows.Storage.StorageFile]::GetFileFromPathAsync(
        $industryViewPrefix + '.png')) ([Windows.Storage.StorageFile])
    $industryStream = Wait-IndustryWinRT ($industryFile.OpenReadAsync()) `
        ([Windows.Storage.Streams.IRandomAccessStreamWithContentType])
    try {
        $industryDecoder = Wait-IndustryWinRT ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync(
            $industryStream)) ([Windows.Graphics.Imaging.BitmapDecoder])
        $industryBitmap = Wait-IndustryWinRT ($industryDecoder.GetSoftwareBitmapAsync()) `
            ([Windows.Graphics.Imaging.SoftwareBitmap])
        try {
            $industryResult = Wait-IndustryWinRT ($industryOcr.RecognizeAsync($industryBitmap)) `
                ([Windows.Media.Ocr.OcrResult])
            $industryWords = @($industryResult.Lines | ForEach-Object {
                $_.Words | ForEach-Object {
                    [pscustomobject]@{text=$_.Text; x=$_.BoundingRect.X; y=$_.BoundingRect.Y;
                        width=$_.BoundingRect.Width; height=$_.BoundingRect.Height}
                }
            })
            [pscustomobject]@{page=$industryPage; width=$industryBitmap.PixelWidth;
                height=$industryBitmap.PixelHeight; text=$industryResult.Text; words=$industryWords} |
                ConvertTo-Json -Depth 5 | Set-Content -LiteralPath ($industryViewPrefix + '.json') -Encoding UTF8
            Write-Output ('OCR page ' + $industryPage + ' ' + $industryView + ': ' + $industryWords.Count + ' words')
        } finally { $industryBitmap.Dispose() }
    } finally { $industryStream.Dispose() }
    }
}
