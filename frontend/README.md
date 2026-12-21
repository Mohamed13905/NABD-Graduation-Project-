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

## Look

Every screen follows the original NABD page. Bootstrap is the base, and the original's Tailwind classes sit on top with the prefix `tw-`, so the two never clash. Colours outside the classes are in `src/styles/app.css`.

The figures, ratings and reviews in `src/components/demoContent.ts` are invented. Replace them before real use.

Text uses only weights 400 and 500.

## Backend connection

Copy `.env.example` to `.env.local` and set `VITE_API_BASE_URL` (or `REACT_APP_API_BASE_URL`) to the API address, such as `https://localhost:7071/api`. Empty means demo data.

These services use it so far:

- `src/services/aiChatService.ts`: the patient's AI chat.
- `src/services/doctorReviewService.ts`: the Doctor Workspace AI Review (`/reviews`, built in backend phase 5.2).
- `src/services/notificationService.ts`: the patient's notifications (`/notifications`).
- `src/services/signalrService.ts`: live updates from `/hubs/conversations` and `/hubs/notifications`. Each screen stops listening when it closes.

They need a signed-in user's token, which real sign-in supplies in a later phase, so leave the address empty until then.

## Mock API

There is no backend yet. `src/api/mock` follows `docs/contracts/api.md` and keeps its data in your browser, rebuilt each day. Doctors, patients and figures are invented. Emails and payments are simulated, and triage asks fixed questions without calling an AI.

The mock checks roles and the review gate so the screens behave correctly, but it is **not secure**: everything runs in the visitor's browser. The real rules belong in the backend.

The red-flag list in `src/api/mock/redflags.ts` is a draft and needs a clinician's approval before real use.

## Text

English text is the key, and the Arabic is in `src/i18n/ar.ts`. A test fails if a translation is missing.
