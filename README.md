# rp.github.com

Moja spletna stran.

## Setup

Install dependencies: npm ci --ignore-audit --no-fund

## Shell

Always use the latest installed PowerShell version (pwsh) for shell commands.
Use Code Mode whenever it makes sense (batch independent calls in one script).

## Lint / typecheck

Run all: npm run lint

| Language   | Command             | Tool             |
| ---------- | ------------------- | ---------------- |
| JavaScript | npm run lint:js     | eslint           |
| TypeScript | npm run lint:ts     | tsc + eslint     |
| Python     | npm run lint:py     | ruff + mypy      |
| PowerShell | npm run lint:ps     | PSScriptAnalyzer |
| Formatting | npm run lint:format | prettier         |

PowerShell wrapper: pwsh -File scripts/lint.ps1

CI: .github/workflows/lint.yml runs all checks on push/PR to main.
Pre-commit: .husky/pre-commit runs lint-staged before every commit.

## Search Everything

pwsh -File scripts/search-everything.ps1 <query terms> [-Path <scope>] [-MaxResults <n>] [-Sort <sort>] [-Json]

Requires Everything 1.5 running in the same Windows session, with es.exe on PATH.
Smoke tests without a running Everything instance: pwsh -File scripts/test-search.ps1
This repository serves as a GitHub Pages site built from the root of main.
Development failure modes and verification checklist: docs/runbook.md.
