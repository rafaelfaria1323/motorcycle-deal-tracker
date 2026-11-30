-- "Limitado ao stock existente" is not an A2 bike (N.157). power_version
-- took any whole word "limitado/limitada" for a 35 kW version, so a
-- dealer's new Honda ADV 350 whose ad says "Várias cores em stock.
-- Limitado ao stock existente." was marked "Versão A2 (35 kW)" (2026-11-30).
-- Now the uses about stock, units, an edition, an offer or time are taken
-- out first: "limitado ao stock / às unidades / ao tempo da campanha",
-- "edição / série / quantidades / oferta / garantia limitada", "stock
-- limitado", "por tempo limitado". "Limitada a 35 kW", "mota limitada"
-- and the rest read as before.
create or replace function public.power_version(p_variant text, p_description text)
returns text
language sql
immutable
set search_path = ''
as $$
  with t as (
    select regexp_replace(
             regexp_replace(
               regexp_replace(
                 regexp_replace(
                   lower(concat_ws(' ', p_variant, p_description)),
                   -- Limited stock, units, editions or time, not power:
                   -- whole words, skipping no number or "a2" on the way
                   -- ("limitado a 48cv ate data" stays), and never when a
                   -- power target follows ("stock limitada à carta A2",
                   -- "de série limitada para A2" stay).
                   'limitad[ao]s?\s+(a|ao|aos|à|às|as|o|os)\s+'
                   '((?![0-9])(?!a2\M)\w+\s+){0,2}?'
                   '(stock|exist[êe]ncias?|unidades|quantidades?|tempo|per[íi]odos?'
                   '|campanhas?|promo[çc][ãa]o|ofertas?|disponibilidade|vagas)\M'
                   '|(edi[çc][ãa]o|edi[çc][õo]es|s[ée]ries?|quantidades?|unidades'
                   '|ofertas?|campanhas?|promo[çc][ãa]o|promo[çc][õo]es|garantia'
                   '|tempo|stock|produ[çc][ãa]o)\s+limitad[ao]s?\M'
                   '(?!\s+(a|à|ao|aos|para)\s+(carta\s+)?(a2|\d+\s*(kw|cv|hp)))',
                   ' ', 'g'),
                 -- Something that could be done, not what was done:
                 -- "pode ser limitada a 35 kW", "fácil de deslimitar",
                 -- "ideal para limitar", "kit A2 incluído".
                 '(pode(ndo)?\s+(ser|ficar|se)|possibilidade\s+de(\s+ser)?'
                 '|f[áa]cil(mente)?(\s+de)?|op[çc][ãa]o\s+de|preparad[ao]\s+para(\s+ser)?'
                 '|\mpara)\s+(\w+\s+){0,2}?(des)?(limit|bloque|restring)\w*'
                 '(\s+(a|para|em|aos?)\s+(35\s*kw|a2|\d+\s*(cv|hp)))?',
                 ' ', 'g'),
               '(des)?limit[áa]vel(\s+(a|para|em|aos?)\s+(35\s*kw|a2|\d+\s*(cv|hp)))?'
               '|kit\s+(de\s+)?(limita[çc][ãa]o|a2)\s+(inclu[íi]d[ao]|oferta|em\s+oferta|dispon[íi]vel|opcional)',
               ' ', 'g'),
             -- "não está limitada": said of a full-power bike.
             'n[ãa]o\s+(est[áa]\s+|[ée]\s+|vem\s+)?limitad[ao]\M',
             ' ', 'g') as d
  )
  select case
    when d ~ '(deslimit|desbloque|desrestring)\w*'
      or d ~ '(limita[çc][ãa]o|kit(\s+a2)?|restri[çc][ãa]o)\s+(foi\s+|j[áa]\s+)?(removid|retirad|tirad)'
      or d ~ '(estava|esteve|era|vinha)\s+(\w+\s+){0,2}?limitad'
      then 'a2_unlocked'
    when d ~ '(vers[ãa]o\s+full|full\s+power|pot[êe]ncia\s+(total|m[áa]xima|completa))'
      then null
    when d ~ '\mlimitad[ao]\M'
      or d ~ '\m35\s*kw'
      or d ~ 'vers[ãa]o\s+(a2|35)'
      or d ~ '\ma2\s+(limitad|kit|montad)'
      or d ~ 'kit\s+(de\s+)?(limita[çc][ãa]o|a2)\s+(montad|instalad|colocad)'
      then 'a2_limited'
  end
  from t
$$;

-- The listings whose text says "limitad..." read again (the triggers
-- fill the signals).
update public.listings
set text_signals = null
where status in ('active', 'price_changed')
  and concat_ws(' ', variant, description) ~* 'limitad';
