# Telegram Desktop из snap (издатель telegram-desktop).
RECIPE_TITLE="Telegram Desktop"
RECIPE_CATEGORY="desktop"
RECIPE_SUMMARY="Мессенджер Telegram из snap"

recipe_check() { snap_installed telegram-desktop; }
recipe_version() { snap_version telegram-desktop; }
recipe_install() { snap_install telegram-desktop; }
