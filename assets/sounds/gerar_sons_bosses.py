# Gera os sons do dragão e da cobra por síntese (sem samples de terceiros).
import numpy as np, subprocess, os, wave
SR = 44100; rng = np.random.default_rng(7); OUT = os.path.dirname(os.path.abspath(__file__))
def t_(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.standard_normal(int(SR * d))
def band(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    m = np.clip(np.minimum((f - lo) / (lo * 0.3 + 1), (hi - f) / (hi * 0.3 + 1)), 0, 1); return np.fft.irfft(X * m, len(x))
def sweep_band(x, lo0, lo1, width, chunks=40):
    out = np.zeros_like(x); n = len(x); w = np.hanning(2 * (n // chunks))
    hop = n // chunks
    for i in range(chunks * 2 - 1):
        a = i * hop // 2; seg = x[a:a + len(w)]
        if len(seg) < len(w): break
        c = lo0 + (lo1 - lo0) * (i / (chunks * 2)); out[a:a + len(w)] += band(seg * w, c, c + width)
    return out
def env(n, att, rel, shape=2.0):
    e = np.ones(n); a = int(att * SR); r = int(rel * SR)
    if a: e[:a] = np.linspace(0, 1, a) ** 0.6
    if r: e[-r:] = np.linspace(1, 0, r) ** shape
    return e
def norm(x, peak=0.9): return x / (np.max(np.abs(x)) + 1e-9) * peak
def save(name, x):
    x = norm(x); w = os.path.join(OUT, name + ".wav")
    with wave.open(w, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, name + ".ogg")], check=True); os.remove(w)
def click(f0, d=0.018, q=40):
    t = t_(d); return np.sin(2 * np.pi * f0 * t) * np.exp(-t * q * 10) + 0.4 * noise(d) * np.exp(-t * 600)

def lowpass(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(X / np.sqrt(1 + (f / fc) ** 4), len(x))
# DRAGÃO
# asa: golpe grave de ar ("vuuump") — ruído grave com envelope rápido e leve tom de pano
d = 0.6; t = t_(d); x = lowpass(noise(d), 260) * np.exp(-((t - 0.12) / 0.09) ** 2) * 3 + 0.25 * band(noise(d), 300, 900) * np.exp(-((t - 0.14) / 0.08) ** 2)
x += 0.5 * np.sin(2 * np.pi * (55 + 30 * np.exp(-t * 12)) * t) * np.exp(-((t - 0.12) / 0.1) ** 2)
save("dragao_asa", x)
# fogo: rugido de chamas — grave contínuo + chiado + estalos
d = 2.2; t = t_(d); x = lowpass(noise(d), 500) * 2.2 + 0.6 * band(noise(d), 1500, 6000) * (0.7 + 0.3 * np.sin(2 * np.pi * 9 * t))
for k in range(70):
    i = int(rng.uniform(0, d - 0.02) * SR); c = band(noise(0.012), 2000, 8000) * np.exp(-t_(0.012) * 400); x[i:i + len(c)] += c * rng.uniform(0.3, 1.2)
save("dragao_fogo", x * env(len(t), 0.12, 0.6, 1.5))
# rugido: voz grave com vibrato e formantes + ruído rouco
d = 2.0; t = t_(d); f0 = 75 * (1 + 0.35 * np.sin(np.pi * t / d)) * (1 + 0.03 * np.sin(2 * np.pi * 6 * t))
ph = 2 * np.pi * np.cumsum(f0) / SR; x = sum(np.sin(k * ph) / k for k in range(1, 30))
x = 0.6 * band(x, 250, 1100) + 0.3 * band(x, 1800, 2800) + 0.5 * lowpass(noise(d), 1200) * (0.6 + 0.4 * np.sin(ph * 0.5))
x = np.tanh(2.0 * x / np.max(np.abs(x))) * env(len(t), 0.15, 0.7, 1.4)
save("dragao_rugido", x)
# COBRA
d = 1.8; t = t_(d); x = band(noise(d), 3500, 10000) + 0.3 * band(noise(d), 1800, 3500)
save("cobra_sibilo", x * env(len(t), 0.08, 0.8, 1.3))
d = 0.5; t = t_(d); x = band(noise(d), 3000, 9000) * np.exp(-t * 7) + 0.9 * sweep_band(noise(d), 4000, 600, 1500) * env(len(t), 0.005, 0.3)
c = band(noise(0.03), 600, 4000) * np.exp(-t_(0.03) * 150); i = int(0.18 * SR); x[i:i + len(c)] += 1.5 * c
save("cobra_bote", x)
# rastejar: escamas raspando no chão (loop de 2 s, emendado)
d = 2.0; t = t_(d); x = band(noise(d), 400, 2500) * (0.55 + 0.45 * np.sin(2 * np.pi * 1.5 * t) ** 2) + 0.2 * band(noise(d), 3000, 7000)
n = int(0.1 * SR); x[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n); x = x[:-n]
save("cobra_rastejar", x * 0.5)
print("ok", sorted(f for f in os.listdir(OUT) if f.endswith(".ogg")))
