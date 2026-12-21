# NABD (نبض)

A clinic platform with appointment booking, patient records, AI-assisted triage and doctor review. Graduation project.

| Folder | Contents |
|---|---|
| `backend/` | ASP.NET Core 8 Web API: Clean Architecture, CQRS, EF Core, SQL Server, SignalR |
| `frontend/` | React with Bootstrap 5, Arabic-first RTL, styled as the original NABD page |
| `rag/` | The n8n workflow, using Google Gemini and Qdrant, isolated per specialty |
| `docs/` | [Setup guide](docs/SETUP.md), [final check](docs/FINAL-CHECK.md), [plan](docs/PLAN.md) and [contracts](docs/contracts) between the parts |

**Try it:** follow the [setup guide](docs/SETUP.md), from an empty Windows machine to a working demo with demo patients, doctors and visits.

**Status:** every screen works against the backend ([backend](backend/README.md), [frontend](frontend/README.md)). Without a backend, the frontend runs on demo data. The n8n workflow is ready and tested locally ([how to set it up](rag/README.md)). Every push to `main` runs the backend and frontend checks on GitHub Actions. Every phase of the [plan](docs/PLAN.md) is done. The [final check](docs/FINAL-CHECK.md) ran the whole journey end to end; real Gmail, Paymob and n8n Cloud are untested until their accounts are connected.

## Safety

- NABD does not diagnose. AI assessments are drafts, hidden from patients until a doctor releases them.
- In an emergency in Egypt, call 123.
- Demo software. Do not enter real patient data.

## Secrets

Never commit API keys, connection strings or `.env` files. Backend secrets go in .NET user-secrets. Gemini, Qdrant and Google credentials stay in n8n's credential store.

## License

[MIT](LICENSE)
