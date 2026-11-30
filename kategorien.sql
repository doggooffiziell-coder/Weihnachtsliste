-- Kategorien nachrüsten: einmal komplett im Supabase SQL Editor ausführen.
-- Ändert nichts an deinem Passwort oder an vorhandenen Wünschen.

alter table wuensche add column if not exists kategorie text;

create or replace function wunsch_speichern(p text, w jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not admin_pruefen(p) then raise exception 'Falsches Passwort'; end if;
  if (w->>'id') is null then
    insert into wuensche (titel, link, preis, bild, notiz, prio, kategorie)
    values (left(w->>'titel', 120), w->>'link', left(w->>'preis', 30), w->>'bild', left(w->>'notiz', 300),
            coalesce((w->>'prio')::int, 0), nullif(left(trim(w->>'kategorie'), 40), ''));
  else
    update wuensche set
      titel = left(w->>'titel', 120), link = w->>'link', preis = left(w->>'preis', 30),
      bild = w->>'bild', notiz = left(w->>'notiz', 300), prio = coalesce((w->>'prio')::int, 0),
      kategorie = nullif(left(trim(w->>'kategorie'), 40), '')
    where id = (w->>'id')::bigint;
  end if;
end;
$$;
