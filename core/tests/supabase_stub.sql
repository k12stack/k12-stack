-- Minimal stand-in for the parts of Supabase the migrations use, so tests run on plain Postgres 16.
-- Not used on Supabase itself.
create schema if not exists auth;
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create table if not exists auth.users (id uuid primary key, email text, is_anonymous boolean not null default false, email_confirmed_at timestamptz, last_sign_in_at timestamptz, created_at timestamptz default now(), raw_user_meta_data jsonb default '{}');
-- Like Supabase: the claims arrive as request.jwt.claims (JSON) or the older request.jwt.claim.sub
create or replace function auth.jwt() returns jsonb language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb,
                  jsonb_build_object('sub', nullif(current_setting('request.jwt.claim.sub', true), '')))
$$;
create or replace function auth.uid() returns uuid language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''),
                  nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
$$;
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
end $$;
grant usage on schema public, auth, extensions to anon, authenticated, service_role;
grant execute on function auth.uid(), auth.jwt() to anon, authenticated;
-- Supabase grants table access to these roles by default and relies on row-level security
alter default privileges in schema public grant select, insert, update, delete on tables to anon, authenticated;
-- Not service_role: the hosted database gives a server function's own account only the tables a migration grants it
-- (0205, 0331), so a missing grant has to fail here too.
alter default privileges in schema public grant usage, select on sequences to anon, authenticated, service_role;
-- pg_cron, pg_net and Storage, as far as the migrations use them (schedules are recorded, never run)
create schema if not exists cron;
create table if not exists cron.job (jobid bigserial primary key, jobname text unique, schedule text, command text);
create or replace function cron.schedule(p_name text, p_schedule text, p_command text) returns bigint language sql as $$
  insert into cron.job (jobname, schedule, command) values (p_name, p_schedule, p_command)
  on conflict (jobname) do update set schedule = excluded.schedule, command = excluded.command returning jobid $$;
create or replace function cron.unschedule(p_job bigint) returns boolean language sql as $$ with d as (delete from cron.job where jobid = p_job returning 1) select exists (select 1 from d) $$;
create or replace function cron.unschedule(p_name text) returns boolean language sql as $$ with d as (delete from cron.job where jobname = p_name returning 1) select exists (select 1 from d) $$;
create schema if not exists net;
create or replace function net.http_post(url text, body jsonb default '{}', params jsonb default '{}', headers jsonb default '{}', timeout_milliseconds int default 5000)
  returns bigint language sql as $$ select 0::bigint $$;
create schema if not exists storage;
create table if not exists storage.buckets (id text primary key, name text, public boolean default false, file_size_limit bigint, allowed_mime_types text[], created_at timestamptz default now());
create table if not exists storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text references storage.buckets(id), name text, owner uuid, metadata jsonb, created_at timestamptz default now());
alter table storage.objects enable row level security;
create or replace function storage.foldername(name text) returns text[] language sql immutable as $$ select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
grant usage on schema storage, cron, net to anon, authenticated, service_role;
-- Like Supabase: every new function in public is executable by these roles through default privileges.
-- Migrations must close what browsers shouldn't call (0083; docs/audits/2026-11-schema-drift.md, section 3.1).
-- Not service_role: on the hosted database a server function's own account gets only what a migration grants it
-- (pg_default_acl there names no service_role for functions), so the tests must not grant it either (0216).
alter default privileges in schema public grant execute on functions to anon, authenticated;
