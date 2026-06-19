# AudioScope — Design Spec
**Date:** 2026-06-18  
**Status:** Approved

---

## Overview

AudioScope is a native Mac drag-and-drop desktop app that analyzes audio files and produces a full technical diagnosis plus a step-by-step fix plan. The primary use case is preparing audio tracks for AI processing tools (Replay, RipX) by detecting problems — especially multiple voices, instrument bleed, and encoding artifacts — before they cause distortion or bad output. It also supports complex workflows like fictional character voice covers and artist-to-artist style transfer.

---

## Architecture

**Stack:** SwiftUI frontend + bundled Python engine, communicating via JSON over stdout/stdin.

```
AudioScope.app
├── SwiftUI frontend   — native Mac window, drag-and-drop, renders all visuals
└── Python engine      — bundled inside the .app, handles all analysis
    ├── librosa        — waveform, spectrogram, BPM, key, onset detection
    ├── scipy          — frequency analysis, noise floor
    ├── pyannote.audio — speaker/voice diarization (voice count, activity timeline)
    └── essentia       — timbre, instrument classification
```

**File handling flow:**
1. User drops a file onto the app window
2. Swift converts to WAV if needed via bundled `ffmpeg`
3. Swift spawns the Python engine as a subprocess, passing the file path
4. Python analyzes and streams results back as JSON
5. SwiftUI renders results live in the split panel as they arrive

**Pre-installed dependencies (already on user's machine):**
- Python 3.14
- ffmpeg 4.4
- Homebrew 5.1

**To be installed during build:**
- Xcode (user downloading)
- Python libraries: librosa, scipy, pyannote.audio, essentia (installed via pip into a virtual environment bundled with the app)

---

## UI Layout

**Split panel** — fixed two-column layout.

### Left Panel: Visuals
Top to bottom:
1. **File info bar** — filename, format, sample rate, bit depth, duration, file size. Status badge (green = clean / red = issues found).
2. **Waveform** — full-track waveform with colored region overlays marking where voice activity changes (verse/chorus/bridge). Colored by voice count.
3. **Frequency spectrogram** — full frequency display (20Hz–20kHz) with energy cluster annotations.
4. **Voice activity map** — horizontal timeline per detected voice showing when each is active, with overlap regions highlighted.
5. **Stats row** — Key, BPM, Peak level, Dynamic range.

### Right Panel: Diagnosis + Fix Plan
Top to bottom:
1. **AI Processing Readiness score** — 0–100 with color (green = ready, yellow = caution, red = pre-process required) and one-line explanation.
2. **Issues detected** — bulleted list of problems with severity color (red = blocking, yellow = warning). Each includes a plain-English explanation of what goes wrong if ignored.
3. **Fix Plan** — numbered steps, each containing:
   - Step number and tool name
   - Action title
   - Detailed instructions with specific settings
   - "Why" line explaining the consequence of skipping

### Bottom Bar
- Analysis time elapsed
- **Export Report** button — saves PDF of full analysis; PDF is structured so Claude can extract data if uploaded
- **Copy Fix Plan** button — copies step-by-step instructions to clipboard
- **Copy for Claude** button — copies a rich markdown summary of the full analysis (file info, voice map, all detected issues, fix plan with settings) formatted for pasting directly into a Claude conversation. Intended to be used alongside uploading the audio file to Claude so Claude can both read the analysis and hear the track.
- **Open in Claude** button — copies the markdown report to the clipboard (same as Copy for Claude) and then launches claude.ai in the default browser. A brief on-screen tooltip says "Report copied — paste it into Claude and drag in your audio file." This is the most reliable mechanism since claude.ai has no URL parameter for pre-loading text.

### Claude Workflow (intended use)
1. Drop audio file into AudioScope → analysis runs
2. Click **Copy for Claude**
3. Open claude.ai, start a new conversation, paste the report, drag in the audio file
4. Claude now has the full technical analysis AND can hear the track — discuss, refine, ask questions

---

## Analysis Capabilities

All analysis runs on every dropped file. Results stream into the UI as each category completes.

### Voice & Source Detection
- Number of distinct voices on the track
- When each voice is active (timeline map)
- Male / female / mixed classification
- Lead vs. background vocal regions
- Presence of non-vocal instruments bleeding in

### Pitch & Timing
- Key / root note
- BPM (tempo)
- Pitch range (lowest → highest note detected)
- Vibrato / pitch wobble detection
- Timing consistency (note onset regularity)

### Dynamics & Loudness
- Peak level (clipping risk)
- RMS loudness
- Dynamic range (quiet vs. loud sections)
- Noise floor (background hiss/hum)
- Silence / gap detection

### Frequency & Timbre
- Full frequency spectrum
- Problem frequency bands (mud, harshness, sibilance)
- Reverb / room tone amount
- Compression artifacts
- Lossy encoding artifacts (MP3/AAC)

### AI Processing Readiness
- Voice separation score (likelihood AI tools will confuse sources)
- Pre-processing recommendation
- Chorus vs. verse flagging (overlap regions)
- Confidence score (low confidence sections flagged for manual review)

---

## Recommendation Engine

Rule-based system. A curated knowledge base maps detected conditions to ordered fix plans. Expandable by adding rules — no ML retraining required.

### Basic Track Problems

| Detected | Fix |
|---|---|
| 2+ voices on one track | Separate with iZotope RX → Music Rebalance before any AI processing |
| Clipping at peak | Normalize / limit before processing |
| High reverb / room tone | De-reverb with RX before pitch correction |
| Lossy encoding artifacts | Warn — use highest quality source available |
| Single clean voice, good SNR | Safe to run through Replay / RipX directly |

### Fictional / Character Voice Covers
*(Training a voice model on a movie/animated character who speaks but doesn't sing)*

| Detected / Situation | Guidance |
|---|---|
| Training clips are speech only (no pitch variation) | Voice model will speak, not sing. Route to Synthesizer V or SVC-Toolkit — not Replay/RipX which expect sung training data |
| Short clip library (< 5 min of source audio) | Warn: insufficient data. Recommend pitch-shifted augmentation of existing clips to simulate sung range |
| Character voice has narrow pitch range in clips | Flag which target song notes fall outside trained range; suggest transposing or patching with complementary voice |
| Target song has melodic lines | Workflow: (1) generate MIDI melody from song, (2) feed into SVC/Synthesizer V with voice model, (3) blend with original instrumental |
| Character voice is animated / non-human | Flag non-standard formants; recommend adding human voice layer underneath for realism |

### Artist-to-Artist Style Transfer
*(Song A provides lyrics/structure; Song B provides vocal style, guitar tone, etc.)*

| Detected / Situation | Guidance |
|---|---|
| Two reference tracks provided | Analyze both: extract structure/lyrics from Song A, extract timbre profile from Song B |
| Key / BPM mismatch between songs | Time-stretch and transpose Song B to match Song A before style transfer; recommend Elastique / zplane |
| Vocal style transfer needed | (1) Isolate vocals from Song A with RX, (2) apply voice conversion model trained on Song B artist, (3) re-mix with Song A instrumental |
| Guitar tone transfer needed | Extract Song B guitar stem → profile amp/cabinet tone with Neural DSP or GuitarML → apply to Song A guitar stem via impulse response matching |
| Song structure differs significantly | Flag verse/chorus boundaries in both; warn where Song B reference doesn't map to Song A structure |
| Different genres detected | Warn — flag specific elements that won't translate automatically; highlight where manual arrangement changes are needed |

---

## Multi-File Workflows

When the user drops two files simultaneously (or drops a second file while one is already loaded), the app presents a prompt:

> "You've dropped two files. What's the relationship?"
> - **A provides lyrics/structure, B provides style** (artist-to-artist transfer)
> - **Analyze both independently**

This determines which track is analyzed for structure vs. which is analyzed for timbre/style, and routes to the correct recommendation ruleset.

---

## Supported File Formats

WAV, AIFF, MP3, AAC, FLAC, and DAW stem exports (any format ffmpeg can decode).

---

## Out of Scope (v1)

- Editing or processing audio (analysis and recommendations only)
- Batch processing multiple files simultaneously
- Cloud sync or remote storage
- Windows / Linux support
