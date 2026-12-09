-- The iPhone shortcut goes (N.224; Rafael: nobody used it, Mais ›
-- Utilização). Its key, its inbox and everything that served them are
-- dropped: receive_shared_ad() was the only function the publishable key
-- alone could write through, so it is the most useful part to remove.
-- The app on main reads my_shared_ads() only inside a try (a failed read
-- shows no inbox), so it keeps working until the new app is deployed.
-- The counts of the two removed screens leave "Utilização" with them.
select cron.unschedule(j.jobname) from cron.job j where j.jobname = 'prune-shared-ads';

drop function public.receive_shared_ad(text, jsonb);
drop function public.my_shared_ads();
drop function public.dismiss_shared_ad(uuid);
drop function public.prune_shared_ads();
drop function public.shared_ad_script_version();
drop function public.shared_ad_url(text);
drop function public.shared_photo_host_allowed(text);
drop function public.ad_import_key_created_at();
drop function public.create_ad_import_key();
drop function public.remove_ad_import_key();

-- Safe while main's code runs: no app or collector code reads these
-- tables, only the functions above.
-- squawk-ignore ban-drop-table
drop table public.shared_ads;
-- squawk-ignore ban-drop-table
drop table public.ad_import_keys;

delete from public.feature_usage
where feature in ('ad_shortcut', 'import_calc');
