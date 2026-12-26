# Архитектура и внутреннее устройство pc-setup

Документ для разработчика: полная архитектура, разбор каждого файла и функции, технологии,
сборка/запуск, обработка ошибок, ограничения и инструкция по расширению.
Пользовательская инструкция и описание утилит — в [../README.md](../README.md).

## Содержание

1. [Полная архитектура проекта](#1-полная-архитектура-проекта)
2. [Каждая директория и файл](#2-каждая-директория-и-файл)
3. [Основные функции и «классы»](#3-основные-функции-и-классы)
4. [Технологии и почему выбраны именно они](#4-технологии-и-почему-выбраны-именно-они)
5. [Инструкция сборки и запуска](#5-инструкция-сборки-и-запуска)
6. [Обработка ошибок](#6-обработка-ошибок)
7. [Известные ограничения](#7-известные-ограничения)
8. [Инструкция по самостоятельному расширению](#8-инструкция-по-самостоятельному-расширению)

---

## 1. Полная архитектура проекта

### 1.1. Назначение и принципы

`pc-setup` — локальная утилита-«рецепт» для восстановления не-игрового ПО и настроек
окружения на Ubuntu 26.04 (GNOME/Wayland). Проект сознательно построен как **набор
независимых Bash-модулей с общим рантаймом**, без демонов, баз данных и внешних
зависимостей.

Принципы, из которых вытекает вся архитектура:

| Принцип | Как реализован |
|---|---|
| **Идемпотентность** | Перед установкой всегда вызывается `recipe_check`; уже установленный рецепт пропускается. Внутри тяжёлых рецептов есть дополнительные проверки (архив уже распакован, ключ уже лежит и т.д.). |
| **Безопасное «сухое» выполнение** | Все изменяющие действия идут только через помощники `run`, `sudo_run`, `download`, `write_file`, `copy_file`, `render_file`, `make_link`, `append_text`. При `DRY_RUN=1` помощники печатают `[dry-run] + …` и не выполняют команду. |
| **Изоляция рецептов** | Каждый рецепт выполняется в отдельной подоболочке с `set -euo pipefail`; падение одного рецепта не останавливает остальные. |
| **Разумная достаточность прав** | Всё, что можно поставить без root (WebStorm, rustup, starship, opencode, расширения VS Code, расширение GNOME, файлы настроек), ставится в `$HOME`. root нужен только для apt/snap/.deb/PPA/APT-репозитория. |
| **Прозрачность** | Рецепт — читаемый Bash-файл; `--dry-run` печатает точные команды с подставленными путями; `list`/`check`/`export` показывают состояние и версии. |
| **Расширяемость** | Новый рецепт = новый файл `recipes/<id>.sh` + строка в манифесте. Ядро (`pc-setup`) и библиотека (`lib/common.sh`) при этом не меняются. |
| **Нулевые зависимости** | Нужны только `bash`, стандартные утилиты (`awk`, `sed`, `tr`, `install`, `mktemp`, `cmp`, `diff`), `curl`, `tar` и системные пакетные менеджеры (`dpkg-query`, `apt-get`, `snap`). |

### 1.2. Слои и схема

```text
                              ┌──────────────────────────────────────────────┐
                              │  Пользователь / терминал / CI                │
                              └──────────────────────┬───────────────────────┘
                                                     │ argv
                                                     ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│ 1. CLI-ядро — pc-setup (Bash, 494 строки)                                              │
│    разбор опций → выбор команды → загрузка рецептов → STATE_DIR/TMP_DIR → dispatch      │
│    команды: list | check | install | dry-run | export | doctor | version | help         │
│    реестр рецептов: RECIPE_IDS[], RECIPE_FILE{}, RECIPE_TITLE_OF{}, …                   │
└───────────────┬──────────────────────────┬─────────────────────────────────────────────┘
                │ source                   │ source (при каждом use_recipe)
                ▼                          ▼
┌───────────────────────────────────┐  ┌────────────────────────────────────────────────┐
│ 2. Библиотека помощников          │  │ 3. Рецепты — recipes/*.sh (24 файла)            │
│    lib/common.sh (237 строк)      │◀─┤    метаданные: RECIPE_TITLE, RECIPE_CATEGORY,   │
│    • вывод и цвета                │  │                RECIPE_SUMMARY                   │
│    • run / run_sh / download      │  │    функции: recipe_check(), recipe_install(),   │
│    • sudo_run / ensure_sudo       │  │              recipe_version() (необязательно)   │
│    • apt / dpkg / snap            │  │    вспомогательные локальные функции рецепта    │
│    • файлы: copy/render/link/…    │  └───────────────┬────────────────────────────────┘
└───────────────┬───────────────────┘                  │ читают
                │ вызывают                             ▼
                │                    ┌────────────────────────────────────────────────┐
                │                    │ 4. Данные и шаблоны                             │
                │                    │    manifests/*.txt      — профили (списки ID)   │
                │                    │    dotfiles/bin/*       — пользовательские     │
                │                    │                           скрипты             │
                │                    │    dotfiles/fastfetch/* — config.jsonc (__HOME__│
                │                    │                           ) и vscode.png     │
                │                    │    dotfiles/webstorm.desktop.in (@HOME@)        │
                │                    │    inventory/*.txt      — снимки инвентаря     │
                │                    └────────────────────────────────────────────────┘
                ▼
┌────────────────────────────────────────────────────────────────────────────────────────┐
│ 5. Внешние инструменты ОС: curl, tar, dpkg-query, apt-get, add-apt-repository, snap,   │
│    git, python3 (только чтение JSON в version-функциях), gnome-extensions,              │
│    glib-compile-schemas, update-desktop-database, gtk-update-icon-cache, sudo            │
└────────────────────────────────────────────────────────────────────────────────────────┘
                     ▲
                     │ запускает
┌────────────────────┴───────────────────┐   ┌────────────────────────────────────────┐
│ 6. Тесты — tests/smoke.sh (149 строк)  │   │ 7. Документация: README.md, docs/*.md  │
└────────────────────────────────────────┘   └────────────────────────────────────────┘
```

### 1.3. Поток выполнения

**Запуск любой команды:**

```text
argv
  │
  ├─ предскан --no-color → NO_COLOR=1
  ├─ source lib/common.sh
  ├─ цикл разбора опций: -n/--dry-run, -p/--profile, --no-color, -h, -V, --
  │     позиционные аргументы → POSITIONAL[]; COMMAND = POSITIONAL[0]; TARGETS = остальные
  ├─ help / version → ранний выход (без загрузки рецептов и создания temp)
  ├─ load_recipes(): source каждого recipes/*.sh, проверка контракта, заполнение реестра,
  │                  сортировка ID по (категория, ID)
  ├─ STATE_DIR=$(mktemp -d /tmp/pc-setup.XXXXXX); TMP_DIR=$STATE_DIR/tmp
  │  trap cleanup EXIT  →  rm -rf "$STATE_DIR"
  ├─ snap_cache()  (однократный `snap list` в SNAP_LIST_CACHE)
  └─ set +e; case "$COMMAND" → cmd_*; rc=$?; set -e; exit "$rc"
```

**Установка рецепта (`cmd_install`):**

```text
ids := TARGETS[]                     (если переданы ID)
       ИЛИ profile_get_ids(PROFILE)  (если TARGETS пуст)

для каждого id:
    use_recipe id                 # unset -f старых recipe_* + source файла
    recipe_installed id?          # ( recipe_check ) >/dev/null 2>&1
        ├─ да  → «уже установлено — пропускаю» (skipped++)
        └─ нет →
              set +e
              ( set -euo pipefail       # отдельная подоболочка; errexit включён
                use_recipe id
                recipe_install )
              rc=$?
              set -e
                  ├─ rc = 0 → в dry-run planned++, иначе installed++
                  └─ rc ≠ 0 → failed++, id в failed_ids[] (остальные рецепты идут дальше)

итог: установлено / уже было / в dry-run «в плане» / ошибок; exit 1 при failed>0
```

**Разделение ответственности между ядром и рецептом.** Ядро ничего не знает о конкретных
пакетах: оно умеет только загружать рецепты, проверять статус, запускать `recipe_install`
и считать ошибки. Рецепт не знает о парсинге аргументов и манифестах: он получает
подготовленное окружение (`ROOT`, `HOME`, `DRY_RUN`, `STATE_DIR`, `TMP_DIR`, `SUDO_STATE`,
`SNAP_LIST_CACHE`) и вызывает помощники.

### 1.4. Модель состояния и кэши

Всё состояние живёт только на время одного запуска:

| Переменная / файл | Где | Назначение |
|---|---|---|
| `ROOT` | ядро | Абсолютный путь к каталогу проекта (резолвится и через симлинк). |
| `DRY_RUN` | common | 0/1. Помощники не выполняют изменяющие команды при 1. |
| `STATE_DIR` | ядро → common | `mktemp -d` каталог запуска; удаляется `trap cleanup EXIT`. |
| `TMP_DIR` | ядро → рецепты | `$STATE_DIR/tmp` для скачиваемых файлов и временных ключей/юнитов. |
| `$STATE_DIR/apt-refreshed` | `apt_refresh` | Флаг: `apt-get update` выполняется не более одного раза за запуск. |
| `$STATE_DIR/profile-<name>.ids` | `profile_get_ids` | Временный файл для чтения профиля без потери кода ошибки. |
| `SNAP_LIST_CACHE` | `snap_cache` | Кэш вывода `snap list`; заполняется один раз в ядре и наследуется подоболочками. |
| `SUDO_STATE` | `ensure_sudo` | `""` / `yes` / `no` — кэш проверки доступности sudo в пределах подоболочки. |
| `RECIPE_IDS[]`, `RECIPE_FILE{}`, `RECIPE_TITLE_OF{}`, `RECIPE_CATEGORY_OF{}`, `RECIPE_SUMMARY_OF{}` | `load_recipes` | Реестр рецептов: порядок вывода, путь к файлу, метаданные. |
| `CATEGORY_ORDER[]` | ядро | Порядок категорий: `browser dev media desktop cli customize system`. |

### 1.5. Как работает `--dry-run`

Dry-run не является отдельной веткой логики команд: это **свойство помощников**.
`cmd_install` вызывает `recipe_install` как обычно (в подоболочке), но:

- `run` печатает `[dry-run] + cmd`, возвращает 0;
- `sudo_run` печатает `[dry-run] + sudo cmd`, не проверяет sudo и возвращает 0;
- `download` печатает `curl …`, не запускает curl;
- `write_file` вычитывает stdin (чтобы heredoc не «повис»), печатает план;
- `copy_file`, `render_file`, `make_link`, `append_text` печатают план и ничего не трогают;
- `apt_refresh` печатает план `apt-get update`, не печатает ложное «обновлены» и ставит
  только внутренний флаг в `$STATE_DIR`.

Проверки (`recipe_check`, `[ -f … ]`, `have …`) при этом выполняются по-настоящему — поэтому
dry-run честно показывает, что будет сделано при текущем состоянии системы. Рецепты,
которые уже установлены, в dry-run тоже пропускаются как «уже установлено».
Чтобы протестировать план для незаполненного `$HOME`, smoke-тест запускает
`HOME=<temp> ./pc-setup --dry-run install` (системные пакеты при этом всё ещё видны как
установленные, а пользовательские рецепты — как отсутствующие).

---

## 2. Каждая директория и файл

```text
pc-setup/
├── pc-setup                       # CLI-ядро (исполняемый, 494 строки)
├── lib/
│   └── common.sh                  # библиотека помощников (237 строк)
├── recipes/                       # 24 рецепта (8–64 строки каждый)
├── manifests/                     # 6 профилей-манифестов
├── dotfiles/                      # копируемые пользовательские файлы и шаблоны
│   ├── bin/                       # 4 исполняемых скрипта
│   ├── fastfetch/                 # config.jsonc + vscode.png
│   └── webstorm.desktop.in        # шаблон .desktop для WebStorm
├── inventory/                     # снимки инвентаря (результат export)
├── tests/
│   └── smoke.sh                   # безопасный smoke-тест (149 строк)
├── docs/
│   └── ARCHITECTURE.md            # этот документ
└── README.md                      # пользовательская документация (836 строк)
```

### 2.1. Корень

| Файл | Назначение |
|---|---|
| `pc-setup` | Единственный исполняемый файл ядра. Самодостаточен: парсит аргументы, подключает `lib/common.sh`, загружает рецепты, реализует команды `list`, `check`, `install`, `dry-run`, `export`, `doctor`, `version`, `help`. Права `0775`. |
| `README.md` | Пользовательская документация: быстрый старт, команды, устройство, подробное описание всех 24 утилит, что исключено и почему, ручные шаги, ограничения, добавление рецепта. |
| `docs/ARCHITECTURE.md` | Этот документ — техническое описание для разработчика. |

### 2.2. `lib/common.sh` — библиотека помощников

Подключается из `pc-setup` через `. "$ROOT/lib/common.sh"` (пометка `# shellcheck source=…`).
Пять логических секций:

| Строки | Секция | Содержимое |
|---|---|---|
| 1–8 | заголовок | Значения по умолчанию для `DRY_RUN`, `STATE_DIR`, `TMP_DIR` (если не заданы). |
| 9–39 | цвета, вывод, утилиты | Определение `C_*` (цвета только если stdout — терминал, `TERM != dumb` и не задан `NO_COLOR`), `log_info/log_ok/log_warn/log_err/log_hint/log_plan/log_cmd`, `die`, `have`, `first_line`, `fmt_cmd`. |
| 41–68 | выполнение и dry-run | `run`, `run_sh`, `download`. |
| 70–102 | sudo | `SUDO_STATE`, `ensure_sudo`, `sudo_run`. |
| 104–173 | пакеты | `dpkg_installed`, `dpkg_version`, `apt_all_installed`, `apt_count_installed`, `apt_refresh`, `apt_install_packages`, `SNAP_LIST_CACHE`, `snap_cache`, `snap_installed`, `snap_version`, `snap_install`. |
| 175–237 | файлы | `write_file`, `copy_file`, `render_file`, `make_link`, `backup_file`, `append_text`. |

### 2.3. `recipes/` — 24 рецепта

Каждый файл — самостоятельный модуль: метаданные (`RECIPE_TITLE`, `RECIPE_CATEGORY`,
`RECIPE_SUMMARY`), при необходимости константы (URL, версии, списки пакетов) и функции
`recipe_check`, `recipe_install`, `recipe_version`, иногда локальные вспомогательные функции.
При подключении (`source`) файл **не выполняет никаких действий**.

| Файл | Категория | `recipe_check` | `recipe_install` | Особенности |
|---|---|---|---|---|
| `snap-chromium.sh` | browser | `snap_installed chromium` | `snap_install chromium` | — |
| `snap-firefox.sh` | browser | `snap_installed firefox` | `snap_install firefox` | — |
| `snap-code.sh` | dev | `snap_installed code` | `snap_install code --classic` | classic confinement |
| `snap-discord.sh` | desktop | `snap_installed discord` | `snap_install discord` | — |
| `snap-telegram.sh` | desktop | `snap_installed telegram-desktop` | `snap_install telegram-desktop` | — |
| `snap-store.sh` | desktop | `snap_installed snap-store` | `snap_install snap-store` | — |
| `apt-media.sh` | media | все из `RECIPE_PACKAGES` установлены | `apt_install_packages` | группа из 5 пакетов, версия `N/5 пакетов` |
| `apt-desktop-tools.sh` | desktop | то же | то же | группа из 7 пакетов |
| `apt-dev-base.sh` | dev | то же | то же | группа из 7 пакетов |
| `apt-ru-locale.sh` | system | то же | то же | группа из 4 пакетов |
| `ppa-fastfetch.sh` | cli | `have fastfetch` | проверка PPA → `add-apt-repository` → `apt_refresh` → `apt-get install fastfetch` | PPA `ppa:zhangsongcui3371/fastfetch` |
| `keyswitch.sh` | system | `dpkg_installed keyswitch` | ключ → `.sources` → `apt_refresh` → `apt-get install keyswitch` | свои константы `KEYRING`, `SOURCES`, `KEY_URL`; heredoc в `write_file` |
| `yandexmusic.sh` | media | `dpkg_installed yandexmusic` | `download` → `apt_refresh` → `apt-get install -y <deb>` | URL stable |
| `kilo-desktop.sh` | dev | `dpkg_installed kilo-desktop` | `download` → `apt_refresh` → `apt-get install -y <deb>` | URL `latest/latest` |
| `webstorm.sh` | dev | симлинк+CLI+desktop+иконка+совпадение версии | `wb_target_dir` → `wb_dir_matches` → `download`/`tar` (если нужной версии нет) → `make_link` → `copy_file` → `render_file` → `update-desktop-database`/`gtk-update-icon-cache` | локальные функции `wb_version_of`, `wb_dir_matches`, `wb_target_dir`; переменные `WEBSTORM_VERSION`, `WEBSTORM_TOP`; версия читается из `product-info.json` через python3 |
| `rustup.sh` | dev | есть `~/.cargo/bin/{rustup,cargo,rustc}` | `download sh.rustup.rs` → `sh rustup-init.sh -y --default-toolchain stable --profile minimal --no-modify-path` | — |
| `starship.sh` | cli | `have starship` | `download install.sh` → `sh install.sh -y -b "$HOME/.local/bin"` | — |
| `opencode.sh` | dev | есть `~/.opencode/bin/opencode` или `have opencode` | `download` → `bash opencode-install.sh --no-modify-path` | PATH добавляет `shell-config` |
| `vscode-extensions.sh` | dev | все 6 ID имеют каталог `~/.vscode/extensions/<id>-*` | для отсутствующих `code --install-extension <id> --force` | массив `VSCODE_EXTENSIONS`, функция `vscode_ext_installed`; проверка `have code` (в dry-run не обязательна) |
| `gnome-extension-easyscreencast.sh` | desktop | есть `metadata.json` расширения | `download zip` → `gnome-extensions install --force` (или `unzip`) → `glib-compile-schemas` → `gnome-extensions enable` | константы `UUID`, `TAG=79372`, `ZIP_URL`, `DIR`; версия из `metadata.json` |
| `dotfiles-bin.sh` | customize | 4 файла в `~/.local/bin` исполняемы и совпадают с репозиторием (`cmp -s`) | `copy_file` каждого скрипта (0755) | массив `BIN_SCRIPTS` |
| `fastfetch-config.sh` | customize | `config.jsonc` совпадает с отрендеренным шаблоном, `vscode.png` совпадает с репозиторием | `render_file config.jsonc` + `copy_file vscode.png` | проверка через `diff -q <(sed …)` |
| `shell-config.sh` | customize | ни один из 5 сниппетов не «нужен» | сформировать блок только из недостающих сниппетов → `append_text ~/.bashrc` | локальная функция `shell_snippet_needed`; grep по `~/.bashrc` и `~/.profile` |
| `git-config.sh` | customize | значения `user.name`, `user.email`, `init.defaultBranch` совпадают | 3 × `git config --global …` | переопределение через `GIT_NAME`, `GIT_EMAIL`, `GIT_BRANCH` |

### 2.4. `manifests/` — профили

Текстовые файлы, по одному ID рецепта в строке; `#` — комментарий. Используются командами
`install --profile`, `list --profile`, `check --profile`. Порядок строк — порядок установки.

| Файл | Состав |
|---|---|
| `full.txt` | все 24 рецепта, сгруппированы комментариями: браузеры → разработка → медиа/рабочий стол → система → настройка. Профиль по умолчанию. |
| `dev.txt` | 10 рецептов разработки: `snap-code`, `apt-dev-base`, `webstorm`, `rustup`, `starship`, `opencode`, `kilo-desktop`, `vscode-extensions`, `git-config`, `shell-config`. |
| `browser.txt` | `snap-chromium`, `snap-firefox`. |
| `media.txt` | `apt-media`, `yandexmusic`. |
| `desktop.txt` | 14 рецептов для рабочего стола (мессенджеры, медиа, инструменты, расширение GNOME, KeySwitch, локаль, fastfetch, customize). |
| `customize.txt` | `dotfiles-bin`, `fastfetch-config`, `shell-config`, `git-config`. |

### 2.5. `dotfiles/` — данные и шаблоны

| Файл | Что содержит / как используется |
|---|---|
| `dotfiles/bin/toggle-app` | Bash-скрипт: аргументы `APP` и `CLASS`; `wmctrl -lx \| grep -i "$CLASS"`; если окно найдено — `wmctrl -ia <id>`, иначе `"$APP" &`. Копируется в `~/.local/bin/toggle-app` (0755). |
| `dotfiles/bin/toggle-screenshot` | Bash-скрипт: проверяет, открыт ли UI скриншотов (`pgrep -f "gnome-shell.*screenshot"` и `gdbus … org.gnome.Shell.Eval "Main.screenshotUI._window !== null"`), затем открывает/закрывает его через `dbus-send … Eval`, иначе `gnome-screenshot -i`. Копируется в `~/.local/bin`. |
| `dotfiles/bin/vscode-fastfetch` | Анимация из 3 кадров (`▄████▄`), надпись `zexxile`, затем `fastfetch`. Копируется в `~/.local/bin`. |
| `dotfiles/bin/zexxile-banner` | Анимация из 4 кадров (`╱╲─│`), 3 цикла, цвет 38;5;39, надпись `zexxile`. Копируется в `~/.local/bin`. |
| `dotfiles/fastfetch/config.jsonc` | JSON-конфиг fastfetch: `logo.type = "chafa"`, `source = "__HOME__/.config/fastfetch/vscode.png"` (плейсхолдер заменяется при установке), модули системы, 2 command-строки (Telegram, GitHub), `colors`. |
| `dotfiles/fastfetch/vscode.png` | Логотип для fastfetch (114 937 байт), рисуется через chafa. |
| `dotfiles/webstorm.desktop.in` | Шаблон `.desktop`-файла WebStorm; пути записаны как `@HOME@/.local/opt/webstorm/bin/webstorm`. При установке `render_file` заменяет `@HOME@` на `$HOME`. |

### 2.6. `inventory/`

Сюда `pc-setup export` пишет текстовые снимки состояния ПК
(`inventory-YYYY-MM-DD_HH-MM-SS.txt`). Формат — заголовок с датой/хостом/ядром/ОС и разделы
`##`: статусы рецептов; `snap list`; `flatpak list`; `apt-mark showmanual`; файлы
`/etc/apt/sources.list.d`; сторонние APT-источники; `~/.local/bin`; `~/.local/opt`;
`~/.opencode/bin`; `~/.cargo/bin`; расширения VS Code; пользовательские расширения GNOME;
каталоги `~/.config`. Файлы не читаются самой утилитой — это справочный артефакт для человека.

### 2.7. `tests/`

| Файл | Назначение |
|---|---|
| `tests/smoke.sh` | Исполняемый Bash-скрипт (149 строк). Работает во временном каталоге (`mktemp -d`, `trap rm -rf EXIT`), не устанавливает и не удаляет ПО. Вспомогательные функции: `ok`, `bad`, `run_ok`, `run_fail`. 10 групп проверок, 134 проверки (см. раздел 5.4). Пригоден и на исходном ПК, и на чистой машине. Код возврата 1, если есть проваленные проверки. |

### 2.8. `docs/`

| Файл | Назначение |
|---|---|
| `docs/ARCHITECTURE.md` | Техническое описание (этот документ): архитектура, файлы, функции, технологии, сборка/запуск, ошибки, ограничения, расширение. |

---

## 3. Основные функции и «классы»

### 3.1. Как в Bash-проекте устроены «классы»

В Bash нет классов и ООП, поэтому роли объектов смоделированы **файлами и соглашениями**.
Получается та же декомпозиция, что и в ООП-программе:

| Роль | Где | Аналог в ООП | Что хранит / умеет |
|---|---|---|---|
| **Controller / реестр** | `pc-setup` | главный класс приложения + таблица объектов | разбирает CLI, загружает модули, хранит реестр рецептов (`RECIPE_IDS`, `RECIPE_FILE`, `RECIPE_*_OF`), диспетчеризует команды. |
| **Runtime / утилитарный слой** | `lib/common.sh` | базовый класс / сервисы | вывод, dry-run, sudo, apt/dpkg/snap, файловые операции. Не хранит состояния предметной области, кроме кэшей запуска. |
| **«Класс» Recipe** | `recipes/<id>.sh` | один класс = один рецепт + его метаданные | поля: ID (имя файла), `RECIPE_TITLE`, `RECIPE_CATEGORY`, `RECIPE_SUMMARY`, константы; методы: `recipe_check()`, `recipe_install()`, необязательный `recipe_version()`, локальные вспомогательные функции. |
| **Конфигурация** | `manifests/*.txt` | данные/декларативные профили | упорядоченный список ID рецептов. |
| **Ресурсы и шаблоны** | `dotfiles/` | ассеты/шаблоны | скрипты, `config.jsonc` с `__HOME__`, `webstorm.desktop.in` с `@HOME@`. |
| **Интеграционный тест** | `tests/smoke.sh` | тест-сьют | проверяет контракт и сценарии без установки ПО. |

Псевдо-описание «класса» рецепта:

```text
Recipe(id = имя файла без .sh)
  поля:
    title    = RECIPE_TITLE      (обязательно)
    category = RECIPE_CATEGORY   (обязательно)
    summary  = RECIPE_SUMMARY    (необязательно)
  методы:
    check()   -> 0, если установлено; иначе 1
    version() -> строка версии (необязательный)
    install() -> 0 при успехе; ненулевой код при ошибке
  константы рецепта (URL, версии, списки пакетов)
```

Экземпляры рецептов не создаются как структуры: реестр — это ассоциативные массивы Bash
(`RECIPE_FILE[id]`, `RECIPE_TITLE_OF[id]`, `RECIPE_CATEGORY_OF[id]`, `RECIPE_SUMMARY_OF[id]`),
а активные методы — функции, которые `source`-ятся из файла рецепта в текущий shell.
Именно поэтому `use_recipe` и `load_recipes` обязаны **сбрасывать** `recipe_check`,
`recipe_version`, `recipe_install` перед загрузкой следующего файла — иначе функции
предыдущего рецепта «протекают» в следующий.

### 3.2. Функции CLI-ядра (`pc-setup`)

| Функция | Назначение и поведение |
|---|---|
| `usage()` | Печатает справку (heredoc). Вызывается при `--help`/`help`, а также при отсутствии команды или неизвестной команде. |
| `category_rank CAT` | Возвращает числовой индекс категории из `CATEGORY_ORDER=(browser dev media desktop cli customize system)`; неизвестная категория получает `99` и уходит в конец списка. |
| `category_label CAT` | Переводит категорию в русскую подпись для `list`/`check` (`dev` → «Разработка» и т.д.). |
| `load_recipes()` | Обходит `recipes/*.sh` (с `nullglob`), `source`-ит каждый файл, проверяет обязательные метаданные и наличие `recipe_check`/`recipe_install` (иначе `die`), заполняет реестр, сбрасывает временные переменные/функции и сортирует `RECIPE_IDS` по `(category_rank, id)`. Если рецептов нет — `die`. |
| `use_recipe ID` | Делает рецепт активным: проверяет, что ID есть в реестре (иначе `die`), сбрасывает функции `recipe_check/version/install` и `source`-ит файл. Константы рецепта остаются в переменных shell. |
| `recipe_installed ID` | `use_recipe ID`, затем запускает `( recipe_check ) >/dev/null 2>&1` в подоболочке: вывод и побочные эффекты проверки не попадают в вывод команд. Возвращает 0/1. |
| `recipe_version_of ID` | `use_recipe ID`; если у рецепта есть `recipe_version`, вызывает её, склеивает строки в одну и обрезает хвостовые пробелы. Ошибки игнорируются. Пустая строка, если версии нет. |
| `profile_path NAME` | Валидирует имя профиля (`^[a-zA-Z0-9_-]+$`), проверяет наличие `manifests/NAME.txt`, печатает путь. При ошибке пишет сообщение в stderr и возвращает 1 (не `die`, чтобы вызывающий мог обработать). |
| `profile_get_ids NAME ARRAYNAME` | Читает манифест через `profile_path`, убирает комментарии `#…` и пробелы, проверяет каждый ID по реестру. Ошибки собираются в `rc`, чтобы `return 1` не потерялся в подстановке. Результат пишется во временный файл `$STATE_DIR/profile-<name>.ids`, читается через `mapfile` и присваивается массиву по имени (`local -n`). Пустой профиль — ошибка. |
| `cleanup()` | Вызывается по `trap cleanup EXIT`: `rm -rf "$STATE_DIR"` (скачанные архивы, временные файлы, флаги). |
| `cmd_list()` | Опционально берёт ID из профиля; ругается, если переданы лишние аргументы. Для каждого рецепта печатает статус (`✔`/`✘`), версию/«не установлен», категорию и название; в конце — «Установлено X из Y. Всё на месте.» или подсказку. Всегда возвращает 0 (кроме `die`/ошибки профиля). |
| `cmd_check()` | Строит список ID: из аргументов **или** из `--profile` **или** все. Нельзя одновременно ID и `--profile`. Для установленных печатает версию, для отсутствующих — summary и команду установки. Возвращает 1, если есть отсутствующие (список в «Отсутствуют: …»), иначе 0. |
| `cmd_install()` | Строит список ID (аналогично `check`). Для каждого: печатает заголовок, проверяет `recipe_installed` (если да — `skipped++`), иначе запускает рецепт в подоболочке и считает `installed++`/`planned++`/`failed++`. При ошибке печатает код и продолжает со следующим рецептом. Возвращает 1, если `failed > 0`. В dry-run вместо `installed` считает `planned` и печатает «в плане». |
| `cmd_doctor()` | Информационная диагностика: ОС/ядро/сессия/shell/`$HOME`; 13 базовых команд; статус sudo; 7 реальных URL рецептов через `curl -sI -L --max-time 8`; свободное место в `$HOME` и предупреждение при `< 8 GiB`. Возвращает 0 даже при найденных проблемах — это отчёт, а не валидатор. |
| `cmd_export()` | Пишет снимок инвентаря в файл (по умолчанию `inventory/inventory-<дата>.txt`) одним перенаправленным блоком: метаданные, статусы и версии всех рецептов, `snap list`, `flatpak list`, `apt-mark showmanual`, список файлов в `/etc/apt/sources.list.d`, сторонние APT-источники, `~/.local/bin`, `~/.local/opt`, `~/.opencode/bin`, `~/.cargo/bin`, расширения VS Code и GNOME, каталоги `~/.config`. Принимает не более одного аргумента-пути. |
| Код верхнего уровня | Резолвит `ROOT` (включая запуск через симлинк), подключает `lib/common.sh`, разбирает опции и позиционные аргументы, загружает рецепты, создаёт `STATE_DIR`/`TMP_DIR`, прогревает `snap_cache`, вызывает команду и выставляет итоговый код возврата. |

Ключевые детали реализации:

- **`ROOT` через симлинк:** цикл `while [ -L "$SOURCE" ]` разворачивает относительные и абсолютные
  ссылки, затем `cd -P "$(dirname "$SOURCE")"` даёт физический путь к каталогу проекта.
  Поэтому `ln -s …/pc-setup ~/.local/bin/pc-setup` работает.
- **Порядок разбора:** `--` завершает опции; неизвестная опция `-X` — ошибка; `--profile NAME`
  и `--profile=NAME`; `dry-run` — отдельная команда-синоним, выставляющая `DRY_RUN=1` после
  разбора аргументов.
- **Почему `cmd_install` не использует `if ( … )`:** в Bash, если подоболочка или функция
  стоит в условии `if`/`||`/`&&`, `set -e` внутри неё игнорируется. Поэтому запуск рецепта
  выглядит так:

  ```bash
  rc=0
  set +e
  ( set -euo pipefail; use_recipe "$id"; recipe_install )
  rc=$?
  set -e
  if (( rc == 0 )); then ...
  ```

  Это гарантирует остановку рецепта на первом же неудачном шаге и корректный код возврата.
  Для регрессии в `tests/smoke.sh` есть отдельный тест с искусственным рецептом `zz-fail`.
- **`set +e` вокруг команд в диспетчере:** `check`/`install`/`export`/`doctor` запускаются как
  `set +e; cmd_check; rc=$?; set -e`, чтобы поймать их код возврата. Внутри `cmd_install`
  `errexit` включается заново только для подоболочки рецепта.

### 3.3. Функции библиотеки (`lib/common.sh`)

#### Вывод и утилиты

| Функция | Назначение |
|---|---|
| `log_info`, `log_ok`, `log_warn`, `log_err`, `log_hint`, `log_plan`, `log_cmd` | Единое форматирование строк: `·`, `✔`, `!`, `✘`, `→`, `[dry-run] +`, `+`. Цвета подставляются через `C_*`, но только если stdout — терминал, `TERM != dumb` и не задан `NO_COLOR`. |
| `die MSG` | `log_err` + `exit 1`. Используется для фатальных ошибок разбора/загрузки. |
| `have CMD` | `command -v CMD >/dev/null 2>&1` — есть ли команда в `PATH`. |
| `first_line CMD [ARGS…]` | Запускает команду, подавляет stderr, берёт первую строку вывода; ошибки не считаются фатальными (`\|\| true`). |
| `fmt_cmd ARGS…` | Собирает команду в строку, экранируя каждый аргумент через `printf '%q'`; используется для журналирования и `sudo_run`. |

#### Выполнение и dry-run

| Функция | Обычный режим | `DRY_RUN=1` |
|---|---|---|
| `run ARGS…` | `log_cmd` и `"$@"`; возвращает код команды. | `log_plan`, ничего не запускает, возвращает 0. |
| `run_sh 'CMD'` | `log_cmd` и `bash -c "$CMD"`. Для пайпов и редиректов; в рецептах почти не используется. | `log_plan`, возвращает 0. |
| `download URL DEST` | `mkdir -p` каталога назначения, `curl -fL --retry 3 --retry-delay 2 --connect-timeout 20`; если stderr — терминал, добавляет `-#` (прогресс), иначе `-sS`. | Печатает `curl -fL --retry 3 -o DEST URL`, возвращает 0. |

#### sudo

| Функция/переменная | Назначение |
|---|---|
| `SUDO_STATE` | Кэш в пределах процесса: `""` (не проверяли), `yes`, `no`. В подоболочке рецепта свой экземпляр, но `sudo -v` в интерактивном терминале обновляет общий кэш sudo, поэтому следующие рецепты проходят `sudo -n true`. |
| `ensure_sudo()` | Если `sudo` нет — `no`; если `sudo -n true` успешен — `yes`; если stdin — терминал (`[ -t 0 ]`), предупреждает и делает `sudo -v`; иначе `no`. |
| `sudo_run ARGS…` | В dry-run — `log_plan "sudo …"` и 0. Иначе вызывает `ensure_sudo`; при неудаче печатает `log_err` и `log_hint` с точной командой для ручного запуска и возвращает **3**. При успехе — `log_cmd` и `sudo "$@"`. |

#### Пакеты

| Функция | Назначение |
|---|---|
| `dpkg_installed PKG` | `dpkg-query -W -f='${Status}'`; истина только при точном значении `install ok installed`. |
| `dpkg_version PKG` | Версия пакета или пустая строка. |
| `apt_all_installed PKGS…` | 0, только если установлены все переданные пакеты. |
| `apt_count_installed PKGS…` | Печатает число установленных пакетов (для версии вида `N/M пакетов`). |
| `apt_refresh()` | Один раз за запуск (`$STATE_DIR/apt-refreshed`): `sudo_run env DEBIAN_FRONTEND=noninteractive apt-get update`. При ошибке возвращает её код; в dry-run печатает план и ставит только внутренний флаг (без ложного «обновлены»). |
| `apt_install_packages PKGS…` | Вычисляет отсутствующие пакеты; если все есть — `log_ok` и 0; иначе `apt_refresh`, затем `sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y <только отсутствующие>`. Коды ошибок пробрасываются. |
| `snap_cache()` | Заполняет `SNAP_LIST_CACHE` выводом `snap list` (один раз). Вызывается в ядре до команд; подоболочки наследуют значение. |
| `snap_installed NAME`, `snap_version NAME` | Проверяют/читают версию snap из кэша через `awk` (первая колонка, пропуская заголовок). Если `snap` отсутствует — «не установлен»/пустая строка. |
| `snap_install NAME [ARGS…]` | Если snap уже установлен — `log_ok` и 0; иначе `sudo_run snap install NAME ARGS…` с пробросом кода. |

#### Файлы

| Функция | Обычный режим | `DRY_RUN=1` |
|---|---|---|
| `write_file PATH [MODE]` | Читает stdin, создаёт каталоги, пишет файл, `chmod` (по умолчанию 0644), `log_ok`. | Вычитывает stdin (`cat >/dev/null`), чтобы heredoc не завис, печатает план. |
| `copy_file SRC DEST [MODE]` | `install -D -m MODE SRC DEST` (создаёт каталоги), путь `SRC` печатается относительно `ROOT`. | Печатает `install -D -m …`, ничего не делает. |
| `render_file SRC DEST [MODE]` | Копирует через `sed`, заменяя `__HOME__` и `@HOME@` на `$HOME`, выставляет права. | Печатает план генерации. |
| `make_link TARGET LINK` | Создаёт каталог ссылки, `ln -sfn TARGET LINK` (идемпотентно, заменяет существующую ссылку). | Печатает `ln -sfn …`. |
| `backup_file FILE` | Если файл есть, `cp -a FILE FILE.pc-setup.<YYYYMMDD-HHMMSS>.bak`. | Печатает план копии. |
| `append_text FILE TEXT` | При наличии файла делает `backup_file`, затем `printf '%s\n' TEXT >> FILE`. | Печатает план бэкапа (если файл существует) и дописывания. |

### 3.4. Функции рецептов и локальные помощники

Во всех 24 рецептах повторяются три роли:

- `recipe_check()` — быстрая и **не изменяющая систему** проверка. Использует `dpkg_installed`,
  `snap_installed`, `have`, проверки файлов/симлинков, `cmp -s`, `diff -q`, `git config --get`.
- `recipe_version()` — печатает версию; есть у 20 рецептов. Может вызывать внешние команды
  (`webstorm --version` не запускается — читается `product-info.json`; `rustup --version`;
  `snap_version`; `dpkg_version`; для JSON используется `python3 -c 'import json…'`).
- `recipe_install()` — только вызовы помощников (`run`, `sudo_run`, `download`, `write_file`,
  `copy_file`, `render_file`, `make_link`, `append_text`, `apt_refresh`, `apt_install_packages`,
  `snap_install`), условия и циклы. Никаких прямых изменяющих команд в обход dry-run.

Локальные вспомогательные функции (аналоги приватных методов):

| Рецепт | Функция | Что делает |
|---|---|---|
| `webstorm.sh` | `wb_version_of DIR` | Читает `version` из `DIR/product-info.json` через `python3`; пусто, если файла/интерпретатора нет. |
| `webstorm.sh` | `wb_dir_matches DIR` | Проверяет, что каталог содержит исполняемый `bin/webstorm` и соответствует `WEBSTORM_VERSION`/`WEBSTORM_TOP` (сверяя `product-info.json`, если есть `python3`). |
| `webstorm.sh` | `wb_target_dir()` | Ищет подходящий распакованный каталог `WebStorm-*`; если не нашёл — возвращает ожидаемый `~/.local/opt/$WEBSTORM_TOP`. |
| `vscode-extensions.sh` | `vscode_ext_installed EXT` | `compgen -G "$VSCODE_EXT_DIR/$EXT-*"` — есть ли каталог расширения. |
| `shell-config.sh` | `shell_snippet_needed KEY` | По ключам `local-bin`, `opencode`, `cargo-env`, `starship`, `fastfetch` ищет соответствующие строки в `~/.bashrc` и `~/.profile`; возвращает 0, если фрагмент нужно добавить. |

### 3.5. Сквозной пример: `./pc-setup install webstorm`

```text
main
 ├─ ROOT=…/pc-setup; source lib/common.sh
 ├─ разбор аргументов: COMMAND=install, TARGETS=(webstorm), DRY_RUN=0
 ├─ load_recipes(): source 24 файлов, реестр заполнен, RECIPE_IDS отсортированы
 ├─ STATE_DIR=/tmp/pc-setup.XXXXXX; trap cleanup EXIT; snap_cache()
 ├─ cmd_install()
 │   ├─ ids=(webstorm) (валидация по RECIPE_FILE)
 │   ├─ use_recipe webstorm
 │   ├─ recipe_installed webstorm → use_recipe → ( recipe_check ) → 1 (не установлен)
 │   ├─ set +e; ( set -euo pipefail; use_recipe webstorm; recipe_install ); rc=$?; set -e
 │   │   ├─ wb_target_dir() → ~/.local/opt/WebStorm-263.9005.87
 │   │   ├─ wb_dir_matches() → false → download …tar.gz в TMP_DIR
 │   │   ├─ run mkdir → run tar → target=wb_target_dir() → wb_dir_matches() → true
 │   │   ├─ make_link(opt/webstorm), make_link(local/bin/webstorm)
 │   │   ├─ copy_file(webstorm.svg), render_file(webstorm.desktop)
 │   │   └─ run update-desktop-database, run gtk-update-icon-cache
 │   ├─ rc=0 → installed=1, log_ok «готово: webstorm»
 │   └─ печать «Итог: установлено — 1, уже было — 0, ошибок — 0»; return 0
 └─ exit 0; cleanup удаляет STATE_DIR
```

---

## 4. Технологии и почему выбраны именно они

### 4.1. Стек

| Технология | Где используется | Зачем и почему выбрана |
|---|---|---|
| **Bash ≥ 4.3** | `pc-setup`, `lib/common.sh`, рецепты, тесты, пользовательские скрипты | Есть в любой Ubuntu из коробки. Позволяет вызывать `apt`/`snap`/`curl`/`tar` напрямую, без прослойки; легко читать и править; не требует компиляции. Нужны ассоциативные массивы (4.0) и `local -n` (4.3). |
| **GNU coreutils, awk, sed, grep, diff, cmp, findutils** | весь проект | Стандартные инструменты Linux: разбор вывода `snap list`, шаблоны, проверки файлов, `install -D`, `mktemp`, `sort`, `cut`, `tr`, `df`, `uname`, `hostname`, `date`. |
| **curl** | `download`, `doctor`, `apt`-ключи | Универсальная загрузка по HTTPS с редиректами и ретраями; есть в системе. `-f` превращает HTTP-ошибки в ненулевой код. |
| **tar** | `webstorm` | Официальная поставка JetBrains — `.tar.gz`; `tar -xzf` есть везде. |
| **dpkg / apt / add-apt-repository** | `dpkg_*`, `apt_*`, `ppa-fastfetch`, `keyswitch`, `.deb`-рецепты | Штатный способ установки системных пакетов в Ubuntu; автоматически решает зависимости, обновления и удаление. `add-apt-repository` — штатный инструмент PPA. |
| **snap** | `snap_*`, snap-рецепты | В целевой системе браузеры и часть приложений уже поставляются snap'ами; установка одной командой, автообновление и confinement. |
| **python3** | только `recipe_version` у `webstorm` и `easy-screencast` | Единственный безопасный способ разобрать JSON (`product-info.json`, `metadata.json`) без `jq`. Необязателен для установки: при отсутствии версия просто не печатается. |
| **git** | `git-config`, `doctor`, `.gitconfig` | Ставится рецептом `apt-dev-base`; используется для настройки `user.name`/`user.email`/ветки. |
| **GNOME CLI** (`gnome-extensions`, `glib-compile-schemas`, `update-desktop-database`, `gtk-update-icon-cache`) | `gnome-extension-easyscreencast`, `webstorm` | Штатные утилиты целевого рабочего стола: установка/включение расширения, компиляция GSettings-схем, обновление кэшей ярлыков и иконок. Вызовы обёрнуты в `if have …`, чтобы не падать вне GNOME. |
| **Bash-тесты** (`tests/smoke.sh`) | тестирование | Не требуют bats/pytest; проверяют ровно то, что важно: синтаксис, манифесты, коды возврата, dry-run, ошибки. |
| **Markdown** | `README.md`, `docs/ARCHITECTURE.md` | Документация читается в любом редакторе и на GitHub/GitLab без сборки. |

### 4.2. Почему не другие подходы

| Альтернатива | Почему не выбрана |
|---|---|
| **Python / Go / Rust CLI** | Нужен интерпретатор/сборка/бинарь и собственные обёртки над `apt`, `snap`, `curl`. Для 24 сценариев установки это лишняя сложность; Bash-рецепт можно прочитать и выполнить по шагам вручную (что и делает `--dry-run`). |
| **Ansible / Salt / Puppet** | Тяжёлые системы управления конфигурацией: нужен control-node, инвентарь, модули; на домашнем ПК избыточно. Кроме того, их dry-run не так нагляден для команд `snap install` / `apt install`. |
| **Nix / Home Manager** | Отличное воспроизведение, но требует перехода на Nix-окружение и не управляет уже установленными snap/apt-пакетами Ubuntu. Проект должен работать поверх штатной Ubuntu 26.04. |
| **Один большой bash-скрипт** | Без модульности невозможно независимо проверять/ставить рецепты, легко получить «протекающие» функции и нетестируемые ветки. Разделение на `recipes/*.sh` + реестр даёт изоляцию и расширяемость. |
| **`jq` для JSON** | Лишняя зависимость; `python3` уже есть в системе (и в `apt-dev-base`), а JSON используется только для чтения версии. |
| **База данных / состояние на диске** | Не нужно: состояние определяется по системе (`dpkg`, `snap`, файлы), а временные данные живут в `mktemp`-каталоге. Это делает утилиту идемпотентной и не оставляет мусора. |

### 4.3. Соглашения по коду

- `set -euo pipefail` в точке входа; в рецептах — в изолированной подоболочке.
- Все переменные и пути в кавычках; массивы для списков; `local` в функциях.
- Никаких изменяющих команд напрямую в рецептах — только помощники, чтобы `--dry-run`
  работал автоматически.
- Ошибки — в stderr, информационный вывод — в stdout; коды возврата: `0` успех, `1` ошибка
  проверки/установки, `3` «нужен sudo, но нет терминала».
- Пользовательские пути — только через `$HOME`; в шаблонах плейсхолдеры `__HOME__`/`@HOME@`.

---

## 5. Инструкция сборки и запуска

### 5.1. Требования

- **ОС:** целевая — Ubuntu 26.04 LTS (Resolute Raccoon), x86_64, GNOME 50 / Wayland.
  На других выпусках Ubuntu скрипт запустится, но имена пакетов, версии snap, PPA и
  репозитории могут отличаться.
- **Bash:** ≥ 4.3 (проверено на системном Bash Ubuntu 26.04).
- **Обязательные команды:** `bash`, `curl`, `tar`, `mktemp`, `install`, `sed`, `awk`, `grep`,
  `sort`, `cut`, `tr`, `df`, `uname`, `git` (для `git-config`), `dpkg-query`, `apt-get`.
  Для системных рецептов — `sudo` и терминал; для snap-рецептов — `snap`; для расширения
  GNOME — `gnome-extensions` и `glib-compile-schemas` (или `unzip`).
- **Python 3** — необязателен, но нужен для вывода версий WebStorm и EasyScreenCast.
- **Сеть** к источникам из раздела 4 README (Snap Store, Ubuntu, JetBrains, rustup, starship,
  opencode, Яндекс, Anaconda, extensions.gnome.org, GitHub Pages KeySwitch).
- **Диск:** для WebStorm рекомендуется ≥ 8 GiB свободно; остальное — десятки–сотни МиБ.

Проверить окружение: `./pc-setup doctor`.

### 5.2. «Сборка»

Компиляции нет: проект состоит из интерпретируемых Bash- и текстовых файлов. «Сборка»
заключается в проверке синтаксиса и прав:

```bash
cd ~/Projects/pc-setup
bash -n pc-setup lib/common.sh recipes/*.sh tests/smoke.sh
chmod +x pc-setup tests/smoke.sh       # если права потерялись при копировании
```

Ожидаемый результат — тишина и код 0. Дополнительно можно проверить синтаксис через
`shellcheck` (если установлен): в коде расставлены директивы `# shellcheck source=…`.

### 5.3. Запуск

```bash
./pc-setup --help                 # справка
./pc-setup version                # версия утилиты (1.0.0)
./pc-setup doctor                 # диагностика окружения (код 0 — это отчёт)
./pc-setup list                   # все 24 рецепта и их статус
./pc-setup list --profile dev     # только рецепты профиля
./pc-setup check                  # подробно: версии/что отсутствует (код 1, если чего-то нет)
./pc-setup check --profile dev    # то же для профиля
./pc-setup install --dry-run      # план установки профиля full без изменений
./pc-setup dry-run webstorm       # план одного рецепта
./pc-setup install                # установить профиль full (по умолчанию)
./pc-setup install --profile dev  # установить профиль dev
./pc-setup install webstorm rustup
./pc-setup export                 # снимок в inventory/
./pc-setup export /tmp/inv.txt    # снимок в указанный файл
```

Глобальные опции (`-n/--dry-run`, `-p/--profile`, `--no-color`, `-h/--help`, `-V/--version`)
можно ставить до или после команды; `--` завершает опции. Нельзя одновременно передавать
ID рецептов и `--profile`.

Вызов из любого каталога:

```bash
ln -s "$HOME/Projects/pc-setup/pc-setup" "$HOME/.local/bin/pc-setup"
pc-setup list
```

Переменные окружения, которые учитывают рецепты и ядро:

| Переменная | Где | Действие |
|---|---|---|
| `HOME` | всё | Куда ставится пользовательское ПО и файлы; подставляется в шаблоны. |
| `TMPDIR` | ядро | Базовый каталог для `mktemp -d` (`STATE_DIR`/`TMP_DIR`); по умолчанию `/tmp`. |
| `NO_COLOR` | common | Любое непустое значение отключает ANSI-цвета (так же работает `--no-color`). |
| `GIT_NAME`, `GIT_EMAIL`, `GIT_BRANCH` | `git-config` | Переопределяют `user.name`, `user.email`, `init.defaultBranch` (по умолчанию `zexxile`, `mashrabovbro@gmail.com`, `main`). |
| `WEBSTORM_VERSION`, `WEBSTORM_TOP` | `webstorm` | Версия для URL и ожидаемое имя каталога в архиве. `WEBSTORM_TOP` используется как подсказка; если имя другое, рецепт ищет каталог по `product-info.json` (при наличии `python3`). |
| `EASYSCREENCAST_TAG` | `gnome-extension-easyscreencast` | Номер версии на extensions.gnome.org (по умолчанию `79372` — v60). |
| `VSCODE_EXT_DIR` | `vscode-extensions` | Каталог для поиска уже установленных расширений (по умолчанию `~/.vscode/extensions`); сама установка идёт через `code --install-extension`. |

Про sudo: если stdin — терминал, `ensure_sudo` один раз запросит пароль (`sudo -v`), дальше
команды пойдут по кэшу. В неинтерактивном запуске (агент, CI, ssh без tty) системные шаги
напечатают точные команды `sudo …` и завершатся с кодом 3; остальные рецепты продолжат работу.
Чтобы выполнить только пользовательскую часть без sudo: `./pc-setup install --profile customize`
или отдельные рецепты `webstorm`, `rustup`, `starship`, `opencode`, `vscode-extensions`,
`gnome-extension-easyscreencast` (последний использует `gnome-extensions` без sudo).

### 5.4. Проверка (`tests/smoke.sh`)

```bash
./tests/smoke.sh
```

Тест безопасен: работает во временном каталоге, ничего не устанавливает и не меняет в системе
(временный `$HOME` создаётся внутри `$TMP`). Группы проверок:

1. **Синтаксис** — `bash -n` для `pc-setup`, `lib/common.sh`, всех `recipes/*.sh` и самого теста.
2. **Манифесты** — каждый профиль загружается через `list --profile`; каждый ID из манифеста
   имеет `recipes/<id>.sh`.
3. **Полнота** — каждый файл `recipes/*.sh` присутствует в `manifests/full.txt`.
4. **Базовые команды** — `version`, `--help`, `list` (full/dev), `doctor`; количество строк
   в `list` совпадает с числом рецептов; `check` согласован с `list`: код 0 и «Всё на месте»
   только если всё установлено, иначе код 1 и «Отсутствуют:»; проверка `check webstorm` и т.п.
5. **Ошибки аргументов** — неизвестный рецепт в `check` и `install --dry-run`, неизвестный
   профиль → ненулевой код.
6. **Dry-run на реальном `$HOME`** — `install --dry-run` и `dry-run --profile customize`
   завершаются успешно, печатают режим и «Итог:».
7. **Dry-run с подставным `$HOME`** — в плане есть скачивание и распаковка WebStorm,
   `rustup-init.sh -y --default-toolchain stable --profile minimal --no-modify-path`,
   `code --install-extension esbenp.prettier-vscode --force`, дописывание блока в `~/.bashrc`;
   в подставном `$HOME` не создаются `.bashrc`, `.local/bin/toggle-app`, `.local/opt`;
   `check` с подставным `$HOME` возвращает 1.
8. **`export`** — создаётся файл с разделами `## Рецепты pc-setup`, `## snap list`,
   `## apt-mark showmanual`.
9. **Симлинк** — запуск `pc-setup version` через символическую ссылку.
10. **Регрессия обработки ошибок** — во временную копию проекта добавляется рецепт `zz-fail`
    с `run false; run touch …`; `install zz-fail` должен вернуть 1, напечатать «ошибка (код 1)»
    и не создать маркер (то есть второй шаг не выполнился).

Тест пригоден и на исходном ПК (все рецепты установлены), и на чистой машине: проверки
`check` динамически сверяются с `list`. Последний прогон на исходном ПК:

```text
Пройдено: 134, провалено: 0
```

### 5.5. Перенос на другой ПК

Проект не привязан к `/home/zexxile`: пути строятся от `$HOME`, шаблоны используют
`__HOME__`/`@HOME@`. Достаточно скопировать каталог `pc-setup` (любым способом: `rsync -a`,
`tar -czf`, `scp`, git-архив, если положите проект в репозиторий):

```bash
tar -C ~/Projects -czf pc-setup.tar.gz pc-setup
# на новом ПК:
tar -C ~/Projects -xzf pc-setup.tar.gz
cd ~/Projects/pc-setup
./pc-setup doctor
./pc-setup install --dry-run
./pc-setup install
```

Каталог `inventory/` можно не переносить или перенести как справку. После копирования при
необходимости восстановите права: `chmod +x pc-setup tests/smoke.sh dotfiles/bin/*`.

---

## 6. Обработка ошибок

### 6.1. Уровни защиты

| Уровень | Механизм | Что происходит при ошибке |
|---|---|---|
| **Синтаксис/запуск** | `set -euo pipefail` в ядре | Неинициализированная переменная, ошибка в пайпе или команде верхнего уровня останавливают выполнение с ненулевым кодом. |
| **Загрузка рецептов** | `load_recipes`, `use_recipe`, `profile_get_ids` | Нет `RECIPE_TITLE`/`RECIPE_CATEGORY`/обязательных функций, синтаксически битый рецепт, неизвестный ID в профиле, недопустимое имя профиля, пустой профиль → сообщение в stderr и код 1. |
| **Аргументы CLI** | разбор опций и `case` | Неизвестная опция, отсутствие значения у `--profile`, неизвестная команда, лишние аргументы у `list`/`export`, одновременно ID и `--profile` → ошибка с кодом 1 (для неизвестной команды печатается справка в stderr). |
| **Проверка (`check`)** | `cmd_check` | Отсутствующие рецепты перечисляются, печатаются summary и команда установки; код возврата 1. |
| **Один рецепт** | подоболочка `( set -euo pipefail; use_recipe; recipe_install )` с захватом `rc=$?` | Ошибка любого шага (curl, tar, apt, snap, sudo, git, проверка наличия) останавливает **этот** рецепт; ядро печатает `✘ id — ошибка (код N)`, увеличивает `failed`, добавляет ID в `С ошибками:`, **продолжает** остальные рецепты, в конце возвращает 1. |
| **Все рецепты** | `cmd_install` | Итог: `установлено — A, уже было — B, ошибок — C` (или `в плане` в dry-run). Ненулевой код только если `failed > 0`; частично установленное остаётся установленным (транзакционного отката нет). |
| **sudo** | `ensure_sudo`, `sudo_run` | Без `sudo` или без tty и без кэша: `✘ нужен sudo, но он недоступен без терминала: sudo …`, подсказка `→ выполните вручную…`, возврат **3**. Это не роняет остальные рецепты, но рецепт считается ошибочным. В интерактивном терминале пароль спрашивается один раз. |
| **Сеть** | `download` | `curl -fL --retry 3 --retry-delay 2 --connect-timeout 20`; при HTTP ≥ 400, обрыве или ошибке записи — ненулевой код → `set -e` останавливает рецепт до следующих шагов. Скачанные части лежат в `TMP_DIR` и удаляются `trap`. |
| **Пакеты** | `apt_refresh`, `apt_install_packages`, `snap_install` | Ошибки `sudo_run`/`apt-get`/`snap` возвращаются вызывающему (`\|\| return $?`); `apt-get` запускается с `DEBIAN_FRONTEND=noninteractive`, чтобы не зависать на вопросах; ставятся только отсутствующие пакеты. |
| **Файлы и конфиги** | `write_file`, `copy_file`, `render_file`, `make_link`, `append_text` | `install -D`/`mkdir -p` создают каталоги; `append_text` перед изменением `~/.bashrc` делает резервную копию `*.pc-setup.<timestamp>.bak`. При ошибке записи рецепт падает, backup остаётся. |
| **Версии/статусы** | `recipe_check`, `recipe_version` | `recipe_check` вызывается в подоболочке с подавлением вывода; ошибки трактуются как «не установлен». `recipe_version` необязателен: если команда недоступна или JSON не читается, версия пустая, а не ошибка. |
| **Очистка** | `trap cleanup EXIT` | Удаляет `STATE_DIR` (включая скачанные архивы, zip, `.deb`, временные `.sources` и флаги) при любом завершении — успешном, ошибочном или по `Ctrl+C` (сигнал завершает shell → EXIT trap). |
| **Тесты** | `tests/smoke.sh` | 134 проверки, включая регрессию на «проглатывание» ошибки в рецепте; код возврата 1 при любом `FAIL`. |

### 6.2. Почему подоболочка рецепта не ставится в `if`

Распространённая ошибка в Bash: `if ( set -e; f ); then …`. В контексте условия `if`
Bash отключает действие `errexit` на всю подоболочку, поэтому `f` продолжает выполняться
после упавшей команды, а последняя успешная команда делает `rc=0`. В `pc-setup` это
исправлено явным `set +e; ( … ); rc=$?; set -e` (см. 3.2), а `tests/smoke.sh` проверяет
регрессию рецептом `zz-fail`.

Аналогично, в `profile_get_ids` ошибки не возвращаются через `$(...)` (иначе код возврата
теряется в подстановке): результат пишется во временный файл, а `return 1` выполняется в
текущем shell. В `apt_refresh`/`apt_install_packages`/`snap_install` код `sudo_run`
пробрасывается через `|| return $?`, чтобы ошибка не зависела от контекста вызова.

### 6.3. Поведение в неинтерактивном режиме

- `sudo_run` возвращает 3 → рецепт падает на первом системном шаге. Например, `snap install`
  без tty: `sudo_run` не доходит до `log_cmd`/`sudo`, а печатает `log_err` с точной командой
  (`нужен sudo, но он недоступен без терминала: sudo …`) и `log_hint` с предложением
  выполнить её вручную; ядро фиксирует ошибку с кодом 3.
- Пользовательские рецепты при этом выполняются, если они не зависят от системных. Например,
  `vscode-extensions` без установленного `code` вернёт ошибку «команда code не найдена —
  сначала установите рецепт snap-code» (код 1); `git-config` без `git` — «git не установлен —
  сначала выполните рецепт apt-dev-base».
- `pc-setup export` и `doctor` не требуют sudo; `export` устойчив к отсутствию `flatpak`/
  `snap` (секции просто будут пустыми благодаря `|| true`/`2>/dev/null`).

### 6.4. Ограничения обработки ошибок

- Нет транзакционного отката: если рецепт упал после части шагов (например, WebStorm
  распакован, но не создан ярлык), повторный запуск продолжит с проверок и доделает
  отсутствующее (идемпотентность), но автоматически удалить частичные файлы нельзя.
- Нет проверки контрольных сумм/подписей для прямых загрузок (JetBrains `.tar.gz`, `.deb`,
  zip расширения). Подписи есть только у APT-репозиториев KeySwitch и PPA fastfetch
  (средствами apt).
- `doctor` всегда возвращает 0, даже если чего-то не хватает: это информационный отчёт,
  а не gate для CI. Для автоматической проверки используйте `check` (код 1 при отсутствии
  рецептов) или разбор вывода `doctor`.
- В `doctor` сетевые проверки используют `curl -sI` (HEAD): отдельные зеркала могут не
  поддерживать HEAD; для используемых URL проверено, что они отвечают 200.
- `recipe_version` может выполнять внешние команды (например, `opencode --version`),
  которые способны оставить побочный эффект в своих логах; ошибки версии игнорируются.
- Рецепты выполняются последовательно; параллельного запуска и блокировок от одновременного
  запуска двух `pc-setup` нет.

---

## 7. Известные ограничения

### 7.1. Привязка к целевой системе

- Целевая платформа — **Ubuntu 26.04 LTS, x86_64, GNOME 50, Wayland**. В рецептах зашиты
  имена пакетов (`language-pack-ru`, `gnome-shell-extension-manager` и др.), snap-имена,
  PPA `ppa:zhangsongcui3371/fastfetch`, репозиторий KeySwitch и архитектура `amd64` в
  `keyswitch.sources`.
- URL и версии местами закреплены: WebStorm `2026.3.2`, EasyScreenCast `version_tag=79372`,
  rustup `--default-toolchain stable --profile minimal`. При выходе новых версий их нужно
  обновлять вручную (WebStorm — через `WEBSTORM_VERSION`/`WEBSTORM_TOP`).
- Kilo Desktop и Яндекс Музыка скачиваются по «latest/stable»-URL: конкретная версия не
  закреплена, поэтому со временем установится более новая сборка (и её поведение/зависимости
  могут измениться).
- Предполагается стандартная схема каталогов XDG (`~/.local/bin`, `~/.local/opt`,
  `~/.config`, `~/.local/share`, `~/.vscode/extensions`). Нестандартные `XDG_*` не
  учитываются.

### 7.2. Права и системные компоненты

- Системные рецепты требуют `sudo` и tty либо заранее настроенного `sudo -n`; без этого они
  только печатают команды. Автоматической эскалации прав нет.
- Игры, драйверы NVIDIA, ядро/HWE, загрузчик GRUB, flatpak и системные snap-компоненты
  (`cups`, `desktop-security-center`, `firmware-updater`, `hwctl` и др.) намеренно исключены
  (подробнее — в README). Утилита не ставит драйверы и не настраивает оборудование.
- `flatpak` не устанавливается и flatpak-приложения не поддерживаются рецептами.

### 7.3. Функциональные ограничения

- **Данные не переносятся:** профили браузеров, переписка, лицензии, ключи SSH/GPG, проекты,
  загрузки, настройки VS Code (`settings.json`) и WebStorm не входят в набор. Это установщик
  ПО и базовых настроек окружения, а не система резервного копирования.
- **Нет команды полного удаления/отката:** в README для каждого рецепта приведены ручные
  команды удаления; автоматического `uninstall` нет. `~/.bashrc` откатывается вручную
  (удалением блока `# >>> pc-setup >>> … # <<< pc-setup <<<` или из `.bak`).
- **Нет автообновления установленных вручную инструментов:** WebStorm, rustup-тулчейн,
  starship, opencode, расширения VS Code и GNOME обновляются повторным запуском рецепта после
  удаления старой версии (у WebStorm — сменой `WEBSTORM_VERSION`) либо своими командами.
- **`shell-config`:** управляемый блок добавляется в конец `~/.bashrc`; если вручную удалить
  строку внутри существующего блока, повторный запуск добавит **новый** блок, а не исправит
  старый. Дубликаты строк в разных блоках не удаляются. Скрипт не редактирует `~/.zshrc`,
  `~/.profile` (только читает его для проверки) и конфиги других shell.
- **`fastfetch-config`:** генерирует `config.jsonc` из шаблона и перезаписывает его; ручные
  правки конфига после установки будут потеряны при повторном запуске рецепта (проверка `cmp`
  увидит отличие и перезапишет файл).
- **`dotfiles-bin`:** копирует файлы и перезаписывает их при отличии от репозитория; проверка
  основана на `cmp`, поэтому локальные правки скриптов в `~/.local/bin` будут заменены
  версиями из `dotfiles/bin/`.
- **Пользовательские скрипты:** `toggle-app` зависит от `wmctrl` и X11/XWayland-окон;
  `toggle-screenshot` использует D-Bus `org.gnome.Shell.Eval`, который в новых GNOME может быть
  ограничен политикой Shell (запасной вариант — `gnome-screenshot -i`, если установлен).
  Горячие клавиши не настраиваются.
- **EasyScreenCast:** в Wayland расширение активируется только после выхода и повторного входа
  в сессию; `gnome-extensions enable` может вернуть ошибку до перезапуска — рецепт печатает
  предупреждение и продолжает.
- **WebStorm:** если `python3` отсутствует, рецепт не может сверить версию по
  `product-info.json`; обновление выбирает каталог по имени `WEBSTORM_TOP`. После обновления
  старые каталоги `~/.local/opt/WebStorm-*` не удаляются автоматически. Архив ~1,25 GiB,
  распаковка ~3,4 GiB; при нехватке места `tar` упадёт с ошибкой, временный архив будет удалён
  `trap`, но частично распакованный каталог останется — его нужно удалить вручную.
- **KeySwitch:** репозиторий сторонний (`olegius88.github.io/keyswitch/`), версия в нём может
  отличаться от исходной 0.88.0; для Wayland-правил ввода и автозапуска может потребоваться
  перезаход в сессию. Ключ и источник остаются в `/etc/apt`; при удалении пакета через
  `apt purge` они удаляются.
- **`export`:** снимок — текстовый, только для чтения человеком; утилита его не импортирует.
  Если корень проекта доступен только для чтения, путь по умолчанию не запишется — передайте
  другой файл аргументом. `export` вызывает `flatpak list`, `apt-mark`, `snap list`; при
  отсутствии команд соответствующие разделы пусты.
- **`--dry-run`:** проверки и `recipe_version` выполняются по-настоящему; если команда
  версии имеет побочные эффекты (лог), они возможны. Внутренний временный каталог
  `STATE_DIR` создаётся (это `/tmp`, не система). Dry-run не резервирует место и не проверяет
  доступность пакетов в репозиториях.
- **Кэш snap:** `snap_cache` заполняется один раз при старте; если в одном запуске один рецепт
  устанавливает snap, а другой проверяет его через `snap_installed`, кэш может быть устаревшим.
  Сейчас такие зависимости между рецептами отсутствуют (vscode-extensions проверяет `have code`
  напрямую), но при расширении это стоит учитывать.
- **Локализация/раскладка:** рецепт `apt-ru-locale` ставит пакеты, но не переключает язык
  интерфейса и раскладку в GNOME (это пользовательские настройки).
- **Сеть и URL:** доступность источников и формат ответов могут меняться без предупреждения;
  `doctor` проверяет 7 ключевых URL, но не все (например, PPA и GitHub Pages KeySwitch
  проверяются частично).
- **Однопоточность и скорость:** WebStorm скачивается и распаковывается последовательно;
  параллельная загрузка не реализована.

---

## 8. Инструкция по самостоятельному расширению

### 8.1. Добавить новый рецепт

1. **Создайте файл** `recipes/<id>.sh`, где `<id>` — латиница, цифры, дефис (например,
   `my-tool.sh`). ID — это имя файла без `.sh`, оно используется в командах и манифестах.
2. **Задайте обязательные метаданные** и функции по контракту:

   ```bash
   # my-tool — краткое описание и источник.
   RECIPE_TITLE="My Tool"
   RECIPE_CATEGORY="dev"            # browser|dev|media|desktop|cli|customize|system
   RECIPE_SUMMARY="Что делает утилита и откуда ставится"
   MYTOOL_URL="https://example.org/my-tool-1.2.3.tar.gz"

   recipe_check() {
     # 0 — уже установлено, 1 — нет. Ничего не менять!
     [ -x "$HOME/.local/bin/my-tool" ]
   }

   recipe_version() {
     # Необязательно. Печатает одну строку версии.
     first_line "$HOME/.local/bin/my-tool" --version
   }

   recipe_install() {
     # Только помощники из lib/common.sh — тогда dry-run работает сам.
     download "$MYTOOL_URL" "$TMP_DIR/my-tool.tar.gz"
     run mkdir -p "$HOME/.local/opt/my-tool"
     run tar -xzf "$TMP_DIR/my-tool.tar.gz" -C "$HOME/.local/opt/my-tool"
     make_link "$HOME/.local/opt/my-tool/my-tool" "$HOME/.local/bin/my-tool"
   }
   ```

   Правила:
   - не выполнять действий при `source` файла (только определения и присваивания);
   - проверка `recipe_check` должна быть быстрой и без побочных эффектов;
   - `recipe_install` должна быть идемпотентной (повторный запуск не ломает систему) и
     использовать только помощники (`run`, `sudo_run`, `download`, `write_file`, …);
   - не вызывать `exit` внутри рецепта — возвращайте статус (`return 1`) или дайте упасть
     команде, чтобы ядро обработало ошибку;
   - не использовать `cd` в рецепте (якорь путей — `$ROOT` и `$HOME`); локальные переменные —
     через `local`;
   - для системных пакетов: `apt_install_packages пакет…` или
     `apt_refresh` + `sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y …`;
     для snap — `snap_install имя [--classic]`;
   - для файлов из репозитория — `copy_file "$ROOT/dotfiles/…" …`, для шаблонов —
     `render_file …` (плейсхолдеры `__HOME__` и `@HOME@`).

3. **Добавьте ID в манифесты:** как минимум в `manifests/full.txt`; при необходимости — в
   `dev.txt`, `media.txt`, `desktop.txt`, `browser.txt`, `customize.txt`. Порядок строк
   профиля = порядок установки; неизвестный ID в манифесте — ошибка.
4. **Проверьте:**
   ```bash
   bash -n recipes/my-tool.sh
   ./pc-setup list
   ./pc-setup --dry-run install my-tool
   ./pc-setup install --dry-run --profile full
   ./tests/smoke.sh
   ```
   `list` должен показать новый рецепт с `✘` (или `✔`, если он уже установлен), `dry-run`
   — только печатать команды, smoke-тест — пройти все проверки (он автоматически проверит,
   что ID из `full.txt` существует и что файл рецепта есть в `full.txt`).
5. **Обновите документацию:** добавьте строку в таблицу рецептов README, раздел об утилите
   (что это, как ставится, где данные, как удалить) и, если меняется архитектура/состав
   профилей, — в этот файл. При добавлении/удалении рецептов обновите ожидаемые числа
   (24 рецепта) в README и `docs/ARCHITECTURE.md`, а при необходимости — число проверок
   smoke-теста.

### 8.2. Готовые шаблоны для типовых случаев

**A. Snap-пакет:**

```bash
RECIPE_TITLE="Foo"
RECIPE_CATEGORY="desktop"
RECIPE_SUMMARY="Foo из snap"
recipe_check() { snap_installed foo; }
recipe_version() { snap_version foo; }
recipe_install() { snap_install foo; }          # или: snap_install foo --classic
```

**B. Группа APT-пакетов:**

```bash
RECIPE_TITLE="Foo и Bar (apt)"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="foo и bar из репозиториев Ubuntu"
RECIPE_PACKAGES=(foo bar)
recipe_check() { apt_all_installed "${RECIPE_PACKAGES[@]}"; }
recipe_version() { printf '%s/%s пакетов\n' "$(apt_count_installed "${RECIPE_PACKAGES[@]}")" "${#RECIPE_PACKAGES[@]}"; }
recipe_install() { apt_install_packages "${RECIPE_PACKAGES[@]}"; }
```

**C. Свой `.deb` по постоянному URL:**

```bash
RECIPE_TITLE="Foo Desktop"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="Foo Desktop из официального .deb"
FOO_URL="https://example.org/foo-latest.amd64.deb"
recipe_check() { dpkg_installed foo-desktop; }
recipe_version() { dpkg_version foo-desktop; }
recipe_install() {
  download "$FOO_URL" "$TMP_DIR/foo.deb" || return $?
  apt_refresh || return $?
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y "$TMP_DIR/foo.deb" || return $?
}
```

**D. Пользовательский бинарник в `~/.local/bin`:**

```bash
recipe_check() { [ -x "$HOME/.local/bin/foo" ]; }
recipe_version() { first_line "$HOME/.local/bin/foo" --version; }
recipe_install() {
  download "https://example.org/foo-linux-amd64" "$TMP_DIR/foo"
  run install -D -m 0755 "$TMP_DIR/foo" "$HOME/.local/bin/foo"
}
```

**E. Файл из `dotfiles/`:**

```bash
recipe_check() { cmp -s "$ROOT/dotfiles/foo.conf" "$HOME/.config/foo/foo.conf"; }
recipe_install() {
  copy_file "$ROOT/dotfiles/foo.conf" "$HOME/.config/foo/foo.conf" 0644
}
```

### 8.3. Добавить профиль

Создайте `manifests/<имя>.txt` (имя — `[a-zA-Z0-9_-]+`), по одному ID в строке, комментарии
через `#`:

```text
# Мой профиль для ноутбука
snap-chromium
apt-dev-base
webstorm
```

Проверьте: `./pc-setup list --profile <имя>`, `./pc-setup install --dry-run --profile <имя>`.
Обновите таблицу профилей в README.

### 8.4. Изменить существующий рецепт

- **Версия/URL:** меняйте константы в начале файла (`WEBSTORM_VERSION`, `EASYSCREENCAST_TAG`,
  `WEBSTORM_TOP`, списки `VSCODE_EXTENSIONS`). Для WebStorm при смене версии `recipe_check`
  сверит `product-info.json`; после установки старого каталога в `~/.local/opt` удалите
  старый вручную.
- **Список пакетов:** правьте массив `RECIPE_PACKAGES` — `recipe_check`, `recipe_version` и
  `recipe_install` подхватят его автоматически.
- **Новый скрипт в `~/.local/bin`:** положите файл в `dotfiles/bin/` (0755), добавьте имя в
  `BIN_SCRIPTS` в `recipes/dotfiles-bin.sh` и опишите в README.
- **Новый фрагмент в `~/.bashrc`:** добавьте ключ в `shell_snippet_needed` (условие поиска),
  блок формирования `block` и список проверки в `recipe_check`/`recipe_install`.
  Не забывайте про `command -v`/`$- == *i*`, чтобы не ломать неинтерактивные shell.
- **Новый шаблон:** положите в `dotfiles/` с плейсхолдерами `__HOME__`/`@HOME@` и используйте
  `render_file`; обычные файлы — `copy_file`.
- **Версии/проверки:** `recipe_check` должна возвращать 0 только если установлено всё, что
  нужно рецепту; иначе `install` пропустит недоделанную установку.

### 8.5. Проверка расширения перед коммитом/передачей

1. `bash -n` всех изменённых файлов.
2. `./tests/smoke.sh` — 134+ проверок, без `FAIL`.
3. `./pc-setup --dry-run install --profile full` — просмотреть план на реальном `$HOME`.
4. `HOME=$(mktemp -d) ./pc-setup --dry-run install --profile full` — убедиться, что план
   для «чистого» HOME корректен и в подставном HOME ничего не создано.
5. Для пользовательского рецепта — реальная установка в подставной `HOME`:
   ```bash
   F=$(mktemp -d)
   HOME="$F" ./pc-setup install <id>
   HOME="$F" ./pc-setup check <id>
   rm -rf "$F"
   ```
   Для системного рецепта без sudo проверьте, что он печатает команды и возвращает 3,
   не ломая остальные.
6. Обновите README/ARCHITECTURE и таблицу рецептов.
