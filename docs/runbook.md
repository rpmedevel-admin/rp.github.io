# Runbook - recurring failure modes and verification

Read this before changing CI, scripts or tooling configuration. Every item
below already failed once in this repository; AGENTS.md keeps only the
one-line versions of these rules.

## Failure modes

- Excluded folders vs whole-tree tools: izbor/ and .izbor/ are intentionally
  not in .gitignore, so git-based ignores do not protect them. Whole-tree
  writers once reformatted a file inside .izbor/. Protection is per tool:
  .prettierignore (Prettier), .rgignore (ripgrep/fd), ESLint ignores in
  eslint.config.mjs, extend-exclude in pyproject.toml (Ruff) plus the mypy
  exclude regex, directory skipping in scripts/lint-guards.ps1, and
  PSScriptAnalyzer scoped to scripts/. Never run whole-tree writers
  (for example prettier --write .) in this workspace; scope every write to
  explicit files. When adding a new tool, add it to this list in the same
  change.
- Shell quoting: inline pwsh -Command strings containing $ variables break
  under POSIX shells, which expand $ before pwsh starts (this broke CI
  lint). Logic belongs in .ps1 files invoked with -File. The same class of
  bug hit a nested pwsh -Command in manual tests ($? expanded by the outer
  shell). A query term starting with a dash also cannot be passed after
  pwsh -File -... --; invoke the script in-session with & instead.
- Native exit codes in PowerShell: capture $LASTEXITCODE immediately after
  a native executable. Piping its output through cmdlets such as
  Select-Object clears $LASTEXITCODE, which once produced a false
  Everything IPC error in scripts/search-everything.ps1.
- Empty scaffold guards: a linter run against zero files can error
  (ESLint: all files ignored). New lint entry points must guard on file
  presence, following scripts/lint-guards.ps1 -Check js|ts|py|ps.
- Line endings: .gitattributes forces eol=lf for all text files. Do not
  loosen it - CRLF checkouts on Windows break the Prettier format check
  (endOfLine is lf).
- CI-only assumptions: action existence, CodeQL expression syntax, and
  CodeQL empty-extraction failures only surface on GitHub. Actions are
  pinned to a commit SHA with a version comment, and the three CodeQL
  sub-actions (init, autobuild, analyze) must always move together -
  Dependabot is grouped accordingly in .github/dependabot.yml. Adding a
  CodeQL language with no source files in that language fails the run.
- Destructive GitHub operations: branch protection on main disables force
  pushes and branch deletion (required checks: lint, Analyze, smoke).
  Deleting/recreating a repo additionally needs the delete_repo token
  scope (gh auth refresh -h github.com -s delete_repo); pushing workflow
  changes over HTTPS needs the workflow scope.
- Verification environment: results from this workspace mislead when
  node_modules was deleted (npx fetches other versions and fails
  misleadingly) or when untracked izbor/ folders pollute whole-tree scans.

## Verification checklist

1. In a fresh clone of the pushed commit under Temp (never in this
   workspace): npm ci --no-audit --no-fund.
2. npm run lint under pwsh, and again under bash -lc 'npm run lint'.
3. pwsh -File scripts/test-search.ps1 and a scoped real search
   (scripts/search-everything.ps1 -CountOnly -Path <clone> ...).
4. Poll GitHub runs for the pushed SHA (lint, CodeQL, Pages) until success;
   on failure inspect gh run view <id> --log-failed (tail only) before
   declaring done.

## Token and speed notes

- Never read package-lock.json or full CI logs into context; use summaries
  (gh run list --json ..., git ls-files, counts).
- Search Everything: count first (-CountOnly), scope with -Path, and cap
  -MaxResults. Whole-disk unscoped queries return many irrelevant paths.
- The single-process lint wrapper (scripts/lint.ps1) avoids several nested
  pwsh startups, which cost about a second each on Windows.

## Machine-local settings (P2 notes, verified 2026-12-28)

- CodeQL cadence: .github/workflows/codeql.yml intentionally has no push
  trigger while the repo contains no application JavaScript/TypeScript
  source. Direct pushes skip CodeQL; pull requests and the weekly schedule
  still run it, and the required Analyze check stays in branch protection.
  Restore the push trigger in the same change that adds the first real
  JS/TS application source file (tooling config does not count).
- Defender: no exclusion for this repo. node_modules is deleted while idle
  and a warm-cache npm ci takes only a few seconds with Defender active.
  Only if installs repeatedly exceed about 20 seconds, an elevated pwsh may
  add -ExclusionPath for this repo's node_modules folder only (remove it
  again with Remove-MpPreference when no longer needed).
- Indexing on this Windows 11 machine: Windows Search (WSearch) is
  Stopped/Disabled and Everything is Running/Automatic - this is the
  intended state, Everything covers filename search. Recheck after major
  Windows updates with Get-Service WSearch,Everything; do not re-enable
  WSearch unless content search is explicitly wanted again.
