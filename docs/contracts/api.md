# REST and SignalR contract

Follows the backend specification. Sign-in, account, catalogue, patient profile, admin and platform endpoints exist now. The rest are added in Phases 3 and 4. In Development, `/swagger` shows the exact fields of the endpoints that exist. **The frontend's mock API still follows the older case states** and changes when it is connected.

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
| Catalogue | `GET /clinic` (name and branding), `/specialties`, `/branches`, `/doctors?specialtyKey=`, `/doctors/{id}/dates` (working days with a free time), `/doctors/{id}/slots?branchId=&date=` |
| Appointments | `POST /appointments/hold`, `GET /appointments/mine`, `POST /appointments/{id}/reschedule`, `/appointments/{id}/cancel` |
| Payments | `POST /payments/checkout`, `GET /payments/{id}`, `POST /payments/paymob/webhook` |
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
| `/hubs/queue` | `QueueUpdated` |
| `/hubs/conversations` | `ReviewCreated`, `ConversationStatusChanged`, `EmergencyRaised`, `EmergencyAcknowledged` |
| `/hubs/chat` | `MessageReceived` |

The server assigns groups from the signed-in user's role and specialty. Clients cannot choose one. Groups never cross clinics. Patients receive `ConversationStatusChanged` with the status only.
