# scripts/lint-guards.ps1
# Guarded lint entry points, kept in a script file so the commands work unchanged
# under both Windows shells and Linux/macOS shells (inline pwsh -Command "...$..."
# strings are expanded by POSIX shells before pwsh ever sees them).
#
#   pwsh -NoProfile -File scripts/lint-guards.ps1 -Check js
#   pwsh -NoProfile -File scripts/lint-guards.ps1 -Check ts
#   pwsh -NoProfile -File scripts/lint-guards.ps1 -Check py
#
# File discovery deliberately does not recurse into node_modules, izbor or .izbor.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('js', 'ts', 'py')]
    [string]$Check
)

$ErrorActionPreference = 'Stop'

$allFiles = @()
$allFiles += Get-ChildItem -File -ErrorAction SilentlyContinue
$skipDirs = @('node_modules', 'izbor', '.izbor', '.git')
foreach ($dir in (Get-ChildItem -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin $skipDirs })) {
    $allFiles += Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -ErrorAction SilentlyContinue
}

switch ($Check) {
    'js' {
        $files = @($allFiles | Where-Object {
            $_.Extension -in @('.js', '.mjs', '.cjs') -and $_.Name -ne 'eslint.config.mjs'
        })
        if ($files.Count -gt 0) {
            npx eslint . --ext .js --ext .mjs --ext .cjs --no-error-on-unmatched-pattern
            exit $LASTEXITCODE
        }
        exit 0
    }
    'ts' {
        $files = @($allFiles | Where-Object { $_.Extension -eq '.ts' })
        if ($files.Count -gt 0) {
            npx tsc --noEmit
            if ($LASTEXITCODE -ne 0) {
                exit $LASTEXITCODE
            }
        }
        npx eslint . --ext .ts --no-error-on-unmatched-pattern
        exit $LASTEXITCODE
    }
    'py' {
        $files = @($allFiles | Where-Object { $_.Extension -eq '.py' })
        if ($files.Count -gt 0) {
            python -m mypy .
            exit $LASTEXITCODE
        }
        exit 0
    }
}
