# Rust через rustup: официальный скрипт sh.rustup.rs, toolchain stable, профиль minimal
# (rustc, cargo, rust-std — как было на исходном ПК), установка в ~/.cargo и ~/.rustup.
RECIPE_TITLE="Rust (rustup)"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="rustup + stable toolchain (профиль minimal) в ~/.cargo и ~/.rustup"

recipe_check() { [ -x "$HOME/.cargo/bin/rustup" ] && [ -x "$HOME/.cargo/bin/cargo" ] && [ -x "$HOME/.cargo/bin/rustc" ]; }
recipe_version() { first_line "$HOME/.cargo/bin/rustup" --version; }
recipe_install() {
  download "https://sh.rustup.rs" "$TMP_DIR/rustup-init.sh"
  run sh "$TMP_DIR/rustup-init.sh" -y --default-toolchain stable --profile minimal --no-modify-path
}
