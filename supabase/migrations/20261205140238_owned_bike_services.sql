-- The service log of a bike of one's own (N.208). "A minha mota"'s
-- maintenance bars counted each job from the maker's schedule alone (the
-- next multiple of its interval), so a service done early or late, or a
-- set of tyres changed, never moved them; and the jobs that fall due by
-- time (the yearly service, brake fluid every two years, tyres at five
-- years old) were never shown to someone who rides little. Rafael asked
-- for the log and the time limits (2026-12-05).
--
-- One row per job done: which (`job`, the app's `MaintenanceKind` codes),
-- the day, and optionally the km, the cost, the workshop and a note. Each
-- bar then counts from the latest row of its job, or from the purchase.
-- Only the owner reads and writes them (the bike must be its own); a
-- phone number typed in the workshop or the note is removed on the way in
-- (`without_phone_numbers()`, as the listings' texts), so the table never
-- keeps anyone's.
create table public.owned_bike_services (
  id uuid primary key default gen_random_uuid(),
  bike_id uuid not null references public.owned_bikes (id) on delete cascade,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  job text not null,
  done_on date not null,
  km integer,
  cost numeric(8, 2),
  workshop text,
  note text,
  created_at timestamptz not null default now(),
  constraint owned_bike_services_job check (
    job in ('service', 'valve_check', 'brake_fluid', 'tyres', 'chain')
  ),
  constraint owned_bike_services_km check (km between 0 and 500000),
  constraint owned_bike_services_cost check (cost between 0 and 100000),
  constraint owned_bike_services_workshop check (char_length(workshop) <= 80),
  constraint owned_bike_services_note check (char_length(note) <= 500)
);

comment on table public.owned_bike_services is
  'The maintenance jobs done on a bike of one''s own (N.208).';

create index owned_bike_services_bike_id_idx
  on public.owned_bike_services (bike_id, done_on desc);
create index owned_bike_services_user_id_idx
  on public.owned_bike_services (user_id);

-- No phone numbers in what the owner types (N.208): blank text is none.
create function public.owned_bike_services_strip_phone_numbers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.workshop := nullif(btrim(public.without_phone_numbers(new.workshop)), '');
  new.note := nullif(btrim(public.without_phone_numbers(new.note)), '');
  return new;
end;
$$;

revoke all on function public.owned_bike_services_strip_phone_numbers()
  from public, anon, authenticated;

create trigger owned_bike_services_strip_phone_numbers
  before insert or update of workshop, note on public.owned_bike_services
  for each row execute function public.owned_bike_services_strip_phone_numbers();

alter table public.owned_bike_services enable row level security;

revoke all on public.owned_bike_services from public, anon, authenticated;
grant select, insert, update, delete on public.owned_bike_services to authenticated;

create policy "Accounts manage their own bikes' services"
  on public.owned_bike_services
  for all to authenticated
  using (
    user_id = (select auth.uid())
    and not coalesce(((select auth.jwt()) ->> 'is_anonymous')::boolean, true)
  )
  with check (
    user_id = (select auth.uid())
    and not coalesce(((select auth.jwt()) ->> 'is_anonymous')::boolean, true)
    and exists (
      select 1 from public.owned_bikes b
      where b.id = bike_id and b.user_id = (select auth.uid())
    )
  );
