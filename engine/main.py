import sys
import json
import os

sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))

from engine.audio import load_audio, AudioLoadError, compute_waveform_envelope
from engine.pitch import analyze_pitch
from engine.dynamics import analyze_dynamics
from engine.frequency import analyze_frequency
from engine.voice import analyze_voices
from engine.readiness import compute_readiness
from engine.rules import generate_fix_plan
from engine.report import generate_markdown_report

def emit(event: str, data: dict):
    print(json.dumps({"event": event, **data}), flush=True)

def main():
    if len(sys.argv) < 2:
        emit("error", {"message": "No file path provided."})
        sys.exit(1)

    path = sys.argv[1]
    hf_token = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("HF_TOKEN", "")

    emit("status", {"message": "Loading audio file..."})
    try:
        audio = load_audio(path)
    except AudioLoadError as e:
        emit("error", {"message": str(e)})
        sys.exit(1)

    file_info = {
        "name": os.path.basename(path),
        "format": audio["format"],
        "duration": audio["duration"],
        "sample_rate": audio["sample_rate"],
        "channels": audio["channels"],
    }
    emit("file_info", file_info)

    emit("status", {"message": "Computing waveform envelope..."})
    waveform_envelope = compute_waveform_envelope(audio)
    emit("waveform", {"envelope": waveform_envelope})

    emit("status", {"message": "Analyzing pitch and timing..."})
    pitch = analyze_pitch(audio)
    emit("pitch", pitch)

    emit("status", {"message": "Analyzing dynamics and loudness..."})
    dynamics = analyze_dynamics(audio)
    emit("dynamics", dynamics)

    emit("status", {"message": "Analyzing frequency spectrum..."})
    frequency = analyze_frequency(audio)
    emit("frequency", frequency)

    emit("status", {"message": "Detecting voices (this may take 10–30 seconds)..."})
    if hf_token:
        os.environ["HF_TOKEN"] = hf_token
    voice = analyze_voices(audio)
    emit("voice", voice)

    emit("status", {"message": "Computing AI readiness score..."})
    readiness = compute_readiness(
        voice_count=voice["voice_count"],
        overlap_regions=voice["overlap_regions"],
        clipping_risk=dynamics["clipping_risk"],
        encoding_artifacts=frequency["encoding_artifacts"],
        noise_floor_dbfs=dynamics["noise_floor_dbfs"],
        reverb_amount=frequency["reverb_amount"],
    )
    emit("readiness", readiness)

    fix_plan = generate_fix_plan(
        voice_count=voice["voice_count"],
        overlap_regions=voice["overlap_regions"],
        clipping_risk=dynamics["clipping_risk"],
        encoding_artifacts=frequency["encoding_artifacts"],
        noise_floor_dbfs=dynamics["noise_floor_dbfs"],
        reverb_amount=frequency["reverb_amount"],
        speech_only_voices=False,
        two_file_mode=False,
    )
    emit("fix_plan", {"steps": fix_plan})

    full_analysis = {
        "file": file_info,
        "pitch": pitch,
        "dynamics": dynamics,
        "voice": voice,
        "frequency": frequency,
        "readiness": readiness,
        "fix_plan": fix_plan,
    }
    markdown = generate_markdown_report(full_analysis)
    emit("report_markdown", {"content": markdown})

    emit("complete", {"message": "Analysis complete."})

if __name__ == "__main__":
    main()
