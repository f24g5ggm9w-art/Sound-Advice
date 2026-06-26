import pytest
from engine.audio import load_audio
from engine.pitch import analyze_pitch

def test_bpm_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    assert "bpm" in result
    assert isinstance(result["bpm"], float)

def test_key_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    assert "key" in result
    assert isinstance(result["key"], str)
    assert len(result["key"]) >= 1

def test_pitch_range_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    assert "pitch_range_hz" in result
    assert result["pitch_range_hz"]["low"] > 0
    assert result["pitch_range_hz"]["high"] >= result["pitch_range_hz"]["low"]

def test_pitch_result_structure():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    for key in ["bpm", "key", "pitch_range_hz", "timing_regularity"]:
        assert key in result
