#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""publish.py - выпуск новой версии «Связки» одной командой.

Что делает:
  1. берёт версию из project.godot (`application/config/version`);
  2. пакует папки релиза в архивы: Windows (release/svyazka_win64) и
     Linux (release/svyazka_linux);
  3. заливает архивы в папку «Связка» на Google Drive (доступ по ссылке);
  4. переписывает манифест в Google Docs - игра читает его при запуске
     и берёт архив под свою платформу;
  5. только ПОСЛЕ записи манифеста удаляет прошлые архивы: иначе между
     удалением и загрузкой у игроков висит «скачивание сорвалось».

Манифест: ключ=значение построчно. Игра знает id документа наизусть
(`scripts/updater.gd`, MANIFEST_DOC), поэтому ссылка на манифест не меняется.

Ключи без префикса - сборка Windows, `linux_*` - Linux. У бета-канала свои
имена архивов (`*_beta.zip`), поэтому стабильный канал он не перетирает.

Использование:
    python tools/publish.py                     # полный выпуск обеих платформ
    python tools/publish.py --platform linux    # только Linux
    python tools/publish.py --no-upload         # только собрать архивы
    python tools/publish.py --notes "правки"    # текст заметки в манифесте
    python tools/publish.py --channel beta      # то же, но в бета-манифест
    python tools/publish.py --manifest-only 1.2.3 --notes "релиз"  # без заливки
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import re
import sys
import subprocess
import zipfile
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

GAME = Path(__file__).resolve().parents[1]                 # games/svyazka
WORKSPACE = GAME.parents[1]                                 # корень воркспейса
PROJECT = GAME / "project.godot"

DRIVE_FOLDER = "1tWTIoPhZaWsjTXw0BGRE4odDicsdqEKv"      # папка «Связка»
MANIFEST_DOC = "1rfWGar0H0cjAtrfOF5kSOO9r2lpFQ2d3bsciQdpJN_c"  # манифест обновлений
MANIFEST_BETA = "1qvzdn9GCEANvGhWU2xlzQFAT6H3qW0hGjamVTmv9NqA"  # канал «бета»: тот же формат, другой документ

PLATFORMS = {
    "win": {
        "dir": GAME / "release" / "svyazka_win64",
        "bin": "Svyazka.exe",
        "base": "svyazka_win64",
    },
    "linux": {
        "dir": GAME / "release" / "svyazka_linux",
        "bin": "Svyazka.x86_64",
        "base": "svyazka_linux",
    },
}

sys.path.insert(0, str(WORKSPACE / "scripts"))

import maton_google as gg  # noqa: E402


def zip_name(channel: str, key: str) -> str:
    """У каналов разные имена архивов: бета не должна перетирать стабильный."""
    return PLATFORMS[key]["base"] + ("_beta.zip" if channel == "beta" else ".zip")


def release_version() -> str:
    """Версия, под которую реально собран release/ (пишет tools/build_release.py)."""
    path = GAME / "release" / "version.txt"
    if not path.exists():
        return ""
    return path.read_text(encoding="utf-8").strip()


def exe_version(path: Path) -> str:
    """FileVersion Windows-сборки; пусто, если прочитать нельзя."""
    if not path.exists() or not sys.platform.startswith("win"):
        return ""
    ps = ("(Get-Item -LiteralPath '%s').VersionInfo.FileVersion" % str(path))
    try:
        out = subprocess.run(["powershell", "-NoProfile", "-Command", ps],
                             capture_output=True, text=True, timeout=20)
        return (out.stdout or "").strip()
    except Exception:  # noqa: BLE001
        return ""


def check_release_matches(version: str, force: bool) -> bool:
    """Не даём опубликовать манифест на старых бинарниках (BLOCKER 1.4.0)."""
    built = release_version()
    if built == "":
        print("ОТКАЗ: нет release/version.txt — пересобери release/ "
              "(python tools/build_release.py)")
        if not force:
            return False
    elif built != version:
        print("ОТКАЗ: release/ собран под %s, а публикуем %s — пересобери release/"
              % (built, version))
        if not force:
            return False
    for key, cfg in PLATFORMS.items():
        exe = Path(cfg["dir"]) / cfg["bin"]
        if not exe.exists():
            continue
        real = exe_version(exe)
        if real and not real.startswith(version):
            print("ОТКАЗ: %s имеет FileVersion %s, а публикуем %s"
                  % (exe.name, real, version))
            if not force:
                return False
    return True


def project_version() -> str:
    text = PROJECT.read_text(encoding="utf-8")
    m = re.search(r'config/version="([^"]+)"', text)
    if not m:
        raise SystemExit("в project.godot нет application/config/version")
    return m.group(1).strip()


def make_zip(release_dir: Path, zip_path: Path) -> Path:
    if not release_dir.is_dir():
        raise SystemExit("нет папки релиза: " + str(release_dir))
    if zip_path.exists():
        zip_path.unlink()
    files = sorted(p for p in release_dir.iterdir() if p.is_file() and p.suffix != ".import")
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for path in files:
            z.write(path, path.name)
    print("zip: %s (%.1f МБ, файлов %d)" % (zip_path.name, zip_path.stat().st_size / 1048576,
                                            len(files)))
    return zip_path


def find_previous(name: str) -> list[str]:
    res = gg.drive_search(name=name, folder_id=DRIVE_FOLDER, max_results=10)
    items = res.get("files") if isinstance(res, dict) else res
    out = []
    for item in items or []:
        if item.get("name") == name and item.get("id"):
            out.append(item["id"])
    return out


def upload_zip(path: Path, name: str) -> dict:
    up = gg.drive_upload(str(path), name=name, mime_type="application/zip",
                         parent_id=DRIVE_FOLDER, share_anyone=True)
    print("загружено %s: id=%s размер=%s" % (name, up.get("id"), up.get("size")))
    return up


def sha256_of(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def read_manifest(doc_id: str) -> dict:
    """Текущий манифест как словарь: нужен, чтобы не выкинуть чужую платформу."""
    out: dict = {}
    try:
        res = gg.docs_text(doc_id)
        text = ""
        if isinstance(res, dict):
            text = str(res.get("text") or res.get("content") or "")
        elif isinstance(res, str):
            text = res
        for line in text.replace("\r", "").split("\n"):
            line = line.strip().lstrip("\ufeff")
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            out[k.strip().lower()] = v.strip()
    except Exception as exc:  # noqa: BLE001 - манифест мог не читаться
        print("манифест: не прочитал текущий (%s)" % exc)
    return out


def manifest_text(version: str, packs: dict, notes: str, date: str,
                  keep: dict = None, channel: str = "stable") -> str:
    """Собрать текст манифеста: версия, оба архива, дата и заметка.
    Если выпускается одна платформа, блок другой берём из текущего манифеста."""
    keep = keep or {}
    lines = ["version=%s" % version]
    win = packs.get("win")
    if win:
        lines += [
            "file=%s" % zip_name(channel, "win"),
            "drive_id=%s" % win["id"],
            "size=%d" % win["size"],
        ]
        if win.get("sha"):
            lines.append("sha256=%s" % win["sha"])
    elif keep.get("drive_id"):
        for key in ("file", "drive_id", "size", "sha256"):
            if keep.get(key):
                lines.append("%s=%s" % (key, keep[key]))
    linux = packs.get("linux")
    if linux:
        lines += [
            "linux_file=%s" % zip_name(channel, "linux"),
            "linux_drive_id=%s" % linux["id"],
            "linux_size=%d" % linux["size"],
        ]
        if linux.get("sha"):
            lines.append("linux_sha256=%s" % linux["sha"])
    elif keep.get("linux_drive_id"):
        for key in ("linux_file", "linux_drive_id", "linux_size", "linux_sha256"):
            if keep.get(key):
                lines.append("%s=%s" % (key, keep[key]))
    lines += ["date=%s" % date, "notes=%s" % notes]
    return "\n".join(lines) + "\n"


def rewrite_doc(doc_id: str, text: str) -> None:
    """Заменить тело документа одной пакетной операцией.

    Удаление и вставка идут одним batchUpdate: если бы это были два вызова,
    сбой между ними оставлял пустой манифест («в облаке пусто»).
    """
    try:
        gg.drive_share(doc_id, role="reader", share_type="anyone")
    except Exception as exc:  # noqa: BLE001 - доступ мог быть уже выдан
        print("манифест: доступ не обновлён (%s)" % exc)
    doc = gg.docs_get(doc_id)
    body = (doc.get("body") or {}).get("content") or []
    end = 1
    for node in body:
        end = max(end, int(node.get("endIndex") or 0))
    end -= 1  # последний перевод строки трогать нельзя
    requests = []
    if end > 1:
        requests.append({"deleteContentRange": {"range": {"startIndex": 1, "endIndex": end}}})
    requests.append({"insertText": {"location": {"index": 1}, "text": text}})
    gg.docs_batch_update(doc_id, requests)
    print("манифест обновлён:", doc_id)


def selected(args, key: str) -> bool:
    return args.platform in ("all", key)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--notes", default="", help="заметка к версии (одна строка)")
    ap.add_argument("--no-upload", action="store_true", help="только собрать архивы")
    ap.add_argument("--manifest-only", metavar="VERSION",
                    help="не заливать файлы, только переписать манифест")
    ap.add_argument("--channel", choices=["stable", "beta"], default="stable",
                    help="какой манифест писать: stable (по умолчанию) или beta")
    ap.add_argument("--platform", choices=["all", "win", "linux"], default="all",
                    help="какие платформы выпускать (по умолчанию обе)")
    ap.add_argument("--force", action="store_true",
                    help="публиковать, даже если release/ не совпадает с версией")
    args = ap.parse_args()
    doc_id = MANIFEST_BETA if args.channel == "beta" else MANIFEST_DOC

    date = datetime.date.today().isoformat()

    if args.manifest_only:
        version = args.manifest_only.strip()
        project = project_version()
        if version != project and not args.force:
            print("ОТКАЗ: --manifest-only %s, а в project.godot версия %s"
                  % (version, project))
            return 1
        if not check_release_matches(version, args.force):
            return 1
        notes = args.notes.strip() or "обновление %s" % version
        cloud = read_manifest(doc_id)
        packs = {}
        for key, cfg in PLATFORMS.items():
            if not selected(args, key):
                continue
            name = zip_name(args.channel, key)
            found = find_previous(name)
            if not found:
                print("на Drive нет %s — платформа %s пропущена" % (name, key))
                continue
            info = gg.drive_get(found[0])
            size = int(info.get("size") or 0)
            local = GAME / "release" / name
            sha = sha256_of(local) if local.is_file() else ""
            if sha and local.stat().st_size != size:
                raise SystemExit("локальный %s (%d) не совпадает с облачным (%d) — пересобери"
                                 % (name, local.stat().st_size, size))
            if not sha:
                raise SystemExit("нет локального %s — не могу посчитать sha256; "
                                 "положи архив в release/ или выпусти обе платформы"
                                 % local.name)
            # --manifest-only имеет смысл, только если облачный архив уже этот же:
            # иначе sha в манифесте разойдётся с файлом у игрока
            cloud_sha = cloud.get("linux_sha256" if key == "linux" else "sha256", "")
            if cloud_sha and cloud_sha != sha and not args.force:
                raise SystemExit("ОТКАЗ: локальный %s не совпадает по sha256 с облачным "
                                 "манифестом (%s) — это не тот архив; сначала залей файлы"
                                 % (name, cloud_sha[:12]))
            packs[key] = {"id": found[0], "size": size, "sha": sha}
        if not packs:
            raise SystemExit("нечего писать в манифест")
        rewrite_doc(doc_id, manifest_text(version, packs, notes, date,
                                          read_manifest(doc_id), args.channel))
        print("манифест: версия %s, канал %s, платформы %s"
              % (version, args.channel, ", ".join(packs)))
        for key, pack in packs.items():
            if pack.get("sha"):
                print("  %s: %s (%d байт) sha256=%s" % (key, pack["id"], pack["size"], pack["sha"]))
        return 0

    version = project_version()
    print("версия сборки:", version)
    if not check_release_matches(version, args.force):
        return 1
    notes = args.notes.strip() or "обновление %s" % version

    packs = {}
    old_ids: list[str] = []
    for key, cfg in PLATFORMS.items():
        if not selected(args, key):
            continue
        if not (cfg["dir"] / cfg["bin"]).is_file():
            print("нет бинарника %s — платформа %s пропущена" % (cfg["bin"], key))
            continue
        name = zip_name(args.channel, key)
        path = make_zip(cfg["dir"], GAME / "release" / name)
        if args.no_upload:
            continue
        old_ids.extend(find_previous(name))
        up = upload_zip(path, name)
        size = int(up.get("size") or path.stat().st_size)
        packs[key] = {"id": up["id"], "size": size, "sha": sha256_of(path)}
    if args.no_upload:
        print("--no-upload: на этом всё")
        return 0
    if not packs:
        raise SystemExit("ни одной платформы не собралось — манифест не трогаю")

    # чужие платформы не выкидываем, но частичный выпуск новой версии опасен:
    # вторая ОС увидит «доступна N», скачает архив прошлой версии и зациклится
    keep = read_manifest(doc_id) if len(packs) < len(PLATFORMS) else {}
    if len(packs) < len(PLATFORMS):
        kept = str(keep.get("version") or "")
        if kept != version:
            raise SystemExit(
                "частичный выпуск: в манифесте версия %s, а выпускается %s. "
                "Собери обе платформы, иначе вторая ОС будет качать прошлый архив"
                % (kept or "нет", version))
    rewrite_doc(doc_id, manifest_text(version, packs, notes, date, keep, args.channel))

    # прошлые архивы удаляем только теперь, когда манифест уже на новый файл
    for old in old_ids:
        try:
            gg.drive_delete(old)
            print("удалён прошлый архив:", old)
        except Exception as exc:  # noqa: BLE001
            print("прошлый архив %s не удалился (%s)" % (old, exc))

    print("\nготово:")
    for key, pack in packs.items():
        print("  %-5s файл: https://drive.google.com/file/d/%s/view" % (key, pack["id"]))
        print("        sha256: %s" % pack["sha"])
    print("  манифест: https://docs.google.com/document/d/%s/export?format=txt" % doc_id)
    print("  версия в манифесте:", version)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
