import httpx
import pytest
from fastapi.testclient import TestClient

from music_transcriber_server.api import create_app
from music_transcriber_server.devices import Devices
from music_transcriber_server.gpu_relay import GpuRelay
from music_transcriber_server.notifier import Notification
from music_transcriber_server.service import Service


class FakeNotifier:
    def __init__(self) -> None:
        self.sent: list[tuple[list[str], Notification]] = []

    def send(self, tokens: list[str], notification: Notification) -> int:
        self.sent.append((tokens, notification))
        return len(tokens)


def gpu_server(request: httpx.Request) -> httpx.Response:
    if request.url.path == "/health":
        return httpx.Response(200, json={"ok": True})
    if request.url.path == "/projects" and request.method == "POST":
        return httpx.Response(201, json={"got": request.content.decode()})
    if request.url.path == "/jobs":
        return httpx.Response(200, json={"query": request.url.query.decode()})
    return httpx.Response(404, json={"detail": "not found"})


def down(request: httpx.Request) -> httpx.Response:
    raise httpx.ConnectError("refused", request=request)


def client_for(handler, notifier=None) -> tuple[TestClient, FakeNotifier]:
    notifier = notifier or FakeNotifier()
    gpu = httpx.AsyncClient(transport=httpx.MockTransport(handler), base_url="http://gpu")
    service = Service(GpuRelay(gpu), notifier, Devices(), notifications=True)
    return TestClient(create_app(service)), notifier


def test_given_the_gpu_server_is_up_when_health_is_asked_then_both_are_reported():
    client, _ = client_for(gpu_server)

    assert client.get("/health").json() == {"gpu_server": True, "notifications": True}


def test_given_the_gpu_server_is_down_when_health_is_asked_then_it_is_reported_down():
    client, _ = client_for(down)

    assert client.get("/health").json()["gpu_server"] is False


def test_given_a_request_under_gpu_when_relayed_then_method_body_and_status_pass_through():
    client, _ = client_for(gpu_server)

    response = client.post("/gpu/projects", content=b"song")

    assert response.status_code == 201
    assert response.json() == {"got": "song"}


def test_given_a_query_when_relayed_then_it_reaches_the_gpu_server():
    client, _ = client_for(gpu_server)

    assert client.get("/gpu/jobs?limit=5").json() == {"query": "limit=5"}


def test_given_the_gpu_server_is_down_when_relaying_then_502():
    client, _ = client_for(down)

    assert client.get("/gpu/jobs").status_code == 502


def test_given_registered_devices_when_a_test_notification_is_sent_then_each_gets_it():
    client, notifier = client_for(gpu_server)
    client.post("/devices", json={"token": "a"})
    client.post("/devices", json={"token": "b"})
    client.delete("/devices/a")

    assert client.post("/notifications/test").json() == {"sent": 1}
    assert notifier.sent[0][0] == ["b"]


@pytest.mark.parametrize("header", ["host", "Connection", "transfer-encoding"])
def test_given_hop_by_hop_headers_when_forwarding_then_they_are_dropped(header):
    from music_transcriber_server.gpu_relay import forwardable

    assert forwardable({header: "x", "authorization": "y"}) == {"authorization": "y"}
