-- Stored OLX ads the collector now leaves unmatched (N.161). OLX's model
-- field is the seller's pick: an "XRS 125" (an XSR 125, its letters
-- swapped) filed under MT-07 was shown as an MT-07 at 3 250 €. The
-- collector now rules out "xrs" as it does "xsr" (relatedModelWords) and
-- a model whose engine sizes exclude the 125 cc a title states. Every
-- import re-checks the ads it reads; this fixes those no longer read
-- (removed ones still count in the market figures), as the collector
-- stores an ad it can't match: no model, the title as its model.
update public.listings l
set motorcycle_id = null,
    model = coalesce(l.variant, l.model),
    variant = null
from public.motorcycles m
where l.motorcycle_id = m.id
  and l.source = 'olx'
  and l.variant is not null
  and (
    -- "XRS", unless the model is itself one.
    (lower(m.brand) = 'yamaha'
     and regexp_replace(lower(l.variant), '[^a-z0-9]', '', 'g') like '%xrs%'
     and not exists (
       select 1 from unnest(array[m.model] || m.aliases) name
       where regexp_replace(lower(name), '[^a-z0-9]', '', 'g') like '%xrs%'))
    -- A stated 125 cc that the model's engine sizes exclude.
    or (lower(l.variant) ~ '(^|[^a-z0-9])125(\s*cc)?($|[^a-z0-9])'
        and lower(l.variant) !~ '(^|[^a-z0-9])125\s*(cv|hp|kw|km|kms|nm|kg)($|[^a-z0-9])'
        and (m.engine_cc_min > 125 or m.engine_cc_max < 125))
  );
