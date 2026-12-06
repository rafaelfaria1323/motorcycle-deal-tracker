-- Signs of a scam in an ad's text, and their risk points for private
-- sellers only (N.211).

do $$
declare
  s text;
begin
  -- Money before the bike is seen.
  foreach s in array array[
    'Para reservar peço sinal de 300 euros por transferência.',
    'Reserva mediante sinal.',
    'Sinal de 200€ e a mota fica guardada para si.',
    '500 € de sinal para reservar.',
    'Pagamento antecipado, depois envio os documentos.',
    'Aceito pagamento por Western Union ou PayPal.',
    'Com adiantamento de metade do valor fica reservada.'
  ] loop
    assert public.scam_signals(s) = array['asks_payment_first'], format('asks money first: %s', s);
  end loop;
  -- Signs of wear, or a denial, are not a deposit.
  foreach s in array array[
    'Alguns sinais de uso normais.',
    'Com sinal de uso no depósito.',
    'Não peço sinal, pagamento no acto do registo.',
    'Reserva sem sinal.',
    'Sinais de queda: nenhuns.'
  ] loop
    assert public.scam_signals(s) = '{}', format('no money first: %s', s);
  end loop;

  -- A seller away now, or a bike sent by courier.
  foreach s in array array[
    'Estou a trabalhar no estrangeiro, envio a mota por transportadora.',
    'Encontro-me fora do país, a mota segue com a documentação.',
    'Vivo em França neste momento.',
    'Envio para todo o país através de transportadora.',
    'Entrego por DHL, portes a cargo do comprador.'
  ] loop
    assert public.scam_signals(s) = array['seller_away_shipping'], format('away or shipped: %s', s);
  end loop;
  -- Leaving the country is an honest reason to sell; a denial says no.
  foreach s in array array[
    'Vendo por motivo de trabalho no estrangeiro.',
    'Vendo porque vou emigrar para a Suíça.',
    'Não envio por transportadora, só entrega em mão.',
    'A mota está em Braga, pode ver quando quiser.',
    'Importada de França, legalizada em 2023.'
  ] loop
    assert public.scam_signals(s) = '{}', format('not away: %s', s);
  end loop;

  -- Contact moved off the site.
  foreach s in array array[
    'Contacto apenas por email.',
    'Só por WhatsApp.',
    'Respondo por e-mail a quem estiver interessado.',
    'Mais informações: vendedor.moto@gmail.com'
  ] loop
    assert public.scam_signals(s) = array['contact_off_site'], format('off site: %s', s);
  end loop;
  foreach s in array array[
    'Contacte por mensagem ou WhatsApp.',
    'Não respondo a emails, ligue.',
    'Só mensagens, não atendo chamadas.'
  ] loop
    assert public.scam_signals(s) = '{}', format('on site: %s', s);
  end loop;

  assert public.scam_signals(null) = '{}', 'no text';
  assert public.scam_signals(
    'Estou em Inglaterra, envio por transportadora. Sinal de 400 €. Só por email.')
    = array['asks_payment_first', 'seller_away_shipping', 'contact_off_site'],
    'the three together';
  assert public.description_signals(null, 'Reserva mediante sinal.') @> array['asks_payment_first'],
    'in the text signals';
end $$;

-- The points: 15, 15 and 10, for a private seller only.
do $$
declare
  r record;
  v_all constant text[] := array['asks_payment_first', 'seller_away_shipping', 'contact_off_site'];
begin
  select * into r from public.risk_from_signals(
    9000, 9000, 2022, 12000, 'x', 'Lisboa', false, true, null, null,
    null, null, 0, null, v_all);
  assert r.risk_score = 40, format('private seller: 40, got %s', r.risk_score);
  assert r.reasons @> v_all, 'the three reasons';

  select * into r from public.risk_from_signals(
    9000, 9000, 2022, 12000, 'x', 'Lisboa', false, false, null, null,
    null, null, 0, null, v_all);
  assert r.risk_score = 0 and not (r.reasons && v_all), 'a dealer: nothing';

  -- With a price far below the market, a scam's usual bait.
  select * into r from public.risk_from_signals(
    6000, 9000, 2022, 12000, 'x', 'Lisboa', false, true, null, null,
    null, null, 0, null, array['asks_payment_first']);
  assert r.risk_score = 60, format('cheap and money first: 60, got %s', r.risk_score);
end $$;

-- A stored ad reads its text again when the text signals are cleared, as
-- the migration does.
do $$
begin
  insert into public.listings (source, source_listing_id, url, motorcycle_id, brand, model,
                               price, seller_type, description)
  select 'olx', 'scam1', 'https://x/scam1', m.id, m.brand, m.model, 7000, 'private',
         'Estou fora do país, envio por transportadora após sinal de 300 €.'
  from public.motorcycles m where m.slug = 'yamaha-mt-07';
  assert (select text_signals from public.listings where source_listing_id = 'scam1')
         @> array['asks_payment_first', 'seller_away_shipping'],
    'filled on the way in';
end $$;
