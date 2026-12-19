# RAG contract: backend and n8n

Draft v2, following the backend specification. There is no Telegram: patients use NABD AI Chat and doctors use the Doctor Workspace.

- Transport: HTTPS POST, JSON.
- Authentication: `X-NABD-Webhook-Secret` header in both directions, held in user-secrets and n8n's credential store.
- Every call carries an `Idempotency-Key` header. A repeated key has no effect.
- n8n keeps no conversation state. The backend sends the conversation's own history each time.
- Never send names, phone numbers, emails or patient IDs.

## Specialties

Specialties and their collections are stored in the backend's database, not in this file. The backend sends `qdrantCollection` from the conversation record, where it was fixed at the start. n8n must check it against its own allowlist for that `specialtyKey` and return 400 if they do not match.

There is no fallback to another collection. A specialty with AI turned off has no collection and is never sent.

## Backend to n8n: `nabd-triage-chat`

```json
{
  "conversationId": "UUID",
  "specialtyId": "UUID",
  "specialtyKey": "internal_medicine",
  "qdrantCollection": "nabd_internal_medicine",
  "ragConfigurationKey": null,
  "language": "ar",
  "history": [{ "role": "patient", "text": "..." }],
  "message": "...",
  "media": { "type": "image", "mimeType": "image/jpeg", "base64": "..." }
}
```

`language` is `ar` or `en`. `role` is `patient` or `assistant`. `media` is optional, and its `type` is `image` or `voice`. Video and PDF files are never sent.

```json
{
  "reply": "...",
  "kind": "question",
  "urgency": "routine",
  "warningSigns": [],
  "sources": [{ "specialtyKey": "internal_medicine", "fileName": "...", "excerpt": "..." }]
}
```

| Field | Values |
|---|---|
| `kind` | `question`, `assessment`, `out_of_scope`, `no_knowledge` |
| `urgency` | `routine`, `urgent`, `emergency` |

## Backend to n8n: `nabd-case-summary`

Sent when a conversation ends. Request: the same fields without `message` and `media`.

```json
{
  "conversationId": "UUID",
  "overview": "...",
  "preliminaryAssessment": "...",
  "responseForPatient": "...",
  "symptoms": [], "medicalHistory": [], "answers": [], "measurements": [], "recommendations": [], "warningSigns": [],
  "urgency": "routine",
  "sources": []
}
```

`overview` and `preliminaryAssessment` are for the doctor, in Arabic. `responseForPatient` is in the patient's language.

## n8n to backend: `POST /api/webhooks/n8n/case-summary`

For a summary that takes too long to answer in the same response. Same body as above. Added in Phase 4.

## Backend rules

1. Run the red-flag rules before calling n8n. Use the higher of the two urgency levels and never lower it.
2. If any source's `specialtyKey` differs from the conversation's, discard the whole reply and log it.
3. Never return an `assessment`, `preliminaryAssessment` or `responseForPatient` to the patient before a doctor decides.
4. On timeout, error or invalid JSON, show a neutral fallback. The patient can still end the conversation, and the doctor works from the transcript.
