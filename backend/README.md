# Backend

ASP.NET Core 8 Web API. Clean Architecture, CQRS, EF Core and SQL Server.

**Status:** every part of the [plan](../docs/PLAN.md) is built, up to hardening and demo data: sign-in, clinic management, booking and payment, the live queue, AI chat with emergency alerts and the doctor's AI Review, records, messages, articles, physical therapy and the admin area. The [final check](../docs/FINAL-CHECK.md) is done.

| Project | Contents |
|---|---|
| `Nabd.Domain` | Entities, value objects, state rules, `Result`, sequential ids. No dependencies |
| `Nabd.Application` | Commands, queries, the current clinic, domain event delivery |
| `Nabd.Infrastructure` | EF Core mappings, migrations, outside services |
| `Nabd.WebApi` | HTTP endpoints and start-up |

## Run

The [setup guide](../docs/SETUP.md) goes from an empty machine to a working demo, frontend included. In short: you need the .NET 8 SDK and SQL Server. Run these in `backend/`.

1. Save your settings outside the repo. The database name can be `Nabd`:

   ```
   dotnet user-secrets set "ConnectionStrings:Nabd" "<your connection string>" --project src/Nabd.WebApi
   dotnet user-secrets set "Jwt:SigningKey" "<at least 32 random characters>" --project src/Nabd.WebApi
   ```

2. Create the database, the first clinic with its specialties, branches and exercises, and a platform admin. Running it again only adds missing default exercises:

   ```
   dotnet run --project src/Nabd.WebApi --launch-profile http -- seed you@example.com
   ```

3. Optional: add demo doctors with working hours, patients, visits, a prescription, messages, articles and exercises. Their accounts end in `@nabd.test` and share the password you save as `Demo:Password`, with at least 8 characters, a letter and a number. Running it again changes nothing:

   ```
   dotnet user-secrets set "Demo:Password" "<a password for the demo accounts>" --project src/Nabd.WebApi
   dotnet run --project src/Nabd.WebApi --launch-profile http -- demo
   ```

4. Start the API and open `http://localhost:5251/swagger`:

   ```
   dotnet run --project src/Nabd.WebApi --launch-profile http
   ```

5. Set the admin's password: call `POST /api/auth/forgot-password` with that email, then `POST /api/auth/reset-password` with the `challengeId` and the code.

**Email codes.** Until Gmail is set up, Development prints each email with its code in the console. To send real email, turn on 2-Step Verification for the Gmail account, create an app password, and save `GmailOtp:Username` and `GmailOtp:AppPassword` in user-secrets. Outside Development the API refuses to start without them.

**Payments.** Without Paymob, patients can only book free visits. To take test payments, save all of these in user-secrets. The API refuses to start with only some of them:

| Key | Where to find it |
|---|---|
| `Paymob:SecretKey`, `Paymob:PublicKey`, `Paymob:HmacSecret` | Paymob dashboard, with test mode on |
| `Paymob:IntegrationIds:Card`, `Paymob:IntegrationIds:Wallet` | Paymob dashboard, payment integrations. One is enough |
| `Paymob:CallbackUrl` | Public https address that ends in `/api/payments/paymob/webhook`. On your own machine this needs a tunnel |
| `Paymob:RedirectUrl` | The frontend's `/payment-return` page, such as `http://localhost:5173/payment-return` |

**AI chat.** Without n8n, the chat stores messages and finds emergencies but does not answer. To connect it, activate the workflow from [rag/README.md](../rag/README.md), then save both of these:

```
dotnet user-secrets set "N8n:BaseUrl" "https://<your name>.app.n8n.cloud" --project src/Nabd.WebApi
dotnet user-secrets set "N8n:WebhookSecret" "<the same secret as in n8n>" --project src/Nabd.WebApi
```

**AI Review summaries.** When a conversation ends, a background job asks n8n's `end-conversation` webhook for the summary, up to three times, two minutes apart. Doctors can decide without it. n8n may also post the summary to `/api/webhooks/n8n/case-summary` with the same secret and an `Idempotency-Key` header.

**After pulling a new version,** update the database:

```
dotnet tool restore
dotnet ef database update --project src/Nabd.Infrastructure --startup-project src/Nabd.Infrastructure --connection "<your connection string>"
```

## Test

```
dotnet test
```

The database and API tests create temporary `NabdTest_…` databases on `.\SQLEXPRESS` and drop them afterwards. Set `NABD_TEST_SQL_SERVER` to use another server, and `NABD_TEST_SQL_USER` and `NABD_TEST_SQL_PASSWORD` to sign in with a SQL login instead of Windows. GitHub Actions runs them this way on every push to `main` and every pull request, with a throwaway SQL Server (`.github/workflows/ci.yml`).

## Health

- `GET /health/live` answers while the process runs.
- `GET /health` also checks the database. Use it before sending traffic.

Both answer `Healthy` and are never rate limited.

## Rules the code enforces

- **Clinics are separated three times.** Queries are filtered by `TenantId`, saves check it, and foreign keys include it, so SQL Server refuses a link to another clinic's row. With no clinic set, queries return nothing.
- **A conversation's specialty cannot change.** Its Qdrant collection is copied at the start, and no two specialties can share a collection.
- **AI text waits for a doctor.** `ConversationReview.ResponseForPatient` is empty until a decision. After an edit it contains only the doctor's text.
- **No double booking.** A filtered unique index refuses a second live booking for the same doctor and start time.
- **Two doctors cannot decide the same case.** The second save fails on `RowVersion`.
- **Email codes are hard to abuse.** A code works only with the `challengeId` given to the person who asked, allows five guesses, lasts 10 minutes, and is limited to five emails an hour.
- **Sign-in does not reveal who has an account.** Unknown address, wrong password and locked account all get the same answer.
- **Access ends at once.** Every request checks that the user and clinic are active and the password has not changed.
- **A stolen refresh token is noticed.** Using an old one again ends the session for both sides.
- **Handlers read through `AccessRules`.** A record the user may not see looks the same as one that does not exist.

- **Only Paymob's signed callback confirms a paid booking.** The signature is HMAC-SHA512, the payment is found by a signed field, and repeated callbacks change nothing.
- **No payment is lost.** A payment that arrives after the time was given up, or a second payment for one booking, goes on the admins' refund list.
- **Emergencies do not depend on the AI.** Fixed Arabic and English rules check each message before n8n is called. The emergency and its staff alerts are saved together. The list needs a clinician's approval.
- **A patient message is never lost.** It is saved before the AI is asked. Each message gets at most one answer, also when it is sent twice.
- **An AI answer is checked again here.** An answer that uses another specialty's documents, or an assessment without a source, is discarded.
- **Uploads are checked by content.** The first bytes must match the file type. Files are only sent as downloads, after an access check.
- **Doctors decide once.** Each action sends the `rowVersion` the doctor read, so a second doctor acting on old data is refused. An edit must change the AI response, and the AI's original text is kept apart from the doctor's.
- **The patient hears about every decision.** The decision and the patient's notification are saved together, and only the doctor's text is released after an edit.
- **Live updates carry ids only.** The server works out who may receive each one, and browsers then read the data through the API.
- **Every response is data, never a page.** Responses say `nosniff`, may not be framed, send no referrer, and carry a Content Security Policy that allows nothing to run.
- **No one can flood the API.** Each person, or each address when signed out, has a ceiling of requests a minute, on top of the tighter limits for sign-in and chat. Request bodies are limited to 2 MB, except uploads.
- **Logs hold no medical text.** They name ids, codes and statuses only. A test fails if anything a patient or doctor writes reaches a log line.

Save related changes in one `SaveChangesAsync`. Domain events are sent after the save and are only for live updates and alerts.

## Configuration

Secrets go in user-secrets or environment variables, never in `appsettings.json`. In environment variables, replace `:` with `__`.

| Key | Secret | Phase | Purpose |
|---|---|---|---|
| `ConnectionStrings:Nabd` | Yes | 1 | SQL Server |
| `Jwt:SigningKey` | Yes | 2 | At least 32 random bytes |
| `Jwt:Issuer`, `Jwt:Audience`, `Jwt:AccessTokenMinutes`, `Jwt:RefreshTokenDays` | No | 2 | Access tokens |
| `GmailOtp:Username`, `GmailOtp:AppPassword` | Yes | 2 | Gmail account and its app password |
| `GmailOtp:Host`, `GmailOtp:Port`, `GmailOtp:SenderName` | No | 2 | SMTP |
| `Cors:AllowedOrigins` | No | 2 | Frontend addresses. The refresh cookie needs the frontend and API on the same site, such as `app.example.com` and `api.example.com` |
| `Clinic:DefaultSlug` | No | 2 | Clinic used when a visitor sends no `X-NABD-Clinic` header |
| `RateLimit:AuthPerMinute` | No | 2 | Sign-in requests per IP address, 30 by default |
| `RateLimit:ChatPerMinute` | No | 5.1 | Chat requests per person, 30 by default |
| `RateLimit:PerMinute` | No | 7.1 | Every request, per person or per address when signed out, 300 by default |
| `Limits:MaxRequestBodyBytes` | No | 7.1 | Largest request body outside uploads, 2 MB by default |
| `ForwardedHeaders:KnownProxies` | No | 7.1 | IP addresses of your reverse proxies. Only they may set `X-Forwarded-For`, so rate limits see the visitor's real address |
| `Paymob:SecretKey`, `Paymob:HmacSecret` | Yes | 3 | API calls and HMAC-SHA512 callback checks |
| `Paymob:PublicKey`, `Paymob:IntegrationIds:Card`, `Paymob:IntegrationIds:Wallet`, `Paymob:CallbackUrl`, `Paymob:RedirectUrl` | No | 3 | Checkout |
| `Paymob:BaseUrl`, `Paymob:CheckoutUrl` | No | 3 | Paymob's addresses. The defaults are for Egypt |
| `N8n:WebhookSecret` | Yes | 5.1 | `X-NABD-Webhook-Secret`, in both directions |
| `N8n:BaseUrl`, `N8n:TimeoutSeconds` | No | 5.1 | Your n8n address without `/webhook`, and how long to wait for an answer, 60 by default |
| `Emergency:EscalateAfterMinutes` | No | 5.1 | Second alert, 5 by default |
| `Demo:Password` | Yes | 7.2 | Password of the `@nabd.test` demo accounts. Only the `demo` command reads it |
| `Storage:RootPath` | No | 5.1 | Folder for uploaded files, `uploads` by default. They are medical data: limit who can open it and back it up |

**Specialty collections are not configuration.** Each specialty's `QdrantCollectionName` and `RagConfigurationKey` are columns in the database, so an admin can add a specialty without a code change.
