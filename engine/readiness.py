def compute_readiness(
    voice_count: int,
    overlap_regions: list,
    clipping_risk: bool,
    encoding_artifacts: bool,
    noise_floor_dbfs: float,
    reverb_amount: float,
) -> dict:
    score = 100

    if voice_count > 1:
        score -= 40
        if len(overlap_regions) > 0:
            score -= 20

    if clipping_risk:
        score -= 15

    if encoding_artifacts:
        score -= 10

    if noise_floor_dbfs > -40:
        score -= 10
    elif noise_floor_dbfs > -50:
        score -= 5

    if reverb_amount > 0.6:
        score -= 10
    elif reverb_amount > 0.4:
        score -= 5

    score = max(0, min(100, score))

    if score >= 75:
        label = "Ready"
        explanation = "Track is suitable for direct AI processing."
    elif score >= 50:
        label = "Caution"
        explanation = "Minor issues detected — review fix plan before processing."
    else:
        label = "Not Ready"
        explanation = "Significant issues will cause distortion in Replay/RipX — pre-processing required."

    return {"score": score, "label": label, "explanation": explanation}
