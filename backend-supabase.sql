-- Click-Car: schema iniziale Supabase
-- Eseguire una sola volta nel SQL Editor del progetto Supabase.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  account_type text not null default 'private' check (account_type in ('private','business')),
  first_name text,
  last_name text,
  company_name text,
  vat_number text,
  contact_name text,
  phone text,
  pec text,
  role text not null default 'user' check (role in ('user','staff','admin')),
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, account_type, first_name, last_name, company_name, vat_number, contact_name, phone, pec)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'account_type','private'),
    new.raw_user_meta_data->>'first_name',
    new.raw_user_meta_data->>'last_name',
    new.raw_user_meta_data->>'company_name',
    new.raw_user_meta_data->>'vat_number',
    new.raw_user_meta_data->>'contact_name',
    new.raw_user_meta_data->>'phone',
    new.raw_user_meta_data->>'pec'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

create table if not exists public.auctions (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  make text not null,
  model text not null,
  year integer,
  mileage integer,
  fuel text,
  transmission text,
  description text,
  report_url text,
  image_urls text[] not null default '{}',
  starting_price numeric(12,2) not null check (starting_price >= 0),
  current_price numeric(12,2) not null check (current_price >= 0),
  reserve_price numeric(12,2),
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  status text not null default 'draft' check (status in ('draft','scheduled','live','ended','awarded','cancelled')),
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  check (ends_at > starts_at)
);

create table if not exists public.bids (
  id uuid primary key default gen_random_uuid(),
  auction_id uuid not null references public.auctions(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0),
  created_at timestamptz not null default now()
);

create index if not exists bids_auction_created_idx on public.bids(auction_id, created_at desc);
create index if not exists auctions_status_ends_idx on public.auctions(status, ends_at);

create or replace function public.validate_and_apply_bid()
returns trigger language plpgsql security definer set search_path = public
as $$
declare a public.auctions%rowtype;
begin
  select * into a from public.auctions where id = new.auction_id for update;
  if not found then raise exception 'Asta non trovata'; end if;
  if a.status <> 'live' or now() >= a.ends_at then raise exception 'Asta non attiva o già terminata'; end if;
  if new.user_id <> auth.uid() then raise exception 'Utente non autorizzato'; end if;
  if a.created_by = new.user_id then raise exception 'Il venditore non può rilanciare sulla propria asta'; end if;
  if new.amount < a.current_price + 100 then raise exception 'Il rilancio minimo è di 100 euro'; end if;
  update public.auctions set current_price = new.amount where id = new.auction_id;
  return new;
end;
$$;

drop trigger if exists before_bid_insert on public.bids;
create trigger before_bid_insert before insert on public.bids
for each row execute procedure public.validate_and_apply_bid();

alter table public.profiles enable row level security;
alter table public.auctions enable row level security;
alter table public.bids enable row level security;

drop policy if exists "profiles_read_own" on public.profiles;
create policy "profiles_read_own" on public.profiles for select to authenticated using (id = auth.uid());
drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Permessi minimi: un utente può modificare i propri dati anagrafici,
-- ma non può auto-assegnarsi i ruoli staff/admin.
revoke all on public.profiles from anon;
grant select on public.profiles to authenticated;
revoke update on public.profiles from authenticated;
grant update (first_name,last_name,company_name,vat_number,contact_name,phone,pec)
  on public.profiles to authenticated;

drop policy if exists "auctions_public_read" on public.auctions;
create policy "auctions_public_read" on public.auctions for select to anon, authenticated using (status in ('scheduled','live','ended','awarded'));
drop policy if exists "auctions_admin_manage" on public.auctions;
create policy "auctions_admin_manage" on public.auctions for all to authenticated
using (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('staff','admin')))
with check (exists (select 1 from public.profiles p where p.id = auth.uid() and p.role in ('staff','admin')));

drop policy if exists "bids_read_authenticated" on public.bids;
create policy "bids_read_authenticated" on public.bids for select to authenticated using (true);
drop policy if exists "bids_insert_own" on public.bids;
create policy "bids_insert_own" on public.bids for insert to authenticated with check (user_id = auth.uid());


-- Permessi SQL coerenti con le policy RLS.
grant select on public.auctions to anon, authenticated;
grant insert, update, delete on public.auctions to authenticated;
grant select, insert on public.bids to authenticated;
revoke update, delete on public.bids from authenticated;
