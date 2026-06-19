import pytest
from engine.audio import load_audio
from engine.dynamics import analyze_dynamics

def test_peak_level():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "peak_dbfs" in result
    assert result["peak_dbfs"] <= 0.0

def test_rms_loudness():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "rms_dbfs" in result
    assert result["rms_dbfs"] < result["peak_dbfs"]

def test_dynamic_range():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "dynamic_range_db" in result
    assert result["dynamic_range_db"] >= 0

def test_noise_floor():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "noise_floor_dbfs" in result

def test_clipping_flag():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "clipping_risk" in result
    assert isinstance(result["clipping_risk"], bool)
