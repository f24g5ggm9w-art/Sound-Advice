"""
Track sync: time-aligns a target recording onto a reference recording using
SyncToolbox (https://github.com/groupmm/synctoolbox), an MIT-licensed DTW-based
music synchronization library.

Pipeline: chroma features for both tracks -> MrMsDTW (memory-restricted
multiscale DTW) to find the optimal warping path -> render the target onto the
reference's timeline with libtsm's HPS time-scale modification.

Orientation note (easy to get backwards, so spelled out): we call
sync_via_mrmsdtw(f_chroma1=<target>, f_chroma2=<reference>, ...). That makes
wp[0] index TARGET frames (the signal that gets warped/the "input") and wp[1]
index REFERENCE frames (the fixed output timeline) -- which is exactly the
(input, output) pair libtsm.hps_tsm's time_map expects.
"""
import os

import numpy as np
import librosa
import soundfile as sf

from synctoolbox.dtw.mrmsdtw import sync_via_mrmsdtw
from synctoolbox.dtw.utils import make_path_strictly_monotonic
import libtsm


class SyncError(Exception):
    pass


FS = 22050
N_FFT = 2048
HOP_LENGTH = 1024
FEATURE_RATE = FS / HOP_LENGTH  # ~21.5 chroma frames per second

# Number of points to keep in the drift curve sent to the UI (downsampled from
# the full warping path so the chart stays light).
DRIFT_CURVE_POINTS_PER_SEC = 2


def _load_for_sync(path: str) -> np.ndarray:
    try:
        audio, _ = librosa.load(path, sr=FS, mono=True)
    except Exception as e:
        raise SyncError(f"Could not load {os.path.basename(path)}: {e}")
    if len(audio) < HOP_LENGTH * 4:
        raise SyncError(f"{os.path.basename(path)} is too short to sync (needs at least a fraction of a second of audio).")
    return audio


def _file_info(path: str, audio: np.ndarray) -> dict:
    return {
        "name": os.path.basename(path),
        "duration": float(len(audio) / FS),
        "sample_rate": FS,
    }


def _chroma(audio: np.ndarray) -> np.ndarray:
    return librosa.feature.chroma_stft(y=audio, sr=FS, n_fft=N_FFT, hop_length=HOP_LENGTH, norm=2.0)


def sync_tracks(reference_path: str, target_path: str, output_dir: str = None, on_status=None) -> dict:
    """
    Align target_path onto reference_path's timeline.

    Returns a dict with file info for both tracks, drift statistics, a
    downsampled drift curve for charting, a rough alignment-confidence score,
    the path to the rendered synced WAV, and any advisory notes.
    """
    def status(msg):
        if on_status:
            on_status(msg)

    status("Loading reference track...")
    audio_ref = _load_for_sync(reference_path)
    status("Loading target track...")
    audio_tgt = _load_for_sync(target_path)

    status("Extracting chroma features...")
    chroma_ref = _chroma(audio_ref)
    chroma_tgt = _chroma(audio_tgt)

    status("Aligning tracks (this can take a little while for long files)...")
    try:
        wp = sync_via_mrmsdtw(
            f_chroma1=chroma_tgt,
            f_chroma2=chroma_ref,
            input_feature_rate=FEATURE_RATE,
            verbose=False,
        )
    except Exception as e:
        raise SyncError(f"Alignment failed: {e}")
    wp = make_path_strictly_monotonic(wp)

    if wp.shape[1] < 2:
        raise SyncError("Could not find a usable alignment between these two tracks.")

    status("Measuring drift...")
    t_tgt = wp[0] / FEATURE_RATE
    t_ref = wp[1] / FEATURE_RATE
    # Positive = target lags behind reference at that point in the reference's timeline.
    offset_ms = (t_tgt - t_ref) * 1000.0

    # Rough alignment confidence: average chroma similarity along the chosen path.
    a = chroma_tgt[:, wp[0].astype(int)]
    b = chroma_ref[:, wp[1].astype(int)]
    a_norm = np.linalg.norm(a, axis=0) + 1e-9
    b_norm = np.linalg.norm(b, axis=0) + 1e-9
    cos_sim = np.sum(a * b, axis=0) / (a_norm * b_norm)
    match_confidence = float(np.clip(np.mean(cos_sim), 0.0, 1.0) * 100.0)

    duration_ref = float(len(audio_ref) / FS)
    num_points = max(2, int(duration_ref * DRIFT_CURVE_POINTS_PER_SEC))
    sample_times = np.linspace(0, t_ref[-1], num_points)
    sampled_offsets = np.interp(sample_times, t_ref, offset_ms)
    drift_curve = [
        {"time": round(float(t), 2), "offset_ms": round(float(o), 1)}
        for t, o in zip(sample_times, sampled_offsets)
    ]

    abs_offset = np.abs(offset_ms)
    peak_idx = int(np.argmax(abs_offset))
    stats = {
        "mean_offset_ms": round(float(np.mean(abs_offset)), 1),
        "max_offset_ms": round(float(abs_offset[peak_idx]), 1),
        "max_offset_time": round(float(t_ref[peak_idx]), 2),
        "std_offset_ms": round(float(np.std(offset_ms)), 1),
    }

    status("Rendering synced audio...")
    time_map = wp.T / FEATURE_RATE * FS
    time_map[time_map[:, 0] >= len(audio_tgt), 0] = len(audio_tgt) - 1
    time_map[time_map[:, 1] >= len(audio_ref), 1] = len(audio_ref) - 1

    try:
        synced_audio = libtsm.hps_tsm(audio_tgt, time_map)
    except Exception as e:
        raise SyncError(f"Rendering synced audio failed: {e}")
    synced_audio = np.asarray(synced_audio).squeeze()  # hps_tsm returns shape (N, 1)

    out_dir = output_dir or os.path.dirname(target_path) or "."
    target_base = os.path.splitext(os.path.basename(target_path))[0]
    reference_base = os.path.splitext(os.path.basename(reference_path))[0]
    out_path = os.path.join(out_dir, f"{target_base}_synced_to_{reference_base}.wav")
    try:
        sf.write(out_path, synced_audio, FS)
    except Exception as e:
        raise SyncError(f"Could not write synced output: {e}")

    return {
        "reference": _file_info(reference_path, audio_ref),
        "target": _file_info(target_path, audio_tgt),
        "stats": stats,
        "drift_curve": drift_curve,
        "match_confidence": round(match_confidence, 1),
        "synced_file_path": out_path,
        "notes": _generate_notes(stats, match_confidence),
    }


def _generate_notes(stats: dict, match_confidence: float) -> list:
    notes = []
    max_ms = stats["max_offset_ms"]
    mean_ms = stats["mean_offset_ms"]

    if max_ms < 15:
        notes.append(
            "Drift is negligible (under one video frame at 60fps) -- these tracks were "
            "already essentially in sync."
        )
    elif max_ms < 60:
        notes.append(
            f"Drift stays small (up to {max_ms:.0f}ms). If the synced file still feels slightly "
            "off, select all regions for the track in Logic Pro and nudge them as one block "
            "rather than re-aligning by hand."
        )
    else:
        notes.append(
            f"Drift reaches {max_ms:.0f}ms around {stats['max_offset_time']:.1f}s into the "
            "track -- more than a simple constant offset. Use Logic Pro's Flex Time on the "
            "target region in that section if you want to fine-tune the result further."
        )

    if mean_ms > 80:
        notes.append(
            "Average drift is large across the whole track. This sync is already the "
            "free/automatic aligner for this job -- if the result still isn't clean enough, "
            "the next move is better input (a cleaner reference, see below) rather than a "
            "different tool, plus a manual pass with Logic Pro's Flex Time on any rough spots."
        )

    if match_confidence < 60:
        notes.append(
            f"Alignment confidence is low ({match_confidence:.0f}%) -- this usually means the "
            "two tracks don't share much musical content (e.g. a full mix vs. an isolated "
            "vocal, or a guide vocal with different lyrics over the same melody). If your "
            "reference is a full mix and your target is a vocal-only take, isolate the vocal "
            "from the reference first with UVR (Ultimate Vocal Remover, free) and sync against "
            "that instead -- vocal-to-vocal gives the chroma matcher much more to work with "
            "than vocal-to-full-mix. Sync only needs the melody to match, not the words, so "
            "different lyrics over the same tune are fine; double-check the synced output "
            "before trusting it."
        )

    return notes
