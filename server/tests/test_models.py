import pytest

from transcriber.audio.models import NotEnoughGpuMemory, _Models


def test_given_models_that_dont_fit_together_then_the_least_recently_used_are_unloaded():
    models = _Models()
    models.budget_gb = 15.0  # detector 6 + isolator 11 + muscriptor 5 don't fit
    models.available_gb = lambda: 15.0

    models.use("detector")
    models._get("detector", object)
    models.use("muscriptor")
    models._get("muscriptor", object)
    assert models.loaded() == ["detector", "muscriptor"]  # 11 GB: both fit

    models.use("isolator")
    models._get("isolator", object)
    assert models.loaded() == ["isolator"]  # 11 + either one is over 15

    models.use("muscriptor")
    assert models.loaded() == []


def test_given_too_little_free_vram_then_it_refuses_instead_of_running():
    models = _Models()
    models.budget_gb = 15.0
    models.available_gb = lambda: 8.0  # another app holds the rest

    models.use("muscriptor")  # 5 GB fits
    with pytest.raises(NotEnoughGpuMemory, match="isolator"):
        models.use("isolator")  # 11 GB doesn't


def test_given_little_free_vram_then_loaded_models_are_unloaded_first():
    models = _Models()
    models.budget_gb = 15.0  # by the estimates detector + muscriptor fit
    free = {"gb": 4.0}  # but another app took most of the card
    models.available_gb = lambda: free["gb"]

    class Unloading(dict):
        def __delitem__(self, key):
            free["gb"] += 6.0  # unloading the detector frees its memory
            super().__delitem__(key)

    models._loaded = Unloading(detector=object())
    models._used = {"detector": 0.0}

    models.use("muscriptor")
    assert models.loaded() == []


def test_given_loaded_models_when_unloaded_then_none_are_left():
    models = _Models()
    models._get("detector", object)
    models._get("muscriptor", object)

    assert models.unload_all() == ["detector", "muscriptor"]
    assert models.loaded() == []


def test_given_less_free_vram_then_sam_isolates_in_shorter_windows():
    from transcriber.audio.instruments import isolate_window_s

    assert isolate_window_s(14.0) == 25.0  # plenty: the full window
    assert isolate_window_s(10.9) == 20.0  # another app holds ~5 GB
    assert isolate_window_s(9.0) == 10.0
    assert isolate_window_s(8.0) == 8.0  # the minimum (use() refuses below)
    # The small model's weights leave room for the full window sooner.
    assert isolate_window_s(7.0, "small") == 25.0
    assert isolate_window_s(5.0, "small") == 15.0


def test_given_a_lower_need_then_it_runs_in_less_vram():
    models = _Models()
    models.budget_gb = 15.0
    models.available_gb = lambda: 10.0

    assert models.use("isolator", need_gb=8.6) == 10.0


def test_given_a_model_measured_then_its_vram_is_remembered_and_shown_with_its_size(vram_log, tmp_path):
    from transcriber.audio.models import _VramLog, models

    models.detector_size = "small"
    vram_log.record("weights", models.key("detector"), 0.8)
    vram_log.record("peak", models.key("detector"), 2.5)
    vram_log.record("peak", "muscriptor", 0.0)  # nothing measured: ignored

    again = _VramLog(tmp_path / "vram.json")
    assert again.weights == {"detector:small": 0.8}
    assert again.peak == {"detector:small": 2.5}
    assert models.label("detector") == "PE-A-Frame small (instrument detector)"
    models.muscriptor_size = "medium"
    assert models.label("muscriptor") == "MuScriptor medium"
