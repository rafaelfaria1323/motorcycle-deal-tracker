-- N.223: the weekly description check (N.55, Gemini) is removed: its
-- reports led to no rule fixes, and it was the project's only use of AI.
-- Its two samples go, and Gemini leaves the outside APIs' counts (N.101):
-- its rows, the service check and the admins' list.

drop function public.text_audit_sample(timestamptz, integer);
drop function public.unmatched_title_sample(timestamptz, integer);

delete from public.api_usage where service = 'gemini';

alter table public.api_usage
  drop constraint api_usage_service_check,
  add constraint api_usage_service_check
    check (service in ('api_ninjas', 'youtube'));

create or replace function public.api_usage()
returns table (
  service text,
  month_requests integer,
  last_month_requests integer,
  last_used_on date
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_month date := date_trunc('month', now() at time zone 'Europe/Lisbon')::date;
begin
  perform public.require_admin();
  return query
  select s.service,
         coalesce(sum(u.requests) filter (where u.day >= v_month), 0)::integer,
         coalesce(sum(u.requests) filter (
           where u.day >= v_month - interval '1 month' and u.day < v_month), 0)::integer,
         max(u.day)
  from unnest(array['api_ninjas', 'youtube']) s(service)
  left join public.api_usage u on u.service = s.service
  group by s.service
  order by s.service;
end;
$$;
