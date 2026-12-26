# Пользовательские скрипты из ~/.local/bin, лежат в репозитории в dotfiles/bin.
RECIPE_TITLE="Пользовательские скрипты"
RECIPE_CATEGORY="customize"
RECIPE_SUMMARY="toggle-app, toggle-screenshot, vscode-fastfetch, zexxile-banner → ~/.local/bin"
BIN_SCRIPTS=(toggle-app toggle-screenshot vscode-fastfetch zexxile-banner)

recipe_check() {
  local s
  for s in "${BIN_SCRIPTS[@]}"; do
    [ -x "$HOME/.local/bin/$s" ] || return 1
    cmp -s "$ROOT/dotfiles/bin/$s" "$HOME/.local/bin/$s" || return 1
  done
  return 0
}
recipe_install() {
  local s
  for s in "${BIN_SCRIPTS[@]}"; do
    copy_file "$ROOT/dotfiles/bin/$s" "$HOME/.local/bin/$s" 0755
  done
}
