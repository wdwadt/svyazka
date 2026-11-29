"""Генерирует все звуки боя в assets/sfx (44.1 кГц, моно, 16 бит).

Дождь отдельно: он длинный и стерео, поэтому пишется в OGG (assets/sfx/rain.ogg) —
иначе WAV весит два мегабайта. Кодирование через ffmpeg, он есть в PATH.

Запуск: python tools/gen_sfx.py
Зависимости: numpy, scipy, ffmpeg.
"""

import os
import shutil
import subprocess
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sfx")
FFMPEG = shutil.which("ffmpeg")

rng = np.random.default_rng(12345)


# --------------------------------------------------------------- утилиты ---

def tvec(seconds):
    return np.arange(int(seconds * SR), dtype=np.float64) / SR


def noise(seconds, seed=None):
    r = np.random.default_rng(seed) if seed is not None else rng
    return r.standard_normal(int(seconds * SR))


def lp(x, fc, order=2):
    b, a = signal.butter(order, min(0.99, fc / (SR * 0.5)), btype="low")
    return signal.lfilter(b, a, x)


def hp(x, fc, order=2):
    b, a = signal.butter(order, max(0.001, fc / (SR * 0.5)), btype="high")
    return signal.lfilter(b, a, x)


def bp(x, lo, hi, order=2):
    b, a = signal.butter(order, [max(0.001, lo / (SR * 0.5)), min(0.99, hi / (SR * 0.5))], btype="band")
    return signal.lfilter(b, a, x)


def atk_decay(n, attack=0.004, decay=0.10, power=1.0):
    """Огибающая: короткая атака и экспоненциальный спад."""
    t = np.arange(n) / SR
    a = np.clip(t / max(1e-5, attack), 0.0, 1.0)
    return (a ** power) * np.exp(-t / max(1e-5, decay))


def sweep(n, f0, f1, decay, shape=1.0):
    """Тон с падающей частотой (удар, взрыв, шаг)."""
    t = np.arange(n) / SR
    k = np.clip(t / max(1e-5, t[-1]), 0.0, 1.0) ** shape
    f = f0 + (f1 - f0) * k
    ph = 2.0 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / max(1e-5, decay))


def place(buf, part, start, gain=1.0):
    """Добавить кусок в буфер с обрезкой по границам."""
    i0 = int(start * SR)
    if i0 >= len(buf):
        return
    n = min(len(part), len(buf) - i0)
    buf[i0:i0 + n] += part[:n] * gain


def tail(x, seconds, decay=0.35, seed=7):
    """Дешёвое «эхо окопа»: несколько затухающих копий с фильтром."""
    n = int(seconds * SR)
    out = np.zeros(len(x) + n)
    out[:len(x)] = x
    for k, d in ((1, 0.055), (2, 0.115), (3, 0.19)):
        g = decay ** k
        part = lp(x, 1800) * g
        off = int(d * SR)
        out[off:off + len(part)] += part[:len(out) - off]
    return out[:len(x)]


def soften(x, peak=0.9):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m
    x = np.tanh(x * 1.15) / np.tanh(1.15)  # мягкий лимитер вместо клиппинга
    return x * peak


def write(name, x, peak=0.9):
    os.makedirs(OUT, exist_ok=True)
    x = soften(x, peak)
    pcm = np.clip(x, -1.0, 1.0)
    pcm = (pcm * 32767.0).astype("<i2")
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("%-16s %5.2f сек  %6.1f КБ" % (name, len(x) / SR, os.path.getsize(path) / 1024))


def write_ogg(name, x, quality=4):
    """Стерео (или моно) массив -> OGG через ffmpeg."""
    if not FFMPEG:
        raise SystemExit("ffmpeg не найден в PATH")
    os.makedirs(OUT, exist_ok=True)
    x = np.atleast_2d(np.asarray(x, dtype=np.float64))
    if x.shape[0] > x.shape[1]:
        x = x.T
    tmp = os.path.join(tempfile.gettempdir(), "svyazka_ogg_src.wav")
    pcm = np.clip(x.T, -1.0, 1.0)
    with wave.open(tmp, "wb") as w:
        w.setnchannels(pcm.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((pcm * 32767.0).astype("<i2").tobytes())
    path = os.path.join(OUT, name)
    subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis",
                    "-qscale:a", str(quality), path], check=True)
    os.remove(tmp)
    print("%-16s %5.2f сек  %6.1f КБ" % (name, pcm.shape[0] / SR, os.path.getsize(path) / 1024))


# ------------------------------------------------------------------ бой ---

def sound_shot(variant=0):
    """Выстрел. Три варианта с разным весом — очередь не звучит одинаково."""
    if variant == 1:      # тяжелее и ниже
        crack_lo, crack_hi, thump0, thump1 = 500.0, 4200.0, 250.0, 62.0
        body_g, crack_g, decay = 1.0, 1.0, 0.045
    elif variant == 2:    # суше и злее
        crack_lo, crack_hi, thump0, thump1 = 900.0, 8500.0, 180.0, 84.0
        body_g, crack_g, decay = 0.45, 1.5, 0.028
    else:                 # базовый
        crack_lo, crack_hi, thump0, thump1 = 700.0, 6500.0, 200.0, 70.0
        body_g, crack_g, decay = 0.75, 1.25, 0.035
    seed0 = 11 + variant * 10
    n = int(0.24 * SR)
    t = np.arange(n) / SR
    crack = bp(noise(0.24, seed0), crack_lo, crack_hi) * np.exp(-t / 0.014)
    body = lp(noise(0.24, seed0 + 1), 1400.0) * np.exp(-t / decay)
    thump = sweep(n, thump0, thump1, 0.045)
    air = hp(noise(0.24, seed0 + 2), 3000.0) * np.exp(-t / 0.05) * 0.3
    x = crack * crack_g + body * body_g + thump * 0.55 + air
    return tail(x, 0.18, 0.22)


def sound_deflect():
    """Пуля не взяла рашенного: звонкий рикошет, сразу понятно «не пробил»."""
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    clink = np.sin(2 * np.pi * 2480.0 * t) * np.exp(-t / 0.035)
    clink += np.sin(2 * np.pi * 3710.0 * t) * np.exp(-t / 0.022) * 0.6
    spark = hp(noise(0.22, 113), 4000.0) * np.exp(-t / 0.012) * 0.5
    return clink * 0.7 + spark


def sound_friendly():
    """Свой попал в своего: тяжёлый мокрый удар, ни с чем не спутать."""
    n = int(0.55 * SR)
    t = np.arange(n) / SR
    thud = sweep(n, 170.0, 62.0, 0.10)
    wet = bp(noise(0.55, 21), 250.0, 2500.0) * np.exp(-t / 0.06)
    squelch = bp(noise(0.55, 22), 700.0, 3000.0) * np.exp(-t / 0.022) * 0.45
    ring = np.sin(2 * np.pi * 620.0 * t) * np.exp(-t / 0.16) * 0.18
    cloth = bp(noise(0.55, 23), 200.0, 1200.0) * np.exp(-t / 0.13) * 0.55
    return tail(thud * 0.75 + wet * 1.35 + squelch + ring + cloth, 0.2, 0.25)


def sound_enemy_hit():
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    x = bp(noise(0.13, 31), 700.0, 4200.0) * np.exp(-t / 0.017)
    grit = bp(noise(0.13, 32), 250.0, 1200.0) * np.exp(-t / 0.03) * 0.55
    return x + grit


def sound_enemy_die():
    n = int(0.75 * SR)
    t = np.arange(n) / SR
    gravel = bp(noise(0.75, 41), 250.0, 2600.0) * np.exp(-t / 0.10) * 1.4
    fall = sweep(n, 280.0, 62.0, 0.16, shape=0.6)
    thud = lp(noise(0.75, 42), 260.0) * np.exp(-t / 0.14)
    breath = hp(noise(0.75, 43), 2200.0) * np.exp(-t / 0.05) * 0.25
    return tail(gravel * 0.8 + fall * 0.5 + thud * 0.8 + breath, 0.25, 0.3)


def sound_squad_hit():
    """Раненый боец: удар в грудь, глухо и надолго."""
    n = int(1.05 * SR)
    t = np.arange(n) / SR
    sub = sweep(n, 78.0, 34.0, 0.16)
    boom = lp(noise(1.05, 51), 400.0) * np.exp(-t / 0.18)
    body = bp(noise(1.05, 52), 150.0, 1600.0) * np.exp(-t / 0.075)
    metal = np.sin(2 * np.pi * 430.0 * t) * np.exp(-t / 0.09) * 0.15
    groan = sweep(n, 210.0, 90.0, 0.35, shape=0.4) * 0.25
    return tail(sub * 0.85 + boom * 0.7 + body * 1.5 + metal + groan, 0.3, 0.3)


def sound_radio():
    """Щелчок рации: клик, короткий шум и писк несущей."""
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    click = hp(noise(0.16, 61), 2600.0) * np.exp(-t / 0.0035)
    hiss = bp(noise(0.16, 62), 1200.0, 3400.0) * np.exp(-t / 0.045) * 0.5
    squelch = np.sin(2 * np.pi * 1180.0 * t) * np.exp(-t / 0.05) * 0.25
    return click + hiss + squelch


def sound_heartbeat():
    n = int(1.05 * SR)
    out = np.zeros(n)
    for start, amp in ((0.0, 1.0), (0.35, 0.72)):
        part = lp(sweep(int(0.3 * SR), 60.0, 32.0, 0.09), 220.0)
        place(out, part, start, amp)
    return out


def sound_artillery():
    """Далёкий разрыв: сначала удар, потом долгий раскат."""
    n = int(3.2 * SR)
    t = np.arange(n) / SR
    crack = lp(noise(3.2, 71), 1600.0) * np.exp(-t / 0.045)
    crump = bp(noise(3.2, 75), 180.0, 1300.0) * np.exp(-t / 0.28)
    rumble = lp(noise(3.2, 72), 240.0) * np.exp(-t / 0.85)
    rumble2 = bp(noise(3.2, 73), 90.0, 700.0) * np.exp(-t / 0.55) * 0.6
    sub = sweep(n, 52.0, 26.0, 0.7)
    echo = lp(noise(3.2, 74), 380.0) * np.exp(-t / 1.4) * 0.35
    slap = bp(noise(3.2, 76), 300.0, 1400.0) * np.exp(-t / 0.12) * 0.55
    return crack * 0.9 + crump * 1.5 + slap + rumble * 0.85 + rumble2 + sub * 0.7 + echo


def sound_thunder():
    n = int(4.5 * SR)
    t = np.arange(n) / SR
    wob = 0.6 + 0.4 * np.sin(2 * np.pi * 0.7 * t) * np.sin(2 * np.pi * 0.23 * t)
    rumble = lp(noise(4.5, 81), 180.0) * np.exp(-t / 1.6) * wob
    mid = bp(noise(4.5, 84), 150.0, 900.0) * np.exp(-t / 1.1) * wob * 1.7
    crack = lp(noise(4.5, 82), 1000.0) * np.exp(-t / 0.06) * 0.3
    sub = sweep(n, 44.0, 22.0, 1.3) * 0.8
    far = lp(noise(4.5, 83), 300.0) * np.exp(-t / 2.4) * 0.4
    return crack + rumble + mid + sub + far


def sound_boss_roar():
    """Главарь орёт: рык с вибрато и «металлом» в голосе."""
    n = int(1.9 * SR)
    t = np.arange(n) / SR
    f = 68.0 + 9.0 * np.sin(2 * np.pi * 4.5 * t) + 40.0 * np.exp(-t / 0.5)
    saw = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR)
    growl = bp(saw, 90.0, 1400.0)
    form = bp(saw, 700.0, 1800.0) * 0.5
    breath = bp(noise(1.9, 91), 500.0, 3500.0) * 0.35
    env = atk_decay(n, 0.09, 0.75, power=0.6)
    return (growl + form + breath) * env



def sound_knife():
    """Нож: вынули из ножен (звон), резанули верёвку, и глухой удар в конце."""
    n = int(1.0 * SR)
    t = np.arange(n) / SR
    shing = bp(noise(1.0, 131), 2800.0, 9000.0) * np.exp(-t / 0.055) * 0.7
    ring = (np.sin(2 * np.pi * 2650.0 * t) * 0.5 + np.sin(2 * np.pi * 3940.0 * t) * 0.3)
    ring = ring * np.exp(-t / 0.10)
    cut = bp(noise(1.0, 132), 500.0, 2600.0) * np.exp(-t / 0.03) * 0.5
    thud = sweep(n, 96.0, 44.0, 0.16) * 0.55
    return tail(shing + ring + cut, 0.2, 0.25) * 0.9 + thud

def sound_rain(seconds=12.0):
    """Дождь: широкий «шумовой» слой + частая мелкая дробь по земле.

    Ошибка прежнего звука: капли были синусами по 2 кГц с очень быстрым спадом —
    получался стук в наушники. Здесь каждая капля — короткий кусок шумового
    спектра, а «шипение» дождя сделано отдельным слоем 2–9 кГц.
    """
    n = int(seconds * SR)
    total = n + int(3.0 * SR)
    t = np.arange(total) / SR

    # спектральная форма: розовый шум с подъёмом в области шипения
    def shaped(seed):
        r = np.random.default_rng(seed)
        w = r.standard_normal(total)
        spec = np.fft.rfft(w)
        f = np.fft.rfftfreq(total, 1.0 / SR)
        f[0] = 1.0
        shape = (f ** -0.85)                            # ближе к розовому
        shape *= 1.0 / (1.0 + (f / 5200.0) ** 2)        # срез выше 5 кГц
        shape *= 1.0 / (1.0 + (200.0 / f) ** 2)         # срез ниже 200 Гц
        shape *= 1.35 + 0.65 / (1.0 + (800.0 / f) ** 2)  # подъём середины
        out = np.fft.irfft(spec * shape, total)
        return out / (np.max(np.abs(out)) or 1.0)

    left = shaped(101)
    right = shaped(202)

    # порывы ветра: медленная амплитудная модуляция, у каналов разная
    gust_l = 0.75 + 0.25 * np.sin(2 * np.pi * 0.085 * t + 0.4) * np.sin(2 * np.pi * 0.031 * t)
    gust_r = 0.75 + 0.25 * np.sin(2 * np.pi * 0.072 * t + 1.9) * np.sin(2 * np.pi * 0.043 * t)

    # шипение и шелест отдельным слоем — именно оно читается как «льёт»
    hiss_l = bp(noise(seconds + 3.0, 111), 2600.0, 7500.0) * 0.10
    hiss_r = bp(noise(seconds + 3.0, 112), 2600.0, 7500.0) * 0.10

    def drops(rate, dur_lo, dur_hi, amp_lo, amp_hi, seed):
        """Разреженная огибающая из коротких всплесков: капля = шум × огибающая."""
        r = np.random.default_rng(seed)
        env = np.zeros(total)
        count = int(rate * total / SR)
        starts = r.integers(0, max(1, total - int(dur_hi * SR) - 8), count)
        durs = r.uniform(dur_lo, dur_hi, count)
        amps = r.uniform(amp_lo, amp_hi, count)
        for start, dur, amp in zip(starts, durs, amps):
            m = max(4, int(dur * SR))
            idx = start + np.arange(m)
            keep = idx < total
            env[idx[keep]] += amp * np.exp(-np.arange(m)[keep] / (m * 0.3))
        return env

    # мелкая дробь и крупные капли — разные полосы, иначе всё сливается в шум
    fine_l = bp(noise(seconds + 3.0, 121) * drops(600, 0.004, 0.012, 0.05, 0.15, 311), 1200.0, 4200.0)
    fine_r = bp(noise(seconds + 3.0, 122) * drops(600, 0.004, 0.012, 0.05, 0.15, 312), 1200.0, 4200.0)
    big_l = bp(noise(seconds + 3.0, 123) * drops(24, 0.012, 0.030, 0.10, 0.26, 313), 300.0, 1400.0)
    big_r = bp(noise(seconds + 3.0, 124) * drops(24, 0.012, 0.030, 0.10, 0.26, 314), 300.0, 1400.0)

    # низкий «гул» под дождём: без него звук плоский
    rumble_l = lp(noise(seconds + 3.0, 404), 150.0) * 0.34
    rumble_r = lp(noise(seconds + 3.0, 405), 150.0) * 0.34

    l = left * gust_l + hiss_l + fine_l * 1.9 + big_l * 2.4 + rumble_l
    rr = right * gust_r + hiss_r + fine_r * 1.9 + big_r * 2.4 + rumble_r

    # сшиваем петлю: хвост подмешиваем в начало
    l[:int(3.0 * SR)] += l[n:n + int(3.0 * SR)]
    rr[:int(3.0 * SR)] += rr[n:n + int(3.0 * SR)]
    l, rr = l[:n], rr[:n]

    def norm(x, peak):
        m = np.max(np.abs(x)) or 1.0
        return np.tanh(x / m * 1.1) / np.tanh(1.1) * peak

    return np.stack([norm(l, 0.62), norm(rr, 0.62)])


if __name__ == "__main__":
    write("shot.wav", sound_shot(0))
    write("shot2.wav", sound_shot(1))
    write("shot3.wav", sound_shot(2))
    write("deflect.wav", sound_deflect(), peak=0.7)
    write("friendly.wav", sound_friendly())
    write("enemy_hit.wav", sound_enemy_hit())
    write("enemy_die.wav", sound_enemy_die())
    write("squad_hit.wav", sound_squad_hit())
    write("radio.wav", sound_radio())
    write("heartbeat.wav", sound_heartbeat(), peak=0.6)
    write("artillery.wav", sound_artillery())
    write("thunder.wav", sound_thunder(), peak=0.75)
    write("boss_roar.wav", sound_boss_roar(), peak=0.8)
    write("knife.wav", sound_knife(), peak=0.85)
    write_ogg("rain.ogg", sound_rain())
    old = os.path.join(OUT, "rain.wav")
    if os.path.exists(old):
        os.remove(old)
        imp = old + ".import"
        if os.path.exists(imp):
            os.remove(imp)
        print("старый rain.wav удалён")
    print("готово:", OUT)
