# scripts/lint.ps1
# Local wrapper around all linters in a single pwsh process (fast on Windows:
# nested pwsh starts cost about a second each). Equivalent to npm run lint.
#
#   pwsh -NoProfile -File scripts/lint.ps1

. (Join-Path $PSScriptRoot 'lint-guards.ps1') -FunctionsOnly

$failed = $false

$code = Invoke-LintCheck -Check js
if ($code -ne 0) { $failed = $true }

$code = Invoke-LintCheck -Check ts
if ($code -ne 0) { $failed = $true }

python -m ruff check . --exclude node_modules
$code = $LASTEXITCODE
if ($code -ne 0) { $failed = $true }

$code = Invoke-LintCheck -Check py
if ($code -ne 0) { $failed = $true }

$code = Invoke-LintCheck -Check ps
if ($code -ne 0) { $failed = $true }

npx prettier --check .
$code = $LASTEXITCODE
if ($code -ne 0) { $failed = $true }

if ($failed) {
    [Console]::Error.WriteLine('Lint failed.')
    exit 1
}

Write-Output 'All linters passed.'
exit 0
