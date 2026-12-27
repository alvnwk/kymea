-- Kyméa : signalements, sauvegarde du journal, notifications. À coller dans Supabase > SQL Editor, puis « Run » (une seule fois).

-- un signalement : on peut en déposer, seul l'administrateur les lit (Table Editor > reports)
create table public.reports (
  id bigint generated always as identity primary key,
  reporter uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  reported uuid references public.profiles (id) on delete set null,
  body text not null check (char_length(body) between 1 and 600),
  created_at timestamptz not null default now()
);
alter table public.reports enable row level security;
create policy "signaler" on public.reports for insert to authenticated with check (reporter = auth.uid());
revoke all on public.reports from anon, authenticated;
grant insert (reported, body) on public.reports to authenticated;

-- le journal et l'établi, gardés avec le compte
create table public.saves (
  id uuid primary key default auth.uid() references public.profiles (id) on delete cascade,
  data jsonb not null check (pg_column_size(data) < 600000),
  updated_at timestamptz not null default now()
);
alter table public.saves enable row level security;
create policy "ma sauvegarde" on public.saves for all to authenticated using (id = auth.uid()) with check (id = auth.uid());
revoke all on public.saves from anon, authenticated;
grant select, delete on public.saves to authenticated;
grant insert (data, updated_at), update (data, updated_at) on public.saves to authenticated;

-- les téléphones à prévenir, et les bouteilles déjà annoncées
create table public.push_subs (
  endpoint text primary key check (char_length(endpoint) < 1000),
  user_id uuid not null references public.profiles (id) on delete cascade,
  sub jsonb not null check (pg_column_size(sub) < 3000)
);
alter table public.push_subs enable row level security;
revoke all on public.push_subs from anon, authenticated;

create function public.save_push(s jsonb) returns void language sql security definer set search_path = '' as $$
  insert into public.push_subs (endpoint, user_id, sub) values (s ->> 'endpoint', auth.uid(), s)
  on conflict (endpoint) do update set user_id = excluded.user_id, sub = excluded.sub;
$$;
create function public.drop_push(e text) returns void language sql security definer set search_path = '' as $$
  delete from public.push_subs where endpoint = e and user_id = auth.uid();
$$;
revoke execute on function public.save_push(jsonb), public.drop_push(text) from public, anon;
grant execute on function public.save_push(jsonb), public.drop_push(text) to authenticated;

alter table public.bottles add column notified_at timestamptz;
update public.bottles set notified_at = now() where arrives_at <= now();
