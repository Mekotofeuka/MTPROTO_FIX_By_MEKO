#!/bin/bash
# proxys/proxymenu.sh — меню движков и панелей MTProto/WEB

INSTALL_DIR="${INSTALL_DIR:-/opt/mtpr-simple}"
_SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)"
if [ -f "${INSTALL_DIR}/data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${INSTALL_DIR}/data/common.sh"
elif [ -f "${_SELF_DIR}/../data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${_SELF_DIR}/../data/common.sh"
else
    RED='\033[0;31m'; CYAN='\033[0;36m'; GRAY='\033[0;90m'; BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'
    meko_clear() { [ -t 1 ] && { clear 2>/dev/null || printf '\033[2J\033[H'; }; }
    meko_header() { echo ""; echo -e "  ${CYAN}${BOLD}$1${NC}"; echo -e "  ${DIM}────────────────────────────────────${NC}"; }
    meko_read() { local _v="$1"; echo -en "${2:-}"; { IFS= read -r "$1" </dev/tty; } 2>/dev/null || return 1; }
    meko_pause() { echo -e "  ${GRAY}${1:-Нажмите любую клавишу...}${NC}"; { read -rsn1 </dev/tty; } 2>/dev/null || true; }
fi

_run_proxy_script() {
    local rel="$1" path="${INSTALL_DIR}/${1}"
    if [ -x "$path" ]; then
        bash "$path" || true
    else
        echo ""
        echo "  [✗] Файл ${path} не найден или не исполняем"
        meko_pause "Нажмите любую клавишу для возврата..."
    fi
}

choice=""
last=""
while true; do
    if declare -f meko_menu >/dev/null 2>&1; then
        hdr=$(meko_header "Прокси и конфиги" "Движки MTProto / WEB и панель")
        meko_menu choice "$hdr" "назад" "$last" \
            "1|Telemt ★|MTProto, WEB-прокси или оба вместе|green" \
            "2|mtdd|Быстрый C++20 FakeTLS MTProto|" \
            "3|MTProto.zig|Лёгкий MTProto на Zig|" \
            "4|MTG|Go MTProto 1.x / 2.x|" \
            "5|Панель Telemt|Веб-панель telemt_panel|" \
            "0|Назад|Вернуться в главное меню|dim" || break
    else
        meko_clear
        meko_header "Прокси и конфиги"
        echo -e "  ${CYAN}[1]${NC} ${BOLD}Telemt ★${NC}"
        echo -e "  ${CYAN}[2]${NC} ${BOLD}mtdd${NC}"
        echo -e "  ${CYAN}[3]${NC} ${BOLD}MTProto.zig${NC}"
        echo -e "  ${CYAN}[4]${NC} ${BOLD}MTG${NC}"
        echo -e "  ${CYAN}[5]${NC} ${BOLD}Панель Telemt${NC}"
        echo -e "  ${DIM}[0] Назад${NC}"
        echo ""
        meko_read choice "  ${BOLD}Выбор (0 — назад):${NC} " || break
    fi
    case "$choice" in
        1) last=1; _run_proxy_script "proxys/telemt1.sh" ;;
        2) last=2; _run_proxy_script "proxys/mtdd1.sh" ;;
        3) last=3; _run_proxy_script "proxys/mtprotozig1.sh" ;;
        4) last=4; _run_proxy_script "proxys/mtgv2_1.sh" ;;
        5) last=5; _run_proxy_script "proxys/telemt_panel_amirotin.sh" ;;
        ""|__REFRESH__) continue ;;
        0|__BACK__|q|Q) break ;;
        *) echo "  Неверный выбор"; sleep 0.2 ;;
    esac
done
