-- The specification step looks a model up again (N.156). Entries named
-- just the model were used alone, so a figure only an entry named the
-- model and its engine size had was never taken (API Ninjas, 2026-11-30:
-- "GSX-8R" without power or torque, "GSX-8R 800" with both); the
-- collector now takes such a figure from there. The models still missing
-- power or torque count as never asked, so the next run looks them up at
-- once instead of 30 days on (a few API Ninjas calls).
update public.motorcycles
set specs_checked_at = null
where specs_checked_at is not null
  and (power_kw is null or torque_nm is null);
