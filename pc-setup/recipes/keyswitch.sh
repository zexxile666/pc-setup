# KeySwitch — автокоррекция раскладки EN/RU. Ставится из собственного APT-репозитория
# проекта: ключ в /etc/apt/keyrings, источник в /etc/apt/sources.list.d.
RECIPE_TITLE="KeySwitch"
RECIPE_CATEGORY="system"
RECIPE_SUMMARY="Автоматическая коррекция раскладки EN↔RU (X11 и Wayland); свой APT-репозиторий"
KEYRING="/etc/apt/keyrings/keyswitch-archive-keyring.asc"
SOURCES="/etc/apt/sources.list.d/keyswitch.sources"
KEY_URL="https://olegius88.github.io/keyswitch/keyswitch-archive-keyring.asc"

recipe_check() { dpkg_installed keyswitch; }
recipe_version() { dpkg_version keyswitch; }
recipe_install() {
  if [ ! -s "$KEYRING" ]; then
    download "$KEY_URL" "$TMP_DIR/keyswitch-archive-keyring.asc"
    sudo_run install -d -m 0755 /etc/apt/keyrings
    sudo_run install -m 0644 "$TMP_DIR/keyswitch-archive-keyring.asc" "$KEYRING"
  else
    log_ok "ключ репозитория уже на месте: $KEYRING"
  fi
  if [ ! -f "$SOURCES" ]; then
    write_file "$TMP_DIR/keyswitch.sources" 0644 <<'EOF'
Types: deb
URIs: https://olegius88.github.io/keyswitch/
Suites: stable
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/keyswitch-archive-keyring.asc
EOF
    sudo_run install -m 0644 "$TMP_DIR/keyswitch.sources" "$SOURCES"
  else
    log_ok "источник APT уже подключён: $SOURCES"
  fi
  apt_refresh
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y keyswitch
}
