# scripts/search-everything.ps1
# Search Everything (voidtools es.exe) wrapper for this repo.
#
# Examples:
#   pwsh -File scripts/search-everything.ps1 AGENTS.md
#   pwsh -File scripts/search-everything.ps1 ext:ps1 -Path C:\CodingProjects -MaxResults 20
#   pwsh -File scripts/search-everything.ps1 -Json -MaxResults 5 README.md
#
# Notes for agents and humans:
# - Requires Everything 1.5 running in the same Windows session and es.exe on PATH.
# - Every query term is passed to es.exe after a mandatory -- terminator, so a term
#   starting with - is searched literally instead of becoming a state-changing switch
#   (for example -reindex). Terms are sent as separate argv items; quote a phrase as
#   a single term in PowerShell.
# - Row limiting uses -viewport-count (never -n) so result counts are not capped.
# - Exit codes: 0 success (including zero results), 2 local setup error,
#   4 invalid query/option, 7 IPC error (retried once), 8 Everything not running
#   or wrong session, other codes are passed through from es.exe.
# - Results under this repo's izbor/ and .izbor/ folders are always filtered out.
# - Capture $LASTEXITCODE immediately after a native executable: piping its
#   output through cmdlets (for example Select-Object) clears $LASTEXITCODE.
# - Newly created files may lag Everything indexing; retry the search once.
# - -CountOnly prints the server-side result count (before local izbor/WSL
#   filtering); use it to size a search before fetching paths. -FilesOnly
#   restricts results to files. -ExcludeWslPaths drops \\wsl.localhost\ results.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string[]]$Query,

    [string]$Path,

    [ValidateRange(1, 10000)]
    [int]$MaxResults = 100,

    [string]$Sort,

    [switch]$Json,

    # Optional explicit path to es.exe (or a test double); defaults to es.exe on PATH.
    [string]$EsPath,

    [switch]$CountOnly,

    [switch]$FilesOnly,

    [switch]$ExcludeWslPaths
)

$ErrorActionPreference = 'Stop'

function Exit-WithError {
    param(
        [string]$Message,
        [int]$Code
    )
    [Console]::Error.WriteLine($Message)
    exit $Code
}

function Test-ExcludedPath {
    param([AllowEmptyString()][string]$Candidate)

    if ([string]::IsNullOrWhiteSpace($Candidate)) {
        return $false
    }
    if ($ExcludeWslPaths -and $Candidate.StartsWith('\\wsl.localhost\', [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }
    foreach ($prefix in $script:ExcludedPrefixes) {
        if ($Candidate.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    return $false
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$script:ExcludedPrefixes = @(
    ([System.IO.Path]::Combine($repoRoot, 'izbor') + [System.IO.Path]::DirectorySeparatorChar),
    ([System.IO.Path]::Combine($repoRoot, '.izbor') + [System.IO.Path]::DirectorySeparatorChar)
)

if (($Query -join ' ').Length -gt 4000) {
    Exit-WithError -Message 'Query is too long (maximum 4000 characters).' -Code 4
}

if ($EsPath) {
    if (-not (Test-Path -LiteralPath $EsPath -PathType Leaf)) {
        Exit-WithError -Message "es.exe not found at '$EsPath'." -Code 2
    }
    $esExe = (Resolve-Path -LiteralPath $EsPath).Path
}
else {
    $esCommand = Get-Command es.exe -ErrorAction SilentlyContinue
    if (-not $esCommand) {
        Exit-WithError -Message 'es.exe not found on PATH. Install voidtools ES (es.exe) and ensure Everything 1.5 is running in this session.' -Code 2
    }
    $esExe = $esCommand.Source
}

$everythingVersionOutput = & $esExe -get-everything-version 2>$null
$everythingVersionCode = $LASTEXITCODE
$everythingVersion = @($everythingVersionOutput | Select-Object -First 1)
if ($everythingVersionCode -ne 0 -or [string]::IsNullOrWhiteSpace([string]$everythingVersion)) {
    Exit-WithError -Message 'Everything is not reachable (IPC error). Start Everything 1.5 in the same Windows session, then retry.' -Code 8
}
if (([string]$everythingVersion).Trim() -notlike '1.5.*') {
    Exit-WithError -Message "Everything 1.5 is required; found version '$everythingVersion'." -Code 2
}

$esArgs = [System.Collections.Generic.List[string]]::new()
if ($CountOnly) {
    $esArgs.Add('-get-result-count')
    if ($FilesOnly) {
        $esArgs.Add('/a-d')
    }
    if ($Path) {
        $esArgs.Add('-path')
        $esArgs.Add($Path)
    }
}
else {
    if ($Json) {
        $esArgs.Add('-json')
    }
    $esArgs.Add('-viewport-count')
    $esArgs.Add([string]$MaxResults)
    if ($FilesOnly) {
        $esArgs.Add('/a-d')
    }
    if ($Path) {
        $esArgs.Add('-path')
        $esArgs.Add($Path)
    }
    if ($Sort) {
        $esArgs.Add('-sort')
        $esArgs.Add($Sort)
    }
}
$esArgs.Add('--')
foreach ($term in $Query) {
    $esArgs.Add($term)
}

$output = @()
$code = 0
for ($attempt = 0; $attempt -lt 2; $attempt++) {
    $output = @(& $esExe @esArgs 2>$null)
    $code = $LASTEXITCODE
    if ($code -ne 7) {
        break
    }
    if ($attempt -eq 0) {
        Start-Sleep -Milliseconds 250
    }
}

switch ($code) {
    0 { }
    4 {
        Exit-WithError -Message 'es.exe reported an invalid query or option (exit 4).' -Code 4
    }
    7 {
        Exit-WithError -Message 'es.exe IPC error (exit 7) after one retry. Ensure Everything 1.5 is running in the same session.' -Code 7
    }
    8 {
        Exit-WithError -Message 'Everything is not running or not reachable from this session (exit 8). Start Everything 1.5 in the same Windows session, then retry.' -Code 8
    }
    9 {
        $output = @()
    }
    default {
        if ($code -ne 0) {
            Exit-WithError -Message "es.exe failed with exit code $code." -Code $code
        }
    }
}

if ($CountOnly) {
    Write-Output (($output -join [Environment]::NewLine).Trim())
}
elseif ($Json) {
    $text = ($output -join [Environment]::NewLine).Trim()
    $items = @()
    if (-not [string]::IsNullOrWhiteSpace($text)) {
        $items = @($text | ConvertFrom-Json)
    }
    $filtered = @($items | Where-Object { -not (Test-ExcludedPath ([string]$_.filename)) })
    if ($filtered.Count -eq 0) {
        Write-Output '[]'
    }
    else {
        Write-Output (ConvertTo-Json -InputObject $filtered -Depth 5)
    }
}
else {
    foreach ($line in $output) {
        if (-not (Test-ExcludedPath ([string]$line))) {
            Write-Output $line
        }
    }
}

exit 0
