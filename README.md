# Sound Advice

A native Mac app by Afoul Studios that analyzes audio files and tells you exactly what's wrong with them and how to fix it — built specifically for people prepping vocal tracks for AI voice tools (Replay, RipX, voice cloning, etc.).

Drop in an audio file and Sound Advice will:

- Show you the waveform, frequency spectrum, and a voice activity map
- Detect issues: multiple voices on one track, clipping, lossy compression artifacts, excess reverb
- Give you an **AI Processing Readiness score** (0-100) with a plain-English explanation
- Generate a **step-by-step fix plan** — which tool to use, exact settings, and why it matters
- Let you copy a full report formatted for pasting into a Claude conversation, so you can discuss the analysis alongside the actual audio file

It also has a **Sync Two Tracks** mode: time-align a target recording onto a reference recording (e.g. a guide vocal that's drifted from its backing track) using [SyncToolbox](https://github.com/groupmm/synctoolbox)'s chroma/DTW alignment, rendered with libtsm. Works even when the target has different lyrics over the same melody, since it matches on pitch, not words.

## Requirements

- macOS (built and tested on Apple Silicon)
- [Xcode](https://apps.apple.com/us/app/xcode/id497799835) (free, from the Mac App Store)
- Python 3.10 (see setup below — newer Python versions are not compatible with the voice detection library)
- A free [Hugging Face](https://huggingface.co) account (only needed for voice detection — everything else works without it)

## Setup

See [SETUP.txt](SETUP.txt) for plain-language, step-by-step instructions — no coding experience required.

## Project Structure

```
engine/              Python analysis engine
  audio.py           Audio loading
  pitch.py           Key, BPM, pitch range
  dynamics.py        Peak, RMS, dynamic range, noise floor
  frequency.py       Spectrogram, problem frequency bands, reverb detection
  voice.py           Voice/speaker detection (pyannote.audio)
  readiness.py       AI processing readiness score
  rules.py           Recommendation engine — generates the fix plan
  report.py          Markdown report generator ("Copy for Claude")
  main.py            CLI entry point, streams analysis as JSON

tests/               Python test suite (pytest)

SoundAdviceApp/      Xcode project — SwiftUI frontend
  Sound Advice/
    Models/          Codable structs matching the Python JSON output
    Engine/          Swift↔Python subprocess bridge
    LeftPanel/       Waveform, spectrogram, voice map, stats views
    RightPanel/      Readiness score, issues, fix plan views
    Export/          PDF export, clipboard/Claude integration
    Sync/            Sync Two Tracks UI (drift chart, drop zones)
    SettingsView.swift   Hugging Face token entry
```

## How It Works

The SwiftUI app spawns the Python engine as a subprocess and streams its output (one JSON event per line) back into the UI in real time. There's no server, no network calls except to Hugging Face for the voice detection model (one-time download, cached locally afterward).

## Known Limitations

- Voice detection uses a speech diarization model, not one tuned for singing — it can sometimes treat two similar-sounding singers (e.g. two female harmony vocals) as a single voice.
- The waveform/spectrogram are visual approximations for quick diagnosis, not a substitute for a real DAW's metering.

## License

MIT — see [LICENSE](LICENSE).
