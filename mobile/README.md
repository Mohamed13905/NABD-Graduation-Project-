# NABD mobile

The Flutter app for patients and doctors. It uses the same API as the web app: [docs/contracts/api.md](../docs/contracts/api.md).

## Run

Needs Flutter 3.50 or later, and the Android SDK for Android.

```sh
flutter pub get
flutter run                                                                  # demo data, no server
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5251/api              # Android emulator
flutter run --dart-define=API_BASE_URL=http://<PC-IP>:5251/api               # phone on the same network
```

For a phone, start the API so that other devices can reach it: `dotnet run --project backend/src/Nabd.WebApi --urls http://0.0.0.0:5251`.

| Setting | Meaning |
|---|---|
| `API_BASE_URL` | Ends with `/api`. Empty means demo data. Release builds need an `https` address |
| `CLINIC_SLUG` | Makes a build for one clinic, without the clinic choice. Empty lets users enter a clinic code |

Demo data has the clinics `nabd` and `giza`. Sign in as `patient@nabd.test`, `sara@nabd.test` (doctor), `mariam@nabd.test` (physical therapist) or `admin@nabd.test` with `nabd1234`. Every email code is `123456`.

## Check

```sh
flutter analyze
flutter test
```

## Layout

```
lib/
├─ main.dart     starts the app
├─ app/          app widget, shared services, routes per role, theme and language settings
├─ core/         config, contracts (DTOs), error, l10n, network, session, storage, theme, time, widgets
└─ features/     one folder per feature
```

## Good to know

- Import `package:material_ui/material_ui.dart`. This Flutter version deprecates `package:flutter/material.dart`, and the two do not mix.
- Texts are in `lib/core/l10n/app_en.arb` and `app_ar.arb`. `flutter pub get` generates the code.
- The access token stays in memory. The refresh token arrives as the `nabd_refresh` cookie and is kept in an encrypted Hive box, whose key is in the Keystore or Keychain.
- Visit times are shown in the clinic's time zone, from `GET /clinic`.
- Use `AppDropdown` for every dropdown. It keeps the list readable in light and dark mode.
- In demo data, "chest pain" raises an emergency, "tooth" gets an out-of-scope reply, and the third answer completes the assessment.
- The emergency alert is `EmergencyGate`. It opens over any page and always puts 123 first. The clinic's hours only add to it.
- Demo reviews live as long as the app runs: end a chat as the patient, sign in as `sara@nabd.test` for Internal Medicine, decide, then sign in as the patient again to see the result.
- Use `AutoText` for what people or the AI wrote, and `joinFacts` for lines that mix Arabic, Latin letters and digits.
- A payment counts only when `GET /payments/{id}` says so. `CheckoutView` closes when Paymob sends the patient back, and ignores what that address says.
- For real payments the server needs its Paymob settings, including a public `CallbackUrl`. In demo data, a page with two buttons stands in for Paymob.
- Live updates come from the hubs `/hubs/{conversations,notifications,chat}` while the app is on screen. They carry ids only, so each one makes the open screen read the API again. There are no push notifications: a closed app hears nothing.
- `Outbox` keeps texts that were sent while the server could not be reached, encrypted and per user, and sends them when it can. AI chat messages keep their `clientMessageId`, and direct messages are looked up first, so none arrives twice. Files and doctors' decisions never wait there: a file must be sent again, and a decision stays a draft.
- Doctors see their own figures, counted from `GET /appointments` and `GET /reviews`. The clinic's totals and the Power BI report are for admins only, because the server allows nobody else.
- The report is the link an admin saved on the website, opened only when it is on `app.powerbi.com`. The API issues no embed tokens. A "Publish to web" link is public, so never use one for a real clinic's data.
- In demo data, the other person receives, reads and answers a message by themselves within four seconds.
- Smart Physical Therapy opens only for patients with a physical therapy booking (from My appointments) and for physical therapists (from their home page). `redirectFor` guards the routes, and the server checks every request.
- The camera guide runs on the phone with Google ML Kit, whose pose model is BlazePose, the one behind MediaPipe Pose. Pictures are never saved or sent, only one angle per rep. Another engine can be added by implementing `PoseSources`.
- `RepCounter` holds the counting rules. The server does not say at which end an exercise rests, so the counter knows it for the three seeded exercises and works it out for others.
- On a computer, demo data shows a sample motion instead of the camera. Book a physical therapy visit as the patient to try it, then review the session as `mariam@nabd.test`.
