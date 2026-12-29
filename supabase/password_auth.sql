-- Run this after allow_household.sql.
-- Gives every allowed email a confirmed password login.
-- Replace HOUSEHOLD_PASSWORD with the padded password from .env.
-- Supabase rejects passwords shorter than 6 characters.
-- No OTP email is sent.

create extension if not exists pgcrypto;

-- Keep household writes visible to every signed-in member immediately.
do $$
begin
  alter publication supabase_realtime add table public.expense_splits;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.groups;
exception
  when duplicate_object then null;
end $$;

-- Existing accounts: set the household password and skip email confirmation.
update auth.users
set
  encrypted_password = crypt('HOUSEHOLD_PASSWORD', gen_salt('bf')),
  email_confirmed_at = coalesce(email_confirmed_at, now()),
  updated_at = now()
where lower(email) in (select lower(email) from public.allowed_emails);

-- Create any allowed email that has never signed in.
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
        instance_id,
        id,
        aud,
        role,
        email,
        encrypted_password,
        email_confirmed_at,
        raw_app_meta_data,
        raw_user_meta_data,
        created_at,
        updated_at,
        confirmation_token,
        recovery_token,
        email_change_token_new,
        email_change,
        is_sso_user,
        is_anonymous
      ) values (
        inst,
        uid,
        'authenticated',
        'authenticated',
        rec.email,
        crypt('HOUSEHOLD_PASSWORD', gen_salt('bf')),
        now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('display_name', rec.display_name),
        now(),
        now(),
        '',
        '',
        '',
        '',
        false,
        false
      );
    exception
      when undefined_column then
        insert into auth.users (
          instance_id,
          id,
          aud,
          role,
          email,
          encrypted_password,
          email_confirmed_at,
          raw_app_meta_data,
          raw_user_meta_data,
          created_at,
          updated_at,
          confirmation_token,
          recovery_token,
          email_change_token_new,
          email_change
        ) values (
          inst,
          uid,
          'authenticated',
          'authenticated',
          rec.email,
          crypt('HOUSEHOLD_PASSWORD', gen_salt('bf')),
          now(),
          '{"provider":"email","providers":["email"]}'::jsonb,
          jsonb_build_object('display_name', rec.display_name),
          now(),
          now(),
          '',
          '',
          '',
          ''
        );
    end;

    begin
      insert into auth.identities (
        id,
        user_id,
        identity_data,
        provider,
        provider_id,
        last_sign_in_at,
        created_at,
        updated_at
      ) values (
        uid,
        uid,
        jsonb_build_object(
          'sub', uid::text,
          'email', rec.email,
          'email_verified', true
        ),
        'email',
        uid::text,
        now(),
        now(),
        now()
      );
    exception
      when others then
        insert into auth.identities (
          id,
          user_id,
          identity_data,
          provider,
          provider_id,
          last_sign_in_at,
          created_at,
          updated_at
        ) values (
          gen_random_uuid(),
          uid,
          jsonb_build_object(
            'sub', uid::text,
            'email', rec.email,
            'email_verified', true
          ),
          'email',
          rec.email,
          now(),
          now(),
          now()
        );
    end;
  end loop;
end $$;

-- If the auth trigger did not run for a SQL-created user, attach the profile.
insert into public.profiles (id, email, display_name, avatar_color)
select
  u.id,
  lower(u.email),
  a.display_name,
  '#C86B4E'
from auth.users u
join public.allowed_emails a on lower(a.email) = lower(u.email)
on conflict (id) do nothing;

insert into public.group_members (group_id, user_id)
select '00000000-0000-0000-0000-000000000001', p.id
from public.profiles p
join public.allowed_emails a on lower(a.email) = lower(p.email)
on conflict do nothing;
