-- The weekly checks' findings reach the admins' devices (N.232). The score
-- check (N.61) and the spelling check (N.137) wrote their report only to
-- the GitHub run's summary, which nobody opened unless they remembered to.
-- Now each keeps an admin notice when it finds something to look at (the
-- estimates or bands off, good deals going faster than the collection,
-- misspelt rule words), pushed like the other warnings.

alter table public.admin_notices
  drop constraint admin_notices_kind_check,
  add constraint admin_notices_kind_check check (kind in (
    'collection_stopped', 'collection_resumed', 'github_token_refused',
    'github_token_expiring', 'listings_pruned', 'tax_tables',
    'database_growing', 'score_check', 'spelling_check'));
