# Starship — кросс-шелловое приглашение. Официальный скрипт starship.rs/install.sh,
# бинарник кладётся в ~/.local/bin (на исходном ПК стоит в /usr/local/bin).
RECIPE_TITLE="Starship"
RECIPE_CATEGORY="cli"
RECIPE_SUMMARY="Приглашение командной строки Starship (официальный установщик, ~/.local/bin)"

recipe_check() { have starship; }
recipe_version() { first_line starship --version; }
recipe_install() {
  download "https://starship.rs/install.sh" "$TMP_DIR/starship-install.sh"
  run sh "$TMP_DIR/starship-install.sh" -y -b "$HOME/.local/bin"
}
