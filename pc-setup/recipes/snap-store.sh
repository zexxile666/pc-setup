# Snap Store — графический магазин приложений Ubuntu (обычно предустановлен).
RECIPE_TITLE="Snap Store"
RECIPE_CATEGORY="desktop"
RECIPE_SUMMARY="Графический магазин snap-пакетов (на Ubuntu 26.04 ставится по умолчанию)"

recipe_check() { snap_installed snap-store; }
recipe_version() { snap_version snap-store; }
recipe_install() { snap_install snap-store; }
