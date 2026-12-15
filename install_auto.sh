#!/bin/bash
# install_auto.sh — автоматическая установка Telemt + MEKO v6 (совместимость со старым входом)
set -e

INSTALL_DIR="/opt/mtpr-simple"
BASE_URL="${BASE_URL:-https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main}"

if [ "$(id -u)" -ne 0 ]; then
    echo "[✗] Запустите от root" >&2
    exit 1
fi

_runner=""
if [ -n "${MEKO_LOCAL_SRC:-}" ] && [ -f "${MEKO_LOCAL_SRC}/install.sh" ]; then
    _runner="${MEKO_LOCAL_SRC}/install.sh"
elif [ -f "${INSTALL_DIR}/install.sh" ]; then
    _runner="${INSTALL_DIR}/install.sh"
else
    _runner=$(mktemp /tmp/meko-install.XXXXXX.sh) || exit 1
    trap 'rm -f "$_runner"' EXIT
    curl -fsSL --max-time 60 "${BASE_URL}/install.sh" -o "$_runner"
fi

if ! { : </dev/tty; } 2>/dev/null; then
    echo "[!] Терминал недоступен — для неинтерактивной установки используйте: install.sh -telemt -fix -fix-type v4 -fix-profile v6" >&2
    exit 1
fi

echo ""
echo "  MEKO — быстрая установка (Telemt + v6)"
echo "  ────────────────────────────────────────"
echo "  [1] Автоустановка: Telemt :443 + MEKO v6"
echo "  [2] Установка с выбором прокси и режима"
echo "  [0] Выход"
echo ""
echo -en "  Выбор [1]: "
choice=""
{ IFS= read -r choice </dev/tty; } 2>/dev/null || exit 1
choice="${choice:-1}"

case "$choice" in
    0) exit 0 ;;
    2) exec bash "$_runner" ;;
    *) exec bash "$_runner" -telemt -version latest -domain www.ozon.ru -port 443 -fix -fix-type v4 -fix-profile v6 ;;
esac
