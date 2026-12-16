#!/usr/bin/env python3
"""Original theme for 'Tehran Bimarz' - West-Coast G-funk style instrumental with Persian
(Dastgah Shur on D) colour. Everything synthesized from scratch (numpy); no samples.
Output: theme_raw.wav (float, stereo 44.1k). Master/loudnorm is done with ffmpeg afterwards."""
import numpy as np
from scipy.signal import butter, sosfilt
import wave, sys

SR = 44100
BPM = 92.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
NBARS = 32
TAIL = 5.0
N = int((NBARS * BAR + TAIL) * SR)
rng = np.random.default_rng(1404)

bus = {k: np.zeros((N, 2)) for k in ["drums", "tombak", "bass", "keys", "lead", "santur", "pad", "fx"]}

def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)

def add(name, sig, t, pan=0.0, gain=1.0):
    i = int(t * SR)
    if i >= N:
        return
    sig = sig[: N - i] * gain
    l = np.cos((pan + 1) * np.pi / 4)
    r = np.sin((pan + 1) * np.pi / 4)
    bus[name][i : i + len(sig), 0] += sig * l
    bus[name][i : i + len(sig), 1] += sig * r

def env_adsr(n, a=0.005, d=0.1, s=0.7, r=0.1, sus_len=None):
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    if sus_len is None:
        sus_len = max(n - a_n - d_n - r_n, 0)
    e = np.concatenate([np.linspace(0, 1, max(a_n, 1)), np.linspace(1, s, max(d_n, 1)),
                        np.full(int(sus_len), s), np.linspace(s, 0, max(r_n, 1))])
    if len(e) < n:
        e = np.pad(e, (0, n - len(e)))
    return e[:n]

def lp(x, fc, order=2):
    sos = butter(order, min(fc, SR * 0.45), btype="low", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0)

def hp(x, fc, order=2):
    sos = butter(order, fc, btype="high", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0)

def bp(x, lo, hi, order=2):
    sos = butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0)

# swung 16th grid: step s (0..15) in bar b
SWING = 0.62
def t16(b, s):
    pair, odd = divmod(s, 2)
    return b * BAR + pair * BEAT / 2 + odd * (BEAT / 2) * SWING

# ------------------------------------------------------------------ drums
def kick():
    n = int(0.45 * SR); t = np.arange(n) / SR
    f = 48 + 95 * np.exp(-t * 28)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) * np.exp(-t * 6.5)
    click = rng.standard_normal(n) * np.exp(-t * 400) * 0.25
    return np.tanh((s + click) * 1.6) * 0.9

def snare():
    n = int(0.35 * SR); t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 22) * 0.5
    nz = bp(rng.standard_normal(n), 1200, 9000) * np.exp(-t * 14)
    clap = np.zeros(n)
    for k, dt in enumerate([0, 0.011, 0.022]):
        i = int(dt * SR); m = n - i
        clap[i:] += bp(rng.standard_normal(m), 900, 5000) * np.exp(-np.arange(m) / SR * 45) * 0.5
    return (tone + nz * 0.8 + clap) * 0.7

def hat(open_=False):
    n = int((0.28 if open_ else 0.07) * SR); t = np.arange(n) / SR
    x = hp(rng.standard_normal(n), 7000) * np.exp(-t * (9 if open_ else 60))
    return x * 0.24

def shaker():
    n = int(0.09 * SR); t = np.arange(n) / SR
    return bp(rng.standard_normal(n), 4000, 11000) * np.sin(np.pi * t / t[-1]) * 0.13

def tombak(kind):
    # "tom" = deep centre stroke, "bak" = bright rim stroke, "pelang" = finger snap-like
    if kind == "tom":
        n = int(0.5 * SR); t = np.arange(n) / SR
        f = 95 + 60 * np.exp(-t * 30)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)
        s += np.sin(2 * np.pi * np.cumsum(f * 2.3) / SR) * np.exp(-t * 18) * 0.25
        return s * 0.7
    if kind == "bak":
        n = int(0.18 * SR); t = np.arange(n) / SR
        s = sum(np.sin(2 * np.pi * fr * t) * np.exp(-t * dk) for fr, dk in [(620, 38), (1130, 50), (1790, 60)])
        s += bp(rng.standard_normal(n), 1500, 6000) * np.exp(-t * 90) * 0.6
        return s * 0.35
    n = int(0.1 * SR); t = np.arange(n) / SR
    return bp(rng.standard_normal(n), 2500, 8000) * np.exp(-t * 70) * 0.4

K, S, H, HO, SH = kick(), snare(), hat(), hat(True), shaker()
TOM, BAK, PEL = tombak("tom"), tombak("bak"), tombak("pelang")

# ------------------------------------------------------------------ tonal voices
def sub_bass(m, dur, glide_from=None):
    n = int((dur + 0.05) * SR); t = np.arange(n) / SR
    f = np.full(n, mtof(m))
    if glide_from is not None:
        g = int(0.07 * SR)
        f[:g] = np.linspace(mtof(glide_from), mtof(m), g)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
    return np.tanh(s * 1.3) * env_adsr(n, 0.004, 0.15, 0.8, 0.05) * 0.55

def rhodes(m, dur, vel=1.0):
    n = int((dur + 0.6) * SR); t = np.arange(n) / SR
    f = mtof(m)
    mod = np.sin(2 * np.pi * f * 1.0 * t) * (1.6 * np.exp(-t * 6) + 0.25)
    s = np.sin(2 * np.pi * f * t + mod)
    s += 0.25 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 3)
    tine = np.sin(2 * np.pi * f * 7.1 * t) * np.exp(-t * 40) * 0.12
    e = np.exp(-t * 0.9) * env_adsr(n, 0.003, 0.05, 1.0, 0.25, sus_len=int(dur * SR))
    return (s + tine) * e * 0.12 * vel

def organ(m, dur):
    n = int(dur * SR); t = np.arange(n) / SR
    f = mtof(m)
    s = sum(a * np.sin(2 * np.pi * f * h * t) for h, a in [(0.5, 0.5), (1, 1), (2, 0.6), (3, 0.3), (4, 0.2)])
    s *= 1 + 0.06 * np.sin(2 * np.pi * 6.2 * t)  # leslie-ish wobble
    return s * env_adsr(n, 0.04, 0.1, 0.9, 0.2) * 0.035

def pad(m, dur):
    n = int(dur * SR); t = np.arange(n) / SR
    s = 0
    for det in (-0.12, 0.0, 0.11):
        f = mtof(m + det)
        ph = 2 * np.pi * f * t + rng.uniform(0, 6)
        s = s + (2 * ((ph / (2 * np.pi)) % 1) - 1)  # saw
    s = lp(s, 1400)
    return s * env_adsr(n, 0.8, 0.5, 0.8, 1.2) * 0.03

def lead(notes, t_start):
    """notes: list of (beat_offset, dur_beats, midi). One continuous voice with portamento."""
    end = max(o + d for o, d, _ in notes) * BEAT + 0.4
    n = int(end * SR)
    f = np.zeros(n); amp = np.zeros(n)
    prev = None
    for o, d, mm in notes:
        i0, i1 = int(o * BEAT * SR), int((o + d) * BEAT * SR)
        tgt = mtof(mm)
        seg = np.full(i1 - i0, tgt)
        if prev is not None:
            g = min(int(0.09 * SR), i1 - i0)
            seg[:g] = prev + (tgt - prev) * (1 - np.exp(-np.linspace(0, 5, g)))
        f[i0:i1] = seg
        a = np.ones(i1 - i0)
        a[-int(0.03 * SR):] *= np.linspace(1, 0.55, int(0.03 * SR))
        amp[i0:i1] = a
        prev = tgt
    last = notes[-1]
    i1 = int((last[0] + last[1]) * BEAT * SR)
    f[i1:] = prev
    amp[i1:] = np.linspace(1, 0, n - i1) ** 2
    t = np.arange(n) / SR
    vib = 1 + 0.012 * np.sin(2 * np.pi * 5.3 * t) * np.clip((t - 0.25) * 2, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    s = np.sin(ph) * 0.8 + 0.25 * np.sin(2 * ph) + 0.12 * np.sign(np.sin(ph)) * 0.5
    s = lp(s, 3200)
    amp = lp(amp, 40, 1)
    return s * amp * 0.16

def santur(m, vel=1.0):
    n = int(1.6 * SR); t = np.arange(n) / SR
    f = mtof(m)
    s = 0
    for det in (-0.05, 0.05):  # paired strings, slightly detuned
        ff = f * 2 ** (det / 12)
        for h, a, dk in [(1, 1.0, 3.2), (2, 0.5, 5.0), (3, 0.28, 7.5), (4.02, 0.16, 10), (5.05, 0.08, 14)]:
            s = s + a * np.sin(2 * np.pi * ff * h * t) * np.exp(-t * dk)
    hammer = bp(rng.standard_normal(n), 2000, 9000) * np.exp(-t * 300) * 0.3
    return (s * 0.5 + hammer) * 0.11 * vel

# ------------------------------------------------------------------ harmony (all original)
# Dm9 | Gm9 | Bbmaj7 | A7(b9)  -- two bars each in a 8-bar cycle
CHORDS = [
    ("D", [50, 53, 57, 60, 64], 38),
    ("Gm", [53, 55, 58, 62, 65], 43),
    ("Bb", [53, 57, 58, 62], 46),
    ("A7", [55, 58, 61, 64], 45),
]
def chord_for_bar(b):
    return CHORDS[(b // 2) % 4]

# Shur on D: D, E-koron (quarter-flat), F, G, A, Bb, C
EK = 63.5  # E half-flat (koron) as a real quarter tone
PHRASE_A = [(0, 1.5, 81), (1.5, 0.5, 79), (2, 1, 77), (3, 0.75, EK + 12), (3.75, 0.25, 74),
            (4.5, 1, 77), (5.5, 0.5, 79), (6, 2, 74)]
PHRASE_B = [(0, 0.5, 74), (0.5, 0.5, 77), (1, 1, 79), (2, 1.5, 82), (3.5, 0.5, 81), (4, 1, 79),
            (5, 0.75, 77), (5.75, 0.25, 79), (6, 0.75, EK + 12), (6.75, 1.25, 74)]
PHRASE_C = [(0, 0.75, 86), (0.75, 0.25, 84), (1, 1, 82), (2, 0.5, 81), (2.5, 0.5, 82), (3, 1, 81),
            (4, 1.5, 77), (5.5, 0.5, 79), (6, 1, 81), (7, 1, 73)]  # ends on C# leading into A7
# santur Shur motif (16ths) - tremolo style, two bars
SANTUR_M = [74, EK + 12, 77, EK + 12, 74, 72, 74, 77, 79, 77, EK + 12, 74, 72, 70, 72, 74]
SANTUR_M2 = [81, 79, 77, 79, 81, 82, 81, 79, 77, EK + 12, 77, 79, 77, EK + 12, 74, 74]

# ------------------------------------------------------------------ arrangement
INTRO, BUILD, DROP, BSEC, ASEC, OUTRO = range(0, 4), range(4, 8), range(8, 16), range(16, 24), range(24, 28), range(28, 32)

for b in range(NBARS):
    name, voicing, root = chord_for_bar(b)
    tb = b * BAR
    first = (b % 2 == 0)
    # pad everywhere (longer in intro/outro)
    if first:
        for mm in voicing[:3]:
            add("pad", pad(mm + 12 if b in INTRO else mm, 2 * BAR + 0.5), tb, pan=rng.uniform(-0.5, 0.5),
                gain=1.4 if (b in INTRO or b in OUTRO) else 0.8)
    # santur: intro motif, B-section lead, outro motif
    if b in INTRO or b in BSEC or b in OUTRO or (b in ASEC and b % 4 == 3):
        mot = SANTUR_M if (b // 2) % 2 == 0 else SANTUR_M2
        if b in BSEC and b % 2 == 1:
            mot = SANTUR_M2
        for s_, mm in enumerate(mot):
            if b in OUTRO and b == NBARS - 1 and s_ > 8:
                break
            v = 0.9 if s_ % 4 == 0 else 0.6
            add("santur", santur(mm, v), t16(b, s_), pan=0.35 if s_ % 2 else -0.15)
            if s_ % 4 == 0 and b not in INTRO:
                add("santur", santur(mm - 12, 0.5), t16(b, s_), pan=-0.3)
    # rhodes
    if b >= 2:
        add("keys", sum(rhodes(mm, BEAT * 1.6, 1.0) for mm in voicing), tb + 0.01, pan=-0.2)
        if b not in INTRO and b not in OUTRO:
            add("keys", sum(rhodes(mm, BEAT * 0.4, 0.7) for mm in voicing), t16(b, 6), pan=0.2)
            add("keys", sum(rhodes(mm, BEAT * 0.4, 0.55) for mm in voicing), t16(b, 11), pan=0.2)
        if b in OUTRO:
            add("keys", sum(rhodes(mm, BEAT * 2.0, 0.8) for mm in voicing), tb + 2 * BEAT, pan=0.2)
    if b in DROP or b in ASEC:
        if first:
            add("keys", sum(organ(mm + 12, 2 * BAR) for mm in voicing[1:4]), tb, pan=0.4)
    # bass
    if b >= 6 and b < OUTRO[0]:
        pat = [(0, 3, 0), (3, 1, 12), (6, 2, 0), (10, 2, 7 if name != "A7" else 4), (14, 2, 10 if name != "Bb" else 12)]
        if b in range(6, 8):
            pat = [(0, 6, 0), (10, 4, 0)]
        prev = None
        for s_, d_, iv in pat:
            mm = root - 12 + iv if root > 40 else root + iv
            mm = root - 12 + iv
            add("bass", sub_bass(mm, d_ * BEAT / 4, prev), t16(b, s_))
            prev = mm
    if b == OUTRO[0]:
        add("bass", sub_bass(26, 3 * BAR), tb, gain=0.8)
    # drums
    full = b in DROP or b in BSEC or b in ASEC
    if full:
        for s_ in (0, 7, 10):
            add("drums", K, t16(b, s_), gain=1.0 if s_ == 0 else 0.8)
        if b % 2 == 1:
            add("drums", K, t16(b, 15), gain=0.55)
        for s_ in (4, 12):
            add("drums", S, t16(b, s_), pan=0.05)
        for s_ in range(16):
            if s_ == 14 and b % 4 == 3:
                add("drums", HO, t16(b, s_), pan=0.3)
            else:
                add("drums", H, t16(b, s_), pan=0.3, gain=1.0 if s_ % 2 == 0 else 0.55)
    if b in BUILD:
        for s_ in range(0, 16, 2):
            add("drums", H, t16(b, s_), pan=0.3, gain=0.6)
        if b >= 6:
            add("drums", K, t16(b, 0)); add("drums", K, t16(b, 10), gain=0.7)
        if b == 7:  # snare roll into the drop
            for s_ in range(8, 16):
                add("drums", S, t16(b, s_), gain=0.25 + 0.06 * (s_ - 8))
    # tombak layer: build, B section and A' (sparser)
    if b in BUILD or b in BSEC or b in ASEC or b in OUTRO[:2]:
        tpat = [(0, TOM), (3, BAK), (5, BAK), (6, TOM), (8, PEL), (10, TOM), (11, BAK), (13, BAK), (14, BAK), (15, PEL)]
        if b in ASEC:
            tpat = tpat[::2]
        for s_, smp in tpat:
            add("tombak", smp, t16(b, s_), pan=-0.4, gain=0.9)
    if b in DROP or b in BSEC or b in ASEC:
        for s_ in range(1, 16, 2):
            add("drums", SH, t16(b, s_), pan=-0.5)
    # lead phrases every 2 bars
    if (b in DROP or b in ASEC) and first:
        idx = (b - 8) // 2 if b in DROP else (b - ASEC[0]) // 2
        ph = [PHRASE_A, PHRASE_B, PHRASE_A, PHRASE_C][idx % 4]
        add("lead", lead(ph, tb), tb, pan=0.1)
    if b in BSEC and b % 4 == 2:  # lead answers the santur
        add("lead", lead([(4, 1, 81), (5, 0.5, 79), (5.5, 0.5, 77), (6, 2, 79)], tb), tb, pan=-0.1, gain=0.8)

# riser into the drop (bar 7) + reverse-ish swell before outro
n = int(BAR * SR); t = np.arange(n) / SR
riser = bp(rng.standard_normal(n), 800, 6000) * (t / t[-1]) ** 2.5 * 0.25
add("fx", riser, 7 * BAR, gain=1.0)
add("fx", riser * 0.6, (OUTRO[0] - 1) * BAR)
# low boom on the drop and on the title card
boom_n = int(2.5 * SR); bt = np.arange(boom_n) / SR
boom = np.sin(2 * np.pi * np.cumsum(40 + 60 * np.exp(-bt * 8)) / SR) * np.exp(-bt * 1.8) * 0.6
add("fx", boom, 8 * BAR)
add("fx", boom, OUTRO[0] * BAR)

# ------------------------------------------------------------------ mix
def reverb(x, decay=1.8, mix=0.25):
    # cheap stereo reverb: a few long decaying noise IR convolved via FFT
    from scipy.signal import fftconvolve
    ir_n = int(decay * SR); it = np.arange(ir_n) / SR
    out = np.zeros_like(x)
    for ch in range(2):
        ir = rng.standard_normal(ir_n) * np.exp(-it * 6.9 / decay)
        ir = lp(ir, 5000); ir[0] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        out[:, ch] = fftconvolve(x[:, ch], ir)[: len(x)]
    return x * (1 - mix) + out * mix

gains = {"drums": 1.0, "tombak": 0.7, "bass": 1.0, "keys": 1.0, "lead": 1.8, "santur": 2.4, "pad": 1.0, "fx": 0.8}
mix = np.zeros((N, 2))
bus["santur"] = reverb(bus["santur"], 2.2, 0.35)
bus["lead"] = reverb(bus["lead"], 1.6, 0.25)
bus["keys"] = reverb(bus["keys"], 1.4, 0.2)
bus["pad"] = reverb(bus["pad"], 3.0, 0.4)
bus["tombak"] = reverb(bus["tombak"], 0.9, 0.15)
bus["bass"] = lp(bus["bass"], 900)
# sidechain-ish duck of bass/pad on kicks is skipped; gentle glue instead
for k, g in gains.items():
    mix += bus[k] * g
    for nm, rg in [('intro', (0, 8)), ('drop', (8, 16)), ('B', (16, 24))]:
        seg = bus[k][int(rg[0]*BAR*SR):int(rg[1]*BAR*SR)] * g
        print(k, nm, 'rms_db %.1f' % (20*np.log10(np.sqrt(np.mean(seg**2))+1e-9)))
# intro filter sweep: low-pass opening over the intro/build
cut = np.interp(np.arange(N) / SR, [0, 4 * BAR, 8 * BAR, 8 * BAR + 0.01], [700, 2500, 9000, 20000])
# apply sweep in blocks
blk = 2048
y = mix.copy()
zi = np.zeros((1, 2, 2))
end = int(8 * BAR * SR)
for i in range(0, end, blk):
    sos = butter(1, min(cut[i], SR * 0.45), btype="low", fs=SR, output="sos")
    y[i:i + blk], zi = sosfilt(sos, mix[i:i + blk], axis=0, zi=zi)
# crossfade back to the dry mix right at the drop
xf = int(0.02 * SR); e2 = min(end + blk, N)
mix = hp(y, 28)
mix = np.tanh(mix * 1.2) / 1.2
# final fade over the tail
fade_n = int(4.0 * SR)
mix[-fade_n:] *= np.linspace(1, 0, fade_n)[:, None] ** 1.5
mix /= np.max(np.abs(mix)) * 1.05
pcm = (mix * 32767).astype(np.int16)
with wave.open(sys.argv[1] if len(sys.argv) > 1 else "theme_raw.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print("bars", NBARS, "bar_sec", BAR, "drop_at", 8 * BAR, "outro_at", OUTRO[0] * BAR, "len", N / SR)
