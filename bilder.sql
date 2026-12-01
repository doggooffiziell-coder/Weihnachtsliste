-- Hochgeladene Bilder speichern: einmal im Supabase SQL Editor ausführen.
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
