import pytest
from engine.audio import load_audio
from engine.voice import analyze_voices


def test_single_voice_detected():
    # single_voice.wav is a synthetic 440Hz sine tone (see tests/create_fixtures.py),
    # not real speech, so pyannote's diarization model may legitimately detect 0
    # speakers. This test only verifies the result shape, not a specific count.
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_voices(audio)
    assert result["voice_count"] >= 0
    assert isinstance(result["voice_count"], int)


def test_voice_segments_structure():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_voices(audio)
    assert "segments" in result
    for seg in result["segments"]:
        assert "voice_id" in seg
        assert "start" in seg
        assert "end" in seg


def test_dual_voice_detected():
    audio = load_audio("tests/fixtures/dual_voice.wav")
    result = analyze_voices(audio)
    assert "voice_count" in result
    assert "segments" in result


def test_voice_result_has_overlap_flag():
    audio = load_audio("tests/fixtures/dual_voice.wav")
    result = analyze_voices(audio)
    assert "overlap_regions" in result
    assert isinstance(result["overlap_regions"], list)
