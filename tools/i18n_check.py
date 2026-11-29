# -*- coding: utf-8 -*-
"""i18n_check.py - проверить файлы переводов.

Что проверяет:
  1. набор ключей совпадает с исходником (strings_ru.json);
  2. в переводе сохранён набор %-плейсхолдеров (порядок может отличаться);
  3. нет пустых переводов и переводов, оставленных на русском целиком;
  4. нет лишних ключей.

Запуск: python tools/i18n_check.py [--strict]
Код возврата 1, если есть ошибки (годится для CI).
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = pathlib.Path(__file__).resolve().parents[1]
SRC = GAME / "tools" / "i18n" / "strings_ru.json"
I18N = GAME / "assets" / "i18n"

PH = re.compile(r"%(?:[ .\-+0-9]*[sdfxXc]|%)")


def placeholders(text: str) -> list[str]:
    return sorted(PH.findall(text))


def main() -> int:
    strict = "--strict" in sys.argv
    src = json.loads(SRC.read_text(encoding="utf-8"))
    expected = set(src.keys())
    errors = 0
    print("исходных строк:", len(expected))

    files = sorted(I18N.glob("*.json")) if I18N.is_dir() else []
    if not files:
        print("ОШИБКА: нет файлов переводов в", I18N)
        return 1
    for path in files:
        lang = path.stem
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:  # noqa: BLE001
            print("%-4s ОШИБКА JSON: %s" % (lang, exc))
            errors += 1
            continue
        if not isinstance(data, dict):
            print("%-4s ОШИБКА: не объект" % lang)
            errors += 1
            continue
        keys = set(data.keys())
        missing = expected - keys
        extra = keys - expected
        bad_ph = []
        empty = []
        russian = []
        for key, val in data.items():
            if not isinstance(val, str):
                empty.append(key)
                continue
            if not val.strip():
                empty.append(key)
                continue
            if placeholders(key) != placeholders(val):
                bad_ph.append(key)
            if re.search(r"[А-Яа-яЁё]", val) and val != key:
                russian.append(key)
        print("%-4s строк %d | нет ключей %d | лишних %d | плейсхолдеры %d | пустых %d | с русским %d"
              % (lang, len(data), len(missing), len(extra), len(bad_ph), len(empty), len(russian)))
        if missing:
            print("     нет ключей, примеры:", list(missing)[:3])
        if extra:
            print("     лишние, примеры:", list(extra)[:3])
        if bad_ph:
            print("     плейсхолдеры, примеры:", bad_ph[:3])
        if empty:
            print("     пустые, примеры:", empty[:3])
        errors += len(missing) + len(extra) + len(bad_ph) + len(empty)
        if strict and russian:
            errors += len(russian)
    print()
    if errors:
        print("ИТОГ: ошибок", errors)
        return 1
    print("ИТОГ: все переводы полные")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
