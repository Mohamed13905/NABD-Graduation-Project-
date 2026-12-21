# Final check (phase 7.3)

Run on 21 December 2026, on commit `e8a3085` plus the fixes below. It covers every row of the plan's [verification list](PLAN.md#verification).

**No outside accounts were set up on the test machine.** Gmail, Paymob, n8n Cloud, Gemini and Qdrant all need your own keys, so the parts that depend on them are marked untested below. The [setup guide](SETUP.md) and the [backend README](../backend/README.md#run) say how to connect each one.

## Results

| Area | Result | How it was checked |
|---|---|---|
| Backend | Pass | `dotnet build -warnaserror`, and 154 tests on SQL Server: 79 domain, 10 database, 65 API. They include the review states, OTP limits, Paymob's HMAC, access rules, and many patients taking the same time (`Only_one_of_many_patients_gets_the_same_time`) |
| Frontend | Pass | Lint, type check, 156 tests including an accessibility check of every page, production build, `npm audit` with no vulnerabilities. Browser pass in Arabic and English, light and dark, desktop and phone width |
| RAG isolation | Pass, with stand-ins | The 12 workflow tests in [rag/README.md](../rag/README.md#test-results) ran the real workflow in n8n with marker texts in each specialty: no leaks. Gemini and Qdrant were local stand-ins, and n8n Cloud was not used |
| Escalation | Pass | In the browser, an Arabic chest-pain message got the "call 123" advice, stopped the chat, and alerted the doctor live, without calling n8n. Tests cover English, n8n switched off, and the second alert after 5 minutes |
| Review gate | Pass | In the browser, the AI's assessment never appeared on the patient's page before or after the doctor's edit. API tests check the same in the responses (`Ai_assessment_is_stored_but_hidden_from_the_patient`) |
| Payment | Free visits pass. **Paid checkout untested** | A free visit was booked and confirmed in the browser. Tests send forged, badly signed, late and repeated Paymob callbacks: none confirms a booking wrongly or is lost. A real Paymob test card needs your Paymob account and a public callback address |
| Secrets | Pass | Staged files are scanned before every commit. CI makes a new database password on each run. Nothing secret is in the repo |
| End to end | Pass, except real email and payment | See the journey below |

## The journey

This was run on a fresh database with the demo data, the API, and the frontend in the browser. n8n was a small local stand-in that answers exactly as the [RAG contract](contracts/rag.md) says.

1. **Sign-up.** A new patient registered with an email code. Without Gmail, the code was printed in the API's window.
2. **AI chat.** The patient chose internal medicine and wrote two messages. The first got an intake question. The answer to the second was an assessment, which stayed hidden.
3. **End and summary.** The patient ended the chat and saw "waiting for doctor review". The API fetched the summary from n8n.
4. **Doctor review.** In a second tab, Dr. Sara saw the case as urgent, with the transcript, summary, warning signs and source. She edited the response and sent it.
5. **Live result.** Without a reload, the patient's page showed "edited by doctor" with only her text, and a new notification.
6. **Emergency.** A new chat about chest pain was stopped at once with the "call 123" advice. The doctor's screen showed the alert live, and she took the case.
7. **Booking and queue.** The admin added late hours for Dr. Sara. The patient booked a free visit tonight and checked in. The doctor's queue showed her live, called her in and finished the visit.
8. **Admin.** The appointments list showed the visit as attended, next to the upcoming demo visits.

## Found and fixed

- **Admin appointments hid upcoming visits.** The list shared the reports' date range, which ends today. It now has its own range, from 29 days ago to 30 days ahead.
- **Booking buried the times.** All bookable days, about 60, came before the times. The picker now shows two weeks, with a **More days** button.
- **Prescriptions carried a fixed name.** The header said "NABD Medical Center" whatever the clinic was called. It now uses the clinic's name, so white-label clinics print their own.

## Known limits

- **Untested without your accounts:** real Gmail delivery, a Paymob test payment and its callback, n8n Cloud, and Gemini and Qdrant answer quality with approved PDFs.
- **One sign-in per browser.** Tabs share the sign-in cookie, so a reloaded tab becomes whoever signed in last. Use a private window for a second person.
- **Contrast.** Some of the original colours are below the WCAG contrast ratio, as reported in phase 7.1. They were kept to match the original design.
- **Camera tracking** for physical therapy is not built. Sessions are logged by hand.
- **.NET 8 is out of support** since 10 November 2026. Upgrade before real use.
- **Before real patients:** a clinician must approve the emergency rules and wording, and the invented figures and reviews on the home page must be replaced.
