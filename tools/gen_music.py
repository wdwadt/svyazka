"""Генерирует музыку боссов в assets/music (OGG, стерео, 44.1 кГц).

Две темы, обе — идеальные петли:
  boss_1.ogg — «Главарь»: 100 BPM, ре минор. Тайко, бас-остинато, струнная
               шестнадцатая, медные стабы, хор, большой зал.
  boss_2.ogg — «Солнце»: 140 BPM, пульс лучами, хор, литавры, райзеры.

Чтобы звучало «эпично», а не как зацикленный аккорд, в треке есть слои,
которые входят по очереди (интро → сборка → главная тема → слом), общий
реверб-зал на всё и сжатие по громкости. Стык петли бесшовный: события
заворачиваются по кругу, у тянущихся тонов на длине петли целое число
периодов, а хвост зала подмешивается в начало.

Запуск: python tools/gen_music.py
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
OUT = os.path.join(ROOT, "assets", "music")
FFMPEG = shutil.which("ffmpeg")

NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
         "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def note(name):
    """«D2» -> частота в герцах."""
    pc, octave = name[:-1], int(name[-1])
    midi = 12 * (octave + 1) + NAMES[pc]
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def t_arr(n):
    return np.arange(n) / SR


def lp(x, fc, order=2):
    b, a = signal.butter(order, min(0.99, fc / (SR * 0.5)), btype="low")
    return signal.lfilter(b, a, x)


def hp(x, fc, order=2):
    b, a = signal.butter(order, max(0.001, fc / (SR * 0.5)), btype="high")
    return signal.lfilter(b, a, x)


def bp(x, lo, hi, order=2):
    b, a = signal.butter(order, [max(0.001, lo / (SR * 0.5)), min(0.99, hi / (SR * 0.5))],
                         btype="band")
    return signal.lfilter(b, a, x)


def env_adsr(n, a=0.005, d=0.05, s=0.7, r=0.1):
    e = np.ones(n)
    ai, di, ri = max(1, int(a * SR)), max(1, int(d * SR)), max(1, int(r * SR))
    ai = min(ai, n)
    e[:ai] = np.linspace(0.0, 1.0, ai)
    if ai + di < n:
        e[ai:ai + di] = np.linspace(1.0, s, di)
        e[ai + di:] = s
    ri = min(ri, n)
    e[n - ri:] *= np.linspace(1.0, 0.0, ri)
    return e


def env_perc(n, attack=0.002, decay=0.12, power=1.0):
    t = t_arr(n)
    return np.clip(t / max(1e-6, attack), 0.0, 1.0) ** power * np.exp(-t / max(1e-6, decay))


def wrap_place(body, part, start, gain=1.0, pan=0.0):
    """Кладёт кусок в стерео-буфер с заворотом через край (бесшовная петля)."""
    n = len(body[0])
    i0 = int(start) % n
    idx = (i0 + np.arange(len(part))) % n
    gl = gain * np.cos((pan + 1.0) * np.pi / 4.0)
    gr = gain * np.sin((pan + 1.0) * np.pi / 4.0)
    np.add.at(body[0], idx, part * gl)
    np.add.at(body[1], idx, part * gr)


def periodic(freq, seconds, phase=0.0):
    """Тон, у которого на длине петли целое число периодов: стык без щелчка."""
    n = int(round(seconds * SR))
    cycles = max(1, int(round(freq * seconds)))
    f = cycles / seconds
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * f * t + phase)


# ---------------------------------------------------------------- зал ---

def make_ir(seconds=2.6, decay=0.5, seed=9, lp_hz=7000.0):
    n = int(seconds * SR)
    r = np.random.default_rng(seed)
    t = t_arr(n)
    ir = r.standard_normal(n) * np.exp(-t / decay)
    ir = lp(ir, lp_hz)
    pre = int(0.02 * SR)
    ir[:pre] *= np.linspace(0.0, 1.0, pre)
    return ir / np.sqrt(np.sum(ir ** 2))


def reverb(mix, wet=0.32, seconds=2.6, decay=0.5):
    """Зал на всю шину: свёртка с шумовым импульсом, хвост заворачивается в начало."""
    dry_norm = [ch / (np.max(np.abs(ch)) or 1.0) for ch in mix]
    wet_sig = []
    for ch, seed in zip(dry_norm, (9, 17)):
        ir = make_ir(seconds, decay, seed)
        full = signal.fftconvolve(ch, ir, mode="full")
        n = len(ch)
        tail = full[n:]
        wet_ch = full[:n].copy()
        if len(tail) > 0:
            k = min(len(tail), n)
            wet_ch[:k] += tail[:k]  # хвост возвращаем в начало — петля не обрывается
        wet_sig.append(wet_ch / (np.max(np.abs(wet_ch)) or 1.0))
    return [dry_norm[0] * (1.0 - wet) + wet_sig[0] * wet,
            dry_norm[1] * (1.0 - wet) + wet_sig[1] * wet]


# ------------------------------------------------------------ инструменты ---

def drum_kick(dur=0.3, punch=1.0):
    n = int(dur * SR)
    t = t_arr(n)
    f = 130.0 * np.exp(-t / 0.032) + 46.0
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.10)
    click = hp(np.random.default_rng(1).standard_normal(n), 2200.0) * env_perc(n, 0.0005, 0.005)
    return np.tanh((body + click * 0.35) * 1.7 * punch)


def taiko(freq=64.0, dur=1.1, hard=1.0):
    """Большой барабан: удар в грудь плюс шкура и длинный низкий хвост."""
    n = int(dur * SR)
    t = t_arr(n)
    f = freq * (0.55 + 0.45 * np.exp(-t / 0.06))
    low = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.30)
    sub = np.sin(2 * np.pi * freq * 0.5 * t) * np.exp(-t / 0.45) * 0.6
    skin = bp(np.random.default_rng(2).standard_normal(n), 120.0, 1600.0) * env_perc(n, 0.001, 0.045)
    crack = hp(np.random.default_rng(3).standard_normal(n), 3000.0) * env_perc(n, 0.0004, 0.006) * 0.5
    return np.tanh((low + sub + skin * 0.5 + crack) * 1.5 * hard)


def timpani(freq=98.0, dur=1.6):
    n = int(dur * SR)
    t = t_arr(n)
    f = freq * (0.92 + 0.08 * np.exp(-t / 0.2))
    tone = (np.sin(2 * np.pi * np.cumsum(f) / SR)
            + 0.3 * np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR))
    return tone * np.exp(-t / 0.55) * env_perc(n, 0.004, 0.4)


def metal_hit(dur=0.9, seed=5):
    n = int(dur * SR)
    t = t_arr(n)
    r = np.random.default_rng(seed)
    noise = bp(r.standard_normal(n), 400.0, 3200.0) * np.exp(-t / 0.05)
    ring = (np.sin(2 * np.pi * 523.0 * t) + 0.6 * np.sin(2 * np.pi * 781.0 * t)
            + 0.4 * np.sin(2 * np.pi * 1187.0 * t)) * np.exp(-t / 0.2) * 0.45
    return noise + ring


def clap(dur=0.26, seed=3):
    n = int(dur * SR)
    r = np.random.default_rng(seed)
    out = np.zeros(n)
    for off in (0.0, 0.009, 0.018):
        part = bp(r.standard_normal(n), 900.0, 5200.0) * env_perc(n, 0.0008, 0.05)
        i = int(off * SR)
        out[i:] += part[:n - i]
    return out


def horn(freq, dur, attack=0.06, cutoff=2600.0, drive=1.2):
    """Медный стаб: пила с формантой, медленная атака, сильный корпус."""
    n = int(dur * SR)
    t = t_arr(n)
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
    saw = signal.sawtooth(2 * np.pi * freq * np.cumsum(vib) / SR)
    saw2 = signal.sawtooth(2 * np.pi * freq * 1.005 * t)
    x = lp(saw + saw2 * 0.7, cutoff)
    x = bp(x, 90.0, 4200.0)
    return np.tanh(x * drive) * env_adsr(n, attack, 0.12, 0.75, min(0.4, dur * 0.4))


def strings(freq, dur, cutoff=3200.0, attack=0.03):
    """Струнная нота со смычком: пила + шумовой смычок."""
    n = int(dur * SR)
    t = t_arr(n)
    saw = signal.sawtooth(2 * np.pi * freq * t) + 0.6 * signal.sawtooth(2 * np.pi * freq * 1.004 * t)
    bow = bp(np.random.default_rng(21).standard_normal(n), 1500.0, 6000.0) * 0.12
    x = lp(saw + bow, cutoff)
    e = env_adsr(n, attack, 0.08, 0.8, min(0.18, dur * 0.4))
    return x * e


def choir(freqs, dur, attack=0.6, release=1.0):
    """Хор: несколько расстроенных пил через форманты гласной."""
    n = int(dur * SR)
    t = t_arr(n)
    out = np.zeros(n)
    r = np.random.default_rng(33)
    for f in freqs:
        for k in (-6, -2, 0, 2, 6):
            ff = f * (1.0 + k * 0.0018)
            out += signal.sawtooth(2 * np.pi * ff * t + r.uniform(0, 6.28))
    out = bp(out, 260.0, 2600.0)
    # форманты «а-о»: дают ощущение голоса, а не пилы
    out = out + bp(out, 600.0, 900.0) * 0.6 + bp(out, 1000.0, 1500.0) * 0.4
    return out * env_adsr(n, attack, 0.3, 0.9, release) / (len(freqs) * 5.0)


def bass_note(freq, dur, cutoff=380.0, drive=1.4):
    n = int(dur * SR)
    t = t_arr(n)
    saw = signal.sawtooth(2 * np.pi * freq * t)
    sub = np.sin(2 * np.pi * freq * 0.5 * t) * 0.6
    x = lp(saw + sub, cutoff)
    return np.tanh(x * drive) * env_adsr(n, 0.004, 0.06, 0.6, min(0.1, dur * 0.5))


def riser(dur, lo=300.0, hi=8000.0, seed=8):
    n = int(dur * SR)
    r = np.random.default_rng(seed)
    x = r.standard_normal(n)
    low = bp(x, lo, lo * 2.5)
    high = bp(x, hi * 0.35, hi)
    k = np.linspace(0.0, 1.0, n) ** 1.6
    return (low * (1.0 - k) + high * k) * (np.linspace(0.0, 1.0, n) ** 2)


def finish(mix, wet=0.34, target_rms=0.26):
    """Зал, мягкий лимитер, нормализация по громкости."""
    mix = reverb(mix, wet=wet)
    out = [np.tanh(ch * 1.35) for ch in mix]
    peak = max(np.max(np.abs(out[0])), np.max(np.abs(out[1]))) or 1.0
    out = [o / peak for o in out]
    rms = np.sqrt((np.mean(out[0] ** 2) + np.mean(out[1] ** 2)) / 2.0) or 1.0
    k = target_rms / rms
    out = [np.tanh(o * k * 1.08) for o in out]
    peak = max(np.max(np.abs(out[0])), np.max(np.abs(out[1]))) or 1.0
    if peak > 0.97:
        out = [o * (0.97 / peak) for o in out]
    return np.stack(out)


# ------------------------------------------------------------------ темы ---

def bell(freq=196.0, dur=2.6):
    """Колокол: негармонические обертоны. Даёт «осадный», а не «весёлый» тон."""
    n = int(dur * SR)
    t = t_arr(n)
    out = np.zeros(n)
    for ratio, gain, dec in ((1.0, 1.0, 1.1), (2.0, 0.5, 0.8), (2.41, 0.45, 0.6),
                             (3.0, 0.3, 0.45), (4.51, 0.22, 0.3), (5.43, 0.14, 0.2)):
        out += np.sin(2 * np.pi * freq * ratio * t + ratio) * gain * np.exp(-t / dec)
    strike = hp(np.random.default_rng(404).standard_normal(n), 2500.0) * env_perc(n, 0.001, 0.02) * 0.4
    return np.tanh((out + strike) * 0.8)


def screech(freq=1180.0, dur=3.0):
    """Высокий дрожащий кластер: две ноты в полутоне плюс тритон. Классическая тревога."""
    n = int(dur * SR)
    t = t_arr(n)
    trem = 0.6 + 0.4 * np.sin(2 * np.pi * 9.0 * t) * np.sin(2 * np.pi * 0.7 * t)
    a = np.sin(2 * np.pi * freq * t)
    b = np.sin(2 * np.pi * freq * 1.0595 * t)   # полутон вверх
    c = np.sin(2 * np.pi * freq * 1.4983 * t)   # тритон
    return (a + b * 0.8 + c * 0.5) * trem * env_adsr(n, 1.2, 0.4, 0.7, 1.4) * 0.1


def boss_one():
    """«Главарь»: 100 BPM, 16 тактов, ре минор, тяжёлый марш с хором."""
    bpm = 100.0
    beat = 60.0 / bpm
    bar = beat * 4.0
    bars = 16
    n = int(round(bar * bars * SR)) + 1
    L = n / SR
    mix = [np.zeros(n), np.zeros(n)]

    def at(b, k=0.0):
        return (b * bar + k * beat) * SR

    # гармония — фригийский ужас, а не «героический» мажор:
    # Dm с малой секундой (D–E♭–F–A), затем B♭m, Ddim и Cm. Никаких F и C.
    prog = [["D3", "D#3", "F3", "A3"], ["A#2", "C#3", "F3", "G#3"],
            ["D3", "F3", "G#3", "A3"], ["C3", "D#3", "G3", "A3"]] * 4

    # 0. высокий дрожащий кластер: полутон + тритон. Тихо, но грызёт всё время
    wrap_place(mix, screech(1180.0, L), 0.0, 0.9, pan=-0.15)
    wrap_place(mix, screech(1245.0, L), 0.0, 0.7, pan=0.25)

    # 1. дрон: фундамент + тритон сверху. Тритон — главная «нехорошая» нота
    drone = (periodic(note("D1"), L) * 0.10 + periodic(note("D2"), L) * 0.05
             + periodic(note("G#2"), L) * 0.035)
    mix[0] += drone * 1.05
    mix[1] += drone * 0.95

    # 2. хор: подушка на четыре такта, входит со 2-го четырёхтакта
    for i, ch in enumerate(prog):
        if i < 1:
            continue
        wrap_place(mix, choir([note(x) for x in ch], bar * 4.0, attack=0.7, release=1.2),
                   at(i * 4), 0.8, pan=-0.2)
        wrap_place(mix, choir([note(x) for x in ch], bar * 4.0, attack=0.9, release=1.4),
                   at(i * 4) + 1200, 0.55, pan=0.3)

    # 3. тайко: сначала редкие удары, потом полный рисунок
    for b in range(bars):
        if b < 4:
            for k in (0.0, 2.5):
                wrap_place(mix, taiko(58.0 + (b % 2) * 4.0, 1.0), at(b, k), 0.6)
        elif b % 4 != 3:
            for k, g in ((0.0, 1.0), (1.5, 0.5), (2.0, 0.8), (3.5, 0.6)):
                wrap_place(mix, taiko(60.0 + (b % 3) * 3.0, 1.0), at(b, k), 0.62 * g)
        else:
            # последний такт фразы почти пустой: пауза давит сильнее удара
            wrap_place(mix, taiko(52.0, 1.6), at(b, 0.0), 0.5)
        if b in (7, 15):
            for i in range(6):  # раскат литавр перед сменой части
                wrap_place(mix, timpani(96.0 + i * 2.0, 1.4), at(b, 3.0 + i * 0.16), 0.35 + i * 0.05)

    # 4. бас-остинато восьмыми, со 2-го такта
    riff = ["D2", "D2", "D2", "D2", "D#2", "D2", "D2", "G#2"]
    for b in range(bars):
        if b < 1:
            continue
        for i, nm in enumerate(riff):
            g = 0.34 if i % 2 == 0 else 0.22
            if b >= 4 and i % 4 == 2:
                g *= 1.25
            wrap_place(mix, bass_note(note(nm), beat * 0.46, cutoff=520.0), at(b, i * 0.5), g)

    # 5. струнная шестнадцатая: главный «напряжённый» слой, входит с 5-го такта
    for b in range(4, bars):
        ch = prog[b]
        for i in range(16):
            nm = [ch[0], ch[1], ch[0], ch[2]][i % 4]
            oct_nm = nm[:-1] + str(int(nm[-1]) + 1)
            g = 0.3 if i % 2 == 0 else 0.18
            wrap_place(mix, strings(note(oct_nm), beat * 0.24, cutoff=2600.0), at(b, i * 0.25),
                       g, pan=(-0.4 if i % 2 else 0.4))

    # 6. медные «стоны» на слабых долях: не фанфара, а нарастающая угроза
    for b in range(4, bars):
        for k in (1.5, 3.5):
            gain = 0.42 if b < 12 else 0.52
            for nm in prog[b]:
                wrap_place(mix, horn(note(nm), beat * 1.3, attack=0.28), at(b, k), gain, pan=0.15)
        # колокол на каждой фразе, к концу — чаще
        if b % 4 == 0:
            wrap_place(mix, bell(note("D3"), 2.6), at(b), 0.34, pan=-0.25)
        if b >= 12:
            wrap_place(mix, bell(note("A#2"), 2.6), at(b, 2.0), 0.26, pan=0.3)

    # 7. металл: с 9-го такта на 2 и 4, индустриальная краска
    for b in range(8, bars):
        wrap_place(mix, metal_hit(), at(b, 1.0), 0.46, pan=-0.45)
        wrap_place(mix, metal_hit(0.7, seed=15), at(b, 3.0), 0.36, pan=0.45)
        wrap_place(mix, clap(0.2, seed=31), at(b, 2.0), 0.3, pan=0.1)

    # 7б. шейкер восьмыми: даёт «воздух», без него марш звучит глухо
    for b in range(2, bars):
        for k in range(8):
            sh = hp(np.random.default_rng(400 + k).standard_normal(int(0.06 * SR)), 5200.0)
            sh = sh * env_perc(len(sh), 0.0005, 0.012)
            wrap_place(mix, sh, at(b, k * 0.5), 0.06 if k % 2 else 0.1, pan=-0.3)

    # 8. «топот»: бочка на 1, в конце фраз двойная
    for b in range(4, bars):
        wrap_place(mix, drum_kick(), at(b, 0.0), 0.5)
        if b % 4 == 3:
            wrap_place(mix, drum_kick(0.24), at(b, 3.5), 0.4)

    return finish(mix, wet=0.36, target_rms=0.27)


def boss_two():
    """«Солнце»: 140 BPM, 16 тактов, пульс лучами, хор и литавры."""
    bpm = 140.0
    beat = 60.0 / bpm
    bar = beat * 4.0
    bars = 16
    n = int(round(bar * bars * SR)) + 1
    L = n / SR
    mix = [np.zeros(n), np.zeros(n)]

    def at(b, k=0.0):
        return (b * bar + k * beat) * SR

    # та же тревожная гармония: малая секунда и тритон, никаких мажорных F и C
    prog = [["D3", "D#3", "F3", "A3"], ["A#2", "C#3", "F3", "G#3"],
            ["D3", "F3", "G#3", "A3"], ["C3", "D#3", "G3", "A3"]] * 4

    # 0. высокий дрожащий кластер на всю петлю
    wrap_place(mix, screech(1310.0, L), 0.0, 0.85, pan=-0.2)
    wrap_place(mix, screech(1390.0, L), 0.0, 0.6, pan=0.3)

    # 1. низ и хор
    for i, ch in enumerate(prog):
        wrap_place(mix, choir([note(x) for x in ch], bar * 4.0, attack=0.5, release=0.9),
                   at(i * 4), 0.75, pan=-0.15)
        wrap_place(mix, choir([note(x) for x in ch], bar * 4.0, attack=0.7, release=1.1),
                   at(i * 4) + 800, 0.5, pan=0.35)
    for b in range(bars):
        wrap_place(mix, bass_note(note("D1"), beat * 1.1, cutoff=240.0), at(b), 0.3)

    # 2. «лучи»: шестнадцатые вспышки, но по тритону и малой секунде
    arp = ["D5", "D#5", "A4", "G#4", "D5", "F5", "G#5", "D#5"]
    for i in range(bars * 16):
        step = i % 16
        if step in (0, 2, 3, 6, 8, 10, 11, 14):
            nm = arp[(i // 2) % len(arp)]
            gain = 0.26 if step % 4 == 0 else 0.15
            wrap_place(mix, strings(note(nm), beat * 0.22, cutoff=4200.0, attack=0.006),
                       i * beat * 0.25 * SR, gain, pan=np.sin(i * 0.6) * 0.55)

    # 3. ритм: бочка, клэп, тайко-акценты; перед сменой фразы — обрыв
    for b in range(bars):
        for k in range(4):
            if b % 4 == 3 and k >= 2:
                continue   # полупустой такт: тишина работает лучше удара
            wrap_place(mix, drum_kick(0.24), at(b, k), 0.5 if k % 2 == 0 else 0.32)
        wrap_place(mix, clap(), at(b, 1.0), 0.42, pan=-0.1)
        wrap_place(mix, clap(0.24, seed=9), at(b, 3.0), 0.36, pan=0.15)
        if b % 4 == 0:
            wrap_place(mix, taiko(54.0, 1.2), at(b), 0.55)
            wrap_place(mix, bell(note("D3"), 2.8), at(b), 0.3, pan=0.25)
        if b % 4 == 3:
            for i in range(4):
                wrap_place(mix, timpani(104.0 + i * 3.0, 1.2), at(b, 3.0 + i * 0.25), 0.3 + i * 0.04)

    # 4. медные стоны вместо фанфар: тритон в аккорде, атака медленная
    for b in (4, 8, 12):
        for j, nm in enumerate(("D4", "G#4", "D#4")):
            wrap_place(mix, horn(note(nm), beat * 2.0, attack=0.3, cutoff=2600.0),
                       at(b) + j * 900, 0.3, pan=-0.25 + j * 0.25)

    # 5. райзеры перед сменами и в конце
    for b in (4, 8, 12, 15):
        wrap_place(mix, riser(bar * 1.2), at(b) - bar * 1.2 * SR, 0.3)

    # 6. шёпот сверху: не «солнечный» шиммер, а шорох с модуляцией
    shimmer = hp(np.random.default_rng(77).standard_normal(n), 4200.0)
    lfo = 0.25 + 0.75 * (0.5 + 0.5 * np.sin(2 * np.pi * 1.7 * t_arr(n)))
    shimmer = shimmer * lfo * 0.05
    mix[0] += shimmer * 1.2
    mix[1] += shimmer * 0.7

    return finish(mix, wet=0.38, target_rms=0.26)


def write_ogg(name, stereo, quality=5):
    if not FFMPEG:
        raise SystemExit("ffmpeg не найден в PATH")
    os.makedirs(OUT, exist_ok=True)
    x = np.clip(stereo.T, -1.0, 1.0)
    tmp = os.path.join(tempfile.gettempdir(), "svyazka_music_src.wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767.0).astype("<i2").tobytes())
    path = os.path.join(OUT, name)
    subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis",
                    "-qscale:a", str(quality), path], check=True)
    os.remove(tmp)
    print("%-14s %5.2f сек  %6.1f КБ" % (name, len(x) / SR, os.path.getsize(path) / 1024))


if __name__ == "__main__":
    write_ogg("boss_1.ogg", boss_one())
    write_ogg("boss_2.ogg", boss_two())
    print("готово:", OUT)
