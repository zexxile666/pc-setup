# Конфиг fastfetch из dotfiles/fastfetch: config.jsonc (плейсхолдер __HOME__)
# и логотип vscode.png, который fastfetch рисует через chafa.
RECIPE_TITLE="Конфиг fastfetch"
RECIPE_CATEGORY="customize"
RECIPE_SUMMARY="~/.config/fastfetch/config.jsonc + vscode.png (логотип через chafa, вывод как на исходном ПК)"
FF_DIR="$HOME/.config/fastfetch"

recipe_check() {
  [ -f "$FF_DIR/config.jsonc" ] && [ -f "$FF_DIR/vscode.png" ] || return 1
  cmp -s "$ROOT/dotfiles/fastfetch/vscode.png" "$FF_DIR/vscode.png" || return 1
  diff -q <(sed -e "s#__HOME__#$HOME#g" "$ROOT/dotfiles/fastfetch/config.jsonc") "$FF_DIR/config.jsonc" >/dev/null
}
recipe_install() {
  render_file "$ROOT/dotfiles/fastfetch/config.jsonc" "$FF_DIR/config.jsonc" 0644
  copy_file "$ROOT/dotfiles/fastfetch/vscode.png" "$FF_DIR/vscode.png" 0644
}
