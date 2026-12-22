# NABD Power BI package

This folder has everything needed to build the NABD analytics report: two pages, **Operations & Revenue** and **AI & RAG**.

| File | What it is |
|---|---|
| `01_views.sql` | The three reporting views, with the cleaning rules written at the top |
| `02_seed_bi_demo.sql` | Six months of synthetic data (1,351 appointments, 1,159 triage chats) in a separate demo clinic |
| `03_reconciliation.sql` | 14 data quality checks plus the headline numbers the report must match |
| `measures.dax` | The date table and every measure, with format strings |
| `theme-light.json`, `theme-dark.json` | Report themes in the NABD colours |

Everything was run end to end on a throwaway copy of the NABD database. All 14 checks passed.

---

## 1. Setup, in order

1. **Database.** The API creates it (`dotnet run ... -- seed <email>`). Use the same SQL Server and database name as the API; on the team PCs that's `.\SQLEXPRESS`, database `Nabd`.
2. **Views.** Open `01_views.sql` in SSMS on that database and run it. It can be run again safely.
3. **Demo data.** Run `02_seed_bi_demo.sql`. It builds a clinic called `nabd-bi-demo` and doesn't touch the app's own clinic (`nabd`) or its demo accounts. Running it again rebuilds the same data. None of its 310 users can sign in.
4. **Checks.** Run `03_reconciliation.sql`. Every row must say PASS. Keep its headline numbers; section 9 compares the report with them.
5. **Power BI Desktop.** Get data → SQL Server → server `.\SQLEXPRESS`, database `Nabd`, **Import**, Windows sign-in. Pick only the three `vw_Nabd_*` views.
6. Build the model (section 3), add the measures (`measures.dax`), apply a theme (View → Themes → Browse), then build the pages (section 5).

**Read-only access (recommended).** Power BI only needs to read the three views. A database admin can create a role once:

```sql
CREATE ROLE nabd_bi_reader;
GRANT SELECT ON dbo.vw_Nabd_Operations_Revenue    TO nabd_bi_reader;
GRANT SELECT ON dbo.vw_Nabd_AI_Triage_Performance TO nabd_bi_reader;
GRANT SELECT ON dbo.vw_Nabd_Common_Symptoms       TO nabd_bi_reader;
-- then add the Windows login (or a SQL login you create yourself) to the role
```

The views read the base tables through SQL Server's ownership chaining, so the role needs no access to the tables themselves: no password hashes, emails or phone numbers.

---

## 2. Cleaning rules

The views do the cleaning, so every report and every analyst gets the same numbers.

| # | Rule | What it does |
|---|---|---|
| R1 | **Clinic scope** | Each row has `TenantId`, `ClinicSlug` and the clinic name, and only active clinics are included. Filter the whole report on `ClinicSlug`. |
| R2 | **Local time** | The database stores UTC. Every date, hour and weekday is converted to the clinic's time zone (Cairo, with Egypt's summer time), so the 7 pm peak shows as 19:00, not 16:00. |
| R3 | **Status words** | Raw values (`no_show`, `edit_ai_response`) are kept, with readable labels and 0/1 flags next to them. |
| R4 | **Missing values** | A blank cancellation reason becomes `Not stated`, a missing amount becomes 0, and an impossible duration (negative) becomes empty so it can't skew averages. |
| R5 | **Duplicates** | One row per appointment (all Paymob attempts are summarised into counts and one final status), one row per conversation, and a symptom repeated in the same chat is counted once. |
| R6 | **Safe division** | The views never divide. They provide the parts (flags) and DAX divides with `DIVIDE()`, which shows blank instead of an error. |
| R7 | **What a booking is** | A booking is an appointment that was confirmed at least once. Expired payment holds stay in the data (they matter for failed payments) but aren't bookings. |

### 2.1 Definitions used by the measures

| Measure | Definition |
|---|---|
| Cancellation Rate % | Cancelled after confirmation ÷ bookings |
| No-Show Rate % | No-shows ÷ (attended + no-shows). Upcoming and cancelled visits are left out, otherwise future bookings would lower the rate. |
| Repeat No-Show Patients | Patients with 2 or more no-shows in the selected period |
| Gross Revenue | Everything Paymob captured, including payments later refunded |
| Net Revenue | Gross − refunded |
| Payment Success Rate % | Successful Paymob attempts ÷ all attempts. A declined card followed by a successful retry counts as 1 of 2. |
| Refund Rate % | Refunded visits ÷ paid visits (an amount-based version is included too) |
| Doctor decisions | `confirmed` (AI answer sent as is), `edited` (doctor corrected it), `appointment_required` (doctor asked for a visit). Rates are ÷ decided reviews, so chats still waiting for a doctor are left out. |

### 2.2 Cancellation reasons

Patients type the reason freely. The view groups the text into: Schedule conflict, Feeling better, Travelling, Cost, Chose another doctor, Clinic cancelled, Other, Not stated. Arabic and English phrases are both recognised. To add a group, add a `WHEN` line in `vw_Nabd_Operations_Revenue`.

### 2.3 Symptoms

Symptoms come from the AI's summary of each chat (a JSON list, Arabic or English). The view:
- trims and lower-cases the text,
- unifies Arabic letter forms (أ إ آ → ا, ة → ه, ى → ي) and removes diacritics,
- maps known symptoms in either language to one name (for example `صداع` and `headache` → Headache / صداع),
- keeps unknown symptoms under their cleaned text, so nothing is lost.

`IsKnownSymptom = 0` shows what still needs a mapping. Add it to the `Vocabulary` list in the view.

### 2.4 Important: what "RAG Routing Accuracy" means in NABD

The usual definition (AI-recommended specialty = specialty finally booked) **can't be measured here, and would always show 100%**:
- The patient picks the specialty before the chat starts, the chat is locked to it, and the AI never recommends a different one.
- The API refuses to book a different specialty from a conversation.

What NABD can measure is whether the specialty-locked AI could answer the complaint. When a complaint belongs to another specialty, the AI answers `out_of_scope`. So:

> **RAG Routing Accuracy % = conversations where the AI answered and never said "out of scope" ÷ conversations where the AI answered.**

Say this in the presentation. The number shows how often patients choose the right specialty for their complaint. A low value in one specialty means patients are confused about what it covers, and the home page descriptions could be clearer. If the team later adds a "recommended specialty" to the AI's output, the classic definition can be added beside this one.

---

## 3. Data model

### 3.1 Import, not DirectQuery

**Use Import.**
- **Size.** Even a busy clinic produces a few thousand rows a month. Import handles millions and keeps every visual instant.
- **Time intelligence.** Month-over-month, YTD and rolling measures work fully in Import. In DirectQuery some are slow or limited.
- **Reachability.** The database runs on a laptop (`.\SQLEXPRESS`). The Power BI service can't reach it directly in either mode; both need a gateway. With Import, the service only needs the database at refresh time, not every time someone opens the report.
- **Safety.** Import queries the database a few times a day, not on every click, so the clinic's live system isn't slowed down.

DirectQuery would only be worth it for real-time numbers on a database in Azure, and this report doesn't need that. The emergency and queue screens in the app already do live updates.

### 3.2 Star schema

```
                       ┌────────────┐
                       │    Date    │ (DAX table, measures.dax)
                       └─────┬──────┘
         VisitDate ┌─────────┼──────────┐ ConversationDate
                   │     StartDate      │
           ┌───────▼──────┐ ┌──▼─────┐ ┌▼─────────┐
 Doctor ──►│ Appointments │ │ Triage │ │ Symptoms │
           └───────▲──────┘ └──▲─────┘ └▲─────────┘
                   └─────────┬─┴────────┘
                       ┌─────┴──────┐
                       │ Specialty  │
                       └────────────┘
```

| Table | Source | Key | Relationships (one → many, single direction) |
|---|---|---|---|
| Appointments | `vw_Nabd_Operations_Revenue` | AppointmentId | Date[Date] → VisitDate; Specialty → SpecialtyId; Doctor → DoctorId |
| Triage | `vw_Nabd_AI_Triage_Performance` | ConversationId | Date[Date] → StartDate; Specialty → SpecialtyId |
| Symptoms | `vw_Nabd_Common_Symptoms` | ConversationId + SymptomKey | Date[Date] → ConversationDate; Specialty → SpecialtyId |
| Date | DAX, in `measures.dax` | Date | Mark as date table |
| Specialty | Power Query: Append the SpecialtyId and name columns of Appointments and Triage, then Remove duplicates on SpecialtyId | SpecialtyId | |
| Doctor | Power Query: from Appointments keep DoctorId, DoctorNameEn and DoctorNameAr, then Remove duplicates | DoctorId | |

The two dimension tables are built from the views because the brief asks for exactly three views. Don't relate Triage to Appointments directly: `LinkedAppointmentId` is only for drill-through.

**Hide from report view:** all Id columns, the 0/1 flag columns (measures use them) and the `_Measures` table's blank column.

### 3.3 Refresh

| Where | How |
|---|---|
| Power BI Desktop | Home → Refresh, then Publish again. Enough for the graduation demo. |
| Power BI service, scheduled | Install the **on-premises data gateway (personal mode)** on the PC running SQL Server, sign in with the same account, then in the service: dataset → Settings → Data source credentials (Windows) → Scheduled refresh. Pro allows 8 refreshes a day. The PC must be on at refresh time. |
| After moving the database to Azure SQL | No gateway needed; set the credentials in the service once. |

Turn off **Auto date/time** (File → Options → Current file → Data load) because the model has its own Date table.

---

## 4. Theme

Apply `theme-light.json` (or `theme-dark.json` for the dark version) under View → Themes → Browse for themes.

- **The NABD brand is teal, not navy.** Teal `#0B8FAC` with sea green `#7BC1B7` and mint `#D2EBE7` is what the app uses everywhere. The report matches the app, so it feels like part of it when embedded.
- **Series colours** (in this order): teal, orange, violet, amber, pink, green. They were checked with a colour-blindness simulator (protanopia, deuteranopia, tritanopia) for neighbouring pairs, in both modes.
- In light mode, orange, amber and pink are pale against white. **Turn on data labels** for visuals that use them, or keep them for series 4–6 only.
- Dark mode uses lighter versions of the same hues, which pass a 3:1 contrast check against the `#262626` card colour.
- **Green, amber and red** (`good`, `neutral`, `bad` in the theme) are for KPI status only: target met, warning, problem. Don't use them as ordinary series colours.
- Font: Segoe UI. It supports Arabic and is available in the Power BI service. The app's own font, Tajawal, isn't, so Arabic labels would fall back to another font anyway.

---

## 5. Page wireframes and field mappings

Canvas 16:9 (1280 × 720). The slicer row is the same on both pages; use View → **Sync slicers** so a choice carries across.

### Page 1: Operations & Revenue

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ Operations & Revenue                       [Clinic] [Date range] [Specialty] │
│ Data Freshness                                                [Doctor]       │
├──────────┬──────────┬──────────┬──────────┬──────────┬───────────────────────┤
│ Bookings │ Cancel % │ No-show %│ Net rev. │ Pay OK % │ Repeat no-show pts    │
│ + MoM %  │          │          │ + MoM %  │          │                       │
├──────────┴──────────┴──────────┴──────┬───┴──────────┴───────────────────────┤
│ A  Bookings by month (line)           │ B  Bookings by specialty (bar)       │
├───────────────────────────────────────┼──────────────────────────────────────┤
│ C  Peak hours × weekday (matrix heat) │ D  Gross / refunded / net by doctor  │
│                                       │    (clustered bar)                   │
├───────────────────┬───────────────────┼──────────────────────────────────────┤
│ E Cancel reasons  │ F No-show by      │ G  Repeat no-show patients (table)   │
│   (bar)           │   specialty (bar) │                                      │
└───────────────────┴───────────────────┴──────────────────────────────────────┘
```

| Visual | Type | Fields |
|---|---|---|
| Slicers | Dropdown / Between | `Appointments[ClinicSlug]` (single select, default `nabd-bi-demo`), `'Date'[Date]`, `Specialty[SpecialtyNameEn]`, `Doctor[DoctorNameEn]` |
| KPI cards | Card (new) | [Total Bookings] with [Bookings MoM %] as reference label; [Cancellation Rate %]; [No-Show Rate %]; [Net Revenue] with [Net Revenue MoM %]; [Payment Success Rate %]; [Repeat No-Show Patients] |
| A | Line | X `'Date'[Month]`; Y [Total Bookings]; tooltip [Cancellation Rate %], [No-Show Rate %] |
| B | Bar (horizontal) | Y `Specialty[SpecialtyNameEn]`; X [Total Bookings]; sorted descending; data labels on |
| C | Matrix with background colour (sequential teal) | Rows `Appointments[VisitHour]`; Columns `'Date'[Weekday]` (sorted by Weekday Number); Values [Total Bookings]. Friday is closed, so its column stays empty. |
| D | Clustered bar | Y `Doctor[DoctorNameEn]`; X [Gross Revenue], [Refunded Amount], [Net Revenue]; tooltip [Refund Rate %], [Failed Payment Attempts] |
| E | Bar | Y `Appointments[CancellationReason]`; X [Cancellations] |
| F | Bar | Y `Specialty[SpecialtyNameEn]`; X [No-Show Rate %]; constant line = overall rate |
| G | Table | `Appointments[PatientId]` (or a patient number, never a name, see section 7), [No-Shows], [Past Visits], [No-Show Rate %]; visual filter [No-Shows] ≥ 2 |

Payment status mix (paid / failed / refunded / free) works best as a 100% stacked bar per specialty: Y `Specialty[SpecialtyNameEn]`, legend `Appointments[FinalPaymentStatusLabel]`, X count of AppointmentId. Add it as a drill-through page or replace E if space is short.

### Page 2: AI & RAG

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ AI & RAG                       [Clinic] [Date range] [Specialty] [Season]    │
├──────────┬──────────┬──────────┬──────────┬──────────┬───────────────────────┤
│ Chats    │ Routing  │ Confirmed│ Edit %   │ Appt     │ Median review (min)   │
│          │ acc. %   │ %        │          │ req. %   │                       │
├──────────┴──────────┴──────────┴──────┬───┴──────────┴───────────────────────┤
│ H  Decision mix by specialty          │ I  Edit rate by month (line)         │
│    (100% stacked bar)                 │    + High-Edit Specialties text      │
├───────────────────────────────────────┼──────────────────────────────────────┤
│ J  Routing accuracy by specialty      │ K  Top 10 symptoms (bar)             │
│    (bar + overall line)               │                                      │
├───────────────────────────────────────┼──────────────────────────────────────┤
│ L  Funnel: chatting → awaiting →      │ M  Symptoms × season (matrix heat)   │
│    decided → booked                   │                                      │
└───────────────────────────────────────┴──────────────────────────────────────┘
```

| Visual | Type | Fields |
|---|---|---|
| Slicers | Dropdown | Clinic, Date and Specialty synced with page 1; `'Date'[Season]` |
| KPI cards | Card (new) | [Conversations]; [RAG Routing Accuracy %]; [Confirmed Rate %]; [Doctor Edit Rate %]; [Appointment Required Rate %]; [Median Review Time (min)] |
| H | 100% stacked bar | Y `Specialty[SpecialtyNameEn]`; legend `Triage[ReviewDecision]`; X count of ConversationId; visual filter `Triage[IsDecided]` = 1 |
| I | Line, plus a text card | X `'Date'[Month]`; Y [Doctor Edit Rate %]; legend `Specialty[SpecialtyNameEn]` (5 lines at most). Card: [High-Edit Specialties] |
| J | Bar | Y `Specialty[SpecialtyNameEn]`; X [RAG Routing Accuracy %]; constant line = overall; tooltip [Out-of-Scope Rate %] |
| K | Bar | Y `Symptoms[SymptomGroupEn]` (or `SymptomGroupAr` for an Arabic report); X [Symptom Mentions]; visual filter [Symptom Rank] ≤ 10; tooltip [Symptom Share %] |
| L | Funnel | Category `Triage[FunnelStage]`; Values count of ConversationId |
| M | Matrix heat map | Rows `Symptoms[SymptomGroupEn]`; Columns `Symptoms[Season]`; Values [Symptom Mentions] |

Optional third card row: [Emergencies], [Average Emergency Ack (min)], [Booking Follow-Through %].

---

## 6. What the demo data shows

`02_seed_bi_demo.sql` builds patterns on purpose, so each visual has something to show:

| Pattern | Where it appears | Value on the test run |
|---|---|---|
| Demand grows month by month | A | about 180 bookings a month at the start, about 240 at the end |
| Saturday and Sunday are busiest; Friday is closed | C | Sunday 290, Wednesday 171, Friday 0 |
| Two daily peaks, 10–12 and 17–20 | C | 11:00 and 19:00 are the top hours |
| A small group of repeat no-show patients | G | 20 patients miss 39% of visits; everyone else misses 5% |
| Failed, retried and refunded Paymob payments | D, payment mix | success rate 89.4%, net revenue 395,450 EGP |
| Dermatology doctors edit the AI most, internal medicine least | H, I | dermatology 31%, internal medicine 9% |
| Orthopedics gets the most wrong-specialty complaints | J | orthopedics 88% routing accuracy, others 93–95% |
| Seasonal symptoms | M | winter: fever, sore throat, cough; summer: rash, sunburn, thirst |

Results differ a little from day to day, because the six months are counted back from today. Change `@Seed` at the top of the script for a different but similar data set.

---

## 7. Publishing with a university (Edu) account

### 7.1 Checklist

- [ ] Sign in to Power BI Desktop and app.powerbi.com with the **university account**, not a personal email. Power BI doesn't accept personal Gmail or Outlook accounts.
- [ ] Check the licence: app.powerbi.com → profile picture → *View account*. **Free** can publish to *My workspace* only and can't share. **Pro** (included in some Microsoft 365 A5 plans, or the 60-day trial) can create a shared workspace and share.
- [ ] Create a workspace (for example `NABD Graduation`) and add teammates as **Viewer** or **Contributor**.
- [ ] Publish from Desktop to that workspace.
- [ ] Set up refresh (section 3.3) or plan to refresh in Desktop and publish again before the demo.
- [ ] If Publish to web is needed (7.2), check it's allowed: university IT often turns it off in the Admin portal → Tenant settings → *Publish to web*. Ask early; it can take days.
- [ ] Before any public link: set the clinic slicer and a report-level filter to `nabd-bi-demo`, and check no page shows a real person's name, email or phone.

### 7.2 Publish to web vs Embedded

| | **Publish to web** | **Power BI Embedded ("App Owns Data")** |
|---|---|---|
| Who can see it | **Anyone with the link, no sign-in.** The link can be shared, and search engines can index it. | Only signed-in NABD admins; the API checks the role first. |
| Setup | Two clicks: File → Embed report → Publish to web | Microsoft Entra app registration, a service principal, a workspace on Embedded/Fabric capacity (an A SKU from about $1/hour, which can be paused), a backend endpoint that issues embed tokens, and the `powerbi-client-react` package |
| Per-clinic filtering | None: everyone sees everything in the report | Row-level security: the API passes the admin's clinic as the effective identity, with an RLS role on `ClinicSlug` |
| Cost | Free with Pro | Capacity billing |
| Fits | **The graduation demo with synthetic data** | A real clinic with real patients |

> ⚠️ **Patient data warning.** Publish to web makes the report **public on the internet**. NABD data is health data: appointments, no-shows, symptoms and payments, all tied to patient IDs. **Never** publish to web a report that holds a real clinic's data, even "only for the demo", even with names hidden. Combining dates, specialties and symptoms can identify people. Use Publish to web **only** with the `nabd-bi-demo` synthetic clinic, and delete the link after the defence (File → Embed codes → delete). For real data, use Embedded with RLS, or share inside the Power BI workspace.

### 7.3 Showing the report in the NABD admin area

The app already has this; no code change is needed for the demo.
- **Where:** admin sign-in → **Power BI** page, route `/admin/powerbi`, file `frontend/src/features/admin/PowerBiPage.tsx`. The brief said `/admin/analytics`; the existing route is `/admin/powerbi`.
- **How:** paste the Publish to web link (`https://app.powerbi.com/view?r=…`) into the page's form and save. The API stores it per clinic (`Tenants.PowerBiUrl`) and both the API and the page refuse any link that doesn't start with `https://app.powerbi.com/`.
- It's shown in an iframe with Fullscreen and Refresh data buttons.

The part that renders it, for reference:

```tsx
// frontend/src/features/admin/PowerBiPage.tsx (the rendering part, reformatted)
const POWER_BI = 'https://app.powerbi.com/';

{saved.startsWith(POWER_BI) ? (
  <div key={round} className="tw-overflow-hidden tw-rounded-xl tw-border">  {/* Refresh data: round + 1 reloads it */}
    <iframe
      title="NABD Power BI Analytics"
      src={saved}
      width="100%"
      height="800"
      allowFullScreen
      referrerPolicy="no-referrer"
    />
  </div>
) : (
  <EmptyState />  // "Analytics dashboard is not configured yet"
)}
```

For Embedded later, replace the iframe with `<PowerBIEmbed>` from `powerbi-client-react`, fed by a new admin-only API endpoint that returns `{ embedUrl, reportId, accessToken }` and applies the clinic's RLS identity. The URL check and the per-clinic storage stay as they are.

---

## 8. Privacy rules for the report

- Show **patient IDs or counts, never names**, phone numbers or emails. The views don't expose them; keep it that way.
- The synthetic clinic uses invented names and `[synthetic]` placeholder text. There is no real patient data in this package.
- Don't export the published report's underlying data: in the service, set dataset → Settings → *Export data* to "summarised data only".

---

## 9. Done means

- [ ] `03_reconciliation.sql` shows 14 × PASS.
- [ ] With Clinic = `nabd-bi-demo` and no other filter, the report's cards match the script's headline numbers (bookings, cancellation %, no-show %, gross, net, payment success %, routing %, confirmed / edited / appointment required %).
- [ ] Both pages work in the light and dark themes.
- [ ] Slicers are synced across the pages; Friday shows empty in the heat map.
- [ ] Published to the workspace; if published to web, only the synthetic clinic is visible and the link opens in `/admin/powerbi`.
