-- "Depois da compra" (N.213): what to do on the day a bike is collected
-- and in the weeks after (insurance before riding it home, the
-- registration request signed by both, a note of the day, hour and km,
-- the papers and keys, the registration within 60 days, the IUC, a
-- first service). The app lists the points in "A minha mota"; an owned
-- bike keeps the keys of those done, so every device of the account sees
-- the same ticks. The owner writes them through the table's own grant and
-- policy ("Accounts manage their own bikes"); nothing else reads them.

alter table public.owned_bikes
  add column handover_done text[] not null default '{}',
  -- At most 20 keys, each a short lower-case word as the app writes them
  -- (the array's text quotes any element with another character).
  add constraint owned_bikes_handover_done
    check (cardinality(handover_done) <= 20
           and handover_done::text ~ '^\{([a-z_]{1,40}(,[a-z_]{1,40})*)?\}$');

comment on column public.owned_bikes.handover_done is
  'The keys of the "Depois da compra" points done (the app''s handoverChecklist, N.213).';
