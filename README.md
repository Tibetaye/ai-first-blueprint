# MesobMatrix AI

MesobMatrix AI (Mesob AI for short) is the AI-First Business Transformation & Automation Platform (concept v3.0). The mesob is the shared Ethiopian table; the matrix is the human-AI structure built around it. This first build is aimed at marketing and creative agencies of 5–50 people.

## Desktop and mobile

- **Desktop:** a sidebar layout. Inside the Claude desktop app, *Install app* gives MesobMatrix its own window and icon.
- **Phone:** a bottom tab bar. From a hosted copy (for example GitHub Pages), *Add to Home Screen* installs it as a progressive web app, with `manifest.webmanifest`, icons and an offline cache in `sw.js`. Claude features need a connection, and they work only inside Claude.
- **Several businesses:** create, switch, duplicate and delete businesses. Each one has its own profile, blueprint, guides and agent.
- **Home dashboard:** the next step, the journey progress, key figures, recent activity and your businesses.

## What it does

0. **Try a sample in two minutes**: five sample workspaces: three for a marketing agency (Client Onboarding, Monthly Reporting, Intake & Triage), a private college preparing its financial audit report, and a printing and advertising company focused on creative design with a guided tour from the diagnostic to the nine-section blueprint to the workflow and its exceptions.
1. **Business profile**: company, country, industry, size, services, goals, systems, currency and staff cost per hour.
2. **Understand**: a five-question quick start drafts a first blueprint straight away. Then upload documents (PDF, Word, text, Markdown; read in the browser). Claude then interprets each one, and follow-up questions target only unconfirmed or low-confidence processes. Voice dictation works where it is available.
3. **Blueprint** in nine sections: executive assessment, AI readiness (8 dimensions with written level criteria), an editable process map, the human-AI allocation (5 categories), an editable human-AI org chart with sign-off, agent architecture, workflow architecture, a financial assessment (ROI and payback) and an implementation roadmap. Each allocation card opens an execution spec: role responsibilities, data inputs and outputs, agent actions and human approval triggers, linked to the agent, its AI Lab workflow and its integration guide. Roadmap items can be ticked off.
4. **AI Lab**: the organisation and each proposed agent's workflow as interactive 3D models (three.js r128 from cdnjs), with one-click switching to a fast list view (people-and-agents table, today-versus-redesigned diff, workflow steps table), with a practical integration guide per agent (prerequisites, steps with owners and durations, human control points, risks, go-live checklist, metrics). Progress on the guide is saved.
5. **Client Reporting Agent**: Define → Configure → Test → Approve → Activate → Monitor. Metrics and threshold flags are computed in code, and Claude drafts the report from them. Test mode simulates five edge cases (missing client inputs, an auth error, an ambiguous threshold, zero conversions, duplicate rows) and shows which go to a human; all five must run before approval. Every draft needs human approval. The audit log filters by outcome (Approved, Flagged, Failed, Auto-completed) and shows the data used, where a human was asked, and undo or retry.
6. **Data and trust**: a page and panel stating what is stored, what is sent to Claude, and what never leaves the workspace, plus the guardrails.
7. **Export**: a PDF blueprint and a platform-neutral JSON implementation specification.

## Running it

Open `index.html`. Inside Claude (as a Claude artifact), the page uses Claude for the interview, document reading, blueprint drafting and report writing. It saves to the user's private workspace there.

Opened anywhere else, for example as a plain file or on GitHub Pages, it still works without Claude: it falls back to a fixed interview, an editable agency template and template report drafts, and it saves in the browser's local storage.

PDF, Word and PDF-export libraries (pdf.js 3.11.174, mammoth 1.6.0, jsPDF 2.5.1) are loaded from jsDelivr only when needed.

## Cloud accounts and teams

When `config.js` holds a Supabase project URL and public key, the hosted app adds email sign-in, organisations, roles (owner, admin, consultant, viewer), shared client workspaces, version history and a database-enforced audit log, under **Account and team**. Without it, nothing changes. Setup and tests: `saas/README.md`.

## Not yet built

- Live connectors (Google Ads, Meta, GA4). The agent works on CSV data you upload or paste.
- The native workflow engine, and the Client Enquiry and Content Workflow agents (only their specifications exist so far).
- Tested exports for external platforms.
