create table if not exists public.donnees_entreprise (
  id text primary key,
  categorie text not null check (categorie in ('stock', 'prix', 'ventes')),
  contenu jsonb not null,
  modifie_le timestamptz not null default now()
);

grant select, insert, update on public.donnees_entreprise to authenticated;

alter table public.donnees_entreprise enable row level security;

create or replace function public.est_patron()
returns boolean
language sql
stable
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'user_role') = 'patron', false);
$$;

create or replace function public.est_employe()
returns boolean
language sql
stable
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'user_role') = 'employe', false);
$$;

drop policy if exists "patron lecture totale" on public.donnees_entreprise;
create policy "patron lecture totale"
on public.donnees_entreprise for select
to authenticated
using (public.est_patron());

drop policy if exists "patron insertions et mises a jour" on public.donnees_entreprise;
create policy "patron insertions et mises a jour"
on public.donnees_entreprise for insert
to authenticated
with check (public.est_patron());

drop policy if exists "patron modification totale" on public.donnees_entreprise;
create policy "patron modification totale"
on public.donnees_entreprise for update
to authenticated
using (public.est_patron())
with check (public.est_patron());

drop policy if exists "employe lecture stock prix" on public.donnees_entreprise;
create policy "employe lecture stock prix"
on public.donnees_entreprise for select
to authenticated
using (
  public.est_employe()
  and categorie in ('stock', 'prix')
);

drop policy if exists "employe insertion ventes" on public.donnees_entreprise;
create policy "employe insertion ventes"
on public.donnees_entreprise for insert
to authenticated
with check (
  public.est_employe()
  and categorie = 'ventes'
);

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'donnees_entreprise'
  ) then
    alter publication supabase_realtime add table public.donnees_entreprise;
  end if;
end
$$;
