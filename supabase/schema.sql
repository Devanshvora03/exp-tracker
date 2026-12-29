-- Hearth / xp-track
-- Private shared expense tracker for exactly 3 household members.
-- Run this in the Supabase SQL editor after creating a project.
-- Then replace the placeholder emails in allowed_emails before anyone signs in.
-- After that, run password_auth.sql so each allowed email can sign in with the household PIN.

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- Allowlist: only these 3 emails can ever join. There is no public signup.
-- ---------------------------------------------------------------------------
create table if not exists public.allowed_emails (
  email text primary key,
  display_name text not null,
  created_at timestamptz not null default now()
);

insert into public.allowed_emails (email, display_name) values
  ('keval@hearth.home', 'Keval'),
  ('devansh@hearth.home', 'Devansh'),
  ('dhruvi@hearth.home', 'Dhruvi')
on conflict (email) do nothing;

-- ---------------------------------------------------------------------------
-- Groups (one household) and profiles
-- ---------------------------------------------------------------------------
create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Home',
  currency text not null default 'INR',
  created_at timestamptz not null default now()
);

insert into public.groups (id, name, currency)
values ('00000000-0000-0000-0000-000000000001', 'Home', 'INR')
on conflict (id) do nothing;

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null unique,
  display_name text not null,
  avatar_color text not null default '#C86B4E',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.group_members (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

-- ---------------------------------------------------------------------------
-- Categories (system defaults + custom per group)
-- ---------------------------------------------------------------------------
create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  name text not null,
  icon text not null default 'category',
  color text not null default '#C86B4E',
  parent_id uuid references public.categories (id) on delete set null,
  is_system boolean not null default false,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  unique (group_id, name, parent_id)
);

-- ---------------------------------------------------------------------------
-- Recurring templates (monthly bills)
-- ---------------------------------------------------------------------------
create table if not exists public.recurring_templates (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  amount numeric(12, 2) not null check (amount > 0),
  currency text not null default 'INR',
  category_id uuid not null references public.categories (id),
  subcategory text,
  description text not null default '',
  paid_by uuid not null references public.profiles (id),
  payment_method text,
  split_type text not null default 'equal' check (split_type in ('equal', 'custom', 'payer_only')),
  day_of_month int not null default 1 check (day_of_month between 1 and 28),
  is_active boolean not null default true,
  created_by uuid not null references public.profiles (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Expenses
-- ---------------------------------------------------------------------------
create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  amount numeric(12, 2) not null check (amount > 0),
  currency text not null default 'INR',
  category_id uuid not null references public.categories (id),
  subcategory text,
  description text not null default '',
  expense_date date not null default current_date,
  type text not null default 'one_time' check (type in ('one_time', 'recurring')),
  added_by uuid not null references public.profiles (id),
  paid_by uuid not null references public.profiles (id),
  payment_method text,
  receipt_path text,
  split_type text not null default 'equal' check (split_type in ('equal', 'custom', 'payer_only')),
  recurring_template_id uuid references public.recurring_templates (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.expense_splits (
  expense_id uuid not null references public.expenses (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  amount numeric(12, 2) not null check (amount >= 0),
  primary key (expense_id, user_id)
);

-- ---------------------------------------------------------------------------
-- Settlements (actual repayments between members)
-- ---------------------------------------------------------------------------
create table if not exists public.settlements (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  from_user uuid not null references public.profiles (id),
  to_user uuid not null references public.profiles (id),
  amount numeric(12, 2) not null check (amount > 0),
  note text,
  settled_at timestamptz not null default now(),
  created_by uuid not null references public.profiles (id),
  created_at timestamptz not null default now(),
  check (from_user <> to_user)
);

create index if not exists expenses_group_date_idx on public.expenses (group_id, expense_date desc);
create index if not exists expenses_paid_by_idx on public.expenses (paid_by);
create index if not exists expenses_added_by_idx on public.expenses (added_by);
create index if not exists expenses_category_idx on public.expenses (category_id);
create index if not exists settlements_group_idx on public.settlements (group_id, settled_at desc);

-- ---------------------------------------------------------------------------
-- Seed default categories for the household group
-- ---------------------------------------------------------------------------
insert into public.categories (group_id, name, icon, color, is_system)
select '00000000-0000-0000-0000-000000000001', v.name, v.icon, v.color, true
from (values
  ('Groceries', 'shopping_basket', '#5E8A78'),
  ('Shopping', 'shopping_bag', '#C86B4E'),
  ('Food / Dining Out', 'restaurant', '#D4845A'),
  ('Gifts', 'card_giftcard', '#B76E79'),
  ('Petrol / Fuel', 'local_gas_station', '#6B7C85'),
  ('Maintenance', 'handyman', '#8A7355'),
  ('Car / Vehicle', 'directions_car', '#4F6D7A'),
  ('Vehicle Maintenance', 'build', '#5C6B73'),
  ('Utilities', 'bolt', '#C4923A'),
  ('Healthcare / Medical', 'favorite', '#C4544A'),
  ('Entertainment', 'movie', '#7A6A9A'),
  ('Travel', 'flight', '#3F6B8A'),
  ('Education', 'school', '#4F7A6A'),
  ('Personal Care', 'spa', '#A67C6D'),
  ('Miscellaneous', 'more_horiz', '#7A746C')
) as v(name, icon, color)
where not exists (
  select 1 from public.categories c
  where c.group_id = '00000000-0000-0000-0000-000000000001'
    and c.name = v.name
    and c.parent_id is null
);

-- Maintenance tags as child categories
insert into public.categories (group_id, name, icon, color, parent_id, is_system)
select
  '00000000-0000-0000-0000-000000000001',
  v.name,
  'label',
  '#8A7355',
  p.id,
  true
from public.categories p
cross join (values
  ('OTT'),
  ('Phone / Calls'),
  ('Internet'),
  ('Google Drive'),
  ('Flat / Rent'),
  ('Caretakers / Help')
) as v(name)
where p.group_id = '00000000-0000-0000-0000-000000000001'
  and p.name = 'Maintenance'
  and p.parent_id is null
  and not exists (
    select 1 from public.categories c
    where c.parent_id = p.id and c.name = v.name
  );

-- ---------------------------------------------------------------------------
-- Auth hook: reject unknown emails, create profile, join the household
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  allowed public.allowed_emails%rowtype;
  member_count int;
  palette text[] := array['#C86B4E', '#3F6B5C', '#4F6D7A'];
begin
  select * into allowed
  from public.allowed_emails
  where lower(email) = lower(new.email);

  if not found then
    raise exception 'This email is not invited to the household.';
  end if;

  select count(*) into member_count from public.group_members
  where group_id = '00000000-0000-0000-0000-000000000001';

  insert into public.profiles (id, email, display_name, avatar_color)
  values (
    new.id,
    lower(new.email),
    allowed.display_name,
    palette[least(member_count + 1, 3)]
  )
  on conflict (id) do nothing;

  insert into public.group_members (group_id, user_id)
  values ('00000000-0000-0000-0000-000000000001', new.id)
  on conflict do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Keep updated_at fresh
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists expenses_touch on public.expenses;
create trigger expenses_touch before update on public.expenses
for each row execute function public.touch_updated_at();

drop trigger if exists templates_touch on public.recurring_templates;
create trigger templates_touch before update on public.recurring_templates
for each row execute function public.touch_updated_at();

drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles
for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Helper: is the current user in this group?
-- ---------------------------------------------------------------------------
create or replace function public.is_group_member(gid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.group_members
    where group_id = gid and user_id = auth.uid()
  );
$$;

create or replace function public.current_group_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select group_id from public.group_members where user_id = auth.uid() limit 1;
$$;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.allowed_emails enable row level security;
alter table public.groups enable row level security;
alter table public.profiles enable row level security;
alter table public.group_members enable row level security;
alter table public.categories enable row level security;
alter table public.recurring_templates enable row level security;
alter table public.expenses enable row level security;
alter table public.expense_splits enable row level security;
alter table public.settlements enable row level security;

-- Allowlist is never readable from the client.
drop policy if exists "no client access to allowlist" on public.allowed_emails;

drop policy if exists "members read own group" on public.groups;
create policy "members read own group" on public.groups
  for select using (public.is_group_member(id));

drop policy if exists "members update own group" on public.groups;
create policy "members update own group" on public.groups
  for update using (public.is_group_member(id));

drop policy if exists "members read household profiles" on public.profiles;
create policy "members read household profiles" on public.profiles
  for select using (
    id = auth.uid()
    or exists (
      select 1
      from public.group_members me
      join public.group_members them on them.group_id = me.group_id
      where me.user_id = auth.uid() and them.user_id = profiles.id
    )
  );

drop policy if exists "users update own profile" on public.profiles;
create policy "users update own profile" on public.profiles
  for update using (id = auth.uid());

drop policy if exists "members read membership" on public.group_members;
create policy "members read membership" on public.group_members
  for select using (public.is_group_member(group_id));

drop policy if exists "members read categories" on public.categories;
create policy "members read categories" on public.categories
  for select using (public.is_group_member(group_id));

drop policy if exists "members write categories" on public.categories;
create policy "members write categories" on public.categories
  for insert with check (public.is_group_member(group_id));

drop policy if exists "members update categories" on public.categories;
create policy "members update categories" on public.categories
  for update using (public.is_group_member(group_id));

drop policy if exists "members delete custom categories" on public.categories;
create policy "members delete custom categories" on public.categories
  for delete using (public.is_group_member(group_id) and is_system = false);

drop policy if exists "members read templates" on public.recurring_templates;
create policy "members read templates" on public.recurring_templates
  for select using (public.is_group_member(group_id));

drop policy if exists "members write templates" on public.recurring_templates;
create policy "members write templates" on public.recurring_templates
  for insert with check (public.is_group_member(group_id) and created_by = auth.uid());

drop policy if exists "members update templates" on public.recurring_templates;
create policy "members update templates" on public.recurring_templates
  for update using (public.is_group_member(group_id));

drop policy if exists "members delete templates" on public.recurring_templates;
create policy "members delete templates" on public.recurring_templates
  for delete using (public.is_group_member(group_id));

drop policy if exists "members read expenses" on public.expenses;
create policy "members read expenses" on public.expenses
  for select using (public.is_group_member(group_id));

drop policy if exists "members insert expenses" on public.expenses;
create policy "members insert expenses" on public.expenses
  for insert with check (
    public.is_group_member(group_id)
    and added_by = auth.uid()
  );

drop policy if exists "members update expenses" on public.expenses;
create policy "members update expenses" on public.expenses
  for update using (public.is_group_member(group_id));

drop policy if exists "members delete expenses" on public.expenses;
create policy "members delete expenses" on public.expenses
  for delete using (public.is_group_member(group_id));

drop policy if exists "members read splits" on public.expense_splits;
create policy "members read splits" on public.expense_splits
  for select using (
    exists (
      select 1 from public.expenses e
      where e.id = expense_id and public.is_group_member(e.group_id)
    )
  );

drop policy if exists "members write splits" on public.expense_splits;
create policy "members write splits" on public.expense_splits
  for all using (
    exists (
      select 1 from public.expenses e
      where e.id = expense_id and public.is_group_member(e.group_id)
    )
  )
  with check (
    exists (
      select 1 from public.expenses e
      where e.id = expense_id and public.is_group_member(e.group_id)
    )
  );

drop policy if exists "members read settlements" on public.settlements;
create policy "members read settlements" on public.settlements
  for select using (public.is_group_member(group_id));

drop policy if exists "members insert settlements" on public.settlements;
create policy "members insert settlements" on public.settlements
  for insert with check (
    public.is_group_member(group_id) and created_by = auth.uid()
  );

drop policy if exists "members delete settlements" on public.settlements;
create policy "members delete settlements" on public.settlements
  for delete using (public.is_group_member(group_id));

-- Realtime
alter publication supabase_realtime add table public.expenses;
alter publication supabase_realtime add table public.expense_splits;
alter publication supabase_realtime add table public.settlements;
alter publication supabase_realtime add table public.categories;
alter publication supabase_realtime add table public.recurring_templates;
alter publication supabase_realtime add table public.profiles;
alter publication supabase_realtime add table public.groups;

-- Storage bucket for optional receipt photos (private)
insert into storage.buckets (id, name, public)
values ('receipts', 'receipts', false)
on conflict (id) do nothing;

drop policy if exists "members read receipts" on storage.objects;
create policy "members read receipts" on storage.objects
  for select using (
    bucket_id = 'receipts'
    and public.current_group_id() is not null
  );

drop policy if exists "members upload receipts" on storage.objects;
create policy "members upload receipts" on storage.objects
  for insert with check (
    bucket_id = 'receipts'
    and public.current_group_id() is not null
  );

drop policy if exists "members delete receipts" on storage.objects;
create policy "members delete receipts" on storage.objects
  for delete using (
    bucket_id = 'receipts'
    and public.current_group_id() is not null
  );
