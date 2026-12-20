# NABD (نبض)

A clinic platform with appointment booking, patient records, AI-assisted triage and doctor review. Graduation project.

| Folder | Contents |
|---|---|
| `backend/` | ASP.NET Core 8 Web API: Clean Architecture, CQRS, EF Core, SQL Server, SignalR |
| `frontend/` | React with Bootstrap 5, Arabic-first RTL, styled as the original NABD page |
| `rag/` | The n8n workflow, using Google Gemini and Qdrant, isolated per specialty |
| `docs/` | [Plan](docs/PLAN.md) and [contracts](docs/contracts) between the parts |

**Status:** the frontend runs on a mock API with demo data ([how to run it](frontend/README.md)). The backend has sign-in, clinic management, booking, Paymob payment, a live queue, AI chat and emergency alerts ([how to run it](backend/README.md)). Doctor review is next, and the frontend is not connected to it yet. The n8n workflow is ready and tested locally ([how to set it up](rag/README.md)); see the milestones in the plan.

## Safety

- NABD does not diagnose. AI assessments are drafts, hidden from patients until a doctor releases them.
- In an emergency in Egypt, call 123.
- Demo software. Do not enter real patient data.

## Secrets

Never commit API keys, connection strings or `.env` files. Backend secrets go in .NET user-secrets. Gemini, Qdrant and Google credentials stay in n8n's credential store.

## License

[MIT](LICENSE)
