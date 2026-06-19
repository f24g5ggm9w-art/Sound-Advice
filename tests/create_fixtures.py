import numpy as np
import soundfile as sf
import os

os.makedirs("tests/fixtures", exist_ok=True)

sr = 22050

# Single voice: 3 seconds of a 440Hz sine wave (approximates a single vocal tone)
t = np.linspace(0, 3, sr * 3)
single = 0.5 * np.sin(2 * np.pi * 440 * t)
sf.write("tests/fixtures/single_voice.wav", single, sr)

# Dual voice: 440Hz + 660Hz mixed (approximates two voices)
voice1 = 0.4 * np.sin(2 * np.pi * 440 * t)
voice2 = 0.4 * np.sin(2 * np.pi * 660 * t)
dual = voice1 + voice2
sf.write("tests/fixtures/dual_voice.wav", dual, sr)

print("Fixtures created.")
