# RAG contract: backend and n8n

Version 3. It matches [Final_RAG_NABD.json](../../rag/workflows/Final_RAG_NABD.json). Patients use NABD AI Chat and doctors use the Doctor Workspace.

- **Transport:** HTTPS POST with JSON. The address is `https://<your n8n>/webhook/nabd/...`.
- **Authentication:** the `X-NABD-Webhook-Secret` header in both directions. n8n answers 403 without it.
- **Who calls n8n:** only the backend, after its own access checks. The browser never does.
- **Personal data:** send IDs only. Never send names, phone numbers or emails. The backend adds the patient's name to the review item itself.
- **Errors:** `{ "error": { "code": "...", "message": "..." } }`. Some also have `status`.
- **Size:** 16 MB per request, which is about 11 MB of file before base64.

Each specialty's ID, name and collection come from the backend's database in every call. Nothing about a specialty is written in the workflow, so a new one needs no n8n change.

## 1. `POST /webhook/nabd/chat`

```json
{
  "conversationId": "UUID",
  "patientId": "UUID",
  "specialtyId": "UUID",
  "specialtyName": "Cardiology",
  "qdrantCollectionName": "nabd_cardiology",
  "messageId": "unique per message",
  "language": "ar",
  "message": "up to 4000 characters",
  "media": { "type": "voice", "mimeType": "audio/ogg", "base64": "..." }
}
```

`language` is `ar` (default) or `en`. `media` is optional: `voice`, `image`, or `video` with one still image from the video. `message` may be empty when there is media.

```json
{
  "conversationId": "UUID", "messageId": "...", "specialtyId": "UUID",
  "status": "in_progress",
  "kind": "question",
  "urgency": "routine",
  "reply": "...",
  "warningSigns": [],
  "sources": [{ "specialtyId": "UUID", "documentId": "...", "fileName": "...", "excerpt": "..." }],
  "safetyFilterApplied": false
}
```

| `kind` | Meaning |
|---|---|
| `question` | The assistant needs to know more |
| `assessment` | A preliminary assessment with at least one source. **The backend hides it until a doctor decides** |
| `out_of_scope` | Belongs to another specialty |
| `no_knowledge` | The documents do not cover it, or the answer was blocked as unsafe |
| `emergency_guidance` | Show at once. The conversation stops and `status` is `pending_doctor_review` |

`urgency` is `routine`, `urgent` or `emergency`. Repeating a `messageId` returns the same answer. After a 502, send the same message again.

## 2. `POST /webhook/nabd/end-conversation`

```json
{
  "conversationId": "UUID", "patientId": "UUID", "specialtyId": "UUID", "specialtyName": "Cardiology", "language": "ar",
  "transcript": [{ "role": "patient", "text": "...", "at": "2026-12-20T10:00:00Z" }],
  "callbackUrl": "https://<backend>/api/webhooks/n8n/case-summary"
}
```

`transcript` is optional. When sent, it replaces n8n's own copy, so the backend should send it. `role` is `patient`, `assistant` or `system`.

- **Without `callbackUrl`:** the answer is the review item below. Use this when n8n cannot reach the backend, such as on your own machine.
- **With `callbackUrl`:** the answer is 202 with `status` and `patientMessage`. The review item is then posted to that address.

```json
{
  "event": "conversation_ended",
  "conversationId": "UUID", "patientId": "UUID", "specialtyId": "UUID", "specialtyName": "Cardiology",
  "status": "pending_doctor_review",
  "startedAt": "...", "endedAt": "...",
  "hasAiSummary": true,
  "overview": "...", "preliminaryAssessment": "...", "responseForPatient": "...",
  "symptoms": [], "medicalHistory": [], "answers": [], "measurements": [], "recommendations": [], "warningSigns": [],
  "urgency": "routine",
  "sources": [],
  "safetyFilterApplied": false,
  "transcript": [{ "role": "patient", "kind": "text", "text": "...", "at": "..." }],
  "patientMessage": { "ar": "...", "en": "..." }
}
```

`overview` and `preliminaryAssessment` are for the doctor, in Arabic. `responseForPatient` is in the patient's language and is empty if it broke a safety rule. If the AI fails, `hasAiSummary` is false and the transcript is still there. Call again to retry.

## 3. `POST /webhook/nabd/doctor-review`

```json
{
  "conversationId": "UUID", "patientId": "UUID", "specialtyId": "UUID", "doctorId": "UUID",
  "action": "edit_ai_response",
  "editedResponse": "...",
  "reason": "...",
  "callbackUrl": "https://..."
}
```

| `action` | Also needs | New status |
|---|---|---|
| `confirm_ai_response` | A stored AI response | `confirmed` |
| `edit_ai_response` | `editedResponse` | `edited` |
| `request_patient_appointment` | `reason` | `appointment_required` |

```json
{
  "event": "review_decided",
  "conversationId": "UUID", "patientId": "UUID", "specialtyId": "UUID",
  "action": "edit_ai_response", "status": "edited",
  "record": { "doctorId": "UUID", "reviewedAt": "...", "originalAiResponse": "...", "editedResponse": "...", "reason": null },
  "patientNotification": { "messageEn": "...", "messageAr": "...", "response": "...", "booking": null }
}
```

Only `patientNotification` may reach the patient. `booking` holds `conversationId`, `specialtyId` and `suggestedDoctorId` for the booking page. `callbackUrl` is optional and receives the same body.

n8n cannot know which doctor may review which case. **The backend must check that before calling.** It also owns `appointment_pending` and `appointment_confirmed`, because it checks free times and payment.

## 4. `POST /webhook/nabd/ingest`

```json
{
  "specialtyId": "UUID", "specialtyName": "Cardiology", "qdrantCollectionName": "nabd_cardiology",
  "file": { "documentId": "stable ID", "fileName": "guide.pdf", "base64": "..." }
}
```

| Send | Result |
|---|---|
| `file` | Stores the PDF. The same `documentId` replaces its earlier version |
| `driveFolderId` and `callbackUrl` | Answers 202, loads that specialty's Drive folder, then posts a report. Stored files are skipped unless `replace` is true |
| Neither | Creates the empty collection. Do this when AI chat is turned on for a specialty |

```json
{ "event": "ingestion_finished", "specialtyId": "UUID", "qdrantCollectionName": "...", "stored": 1, "skipped": 0, "failed": 0,
  "documents": [{ "documentId": "...", "fileName": "...", "status": "stored", "passages": 12, "error": null }] }
```

## Callbacks to the backend

Callbacks carry the secret and an `Idempotency-Key` header, and are tried three times. Apply each event once. The backend takes the review item at `POST /api/webhooks/n8n/case-summary`, and otherwise asks `end-conversation` without `callbackUrl` and waits.

## Error codes

| HTTP | Code |
|---|---|
| 400 | `request.invalid`, `review.response`, `review.reason` |
| 403 | `conversation.patient_mismatch`, or a wrong secret |
| 404 | `conversation.not_found` |
| 409 | `conversation.specialty_locked`, `conversation.ended`, `conversation.empty`, `review.not_pending`, `review.already_decided`, `review.no_ai_response`, `specialty.collection_in_use` |
| 422 | A PDF that could not be read. The body is the ingestion report |
| 502 | `ai.unavailable`, `ai.invalid_reply`, `ai.specialty_leak`, `qdrant.unavailable` |

## Backend rules

1. Run the same emergency rules before calling n8n, so they work when n8n is down. Use the higher urgency and never lower it. The two lists must stay the same: `EmergencyRules.cs` in the backend and the `Check Warning Signs` node in n8n. The backend also reads Arabic digits in blood pressure values.
2. If any source's `specialtyId` differs from the conversation's, discard the whole reply and log it.
3. Never return an `assessment`, `preliminaryAssessment` or `responseForPatient` to the patient before a doctor decides.
4. On a timeout or 502, show a neutral message. The patient can still end the conversation. Text that n8n missed is added to the front of the next `message`.
5. The backend's database is the system of record. n8n keeps a working copy for memory and the specialty lock.
