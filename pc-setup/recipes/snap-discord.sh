# Discord из snap (сборщик snapcrafters).
RECIPE_TITLE="Discord"
RECIPE_CATEGORY="desktop"
RECIPE_SUMMARY="Мессенджер Discord из snap"

recipe_check() { snap_installed discord; }
recipe_version() { snap_version discord; }
recipe_install() { snap_install discord; }
