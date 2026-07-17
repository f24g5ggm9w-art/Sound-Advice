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

    if clipping_risk:
        steps.append({
            "step": len(steps) + 1,
            "tool": "Audacity / Logic Pro",
            "action": "Normalize or limit the track to remove clipping",
            "instructions": (
                "In Audacity (free, open-source — https://www.audacityteam.org):\n"
                "  Effect → Normalize → set target to -1.0 dB → OK.\n"
                "In Logic Pro: Select region → Functions → Normalize Region Gain → -1.0 dBFS.\n"
                "CLI alternative — ffmpeg-normalize (free, https://github.com/slhck/ffmpeg-normalize):\n"
                "  pip install ffmpeg-normalize && ffmpeg-normalize input.wav -o output.wav -t -1"
            ),
            "why": "Clipped audio introduces digital distortion that AI tools cannot distinguish from intentional content, corrupting output.",
        })

    if reverb_amount > 0.5:
        steps.append({
            "step": len(steps) + 1,
            "tool": "UVR (Ultimate Vocal Remover)",
            "action": "Remove room reverb before AI processing",
            "instructions": (
                "Download UVR free at https://ultimatevocalremover.com\n"
                "1. Open UVR → select the MDX-Net tab.\n"
                "2. Choose model: 'Reverb HQ' or 'MDX23C-InstVoc HQ' for de-reverb.\n"
                "3. Set Output: Vocals Only, drag in your file, click Start Processing.\n"
                "4. Use the exported vocals file as your clean input.\n"
                "Alternative: DeepFilterNet (open-source CLI, https://github.com/Rikorose/DeepFilterNet)\n"
                "  pip install deepfilternet && deepFilter input.wav"
            ),
            "why": "Reverb causes AI pitch tools to detect ghost notes in the reverb tail, producing smeared or doubled output.",
        })

    if voice_count > 1:
        overlap_times = ", ".join(
            f"{r['start']:.1f}s–{r['end']:.1f}s" for r in overlap_regions[:3]
        )
        steps.append({
            "step": len(steps) + 1,
            "tool": "UVR (Ultimate Vocal Remover) or Demucs",
            "action": "Separate voices before AI processing",
            "instructions": (
                f"Voice overlap detected at: {overlap_times if overlap_times else 'multiple regions'}.\n\n"
                "Option A — UVR (free GUI, https://ultimatevocalremover.com):\n"
                "  Open UVR → VR Architecture tab → choose 'UVR-BVE-4B_SN-44100-1' or similar.\n"
                "  Process the file twice: once to get Lead vocals, once for the backing.\n\n"
                "Option B — Demucs (open-source CLI, MIT license):\n"
                "  pip install demucs\n"
                "  python -m demucs --two-stems=vocals your_file.wav\n"
                "  Outputs: vocals.wav and no_vocals.wav in htdemucs/ subfolder.\n\n"
                "Use the Sound Advice 'Stems to MIDI' mode for a guided version of Demucs."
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

    for i, step in enumerate(steps):
        step["step"] = i + 1

    return steps
