# fastfetch из PPA zhangsongcui3371/fastfetch (в репозиториях Ubuntu версия новее).
RECIPE_TITLE="fastfetch (PPA)"
RECIPE_CATEGORY="cli"
RECIPE_SUMMARY="Информация о системе при старте shell; установка из PPA zhangsongcui3371/fastfetch"
PPA_LINE="zhangsongcui3371/fastfetch"

recipe_check() { have fastfetch; }
recipe_version() { first_line fastfetch --version; }
recipe_install() {
  if have fastfetch; then log_ok "fastfetch уже установлен"; return 0; fi
  if grep -Rqs "zhangsongcui3371" /etc/apt/sources.list.d 2>/dev/null; then
    log_ok "PPA $PPA_LINE уже подключён"
  else
    sudo_run add-apt-repository -y "ppa:$PPA_LINE"
  fi
  apt_refresh
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y fastfetch
}
