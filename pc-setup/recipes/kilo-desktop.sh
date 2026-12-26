# Kilo Desktop — Electron-приложение Kilo (Anaconda). .deb лежит на официальном
# сервере автообновления autoupdate.desktop.anaconda.com.
RECIPE_TITLE="Kilo Desktop"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="Десктоп-приложение Kilo (Electron) из официального .deb"
KILO_URL="https://autoupdate.desktop.anaconda.com/kilo-desktop/latest/latest/linux/x64/kilo-desktop.deb"

recipe_check() { dpkg_installed kilo-desktop; }
recipe_version() { dpkg_version kilo-desktop; }
recipe_install() {
  download "$KILO_URL" "$TMP_DIR/kilo-desktop.deb"
  apt_refresh
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y "$TMP_DIR/kilo-desktop.deb"
}
