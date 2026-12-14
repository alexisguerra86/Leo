-- Power Life × Leo v30 — nube (Supabase, proyecto asistencia-ludica, separado de la escuela)
-- Todo vive en el esquema privado "leo" (NO expuesto por la API) y se usa solo mediante
-- funciones public.leo_cloud_* SECURITY DEFINER. No toca tablas ni auth de asistencia-ludica.

create schema if not exists leo;
revoke all on schema leo from public, anon, authenticated;

create table if not exists leo.accounts (
  username    text primary key check (username ~ '^[a-z0-9._-]{3,32}$'),
  secret_hash text not null,                 -- bcrypt( sha256('leo-nube-v30:'||usuario||':'||contraseña) )
  data        jsonb not null default '{}'::jsonb,
  updated     bigint not null default 0,     -- ms; crece siempre (concurrencia optimista)
  created_at  timestamptz not null default now(),
  saved_at    timestamptz not null default now()
);
create table if not exists leo.tokens (
  token_hash text primary key,               -- sha256 del token (el token solo lo tiene el teléfono)
  username   text not null references leo.accounts(username) on delete cascade,
  device     text,
  created_at timestamptz not null default now(),
  last_used  timestamptz not null default now()
);
create index if not exists leo_tokens_user on leo.tokens(username);
create table if not exists leo.fails (
  username text not null,
  at       timestamptz not null default now()
);
create index if not exists leo_fails_user_at on leo.fails(username, at);

alter table leo.accounts enable row level security;
alter table leo.tokens   enable row level security;
alter table leo.fails    enable row level security;
revoke all on all tables in schema leo from public, anon, authenticated;

-- helpers (privados)
create or replace function leo._norm(p text) returns text language sql immutable as $$
  select lower(trim(coalesce(p, '')))
$$;
create or replace function leo._hash(p text) returns text language sql immutable as $$
  select encode(extensions.digest(coalesce(p, ''), 'sha256'), 'hex')
$$;
create or replace function leo._new_token(p_user text, p_device text) returns text
language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare t text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  insert into leo.tokens(token_hash, username, device) values (leo._hash(t), p_user, left(coalesce(p_device, ''), 80));
  -- máx. 20 teléfonos/sesiones por cuenta
  delete from leo.tokens where username = p_user and token_hash in (
    select token_hash from leo.tokens where username = p_user order by last_used desc offset 20);
  return t;
end $$;
create or replace function leo._user_of(p_token text) returns text
language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text;
begin
  if p_token is null or length(p_token) <> 64 then return null; end if;
  update leo.tokens set last_used = now() where token_hash = leo._hash(p_token) returning username into u;
  return u;
end $$;
revoke all on all functions in schema leo from public, anon, authenticated;

-- ===== API pública (anon) =====
create or replace function public.leo_cloud_signup(p_user text, p_secret text, p_data jsonb, p_updated bigint, p_device text default null)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text := leo._norm(p_user); upd bigint;
begin
  if u !~ '^[a-z0-9._-]{3,32}$' then return jsonb_build_object('ok', false, 'error', 'usuario'); end if;
  if p_secret is null or p_secret !~ '^[0-9a-f]{64}$' then return jsonb_build_object('ok', false, 'error', 'secreto'); end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' then return jsonb_build_object('ok', false, 'error', 'datos'); end if;
  if octet_length(p_data::text) > 4000000 then return jsonb_build_object('ok', false, 'error', 'grande'); end if;
  if (select count(*) from leo.accounts where created_at > now() - interval '1 hour') >= 60 then
    return jsonb_build_object('ok', false, 'error', 'ocupado'); end if;
  if exists (select 1 from leo.accounts where username = u) then return jsonb_build_object('ok', false, 'error', 'existe'); end if;
  upd := greatest(coalesce(p_updated, 0), 1);
  insert into leo.accounts(username, secret_hash, data, updated) values (u, extensions.crypt(p_secret, extensions.gen_salt('bf', 10)), p_data, upd);
  return jsonb_build_object('ok', true, 'user', u, 'token', leo._new_token(u, p_device), 'updated', upd);
end $$;

create or replace function public.leo_cloud_login(p_user text, p_secret text, p_device text default null)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text := leo._norm(p_user); a leo.accounts;
begin
  if (select count(*) from leo.fails where username = u and at > now() - interval '15 minutes') >= 10 then
    return jsonb_build_object('ok', false, 'error', 'bloqueado'); end if;
  select * into a from leo.accounts where username = u;
  if not found or p_secret is null or a.secret_hash <> extensions.crypt(p_secret, a.secret_hash) then
    insert into leo.fails(username) values (u);
    delete from leo.fails where at < now() - interval '1 day';
    return jsonb_build_object('ok', false, 'error', 'credenciales');
  end if;
  delete from leo.fails where username = u;
  return jsonb_build_object('ok', true, 'user', u, 'token', leo._new_token(u, p_device), 'updated', a.updated, 'data', a.data);
end $$;

create or replace function public.leo_cloud_meta(p_token text)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text := leo._user_of(p_token); upd bigint;
begin
  if u is null then return jsonb_build_object('ok', false, 'error', 'token'); end if;
  select updated into upd from leo.accounts where username = u;
  return jsonb_build_object('ok', true, 'user', u, 'updated', upd);
end $$;

create or replace function public.leo_cloud_pull(p_token text)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text := leo._user_of(p_token); a leo.accounts;
begin
  if u is null then return jsonb_build_object('ok', false, 'error', 'token'); end if;
  select * into a from leo.accounts where username = u;
  return jsonb_build_object('ok', true, 'user', u, 'updated', a.updated, 'data', a.data);
end $$;

-- p_base = versión de la nube sobre la que se hicieron los cambios; si la nube cambió desde entonces
-- (otro teléfono) responde conflict y el teléfono decide (gana lo más nuevo). p_force = sobrescribir.
create or replace function public.leo_cloud_push(p_token text, p_data jsonb, p_updated bigint, p_base bigint, p_force boolean default false)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text := leo._user_of(p_token); cur bigint; upd bigint;
begin
  if u is null then return jsonb_build_object('ok', false, 'error', 'token'); end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' then return jsonb_build_object('ok', false, 'error', 'datos'); end if;
  if octet_length(p_data::text) > 4000000 then return jsonb_build_object('ok', false, 'error', 'grande'); end if;
  select updated into cur from leo.accounts where username = u for update;
  if not coalesce(p_force, false) and cur <> coalesce(p_base, -1) then
    return jsonb_build_object('ok', false, 'error', 'conflict', 'updated', cur);
  end if;
  upd := greatest(coalesce(p_updated, 0), cur + 1);
  update leo.accounts set data = p_data, updated = upd, saved_at = now() where username = u;
  return jsonb_build_object('ok', true, 'updated', upd);
end $$;

create or replace function public.leo_cloud_logout(p_token text)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
begin
  delete from leo.tokens where token_hash = leo._hash(p_token);
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.leo_cloud_delete(p_token text)
returns jsonb language plpgsql security definer set search_path = leo, extensions, pg_temp as $$
declare u text := leo._user_of(p_token);
begin
  if u is null then return jsonb_build_object('ok', false, 'error', 'token'); end if;
  delete from leo.accounts where username = u;
  return jsonb_build_object('ok', true);
end $$;

revoke all on function public.leo_cloud_signup(text, text, jsonb, bigint, text) from public;
revoke all on function public.leo_cloud_login(text, text, text) from public;
revoke all on function public.leo_cloud_meta(text) from public;
revoke all on function public.leo_cloud_pull(text) from public;
revoke all on function public.leo_cloud_push(text, jsonb, bigint, bigint, boolean) from public;
revoke all on function public.leo_cloud_logout(text) from public;
revoke all on function public.leo_cloud_delete(text) from public;
grant execute on function public.leo_cloud_signup(text, text, jsonb, bigint, text) to anon, authenticated;
grant execute on function public.leo_cloud_login(text, text, text) to anon, authenticated;
grant execute on function public.leo_cloud_meta(text) to anon, authenticated;
grant execute on function public.leo_cloud_pull(text) to anon, authenticated;
grant execute on function public.leo_cloud_push(text, jsonb, bigint, bigint, boolean) to anon, authenticated;
grant execute on function public.leo_cloud_logout(text) to anon, authenticated;
grant execute on function public.leo_cloud_delete(text) to anon, authenticated;
notify pgrst, 'reload schema';
