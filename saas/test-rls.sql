\set ON_ERROR_STOP 0
set role authenticated;
set request.uid='00000000-0000-0000-0000-00000000000a';
select public.create_organization('Alice Consulting') as a_org \gset
insert into invitations(org_id,email,role) values (:'a_org','carol@x.io','viewer');
insert into workspaces(id,org_id,name,data) values ('w1',:'a_org','Client A','{"x":1}');
update workspaces set data='{"x":2}' where id='w1';
update workspaces set data='{"x":3}' where id='w1';
insert into workspace_documents(id,workspace_id,org_id,name,text) values ('d1','w1',:'a_org','doc','hello');
select 'alice sees', id, version, data from workspaces;
-- bob: separate tenant
set request.uid='00000000-0000-0000-0000-00000000000b';
select public.create_organization('Bob Ltd') as b_org \gset
select 'bob sees ws (expect 0)', count(*) from workspaces;
select 'bob sees docs (expect 0)', count(*) from workspace_documents;
select 'bob sees audit (expect his own only)', count(*) from audit_events where org_id=:'a_org';
update workspaces set data='{"hack":1}' where id='w1';
insert into workspaces(id,org_id,name) values ('w2',:'a_org','Bob into Alice (expect error)');
insert into memberships(org_id,user_id,role) values (:'a_org','00000000-0000-0000-0000-00000000000b','owner');
insert into audit_events(org_id,action) values (:'a_org','fake');
-- carol accepts viewer invite
set request.uid='00000000-0000-0000-0000-00000000000c';
select 'carol joined', public.accept_invitations();
select 'carol sees', id, data from workspaces;
update workspaces set data='{"viewer":1}' where id='w1';
select 'after viewer update', data from workspaces where id='w1';
select public.restore_workspace_version('w1',1);
-- alice restores and soft deletes
set request.uid='00000000-0000-0000-0000-00000000000a';
delete from audit_events;
select 'audit count still', count(*) from audit_events;
select public.restore_workspace_version('w1',1);
select 'restored', version, data from workspaces where id='w1';
select 'versions', version, data from workspace_versions order by version;
update workspaces set deleted_at=now() where id='w1';
delete from workspaces where id='w1';
select 'audit', action, detail from audit_events order by id;
update workspaces set org_id=:'b_org' where id='w1';
