-- Prefer supabase/household_login.sql.
-- That file sets Keval, Devansh, and Dhruvi and creates their password logins.

insert into public.allowed_emails (email, display_name) values
  ('keval@hearth.home', 'Keval'),
  ('devansh@hearth.home', 'Devansh'),
  ('dhruvi@hearth.home', 'Dhruvi')
on conflict (email) do update
set display_name = excluded.display_name;
