#!/usr/bin/env bash
# ============================================================
#  data/extra_menu.sh — Дополнительные инструменты MEKO Manager
#  Объединяет: GEOIP-обход, шейпинг, Caddy-PQ, доп. сервисы, бэкап.
#  Самодостаточный интерактивный скрипт (запускается из main.sh [6]).
# ============================================================
set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-/opt/mtpr-simple}"
EXTRA_BASE_URL="https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main"

_SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)"
if [ -f "${INSTALL_DIR}/data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${INSTALL_DIR}/data/common.sh"
elif [ -f "${_SELF_DIR}/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${_SELF_DIR}/common.sh"
else
    if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != "dumb" ]; then
        RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'
        BLUE='\033[0;34m'; CYAN='\033[0;36m'
        BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'
    else
        RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''
        BOLD=''; DIM=''; NC=''
    fi
    log_info()    { echo -e "  ${BLUE}[i]${NC} $1"; }
    log_success() { echo -e "  ${GREEN}[✓]${NC} $1"; }
    log_error()   { echo -e "  ${RED}[✗]${NC} $1" >&2; }
    log_warning() { echo -e "  ${YELLOW}[!]${NC} $1"; }
fi

_ensure_child() {
    local rel="$1"
    local dest="${INSTALL_DIR}/${rel}"
    if [ -s "$dest" ]; then
        return 0
    fi
    log_warning "Файл $dest не найден, скачиваю с GitHub..."
    mkdir -p "$(dirname "$dest")"
    if curl -fsSL --max-time 20 "${EXTRA_BASE_URL}/${rel}" -o "$dest"; then
        if [ -s "$dest" ]; then
            chmod +x "$dest" 2>/dev/null || true
            return 0
        fi
        rm -f "$dest" 2>/dev/null || true
        log_error "Скачанный файл $rel пуст или повреждён"
        return 1
    fi
    rm -f "$dest" 2>/dev/null || true
    log_error "Не удалось скачать $rel"
    return 1
}

_run_child() {
    local rel="$1"; shift
    local dest="${INSTALL_DIR}/${rel}"
    if ! _ensure_child "$rel"; then
        return 1
    fi
    if { : </dev/tty; } 2>/dev/null; then
        bash "$dest" "$@" </dev/tty || true
    else
        log_warning "Нет доступа к /dev/tty — запуск без интерактивного ввода"
        bash "$dest" "$@" || true
    fi
    return 0
}

show_extra_menu() {
    local choice="" last="" hdr=""
    while true; do
        if declare -f meko_menu >/dev/null 2>&1; then
            hdr=$(meko_header "Дополнительно" "Доп. инструменты и сервисы")
            if ! meko_menu choice "$hdr" "назад" "$last" \
                "1|GEOIP-обход SYN-лимита|Исключить зарубежные IP из SYN-лимита|" \
                "2|Ограничение скорости|Шейпинг трафика по пользователям и портам|" \
                "3|Caddy PQ-заглушка|SelfSteal с гибридным TLS (PQ) из коробки|" \
                "4|Доп. сервисы|WARP, AdGuard Home и служебные модули|" \
                "5|Бэкап и восстановление|Архив конфигов Telemt и правил фикса|" \
                "6|Безопасность|TLS-проверки, бан IP и подсетей|" \
                "7|Установка VPN|3x-ui или Remnawave|" \
                "0|Назад|Вернуться в главное меню|dim"; then
                return 0
            fi
        else
            [ -t 1 ] && { clear 2>/dev/null || printf '\033[2J\033[H'; }
            echo ""
            echo -e "  ${CYAN}${BOLD}Дополнительно${NC}"
            echo -e "  ${DIM}────────────────────────────────────${NC}"
            echo -e "  ${CYAN}[1]${NC} ${BOLD}GEOIP-обход SYN-лимита${NC}"
            echo -e "  ${CYAN}[2]${NC} ${BOLD}Ограничение скорости${NC}"
            echo -e "  ${CYAN}[3]${NC} ${BOLD}Caddy PQ-заглушка${NC}"
            echo -e "  ${CYAN}[4]${NC} ${BOLD}Доп. сервисы${NC}"
            echo -e "  ${CYAN}[5]${NC} ${BOLD}Бэкап и восстановление${NC}"
            echo -e "  ${CYAN}[6]${NC} ${BOLD}Безопасность${NC}"
            echo -e "  ${CYAN}[7]${NC} ${BOLD}Установка VPN${NC}"
            echo -e "  ${DIM}[0] Назад${NC}"
            echo ""
            echo -en "  ${BOLD}Выбор (0 — назад):${NC} "
            { read -r choice </dev/tty; } 2>/dev/null || { echo; return 0; }
        fi

        case "$choice" in
            1) last=1; echo ""; _run_child "data/rules.sh" -geoip || true ;;
            2) last=2; echo ""; _run_child "data/shaping.sh" || true ;;
            3) last=3; echo ""; _run_child "proxys/caddy_pq.sh" || true ;;
            4) last=4; echo ""; _run_child "data/services_menu.sh" || true ;;
            5) last=5; echo ""; _run_child "data/backup_panel.sh" --scope all || true ;;
            6) last=6; echo ""; _run_child "data/security.sh" || true ;;
            7) last=7; echo ""; _run_child "install_vpn.sh" || true ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
            *) log_error "Неверный выбор"; sleep 0.2 ;;
        esac
    done
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    show_extra_menu
fi
