import os
import signal
import threading
import time
from collections.abc import Callable

PARENT_PID = "TRANSCRIBER_PARENT_PID"


def is_alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def stop_self() -> None:
    os.kill(os.getpid(), signal.SIGTERM)


def wait_for_exit(
    pid: int,
    alive: Callable[[int], bool] = is_alive,
    every: float = 2.0,
    sleep: Callable[[float], None] = time.sleep,
) -> None:
    while alive(pid):
        sleep(every)


# Started by the app, the server goes down with it, even when the app is
# killed and can't stop it.
def follow_parent(
    environ: dict[str, str] | None = None,
    stop: Callable[[], None] = stop_self,
) -> threading.Thread | None:
    value = (os.environ if environ is None else environ).get(PARENT_PID, "")
    if not value.isdigit():
        return None

    def run() -> None:
        wait_for_exit(int(value))
        stop()

    thread = threading.Thread(target=run, name="follow-parent", daemon=True)
    thread.start()
    return thread
