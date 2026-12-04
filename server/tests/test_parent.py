from transcriber.parent import PARENT_PID, follow_parent, wait_for_exit


def test_given_a_parent_that_dies_on_the_third_check_when_waiting_then_it_returns():
    checks = iter([True, True, False])
    naps = []
    wait_for_exit(42, alive=lambda pid: next(checks), sleep=naps.append)
    assert len(naps) == 2


def test_given_no_parent_pid_when_following_then_nothing_is_watched():
    assert follow_parent(environ={}, stop=lambda: None) is None
    assert follow_parent(environ={PARENT_PID: "abc"}, stop=lambda: None) is None


def test_given_a_parent_that_is_gone_when_following_then_the_server_stops():
    stopped = []
    thread = follow_parent(environ={PARENT_PID: "999999999"}, stop=lambda: stopped.append(True))
    assert thread is not None
    thread.join(timeout=5)
    assert stopped == [True]
