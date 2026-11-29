# -*- coding: utf-8 -*-
"""i18n_normalize.py - многострочные строковые литералы -> однострочные с \\n.

В GDScript строку можно писать через несколько строк, но для локализации это
неудобно: экстрактор и переводчики ждут один литерал. Скрипт проходит по коду
и заменяет настоящие переносы внутри двойных кавычек на двухсимвольную
последовательность \\n. Комментарии и код не трогаются.

    python tools/i18n_normalize.py [--check]

--check только показывает, сколько литералов пришлось бы поправить.
"""
from __future__ import annotations

import pathlib
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = pathlib.Path(__file__).resolve().parents[1]
SCRIPTS = GAME / "scripts"


def fix_file(text: str) -> tuple[str, int, int]:
    """Вернуть (новый_текст, литералов_с_переносами, переносов_заменено)."""
    out: list[str] = []
    i = 0
    n = len(text)
    state = "code"          # code | comment | dq | sq
    literals = 0
    newlines = 0
    in_multiline = False
    while i < n:
        ch = text[i]
        if state == "code":
            if ch == "#":
                state = "comment"
                out.append(ch)
            elif ch == '"':
                state = "dq"
                in_multiline = False
                out.append(ch)
            elif ch == "'":
                state = "sq"
                in_multiline = False
                out.append(ch)
            else:
                out.append(ch)
            i += 1
            continue
        if state == "comment":
            out.append(ch)
            if ch == "\n":
                state = "code"
            i += 1
            continue
        # внутри строки
        if ch == "\\" and i + 1 < n:
            out.append(ch)
            out.append(text[i + 1])
            i += 2
            continue
        if (state == "dq" and ch == '"') or (state == "sq" and ch == "'"):
            if in_multiline:
                literals += 1
            state = "code"
            out.append(ch)
            i += 1
            continue
        if ch == "\n":
            newlines += 1
            in_multiline = True
            out.append("\\n")
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out), literals, newlines


def main() -> int:
    check = "--check" in sys.argv
    total_l = total_n = 0
    for path in sorted(SCRIPTS.glob("*.gd")):
        raw = path.read_bytes()
        text = raw.decode("utf-8")
        fixed, literals, newlines = fix_file(text)
        if literals:
            total_l += literals
            total_n += newlines
            print("%-22s литералов %2d, переносов %3d" % (path.name, literals, newlines))
            if not check:
                path.write_bytes(fixed.encode("utf-8"))
    print("итого: литералов", total_l, "| переносов", total_n,
          "|", "только проверка" if check else "исправлено")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
