---
name: finish-step
description: Finish a step of the roadmap the project's way. Run the checks the changed files need, update the status files, READMEs, CLAUDE.md and docs/architecture/ in the same PR, run project-rules-reviewer, then commit as feat(scope) (step id), push and open the PR. Use when a step's work is done and ready for a PR.
argument-hint: "[step id, e.g. N.151]"
---

# Finish a step

Finish the current work as one step: $ARGUMENTS

Do these in order. Don't open the PR until each one is done, or until you
have said why it can't be.

## 1. What changed

```
GIT_TERMINAL_PROMPT=0 git fetch -q origin main
git status --short
git diff --name-only origin/main...HEAD
```

Include work that isn't committed yet. The branch must start from a fresh
`origin/main` (CLAUDE.md, "Flow"). If the PR it came from is already
merged, move the work onto a new start from `origin/main` first.

**Step id**: use the id given above. Otherwise take the next one:
`grep -o 'N\.[0-9]*' docs/roadmap.status.md | sort -t. -k2 -n | tail -1`, plus one.
Use the roadmap's own id when the work is one of its numbered steps (`11.1`,
`T.9`, `P.2`...), and Rafael's when he named one.

## 2. The checks the files need

Ask the same tool CI uses:

```
{ git diff --name-only origin/main...HEAD; git diff --name-only HEAD; git ls-files --others --exclude-standard; } | python3 tool/changed_areas.py
```

That covers committed, changed and new files alike.

Run what each area needs, and fix every failure before going on:

- **collector=true**: `make collector-check`, then `make collector-coverage`
  if `coverage` is installed (`dart pub global activate coverage`).
- **db=true** (CI's collector-db job): run these:
  - `tool/check_migrations.sh "$(git merge-base origin/main HEAD)" HEAD`
    (after committing)
  - `make lint-scripts`
  - `make collector-exe`
  - `make collector-lint`
  - `make tool-check`
  - `make duplication` (`npx`)
  - `make sql-lint` (which runs `make db-test`)

  After a migration, run `make schema` first and commit
  `supabase/schema.sql`.
- **app=true** with a change to how the app looks (a widget under
  `presentation/`, a page, a sheet, a theme or a UI string's layout): it
  must have been planned and checked with `/frontend-design` (CLAUDE.md,
  N.203). If it wasn't, run it now on the changed screens, apply what it
  finds, and say so in the roadmap entry ("reviewed with the
  frontend-design skill"). Skip only when the session lacks the plugin,
  and say so in the PR body.
- **app=true**: Flutter isn't in the sandbox and must not be downloaded.
  Test pure Dart logic with plain Dart on copies of the files (CLAUDE.md).
  The PR body says that `flutter analyze`, `flutter test`, `make dead-code`
  and the smoke run in CI only, and what Rafael should try in the app.
- **None true** (docs only): nothing to run.

Collector Dart files are formatted by the PostToolUse hook, and
`make collector-lint` confirms it.

## 3. The docs, in the same PR

CLAUDE.md requires these in the same PR as the work:

- **`docs/roadmap.status.md`**: a new entry above the latest, in the house
  form:
  `## ➕ <id> <short title> ✅`, then one italic paragraph `*...*`. The
  paragraph says who asked and when ("Rafael, 2026-11-29 (...)"), the
  problem, what changed (names in backticks), the tests, and
  "Done when: ...". Use ✅ only when done. A numbered roadmap step
  gets its existing heading ticked instead.
- **`docs/concept.status.md`**: one line `➕ ✅ <what Rafael gets, in plain
  words> (<id>).`, after the latest one, in id order.
- **`docs/architecture/<page>.md`**: the page the change belongs to
  (`app`, `database`, `pipeline`, `scoring`, `alerts`, `catalog`,
  `workflows`), kept true.
- **READMEs** (`README.md`, `app/README.md`, `collector/README.md`) and
  **`CLAUDE.md`**: when what they say changed (screens, commands,
  secrets, layout, pipeline, rules). CLAUDE.md holds the rules, and the pages
  hold the details.
- **`docs/sources.md`**: with any data-source decision. **`docs/hosting.md`**:
  with any secret or hosting change.
- A ticked backlog item (`code-quality.md`, `test-hardening.md`,
  `feature-review.md`, `bug-hunt.md`, `performance-hunt.md`,
  `paid-plans.md`) when the work closes one.

## 4. The review

Commit, then run the **`project-rules-reviewer`** subagent on the branch. Fix
what it lists under "Breaks a rule" and "Docs to update", and run the step 2
checks again for what you changed. Bring anything under "Needs Rafael" to
him and stop there, without opening the PR, when the PR depends on his
answer. Where the session has the plugins, also run `/code-review` for
collector, app or SQL logic, and `/security-review` for auth, invites, RLS,
grants, secrets, workflows or fetching (CLAUDE.md, "Claude Code: hooks,
skills and agents").

## 5. Commit, push, PR

- Commit messages: `feat(scope): what (id)`. Use `fix(...)`, `docs(...)` or
  `refactor(...)` when that is what it is. The scope is the part changed
  (`alerts`, `database`, `collector`, `valuation`, `tooling`...). Code,
  comments and commits are in English.
- Never commit saved pages, manifests, generated search lists, fetch state
  or `.env` files.
- Push with `git push -u origin <branch>`, retrying only network errors.
- Open the PR to `main`, with the title as the main commit and a body with:
  **What** (the change and why), **Tests** (each check run and its result, and
  what runs only in CI), and anything Rafael must do or decide.
- Rafael merges (CLAUDE.md, "Flow"). Merge yourself only when he asks for it
  in the conversation, and only once CI is green. Otherwise say the PR is
  ready and what CI will run.

## 6. Tell Rafael

In a few lines: the PR's link, what it does, the checks run and their results,
what is left to CI or to him (trying the app, a secret, a decision), and
anything the reviewer raised that is still open.
