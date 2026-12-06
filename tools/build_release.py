# -*- coding: utf-8 -*-
"""build_release.py — собрать release/ под текущую версию из project.godot.

Шаги: экспорт Windows и Linux → раскладка бинарников и документов в
release/svyazka_win64 и release/svyazka_linux → страница → release/version.txt.
Печатает FileVersion exe и размеры; без неё publish.py откажется публиковать.

Запуск: python tools/build_release.py [--skip-export] [--skip-page]
"""
from __future__ import annotations

import argparse
import pathlib
import re
import shutil
import subprocess
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = pathlib.Path(__file__).resolve().parents[1]
GODOT = pathlib.Path(r"C:\Users\user\AppData\Local\Programs\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe")
RELEASE = GAME / "release"

DOCS = ["README.md", "ROADMAP.md", "VERSIONS.md"]

# что переносим из прошлой сборки как есть (тексты/скрипты/иконки)
WIN_TEMPLATES = ["КАК_ИГРАТЬ.txt", "РАЗРЕШИТЬ_В_БРАНДМАУЭРЕ.bat", "иконка.png", "icon.png"]
LINUX_TEMPLATES = ["КАК_ИГРАТЬ.txt", "ЗАПУСТИТЬ.sh", "иконка.png", "icon.png"]


def project_version() -> str:
    text = (GAME / "project.godot").read_text(encoding="utf-8")
    m = re.search(r'config/version="([^"]+)"', text)
    if not m:
        raise SystemExit("в project.godot нет config/version")
    return m.group(1)


def run(cmd: list[str], timeout: int = 900) -> int:
    print(">", " ".join(str(c) for c in cmd))
    return subprocess.run(cmd, cwd=GAME, timeout=timeout).returncode


def backup_templates(platform_dir: pathlib.Path, names: list[str]) -> dict[str, bytes]:
    out = {}
    for n in names:
        f = platform_dir / n
        if f.exists():
            out[n] = f.read_bytes()
    return out


def fix_version_text(data: bytes, version: str) -> bytes:
    text = data.decode("utf-8", errors="replace")
    # в шаблонах версия встречается и в «Версия 1.3.0», и в путях — меняем все
    text = re.sub(r"\b\d+\.\d+\.\d+\b", version, text)
    return text.encode("utf-8")


def put(path: pathlib.Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-export", action="store_true")
    ap.add_argument("--skip-page", action="store_true")
    args = ap.parse_args()

    version = project_version()
    print("версия:", version)
    win_dir = RELEASE / "svyazka_win64"
    linux_dir = RELEASE / "svyazka_linux"
    win_backup = backup_templates(win_dir, WIN_TEMPLATES)
    linux_backup = backup_templates(linux_dir, LINUX_TEMPLATES)

    if not args.skip_export:
        subprocess.run(["taskkill", "/IM", "Svyazka.exe", "/F"],
                       capture_output=True, text=True)
        if run([str(GODOT), "--headless", "--path", str(GAME),
                "--export-release", "Windows Desktop", "build/Svyazka.exe"]) != 0:
            print("ОШИБКА: экспорт Windows")
            return 1
        if run([str(GODOT), "--headless", "--path", str(GAME),
                "--export-release", "Linux", "build/Svyazka.x86_64"]) != 0:
            print("ОШИБКА: экспорт Linux")
            return 1

    win_exe = GAME / "build" / "Svyazka.exe"
    linux_bin = GAME / "build" / "Svyazka.x86_64"
    for f in (win_exe, linux_bin):
        if not f.exists() or f.stat().st_size < 20 * 1024 * 1024:
            print("ОШИБКА: нет бинарника", f)
            return 1

    # Windows
    shutil.copy2(win_exe, win_dir / "Svyazka.exe")
    for n in DOCS:
        put(win_dir / n, fix_version_text((GAME / n).read_bytes(), version))
    for n, data in win_backup.items():
        put(win_dir / n, fix_version_text(data, version))
    if not (win_dir / "РАЗРЕШИТЬ_В_БРАНДМАУЭРЕ.bat").exists():
        print("предупреждение: нет РАЗРЕШИТЬ_В_БРАНДМАУЭРЕ.bat")

    # Linux
    shutil.copy2(linux_bin, linux_dir / "Svyazka.x86_64")
    for n in DOCS:
        put(linux_dir / n, fix_version_text((GAME / n).read_bytes(), version))
    for n, data in linux_backup.items():
        put(linux_dir / n, fix_version_text(data, version))
    if not (linux_dir / "ЗАПУСТИТЬ.sh").exists():
        print("предупреждение: нет ЗАПУСТИТЬ.sh")

    # страница со свежими скриншотами
    if not args.skip_page:
        py = sys.executable
        run([py, "tools/make_page.py"], timeout=300)
        run([py, "tools/make_page.py", "--out",
             str(linux_dir / "страница.html")], timeout=300)
    if (RELEASE / "страница.html").exists():
        put(win_dir / "страница.html", (RELEASE / "страница.html").read_bytes())
        put(linux_dir / "страница.html", (RELEASE / "страница.html").read_bytes())

    # версия, по которой publish.py проверит сборку
    put(RELEASE / "version.txt", (version + "\n").encode("utf-8"))

    # отчёт
    ps = ("(Get-Item -LiteralPath '%s').VersionInfo.FileVersion" % str(win_dir / "Svyazka.exe"))
    try:
        fv = subprocess.run(["powershell", "-NoProfile", "-Command", ps],
                            capture_output=True, text=True, timeout=20).stdout.strip()
    except Exception:  # noqa: BLE001
        fv = "?"
    print("Windows FileVersion:", fv)
    print("release/version.txt:", version)
    for d in (win_dir, linux_dir):
        total = sum(f.stat().st_size for f in d.rglob("*") if f.is_file())
        print("%-20s %.1f МБ" % (d.name, total / 1048576.0))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
