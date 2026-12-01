-- Weihnachtsliste: einmal im Supabase SQL Editor ausführen.
-- VORHER unten 'DEIN-PASSWORT' durch dein eigenes Bearbeiten-Passwort ersetzen!

create table if not exists wuensche (
  id bigint generated always as identity primary key,
  titel text not null check (char_length(titel) <= 120),
  link text,
  preis text,
  bild text,
  notiz text,
  prio int not null default 0,
  kategorie text,
  bestellt boolean not null default false,
  bestellt_von text,
  erstellt timestamptz not null default now()
);

-- Passwort liegt in einer Tabelle, die von aussen niemand lesen kann.
create table if not exists admin_passwort (pw text not null);

alter table wuensche enable row level security;
alter table admin_passwort enable row level security;

-- Jeder darf die Liste lesen, aber nicht direkt ändern.
drop policy if exists "alle lesen" on wuensche;
create policy "alle lesen" on wuensche for select to anon, authenticated using (true);

delete from admin_passwort;
insert into admin_passwort (pw) values ('DEIN-PASSWORT');

-- Passwort prüfen
create or replace function admin_pruefen(p text) returns boolean
language sql security definer set search_path = public as $$
  select exists (select 1 from admin_passwort where pw = p);
$$;

-- Besorgt / wieder offen: darf jeder (nur diese zwei Felder)
create or replace function wunsch_markieren(wunsch_id bigint, status boolean, von text)
returns void language sql security definer set search_path = public as $$
  update wuensche
     set bestellt = status,
         bestellt_von = case when status then nullif(left(trim(von), 40), '') else null end
   where id = wunsch_id;
$$;

-- Wunsch anlegen oder ändern: nur mit Passwort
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

-- Wunsch löschen: nur mit Passwort
create or replace function wunsch_loeschen(p text, wunsch_id bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not admin_pruefen(p) then raise exception 'Falsches Passwort'; end if;
  delete from wuensche where id = wunsch_id;
end;
$$;

grant execute on function admin_pruefen(text), wunsch_markieren(bigint, boolean, text),
  wunsch_speichern(text, jsonb), wunsch_loeschen(text, bigint) to anon;

create table if not exists einstellungen (schluessel text primary key, wert jsonb);
alter table einstellungen enable row level security;
drop policy if exists "alle lesen einstellungen" on einstellungen;
create policy "alle lesen einstellungen" on einstellungen for select to anon, authenticated using (true);

create or replace function einstellung_speichern(p text, k text, v jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not admin_pruefen(p) then raise exception 'Falsches Passwort'; end if;
  insert into einstellungen (schluessel, wert) values (k, v)
  on conflict (schluessel) do update set wert = excluded.wert;
end;
$$;

grant execute on function einstellung_speichern(text, text, jsonb) to anon;

create table if not exists bilder (
  id bigint generated always as identity primary key,
  daten text not null check (daten like 'data:image/%' and length(daten) < 2000000),
  erstellt timestamptz not null default now()
);
alter table bilder enable row level security;
drop policy if exists "alle lesen bilder" on bilder;
create policy "alle lesen bilder" on bilder for select to anon, authenticated using (true);

create or replace function bild_hochladen(p text, bild_daten text)
returns bigint language plpgsql security definer set search_path = public as $$
declare neu bigint;
begin
  if not admin_pruefen(p) then raise exception 'Falsches Passwort'; end if;
  insert into bilder (daten) values (bild_daten) returning id into neu;
  return neu;
end;
$$;

grant execute on function bild_hochladen(text, text) to anon;

-- Jeder kann schreiben, lesen und löschen nur mit dem Bearbeiten-Passwort (damit nichts verraten wird).
create table if not exists nachrichten (
  id bigint generated always as identity primary key,
  name text,
  text text not null,
  erstellt timestamptz not null default now()
);
alter table nachrichten enable row level security; -- keine Regel = von außen nicht lesbar

create or replace function nachricht_senden(von text, inhalt text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if char_length(trim(coalesce(inhalt, ''))) < 1 then raise exception 'Die Nachricht ist leer'; end if;
  if char_length(inhalt) > 1000 then raise exception 'Die Nachricht ist zu lang'; end if;
  if (select count(*) from nachrichten where erstellt > now() - interval '1 minute') >= 5 then
    raise exception 'Zu viele Nachrichten auf einmal, bitte kurz warten';
  end if;
  insert into nachrichten (name, text) values (nullif(left(trim(von), 40), ''), trim(inhalt));
end;
$$;

create or replace function nachrichten_lesen(p text)
returns setof nachrichten language plpgsql security definer set search_path = public as $$
begin
  if not admin_pruefen(p) then raise exception 'Falsches Passwort'; end if;
  return query select * from nachrichten order by erstellt desc;
end;
$$;

create or replace function nachricht_loeschen(p text, nachricht_id bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not admin_pruefen(p) then raise exception 'Falsches Passwort'; end if;
  delete from nachrichten where id = nachricht_id;
end;
$$;

grant execute on function nachricht_senden(text, text), nachrichten_lesen(text), nachricht_loeschen(text, bigint) to anon;
