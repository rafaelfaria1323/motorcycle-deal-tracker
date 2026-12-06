-- Anyone can delete their own account (N.209): until now only an admin
-- could remove one (remove_account), and never their own. GDPR gives
-- every person the right to have their data erased, and people join
-- through invites, so the app offers it in Conta.
--
-- Both ways now go through erase_account(): Auth deletes the user (its
-- rows in public go with it, every table's user_id cascades), and the
-- collection drops at once the models only that person followed. The
-- last admin cannot leave: someone must still be able to invite and run
-- the app.

create function public.erase_account(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status  integer;
  v_models  uuid[];
  v_model   uuid;
begin
  select coalesce(array_agg(m.motorcycle_id), '{}') into v_models
  from public.user_models m where m.user_id = p_user and m.tracked;

  select r.status into v_status
  from public.auth_admin_request('DELETE', '/admin/users/' || p_user) r;
  if v_status not between 200 and 299 and v_status <> 404 then
    raise exception 'Supabase Auth answered %', v_status using errcode = '58000';
  end if;

  -- Auth deletes the user in its own transaction; drop what is ours now
  -- too, so the collection follows at once.
  delete from public.user_models where user_id = p_user;
  update public.workflow_starts set started_by = null where started_by = p_user;
  foreach v_model in array v_models loop
    perform public.refresh_collected_model(v_model);
  end loop;
end;
$$;

revoke all on function public.erase_account(uuid) from public, anon, authenticated;

create or replace function public.remove_account(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.require_admin();
  if p_user = auth.uid() then
    raise exception 'You cannot remove your own account' using errcode = '22023';
  end if;
  if not exists (select 1 from auth.users u
                 where u.id = p_user and not coalesce(u.is_anonymous, false)) then
    raise exception 'Unknown account %', p_user using errcode = 'P0002';
  end if;
  perform public.erase_account(p_user);
end;
$$;

-- The signed-in person's own account, with everything in it. Refused for
-- anonymous visitors and for the only admin left.
create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
begin
  perform public.require_account();
  -- One deletion at a time, so two admins can't both leave at once.
  perform 1 from public.app_admins for update;
  if public.is_admin() and not exists (
       select 1 from public.app_admins a
       join auth.users u on u.id = a.user_id
       where a.user_id <> v_user) then
    raise exception 'The only admin cannot delete their account'
      using errcode = '22023';
  end if;
  perform public.erase_account(v_user);
end;
$$;

revoke all on function public.delete_my_account() from public, anon, authenticated;
grant execute on function public.delete_my_account() to authenticated;
