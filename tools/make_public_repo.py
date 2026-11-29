# -*- coding: utf-8 -*-
"""make_public_repo.py - собрать чистую папку с исходниками для публичного репозитория.

Копирует только то, что нужно для сборки и документации: без build/, release/,
shots/ и рабочих заметок. Добавляет LICENSE и .gitignore (по желанию — .github).

    python tools/make_public_repo.py --out ..\\svyazka-public
    python tools/make_public_repo.py --out ..\\svyazka-public --license gpl3
    python tools/make_public_repo.py --out ..\\svyazka-public --init-git

Лицензии по умолчанию нет — её выбирает автор игры. Поддерживаются:
mit (текст встроен), gpl3/apache2 (текст берётся из интернета или кладётся
вручную; скрипт об этом напомнит).
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = Path(__file__).resolve().parents[1]

# что попадает в публичный репозиторий
DIRS = ["scripts", "tools", "docs", "assets"]
FILES = ["project.godot", "main.tscn", "export_presets.cfg", "README.md",
         "ROADMAP.md", "VERSIONS.md", "icon.png", "icon.ico", ".gitattributes"]
SKIP_DIRS = {"__pycache__", ".godot"}

MIT = """MIT License

Copyright (c) {year} {author}

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
"""

GITIGNORE = """# Godot
.godot/
*.import
export.cfg
# сборка и релизы
build/
release/
*.zip
*.exe
# служебное
__pycache__/
*.pyc
"""


def copy_dir(src: Path, dst: Path) -> int:
    n = 0
    for path in src.rglob("*"):
        if path.is_dir():
            continue
        rel = path.relative_to(src)
        if any(part in SKIP_DIRS for part in rel.parts):
            continue
        target = dst / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, target)
        n += 1
    return n


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, help="куда собрать репозиторий")
    ap.add_argument("--license", choices=["mit", "gpl3", "apache2", "none"],
                    default="none", help="какая лицензия: mit (текст встроен), "
                                          "gpl3/apache2 (нужен текст), none (без файла)")
    ap.add_argument("--author", default="автор «Связки»", help="имя в копирайте MIT")
    ap.add_argument("--init-git", action="store_true", help="git init и первый коммит")
    args = ap.parse_args()

    out = Path(args.out).resolve()
    if out.exists() and any(out.iterdir()):
        raise SystemExit("папка %s уже не пустая — выбери другую или удали её" % out)
    out.mkdir(parents=True, exist_ok=True)

    total = 0
    for d in DIRS:
        src = GAME / d
        if not src.is_dir():
            print("нет папки:", d)
            continue
        n = copy_dir(src, out / d)
        print("  %-10s %4d файлов" % (d, n))
        total += n
    for f in FILES:
        src = GAME / f
        if src.is_file():
            shutil.copy2(src, out / f)
            total += 1
        else:
            print("нет файла:", f)

    (out / ".gitignore").write_text(GITIGNORE, encoding="utf-8")

    if args.license == "mit":
        import datetime
        (out / "LICENSE").write_text(
            MIT.format(year=datetime.date.today().year, author=args.author),
            encoding="utf-8")
        print("LICENSE: MIT")
    elif args.license in ("gpl3", "apache2"):
        name = "GNU GPL v3" if args.license == "gpl3" else "Apache License 2.0"
        src_txt = GAME / "tools" / "licenses" / ("GPL-3.0.txt" if args.license == "gpl3"
                                                 else "Apache-2.0.txt")
        if src_txt.is_file():
            shutil.copy2(src_txt, out / "LICENSE")
            print("LICENSE:", name)
        else:
            print("ВНИМАНИЕ: нет %s — положи текст %s в %s/LICENSE вручную"
                  % (src_txt, name, out))
    else:
        print("лицензия не выбрана: файла LICENSE нет (SignPath требует OSI-лицензию)")

    ci_src = GAME / "tools" / "ci" / "build.yml"
    if ci_src.is_file():
        wf = out / ".github" / "workflows"
        wf.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ci_src, wf / "build.yml")
        print("CI: .github/workflows/build.yml (сборка двух платформ)")

    print("\nитого файлов:", total + 2)
    print("папка:", out)

    if args.init_git:
        subprocess.run(["git", "init", "-q"], cwd=out, check=False)
        subprocess.run(["git", "add", "-A"], cwd=out, check=False)
        subprocess.run(["git", "-c", "user.name=AutoClaw", "-c", "user.email=autoclaw@local",
                        "commit", "-q", "-m", "«Связка»: открытые исходники"], cwd=out,
                       check=False)
        print("git: репозиторий инициализирован, коммит создан")
    else:
        print("дальше: git init && git add -A && git commit -m \"Связка: исходники\"")
    print("потом: git remote add origin <url> && git push -u origin main")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
