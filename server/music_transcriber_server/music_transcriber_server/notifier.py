from dataclasses import dataclass
from pathlib import Path
from typing import Protocol


@dataclass(frozen=True)
class Notification:
    title: str
    body: str
    data: dict[str, str]


class Notifier(Protocol):
    def send(self, tokens: list[str], notification: Notification) -> int: ...


class FirebaseNotifier:
    def __init__(self, credentials: Path) -> None:
        self._credentials = credentials
        self._app = None

    def _messaging(self):
        import firebase_admin
        from firebase_admin import credentials, messaging

        if self._app is None:
            self._app = firebase_admin.initialize_app(
                credentials.Certificate(str(self._credentials)),
                name="music-transcriber",
            )
        return messaging

    def send(self, tokens: list[str], notification: Notification) -> int:
        if not tokens:
            return 0
        messaging = self._messaging()
        response = messaging.send_each_for_multicast(
            messaging.MulticastMessage(
                tokens=tokens,
                notification=messaging.Notification(
                    title=notification.title, body=notification.body
                ),
                data=notification.data,
            ),
            app=self._app,
        )
        return response.success_count


class DisabledNotifier:
    def send(self, tokens: list[str], notification: Notification) -> int:
        return 0
