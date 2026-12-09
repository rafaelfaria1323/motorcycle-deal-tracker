-- Negociar's messages written by Gemini (N.225): the ad's facts gathered
-- here, the key from the Vault, each text kept, a daily cap per account.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-00000000aa01', 'buyer@example.com', false),
  ('00000000-0000-0000-0000-00000000aa02', 'other@example.com', false),
  ('00000000-0000-0000-0000-00000000aa0f', null, true);
insert into public.listings (id, source, source_listing_id, url, brand, model, year, mileage,
                             price, initial_price, seller_type, seller_name, description,
                             published_at)
values ('00000000-0000-0000-0000-00000000ab01', 'olx', 'ai-1', 'https://www.olx.pt/d/ai-1',
        'Yamaha', 'MT-07', 2019, 21000, 6200, 6800, 'private', null,
        'Revisões na marca. Ligue 912 345 678.', now() - interval '40 days');
insert into public.listing_price_history (listing_id, price, observed_at) values
  ('00000000-0000-0000-0000-00000000ab01', 6800, now() - interval '40 days'),
  ('00000000-0000-0000-0000-00000000ab01', 6500, now() - interval '20 days'),
  ('00000000-0000-0000-0000-00000000ab01', 6200, now() - interval '5 days');
insert into public.listing_favourites (user_id, listing_id, checklist) values
  ('00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-00000000ab01',
   '{"tyres": {"mark": "issue", "note": "Traseiro gasto"}, "chain": {"mark": "ok"}}');

-- No API access to the kept messages; only the account's function.
do $$
begin
  assert not has_table_privilege('authenticated', 'public.ai_seller_messages', 'select');
  assert not has_table_privilege('anon', 'public.ai_seller_messages', 'select');
  assert has_function_privilege('authenticated',
    'public.write_seller_message(uuid, text, text, numeric, numeric, integer, numeric, boolean)', 'execute');
  assert not has_function_privilege('anon',
    'public.write_seller_message(uuid, text, text, numeric, numeric, integer, numeric, boolean)', 'execute');
  assert not has_function_privilege('authenticated', 'public.gemini_generate(text, text)', 'execute');
end $$;

-- A visitor without an account is refused.
set local test.uid = '00000000-0000-0000-0000-00000000aa0f';
set local test.jwt = '{"is_anonymous": true}';
do $$
begin
  perform public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt', 5800);
  assert false, 'an anonymous visitor wrote a message';
exception when sqlstate '42501' then null;
end $$;

set local test.uid = '00000000-0000-0000-0000-00000000aa01';
set local test.jwt = '{"is_anonymous": false}';

-- Without the key: 55000, so the app shows the fixed message.
do $$
begin
  perform public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt', 5800);
  assert false, 'wrote without a key';
exception when sqlstate '55000' then null;
end $$;

-- Bad arguments.
do $$
declare
  v_case record;
begin
  for v_case in select * from (values
    ('offer', 'pt', null::numeric), ('walk_away', 'pt', 5800), ('haggle', 'pt', 5800),
    ('offer', 'br', 5800), ('offer', 'pt', 10), ('first', 'pt', 5800)) c(kind, lang, amount)
  loop
    begin
      perform public.write_seller_message('00000000-0000-0000-0000-00000000ab01',
                                          v_case.kind, v_case.lang, v_case.amount);
      assert false, format('accepted %s', v_case);
    exception when sqlstate '22023' then null;
    end;
  end loop;
  begin
    perform public.write_seller_message('00000000-0000-0000-0000-00000000abff', 'offer', 'pt', 5800);
    assert false, 'an unknown ad';
  exception when sqlstate 'P0002' then null;
  end;
end $$;

select vault.create_secret('test-gemini-key', 'gemini_api_key');
insert into extensions.http_replies (method, uri, status, content) values
  ('POST', 'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent',
   200, '{"candidates": [{"content": {"parts": [{"text": "  Olá, tenho interesse "}, {"text": "na MT-07."}]}}]}');

-- The request: the key in its header, the facts of the ad (no phone
-- number, no seller name), the caller's checklist issues, the language.
do $$
declare
  v_result jsonb;
  v_call   record;
  v_prompt text;
  v_system text;
begin
  v_result := public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt',
                                          5800, null, 3, 5900);
  assert v_result = '{"message": "Olá, tenho interesse na MT-07.", "cached": false}'::jsonb, v_result::text;

  select * into v_call from extensions.http_calls;
  assert (select count(*) from extensions.http_calls) = 1;
  assert v_call.headers[1] = extensions.http_header('x-goog-api-key', 'test-gemini-key');
  v_prompt := v_call.content::jsonb #>> '{contents,0,parts,0,text}';
  v_system := v_call.content::jsonb #>> '{systemInstruction,parts,0,text}';
  assert v_prompt like '%offer 5800 EUR%', v_prompt;
  assert v_prompt like '%"price_drops": 2%', v_prompt;
  assert v_prompt like '%"days_on_sale": 40%', v_prompt;
  assert v_prompt like '%"first_asking_price_eur": 6800%', v_prompt;
  assert v_prompt like '%"cheaper_similar_ads": 3%', v_prompt;
  assert v_prompt like '%Traseiro gasto%' and v_prompt like '%"item": "tyres"%', v_prompt;
  assert v_prompt not like '%"chain"%', 'a checked item is no issue';
  assert v_prompt not like '%912%', 'a phone number reached Gemini';
  assert v_system like '%European Portuguese%', v_system;
end $$;

-- Asked again: the kept text, no request; "again" writes a new one; another
-- language or amount is a new request.
do $$
begin
  assert (public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt',
                                      5800) ->> 'cached')::boolean;
  assert (select count(*) from extensions.http_calls) = 1;
  assert not (public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt',
                                          5800, p_again => true) ->> 'cached')::boolean;
  perform public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'en', 5800);
  perform public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'walk_away', 'pt');
  assert (select count(*) from extensions.http_calls) = 4;
  assert (select count(*) from public.ai_seller_messages) = 4;
end $$;

-- Another account doesn't get this account's text nor its checklist.
set local test.uid = '00000000-0000-0000-0000-00000000aa02';
do $$
begin
  assert not (public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt',
                                          5800) ->> 'cached')::boolean;
  assert (select content from extensions.http_calls offset 4 limit 1) not like '%Traseiro%';
end $$;

-- The first message, without an offer (N.226): no amount in the request.
do $$
declare
  v_prompt text;
begin
  assert public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'first', 'pt')
         ->> 'message' = 'Olá, tenho interesse na MT-07.';
  select content::jsonb #>> '{contents,0,parts,0,text}' into v_prompt
  from extensions.http_calls offset 5 limit 1;
  assert v_prompt like 'First message to the seller:%No amount.%', v_prompt;
  assert (select amount from public.ai_seller_messages
          where kind = 'first') is null;
end $$;

-- A failed reply: message null, and it still counts.
update extensions.http_replies set status = 429 where uri like 'https://generativelanguage%';
set local test.uid = '00000000-0000-0000-0000-00000000aa01';
do $$
begin
  assert public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'last_offer', 'pt',
                                     6000) = '{"message": null, "cached": false}'::jsonb;
  assert (select count(*) from public.ai_seller_messages
          where user_id = '00000000-0000-0000-0000-00000000aa01') = 5;
end $$;

-- At 30 requests in a day: 54000, while a kept text is still returned.
insert into public.ai_seller_messages (user_id, listing_id, kind, language, amount)
select '00000000-0000-0000-0000-00000000aa01', '00000000-0000-0000-0000-00000000ab01',
       'offer', 'it', 5800
from generate_series(1, 25);
do $$
begin
  perform public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'dealer', 'pt', 6000);
  assert false, 'passed the daily limit';
exception when sqlstate '54000' then
  assert (public.write_seller_message('00000000-0000-0000-0000-00000000ab01', 'offer', 'pt',
                                      5800) ->> 'cached')::boolean;
end $$;
