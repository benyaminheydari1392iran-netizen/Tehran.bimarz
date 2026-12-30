"""Procedural city sounds for Tehran Bi-Marz (realism upgrades 91, 94, 95, 97).
Writes 22.05 kHz mono 16-bit WAVs into game/assets/audio. Pure numpy, no samples, no licences."""
import numpy as np, wave, os, sys
SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "audio")
rng = np.random.default_rng(7)

def save(name, x):
    x = np.clip(x / (np.max(np.abs(x)) + 1e-9) * 0.9, -1, 1)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

from scipy.signal import lfilter
def lp(x, fc):   # one-pole low pass
    a = np.exp(-2 * np.pi * fc / SR)
    return lfilter([1 - a], [1, -a], x)

def bp(x, lo, hi): return lp(x, hi) - lp(x, lo)

def loopify(x, fade):
    n = int(fade * SR); head = x[:n].copy(); x = x[n:].copy()
    t = np.linspace(0, 1, n); x[-n:] = x[-n:] * (1 - t) + head * t
    return x

# --- 94/95 city bed: low rumble, passing cars left/right, far horns, a crossing beep
def city(sec=24.0):
    n = int((sec + 2) * SR); t = np.arange(n) / SR
    bed = lp(rng.standard_normal(n), 180) * 2.5 + bp(rng.standard_normal(n), 300, 900) * 0.25
    bed *= 0.75 + 0.25 * np.sin(2 * np.pi * t / 7.3)
    for k in range(9):                       # passing cars: swelling band noise
        c = rng.uniform(0, sec); d = rng.uniform(2.5, 5.0)
        env = np.exp(-((t - c) / (d / 3)) ** 2)
        bed += bp(rng.standard_normal(n), 200, rng.uniform(900, 1600)) * env * rng.uniform(1.2, 2.2)
    for k in range(3):                       # far horns, two tones, filtered by distance
        c = rng.uniform(1, sec - 2); L = rng.uniform(0.25, 0.7); f = rng.uniform(380, 470)
        m = (t > c) & (t < c + L)
        tone = (np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.26 * t))) * m
        bed += lp(tone, 1200) * 0.35
    return loopify(bed, 2.0)

# --- 97 steps on asphalt: short click + grit, four variants
def step(seed):
    r = np.random.default_rng(seed); n = int(0.16 * SR); t = np.arange(n) / SR
    click = r.standard_normal(n) * np.exp(-t * 90)
    grit = bp(r.standard_normal(n), 1500, 5000) * np.exp(-t * 35) * 0.5
    body = np.sin(2 * np.pi * r.uniform(90, 130) * t) * np.exp(-t * 40) * 0.8
    return lp(click, 2500) + grit + body

# --- 91 engine idle loop: firing pulses through a soft clip and a low pass (pitch-shifted in game)
def engine(sec=2.0, f=38.0):
    n = int(sec * SR); t = np.arange(n) / SR
    ph = 2 * np.pi * f * t
    saw = sum(((ph * h / (2 * np.pi) * (1 + 0.003 * h)) % 1.0 - 0.5) / h for h in (1, 2, 3, 4))
    x = np.tanh(3 * saw) + 0.3 * np.tanh(3 * (((ph / 2) / (2 * np.pi)) % 1.0 - 0.5))
    x = lp(x, 900) + lp(rng.standard_normal(n), 400) * 0.15
    return x   # an integer number of cycles at 38 Hz over 2 s keeps the loop seamless

# --- car horn (player)
def horn():
    n = int(0.6 * SR); t = np.arange(n) / SR
    x = np.sign(np.sin(2 * np.pi * 420 * t)) + np.sign(np.sin(2 * np.pi * 530 * t))
    env = np.minimum(1, t * 60) * np.minimum(1, (0.6 - t) * 30)
    return lp(x * env, 2500)

os.makedirs(OUT, exist_ok=True)
save("city_bed.wav", city())
for i in range(4): save("step_%d.wav" % i, step(i + 1))
save("engine_loop.wav", engine())
save("horn.wav", horn())
print("ok")
