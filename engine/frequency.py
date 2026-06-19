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

    S = librosa.feature.melspectrogram(y=y, sr=sr, n_mels=128)
    S_db = librosa.power_to_db(S, ref=np.max)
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

    zero_crossing_rate = float(librosa.feature.zero_crossing_rate(y).mean())
    reverb_amount = round(min(zero_crossing_rate * 10, 1.0), 3)

    high_freq_mask = stft_freqs > 15000
    high_freq_energy = float(mean_spectrum[high_freq_mask].mean()) if high_freq_mask.any() else -80.0
    encoding_artifacts = high_freq_energy < -60.0 and audio.get("format") in ("MP3", "AAC")

    return {
        "spectrogram": spectrogram,
        "problem_bands": problem_bands,
        "reverb_amount": reverb_amount,
        "encoding_artifacts": encoding_artifacts,
    }
