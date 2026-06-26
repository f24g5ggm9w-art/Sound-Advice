import librosa
import numpy as np
import soundfile as sf


class AudioLoadError(Exception):
    pass


def load_audio(path: str) -> dict:
    """
    Load audio file and return audio data with metadata.

    Args:
        path: Path to audio file

    Returns:
        Dictionary with keys:
        - samples: numpy array of audio samples (mono)
        - sample_rate: sampling rate in Hz
        - duration: duration in seconds
        - channels: number of channels in original file
        - format: audio format (e.g., 'WAV', 'MP3')
        - path: original file path

    Raises:
        AudioLoadError: If file cannot be loaded
    """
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


def compute_waveform_envelope(audio: dict, num_buckets: int = 150) -> list:
    """
    Compute a downsampled amplitude envelope of the audio for waveform display.

    Args:
        audio: Dictionary as returned by load_audio (must contain "samples")
        num_buckets: Number of envelope buckets to produce

    Returns:
        List of floats in [0.0, 1.0], normalized to the file's own peak amplitude.
    """
    samples = audio["samples"]
    n = len(samples)
    if n == 0:
        return [0.0] * num_buckets

    bucket_size = max(1, n // num_buckets)
    envelope = []
    for i in range(num_buckets):
        start = i * bucket_size
        end = min(start + bucket_size, n)
        if start >= n:
            envelope.append(0.0)
            continue
        chunk = samples[start:end]
        peak = float(max(abs(chunk.min()), abs(chunk.max()))) if len(chunk) > 0 else 0.0
        envelope.append(peak)

    max_val = max(envelope) if envelope else 1.0
    if max_val > 0:
        envelope = [round(v / max_val, 4) for v in envelope]
    return envelope
