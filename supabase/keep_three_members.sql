-- Keep only Keval, Devansh, and Dhruvi.
-- Safe to run on a live household: expenses stay, leftover duplicate
-- logins and profiles are removed.

-- Point leftover rows at the matching household profile.
with keepers as (
  select p.id, lower(p.email) as email, lower(p.display_name) as display_name
  from public.profiles p
  join public.allowed_emails a on lower(a.email) = lower(p.email)
),
extras as (
  select
    p.id as extra_id,
    k.id as keeper_id
  from public.profiles p
  join keepers k
    on lower(p.email) = k.email
    or lower(p.display_name) = k.display_name
  where p.id <> k.id
)
update public.expenses e
set
  paid_by = extras.keeper_id,
  added_by = case when e.added_by = extras.extra_id then extras.keeper_id else e.added_by end
from extras
where e.paid_by = extras.extra_id
   or e.added_by = extras.extra_id;

with keepers as (
  select p.id, lower(p.email) as email, lower(p.display_name) as display_name
  from public.profiles p
  join public.allowed_emails a on lower(a.email) = lower(p.email)
),
extras as (
  select p.id as extra_id, k.id as keeper_id
  from public.profiles p
  join keepers k
    on lower(p.email) = k.email
    or lower(p.display_name) = k.display_name
  where p.id <> k.id
)
delete from public.expense_splits s
using extras
where s.user_id = extras.extra_id
  and exists (
    select 1
    from public.expense_splits kept
    where kept.expense_id = s.expense_id
      and kept.user_id = extras.keeper_id
  );

with keepers as (
  select p.id, lower(p.email) as email, lower(p.display_name) as display_name
  from public.profiles p
  join public.allowed_emails a on lower(a.email) = lower(p.email)
),
extras as (
  select p.id as extra_id, k.id as keeper_id
  from public.profiles p
  join keepers k
    on lower(p.email) = k.email
    or lower(p.display_name) = k.display_name
  where p.id <> k.id
)
update public.expense_splits s
set user_id = extras.keeper_id
from extras
where s.user_id = extras.extra_id;

with keepers as (
  select p.id, lower(p.email) as email, lower(p.display_name) as display_name
  from public.profiles p
  join public.allowed_emails a on lower(a.email) = lower(p.email)
),
extras as (
  select p.id as extra_id, k.id as keeper_id
  from public.profiles p
  join keepers k
    on lower(p.email) = k.email
    or lower(p.display_name) = k.display_name
  where p.id <> k.id
)
update public.recurring_templates t
set
  paid_by = extras.keeper_id,
  created_by = case when t.created_by = extras.extra_id then extras.keeper_id else t.created_by end
from extras
where t.paid_by = extras.extra_id
   or t.created_by = extras.extra_id;

with keepers as (
  select p.id, lower(p.email) as email, lower(p.display_name) as display_name
  from public.profiles p
  join public.allowed_emails a on lower(a.email) = lower(p.email)
),
extras as (
  select p.id as extra_id, k.id as keeper_id
  from public.profiles p
  join keepers k
    on lower(p.email) = k.email
    or lower(p.display_name) = k.display_name
  where p.id <> k.id
)
update public.categories c
set created_by = extras.keeper_id
from extras
where c.created_by = extras.extra_id;

with keepers as (
  select p.id, lower(p.email) as email, lower(p.display_name) as display_name
  from public.profiles p
  join public.allowed_emails a on lower(a.email) = lower(p.email)
),
extras as (
  select p.id as extra_id, k.id as keeper_id
  from public.profiles p
  join keepers k
    on lower(p.email) = k.email
    or lower(p.display_name) = k.display_name
  where p.id <> k.id
)
update public.settlements s
set
  from_user = case when s.from_user = extras.extra_id then extras.keeper_id else s.from_user end,
  to_user = case when s.to_user = extras.extra_id then extras.keeper_id else s.to_user end,
  created_by = case when s.created_by = extras.extra_id then extras.keeper_id else s.created_by end
from extras
where s.from_user = extras.extra_id
   or s.to_user = extras.extra_id
   or s.created_by = extras.extra_id;

delete from public.group_members
where user_id in (
  select p.id
  from public.profiles p
  where lower(p.email) not in (select lower(email) from public.allowed_emails)
);

delete from public.profiles
where lower(email) not in (select lower(email) from public.allowed_emails);

-- Remove leftover Auth users that are not the three household logins.
do $$
declare
  extra uuid;
begin
  for extra in
    select u.id
    from auth.users u
    where lower(u.email) not in (select lower(email) from public.allowed_emails)
  loop
    begin
      delete from auth.refresh_tokens where user_id = extra::text;
    exception when undefined_table or undefined_column then null;
    end;
    begin
      delete from auth.sessions where user_id = extra;
    exception when undefined_table then null;
    end;
    begin
      delete from auth.identities where user_id = extra;
    exception when undefined_table then null;
    end;
    delete from auth.users where id = extra;
  end loop;
end $$;
