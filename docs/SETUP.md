# Setup guide

This guide goes from a Windows machine with nothing installed to a working NABD demo: the API on SQL Server, the React app, and demo patients, doctors and visits. It takes about 30 minutes, most of it installing.

You need about 10 GB of free disk space and an internet connection. Run every command in PowerShell.

Email, payments and the AI chat are optional. The demo works without them: see [Optional services](#8-optional-services).

## 1. Install the tools

Install these four. Accept any Windows prompts, then **close and reopen PowerShell** so it can find the new commands.

```powershell
winget install --id Microsoft.DotNet.SDK.8 --exact
winget install --id OpenJS.NodeJS.LTS --exact
winget install --id Git.Git --exact
winget install --id Microsoft.SQLServer.2022.Express --exact
```

- .NET 8 SDK runs the API.
- Node.js 24 or newer runs the frontend.
- SQL Server 2022 Express holds the data. It installs as a Windows service named `SQL Server (SQLEXPRESS)` and starts with Windows.

Check them:

```powershell
dotnet --version
node --version
git --version
Get-Service 'MSSQL$SQLEXPRESS'
```

`dotnet` should print a version starting with `8.`, `node` should print `v24` or higher, and the service should be `Running`.

On macOS or Linux, install the same tools from their websites and run SQL Server in Docker. Only the connection string in step 3 changes.

## 2. Get the code

```powershell
git clone https://github.com/Mohamed13905/NABD-Graduation-Project-.git NABD
cd NABD
```

## 3. Save the backend settings

Settings with secrets go in .NET user-secrets. They are stored in your Windows profile, outside the repo, so they are never committed.

```powershell
cd backend
```

**Database.** This connects to SQL Server Express with your Windows account and uses a database named `Nabd`. The database is created in step 4:

```powershell
dotnet user-secrets set "ConnectionStrings:Nabd" "Server=.\SQLEXPRESS;Database=Nabd;Trusted_Connection=True;TrustServerCertificate=True" --project src/Nabd.WebApi
```

**Sign-in key.** This makes a random key and saves it without printing it:

```powershell
$bytes = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
dotnet user-secrets set "Jwt:SigningKey" (-join ($bytes | ForEach-Object { $_.ToString('x2') })) --project src/Nabd.WebApi
```

**Demo password.** Every demo account uses this password. Choose your own, with at least 8 characters, a letter and a number:

```powershell
dotnet user-secrets set "Demo:Password" "<your demo password>" --project src/Nabd.WebApi
```

Check that all three are saved:

```powershell
dotnet user-secrets list --project src/Nabd.WebApi
```

## 4. Create the database and the demo data

Still in `backend/`. The first command takes a minute, because it restores packages and builds.

**The clinic.** This creates the database, the clinic with its specialties, two branches and the physical therapy exercises, and invites a platform admin. Use your own email address:

```powershell
dotnet run --project src/Nabd.WebApi --launch-profile http -- seed you@example.com
```

**The demo data.** This adds the demo people and their activity:

```powershell
dotnet run --project src/Nabd.WebApi --launch-profile http -- demo
```

It prints `Added the demo data.` Running the demo command again changes nothing. Running `seed` again only adds specialties and exercises that are new since the clinic was created. New specialties have no doctors until an admin adds one.

The demo data contains:

- Five doctors, one for each AI specialty, working Saturday to Thursday, 9:00 to 21:00. Dr. Sara Nabil's visits are free, so you can book without Paymob.
- Two patients, with a profile, allergies and chronic conditions. Sara Atef also has insurance.
- Four confirmed visits at the earliest free times: today while the clinic is open, otherwise the next working day. Patients can check in from one hour before a visit.
- A prescription with two medicines and two lab tests, a short conversation between Sara Atef and Dr. Sara Nabil, two health articles, and two prescribed exercises with one logged session.

## 5. Start the API

Keep this PowerShell window open while you use the app:

```powershell
dotnet run --project src/Nabd.WebApi --launch-profile http
```

Wait for `Now listening on: http://localhost:5251`. In a second PowerShell window, check it:

```powershell
Invoke-RestMethod http://localhost:5251/health
```

It prints `Healthy`. The API's reference is at http://localhost:5251/swagger.

## 6. Start the frontend

In the second PowerShell window, from the `NABD` folder:

```powershell
cd frontend
Set-Content .env.local "VITE_API_BASE_URL=/api`nVITE_API_PROXY_TARGET=http://localhost:5251"
npm install
npm run dev
```

`.env.local` is ignored by Git. Without it, the frontend runs on its own demo data in the browser and does not use the API.

Open http://localhost:5173.

## 7. Sign in and try it

Use **Sign in** with one of these accounts and your demo password:

| Account | Role | Try this |
|---|---|---|
| `patient@nabd.test` | Patient, Sara Atef | Your visits, prescription and insurance. Messages with Dr. Sara Nabil. Book a free visit with her. Smart Physical Therapy: log a session |
| `sara@nabd.test` | Doctor, internal medicine | Today's queue, patients and their records, messages, writing an article, the AI Review |
| `mariam@nabd.test` | Physical therapist | Prescribe an exercise, review the logged session |
| `admin@nabd.test` | Clinic admin | Clinic colours and name, specialties, branches, doctors and their hours, reports |

The other demo doctors are `hala@nabd.test`, `youssef@nabd.test` and `ahmed@nabd.test`. The second patient is `mona@nabd.test`.

- The `@nabd.test` addresses receive no email. You never need a code for them.
- Tabs of one browser share one sign-in. To see a patient and a doctor side by side, use a private window for the second account.
- To create a new patient, use **Create account**. The email code appears in the API's window, because email is not set up.
- To sign in as the platform admin from step 4, use **Forgot password** with that address, and take the code from the API's window.

## 8. Optional services

Each one is off until its settings are saved. The [backend README](../backend/README.md#run) lists the exact keys.

| Service | Without it | To turn it on |
|---|---|---|
| Gmail | Email codes are printed in the API's window | A Gmail app password, in [backend/README.md](../backend/README.md#run) |
| Paymob | Only free visits can be booked | Paymob test keys and a public callback address, in [backend/README.md](../backend/README.md#run) |
| n8n with Gemini and Qdrant | The AI chat saves messages and detects emergencies, but does not answer | Import and activate the workflow from [rag/README.md](../rag/README.md), then save `N8n:BaseUrl` and `N8n:WebhookSecret` |

## Start over

To remove everything and begin again from step 4, stop the API with Ctrl+C and drop the database. This needs `sqlcmd`, which you can install with `winget install --id Microsoft.Sqlcmd --exact`:

```powershell
sqlcmd -S .\SQLEXPRESS -E -Q "ALTER DATABASE [Nabd] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [Nabd];"
```

Uploaded files are in `backend/src/Nabd.WebApi/uploads`. Delete that folder too.

## Troubleshooting

| Problem | Fix |
|---|---|
| `dotnet`, `node` or `git` is not recognised | Close and reopen PowerShell after installing |
| `A network-related or instance-specific error` | SQL Server is not running. Start it with `Start-Service 'MSSQL$SQLEXPRESS'` in an administrator PowerShell. If you installed a named instance other than `SQLEXPRESS`, change `.\SQLEXPRESS` in the connection string |
| `Cannot open database "Nabd"` | Run the `seed` command from step 4 first |
| `Run seed first.` | The `demo` command needs the clinic from `seed` |
| `Set Demo:Password first.` | Save a demo password with a letter and a number, as in step 3 |
| `Jwt:SigningKey` error at start | Save the key from step 3 again |
| `address already in use` on port 5251 or 5173 | Another copy is running. Close its window, or stop it with Ctrl+C |
| The app shows demo data you did not create, and the role bar at the top | `.env.local` is missing or has a typo. Create it as in step 6 and restart `npm run dev` |
| Sign-in fails with the right password | Check that the API window is still running, and that `.env.local` points at `http://localhost:5251` |
| Visits are in the past | The demo visits are booked when you run `demo`. Start over to get new ones |
| `npm install` reports an engine warning | Install Node.js 24 or newer |
