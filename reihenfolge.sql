-- Reihenfolge der Kategorien speichern: einmal im Supabase SQL Editor ausführen.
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
