-- Lumora Saga – Online-Backend (Supabase / PostgreSQL)
-- Alle Tabellen sind per RLS gesperrt; Zugriff nur über SECURITY-DEFINER-Funktionen mit Charakter-Geheimnis.

-- Datenbank: Supabase-Projekt „games“ (Organisation „Games“), eigener Bereich je Spiel.
-- Tabellen liegen im Schema lumora_saga (nicht über die API erreichbar), in public stehen nur die Funktionen, die das Spiel aufruft.

create extension if not exists pgcrypto with schema extensions;

create schema if not exists lumora_saga;
revoke all on schema lumora_saga from public;
grant usage on schema lumora_saga to service_role;

create table if not exists lumora_saga.lumora_guilds (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  master_id uuid not null,
  emblem int not null default 0,
  notice text not null default '',
  created_at timestamptz not null default now()
);
create unique index if not exists lumora_guilds_name_uq on lumora_saga.lumora_guilds (lower(name));

create table if not exists lumora_saga.lumora_parties (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  leader_id uuid not null,
  created_at timestamptz not null default now()
);

create table if not exists lumora_saga.lumora_chars (
  id uuid primary key default gen_random_uuid(),
  secret_hash text not null,
  name text not null,
  job text not null default 'novice',
  blv int not null default 1,
  data jsonb not null default '{}'::jsonb,
  guild_id uuid references lumora_saga.lumora_guilds(id) on delete set null,
  party_id uuid references lumora_saga.lumora_parties(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists lumora_chars_name_uq on lumora_saga.lumora_chars (lower(name));

create table if not exists lumora_saga.lumora_invites (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('guild','party')),
  target_id uuid not null references lumora_saga.lumora_chars(id) on delete cascade,
  group_id uuid not null,
  from_name text not null,
  created_at timestamptz not null default now()
);

alter table lumora_saga.lumora_guilds enable row level security;
alter table lumora_saga.lumora_parties enable row level security;
alter table lumora_saga.lumora_chars enable row level security;
alter table lumora_saga.lumora_invites enable row level security;

create or replace function lumora_saga._lumora_auth(p_id uuid, p_secret text)
returns lumora_saga.lumora_chars language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars;
begin
  select * into c from lumora_saga.lumora_chars where id = p_id;
  if c.id is null or c.secret_hash <> encode(extensions.digest(p_secret, 'sha256'), 'hex') then
    raise exception 'auth_failed';
  end if;
  return c;
end $$;

create or replace function public.lumora_register(p_name text, p_secret text, p_data jsonb)
returns uuid language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare new_id uuid; n text := btrim(p_name);
begin
  if length(n) < 2 or length(n) > 16 or n !~ '^[A-Za-z0-9ÄÖÜäöüß _-]+$' then raise exception 'bad_name'; end if;
  if length(p_secret) < 24 then raise exception 'bad_secret'; end if;
  if exists (select 1 from lumora_saga.lumora_chars where lower(name) = lower(n)) then raise exception 'name_taken'; end if;
  insert into lumora_saga.lumora_chars (secret_hash, name, data, job, blv)
  values (encode(extensions.digest(p_secret, 'sha256'), 'hex'), n, coalesce(p_data, '{}'::jsonb),
          coalesce(p_data->>'job', 'novice'), coalesce((p_data->>'blv')::int, 1))
  returning id into new_id;
  return new_id;
end $$;

create or replace function public.lumora_save(p_id uuid, p_secret text, p_data jsonb)
returns timestamptz language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars; ts timestamptz := now();
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  if octet_length(p_data::text) > 200000 then raise exception 'too_large'; end if;
  update lumora_saga.lumora_chars set data = p_data, job = coalesce(p_data->>'job', job),
    blv = coalesce((p_data->>'blv')::int, blv), updated_at = ts where id = p_id;
  return ts;
end $$;

create or replace function public.lumora_load(p_id uuid, p_secret text)
returns jsonb language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  return jsonb_build_object('name', c.name, 'data', c.data, 'updated_at', c.updated_at,
    'guild', (select to_jsonb(g) from (select id, name, emblem, notice, master_id from lumora_saga.lumora_guilds where id = c.guild_id) g),
    'party', (select to_jsonb(p) from (select id, name, leader_id from lumora_saga.lumora_parties where id = c.party_id) p));
end $$;

create or replace function public.lumora_group_info(p_id uuid, p_secret text)
returns jsonb language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  return jsonb_build_object(
    'guild', (select to_jsonb(g) from (select id, name, emblem, notice, master_id from lumora_saga.lumora_guilds where id = c.guild_id) g),
    'guild_members', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'job', job, 'blv', blv) order by blv desc)
        from lumora_saga.lumora_chars where c.guild_id is not null and guild_id = c.guild_id), '[]'::jsonb),
    'party', (select to_jsonb(p) from (select id, name, leader_id from lumora_saga.lumora_parties where id = c.party_id) p),
    'party_members', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'job', job, 'blv', blv) order by name)
        from lumora_saga.lumora_chars where c.party_id is not null and party_id = c.party_id), '[]'::jsonb),
    'invites', coalesce((select jsonb_agg(jsonb_build_object('id', i.id, 'kind', i.kind, 'from', i.from_name,
        'group', coalesce((select name from lumora_saga.lumora_guilds where id = i.group_id), (select name from lumora_saga.lumora_parties where id = i.group_id))))
        from lumora_saga.lumora_invites i where i.target_id = c.id and i.created_at > now() - interval '1 day'), '[]'::jsonb));
end $$;

create or replace function public.lumora_create_group(p_id uuid, p_secret text, p_kind text, p_name text, p_emblem int default 0)
returns uuid language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars; gid uuid; n text := btrim(p_name);
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  if length(n) < 2 or length(n) > 20 then raise exception 'bad_name'; end if;
  if p_kind = 'guild' then
    if c.guild_id is not null then raise exception 'already_member'; end if;
    if exists (select 1 from lumora_saga.lumora_guilds where lower(name) = lower(n)) then raise exception 'name_taken'; end if;
    insert into lumora_saga.lumora_guilds (name, master_id, emblem) values (n, c.id, coalesce(p_emblem, 0) % 8) returning id into gid;
    update lumora_saga.lumora_chars set guild_id = gid where id = c.id;
  elsif p_kind = 'party' then
    if c.party_id is not null then raise exception 'already_member'; end if;
    insert into lumora_saga.lumora_parties (name, leader_id) values (n, c.id) returning id into gid;
    update lumora_saga.lumora_chars set party_id = gid where id = c.id;
  else raise exception 'bad_kind'; end if;
  return gid;
end $$;

create or replace function public.lumora_invite(p_id uuid, p_secret text, p_kind text, p_target_name text)
returns uuid language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars; t lumora_saga.lumora_chars; gid uuid;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  gid := case when p_kind = 'guild' then c.guild_id when p_kind = 'party' then c.party_id end;
  if gid is null then raise exception 'not_member'; end if;
  select * into t from lumora_saga.lumora_chars where lower(name) = lower(btrim(p_target_name));
  if t.id is null then raise exception 'unknown_player'; end if;
  if (p_kind = 'guild' and t.guild_id is not null) or (p_kind = 'party' and t.party_id is not null) then raise exception 'target_busy'; end if;
  if p_kind = 'party' and (select count(*) from lumora_saga.lumora_chars where party_id = gid) >= 12 then raise exception 'full'; end if;
  if p_kind = 'guild' and (select count(*) from lumora_saga.lumora_chars where guild_id = gid) >= 40 then raise exception 'full'; end if;
  delete from lumora_saga.lumora_invites where target_id = t.id and kind = p_kind;
  insert into lumora_saga.lumora_invites (kind, target_id, group_id, from_name) values (p_kind, t.id, gid, c.name);
  return t.id;
end $$;

create or replace function public.lumora_answer_invite(p_id uuid, p_secret text, p_invite uuid, p_accept boolean)
returns uuid language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars; i lumora_saga.lumora_invites;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  select * into i from lumora_saga.lumora_invites where id = p_invite and target_id = c.id;
  if i.id is null then raise exception 'no_invite'; end if;
  delete from lumora_saga.lumora_invites where id = i.id;
  if not p_accept then return null; end if;
  if i.kind = 'guild' then
    if c.guild_id is not null then raise exception 'already_member'; end if;
    update lumora_saga.lumora_chars set guild_id = i.group_id where id = c.id;
  else
    if c.party_id is not null then raise exception 'already_member'; end if;
    update lumora_saga.lumora_chars set party_id = i.group_id where id = c.id;
  end if;
  return i.group_id;
end $$;

create or replace function public.lumora_leave_group(p_id uuid, p_secret text, p_kind text)
returns void language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars; gid uuid; nxt uuid;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  if p_kind = 'guild' then
    gid := c.guild_id;
    update lumora_saga.lumora_chars set guild_id = null where id = c.id;
    if gid is not null and (select master_id from lumora_saga.lumora_guilds where id = gid) = c.id then
      select id into nxt from lumora_saga.lumora_chars where guild_id = gid order by blv desc limit 1;
      if nxt is null then delete from lumora_saga.lumora_guilds where id = gid;
      else update lumora_saga.lumora_guilds set master_id = nxt where id = gid; end if;
    end if;
  else
    gid := c.party_id;
    update lumora_saga.lumora_chars set party_id = null where id = c.id;
    if gid is not null then
      select id into nxt from lumora_saga.lumora_chars where party_id = gid limit 1;
      if nxt is null then delete from lumora_saga.lumora_parties where id = gid;
      elsif (select leader_id from lumora_saga.lumora_parties where id = gid) = c.id then
        update lumora_saga.lumora_parties set leader_id = nxt where id = gid; end if;
    end if;
  end if;
end $$;

create or replace function public.lumora_kick(p_id uuid, p_secret text, p_kind text, p_target uuid)
returns void language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  if p_kind = 'guild' then
    if (select master_id from lumora_saga.lumora_guilds where id = c.guild_id) is distinct from c.id then raise exception 'not_leader'; end if;
    update lumora_saga.lumora_chars set guild_id = null where id = p_target and guild_id = c.guild_id and id <> c.id;
  else
    if (select leader_id from lumora_saga.lumora_parties where id = c.party_id) is distinct from c.id then raise exception 'not_leader'; end if;
    update lumora_saga.lumora_chars set party_id = null where id = p_target and party_id = c.party_id and id <> c.id;
  end if;
end $$;

create or replace function public.lumora_guild_notice(p_id uuid, p_secret text, p_notice text)
returns void language plpgsql security definer set search_path = lumora_saga, extensions, pg_temp as $$
declare c lumora_saga.lumora_chars;
begin
  c := lumora_saga._lumora_auth(p_id, p_secret);
  update lumora_saga.lumora_guilds set notice = left(coalesce(p_notice, ''), 200) where id = c.guild_id and master_id = c.id;
end $$;

create or replace function public.lumora_ranking()
returns jsonb language sql security definer set search_path = lumora_saga, extensions, pg_temp as $$
  select coalesce(jsonb_agg(r), '[]'::jsonb) from (
    select c.name, c.job, c.blv, g.name as guild from lumora_saga.lumora_chars c
    left join lumora_saga.lumora_guilds g on g.id = c.guild_id order by c.blv desc, c.updated_at asc limit 20) r;
$$;

revoke all on all tables in schema lumora_saga from anon, authenticated;
revoke all on function lumora_saga._lumora_auth(uuid, text) from public, anon, authenticated;
grant execute on function public.lumora_register(text, text, jsonb), public.lumora_save(uuid, text, jsonb),
  public.lumora_load(uuid, text), public.lumora_group_info(uuid, text), public.lumora_create_group(uuid, text, text, text, int),
  public.lumora_invite(uuid, text, text, text), public.lumora_answer_invite(uuid, text, uuid, boolean),
  public.lumora_leave_group(uuid, text, text), public.lumora_kick(uuid, text, text, uuid),
  public.lumora_guild_notice(uuid, text, text), public.lumora_ranking() to anon, authenticated;
