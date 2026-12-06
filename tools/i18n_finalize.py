# -*- coding: utf-8 -*-
"""i18n_finalize.py - привести файлы переводов к текущему набору строк.

Переводчики работали со снимком strings_ru.json; после правок кода набор
ключей чуть меняется. Скрипт:
  * удаляет из перевода ключи, которых больше нет в исходнике;
  * дописывает новые ключи из таблицы MANUAL;
  * сохраняет файлы в порядке исходника и печатает отчёт.

Новые ключи без перевода в MANUAL выводятся списком — их нужно добавить
(это сигнал, что строку добавили в код, а перевод не дописали).
"""
from __future__ import annotations

import json
import pathlib
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = pathlib.Path(__file__).resolve().parents[1]
SRC = GAME / "tools" / "i18n" / "strings_ru.json"
I18N = GAME / "assets" / "i18n"

# переводы строк, добавленных в код позже снимка
MANUAL: dict[str, dict[str, str]] = {
    "ВЫ": {"en": "YOU", "es": "TÚ", "pt": "VOCÊ", "de": "DU", "fr": "VOUS"},
    "ЯЗЫК": {"en": "LANGUAGE", "es": "IDIOMA", "pt": "IDIOMA", "de": "SPRACHE",
             "fr": "LANGUE"},
    # 1.4.0: новые строки HUD и сетевых статусов
    "УМЕНИЯ": {"en": "ABILITIES", "es": "HABILIDADES", "pt": "HABILIDADES",
               "de": "FÄHIGKEITEN", "fr": "CAPACITÉS"},
    "ВЕРСИЯ": {"en": "VERSION", "es": "VERSIÓN", "pt": "VERSÃO",
               "de": "VERSION", "fr": "VERSION"},
    "ХОСТ ЗАКРЫЛ ИГРУ": {"en": "HOST CLOSED THE GAME",
                         "es": "EL ANFITRIÓN CERRÓ LA PARTIDA",
                         "pt": "O ANFITRIÃO FECHOU O JOGO",
                         "de": "HOST HAT DAS SPIEL BEENDET",
                         "fr": "L\'HÔTE A FERMÉ LA PARTIE"},
}


def main() -> int:
    src = json.loads(SRC.read_text(encoding="utf-8"))
    order = list(src.keys())
    expected = set(order)
    files = sorted(I18N.glob("*.json")) if I18N.is_dir() else []
    if not files:
        print("нет файлов переводов")
        return 1
    problems = 0
    for path in files:
        lang = path.stem
        data = json.loads(path.read_text(encoding="utf-8"))
        dropped = [k for k in data if k not in expected]
        missing = [k for k in order if k not in data]
        unknown = []
        for key in missing:
            value = MANUAL.get(key, {}).get(lang)
            if value is None:
                unknown.append(key)
                continue
            data[key] = value
        for key in dropped:
            data.pop(key, None)
        if unknown:
            problems += len(unknown)
            print("%-4s не хватает и нет в MANUAL: %s" % (lang, unknown[:5]))
        out = {k: data[k] for k in order if k in data}
        path.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
        print("%-4s строк %d | дописано %d | удалено %d"
              % (lang, len(out), len(missing) - len(unknown), len(dropped)))
    print()
    if problems:
        print("ИТОГ: добавь переводы в MANUAL, проблем:", problems)
        return 1
    print("ИТОГ: переводы выровнены по исходнику")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
