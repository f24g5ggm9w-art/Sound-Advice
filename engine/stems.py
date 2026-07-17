"""
Stems-to-MIDI pipeline.
Separates audio into stems with Demucs (htdemucs_ft via CLI), then converts
each stem to MIDI with Basic Pitch (Spotify, Apache 2.0).

Both libraries must be installed in the .venv-stems virtual environment:
    pip install demucs basic-pitch
"""
import json
import pathlib
import subprocess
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
                    "midi_note": null
                },
                ...
            ]
        }
    """
    input_path = pathlib.Path(input_path).expanduser().resolve()
    if not input_path.exists():
        raise FileNotFoundError(f"Input file not found: {input_path}")

    # Output directory: sibling folder named "<stem>_stems/"
    if output_dir is None:
        out_dir = input_path.parent / f"{input_path.stem}_stems"
    else:
        out_dir = pathlib.Path(output_dir).expanduser().resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    # ── Step 1: Demucs separation via CLI ─────────────────────────────────
    # Demucs CLI writes to: <out_dir>/htdemucs_ft/<song_stem>/{vocals,drums,bass,other}.wav
    _status("Loading Demucs model (first run downloads ~200 MB — hang tight)…")

    cmd = [
        sys.executable, "-m", "demucs",
        "--name", "htdemucs_ft",
        "--out", str(out_dir),
        "--device", "cpu",   # MPS crashes when spawned from a GUI app subprocess
        str(input_path),
    ]

    proc = subprocess.Popen(
        cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )

    # Stream Demucs progress lines as status messages
    last_pct = -1
    for line in proc.stdout:
        line = line.strip()
        if not line:
            continue
        # Demucs prints lines like "  0%|..." or "Separated track ..."
        if "%" in line:
            try:
                pct = int(line.split("%")[0].strip().split()[-1])
                if pct != last_pct:
                    _status(f"Separating stems… {pct}%")
                    last_pct = pct
            except (ValueError, IndexError):
                pass
        elif line:
            _status(line)

    proc.wait()
    if proc.returncode != 0:
        raise RuntimeError(f"Demucs exited with code {proc.returncode}. Check that the input file is a valid audio file.")

    # Demucs puts stems here:
    demucs_song_dir = out_dir / "htdemucs_ft" / input_path.stem
    if not demucs_song_dir.exists():
        raise RuntimeError(f"Demucs output folder not found: {demucs_song_dir}")

    stem_names = ["drums", "bass", "other", "vocals"]

    # ── Step 2: Basic Pitch MIDI conversion ───────────────────────────────
    from basic_pitch.inference import predict as bp_predict
    from basic_pitch import ICASSP_2022_MODEL_PATH

    stems_out = []

    for name in stem_names:
        wav_path  = demucs_song_dir / f"{name}.wav"
        midi_path = out_dir / f"{input_path.stem}_{name}.mid"

        if not wav_path.exists():
            stems_out.append({
                "name":      name,
                "wav_path":  str(wav_path),
                "midi_path": None,
                "midi_note": "Stem WAV not found — Demucs may have used a different output layout.",
            })
            continue

        _status(f"Converting {name} stem to MIDI…")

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
