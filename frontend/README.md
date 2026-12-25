# Frontend

Arabic-first React app built with Vite, TypeScript and Bootstrap 5. English and dark mode are available from the top bar.

## Run it

Needs Node.js 24 or newer.

```
npm install
npm run dev
```

Open http://localhost:5173. The dark bar at the top signs you in as a patient, doctor or admin. It appears only in development.

## Checks

```
npm run typecheck
npm run lint
npm test
npm run build
```

`npm test` opens every page in Arabic and checks it with axe-core for accessibility. Colour contrast needs a real browser, so it is not part of it. The original colours fall short of WCAG's 4.5:1 for small text in places, such as white on `#0B8FAC` (3.8:1). A clinic can choose darker colours in its branding.

## Look

Every screen follows the original NABD page. Bootstrap is the base, and the original's Tailwind classes sit on top with the prefix `tw-`, so the two never clash. Colours outside the classes are in `src/styles/app.css`.

The figures, ratings and reviews in `src/components/demoContent.ts` are invented. Replace them before real use.

Text uses only weights 400 and 500.

## Backend connection

Copy `.env.example` to `.env.local` and set `VITE_API_BASE_URL=/api` (or `REACT_APP_API_BASE_URL`). Empty means demo data.

The dev server passes `/api` and `/hubs` on to `VITE_API_PROXY_TARGET` (default `https://localhost:7071`; use `http://localhost:5251` with the backend's `http` profile). The browser then sees one address, which the sign-in cookie needs: it is `SameSite=Strict` and only sent to `/api/auth`. `VITE_CLINIC_SLUG` picks the clinic; empty uses the backend's default.

These services use it so far:

- `src/services/authService.ts`: register with an email code, sign in, reset a password, sign out. The access token stays in memory. Before it expires, and after any 401, the service gets a new one with the refresh cookie, and tries once more when another tab rotated the cookie first (409 `token.already_rotated`). A reload signs the user back in the same way.
- `src/services/http.ts`: every request, with the token and `X-NABD-Clinic`.
- `src/services/catalogueService.ts`: the clinic, specialties, branches, doctors and the patient's own profile.

- `src/services/aiChatService.ts`: the patient's AI chat.
- `src/services/doctorReviewService.ts`: the Doctor Workspace AI Review (`/reviews`, built in backend phase 5.2).
- `src/services/notificationService.ts`: the patient's notifications (`/notifications`).
- `src/services/emergencyService.ts`: emergency alerts for doctors and admins (`/emergencies`).
- `src/services/fileService.ts`: chat files. `/files` needs the token, so each file is fetched into a local copy that is freed when it leaves the screen. Files other than images download instead of opening.
- `src/services/bookingService.ts`: free dates and times per branch, holding a time, checkout, the payment result, and the patient's and staff's appointments. A free visit (fee 0) is confirmed at checkout with no payment. A paid one goes to Paymob, which sends the patient back to `/payment-return`; set the backend's `Paymob:RedirectUrl` to that page. Only Paymob's signed callback confirms a payment, so the result page waits for it, live. Paid checkout has not been tried with a real Paymob account.
- `src/services/messagesService.ts`: patient and doctor messages, with files. New messages arrive live from `/hubs/chat`.
- `src/services/articlesService.ts`: health articles. Doctors publish their own, with a cover image; everyone reads them.
- `src/services/adminService.ts`: the admin area. Clinic branding, specialties, branches, doctors with their working hours, daily statistics and the Power BI link.
- `src/app/Branding.tsx`: paints the app with the clinic's colours, name and default language and theme. Tailwind's `brand` colours read CSS variables that it sets, and their defaults are the original NABD colours.
- `src/services/physioService.ts`: Smart Physical Therapy. The therapist prescribes exercises, the patient logs each session by hand (sets, reps and pain), and the therapist confirms it with a comment. The camera shows the patient their own picture only.
- `src/services/recordsService.ts`: prescriptions, uploaded lab and radiology files with the doctor's comment, and the doctor's list of patients. A file sent to a specialty lets that specialty's doctors open the patient's record.
- `src/services/queueService.ts`: checking in (from one hour before a visit today), the patient's place in the line, and the doctor's queue.
- `src/services/signalrService.ts`: live updates from `/hubs/conversations`, `/hubs/notifications`, `/hubs/queue` and `/hubs/chat`. Each screen stops listening when it closes, and the connections start again when a different user signs in.

Three services are **placeholders**. They have no AI behind them yet, return nothing, and the screens say so. Connect each one once, at startup:

- `src/services/voiceService.ts`: `connectTranscriber` turns a voice note into text that is sent with it. Recording, sending and playing voice notes already work without it.
- `src/services/poseTrackingService.ts`: `connectPoseTracker` gets the camera picture and a canvas over it on `/exercises`, and reports reps and cues.
- `src/services/analysisService.ts`: `connectAnalysis` reads scans and lab reports on `/check-labs`. Sending a file to a doctor, and comparing typed values with their range, already work without it.

The exercises in `src/features/exercises/library.ts` and the ranges in `src/features/labs/labReference.ts` are drafts and need a clinician's approval before real use.

With the backend's demo data, sign in as `patient@nabd.test`, `sara@nabd.test`, `mariam@nabd.test` or `admin@nabd.test` with its `Demo:Password` ([setup guide](../docs/SETUP.md)). Doctors and admins are invited by email and set their password with **Forgot password**. Tabs of one browser share the sign-in cookie, so a reloaded tab shows whoever signed in last. To try a patient and a doctor side by side, use a second browser or a private window. With the backend on, the demo role bar and one-click demo sign-in are hidden.

Every screen uses the backend when it is set. The demo data is used only without one.

## Mock API

Without a backend address, `src/api/mock` follows `docs/contracts/api.md` and keeps its data in your browser, rebuilt each day. Doctors, patients and figures are invented. Emails and payments are simulated, and triage asks fixed questions without calling an AI.

The mock checks roles and the review gate so the screens behave correctly, but it is **not secure**: everything runs in the visitor's browser. The real rules belong in the backend.

The red-flag list in `src/api/mock/redflags.ts` is a draft and needs a clinician's approval before real use.

## Text

English text is the key, and the Arabic is in `src/i18n/ar.ts`. A test fails if a translation is missing.
