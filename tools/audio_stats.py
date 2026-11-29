"""Проверка сгенерированного звука: спектр, громкость, шов петли, щелчки.

Это не тест игры, а инструмент для ушей-заменителя: смотреть, что дождь
широкополосный и ровный, что петля не щёлкает, что нет клиппинга.

Запуск:
    python tools/audio_stats.py                     # все файлы в assets/sfx и assets/music
    python tools/audio_stats.py assets/sfx/rain.ogg
"""

import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100


def load(path):
    """Читает wav/ogg в float32 [канал, отсчёт]."""
    if path.lower().endswith(".ogg"):
        tmp = os.path.join(tempfile.gettempdir(), "audio_stats_tmp.wav")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, tmp], check=True)
        path = tmp
    with wave.open(path, "rb") as w:
        n = w.getnframes()
        ch = w.getnchannels()
        raw = np.frombuffer(w.readframes(n), dtype="<i2").astype(np.float64) / 32768.0
    return raw.reshape(-1, ch).T


def db(x):
    return 20.0 * np.log10(max(1e-9, x))


def report(path):
    x = load(path)
    mono = x.mean(axis=0)
    peak = np.max(np.abs(x))
    rms = np.sqrt(np.mean(mono ** 2))
    clip = float(np.mean(np.abs(x) > 0.999))    # спектральный центроид и доля энергии ниже 300 Гц / выше 2 кГц
    spec = np.abs(np.fft.rfft(mono * np.hanning(len(mono))))
    f = np.fft.rfftfreq(len(mono), 1.0 / SR)
    e = spec ** 2 + 1e-12
    centroid = float((f * e).sum() / e.sum())
    low = float(e[f < 300].sum() / e.sum())
    high = float(e[f > 2000].sum() / e.sum())
    band_hi = float(e[(f > 3000) & (f < 9000)].sum() / e.sum())
    # «щёлчок петли»: разрыв между последним и первым отсчётом
    seam = abs(float(mono[-1] - mono[0]))
    # атака: первые 120 мс — так слышно, «щёлкает» звук или «бьёт»
    att = mono[:int(0.12 * SR)]
    aspec = np.abs(np.fft.rfft(att * np.hanning(len(att))))
    af = np.fft.rfftfreq(len(att), 1.0 / SR)
    ae = aspec ** 2 + 1e-12
    attack_centroid = float((af * ae).sum() / ae.sum())
    # транзиентность: насколько резкие пики относительно среднего
    env = np.abs(mono)
    k = int(0.01 * SR)
    env = np.convolve(env, np.ones(k) / k, mode="same")
    crest = float(env.max() / (env.mean() + 1e-9))
    print("%-22s %5.2f с  пик %+5.1f дБ  RMS %+5.1f дБ  клип %.4f%%  центр %5.0f Гц"
          % (os.path.basename(path), len(mono) / SR, db(peak), db(rms), clip * 100, centroid))
    print("%-22s низ<300 %4.1f%%  верх>2к %4.1f%%  3–9к %4.1f%%  шов %+.4f  крест %4.1f  атк %5.0f Гц"
          % ("", low * 100, high * 100, band_hi * 100, seam, crest, attack_centroid))
    bands = [(30, 150), (150, 400), (400, 1200), (1200, 3000), (3000, 8000)]
    levels = []
    for lo, hi in bands:
        sc = band(mono, lo, hi)
        levels.append("%d–%d: %+5.1f" % (lo, hi, db(np.sqrt(np.mean(sc ** 2)))))
    print("%-22s полосы дБ  %s" % ("", "  ".join(levels)))


def band(x, lo, hi):
    sos = signal.butter(4, [lo / (SR * 0.5), min(0.99, hi / (SR * 0.5))], btype="band", output="sos")
    return signal.sosfilt(sos, x)


def main():
    args = sys.argv[1:]
    if args:
        for p in args:
            report(p)
        return 0
    for sub in ("assets/sfx", "assets/music"):
        d = os.path.join(ROOT, sub)
        if not os.path.isdir(d):
            continue
        print("== %s ==" % sub)
        for name in sorted(os.listdir(d)):
            if name.lower().endswith((".wav", ".ogg")):
                report(os.path.join(d, name))
        print()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
