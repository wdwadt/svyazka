# -*- coding: utf-8 -*-
"""Мокапы редизайна «Связки» по синтезу дизайн-ревью.

Ничего не меняет в игре: берёт игровые скриншоты, накладывает новый HUD и
типографику (Oswald + IBM Plex Mono), собирает картинки в docs/design/mockups.

Запуск: python tools/mockups.py
"""
from __future__ import annotations

import math
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[1]
FONTS = ROOT / "docs" / "design" / "fonts"
SHOTS = ROOT / "shots"
OUT = ROOT / "docs" / "design" / "mockups"
OUT.mkdir(parents=True, exist_ok=True)

W, H = 1280, 720

# --------------------------------------------------------------- токены ---
BG = (15, 21, 27)
ASPHALT = (21, 22, 18)
SWAMP = (26, 42, 44)
RAIN = (61, 87, 104)
GROUND = (34, 31, 24)
BONE = (233, 227, 211)
PAPER = (233, 227, 211)
PAPER_DIM = (215, 204, 168)
BRASS = (200, 162, 74)
LAMP = (240, 178, 74)
FLASH = (255, 230, 190)
DANGER = (224, 83, 62)
BLOOD = (138, 31, 28)
KHAKI = (168, 137, 76)
ALIVE = (134, 168, 92)
MUTED = (139, 137, 128)
ROLE = [(232, 196, 94), (96, 150, 196), (200, 90, 72), (134, 168, 92)]

_fonts: dict = {}


def F(kind: str, size: int, weight: int = 400) -> ImageFont.FreeTypeFont:
    key = (kind, size, weight)
    if key in _fonts:
        return _fonts[key]
    if kind == "display":
        f = ImageFont.truetype(str(FONTS / "Oswald-Variable.ttf"), size)
        try:
            f.set_variation_by_axes([weight])
        except Exception:  # noqa: BLE001
            pass
    elif kind == "mono":
        name = "IBMPlexMono-SemiBold.ttf" if weight >= 500 else "IBMPlexMono-Regular.ttf"
        f = ImageFont.truetype(str(FONTS / name), size)
    else:
        raise ValueError(kind)
    _fonts[key] = f
    return f


def tw(text: str, f, tracking: float = 0.0) -> float:
    if hasattr(text, "getlength") and isinstance(f, str):
        text, f = f, text   # случайно передали (шрифт, строка)
    if tracking == 0.0:
        return f.getlength(text)
    return sum(f.getlength(ch) for ch in text) + tracking * max(0, len(text) - 1)


def text(d, xy, s: str, f, fill, tracking: float = 0.0) -> float:
    dd = d if isinstance(d, ImageDraw.ImageDraw) else ImageDraw.Draw(d)
    x, y = xy
    if tracking == 0.0:
        dd.text((x, y), s, font=f, fill=fill)
        return f.getlength(s)
    for ch in s:
        dd.text((x, y), ch, font=f, fill=fill)
        x += f.getlength(ch) + tracking
    return x - (tracking if s else 0)


def plate(img: Image.Image, rect, fill, border=None, width: int = 1) -> None:
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = rect
    d.rectangle([x0, y0, x1, y1], fill=fill)
    if border:
        d.rectangle([x0, y0, x1, y1], outline=border, width=width)
    img.alpha_composite(layer)


def hline(img, x0, y, x1, color, width=1) -> None:
    d = ImageDraw.Draw(img)
    d.rectangle([x0, y, x1, y + width - 1], fill=color)


def diamond(img, cx, cy, r, fill) -> None:
    d = ImageDraw.Draw(img)
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=fill)


def ring(img, cx, cy, r, frac, color, width=3, base=(60, 60, 56)) -> None:
    d = ImageDraw.Draw(img)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=base, width=width)
    if frac > 0.01:
        d.arc([cx - r, cy - r, cx + r, cy + r], start=-90,
              end=-90 + int(360 * min(1.0, frac)), fill=color, width=width)


def heart(img, x, y, on=True) -> None:
    color = DANGER if on else (52, 50, 46)
    edge = (255, 160, 140) if on else (34, 33, 30)
    d = ImageDraw.Draw(img)
    d.rectangle([x, y, x + 15, y + 13], fill=color, outline=edge, width=1)
    d.rectangle([x + 4, y - 2, x + 11, y + 1], fill=color)


def screenshot(name: str) -> Image.Image:
    im = Image.open(SHOTS / name).convert("RGB")
    return im.resize((W, H), Image.LANCZOS)


def grade(im: Image.Image, sat: float = 0.78, cool: float = 0.92,
          vignette_power: float = 1.6, grain: int = 5) -> Image.Image:
    """Кино-грейд: меньше насыщенности, прохладнее, виньетка, зерно."""
    a = np.asarray(im).astype(np.float32)
    gray = a.mean(axis=2, keepdims=True)
    a = gray + (a - gray) * sat
    a[:, :, 0] *= 0.97
    a[:, :, 2] *= 1.06
    # виньетка
    yy, xx = np.mgrid[0:H, 0:W]
    nx = (xx - W / 2) / (W / 2)
    ny = (yy - H / 2) / (H / 2)
    r = np.sqrt(nx * nx * 0.85 + ny * ny)
    mask = np.clip(1.0 - 0.55 * np.power(np.clip(r - 0.25, 0, 2), vignette_power), 0.35, 1.0)
    a *= mask[:, :, None]
    a *= cool
    # зерно
    rng = np.random.default_rng(7)
    noise = rng.normal(0, grain, (H, W, 1))
    a = np.clip(a + noise, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGB")


def blurred_bg(name: str, blur: int = 6, k: float = 0.38) -> Image.Image:
    """Фон для мокапа: старый UI размыт и погашен, чтобы не просвечивал."""
    base = screenshot(name).filter(ImageFilter.GaussianBlur(blur))
    base = grade(base, sat=0.7, cool=0.9, grain=2)
    return dark(base, k).convert("RGBA")


def dark(im: Image.Image, k: float) -> Image.Image:
    return Image.fromarray(np.clip(np.asarray(im).astype(np.float32) * k, 0, 255)
                           .astype(np.uint8), "RGB")


def scrim(im: Image.Image, alpha: int = 200) -> Image.Image:
    out = im.convert("RGBA")
    layer = Image.new("RGBA", im.size, (8, 10, 13, alpha))
    out.alpha_composite(layer)
    return out.convert("RGB")


# --------------------------------------------------------------- меню -----
def menu() -> Image.Image:
    img = blurred_bg("01_menu.png", blur=13, k=0.27)
    plate(img, (0, 0, W, H), (10, 12, 15, 90))
    title = "СВЯЗКА"
    f_title = F("display", 104, 600)
    twidth = tw(title, f_title, 6)
    text(img, ((W - twidth) / 2, 74), title, f_title, BONE, 6)
    text(img, ((W - tw(F("mono", 14), "СЕМЬ ДНЕЙ ДО СМЕНЫ")) / 2, 214),
         "СЕМЬ ДНЕЙ ДО СМЕНЫ", F("mono", 14), BRASS)
    hline(img, W / 2 - 60, 248, W / 2 + 60, BRASS, 2)
    items = [("01", "ПРОДОЛЖИТЬ"), ("02", "НОВАЯ ИСТОРИЯ"), ("03", "ВЫЖИВАНИЕ"),
             ("04", "СЕТЕВАЯ ИГРА"), ("05", "НАСТРОЙКИ"), ("06", "ВЫХОД")]
    sel = 1
    x0, y0, row_w, step = 380, 278, 520, 54
    for i, (num, label) in enumerate(items):
        y = y0 + i * step
        is_sel = i == sel
        if is_sel:
            plate(img, (x0 - 18, y - 6, x0 + row_w, y + 40), (240, 178, 74, 22),
                  border=(200, 162, 74, 160))
            hline(img, x0 - 18, y - 6, x0 - 14, LAMP, 30)
        text(img, (x0, y + 4), num, F("mono", 12), BRASS if is_sel else MUTED)
        text(img, (x0 + 42, y - 4), label, F("display", 28, 500),
             BONE if is_sel else (176, 172, 160))
    text(img, (40, H - 46), "ПРОТОТИП · F11 — ВО ВЕСЬ ЭКРАН", F("mono", 11), MUTED)
    text(img, (W - 170, H - 46), "v1.4.0 · MOCK", F("mono", 11), MUTED)
    return img.convert("RGB")


# --------------------------------------------------------------- бой ------
def battle() -> Image.Image:
    base = grade(screenshot("06_battle.png"), sat=0.74, cool=0.9)
    img = base.convert("RGBA")
    # верхняя и нижняя полосы HUD
    grad = Image.new("RGBA", (W, 140), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    for y in range(140):
        a = 252 if y < 100 else int(252 * (1 - (y - 100) / 50) ** 1.2)
        gd.rectangle([0, y, W, y + 1], fill=(8, 10, 12, a))
    img.alpha_composite(grad, (0, 0))
    plate(img, (0, H - 140, W, H), (8, 10, 12, 248))
    # подложка под правый модуль умений и под сеть/подсказку
    plate(img, (988, 120, W - 16, 404), (8, 10, 12, 248))
    # цель
    text(img, (40, 26), "ПРИКАЗ", F("mono", 10), BRASS)
    text(img, (40, 40), "ДЕРЖАТЬ ЛИНИЮ", F("display", 26, 500), BONE, 1)
    hline(img, 40, 76, 250, BRASS, 1)
    # сердца
    n, alive = 10, 7
    total = n * 22
    hx = (W - total) / 2
    for i in range(n):
        heart(img, hx + i * 22, 34, i < alive)
    text(img, (hx + n * 22 + 12, 30), "%d/%d" % (alive, n), F("mono", 13), BONE)
    # таймер и волна
    text(img, (W - 150, 20), "1:14", F("mono", 38, 600), BONE)
    for i in range(3):
        diamond(img, W - 150 + i * 16, 76, 4, BRASS if i < 1 else (70, 66, 58))
    text(img, (W - 96, 68), "ВОЛНА 1/3", F("mono", 11), BRASS)
    # модуль умений
    px, py, pw = 1000, 132, 240
    plate(img, (px, py, px + pw, py + 4 * 52 + 44), (10, 12, 16, 252),
          border=(200, 162, 74, 130))
    text(img, (px + 14, py + 10), "УМЕНИЯ", F("mono", 10), BRASS)
    roles = [("СЕРЖАНТ", "Z", 1.0, "ГОТОВ"), ("САПЁР", "V", 0.55, "МИНА"),
             ("МЕДИК", "M", 0.0, "—"), ("НОВОБРАНЕЦ", "SPACE", 0.0, "БИНОКЛЬ")]
    for i, (name, key, frac, state) in enumerate(roles):
        y = py + 30 + i * 52
        d = ImageDraw.Draw(img)
        d.rectangle([px + 12, y + 6, px + 15, y + 40], fill=ROLE[i])
        text(img, (px + 26, y + 4), name, F("display", 16, 500), BONE, 0.5)
        text(img, (px + 26, y + 25), key, F("mono", 10), MUTED)
        ring(img, px + pw - 62, y + 22, 11, frac, ALIVE if frac > 0.99 else BRASS)
        col = ALIVE if state == "ГОТОВ" else (MUTED if state == "—" else BRASS)
        text(img, (px + pw - 44, y + 16), state, F("mono", 10), col)
    # субтитр
    plate(img, (40, H - 116, 860, H - 34), (10, 12, 16, 255),
          border=(200, 162, 74, 110))
    hline(img, 40, H - 116, 43, LAMP, 82)
    text(img, (58, H - 106), "СЕРЖАНТ КОВАЛЬ", F("mono", 11), BRASS)
    text(img, (58, H - 88), "Строй. Здесь мы и будем стоять.", F("display", 22, 400), BONE)
    text(img, (W - 250, H - 26), "Q — НОЖ · ESC — ПАУЗА", F("mono", 10), MUTED)
    return img.convert("RGB")


# --------------------------------------------------------------- лобби ----
def lobby() -> Image.Image:
    base = grade(screenshot("04_lobby.png"), sat=0.7, cool=0.9)
    img = base.convert("RGBA")
    # левая панель хоста — тот же язык, что и правая
    lx0, ly0, lx1, ly1 = 32, 84, 352, 560
    plate(img, (lx0, ly0, lx1, ly1), (10, 12, 16, 250), border=(200, 162, 74, 150))
    text(img, (lx0 + 18, ly0 + 14), "КАЗАРМА", F("display", 26, 600), BONE, 2)
    text(img, (lx0 + 18, ly0 + 52), "НАСТРОЙКИ ХОЗЯИНА", F("mono", 10), BRASS)
    settings = [("РЕЖИМ", "СЮЖЕТ"), ("СЛОЖНОСТЬ", "ОБЫЧНО"),
                ("СВОЙ ОГОНЬ", "ВКЛ"), ("СЕРДЕЦ У ОТРЯДА", "10")]
    for i, (name, value) in enumerate(settings):
        y = ly0 + 78 + i * 46
        text(img, (lx0 + 18, y), name, F("mono", 10), MUTED)
        text(img, (lx0 + 18, y + 16), value, F("display", 17, 500), BONE, 0.5)
        hline(img, lx0 + 18, y + 40, lx1 - 18, (200, 162, 74, 70), 1)
    by = ly0 + 268
    plate(img, (lx0 + 18, by, lx1 - 18, by + 42), (240, 178, 74, 30),
          border=(200, 162, 74, 170))
    text(img, (lx0 + 46, by + 8), "НАЧАТЬ ИГРУ · 3 БОЙЦА", F("display", 17, 500), BONE)
    plate(img, (lx0 + 18, by + 54, lx1 - 18, by + 96), (14, 16, 20, 235),
          border=(120, 112, 92, 150))
    text(img, (lx0 + 74, by + 63), "ВЫЙТИ В МЕНЮ", F("display", 17, 500),
         (176, 172, 160))
    # нижняя строка подсказок
    plate(img, (0, H - 96, W, H), (8, 10, 12, 252))
    text(img, (40, H - 48), "ХОДЬБА: WASD · ОГОНЬ: E · РОЛЬ: Z · ESC — ПАУЗА",
         F("mono", 11), MUTED)
    text(img, (W - 320, H - 48), "МОЖНО НАЧИНАТЬ · БОЙЦОВ 3", F("mono", 11), BRASS)
    x0, y0, x1, y1 = 902, 84, 1256, 640
    plate(img, (x0, y0, x1, y1), (10, 12, 16, 255), border=(200, 162, 74, 160))
    x = x0 + 16
    text(img, (x, y0 + 14), "КОМНАТА · 3/4", F("display", 22, 500), BONE, 0.5)
    text(img, (x, y0 + 46), "АДРЕС ДЛЯ ДРУЗЕЙ", F("mono", 10), BRASS)
    text(img, (x, y0 + 60), "192.168.1.43:7777", F("mono", 21, 600), LAMP)
    text(img, (x, y0 + 88), "RADMIN VPN · 26.109.132.100:7777", F("mono", 10), MUTED)
    plate(img, (x, y0 + 106, x1 - 16, y0 + 138), (240, 178, 74, 18),
          border=(200, 162, 74, 120))
    text(img, (x + 60, y0 + 113), "КОПИРОВАТЬ АДРЕС", F("display", 16, 500), BONE)
    hline(img, x, y0 + 152, x1 - 16, (200, 162, 74, 90), 1)
    text(img, (x, y0 + 162), "СОСТАВ", F("mono", 10), BRASS)
    squad = [("1", "СЕРЖАНТ", "роблокс про", "★", True, 0),
             ("2", "САПЁР", "СНЕЖОК", "✓", True, 1),
             ("3", "МЕДИК", "КУКА", "", True, 2),
             ("4", "－", "СВОБОДНО", "", False, 3)]
    for i, (num, role, nick, mark, taken, ridx) in enumerate(squad):
        y = y0 + 182 + i * 30
        d = ImageDraw.Draw(img)
        col = ROLE[ridx] if taken else (60, 58, 54)
        d.rectangle([x, y + 3, x + 3, y + 21], fill=col)
        text(img, (x + 10, y + 3), num, F("mono", 12), BRASS if taken else MUTED)
        if taken:
            text(img, (x + 26, y + 1), role, F("display", 15, 500), BONE)
            w = tw(role, F("display", 15, 500))
            text(img, (x + 32 + w, y + 4), "— " + nick, F("mono", 11),
                 (176, 172, 160))
        else:
            text(img, (x + 26, y + 4), "СВОБОДНО", F("mono", 11), (96, 93, 86))
        if mark == "★":
            diamond(img, x1 - 26, y + 11, 5, BRASS)
        elif mark:
            text(img, (x1 - 34, y + 2), mark, F("mono", 12), BRASS)
    hline(img, x, y0 + 308, x1 - 16, (200, 162, 74, 90), 1)
    for i in range(2):
        bx = x + i * 112
        plate(img, (bx, y0 + 318, bx + 104, y0 + 346), (18, 21, 26, 220),
              border=(120, 112, 92, 140))
        text(img, (bx + 24, y0 + 324), "КИК %d" % (i + 2), F("display", 14, 500),
             (176, 172, 160))
    text(img, (x, y0 + 360), "ВЫ: 1 · ЖЁЛТЫЙ · СЕРЖАНТ", F("mono", 11), BRASS)
    plate(img, (x, y0 + 382, x1 - 16, y0 + 414), (14, 16, 20, 235),
          border=(200, 162, 74, 110))
    text(img, (x + 96, y0 + 389), "ВЫЙТИ", F("display", 17, 500), BONE)
    text(img, (x, y0 + 426), "ВАШ НИК", F("mono", 10), MUTED)
    plate(img, (x, y0 + 442, x1 - 16, y0 + 476), (8, 10, 12, 240),
          border=(120, 112, 92, 160))
    text(img, (x + 12, y0 + 450), "роблокс про", F("mono", 14), BONE)
    text(img, (x, y1 - 34), "МЕСТО ДЕРЖИТСЯ 30 С ПОСЛЕ ОБРЫВА", F("mono", 9), MUTED)
    return img.convert("RGB")


# --------------------------------------------------------------- письмо ---
def _letter_body() -> str:
    t = (ROOT / "scripts" / "lore.gd").read_text(encoding="utf-8")
    marker = 'const LETTER_BODY := "'
    i = t.find(marker)
    if i < 0:
        return "Мама, я жив."
    i += len(marker)
    out = []
    while i < len(t):
        ch = t[i]
        if ch == "\\" and i + 1 < len(t):
            out.append({"n": "\n", '"': '"', "t": "\t"}.get(t[i + 1], t[i + 1]))
            i += 2
            continue
        if ch == '"':
            break
        out.append(ch)
        i += 1
    return "".join(out)


def letter() -> Image.Image:
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    # стол: тёплый градиент + виньетка
    arr = np.zeros((H, W, 3), dtype=np.float32)
    for y in range(H):
        k = y / H
        arr[y, :, :] = np.array([26 + 8 * k, 22 + 6 * k, 18 + 4 * k])
    desk = Image.fromarray(arr.astype(np.uint8), "RGB")
    img = desk.convert("RGBA")
    # лист бумаги
    x0, y0, x1, y1 = 246, 82, 1034, 648
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rectangle([x0 + 6, y0 + 8, x1 + 8, y1 + 10], fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(12))
    img.alpha_composite(shadow)
    plate(img, (x0, y0, x1, y1), (*PAPER, 255))
    # линии бумаги
    d = ImageDraw.Draw(img)
    for yy in range(y0 + 96, y1 - 30, 26):
        d.line([x0 + 40, yy, x1 - 40, yy], fill=(215, 204, 168, 70))
    d.rectangle([x0, y0, x1, y1], outline=(190, 178, 150, 255), width=1)
    tx = x0 + 56
    text(img, (tx, y0 + 34), "ПИСЬМО ДОМОЙ · ТИМА", F("display", 26, 600),
         (32, 28, 22), 1)
    hline(img, tx, y0 + 74, x1 - 56, (120, 90, 50), 2)
    body = _letter_body()
    f_body = F("mono", 13)
    max_w = (x1 - 56) - tx
    y = y0 + 94
    for para in body.split("\n"):
        if not para.strip():
            y += 12
            continue
        line = ""
        for word in para.split(" "):
            test = (line + " " + word).strip()
            if tw(test, f_body) > max_w and line:
                text(img, (tx, y), line, f_body, (38, 32, 24))
                y += 22
                line = word
            else:
                line = test
        if line:
            text(img, (tx, y), line, f_body, (38, 32, 24))
            y += 22
        y += 6
    # футер
    hline(img, tx, y1 - 58, x1 - 56, (180, 150, 110), 1)
    text(img, (tx, y1 - 46), "ENTER — ДАЛЬШЕ", F("mono", 11), (90, 78, 60))
    plate(img, (x1 - 220, y1 - 52, x1 - 56, y1 - 20), (0, 0, 0, 0),
          border=(90, 78, 60, 220))
    text(img, (x1 - 186, y1 - 46), "ДАЛЬШЕ", F("display", 16, 500), (60, 50, 38))
    # лёгкое зерно бумаги
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    rng = np.random.default_rng(3)
    a += rng.normal(0, 2.2, (H, W, 1))
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    return img.convert("RGB")


# --------------------------------------------------------------- бар ------
def bar() -> Image.Image:
    img = blurred_bg("17b_bar.png", blur=7, k=0.35)
    plate(img, (0, 0, W, H), (8, 10, 13, 90))
    x0, y0, x1, y1 = 200, 150, 1080, 590
    plate(img, (x0, y0, x1, y1), (12, 14, 18, 232), border=(200, 162, 74, 150))
    text(img, (x0 + 40, y0 + 24), "БАР", F("display", 40, 600), BRASS, 3)
    text(img, (x1 - 300, y0 + 38), "ОСТАЛОСЬ 3/4", F("mono", 13), BRASS)
    hline(img, x0 + 40, y0 + 84, x1 - 40, (200, 162, 74, 90), 1)
    names = ["СЕРЖАНТ", "САПЁР", "МЕДИК", "НОВОБРАНЕЦ"]
    alive = [True, True, True, False]
    d = ImageDraw.Draw(img)
    # верёвка между бирками
    d.line([x0 + 90, 300, x0 + 690, 300], fill=(150, 128, 82), width=2)
    for i, (nm, al) in enumerate(zip(names, alive)):
        cx = x0 + 110 + i * 200
        col = DANGER if al else (54, 52, 48)
        outline = (255, 178, 150) if al else (30, 29, 26)
        d.line([cx, 300, cx, 322], fill=(150, 128, 82), width=2)
        d.rounded_rectangle([cx - 20, 322, cx + 20, 360], radius=3, fill=col,
                            outline=outline, width=1)
        d.ellipse([cx - 4, 316, cx + 4, 324], fill=(18, 14, 12),
                  outline=(150, 128, 82), width=1)
        if not al:
            d.line([cx - 24, 316, cx + 24, 366], fill=(160, 150, 138), width=3)
        text(img, (cx - 62, 378), nm, F("display", 16, 500),
             BONE if al else (110, 106, 98))
    lines = ["Сердце 4 — погасло.", "Верёвку резали 1 раз(а)."]
    for i, ln in enumerate(lines):
        text(img, (x0 + 40, y0 + 300 + i * 30), ln, F("mono", 13), (196, 192, 182))
    hline(img, x0 + 40, y1 - 72, x1 - 40, (200, 162, 74, 70), 1)
    text(img, (x0 + 40, y1 - 56), "ENTER — ДАЛЬШЕ", F("mono", 11), MUTED)
    return img.convert("RGB")


# --------------------------------------------------------------- пауза ----
def pause() -> Image.Image:
    img = blurred_bg("06b_pause.png", blur=6, k=0.32)
    img = scrim(img.convert("RGB"), 150).convert("RGBA")
    x0, y0, x1, y1 = 380, 150, 900, 570
    plate(img, (x0, y0, x1, y1), (12, 14, 18, 245), border=(200, 162, 74, 160))
    text(img, (x0 + 40, y0 + 28), "ПАУЗА", F("display", 44, 600), BONE, 2)
    hline(img, x0 + 40, y0 + 94, x1 - 40, (200, 162, 74, 100), 1)
    items = ["ПРОДОЛЖИТЬ", "СОХРАНИТЬ", "НАСТРОЙКИ", "В МЕНЮ"]
    for i, label in enumerate(items):
        y = y0 + 122 + i * 62
        if i == 0:
            plate(img, (x0 + 24, y - 8, x1 - 24, y + 44), (240, 178, 74, 26),
                  border=(200, 162, 74, 130))
            hline(img, x0 + 24, y - 8, x0 + 27, LAMP, 52)
        text(img, (x0 + 56, y - 6), label, F("display", 26, 500),
             BONE if i == 0 else (166, 162, 152))
    text(img, (x0 + 40, y1 - 44), "ИГРА ОСТАНОВЛЕНА · ESC — ПРОДОЛЖИТЬ",
         F("mono", 10), MUTED)
    return img.convert("RGB")


# --------------------------------------------------------------- токены ---
def tokens() -> Image.Image:
    img = Image.new("RGBA", (W, H), (*BG, 255))
    text(img, (60, 44), "ПАЛИТРА И ТИПОГРАФИКА", F("display", 34, 600), BONE, 1)
    hline(img, 60, 96, 320, BRASS, 2)
    cols = [("BG", BG), ("GROUND", GROUND), ("SWAMP", SWAMP), ("RAIN", RAIN),
            ("BONE", BONE), ("PAPER", PAPER_DIM), ("KHAKI", KHAKI), ("BRASS", BRASS),
            ("LAMP", LAMP), ("DANGER", DANGER), ("BLOOD", BLOOD), ("ALIVE", ALIVE)]
    for i, (nm, col) in enumerate(cols):
        x = 60 + (i % 6) * 196
        y = 130 + (i // 6) * 74
        d = ImageDraw.Draw(img)
        d.rectangle([x, y, x + 180, y + 40], fill=col,
                    outline=(200, 162, 74, 90), width=1)
        text(img, (x, y + 46), nm + "  #%02X%02X%02X" % col, F("mono", 10), MUTED)
    y = 276
    text(img, (60, y), "ШКАЛА", F("mono", 10), BRASS)
    y += 30
    for size, label in [(64, "ЗАГОЛОВОК"), (40, "ЭКРАН"), (28, "СЕКЦИЯ"),
                        (22, "ПРИКАЗ"), (18, "ТЕКСТ"), (14, "МЕЛКИЙ"),
                        (11, "МИКРО")]:
        text(img, (60, y + (size * 0.78 - size) * 0.5), label, F("display", size, 500),
             BONE if size > 20 else (196, 192, 182))
        text(img, (300, y + size * 0.45), "%d px" % size, F("mono", 10), MUTED)
        y += int(size * 0.82) + 12
    # компоненты
    cx, cy = 520, 320
    text(img, (cx, cy), "КОМПОНЕНТЫ", F("mono", 10), BRASS)
    for i in range(10):
        heart(img, cx + i * 22, cy + 30, i < 7)
    text(img, (cx + 232, cy + 26), "7/10", F("mono", 13), BONE)
    plate(img, (cx, cy + 66, cx + 240, cy + 118), (10, 12, 16, 235),
          border=(200, 162, 74, 120))
    d = ImageDraw.Draw(img)
    d.rectangle([cx + 12, cy + 72, cx + 15, cy + 112], fill=ROLE[0])
    text(img, (cx + 26, cy + 70), "СЕРЖАНТ", F("display", 16, 500), BONE)
    text(img, (cx + 26, cy + 92), "Z", F("mono", 10), MUTED)
    ring(img, cx + 178, cy + 92, 11, 1.0, ALIVE)
    text(img, (cx + 196, cy + 86), "ГОТОВ", F("mono", 10), ALIVE)
    plate(img, (cx, cy + 134, cx + 240, cy + 176), (240, 178, 74, 22),
          border=(200, 162, 74, 160))
    text(img, (cx + 62, cy + 142), "ПРОДОЛЖИТЬ", F("display", 18, 500), BONE)
    for i in range(3):
        diamond(img, cx + i * 18, cy + 206, 5, BRASS if i == 0 else (70, 66, 58))
    text(img, (cx + 64, cy + 198), "ВОЛНА 1/3", F("mono", 11), BRASS)
    # шрифты
    text(img, (cx + 300, cy), "Oswald", F("display", 30, 600), BONE)
    text(img, (cx + 300, cy + 36), "IBM Plex Mono", F("mono", 16), BONE)
    text(img, (cx + 300, cy + 62), "0123456789 · 1:14 · СВЯЗКА", F("mono", 13), BRASS)
    return img.convert("RGB")


# ------------------------------------------------------------- сравнение ---
def compare() -> Image.Image:
    before = screenshot("06_battle.png").resize((640, 360), Image.LANCZOS)
    after = battle().resize((640, 360), Image.LANCZOS)
    img = Image.new("RGB", (1280, 400), BG)
    img.paste(before, (0, 0))
    img.paste(after, (640, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 1280, 400], outline=(200, 162, 74, 120), width=2)
    text(img, (16, 368), "ДО · 1.3.0", F("mono", 12), MUTED)
    text(img, (656, 368), "ПОСЛЕ · МОКАП 1.4.0", F("mono", 12), BRASS)
    return img


def main() -> int:
    tasks = [
        ("00_tokens.png", tokens),
        ("01_menu.png", menu),
        ("02_battle.png", battle),
        ("03_lobby.png", lobby),
        ("04_letter.png", letter),
        ("05_bar.png", bar),
        ("06_pause.png", pause),
        ("07_compare.png", compare),
    ]
    for name, fn in tasks:
        im = fn()
        im.save(OUT / name)
        print("ok", name, im.size)
    # контактный лист
    sheet = Image.new("RGB", (1280, 1080), BG)
    for i, name in enumerate(["02_battle.png", "01_menu.png", "04_letter.png",
                              "03_lobby.png", "05_bar.png", "06_pause.png"]):
        im = Image.open(OUT / name).resize((416, 234), Image.LANCZOS)
        sheet.paste(im, ((i % 3) * 432, (i // 3) * 270 + 20))
    sheet.save(OUT / "08_sheet.png")
    print("ok 08_sheet.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
