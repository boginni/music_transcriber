from dataclasses import dataclass

from .devices import Devices
from .gpu_relay import GpuRelay
from .notifier import Notification, Notifier


@dataclass(frozen=True)
class Health:
    gpu_server: bool
    notifications: bool


class Service:
    def __init__(
        self, relay: GpuRelay, notifier: Notifier, devices: Devices, notifications: bool
    ) -> None:
        self.relay = relay
        self._notifier = notifier
        self._devices = devices
        self._notifications = notifications

    async def health(self) -> Health:
        return Health(gpu_server=await self.relay.health(), notifications=self._notifications)

    def register_device(self, token: str) -> None:
        self._devices.register(token)

    def unregister_device(self, token: str) -> None:
        self._devices.unregister(token)

    def notify(self, notification: Notification) -> int:
        return self._notifier.send(self._devices.tokens(), notification)
