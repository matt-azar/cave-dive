"""Builds every sound in audio/sounds from scratch. Needs numpy and scipy.

    python3 tools/build_sounds.py

Nothing is sampled, so there are no licenses to track. To use a recording instead, replace
the WAV of the same name and remove its line from SOUNDS. Loops are made by shaping noise in
the frequency domain, which makes them repeat without a seam.
"""
import pathlib

import numpy as np
from scipy.io import wavfile

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "audio" / "sounds"
rng = np.random.default_rng(7)


def seconds(n):
    return np.arange(int(n * RATE)) / RATE


def noise(length, low, high, slope=0.0, peaks=()):
    """Seamless noise between two frequencies. slope is dB per octave; peaks are
    (frequency, gain, width as a fraction of the frequency) resonances."""
    n = int(length * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    f[0] = 1.0
    gain = 1 / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 6)
    gain *= (f / 500.0) ** (slope / 6.02)
    gain *= 1 + sum(g * np.exp(-(((f - c) / (c * w)) ** 2)) for c, g, w in peaks)
    out = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * gain, n)
    return out / np.sqrt(np.mean(out**2))


def wobble(length, rate, depth):
    """Slow random level change, also seamless."""
    return np.clip(1 + depth * noise(length, 0.2, rate), 0.05, None)


def envelope(length, attack, decay):
    t = seconds(length)
    return np.minimum(t / attack, 1.0) * np.exp(-np.maximum(t - attack, 0) / decay)


def ring(length, tones):
    """Struck object: (frequency, level, decay in seconds) for each mode."""
    t = seconds(length)
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in tones)


def bubbles(length, per_second, small, big, density=None):
    """Sum of single bubbles. Each rings at the Minnaert frequency for its radius in mm
    (at 1 bar; the game raises the pitch with depth) and rises slightly as it shrinks away."""
    n = int(length * RATE)
    out = np.zeros(n)
    for _ in range(int(per_second * length)):
        start = rng.random()
        if density is not None and rng.random() > density(start):
            continue
        # Small bubbles are far more common than big ones.
        radius = small * (big / small) ** (rng.random() ** 1.6)
        f = 3260.0 / radius
        decay = 0.13 * f / (f + 2200.0) * (1200.0 / f) ** 0.9 + 0.003
        t = seconds(min(decay * 7, length * 0.9))
        chirp = 1 + rng.uniform(0.0, 0.12) * t / decay / 7
        one = np.sin(2 * np.pi * np.cumsum(f * chirp) / RATE) * np.exp(-t / decay)
        one *= np.minimum(t * f / 1.5, 1.0) * radius**0.8 * rng.uniform(0.2, 1.0)
        at = (int(start * n) + np.arange(len(t))) % n
        out[at] += one
    return out / np.sqrt(np.mean(out**2))


def loop_in():
    # Gas drawn through the hose and mouthpiece: airy, with the hose's hollow resonances.
    peaks = [(340, 1.6, 0.16), (880, 2.0, 0.13), (1650, 1.5, 0.12), (2700, 0.8, 0.12)]
    return noise(8, 180, 3400, -3, peaks) * wobble(8, 9, 0.12)


def loop_out():
    # Exhaling is lower and rounder, with a little moisture moving in the hose.
    peaks = [(230, 2.2, 0.2), (560, 2.0, 0.15), (1150, 0.9, 0.14)]
    air = noise(8, 110, 1700, -5, peaks) * wobble(8, 7, 0.15)
    return air + 0.05 * bubbles(8, 14, 2.5, 6)


def valve_flap(pitch):
    # Rubber mushroom valve seating: a soft, dull tap.
    tap = ring(0.12, [(210 * pitch, 1.0, 0.012), (520 * pitch, 0.5, 0.006)])
    return tap + 0.25 * noise(0.12, 300, 1800) * envelope(0.12, 0.001, 0.008)


def solenoid(open_time):
    # Click open, a short jet of oxygen, click shut. Heard through the unit's case.
    length = open_time + 0.25
    t = seconds(length)
    jet = noise(length, 900, 6000, -2, [(2300, 1.5, 0.15)])
    jet *= np.clip(t / 0.012, 0, 1) * np.where(t < open_time, 1, np.exp(-(t - open_time) / 0.03))
    out = 0.16 * jet
    for at, level in [(0.0, 1.0), (open_time, 0.6)]:
        click = ring(0.08, [(1450, 0.8, 0.007), (3100, 0.6, 0.004), (410, 0.7, 0.012)])
        i = int(at * RATE)
        out[i : i + len(click)] += level * click
    return out


def diluent_add():
    # Automatic diluent valve: the diaphragm cracks open, gas rushes into the counterlung.
    length = 0.75
    t = seconds(length)
    rush = noise(length, 250, 4500, -2, [(700, 1.4, 0.2), (1900, 1.2, 0.18)])
    rush *= np.minimum(t / 0.05, 1) * np.where(t < 0.4, 1, np.exp(-(t - 0.4) / 0.07))
    flutter = 1 + 0.35 * np.sin(2 * np.pi * 38 * t)
    return rush * flutter


def wing_fill():
    # Low-pressure inflator: a hard hiss plus the rumble of gas arriving in the bladder.
    hiss = noise(6, 700, 6500, -1, [(1700, 1.0, 0.2), (3600, 0.8, 0.2)])
    return hiss * wobble(6, 14, 0.12) + 0.7 * noise(6, 60, 380, 0, [(150, 1.5, 0.3)]) * wobble(6, 12, 0.3)


def wing_dump():
    # Gas leaving the dump valve as a stream of large bubbles.
    return bubbles(6, 160, 1.6, 16) * wobble(6, 10, 0.35) + 0.18 * noise(6, 150, 1600, -3)


def bubble_burst(length, big):
    fade = lambda x: float(x < 0.75) * np.exp(-3.2 * x)
    out = bubbles(length, 260, 1.4, big, fade)
    t = seconds(length)
    return out * np.minimum(t / 0.03, 1) * np.clip((length - t) / 0.3, 0, 1)


def button():
    return ring(0.1, [(900, 0.8, 0.006), (2100, 0.5, 0.004), (300, 0.6, 0.012)])


def light_switch():
    # Magnetic slide switch on the light head.
    out = np.zeros(int(0.16 * RATE))
    for at, f, level in [(0.0, 1250, 0.5), (0.045, 1700, 1.0)]:
        click = ring(0.09, [(f, 0.8, 0.005), (f * 2.3, 0.4, 0.003), (260, 0.5, 0.01)])
        i = int(at * RATE)
        out[i : i + len(click)] += level * click
    return out


def fin(length, pitch):
    # The blade pushing water: mostly felt, very little above 400 Hz.
    t = seconds(length)
    swell = np.sin(np.pi * np.clip(t / length, 0, 1) ** 0.6) ** 1.6
    return noise(length, 28 * pitch, 260 * pitch, -5) * swell


def water_flow():
    # Water moving past the ears and hood while swimming.
    return noise(8, 35, 520, -6) * wobble(8, 3, 0.3)


def cave_room():
    # Near silence: distant moving water, felt more than heard.
    deep = noise(24, 24, 130, -4, [(48, 1.2, 0.15), (83, 0.8, 0.12)]) * wobble(24, 0.6, 0.3)
    return deep + 0.12 * noise(24, 150, 900, -6) * wobble(24, 0.8, 0.35)


def surface():
    # Small waves lapping at a floating diver.
    laps = noise(12, 200, 2600, -4) * np.clip(noise(12, 0.25, 0.9), 0, None) ** 1.5
    return laps + 0.35 * bubbles(12, 9, 3, 11)


def bump(pitch):
    # Body and suit against rock, with the cylinders knocking faintly behind it.
    thud = ring(0.6, [(72 * pitch, 1.0, 0.06), (131 * pitch, 0.5, 0.04)])
    grit = 0.25 * noise(0.6, 200, 1500, -3) * envelope(0.6, 0.002, 0.03)
    tank = ring(0.6, [(640 * pitch, 0.10, 0.11), (1490 * pitch, 0.06, 0.08), (2380 * pitch, 0.03, 0.05)])
    return (thud + grit + tank) * np.clip((0.6 - seconds(0.6)) / 0.1, 0, 1)


def scrape():
    # Gear dragging along limestone: irregular grit.
    grit = noise(6, 250, 2600, -3, [(620, 1.2, 0.2)]) * wobble(6, 28, 0.55) * wobble(6, 3, 0.35)
    return grit + 0.4 * noise(6, 60, 220, -2) * wobble(6, 9, 0.4)


def scrape_hard():
    # Harness, neoprene and steel forced along limestone: stick, slip, stick.
    n = 6 * RATE
    slips = np.zeros(n)
    for _ in range(190):
        at = (rng.integers(n) + np.arange(int(rng.uniform(0.01, 0.07) * RATE))) % n
        slips[at] += rng.uniform(0.3, 1.0) * np.linspace(1, 0, len(at)) ** 1.5
    peaks = [(480, 1.5, 0.15), (1300, 1.3, 0.12), (2350, 1.0, 0.08)]
    return noise(6, 160, 3600, -2, peaks) * (0.12 + slips) + 0.4 * noise(6, 50, 200, -2) * slips


def knock(pitch):
    # Cylinder or D-ring tapping rock. Water damps the ring quickly.
    modes = [(590, 0.8, 0.07), (1370, 0.6, 0.05), (2290, 0.4, 0.035), (3420, 0.2, 0.02), (150, 0.8, 0.025)]
    return ring(0.4, [(f * pitch, a, d) for f, a, d in modes]) * np.clip((0.4 - seconds(0.4)) / 0.1, 0, 1)


def valve_turn():
    # A cylinder knob turned in short strokes: dull friction with a faint squeak.
    t = seconds(1.6)
    stroke = np.clip(np.sin(2 * np.pi * 2.5 * t), 0, None) ** 0.7 * np.clip((1.6 - t) / 0.1, 0, 1)
    squeak = np.sin(2 * np.pi * np.cumsum(780 + 90 * stroke) / RATE)
    return (noise(1.6, 250, 2200, -3) + 0.35 * squeak) * stroke


def alarm(count, tone):
    # Piezo buzzer on the handset.
    t = seconds(count * 0.22)
    beep = np.sin(2 * np.pi * tone * t) + 0.3 * np.sin(2 * np.pi * 3 * tone * t)
    phase = t % 0.22
    return beep * np.clip(phase / 0.004, 0, 1) * np.clip((0.13 - phase) / 0.004, 0, 1)


def bailout_in():
    # Open-circuit second stage: a loud, bright demand-valve hiss.
    peaks = [(780, 1.6, 0.14), (1900, 1.8, 0.14), (3500, 1.0, 0.16)]
    return noise(6, 300, 6000, -1, peaks) * wobble(6, 16, 0.15)


def bailout_out():
    # Exhaust bubbles breaking past the ears.
    return bubbles(8, 230, 1.8, 22) * wobble(8, 8, 0.45) + 0.3 * noise(8, 50, 420, -3) * wobble(8, 9, 0.4)


# name: (samples, peak level). Loops are named *_loop and the game repeats them.
SOUNDS = {
    "loop_in_loop": (loop_in, 0.7),
    "loop_out_loop": (loop_out, 0.7),
    "valve_flap_1": (lambda: valve_flap(1.0), 0.6),
    "valve_flap_2": (lambda: valve_flap(0.86), 0.6),
    "solenoid_1": (lambda: solenoid(0.22), 0.8),
    "solenoid_2": (lambda: solenoid(0.34), 0.8),
    "diluent_add": (diluent_add, 0.8),
    "wing_fill_loop": (wing_fill, 0.7),
    "wing_dump_loop": (wing_dump, 0.8),
    "bubble_burst_1": (lambda: bubble_burst(1.6, 11), 0.8),
    "bubble_burst_2": (lambda: bubble_burst(2.1, 14), 0.8),
    "button": (button, 0.6),
    "light_switch": (light_switch, 0.6),
    "fin_1": (lambda: fin(0.9, 1.0), 0.8),
    "fin_2": (lambda: fin(0.8, 1.15), 0.8),
    "fin_3": (lambda: fin(1.0, 0.9), 0.8),
    "water_flow_loop": (water_flow, 0.8),
    "cave_room_loop": (cave_room, 0.8),
    "surface_loop": (surface, 0.7),
    "bump_1": (lambda: bump(1.0), 0.8),
    "bump_2": (lambda: bump(1.17), 0.8),
    "bump_3": (lambda: bump(0.88), 0.8),
    "scrape_loop": (scrape, 0.7),
    "scrape_hard_loop": (scrape_hard, 0.8),
    "knock_1": (lambda: knock(1.0), 0.7),
    "knock_2": (lambda: knock(1.21), 0.7),
    "knock_3": (lambda: knock(0.83), 0.7),
    "valve_turn": (valve_turn, 0.6),
    "alarm_1": (lambda: alarm(2, 1900), 0.5),
    "alarm_2": (lambda: alarm(6, 2300), 0.6),
    "bailout_in_loop": (bailout_in, 0.7),
    "bailout_out_loop": (bailout_out, 0.8),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (make, peak) in SOUNDS.items():
        samples = make()
        samples = samples - samples.mean()
        samples = samples / np.abs(samples).max() * peak
        wavfile.write(OUT / f"{name}.wav", RATE, (samples * 32767).astype(np.int16))
        level = 20 * np.log10(np.sqrt(np.mean(samples**2)))
        print(f"{name:18} {len(samples) / RATE:5.2f} s  {level:6.1f} dB")
