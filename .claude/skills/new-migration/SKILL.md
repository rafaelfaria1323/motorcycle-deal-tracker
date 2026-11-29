---
name: new-migration
description: Add a Supabase migration the project's way, with its SQL test, schema.sql and the checks. Use whenever the work changes the database (a table, column, function, view, grant, RLS policy, pg_cron job or a rule in SQL), before writing the migration.
argument-hint: "<snake_case_name> [what it does]"
---

# New migration

Add one migration for: $ARGUMENTS

Read `docs/architecture/database.md` first (and `scoring.md` or `alerts.md`
when the change touches them). Never change, rename or delete a migration
already on `main`: it may be live. The PreToolUse guard (`tool/claude_guard.py`)
refuses those edits. Add a new file instead.

## 1. Name and version

- Name: `<14-digit version>_<lowercase_snake_name>.sql` in `supabase/migrations/`.
- Version: it must sort after every migration on `main` and on this branch.
  Find the latest with `ls supabase/migrations | tail -1` and
  `GIT_TERMINAL_PROMPT=0 git ls-tree --name-only origin/main supabase/migrations/ | tail -1`.
  Use the current UTC time (`date -u +%Y%m%d%H%M%S`) when it is later. Otherwise
  use the latest version plus one hour (`…HH0000`), as the recent files do.
- The sandbox has no `supabase` CLI. Write the file directly; by hand,
  `make db-new NAME=x` does the same.

## 2. The migration

Start with a comment that says what changes and why, with the step id
(`(N.123)`), in the style of the files around it. Then:

- **Functions**: `security definer`, `set search_path = ''`, every name fully
  qualified (`public.x`, `pg_catalog.now()` where needed). Follow them with
  `revoke all on function public.f(args) from public, anon, authenticated;`
  unless the app calls the function. If it does, grant `authenticated` only.
  Grant `anon` only for what the first page or the invite page reads
  (`session_only_functions_test.sql`). A function that reads many ads is
  never granted to `anon`.
- **Views**: `with (security_invoker = true)`.
- **Tables**: `alter table … enable row level security;`. anon and authenticated
  only `select` (default privileges). A table the app writes needs its own
  `grant`, with RLS policies limiting the rows. Otherwise
  `revoke all on public.t from public, anon, authenticated;` (no API access).
- **Every UPDATE and DELETE has a WHERE** (`where true` for all rows): pg-safeupdate.
- **Placeholder prices**: under 300 € (`minRealPrice`) is no price.
- `greatest`/`least` ignore nulls. Write that out when a null must win.
- **A changed description rule** (`description_signals`, `listing_extras` and
  their helpers) ends with
  `update public.listings set text_signals = null where <the affected rows>;`.
- **Schedules** go in pg_cron (`cron.schedule('<job-name>', '<cron>', $$…$$)`,
  with the same name to change one), never in the workflows.
- **Admin notice kinds**: replace `admin_notices_kind_check` with the full list.
- **Compatibility**: the collector runs from `main` on its own schedule, so the
  migration must work with the code on `main` before the merge. Add columns
  as nullable or with defaults, and keep old function signatures until the code moves.
- **Never store** private sellers' names or anyone's phone numbers.
- A new enum value can't be used in the file that adds it (one transaction per file).

## 3. The test

Add or extend `supabase/tests/<topic>_test.sql` whenever behaviour changes. Each
test is one `do $$ … $$;` block that fails by `assert`. It runs in a
transaction that is rolled back.

```sql
-- What the rule does, in a sentence (N.123).
do $$
declare
  v_result jsonb;
begin
  -- Rows the case needs, dated explicitly when their order matters
  -- (now() is fixed inside a transaction).
  v_result := public.the_function(...);
  assert v_result ->> 'x' = 'y', 'what should hold';
end $$;
```

- Act as a user with `set local test.uid = '<uuid>';` (and `test.jwt` for its claims).
- A table the app writes goes into `api_grants_test.sql`'s `v_allowed`
  (`'<table>:<privilege>'`), and a function that reads many ads into
  `session_only_functions_test.sql`'s list.
- A new pg_cron job: assert its row in `cron.job` (name and schedule).

## 4. Both sides of mirrored rules

If the change touches a rule written in both SQL and the app, change the app
in the same PR. These rules are collection hours, equipment or colour codes,
ISV bands, the placeholder price, the yearly mileage, photo hint codes and
districts. `app/test/database_mirror_test.dart` and `districts_test.dart`
compare them with `schema.sql`.

## 5. Checks

Run them in order and fix every failure:

1. `make db-test`: every migration and SQL test on the local Postgres.
2. `make schema`: rewrites `supabase/schema.sql`. Commit it.
3. `make sql-lint`: plpgsql_check, splinter, squawk (on the new migration),
   safeupdate and schema.sql up to date. Fix a splinter finding, or allow it in
   `supabase/lint_allow.txt` with the reason. For squawk, follow `.squawk.toml`.
4. `tool/check_migrations.sh origin/main HEAD` after committing: naming and order.
5. `make check` when the app or the collector changed too.

## 6. Docs, in the same PR

- `docs/architecture/database.md` (or the page the change belongs to).
- `docs/roadmap.status.md` and `docs/concept.status.md`.
- READMEs and `CLAUDE.md`, when what they say changes.
- Commit as `feat(database): <what> (<step id>)`.
