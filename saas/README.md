# MesobMatrix AI cloud mode (P0 foundation)

This folder turns the public app into a multi-user product: consultants sign in, belong to an
organisation, and share client workspaces with role-based access. It costs nothing to run on
Supabase's free plan.

## What you get

| Plan item (P0) | How it is done |
| --- | --- |
| Secure cloud database | Supabase PostgreSQL. Tables in `schema.sql`. |
| Accounts | Email sign-in links (no passwords), handled by Supabase Auth. |
| Organisations and multi-tenant workspaces | `organizations`, `memberships`, `workspaces` (one per client business). |
| Role-based access and data isolation | Roles: owner, admin, consultant, viewer. Row-level security in the database, so one organisation can never read another's rows, even with a modified browser. |
| Persistent project records | Each client workspace, and the text of uploaded documents, is stored per organisation. |
| Backups | Every save keeps the previous version (last 30 per workspace), restorable from the app. Deleted businesses can be restored. Export JSON stays available. |
| Audit logging | `audit_events`, append-only. Workspace creation, deletion, restores and membership changes are written by database triggers, so the app cannot skip them. |

## Switching it on (about 15 minutes, free)

1. Create a free account at supabase.com and a new project. Pick an EU region if your clients are in Europe.
2. Open **SQL Editor**, paste the whole of `saas/schema.sql`, and run it.
3. Open **Authentication > URL Configuration**. Set **Site URL** to where the app is hosted, for example
   `https://tibetaye.github.io/ai-first-blueprint/`, and add the same address under **Redirect URLs**.
4. Open **Project Settings > API**. Copy the **Project URL** and the **anon public** key into `config.js`
   at the root of the repository, then commit. The anon key is designed to be public; never put the
   `service_role` key in this repository.
5. Open the app, go to **Account and team**, sign in with your email and create your organisation.

Until `config.js` is filled in, the app behaves exactly as before and saves in the browser.

## Free plan limits to know

Supabase's free plan (check their pricing page for current figures) includes a small database, a
generous monthly active user allowance, and a low limit on sign-in emails per hour from its built-in
mail service. Free projects are paused after about a week without activity and must be resumed
from the dashboard. It has no automatic daily backups, which is why the app keeps its own version
history. Move to a paid plan only when paying pilots need it.

## Testing

`test-stub-auth.sql` stands in for Supabase's `auth` schema on a plain PostgreSQL 16, and
`test-rls.sql` checks tenant isolation, roles, version history, restore and the audit log:

```
createdb mm_test
psql -d mm_test -f saas/test-stub-auth.sql -f saas/schema.sql
psql -d mm_test -f saas/test-rls.sql
```

Expected errors in the output are the blocked actions (another tenant writing, a viewer restoring,
moving a workspace between organisations).

## What comes next

P1 and P2 move assessments, opportunities and business cases out of the workspace document into their
own tables, so they can be compared across clients and reported on.
