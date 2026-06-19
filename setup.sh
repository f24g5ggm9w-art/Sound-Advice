#!/usr/bin/env bash
# AudioScope one-time environment setup
set -e

if ! command -v python3.10 >/dev/null 2>&1; then
  echo "Error: python3.10 is required but not found."
  echo "Install it with: brew install python@3.10"
  exit 1
fi

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"

echo "==> Creating Python virtual environment at engine/.venv ..."
python3.10 -m venv "$PROJECT_ROOT/engine/.venv"

echo "==> Installing Python dependencies ..."
source "$PROJECT_ROOT/engine/.venv/bin/activate"
pip install --upgrade pip
pip install -r "$PROJECT_ROOT/engine/requirements.txt"

echo "==> Generating test fixtures ..."
python "$PROJECT_ROOT/tests/create_fixtures.py"

echo ""
echo "Setup complete. Activate the venv with:"
echo "  source engine/.venv/bin/activate"
