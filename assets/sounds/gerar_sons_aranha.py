# Gera os sons da aranha por síntese (sem samples de terceiros). Saída: assets/sounds/aranha_*.ogg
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
# 1) chiado: sibilo agressivo com chocalho
d = 1.5; t = t_(d); x = band(noise(d), 2500, 9000) * (0.75 + 0.25 * np.sin(2 * np.pi * 28 * t)) + 0.35 * band(noise(d), 900, 2200)
save("aranha_chiado", x * env(len(t), 0.06, 0.9, 1.6))
# 2) estalos rápidos (quelíceras batendo)
d = 1.1; x = np.zeros(int(SR * d)); p = 0.0
while p < d - 0.03:
    c = click(rng.uniform(1800, 3200), 0.02); i = int(p * SR); x[i:i + len(c)] += c * rng.uniform(0.6, 1)
    p += rng.uniform(0.028, 0.05)
x += 0.25 * band(noise(d), 3000, 8000) * env(len(x), 0.05, 0.6)
save("aranha_estalos", x * env(len(x), 0.01, 0.35))
# 3) passo da pata: toque seco + baque curto
d = 0.16; t = t_(d); x = click(2600, 0.016) ; x = np.pad(x, (0, len(t) - len(x)))
x += 0.8 * np.sin(2 * np.pi * (110 - 300 * t) * t) * np.exp(-t * 45) + 0.3 * band(noise(d), 300, 1500) * np.exp(-t * 60)
save("aranha_passo", x)
# 4) teia: "fwip" com varredura e estalo pegajoso
d = 0.55; t = t_(d); x = sweep_band(noise(d), 6000, 900, 1800) * env(len(t), 0.01, 0.35, 1.3)
s = np.zeros_like(t); i = int(0.38 * SR); sn = band(noise(0.08), 500, 3000) * np.exp(-t_(0.08) * 60); s[i:i + len(sn)] = sn
save("aranha_teia", x + 0.8 * s)
# 5) mordida: crocante + baque grave
d = 0.45; t = t_(d); x = np.zeros_like(t)
for k in range(6):
    i = int(rng.uniform(0, 0.12) * SR); b = band(noise(0.05), 800, 6000) * np.exp(-t_(0.05) * 90); x[i:i + len(b)] += b * rng.uniform(0.5, 1)
x += 1.1 * np.sin(2 * np.pi * (90 - 120 * t) * t) * np.exp(-t * 14)
save("aranha_mordida", x)
# 6) grito do susto: guincho dissonante com vibrato + estrondo grave
d = 1.6; t = t_(d); x = np.zeros_like(t)
for f0, det in [(620, 0), (655, 0.3), (930, 0.7), (1390, 1.1), (311, 0.2)]:
    vib = 1 + 0.035 * np.sin(2 * np.pi * (7 + det) * t); f = f0 * vib * (1 + 0.25 * np.exp(-t * 6))
    ph = 2 * np.pi * np.cumsum(f) / SR; x += (2 * ((ph / (2 * np.pi)) % 1) - 1) * (0.6 if f0 > 400 else 1.0)
x = np.tanh(2.5 * x) + 0.5 * band(noise(d), 2000, 9000) * (0.6 + 0.4 * np.sin(2 * np.pi * 30 * t))
x = band(x, 200, 9000) * env(len(t), 0.01, 0.9, 1.5)
boom = 1.4 * np.sin(2 * np.pi * (60 - 25 * t) * t) * np.exp(-t * 4)
save("aranha_grito", x + boom)
print("ok", sorted(f for f in os.listdir(OUT) if f.endswith(".ogg")))
