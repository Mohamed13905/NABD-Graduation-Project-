# REST and SignalR contract

Draft v0, derived from the existing screens. **The detailed backend specification replaces anything here that differs.** The frontend's mock API follows this file until then.

- Base path `/api`, JSON in camelCase, times in UTC ISO 8601.
- Errors use RFC 7807 ProblemDetails.
- Access token in the `Authorization: Bearer` header. Roles: `Patient`, `Doctor`, `Admin`, set only by the server.

## REST

| Area | Endpoints |
|---|---|
| Auth | `POST /auth/register`, `/auth/verify-otp`, `/auth/resend-otp`, `/auth/login`, `/auth/refresh`, `/auth/logout`, `/auth/forgot-password`, `/auth/reset-password` |
| Catalogue | `GET /specialties`, `/branches`, `/doctors?specialtyKey=`, `/doctors/{id}/dates` (working days with a free time), `/doctors/{id}/slots?branchId=&date=` |
| Appointments | `POST /appointments/hold`, `GET /appointments/mine`, `POST /appointments/{id}/reschedule`, `/appointments/{id}/cancel` |
| Payments | `POST /payments/checkout`, `GET /payments/{id}`, `POST /payments/paymob/webhook` |
| Triage | `POST /triage/conversations`, `GET /triage/conversations`, `POST /triage/conversations/{id}/messages`, `/triage/conversations/{id}/attachments`, `/triage/conversations/{id}/submit` |
| Cases, patient | `GET /cases/mine` |
| Cases, doctor | `GET /cases`, `GET /cases/{id}`, `POST /cases/{id}/claim`, `/approve`, `/release-edited`, `/request-appointment`, `/reject`, `/acknowledge` |
| Records | `GET/PUT /profile`, `GET /records/visits`, `GET/POST /prescriptions`, `GET/POST /documents` |
| Physiotherapy | `GET/POST /physio/prescriptions`, `GET/POST /physio/sessions`, `POST /physio/sessions/{id}/confirm` |
| Articles | `GET /articles`, `POST /articles`, `PUT/DELETE /articles/{id}` |
| Admin | `PUT /admin/specialties/{key}`, `/admin/branches/{id}`, `/admin/doctors/{id}`, `GET /admin/stats` |

### Specialty

```json
{ "key": "ent", "nameAr": "الأنف والأذن والحنجرة", "nameEn": "ENT", "icon": "Ear", "isActive": true, "isBookable": true, "aiEnabled": true }
```

### Case states

`PendingReview` → `InReview` → `Approved`, `ApprovedWithEdits`, `AppointmentRequested` or `Rejected`

`GET /cases/mine` never contains the AI draft. `releasedText` is present only for `Approved` and `ApprovedWithEdits`. Doctor actions send `rowVersion`; a stale one returns 409.

## SignalR

| Hub | Server events |
|---|---|
| `/hubs/queue` | `QueueUpdated` |
| `/hubs/cases` | `CaseCreated`, `CaseUpdated`, `EmergencyRaised`, `EmergencyAcknowledged` |
| `/hubs/chat` | `MessageReceived` |

The server assigns groups from the signed-in user's role and specialty. Clients cannot choose one. Patients receive `CaseUpdated` with status only.
