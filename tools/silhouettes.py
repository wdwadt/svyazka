# -*- coding: utf-8 -*-
"""Концепт силуэтов для «Связки» 1.4.0: свои и враги, вид сверху.

Рисует:
  09_silhouettes_sheet.png  — лист концептов;
  10_silhouettes_battle.png — «сейчас / предлагаю» в масштабе боя;
  11_silhouettes_zoom.png   — четыре роли крупно.

Запуск: python tools/silhouettes.py
"""
from __future__ import annotations

import math
import pathlib

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[1]
FONTS = ROOT / "docs" / "design" / "fonts"
OUT = ROOT / "docs" / "design" / "mockups"
OUT.mkdir(parents=True, exist_ok=True)

BONE = (233, 227, 211)
BRASS = (200, 162, 74)
MUTED = (139, 137, 128)
DANGER = (224, 83, 62)
BG = (15, 21, 27)

ROLE = [(232, 196, 94), (96, 150, 196), (200, 90, 72), (134, 168, 92)]
ROLE_NAMES = ["СЕРЖАНТ", "САПЁР", "МЕДИК", "НОВОБРАНЕЦ"]
ROLE_KEYS = ["Z — ПРИКАЗ", "V — МИНА", "M — ПОДЪЁМ", "ПРОБЕЛ — БИНОКЛЬ"]

# базовая форма: шинель и каска
UNI = (72, 70, 59)
UNI_D = (44, 43, 36)
UNI_L = (104, 100, 82)
HELM = (56, 56, 47)
HELM_L = (126, 122, 98)
STEEL = (27, 27, 30)
STEEL_L = (74, 74, 80)

_fonts: dict = {}


def F(kind: str, size: int, weight: int = 500):
    key = (kind, size, weight)
    if key in _fonts:
        return _fonts[key]
    if kind == "display":
        f = ImageFont.truetype(str(FONTS / "Oswald-Variable.ttf"), size)
        try:
            f.set_variation_by_axes([weight])
        except Exception:  # noqa: BLE001
            pass
    else:
        name = "IBMPlexMono-SemiBold.ttf" if weight >= 500 else "IBMPlexMono-Regular.ttf"
        f = ImageFont.truetype(str(FONTS / name), size)
    _fonts[key] = f
    return f


def text(d, xy, s, f, fill):
    d.text(xy, s, font=f, fill=fill)


class Pen:
    def __init__(self, img: Image.Image, s: int = 2):
        self.img = img
        self.d = ImageDraw.Draw(img)
        self.s = s
        self.cx = img.width / 2.0
        self.cy = img.height / 2.0

    def _p(self, x, y):
        return (self.cx + x * self.s, self.cy + y * self.s)

    def _box(self, x0, y0, x1, y1):
        a = self._p(x0, y0)
        b = self._p(x1, y1)
        return [min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])]

    def ellipse(self, cx, cy, rx, ry=None, fill=None, outline=None, width=1):
        ry = rx if ry is None else ry
        self.d.ellipse(self._box(cx - rx, cy - ry, cx + rx, cy + ry), fill=fill,
                       outline=outline, width=max(1, int(width * self.s)))

    def circle(self, cx, cy, r, **kw):
        self.ellipse(cx, cy, r, r, **kw)

    def rect(self, x0, y0, x1, y1, fill=None, outline=None, width=1, radius=0):
        box = self._box(x0, y0, x1, y1)
        if radius:
            self.d.rounded_rectangle(box, radius=radius * self.s, fill=fill,
                                     outline=outline, width=max(1, int(width * self.s)))
        else:
            self.d.rectangle(box, fill=fill, outline=outline,
                             width=max(1, int(width * self.s)))

    def line(self, x1, y1, x2, y2, fill, width=1):
        self.d.line([self._p(x1, y1), self._p(x2, y2)], fill=fill,
                    width=max(1, int(width * self.s)))

    def polygon(self, pts, fill=None, outline=None, width=1):
        self.d.polygon([self._p(x, y) for x, y in pts], fill=fill, outline=outline,
                       width=max(1, int(width * self.s)))

    def arc(self, cx, cy, r, a0, a1, fill, width=1):
        self.d.arc(self._box(cx - r, cy - r, cx + r, cy + r),
                   start=a0, end=a1, fill=fill, width=max(1, int(width * self.s)))


def canvas(size=190):
    img = Image.new("RGBA", (size * 2, size * 2), (0, 0, 0, 0))
    return img, Pen(img, 2)


def finish(img, size=190):
    return img.resize((size, size), Image.LANCZOS)


# --------------------------------------------------------------- свои ------
def player_sprite(role: int, size: int = 190) -> Image.Image:
    """Боец сверху: плечи, каска у лица, винтовка вперёд, роль — акцентом."""
    img, p = canvas(190)
    acc = ROLE[role]

    p.ellipse(0, 30, 24, 9, fill=(0, 0, 0, 120))       # тень
    p.circle(-20, -7, 3.4, fill=UNI_D)                  # ноги
    p.circle(-20, 7, 3.4, fill=UNI_D)
    p.rect(-26, -17, 8, 17, fill=UNI, radius=16)        # корпус
    p.arc(0, 0, 21, 140, 220, fill=UNI_L, width=2.2)    # свет на спине
    p.rect(-32, -12, -18, 12, fill=(54, 53, 44), radius=6)  # скатка
    p.circle(0, -18, 8, fill=UNI, outline=UNI_D, width=1.4)
    p.circle(0, 18, 8, fill=UNI, outline=UNI_D, width=1.4)
    p.line(-4, -14, 9, -2, fill=acc, width=2.4)         # ремень роли
    p.circle(20, -11, 4.6, fill=UNI_L, outline=UNI_D, width=1)
    p.circle(20, 11, 4.6, fill=UNI_L, outline=UNI_D, width=1)
    # винтовка
    p.line(8, 12, 56, 14, fill=STEEL, width=5)
    p.rect(50, 10, 62, 18, fill=(34, 34, 36), radius=2)
    p.line(2, 9, 16, 12, fill=(76, 55, 32), width=5)
    # каска у лица
    p.circle(14, 0, 14, fill=HELM, outline=UNI_D, width=1.6)
    p.arc(14, 0, 13, 200, 340, fill=HELM_L, width=2.6)
    p.line(2, -11, 2, 11, fill=UNI_D, width=2)          # кромка сзади

    if role == 0:      # сержант: фуражка, козырёк, погоны
        p.polygon([(12, -13), (28, -8), (28, 8), (12, 13)], fill=HELM)
        p.line(24, -9, 24, 9, fill=(26, 26, 22), width=2.2)
        p.line(28, -7, 33, -3, fill=(26, 26, 22), width=2.6)   # козырёк
        p.rect(12, -14, 26, -10, fill=acc, radius=2)           # лента
        p.rect(-14, -22, -3, -18, fill=acc, radius=1)          # погоны
        p.rect(-14, 18, -3, 22, fill=acc, radius=1)
    elif role == 1:    # сапёр: ранец с миной и кусачками
        p.rect(-38, -11, -22, 11, fill=(50, 49, 40), outline=UNI_D, width=1.4, radius=5)
        p.rect(-35, -6, -27, 2, fill=(30, 30, 28), radius=2)
        p.circle(-32, -20, 4.4, fill=(30, 30, 28), outline=(72, 70, 56), width=1.2)
        p.arc(-32, -20, 6.2, 30, 150, fill=(92, 88, 68), width=1.6)
        p.line(-38, -20, -44, -24, fill=(92, 88, 68), width=2)
    elif role == 2:    # медик: белая сумка и повязка
        p.rect(-30, 16, -10, 32, fill=(214, 208, 188), outline=(120, 112, 92),
               width=1.4, radius=4)
        p.line(-24, 24, -16, 24, fill=(150, 36, 30), width=2.6)
        p.line(-20, 20, -20, 28, fill=(150, 36, 30), width=2.6)
        p.line(0, -22, 0, -14, fill=(214, 208, 188), width=3.4)   # повязка
    else:              # новобранец: бинокль и пилотка
        p.circle(26, -6, 4.0, fill=(30, 30, 32), outline=(140, 128, 92), width=1.2)
        p.circle(26, 6, 4.0, fill=(30, 30, 32), outline=(140, 128, 92), width=1.2)
        p.line(26, -2, 26, 2, fill=(30, 30, 32), width=3)
        p.rect(-2, -16, 14, -12, fill=UNI_L, radius=2)            # пилотка
    return finish(img, size)


# --------------------------------------------------------------- враги -----
def enemy_sprite(kind: str) -> Image.Image:
    img, p = canvas(190)
    cfg = {
        "walker": ((56, 58, 66), (84, 86, 96), (214, 180, 104)),
        "runner": ((78, 48, 44), (104, 68, 60), (222, 128, 76)),
        "shooter": ((46, 52, 62), (70, 78, 92), (240, 190, 92)),
        "brute": ((38, 37, 41), (60, 58, 64), (226, 96, 76)),
        "diver": ((60, 56, 66), (86, 82, 94), (180, 228, 210)),
        "climber": ((46, 52, 64), (70, 78, 94), (142, 216, 236)),
        "officer": ((96, 84, 62), (130, 116, 84), (250, 216, 130)),
        "mortar": ((52, 54, 50), (76, 78, 72), (208, 192, 142)),
        "boss": ((34, 34, 38), (56, 56, 62), (216, 64, 48)),
        "boss_ray": ((104, 38, 38), (140, 56, 52), (250, 198, 98)),
    }[kind]
    body, trim, eye = cfg
    p.ellipse(0, 30, 26, 9, fill=(0, 0, 0, 120))
    dark = (20, 20, 22)

    if kind in ("boss", "boss_ray"):
        big = 1.0 if kind == "boss" else 0.86
        r = 40 * big
        # шинель колоколом и плечи
        p.polygon([(-r * 1.25, 4), (-r * 0.85, -r * 0.85), (r * 0.45, -r * 0.95),
                   (r * 0.75, -r * 0.3), (r * 0.75, r * 0.4), (r * 0.2, r * 1.05),
                   (-r * 0.95, r * 0.95)], fill=body, outline=trim, width=2)
        p.circle(-r * 0.55, -r * 0.75, r * 0.34, fill=body, outline=trim, width=1.6)
        p.circle(-r * 0.55, r * 0.75, r * 0.34, fill=body, outline=trim, width=1.6)
        p.circle(r * 0.05, 0, r * 0.52, fill=(42, 42, 46), outline=trim, width=1.8)
        # противогаз
        p.circle(r * 0.34, -r * 0.24, r * 0.17, fill=(14, 14, 16), outline=eye, width=2)
        p.circle(r * 0.34, r * 0.24, r * 0.17, fill=(14, 14, 16), outline=eye, width=2)
        p.circle(r * 0.56, 0, r * 0.12, fill=trim)
        p.line(r * 0.35, -r * 0.42, r * 0.2, -r * 0.72, fill=trim, width=3)
        if kind == "boss":
            p.line(-r * 0.15, r * 0.45, -r * 1.05, r * 1.15, fill=(76, 52, 34), width=6)
            p.rect(-r * 1.3, r * 1.0, -r * 0.8, r * 1.35, fill=STEEL,
                   outline=STEEL_L, width=1.5, radius=3)
        else:
            p.line(r * 0.2, 0, r * 1.65, 0, fill=(132, 36, 32), width=5)
            p.circle(r * 1.65, 0, 6, fill=eye)
            p.line(r * 0.1, -r * 0.5, r * 0.1, -r * 1.0, fill=trim, width=3)
        return finish(img)

    if kind == "brute":
        r = 30
        p.circle(0, 0, r, fill=body, outline=trim, width=2.2)
        p.circle(-r * 0.55, -r * 0.55, r * 0.36, fill=body, outline=trim, width=1.6)
        p.circle(-r * 0.55, r * 0.55, r * 0.36, fill=body, outline=trim, width=1.6)
        # каска-тарелка с наглазниками
        p.ellipse(r * 0.25, 0, r * 0.62, r * 0.52, fill=(46, 44, 48), outline=trim, width=1.8)
        p.line(r * 0.1, -r * 0.22, r * 0.6, -r * 0.22, fill=eye, width=3)
        p.line(r * 0.1, r * 0.22, r * 0.6, r * 0.22, fill=eye, width=3)
        p.line(-r * 0.1, r * 0.4, -r * 1.0, r * 1.05, fill=(74, 50, 32), width=6)
        p.rect(-r * 1.25, r * 0.95, -r * 0.8, r * 1.28, fill=STEEL,
               outline=STEEL_L, width=1.5, radius=3)
        return finish(img)

    # обычные: вытянутый корпус, каска, оружие/крюк
    p.rect(-26, -13, 10, 13, fill=body, radius=12)
    p.arc(0, 0, 20, 140, 220, fill=trim, width=2)
    p.circle(0, -15, 6.5, fill=body, outline=trim, width=1.3)
    p.circle(0, 15, 6.5, fill=body, outline=trim, width=1.3)
    p.circle(13, 0, 13, fill=(46, 46, 50), outline=trim, width=1.6)
    p.arc(13, 0, 12, 200, 340, fill=trim, width=2.2)

    if kind == "walker":
        p.line(13, -12, 13, -20, fill=STEEL, width=2.4)          # шип
        p.line(12, -14, 12, -22, fill=STEEL_L, width=1.2)
        p.line(6, 10, 50, 11, fill=STEEL, width=4.6)             # винтовка
        p.rect(45, 8, 56, 15, fill=(30, 30, 32), radius=2)
        p.circle(20, -4, 1.9, fill=eye)
        p.circle(20, 4, 1.9, fill=eye)
    elif kind == "runner":
        p.rect(-20, -10, 8, 10, fill=body, radius=10)
        p.circle(10, 0, 9, fill=(58, 50, 46), outline=trim, width=1.4)
        p.line(16, -7, 24, 0, fill=STEEL_L, width=2.4)           # кепка
        p.line(6, 8, 30, 11, fill=(150, 148, 140), width=2.6)    # нож
        p.circle(14, 4, 1.7, fill=eye)
    elif kind == "shooter":
        p.line(4, 8, 62, 9, fill=STEEL, width=5)                 # длинный ствол
        p.line(50, 9, 50, 18, fill=STEEL_L, width=2)             # сошки
        p.line(52, 9, 56, 18, fill=STEEL_L, width=2)
        p.rect(14, -3, 22, 3, fill=eye)                          # визор
    elif kind == "diver":
        p.arc(13, 0, 13, 190, 350, fill=(30, 30, 32), width=5)   # капюшон
        p.line(8, 9, 34, 9, fill=(150, 148, 140), width=2.2)
        p.arc(34, 9, 5, 0, 200, fill=(150, 148, 140), width=2.2)  # крюк
        p.circle(18, 3, 1.8, fill=eye)
    elif kind == "climber":
        for k in (-1, 1):
            p.line(10, k * 4, 34, k * 12, fill=(158, 158, 150), width=2)
            for j in (-2, 2):
                p.line(34, k * 12, 30 + j, k * 12 + 6, fill=(158, 158, 150), width=1.8)
        p.circle(18, 0, 1.8, fill=eye)
    elif kind == "officer":
        p.polygon([(10, -12), (30, -7), (30, 7), (10, 12)], fill=(86, 74, 54),
                  outline=(44, 38, 28), width=1.4)
        p.line(14, -7, 28, 0, fill=(196, 160, 84), width=2.6)    # лента
        p.line(28, -4, 34, 0, fill=(30, 26, 20), width=2.4)      # козырёк
        p.circle(-4, -16, 2.6, fill=(232, 228, 216))             # перчатки
        p.circle(-4, 16, 2.6, fill=(232, 228, 216))
        p.line(6, 14, 34, 20, fill=(206, 206, 196), width=2)     # сабля
        p.circle(20, -3, 2.0, fill=eye)
        p.circle(20, 3, 2.0, fill=eye)
    elif kind == "mortar":
        p.ellipse(13, 0, 15, 10, fill=(58, 58, 52), outline=trim, width=1.8)
        p.circle(-10, -10, 6, fill=trim)                          # труба
        p.line(-10, -10, -30, -26, fill=(36, 36, 36), width=7)
        p.rect(-26, 14, -14, 22, fill=(110, 104, 78), radius=2)   # мины на поясе
        p.rect(-14, 14, -2, 22, fill=(110, 104, 78), radius=2)
    return finish(img)


def rotated(sprite: Image.Image, angle_deg: float) -> Image.Image:
    return sprite.rotate(-angle_deg, resample=Image.BICUBIC, expand=False)


def paste_center(base: Image.Image, sprite: Image.Image, pos, scale=1.0, angle=0.0):
    if angle:
        sprite = rotated(sprite, angle)
    if scale != 1.0:
        sprite = sprite.resize((int(sprite.width * scale), int(sprite.height * scale)),
                               Image.LANCZOS)
    base.alpha_composite(sprite, (int(pos[0] - sprite.width / 2),
                                  int(pos[1] - sprite.height / 2)))


# --------------------------------------------------------------- фон -------
def ground_plate(w, h, vignette=True):
    img = Image.new("RGBA", (w, h), (46, 44, 36, 255))
    d = ImageDraw.Draw(img)
    for x, y, r, c in [(w * 0.22, h * 0.75, w * 0.22, (56, 53, 43)),
                       (w * 0.72, h * 0.62, w * 0.20, (40, 38, 32)),
                       (w * 0.5, h * 0.25, w * 0.18, (50, 48, 38))]:
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=c)
    for x, y, r in [(w * 0.18, h * 0.3, 26), (w * 0.8, h * 0.35, 20)]:
        d.ellipse([x - r, y - r * 0.55, x + r, y + r * 0.55], fill=(28, 27, 23))
        d.arc([x - r, y - r * 0.55, x + r, y + r * 0.55], 180, 330,
              fill=(66, 60, 47), width=3)
    if vignette:
        for i in range(10):
            a = int(22 * (1 - i / 10))
            inset = i * 7
            if w - 1 - inset <= inset + 2 or h - 1 - inset <= inset + 2:
                break
            d.rectangle([inset, inset, w - 1 - inset, h - 1 - inset],
                        outline=(0, 0, 0, a), width=7)
    return img


# --------------------------------------------------------------- лист ------
def card(w, h):
    im = Image.new("RGBA", (w, h), (25, 27, 25, 255))
    d = ImageDraw.Draw(im)
    for x in range(-h, w, 26):
        d.line([x, 0, x + h, h], fill=(30, 33, 30, 255), width=1)
    d.rectangle([0, 0, w - 1, h - 1], outline=(72, 66, 49), width=1)
    return im


def sheet() -> Image.Image:
    W, H = 1280, 720
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    text(d, (40, 22), "СИЛУЭТЫ · СВОИ И ВРАГИ", F("display", 30, 600), BONE)
    d.rectangle([40, 70, 300, 72], fill=BRASS)
    text(d, (40, 80), "вид сверху · форму читаешь без цвета · акцент роли — ремень, кант, клавиша",
         F("mono", 10), MUTED)

    # --- свои ---
    text(d, (40, 108), "СВОИ", F("display", 20, 500), BRASS)
    d.rectangle([40, 136, 500, 137], fill=(64, 58, 44))
    notes = ["фуражка, козырёк, погоны", "ранец с миной и кусачками",
             "белая сумка с крестом", "бинокль на груди, пилотка"]
    for i, name in enumerate(ROLE_NAMES):
        y = 146 + i * 136
        layer = card(440, 124)
        paste_center(layer, player_sprite(i), (252, 62), 1.38)
        img.paste(layer.convert("RGB"), (40, y))
        d = ImageDraw.Draw(img)
        text(d, (58, y + 56), name, F("display", 21, 500), BONE)
        text(d, (58, y + 82), ROLE_KEYS[i], F("mono", 9), BRASS)
        text(d, (58, y + 98), notes[i], F("mono", 9), MUTED)

    # --- враги ---
    d.rectangle([520, 108, 521, 700], fill=(52, 48, 38))
    text(d, (556, 106), "ВРАГИ", F("display", 20, 500), DANGER)
    d.rectangle([556, 134, 1240, 135], fill=(64, 58, 44))
    foes = [
        ("walker", "ПЕХОТА", "шип на каске, винтовка"),
        ("runner", "БЕГУН", "низкий, нож вперёд"),
        ("shooter", "СТРЕЛОК", "длинный ствол, визор"),
        ("brute", "ГРОМИЛА", "каска-тарелка, кувалда"),
        ("diver", "ПОДВОДНИК", "капюшон, крюк"),
        ("climber", "ВЕРХОЛАЗ", "когти на руках"),
        ("officer", "ОФИЦЕР", "фуражка, сабля, перчатки"),
        ("mortar", "МИНОМЁТЧИК", "плита-каска, труба"),
    ]
    for i, (kind, name, note) in enumerate(foes):
        col, row = i % 2, i // 2
        x = 556 + col * 350
        y = 140 + row * 106
        layer = card(340, 104)
        paste_center(layer, enemy_sprite(kind), (198, 52), 1.05)
        img.paste(layer.convert("RGB"), (x, y))
        d = ImageDraw.Draw(img)
        text(d, (x + 12, y + 56), name, F("display", 16, 500), BONE)
        text(d, (x + 12, y + 78), note, F("mono", 8), MUTED)

    # --- боссы ---
    d.rectangle([556, 580, 1240, 581], fill=(64, 58, 44))
    text(d, (556, 586), "БОССЫ", F("display", 16, 500), DANGER)
    for i, (kind, name) in enumerate([("boss", "ГРОМИЛА-БОСС"), ("boss_ray", "ЛУЧЕВОЙ")]):
        layer = card(338, 96)
        paste_center(layer, enemy_sprite(kind), (74, 54), 0.92)
        img.paste(layer.convert("RGB"), (556 + i * 350, 610))
        d = ImageDraw.Draw(img)
        text(d, (556 + i * 350 + 138, 648), name, F("display", 15, 500), BONE)
    return img


# --------------------------------------------------------------- бой -------
def battle_compare() -> Image.Image:
    W, H = 1280, 720
    img = Image.new("RGB", (W, H), BG)
    for side in (0, 1):
        panel = Image.new("RGB", (620, 720), BG)
        d = ImageDraw.Draw(panel)
        text(d, (24, 14), "СЕЙЧАС · КРУЖКИ" if side == 0 else "ПРЕДЛАГАЮ · СИЛУЭТЫ",
             F("display", 20, 500), DANGER if side == 0 else BONE)
        ground = ground_plate(620, 560, vignette=False)
        squad = [(250, 300, -90), (330, 330, -80), (410, 330, -100), (490, 300, -70)]
        foes = [("walker", 110, 190, 120), ("runner", 530, 170, 100),
                ("shooter", 565, 420, 130), ("brute", 120, 470, 60)]
        if side == 0:
            shot = ROOT / "build" / "shots140full" / "06_battle.png"
            if not shot.exists():
                shot = ROOT / "shots" / "06_battle.png"
            im = Image.open(shot).convert("RGB").crop((660, 430, 1300, 860))
            ground.paste(im.resize((620, 560), Image.LANCZOS), (0, 0))
            gd = ImageDraw.Draw(ground)
        if side == 1:
            for kind, cx, cy, ang in foes:
                layer = ground.convert("RGBA")
                paste_center(layer, enemy_sprite(kind), (cx, cy), 1.1, ang)
                ground = layer.convert("RGB")
        gd = ImageDraw.Draw(ground)
        for i, (cx, cy, ang) in enumerate(squad):
            col = ROLE[i]
            if side == 0:
                pass
            else:
                layer = ground.convert("RGBA")
                paste_center(layer, player_sprite(i), (cx, cy), 1.1, ang)
                ground = layer.convert("RGB")
                gd = ImageDraw.Draw(ground)
                gd.ellipse([cx - 22, cy + 25, cx + 22, cy + 36], outline=col, width=1)
        panel.paste(ground, (0, 44))
        d = ImageDraw.Draw(panel)
        text(d, (24, 616), "роль видна только по кольцу у ног" if side == 0
             else "каска, ранец, сумка и бинокль читаются без цвета", F("mono", 10), MUTED)
        text(d, (24, 636), "масштаб как в игре" if side == 0
             else "показано чуть крупнее — для наглядности", F("mono", 9), (108, 104, 94))
        img.paste(panel, (side * 640, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([639, 0, 641, 720], fill=BRASS)
    return img


# --------------------------------------------------------------- крупно ----
def zoom() -> Image.Image:
    W, H = 1280, 720
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    text(d, (40, 24), "ЧЕТЫРЕ РОЛИ · КРУПНО", F("display", 30, 600), BONE)
    d.rectangle([40, 70, 300, 72], fill=BRASS)
    for i in range(4):
        x = 40 + i * 305
        layer = card(285, 430)
        paste_center(layer, player_sprite(i, 300), (142, 215), 2.0, -20)
        img.paste(layer.convert("RGB"), (x, 96))
        d = ImageDraw.Draw(img)
        text(d, (x + 12, 552), ROLE_NAMES[i], F("display", 22, 500), BONE)
        text(d, (x + 12, 580), ROLE_KEYS[i], F("mono", 9), BRASS)
    return img


def main() -> int:
    sheet().save(OUT / "09_silhouettes_sheet.png")
    print("ok 09_silhouettes_sheet.png")
    battle_compare().save(OUT / "10_silhouettes_battle.png")
    print("ok 10_silhouettes_battle.png")
    zoom().save(OUT / "11_silhouettes_zoom.png")
    print("ok 11_silhouettes_zoom.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
