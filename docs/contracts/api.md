# REST and SignalR contract

Follows the backend specification. Sign-in, account, catalogue, booking, payment, queue, notification, AI chat, review, records, physiotherapy, admin and platform endpoints exist now. Messages, articles and statistics exist too. In Development, `/swagger` shows the exact fields of every endpoint.

- Base path `/api`, JSON in camelCase, times in UTC ISO 8601.
- Errors use RFC 7807 ProblemDetails, with a stable `code`. Validation errors list messages per field in `errors`.
- Visitors who are not signed in choose the clinic with the `X-NABD-Clinic: <slug>` header, or get the default clinic. For signed-in users the token decides and the header is ignored.
- Enum values are snake case, such as `pending_doctor_review`.
- Too many requests get 429 `rate_limit` with `Retry-After` in seconds. A body over 2 MB gets 413, except on upload endpoints.
- `GET /health/live` and `GET /health` (with the database) answer `Healthy`, outside `/api`.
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
| Files | `GET /files/{id}`, for anyone who may see the file |
| Emergencies, staff | `GET /emergencies`, `POST /emergencies/{conversationId}/acknowledge` |
| Notifications | `GET /notifications`, `POST /notifications/{id}/read` |
| Records | Both: `GET /prescriptions`, `GET /documents`. Patient: `POST /documents`. Doctor: `POST /prescriptions`, `POST /documents/{id}/review`. Admin: `PUT/DELETE /admin/patients/{id}/insurance` |
| Physiotherapy | Both: `GET /physio/exercises`, `GET /physio/prescriptions`, `GET /physio/sessions`. Patient: `POST /physio/sessions`. Therapist: `POST /physio/prescriptions`, `POST /physio/sessions/{id}/confirm` |
| Messages | Both: `GET /messages/threads`, `GET /messages?patientId=` or `?doctorId=`, `POST /messages`, `POST /messages/attachments`, `POST /chat/messages/delivered`, `POST /chat/messages/read` |
| Articles | Everyone: `GET /articles?specialtyKey=`, `GET /articles/{id}/cover/{key}`. Doctor: `POST /articles`, `PUT/DELETE /articles/{id}` |
| Admin | `PUT /admin/clinic`, `GET/PUT /admin/power-bi`, `GET/POST /admin/specialties`, `PUT /admin/specialties/{key}`, `GET/POST /admin/branches`, `PUT /admin/branches/{id}`, `GET/POST /admin/doctors`, `PUT /admin/doctors/{id}`, `POST /admin/doctors/{id}/schedules`, `DELETE /admin/doctors/{id}/schedules/{scheduleId}`, `GET /admin/users`, `PUT /admin/users/{id}/active`, `POST /admin/admins`, `GET /admin/stats` |
| Platform admin | `GET/POST /platform/clinics`, `PUT /platform/clinics/{id}/active` |

### Sign-in

1. `register`, `login-code` and `forgot-password` return a `challengeId`. They answer the same way whether or not the account exists.
2. Send it back with the six-digit code to `verify-otp`, `login-code/verify` or `reset-password`.
3. Signing in returns `accessToken`, `expiresAt` and `user`. Keep the access token in memory. The refresh token is only in an HTTP-only cookie, so send requests to `/auth` with credentials. The cookie is `SameSite=Strict` and limited to `/api/auth`, so serve the frontend from the same site as the API (in development, through the Vite proxy).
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

### Records

Patients get their own prescriptions and documents. Doctors add `?patientId=`, and see only what belongs to their specialties.

1. `POST /prescriptions` takes `patientId`, `diagnosis`, `notes`, `medications` (`name`, `dosage`, `frequency`, `duration`, `instructions`) and `tests` (`name`, `kind`: `lab` or `radiology`). Add `specialtyKey` when the doctor has more than one specialty. Only current versions are listed.
2. `POST /documents` is a form with `file` (JPG, PNG, WebP or PDF, at most 10 MB), `kind` (`lab`, `radiology` or `document`), and optional `specialtyKey` and `note`. Without a specialty only the patient sees it. With one, every doctor of that specialty may open the patient's record, the file, and comment once with `review`.
3. Open a file with `GET /files/{id}` and the token.
4. A new prescription and a comment each send the patient a `record_updated` notification, which never includes the medical text.
5. Only admins set insurance. Patients read it in `GET /profile`.

### Physiotherapy

Patients need a confirmed or completed visit in a physical therapy specialty (`canUsePhysicalTherapy` in `GET /me`); otherwise 403 `physio.no_booking`. Doctors need a physical therapy specialty; otherwise 403 `physio.not_therapist`. Doctors may add `?patientId=` to the lists.

1. Every clinic starts with four exercises: `shoulder_raise`, `squat`, `knee_extension` and `neck_tilt`. Running `seed` again adds any that are missing.
2. `POST /physio/prescriptions` takes `patientId`, `exerciseKey`, `sets` (1 to 20) and `reps` (1 to 100). The patient must have had a physical therapy visit (409 `physio.patient_not_booked`). Prescribing the same exercise again replaces it.
3. `POST /physio/sessions` takes `prescriptionId`, `setsDone`, `repsDone` (the total), `painLevel` (0 to 10) and `engine`: `manual` (the default) or a camera engine (`media_pipe_pose`, `move_net`, `yolo`, `open_cv`). A camera session may send up to 2,000 `measurements` (`repNumber`, `joint`, `angle`, `isCorrect`, `feedback`), never images. `formScore` is the share of reps whose every measurement was correct.
4. `confirm` takes an optional `comment`. A session is confirmed once (409 `physio.confirmed`).
5. A new exercise and a confirmed session each send the patient a `physio_updated` notification, without medical text.

### Messages

Patients name a doctor with `doctorId`; doctors name a patient with `patientId`. The server fills in the signed-in side.

1. A patient may write to a doctor they have a confirmed, completed or missed visit with. A doctor may write to patients they may open. Either may answer once the other has written. Anyone else gets 404 `message.thread_not_found`.
2. `GET /messages/threads` lists everyone the user has written with or may write to, with both names, `lastMessageAt`, `unread` and `lastMessage` (`text`, at most 120 characters, `isFromDoctor` and `attachment`, or null), latest first.
3. `GET /messages` returns the latest 200 messages, oldest first, each with `status` (`sent`, `delivered` or `read`), `deliveredAt` and `readAt`. Fetching them does not mark them read.
4. `POST /messages/attachments` takes `file` (the same types and 10 MB limit as AI chat) and the same `patientId` or `doctorId` form field. `POST /messages` takes `text` and `attachmentId`; one of the two is enough. A file is sent once, by the person who uploaded it. Both sides may open it at `GET /files/{id}`.
5. The other side gets one `direct_message` notification, without the text, until they read the thread. Both get `MessageCreated` on `/hubs/chat`, with `patientId`, `doctorId`, `messageId` and `isFromDoctor`.
6. `POST /chat/messages/delivered` takes `messageIds` (at most 200), or nothing for every message waiting for the user. The frontend calls it when it connects and when a message arrives, on any page. Messages not written to the user are ignored.
7. `POST /chat/messages/read` takes `lastReadMessageId`, and marks every message from the other side up to that one read. The frontend calls it when the message is on screen in a visible tab. Anyone but the recipient gets 404 `message.not_found`.
8. Both sides then get `MessageDelivered` (`deliveredAt`) or `MessagesRead` (`readAt`, `readByUserId`) on `/hubs/chat`, with `conversationId` (`<patientId>|<doctorId>`), `patientId`, `doctorId` and `messageIds`. Repeating a call changes nothing and sends nothing.

### Articles

`POST` and `PUT` take `specialtyKey` (one of the doctor's own, or empty for preventive care), `titleEn`/`titleAr`, `bodyEn`/`bodyAr` (one language is enough, up to 20,000 characters) and `cover`. A cover is a `data:` address of a JPG, PNG or WebP image of at most 1 MB; anything else keeps the current one. Only the author may change or delete an article (404 `article.not_found`). `coverUrl` is relative to `/api`, works without signing in, and changes with each new image.

### Admin and branding

1. `PUT /admin/clinic` takes `nameEn`, `nameAr`, `contactEmail`, `contactPhone`, `logoUrl` (an `https` address, or empty for none), `primaryColor` and `secondaryColor` (`#RRGGBB`), `theme` (`light` or `dark`) and `language` (`ar` or `en`). `GET /clinic` returns them to everyone, so the frontend paints itself with the clinic's colours and name. Theme and language are only defaults: a visitor's own choice wins.
2. `POST /admin/specialties` takes `key` (lowercase English, never changed later) and `details`: the fields below plus `qdrantCollectionName` and `ragConfigurationKey`. `PUT /admin/specialties/{key}` takes the details only. A new specialty appears on the home page and in booking at once. It is bookable only once a doctor has it and working hours.
3. `POST /admin/doctors` takes `email` and `details` (names, titles, bios, `years`, `fee`, `specialtyKeys`, `isActive`) and emails an invitation. Working hours are added one block at a time with `POST /admin/doctors/{id}/schedules` (`branchId`, `day` such as `monday`, `startTime`, `endTime`, `slotMinutes`).
4. `GET /admin/stats?from=&to=` (at most 366 days, 400 `stats.range` otherwise) returns one row per day, empty days included: `date`, `total`, `attended`, `noShow`, `cancelled` and `revenue` (paid payments only).

### Specialty

```json
{ "key": "ent", "nameAr": "الأنف والأذن والحنجرة", "nameEn": "ENT", "descriptionAr": "...", "descriptionEn": "...", "icon": "Ear", "module": "none", "isActive": true, "isBookable": true, "aiEnabled": true }
```

### AI chat

1. `POST /conversations` takes `specialtyKey` and `language` (`ar` by default). Both stay fixed. Another specialty needs a new conversation.
2. `attachments` takes one form field, `file`, of at most 10 MB, and returns its `id`. Images, PDF files, voice notes and videos are accepted. The AI reads images and voice notes. The rest is for the doctor.
3. `messages` takes `clientMessageId` (a new UUID per message), `text` and `attachmentId`. One of the last two is enough. It returns `aiAvailable` and the whole `conversation`.
4. When `aiAvailable` is false, the message is saved but has no answer. Send it again with the same `clientMessageId` to retry. The patient can also go on or end the conversation.
5. When `isEmergency` is true, the chat has stopped. Show the last message, which tells the patient to call 123.
6. `end` sends the conversation to the doctors.

An AI assessment never appears in `messages`. `hasAssessment` only says that one is waiting for the doctor. Allow about a minute for an answer. Each person can make 30 chat requests a minute.

### Emergencies

Doctors of the specialty and all admins get a notification and `EmergencyRaised` at once. If nobody calls `acknowledge` within five minutes, the admins get a second notification and an email without any patient details. `GET /emergencies` lists unanswered emergencies, then those answered in the last day, with the patient's name and phone.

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

### AI review

`GET /reviews` (optional `?status=`), `GET /reviews/{conversationId}` and each action answer with this shape. The list leaves `messages` empty:

| Field | Meaning |
|---|---|
| `conversationId`, `patientId`, `patientNameEn`, `patientNameAr`, `specialtyKey`, `specialtyNameEn`, `specialtyNameAr`, `endedAt` | Who, which conversation, which specialty, when |
| `status` | `pending_doctor_review`, `confirmed`, `edited`, `appointment_required`, `appointment_pending` or `appointment_confirmed` |
| `urgency`, `isEmergency` | `routine`, `urgent` or `emergency` |
| `hasAiSummary`, `summary`, `assessment`, `aiResponse`, `symptoms[]`, `medicalHistory[]`, `answers[]`, `measurements[]`, `recommendations[]`, `warningSigns[]` | The AI's output. `aiResponse` is the original AI response for the patient and never changes |
| `editedResponse` | The doctor's text, only when `edited` |
| `decision` | { `action`: `confirm_ai_response`, `edit_ai_response` or `request_patient_appointment`, `doctorId`, `at`, `reason` } |
| `appointmentId`, `acknowledgedAt`, `rowVersion` (text), `messages[]` (as in `/conversations`, plus AI assessments), `sources[]` { fileName, excerpt } | |

Action bodies: `confirm` { rowVersion }, `edit` { rowVersion, response }, `request-appointment` { rowVersion, reason }. `edit` is refused when `response` is empty (`review.response`) or equals `aiResponse` (`review.unchanged`); `request-appointment` when `reason` is empty (`review.reason`); any action when the status is not `pending_doctor_review` (409 `review.not_pending`) or `rowVersion` is old (409 `review.stale`). Only doctors may call these, and each sees and acts only on their own specialties (404 `review.not_found` otherwise).

Each action sends one notification to that conversation's patient, with `conversationId` set:

| Action | `kind` | `bodyEn` |
|---|---|---|
| confirm | `conversation_reviewed` | Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI. |
| edit | `conversation_reviewed` | Your conversation has been reviewed by the doctor. Please find the doctor's updated response below. |
| request-appointment | `appointment_requested` | After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. Please proceed to the appointment booking section to select a suitable date and time. |

`POST /appointments/hold` takes an optional `conversationId`. When set, the conversation must be `appointment_required` (or `appointment_pending`), belong to the patient and match the doctor's specialty. Holding moves it to `appointment_pending`. Only the payment webhook moves it to `appointment_confirmed`; an expired or cancelled hold moves it back to `appointment_required`. The reason the doctor gives is for staff only and never reaches the patient.

## SignalR

| Hub | Server events |
|---|---|
| `/hubs/queue` | `QueueUpdated` { doctorId, branchId, day } |
| `/hubs/notifications` | `NotificationCreated` { notificationId }, `AppointmentUpdated` { appointmentId, status }, `PaymentUpdated` { paymentId, appointmentId, status } |
| `/hubs/conversations` | Patient: `ConversationStatusChanged` { conversationId, status }. Staff: `EmergencyRaised`, `EmergencyAcknowledged` { conversationId }. Doctors of the specialty: `ReviewCreated`, `ReviewUpdated` { conversationId, status } |
| `/hubs/chat` | Patient and doctor: `MessageCreated` { patientId, doctorId, messageId } |

Pass the access token with the client's `accessTokenFactory`. The connection closes when that token expires, so refresh and connect again. Messages carry ids and statuses only: read the data through the API after each one, and after every reconnect.

The server assigns groups from the signed-in user's role and specialty. Clients cannot choose one. Groups never cross clinics. Patients receive `ConversationStatusChanged` with the status only.
