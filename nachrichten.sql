-- Nachrichten an Linus: einmal im Supabase SQL Editor ausführen.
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
