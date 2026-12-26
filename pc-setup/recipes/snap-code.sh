# Visual Studio Code из snap: классическое (classic) confinement, доступ к домашнему каталогу.
RECIPE_TITLE="Visual Studio Code"
RECIPE_CATEGORY="dev"
RECIPE_SUMMARY="Редактор кода VS Code из snap (classic); расширения — в рецепте vscode-extensions"

recipe_check() { snap_installed code; }
recipe_version() { snap_version code; }
recipe_install() { snap_install code --classic; }
