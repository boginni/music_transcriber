from transcriber.progress import Progress, Step


def test_given_weighted_steps_then_progress_counts_their_weight():
    p = Progress()
    p.begin("song", [Step("isolate", "piano", 3.0), Step("transcribe", "piano", 1.0)])

    p.step("isolate", "piano")
    p.update(0.5)
    snap = p.snapshot()
    assert snap["stage"] == "isolate" and snap["part"] == "piano"
    assert snap["fraction"] == 0.375  # 1.5 of 4
    assert (snap["step"], snap["steps"]) == (1, 2)

    p.step("transcribe", "piano")
    assert p.snapshot()["fraction"] == 0.75


def test_given_a_new_plan_then_only_steps_not_started_are_replaced():
    p = Progress()
    p.begin("song", [Step("detect"), Step("isolate", "a")])
    p.step("detect")
    p.plan([Step("isolate", "b"), Step("isolate", "c")])

    assert p.snapshot()["steps"] == 3
    p.step("isolate", "c")
    assert p.snapshot()["step"] == 3


def test_given_an_unplanned_step_then_it_is_added():
    p = Progress()
    p.begin("song", [Step("decode")])
    p.step("decode")
    p.step("sheet")
    assert (p.snapshot()["stage"], p.snapshot()["steps"]) == ("sheet", 2)
    p.end()
    assert p.snapshot() is None


def test_given_isolations_and_transcriptions_then_each_phase_has_its_own_progress():
    p = Progress()
    p.begin("song", [
        Step("beats", None, 0.1),
        Step("isolate", "piano", 3.0),
        Step("isolate", "bass", 3.0),
        Step("transcribe", "piano", 1.0),
        Step("transcribe", "bass", 1.0),
    ])
    p.step("isolate", "bass")
    p.update(0.5)
    p.loading("SAM Audio")

    snap = p.snapshot()
    assert snap["phases"] == [
        {"phase": "isolate", "done": 1, "total": 2, "fraction": 0.75},
        {"phase": "transcribe", "done": 0, "total": 2, "fraction": 0.0},
    ]
    assert snap["loading"] == "SAM Audio"
    p.loading(None)
    assert p.snapshot()["loading"] is None


def test_given_a_cancel_then_the_task_stops_at_its_next_step_or_update():
    import pytest

    from transcriber.progress import Cancelled

    p = Progress()
    assert not p.cancel()  # nothing running
    p.begin("song", [Step("isolate", "piano"), Step("transcribe", "piano")])
    p.step("isolate", "piano")
    p.update(0.3)

    assert p.cancel()
    assert p.snapshot()["cancelling"]
    with pytest.raises(Cancelled):
        p.update(0.4)
    with pytest.raises(Cancelled):
        p.step("transcribe", "piano")

    p.end()
    p.begin("next song", [Step("decode")])  # the next task starts clean
    p.step("decode")
    p.update(0.5)


def test_given_a_task_running_when_another_begins_then_it_is_refused_with_the_running_ones_name():
    import pytest

    from transcriber.progress import Busy

    p = Progress()
    p.begin("Reanimate", [Step("decode")])

    with pytest.raises(Busy) as refused:
        p.begin("VACANT INTERFERENCE", [Step("decode")])

    assert refused.value.task == "Reanimate"
    assert p.snapshot()["title"] == "Reanimate"
    p.end()
    p.begin("VACANT INTERFERENCE", [Step("decode")])
    assert p.running() == "VACANT INTERFERENCE"
