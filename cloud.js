/* MesobMatrix AI cloud mode (P0): accounts, organisations, roles and shared client
   workspaces on Supabase (PostgreSQL with row-level security).
   It switches on only when config.js holds a Supabase URL and anon key, and only
   outside Claude. Without it the app keeps saving in this browser as before.
   Access rules live in the database (saas/schema.sql), so this file can be read by
   anyone without weakening them. */
(function () {
  'use strict';
  const LIB = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.1/dist/umd/supabase.js';
  const cfg = window.MM_CONFIG || {};
  const configured = !!(cfg.supabaseUrl && cfg.supabaseAnonKey) && !window.claude;
  const ORG_KEY = 'mm-cloud-org';
  let sb = null;

  const C = {
    configured,
    ready: false,   // signed in and an organisation is selected
    user: null,     // {id, email}
    orgs: [],       // [{id, name, plan, role}]
    org: null,      // current org
    error: '',
    get role() { return C.org ? C.org.role : null; },
    get canEdit() { return ['owner', 'admin', 'consultant'].includes(C.role); },
    get canManage() { return ['owner', 'admin'].includes(C.role); },
  };

  function loadLib() {
    if (window.supabase?.createClient) return Promise.resolve();
    return new Promise((res, rej) => {
      const s = document.createElement('script');
      s.src = LIB; s.onload = res; s.onerror = () => rej(new Error('Could not load the sign-in library'));
      document.head.appendChild(s);
    });
  }
  function must(r) { if (r.error) throw new Error(r.error.message || 'Request failed'); return r.data; }
  const redirect = () => location.origin + location.pathname;

  C.init = async function () {
    if (!configured) return C;
    try {
      await loadLib();
      sb = window.supabase.createClient(cfg.supabaseUrl, cfg.supabaseAnonKey, {
        auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true, flowType: 'pkce' }
      });
      const { data } = await sb.auth.getSession();
      if (data.session) await C._signedIn(data.session.user);
      // Clear the sign-in code from the address bar once it has been used.
      if (/[?&]code=/.test(location.search)) history.replaceState(null, '', location.pathname + location.hash);
    } catch (e) { C.error = e.message; }
    return C;
  };

  C._signedIn = async function (u) {
    C.user = { id: u.id, email: u.email };
    try { await sb.rpc('accept_invitations'); } catch (e) { /* no invitations */ }
    await C.refreshOrgs();
  };

  C.refreshOrgs = async function () {
    const rows = must(await sb.from('memberships').select('role, organizations(id, name, plan)').eq('user_id', C.user.id));
    C.orgs = rows.filter(r => r.organizations).map(r => ({ ...r.organizations, role: r.role }))
      .sort((a, b) => a.name.localeCompare(b.name));
    const want = localStorage.getItem(ORG_KEY);
    C.org = C.orgs.find(o => o.id === want) || C.orgs[0] || null;
    C.ready = !!C.org;
    return C.orgs;
  };

  C.setOrg = function (id) {
    const o = C.orgs.find(x => x.id === id);
    if (!o) return false;
    C.org = o; C.ready = true; localStorage.setItem(ORG_KEY, id);
    return true;
  };

  C.signIn = async function (email) {
    must(await sb.auth.signInWithOtp({ email: String(email).trim().toLowerCase(), options: { emailRedirectTo: redirect() } }));
  };
  C.signOut = async function () {
    await sb.auth.signOut();
    C.user = null; C.orgs = []; C.org = null; C.ready = false;
  };

  C.createOrg = async function (name) {
    const id = must(await sb.rpc('create_organization', { org_name: name }));
    await C.refreshOrgs(); C.setOrg(id);
    return id;
  };
  C.renameOrg = async function (name) {
    must(await sb.from('organizations').update({ name }).eq('id', C.org.id));
    await C.refreshOrgs();
  };

  /* ----- workspaces (one per client business) ----- */
  C.listWorkspaces = async function () {
    const rows = must(await sb.from('workspaces').select('id, name, updated_at')
      .eq('org_id', C.org.id).is('deleted_at', null).order('updated_at', { ascending: false }));
    return rows.map(r => ({ id: r.id, name: r.name, updated: r.updated_at }));
  };
  C.getWorkspace = async function (id) {
    const row = must(await sb.from('workspaces').select('data').eq('id', id).eq('org_id', C.org.id).is('deleted_at', null).maybeSingle());
    if (!row) return null;
    const data = row.data || {};
    if ((data.docs || []).length) {
      const texts = must(await sb.from('workspace_documents').select('id, text').eq('workspace_id', id));
      const t = Object.fromEntries(texts.map(d => [d.id, d.text]));
      data.docs = data.docs.map(d => ({ ...d, text: t[d.id] || '', saved: true }));
    }
    return data;
  };
  C.saveWorkspace = async function (id, name, data, docs) {
    if (!C.canEdit) throw new Error('read-only');
    must(await sb.from('workspaces').upsert({ id, org_id: C.org.id, name, data }, { onConflict: 'id' }));
    for (const d of docs || []) {
      if (d.saved) continue;
      must(await sb.from('workspace_documents').upsert({ id: d.id, workspace_id: id, org_id: C.org.id, name: d.name, text: (d.text || '').slice(0, 200000) }));
      d.saved = true;
    }
  };
  C.deleteWorkspace = async function (id) {
    must(await sb.from('workspaces').update({ deleted_at: new Date().toISOString() }).eq('id', id).eq('org_id', C.org.id));
  };
  C.deletedWorkspaces = async function () {
    return must(await sb.from('workspaces').select('id, name, deleted_at').eq('org_id', C.org.id).not('deleted_at', 'is', null).order('deleted_at', { ascending: false }).limit(20));
  };
  C.restoreWorkspace = async function (id) {
    must(await sb.from('workspaces').update({ deleted_at: null }).eq('id', id).eq('org_id', C.org.id));
  };
  C.versions = async function (id) {
    return must(await sb.from('workspace_versions').select('version, name, saved_at').eq('workspace_id', id).order('version', { ascending: false }).limit(30));
  };
  C.restoreVersion = async function (id, version) {
    must(await sb.rpc('restore_workspace_version', { ws: id, ver: version }));
  };

  /* ----- people and roles ----- */
  C.members = async function () {
    return must(await sb.from('memberships').select('user_id, email, role, created_at').eq('org_id', C.org.id).order('created_at'));
  };
  C.invitations = async function () {
    if (!C.canManage) return [];
    return must(await sb.from('invitations').select('id, email, role, created_at').eq('org_id', C.org.id).order('created_at'));
  };
  C.invite = async function (email, role) {
    const em = String(email).trim().toLowerCase();
    must(await sb.from('invitations').insert({ org_id: C.org.id, email: em, role }));
    C.log('member.invited', { email: em, role });
  };
  C.cancelInvite = async function (id) { must(await sb.from('invitations').delete().eq('id', id)); };
  C.setRole = async function (userId, role) {
    must(await sb.from('memberships').update({ role }).eq('org_id', C.org.id).eq('user_id', userId));
  };
  C.removeMember = async function (userId) {
    must(await sb.from('memberships').delete().eq('org_id', C.org.id).eq('user_id', userId));
  };

  /* ----- audit ----- */
  C.log = function (action, detail, workspaceId) {
    if (!C.ready) return;
    sb.from('audit_events').insert({ org_id: C.org.id, workspace_id: workspaceId || null, actor: C.user.id, action, detail: detail || {} })
      .then(() => {}, () => {});
  };
  C.audit = async function (limit) {
    return must(await sb.from('audit_events').select('id, workspace_id, actor, action, detail, at').eq('org_id', C.org.id).order('at', { ascending: false }).limit(limit || 50));
  };

  window.MMCloud = C;
})();
