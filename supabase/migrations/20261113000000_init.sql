-- IMS (Internet users Management System) — initial schema
-- Run this whole file once in Supabase Dashboard → SQL Editor.

-- ───────────────────────── Profiles / settings ─────────────────────────
create table if not exists public.profiles (
  id             uuid primary key references auth.users(id) on delete cascade,
  company_name   text not null default 'My ISP',
  company_phone  text,
  company_address text,
  reminder_days  int  not null default 2 check (reminder_days between 0 and 15),
  created_at     timestamptz not null default now()
);

-- Auto-create a profile row when a user signs up.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ───────────────────────── Packages ─────────────────────────
create table if not exists public.packages (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name        text not null,
  speed_mbps  int  not null check (speed_mbps > 0),
  price       numeric(10,2) not null check (price >= 0),
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

-- ───────────────────────── Subscribers ─────────────────────────
create table if not exists public.subscribers (
  id                 uuid primary key default gen_random_uuid(),
  owner_id           uuid not null default auth.uid() references auth.users(id) on delete cascade,
  -- personal
  full_name          text not null,
  father_name        text,
  cnic               text not null check (cnic ~ '^\d{5}-\d{7}-\d$'),
  phone              text not null,
  phone_alt          text,
  has_whatsapp       boolean not null default true,
  address            text,
  area               text,
  city               text,
  -- connection
  pppoe_username     text not null,
  pppoe_password     text,
  connection_type    text not null default 'fiber' check (connection_type in ('fiber','wireless','cable')),
  mac_address        text,
  static_ip          text,
  box_pole           text,
  router_owner       text not null default 'company' check (router_owner in ('company','customer')),
  installation_fee   numeric(10,2) not null default 0,
  security_deposit   numeric(10,2) not null default 0,
  -- billing
  package_id         uuid references public.packages(id) on delete set null,
  monthly_fee        numeric(10,2) not null check (monthly_fee >= 0),
  connection_date    date not null,
  next_billing_date  date not null,
  balance            numeric(10,2) not null default 0,  -- unpaid amount carried forward
  is_suspended       boolean not null default false,
  -- files (paths inside the private 'documents' bucket)
  cnic_front_path    text,
  cnic_back_path     text,
  photo_path         text,
  notes              text,
  created_at         timestamptz not null default now(),
  unique (owner_id, pppoe_username),
  unique (owner_id, cnic)
);

create index if not exists subscribers_owner_next_bill on public.subscribers (owner_id, next_billing_date);

-- ───────────────────────── Payments (ledger) ─────────────────────────
create table if not exists public.payments (
  id             uuid primary key default gen_random_uuid(),
  owner_id       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  subscriber_id  uuid not null references public.subscribers(id) on delete cascade,
  amount         numeric(10,2) not null check (amount >= 0),
  discount       numeric(10,2) not null default 0 check (discount >= 0),
  amount_due     numeric(10,2) not null,      -- fee + carried balance at the time
  balance_after  numeric(10,2) not null,
  method         text not null default 'cash' check (method in ('cash','jazzcash','easypaisa','bank')),
  period_date    date not null,               -- the billing date this payment covered
  next_billing_date date not null,            -- new billing date after payment
  note           text,
  collected_by   uuid default auth.uid(),
  paid_at        timestamptz not null default now()
);

create index if not exists payments_owner_paid_at on public.payments (owner_id, paid_at desc);
create index if not exists payments_subscriber on public.payments (subscriber_id, paid_at desc);

-- ───────────────────────── Row Level Security ─────────────────────────
alter table public.profiles    enable row level security;
alter table public.packages    enable row level security;
alter table public.subscribers enable row level security;
alter table public.payments    enable row level security;

drop policy if exists "own profile" on public.profiles;
create policy "own profile" on public.profiles
  for all using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "own packages" on public.packages;
create policy "own packages" on public.packages
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists "own subscribers" on public.subscribers;
create policy "own subscribers" on public.subscribers
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists "own payments" on public.payments;
create policy "own payments" on public.payments
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- ───────────────────────── Billing helpers ─────────────────────────
-- Adds one month to `from_date`, keeping the customer's anchor day
-- (e.g. connected on 31st → 28/29 Feb → 31 Mar).
create or replace function public.next_bill_date(from_date date, anchor_day int)
returns date language sql immutable as $$
  select make_date(
    extract(year  from (date_trunc('month', from_date) + interval '1 month'))::int,
    extract(month from (date_trunc('month', from_date) + interval '1 month'))::int,
    least(
      anchor_day,
      extract(day from (date_trunc('month', from_date) + interval '2 month' - interval '1 day'))::int
    )
  );
$$;

-- Records a payment and rolls the subscriber to the next billing date atomically.
create or replace function public.collect_payment(
  p_subscriber_id uuid,
  p_amount        numeric,
  p_discount      numeric default 0,
  p_method        text    default 'cash',
  p_note          text    default null
) returns public.payments
language plpgsql security invoker set search_path = public as $$
declare
  s        public.subscribers;
  due      numeric;
  new_bal  numeric;
  new_date date;
  result   public.payments;
begin
  select * into s from public.subscribers
   where id = p_subscriber_id and owner_id = auth.uid()
   for update;
  if not found then
    raise exception 'Subscriber not found';
  end if;

  due      := s.monthly_fee + s.balance;
  new_bal  := greatest(due - coalesce(p_amount,0) - coalesce(p_discount,0), 0);
  new_date := public.next_bill_date(s.next_billing_date, extract(day from s.connection_date)::int);

  insert into public.payments
    (subscriber_id, amount, discount, amount_due, balance_after, method,
     period_date, next_billing_date, note)
  values
    (s.id, p_amount, coalesce(p_discount,0), due, new_bal, p_method,
     s.next_billing_date, new_date, p_note)
  returning * into result;

  update public.subscribers
     set next_billing_date = new_date,
         balance = new_bal
   where id = s.id;

  return result;
end $$;

-- ───────────────────────── Storage (CNIC + photos) ─────────────────────────
insert into storage.buckets (id, name, public)
values ('documents', 'documents', false)
on conflict (id) do nothing;

-- Files live at  <auth.uid()>/<subscriber_id>/<file>.jpg
drop policy if exists "own documents read"   on storage.objects;
drop policy if exists "own documents write"  on storage.objects;
drop policy if exists "own documents update" on storage.objects;
drop policy if exists "own documents delete" on storage.objects;

create policy "own documents read" on storage.objects for select
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own documents write" on storage.objects for insert
  with check (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own documents update" on storage.objects for update
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own documents delete" on storage.objects for delete
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
