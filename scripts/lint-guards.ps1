# scripts/lint-guards.ps1
# Guarded lint entry points, kept in a script file so the commands work unchanged
# under both Windows shells and Linux/macOS shells (inline pwsh -Command "...$..."
# strings are expanded by POSIX shells before pwsh ever sees them).
#
#   pwsh -NoProfile -File scripts/lint-guards.ps1 -Check js|ts|py|ps|all
#   . scripts/lint-guards.ps1 -FunctionsOnly   (dot-source from scripts/lint.ps1)
#
# File discovery deliberately does not recurse into node_modules, izbor or .izbor.
# Native exit codes are captured immediately (piping through cmdlets clears
# $LASTEXITCODE) and native output is re-emitted to the console so function
# return values stay clean integers when dot-sourced.

[CmdletBinding()]
param(
    [ValidateSet('js', 'ts', 'py', 'ps', 'all')]
    [string]$Check = 'js',

    [switch]$FunctionsOnly
)

$script:RepoRoot = Split-Path -Parent $PSScriptRoot

function Get-LintCandidateFiles {
    $files = @()
    $files += Get-ChildItem -LiteralPath $script:RepoRoot -File -ErrorAction SilentlyContinue
    $skipDirs = @('node_modules', 'izbor', '.izbor', '.git')
    foreach ($dir in (Get-ChildItem -LiteralPath $script:RepoRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin $skipDirs })) {
        $files += Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -ErrorAction SilentlyContinue
    }
    return $files
}

function Invoke-JsCheck {
    $files = @(Get-LintCandidateFiles | Where-Object {
        $_.Extension -in @('.js', '.mjs', '.cjs') -and $_.Name -ne 'eslint.config.mjs'
    })
    if ($files.Count -eq 0) {
        return 0
    }
    $nativeOutput = & npx eslint . --ext .js --ext .mjs --ext .cjs --no-error-on-unmatched-pattern 2>&1
    $code = $LASTEXITCODE
    if ($nativeOutput) {
        [Console]::WriteLine(($nativeOutput -join [Environment]::NewLine))
    }
    return $code
}

function Invoke-TsCheck {
    $files = @(Get-LintCandidateFiles | Where-Object { $_.Extension -eq '.ts' })
    if ($files.Count -gt 0) {
        $nativeOutput = & npx tsc --noEmit 2>&1
        $code = $LASTEXITCODE
        if ($nativeOutput) {
            [Console]::WriteLine(($nativeOutput -join [Environment]::NewLine))
        }
        if ($code -ne 0) {
            return $code
        }
    }
    $nativeOutput = & npx eslint . --ext .ts --no-error-on-unmatched-pattern 2>&1
    $code = $LASTEXITCODE
    if ($nativeOutput) {
        [Console]::WriteLine(($nativeOutput -join [Environment]::NewLine))
    }
    return $code
}

function Invoke-PyCheck {
    $files = @(Get-LintCandidateFiles | Where-Object { $_.Extension -eq '.py' })
    if ($files.Count -eq 0) {
        return 0
    }
    $nativeOutput = & python -m mypy . 2>&1
    $code = $LASTEXITCODE
    if ($nativeOutput) {
        [Console]::WriteLine(($nativeOutput -join [Environment]::NewLine))
    }
    return $code
}

function Invoke-PsCheck {
    $settings = Join-Path $script:RepoRoot 'PSScriptAnalyzerSettings.psd1'
    $scriptsDir = Join-Path $script:RepoRoot 'scripts'
    $findings = @(Invoke-ScriptAnalyzer -Path $scriptsDir -Recurse -Settings $settings -Severity Error)
    if ($findings.Count -gt 0) {
        [Console]::WriteLine(($findings | Format-Table Path, RuleName, Severity, Line, Message -AutoSize | Out-String -Width 220))
        return 1
    }
    return 0
}

function Invoke-LintCheck {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('js', 'ts', 'py', 'ps', 'all')]
        [string]$Check
    )

    switch ($Check) {
        'js' { return (Invoke-JsCheck) }
        'ts' { return (Invoke-TsCheck) }
        'py' { return (Invoke-PyCheck) }
        'ps' { return (Invoke-PsCheck) }
        'all' {
            $failed = $false
            if ((Invoke-JsCheck) -ne 0) { $failed = $true }
            if ((Invoke-TsCheck) -ne 0) { $failed = $true }
            if ((Invoke-PyCheck) -ne 0) { $failed = $true }
            if ((Invoke-PsCheck) -ne 0) { $failed = $true }
            if ($failed) { return 1 }
            return 0
        }
    }
}

if (-not $FunctionsOnly) {
    exit (Invoke-LintCheck -Check $Check)
}
