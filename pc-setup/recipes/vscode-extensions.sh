# Расширения VS Code из текущего профиля. Ставятся CLI-командой code (snap code).
# Snap-версия VS Code хранит расширения в ~/.vscode/extensions.
RECIPE_TITLE="Расширения VS Code"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="6 расширений из профиля VS Code: Prettier, Live Server, иконки, сниппеты, скобки"
VSCODE_EXTENSIONS=(
  akamud.vscode-javascript-snippet-pack
  bracketpaircolordlw.bracket-pair-color-dlw
  esbenp.prettier-vscode
  ms-vscode.live-server
  pkief.material-icon-theme
  ritwickdey.liveserver
)
VSCODE_EXT_DIR="${VSCODE_EXT_DIR:-$HOME/.vscode/extensions}"

vscode_ext_installed() { compgen -G "$VSCODE_EXT_DIR/$1-*" >/dev/null; }

recipe_check() {
  local ext
  for ext in "${VSCODE_EXTENSIONS[@]}"; do vscode_ext_installed "$ext" || return 1; done
  return 0
}

recipe_version() {
  local ext n=0
  for ext in "${VSCODE_EXTENSIONS[@]}"; do if vscode_ext_installed "$ext"; then n=$((n + 1)); fi; done
  printf '%s/%s расширений\n' "$n" "${#VSCODE_EXTENSIONS[@]}"
}

recipe_install() {
  local ext missing=()
  if ! have code && (( ! DRY_RUN )); then
    log_err "команда code не найдена — сначала установите рецепт snap-code"
    return 1
  fi
  for ext in "${VSCODE_EXTENSIONS[@]}"; do vscode_ext_installed "$ext" || missing+=("$ext"); done
  if (( ${#missing[@]} == 0 )); then log_ok "все расширения уже установлены"; return 0; fi
  for ext in "${missing[@]}"; do
    run code --install-extension "$ext" --force
  done
}
