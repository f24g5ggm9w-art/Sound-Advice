import pytest
from engine.report import generate_markdown_report

SAMPLE_ANALYSIS = {
    "file": {"name": "chorus.wav", "format": "WAV", "duration": 222.0,
             "sample_rate": 44100, "channels": 1},
    "pitch": {"bpm": 94.0, "key": "Ab", "pitch_range_hz": {"low": 220.0, "high": 880.0},
              "timing_regularity": 0.85},
    "dynamics": {"peak_dbfs": -6.0, "rms_dbfs": -18.0, "dynamic_range_db": 18.0,
                 "noise_floor_dbfs": -65.0, "clipping_risk": False},
    "voice": {"voice_count": 2, "segments": [], "overlap_regions": [{"start": 95.0, "end": 175.0}]},
    "frequency": {"problem_bands": [], "reverb_amount": 0.15, "encoding_artifacts": False},
    "readiness": {"score": 32, "label": "Not Ready",
                  "explanation": "Multiple voices will cause distortion in Replay/RipX."},
    "fix_plan": [
        {"step": 1, "tool": "iZotope RX", "action": "Separate voices",
         "instructions": "Open Music Rebalance...", "why": "Blended voices cause distortion."}
    ],
}

def test_report_contains_filename():
    report = generate_markdown_report(SAMPLE_ANALYSIS)
    assert "chorus.wav" in report

def test_report_contains_readiness_score():
    report = generate_markdown_report(SAMPLE_ANALYSIS)
    assert "32" in report
    assert "Not Ready" in report

def test_report_contains_fix_plan():
    report = generate_markdown_report(SAMPLE_ANALYSIS)
    assert "STEP 1" in report
    assert "iZotope RX" in report

def test_report_is_markdown():
    report = generate_markdown_report(SAMPLE_ANALYSIS)
    assert report.startswith("##")
    assert "###" in report
