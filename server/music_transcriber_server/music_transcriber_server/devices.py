class Devices:
    # REFACTOR: in memory for now; the app registers its token again on start.
    def __init__(self) -> None:
        self._tokens: set[str] = set()

    def register(self, token: str) -> None:
        self._tokens.add(token)

    def unregister(self, token: str) -> None:
        self._tokens.discard(token)

    def tokens(self) -> list[str]:
        return sorted(self._tokens)
