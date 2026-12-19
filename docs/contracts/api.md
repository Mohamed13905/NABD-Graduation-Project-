# REST and SignalR contract

Follows the backend specification. Sign-in, account, catalogue, booking, payment, queue, notification, admin and platform endpoints exist now. AI chat and review come in Phase 4, and records, physiotherapy, messages, articles and statistics after that. In Development, `/swagger` shows the exact fields of the endpoints that exist. **The frontend's mock API still follows the older case states** and changes when it is connected.

- Base path `/api`, JSON in camelCase, times in UTC ISO 8601.
- Errors use RFC 7807 ProblemDetails, with a stable `code`. Validation errors list messages per field in `errors`.
- Visitors who are not signed in choose the clinic with the `X-NABD-Clinic: <slug>` header, or get the default clinic. For signed-in users the token decides and the header is ignored.
- Enum values are snake case, such as `pending_doctor_review`.
- Access token in the `Authorization: Bearer` header. It also carries the clinic, so clients never send a tenant ID. Roles: `patient`, `doctor`, `admin`, `platform_admin`, set only by the server.

## REST

| Area | Endpoints |
|---|---|
| Auth | `POST /auth/register`, `/auth/verify-otp`, `/auth/resend-otp`, `/auth/login`, `/auth/login-code`, `/auth/login-code/verify`, `/auth/forgot-password`, `/auth/reset-password`, `/auth/refresh`, `/auth/logout` |
| Account | `GET /me`, patient `GET/PUT /profile` |
| Patients, doctor | `GET /patients?search=&page=`, `GET /patients/{id}` |
| Catalogue | `GET /clinic` (name and branding), `/specialties`, `/branches`, `/doctors?specialtyKey=`, `/doctors/{id}/dates?branchId=` (days with a free time, up to 60 days ahead), `/doctors/{id}/slots?branchId=&date=` |
| Appointments | Patient: `POST /appointments/hold`, `GET /appointments/mine`. Staff: `GET /appointments?from=&to=&doctorId=`, `POST /appointments/{id}/complete`, `/appointments/{id}/no-show`. Both: `GET /appointments/{id}`, `POST /appointments/{id}/reschedule`, `/appointments/{id}/cancel` |
| Queue | Both: `POST /queue/check-in`. Patient: `GET /queue/mine`. Staff: `GET /queue?doctorId=`, `POST /queue/next`, `/queue/{id}/call`, `/queue/{id}/finish`, `/queue/{id}/skip` |
| Payments | Patient: `GET /payments/methods`, `POST /payments/checkout`. Both: `GET /payments/{id}`. Admin: `GET /admin/refunds`, `POST /admin/payments/{id}/refund`. Paymob only: `POST /payments/paymob/webhook` |
| AI chat, patient | `POST /conversations`, `GET /conversations`, `GET /conversations/{id}`, `POST /conversations/{id}/messages`, `/conversations/{id}/attachments`, `/conversations/{id}/end` |
| AI review, doctor | `GET /reviews`, `GET /reviews/{conversationId}`, `POST /reviews/{conversationId}/confirm`, `/edit`, `/request-appointment` |
| Emergencies, staff | `GET /emergencies`, `POST /emergencies/{conversationId}/acknowledge` |
| Notifications | `GET /notifications`, `POST /notifications/{id}/read` |
| Records | `GET /records/visits`, `GET/POST /prescriptions`, `GET/POST /documents` |
| Physiotherapy | `GET/POST /physio/prescriptions`, `GET/POST /physio/sessions`, `POST /physio/sessions/{id}/confirm` |
| Articles | `GET /articles`, `POST /articles`, `PUT/DELETE /articles/{id}` |
| Admin | `PUT /admin/clinic`, `GET/PUT /admin/power-bi`, `GET/POST /admin/specialties`, `PUT /admin/specialties/{key}`, `GET/POST /admin/branches`, `PUT /admin/branches/{id}`, `GET/POST /admin/doctors`, `PUT /admin/doctors/{id}`, `POST /admin/doctors/{id}/schedules`, `DELETE /admin/doctors/{id}/schedules/{scheduleId}`, `GET /admin/users`, `PUT /admin/users/{id}/active`, `POST /admin/admins`, `GET /admin/stats` |
| Platform admin | `GET/POST /platform/clinics`, `PUT /platform/clinics/{id}/active` |

### Sign-in

1. `register`, `login-code` and `forgot-password` return a `challengeId`. They answer the same way whether or not the account exists.
2. Send it back with the six-digit code to `verify-otp`, `login-code/verify` or `reset-password`.
3. Signing in returns `accessToken`, `expiresAt` and `user`. Keep the access token in memory. The refresh token is only in an HTTP-only cookie, so send requests to `/auth` with credentials.
4. Before `expiresAt`, call `refresh`. On 409 `token.already_rotated`, another tab was first: call it once more. On 401, show the sign-in page.

Doctors and admins are invited by email and set their password with `forgot-password`. Nobody can choose their own role.

### Booking and payment

1. `hold` takes `doctorId`, `specialtyKey`, `branchId`, `startsAt` and an optional `conversationId`. The time is reserved until `holdExpiresAt`, ten minutes later. A patient has one hold at a time, so a new one releases the last.
2. `checkout` takes `appointmentId` and `method` (`card` or `wallet`), and returns `paymentId` and `checkoutUrl`. Send the browser there. For a free visit the URL is empty and the booking is confirmed at once. On 409 `patient.phone_required`, ask for a phone number first.
3. Paymob sends the patient back to the frontend. **That address proves nothing.** Its `merchant_order_id` is `nabd-` plus the payment ID. Read `GET /payments/{id}` until `status` is no longer `pending`, or wait for `PaymentUpdated`.

| Appointment status | Meaning |
|---|---|
| `held` | Reserved while the patient pays |
| `confirmed` | Paid, or free |
| `completed`, `no_show` | The visit is over |
| `cancelled`, `expired` | The time is free again |

Payment statuses are `pending`, `paid`, `failed` and `refunded`. After `failed` the patient may try again while the hold lasts. Cancelling a paid booking, paying too late and paying twice put the payment on `GET /admin/refunds`. Money is returned only when an admin asks for it.

### Queue

Patients can check in from one hour before their appointment, and staff at any time that day. Ticket statuses are `waiting`, `in_consultation`, `done` and `skipped`. Finishing a ticket completes the visit. Doctors see their own line, and admins choose one with `doctorId`.

### Specialty

```json
{ "key": "ent", "nameAr": "الأنف والأذن والحنجرة", "nameEn": "ENT", "descriptionAr": "...", "descriptionEn": "...", "icon": "Ear", "module": "none", "isActive": true, "isBookable": true, "aiEnabled": true }
```

### Conversation statuses

| Status | Reached by |
|---|---|
| `in_progress` | Patient starts a conversation |
| `pending_doctor_review` | Patient ends it, or an emergency is found |
| `confirmed` | Doctor confirms the AI response |
| `edited` | Doctor edits the AI response |
| `appointment_required` | Doctor requests an appointment. Also when a linked booking is cancelled or its hold expires |
| `appointment_pending` | Patient holds a time for it |
| `appointment_confirmed` | Payment is confirmed |

Doctors have exactly three review actions: confirm, edit and request appointment. Acknowledging an emergency only says that someone has seen it.

Patient endpoints never contain an AI assessment, the AI summary or the original AI response of an edited case. `responseForPatient` is empty until a doctor decides. Doctor actions send `rowVersion`; a stale one returns 409.

## SignalR

| Hub | Server events |
|---|---|
| `/hubs/queue` | `QueueUpdated` { doctorId, branchId, day } |
| `/hubs/notifications` | `NotificationCreated` { notificationId }, `AppointmentUpdated` { appointmentId, status }, `PaymentUpdated` { paymentId, appointmentId, status } |
| `/hubs/conversations` | Phase 4: `ReviewCreated`, `ConversationStatusChanged`, `EmergencyRaised`, `EmergencyAcknowledged` |
| `/hubs/chat` | Later: `MessageReceived` |

Pass the access token with the client's `accessTokenFactory`. The connection closes when that token expires, so refresh and connect again. Messages carry ids and statuses only: read the data through the API after each one, and after every reconnect.

The server assigns groups from the signed-in user's role and specialty. Clients cannot choose one. Groups never cross clinics. Patients receive `ConversationStatusChanged` with the status only.
