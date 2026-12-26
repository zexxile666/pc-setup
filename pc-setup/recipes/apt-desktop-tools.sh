# Инструменты рабочего стола, буфера обмена, ввода и работы со скриншотами.
RECIPE_TITLE="Инструменты рабочего стола (CLI)"
RECIPE_CATEGORY="desktop"
RECIPE_SUMMARY="wl-clipboard, wmctrl, wtype, chafa, ImageMagick, pulseaudio-utils, Extension Manager (apt)"
RECIPE_PACKAGES=(wl-clipboard wmctrl wtype chafa imagemagick pulseaudio-utils gnome-shell-extension-manager)

recipe_check() { apt_all_installed "${RECIPE_PACKAGES[@]}"; }
recipe_version() { printf '%s/%s пакетов\n' "$(apt_count_installed "${RECIPE_PACKAGES[@]}")" "${#RECIPE_PACKAGES[@]}"; }
recipe_install() { apt_install_packages "${RECIPE_PACKAGES[@]}"; }
