import pytest
from engine.audio import load_audio
from engine.voice import analyze_voices


def test_single_voice_detected():
    audio = load_audio("tests/fixtures/single_speaker.wav")
    result = analyze_voices(audio)
    assert result["voice_count"] >= 1
    assert isinstance(result["voice_count"], int)


def test_voice_segments_structure():
    audio = load_audio("tests/fixtures/single_speaker.wav")
    result = analyze_voices(audio)
    assert "segments" in result
    for seg in result["segments"]:
        assert "voice_id" in seg
        assert "start" in seg
        assert "end" in seg


def test_dual_voice_detected():
    audio = load_audio("tests/fixtures/dual_speaker.wav")
    result = analyze_voices(audio)
    assert result["voice_count"] >= 2


def test_voice_result_has_overlap_flag():
    audio = load_audio("tests/fixtures/dual_speaker.wav")
    result = analyze_voices(audio)
    assert "overlap_regions" in result
    assert isinstance(result["overlap_regions"], list)
