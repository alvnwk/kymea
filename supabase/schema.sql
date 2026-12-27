-- Kyméa : comptes, amis et bouteilles. À coller dans Supabase > SQL Editor, puis « Run » (une seule fois).

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  pseudo text not null check (char_length(pseudo) between 2 and 20),
  created_at timestamptz not null default now()
);
create unique index profiles_pseudo on public.profiles (lower(pseudo));

create table public.friendships (
  requester uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  addressee uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);
-- une seule demande par paire de personnes, quel que soit le sens
create unique index friendships_pair on public.friendships (least(requester, addressee), greatest(requester, addressee));

create table public.bottles (
  id bigint generated always as identity primary key,
  sender uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  recipient uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 600),
  kind text not null default 'verre' check (kind in ('verre', 'fiole', 'jeanne', 'oiseau')),
  sent_at timestamptz not null default now(),
  arrives_at timestamptz not null default now(),
  opened_at timestamptz
);
create index bottles_recipient on public.bottles (recipient, arrives_at);

-- chaque nouveau compte reçoit son profil, avec le pseudo choisi à l'inscription
create function public.new_profile() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, pseudo) values (new.id, trim(new.raw_user_meta_data ->> 'pseudo'));
  return new;
end $$;
create trigger on_new_user after insert on auth.users for each row execute function public.new_profile();

-- savoir si un pseudo est libre, et retrouver quelqu'un par son pseudo exact (sans pouvoir lister tout le monde)
create function public.pseudo_free(p text) returns boolean language sql security definer set search_path = '' stable as $$
  select not exists (select 1 from public.profiles where lower(pseudo) = lower(trim(p)));
$$;
create function public.find_pseudo(p text) returns table (id uuid, pseudo text) language sql security definer set search_path = '' stable as $$
  select id, pseudo from public.profiles where lower(pseudo) = lower(trim(p));
$$;

-- qui a le droit de voir et de faire quoi
alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.bottles enable row level security;

create policy "mon profil et ceux de mes liens" on public.profiles for select to authenticated using (
  id = auth.uid() or exists (select 1 from public.friendships f
    where (f.requester = auth.uid() and f.addressee = profiles.id) or (f.addressee = auth.uid() and f.requester = profiles.id)));

create policy "voir mes amitiés" on public.friendships for select to authenticated using (auth.uid() in (requester, addressee));
create policy "demander un ami" on public.friendships for insert to authenticated with check (requester = auth.uid() and status = 'pending');
create policy "accepter une demande" on public.friendships for update to authenticated using (addressee = auth.uid()) with check (addressee = auth.uid() and status = 'accepted');
create policy "retirer un ami" on public.friendships for delete to authenticated using (auth.uid() in (requester, addressee));

create policy "mes bouteilles, une fois arrivées" on public.bottles for select to authenticated using (sender = auth.uid() or (recipient = auth.uid() and arrives_at <= now()));
create policy "écrire à un ami" on public.bottles for insert to authenticated with check (
  sender = auth.uid() and exists (select 1 from public.friendships f where f.status = 'accepted'
    and ((f.requester = auth.uid() and f.addressee = recipient) or (f.addressee = auth.uid() and f.requester = recipient))));
create policy "ouvrir une bouteille reçue" on public.bottles for update to authenticated using (recipient = auth.uid() and arrives_at <= now()) with check (recipient = auth.uid());
create policy "jeter une bouteille reçue" on public.bottles for delete to authenticated using (recipient = auth.uid() and arrives_at <= now());

-- droits d'accès : rien pour les visiteurs non connectés, le strict nécessaire pour les autres
revoke all on public.profiles, public.friendships, public.bottles from anon, authenticated;
grant select on public.profiles to authenticated;
grant select, delete on public.friendships to authenticated;
grant insert (addressee) on public.friendships to authenticated;
grant update (status) on public.friendships to authenticated;
grant select, delete on public.bottles to authenticated;
grant insert (recipient, body, kind, arrives_at) on public.bottles to authenticated;
grant update (opened_at) on public.bottles to authenticated;
revoke execute on function public.pseudo_free(text), public.find_pseudo(text), public.new_profile() from public, anon;
grant execute on function public.pseudo_free(text) to anon, authenticated;
grant execute on function public.find_pseudo(text) to authenticated;
