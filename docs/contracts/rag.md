# RAG contract: backend to n8n

Draft v1. Only the backend calls these webhooks.

- Transport: HTTPS POST, JSON, answered in the same response.
- Authentication: `X-Nabd-Key` header, held in user-secrets and n8n's credential store.
- n8n keeps no conversation state. The backend sends recent history each time.
- Never send names, phone numbers, emails or patient IDs.

## Specialty keys

`dermatology`, `internal_medicine`, `orthopedics`, `ent`, `physical_therapy`

Each key maps to one Qdrant collection named `nabd_<key>`. `radiology_labs` is upload-for-review only and has no RAG access. Unknown keys return 400.

## POST `nabd-triage-chat`

```json
{
  "conversationId": "random UUID",
  "specialtyKey": "internal_medicine",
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
  "sources": [{ "specialty": "internal_medicine", "fileName": "...", "excerpt": "..." }],
  "isComplete": false
}
```

| Field | Values |
|---|---|
| `kind` | `question`, `assessment`, `out_of_scope`, `no_knowledge` |
| `urgency` | `routine`, `urgent`, `emergency` |

## POST `nabd-case-summary`

Request: `conversationId`, `specialtyKey`, `language`, `history`.
Response: `summary` (Arabic, for the doctor), `draftAssessment` (patient's language), `urgency`, `sources`.

## Backend rules

1. Run the red-flag rules before calling n8n. Use the higher of the two urgency levels and never lower it.
2. If any source's `specialty` differs from the request, discard the whole reply and log it.
3. Never return an `assessment` or `draftAssessment` to the patient. It goes to doctor review.
4. On timeout, error or invalid JSON, show a neutral fallback and still let the patient send the case to a doctor.
