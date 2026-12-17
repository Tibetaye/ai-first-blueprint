-- MesobMatrix AI: P0 commercial foundation (Supabase / PostgreSQL)
-- Run once in the Supabase SQL editor of a new project (free tier is enough).
-- Gives: organisations, members with roles, client workspaces, document text,
-- version history (point-in-time restore per workspace) and an append-only audit log.
-- Every table has row-level security: a user only ever sees rows of organisations
-- they belong to, enforced by the database, not by the browser.

create extension if not exists pgcrypto;

-- ---------- tables ----------
create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 120),
  plan text not null default 'pilot' check (plan in ('pilot','starter','professional','agency','enterprise')),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now()
);

-- owner: billing, members, delete | admin: members | consultant: edit workspaces | viewer: read only (e.g. a client)
create table if not exists public.memberships (
  org_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null,
  role text not null check (role in ('owner','admin','consultant','viewer')),
  email text,
  created_at timestamptz not null default now(),
  primary key (org_id, user_id)
);
create index if not exists memberships_user on public.memberships(user_id);

create table if not exists public.invitations (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  email text not null check (email = lower(trim(email)) and position('@' in email) > 1),
  role text not null check (role in ('admin','consultant','viewer')),
  invited_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  unique (org_id, email)
);

-- One workspace = one client engagement (a business being assessed).
-- data holds the app's workspace document; P1/P2 will move assessments,
-- opportunities and business cases into their own tables.
create table if not exists public.workspaces (
  id text primary key default gen_random_uuid()::text,
  org_id uuid not null references public.organizations(id) on delete cascade,
  name text not null default 'Untitled business',
  data jsonb not null default '{}'::jsonb,
  version integer not null default 1,
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index if not exists workspaces_org on public.workspaces(org_id) where deleted_at is null;

create table if not exists public.workspace_documents (
  id text primary key,
  workspace_id text not null references public.workspaces(id) on delete cascade,
  org_id uuid not null references public.organizations(id) on delete cascade,
  name text,
  text text check (length(text) <= 200000),
  created_at timestamptz not null default now()
);
create index if not exists wsdocs_ws on public.workspace_documents(workspace_id);

-- Automatic snapshot of the previous state on every save (kept: last 30 per workspace).
create table if not exists public.workspace_versions (
  id bigint generated always as identity primary key,
  workspace_id text not null references public.workspaces(id) on delete cascade,
  org_id uuid not null,
  version integer not null,
  name text,
  data jsonb not null,
  saved_by uuid,
  saved_at timestamptz not null
);
create index if not exists wsver_ws on public.workspace_versions(workspace_id, version desc);

-- Append-only: no update or delete policy exists, so nobody can change history from the app.
create table if not exists public.audit_events (
  id bigint generated always as identity primary key,
  org_id uuid not null references public.organizations(id) on delete cascade,
  workspace_id text,
  actor uuid default auth.uid(),
  action text not null check (length(action) <= 80),
  detail jsonb not null default '{}'::jsonb,
  at timestamptz not null default now()
);
create index if not exists audit_org on public.audit_events(org_id, at desc);

-- ---------- helpers (security definer so policies do not recurse) ----------
create or replace function public.org_role(o uuid) returns text
language sql stable security definer set search_path = public as $$
  select role from memberships where org_id = o and user_id = auth.uid()
$$;
create or replace function public.is_member(o uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from memberships where org_id = o and user_id = auth.uid())
$$;
create or replace function public.can_edit(o uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.org_role(o) in ('owner','admin','consultant'), false)
$$;
create or replace function public.can_manage(o uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.org_role(o) in ('owner','admin'), false)
$$;

-- ---------- row-level security ----------
alter table public.organizations enable row level security;
alter table public.memberships enable row level security;
alter table public.invitations enable row level security;
alter table public.workspaces enable row level security;
alter table public.workspace_documents enable row level security;
alter table public.workspace_versions enable row level security;
alter table public.audit_events enable row level security;

drop policy if exists org_read on public.organizations;
create policy org_read on public.organizations for select to authenticated using (public.is_member(id));
drop policy if exists org_update on public.organizations;
create policy org_update on public.organizations for update to authenticated
  using (public.org_role(id) = 'owner') with check (public.org_role(id) = 'owner');
-- organisations are created through create_organization(), so no insert policy.

drop policy if exists mem_read on public.memberships;
create policy mem_read on public.memberships for select to authenticated using (public.is_member(org_id));
drop policy if exists mem_update on public.memberships;
create policy mem_update on public.memberships for update to authenticated
  using (public.can_manage(org_id) and role <> 'owner') with check (public.can_manage(org_id) and role <> 'owner');
drop policy if exists mem_delete on public.memberships;
create policy mem_delete on public.memberships for delete to authenticated
  using ((public.can_manage(org_id) and role <> 'owner') or user_id = auth.uid() and role <> 'owner');

drop policy if exists inv_read on public.invitations;
create policy inv_read on public.invitations for select to authenticated using (public.can_manage(org_id));
drop policy if exists inv_insert on public.invitations;
create policy inv_insert on public.invitations for insert to authenticated with check (public.can_manage(org_id));
drop policy if exists inv_delete on public.invitations;
create policy inv_delete on public.invitations for delete to authenticated using (public.can_manage(org_id));

drop policy if exists ws_read on public.workspaces;
create policy ws_read on public.workspaces for select to authenticated using (public.is_member(org_id));
drop policy if exists ws_insert on public.workspaces;
create policy ws_insert on public.workspaces for insert to authenticated with check (public.can_edit(org_id));
drop policy if exists ws_update on public.workspaces;
create policy ws_update on public.workspaces for update to authenticated
  using (public.can_edit(org_id)) with check (public.can_edit(org_id));
-- no delete policy: workspaces are soft-deleted (deleted_at) and can be restored.

drop policy if exists doc_read on public.workspace_documents;
create policy doc_read on public.workspace_documents for select to authenticated using (public.is_member(org_id));
drop policy if exists doc_write on public.workspace_documents;
create policy doc_write on public.workspace_documents for insert to authenticated with check (public.can_edit(org_id));
drop policy if exists doc_update on public.workspace_documents;
create policy doc_update on public.workspace_documents for update to authenticated
  using (public.can_edit(org_id)) with check (public.can_edit(org_id));
drop policy if exists doc_delete on public.workspace_documents;
create policy doc_delete on public.workspace_documents for delete to authenticated using (public.can_edit(org_id));

drop policy if exists ver_read on public.workspace_versions;
create policy ver_read on public.workspace_versions for select to authenticated using (public.is_member(org_id));

drop policy if exists audit_read on public.audit_events;
create policy audit_read on public.audit_events for select to authenticated using (public.is_member(org_id));
drop policy if exists audit_insert on public.audit_events;
create policy audit_insert on public.audit_events for insert to authenticated
  with check (public.is_member(org_id) and actor = auth.uid());

-- ---------- triggers: integrity, versions, audit ----------
create or replace function public.ws_before() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' then
    if new.org_id <> old.org_id then raise exception 'A workspace cannot move to another organisation'; end if;
    new.version := old.version + 1;
    new.created_by := old.created_by; new.created_at := old.created_at;
    insert into workspace_versions(workspace_id, org_id, version, name, data, saved_by, saved_at)
      values (old.id, old.org_id, old.version, old.name, old.data, old.updated_by, old.updated_at);
    delete from workspace_versions where workspace_id = old.id and version <= old.version - 30;
  else
    new.version := 1; new.created_by := auth.uid(); new.created_at := now();
  end if;
  new.updated_by := auth.uid(); new.updated_at := now();
  return new;
end $$;
drop trigger if exists ws_before on public.workspaces;
create trigger ws_before before insert or update on public.workspaces for each row execute function public.ws_before();

create or replace function public.ws_audit() returns trigger
language plpgsql security definer set search_path = public as $$
declare a text;
begin
  a := case when tg_op = 'INSERT' then 'workspace.created'
            when new.deleted_at is not null and old.deleted_at is null then 'workspace.deleted'
            when new.deleted_at is null and old.deleted_at is not null then 'workspace.restored'
            else null end;
  -- ordinary saves are kept as versions, not audit rows, to keep the log readable
  if a is not null then
    insert into audit_events(org_id, workspace_id, actor, action, detail)
      values (new.org_id, new.id, auth.uid(), a, jsonb_build_object('name', new.name));
  end if;
  return null;
end $$;
drop trigger if exists ws_audit on public.workspaces;
create trigger ws_audit after insert or update on public.workspaces for each row execute function public.ws_audit();

create or replace function public.doc_check() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists(select 1 from workspaces w where w.id = new.workspace_id and w.org_id = new.org_id) then
    raise exception 'Document and workspace belong to different organisations';
  end if;
  return new;
end $$;
drop trigger if exists doc_check on public.workspace_documents;
create trigger doc_check before insert or update on public.workspace_documents for each row execute function public.doc_check();

create or replace function public.mem_audit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    insert into audit_events(org_id, actor, action, detail) values (old.org_id, auth.uid(), 'member.removed', jsonb_build_object('email', old.email, 'role', old.role));
    return old;
  end if;
  insert into audit_events(org_id, actor, action, detail) values (new.org_id, auth.uid(),
    case when tg_op = 'INSERT' then 'member.added' else 'member.role_changed' end,
    jsonb_build_object('email', new.email, 'role', new.role));
  return new;
end $$;
drop trigger if exists mem_audit on public.memberships;
create trigger mem_audit after insert or update or delete on public.memberships for each row execute function public.mem_audit();

-- ---------- functions the app calls ----------
create or replace function public.create_organization(org_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare o uuid; em text;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  select email into em from auth.users where id = auth.uid();
  insert into organizations(name, created_by) values (trim(org_name), auth.uid()) returning id into o;
  insert into memberships(org_id, user_id, role, email) values (o, auth.uid(), 'owner', em);
  return o;
end $$;

-- Joins every organisation that invited the signed-in user's email address.
create or replace function public.accept_invitations() returns integer
language plpgsql security definer set search_path = public as $$
declare em text; n integer := 0; r record;
begin
  if auth.uid() is null then return 0; end if;
  select lower(email) into em from auth.users where id = auth.uid();
  if em is null then return 0; end if;
  for r in select * from invitations where email = em loop
    insert into memberships(org_id, user_id, role, email) values (r.org_id, auth.uid(), r.role, em)
      on conflict (org_id, user_id) do nothing;
    delete from invitations where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- Restores a workspace to an earlier version (the current state is itself kept as a version).
create or replace function public.restore_workspace_version(ws text, ver integer) returns void
language plpgsql security invoker set search_path = public as $$
declare v record;
begin
  select * into v from workspace_versions where workspace_id = ws and version = ver;
  if v is null then raise exception 'Version not found'; end if;
  if not public.can_edit(v.org_id) then raise exception 'Only owners, admins and consultants can restore'; end if;
  update workspaces set data = v.data, name = coalesce(v.name, name), deleted_at = null where id = ws;
  insert into audit_events(org_id, workspace_id, actor, action, detail)
    values (v.org_id, ws, auth.uid(), 'workspace.version_restored', jsonb_build_object('version', ver));
end $$;

revoke all on function public.create_organization(text) from public, anon;
revoke all on function public.accept_invitations() from public, anon;
revoke all on function public.restore_workspace_version(text, integer) from public, anon;
grant execute on function public.create_organization(text) to authenticated;
grant execute on function public.accept_invitations() to authenticated;
grant execute on function public.restore_workspace_version(text, integer) to authenticated;
