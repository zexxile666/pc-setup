# База разработчика из штатных репозиториев Ubuntu: git, Python, Vim, curl/wget и шрифт JetBrains Mono.
RECIPE_TITLE="База разработчика (apt)"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="git + git-all, python3, vim, curl, wget, шрифт JetBrains Mono (apt)"
RECIPE_PACKAGES=(git git-all python3 vim curl wget fonts-jetbrains-mono)

recipe_check() { apt_all_installed "${RECIPE_PACKAGES[@]}"; }
recipe_version() { printf '%s/%s пакетов\n' "$(apt_count_installed "${RECIPE_PACKAGES[@]}")" "${#RECIPE_PACKAGES[@]}"; }
recipe_install() { apt_install_packages "${RECIPE_PACKAGES[@]}"; }
