# SignPath Foundation — текст заявки (копировать в форму)

Заявка подаётся на https://signpath.org (кнопка Apply / Open Source). Поля формы
у SignPath могут отличаться — ниже готовые ответы на то, что спрашивают обычно.
Всё уже готово: репозиторий публичный, лицензия OSI, CI собирает бинарники.

---

**Project name:** Svyazka (Связка)

**Project description:**

Svyazka is a free open-source 4-player local/network co-op game about a squad in
a trench: shared HP pool, a rope between fighters, a knife for sacrifices, seven
chapters and multiple endings. Built with Godot 4.7.2 (GDScript), no external
dependencies, all art and audio generated procedurally. Windows and Linux builds;
the game updates itself from a public manifest with sha256.

**Repository:** https://github.com/wdwadt/svyazka

**License:** GNU GPL v3.0 (OSI-approved; no commercial dual licensing)

**Website / releases:** https://github.com/wdwadt/svyazka/releases

**What do you want to sign?**
`Svyazka.exe` — the Windows release binary of the Godot project.

**How is the binary built?**
GitHub Actions workflow `.github/workflows/build.yml`:
1. install Godot 4.7.2 + export templates;
2. `godot --headless --path . --import`;
3. run the game's own checks: `--selftest`, `--smoke`, `--campaign-test`
   (all must print their OK marker);
4. `godot --headless --path . --export-release "Windows Desktop" build/Svyazka.exe`
   and the Linux preset;
5. upload `build/Svyazka.exe` and `build/Svyazka.x86_64` as CI artifacts.

The signed file is exactly the artifact produced by this workflow; no local
builds are published.

**Is the project already released?**
Yes: public releases on GitHub (v1.2.4) and playable builds hosted on Google Drive,
linked from the release page and README. The game is distributed free of charge.

**Who is responsible for the project?**
Sole author/maintainer: GitHub account @wdwadt. MFA enabled on the account
(please confirm on your side — this is required by SignPath).

**Anything else the reviewers should know?**
The game contains no network services, no telemetry, no auto-downloads from
third-party hosts except its own update manifest; it only opens a UDP port for
LAN multiplayer when the host starts a session. Source and assets are fully
public, so the binary can be rebuilt from the repository.

---

## Что произойдёт после одобрения

1. В кабинете SignPath появятся `organization-id`, project slug, signing policy,
   artifact configuration.
2. В GitHub: репозиторий → Settings → Secrets → `SIGNPATH_API_TOKEN`,
   `SIGNPATH_ORGANIZATION_ID`.
3. В `.github/workflows/build.yml` раскомментировать job `sign` (он уже написан),
   подставить слаги проекта/политики/артефакта.
4. Выпускать только подписанный `Svyazka.exe` из артефактов Actions; Drive-раздача
   и внутриигровой апдейтер не меняются.
5. Добавить в `docs/15-signing.md` строку о том, что подпись включена.

## Если заявку отклонят

Причина, скорее всего, будет региональная (комплаенс CA) или «недостаточно
публичной истории». Тогда остаётся бесплатный путь без подписи: разблокировка
архива (уже в архиве и документации) — окно SmartScreen не появляется.
