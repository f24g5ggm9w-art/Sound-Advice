#!/usr/bin/env python3
"""
bandit.py - Band-It core render engine
Part of Sound Advice

Usage:
  python bandit.py --dialogue d.wav --midi m.mid --reference r.wav --output out.wav
"""

import sys
import json
import argparse
import numpy as np
import soundfile as sf
import librosa
import pyworld as pw
import pretty_midi
from scipy.interpolate import interp1d
import warnings
warnings.filterwarnings("ignore")


def emit(obj: dict):
    print(json.dumps(obj), flush=True)


def load_audio(path: str, sr: int = 22050):
    y, sr_orig = librosa.load(path, sr=None, mono=True)
    if sr_orig != sr:
        y = librosa.resample(y, orig_sr=sr_orig, target_sr=sr)
    return y.astype(np.float64), sr


def align_timing(dialogue, reference, sr):
    emit({'status': 'progress', 'stage': 'aligning', 'pct': 10})
    chroma_d = librosa.feature.chroma_cqt(y=dialogue, sr=sr, hop_length=512)
    chroma_r = librosa.feature.chroma_cqt(y=reference, sr=sr, hop_length=512)
    _, wp = librosa.sequence.dtw(chroma_d, chroma_r, metric='cosine')
    wp = wp[::-1]
    hop = 512
    src_frames = wp[:, 0]
    tgt_frames = wp[:, 1]
    src_samples = src_frames * hop
    tgt_samples = tgt_frames * hop
    src_samples = np.clip(src_samples, 0, len(dialogue) - 1)
    max_tgt = int(tgt_samples[-1]) + 1
    warp_fn = interp1d(tgt_samples, src_samples, kind='linear',
                       bounds_error=False,
                       fill_value=(src_samples[0], src_samples[-1]))
    out_positions = np.arange(max_tgt)
    aligned = np.interp(out_positions, np.arange(len(dialogue)), dialogue)
    emit({'status': 'progress', 'stage': 'aligning', 'pct': 35})
    return aligned


def extract_midi_pitch_curve(midi_path, duration_sec, sr, hop=256):
    emit({'status': 'progress', 'stage': 'reading score', 'pct': 40})
    midi = pretty_midi.PrettyMIDI(midi_path)
    track = None
    for inst in midi.instruments:
        if not inst.is_drum:
            if track is None:
                track = inst
            name = inst.name.lower()
            if any(k in name for k in ('melody', 'vocal', 'lead', 'leia')):
                track = inst
                break
    if track is None:
        raise ValueError('No melodic track found in MIDI file.')
    n_frames = int(np.ceil(duration_sec * sr / hop))
    pitch_curve = np.zeros(n_frames, dtype=np.float64)
    for note in track.notes:
        start_frame = int(note.start * sr / hop)
        end_frame = int(note.end * sr / hop)
        hz = pretty_midi.note_number_to_hz(note.pitch)
        start_frame = max(0, start_frame)
        end_frame = min(n_frames, end_frame)
        pitch_curve[start_frame:end_frame] = hz
    emit({'status': 'progress', 'stage': 'reading score', 'pct': 50})
    return pitch_curve


def impose_pitch(audio, sr, target_pitch_hz, hop=256):
    emit({'status': 'progress', 'stage': 'directing vocal', 'pct': 60})
    world_sr = 22050
    if sr != world_sr:
        audio = librosa.resample(audio, orig_sr=sr, target_sr=world_sr)
        sr = world_sr
    _f0, t = pw.harvest(audio, sr, frame_period=hop / sr * 1000)
    f0 = pw.stonemask(audio, _f0, t, sr)
    sp = pw.cheaptrick(audio, f0, t, sr)
    ap = pw.d4c(audio, f0, t, sr)
    emit({'status': 'progress', 'stage': 'directing vocal', 'pct': 72})
    n_world_frames = len(f0)
    n_midi_frames = len(target_pitch_hz)
    x_midi = np.linspace(0, 1, n_midi_frames)
    x_world = np.linspace(0, 1, n_world_frames)
    pitch_interp = np.interp(x_world, x_midi, target_pitch_hz)
    voiced_mask = f0 > 0
    new_f0 = np.where((voiced_mask) & (pitch_interp > 0), pitch_interp, 0.0)
    emit({'status': 'progress', 'stage': 'directing vocal', 'pct': 82})
    output = pw.synthesize(new_f0, sp, ap, sr)
    output = output.astype(np.float64)
    peak = np.max(np.abs(output))
    if peak > 0:
        output = output / peak * 0.707
    emit({'status': 'progress', 'stage': 'directing vocal', 'pct': 90})
    return output, sr


def run(dialogue_path, midi_path, reference_path, output_path):
    try:
        SR = 22050
        emit({'status': 'progress', 'stage': 'loading', 'pct': 5})
        dialogue, _ = load_audio(dialogue_path, sr=SR)
        reference, _ = load_audio(reference_path, sr=SR)
        aligned = align_timing(dialogue, reference, SR)
        duration = len(aligned) / SR
        pitch_curve = extract_midi_pitch_curve(midi_path, duration, SR)
        output, out_sr = impose_pitch(aligned, SR, pitch_curve)
        sf.write(output_path, output, out_sr)
        emit({'status': 'done', 'output': output_path})
    except Exception as e:
        emit({'status': 'error', 'message': str(e)})
        sys.exit(1)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Band-It core render engine')
    parser.add_argument('--dialogue',  required=True)
    parser.add_argument('--midi',      required=True)
    parser.add_argument('--reference', required=True)
    parser.add_argument('--output',    required=True)
    args = parser.parse_args()
    run(args.dialogue, args.midi, args.reference, args.output)
