-- The iPhone shortcut is gone (N.224): no function the publishable key
-- could write through, no tables, no pruning job.
do $$
begin
  assert to_regprocedure('public.receive_shared_ad(text, jsonb)') is null,
    'receive_shared_ad is dropped';
  assert to_regprocedure('public.create_ad_import_key()') is null,
    'create_ad_import_key is dropped';
  assert to_regclass('public.shared_ads') is null, 'shared_ads is dropped';
  assert to_regclass('public.ad_import_keys') is null,
    'ad_import_keys is dropped';
  assert not exists (select 1 from cron.job j where j.jobname = 'prune-shared-ads'),
    'the pruning job is unscheduled';
end $$;
