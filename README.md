# AI-first blueprint

A single-page web app for the AI-First Business Transformation & Automation Platform (concept v3.0). First build, aimed at marketing and creative agencies of 5–50 people.

## What it does

1. **Business profile**: company, country, industry, size, services, goals, systems, currency and staff cost per hour.
2. **Understand**: upload documents (PDF, Word, text, Markdown; read in the browser). Claude then interprets each one, and an adaptive interview follows up on the gaps. Voice dictation works where it is available.
3. **Blueprint** in nine sections: executive assessment, AI readiness (8 dimensions with written level criteria), an editable process map, the human-AI allocation (5 categories), an editable human-AI org chart with sign-off, agent architecture, workflow architecture, a financial assessment (ROI and payback) and an implementation roadmap.
4. **AI Lab**: the organisation and each proposed agent's workflow as interactive 3D models (three.js r128 from cdnjs), with a practical integration guide per agent (prerequisites, steps with owners and durations, human control points, risks, go-live checklist, metrics). Progress on the guide is saved.
5. **Client Reporting Agent**: Define → Configure → Test → Approve → Activate → Monitor. Metrics and threshold flags are computed in code, and Claude drafts the report from them. Every draft needs human approval, and every step goes into an audit log.
6. **Export**: a PDF blueprint and a platform-neutral JSON implementation specification.

## Running it

Open `index.html`. Inside Claude (as a Claude artifact), the page uses Claude for the interview, document reading, blueprint drafting and report writing. It saves to the user's private workspace there.

Opened anywhere else, for example as a plain file or on GitHub Pages, it still works without Claude: it falls back to a fixed interview, an editable agency template and template report drafts, and it saves in the browser's local storage.

PDF, Word and PDF-export libraries (pdf.js 3.11.174, mammoth 1.6.0, jsPDF 2.5.1) are loaded from jsDelivr only when needed.

## Not yet built

- Live connectors (Google Ads, Meta, GA4). The agent works on CSV data you upload or paste.
- The native workflow engine, and the Client Enquiry and Content Workflow agents (only their specifications exist so far).
- Tested exports for external platforms.
