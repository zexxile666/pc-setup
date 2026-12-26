# Русская локализация интерфейса, проверка орфографии и справка GNOME.
RECIPE_TITLE="Русская локализация"
RECIPE_CATEGORY="system"
RECIPE_SUMMARY="language-pack-ru, language-pack-gnome-ru, hunspell-ru, gnome-user-docs-ru (apt)"
RECIPE_PACKAGES=(language-pack-ru language-pack-gnome-ru hunspell-ru gnome-user-docs-ru)

recipe_check() { apt_all_installed "${RECIPE_PACKAGES[@]}"; }
recipe_version() { printf '%s/%s пакетов\n' "$(apt_count_installed "${RECIPE_PACKAGES[@]}")" "${#RECIPE_PACKAGES[@]}"; }
recipe_install() { apt_install_packages "${RECIPE_PACKAGES[@]}"; }
