# AGENTS.md

## Repo state

Fresh scaffold: no application source code yet (index.html is a placeholder).
Lint/typecheck is configured for JavaScript, TypeScript, Python and PowerShell;
CI runs on push/PR to main. Do not assume a test runner or build command - none exist yet.

## Shell and Code Mode

- Always use the latest installed PowerShell version (pwsh) for shell commands.
  Never use powershell.exe (Windows PowerShell 5.1) unless explicitly required.
- Whenever it makes sense, use Code Mode: batch independent calls into one
  execute script instead of many one-by-one shell calls.

## Ignored folders

- Completely ignore the izbor/ and .izbor/ folders: do not read, analyze, edit,
  delete or commit anything inside them.
- izbor/ is intentionally not in .gitignore and must not be added to Git now.
  Include it in Git only on an explicit later instruction from the user
  (review its contents first at that time). Never add .izbor/ without an
  explicit instruction.
- Never use git add -A in this repo. Stage files with an explicit whitelist
  and verify git status before committing.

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

CI: .github/workflows/lint.yml runs all checks on push/PR.
Pre-commit: .husky/pre-commit runs lint-staged (prettier + eslint + ruff on changed files) before every commit.

## Search Everything

- To find files by name or path on this machine, use
  scripts/search-everything.ps1, not raw es.exe, unless the script fails -
  then report the failure instead of silently falling back.
- Everything 1.5 must be running in the same Windows session (es.exe on PATH).
- New files may lag indexing; retry the search once.
- Results inside this repo's izbor/ and .izbor/ folders are filtered out by the script.
