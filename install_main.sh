#!/bin/bash
# install_main.sh — быстрая установка/обновление MEKO Manager (архив + кросс-ОС фолбэк)
set -e

MEKO_REPO="${MEKO_REPO:-Mekotofeuka/MTPROTO_FIX_By_MEKO}"
MEKO_BRANCH="${MEKO_BRANCH:-main}"
BASE_URL="${BASE_URL:-https://raw.githubusercontent.com/${MEKO_REPO}/${MEKO_BRANCH}}"
INSTALL_DIR="/opt/mtpr-simple"

NO_MENU=0
[ "${MEKOPR_NO_MENU:-0}" = "1" ] && NO_MENU=1
for _arg in "$@"; do
    [ "$_arg" = "--no-menu" ] && NO_MENU=1
done

if [ "$(id -u)" -ne 0 ]; then
    echo "[✗] Запустите от root: curl -fsSL ... | sudo bash" >&2
    exit 1
fi

# Загружаем data/common.sh (локально из MEKO_LOCAL_SRC, рядом или с GitHub)
_common_tmp=""
_cleanup_common() { [ -n "$_common_tmp" ] && rm -f "$_common_tmp" 2>/dev/null || true; }
trap _cleanup_common EXIT

if [ -n "${MEKO_LOCAL_SRC:-}" ] && [ -f "${MEKO_LOCAL_SRC}/data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${MEKO_LOCAL_SRC}/data/common.sh"
elif [ -f "${INSTALL_DIR}/data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${INSTALL_DIR}/data/common.sh"
else
    _common_tmp=$(mktemp /tmp/meko-common.XXXXXX.sh 2>/dev/null) || { echo "[✗] Не удалось создать временный файл" >&2; exit 1; }
    if ! curl -fsSL --connect-timeout 10 --max-time 30 "${BASE_URL}/data/common.sh" -o "$_common_tmp" || [ ! -s "$_common_tmp" ]; then
        echo "[✗] Не удалось загрузить data/common.sh" >&2
        exit 1
    fi
    # shellcheck source=/dev/null
    . "$_common_tmp"
fi

meko_ensure_base_deps || exit 1

meko_header "MEKO Manager v${MEKO_VERSION} — установка"
echo ""

# Определяем имя текущего скрипта, чтобы не переписать самого себя на лету
SCRIPT_NAME=""
if [ -n "${INSTALL_SCRIPT_NAME:-}" ]; then
    SCRIPT_NAME="$INSTALL_SCRIPT_NAME"
elif [ -f "$0" ]; then
    SCRIPT_NAME=$(basename "$0")
else
    case "$(basename "$0")" in
        ""|bash|sh|dash|-bash|sudo) SCRIPT_NAME="install_main.sh" ;;
        *) SCRIPT_NAME=$(basename "$0") ;;
    esac
fi

if ! meko_sync_files "$INSTALL_DIR" "$SCRIPT_NAME"; then
    exit 1
fi

if [ ! -f "${INSTALL_DIR}/main.sh" ]; then
    log_error "main.sh не найден после установки"
    exit 1
fi

ln -sf "${INSTALL_DIR}/main.sh" /usr/local/bin/mekopr || { log_error "Не удалось создать /usr/local/bin/mekopr"; exit 1; }
ln -sf "${INSTALL_DIR}/main.sh" /usr/local/bin/meko 2>/dev/null || true

log_success "MEKO Manager установлен — команда: ${BOLD}meko${NC} (или ${BOLD}mekopr${NC})"
echo -e "  ${DIM}Быстрые команды: meko online | meko telemt | meko fix | meko status | meko --help${NC}"
echo ""

if [ "$NO_MENU" -eq 1 ]; then
    exit 0
fi

if meko_has_tty; then
    exec "${INSTALL_DIR}/main.sh" </dev/tty
fi

log_warning "Интерактивный терминал недоступен — запустите ${BOLD}sudo meko${NC} вручную."
