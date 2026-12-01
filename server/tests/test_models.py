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
