-- Notification types (N.207). An account got every kind of notification
-- or none (the device's switch): Rafael asked for a section where each
-- kind can be turned on or off, since the alerts, the weekly summary, the
-- bike's monthly value, recalls, visit reminders and the admins' notices
-- all reach the same phone.
--
-- One owner-only row per account (Mais › "Notificações neste aparelho" ›
-- "Tipos de notificação"; none = everything on) lists the kinds turned
-- off, for all the account's devices. Only the push is left out: alerts
-- still appear in Alertas (the collector marks a muted alert notified
-- without a push, so turning it back on brings no backlog), and the
-- weekly summary is still kept for the app. Answers to what the person
-- asked for (a valuation, an ad check, a photo examination) and the test
-- notification always go. The kinds are the collector's
-- (`notificationKinds`) and the app's (`NotificationKind`).
create table public.notification_preferences (
  user_id uuid primary key default auth.uid()
    references auth.users (id) on delete cascade,
  muted text[] not null default '{}',
  updated_at timestamptz not null default now(),
  constraint notification_preferences_kinds check (
    muted <@ array[
      'new_listing', 'back_on_market', 'price_reduction', 'price_increase',
      'target_price_reached', 'excellent_opportunity', 'listing_removed',
      'weekly_summary', 'bike_value_month', 'recall', 'visit_reminder',
      'run_health', 'admin_notice'
    ]::text[]
  )
);

comment on table public.notification_preferences is
  'The kinds of notification each account turned off (N.207); none = all on.';

alter table public.notification_preferences enable row level security;

revoke all on public.notification_preferences from public, anon, authenticated;
grant select, insert, update on public.notification_preferences to authenticated;

create policy "Accounts manage their own notification types"
  on public.notification_preferences
  for all to authenticated
  using (
    user_id = (select auth.uid())
    and not coalesce(((select auth.jwt()) ->> 'is_anonymous')::boolean, true)
  )
  with check (
    user_id = (select auth.uid())
    and not coalesce(((select auth.jwt()) ->> 'is_anonymous')::boolean, true)
  );
