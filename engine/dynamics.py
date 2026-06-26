import numpy as np
import librosa

def analyze_dynamics(audio: dict) -> dict:
    y = audio["samples"]

    peak = float(np.max(np.abs(y)))
    peak_dbfs = float(20 * np.log10(peak + 1e-10))

    rms = float(np.sqrt(np.mean(y ** 2)))
    rms_dbfs = float(20 * np.log10(rms + 1e-10))

    frame_rms = librosa.feature.rms(y=y)[0]
    loud_frames = np.percentile(frame_rms, 95)
    quiet_frames = np.percentile(frame_rms, 5)
    dynamic_range = float(20 * np.log10((loud_frames + 1e-10) / (quiet_frames + 1e-10)))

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
