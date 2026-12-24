# NABD monorepo implementation plan

## Context

NABD is a graduation project: a clinic platform with booking, records, AI triage and doctor review. Three parts must become one working system in one repo.

| Part | What exists today | Target |
|---|---|---|
| `backend/` | Empty | ASP.NET Core 8 API, built from scratch |
| `frontend/` | `NABD_Last_Version.html`: one 529-line file, React 18 + htm + Tailwind from CDNs, all data hardcoded | Vite + React + Bootstrap 5, Arabic-first RTL, the original look, real API |
| `rag/` | `Final_RAG_2.json`: 70+ node n8n workflow run over Telegram, diabetes and blood pressure only | Webhook-driven workflows called by the backend, isolated per specialty |
| GitHub `main` | One commit: README, MIT LICENSE, Python `.gitignore` | Milestone commits pushed to `main` |

**Decisions you made:** backend from scratch; stay on .NET 8; keep the physiotherapy screens without AI tracking; n8n Cloud and Qdrant Cloud; push directly to `main`; commit as `mohamedhegag`, with no AI attribution in commit messages.

**Backend prompt:** you are sending a detailed one after this plan. The backend section is the baseline derived from your frontend and workflow. Your prompt wins wherever they differ. I will list the differences before writing backend code. Milestones 0 and 1 do not depend on it.

## First step after approval: two copies of this plan

1. **Navigable page:** publish this plan as a private Claude artifact with a section menu, milestone tracker and Arabic-friendly layout. Only you can open it until you share it.
2. **Markdown copy:** save it as `docs/PLAN.md`. This is the copy I follow during implementation, and it goes into the repo with milestone 0.
3. **Then stop.** I give you the link and wait for your go-ahead. Until then: no Git setup, no sign-in removal, no code, no push.

The Markdown file is the source of truth. When a milestone finishes or the plan changes, I update it first, then the page.

The repo is public, so `docs/PLAN.md` leaves out machine-specific account details. The private page keeps the full plan.

## Findings that shape the work

**RAG (`rag/Final_RAG_2.json`)**
- No isolation: every document goes into one Qdrant collection (`moVDB`), with no specialty field or filter.
- AI assessments go straight to the patient. The doctor only sees a summary after the patient ends the chat.
- One hardcoded doctor. Pending actions are stored per doctor, so a second case overwrites the first.
- Emergency handling is only an instruction in the prompt. Nothing enforces it or alerts anyone.
- `metadataPayloadKey` is set to the file name, so metadata is stored under a different key per file.
- The prompt contradicts itself on language: "always both" and "never both".
- It contains a doctor's Telegram chat ID and Google Drive/Sheet IDs. **The repo is public, so the raw export must not be committed.**

**Frontend (`frontend/NABD_Last_Version.html`)**
- Specialties are hardcoded in four places (`SP`, `SPECIALTY_KEYS`, `SPI`, `CATS`) and referenced by array index.
- Triage replies are three canned questions in rotation. The red-flag check is one regex covering chest pain and breathing.
- Cases are always filed under the first demo patient (`PTS[0]`), not the signed-in one.
- Login accepts anything and lets the user choose their own role.
- The demo profile has a mobile number that may be real. I will replace it before committing.

**GitHub `.gitignore`** is a Python template that ignores `lib/`, which would silently drop `frontend/src/lib`. It gets replaced.

## Architecture

```
React SPA ──REST + SignalR──> ASP.NET Core 8 API ──> SQL Server
                                │   │   └──> Gmail SMTP (OTP)
                                │   └──────> Paymob <──webhook── Paymob
                                └──HTTPS + secret header──> n8n Cloud ──> Gemini, Qdrant Cloud
```

- **The backend owns all state**: conversations, cases, review status, escalation. n8n keeps only a working copy for memory and the specialty lock.
- **The browser never calls n8n, Gemini or Qdrant.**
- n8n replies in the same HTTP response, so n8n Cloud never needs to reach your local machine.

## Repository layout

```
NABD/
├─ .gitignore  .gitattributes  README.md  LICENSE
├─ docs/        PLAN.md, contracts (REST, SignalR, RAG), setup guide
├─ backend/     Nabd.sln, src/{Domain,Application,Infrastructure,Api}, tests/
├─ frontend/    Vite app
└─ rag/         workflows/, tests/
```

## Backend specification: what changed

The detailed backend specification has arrived and replaces the baseline wherever they differ. It is delivered in four phases, with a stop for confirmation after each one.

| Topic | Baseline | Now |
|---|---|---|
| Clinics | One | Many, separated by `TenantId`, with their own branding |
| Case states | Six, including `InReview` and `Rejected` | The seven specified statuses. No claim or reject step |
| Doctor actions | Claim, approve, edit, request appointment, reject | Exactly three: confirm, edit, request appointment |
| Bookings from a review | A pre-filled link | Linked to the conversation, whose status follows the booking |
| n8n header | `X-Nabd-Key` | `X-NABD-Webhook-Secret`, with idempotency keys and a callback |
| Specialty collections | Allowlist by key | A database column per specialty, copied to each conversation |
| Physiotherapy | No camera tracking | The backend stores camera measurements. The frontend still has no tracking |
| Accounts | ASP.NET Identity | The domain's own `User`, with ASP.NET's password hasher |
| Sign-in | Password, with codes for sign-up and reset | The same, plus signing in with an emailed code |
| Staff accounts | Not defined | Admins invite doctors and admins by email. A platform admin creates clinics |

**Choices made where the specification was silent**
- An emergency ends the chat at once and moves it to `pending_doctor_review`.
- An AI assessment written during the chat is stored but hidden from the patient until a doctor decides. Questions and emergency advice show at once.
- If a linked booking is cancelled or expires, the conversation returns to `appointment_required`.
- A hold that has just run out is still confirmed if the payment arrives and nobody else took the time. Otherwise the payment goes on the admins' refund list.
- Cancelled paid bookings also go on that list. An admin decides, and the refund then goes through Paymob.
- Kiosk payment is left out, because people pay hours later and a time is held for ten minutes.
- Articles and doctor-patient messages are kept, because the frontend has those screens.

**Frontend work this creates:** remove the claim and reject steps, use the new statuses, send the `challengeId` with email codes, and support doctors with several specialties. This happens when the frontend is connected to the API.

## Backend (baseline)

**Layers**
- `Nabd.Domain`: entities, enums, state rules. No dependencies.
- `Nabd.Application`: CQRS handlers (MediatR), FluentValidation, interfaces.
- `Nabd.Infrastructure`: EF Core, Identity, Paymob, Gmail, RAG client, file storage, background jobs.
- `Nabd.WebApi`: controllers, SignalR hubs, auth, rate limiting, ProblemDetails, Swagger.

Pin MediatR to 12.x, because later versions need a commercial licence. Update the SDK from 8.0.101 to the final 8.0 patch.

**Modules**

| Module | Main contents |
|---|---|
| Auth | ASP.NET Identity, JWT + rotating refresh tokens, roles Patient/Doctor/Admin set by the server. Gmail OTP for sign-up and password reset: hashed, 10-minute expiry, attempt limit, resend cooldown |
| Catalogue | `Specialty` (stable key, Arabic/English names, icon, active, AI enabled), branches, doctors, schedules |
| Appointments | 10-minute slot hold, reschedule, cancel. A filtered unique index prevents double booking |
| Payments | Paymob hosted checkout; HMAC-verified, idempotent webhook. **Only the webhook confirms a booking.** Card data never touches NABD |
| Triage | Conversations, messages, attachments, RAG client with timeout and fallback |
| Cases | Doctor review queue, state machine, audit trail |
| Records | Profile, visits, prescriptions, lab/radiology uploads, insurance (read-only) |
| Physiotherapy | Exercises, prescriptions, session logs, therapist review. Opens only with a confirmed physiotherapy booking |
| Content and admin | Articles, live queue, doctor messages, statistics, Power BI URL |

**SignalR:** `/hubs/queue` (live queue), `/hubs/notifications` (bookings, payments and notifications), `/hubs/conversations` (review and emergency alerts), `/hubs/chat` (patient–doctor messages). Groups are joined on the server by role and specialty.

**Access rules:** patients see only their own data; doctors see cases in their own specialty. Uploads are checked by type and size and served through authorised endpoints.

## Triage, review and escalation

**What patients see:** intake questions and emergency advice appear immediately. AI assessments stay hidden until a doctor releases them, as your UI text already promises.

**Review states**

| Status | Reached by | Patient sees |
|---|---|---|
| `in_progress` | Patient starts a conversation | The chat |
| `pending_doctor_review` | Patient ends it, or an emergency | "Awaiting doctor" |
| `confirmed` | Doctor confirms the AI response | The AI response |
| `edited` | Doctor edits the AI response | The edited text only |
| `appointment_required` | Doctor requests a visit | A booking link |
| `appointment_pending` | Patient holds a time | The held time |
| `appointment_confirmed` | Payment is confirmed, or the visit is free | The appointment |

The original AI draft is always kept for audit. A row version stops two doctors acting on the same case.

**Escalation**
1. The backend checks every message against Arabic and English red-flag rules **before** calling n8n, so it works when n8n is down.
2. Gemini also returns an urgency level. The higher of the two wins, and urgency is never lowered automatically.
3. `Emergency`: show "call 123" at once, stop AI replies, create a top-priority case, and alert that specialty's doctors and admins over SignalR.
4. If nobody acknowledges within 5 minutes (configurable), admins are alerted again and emailed. The email has no medical details.

The red-flag list and wording need sign-off from a clinician before real patients use this.

## RAG (n8n Cloud, Gemini, Qdrant Cloud)

`Final_RAG` was upgraded into one workflow, `rag/workflows/Final_RAG_NABD.json`, following your RAG prompt. The payloads are in [contracts/rag.md](contracts/rag.md), and the setup and report in [rag/README.md](../rag/README.md).

| Webhook | Job |
|---|---|
| `POST /webhook/nabd/chat` | Emergency rules, media reading, search in one specialty, checked answer |
| `POST /webhook/nabd/end-conversation` | Closes the chat and builds the AI Review item |
| `POST /webhook/nabd/doctor-review` | Confirm, edit or request an appointment |
| `POST /webhook/nabd/ingest` | Loads PDFs into one specialty's collection |

**Isolation, enforced at five points:** the conversation lock, the collection, a Qdrant filter on `specialtyId`, a check of every returned passage, and a check of the collection's owner before loading. Nothing about a specialty is written in the workflow.

- Only random IDs are sent, never names, phones or emails.
- n8n keeps a working copy of each conversation for memory and the lock. The backend stays the system of record.
- The current diabetes and blood pressure PDFs must be loaded again into a new collection. `moVDB` is left untouched.
- A specialty without documents asks questions, passes the case to a doctor and makes no medical claims.
- Images and voice notes are analysed. Videos and PDF files from patients are for the doctor only. The workflow can read one still from a video, but the backend does not send one yet.

## Frontend

**Stack:** Vite, React 18, TypeScript, Bootstrap 5 RTL build, Tailwind 3.4 styles from the original page (prefixed `tw-`), self-hosted Poppins and Tajawal, React Router 7, TanStack Query, i18next, lucide-react. The SignalR client is added in milestone 2, when there is a server to connect to. Arabic is the default and English stays available. The original file is the only source for layout, colours, type, components and wording. Later phases keep that look, with the changes you asked for in the top bar, home page and dark mode.

**Structure:** `src/{app,api,i18n,styles,components}` and `src/features/{auth,home,booking,triage,review,records,queue,physio,messages,articles,admin}`. Each existing screen is ported into its feature folder with its Arabic text kept.

**UI fixes found in the current file**
- **Reset password** button can never be enabled, and **Call** links lose their digits. Both come from doubled backslashes in regular expressions.
- Chat history drawer and the NABD AI button are pinned left, which is wrong in RTL. The login page is forced to LTR.
- Greetings always say "Sara" or "Mohamed".
- The "Edit / Reject" button only rejects, and briefings and lab drafts cannot be edited at all.
- The doctor's day is titled "Sat 5 Dec" but lists Wed 2 Dec.
- Recording time shows `0:75` after one minute.
- Card number fields are removed in favour of Paymob checkout. Payment methods show only what your Paymob account has enabled.
- The demo role bar and one-click login appear only in development.
- "Continue with Google" is simulated, so it is shown disabled. The role tabs on the login page are only visual: the account decides the role.
- Figures, ratings and reviews (4.9/5, 700+ patients) are invented. Replace them in `src/components/demoContent.ts` before real use.

**Main work**
- **Dynamic specialties:** a single `GET /api/specialties` drives home, booking, triage, articles and admin. An admin change appears without a code edit. Physiotherapy features follow the specialty's `module` value, never its name.
- **Top bar:** one row on a computer, and a second row of links that scrolls sideways on smaller screens. Check Your Labs (`/check-labs`) and Your Exercises (`/exercises`) are in it. Blog and Smart Physical Therapy are not linked from the top bar or home page. Booked patients open the exercise camera from My Appointments, and therapists from the Doctor Workspace. Articles stay at `/articles`.
- **AI hub:** `/triage` starts with large tiles: a chat for each specialty with AI, the camera exercise workspace, and separate tools for scans and lab results. Specialties without AI are for booking only and never get a chat tile.
- **Type:** only weights 400 and 500.
- **Triage chat:** one screen based on `AIPage` (the older `Chat` component is unused). It gets a fixed emergency banner, a locked emergency state, uploads, voice, retry, and live case status. **Patient side done:** the specialty is locked for each conversation, each conversation keeps its own history, warning signs show at once, and End Conversation asks for confirmation, then sends the chat for review with status `pending_doctor_review`. Calls go through `src/services/aiChatService.ts` and `signalrService.ts`, which use the backend when `VITE_API_BASE_URL` is set.
- **Doctor review:** queue sorted by urgency then age, with transcript, sources and attachments, plus exactly three actions: confirm, edit and request appointment.
- **Radiology and labs:** upload for doctor review only, with no AI analysis, as today.

## Git and GitHub

**Setup**
1. `git init -b main`, add the remote, fetch, then check out `origin/main` so your existing commit is kept. **No force push.**
2. Set the identity **for this repo only**: `mohamedhegag`. Check author and committer on every commit before pushing.
3. Replace `.gitignore` for .NET, Node and n8n: `bin/ obj/ .vs/ *.user node_modules/ dist/ .env* appsettings.*.local.json uploads/ rag/private/`, while keeping `.env.example`.
4. Move your two originals out of tracking, unchanged: `rag/private/` (ignored) and `frontend/legacy/` (ignored). Only cleaned versions are committed.

**Secrets:** .NET user-secrets locally, `.env.local` for non-secret frontend settings, and n8n's credential store for Gemini, Qdrant and Google. Every commit is preceded by a scan of staged files for keys, connection strings, chat IDs and Drive IDs.

**Milestones:** each is committed in small steps and pushed to `main` only once its checks pass.

| # | Milestone | Example commit | Needs |
|---|---|---|---|
| 0 | Repo setup, contracts (**done**) | `chore: set up monorepo, gitignore and docs` | Nothing |
| 1 | Frontend port with mock API, UI fixes (**done**) | `feat(frontend): port UI to React and Bootstrap RTL` | Node.js |
| 2a | Backend Phase 1: domain, database, tests (**done**) | `feat(backend): add domain model and database` | Nothing |
| 2b | Backend Phase 2: auth, Gmail OTP, clinics, specialties, access rules (**done**, real Gmail sending untested) | `feat(backend): add auth, Gmail OTP and clinic management` | Gmail app password to test real email |
| 3 | Backend Phase 3: appointments, queue, SignalR and Paymob (**done**, real Paymob payments untested) | `feat(backend): add booking, live queue and Paymob payments` | Paymob test keys and a public address to test a real payment |
| 4 | RAG workflow and isolation (**done**, untested with real Gemini, Qdrant and Drive accounts) | `feat(rag): replace Telegram with per-specialty webhooks` | n8n, Qdrant, Gemini |
| 5 | AI chat, review and escalation, end to end. Phases 5.1 to 5.4 | `feat: connect triage, doctor review and escalation` | 2, 4 |
| 6 | Booking screens, records, physiotherapy, messages, admin. Phases 6.1 to 6.5 (**done**) | `feat: add records, queue, physio and admin` | 2 |
| 7 | Hardening, demo data, setup guide. Phases 7.1 to 7.3 | `docs: add setup guide and demo data` | All |

### Remaining phases

Milestones 0 to 5 (phases 5.1 to 5.4), phases 6.1 to 6.5 and 7.1 to 7.3, and the UI fidelity pass (every screen matched to the original) are done. The rest is split into phases that each run on their own. **Only one phase runs at a time.** After each, I push it once its checks pass, report what changed and the exact commands to verify it, then wait for you to say "next phase".

Every screen uses the backend, live, when it is set. The mock API remains only as the offline demo, used when no backend is set.

| Phase | Builds | You can verify |
|---|---|---|
| 5.1 (**done**, untested with a real n8n) | **Backend: AI chat and emergencies.** Conversations, attachments, the n8n client with timeout and fallback, emergency rules before n8n, alerts and the 5-minute second alert | Chat in Swagger, also with n8n off. An emergency raises an alert |
| 5.2 (**done**, untested with a real n8n) | **Backend: doctor review.** AI Review list, the three actions, n8n callbacks, `/hubs/conversations`, link to booking | End a chat, then confirm, edit or request an appointment in Swagger |
| 5.3 (**done**, untested with real Gmail) | **Frontend: real sign-in.** API client, token refresh, clinic, specialties, doctors, profile | Register with an email code and sign in by role in the browser |
| 5.4 (**done**, untested with a real n8n) | **Frontend: AI chat and Doctor Workspace.** Live over SignalR | Patient chats in one window, doctor decides in another |
| 6.1 (**done**, paid checkout untested with a real Paymob) | **Frontend: booking, payment, queue, notifications.** The backend for these is done | Book a free visit and follow the live queue |
| 6.2 (**done**) | **Records, full stack.** Visits, prescriptions, lab and radiology uploads, insurance | Upload as a patient and open it as the doctor |
| 6.3 (**done**, camera tracking not built) | **Physiotherapy, full stack.** Exercises, sessions, therapist review, the endpoints for later AI tracking | Assign an exercise, log a session and confirm it |
| 6.4 (**done**) | **Messages and articles, full stack.** `/hubs/chat` | Patient and doctor message each other live |
| 6.5 (**done**) | **Admin and white label, full stack.** Clinic branding, specialties, doctors, statistics, Power BI. No screen uses the mock API with a backend | Change the branding and add a specialty with no code edit |
| 7.1 (**done**, contrast of the original colours left as is) | **Hardening.** Security review, rate limits, health checks, logs without medical data, accessibility, CI | The full test suite and the review's findings |
| 7.2 (**done**, [setup guide](SETUP.md)) | **Demo data and setup guide.** One guide from an empty machine to a working demo | Follow the guide |
| 7.3 (**done**, [results](FINAL-CHECK.md), real Gmail, Paymob and n8n Cloud untested) | **Final check.** The whole journey end to end, with your real accounts where available | The end-to-end list under Verification |

**Rules for every phase**

- Clean Architecture, and the backend is the only caller of n8n.
- One Qdrant collection per specialty. No `moVDB` and no Telegram.
- Screens stay faithful to the original `NABD_Last_Version.html`. Any needed difference is listed in the report.
- Commits only as `mohamedhegag`, with no AI attribution.

**After 7.3: "Grill me" mode.** No code is written. I ask hard questions about the architecture and product, three to five at a time, and challenge weak answers. Improvements are proposed only once we agree.

## What you need to provide

- The detailed backend prompt.
- GitHub access: done. Pushes work from this machine.
- Node.js LTS installed, plus the final .NET 8 SDK patch. SQL Server Express is already running.
- n8n Cloud, Qdrant Cloud, Gemini, Paymob test and Gmail app-password credentials. **You enter these yourself** in user-secrets and n8n; do not paste them in chat.
- Approved medical PDFs for each specialty that should give AI answers.

## Risks

- **.NET 8 is out of support** since 10 November 2026. Acceptable for a graduation demo; upgrade before real use. The code will avoid anything that blocks a move to .NET 10.
- **Patient text goes to Google Gemini.** Patients get a consent notice. Use a paid Gemini tier if real data is ever involved, and check Google's data-use terms first.
- **Paymob webhooks need a public URL.** Local testing requires a tunnel or a signed test request.
- **Direct pushes to `main`** have no review step, so the checks below gate every push.

## Verification

| Area | Check |
|---|---|
| Backend | `dotnet build` and `dotnet test`: state machine, OTP limits, HMAC, access rules. Integration tests on SQL Server, including two users booking the same slot |
| Frontend | Type check, lint, unit tests, production build. Browser pass in Arabic and English, light and dark, at mobile and desktop widths |
| RAG isolation | Load a unique marker passage into each specialty, then query every specialty for every other's marker. **Required result: zero leaks** |
| Escalation | Arabic and English red-flag set, including with n8n switched off. Every case must raise an alert |
| Review gate | Call the patient API for an unreleased case and confirm the draft is absent from the response |
| Payment | Paymob test card; replayed webhook and bad signature must not confirm a booking |
| Secrets | Scan staged files before each commit and full history before the first push |
| End to end | Register with OTP → book and pay → triage → doctor edits and releases → patient sees the edited text live |

Independent suites run in parallel to keep checks quick. Anything I cannot test without your credentials will be reported as untested. The results of the final run are in [FINAL-CHECK.md](FINAL-CHECK.md).
