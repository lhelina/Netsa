# Netsa backend

A FastAPI backend for the Netsa prototype. The workspace initially contained only the HTML prototype, so this backend uses SQLAlchemy, Alembic, SQLite for local development, and PostgreSQL for deployment. No real Ethiopian provider listings are preloaded.

## Run locally

Use Python 3.11 or later.

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
```

Set a unique `SECRET_KEY` in `.env` before deployment. `ADDIS_API_KEY` is optional for local startup; AI and voice routes return `503` until it is configured. Never put this key in Flutter or commit `.env`.

Apply migrations and start the API:

```powershell
python -m alembic upgrade head
python -m uvicorn app.main:app --reload
```

Interactive API reference is available at `http://127.0.0.1:8000/docs`.

## Initial administrator

Set credentials in the process environment and create the first administrator:

```powershell
$env:NETSA_ADMIN_EMAIL = "admin@example.com"
$env:NETSA_ADMIN_PASSWORD = "use-a-unique-password-of-at-least-12-characters"
python -m scripts.create_admin
```

An administrator creates provider records as `PENDING`, independently checks each listing, and changes its verification status before it appears in the public directory. Add each organization's services to its one provider record rather than creating one record per category. Organization accounts can only be created for verified providers.

## Tests

```powershell
python -m pytest -q
```

Tests use fictional providers and an in-memory SQLite database. Addis AI requests are mocked; a live API key is not needed to run tests.

## Privacy and integration boundaries

- AI conversations and submitted threat-message text are not persisted by this backend. Text and audio sent to AI routes are processed by Addis AI; configure and disclose that third-party processing in the client.
- Referrals are created only after explicit consent, and personal contact details are shared with an organization only when the user explicitly opts in.
- Only verified provider records are returned publicly. The project includes no fabricated support organization data.
- Contact verification is an administrator-recorded/manual process; no SMS verification provider is configured.
- Emergency-alert records and short-lived acknowledgement tokens can be created, but this backend does **not** dispatch SMS, push notifications, calls, GPS, or emergency messages. `delivery_status` remains `NOT_SENT`; Flutter/device activation and out-of-band delivery are not implemented here.
- Rate limiting is in-process and intended as a baseline for a single instance. Production deployments should apply shared rate limits at the gateway or with shared storage.
- Do not describe the service as anonymous or absolutely confidential. Use HTTPS, managed secrets, database encryption/backups, access monitoring, and an incident-response plan in production.

## Addis AI voice feasibility

The backend uses the documented Addis AI REST endpoints for chat, Scribe transcription, and Voices 2 synthesis. Transcription accepts uploaded audio only (20 MiB application cap); it does not open a live microphone stream. Synthesis returns Addis AI's signed audio URL for Flutter to play, for Amharic, Afaan Oromoo, and Tigrinya. No realtime voice socket or SMS integration is implemented.

Official references:

- [Quick start](https://docs.addisassistant.com/docs/get-started/quickstart)
- [API overview](https://docs.addisassistant.com/docs/get-started/api-overview)
- [Speech-to-text](https://docs.addisassistant.com/docs/capabilities/speech-to-text)
- [Text-to-speech](https://docs.addisassistant.com/docs/capabilities/text-to-speech)

Flutter request and response examples are in [docs/API.md](docs/API.md).
