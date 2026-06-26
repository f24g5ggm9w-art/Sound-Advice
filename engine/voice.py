import os
import numpy as np
from pyannote.audio import Pipeline
import torch

_pipeline = None


def _get_pipeline():
    global _pipeline
    if _pipeline is None:
        hf_token = os.environ.get("HF_TOKEN")
        _pipeline = Pipeline.from_pretrained(
            "pyannote/speaker-diarization-3.1",
            use_auth_token=hf_token,
        )
        if torch.cuda.is_available():
            _pipeline = _pipeline.to(torch.device("cuda"))
    return _pipeline


def analyze_voices(audio: dict) -> dict:
    pipeline = _get_pipeline()
    input_data = {
        "waveform": torch.tensor(audio["samples"]).unsqueeze(0),
        "sample_rate": audio["sample_rate"],
    }
    diarization = pipeline(input_data)

    segments = []
    speakers = set()
    for turn, _, speaker in diarization.itertracks(yield_label=True):
        segments.append({
            "voice_id": speaker,
            "start": round(turn.start, 3),
            "end": round(turn.end, 3),
        })
        speakers.add(speaker)

    overlap_regions = _find_overlaps(segments)

    return {
        "voice_count": len(speakers),
        "segments": segments,
        "overlap_regions": overlap_regions,
    }


def _find_overlaps(segments: list) -> list:
    overlaps = []
    for i, a in enumerate(segments):
        for b in segments[i + 1:]:
            if a["voice_id"] == b["voice_id"]:
                continue
            overlap_start = max(a["start"], b["start"])
            overlap_end = min(a["end"], b["end"])
            if overlap_start < overlap_end:
                overlaps.append({"start": overlap_start, "end": overlap_end})
    return overlaps
