import pytest
from engine.audio import load_audio
from engine.frequency import analyze_frequency

def test_spectrogram_shape():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_frequency(audio)
    assert "spectrogram" in result
    spec = result["spectrogram"]
    assert "frequencies" in spec
    assert "times" in spec
    assert "magnitude_db" in spec
    assert len(spec["frequencies"]) == len(spec["magnitude_db"])

def test_problem_bands():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_frequency(audio)
    assert "problem_bands" in result
    assert isinstance(result["problem_bands"], list)

def test_reverb_amount():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_frequency(audio)
    assert "reverb_amount" in result
    assert 0.0 <= result["reverb_amount"] <= 1.0

def test_encoding_artifacts():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_frequency(audio)
    assert "encoding_artifacts" in result
    assert isinstance(result["encoding_artifacts"], bool)
