# Firefox из snap (сборка Mozilla). В Ubuntu 26.04 deb-пакет firefox — переходник на snap.
RECIPE_TITLE="Firefox"
RECIPE_CATEGORY="browser"
RECIPE_SUMMARY="Браузер Firefox из snap (издатель mozilla)"

recipe_check() { snap_installed firefox; }
recipe_version() { snap_version firefox; }
recipe_install() { snap_install firefox; }
