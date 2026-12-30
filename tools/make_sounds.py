"""Generates the rock contact sounds (needs numpy): python3 tools/make_sounds.py"""
import wave
import numpy as np

RATE = 44100
rng = np.random.default_rng(2)


def band(n, low, high, tilt):
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.rfft(rng.standard_normal(n))
    s *= ((f > low) & (f < high)) / np.maximum(f, 1.0) ** tilt
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def save(name, x):
    x = (x / np.abs(x).max() * 0.85 * 32767).astype("<i2")
    with wave.open(f"sounds/{name}.wav", "wb") as f:
        f.setnchannels(1), f.setsampwidth(2), f.setframerate(RATE)
        f.writeframes(x.tobytes())


# Everything is periodic over the clip, so the loop has no seam.
n = RATE * 4
grit = np.clip(band(n, 3, 28, 0.0) * 1.6 + 0.35, 0.05, None) ** 2
save("scrape", band(n, 90, 1500, 0.7) * grit + 0.35 * band(n, 40, 200, 0.5) * grit)
t = np.arange(int(RATE * 0.35)) / RATE
save("knock", np.sin(2 * np.pi * (95 * t + 1.6 * np.exp(-t * 40))) * np.exp(-t * 22) + 0.35 * band(len(t), 150, 1200, 0.8) * np.exp(-t * 45))
