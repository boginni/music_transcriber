from collections.abc import AsyncIterator
from dataclasses import dataclass

import httpx

# Per-connection headers (RFC 9110 §7.6.1): each hop sets its own.
HOP_BY_HOP = {
    "connection",
    "keep-alive",
    "proxy-authenticate",
    "proxy-authorization",
    "te",
    "trailer",
    "transfer-encoding",
    "upgrade",
    "host",
    "content-length",
}


@dataclass(frozen=True)
class RelayedResponse:
    status: int
    headers: dict[str, str]
    body: AsyncIterator[bytes]
    close: "AsyncCloser"


class AsyncCloser:
    def __init__(self, response: httpx.Response) -> None:
        self._response = response

    async def __call__(self) -> None:
        await self._response.aclose()


def forwardable(headers: httpx.Headers | dict[str, str]) -> dict[str, str]:
    return {k: v for k, v in headers.items() if k.lower() not in HOP_BY_HOP}


class GpuRelay:
    def __init__(self, client: httpx.AsyncClient) -> None:
        self._client = client

    async def health(self) -> bool:
        try:
            response = await self._client.get("/health")
        except httpx.HTTPError:
            return False
        return response.is_success

    async def forward(
        self,
        method: str,
        path: str,
        query: str,
        headers: dict[str, str],
        body: AsyncIterator[bytes],
    ) -> RelayedResponse:
        request = self._client.build_request(
            method,
            f"/{path}",
            params=httpx.QueryParams(query),
            headers=forwardable(headers),
            content=body,
        )
        response = await self._client.send(request, stream=True)
        return RelayedResponse(
            status=response.status_code,
            headers={
                k: v
                for k, v in forwardable(response.headers).items()
                if k.lower() != "content-encoding"
            },
            body=response.aiter_bytes(),
            close=AsyncCloser(response),
        )
