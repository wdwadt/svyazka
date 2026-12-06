# 09. Сборка и выпуск

## Что установлено на машине

- Godot **4.7.2** (`%LOCALAPPDATA%\Programs\Godot\4.7.2`), для CLI — `*_console.exe`.
- Шаблоны экспорта: `%APPDATA%\Godot\export_templates\4.7.2.stable`
  (нужны и Windows, и Linux — Linux-шаблон `linux_release.x86_64` уже стоит).
- Python 3.10 (`%LOCALAPPDATA%\Programs\Python\Python310\python.exe`), PIL, scipy.
- ffmpeg — для сжатия звука (`C:\ProgramData\chocolatey\bin\ffmpeg.exe`).

## Пресеты экспорта

`export_presets.cfg` содержит два пресета:

| пресет | платформа | путь | что получается |
|---|---|---|---|
| `Windows Desktop` | Windows Desktop | `build/Svyazka.exe` | exe ~106 МБ, PCK внутри |
| `Linux` | Linux/X11 | `build/Svyazka.x86_64` | ELF ~74 МБ, PCK внутри |

PCK вшит в бинарник (`binary_format/embed_pck=true`) — один файл на игру.
Иконка Windows — `icon.ico`, Linux — `icon.png`.

Сборка через MCP: `mcp__godot__export` с `preset_name` (`Windows Desktop` / `Linux`)
и `output`. Или вручную:

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . --export-release "Windows Desktop" build/Svyazka.exe
& $godot --headless --path . --export-release "Linux" "build/Svyazka.x86_64"
```

⚠️ Перед экспортом **убейте запущенную игру** (`Get-Process Svyazka | Stop-Process -Force`),
иначе экспорт падает на «Встраивание PCK: Невозможно переименовать временный файл».

## Структура релиза

```
release/
├── svyazka_win64/        → zip для Windows
│   ├── Svyazka.exe
│   ├── README.md, ROADMAP.md, VERSIONS.md
│   ├── КАК_ИГРАТЬ.txt
│   ├── РАЗРЕШИТЬ_В_БРАНДМАУЭРЕ.bat
│   ├── иконка.png
│   └── страница.html
├── svyazka_linux/        → zip для Linux
│   ├── Svyazka.x86_64
│   ├── ЗАПУСТИТЬ.sh      (chmod +x и запуск)
│   ├── README.md, ROADMAP.md, VERSIONS.md
│   ├── КАК_ИГРАТЬ.txt    (Linux-версия: зависимости, ufw, chmod)
│   ├── иконка.png, icon.png
│   └── страница.html
├── svyazka_win64.zip
└── svyazka_linux.zip
```

Архивы собираются из папок целиком (кроме `.import`). `страница.html` —
самодостаточная страница игры: 9 скриншотов в base64, управление, changelog,
инструкции по установке под обе платформы (`tools/make_page.py`).

## Выпуск одной командой

```bash
# 1. Поднять версию в project.godot (и VERSIONS.md/ROADMAP/README/КАК_ИГРАТЬ).
# 2. Собрать release/: python tools/build_release.py
#    (экспорт обоих бинарников, раскладка доков и release/version.txt).
# 3. Пересобрать страницу.
python tools/make_page.py
python tools/make_page.py --out release/svyazka_linux/страница.html
# 4. Выпустить: два zip → Drive, манифест → Google Docs.
python tools/publish.py --notes "что нового"
# publish.py сверяет release/version.txt и FileVersion exe с версией проекта
# и отказывается публиковать манифест на старых бинарниках (--force для обхода).
```

`publish.py` умеет:

| флаг | смысл |
|---|---|
| `--notes "текст"` | заметка в манифесте (видна игрокам) |
| `--channel stable\|beta` | какой манифест писать (по умолчанию stable) |
| `--platform all\|win\|linux` | какие платформы выпускать (по умолчанию обе) |
| `--no-upload` | только собрать zip, никуда не заливать |
| `--manifest-only ВЕРСИЯ` | не заливать файлы, только переписать манифест |

`publish.py` сначала заливает новые архивы с доступом «по ссылке», считает sha256,
переписывает манифест (и открывает его всем по ссылке — иначе игра получает 401),
и только потом удаляет прошлые архивы с тем же именем. Частичный выпуск новой
версии запрещён: манифест один на обе платформы, иначе вторая ОС зациклится.

## Где лежат файлы в облаке

- Папка «Связка» на Google Drive: `1tWTIoPhZaWsjTXw0BGRE4odDicsdqEKv`.
- Манифест стабильного канала: `1rfWGar0H0cjAtrfOF5kSOO9r2lpFQ2d3bsciQdpJN_c`.
- Манифест бета-канала: `1qvzdn9GCEANvGhWU2xlzQFAT6H3qW0hGjamVTmv9NqA`.

ID манифестов зашиты в `scripts/updater.gd` и `tools/publish.py`; ссылка на манифест
не меняется никогда — меняется только текст внутри.

## Ревью агентами (для MAJOR и MINOR)

До публикации, после зелёных тестов: три ревьюера параллельно — сеть/лобби,
бой/механики, интерфейс/обновления/доки. Они только читают код. Каждую находку
проверяем по коду: подтверждённое чиним с тестом в `--selftest`, ложное
записываем в отчёт с причиной. Промпты — в [14-review-prompts.md](14-review-prompts.md).

## Чеклист релиза

- [ ] если выпуск MAJOR/MINOR — ревью тремя агентами пройдено, находки разобраны;
- [ ] версия поднята по правилам `VERSIONS.md`;
- [ ] `--selftest` (с проверкой пар `TEST/expect` через `tools/check_selftest.py`),
  `--campaign-test`, `--smoke` — зелёные на проекте;
- [ ] собранный Linux-бинарник запускается в CI (headless smoke);
- [ ] python tools/i18n_check.py --strict — все переводы полные;
- [ ] host+client прогон — `HOST DONE` / `CLIENT DONE`;
- [ ] оба бинарника собраны и разложены в `release/`;
- [ ] доки обновлены (README/ROADMAP/VERSIONS/КАК_ИГРАТЬ, `docs/`);
- [ ] `страница.html` пересобрана;
- [ ] `publish.py` выполнен, манифест содержит новую версию и sha256;
- [ ] `--update-check` на собранном exe показывает `uptodate` и новую версию;
- [ ] бета-манифест обновлён тем же билдом;
- [ ] коммит в git с описанием версии;
- [ ] заметка в `memory/YYYY-MM-DD.md`.

## Известные ограничения выпуска

- **Нет подписи кода**: только sha256 (защита от битой загрузки и подмены файла,
  но не от подмены манифеста).
- **Linux-сборка не проверена запуском вживую** (нет Linux/WSL на машине):
  проверено только структурно — ELF64, вшитый PCK того же размера, код без
  нативных библиотек.
- **Нет автоматики на «два часа вчетвером»**: длинный живой прогон — руками.
