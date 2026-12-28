# scripts/test-search.ps1
# Smoke tests for scripts/search-everything.ps1 using a fake es.exe double,
# so no running Everything instance is required.
#   pwsh -NoProfile -File scripts/test-search.ps1

$ErrorActionPreference = 'Stop'

$searchScript = Join-Path $PSScriptRoot 'search-everything.ps1'
$pwshExe = (Get-Command pwsh -ErrorAction Stop).Source
$repoRoot = Split-Path -Parent $PSScriptRoot
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('search-smoke-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null

$insidePath = Join-Path (Join-Path $repoRoot 'izbor') 'inside.txt'
$insideJson = $insidePath.Replace('\', '\\')
$fakeTemplate = @'
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FakeArgs
)
$joined = $FakeArgs -join ' '
if ($joined -like '*get-everything-version*') {
    Write-Output '1.5.0.1424'
    exit 0
}
if ($joined -like '*get-result-count*') {
    Write-Output '2'
    exit 0
}
if ($joined -like '*emptycase*') {
    exit 0
}
if ($joined -like '*-json*') {
    Write-Output '[{"filename":"__INSIDE_JSON__"},{"filename":"C:\\repo\\outside.txt"}]'
    exit 0
}
Write-Output '__INSIDE_PLAIN__'
Write-Output 'C:\repo\outside.txt'
Write-Output '\\wsl.localhost\Ubuntu\home\user\outside-wsl.txt'
exit 0
'@
$fakeContent = $fakeTemplate.Replace('__INSIDE_PLAIN__', $insidePath).Replace('__INSIDE_JSON__', $insideJson)

$fakePath = Join-Path $tempRoot 'es-fake.ps1'
Set-Content -LiteralPath $fakePath -Value $fakeContent -Encoding utf8

function Invoke-SearchSmoke {
    param([string[]]$Arguments)

    $output = & $pwshExe -NoProfile -File $searchScript -EsPath $fakePath @Arguments 2>&1
    $code = $LASTEXITCODE
    return [PSCustomObject]@{ Output = @($output); Code = $code }
}

$failures = [System.Collections.Generic.List[string]]::new()

try {
    $plain = Invoke-SearchSmoke -Arguments @('needle')
    $plainText = $plain.Output -join [Environment]::NewLine
    if ($plain.Code -ne 0) { $failures.Add('plain: expected exit 0') }
    if ($plainText -notlike '*outside.txt*') { $failures.Add('plain: outside result missing') }
    if ($plainText -like '*inside.txt*') { $failures.Add('plain: izbor result not filtered') }

    $json = Invoke-SearchSmoke -Arguments @('-Json', 'needle')
    $jsonText = $json.Output -join [Environment]::NewLine
    $parsed = @()
    if ($json.Code -eq 0) {
        try { $parsed = @($jsonText | ConvertFrom-Json) } catch { $failures.Add('json: output did not parse') }
    }
    else {
        $failures.Add('json: expected exit 0')
    }
    if ($parsed.Count -ne 1) { $failures.Add('json: expected exactly 1 filtered result') }

    $dashCommand = "& '$searchScript' -EsPath '$fakePath' -MaxResults 2 -- -reindex"
    $dashOutput = & $pwshExe -NoProfile -Command $dashCommand 2>&1
    $dashCode = $LASTEXITCODE
    $dashText = @($dashOutput) -join [Environment]::NewLine
    if ($dashCode -ne 0) { $failures.Add('dash: expected exit 0') }
    if ($dashText -notlike '*outside.txt*') { $failures.Add('dash: term starting with dash was not searched') }

    $empty = Invoke-SearchSmoke -Arguments @('-Json', 'emptycase')
    $emptyText = ($empty.Output -join [Environment]::NewLine).Trim()
    if ($empty.Code -ne 0) { $failures.Add('empty: expected exit 0') }
    if ($emptyText -ne '[]') { $failures.Add('empty: expected [] for zero results in Json mode') }

    $count = Invoke-SearchSmoke -Arguments @('-CountOnly', 'needle')
    $countText = ($count.Output -join [Environment]::NewLine).Trim()
    if ($count.Code -ne 0) { $failures.Add('count: expected exit 0') }
    if ($countText -ne '2') { $failures.Add('count: expected 2') }

    $wsl = Invoke-SearchSmoke -Arguments @('-ExcludeWslPaths', 'needle')
    $wslText = $wsl.Output -join [Environment]::NewLine
    if ($wsl.Code -ne 0) { $failures.Add('wsl: expected exit 0') }
    if ($wslText -notlike '*outside.txt*') { $failures.Add('wsl: outside result missing') }
    if ($wslText -like '*\\wsl.localhost*') { $failures.Add('wsl: WSL result not filtered') }
}
finally {
    Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count -gt 0) {
    foreach ($failure in $failures) {
        [Console]::Error.WriteLine("FAIL: $failure")
    }
    exit 1
}

Write-Output 'Search smoke tests passed.'
exit 0
