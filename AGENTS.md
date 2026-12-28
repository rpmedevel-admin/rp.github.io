# AGENTS.md

## Repo state

Fresh scaffold: no application source yet (index.html is a placeholder).
Lint/typecheck is configured for JavaScript, TypeScript, Python and PowerShell;
CI runs on push/PR to main. No test runner or build command exists; smoke tests
live in scripts/test-search.ps1.

## Shell, Code Mode, quoting

- Always use the latest installed PowerShell version (pwsh); never
  powershell.exe (Windows PowerShell 5.1) unless explicitly required.
- Whenever it makes sense, use Code Mode: batch independent calls into one
  execute script, and cap output (Select-Object -First, selective --json
  fields) to save time and tokens.
- Read docs/runbook.md before changing CI, scripts or tooling configuration.
- Never inline pwsh code with $ variables in npm scripts or shell strings:
  POSIX shells expand $ before pwsh runs. Logic lives in .ps1 files run with
  -File. Capture $LASTEXITCODE immediately after a native executable;
  pipelines through cmdlets clear it.

## Ignored folders

Completely ignore izbor/ and .izbor/: do not read, analyze, edit, delete or
commit anything inside them. They are intentionally not in .gitignore; tool
ignores protect them instead (.prettierignore, .rgignore, ESLint ignores,
Ruff/mypy excludes, lint-guards.ps1 directory skipping, PSScriptAnalyzer
-Path scripts, search result filter). Never run whole-tree writers
(prettier --write .) in this workspace; scope every write to explicit files.
izbor/ enters Git only on an explicit later instruction (review it first
then); .izbor/ never without an explicit instruction. Never git add -A:
stage an explicit whitelist and verify git status before committing.

## Lint

Run all: npm run lint (single-pwsh wrapper: pwsh -File scripts/lint.ps1).
Individual scripts: lint:js, lint:ts, lint:py, lint:ps, lint:format.
Full tool table and CI details: README.md. Pre-commit: .husky/pre-commit
runs lint-staged on changed files.

## Search Everything

Use scripts/search-everything.ps1 for filename/path searches, not raw
es.exe, unless the script fails - then report the failure. For repo searches
pass -Path <repo-root> and -MaxResults 20 or less; use -CountOnly to size a
result set before fetching paths. Everything 1.5 must run in the same
Windows session; new files may lag indexing - retry once. Smoke tests:
pwsh -File scripts/test-search.ps1.

## Verification (summary)

Verify in a fresh clone of the pushed commit under Temp (npm ci
--ignore-audit --no-fund, lint under pwsh and bash, smoke tests), then poll
the GitHub runs (lint, CodeQL, Pages) to success. Do not trust workspace
checks when node_modules was deleted. Details: docs/runbook.md.
