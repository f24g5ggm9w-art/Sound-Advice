#!/usr/bin/env bash
# AudioScope one-time environment setup
set -e

if ! command -v python3.10 >/dev/null 2>&1; then
  echo "Error: python3.10 is required but not found."
  echo "Install it with: brew install python@3.10"
  exit 1
fi

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"

echo "==> Creating Python virtual environment at engine/.venv (analysis engine) ..."
python3.10 -m venv "$PROJECT_ROOT/engine/.venv"

echo "==> Installing analysis engine dependencies ..."
source "$PROJECT_ROOT/engine/.venv/bin/activate"
pip install --upgrade pip
pip install -r "$PROJECT_ROOT/engine/requirements.txt"

echo "==> Generating test fixtures ..."
python "$PROJECT_ROOT/tests/create_fixtures.py"
deactivate

echo "==> Creating Python virtual environment at engine/.venv-sync (track sync feature) ..."
python3.10 -m venv "$PROJECT_ROOT/engine/.venv-sync"

echo "==> Installing track sync dependencies ..."
echo "    (this is a separate environment on purpose -- SyncToolbox needs a newer"
echo "    numpy/scipy than the analysis engine uses, so the two are kept isolated)"
source "$PROJECT_ROOT/engine/.venv-sync/bin/activate"
pip install --upgrade pip
pip install -r "$PROJECT_ROOT/engine/requirements-sync.txt"
deactivate

echo "==> Creating Python virtual environment at engine/.venv-stems (stems-to-MIDI feature) ..."
python3.10 -m venv "$PROJECT_ROOT/engine/.venv-stems"

echo "==> Installing stems-to-MIDI dependencies ..."
echo "    (separate environment on purpose — Demucs/PyTorch conflict with the"
echo "    analysis engine's older numpy pins, so each feature gets its own venv)"
source "$PROJECT_ROOT/engine/.venv-stems/bin/activate"
pip install --upgrade pip
pip install -r "$PROJECT_ROOT/engine/requirements-stems.txt"
deactivate

echo ""
echo "Setup complete. Three environments created:"
echo "  engine/.venv       — audio analysis (main.py)"
echo "  engine/.venv-sync  — track sync (sync_main.py)"
echo "  engine/.venv-stems — stems to MIDI (stems_main.py)"
echo ""
echo "Activate the analysis engine venv with:"
echo "  source engine/.venv/bin/activate"
