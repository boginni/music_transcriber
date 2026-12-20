import os
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Settings:
    gpu_server_url: str
    firebase_credentials: Path | None

    @staticmethod
    def from_env() -> "Settings":
        credentials = os.environ.get("FIREBASE_CREDENTIALS")
        return Settings(
            gpu_server_url=os.environ.get("GPU_SERVER_URL", "http://127.0.0.1:8765"),
            firebase_credentials=Path(credentials) if credentials else None,
        )
