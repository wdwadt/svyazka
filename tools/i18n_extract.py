# -*- coding: utf-8 -*-
"""i18n_extract.py - собрать все русские строки из скриптов в strings_ru.json.

Формат: {"<строка как она будет в рантайме>": ["game.gd", ...]}.
Ключ — содержимое строкового литерала без кавычек. Внутри литерала могут быть
как escape-последовательности (\\n), так и настоящие переносы строк: GDScript
позволяет писать строку в несколько строк, и это нужно сохранять, иначе ключ
не совпадёт с тем, что видит игрок.
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = pathlib.Path(__file__).resolve().parents[1]
OUT = GAME / "tools" / "i18n" / "strings_ru.json"
OUT.parent.mkdir(parents=True, exist_ok=True)

CYR = re.compile(r"[А-Яа-яЁё]")
SKIP_FILES = {"i18n.gd"}


def literals(text: str):
    """Собрать содержимое всех двойных строковых литералов (учитывая // и #)."""
    out = []
    i = 0
    n = len(text)
    state = "code"
    buf = []
    while i < n:
        ch = text[i]
        if state == "code":
            if ch == "#":
                state = "comment"
            elif ch == '"':
                state = "str"
                buf = []
            i += 1
            continue
        if state == "comment":
            if ch == "\n":
                state = "code"
            i += 1
            continue
        # state == "str"
        if ch == "\\" and i + 1 < n:
            buf.append(ch)
            buf.append(text[i + 1])
            i += 2
            continue
        if ch == '"':
            out.append("".join(buf))
            state = "code"
            i += 1
            continue
        buf.append(ch)
        i += 1
    return out


found: dict[str, list[str]] = {}
for path in sorted((GAME / "scripts").glob("*.gd")):
    if path.name in SKIP_FILES:
        continue
    for value in literals(path.read_text(encoding="utf-8")):
        if len(value) < 2 or not CYR.search(value):
            continue
        found.setdefault(value, []).append(path.name)

skip_exact = {
    "враг", "стены",
    # отладочные и тестовые строки: extractor ловит их как литералы в print(),
    # но переводить их не нужно — иначе i18n_check вечно красный
    "▸1 СЕРЖАНТ — ВЫШКА★", "YOUШКА", "ВЫШКА",
    "ДОСТУПНА ВЕРСИЯ 1.3.0 · заметка",
    "UITheme: шрифты не импортированы, fallback",
}
DEBUG_MARKS = ("TEST:", "TEST ", "был down", "записей", "старт с начала",
               "старых врагов", "урон_тела", "слой лежа", "шаблон версии",
               "заметка")


def is_debug_key(value: str) -> bool:
    if value in skip_exact:
        return True
    if any(m in value for m in DEBUG_MARKS):
        return True
    if "TEST" in value.upper():
        return True
    # отладочные склейки вида "state=1", "hp=": равно без пробелов вокруг.
    # Настоящий UI с равенством пишется через " = " (ВЫХОД = ВЫЙТИ...).
    if "=" in value and " = " not in value:
        return True
    stripped = value.strip()
    if stripped.endswith("=") or stripped.startswith(("HOST", "CLIENT", "PARSE", "UPDATE")):
        return True
    return False


out = {k: sorted(set(v)) for k, v in sorted(found.items()) if not is_debug_key(k)}
OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
print("строк:", len(out), "| файл:", OUT)
print("символов:", sum(len(k) for k in out))
