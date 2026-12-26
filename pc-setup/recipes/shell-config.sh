# Настройка ~/.bashrc: PATH для ~/.local/bin и ~/.opencode/bin, cargo env, starship, fastfetch.
# Рецепт идемпотентен: добавляет только те строки, которых ещё нет в ~/.bashrc / ~/.profile,
# и только в управляемом блоке # >>> pc-setup >>> ... # <<< pc-setup <<<.
RECIPE_TITLE="Настройка shell (~/.bashrc)"
RECIPE_CATEGORY="customize"
RECIPE_SUMMARY="PATH (~/.local/bin, ~/.opencode/bin), cargo env, starship init, fastfetch при старте shell"

shell_snippet_needed() {
  local files=("$HOME/.bashrc" "$HOME/.profile")
  case "$1" in
    local-bin)
      if grep -qsE '/\.local/bin' "${files[@]}"; then return 1; else return 0; fi ;;
    opencode)
      if grep -qs '\.opencode/bin' "${files[@]}"; then return 1; else return 0; fi ;;
    cargo-env)
      if grep -qs 'cargo/env' "${files[@]}"; then return 1; else return 0; fi ;;
    starship)
      if grep -qs 'starship init bash' "${files[@]}"; then return 1; else return 0; fi ;;
    fastfetch)
      if grep -qsE 'command -v fastfetch|^[[:space:]]*fastfetch([[:space:]]|$)' "$HOME/.bashrc"; then return 1; else return 0; fi ;;
    *) return 1 ;;
  esac
}

recipe_check() {
  local k
  for k in local-bin opencode cargo-env starship fastfetch; do
    if shell_snippet_needed "$k"; then return 1; fi
  done
  return 0
}

recipe_install() {
  local block="" added=()
  if shell_snippet_needed local-bin; then
    added+=("local-bin")
    block+=$'# ~/.local/bin в PATH\ncase ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac\n'
  fi
  if shell_snippet_needed opencode; then
    added+=("opencode")
    block+=$'# OpenCode CLI\ncase ":$PATH:" in *":$HOME/.opencode/bin:"*) ;; *) export PATH="$HOME/.opencode/bin:$PATH" ;; esac\n'
  fi
  if shell_snippet_needed cargo-env; then
    added+=("cargo-env")
    block+=$'# Rust (rustup)\n[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"\n'
  fi
  if shell_snippet_needed starship; then
    added+=("starship")
    block+=$'# Приглашение Starship\nif command -v starship >/dev/null 2>&1; then eval "$(starship init bash)"; fi\n'
  fi
  if shell_snippet_needed fastfetch; then
    added+=("fastfetch")
    block+=$'# fastfetch при запуске интерактивного shell\nif [[ $- == *i* ]] && command -v fastfetch >/dev/null 2>&1; then fastfetch; fi\n'
  fi
  if (( ${#added[@]} == 0 )); then
    log_ok "все нужные строки уже есть в ~/.bashrc / ~/.profile"
    return 0
  fi
  log_info "добавляю в ~/.bashrc: ${added[*]}"
  local full
  full=$'\n# >>> pc-setup >>>\n# Управляемый блок pc-setup; правьте рецепт shell-config, а не этот блок.\n'"$block"$'# <<< pc-setup <<<\n'
  append_text "$HOME/.bashrc" "$full"
  log_hint "откройте новый терминал или выполните: source ~/.bashrc"
}
