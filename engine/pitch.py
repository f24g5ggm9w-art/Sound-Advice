import librosa
import numpy as np

NOTES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']

def analyze_pitch(audio: dict) -> dict:
    y = audio["samples"]
    sr = audio["sample_rate"]

    tempo, beats = librosa.beat.beat_track(y=y, sr=sr)
    bpm = float(tempo)

    chroma = librosa.feature.chroma_cqt(y=y, sr=sr)
    chroma_mean = chroma.mean(axis=1)
    key_idx = int(np.argmax(chroma_mean))
    key = NOTES[key_idx]

    f0, voiced_flag, _ = librosa.pyin(y, fmin=librosa.note_to_hz('C2'),
                                       fmax=librosa.note_to_hz('C7'), sr=sr)
    voiced_f0 = f0[voiced_flag] if voiced_flag is not None else np.array([])
    if len(voiced_f0) > 0:
        pitch_low = float(np.nanmin(voiced_f0))
        pitch_high = float(np.nanmax(voiced_f0))
    else:
        pitch_low = 0.0
        pitch_high = 0.0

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
