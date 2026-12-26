# WebStorm — установка без sudo: архив с download.jetbrains.com распаковывается
# в ~/.local/opt/WebStorm-<build>, затем создаются symlink, иконка и .desktop-файл.
# При смене версии поправьте WEBSTORM_VERSION (и, при необходимости, WEBSTORM_TOP —
# имя каталога внутри архива; если оно задано неверно, рецепт найдёт распакованный каталог сам).
RECIPE_TITLE="WebStorm"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="IDE JetBrains для JS/TS: архив с сайта JetBrains в ~/.local/opt, ярлык и CLI без sudo"
WEBSTORM_VERSION="${WEBSTORM_VERSION:-2026.3.2}"
WEBSTORM_TOP="${WEBSTORM_TOP:-WebStorm-263.9005.87}"
WB_ROOT="$HOME/.local/opt"
WB_LINK="$WB_ROOT/webstorm"

wb_version_of() {
  local dir="$1"
  if [ -r "$dir/product-info.json" ] && have python3; then
    python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("version",""))' "$dir/product-info.json" 2>/dev/null || true
  fi
}

# Подходит ли каталог под нужную версию:
# - точное имя WEBSTORM_TOP (версия из product-info.json должна совпадать, если есть python3);
# - либо любое имя WebStorm-* с version == WEBSTORM_VERSION в product-info.json.
wb_dir_matches() {
  local dir="$1" v
  [ -x "$dir/bin/webstorm" ] || return 1
  if [ "$(basename "$dir")" = "$WEBSTORM_TOP" ]; then
    if have python3 && [ -r "$dir/product-info.json" ]; then
      [ "$(wb_version_of "$dir")" = "$WEBSTORM_VERSION" ] || return 1
    fi
    return 0
  fi
  if have python3 && [ -r "$dir/product-info.json" ]; then
    v="$(wb_version_of "$dir")"
    [ "$v" = "$WEBSTORM_VERSION" ]
    return
  fi
  return 1
}

# Найти уже распакованный каталог нужной версии; если не найден —
# вернуть ожидаемый путь (в него распакуется архив). Если каталог с именем
# WEBSTORM_TOP уже занят другой версией (сценарий обновления и dry-run) —
# вернуть путь-заглушку с новой версией, чтобы не ссылаться на старый каталог.
wb_target_dir() {
  local d
  for d in "$WB_ROOT"/WebStorm-*; do
    wb_dir_matches "$d" && { printf '%s\n' "$d"; return 0; }
  done
  if [ -e "$WB_ROOT/$WEBSTORM_TOP" ]; then
    printf '%s\n' "$WB_ROOT/WebStorm-${WEBSTORM_VERSION}"
  else
    printf '%s\n' "$WB_ROOT/$WEBSTORM_TOP"
  fi
}

recipe_check() {
  [ -x "$WB_LINK/bin/webstorm" ] && [ -e "$HOME/.local/bin/webstorm" ] \
    && [ -f "$HOME/.local/share/applications/webstorm.desktop" ] \
    && [ -f "$HOME/.local/share/icons/hicolor/scalable/apps/webstorm.svg" ] || return 1
  # Если в рецепте поменяли WEBSTORM_VERSION, старая установка не считается
  # актуальной: рецепт скачает и распакует новую версию и переключит симлинк.
  if have python3 && [ -r "$WB_LINK/product-info.json" ]; then
    [ "$(wb_version_of "$WB_LINK")" = "$WEBSTORM_VERSION" ] || return 1
  fi
  return 0
}

recipe_version() {
  wb_version_of "$WB_LINK"
}

recipe_install() {
  local target archive
  target="$(wb_target_dir)"
  archive="$TMP_DIR/WebStorm-${WEBSTORM_VERSION}.tar.gz"
  if ! wb_dir_matches "$target"; then
    download "https://download.jetbrains.com/webstorm/WebStorm-${WEBSTORM_VERSION}.tar.gz" "$archive"
    run mkdir -p "$WB_ROOT"
    run tar -xzf "$archive" -C "$WB_ROOT"
    if (( ! DRY_RUN )); then
      target="$(wb_target_dir)"
      if ! wb_dir_matches "$target"; then
        log_err "после распаковки не найден WebStorm версии $WEBSTORM_VERSION — проверьте WEBSTORM_TOP и имя каталога в архиве"
        return 1
      fi
    fi
  else
    log_ok "WebStorm уже распакован: $target"
  fi
  make_link "$target" "$WB_LINK"
  make_link "$WB_LINK/bin/webstorm" "$HOME/.local/bin/webstorm"
  if [ -f "$target/bin/webstorm.svg" ] || (( DRY_RUN )); then
    copy_file "$target/bin/webstorm.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/webstorm.svg" 0644
  else
    log_warn "в архиве нет bin/webstorm.svg — иконка не скопирована"
  fi
  render_file "$ROOT/dotfiles/webstorm.desktop.in" "$HOME/.local/share/applications/webstorm.desktop" 0644
  if have update-desktop-database; then run update-desktop-database "$HOME/.local/share/applications"; fi
  if have gtk-update-icon-cache; then run gtk-update-icon-cache -q -t "$HOME/.local/share/icons/hicolor" || true; fi
}
