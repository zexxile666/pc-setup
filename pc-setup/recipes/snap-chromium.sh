# Chromium из snap (официальный snap канала Canonical).
RECIPE_TITLE="Chromium"
RECIPE_CATEGORY="browser"
RECIPE_SUMMARY="Браузер Chromium из snap (канал latest/stable)"

recipe_check() { snap_installed chromium; }
recipe_version() { snap_version chromium; }
recipe_install() { snap_install chromium; }
