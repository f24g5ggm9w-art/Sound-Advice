"""
Stems-to-MIDI pipeline.
Separates audio into stems with Demucs (htdemucs_ft), then converts
each stem to MIDI with Basic Pitch (Spotify, Apache 2.0).

Both libraries must be installed in the .venv-stems virtual environment:
    pip install demucs basic-pitch
"""
import json
import pathlib
import sys


# ── helpers ────────────────────────────────────────────────────────────────

def _emit(obj: dict) -> None:
    print(json.dumps(obj), flush=True)


def _status(message: str) -> None:
    _emit({"event": "status", "message": message})


# ── main pipeline ───────────────────────────────────────────────────────────

def run_stems(input_path: str, output_dir: str | None = None) -> dict:
    """
    Separate *input_path* into stems and convert each stem to MIDI.

    Returns a dict matching the stems_result JSON shape:
        {
            "input_file":  "song.mp3",
            "output_dir":  "/abs/path/to/song_stems/",
            "stems": [
                {
                    "name":      "vocals",
                    "wav_path":  "/abs/path/song_vocals.wav",
                    "midi_path": "/abs/path/song_vocals.mid",
                    "midi_note": null          # or a warning string
                },
                ...
            ]
        }
    """
    import torch
    import torchaudio
    from demucs.pretrained import get_model
    from demucs.apply import apply_model
    from basic_pitch.inference import predict as bp_predict
    from basic_pitch import ICASSP_2022_MODEL_PATH

    input_path = pathlib.Path(input_path).expanduser().resolve()
    if not input_path.exists():
        raise FileNotFoundError(f"Input file not found: {input_path}")

    # Output directory: sibling folder named "<stem>_stems/"
    if output_dir is None:
        out_dir = input_path.parent / f"{input_path.stem}_stems"
    else:
        out_dir = pathlib.Path(output_dir).expanduser().resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    # Device: prefer Apple Silicon MPS, fall back to CPU
    if torch.backends.mps.is_available():
        device = torch.device("mps")
        _status("Apple Silicon MPS detected — separation will be fast (~2-3 min).")
    else:
        device = torch.device("cpu")
        _status("Using CPU (no MPS). Separation may take 8-12 min for a 4-min song.")

    # Load Demucs model
    _status("Loading Demucs htdemucs_ft model (first run downloads ~200 MB)…")
    model = get_model("htdemucs_ft")
    model.to(device)
    model.eval()

    # Load audio — torchaudio returns (channels, samples)
    _status(f"Loading audio: {input_path.name}")
    wav, sr = torchaudio.load(str(input_path))

    # Demucs expects stereo; duplicate mono channel if needed
    if wav.shape[0] == 1:
        wav = wav.repeat(2, 1)
    elif wav.shape[0] > 2:
        wav = wav[:2]          # keep only first two channels

    # Resample to model sample rate if needed
    if sr != model.samplerate:
        _status(f"Resampling {sr} Hz → {model.samplerate} Hz…")
        wav = torchaudio.functional.resample(wav, sr, model.samplerate)
        sr = model.samplerate

    # Demucs expects shape (batch, channels, samples)
    wav_batch = wav.unsqueeze(0).to(device)

    _status("Separating stems — this is the slow step, hang tight…")
    with torch.no_grad():
        sources = apply_model(model, wav_batch, device=device, progress=False)
    # sources shape: (batch=1, num_sources, channels, samples)
    sources = sources.squeeze(0).cpu()   # (num_sources, channels, samples)

    stem_names = model.sources  # ['drums', 'bass', 'other', 'vocals']
    stems_out = []

    for i, name in enumerate(stem_names):
        stem_audio = sources[i]          # (channels, samples)
        wav_path   = out_dir / f"{input_path.stem}_{name}.wav"
        midi_path  = out_dir / f"{input_path.stem}_{name}.mid"

        # Save stem WAV
        torchaudio.save(str(wav_path), stem_audio, sample_rate=sr)
        _status(f"Saved {name}.wav — converting to MIDI…")

        # Basic Pitch MIDI conversion
        midi_note = None
        try:
            _, midi_data, _ = bp_predict(str(wav_path), ICASSP_2022_MODEL_PATH)
            midi_data.write(str(midi_path))
            if name == "drums":
                midi_note = (
                    "Drums MIDI uses pitched notes from onset detection — "
                    "remap to GM drum map (kick=36, snare=38, hi-hat=42) in your DAW."
                )
        except Exception as exc:
            midi_path = None
            midi_note = f"MIDI conversion failed: {exc}"

        stems_out.append({
            "name":      name,
            "wav_path":  str(wav_path),
            "midi_path": str(midi_path) if midi_path else None,
            "midi_note": midi_note,
        })
        _status(f"Done: {name}")

    return {
        "input_file": input_path.name,
        "output_dir": str(out_dir),
        "stems":      stems_out,
    }
