# shellcheck shell=bash
# Общие функции pc-setup. Подключается из pc-setup, где уже определены
# ROOT, STATE_DIR, TMP_DIR и (возможно) DRY_RUN.

DRY_RUN="${DRY_RUN:-0}"
STATE_DIR="${STATE_DIR:-}"
TMP_DIR="${TMP_DIR:-}"

# ---------- цвета и вывод ----------

if [ -n "${NO_COLOR:-}" ] || [ ! -t 1 ] || [ "${TERM:-dumb}" = "dumb" ]; then
  C_RESET=""; C_BOLD=""; C_DIM=""; C_RED=""; C_GREEN=""; C_YELLOW=""; C_BLUE=""; C_CYAN=""
else
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'; C_CYAN=$'\033[36m'
fi

log_info() { printf '%s\n' "${C_DIM}  · $*${C_RESET}"; }
log_ok()   { printf '%s\n' "${C_GREEN}  ✔ $*${C_RESET}"; }
log_warn() { printf '%s\n' "${C_YELLOW}  ! $*${C_RESET}" >&2; }
log_err()  { printf '%s\n' "${C_RED}  ✘ $*${C_RESET}" >&2; }
log_hint() { printf '%s\n' "${C_CYAN}  → $*${C_RESET}" >&2; }
log_plan() { printf '%s\n' "${C_DIM}    [dry-run] + $*${C_RESET}"; }
log_cmd()  { printf '%s\n' "${C_BLUE}    + $*${C_RESET}"; }

die() { log_err "$*"; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

# Первая строка вывода команды (например, версии); ошибки игнорируются.
first_line() { "$@" 2>/dev/null | sed -n '1p' || true; }

# Команда в виде строки с безопасным экранированием аргументов.
fmt_cmd() {
  local out="" a
  for a in "$@"; do out+="$(printf '%q' "$a") "; done
  printf '%s' "${out% }"
}

# ---------- выполнение команд с поддержкой --dry-run ----------

run() {
  if (( DRY_RUN )); then log_plan "$(fmt_cmd "$@")"; return 0; fi
  log_cmd "$(fmt_cmd "$@")"
  "$@"
}

# Нужна для пайпов и перенаправлений: run_sh '...'
run_sh() {
  local cmd="$1"
  if (( DRY_RUN )); then log_plan "$cmd"; return 0; fi
  log_cmd "$cmd"
  bash -c "$cmd"
}

download() {
  local url="$1" dest="$2" opts=()
  if (( DRY_RUN )); then
    log_plan "curl -fL --retry 3 -o $dest $url"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  log_cmd "curl -fL --retry 3 -o $dest $url"
  opts=(-fL --retry 3 --retry-delay 2 --connect-timeout 20)
  if [ -t 2 ]; then opts+=(-#); else opts+=(-sS); fi
  curl "${opts[@]}" -o "$dest" "$url"
}

# ---------- sudo ----------
# Секрет sudo спрашивается один раз, только если есть терминал.
# В неинтерактивной сессии (агент, CI) системный шаг печатает команду
# для ручного запуска и возвращает код 3, не роняя остальные рецепты.

SUDO_STATE=""
ensure_sudo() {
  case "$SUDO_STATE" in
    yes) return 0 ;;
    no)  return 1 ;;
  esac
  if ! have sudo; then SUDO_STATE=no; return 1; fi
  if sudo -n true 2>/dev/null; then SUDO_STATE=yes; return 0; fi
  if [ -t 0 ]; then
    log_warn "для системных шагов нужен пароль sudo (спросит один раз)"
    if sudo -v; then SUDO_STATE=yes; return 0; fi
  fi
  SUDO_STATE=no
  return 1
}

sudo_run() {
  local cmd
  cmd="$(fmt_cmd "$@")"
  if (( DRY_RUN )); then log_plan "sudo $cmd"; return 0; fi
  if ! ensure_sudo; then
    log_err "нужен sudo, но он недоступен без терминала: sudo $cmd"
    log_hint "выполните вручную в терминале: sudo $cmd"
    return 3
  fi
  log_cmd "sudo $cmd"
  sudo "$@"
}

# ---------- пакеты: dpkg / apt / snap ----------

dpkg_installed() {
  local status
  status="$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)"
  [ "$status" = "install ok installed" ]
}

dpkg_version() { dpkg-query -W -f='${Version}' "$1" 2>/dev/null || true; }

apt_all_installed() {
  local p
  for p in "$@"; do dpkg_installed "$p" || return 1; done
  return 0
}

apt_count_installed() {
  local p n=0
  for p in "$@"; do if dpkg_installed "$p"; then n=$((n + 1)); fi; done
  printf '%s' "$n"
}

apt_refresh() {
  if [ -f "$STATE_DIR/apt-refreshed" ]; then return 0; fi
  if (( DRY_RUN )); then
    sudo_run env DEBIAN_FRONTEND=noninteractive apt-get update || return $?
    touch "$STATE_DIR/apt-refreshed"   # только флаг в STATE_DIR, не система
    return 0
  fi
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get update || return $?
  touch "$STATE_DIR/apt-refreshed"
  log_ok "списки пакетов APT обновлены"
}

apt_install_packages() {
  local missing=() p
  for p in "$@"; do
    if dpkg_installed "$p"; then :; else missing+=("$p"); fi
  done
  if (( ${#missing[@]} == 0 )); then log_ok "все пакеты уже установлены: $*"; return 0; fi
  log_info "не хватает пакетов: ${missing[*]}"
  apt_refresh || return $?
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}" || return $?
}

SNAP_LIST_CACHE=""
snap_cache() {
  if [ -z "$SNAP_LIST_CACHE" ]; then
    SNAP_LIST_CACHE="$(snap list 2>/dev/null || true)"
  fi
}

snap_installed() {
  have snap || return 1
  snap_cache
  awk -v n="$1" 'NR>1 && $1==n {found=1} END {exit !found}' <<<"$SNAP_LIST_CACHE"
}

snap_version() {
  have snap || return 0
  snap_cache
  awk -v n="$1" 'NR>1 && $1==n {print $2}' <<<"$SNAP_LIST_CACHE"
}

snap_install() {
  local name="$1"
  shift
  if snap_installed "$name"; then log_ok "snap «$name» уже установлен"; return 0; fi
  sudo_run snap install "$name" "$@" || return $?
}

# ---------- файлы ----------

# write_file PATH [MODE] — читает содержимое из stdin, в dry-run его вычитывает.
write_file() {
  local path="$1" mode="${2:-0644}"
  if (( DRY_RUN )); then
    cat >/dev/null
    log_plan "записать $path (chmod $mode)"
    return 0
  fi
  mkdir -p "$(dirname "$path")"
  cat >"$path"
  chmod "$mode" "$path"
  log_ok "записан $path"
}

copy_file() {
  local src="$1" dest="$2" mode="${3:-0644}"
  if (( DRY_RUN )); then log_plan "install -D -m $mode ${src#"$ROOT"/} $dest"; return 0; fi
  install -D -m "$mode" "$src" "$dest"
  log_ok "скопирован ${src#"$ROOT"/} → $dest"
}

# render_file SRC DEST [MODE] — подставляет $HOME вместо __HOME__ и @HOME@.
render_file() {
  local src="$1" dest="$2" mode="${3:-0644}"
  if (( DRY_RUN )); then log_plan "сгенерировать $dest из ${src#"$ROOT"/} (подставить \$HOME)"; return 0; fi
  mkdir -p "$(dirname "$dest")"
  sed -e "s#__HOME__#$HOME#g" -e "s#@HOME@#$HOME#g" "$src" >"$dest"
  chmod "$mode" "$dest"
  log_ok "создан $dest"
}

make_link() {
  local target="$1" link="$2"
  if (( DRY_RUN )); then log_plan "ln -sfn $target $link"; return 0; fi
  mkdir -p "$(dirname "$link")"
  ln -sfn "$target" "$link"
  log_ok "ссылка $link → $target"
}

backup_file() {
  local file="$1" bak
  if [ ! -e "$file" ]; then return 0; fi
  bak="${file}.pc-setup.$(date +%Y%m%d-%H%M%S).bak"
  if (( DRY_RUN )); then log_plan "cp -a $file $bak"; return 0; fi
  cp -a "$file" "$bak"
  log_info "резервная копия: $bak"
}

# append_text FILE TEXT — добавляет TEXT в конец файла, сделав резервную копию.
append_text() {
  local file="$1" text="$2"
  if (( DRY_RUN )); then
    if [ -e "$file" ]; then log_plan "cp -a $file ${file}.pc-setup.<timestamp>.bak"; fi
    log_plan "дописать управляемый блок в $file"
    return 0
  fi
  if [ -e "$file" ]; then backup_file "$file"; fi
  mkdir -p "$(dirname "$file")"
  printf '%s\n' "$text" >>"$file"
  log_ok "обновлён $file"
}
