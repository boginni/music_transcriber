"""What the server is working on right now, for the app's live view
(GET /ws/status, see api.py).

One task runs at a time (the GPU is serialized by models.gpu_lock). A task
is a plan of steps, each weighted by roughly how long it takes; the pipeline
moves through them with `step(...)` and reports progress inside the current
one with `update(fraction)`. Readers take a `snapshot()` from another thread.

`begin` refuses a second task with `Busy` while one runs: the app offers
to cancel the running one instead of waiting behind it unseen.

`cancel()` (from another thread) stops the task at its next `step` or
`update`, which raise `Cancelled`: the work unwinds, the GPU is freed, and
nothing is saved.
"""

import threading
import time
from dataclasses import dataclass, field


class Cancelled(Exception):
    pass


class Busy(Exception):
    def __init__(self, task: str):
        super().__init__(f"The GPU is busy with: {task}")
        self.task = task


@dataclass
class Step:
    stage: str  # decode | beats | detect | isolate | verify | transcribe | sheet
    part: str | None = None  # the instrument / stem it works on
    weight: float = 1.0  # relative duration


# Steps grouped into the two phases the app shows bars for.
PHASES = {
    "isolate": {"detect", "isolate", "verify", "separate"},
    "transcribe": {"transcribe"},
}


@dataclass
class _Task:
    title: str
    started: float
    steps: list[Step] = field(default_factory=list)
    current: int = -1
    fraction: float = 0.0  # of the current step
    loading: str | None = None  # the model being loaded, if any
    cancelled: bool = False


class Progress:
    def __init__(self):
        self._lock = threading.Lock()
        self._task: _Task | None = None

    def begin(self, title: str, steps: list[Step]) -> None:
        with self._lock:
            if self._task is not None:
                raise Busy(self._task.title)
            self._task = _Task(title, time.monotonic(), list(steps))

    def running(self) -> str | None:
        with self._lock:
            return self._task.title if self._task else None

    def plan(self, steps: list[Step]) -> None:
        """Replaces the steps not started yet (e.g. once it's known which
        instruments are kept)."""
        with self._lock:
            if t := self._task:
                t.steps = t.steps[: t.current + 1] + list(steps)

    def step(self, stage: str, part: str | None = None) -> None:
        """Starts the next planned step matching `stage`/`part` (added to the
        plan if it wasn't in it)."""
        with self._lock:
            t = self._task
            if t is None:
                return
            if t.cancelled:
                raise Cancelled(f"{t.title}: cancelled")
            for i in range(t.current + 1, len(t.steps)):
                if t.steps[i].stage == stage and t.steps[i].part == part:
                    t.current, t.fraction = i, 0.0
                    return
            t.steps.insert(t.current + 1, Step(stage, part, 0.5))
            t.current, t.fraction = t.current + 1, 0.0

    def loading(self, model: str | None) -> None:
        """A model is being loaded (seconds) before the step can run; None
        when done."""
        with self._lock:
            if self._task:
                self._task.loading = model

    def update(self, fraction: float) -> None:
        with self._lock:
            if t := self._task:
                if t.cancelled:
                    raise Cancelled(f"{t.title}: cancelled")
                t.fraction = min(max(fraction, 0.0), 1.0)

    def cancel(self) -> bool:
        """Asks the running task to stop (it does at its next step or
        update; a model being loaded finishes loading first). False when
        nothing runs."""
        with self._lock:
            if self._task is None:
                return False
            self._task.cancelled = True
            return True

    def end(self) -> None:
        with self._lock:
            self._task = None

    def snapshot(self) -> dict | None:
        with self._lock:
            t = self._task
            if t is None:
                return None
            total = sum(s.weight for s in t.steps) or 1.0
            done = sum(s.weight for s in t.steps[: max(t.current, 0)])
            step = t.steps[t.current] if 0 <= t.current < len(t.steps) else None
            if step:
                done += step.weight * t.fraction
            phases = []
            for name, stages in PHASES.items():
                idx = [i for i, s in enumerate(t.steps) if s.stage in stages]
                if not idx:
                    continue
                weight = sum(t.steps[i].weight for i in idx) or 1.0
                finished = [i for i in idx if i < t.current]
                part = sum(t.steps[i].weight for i in finished)
                if t.current in idx:
                    part += t.steps[t.current].weight * t.fraction
                phases.append({
                    "phase": name,
                    "done": len(finished),
                    "total": len(idx),
                    "fraction": round(min(part / weight, 1.0), 3),
                })
            return {
                "title": t.title,
                "loading": t.loading,
                "cancelling": t.cancelled,
                "phases": phases,
                "stage": step.stage if step else None,
                "part": step.part if step else None,
                "step": max(t.current, 0) + 1,
                "steps": len(t.steps),
                "stage_fraction": round(t.fraction, 3),
                "fraction": round(min(done / total, 1.0), 3),
                "elapsed": round(time.monotonic() - t.started, 1),
            }


progress = Progress()
