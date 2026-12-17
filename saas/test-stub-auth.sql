create role anon nologin; create role authenticated nologin;
create schema auth; grant usage on schema auth to authenticated, anon;
create table auth.users(id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.uid', true),'')::uuid $$;
grant execute on function auth.uid() to authenticated, anon;
grant usage on schema public to authenticated, anon;
alter default privileges in schema public grant all on tables to authenticated;
alter default privileges in schema public grant all on sequences to authenticated;
insert into auth.users values ('00000000-0000-0000-0000-00000000000a','alice@x.io'),('00000000-0000-0000-0000-00000000000b','bob@y.io'),('00000000-0000-0000-0000-00000000000c','carol@x.io');
