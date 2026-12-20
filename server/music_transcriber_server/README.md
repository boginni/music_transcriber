# Music Transcriber server

The server the app talks to. The app never calls the GPU server or an LLM directly.
- **Relay:** everything under `/gpu/...` is forwarded, as is, to the local GPU server
  (`../transcriber`): method, query, headers, body and status. Uploads and files stream
  through. `/gpu/projects` reaches the GPU server's `/projects`.
- **Notifications:** Firebase Cloud Messaging through a service account. Devices register
  their FCM token with `POST /devices`. `POST /notifications/test` sends a test push to all
  of them.
- **Next:** the LLM review of a transcription, then a push when a job is done.

```bash
cd server/music_transcriber_server
cp .env.example .env          # set GPU_SERVER_URL and FIREBASE_CREDENTIALS
set -a; . ./.env; set +a
uv run uvicorn music_transcriber_server.api:production_app --factory --port 8780
uv run pytest -q -p no:warnings
uvx ruff check .
```

| Endpoint | What it does |
| --- | --- |
| `GET /health` | Whether the GPU server answers and notifications are set up |
| `POST /devices` `{"token"}` | Registers a device's FCM token (kept in memory for now) |
| `DELETE /devices/{token}` | Unregisters it |
| `POST /notifications/test` | Sends a test push to every registered device |
| `/gpu/{path}` (any method) | Relays to the GPU server; 502 when it's unreachable |

The service-account JSON and `.env` stay out of git (`.gitignore`).
