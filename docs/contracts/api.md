# REST and SignalR contract

Draft v1, following the backend specification. Endpoints are added in Phases 2 to 4. **The frontend's mock API still follows the older case states** and changes when it is connected.

- Base path `/api`, JSON in camelCase, times in UTC ISO 8601.
- Errors use RFC 7807 ProblemDetails.
- Enum values are snake case, such as `pending_doctor_review`.
- Access token in the `Authorization: Bearer` header. It also carries the clinic, so clients never send a tenant ID. Roles: `patient`, `doctor`, `admin`, `platform_admin`, set only by the server.

## REST

| Area | Endpoints |
|---|---|
| Auth | `POST /auth/register`, `/auth/verify-otp`, `/auth/resend-otp`, `/auth/login`, `/auth/refresh`, `/auth/logout`, `/auth/forgot-password`, `/auth/reset-password` |
| Catalogue | `GET /specialties`, `/branches`, `/doctors?specialtyKey=`, `/doctors/{id}/dates` (working days with a free time), `/doctors/{id}/slots?branchId=&date=` |
| Appointments | `POST /appointments/hold`, `GET /appointments/mine`, `POST /appointments/{id}/reschedule`, `/appointments/{id}/cancel` |
| Payments | `POST /payments/checkout`, `GET /payments/{id}`, `POST /payments/paymob/webhook` |
| AI chat, patient | `POST /conversations`, `GET /conversations`, `GET /conversations/{id}`, `POST /conversations/{id}/messages`, `/conversations/{id}/attachments`, `/conversations/{id}/end` |
| AI review, doctor | `GET /reviews`, `GET /reviews/{conversationId}`, `POST /reviews/{conversationId}/confirm`, `/edit`, `/request-appointment` |
| Emergencies, staff | `GET /emergencies`, `POST /emergencies/{conversationId}/acknowledge` |
| Notifications | `GET /notifications`, `POST /notifications/{id}/read` |
| Records | `GET/PUT /profile`, `GET /records/visits`, `GET/POST /prescriptions`, `GET/POST /documents` |
| Physiotherapy | `GET/POST /physio/prescriptions`, `GET/POST /physio/sessions`, `POST /physio/sessions/{id}/confirm` |
| Articles | `GET /articles`, `POST /articles`, `PUT/DELETE /articles/{id}` |
| Admin | `PUT /admin/specialties/{key}`, `/admin/branches/{id}`, `/admin/doctors/{id}`, `GET /admin/stats` |

### Specialty

```json
{ "key": "ent", "nameAr": "الأنف والأذن والحنجرة", "nameEn": "ENT", "icon": "Ear", "isActive": true, "isBookable": true, "aiEnabled": true }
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
