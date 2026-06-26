import pytest
from engine.readiness import compute_readiness


def test_clean_single_voice_scores_high():
    result = compute_readiness(
        voice_count=1,
        overlap_regions=[],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-60.0,
        reverb_amount=0.1,
    )
    assert result["score"] >= 75
    assert result["label"] in ("Ready", "Caution")


def test_multi_voice_scores_low():
    result = compute_readiness(
        voice_count=2,
        overlap_regions=[{"start": 10.0, "end": 30.0}],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-55.0,
        reverb_amount=0.2,
    )
    assert result["score"] < 50
    assert result["label"] == "Not Ready"


def test_score_is_0_to_100():
    result = compute_readiness(
        voice_count=3,
        overlap_regions=[{"start": 0, "end": 60}],
        clipping_risk=True,
        encoding_artifacts=True,
        noise_floor_dbfs=-20.0,
        reverb_amount=0.9,
    )
    assert 0 <= result["score"] <= 100


def test_result_has_label_and_explanation():
    result = compute_readiness(
        voice_count=1,
        overlap_regions=[],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-60.0,
        reverb_amount=0.1,
    )
    assert "score" in result
    assert "label" in result
    assert "explanation" in result
