#!/bin/bash
# setup_bandit.sh — Band-It dependency installer
# Creates engine/.venv-bandit (isolated from .venv and .venv-sync)
# Run from the A/V Workflows directory:
#   bash setup_bandit.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="$SCRIPT_DIR/engine/.venv-bandit"

echo ''
echo 'Band-It Setup — Sound Advice Performance Engine'
echo ''

PYTHON=$(which python3.9 2>/dev/null || which python3.10 2>/dev/null || which python3 2>/dev/null)
if [ -z "$PYTHON" ]; then
  echo 'ERROR: Python 3.9+ not found.'
  exit 1
fi

PY_VERSION=$($PYTHON --version 2>&1)
echo "Using: $PY_VERSION"

if [ -d "$VENV_DIR" ]; then
  echo 'Found existing .venv-bandit — updating...'
else
  echo 'Creating .venv-bandit...'
  $PYTHON -m venv "$VENV_DIR"
fi

source "$VENV_DIR/bin/activate"
pip install --upgrade pip --quiet
pip install "numpy>=1.23,<2.0" --quiet
pip install soundfile librosa pyworld praat-parselmouth pretty_midi scipy --quiet

echo ''
echo 'Verifying imports...'
python3 -c "
import numpy, soundfile, librosa, pyworld, parselmouth, pretty_midi, scipy
print('  numpy        ', numpy.__version__)
print('  soundfile    ', soundfile.__version__)
print('  librosa      ', librosa.__version__)
print('  pyworld      OK')
print('  parselmouth  OK')
print('  pretty_midi  ', pretty_midi.__version__)
print('  scipy        ', scipy.__version__)
"

PRAAT_PATH='/Applications/Praat.app/Contents/MacOS/Praat'
if [ -f "$PRAAT_PATH" ]; then
  echo 'Praat found at /Applications/Praat.app'
else
  echo 'Praat not found — download free from https://www.fon.hum.uva.nl/praat/'
fi

echo ''
echo 'Setup complete!'
echo ''
echo 'Test with:'
echo '  source engine/.venv-bandit/bin/activate'
echo '  python engine/bandit.py --dialogue d.wav --midi m.mid --reference r.wav --output out.wav'
