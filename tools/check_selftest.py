#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""check_selftest.py - сверять пары `TEST: ... expect ...` в логе --selftest.

Проверяются строки, где ожидание состоит из true/false или из чисел:
факты берутся из токенов `ключ=значение` (слэш — несколько значений).
Строки с формулами (< 6, >= 6, строки-статусы) пропускаются: их проверяет
человек, а не скрипт.

Запуск:  python3 tools/check_selftest.py selftest.log
Код 1 — есть расхождения или слишком мало проверенных строк.
"""
from __future__ import annotations

import pathlib
import sys


def norm(value: str) -> str:
    v = value.strip().strip(",;:()")
    low = v.lower()
    if low in ("true", "да", "yes"):
        return "true"
    if low in ("false", "нет", "no"):
        return "false"
    try:
        f = float(v)
        return str(int(f)) if f.is_integer() else ("%g" % f)
    except ValueError:
        return low


NUM = ("int", "float")


def kind(value: str) -> str:
    if value == "true" or value == "false":
        return "bool"
    try:
        float(value)
        return "num"
    except ValueError:
        return "str"


def actual_values(left: str) -> list[str]:
    out: list[str] = []
    for token in left.split():
        if "=" not in token:
            continue
        chunk = token.rsplit("=", 1)[1]
        out.extend(norm(x) for x in chunk.split("/") if x != "")
    return out


def check(path: pathlib.Path) -> int:
    if not path.exists():
        print("нет файла:", path)
        return 1
    total = 0
    checked = 0
    skipped = 0
    bad = 0
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if "TEST: " not in line or " expect " not in line:
            continue
        total += 1
        left, right = line.split(" expect ", 1)
        left = left.split("TEST: ", 1)[1]
        expected = [norm(x) for x in right.strip().split("/") if x.strip() != ""]
        kinds = {kind(e) for e in expected}
        actual = actual_values(left)
        if kinds == {"bool"}:
            actual = [a for a in actual if kind(a) == "bool"]
            if not actual:
                skipped += 1
                continue  # строка печатает текст, а не bool
            want = expected
        elif kinds == {"num"}:
            actual = [a for a in actual if kind(a) == "num"]
            want = expected
            # у чисел может быть пояснение в скобках — берём первые N значений
            actual = actual[: len(want)]
        else:
            skipped += 1
            continue
        checked += 1
        ok = len(actual) == len(want) and all(a == e for a, e in zip(actual, want))
        if not ok:
            bad += 1
            print("РАСХОЖДЕНИЕ:", line[:220])
            print("   факт:", "/".join(actual), " ожидали:", "/".join(want))
    print("TEST-строк: %d, проверено: %d, пропущено (формулы/строки): %d, расхождений: %d"
          % (total, checked, skipped, bad))
    text = path.read_text(encoding="utf-8", errors="replace")
    if "SELFTEST DONE" not in text:
        print("ОШИБКА: в логе нет SELFTEST DONE — прогон упал или обрезан")
        return 1
    if total < 90 or checked < 45:
        print("ОШИБКА: TEST-строк %d, проверяемых %d — меньше базовых 90/45; "
              "лог обрезан или часть проверок пропала" % (total, checked))
        return 1
    return 1 if bad else 0


if __name__ == "__main__":
    target = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "selftest.log")
    raise SystemExit(check(target))
