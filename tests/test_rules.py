import pytest
from engine.rules import generate_fix_plan


def test_multi_voice_fix_plan():
    plan = generate_fix_plan(
        voice_count=2,
        overlap_regions=[{"start": 10.0, "end": 30.0}],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-55.0,
        reverb_amount=0.1,
        speech_only_voices=False,
        two_file_mode=False,
    )
    assert len(plan) >= 2
    step_tools = [s["tool"] for s in plan]
    assert any("iZotope" in t for t in step_tools)


def test_speech_only_voice_fix_plan():
    plan = generate_fix_plan(
        voice_count=1,
        overlap_regions=[],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-60.0,
        reverb_amount=0.1,
        speech_only_voices=True,
        two_file_mode=False,
    )
    tools = [s["tool"] for s in plan]
    assert any("Synthesizer V" in t or "SVC" in t for t in tools)


def test_clean_track_fix_plan():
    plan = generate_fix_plan(
        voice_count=1,
        overlap_regions=[],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-60.0,
        reverb_amount=0.1,
        speech_only_voices=False,
        two_file_mode=False,
    )
    assert len(plan) == 1
    assert "Replay" in plan[0]["action"] or "RipX" in plan[0]["action"]


def test_fix_plan_step_structure():
    plan = generate_fix_plan(
        voice_count=2,
        overlap_regions=[{"start": 0, "end": 10}],
        clipping_risk=True,
        encoding_artifacts=False,
        noise_floor_dbfs=-55.0,
        reverb_amount=0.1,
        speech_only_voices=False,
        two_file_mode=False,
    )
    for step in plan:
        assert "step" in step
        assert "tool" in step
        assert "action" in step
        assert "instructions" in step
        assert "why" in step
