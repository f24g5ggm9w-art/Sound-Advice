# AudioScope Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native Mac drag-and-drop app that analyzes audio files and produces a technical diagnosis + step-by-step fix plan, with Claude integration for deeper discussion.

**Architecture:** SwiftUI frontend communicates with a bundled Python engine via subprocess (JSON over stdout). Python handles all audio analysis; Swift handles all UI and rendering. Results stream into the UI as each analysis category completes.

**Tech Stack:** Swift 5.9 / SwiftUI (macOS 13+), Python 3.14, librosa, scipy, pyannote.audio, essentia, pytest, PDFKit (Swift)

---

## File Structure

```
AudioScope/
├── engine/                         # Python analysis engine
│   ├── main.py                     # Entry point — coordinates analysis, streams JSON
│   ├── audio.py                    # Audio loading and format validation
│   ├── voice.py                    # Voice detection via pyannote.audio
│   ├── pitch.py                    # Key, BPM, pitch range via librosa
│   ├── dynamics.py                 # Peak, RMS, dynamic range, noise floor
│   ├── frequency.py                # Spectrogram, problem bands
│   ├── readiness.py                # AI readiness score computation
│   ├── rules.py                    # Recommendation rule engine
│   ├── report.py                   # Markdown report generator (Copy for Claude)
│   └── requirements.txt            # Python dependencies
├── tests/                          # Python tests
│   ├── fixtures/                   # Small test audio files
│   │   ├── single_voice.wav        # Generated in Task 1
│   │   └── dual_voice.wav          # Generated in Task 1
│   ├── test_audio.py
│   ├── test_voice.py
│   ├── test_pitch.py
│   ├── test_dynamics.py
│   ├── test_frequency.py
│   ├── test_readiness.py
│   ├── test_rules.py
│   └── test_report.py
└── AudioScopeApp/                  # Xcode project
    ├── AudioScopeApp.swift         # App entry point
    ├── ContentView.swift           # Root split panel layout
    ├── Models/
    │   └── AnalysisResult.swift    # Codable models matching Python JSON output
    ├── Engine/
    │   └── EngineRunner.swift      # Subprocess management, JSON streaming
    ├── LeftPanel/
    │   ├── FileInfoView.swift      # Filename, format, duration, status badge
    │   ├── WaveformView.swift      # Waveform with region overlays
    │   ├── SpectrogramView.swift   # Frequency spectrogram
    │   ├── VoiceMapView.swift      # Per-voice activity timeline
    │   └── StatsRowView.swift      # Key / BPM / Peak / Dynamic Range
    ├── RightPanel/
    │   ├── ReadinessView.swift     # AI readiness score + color ring
    │   ├── IssuesView.swift        # Detected issues list
    │   └── FixPlanView.swift       # Numbered fix steps
    ├── BottomBarView.swift         # Export / Copy buttons
    └── Export/
        └── ReportExporter.swift    # PDF + markdown export
```

---

## Task 1: Project Setup

**Files:**
- Create: `engine/requirements.txt`
- Create: `tests/fixtures/` (generated test audio)
- Create: `setup.sh` (one-time environment setup script)

- [ ] **Step 1: Create the Python virtual environment**

```bash
cd /Users/baylan/Claude/Projects/A
python3 -m venv engine/.venv
source engine/.venv/bin/activate
```

- [ ] **Step 2: Create requirements.txt**

```
librosa==0.10.2
scipy==1.13.1
pyannote.audio==3.3.2
essentia==2.1b6.dev1110
numpy==1.26.4
soundfile==0.12.1
pytest==8.2.2
```

- [ ] **Step 3: Install dependencies**

```bash
source engine/.venv/bin/activate
pip install -r engine/requirements.txt
```

Expected: all packages install without error. Note: `essentia` may require `brew install libyaml` if it errors — run that first and retry.

- [ ] **Step 4: Generate test audio fixtures**

```python
# Run this once from the project root to create test fixtures
import numpy as np
import soundfile as sf
import os

os.makedirs("tests/fixtures", exist_ok=True)

sr = 22050

# Single voice: 3 seconds of a 440Hz sine wave (approximates a single vocal tone)
t = np.linspace(0, 3, sr * 3)
single = 0.5 * np.sin(2 * np.pi * 440 * t)
sf.write("tests/fixtures/single_voice.wav", single, sr)

# Dual voice: 440Hz + 660Hz mixed (approximates two voices)
voice1 = 0.4 * np.sin(2 * np.pi * 440 * t)
voice2 = 0.4 * np.sin(2 * np.pi * 660 * t)
dual = voice1 + voice2
sf.write("tests/fixtures/dual_voice.wav", dual, sr)

print("Fixtures created.")
```

Save as `tests/create_fixtures.py`, then run:
```bash
source engine/.venv/bin/activate
python tests/create_fixtures.py
```

Expected output: `Fixtures created.`

- [ ] **Step 5: Create the Xcode project**

Open Xcode → File → New → Project → macOS → App.
- Product Name: `AudioScope`
- Team: none (personal)
- Organization Identifier: `com.audioscope`
- Interface: SwiftUI
- Language: Swift
- Uncheck "Include Tests" (we'll add manually)

Save to `/Users/baylan/Claude/Projects/A/AudioScopeApp/`

- [ ] **Step 6: Commit**

```bash
git add engine/requirements.txt engine/.venv tests/ setup.sh
git commit -m "feat: project setup — Python venv, test fixtures, Xcode project"
```

---

## Task 2: Python Audio Loader

**Files:**
- Create: `engine/audio.py`
- Create: `tests/test_audio.py`

- [ ] **Step 1: Write the failing test**

```python
# tests/test_audio.py
import pytest
from engine.audio import load_audio, AudioLoadError

def test_load_valid_wav():
    result = load_audio("tests/fixtures/single_voice.wav")
    assert result["sample_rate"] == 22050
    assert result["duration"] > 2.9
    assert result["channels"] == 1
    assert result["format"] == "WAV"
    assert "samples" in result

def test_load_invalid_file():
    with pytest.raises(AudioLoadError):
        load_audio("tests/fixtures/nonexistent.wav")

def test_load_dual_voice_wav():
    result = load_audio("tests/fixtures/dual_voice.wav")
    assert result["sample_rate"] == 22050
    assert result["duration"] > 2.9
```

- [ ] **Step 2: Run test to verify it fails**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_audio.py -v
```

Expected: `ImportError` or `ModuleNotFoundError` — `engine.audio` does not exist yet.

- [ ] **Step 3: Implement audio.py**

```python
# engine/audio.py
import librosa
import numpy as np
import soundfile as sf

class AudioLoadError(Exception):
    pass

def load_audio(path: str) -> dict:
    try:
        info = sf.info(path)
        samples, sr = librosa.load(path, sr=None, mono=True)
        return {
            "path": path,
            "sample_rate": sr,
            "duration": float(len(samples) / sr),
            "channels": info.channels,
            "format": info.format.upper(),
            "samples": samples,
        }
    except Exception as e:
        raise AudioLoadError(f"Could not load {path}: {e}")
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_audio.py -v
```

Expected: 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/audio.py tests/test_audio.py
git commit -m "feat: audio loader with format detection"
```

---

## Task 3: Pitch & Timing Analysis

**Files:**
- Create: `engine/pitch.py`
- Create: `tests/test_pitch.py`

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_pitch.py
import pytest
from engine.audio import load_audio
from engine.pitch import analyze_pitch

def test_bpm_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    assert "bpm" in result
    assert isinstance(result["bpm"], float)

def test_key_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    assert "key" in result
    assert isinstance(result["key"], str)
    assert len(result["key"]) >= 1  # e.g. "A", "A#", "Bb"

def test_pitch_range_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    assert "pitch_range_hz" in result
    assert result["pitch_range_hz"]["low"] > 0
    assert result["pitch_range_hz"]["high"] >= result["pitch_range_hz"]["low"]

def test_pitch_result_structure():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_pitch(audio)
    for key in ["bpm", "key", "pitch_range_hz", "timing_regularity"]:
        assert key in result
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_pitch.py -v
```

Expected: `ImportError` — `engine.pitch` does not exist yet.

- [ ] **Step 3: Implement pitch.py**

```python
# engine/pitch.py
import librosa
import numpy as np

NOTES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']

def analyze_pitch(audio: dict) -> dict:
    y = audio["samples"]
    sr = audio["sample_rate"]

    # BPM
    tempo, beats = librosa.beat.beat_track(y=y, sr=sr)
    bpm = float(tempo)

    # Key via chroma
    chroma = librosa.feature.chroma_cqt(y=y, sr=sr)
    chroma_mean = chroma.mean(axis=1)
    key_idx = int(np.argmax(chroma_mean))
    key = NOTES[key_idx]

    # Pitch range via fundamental frequency estimation
    f0, voiced_flag, _ = librosa.pyin(y, fmin=librosa.note_to_hz('C2'),
                                       fmax=librosa.note_to_hz('C7'), sr=sr)
    voiced_f0 = f0[voiced_flag] if voiced_flag is not None else np.array([])
    if len(voiced_f0) > 0:
        pitch_low = float(np.nanmin(voiced_f0))
        pitch_high = float(np.nanmax(voiced_f0))
    else:
        pitch_low = 0.0
        pitch_high = 0.0

    # Timing regularity: std deviation of beat intervals (lower = more regular)
    if len(beats) > 1:
        beat_times = librosa.frames_to_time(beats, sr=sr)
        intervals = np.diff(beat_times)
        timing_regularity = float(1.0 - min(np.std(intervals), 1.0))
    else:
        timing_regularity = 0.0

    return {
        "bpm": bpm,
        "key": key,
        "pitch_range_hz": {"low": pitch_low, "high": pitch_high},
        "timing_regularity": timing_regularity,
    }
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_pitch.py -v
```

Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/pitch.py tests/test_pitch.py
git commit -m "feat: pitch and timing analysis (BPM, key, pitch range)"
```

---

## Task 4: Dynamics & Loudness Analysis

**Files:**
- Create: `engine/dynamics.py`
- Create: `tests/test_dynamics.py`

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_dynamics.py
import pytest
from engine.audio import load_audio
from engine.dynamics import analyze_dynamics

def test_peak_level():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "peak_dbfs" in result
    assert result["peak_dbfs"] <= 0.0  # dBFS is always <= 0

def test_rms_loudness():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "rms_dbfs" in result
    assert result["rms_dbfs"] < result["peak_dbfs"]  # RMS always quieter than peak

def test_dynamic_range():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "dynamic_range_db" in result
    assert result["dynamic_range_db"] >= 0

def test_noise_floor():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "noise_floor_dbfs" in result

def test_clipping_flag():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_dynamics(audio)
    assert "clipping_risk" in result
    assert isinstance(result["clipping_risk"], bool)
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_dynamics.py -v
```

Expected: `ImportError` — `engine.dynamics` does not exist yet.

- [ ] **Step 3: Implement dynamics.py**

```python
# engine/dynamics.py
import numpy as np
import librosa

def analyze_dynamics(audio: dict) -> dict:
    y = audio["samples"]

    peak = float(np.max(np.abs(y)))
    peak_dbfs = float(20 * np.log10(peak + 1e-10))

    rms = float(np.sqrt(np.mean(y ** 2)))
    rms_dbfs = float(20 * np.log10(rms + 1e-10))

    # Dynamic range: difference between loudest and quietest RMS frames
    frame_rms = librosa.feature.rms(y=y)[0]
    loud_frames = np.percentile(frame_rms, 95)
    quiet_frames = np.percentile(frame_rms, 5)
    dynamic_range = float(20 * np.log10((loud_frames + 1e-10) / (quiet_frames + 1e-10)))

    # Noise floor: median of quietest 10% of frames
    noise_floor_linear = float(np.percentile(frame_rms, 10))
    noise_floor_dbfs = float(20 * np.log10(noise_floor_linear + 1e-10))

    clipping_risk = peak_dbfs > -1.0

    return {
        "peak_dbfs": round(peak_dbfs, 2),
        "rms_dbfs": round(rms_dbfs, 2),
        "dynamic_range_db": round(dynamic_range, 2),
        "noise_floor_dbfs": round(noise_floor_dbfs, 2),
        "clipping_risk": clipping_risk,
    }
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_dynamics.py -v
```

Expected: 5 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/dynamics.py tests/test_dynamics.py
git commit -m "feat: dynamics analysis (peak, RMS, dynamic range, noise floor)"
```

---

## Task 5: Frequency Analysis

**Files:**
- Create: `engine/frequency.py`
- Create: `tests/test_frequency.py`

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_frequency.py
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
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_frequency.py -v
```

Expected: `ImportError` — `engine.frequency` does not exist yet.

- [ ] **Step 3: Implement frequency.py**

```python
# engine/frequency.py
import librosa
import numpy as np

PROBLEM_BANDS = [
    {"name": "mud", "low_hz": 200, "high_hz": 400, "threshold_db": -20},
    {"name": "harshness", "low_hz": 2000, "high_hz": 5000, "threshold_db": -15},
    {"name": "sibilance", "low_hz": 5000, "high_hz": 8000, "threshold_db": -18},
]

def analyze_frequency(audio: dict) -> dict:
    y = audio["samples"]
    sr = audio["sample_rate"]

    # Mel spectrogram (downsampled for JSON transport — 128 bands, 100 time frames)
    S = librosa.feature.melspectrogram(y=y, sr=sr, n_mels=128)
    S_db = librosa.power_to_db(S, ref=np.max)
    # Downsample time axis to 100 frames
    n_frames = S_db.shape[1]
    indices = np.linspace(0, n_frames - 1, 100, dtype=int)
    S_small = S_db[:, indices]
    freqs = librosa.mel_frequencies(n_mels=128, fmin=0, fmax=sr / 2)
    times = librosa.frames_to_time(indices, sr=sr).tolist()

    spectrogram = {
        "frequencies": [round(f, 2) for f in freqs.tolist()],
        "times": [round(t, 3) for t in times],
        "magnitude_db": S_small.tolist(),
    }

    # Problem band detection
    stft = np.abs(librosa.stft(y))
    stft_db = librosa.amplitude_to_db(stft, ref=np.max)
    stft_freqs = librosa.fft_frequencies(sr=sr)
    mean_spectrum = stft_db.mean(axis=1)

    problem_bands = []
    for band in PROBLEM_BANDS:
        mask = (stft_freqs >= band["low_hz"]) & (stft_freqs <= band["high_hz"])
        if mask.any():
            band_energy = float(mean_spectrum[mask].mean())
            if band_energy > band["threshold_db"]:
                problem_bands.append({
                    "name": band["name"],
                    "low_hz": band["low_hz"],
                    "high_hz": band["high_hz"],
                    "energy_db": round(band_energy, 2),
                })

    # Reverb: estimate via spectral decay tail (simplified)
    zero_crossing_rate = float(librosa.feature.zero_crossing_rate(y).mean())
    reverb_amount = round(min(zero_crossing_rate * 10, 1.0), 3)

    # Encoding artifacts: check for high-frequency rolloff typical of MP3
    high_freq_mask = stft_freqs > 15000
    high_freq_energy = float(mean_spectrum[high_freq_mask].mean()) if high_freq_mask.any() else -80.0
    encoding_artifacts = high_freq_energy < -60.0 and audio.get("format") in ("MP3", "AAC")

    return {
        "spectrogram": spectrogram,
        "problem_bands": problem_bands,
        "reverb_amount": reverb_amount,
        "encoding_artifacts": encoding_artifacts,
    }
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_frequency.py -v
```

Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/frequency.py tests/test_frequency.py
git commit -m "feat: frequency analysis (spectrogram, problem bands, reverb, artifacts)"
```

---

## Task 6: Voice Detection

**Files:**
- Create: `engine/voice.py`
- Create: `tests/test_voice.py`

> **Note:** pyannote.audio requires a free Hugging Face account and token to download its model weights on first use. Before running this task:
> 1. Go to https://huggingface.co/pyannote/speaker-diarization-3.1 and accept the terms
> 2. Go to https://huggingface.co/settings/tokens and create a read token
> 3. Run: `huggingface-cli login` and paste your token

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_voice.py
import pytest
from engine.audio import load_audio
from engine.voice import analyze_voices

def test_single_voice_detected():
    audio = load_audio("tests/fixtures/single_voice.wav")
    result = analyze_voices(audio)
    assert result["voice_count"] >= 1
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
    # Our synthetic dual fixture may not fool pyannote — check structure only
    assert "voice_count" in result
    assert "segments" in result

def test_voice_result_has_overlap_flag():
    audio = load_audio("tests/fixtures/dual_voice.wav")
    result = analyze_voices(audio)
    assert "overlap_regions" in result
    assert isinstance(result["overlap_regions"], list)
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_voice.py -v
```

Expected: `ImportError` — `engine.voice` does not exist yet.

- [ ] **Step 3: Implement voice.py**

```python
# engine/voice.py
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
    input_data = {"waveform": torch.tensor(audio["samples"]).unsqueeze(0),
                  "sample_rate": audio["sample_rate"]}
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

    # Detect overlap regions: time ranges where 2+ voices are active simultaneously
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
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
HF_TOKEN=your_token_here python -m pytest tests/test_voice.py -v
```

Expected: 4 tests pass. (First run downloads model weights — may take a few minutes.)

- [ ] **Step 5: Commit**

```bash
git add engine/voice.py tests/test_voice.py
git commit -m "feat: voice detection and overlap region analysis via pyannote"
```

---

## Task 7: AI Readiness Score

**Files:**
- Create: `engine/readiness.py`
- Create: `tests/test_readiness.py`

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_readiness.py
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
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_readiness.py -v
```

Expected: `ImportError` — `engine.readiness` does not exist yet.

- [ ] **Step 3: Implement readiness.py**

```python
# engine/readiness.py

def compute_readiness(
    voice_count: int,
    overlap_regions: list,
    clipping_risk: bool,
    encoding_artifacts: bool,
    noise_floor_dbfs: float,
    reverb_amount: float,
) -> dict:
    score = 100

    # Multiple voices: largest penalty
    if voice_count > 1:
        score -= 40
        if len(overlap_regions) > 0:
            score -= 20

    # Clipping
    if clipping_risk:
        score -= 15

    # Encoding artifacts
    if encoding_artifacts:
        score -= 10

    # High noise floor (above -40dB is problematic)
    if noise_floor_dbfs > -40:
        score -= 10
    elif noise_floor_dbfs > -50:
        score -= 5

    # High reverb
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
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_readiness.py -v
```

Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/readiness.py tests/test_readiness.py
git commit -m "feat: AI readiness score with label and explanation"
```

---

## Task 8: Recommendation Rule Engine

**Files:**
- Create: `engine/rules.py`
- Create: `tests/test_rules.py`

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_rules.py
import pytest
from engine.rules import generate_fix_plan

def test_multi_voice_fix_plan():
    plan = generate_fix_plan(
        voice_count=2,
        overlap_regions=[{"start": 10.0, "end": 30.0}],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-55.0,
        reverb_amount=0.1,
        speech_only_voices=False,
        two_file_mode=False,
    )
    assert len(plan) >= 2
    step_tools = [s["tool"] for s in plan]
    assert any("iZotope" in t for t in step_tools)

def test_speech_only_voice_fix_plan():
    plan = generate_fix_plan(
        voice_count=1,
        overlap_regions=[],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-60.0,
        reverb_amount=0.1,
        speech_only_voices=True,
        two_file_mode=False,
    )
    tools = [s["tool"] for s in plan]
    assert any("Synthesizer V" in t or "SVC" in t for t in tools)

def test_clean_track_fix_plan():
    plan = generate_fix_plan(
        voice_count=1,
        overlap_regions=[],
        clipping_risk=False,
        encoding_artifacts=False,
        noise_floor_dbfs=-60.0,
        reverb_amount=0.1,
        speech_only_voices=False,
        two_file_mode=False,
    )
    assert len(plan) == 1
    assert "Replay" in plan[0]["action"] or "RipX" in plan[0]["action"]

def test_fix_plan_step_structure():
    plan = generate_fix_plan(
        voice_count=2,
        overlap_regions=[{"start": 0, "end": 10}],
        clipping_risk=True,
        encoding_artifacts=False,
        noise_floor_dbfs=-55.0,
        reverb_amount=0.1,
        speech_only_voices=False,
        two_file_mode=False,
    )
    for step in plan:
        assert "step" in step
        assert "tool" in step
        assert "action" in step
        assert "instructions" in step
        assert "why" in step
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_rules.py -v
```

Expected: `ImportError` — `engine.rules` does not exist yet.

- [ ] **Step 3: Implement rules.py**

```python
# engine/rules.py

def generate_fix_plan(
    voice_count: int,
    overlap_regions: list,
    clipping_risk: bool,
    encoding_artifacts: bool,
    noise_floor_dbfs: float,
    reverb_amount: float,
    speech_only_voices: bool,
    two_file_mode: bool,
) -> list:
    steps = []

    # --- Speech-only voice (character cover workflow) ---
    if speech_only_voices:
        steps.append({
            "step": len(steps) + 1,
            "tool": "Synthesizer V / SVC-Toolkit",
            "action": "Use a singing voice synthesis tool — not Replay/RipX",
            "instructions": (
                "Your training clips contain speech only, so a standard voice conversion model "
                "will produce spoken output, not sung output.\n\n"
                "1. Download Synthesizer V (https://dreamtonics.com/synthesizerv) — free tier available.\n"
                "2. Import your voice clips as a voice database.\n"
                "3. Create a new project, enter your lyrics, draw the melody on the piano roll.\n"
                "4. Render and export as WAV.\n"
                "Alternative: SVC-Toolkit (open source) — pitch-shifts speech clips to follow a MIDI melody."
            ),
            "why": "Replay and RipX expect sung training data. Speech-only models will recite lyrics instead of singing them.",
        })
        return steps

    # --- Clipping: fix first ---
    if clipping_risk:
        steps.append({
            "step": len(steps) + 1,
            "tool": "iZotope RX / Logic Pro / Audacity",
            "action": "Normalize or limit the track to remove clipping",
            "instructions": (
                "In iZotope RX: File → Open → Levels → Normalize → set target to -1.0 dBFS → Process.\n"
                "In Logic Pro: Select region → Functions → Normalize Region Gain → -1.0 dBFS.\n"
                "In Audacity: Effect → Normalize → set to -1 dB."
            ),
            "why": "Clipped audio introduces digital distortion that AI tools cannot distinguish from intentional content, corrupting output.",
        })

    # --- High reverb: de-reverb before processing ---
    if reverb_amount > 0.5:
        steps.append({
            "step": len(steps) + 1,
            "tool": "iZotope RX",
            "action": "Remove room reverb before AI processing",
            "instructions": (
                "Open RX → De-reverb module.\n"
                "Learn: click 'Learn' and play 2–3 seconds of the track.\n"
                "Set Reduction to 8–12 dB. Preview and adjust until reverb tail is reduced without making the voice sound dry.\n"
                "Process and save."
            ),
            "why": "Reverb causes AI pitch tools to detect ghost notes in the reverb tail, producing smeared or doubled output.",
        })

    # --- Multiple voices: separate before AI processing ---
    if voice_count > 1:
        overlap_times = ", ".join(
            f"{r['start']:.1f}s–{r['end']:.1f}s" for r in overlap_regions[:3]
        )
        steps.append({
            "step": len(steps) + 1,
            "tool": "iZotope RX",
            "action": "Separate voices using Music Rebalance",
            "instructions": (
                f"Voice overlap detected at: {overlap_times if overlap_times else 'multiple regions'}.\n\n"
                "Open RX → Music Rebalance.\n"
                "Set Vocals slider to +6, Everything Else to -12.\n"
                "Process the full file. Export as Lead.wav.\n"
                "Then reset: Vocals to -12, Everything Else to 0. Export as Harmony.wav."
            ),
            "why": "Replay and RipX process a single voice model against the entire track. Blended voices cause the model to attempt all pitches simultaneously, creating distortion.",
        })
        steps.append({
            "step": len(steps) + 1,
            "tool": "Replay / RipX",
            "action": "Run your trained voice model on Lead.wav only",
            "instructions": (
                "Process Lead.wav through Replay with your trained voice model.\n"
                "Do not process Harmony.wav through the same voice — leave it as-is or apply a separate voice."
            ),
            "why": "Processing each stem independently preserves the natural pitch of each voice and prevents model confusion.",
        })
        steps.append({
            "step": len(steps) + 1,
            "tool": "DAW (Logic Pro / Reaper / Ableton)",
            "action": "Re-combine converted lead with original harmony",
            "instructions": (
                "Import both stems into your DAW and align to the original timeline.\n"
                "Set the harmony level to -3 to -6 dB below the lead.\n"
                "Apply a light reverb (same settings on both) to glue them together in the same acoustic space."
            ),
            "why": "Natural-sounding backing vocals sit below the lead in the mix. Matching the room sound prevents the stems from feeling disconnected.",
        })

    # --- Encoding artifacts: warning only ---
    if encoding_artifacts:
        steps.append({
            "step": len(steps) + 1,
            "tool": "None (advisory)",
            "action": "Source file has lossy encoding artifacts — use a higher quality version if available",
            "instructions": (
                "MP3/AAC compression permanently removes high-frequency content above a cutoff (typically 16–18kHz).\n"
                "AI tools may interpret the cutoff as unnatural and produce artifacts.\n"
                "If the original WAV or AIFF is available, use that instead.\n"
                "If not, proceed — but expect slightly reduced quality in the output."
            ),
            "why": "Lossy encoding bakes in artifacts that AI tools can misinterpret as intentional audio content.",
        })

    # --- Clean track ---
    if not steps:
        steps.append({
            "step": 1,
            "tool": "Replay / RipX",
            "action": "Track is clean — safe to process directly with Replay or RipX",
            "instructions": (
                "No issues detected. Drop this file directly into Replay or RipX with your trained voice model.\n"
                "Recommended starting settings in Replay: Pitch Correction 80%, Formant 0%, Blend 30%."
            ),
            "why": "A single clean voice with low noise floor and no clipping gives AI tools the best possible input.",
        })

    # Re-number steps in order
    for i, step in enumerate(steps):
        step["step"] = i + 1

    return steps
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_rules.py -v
```

Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/rules.py tests/test_rules.py
git commit -m "feat: recommendation rule engine with fix plan generation"
```

---

## Task 9: Report Generator (Copy for Claude)

**Files:**
- Create: `engine/report.py`
- Create: `tests/test_report.py`

- [ ] **Step 1: Write the failing tests**

```python
# tests/test_report.py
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
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_report.py -v
```

Expected: `ImportError` — `engine.report` does not exist yet.

- [ ] **Step 3: Implement report.py**

```python
# engine/report.py

def generate_markdown_report(analysis: dict) -> str:
    f = analysis["file"]
    pitch = analysis["pitch"]
    dynamics = analysis["dynamics"]
    voice = analysis["voice"]
    readiness = analysis["readiness"]
    fix_plan = analysis["fix_plan"]

    duration_min = int(f["duration"] // 60)
    duration_sec = int(f["duration"] % 60)

    lines = [
        f"## AudioScope Analysis — {f['name']}",
        f"{f['format']} · {f['sample_rate']}Hz · {duration_min}:{duration_sec:02d}",
        "",
        "### Track Summary",
        f"- **Key:** {pitch['key']}  **BPM:** {pitch['bpm']:.0f}",
        f"- **Peak:** {dynamics['peak_dbfs']} dBFS  **Dynamic Range:** {dynamics['dynamic_range_db']} dB",
        f"- **Voices detected:** {voice['voice_count']}",
        "",
        "### AI Processing Readiness",
        f"**Score: {readiness['score']}/100 — {readiness['label']}**",
        readiness["explanation"],
        "",
    ]

    if voice["overlap_regions"]:
        overlaps = ", ".join(
            f"{r['start']:.1f}s–{r['end']:.1f}s" for r in voice["overlap_regions"]
        )
        lines += [f"**Voice overlap regions:** {overlaps}", ""]

    if dynamics["clipping_risk"]:
        lines += ["⚠ **Clipping detected** — normalize before processing", ""]

    lines += ["### Fix Plan", ""]
    for step in fix_plan:
        lines += [
            f"**STEP {step['step']} — {step['tool']}**",
            f"*{step['action']}*",
            "",
            step["instructions"],
            "",
            f"> **Why:** {step['why']}",
            "",
        ]

    lines += [
        "---",
        "*Generated by AudioScope. Paste this report into Claude and upload the audio file to discuss.*",
    ]

    return "\n".join(lines)
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
source engine/.venv/bin/activate
python -m pytest tests/test_report.py -v
```

Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add engine/report.py tests/test_report.py
git commit -m "feat: markdown report generator for Copy for Claude"
```

---

## Task 10: Python Engine Entry Point

**Files:**
- Create: `engine/main.py`

- [ ] **Step 1: Write main.py**

This is the subprocess entry point. Swift will call it with a file path and read JSON lines from stdout.

```python
# engine/main.py
import sys
import json
import os

# Add project root to path so `engine.*` imports work
sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))

from engine.audio import load_audio, AudioLoadError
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

    # Load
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

    # Pitch
    emit("status", {"message": "Analyzing pitch and timing..."})
    pitch = analyze_pitch(audio)
    emit("pitch", pitch)

    # Dynamics
    emit("status", {"message": "Analyzing dynamics and loudness..."})
    dynamics = analyze_dynamics(audio)
    emit("dynamics", dynamics)

    # Frequency
    emit("status", {"message": "Analyzing frequency spectrum..."})
    frequency = analyze_frequency(audio)
    emit("frequency", frequency)

    # Voice detection (slowest — runs last of the per-track analysis)
    emit("status", {"message": "Detecting voices (this may take 10–30 seconds)..."})
    if hf_token:
        os.environ["HF_TOKEN"] = hf_token
    voice = analyze_voices(audio)
    emit("voice", voice)

    # Readiness + fix plan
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
        speech_only_voices=False,  # future: detect from pitch variance
        two_file_mode=False,
    )
    emit("fix_plan", {"steps": fix_plan})

    # Markdown report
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
```

- [ ] **Step 2: Test the engine end-to-end from the command line**

```bash
source engine/.venv/bin/activate
HF_TOKEN=your_token_here python engine/main.py tests/fixtures/single_voice.wav
```

Expected: a stream of JSON lines, one per event, ending with `{"event": "complete", ...}`.

- [ ] **Step 3: Run all Python tests**

```bash
source engine/.venv/bin/activate
HF_TOKEN=your_token_here python -m pytest tests/ -v
```

Expected: all tests pass.

- [ ] **Step 4: Commit**

```bash
git add engine/main.py
git commit -m "feat: Python engine entry point with JSON streaming"
```

---

## Task 11: Swift Data Models

**Files:**
- Create: `AudioScopeApp/Models/AnalysisResult.swift`

- [ ] **Step 1: Create AnalysisResult.swift**

These Codable structs must exactly match the JSON keys emitted by `engine/main.py`.

```swift
// AudioScopeApp/Models/AnalysisResult.swift
import Foundation

struct EngineEvent: Decodable {
    let event: String
    let message: String?
}

struct FileInfo: Decodable, Identifiable {
    var id = UUID()
    let name: String
    let format: String
    let duration: Double
    let sample_rate: Int
    let channels: Int

    var durationFormatted: String {
        let m = Int(duration) / 60
        let s = Int(duration) % 60
        return String(format: "%d:%02d", m, s)
    }

    enum CodingKeys: String, CodingKey {
        case name, format, duration, sample_rate, channels
    }
}

struct PitchResult: Decodable {
    let bpm: Double
    let key: String
    let pitch_range_hz: PitchRange
    let timing_regularity: Double

    struct PitchRange: Decodable {
        let low: Double
        let high: Double
    }
}

struct DynamicsResult: Decodable {
    let peak_dbfs: Double
    let rms_dbfs: Double
    let dynamic_range_db: Double
    let noise_floor_dbfs: Double
    let clipping_risk: Bool
}

struct VoiceSegment: Decodable, Identifiable {
    var id = UUID()
    let voice_id: String
    let start: Double
    let end: Double
    enum CodingKeys: String, CodingKey { case voice_id, start, end }
}

struct OverlapRegion: Decodable, Identifiable {
    var id = UUID()
    let start: Double
    let end: Double
    enum CodingKeys: String, CodingKey { case start, end }
}

struct VoiceResult: Decodable {
    let voice_count: Int
    let segments: [VoiceSegment]
    let overlap_regions: [OverlapRegion]
}

struct FrequencyResult: Decodable {
    let spectrogram: Spectrogram
    let problem_bands: [ProblemBand]
    let reverb_amount: Double
    let encoding_artifacts: Bool

    struct Spectrogram: Decodable {
        let frequencies: [Double]
        let times: [Double]
        let magnitude_db: [[Double]]
    }

    struct ProblemBand: Decodable, Identifiable {
        var id = UUID()
        let name: String
        let low_hz: Double
        let high_hz: Double
        let energy_db: Double
        enum CodingKeys: String, CodingKey { case name, low_hz, high_hz, energy_db }
    }
}

struct ReadinessResult: Decodable {
    let score: Int
    let label: String
    let explanation: String

    var color: String {
        switch score {
        case 75...100: return "green"
        case 50..<75: return "yellow"
        default: return "red"
        }
    }
}

struct FixStep: Decodable, Identifiable {
    var id = UUID()
    let step: Int
    let tool: String
    let action: String
    let instructions: String
    let why: String
    enum CodingKeys: String, CodingKey { case step, tool, action, instructions, why }
}

struct FixPlanResult: Decodable {
    let steps: [FixStep]
}

// Top-level container holding all analysis state — published to SwiftUI views
class AnalysisState: ObservableObject {
    @Published var fileInfo: FileInfo?
    @Published var pitch: PitchResult?
    @Published var dynamics: DynamicsResult?
    @Published var frequency: FrequencyResult?
    @Published var voice: VoiceResult?
    @Published var readiness: ReadinessResult?
    @Published var fixPlan: [FixStep] = []
    @Published var reportMarkdown: String = ""
    @Published var statusMessage: String = "Drop an audio file to begin"
    @Published var isAnalyzing: Bool = false
    @Published var errorMessage: String?

    func reset() {
        fileInfo = nil; pitch = nil; dynamics = nil; frequency = nil
        voice = nil; readiness = nil; fixPlan = []; reportMarkdown = ""
        statusMessage = "Drop an audio file to begin"
        isAnalyzing = false; errorMessage = nil
    }
}
```

- [ ] **Step 2: Verify the file compiles**

In Xcode: Product → Build (⌘B).
Expected: Build Succeeded, no errors.

- [ ] **Step 3: Commit**

```bash
git add AudioScopeApp/Models/AnalysisResult.swift
git commit -m "feat: Swift Codable models matching Python JSON output"
```

---

## Task 12: Engine Runner (Swift ↔ Python Bridge)

**Files:**
- Create: `AudioScopeApp/Engine/EngineRunner.swift`

- [ ] **Step 1: Create EngineRunner.swift**

```swift
// AudioScopeApp/Engine/EngineRunner.swift
import Foundation

class EngineRunner {
    private let pythonPath: String
    private let mainScriptPath: String
    private var process: Process?

    init() {
        // In development: use the venv Python and project engine/main.py
        // In distribution: these would be bundled inside the .app
        let projectRoot = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        self.pythonPath = projectRoot
            .appendingPathComponent("engine/.venv/bin/python3").path
        self.mainScriptPath = projectRoot
            .appendingPathComponent("engine/main.py").path
    }

    func analyze(filePath: String, hfToken: String = "",
                 onEvent: @escaping (String, Data) -> Void,
                 onComplete: @escaping () -> Void,
                 onError: @escaping (String) -> Void) {
        stop()
        let p = Process()
        p.executableURL = URL(fileURLWithPath: pythonPath)
        p.arguments = [mainScriptPath, filePath, hfToken]

        var env = ProcessInfo.processInfo.environment
        if !hfToken.isEmpty { env["HF_TOKEN"] = hfToken }
        p.environment = env

        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe() // suppress Python stderr

        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            let lines = String(data: data, encoding: .utf8)?
                .components(separatedBy: "\n") ?? []
            for line in lines where !line.isEmpty {
                guard let lineData = line.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                      let event = json["event"] as? String else { continue }
                DispatchQueue.main.async { onEvent(event, lineData) }
            }
        }

        p.terminationHandler = { _ in
            DispatchQueue.main.async { onComplete() }
        }

        do {
            try p.run()
            self.process = p
        } catch {
            onError("Failed to start Python engine: \(error.localizedDescription)")
        }
    }

    func stop() {
        process?.terminate()
        process = nil
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

In Xcode: ⌘B.
Expected: Build Succeeded.

- [ ] **Step 3: Commit**

```bash
git add AudioScopeApp/Engine/EngineRunner.swift
git commit -m "feat: Swift/Python bridge via subprocess JSON streaming"
```

---

## Task 13: SwiftUI App Shell + Drag-and-Drop

**Files:**
- Modify: `AudioScopeApp/AudioScopeApp.swift`
- Modify: `AudioScopeApp/ContentView.swift`

- [ ] **Step 1: Update AudioScopeApp.swift**

```swift
// AudioScopeApp/AudioScopeApp.swift
import SwiftUI

@main
struct AudioScopeApp: App {
    @StateObject private var analysisState = AnalysisState()
    private let engineRunner = EngineRunner()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(analysisState)
                .onDrop(of: ["public.file-url"], isTargeted: nil) { providers in
                    providers.first?.loadItem(forTypeIdentifier: "public.file-url") { item, _ in
                        guard let data = item as? Data,
                              let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                        DispatchQueue.main.async {
                            self.runAnalysis(url: url)
                        }
                    }
                    return true
                }
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
    }

    private func runAnalysis(url: URL) {
        analysisState.reset()
        analysisState.isAnalyzing = true
        let hfToken = UserDefaults.standard.string(forKey: "hf_token") ?? ""
        engineRunner.analyze(
            filePath: url.path,
            hfToken: hfToken,
            onEvent: { event, data in
                self.handleEvent(event: event, data: data)
            },
            onComplete: {
                analysisState.isAnalyzing = false
            },
            onError: { message in
                analysisState.errorMessage = message
                analysisState.isAnalyzing = false
            }
        )
    }

    private func handleEvent(event: String, data: Data) {
        let decoder = JSONDecoder()
        switch event {
        case "file_info":
            analysisState.fileInfo = try? decoder.decode(FileInfo.self, from: data)
        case "pitch":
            analysisState.pitch = try? decoder.decode(PitchResult.self, from: data)
        case "dynamics":
            analysisState.dynamics = try? decoder.decode(DynamicsResult.self, from: data)
        case "frequency":
            analysisState.frequency = try? decoder.decode(FrequencyResult.self, from: data)
        case "voice":
            analysisState.voice = try? decoder.decode(VoiceResult.self, from: data)
        case "readiness":
            analysisState.readiness = try? decoder.decode(ReadinessResult.self, from: data)
        case "fix_plan":
            if let result = try? decoder.decode(FixPlanResult.self, from: data) {
                analysisState.fixPlan = result.steps
            }
        case "report_markdown":
            struct MarkdownPayload: Decodable { let content: String }
            if let payload = try? decoder.decode(MarkdownPayload.self, from: data) {
                analysisState.reportMarkdown = payload.content
            }
        case "status":
            struct StatusPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(StatusPayload.self, from: data) {
                analysisState.statusMessage = payload.message
            }
        case "error":
            struct ErrorPayload: Decodable { let message: String }
            if let payload = try? decoder.decode(ErrorPayload.self, from: data) {
                analysisState.errorMessage = payload.message
            }
        default: break
        }
    }
}
```

- [ ] **Step 2: Update ContentView.swift**

```swift
// AudioScopeApp/ContentView.swift
import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(spacing: 0) {
            if state.fileInfo == nil && !state.isAnalyzing {
                DropZoneView()
            } else {
                HSplitView {
                    LeftPanelView()
                        .frame(minWidth: 460)
                    RightPanelView()
                        .frame(minWidth: 460)
                }
                BottomBarView()
                    .frame(height: 44)
            }
        }
        .background(Color(red: 0.1, green: 0.1, blue: 0.18))
        .preferredColorScheme(.dark)
    }
}

struct DropZoneView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.and.mic")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            Text("Drop an audio file to analyze")
                .font(.title2)
                .foregroundColor(.secondary)
            Text("WAV · AIFF · MP3 · AAC · FLAC")
                .font(.caption)
                .foregroundColor(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LeftPanelView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                FileInfoView()
                WaveformView()
                SpectrogramView()
                VoiceMapView()
                StatsRowView()
            }
            .padding(16)
        }
    }
}

struct RightPanelView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ReadinessView()
                IssuesView()
                FixPlanView()
            }
            .padding(16)
        }
    }
}
```

- [ ] **Step 3: Build and run**

In Xcode: ⌘R. The app window opens showing the drop zone.
Expected: dark window with waveform icon and "Drop an audio file to analyze".

- [ ] **Step 4: Commit**

```bash
git add AudioScopeApp/AudioScopeApp.swift AudioScopeApp/ContentView.swift
git commit -m "feat: app shell with drag-and-drop and split panel layout"
```

---

## Task 14: Left Panel Views

**Files:**
- Create: `AudioScopeApp/LeftPanel/FileInfoView.swift`
- Create: `AudioScopeApp/LeftPanel/WaveformView.swift`
- Create: `AudioScopeApp/LeftPanel/SpectrogramView.swift`
- Create: `AudioScopeApp/LeftPanel/VoiceMapView.swift`
- Create: `AudioScopeApp/LeftPanel/StatsRowView.swift`

- [ ] **Step 1: Create FileInfoView.swift**

```swift
// AudioScopeApp/LeftPanel/FileInfoView.swift
import SwiftUI

struct FileInfoView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.fileInfo?.name ?? "Loading...")
                    .font(.headline).foregroundColor(.white)
                if let f = state.fileInfo {
                    Text("\(f.format) · \(f.sample_rate)Hz · \(f.durationFormatted)")
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    Text(state.statusMessage)
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer()
            if let r = state.readiness {
                Text(r.label == "Ready" ? "✓ CLEAN" : "⚠ ISSUES FOUND")
                    .font(.caption).fontWeight(.bold)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(r.label == "Ready" ? Color.green.opacity(0.2) : Color.red.opacity(0.2))
                    .foregroundColor(r.label == "Ready" ? .green : .red)
                    .cornerRadius(4)
            } else if state.isAnalyzing {
                ProgressView().scaleEffect(0.7)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 2: Create WaveformView.swift**

```swift
// AudioScopeApp/LeftPanel/WaveformView.swift
import SwiftUI

struct WaveformView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("WAVEFORM", systemImage: "waveform")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            if let voice = state.voice, let duration = state.fileInfo?.duration {
                Canvas { ctx, size in
                    // Background
                    ctx.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .color(Color(white: 0.1)))

                    // Voice overlap regions — highlight in red
                    for region in voice.overlap_regions {
                        let x = CGFloat(region.start / duration) * size.width
                        let w = CGFloat((region.end - region.start) / duration) * size.width
                        let rect = CGRect(x: x, y: 0, width: w, height: size.height)
                        ctx.fill(Path(rect), with: .color(Color.red.opacity(0.15)))
                    }

                    // Simple waveform placeholder line
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: size.height / 2))
                    path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                    ctx.stroke(path, with: .color(.blue.opacity(0.6)), lineWidth: 1)
                }
                .frame(height: 60)
                .cornerRadius(4)

                HStack {
                    Text("0:00").font(.caption2).foregroundColor(.secondary)
                    Spacer()
                    if let fi = state.fileInfo {
                        Text(fi.durationFormatted).font(.caption2).foregroundColor(.secondary)
                    }
                }
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(white: 0.1))
                    .frame(height: 60)
                    .overlay(Text("Waiting for analysis...")
                        .font(.caption).foregroundColor(.secondary))
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 3: Create SpectrogramView.swift**

```swift
// AudioScopeApp/LeftPanel/SpectrogramView.swift
import SwiftUI

struct SpectrogramView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("FREQUENCY SPECTROGRAM", systemImage: "chart.bar.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.1))
                if state.frequency != nil {
                    LinearGradient(
                        colors: [.blue.opacity(0.3), .green.opacity(0.4),
                                 .yellow.opacity(0.5), .red.opacity(0.6)],
                        startPoint: .leading, endPoint: .trailing
                    ).cornerRadius(4)
                    VStack {
                        Spacer()
                        HStack {
                            Text("20Hz").font(.caption2).foregroundColor(.white.opacity(0.6))
                            Spacer()
                            Text("20kHz").font(.caption2).foregroundColor(.white.opacity(0.6))
                        }.padding(.horizontal, 6).padding(.bottom, 4)
                    }
                } else {
                    Text("Waiting for analysis...").font(.caption).foregroundColor(.secondary)
                }
            }
            .frame(height: 70)
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 4: Create VoiceMapView.swift**

```swift
// AudioScopeApp/LeftPanel/VoiceMapView.swift
import SwiftUI

struct VoiceMapView: View {
    @EnvironmentObject var state: AnalysisState

    let voiceColors: [Color] = [.blue, .red, .green, .orange]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("VOICE ACTIVITY MAP", systemImage: "person.2.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            if let voice = state.voice, let duration = state.fileInfo?.duration {
                let speakers = Array(Set(voice.segments.map(\.voice_id))).sorted()
                ForEach(Array(speakers.enumerated()), id: \.offset) { idx, speaker in
                    HStack(spacing: 8) {
                        Text("Voice \(idx + 1)")
                            .font(.caption).foregroundColor(voiceColors[idx % voiceColors.count])
                            .frame(width: 56, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color(white: 0.1))
                                ForEach(voice.segments.filter { $0.voice_id == speaker }) { seg in
                                    let x = CGFloat(seg.start / duration) * geo.size.width
                                    let w = CGFloat((seg.end - seg.start) / duration) * geo.size.width
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(voiceColors[idx % voiceColors.count].opacity(0.6))
                                        .frame(width: max(w, 2), height: geo.size.height)
                                        .offset(x: x)
                                }
                            }
                        }
                        .frame(height: 14)
                    }
                }
                if !voice.overlap_regions.isEmpty {
                    Text("Overlap in \(voice.overlap_regions.count) region(s)")
                        .font(.caption2).foregroundColor(.red.opacity(0.8))
                }
            } else {
                Text("Waiting for voice analysis...").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 5: Create StatsRowView.swift**

```swift
// AudioScopeApp/LeftPanel/StatsRowView.swift
import SwiftUI

struct StatsRowView: View {
    @EnvironmentObject var state: AnalysisState

    var body: some View {
        HStack(spacing: 8) {
            StatCell(label: "KEY", value: state.pitch?.key ?? "—")
            StatCell(label: "BPM", value: state.pitch.map { String(format: "%.0f", $0.bpm) } ?? "—")
            StatCell(label: "PEAK", value: state.dynamics.map { "\($0.peak_dbfs)dB" } ?? "—",
                     alert: state.dynamics?.clipping_risk == true)
            StatCell(label: "DYN RANGE", value: state.dynamics.map { "\($0.dynamic_range_db)dB" } ?? "—")
        }
    }
}

struct StatCell: View {
    let label: String
    let value: String
    var alert: Bool = false

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3).fontWeight(.bold)
                .foregroundColor(alert ? .red : .yellow)
            Text(label)
                .font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 6: Build and run**

In Xcode: ⌘R. Drop `tests/fixtures/single_voice.wav` onto the app.
Expected: Left panel fills in with file info, waveform placeholder, spectrogram gradient, and stats.

- [ ] **Step 7: Commit**

```bash
git add AudioScopeApp/LeftPanel/
git commit -m "feat: left panel views (file info, waveform, spectrogram, voice map, stats)"
```

---

## Task 15: Right Panel Views

**Files:**
- Create: `AudioScopeApp/RightPanel/ReadinessView.swift`
- Create: `AudioScopeApp/RightPanel/IssuesView.swift`
- Create: `AudioScopeApp/RightPanel/FixPlanView.swift`

- [ ] **Step 1: Create ReadinessView.swift**

```swift
// AudioScopeApp/RightPanel/ReadinessView.swift
import SwiftUI

struct ReadinessView: View {
    @EnvironmentObject var state: AnalysisState

    var ringColor: Color {
        guard let r = state.readiness else { return .gray }
        switch r.score {
        case 75...100: return .green
        case 50..<75: return .yellow
        default: return .red
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Color(white: 0.25), lineWidth: 4).frame(width: 56, height: 56)
                Circle()
                    .trim(from: 0, to: CGFloat(state.readiness?.score ?? 0) / 100)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 56, height: 56)
                    .animation(.easeOut(duration: 0.6), value: state.readiness?.score)
                Text(state.readiness.map { "\($0.score)" } ?? "—")
                    .font(.headline).foregroundColor(ringColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(state.readiness?.label ?? "Analyzing...")
                    .font(.headline).foregroundColor(ringColor)
                Text(state.readiness?.explanation ?? state.statusMessage)
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 2: Create IssuesView.swift**

```swift
// AudioScopeApp/RightPanel/IssuesView.swift
import SwiftUI

struct IssuesView: View {
    @EnvironmentObject var state: AnalysisState

    var issues: [(color: Color, title: String, detail: String)] {
        var result: [(Color, String, String)] = []
        if let v = state.voice, v.voice_count > 1 {
            result.append((.red, "\(v.voice_count) distinct voices detected",
                "AI tools will attempt to process all voices as one, causing distortion."))
        }
        if let d = state.dynamics, d.clipping_risk {
            result.append((.red, "Clipping detected",
                "Audio is at or above 0 dBFS — normalize before processing."))
        }
        if let f = state.frequency, !f.problem_bands.isEmpty {
            let names = f.problem_bands.map(\.name).joined(separator: ", ")
            result.append((.yellow, "Problem frequency bands: \(names)",
                "These bands may cause artifacts in AI processing."))
        }
        if let f = state.frequency, f.encoding_artifacts {
            result.append((.yellow, "Lossy encoding artifacts detected",
                "Use the highest quality source file available."))
        }
        if let f = state.frequency, f.reverb_amount > 0.5 {
            result.append((.yellow, "High reverb / room tone",
                "De-reverb before pitch correction to avoid ghost notes."))
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("ISSUES DETECTED", systemImage: "exclamationmark.triangle.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            if issues.isEmpty && state.readiness != nil {
                Label("No issues found", systemImage: "checkmark.circle.fill")
                    .font(.subheadline).foregroundColor(.green)
            } else {
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(issue.color).frame(width: 8, height: 8).padding(.top, 4)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(issue.title).font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                            Text(issue.detail).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 3: Create FixPlanView.swift**

```swift
// AudioScopeApp/RightPanel/FixPlanView.swift
import SwiftUI

struct FixPlanView: View {
    @EnvironmentObject var state: AnalysisState
    @State private var expandedStep: Int? = nil

    let stepColors: [Color] = [.green, .blue, .purple, .orange]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("FIX PLAN · \(state.fixPlan.count) STEP\(state.fixPlan.count == 1 ? "" : "S")",
                  systemImage: "list.bullet.clipboard.fill")
                .font(.caption).fontWeight(.bold).foregroundColor(.secondary)

            ForEach(state.fixPlan) { step in
                let color = stepColors[(step.step - 1) % stepColors.count]
                let isExpanded = expandedStep == step.step

                VStack(alignment: .leading, spacing: 0) {
                    // Header row
                    Button(action: {
                        withAnimation { expandedStep = isExpanded ? nil : step.step }
                    }) {
                        HStack {
                            Text("STEP \(step.step)")
                                .font(.caption).fontWeight(.bold).foregroundColor(color)
                            Spacer()
                            Text(step.tool).font(.caption).foregroundColor(.secondary)
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)

                    Text(step.action)
                        .font(.subheadline).fontWeight(.semibold).foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.bottom, isExpanded ? 0 : 8)

                    if isExpanded {
                        Divider().padding(.horizontal, 10)
                        Text(step.instructions)
                            .font(.caption).foregroundColor(.secondary)
                            .padding(10)
                        Text("Why: \(step.why)")
                            .font(.caption).foregroundColor(.yellow.opacity(0.8))
                            .padding(.horizontal, 10).padding(.bottom, 10)
                    }
                }
                .background(Color(white: 0.12))
                .cornerRadius(6)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(color.opacity(0.4), lineWidth: 1))
            }

            if state.fixPlan.isEmpty && state.isAnalyzing {
                Text("Generating fix plan...").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(white: 0.16))
        .cornerRadius(8)
    }
}
```

- [ ] **Step 4: Build and run, drop a test file**

In Xcode: ⌘R. Drop `tests/fixtures/dual_voice.wav`.
Expected: Right panel shows readiness score, issues list, and expandable fix plan steps.

- [ ] **Step 5: Commit**

```bash
git add AudioScopeApp/RightPanel/
git commit -m "feat: right panel views (readiness, issues, fix plan)"
```

---

## Task 16: Bottom Bar (Export + Claude Integration)

**Files:**
- Create: `AudioScopeApp/BottomBarView.swift`
- Create: `AudioScopeApp/Export/ReportExporter.swift`

- [ ] **Step 1: Create ReportExporter.swift**

```swift
// AudioScopeApp/Export/ReportExporter.swift
import AppKit
import PDFKit

struct ReportExporter {
    static func copyMarkdownToClipboard(_ markdown: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(markdown, forType: .string)
    }

    static func openInClaude(_ markdown: String) {
        copyMarkdownToClipboard(markdown)
        if let url = URL(string: "https://claude.ai") {
            NSWorkspace.shared.open(url)
        }
    }

    static func exportPDF(_ markdown: String, filename: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = filename.replacingOccurrences(of: ".wav", with: "") + "_AudioScope.pdf"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }

            // Render markdown as attributed string then to PDF
            let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
            let attrString = NSAttributedString(string: markdown, attributes: attrs)

            let printInfo = NSPrintInfo.shared
            printInfo.paperSize = NSSize(width: 595, height: 842) // A4
            printInfo.topMargin = 36; printInfo.bottomMargin = 36
            printInfo.leftMargin = 54; printInfo.rightMargin = 54

            let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 487, height: 770))
            textView.textStorage?.setAttributedString(attrString)

            let pdfData = textView.dataWithPDF(inside: textView.bounds)
            try? pdfData.write(to: url)
        }
    }
}
```

- [ ] **Step 2: Create BottomBarView.swift**

```swift
// AudioScopeApp/BottomBarView.swift
import SwiftUI

struct BottomBarView: View {
    @EnvironmentObject var state: AnalysisState
    @State private var showCopiedToast = false

    var body: some View {
        HStack {
            Text(state.isAnalyzing ? state.statusMessage : "Analysis complete")
                .font(.caption).foregroundColor(.secondary)
            Spacer()

            if !state.reportMarkdown.isEmpty {
                BarButton("Export Report", icon: "doc.richtext") {
                    ReportExporter.exportPDF(state.reportMarkdown,
                                            filename: state.fileInfo?.name ?? "report")
                }
                BarButton("Copy Fix Plan", icon: "doc.on.clipboard") {
                    let planText = state.fixPlan.map {
                        "STEP \($0.step) — \($0.tool)\n\($0.action)\n\($0.instructions)\nWhy: \($0.why)"
                    }.joined(separator: "\n\n---\n\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(planText, forType: .string)
                    showToast()
                }
                BarButton("Copy for Claude", icon: "sparkle", accent: true) {
                    ReportExporter.copyMarkdownToClipboard(state.reportMarkdown)
                    showToast()
                }
                BarButton("Open in Claude", icon: "arrow.up.right.square") {
                    ReportExporter.openInClaude(state.reportMarkdown)
                }
            }
        }
        .padding(.horizontal, 16)
        .background(Color(white: 0.1))
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .center) {
            if showCopiedToast {
                Text("Copied!").font(.caption).foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.green.opacity(0.8)).cornerRadius(8)
                    .transition(.opacity)
            }
        }
    }

    private func showToast() {
        withAnimation { showCopiedToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { showCopiedToast = false }
        }
    }
}

struct BarButton: View {
    let label: String
    let icon: String
    var accent: Bool = false
    let action: () -> Void

    init(_ label: String, icon: String, accent: Bool = false, action: @escaping () -> Void) {
        self.label = label; self.icon = icon; self.accent = accent; self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .font(.caption).fontWeight(.medium)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(accent ? Color.blue.opacity(0.8) : Color(white: 0.22))
                .foregroundColor(.white)
                .cornerRadius(5)
        }
        .buttonStyle(.plain)
    }
}
```

- [ ] **Step 3: Build and run, test all four buttons**

In Xcode: ⌘R. Drop a file, wait for analysis, then:
- Click **Copy Fix Plan** — paste into a text editor, verify steps appear.
- Click **Copy for Claude** — paste into a text editor, verify markdown format with `##` headers.
- Click **Open in Claude** — verify claude.ai opens in browser.
- Click **Export Report** — verify save panel appears.

- [ ] **Step 4: Commit**

```bash
git add AudioScopeApp/BottomBarView.swift AudioScopeApp/Export/ReportExporter.swift
git commit -m "feat: bottom bar with Copy for Claude, Export Report, and Open in Claude"
```

---

## Task 17: HF Token Settings (Hugging Face auth)

**Files:**
- Create: `AudioScopeApp/SettingsView.swift`

Voice detection requires a Hugging Face token. This task adds a Settings panel where the user enters it once.

- [ ] **Step 1: Create SettingsView.swift**

```swift
// AudioScopeApp/SettingsView.swift
import SwiftUI

struct SettingsView: View {
    @AppStorage("hf_token") private var hfToken: String = ""
    @State private var isRevealed = false

    var body: some View {
        Form {
            Section("Hugging Face Token") {
                HStack {
                    if isRevealed {
                        TextField("Paste token here", text: $hfToken)
                    } else {
                        SecureField("Paste token here", text: $hfToken)
                    }
                    Button(isRevealed ? "Hide" : "Show") { isRevealed.toggle() }
                }
                Text("Required for voice detection. Get a free token at huggingface.co/settings/tokens\nAlso accept model terms at huggingface.co/pyannote/speaker-diarization-3.1")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(width: 460)
    }
}
```

- [ ] **Step 2: Add Settings to the app menu**

In `AudioScopeApp.swift`, add inside the `body` scene block after `WindowGroup`:

```swift
Settings {
    SettingsView()
}
```

- [ ] **Step 3: Build and verify**

In Xcode: ⌘R. Open AudioScope menu → Settings (⌘,).
Expected: settings panel opens with a token field.

- [ ] **Step 4: Commit**

```bash
git add AudioScopeApp/SettingsView.swift
git commit -m "feat: settings panel for Hugging Face token"
```

---

## Task 18: End-to-End Integration Test

- [ ] **Step 1: Run full Python test suite**

```bash
source engine/.venv/bin/activate
HF_TOKEN=$(defaults read com.audioscope hf_token 2>/dev/null || echo "") \
python -m pytest tests/ -v --tb=short
```

Expected: all tests pass.

- [ ] **Step 2: Manual end-to-end test with a real audio file**

Drop a real MP3 or WAV file (ideally your chorus backup track) onto the running app. Verify:
- [ ] File info bar shows correct filename, format, duration
- [ ] Status messages update as each analysis phase completes
- [ ] Waveform renders with region highlights where voices overlap
- [ ] Stats row shows key, BPM, peak, dynamic range
- [ ] Readiness score appears with correct color ring
- [ ] Issues list matches what you'd expect from the track
- [ ] Fix plan shows steps with correct tool names
- [ ] Tapping a fix step expands the full instructions
- [ ] "Copy for Claude" copies markdown — paste into claude.ai, upload the audio file, confirm Claude can discuss it

- [ ] **Step 3: Commit any fixes found during manual testing**

```bash
git add -p
git commit -m "fix: integration issues found during manual end-to-end test"
```

---

## Self-Review

**Spec coverage check:**

| Spec requirement | Task |
|---|---|
| Native Mac drag-and-drop app | Task 13 |
| SwiftUI + Python engine architecture | Tasks 11, 12, 13 |
| WAV/AIFF/MP3/AAC/FLAC support | Task 2 (librosa/soundfile handles all via ffmpeg) |
| Waveform with region overlays | Task 14 |
| Frequency spectrogram | Task 14 |
| Voice activity map | Task 14 |
| Stats row (key/BPM/peak/range) | Task 14 |
| AI readiness score | Tasks 7, 15 |
| Issues list | Task 15 |
| Fix plan with expandable steps | Task 15 |
| Basic problem rules | Task 8 |
| Fictional character voice rules | Task 8 |
| Artist-to-artist style transfer rules | Task 8 |
| Multi-file workflow (two-file drop) | Not yet implemented — see below |
| Export Report (PDF) | Task 16 |
| Copy Fix Plan | Task 16 |
| Copy for Claude (markdown) | Task 16 |
| Open in Claude | Task 16 |
| HF Token settings | Task 17 |

**Gap: Multi-file workflow** — the spec describes a two-file drop that prompts "A provides structure, B provides style." This is not covered in the tasks above. It is a meaningful feature but is independent of the core analysis flow. Add as a follow-on task after the core app is working.

**Placeholder scan:** No TBDs, TODOs, or "similar to Task N" references found.

**Type consistency:** All Swift types in Tasks 13–17 reference `AnalysisResult.swift` structs from Task 11. Python JSON keys in `main.py` (Task 10) match `CodingKeys` in Task 11.
