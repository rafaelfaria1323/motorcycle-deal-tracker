-- An invite can't be used to test which emails have an account (N.153,
-- security scan F7). redeem_invite answered "This email already has an
-- account" and rolled back, so the invite stayed unused and its holder
-- could try one address after another until it expired. Now that answer
-- uses the invite up: the function returns no account (null) instead of
-- raising, which keeps the invite marked used, and the app shows the same
-- message as before. One invite tells about one email at most.
create or replace function public.redeem_invite(p_code text, p_email text, p_password text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email  text := lower(btrim(p_email));
  v_status integer;
  v_body   jsonb;
  v_user   uuid;
begin
  perform 1 from public.invites i
  where i.code = p_code and i.used_at is null and i.expires_at > now()
  for update;
  if not found then
    raise exception 'This invite cannot be used' using errcode = 'P0002';
  end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Invalid email' using errcode = '22023';
  end if;
  if char_length(coalesce(p_password, '')) < 8 then
    raise exception 'The password needs at least 8 characters' using errcode = '22023';
  end if;

  select r.status, r.body into v_status, v_body
  from public.auth_admin_request('POST', '/admin/users', jsonb_build_object(
    'email', v_email, 'password', p_password, 'email_confirm', true)) r;

  if v_status = 422
     and coalesce(v_body ->> 'error_code', v_body ->> 'code') = 'email_exists' then
    -- Used up, with no account of its own: null tells the app.
    update public.invites
    set used_at = now()
    where code = p_code;
    return null;
  elsif v_status = 422
     and coalesce(v_body ->> 'error_code', v_body ->> 'code') = 'weak_password' then
    raise exception 'The password is too weak' using errcode = '22023';
  elsif v_status not between 200 and 299 or v_body ->> 'id' is null then
    raise exception 'Supabase Auth answered % %', v_status,
      coalesce(v_body ->> 'msg', v_body ->> 'message', '')
      using errcode = '58000';
  end if;

  v_user := (v_body ->> 'id')::uuid;
  update public.invites
  set used_at = now(), used_by = v_user
  where code = p_code;
  return v_user;
end;
$$;
