# NABD RAG workflow

[Final_RAG_NABD.json](workflows/Final_RAG_NABD.json) is the upgraded `Final_RAG`. Patients use NABD AI Chat and doctors use the Doctor Workspace. The payloads are in the [RAG contract](../docs/contracts/rag.md).

The original export stays in `private/`, which Git ignores because it contains private IDs.

## Set up

1. In n8n, create these credentials with **exactly these names**, so the workflow finds them on import:

   | Name | Type | Value |
   |---|---|---|
   | `NABD webhook secret` | Header Auth | Name `X-NABD-Webhook-Secret`, value a long random text. The backend uses the same one |
   | `NABD Gemini` | Google Gemini (PaLM) API | Your Gemini key |
   | `NABD Qdrant` | Qdrant API | Your cluster address and key |
   | `NABD Google Drive` | Google Drive OAuth2 | Only for loading Drive folders |

2. Import `workflows/Final_RAG_NABD.json`.
3. Open the **NABD Settings** node and enter your Qdrant address.
4. Click **Execute workflow** once. It creates the `NABD_MEMORY` table.
5. Activate the workflow. Deactivate the old one.
6. Call `/webhook/nabd/ingest` once for every specialty with AI chat, even if it has no documents yet. This creates its collection.

**Load your current PDFs again through `/webhook/nabd/ingest`.** The old `moVDB` collection has no specialty tags, so it is not used. It is also not changed or deleted.

## What changed

The original had 77 nodes. 35 stay with the same type and version, 42 were removed and 49 were added, which makes 84.

| Part | Before | Now |
|---|---|---|
| Entry | One Telegram trigger | Four webhooks, each checking the secret |
| Doctor | One fixed doctor on Telegram | Any authorised doctor, through the Doctor Workspace |
| Specialties | Diabetes and blood pressure in the prompt | Sent by NABD in each call |
| Documents | One shared collection | One collection per specialty |
| Memory | By Telegram chat, so one patient's chats mixed | By conversation, patient and specialty |
| Emergencies | An instruction in the prompt | Fixed Arabic and English rules that run before the AI |
| Doctor's decision | Second case overwrote the first | Stored per conversation, original and edited text kept apart |

**Replaced, with the reason**

- **Simple Memory:** it is lost when n8n restarts and does not work with several workers. The same job is now done by the `MEMORY` table, which also holds the transcript.
- **Google Sheets log:** it already lists your PDFs as loaded, so they would have been skipped for the new collections. The workflow asks Qdrant instead.
- **Hourly Drive check:** it could not know a file's specialty. The backend now starts a folder load for one specialty.
- **Doctor voice notes and images:** they would have reached the patient as unchecked transcription. The doctor types the edited response.

**Faults fixed on the way**

- The file name was used as the metadata key, so passages could not be filtered.
- The prompt asked for both languages and also forbade it. It now answers in the language NABD sends.

## How specialties are kept apart

1. The first message locks the conversation to its patient, specialty and collection. A different one gets 409, before any AI call.
2. The search tool opens only that collection. The AI chooses the search words, never the collection.
3. Qdrant also filters every search by `specialtyId`.
4. `Check AI Reply` discards the whole answer if any passage has another specialty's ID.
5. Loading refuses a collection that already holds another specialty's documents.

## Test results

[workflow.test.mjs](tests/workflow.test.mjs) imports the file into a real n8n (2.50.16) and calls its webhooks. All 12 tests pass.

| Scenario | Checked |
|---|---|
| 1. Specialty isolation | Marker texts in two specialties never cross, even with a wrong collection name or a wrongly tagged passage |
| 2. Specialty switching | Refused with guidance to start a new conversation, and the AI is not asked |
| 3. Conversation isolation | Four chats at once, three from one patient, never see each other's messages |
| 4. End conversation | No more messages, full transcript with times, summary, confirmation, callback, and AI failure |
| 5. Doctor confirmation | Exact message, doctor, time, original kept, no second decision |
| 6. Doctor editing | Both texts stored, and the patient part holds only the edited one |
| 7. Appointment request | Exact message and booking details. The internal reason stays out of the patient's part |
| 8. Unauthorized access | Missing or wrong secret on all four webhooks, another patient's conversation, and bad input |
| 9. Emergency handling | Arabic and English signs get advice with Gemini switched off |
| Also | Unsafe or invented answers, retries, voice, images, video stills, and document loading |

**Not tested yet**

- **Gemini, Qdrant and NABD were local stand-ins.** Real answer quality, including how well Gemini stays within a specialty, needs your keys and approved PDFs.
- **Google Drive** search and download were replaced in the test, because they need your sign-in.
- **n8n Cloud** itself. The test ran n8n on a local machine.
- **Which doctor may review which case** is checked by the backend, in Phase 4. So are `appointment_pending` and `appointment_confirmed`.

Run the tests with Node 24 or later and an installed n8n:

```powershell
$env:N8N_BIN = "<folder>\node_modules\n8n\bin\n8n"; node --test rag/tests/workflow.test.mjs
```

## Before real patients use it

- A clinician must approve the emergency rules in **Check Warning Signs** and the messages in both languages.
- The rules prefer a false alarm to a missed one. "I had a seizure years ago" also stops the chat.
- The dose and diagnosis filter catches common wording, not everything. The doctor's review is still required.
- The `NABD_MEMORY` table holds health information. Limit who can open your n8n project, and delete old rows regularly. n8n's execution history is turned off for this workflow.
- The summary and chat text go to Google Gemini. Check its data terms first.
