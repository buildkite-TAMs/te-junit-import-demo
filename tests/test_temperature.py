"""A normal pytest suite. Nothing here knows about Test Engine.

pytest's built-in `--junitxml` flag writes a standard JUnit XML report, which we
then upload with curl. Swap pytest for Jest, Go test + gotestsum, PHPUnit, NUnit
or any other runner that emits JUnit XML — the upload step is identical.
"""

import os
import random

from src.temperature import c_to_f, f_to_c


def test_freezing_point():
    assert c_to_f(0) == 32


def test_boiling_point():
    assert c_to_f(100) == 212


def test_body_temperature():
    assert round(f_to_c(98.6), 1) == 37.0


def test_round_trip():
    assert f_to_c(c_to_f(25)) == 25


# --- Opt-in flaky test for the stretch lab ---------------------------------
# Only runs when RUN_FLAKY_LAB is set. It passes ~70% of the time so that a
# handful of runs build the mixed pass/fail history Test Engine needs to flag
# a test as flaky.
import pytest


@pytest.mark.skipif(
    os.environ.get("RUN_FLAKY_LAB") != "true",
    reason="set RUN_FLAKY_LAB=true to enable the flaky-test stretch lab",
)
def test_sometimes_passes_sometimes_fails():
    assert random.random() > 0.3
