import pytest

from transcriber.audio.timing import Timing
from transcriber.jobs import JobNotFound, new_job

from .conftest import TIMING, scale


def _job(store, title="Song", created=None):
    job = new_job(store.create(), title, duration=8.0, engine="muscriptor",
                  separation="none", fast=False, hints=[], timing=TIMING,
                  parts={"acoustic_piano": scale()}, programs={"acoustic_piano": 0},
                  selection=["acoustic_piano"])
    if created is not None:
        job.created = created
    store.save(job)
    return job


def test_given_a_saved_job_when_loaded_then_it_round_trips(store):
    job = _job(store)

    loaded = store.load(job.id)

    assert loaded == job
    assert isinstance(loaded.timing, Timing)


def test_given_a_job_saved_by_an_older_version_when_loaded_then_it_is_upgraded(store, legacy_job):
    job = store.load(legacy_job)

    assert job.separation == "stems"
    assert job.stems == {"vocals": "vocals.wav", "piano": "piano.wav"}
    assert job.drums == "drums.wav"
    assert job.skipped[0].id == "piano"
    assert job.detected == []


def test_given_several_jobs_when_listed_then_newest_first_and_unfinished_ignored(store):
    old = _job(store, "Old", created=1.0)
    new = _job(store, "New", created=2.0)
    store.create()  # a transcription still running: no job.json yet

    assert [j.id for j in store.all()] == [new.id, old.id]


@pytest.mark.parametrize("job_id", ["missing00000", "../etc", "ABCDEF012345"])
def test_given_an_unknown_or_malformed_id_when_loaded_then_not_found(store, job_id):
    with pytest.raises(JobNotFound):
        store.load(job_id)


def test_given_a_job_when_deleted_then_its_folder_is_gone(store):
    job = _job(store)

    store.delete(job.id)

    assert not (store.root / job.id).exists()
    with pytest.raises(JobNotFound):
        store.load(job.id)


def test_given_a_file_name_outside_the_job_folder_then_not_found(store, legacy_job):
    (store.root / legacy_job / "mix.wav").write_bytes(b"x")

    assert store.file(legacy_job, "mix.wav").name == "mix.wav"
    for name in ("job.json/..", "..", ".hidden", "missing.wav"):
        with pytest.raises(JobNotFound):
            store.file(legacy_job, name)
