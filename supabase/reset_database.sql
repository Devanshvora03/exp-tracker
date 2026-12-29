-- DANGER: this deletes the entire Hearth database and remakes it.
-- Run this in the Supabase SQL editor only when you want a clean start.
-- After it finishes:
--   1. Keval, Devansh, and Dhruvi can sign in with the household password
--   2. All expenses, categories you added, and receipts are gone
--   3. Default categories are restored

-- ---------------------------------------------------------------------------
-- 1. Tear down
-- ---------------------------------------------------------------------------
drop trigger if exists on_auth_user_created on auth.users;

drop table if exists public.expense_splits cascade;
drop table if exists public.expenses cascade;
drop table if exists public.settlements cascade;
drop table if exists public.recurring_templates cascade;
drop table if exists public.categories cascade;
drop table if exists public.group_members cascade;
drop table if exists public.profiles cascade;
drop table if exists public.groups cascade;
drop table if exists public.allowed_emails cascade;

drop function if exists public.handle_new_user() cascade;
drop function if exists public.touch_updated_at() cascade;
drop function if exists public.is_group_member(uuid) cascade;
drop function if exists public.current_group_id() cascade;

delete from storage.objects where bucket_id = 'receipts';

-- Remove every login in this project so the three household accounts can be recreated.
do $$
declare
  t text;
begin
  foreach t in array array[
    'refresh_tokens',
    'sessions',
    'mfa_amr_claims',
    'mfa_challenges',
    'mfa_factors',
    'one_time_tokens',
    'flow_state',
    'identities'
  ]
  loop
    begin
      execute format('delete from auth.%I', t);
    exception
      when undefined_table then null;
    end;
  end loop;
end $$;
delete from auth.users;

-- ---------------------------------------------------------------------------
-- 2. Recreate schema
-- ---------------------------------------------------------------------------
create extension if not exists "pgcrypto";

create table public.allowed_emails (
  email text primary key,
  display_name text not null,
  created_at timestamptz not null default now()
);

insert into public.allowed_emails (email, display_name) values
  ('keval@hearth.home', 'Keval'),
  ('devansh@hearth.home', 'Devansh'),
  ('dhruvi@hearth.home', 'Dhruvi');

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Home',
  currency text not null default 'INR',
  created_at timestamptz not null default now()
);

insert into public.groups (id, name, currency)
values ('00000000-0000-0000-0000-000000000001', 'Home', 'INR');

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null unique,
  display_name text not null,
  avatar_color text not null default '#1B8A6B',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.group_members (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  name text not null,
  icon text not null default 'category',
  color text not null default '#1B8A6B',
  parent_id uuid references public.categories (id) on delete set null,
  is_system boolean not null default false,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  unique (group_id, name, parent_id)
);

create table public.recurring_templates (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id) on delete cascade,
  amount numeric(12, 2) not null check (amount > 0),
  currency text not null default 'INR',
  category_id uuid not null references public.categories (id),
  subcategory text,
  description text not null default '',
  paid_by uuid not null references public.profiles (id),
  payment_method text,
  split_type text not null default 'payer_only' check (split_type in ('equal', 'custom', 'payer_only')),
  day_of_month int not null default 1 check (day_of_month between 1 and 28),
  is_active boolean not null default true,
  created_by uuid not null references public.profiles (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.expenses (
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
  split_type text not null default 'payer_only' check (split_type in ('equal', 'custom', 'payer_only')),
  recurring_template_id uuid references public.recurring_templates (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.expense_splits (
  expense_id uuid not null references public.expenses (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  amount numeric(12, 2) not null check (amount >= 0),
  primary key (expense_id, user_id)
);

create table public.settlements (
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

create index expenses_group_date_idx on public.expenses (group_id, expense_date desc);
create index expenses_paid_by_idx on public.expenses (paid_by);
create index expenses_added_by_idx on public.expenses (added_by);
create index expenses_category_idx on public.expenses (category_id);
create index settlements_group_idx on public.settlements (group_id, settled_at desc);

insert into public.categories (group_id, name, icon, color, is_system)
select '00000000-0000-0000-0000-000000000001', v.name, v.icon, v.color, true
from (values
  ('Groceries', 'shopping_basket', '#1B8A6B'),
  ('Shopping', 'shopping_bag', '#2B6CB0'),
  ('Food / Dining Out', 'restaurant', '#0E7490'),
  ('Gifts', 'card_giftcard', '#3B82C4'),
  ('Petrol / Fuel', 'local_gas_station', '#4F7C8A'),
  ('Maintenance', 'handyman', '#3F6F62'),
  ('Car / Vehicle', 'directions_car', '#2B6CB0'),
  ('Vehicle Maintenance', 'build', '#3D6B80'),
  ('Utilities', 'bolt', '#C4841D'),
  ('Healthcare / Medical', 'favorite', '#D64545'),
  ('Entertainment', 'movie', '#4C6FA8'),
  ('Travel', 'flight', '#2B6CB0'),
  ('Education', 'school', '#1B8A6B'),
  ('Personal Care', 'spa', '#3F8F86'),
  ('Miscellaneous', 'more_horiz', '#5B6B73')
) as v(name, icon, color);

insert into public.categories (group_id, name, icon, color, parent_id, is_system)
select
  '00000000-0000-0000-0000-000000000001',
  v.name,
  'label',
  '#3F6F62',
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
  and p.parent_id is null;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  allowed public.allowed_emails%rowtype;
  member_count int;
  palette text[] := array['#1B8A6B', '#2B6CB0', '#0E7490'];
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

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger expenses_touch before update on public.expenses
for each row execute function public.touch_updated_at();

create trigger templates_touch before update on public.recurring_templates
for each row execute function public.touch_updated_at();

create trigger profiles_touch before update on public.profiles
for each row execute function public.touch_updated_at();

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

alter table public.allowed_emails enable row level security;
alter table public.groups enable row level security;
alter table public.profiles enable row level security;
alter table public.group_members enable row level security;
alter table public.categories enable row level security;
alter table public.recurring_templates enable row level security;
alter table public.expenses enable row level security;
alter table public.expense_splits enable row level security;
alter table public.settlements enable row level security;

create policy "members read own group" on public.groups
  for select using (public.is_group_member(id));

create policy "members update own group" on public.groups
  for update using (public.is_group_member(id));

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

create policy "users update own profile" on public.profiles
  for update using (id = auth.uid());

create policy "members read membership" on public.group_members
  for select using (public.is_group_member(group_id));

create policy "members read categories" on public.categories
  for select using (public.is_group_member(group_id));

create policy "members write categories" on public.categories
  for insert with check (public.is_group_member(group_id));

create policy "members update categories" on public.categories
  for update using (public.is_group_member(group_id));

create policy "members delete custom categories" on public.categories
  for delete using (public.is_group_member(group_id) and is_system = false);

create policy "members read templates" on public.recurring_templates
  for select using (public.is_group_member(group_id));

create policy "members write templates" on public.recurring_templates
  for insert with check (public.is_group_member(group_id) and created_by = auth.uid());

create policy "members update templates" on public.recurring_templates
  for update using (public.is_group_member(group_id));

create policy "members delete templates" on public.recurring_templates
  for delete using (public.is_group_member(group_id));

create policy "members read expenses" on public.expenses
  for select using (public.is_group_member(group_id));

create policy "members insert expenses" on public.expenses
  for insert with check (
    public.is_group_member(group_id)
    and added_by = auth.uid()
  );

create policy "members update expenses" on public.expenses
  for update using (public.is_group_member(group_id));

create policy "members delete expenses" on public.expenses
  for delete using (public.is_group_member(group_id));

create policy "members read splits" on public.expense_splits
  for select using (
    exists (
      select 1 from public.expenses e
      where e.id = expense_id and public.is_group_member(e.group_id)
    )
  );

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

create policy "members read settlements" on public.settlements
  for select using (public.is_group_member(group_id));

create policy "members insert settlements" on public.settlements
  for insert with check (
    public.is_group_member(group_id) and created_by = auth.uid()
  );

create policy "members delete settlements" on public.settlements
  for delete using (public.is_group_member(group_id));

do $$
begin
  alter publication supabase_realtime add table public.expenses;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.expense_splits;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.settlements;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.categories;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.recurring_templates;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.profiles;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.groups;
exception when duplicate_object then null;
end $$;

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

-- ---------------------------------------------------------------------------
-- 3. Recreate the three household logins. Replace HOUSEHOLD_PASSWORD first.
-- ---------------------------------------------------------------------------
do $$
declare
  rec record;
  uid uuid;
  inst uuid;
begin
  select id into inst from auth.instances limit 1;
  if inst is null then
    inst := '00000000-0000-0000-0000-000000000000';
  end if;

  for rec in
    select lower(email) as email, display_name
    from public.allowed_emails
  loop
    select id into uid from auth.users where lower(email) = rec.email;
    if uid is not null then
      continue;
    end if;

    uid := gen_random_uuid();

    begin
      insert into auth.users (
        instance_id, id, aud, role, email, encrypted_password,
        email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
        created_at, updated_at, confirmation_token, recovery_token,
        email_change_token_new, email_change, is_sso_user, is_anonymous
      ) values (
        inst, uid, 'authenticated', 'authenticated', rec.email,
        crypt('HOUSEHOLD_PASSWORD', gen_salt('bf')), now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('display_name', rec.display_name),
        now(), now(), '', '', '', '', false, false
      );
    exception
      when undefined_column then
        insert into auth.users (
          instance_id, id, aud, role, email, encrypted_password,
          email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
          created_at, updated_at, confirmation_token, recovery_token,
          email_change_token_new, email_change
        ) values (
          inst, uid, 'authenticated', 'authenticated', rec.email,
          crypt('HOUSEHOLD_PASSWORD', gen_salt('bf')), now(),
          '{"provider":"email","providers":["email"]}'::jsonb,
          jsonb_build_object('display_name', rec.display_name),
          now(), now(), '', '', '', ''
        );
    end;

    begin
      insert into auth.identities (
        id, user_id, identity_data, provider, provider_id,
        last_sign_in_at, created_at, updated_at
      ) values (
        uid, uid,
        jsonb_build_object('sub', uid::text, 'email', rec.email, 'email_verified', true),
        'email', uid::text, now(), now(), now()
      );
    exception
      when others then
        insert into auth.identities (
          id, user_id, identity_data, provider, provider_id,
          last_sign_in_at, created_at, updated_at
        ) values (
          gen_random_uuid(), uid,
          jsonb_build_object('sub', uid::text, 'email', rec.email, 'email_verified', true),
          'email', rec.email, now(), now(), now()
        );
    end;
  end loop;
end $$;

insert into public.profiles (id, email, display_name, avatar_color)
select
  u.id,
  lower(u.email),
  a.display_name,
  case a.display_name
    when 'Keval' then '#1B8A6B'
    when 'Devansh' then '#2B6CB0'
    else '#0E7490'
  end
from auth.users u
join public.allowed_emails a on lower(a.email) = lower(u.email)
on conflict (id) do update
set display_name = excluded.display_name,
    avatar_color = excluded.avatar_color;

insert into public.group_members (group_id, user_id)
select '00000000-0000-0000-0000-000000000001', p.id
from public.profiles p
join public.allowed_emails a on lower(a.email) = lower(p.email)
on conflict do nothing;

-- Drop any leftover profile or login that is not Keval, Devansh, or Dhruvi.
delete from public.group_members
where user_id in (
  select id from public.profiles
  where lower(email) not in (select lower(email) from public.allowed_emails)
);

delete from public.profiles
where lower(email) not in (select lower(email) from public.allowed_emails);

delete from auth.users
where lower(email) not in (select lower(email) from public.allowed_emails);
