# 18. План видимости для SignPath Foundation

## Что произошло

29.11.2026 SignPath отклонил заявку. Причина **не в лицензии** (GPL-3.0 для них
подходит: нужна OSI-лицензия без двойного лицензирования). Отказ — про публичную
заметность проекта:

> «The Foundation program is designed for projects that have already established a
> certain level of public trust and visibility… we look for external signals such as
> community adoption (GitHub stars, forks, contributors), external articles,
> independent references or discussions (Reddit, Stack Overflow, YouTube, etc.) or
> institutional backing, and evidence of sustained activity and engagement.»

Проект новый: 0 звёзд/форков, нет внешних статей и обсуждений. Нам предложили
вернуться после роста известности, либо взять платную подписку SignPath.io.

## Варианты

| вариант | реальность |
|---|---|
| **Переподать позже** после заметности | бесплатно, реалистично за 1–3 месяца работы над видимостью |
| Платная подписка SignPath.io | не бесплатно; оплата из РФ проблематична |
| Certum «open source» | уже не бесплатный: ~€69 + верификация личности; из РФ возможны отказы |
| Sigstore/Fulcio | короткоживущие сертификаты для других сценариев, SmartScreen не снимает |
| Microsoft Store | подписывает Microsoft, но нужен аккаунт разработчика (и доступность из РФ под вопросом) |

Пока подписи нет — работает бесплатное снятие SmartScreen: разблокировать архив
и запустить `РАЗБЛОКИРОВАТЬ_ФАЙЛЫ.bat` (см. [15-signing.md](15-signing.md)).

## Что нужно для повторной заявки

SignPath смотрит на внешние признаки доверия. Минимальная цель к переподаче:

- [ ] **30–100+ звёзд** и несколько форков на GitHub (сейчас 0);
- [ ] **2–3 внешние публикации**: пост на Reddit, YouTube-видео, статья/девлог,
      обсуждение на профильном форуме (Godot, gamedev), упоминание в подборке;
- [ ] **страница на itch.io** с описанием, скриншотами и скачиванием;
- [ ] **видео-трейлер 30–60 с** (геймплей, ролик);
- [ ] **непрерывная активность**: регулярные релизы (раз в 1–2 недели), changelog;
- [ ] **README-полировка**: бейджи, скриншоты/GIF, «как собрать», «как играть»;
- [ ] **обсуждения**: включить GitHub Discussions, отвечать на вопросы;
- [ ] контрибьюторы: хотя бы 1–2 человека с PR (правки переводов — хороший вход).

## Готовые тексты для публикации

### Reddit (r/godot, r/IndieGaming, r/playmygame) — английский

**Заголовок:** Svyazka — a 4-player co-op game where you share one health pool and one rope (Godot 4, free, source on GitHub)

**Текст:**
> We've been building Svyazka, a local/network co-op game for four players about a
> squad holding a trench. You share one pool of 10 hearts and are tied together with a
> rope: drift too far and the rope drags you back; when a fighter falls, someone has to
> stand and hold to raise them, and if things go really bad you can cut the rope to
> sacrifice one to save the rest. Seven chapters, three endings, a bar scene with
> hearts going out one by one.
>
> It's made with Godot 4 (GDScript), all art and audio are procedural, Windows + Linux
> builds, source and docs are public (GPL-3.0).
>
> Download: https://github.com/wdwadt/svyazka/releases
> Source: https://github.com/wdwadt/svyazka
> Docs: https://github.com/wdwadt/svyazka/tree/main/docs
>
> Comments and playtest feedback welcome — especially netcode and balance.

### Hacker News (Show HN) — английский

**Заголовок:** Show HN: Svyazka – co-op game with a shared health pool, written in Godot/GDScript

**Текст:**
> A 4-player co-op game where the squad shares one health bar and is tied by a rope.
> Host-authoritative networking over ENet (UDP), procedural art and audio, no external
> assets. Source is public under GPL-3.0, builds via GitHub Actions. The interesting
> part is the "one mistake costs everyone" loop and the knife mechanic: cut the rope to
> sacrifice one player and heal the rest.
>
> Repo: https://github.com/wdwadt/svyazka
> Releases: https://github.com/wdwadt/svyazka/releases

### Telegram/VK (RU, для игровых каналов и групп)

> **«Связка»** — кооп на четверых за одним экраном про окоп, верёвку и военный чёрный
> юмор. Один запас сердец на всех, верёвка между бойцами, нож, которым можно
> пожертвовать одним ради остальных. Пролог и семь глав, бар с гаснущими сердцами,
> три финала. Windows и Linux, шесть языков (ru/en/es/pt/de/fr), исходники открыты
> (GPL-3.0).
> Скачать: https://github.com/wdwadt/svyazka/releases
> Исходники: https://github.com/wdwadt/svyazka

### itch.io — короткое описание

> A four-player co-op game about a squad in a trench: one shared pool of hearts, one
> rope between fighters, seven days to the relief. Raise the fallen, hold the line, and
> decide what a rope is worth.

## Что делает агент, что делает человек

- агент: трейлер/GIF из скриншотов, README-полировка, релизные заметки, itch-страница
  (нужен аккаунт), подготовка постов, ответы на комментарии (если есть доступ);
- человек: публикация постов со своих аккаунтов (Reddit/HN/Telegram/VK), загрузка
  билда на itch.io, ответы от своего имени.

## Когда переподавать

Не раньше, чем появятся: 30+ звёзд, 2+ внешние публикации, страница itch.io, видео.
Ориентир — 4–8 недель после начала публикаций. Переподача — та же форма на
`signpath.org/apply`, можно указать, что проект уже публиковался и что изменилось.
