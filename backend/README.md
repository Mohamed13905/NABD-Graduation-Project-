# Backend

ASP.NET Core 8 Web API. Clean Architecture, CQRS, EF Core and SQL Server.

**Status:** Phase 1 of 4 is done: domain rules, database and tests. The only endpoint so far is `/health`. Sign-in and the other endpoints start in Phase 2.

| Project | Contents |
|---|---|
| `Nabd.Domain` | Entities, value objects, state rules, `Result`, sequential ids. No dependencies |
| `Nabd.Application` | Commands, queries, the current clinic, domain event delivery |
| `Nabd.Infrastructure` | EF Core mappings, migrations, outside services |
| `Nabd.WebApi` | HTTP endpoints and start-up |

## Run

You need the .NET 8 SDK and SQL Server. Run these in `backend/`.

1. Save your connection string outside the repo, for example with database name `Nabd` on your local server:

   ```
   dotnet user-secrets set "ConnectionStrings:Nabd" "<your connection string>" --project src/Nabd.WebApi
   ```

2. Create the database. `dotnet ef` reads the connection from the environment, or from `--connection`:

   ```
   dotnet tool restore
   dotnet ef database update --project src/Nabd.Infrastructure --startup-project src/Nabd.Infrastructure --connection "<your connection string>"
   ```

3. Start the API and open `http://localhost:5251/health`:

   ```
   dotnet run --project src/Nabd.WebApi --launch-profile http
   ```

## Test

```
dotnet test
```

The database tests create a temporary `NabdTest_…` database on `.\SQLEXPRESS` and drop it afterwards. Set `NABD_TEST_SQL_SERVER` to use another server.

## Rules the code enforces

- **Clinics are separated three times.** Queries are filtered by `TenantId`, saves check it, and foreign keys include it, so SQL Server refuses a link to another clinic's row. With no clinic set, queries return nothing.
- **A conversation's specialty cannot change.** Its Qdrant collection is copied at the start, and no two specialties can share a collection.
- **AI text waits for a doctor.** `ConversationReview.ResponseForPatient` is empty until a decision. After an edit it contains only the doctor's text.
- **No double booking.** A filtered unique index refuses a second live booking for the same doctor and start time.
- **Two doctors cannot decide the same case.** The second save fails on `RowVersion`.

Save related changes in one `SaveChangesAsync`. Domain events are sent after the save and are only for live updates and alerts.

## Configuration

Secrets go in user-secrets or environment variables, never in `appsettings.json`. In environment variables, replace `:` with `__`. Only the first key is used in Phase 1.

| Key | Secret | Phase | Purpose |
|---|---|---|---|
| `ConnectionStrings:Nabd` | Yes | 1 | SQL Server |
| `Jwt:SigningKey` | Yes | 2 | At least 32 random bytes |
| `Jwt:Issuer`, `Jwt:Audience`, `Jwt:AccessTokenMinutes`, `Jwt:RefreshTokenDays` | No | 2 | Access tokens |
| `GmailOtp:Username`, `GmailOtp:AppPassword` | Yes | 2 | Gmail account and its app password |
| `GmailOtp:Host`, `GmailOtp:Port`, `GmailOtp:SenderName` | No | 2 | SMTP |
| `Cors:AllowedOrigins` | No | 2 | Frontend addresses |
| `Paymob:SecretKey`, `Paymob:HmacSecret` | Yes | 3 | API calls and HMAC-SHA512 callback checks |
| `Paymob:PublicKey`, `Paymob:BaseUrl`, `Paymob:IntegrationIds`, `Paymob:CallbackUrl` | No | 3 | Checkout |
| `N8n:WebhookSecret` | Yes | 4 | `X-NABD-Webhook-Secret`, in both directions |
| `N8n:ChatUrl`, `N8n:SummaryUrl`, `N8n:TimeoutSeconds` | No | 4 | Workflow addresses |
| `Emergency:EscalateAfterMinutes` | No | 4 | Second alert, 5 by default |
| `Storage:RootPath` | No | 4 | Uploaded files |

**Specialty collections are not configuration.** Each specialty's `QdrantCollectionName` and `RagConfigurationKey` are columns in the database, so an admin can add a specialty without a code change.
