# Глобальный ~/.gitconfig: имя, почта и ветка по умолчанию.
RECIPE_TITLE="Настройка Git"
RECIPE_CATEGORY="customize"
RECIPE_SUMMARY="user.name, user.email, init.defaultBranch=main в ~/.gitconfig"
GIT_NAME="${GIT_NAME:-zexxile}"
GIT_EMAIL="${GIT_EMAIL:-mashrabovbro@gmail.com}"
GIT_BRANCH="${GIT_BRANCH:-main}"

recipe_check() {
  have git || return 1
  [ "$(git config --global --get user.name 2>/dev/null || true)" = "$GIT_NAME" ] \
    && [ "$(git config --global --get user.email 2>/dev/null || true)" = "$GIT_EMAIL" ] \
    && [ "$(git config --global --get init.defaultBranch 2>/dev/null || true)" = "$GIT_BRANCH" ]
}
recipe_install() {
  if ! have git && (( ! DRY_RUN )); then
    log_err "git не установлен — сначала выполните рецепт apt-dev-base"
    return 1
  fi
  run git config --global user.name "$GIT_NAME"
  run git config --global user.email "$GIT_EMAIL"
  run git config --global init.defaultBranch "$GIT_BRANCH"
}
