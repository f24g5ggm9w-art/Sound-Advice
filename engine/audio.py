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
