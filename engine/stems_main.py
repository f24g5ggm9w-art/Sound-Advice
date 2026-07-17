#!/usr/bin/env python3
"""
CLI entry point for the Stems-to-MIDI feature.

Usage:
    python stems_main.py <input_audio_path> [output_dir]

Streams line-delimited JSON events to stdout (same protocol as sync_main.py):
    {"event": "status",       "message": "..."}      — progress updates
    {"event": "stems_result", "input_file": "...",
                              "output_dir": "...",
                              "stems": [...]}         — final result (fields spread at top level)
    {"event": "complete",     "message": "..."}       — success sentinel
    {"event": "error",        "message": "..."}       — failure
"""
import json
import sys


def emit(event: str, data: dict) -> None:
    """Spread data fields at the top level alongside 'event' — matches sync_main.py pattern."""
    print(json.dumps({"event": event, **data}), flush=True)


def main() -> None:
    if len(sys.argv) < 2:
        emit("error", {"message": "Usage: stems_main.py <input_path> [output_dir]"})
        sys.exit(1)

    input_path = sys.argv[1]
    output_dir = sys.argv[2] if len(sys.argv) > 2 else None

    try:
        from stems import run_stems
        result = run_stems(input_path, output_dir)
        emit("stems_result", result)
        emit("complete", {"message": "Stems complete."})
    except Exception as exc:
        emit("error", {"message": str(exc)})
        sys.exit(1)


if __name__ == "__main__":
    main()
