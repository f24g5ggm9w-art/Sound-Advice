import pytest
from engine.audio import load_audio, AudioLoadError


def test_load_valid_wav():
    result = load_audio("tests/fixtures/single_voice.wav")
    assert result["sample_rate"] == 22050
    assert result["duration"] > 2.9
    assert result["channels"] == 1
    assert result["format"] == "WAV"
    assert "samples" in result


def test_load_invalid_file():
    with pytest.raises(AudioLoadError):
        load_audio("tests/fixtures/nonexistent.wav")


def test_load_dual_voice_wav():
    result = load_audio("tests/fixtures/dual_voice.wav")
    assert result["sample_rate"] == 22050
    assert result["duration"] > 2.9
