-- An owned bike's model can now be changed in the app (N.170): a bike added
-- through "Outra marca ou modelo…" as the sites' "CB" + 650 became a model
-- of its own, "Honda CB 650", without the CB650R's manual figures,
-- E-Clutch or videos; its owner now moves it to the catalog's CB650R.
-- Its monthly values were the other model's market: kept, the next
-- month's summary would compare the CB650R's value with them as a gain or
-- a loss. A bike that changes model starts its value history again.

create function public.owned_bike_model_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.owned_bike_values v where v.bike_id = new.id;
  return new;
end;
$$;

revoke all on function public.owned_bike_model_changed() from public, anon, authenticated;

create trigger owned_bikes_model_changed
  after update of motorcycle_id on public.owned_bikes
  for each row
  when (old.motorcycle_id is distinct from new.motorcycle_id)
  execute function public.owned_bike_model_changed();
