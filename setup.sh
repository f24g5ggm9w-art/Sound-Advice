#!/usr/bin/env bash
# AudioScope one-time environment setup
set -e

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
