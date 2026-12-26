#!/usr/bin/env bash
# Безопасная проверка pc-setup: синтаксис, манифесты, list/check/doctor,
# dry-run на реальном и подставном $HOME, export. Ничего не устанавливает и не меняет.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

pass=0
fail=0
ok()  { pass=$((pass + 1)); printf 'ok   %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf 'FAIL %s\n' "$1" >&2; }

run_ok() {
  local desc="$1" rc=0
  shift
  "$@" >/dev/null 2>&1 || rc=$?
  if (( rc == 0 )); then ok "$desc"; else bad "$desc (код $rc)"; fi
}

run_fail() {
  local desc="$1" rc=0
  shift
  "$@" >/dev/null 2>&1 || rc=$?
  if (( rc != 0 )); then ok "$desc"; else bad "$desc (ожидался ненулевой код)"; fi
}

TMP="$(mktemp -d "${TMPDIR:-/tmp}/pc-setup-smoke.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME"

# 1. Синтаксис
for f in pc-setup lib/common.sh recipes/*.sh tests/smoke.sh; do
  run_ok "bash -n $f" bash -n "$f"
done

# 2. Манифесты: каждый профиль ссылается только на существующие рецепты
for m in manifests/*.txt; do
  $ROOT/pc-setup list --profile "$(basename "$m" .txt)" >/dev/null 2>&1 || { bad "профиль $(basename "$m" .txt) не загружается"; continue; }
  while IFS= read -r line; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | tr -d '[:space:]')"
    [ -n "$line" ] || continue
    if [ -f "recipes/$line.sh" ]; then ok "манифест $(basename "$m"): рецепт $line существует"; else bad "манифест $(basename "$m"): нет recipes/$line.sh"; fi
  done <"$m"
done

# 3. Каждый рецепт включён в профиль full
for f in recipes/*.sh; do
  id="$(basename "$f" .sh)"
  if grep -qE "^[[:space:]]*${id}[[:space:]]*$" manifests/full.txt; then ok "рецепт $id есть в full.txt"; else bad "рецепт $id отсутствует в full.txt"; fi
done

# 4. Базовые команды
run_ok "pc-setup version" ./pc-setup version
run_ok "pc-setup help" ./pc-setup --help
run_ok "pc-setup list" ./pc-setup list
run_ok "pc-setup list --profile full" ./pc-setup list --profile full
run_ok "pc-setup list --profile dev" ./pc-setup list --profile dev
run_ok "pc-setup doctor" ./pc-setup doctor

list_out="$TMP/list-real.txt"
./pc-setup list >"$list_out" 2>&1 || true
recipe_total="$(ls -1 recipes/*.sh | wc -l | tr -d ' ')"
listed_total="$(grep -cE '^[✔✘] ' "$list_out" || true)"
if [ "$recipe_total" = "$listed_total" ]; then ok "list показывает все $recipe_total рецептов"; else bad "list показывает $listed_total из $recipe_total рецептов"; fi

# check должен быть согласован с list: 0 и «Всё на месте», только если всё установлено.
check_rc=0
./pc-setup check >"$TMP/check-real.txt" 2>&1 || check_rc=$?
missing_count="$(grep -c '^✘ ' "$list_out" || true)"
if (( missing_count == 0 )); then
  if (( check_rc == 0 )) && grep -q 'Всё на месте' "$TMP/check-real.txt"; then ok "check: всё установлено → код 0"; else bad "check вернул $check_rc при полном наборе"; fi
else
  if (( check_rc == 1 )) && grep -q 'Отсутствуют:' "$TMP/check-real.txt"; then ok "check: есть отсутствующие ($missing_count) → код 1"; else bad "check вернул $check_rc, хотя отсутствует $missing_count"; fi
fi

# check конкретных рецептов: код 0 только если оба установлены.
both_installed=1
for id in snap-chromium webstorm; do grep -q "^✔ $id " "$list_out" || both_installed=0; done
two_rc=0
./pc-setup check snap-chromium webstorm >/dev/null 2>&1 || two_rc=$?
if [ "$both_installed" = 1 ] && (( two_rc == 0 )); then ok "check snap-chromium webstorm → код 0";
elif [ "$both_installed" = 0 ] && (( two_rc == 1 )); then ok "check snap-chromium webstorm → код 1 (не все установлены)";
else bad "check snap-chromium webstorm: код $two_rc, оба установлены=$both_installed"; fi

# 5. Ошибки на неизвестных аргументах
run_fail "неизвестный рецепт в check" ./pc-setup check no-such-recipe
run_fail "неизвестный рецепт в install --dry-run" ./pc-setup --dry-run install no-such-recipe
run_fail "неизвестный профиль" ./pc-setup --dry-run install --profile no-such-profile

# 6. dry-run на реальном HOME: не меняет систему, завершается успешно
run_ok "dry-run профиля full (реальный HOME)" ./pc-setup --dry-run install
run_ok "команда dry-run" ./pc-setup dry-run --profile customize
dry_out="$TMP/dry-real.txt"
./pc-setup --dry-run install >"$dry_out" 2>&1 || true
if grep -q 'dry-run, система не изменяется' "$dry_out" && grep -q 'Итог:' "$dry_out"; then ok "dry-run печатает режим и итог"; else bad "dry-run не напечатал режим/итог"; fi

# 7. dry-run с подставным HOME: видны планы пользовательских рецептов, файлы не создаются
fake_out="$TMP/dry-fake.txt"
HOME="$FAKE_HOME" ./pc-setup --dry-run install >"$fake_out" 2>&1 || { bad "dry-run с подставным HOME завершился ошибкой"; }
if grep -q 'curl -fL --retry 3 -o .*WebStorm-2026.3.2.tar.gz https://download.jetbrains.com/webstorm/WebStorm-2026.3.2.tar.gz' "$fake_out"; then ok "dry-run webstorm показывает скачивание архива"; else bad "dry-run webstorm не показал архив"; fi
if grep -q 'tar -xzf .*WebStorm-2026.3.2.tar.gz' "$fake_out"; then ok "dry-run webstorm показывает распаковку"; else bad "dry-run webstorm не показал распаковку"; fi
if grep -q 'rustup-init.sh -y --default-toolchain stable --profile minimal --no-modify-path' "$fake_out"; then ok "dry-run rustup показывает установку minimal"; else bad "dry-run rustup не показал установку"; fi
if grep -q 'code --install-extension esbenp.prettier-vscode --force' "$fake_out"; then ok "dry-run vscode-extensions показывает расширения"; else bad "dry-run vscode-extensions не показал расширения"; fi
if grep -q 'дописать управляемый блок' "$fake_out"; then ok "dry-run shell-config планирует правку ~/.bashrc"; else bad "dry-run shell-config не запланировал правку"; fi
if [ ! -e "$FAKE_HOME/.bashrc" ] && [ ! -e "$FAKE_HOME/.local/bin/toggle-app" ] && [ ! -e "$FAKE_HOME/.local/opt" ]; then ok "dry-run ничего не создал в подставном HOME"; else bad "dry-run создал файлы в подставном HOME"; fi
run_fail "check с подставным HOME видит неустановленные рецепты" env HOME="$FAKE_HOME" ./pc-setup check

# 8. export
run_ok "export в файл" ./pc-setup export "$TMP/inventory.txt"
if grep -q '## Рецепты pc-setup' "$TMP/inventory.txt" && grep -q '## snap list' "$TMP/inventory.txt" && grep -q '## apt-mark showmanual' "$TMP/inventory.txt"; then ok "export содержит ожидаемые разделы"; else bad "export неполный"; fi

# 9. Запуск через симлинк
ln -s "$ROOT/pc-setup" "$TMP/pc-setup-link"
run_ok "запуск через симлинк" "$TMP/pc-setup-link" version

# 10. Регрессия: ошибка в середине recipe_install не должна «теряться»
# (подоболочка рецепта не должна выполнять `set -e` в условиях if/||).
proj="$TMP/proj"
fail_home="$TMP/fail-home"
mkdir -p "$proj" "$fail_home"
cp -a "$ROOT/." "$proj/"
cat >"$proj/recipes/zz-fail.sh" <<'EOF'
RECIPE_TITLE="Тестовый сбой"
RECIPE_CATEGORY="system"
RECIPE_SUMMARY="Рецепт для проверки обработки ошибок"
recipe_check() { [ -f "$HOME/.zz-fail-ok" ]; }
recipe_install() {
  run false
  run touch "$HOME/.zz-fail-ok"
}
EOF
fail_rc=0
HOME="$fail_home" "$proj/pc-setup" install zz-fail >"$TMP/fail.txt" 2>&1 || fail_rc=$?
if (( fail_rc != 0 )) && grep -q 'zz-fail — ошибка (код 1)' "$TMP/fail.txt"; then
  ok "ошибка внутри recipe_install возвращает код 1"
else
  bad "ошибка внутри recipe_install потерялась (код $fail_rc)"
fi
if [ ! -e "$fail_home/.zz-fail-ok" ]; then
  ok "после упавшего шага рецепт останавливается"
else
  bad "рецепт продолжил выполнение после ошибки"
fi

printf '\nПройдено: %d, провалено: %d\n' "$pass" "$fail"
if (( fail > 0 )); then exit 1; fi
exit 0
