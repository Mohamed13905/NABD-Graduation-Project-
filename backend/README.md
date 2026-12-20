# Backend

ASP.NET Core 8 Web API. Clean Architecture, CQRS, EF Core and SQL Server.

**Status:** Phases 1 to 3 of 4 are done: the domain, database, sign-in, clinic management, access rules, booking, payment, the live queue and notifications. AI chat and doctor review come next, in phases 5.1 and 5.2 of the [plan](../docs/PLAN.md).

| Project | Contents |
|---|---|
| `Nabd.Domain` | Entities, value objects, state rules, `Result`, sequential ids. No dependencies |
| `Nabd.Application` | Commands, queries, the current clinic, domain event delivery |
| `Nabd.Infrastructure` | EF Core mappings, migrations, outside services |
| `Nabd.WebApi` | HTTP endpoints and start-up |

## Run

You need the .NET 8 SDK and SQL Server. Run these in `backend/`.

1. Save your settings outside the repo. The database name can be `Nabd`:

   ```
   dotnet user-secrets set "ConnectionStrings:Nabd" "<your connection string>" --project src/Nabd.WebApi
   dotnet user-secrets set "Jwt:SigningKey" "<at least 32 random characters>" --project src/Nabd.WebApi
   ```

2. Create the database, the first clinic with its specialties and branches, and a platform admin. Running it again changes nothing:

   ```
   dotnet run --project src/Nabd.WebApi --launch-profile http -- seed you@example.com
   ```

3. Start the API and open `http://localhost:5251/swagger`:

   ```
   dotnet run --project src/Nabd.WebApi --launch-profile http
   ```

4. Set the admin's password: call `POST /api/auth/forgot-password` with that email, then `POST /api/auth/reset-password` with the `challengeId` and the code.

**Email codes.** Until Gmail is set up, Development prints each email with its code in the console. To send real email, turn on 2-Step Verification for the Gmail account, create an app password, and save `GmailOtp:Username` and `GmailOtp:AppPassword` in user-secrets. Outside Development the API refuses to start without them.

**Payments.** Without Paymob, patients can only book free visits. To take test payments, save all of these in user-secrets. The API refuses to start with only some of them:

| Key | Where to find it |
|---|---|
| `Paymob:SecretKey`, `Paymob:PublicKey`, `Paymob:HmacSecret` | Paymob dashboard, with test mode on |
| `Paymob:IntegrationIds:Card`, `Paymob:IntegrationIds:Wallet` | Paymob dashboard, payment integrations. One is enough |
| `Paymob:CallbackUrl` | Public https address that ends in `/api/payments/paymob/webhook`. On your own machine this needs a tunnel |
| `Paymob:RedirectUrl` | Frontend page that patients return to |

**After pulling a new version,** update the database:

```
dotnet tool restore
dotnet ef database update --project src/Nabd.Infrastructure --startup-project src/Nabd.Infrastructure --connection "<your connection string>"
```

## Test

```
dotnet test
```

The database and API tests create temporary `NabdTest_…` databases on `.\SQLEXPRESS` and drop them afterwards. Set `NABD_TEST_SQL_SERVER` to use another server.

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
- **Live updates carry ids only.** The server works out who may receive each one, and browsers then read the data through the API.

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
| `Paymob:SecretKey`, `Paymob:HmacSecret` | Yes | 3 | API calls and HMAC-SHA512 callback checks |
| `Paymob:PublicKey`, `Paymob:IntegrationIds:Card`, `Paymob:IntegrationIds:Wallet`, `Paymob:CallbackUrl`, `Paymob:RedirectUrl` | No | 3 | Checkout |
| `Paymob:BaseUrl`, `Paymob:CheckoutUrl` | No | 3 | Paymob's addresses. The defaults are for Egypt |
| `N8n:WebhookSecret` | Yes | 4 | `X-NABD-Webhook-Secret`, in both directions |
| `N8n:BaseUrl`, `N8n:TimeoutSeconds` | No | 4 | Where the four n8n webhooks are |
| `Emergency:EscalateAfterMinutes` | No | 4 | Second alert, 5 by default |
| `Storage:RootPath` | No | 4 | Uploaded files |

**Specialty collections are not configuration.** Each specialty's `QdrantCollectionName` and `RagConfigurationKey` are columns in the database, so an admin can add a specialty without a code change.
