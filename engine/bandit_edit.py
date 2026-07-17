#!/usr/bin/env python3
"""
bandit_edit.py - Band-It phoneme editing engine
Handles pre and post processing for pronunciation fixes.

Sub-commands:
  isolate     Extract a word segment by time range
  splice      Replace a segment with a fixed clip (with crossfade)
  praat       Launch Praat on a file
  voicecraft  Return active VoiceCraft HuggingFace URLs
"""

import sys
import json
import argparse
import subprocess
import shutil
import os
import numpy as np
import soundfile as sf
import librosa
import warnings
warnings.filterwarnings('ignore')


def emit(obj):
    print(json.dumps(obj), flush=True)


def load_audio(path, sr=22050):
    y, sr_orig = librosa.load(path, sr=None, mono=True)
    if sr_orig != sr:
        y = librosa.resample(y, orig_sr=sr_orig, target_sr=sr)
    return y.astype(np.float64), sr


def cmd_isolate(args):
    try:
        emit({'status': 'progress', 'stage': 'isolating segment', 'pct': 10})
        y, sr = load_audio(args.input)
        start_sample = max(0, int(args.start * sr))
        end_sample = min(len(y), int(args.end * sr))
        segment = y[start_sample:end_sample].copy()
        fade_len = min(int(0.01 * sr), len(segment) // 4)
        fade_in = np.linspace(0, 1, fade_len)
        fade_out = np.linspace(1, 0, fade_len)
        segment[:fade_len] *= fade_in
        segment[-fade_len:] *= fade_out
        sf.write(args.output, segment, sr)
        emit({'status': 'done', 'output': args.output,
              'duration_sec': round((end_sample - start_sample) / sr, 3),
              'start': args.start, 'end': args.end})
    except Exception as e:
        emit({'status': 'error', 'message': str(e)})
        sys.exit(1)


def cmd_splice(args):
    try:
        emit({'status': 'progress', 'stage': 'preparing splice', 'pct': 10})
        original, sr = load_audio(args.original)
        replacement, _ = load_audio(args.replacement, sr=sr)
        start_sample = max(0, int(args.start * sr))
        end_sample = min(len(original), int(args.end * sr))
        orig_seg_len = end_sample - start_sample
        repl_len = len(replacement)
        xfade_len = min(int(0.02 * sr), orig_seg_len // 5, repl_len // 5)
        xfade_len = max(xfade_len, 1)
        fade_out = np.linspace(1, 0, xfade_len)
        fade_in = np.linspace(0, 1, xfade_len)
        before = original[:start_sample].copy()
        after = original[end_sample:].copy()
        repl = replacement.copy()
        if start_sample >= xfade_len:
            before[-xfade_len:] *= fade_out
            repl[:xfade_len] = (repl[:xfade_len] * fade_in +
                                original[start_sample - xfade_len:start_sample] * fade_out)
        if len(after) >= xfade_len:
            repl[-xfade_len:] *= fade_out
            after[:xfade_len] = after[:xfade_len] * fade_in + repl[-xfade_len:] * fade_out
        output = np.concatenate([before, repl, after])
        peak = np.max(np.abs(output))
        if peak > 0:
            output = output / peak * 0.9
        emit({'status': 'progress', 'stage': 'writing output', 'pct': 85})
        sf.write(args.output, output, sr)
        emit({'status': 'done', 'output': args.output,
              'splice_start': args.start, 'splice_end': args.end,
              'replacement_duration': round(repl_len / sr, 3)})
    except Exception as e:
        emit({'status': 'error', 'message': str(e)})
        sys.exit(1)


def cmd_praat(args):
    praat_paths = [
        '/Applications/Praat.app/Contents/MacOS/Praat',
        shutil.which('praat'),
        shutil.which('Praat'),
    ]
    praat_bin = None
    for p in praat_paths:
        if p and os.path.isfile(p):
            praat_bin = p
            break
    if praat_bin is None:
        emit({'status': 'error',
              'message': 'Praat not found. Download from https://www.fon.hum.uva.nl/praat/',
              'download_url': 'https://www.fon.hum.uva.nl/praat/'})
        sys.exit(1)
    try:
        script = f'Read from file: "{args.input}"
View & Edit
'
        script_path = '/tmp/bandit_open.praat'
        with open(script_path, 'w') as f:
            f.write(script)
        subprocess.Popen([praat_bin, '--run', script_path])
        emit({'status': 'launched', 'app': 'Praat', 'file': args.input,
              'message': 'Praat launched. Edit, then Save (Cmd+S).'})
    except Exception as e:
        emit({'status': 'error', 'message': str(e)})
        sys.exit(1)


def cmd_voicecraft(args):
    emit({'status': 'done', 'tool': 'VoiceCraft',
          'warning': 'Speech-trained only. Do not use on sung notes — use Praat for melody-carrying sections.',
          'spaces': [
              {'name': 'VoiceCraft (pyp1)', 'url': 'https://huggingface.co/spaces/pyp1/VoiceCraft_gradio', 'note': 'Primary'},
              {'name': 'VoiceCraft (Nymbo)', 'url': 'https://huggingface.co/spaces/Nymbo/VoiceCraft_gradio', 'note': 'Fallback 1'},
              {'name': 'VoiceCraft (Approximetal)', 'url': 'https://huggingface.co/spaces/Approximetal/VoiceCraft_gradio', 'note': 'Fallback 2'},
          ]})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Band-It phoneme editing engine')
    sub = parser.add_subparsers(dest='command')

    p_iso = sub.add_parser('isolate')
    p_iso.add_argument('--input',  required=True)
    p_iso.add_argument('--start',  required=True, type=float)
    p_iso.add_argument('--end',    required=True, type=float)
    p_iso.add_argument('--output', required=True)

    p_spl = sub.add_parser('splice')
    p_spl.add_argument('--original',    required=True)
    p_spl.add_argument('--replacement', required=True)
    p_spl.add_argument('--start',       required=True, type=float)
    p_spl.add_argument('--end',         required=True, type=float)
    p_spl.add_argument('--output',      required=True)

    p_pr = sub.add_parser('praat')
    p_pr.add_argument('--input', required=True)

    sub.add_parser('voicecraft')

    args = parser.parse_args()
    dispatch = {'isolate': cmd_isolate, 'splice': cmd_splice,
                'praat': cmd_praat, 'voicecraft': cmd_voicecraft}
    if args.command in dispatch:
        dispatch[args.command](args)
    else:
        parser.print_help()
        sys.exit(1)
