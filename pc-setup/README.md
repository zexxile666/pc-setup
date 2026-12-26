# pc-setup

Утилита для восстановления **всего не-игрового ПО и пользовательских настроек** на чистой
Ubuntu 26.04.1 LTS (GNOME 50, Wayland, x86_64): браузеры, инструменты разработчика,
медиа, приложения рабочего стола, расширение GNOME, CLI-мелочи и ваши собственные скрипты.

Внутри — 24 рецепта, 6 профилей-манифестов и один Bash-скрипт без внешних зависимостей
(кроме стандартных `bash`, `curl`, `tar`, `dpkg`, `apt`, `snap`).

> Игры (Steam, Counter-Strike 2, Sober), драйверы видеокарты, ядро и системные компоненты
> Ubuntu в набор **не входят** — что именно исключено и почему, написано в разделе
> [«Что исключено и почему»](#что-исключено-и-почему).

## Оглавление

1. [Быстрый старт](#быстрый-старт)
2. [Команды и опции](#команды-и-опции)
3. [Как устроена утилита](#как-устроена-утилита)
4. [Профили (манифесты)](#профили-манифесты)
5. [Таблица рецептов](#таблица-рецептов)
6. [Подробно об утилитах](#подробно-об-утилитах)
   - [Браузеры](#браузеры)
   - [Разработка](#разработка)
   - [Медиа](#медиа)
   - [Рабочий стол и системные мелочи](#рабочий-стол-и-системные-мелочи)
   - [CLI-утилиты и шрифты](#cli-утилиты-и-шрифты)
   - [Пользовательские скрипты](#пользовательские-скрипты)
   - [Настройка shell и git](#настройка-shell-и-git)
7. [Что исключено и почему](#что-исключено-и-почему)
8. [Ручные шаги после установки](#ручные-шаги-после-установки)
9. [Ограничения, безопасность, откат](#ограничения-безопасность-откат)
10. [Проверка (smoke-тест)](#проверка-smoke-тест)
11. [Как добавить свой рецепт](#как-добавить-свой-рецепт)

## Быстрый старт

```bash
cd ~/Projects/pc-setup

./pc-setup doctor                           # проверить окружение: ОС, команды, sudo, сеть, диск
./pc-setup list                             # что уже стоит, а что нет
./pc-setup install --dry-run                # показать весь план команд, ничего не меняя
./pc-setup install                          # восстановить всё не-игровое (профиль full)
```

Системные рецепты (snap, apt, .deb) попросят пароль `sudo` **один раз** — запускайте
`install` в обычном терминале. Пользовательские рецепты (WebStorm, rustup, starship,
opencode, расширения VS Code, расширение GNOME, «Настройка») работают без `sudo`.

Установить только нужное:

```bash
./pc-setup install --profile dev            # инструменты разработчика
./pc-setup install --profile browser        # только браузеры
./pc-setup install webstorm rustup opencode # выборочно по ID рецептов
./pc-setup check                            # подробный отчёт: версии и что отсутствует
```

Если хотите вызывать утилиту из любого каталога:

```bash
ln -s "$HOME/Projects/pc-setup/pc-setup" "$HOME/.local/bin/pc-setup"
pc-setup list
```

## Команды и опции

| Команда | Что делает |
|---|---|
| `pc-setup list [--profile P]` | Таблица рецептов: статус, версия или «не установлен», категория, название. Без `--profile` — все рецепты, с `--profile` — только входящие в профиль. |
| `pc-setup check [--profile P] [ID...]` | Подробная проверка выбранных рецептов (или всех): версия, описание, подсказка `pc-setup install <ID>`. Код возврата 1, если чего-то не хватает. |
| `pc-setup install [--profile P] [ID...]` | Установка. Без аргументов — профиль `full`. Уже установленные рецепты пропускаются. |
| `pc-setup dry-run [ID...]` | Синоним `install --dry-run`: печатает `[dry-run] + команда` для каждого шага и ничего не выполняет. |
| `pc-setup export [FILE]` | Сохраняет снимок инвентаря (рецепты, snap, flatpak, apt-mark showmanual, APT-источники, `~/.local/bin`, расширения VS Code и GNOME и т.д.). По умолчанию — в `inventory/inventory-<дата>.txt`. |
| `pc-setup doctor` | Проверяет ОС, наличие базовых команд, режим sudo, доступность ключевых URL, свободное место (для WebStorm нужно ~8 GiB). |
| `pc-setup version` | Версия утилиты. |
| `pc-setup help` | Справка. |

Опции (можно ставить перед командой или после неё, кроме `--`):

| Опция | Смысл |
|---|---|
| `-n`, `--dry-run` | Ничего не изменять, только показывать команды. При этом проверки статуса и версий всё же запускаются. |
| `-p`, `--profile P` | Профиль из `manifests/P.txt` (по умолчанию `full`). Нельзя сочетать с явным списком ID. |
| `--no-color` | Отключить ANSI-цвета (также понимается переменная `NO_COLOR=1`). |
| `-h`, `--help` | Справка. |
| `-V`, `--version` | Версия. |

Особенности поведения:

- **Идемпотентность.** Перед установкой вызывается `recipe_check`; если рецепт уже установлен,
  он пропускается с сообщением «уже установлено … — пропускаю». Внутри тяжёлых рецептов
  (WebStorm) есть дополнительные проверки, чтобы не скачивать архив повторно.
- **Ошибка одного рецепта не останавливает остальные.** В конце печатается итог
  (`установлено / уже было / ошибок`) и список проблемных ID; код возврата — 1.
- **Нет sudo без терминала.** Если `sudo` не может спросить пароль (агент, CI, ssh без tty),
  системный шаг печатает точную команду `sudo …` для ручного запуска и завершает рецепт
  с кодом 3. Остальные рецепты продолжают выполняться. В интерактивном терминале пароль
  спрашивается один раз (`sudo -v`), дальше `sudo` работает по кэшу.
- **Временные файлы** (скачанные архивы, ключи, zip расширения) лежат в `mktemp -d` каталоге
  `/tmp/pc-setup.XXXXXX/tmp` и удаляются при выходе.
- **Вывод dry-run** содержит реальные пути (`$HOME` подставлен), поэтому его можно
  копировать и выполнять вручную.

## Как устроена утилита

```text
pc-setup/
├── pc-setup                     # CLI на Bash: разбор аргументов, команды, загрузка рецептов
├── lib/
│   └── common.sh                # помощники: вывод, run/sudo_run, download, apt/snap/dpkg, файлы
├── recipes/                     # 24 рецепта, по файлу на единицу установки
│   ├── snap-chromium.sh
│   ├── apt-media.sh
│   ├── webstorm.sh
│   ├── keyswitch.sh
│   └── ...
├── manifests/                   # профили: списки ID рецептов
│   ├── full.txt                 # всё не-игровое (по умолчанию)
│   ├── dev.txt
│   ├── browser.txt
│   ├── media.txt
│   ├── desktop.txt
│   └── customize.txt
├── dotfiles/
│   ├── bin/                     # toggle-app, toggle-screenshot, vscode-fastfetch, zexxile-banner
│   ├── fastfetch/               # config.jsonc (с плейсхолдером __HOME__) и vscode.png
│   └── webstorm.desktop.in      # шаблон ярлыка (плейсхолдер @HOME@)
├── inventory/                   # снимки инвентаря от `pc-setup export`
├── tests/
│   └── smoke.sh                 # безопасная проверка (не ставит и не меняет ПО)
└── README.md
```

### Как это работает по шагам

1. `pc-setup` находит свой каталог (`ROOT`), даже если запущен через симлинк.
2. Подключает `lib/common.sh` (цвета, логирование, `DRY_RUN`, `sudo_run`, `download` и т.д.).
3. Загружает все `recipes/*.sh`: каждый файл — обычный Bash-скрипт, который **ничего не делает
   при подключении**, а только задаёт метаданные и функции.
4. Команда `list`/`check`/`export`/`doctor`/`install` вызывает функции рецепта.
   Перед каждым обращением функции предыдущего рецепта сбрасываются (`unset -f`), поэтому
   рецепты не влияют друг на друга.
5. Установка каждого рецепта идёт в отдельном подоболочном процессе с `set -euo pipefail`:
   ошибка внутри рецепта не роняет весь запуск, а попадает в счётчик ошибок.

### Контракт рецепта

Файл `recipes/<id>.sh` обязан определить:

| Элемент | Назначение |
|---|---|
| `RECIPE_TITLE="…"` | Название для вывода. |
| `RECIPE_CATEGORY="…"` | Категория: `browser`, `dev`, `media`, `desktop`, `cli`, `customize`, `system` (задаёт порядок в `list`). |
| `RECIPE_SUMMARY="…"` | Одна строка-описание (показывается в `check` для отсутствующих рецептов). |
| `recipe_check()` | Возвращает 0, если рецепт уже установлен. Использует быстрые проверки: `dpkg_installed`, `snap_installed`, `have`, наличие файлов, `cmp`. |
| `recipe_install()` | Выполняет установку через помощники (`run`, `sudo_run`, `download`, …). Вызывается, только если `recipe_check` вернул «не установлен». |
| `recipe_version()` *(необязательно)* | Печатает строку версии для `list`/`check`/`export`. Если функции нет, в таблице выводится «установлен». |

Все действия, меняющие систему, делаются **только через помощники** — тогда `--dry-run` работает
автоматически: в этом режиме помощники не выполняют команды, а печатают `[dry-run] + …`.

### Помощники из `lib/common.sh`

| Помощник | Что делает / как ведёт себя в dry-run |
|---|---|
| `run cmd args…` | В обычном режиме печатает `+ cmd args…` и запускает; в dry-run только печатает. |
| `run_sh 'строка'` | То же для shell-строк с пайпами/редиректами (используется редко). |
| `sudo_run cmd args…` | Проверяет sudo (`sudo -n true`, при наличии tty — `sudo -v`), печатает и запускает `sudo cmd`. Без tty и без кэша sudo печатает команду для ручного запуска и возвращает 3. В dry-run печатает `[dry-run] + sudo …`. |
| `download URL DEST` | `curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 -o DEST URL` (прогресс-бар только если stderr — терминал). В dry-run печатает команду. |
| `write_file PATH [MODE]` | Пишет stdin в файл (создаёт каталоги, выставляет права). В dry-run вычитывает stdin и печатает план. |
| `copy_file SRC DEST [MODE]` | `install -D -m MODE SRC DEST`. |
| `render_file SRC DEST [MODE]` | Копирует файл, заменяя `__HOME__` и `@HOME@` на `$HOME` (sed). |
| `make_link TARGET LINK` | `ln -sfn TARGET LINK`, создаёт каталог ссылки. |
| `append_text FILE TEXT` | Делает резервную копию `FILE.pc-setup.<timestamp>.bak` и дописывает текст. |
| `apt_refresh` | Один раз за запуск делает `sudo apt-get update` (флаг в `$STATE_DIR/apt-refreshed`). |
| `apt_install_packages pkgs…` | Ставит только отсутствующие пакеты: `sudo apt-get install -y …` после `apt_refresh`. |
| `snap_install NAME [args…]` | `sudo snap install NAME args…`, если snap ещё не установлен (кэш `snap list` на один запуск). |
| `dpkg_installed PKG`, `dpkg_version PKG` | Проверка/версия установленного пакета через `dpkg-query`. |
| `snap_installed NAME`, `snap_version NAME` | Проверка/версия snap по кэшу `snap list`. |
| `apt_all_installed`, `apt_count_installed` | Все ли пакеты списка установлены / сколько из них установлено. |
| `have CMD`, `first_line CMD…` | Есть ли команда в `PATH` / первая строка вывода версии. |

### Почему без sudo там, где можно

- **snap** и **apt** всегда требуют root — это системные пакетные менеджеры.
- **WebStorm** ставится в `~/.local/opt`, CLI — симлинком в `~/.local/bin`, ярлык — в
  `~/.local/share/applications`, иконка — в `~/.local/share/icons`; прав root не нужно.
- **rustup**, **starship**, **opencode** ставятся официальными установщиками в домашний каталог.
- **расширения VS Code** — командой `code --install-extension` в `~/.vscode/extensions`.
- **расширение GNOME** — `gnome-extensions install --force` в `~/.local/share/gnome-shell/extensions`.
- **скрипты, fastfetch-конфиг, shell, git** — обычные файлы в `$HOME`.

### Формат манифеста

`manifests/<профиль>.txt` — текстовый файл: одна строка = один ID рецепта (`recipes/<ID>.sh`),
`#` начинает комментарий, пустые строки игнорируются. Порядок строк задаёт порядок установки.
Неизвестный ID в манифесте — ошибка загрузки профиля (команда завершится с кодом 1).

## Профили (манифесты)

| Профиль | Для чего | Состав |
|---|---|---|
| `full` | Полное восстановление не-игрового ПК (по умолчанию) | Все 24 рецепта |
| `dev` | Только разработка | `snap-code`, `apt-dev-base`, `webstorm`, `rustup`, `starship`, `opencode`, `kilo-desktop`, `vscode-extensions`, `git-config`, `shell-config` |
| `browser` | Браузеры | `snap-chromium`, `snap-firefox` |
| `media` | Плееры и музыка | `apt-media`, `yandexmusic` |
| `desktop` | Приложения рабочего стола и расширение GNOME | `snap-discord`, `snap-telegram`, `snap-store`, `apt-media`, `yandexmusic`, `apt-desktop-tools`, `gnome-extension-easyscreencast`, `keyswitch`, `apt-ru-locale`, `ppa-fastfetch`, `fastfetch-config`, `dotfiles-bin`, `shell-config`, `git-config` |
| `customize` | Только пользовательские настройки | `dotfiles-bin`, `fastfetch-config`, `shell-config`, `git-config` |

## Таблица рецептов

| ID | Категория | Что устанавливает | Источник | sudo |
|---|---|---|---|---|
| `snap-chromium` | Браузер | Chromium (snap) | Snap Store, канал `latest/stable` | да |
| `snap-firefox` | Браузер | Firefox (snap) | Snap Store, издатель `mozilla` | да |
| `snap-code` | Разработка | VS Code (snap, classic) | Snap Store, издатель `vscode` | да |
| `apt-dev-base` | Разработка | `git`, `git-all`, `python3`, `vim`, `curl`, `wget`, `fonts-jetbrains-mono` | штатные репозитории Ubuntu | да |
| `webstorm` | Разработка | WebStorm 2026.3.2 (build 263.9005.87) | `download.jetbrains.com/webstorm/WebStorm-2026.3.2.tar.gz` | нет |
| `rustup` | Разработка | rustup + stable toolchain (`minimal`) | `https://sh.rustup.rs` | нет |
| `starship` | CLI | Starship 1.28.x (в `~/.local/bin`) | `https://starship.rs/install.sh` | нет |
| `opencode` | Разработка | OpenCode CLI (в `~/.opencode/bin`) | `https://opencode.ai/v2/install` | нет |
| `kilo-desktop` | Разработка | Kilo Desktop 1.0.3 (`.deb`) | `autoupdate.desktop.anaconda.com/kilo-desktop/latest/latest/linux/x64/kilo-desktop.deb` | да |
| `ppa-fastfetch` | CLI | fastfetch 2.73.x | PPA `ppa:zhangsongcui3371/fastfetch` | да |
| `vscode-extensions` | Разработка | 6 расширений VS Code | Visual Studio Marketplace (через `code --install-extension`) | нет |
| `apt-media` | Медиа | `mpv`, `celluloid`, `vlc`, `ffmpeg`, `yt-dlp` | штатные репозитории Ubuntu | да |
| `yandexmusic` | Медиа | Яндекс Музыка 5.133.2 (`.deb`) | `desktop.app.music.yandex.net/stable/Yandex_Music.deb` | да |
| `snap-discord` | Рабочий стол | Discord 1.0.176 | Snap Store, `snapcrafters` | да |
| `snap-telegram` | Рабочий стол | Telegram Desktop 7.5.4 | Snap Store, `telegram-desktop` | да |
| `snap-store` | Рабочий стол | Snap Store (GUI-магазин) | Snap Store, `canonical` | да |
| `apt-desktop-tools` | Рабочий стол | `wl-clipboard`, `wmctrl`, `wtype`, `chafa`, `imagemagick`, `pulseaudio-utils`, `gnome-shell-extension-manager` | штатные репозитории Ubuntu | да |
| `gnome-extension-easyscreencast` | Рабочий стол | EasyScreenCast v60 (pk 690) | `extensions.gnome.org` (`version_tag=79372`) | нет |
| `keyswitch` | Система | KeySwitch 0.88+ | собственный APT-репозиторий `olegius88.github.io/keyswitch/` | да |
| `apt-ru-locale` | Система | `language-pack-ru`, `language-pack-gnome-ru`, `hunspell-ru`, `gnome-user-docs-ru` | штатные репозитории Ubuntu | да |
| `dotfiles-bin` | Настройка | 4 скрипта в `~/.local/bin` | `dotfiles/bin/` репозитория | нет |
| `fastfetch-config` | Настройка | `~/.config/fastfetch/config.jsonc`, `vscode.png` | `dotfiles/fastfetch/` | нет |
| `shell-config` | Настройка | PATH, cargo env, starship, fastfetch в `~/.bashrc` | управляемый блок `# >>> pc-setup >>>` | нет |
| `git-config` | Настройка | `user.name`, `user.email`, `init.defaultBranch=main` | `git config --global` | нет |

## Подробно об утилитах

Ниже — что это за программа, как она устроена, откуда и куда ставится, где хранит данные,
как обновляется и удаляется. Версии указаны те, что стояли на исходном ПК (декабрь 2026).

### Браузеры

#### Chromium (snap) — рецепт `snap-chromium`

- **Что это.** Открытый браузер Chromium, на исходном ПК — версия 159.0.8154.112 из snap.
- **Как устроен пакет.** Snap — самодостаточный пакет с собственным окружением (base snap,
  библиотеки внутри образа). У Chromium confinement строгий: доступ к файлам ограничен
  песочницей snap, профиль браузера живёт в `~/snap/chromium/common/chromium/`.
- **Установка.** `sudo snap install chromium` (канал `latest/stable`, издатель Canonical).
  Snap Store сам обновляет браузер в фоне.
- **Ярлыки PWA.** В меню «Приложения» есть ярлыки YouTube и GitHub
  (`~/.local/share/applications/chrome-<app-id>-Default.desktop`). Их создаёт сам Chromium,
  когда вы выбираете «Установить приложение» для сайта; в рецепт они не входят — после
  входа в профиль/синхронизации их можно создать заново.
- **Удаление.** `sudo snap remove chromium` (профиль в `~/snap/chromium` можно сохранить или удалить).

#### Firefox (snap) — рецепт `snap-firefox`

- **Что это.** Браузер Firefox 154.0-1, snap-сборка Mozilla (издатель `mozilla`).
- **Почему snap.** В Ubuntu 26.04 deb-пакет `firefox` — переходник, который всё равно ставит
  snap, поэтому рецепт ставит snap напрямую.
- **Где данные.** Профиль: `~/snap/firefox/common/.mozilla/firefox/`. Обновления — автоматически
  через snap.
- **Удаление.** `sudo snap remove firefox`.

### Разработка

#### Visual Studio Code (snap, classic) — рецепт `snap-code`

- **Что это.** Редактор кода VS Code, snap 5333c1dd (издатель `vscode`).
- **Почему `--classic`.** Классическое confinement даёт VS Code доступ к домашнему каталогу —
  без этого он не сможет открывать проекты и запускать встроенный терминал с вашими инструментами.
- **Где что лежит.** Настройки — `~/.config/Code/User/settings.json`, расширения —
  `~/.vscode/extensions/`, кэш и логи — `~/.config/Code/`. Команда `code` доступна из терминала
  (`code .`, `code --list-extensions`).
- **Что не переносится.** Сам файл `settings.json` в рецепты не входит (на исходном ПК он
  к тому же содержит три JSON-объекта подряд, то есть невалиден как JSON). Настройки
  редактора, темы, привязки клавиш и вход в аккаунт при необходимости перенесите вручную.
- **Удаление.** `sudo snap remove code`.

#### Расширения VS Code — рецепт `vscode-extensions`

Ставятся командой `code --install-extension <id> --force`; проверка — по каталогу
`~/.vscode/extensions/<id>-*`. Список из текущего профиля:

| Расширение | Версия | Зачем нужно |
|---|---|---|
| `esbenp.prettier-vscode` | 12.4.0 | Форматтер кода Prettier. В настройках выбран форматтером по умолчанию, включено `editor.formatOnSave`. |
| `ritwickdey.liveserver` | 5.7.10 | Классический Live Server: локальный HTTP-сервер с автообновлением страницы при сохранении. |
| `ms-vscode.live-server` | 0.5.2026113001 | Live Preview от Microsoft — встроенный предпросмотр веб-страниц. Стоит вместе с классическим Live Server. |
| `pkief.material-icon-theme` | 5.41.0 | Material Icon Theme — иконки файлов и папок в проводнике. |
| `akamud.vscode-javascript-snippet-pack` | 0.1.6 | Набор сниппетов для JavaScript. |
| `bracketpaircolordlw.bracket-pair-color-dlw` | 0.0.6 | Подсветка парных скобок разными цветами. |

- **Где данные.** `~/.vscode/extensions/`; рядом может оставаться каталог старой версии
  расширения (например, `ms-vscode.live-server-0.4.20`) — это нормально.
- **Удаление.** `code --uninstall-extension <id>`.

#### WebStorm 2026.3.2 — рецепт `webstorm`

- **Что это.** IDE JetBrains для JavaScript/TypeScript (React, Node.js, HTML/CSS и т.д.),
  сборка WS-263.9005.87.
- **Как ставится без sudo.**
  1. Скачивается официальный архив `https://download.jetbrains.com/webstorm/WebStorm-2026.3.2.tar.gz`
     (~1,25 GiB, около 1,35 млрд байт).
  2. Распаковывается в `~/.local/opt/`; внутри архива верхний каталог `WebStorm-263.9005.87/`.
  3. Создаётся симлинк `~/.local/opt/webstorm` → `~/.local/opt/WebStorm-263.9005.87`
     (рецепт сам находит распакованный каталог, поэтому при обновлении версии достаточно
     поменять `WEBSTORM_VERSION`, а `WEBSTORM_TOP` — только если каталог ещё не распакован).
  4. CLI-симлинк `~/.local/bin/webstorm` → `~/.local/opt/webstorm/bin/webstorm`.
  5. Иконка: `~/.local/share/icons/hicolor/scalable/apps/webstorm.svg` (берётся из
     `bin/webstorm.svg` дистрибутива).
  6. Ярлык `~/.local/share/applications/webstorm.desktop` из шаблона
     `dotfiles/webstorm.desktop.in` (`StartupWMClass=jetbrains-webstorm`), затем
     `update-desktop-database` и `gtk-update-icon-cache`.
- **Где данные и настройки.** `~/.config/JetBrains/WebStorm2026.3/` (настройки, плагины,
  лицензия), `~/.local/share/JetBrains/`, `~/.cache/JetBrains/`.
- **Первый запуск.** Мастер импорта настроек и активации (аккаунт JetBrains, ключ или
  пробный период). После установки IDE можно запускать командой `webstorm` или из меню.
- **Обновление.** Автообновления нет: поменяйте версию в рецепте (`WEBSTORM_VERSION=2027.1`
  и т.п.; `WEBSTORM_TOP` — если знаете имя каталога в новом архиве, иначе рецепт найдёт его
  по `product-info.json`) и выполните `./pc-setup install webstorm` — `recipe_check` сверит
  версию, рецепт распакует новый каталог, переключит симлинк и обновит ярлык; старый каталог
  можно удалить вручную.
- **Удаление.** Удалите `~/.local/opt/WebStorm-263.9005.87`, симлинк `~/.local/opt/webstorm`,
  `~/.local/bin/webstorm`, `webstorm.desktop`, `webstorm.svg` и при желании каталоги
  `~/.config/JetBrains/WebStorm2026.3`, `~/.cache/JetBrains`, `~/.local/share/JetBrains`.
- **Проверка.** `webstorm --version`; рецепт читает версию из `product-info.json`.

#### Rust: rustup, rustc, cargo — рецепт `rustup`

- **Что это.** Официальный установщик тулчейна Rust — `rustup`. Ставит `rustc` (компилятор),
  `cargo` (сборщик и менеджер пакетов) и `rust-std` (стандартная библиотека).
- **Как ставится.** Скачивается `https://sh.rustup.rs`, запускается:
  `sh rustup-init.sh -y --default-toolchain stable --profile minimal --no-modify-path`.
  - `--profile minimal` — ровно то, что было на исходном ПК: только `rustc`, `cargo`,
    `rust-std` (без `rustfmt`, `clippy`, `rust-docs`). При необходимости:
    `rustup component add rustfmt clippy`.
  - `--no-modify-path` — установщик не трогает `~/.bashrc`/`~/.profile`; подключение
    `~/.cargo/env` делает рецепт `shell-config`.
- **Где лежит.** `~/.cargo/bin/` (исполняемые файлы и прокси `rustup`), `~/.rustup/` (тулчейны
  и настройки), `~/.cargo/env` (скрипт для PATH).
- **Обновление.** `rustup update`; версии на исходном ПК: rustup 1.29.4, cargo/rustc 1.100.1.
- **Удаление.** `rustup self uninstall` (убирает `~/.cargo` и `~/.rustup`), затем удалите
  строку `cargo/env` из `~/.bashrc`/`~/.profile`.

#### Starship — рецепт `starship`

- **Что это.** Быстрое настраиваемое приглашение командной строки для Bash/Zsh/Fish и др.
  Показывает каталог, ветку git, версии языков и т.п., собирая данные из окружения.
- **Как ставится.** Официальный скрипт `https://starship.rs/install.sh` с параметрами
  `-y -b "$HOME/.local/bin"` — бинарник кладётся в `~/.local/bin/starship` (на исходном ПК
  он стоял в `/usr/local/bin/starship`, установленный от root; рецепт ставит пользовательскую копию).
- **Подключение.** В `~/.bashrc` должна быть строка `eval "$(starship init bash)"` — её
  добавляет рецепт `shell-config`. Starship перехватывает `PROMPT_COMMAND` и перед каждым
  приглашением вызывает себя.
- **Конфиг.** Файла `~/.config/starship.toml` на ПК нет — работает встроенная конфигурация
  по умолчанию.
- **Обновление.** Повторный запуск установщика (`./pc-setup install starship` после удаления
  бинарника) или `curl -sS https://starship.rs/install.sh | sh -s -- -y -b ~/.local/bin`.
- **Удаление.** Удалить `~/.local/bin/starship` и строку `starship init bash` из `~/.bashrc`.

#### OpenCode — рецепт `opencode`

- **Что это.** CLI-агент для программирования (OpenCode, версия v2.6.7): работает в терминале
  с моделями ИИ, умеет читать и править файлы проекта, запускать команды.
- **Как ставится.** Официальный установщик `https://opencode.ai/v2/install`, запускается
  с `--no-modify-path` (PATH добавляет `shell-config`). Установщик кладёт:
  - `~/.opencode/bin/opencode` — основной бинарник (~271 МБ);
  - `~/.opencode/bin/opencode2` — маленькая обёртка `exec "$(dirname "$0")/opencode" "$@"`.
- **PATH.** `~/.opencode/bin` добавляется в `~/.bashrc` управляемым блоком `shell-config`
  (на исходном ПК там была строка `export PATH=/home/zexxile/.opencode/bin:$PATH`).
- **Где данные.** Конфиг — `~/.config/opencode/`, данные и логи — `~/.local/share/opencode/`,
  состояние — `~/.local/state/opencode/`. Авторизация в моделях привязывается к профилю
  и после переустановки выполняется заново (`opencode` → вход через интерфейс).
- **Обновление.** Повторный запуск установщика (скачивается свежий бинарник).
- **Удаление.** Удалить `~/.opencode`, `~/.config/opencode`, `~/.local/share/opencode`,
  `~/.local/state/opencode` и строки про `~/.opencode/bin` из `~/.bashrc`.

#### Kilo Desktop — рецепт `kilo-desktop`

- **Что это.** Десктопная оболочка Kilo (Electron-приложение от Anaconda, версия 1.0.3):
  GUI для ассистента Kilo.
- **Как ставится.** Официальный `.deb`:
  `https://autoupdate.desktop.anaconda.com/kilo-desktop/latest/latest/linux/x64/kilo-desktop.deb`,
  установка `sudo apt-get install -y /tmp/.../kilo-desktop.deb` (apt сам подтягивает зависимости:
  GTK 3, NSS, libnotify, libsecret, xdg-utils и др.).
- **Где лежит.** `/usr/lib/kilo-desktop/` (бинарник и ресурсы Electron), `/usr/bin/kilo-desktop`
  → симлинк, `/usr/share/applications/kilo-desktop.desktop`. Размер после установки — ~1,5 ГБ.
  Настройки/кэш — в `~/.config/` (каталог с именем приложения).
- **Обновление.** Установка свежего `.deb` (URL `…/latest/latest/…` всегда отдаёт последнюю версию;
  само приложение может проверять обновления через `autoupdate.desktop.anaconda.com`).
- **Удаление.** `sudo apt remove kilo-desktop` (или `purge`).

#### Git — рецепт `git-config` (пакет — `apt-dev-base`)

- **Что это.** Система контроля версий Git 2.53.0; `git-all` — метапакет со всеми подкомпонентами
  (git-daemon, git-email, git-gui, gitk и др.).
- **Настройка.** Рецепт `git-config` выполняет:
  `git config --global user.name "zexxile"`,
  `git config --global user.email "mashrabovbro@gmail.com"`,
  `git config --global init.defaultBranch main` (значения можно переопределить переменными
  `GIT_NAME`, `GIT_EMAIL`, `GIT_BRANCH`). Результат — `~/.gitconfig`.
- **Удаление.** `sudo apt remove git git-all`; конфиг `~/.gitconfig` остаётся.

### Медиа

#### mpv — рецепт `apt-media`

- **Что это.** Лёгкий кроссплатформенный медиаплеер с собственным движком рендеринга
  (OpenGL/Vulkan) и богатым набором опций командной строки; умеет воспроизводить почти всё,
  что поддерживает FFmpeg, аппаратное ускорение включается флагами (`--hwdec=auto`).
- **Как ставится.** `sudo apt-get install mpv` из штатных репозиториев Ubuntu.
- **Зачем в наборе.** Используется как самостоятельный плеер и как backend для Celluloid;
  также используется скриптами/командами пользователя.
- **Удаление.** `sudo apt remove mpv`.

#### Celluloid — рецепт `apt-media`

- **Что это.** GTK-оболочка (форк GNOME MPV) для mpv: окно, плейлист, настройки, интеграция
  с рабочим столом. Пакет `celluloid`.
- **Как ставится.** `sudo apt-get install celluloid` (зависит от `mpv` и GTK).
- **Удаление.** `sudo apt remove celluloid`.

#### VLC — рецепт `apt-media`

- **Что это.** Медиаплеер VideoLAN с собственными кодеками и модулями вывода; умеет
  транслировать, конвертировать, читать DVD/ISO и сетевые потоки.
- **Как ставится.** `sudo apt-get install vlc` (штатный репозиторий, версия из Ubuntu).
- **Удаление.** `sudo apt remove vlc`.

#### FFmpeg — рецепт `apt-media`

- **Что это.** Набор утилит и библиотек для работы с аудио/видео: `ffmpeg` (конвертация,
  обрезка, стриминг), `ffprobe` (анализ файлов), `ffplay`. Используется как зависимость
  многих медиа-инструментов (в том числе yt-dlp для склейки потоков).
- **Как ставится.** `sudo apt-get install ffmpeg`.
- **Удаление.** `sudo apt remove ffmpeg` (осторожно: потянет за собой зависящие пакеты).

#### yt-dlp — рецепт `apt-media`

- **Что это.** Консольный загрузчик видео и аудио с YouTube и сотен других сайтов
  (форк youtube-dl, активно обновляемый). Пример: `yt-dlp -f 'bv*+ba/b' URL`.
- **Как ставится.** `sudo apt-get install yt-dlp` — версия из репозитория Ubuntu 26.04.
  Если сайты начинают требовать свежую версию, можно поставить standalone-бинарник
  с GitHub Releases или через `pipx`/`uv tool` (в набор не входит).
- **Удаление.** `sudo apt remove yt-dlp`.

#### Яндекс Музыка — рецепт `yandexmusic`

- **Что это.** Официальный десктоп-клиент Яндекс Музыки для Linux (Electron/Chromium-подобный),
  установленная версия 5.133.2-858726efdc041e764f22fd8895e6e5b1e40b0e1b.
- **Как ставится.** На странице `https://music.yandex.ru/download/` для Linux используется
  постоянный URL `https://desktop.app.music.yandex.net/stable/Yandex_Music.deb`; рецепт
  скачивает его и ставит `sudo apt-get install -y /tmp/.../Yandex_Music.deb`.
  APT-репозитория у Яндекса нет — обновление только повторной установкой свежего `.deb`
  (в `~/Загрузки` ранее был файл `Yandex_Music_amd64_5.132.0.deb`, на ПК уже 5.133.2).
- **Где лежит.** `/opt/Яндекс Музыка/yandexmusic`, ярлык `/usr/share/applications/yandexmusic.desktop`,
  иконка в `/usr/share/icons/hicolor/...`. Настройки/кэш — в `~/.config/` (каталог приложения),
  музыка для офлайна — в кэше приложения.
- **Удаление.** `sudo apt remove yandexmusic`.
- **После установки.** Войти в аккаунт Яндекса заново.

### Рабочий стол и системные мелочи

#### Discord — рецепт `snap-discord`

- **Что это.** Мессенджер и голосовые чаты Discord, snap 1.0.176 (сборка `snapcrafters`).
- **Как ставится.** `sudo snap install discord`; автообновление через snap.
- **Где данные.** `~/snap/discord/common/` (кэш и настройки Electron-приложения).
- **Удаление.** `sudo snap remove discord`.

#### Telegram Desktop — рецепт `snap-telegram`

- **Что это.** Официальный десктоп-клиент Telegram, snap 7.5.4 (издатель `telegram-desktop`).
- **Как ставится.** `sudo snap install telegram-desktop`; автообновление через snap.
- **Где данные.** `~/snap/telegram-desktop/common/` (профиль и медиа-кэш).
- **Удаление.** `sudo snap remove telegram-desktop`.

#### Snap Store — рецепт `snap-store`

- **Что это.** Графический магазин snap-пакетов Ubuntu (`snap-store`, 0+git.8334e2e4).
  На Ubuntu 26.04 обычно уже установлен; рецепт на всякий случай проверяет и ставит его.
- **Удаление.** `sudo snap remove snap-store` (не рекомендуется без замены).

#### Инструменты рабочего стола — рецепт `apt-desktop-tools`

Один рецепт ставит семь пакетов из штатных репозиториев:

| Пакет | Что это и как устроено |
|---|---|
| `wl-clipboard` | Утилиты `wl-copy` / `wl-paste` для работы с буфером обмена Wayland через протокол `wlr-data-control`/`ext-data-control` (GNOME Wayland поддерживает). Пример: `wl-copy < file`, `wl-paste -n`. |
| `wmctrl` | Управление окнами через EWMH (X11). Работает с X11-окнами (в GNOME Wayland — через XWayland): список окон `wmctrl -lx`, активация `wmctrl -ia <id>`. Используется скриптом `toggle-app`. |
| `wtype` | Ввод текста и нажатий через протокол `virtual-keyboard` в Wayland: `wtype 'привет'`. Помогает автоматизировать ввод без X11-утилит. |
| `chafa` | Преобразование изображений в ANSI/Unicode-графику для терминала (поддерживает kitty/sixel/truecolor). Используется fastfetch для логотипа `vscode.png`. |
| `imagemagick` | Набор утилит для растровых изображений (`convert`, `magick`, `identify`, `mogrify`): конвертация, обрезка, ресайз, склейка. |
| `pulseaudio-utils` | Клиенты `pactl`/`pacmd` для управления звуком через PulseAudio-сервер (в Ubuntu 26.04 звуком занимается PipeWire с PulseAudio-совместимым API). Нужны для команд громкости и скриптов. |
| `gnome-shell-extension-manager` | Графическое приложение Extension Manager для установки и обновления расширений GNOME с extensions.gnome.org. Использовалось для установки EasyScreenCast. |

- **Удаление.** `sudo apt remove <пакет>` для ненужных.

#### EasyScreenCast (расширение GNOME Shell) — рецепт `gnome-extension-easyscreencast`

- **Что это.** Расширение GNOME Shell (pk 690, UUID `EasyScreenCast@iacopodeenosee.gmail.com`,
  версия 60 для GNOME 50/51). Добавляет удобную панель записи экрана: выбор источника,
  качество и формат видео, запись звука (микрофон/система), веб-камера, таймер.
  Исходники: `github.com/EasyScreenCast/EasyScreenCast`.
- **Как ставится.** Рецепт скачивает zip с extensions.gnome.org по постоянному адресу
  `…/download-extension/EasyScreenCast@…shell-extension.zip?version_tag=79372`
  (`version_tag` — номер версии 60; переопределяется переменной `EASYSCREENCAST_TAG`),
  затем `gnome-extensions install --force <zip>`, компилирует схемы настроек
  (`glib-compile-schemas`) и пытается включить расширение (`gnome-extensions enable <uuid>`).
- **Где лежит.** `~/.local/share/gnome-shell/extensions/EasyScreenCast@iacopodeenosee.gmail.com/`
  (файлы `extension.js`, `prefs.js`, `schemas/gschemas.compiled`), настройки — в dconf/gsettings
  по схеме `org.gnome.shell.extensions.EasyScreenCast`.
- **Важно для Wayland.** В Wayland GNOME Shell нельзя перезапустить без выхода из сессии:
  после установки выйдите из системы и войдите снова. Включённое расширение отображается в
  `gnome-extensions list --enabled`.
- **Удаление.** `gnome-extensions uninstall EasyScreenCast@iacopodeenosee.gmail.com`.

#### KeySwitch — рецепт `keyswitch`

- **Что это.** Утилита автокоррекции раскладки клавиатуры EN↔RU (например, набрано `ghbdtn`,
  а предлагается `привет`). Работает в X11 и Wayland, установлена версия 0.88.0
  (в репозитории уже 0.90.0/0.91.0 — обновится через `sudo apt upgrade`).
- **Как устроено.** Это не просто переключение раскладки: KeySwitch перехватывает ввод,
  анализирует контекст (словари и ML-модели в `/usr/lib/keyswitch/resources/models/*.kst`,
  policy-модели, частотные словари) и по горячей клавише или автоматически исправляет
  последнее слово/выделение. Для Wayland используются правила ввода
  `/usr/lib/keyswitch/resources/wayland-input/60-keyswitch.rules`. В комплект также входят
  GNOME-расширение `keyswitch@io.github.olegius88.KeySwitch` (индикатор/настройки) и
  пользовательский автозапуск `app-io.github.olegius88.KeySwitch@autostart.service`.
- **Как ставится (свой APT-репозиторий).**
  1. Ключ репозитория: `https://olegius88.github.io/keyswitch/keyswitch-archive-keyring.asc`
     → `/etc/apt/keyrings/keyswitch-archive-keyring.asc` (только для этого репозитория,
     `Signed-By` в файле источника).
  2. Источник `/etc/apt/sources.list.d/keyswitch.sources`:
     `Types: deb`, `URIs: https://olegius88.github.io/keyswitch/`, `Suites: stable`,
     `Components: main`, `Architectures: amd64`.
  3. `sudo apt-get update && sudo apt-get install -y keyswitch` (рецепт делает это через
     `apt_refresh` + `sudo_run`).
- **Обновление и удаление.** Обновляется вместе с системой (`sudo apt upgrade`).
  Удаление: `sudo apt purge keyswitch && sudo apt autoremove -y`. После `purge` источник и ключ
  удаляются (пакет сам их и приносит).
- **Почему не keyd/gswitch.** В истории установок были попытки `keyd`, `ydotool`, `gswitch` —
  все они были удалены (`apt purge`), в наборе их нет: KeySwitch выбран как рабочий вариант
  для Wayland.

#### Русская локализация — рецепт `apt-ru-locale`

- **Что это.** `language-pack-ru` и `language-pack-gnome-ru` — переводы интерфейса Ubuntu и
  GNOME; `hunspell-ru` — словарь русской орфографии для проверки правописания;
  `gnome-user-docs-ru` — справка GNOME на русском.
- **Как ставится.** `sudo apt-get install -y language-pack-ru language-pack-gnome-ru hunspell-ru gnome-user-docs-ru`.
  Язык интерфейса и раскладки выбираются в «Настройках → Система → Язык и регион» (в набор не входит).
- **Удаление.** `sudo apt remove …` (обычно не нужно).

### CLI-утилиты и шрифты

#### fastfetch (PPA) — рецепт `ppa-fastfetch`

- **Что это.** Быстрый вывод сводки о системе (ОС, железо, DE, шрифт, память, диски, сеть)
  с логотипом. Установленная версия 2.73.1 (x86_64) — из свежего PPA; в репозитории Ubuntu
  версия старше (2.57.1).
- **Как ставится.** Подключается PPA `ppa:zhangsongcui3371/fastfetch`
  (`sudo add-apt-repository -y ppa:zhangsongcui3371/fastfetch`), затем
  `sudo apt-get install -y fastfetch`. Файл источника на ПК:
  `/etc/apt/sources.list.d/zhangsongcui3371-ubuntu-fastfetch-resolute.sources`.
- **Конфиг.** `~/.config/fastfetch/config.jsonc` (см. рецепт `fastfetch-config`):
  - логотип: `type: chafa`, источник `~/.config/fastfetch/vscode.png`, 36×24, `fgOnly`,
    `symbols: block` — поэтому нужен пакет `chafa`;
  - модули: `title`, `os`, `host`, `kernel`, `uptime`, `packages`, `shell`, `display`, `de`,
    `wm`, `wmtheme`, `theme`, `icons`, `font`, `cursor`, `terminal`, `terminalfont`, `cpu`,
    `gpu`, `memory`, `swap`, `disk`, `localip`, `locale`;
  - две кастомные строки через `command`: `Telegram → @zexxile`, `GitHub → github.com/zexxile`;
  - в конце `colors`.
  - Подстановка пути к логотипу делается при установке: в репозитории лежит шаблон с
    `__HOME__`, рецепт заменяет его на ваш `$HOME`.
- **Автозапуск.** Строка из `shell-config` запускает `fastfetch` при старте интерактивного Bash
  (проверяется `$- == *i*` и наличие команды).
- **Обновление.** `sudo apt update && sudo apt upgrade`.
- **Удаление.** `sudo apt remove fastfetch` (PPA можно оставить или убрать
  `sudo add-apt-repository --remove ppa:zhangsongcui3371/fastfetch`).

#### chafa, ImageMagick, wl-clipboard и др.

Эти утилиты ставятся рецептами `apt-desktop-tools` и `apt-dev-base` и описаны в таблице
[«Инструменты рабочего стола»](#инструменты-рабочего-стола--рецепт-apt-desktop-tools) выше.
Кратко: `chafa` нужен для логотипа fastfetch; сам `fastfetch` запускается из `.bashrc` при
старте интерактивного shell (см. `shell-config`); `wl-clipboard`, `wmctrl`, `wtype`
используются вашими скриптами и для автоматизации; `imagemagick` — для картинок;
`pulseaudio-utils` — для управления звуком.

#### Шрифт JetBrains Mono — пакет `fonts-jetbrains-mono` (рецепт `apt-dev-base`)

- **Что это.** Семейство моноширинных шрифтов JetBrains Mono (начертания Light, Regular,
  Medium, Bold и др.), ставится в `/usr/share/fonts/truetype/jetbrains-mono/` и становится
  видимым через fontconfig (`fc-list | grep -i jetbrains`). Используется как шрифт кода
  в редакторах/терминале; fastfetch выводит выбранный шрифт в модуле `font`.

#### Python 3, Vim, curl, wget — пакеты `apt-dev-base`

- **Python 3.14.4** (`python3`) — системный интерпретатор; используется рецептами для чтения
  JSON (версии WebStorm и EasyScreenCast) и как база для скриптов.
- **Vim** — консольный редактор; **curl** и **wget** — загрузка файлов из CLI.
  Все четыре ставятся `sudo apt-get install -y python3 vim curl wget` (если их ещё нет).

### Пользовательские скрипты

Рецепт `dotfiles-bin` копирует из `dotfiles/bin/` в `~/.local/bin/` (права 0755) и проверяет
`cmp`, что копии не отличаются от репозитория. `~/.local/bin` уже добавляется в `PATH` в
`~/.profile` (стандартный блок Ubuntu), а `shell-config` при необходимости продублирует это в `~/.bashrc`.

| Скрипт | Что делает | Зависимости |
|---|---|---|
| `toggle-app APP CLASS` | Ищет окно по классу: `wmctrl -lx \| grep -i CLASS`. Если окно найдено — активирует его (`wmctrl -ia ID`), иначе запускает `APP` в фоне (`"$APP" &`). Удобно для «умных» горячих клавиш: одно нажатие открывает приложение или переключает на него. Пример: `toggle-app /snap/bin/chromium chromium`. | `wmctrl` (работает с X11/XWayland-окнами) |
| `toggle-screenshot` | Открывает/закрывает интерфейс скриншотов GNOME через D-Bus: проверяет `pgrep -f "gnome-shell.*screenshot"` и `gdbus call … org.gnome.Shell.Eval "Main.screenshotUI._window !== null"`, затем вызывает `dbus-send … org.gnome.Shell.Eval "Main.screenshotUI.open()"` / `"Main.screenshotUI.close()"`; если D-Bus-вызов не сработал — `gnome-screenshot -i`. | `gdbus`/`dbus-send` (есть в системе). В новых GNOME метод `Eval` может быть запрещён политикой Shell — тогда штатное сочетание `Print` / встроенный скриншот остаётся запасным вариантом. |
| `zexxile-banner` | ASCII/Unicode-анимация: 4 кадра из символов `╱╲─│` (ромб/конверт), 3 цикла по 0.15 с, синий цвет (256-цветный код 39), надпись `zexxile`, очистка экрана `clear`. | `bash`, терминал с поддержкой Unicode/256 цветов |
| `vscode-fastfetch` | Похожая анимация из 3 кадров с логотипом `▄████▄`, надпись `zexxile`, затем запускает `fastfetch` (с вашим логотипом `vscode.png`). | `fastfetch`, `chafa` (логотип) |

- **Как привязать к клавишам.** «Настройки → Клавиатура → Просмотр и настройка сочетаний →
  Дополнительные сочетания»: команда, например, `toggle-app /snap/bin/chromium chromium`
  или `vscode-fastfetch`. Горячие клавиши в репозитории не хранятся.
- **Удаление.** Удалить соответствующие файлы из `~/.local/bin` (или выполнить
  `./pc-setup check` — после удаления рецепт `dotfiles-bin` снова будет «не установлен»).
- **Мелочь.** Файл `~/.local/bin/.zexxile-banner.swp` — оставшийся swap-файл Vim, в репозиторий
  не копировался.

### Настройка shell и git

#### `shell-config` — что именно добавляется в `~/.bashrc`

Рецепт проверяет пять независимых фрагментов и добавляет только отсутствующие, в конец
`~/.bashrc`, в управляемый блок:

```bash
# >>> pc-setup >>>
# Управляемый блок pc-setup; правьте рецепт shell-config, а не этот блок.
# ~/.local/bin в PATH
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac
# OpenCode CLI
case ":$PATH:" in *":$HOME/.opencode/bin:"*) ;; *) export PATH="$HOME/.opencode/bin:$PATH" ;; esac
# Rust (rustup)
[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"
# Приглашение Starship
if command -v starship >/dev/null 2>&1; then eval "$(starship init bash)"; fi
# fastfetch при запуске интерактивного shell
if [[ $- == *i* ]] && command -v fastfetch >/dev/null 2>&1; then fastfetch; fi
# <<< pc-setup <<<
```

- **Как определяется необходимость.** `local-bin` — ищется `/\.local/bin` в `~/.bashrc`/`~/.profile`;
  `opencode` — `.opencode/bin`; `cargo-env` — `cargo/env`; `starship` — `starship init bash`;
  `fastfetch` — `command -v fastfetch` или отдельная команда `fastfetch` в `~/.bashrc`.
  На исходном ПК все пять фрагментов уже есть (`.profile`: PATH для `~/.local/bin` и
  `. "$HOME/.cargo/env"`; `.bashrc`: `export PATH=/home/zexxile/.opencode/bin:$PATH`,
  `. "$HOME/.cargo/env"`, `eval "$(starship init bash)"`, `if [[ $- == *i* ]] && command -v fastfetch …; then fastfetch; fi`),
  поэтому рецепт считается установленным и ничего не дописывает.
- **Безопасность.** Перед изменением `~/.bashrc` создаётся резервная копия
  `~/.bashrc.pc-setup.<YYYYMMDD-HHMMSS>.bak`. Повторный запуск не создаёт дубликатов.
- **Зачем проверки `command -v` и `$- == *i*`.** Чтобы строки не ломали неинтерактивные
  shell (scp, CI) и не падали, если какой-то инструмент ещё не установлен.
- **Откат.** Удалите блок от `# >>> pc-setup >>>` до `# <<< pc-setup <<<` из `~/.bashrc`
  или восстановите `.bak`.

#### `git-config`

Описано выше в разделе [Git](#git--рецепт-git-config-пакет--apt-dev-base).

## Что исключено и почему

### Игры (намеренно не входят в набор)

| Что было на ПК | Где | Почему исключено |
|---|---|---|
| Steam (snap `steam` 1.0.0.87) | `snap list`, `~/snap/steam/` | Игра/игровая платформа. |
| Counter-Strike 2 | `~/Counter-Strike 2.desktop` | Игра. |
| Sober (`org.vinegarhq.Sober` 1.8.0) | flatpak, `~/.var/app/org.vinegarhq.Sober` | Игровой эмулятор/запуск Roblox. |
| `gaming-graphics-core26` | snap (канал `kisak-fresh/stable`) | Игровые графические драйверы (PPA kisak), не нужны без игр. |
| Flatpak-зависимости Sober: `org.freedesktop.Platform.GL.default` (Mesa), `org.freedesktop.Platform.GL.nvidia-620-73-04`, `org.freedesktop.Platform.VAAPI.nvidia`, `org.freedesktop.Platform.codecs-extra`, `org.gnome.Platform` 51, `org.gtk.Gtk3theme.Yaru-dark` | flatpak (system) | Были установлены как runtime/темы для Sober. Сам `flatpak` (apt) тоже не входит в манифест — без игр ему нечего запускать. При желании: `sudo apt install flatpak`, затем `flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo`. |

### Системные и аппаратно-зависимые компоненты Ubuntu

Эти пакеты ставит установщик Ubuntu, ядро или «Центр приложений», и они зависят от конкретного
железа/версии ядра, поэтому автоматически не восстанавливаются:

- `nvidia-driver-620-open`, `linux-modules-nvidia-620-open-generic-hwe-26.04`,
  `nvidia-driver-620-open` — проприетарный драйвер NVIDIA 620 (open-модули) для вашей видеокарты.
  На том же железе: `sudo apt install nvidia-driver-620-open` (или `sudo ubuntu-drivers install`
  для автоподбора). На другом железе нужен свой драйвер.
- `linux-generic-hwe-24.04` (HWE-ядро), `grub-efi-amd64`, `grub-efi-amd64-signed`, `shim-signed`,
  `efibootmgr`, `init`, `hostname`, `dash`, `grep`, `findutils`, `diffutils`, `gzip`,
  `ncurses-base`, `ncurses-bin` — базовые системные пакеты и загрузчик.
- `ubuntu-minimal`, `ubuntu-standard`, `ubuntu-desktop-minimal`, `ubuntu-restricted-addons`,
  `ubuntu-wallpapers`, `language-pack-ru-base`, `language-pack-gnome-ru-base` — метапакеты
  дистрибутива; их состав меняется от релиза к релизу.
- `ibus-table-cangjie3/5/big`, `libchewing3*`, `libm17n-0`, `m17n-db`, `libmarisa1`,
  `libopencc*`, `libotf1`, `libpinyin15`, `libpinyin-data` — зависимости поддержки
  языков/методов ввода из состава Ubuntu Desktop, а не отдельно выбранные программы.
- Snap-компоненты платформы: `snapd`, `bare`, `core22`, `core24`, `core26`, `cups`,
  `desktop-security-center`, `firmware-updater`, `gnome-42-2204`, `gnome-46-2404`,
  `gnome-core26`, `gtk-common-themes`, `hwctl`, `mesa-2404`, `mesa-2604`, `prompting-client`,
  `snapd-desktop-integration` — приходят с Ubuntu и обновляются сами; `cups` — печать.

### Не установлено на самом деле (следы в `$HOME`)

- **bun** — в `~/.bun` есть только кэш установки (`~/.bun/install/cache`), самого бинарника
  `bun` нет, поэтому рецепта нет. При необходимости: `curl -fsSL https://bun.sh/install | bash`.
- **uv** — в `~/.local/share/uv/python/` лежит скачанный Python 3.13.17, но самого бинарника
  `uv` в `PATH` нет; рецепта нет. При необходимости: `curl -LsSf https://astral.sh/uv/install.sh | sh`.
- **.NET SDK** — в `~/.dotnet` только кэш CRL (`corefx/cryptography/crls`), `dotnet` не
  установлен. При необходимости поставьте `dotnet-sdk-*` из репозиториев Ubuntu или
  скриптом Microsoft.
- **keyd**, **ydotool**, **gswitch** — устанавливались ранее и были удалены (`apt purge`);
  их роль выполняет KeySwitch.

### Прочие мелочи

- `libmagickwand-dev` — dev-заголовки ImageMagick (остались от сборки), для работы не нужны.
- PWA-ярлыки Chromium (YouTube, GitHub) — создаются браузером автоматически, не рецептами.
- Настройки VS Code (`~/.config/Code/User/settings.json`) — не переносятся (файл на исходном
  ПК содержит три JSON-объекта подряд, то есть невалиден); расширения переносятся.
- Пользовательские файлы: проекты, `~/Загрузки` (включая старые `.deb`: `Yandex_Music_amd64_5.132.0.deb`,
  `keyswitch_0.86.1/0.88.0`, `kilo-desktop.deb`, `gswitch_0.8.0_linux_amd64.deb`), `~/Рабочий стол`,
  `bookmarks.html`, `test_mic.wav`, `FirstProject` и т.п. — не входят в утилиту; она восстанавливает
  программы и настройки окружения, а не данные пользователя.
- `.bashrc.bak`, `.zexxile-banner.swp`, `~/.config/fastfetch/vscode.svg` (пустой файл) — не копировались.

## Ручные шаги после установки

1. Откройте новый терминал (или `source ~/.bashrc`), чтобы подхватились PATH, Cargo, Starship
   и fastfetch.
2. **Выйдите из сессии и войдите снова** (Wayland): так GNOME подхватит EasyScreenCast.
   Проверка: `gnome-extensions list --enabled | grep EasyScreenCast`.
3. Войдите в аккаунты:
   - браузеры — синхронизация/профиль (`chromium`, `firefox`);
   - Discord, Telegram, Яндекс Музыка, Kilo Desktop;
   - OpenCode — запустите `opencode` и авторизуйтесь;
   - WebStorm — первый запуск: выбор настроек, лицензия (аккаунт JetBrains/ключ/триал);
   - VS Code — при необходимости включите Material Icon Theme, Prettier и синхронизацию настроек.
4. Проверьте KeySwitch (иконка/настройки) и при желании назначьте горячие клавиши для
   `toggle-app`, `toggle-screenshot`, `vscode-fastfetch` («Настройки → Клавиатура →
   Дополнительные сочетания»).
5. Проверьте статус: `./pc-setup check` (должно быть «Всё на месте»).
6. Для NVIDIA на том же железе (если драйвер не восстановлен системой):
   `sudo ubuntu-drivers install` или `sudo apt install nvidia-driver-620-open`, затем перезагрузка.

## Ограничения, безопасность, откат

- **Проверено на:** Ubuntu 26.04.1 LTS, x86_64, GNOME 50.1, Wayland, ядро 7.0.0-56-generic.
  На других версиях Ubuntu имена пакетов и версии snap/PPA могут отличаться.
- **Права root.** Системные рецепты используют `sudo`; в неинтерактивной сессии (без tty)
  они не смогут ввести пароль и напечатают готовые команды — запустите их вручную или
  запустите `./pc-setup install` из своего терминала.
- **Источники загрузок.** Используются только официальные/известные адреса:
  Snap Store, репозитории Ubuntu, `ppa:zhangsongcui3371/fastfetch`, `olegius88.github.io/keyswitch/`,
  `download.jetbrains.com`, `sh.rustup.rs`, `starship.rs`, `opencode.ai`,
  `desktop.app.music.yandex.net`, `autoupdate.desktop.anaconda.com`, `extensions.gnome.org`.
  Все загрузки идут по HTTPS и проверяются на успешность (`curl -f`).
- **Контрольные суммы.** Для `.deb`/архивов/zip контрольные суммы не закреплены (берётся
  актуальная версия с официального URL). Целостность APT-репозитория KeySwitch защищена
  подписью (`Signed-By`), PPA fastfetch — ключом, который добавляет `add-apt-repository`.
  Версия WebStorm закреплена (`2026.3.2`), версия расширения GNOME — тегом `79372`.
- **Место на диске.** WebStorm: архив ~1,25 GiB + распаковка ~3,4 GiB; рекомендуется не
  менее 8 GiB свободно (`pc-setup doctor` предупредит).
- **Данные не бэкапятся.** Профили браузеров, переписка, лицензии, ключи SSH/GPG, проекты
  и т.п. утилита не копирует. Skip-список: см. «Что исключено».
- **Идемпотентность и откат.** Повторный `install` безопасен: установленные рецепты
  пропускаются. Для отката конкретного рецепта используйте команды удаления из разделов выше;
  изменения `~/.bashrc` откатываются удалением блока `# >>> pc-setup >>> … # <<< pc-setup <<<`
  или восстановлением `.bashrc.pc-setup.*.bak`.
- **`--dry-run` не запускает команды установки**, но выполняет проверки статуса/версий
  (например, `opencode --version` может дописать строку в свой лог). Это безопасно.

## Проверка (smoke-тест)

```bash
./tests/smoke.sh
```

Скрипт ничего не устанавливает и не удаляет, работает во временном каталоге и проверяет:

- `bash -n` для CLI, библиотеки, всех рецептов и самого теста;
- что все ID из всех манифестов существуют, а каждый рецепт включён в `full.txt`;
- `version`, `help`, `list` (все профили), `check`, `doctor`; `check` согласован с `list`
  (код 0 только если всё установлено, иначе 1);
- ошибки на неизвестном рецепте и неизвестном профиле;
- `install --dry-run` на реальном `$HOME` (ничего не меняет, печатает итог);
- `install --dry-run` с подставным `$HOME`: в плане видны скачивание/распаковка WebStorm,
  rustup с `--profile minimal`, установка расширений VS Code, правка `~/.bashrc`, и при этом
  в подставном домашнем каталоге не появляются устанавливаемые файлы;
- `export` в файл и наличие разделов; запуск через симлинк;
- регрессия обработки ошибок: искусственный рецепт с упавшим первым шагом возвращает код 1
  и не выполняет второй шаг.

Тест пригоден и на чистой машине (проверки `check` сверяются с фактическим `list`).
Результат последнего прогона на исходном ПК и с подставным чистым `$HOME`:

```text
Пройдено: 134, провалено: 0
```

## Как добавить свой рецепт

1. Создайте `recipes/my-tool.sh`:

   ```bash
   # Короткий комментарий: что это и откуда ставится.
   RECIPE_TITLE="My Tool"
   RECIPE_CATEGORY="dev"            # browser|dev|media|desktop|cli|customize|system
   RECIPE_SUMMARY="Что делает утилита и откуда берётся"
   MYTOOL_URL="https://example.org/my-tool.tar.gz"

   recipe_check() { [ -x "$HOME/.local/bin/my-tool" ]; }   # 0 — уже установлено
   recipe_version() { first_line "$HOME/.local/bin/my-tool" --version; }

   recipe_install() {
     download "$MYTOOL_URL" "$TMP_DIR/my-tool.tar.gz"
     run mkdir -p "$HOME/.local/opt/my-tool"
     run tar -xzf "$TMP_DIR/my-tool.tar.gz" -C "$HOME/.local/opt/my-tool"
     make_link "$HOME/.local/opt/my-tool/my-tool" "$HOME/.local/bin/my-tool"
   }
   ```

2. Добавьте ID `my-tool` в нужные профили (`manifests/full.txt` и, например, `manifests/dev.txt`).
3. Проверьте: `./pc-setup list`, `./pc-setup --dry-run install my-tool`, затем `./tests/smoke.sh`.
4. Для системной установки используйте `sudo_run` и `apt_refresh`/`apt_install_packages`/`snap_install`,
   для копирования файлов — `copy_file`/`render_file`. Не вызывайте изменяющие команды напрямую:
   иначе они выполнится и в `--dry-run`.
5. Допишите пару строк о новой утилите в этот README.

## Снимок исходного ПК

Актуальный перечень установленного (snap, flatpak, `apt-mark showmanual`, сторонние APT-источники,
`~/.local/bin`, расширения VS Code/GNOME, статусы всех рецептов) можно получить командой
`./pc-setup export`; файлы складываются в `inventory/`. Снимок исходного ПК уже снят:
`inventory/inventory-2026-12-25_23-45-54.txt`. Такой снимок удобно делать и перед добавлением
нового рецепта, чтобы ничего не забыть.
