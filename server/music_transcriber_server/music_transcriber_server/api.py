from contextlib import asynccontextmanager
from dataclasses import asdict

import httpx
from fastapi import Body, FastAPI, Request
from fastapi.responses import JSONResponse, StreamingResponse
from starlette.background import BackgroundTask

from .config import Settings
from .devices import Devices
from .gpu_relay import GpuRelay
from .notifier import DisabledNotifier, FirebaseNotifier, Notification
from .service import Service

RELAYED_METHODS = ["GET", "POST", "PUT", "PATCH", "DELETE"]


def create_app(service: Service) -> FastAPI:
    app = FastAPI(title="Music Transcriber server")

    @app.get("/health")
    async def health():
        return asdict(await service.health())

    @app.post("/devices")
    def register_device(token: str = Body(embed=True)):
        service.register_device(token)
        return {"registered": True}

    @app.delete("/devices/{token}")
    def unregister_device(token: str):
        service.unregister_device(token)
        return {"registered": False}

    @app.post("/notifications/test")
    def test_notification():
        sent = service.notify(
            Notification(title="Music Transcriber", body="Notifications work", data={})
        )
        return {"sent": sent}

    @app.api_route("/gpu/{path:path}", methods=RELAYED_METHODS)
    async def relay(path: str, request: Request):
        try:
            relayed = await service.relay.forward(
                request.method,
                path,
                request.url.query,
                dict(request.headers),
                request.stream(),
            )
        except httpx.HTTPError:
            return JSONResponse({"detail": "The GPU server is unreachable"}, status_code=502)
        return StreamingResponse(
            relayed.body,
            status_code=relayed.status,
            headers=relayed.headers,
            background=BackgroundTask(relayed.close),
        )

    return app


def production_app() -> FastAPI:
    settings = Settings.from_env()
    client = httpx.AsyncClient(base_url=settings.gpu_server_url, timeout=None)
    credentials = settings.firebase_credentials
    notifier = FirebaseNotifier(credentials) if credentials else DisabledNotifier()
    service = Service(GpuRelay(client), notifier, Devices(), notifications=credentials is not None)
    app = create_app(service)

    @asynccontextmanager
    async def lifespan(_: FastAPI):
        yield
        await client.aclose()

    app.router.lifespan_context = lifespan
    return app
