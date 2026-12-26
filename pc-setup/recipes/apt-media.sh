# Медиаплееры и загрузчик видео из штатных репозиториев Ubuntu.
RECIPE_TITLE="Медиа: mpv, Celluloid, VLC, FFmpeg, yt-dlp"
RECIPE_CATEGORY="media"
RECIPE_SUMMARY="Плееры mpv/Celluloid/VLC, набор кодеков FFmpeg и загрузчик видео yt-dlp (apt)"
RECIPE_PACKAGES=(mpv celluloid vlc ffmpeg yt-dlp)

recipe_check() { apt_all_installed "${RECIPE_PACKAGES[@]}"; }
recipe_version() { printf '%s/%s пакетов\n' "$(apt_count_installed "${RECIPE_PACKAGES[@]}")" "${#RECIPE_PACKAGES[@]}"; }
recipe_install() { apt_install_packages "${RECIPE_PACKAGES[@]}"; }
