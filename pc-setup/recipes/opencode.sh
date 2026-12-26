# OpenCode — CLI-агент. Официальный установщик v2 кладёт бинарник и обёртку opencode2
# в ~/.opencode/bin; PATH добавляется рецептом shell-config (--no-modify-path).
RECIPE_TITLE="OpenCode"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="CLI-агент OpenCode: официальный установщик ~/.opencode/bin, PATH через shell-config"

recipe_check() { [ -x "$HOME/.opencode/bin/opencode" ] || have opencode; }
recipe_version() {
  if [ -x "$HOME/.opencode/bin/opencode" ]; then
    first_line "$HOME/.opencode/bin/opencode" --version
  else
    first_line opencode --version
  fi
}
recipe_install() {
  download "https://opencode.ai/v2/install" "$TMP_DIR/opencode-install.sh"
  run bash "$TMP_DIR/opencode-install.sh" --no-modify-path
}
