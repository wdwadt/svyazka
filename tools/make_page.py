#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""make_page.py - страница игры «Связка»: скриншоты, как играть, changelog.

Собирается в один файл: картинки вшиваются в base64, поэтому страница
открывается без интернета и без папки рядом.

    python tools/make_page.py                          # release/svyazka_win64/страница.html
    python tools/make_page.py --out D:/tmp/page.html   # куда угодно
"""
from __future__ import annotations

import argparse
import base64
import io
import pathlib
import re

from PIL import Image

GAME = pathlib.Path(__file__).resolve().parents[1]
SHOTS = GAME / "shots"
RELEASE = GAME / "release" / "svyazka_win64"

# какие скриншоты идут на страницу: файл, подпись
PICKS = [
    ("01_menu.png", "Меню"),
    ("04_lobby.png", "Казарма: лобби с настройками у хоста"),
    ("06_battle.png", "Бой: общий запас жизни и верёвка"),
    ("13a_order.png", "Приказ сержанта"),
    ("13c_down.png", "Отряд на нуле: медик поднимает"),
    ("14a_night.png", "Глава 3: ночь и фонари"),
    ("15a_water.png", "Глава 4: вода и отход"),
    ("17b_bar.png", "Бар: у выбывших сердца гаснут навсегда"),
    ("18b_final_knife.png", "Финал: один остался"),
]


def version() -> str:
    text = (GAME / "project.godot").read_text(encoding="utf-8")
    m = re.search(r'config/version="([^"]+)"', text)
    return m.group(1) if m else "0.0.0"


def thumb(path: pathlib.Path, width: int = 920) -> str:
    img = Image.open(path).convert("RGB")
    k = width / img.width
    img = img.resize((width, int(img.height * k)), Image.LANCZOS)
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=74, optimize=True)
    return base64.b64encode(buf.getvalue()).decode("ascii")


def changelog() -> list[tuple[str, str]]:
    """Пары (версия, что появилось) из реестра VERSIONS.md."""
    # строки таблицы бывают жирными (| **v1.0.0** | **major** | …):
    # Markdown снимаем до разбора, иначе changelog обрывался на 0.17.0
    text = (GAME / "VERSIONS.md").read_text(encoding="utf-8").replace("**", "")
    rows = []
    for m in re.finditer(r"^\| (v[\d.]+) \| (\w+[¹]*) \| (.+?) \|$", text, re.M):
        ver, kind, what = m.group(1), m.group(2), m.group(3)
        rows.append((ver, f"<b>{kind}</b> · {what}"))
    return list(reversed(rows))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(RELEASE / "страница.html"))
    args = ap.parse_args()

    ver = version()
    cards = []
    missing = []
    for name, caption in PICKS:
        p = SHOTS / name
        if not p.is_file():
            missing.append(name)
            continue
        cards.append(
            f'<figure><img src="data:image/jpeg;base64,{thumb(p)}" alt="{caption}">'
            f"<figcaption>{caption}</figcaption></figure>"
        )

    log = "".join(f"<li><code>{v}</code> — {w}</li>" for v, w in changelog())

    html = f"""<!doctype html>
<html lang="ru"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>СВЯЗКА · {ver}</title>
<style>
 :root {{ --bg:#14130f; --ink:#e6e0d0; --dim:#9a9483; --gold:#d8b45c; }}
 * {{ box-sizing:border-box; }}
 body {{ margin:0; background:var(--bg); color:var(--ink);
   font:16px/1.55 Georgia, "Times New Roman", serif; }}
 header {{ padding:56px 24px 24px; text-align:center;
   background:radial-gradient(circle at 50% 0%, #2a2519 0%, var(--bg) 70%); }}
 h1 {{ margin:0; font-size:56px; letter-spacing:.12em; }}
 .tag {{ color:var(--gold); letter-spacing:.08em; margin-top:6px; }}
 main {{ max-width:1000px; margin:0 auto; padding:8px 24px 64px; }}
 h2 {{ margin:44px 0 12px; font-size:24px; color:var(--gold); font-weight:normal;
   border-bottom:1px solid #34302400; letter-spacing:.04em; }}
 h2:after {{ content:""; display:block; height:1px; background:#3a3427; margin-top:8px; }}
 p.lead {{ font-size:19px; color:#cfc9b8; }}
 .grid {{ display:grid; grid-template-columns:repeat(auto-fit,minmax(300px,1fr)); gap:18px; }}
 figure {{ margin:0; background:#1b1a15; border:1px solid #2e2a20; padding:8px; }}
 figure img {{ width:100%; display:block; }}
 figcaption {{ color:var(--dim); font-size:14px; padding:8px 4px 2px; }}
 table {{ border-collapse:collapse; width:100%; margin:10px 0; }}
 th,td {{ text-align:left; padding:7px 10px; border-bottom:1px solid #2b271f; }}
 th {{ color:var(--gold); font-weight:normal; }}
 code {{ color:#f0e2b8; }}
 ul {{ padding-left:22px; }}
 li {{ margin:5px 0; }}
 .note {{ color:var(--dim); font-size:14px; }}
 kbd {{ background:#24211a; border:1px solid #3b352a; border-radius:3px;
   padding:1px 6px; font-family:Consolas,monospace; font-size:14px; }}
</style></head><body>
<header>
  <h1>СВЯЗКА</h1>
  <div class="tag">семь дней до смены · версия {ver}</div>
</header>
<main>
<p class="lead">Сюжетный кооп на четверых за одним экраном. Один запас жизни на всех,
одна верёвка на четверых и нож, который решает, кто останется.</p>

<h2>Скриншоты</h2>
<div class="grid">
{''.join(cards)}
</div>

<h2>Как играть</h2>
<p>Четыре бойца на одной клавиатуре или на геймпадах. Стрельба идёт в сторону
последнего шага — мыши нет.</p>
<table>
<tr><th>Игрок</th><th>Ходить</th><th>Стрелять</th><th>Нож</th><th>Роль</th></tr>
<tr><td>1 · жёлтый · сержант</td><td>W A S D</td><td>E</td><td>Q</td><td><kbd>Z</kbd> приказ</td></tr>
<tr><td>2 · синий · сапёр</td><td>T F G H</td><td>R</td><td>Y</td><td><kbd>V</kbd> мина</td></tr>
<tr><td>3 · красный · медик</td><td>I J K L</td><td>O</td><td>U</td><td><kbd>M</kbd> подъём</td></tr>
<tr><td>4 · зелёный · новобранец</td><td>стрелки</td><td>SHIFT</td><td>CTRL</td><td><kbd>ПРОБЕЛ</kbd> бинокль</td></tr>
</table>
<p class="note">Геймпад: стик или крестовина — ход, A/RB — огонь, B — нож, X/Y — роль.
В меню START — «дальше», B — «назад».</p>

<h2>Установка</h2>
<ul>
<li><b>Windows</b>: распаковать архив и запустить <code>Svyazka.exe</code>.
  Порт 7777/UDP открывает <code>РАЗРЕШИТЬ_В_БРАНДМАУЭРЕ.bat</code> — только для
  прямого подключения через интернет, в локальной сети не нужно.</li>
<li><b>Linux</b> (x86_64): распаковать, <code>chmod +x Svyazka.x86_64</code>, запустить
  <code>./Svyazka.x86_64</code> или <code>./ЗАПУСТИТЬ.sh</code>. Нужны OpenGL 3.3
  (mesa), ALSA или PulseAudio; для порта в файрволе — <code>sudo ufw allow 7777/udp</code>.</li>
</ul>
<p class="note">Обе сборки лежат в одной папке на Drive и обновляются из игры: она сама
берёт архив под свою систему.</p>
<p class="note"><b>Windows и SmartScreen.</b> Сборка не подписана сертификатом:
при первом запуске Windows может написать «Система Windows защитила ваш компьютер».
Нажмите «Подробнее» → «Выполнить в любом случае» или разблокируйте ZIP до распаковки
(правой кнопкой → Свойства → Разблокировать). В папке игры есть
<code>РАЗБЛОКИРОВАТЬ_ФАЙЛЫ.bat</code>.</p>

<h2>Что внутри</h2>
<ul>
<li><b>Пролог и семь глав</b>: окоп, «Затмение» с боссом-солнцем, ночь за «языком»,
  затопленный окоп с отходом, минное поле, контрудар и последняя смена.</li>
<li><b>Один запас жизни на всех</b>: десять сердец на отряд, свой выстрел по своему тоже −1.</li>
<li><b>Верёвка</b>: за мягким пределом тянет, за жёстким не даёт разойтись.</li>
<li><b>Четыре роли</b>: приказ, мина, подъём, бинокль — у каждой одна кнопка.</li>
<li><b>Нож</b>: на красной полоске один может остаться, остальные получат три сердца.</li>
<li><b>Три финала</b>: уйти тихо, остаться стоять или резать верёвку.</li>
<li><b>Сеть до четырёх машин</b> по IP: лобби с никами, переподключение, интерполяция.</li>
</ul>

<h2>Changelog</h2>
<ul>{log}</ul>

<p class="note">Обновления игра проверяет сама: НАСТРОЙКИ → ПРОВЕРИТЬ ОБНОВЛЕНИЯ.
Есть канал «бета» отдельно от стабильного.</p>
</main></body></html>
"""
    out = pathlib.Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(html, encoding="utf-8")
    size = out.stat().st_size / 1024
    if missing:
        print("ВНИМАНИЕ: нет скриншотов: " + ", ".join(missing))
    if len(cards) < len(PICKS):
        print("ВНИМАНИЕ: на страницу попало %d из %d кадров" % (len(cards), len(PICKS)))
    print("страница: %s (%.0f КБ, версия %s, скриншотов %d)" % (out, size, ver, len(cards)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
