# scripts/lint.ps1
# Local wrapper around npm run lint so each language failure is visible.
#
#   pwsh -File scripts/lint.ps1

npm run lint

if ($LASTEXITCODE -ne 0) {
    Write-Error "Lint failed with exit code $LASTEXITCODE"
    exit 1
}

Write-Output "All linters passed."
