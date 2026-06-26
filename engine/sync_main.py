"""
Standalone entry point for the track-sync feature. Deliberately separate from
main.py: this script runs under engine/.venv-sync (a different virtual
environment from the analysis engine's engine/.venv) so it must NOT import
any analyze-only modules (engine.pitch, engine.voice, etc.) — those pull in
pyannote.audio/torch/essentia, which aren't installed in .venv-sync and don't
need to be.

See engine/requirements-sync.txt for why this needs its own venv.
"""
import sys
import json
import os

sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))


def emit(event: str, data: dict):
    print(json.dumps({"event": event, **data}), flush=True)


def main():
    from engine.sync import sync_tracks, SyncError

    if len(sys.argv) < 3:
        emit("error", {"message": "Usage: sync_main.py <reference_path> <target_path>"})
        sys.exit(1)

    reference_path = sys.argv[1]
    target_path = sys.argv[2]

    def status(message):
        emit("status", {"message": message})

    try:
        result = sync_tracks(reference_path, target_path, on_status=status)
    except SyncError as e:
        emit("error", {"message": str(e)})
        sys.exit(1)

    emit("sync_result", result)
    emit("complete", {"message": "Sync complete."})


if __name__ == "__main__":
    main()
