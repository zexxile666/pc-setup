# EasyScreenCast — расширение GNOME Shell (extensions.gnome.org, pk 690).
# version_tag=79372 — это версия 60 для GNOME 50/51 (Ubuntu 26.04).
RECIPE_TITLE="EasyScreenCast (GNOME Shell)"
RECIPE_CATEGORY="desktop"
RECIPE_SUMMARY="Расширение GNOME для записи экрана: звук, веб-камера, качество и форматы (extensions.gnome.org)"
EASYSCREENCAST_UUID="EasyScreenCast@iacopodeenosee.gmail.com"
EASYSCREENCAST_TAG="${EASYSCREENCAST_TAG:-79372}"
EASYSCREENCAST_ZIP_URL="https://extensions.gnome.org/download-extension/${EASYSCREENCAST_UUID}.shell-extension.zip?version_tag=${EASYSCREENCAST_TAG}"
EASYSCREENCAST_DIR="$HOME/.local/share/gnome-shell/extensions/$EASYSCREENCAST_UUID"

recipe_check() { [ -f "$EASYSCREENCAST_DIR/metadata.json" ]; }
recipe_version() {
  if [ -f "$EASYSCREENCAST_DIR/metadata.json" ] && have python3; then
    python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print("v%s" % d.get("version","?"))' "$EASYSCREENCAST_DIR/metadata.json" 2>/dev/null || true
  fi
}
recipe_install() {
  download "$EASYSCREENCAST_ZIP_URL" "$TMP_DIR/easyscreencast.zip"
  if have gnome-extensions; then
    run gnome-extensions install --force "$TMP_DIR/easyscreencast.zip"
  else
    run mkdir -p "$EASYSCREENCAST_DIR"
    run unzip -oq "$TMP_DIR/easyscreencast.zip" -d "$EASYSCREENCAST_DIR"
  fi
  if have glib-compile-schemas; then
    run glib-compile-schemas "$EASYSCREENCAST_DIR/schemas" || true
  fi
  if have gnome-extensions; then
    run gnome-extensions enable "$EASYSCREENCAST_UUID" || log_warn "не удалось включить сразу — перезайдите в сессию и выполните: gnome-extensions enable $EASYSCREENCAST_UUID"
  fi
  log_hint "в Wayland расширение подхватится после выхода из сессии и повторного входа"
}
