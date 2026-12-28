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
- Smoke tests (no Everything needed, fake es.exe): pwsh -File scripts/test-search.ps1

## Recurring failure modes - do not reintroduce

These failures already happened in this repo; the guards below exist because of them.

- Excluded folders: izbor/ and .izbor/ are intentionally NOT in .gitignore, so
  git-based ignores do not protect them. Never run whole-tree writers
  (for example prettier --write .) in this workspace. Tool ignores protect them
  instead: .prettierignore, the ESLint ignore list, Ruff extend-exclude and the
  mypy exclude regex, scripts/lint-guards.ps1 directory skipping, and the
  search script result filter. Keep a new tool's config in sync with this list.
- Shell quoting: never put pwsh code with $ variables inline in npm scripts or
  shell strings - POSIX shells expand $ before pwsh runs (this broke CI lint).
  Put logic in .ps1 files and invoke them with -File. After running a native
  executable, capture $LASTEXITCODE immediately, before piping through cmdlets
  (pipelines clear it; this caused a false Everything IPC error).
- Empty scaffold: a linter run against zero files can error (ESLint: all files
  ignored). New lint entry points must guard on file presence, like
  scripts/lint-guards.ps1 -Check js|ts|py.
- Line endings: .gitattributes forces eol=lf for all text files. Do not loosen
  it - CRLF checkouts on Windows break the Prettier format check.
- CI-only assumptions: action existence, CodeQL expression syntax, and CodeQL
  empty-extraction failures only surface on GitHub. Actions are pinned to a
  commit SHA with a version comment. After any workflow change, push and poll
  gh run until lint, CodeQL and Pages conclusions are success; inspect failures
  with gh run view <id> --log-failed before declaring done.
- Destructive GitHub operations: branch protection on main disables force
  pushes and deletions. Deleting/recreating a repo additionally needs the
  delete_repo token scope (gh auth refresh -h github.com -s delete_repo);
  pushing workflow changes needs the workflow scope.
- Verification environment: do not trust results from this workspace when
  node_modules was deleted (npx then fetches other versions and fails
  misleadingly) or when untracked izbor/ folders pollute whole-tree scans.
  Verify in a fresh clone of the pushed commit under Temp: npm install there,
  run lint under both pwsh and bash, run scripts/test-search.ps1, then confirm
  the GitHub runs.
