# Яндекс Музыка — официальный .deb, который отдаёт страница music.yandex.ru/download.
# В APT-репозиториях дистрибутива пакета нет, обновление — повторной установкой нового .deb.
RECIPE_TITLE="Яндекс Музыка"
RECIPE_CATEGORY="media"
RECIPE_SUMMARY="Десктоп-клиент Яндекс Музыки из официального .deb (URL stable)"
YANDEX_URL="https://desktop.app.music.yandex.net/stable/Yandex_Music.deb"

recipe_check() { dpkg_installed yandexmusic; }
recipe_version() { dpkg_version yandexmusic; }
recipe_install() {
  download "$YANDEX_URL" "$TMP_DIR/Yandex_Music.deb"
  apt_refresh
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y "$TMP_DIR/Yandex_Music.deb"
}
