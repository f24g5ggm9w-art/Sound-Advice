#!/usr/bin/env python3
"""
CLI entry point for the Stems-to-MIDI feature.

Usage:
    python stems_main.py <input_audio_path> [output_dir]

Streams line-delimited JSON events to stdout (same protocol as sync_main.py):
    {"event": "status",       "message": "..."}   — progress updates
    {"event": "stems_result", "data":    {...}}    — final result
    {"event": "complete"}                          — success sentinel
    {"event": "error",        "message": "..."}   — failure
"""
import json
import sys


def emit(obj: dict) -> None:
    print(json.dumps(obj), flush=True)


def main() -> None:
    if len(sys.argv) < 2:
        emit({"event": "error",
              "message": "Usage: stems_main.py <input_path> [output_dir]"})
        sys.exit(1)

    input_path = sys.argv[1]
    output_dir = sys.argv[2] if len(sys.argv) > 2 else None

    try:
        from stems import run_stems
        result = run_stems(input_path, output_dir)
        emit({"event": "stems_result", "data": result})
        emit({"event": "complete"})
    except Exception as exc:
        emit({"event": "error", "message": str(exc)})
        sys.exit(1)


if __name__ == "__main__":
    main()
