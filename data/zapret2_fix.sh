#!/bin/bash
# data/zapret2_fix.sh

# ── Цвета ─────────────────────────────────────────────────────
if [ -z "$RED" ]; then
    RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'
    BLUE='\033[0;34m'; CYAN='\033[0;36m'
    BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'
fi

# ── Логирование ─────────────────────────────────────────────
log_info()    { echo -e "  ${BLUE}[i]${NC} $1"; }
log_success() { echo -e "  ${GREEN}[✓]${NC} $1"; }
log_warning() { echo -e "  ${YELLOW}[!]${NC} $1" >&2; }
log_error()   { echo -e "  ${RED}[✗]${NC} $1" >&2; }

# Возврат в меню после пункта: без tty (auto-режим, pipe) просто идём дальше.
pause_key() {
    echo ""
    echo -en "  Нажмите любую клавишу для возврата в меню"
    read -rsn1 </dev/tty 2>/dev/null || true
    IFS= read -r -t 0.05 _ </dev/tty 2>/dev/null || true
}

# ── Путь к файлу настроек  ─────────────
INSTALL_DIR="/opt/mtpr-simple"
SETTINGS_FILE="${INSTALL_DIR}/settings.conf"
PORT_FILE="${INSTALL_DIR}/port"

# ── Свои save_settings / load_settings ──
save_settings() {
    mkdir -p "$INSTALL_DIR"
    cat > "$SETTINGS_FILE" << EOF
# MTProto Manager — настройки (дополнено Zapret2)
SERVER_IP='${SERVER_IP:-}'
SERVER_PORT='${SERVER_PORT:-}'
ZAPRET2_EXTRA_PORTS='${ZAPRET2_EXTRA_PORTS:-}'
NFT_RATE='${NFT_RATE:-1/second}'
NFT_BURST='${NFT_BURST:-1}'
NFT_METER_TIMEOUT='${NFT_METER_TIMEOUT:-60s}'
NFT_TABLE='${NFT_TABLE:-telemt_limit}'
NFT_HOOK='${NFT_HOOK:-input}'
NFT_MODE='${NFT_MODE:-classic}'
NFT_IOS_RATE='${NFT_IOS_RATE:-15/second}'
NFT_IOS_BURST='${NFT_IOS_BURST:-30}'
NFT_OTHER_RATE='${NFT_OTHER_RATE:-54/minute}'
NFT_OTHER_BURST='${NFT_OTHER_BURST:-1}'
NFT_IOS_LIMIT_ENABLED='${NFT_IOS_LIMIT_ENABLED:-false}'
NFT_OTHER_LIMIT_ENABLED='${NFT_OTHER_LIMIT_ENABLED:-true}'
NFT_OTHER_ACTION='${NFT_OTHER_ACTION:-icmp-host-unreachable}'
NFT_IOS_DETECT='${NFT_IOS_DETECT:-fingerprint}'
TUNING_TG_CONNECT='${TUNING_TG_CONNECT:-30}'
TUNING_CLIENT_HANDSHAKE='${TUNING_CLIENT_HANDSHAKE:-90}'
TUNING_CLIENT_KEEPALIVE='${TUNING_CLIENT_KEEPALIVE:-120}'
TUNING_APPLIED='${TUNING_APPLIED:-false}'
NFT_SERVICE_ENABLED='${NFT_SERVICE_ENABLED:-false}'
IOS_FIX_APPLIED='${IOS_FIX_APPLIED:-false}'
IOS_KA_TIME='${IOS_KA_TIME:-60}'
IOS_KA_INTVL='${IOS_KA_INTVL:-15}'
IOS_KA_PROBES='${IOS_KA_PROBES:-3}'
IOS_ORIG_TIME='${IOS_ORIG_TIME:-}'
IOS_ORIG_INTVL='${IOS_ORIG_INTVL:-}'
IOS_ORIG_PROBES='${IOS_ORIG_PROBES:-}'
IOS2_FIX_APPLIED='${IOS2_FIX_APPLIED:-false}'
IOS2_EXTERNAL_PORT='${IOS2_EXTERNAL_PORT:-4443}'
IOS2_TARGET_PORT='${IOS2_TARGET_PORT:-}'
IOS2_MSS='${IOS2_MSS:-92}'
IOS2_TABLE='${IOS2_TABLE:-mtpr_ios2_fix}'
DOCKER_BRIDGE_MODE='${DOCKER_BRIDGE_MODE:-simple}'
BRIDGE_WATCH_INTERVAL='${BRIDGE_WATCH_INTERVAL:-5}'
EXTRA_RULES_COUNT='${EXTRA_RULES_COUNT:-0}'
ZAPRET2_QNUM='${ZAPRET2_QNUM:-200}'
ZAPRET2_QUEUE_LIMIT='${ZAPRET2_QUEUE_LIMIT:-64}'
ZAPRET2_OUT_RANGE='${ZAPRET2_OUT_RANGE:-a}'
ZAPRET2_IN_RANGE='${ZAPRET2_IN_RANGE:-a}'
ZAPRET2_SPLIT_LEN='${ZAPRET2_SPLIT_LEN:-400}'
ZAPRET2_WIN_SYNACK='${ZAPRET2_WIN_SYNACK:-1400}'
ZAPRET2_WIN_ACK='${ZAPRET2_WIN_ACK:-10}'
ZAPRET2_PROFILE='${ZAPRET2_PROFILE:-v1}'
ZAPRET2_V2_WIN='${ZAPRET2_V2_WIN:-768}'
ZAPRET2_V2_LEN='${ZAPRET2_V2_LEN:-256}'
ZAPRET2_V2_RELEASE='${ZAPRET2_V2_RELEASE:-1400}'
ZAPRET2_IOS='${ZAPRET2_IOS:-exclude}'
ZAPRET2_IOS_MSS='${ZAPRET2_IOS_MSS:-92}'
ZAPRET2_V3_HOLD='${ZAPRET2_V3_HOLD:-500}'
ZAPRET2_V3_TOTAL='${ZAPRET2_V3_TOTAL:-55296}'
ZAPRET2_V3_CHOP='${ZAPRET2_V3_CHOP:-92}'
ZAPRET2_PREV_PROFILE='${ZAPRET2_PREV_PROFILE:-v2}'
ZAPRET2_APPLIED='${ZAPRET2_APPLIED:-false}'
ZAPRET2_SERVICE_ENABLED='${ZAPRET2_SERVICE_ENABLED:-false}'
ZAPRET2_FWMARK='${ZAPRET2_FWMARK:-0x40000000}'
ZAPRET2_DEBUG='${ZAPRET2_DEBUG:-false}'
ZAPRET2_DEBUG_LOG='${ZAPRET2_DEBUG_LOG:-/var/log/nfqws2-mtproto.log}'
MEKO_OPT_APPLIED='${MEKO_OPT_APPLIED:-false}'
MEKO_ORIG_KEEPALIVE_TIME='${MEKO_ORIG_KEEPALIVE_TIME:-}'
MEKO_ORIG_KEEPALIVE_INTVL='${MEKO_ORIG_KEEPALIVE_INTVL:-}'
MEKO_ORIG_KEEPALIVE_PROBES='${MEKO_ORIG_KEEPALIVE_PROBES:-}'
MEKO_ORIG_SOMAXCONN='${MEKO_ORIG_SOMAXCONN:-}'
MEKO_ORIG_TCP_MAX_SYN_BACKLOG='${MEKO_ORIG_TCP_MAX_SYN_BACKLOG:-}'
MEKO_ORIG_NETDEV_MAX_BACKLOG='${MEKO_ORIG_NETDEV_MAX_BACKLOG:-}'
MEKO_ORIG_TCP_FASTOPEN='${MEKO_ORIG_TCP_FASTOPEN:-}'
MEKO_ORIG_FILE_MAX='${MEKO_ORIG_FILE_MAX:-}'
MEKO_ORIG_DEFAULT_QDISC='${MEKO_ORIG_DEFAULT_QDISC:-}'
MEKO_ORIG_TCP_CONGESTION='${MEKO_ORIG_TCP_CONGESTION:-}'
EOF
    # Сохраняем дополнительные правила, только если они есть
    if [[ "${EXTRA_RULES_COUNT:-0}" =~ ^[0-9]+$ ]] && [ "${EXTRA_RULES_COUNT:-0}" -gt 0 ]; then
        for _i in $(seq 1 "$EXTRA_RULES_COUNT"); do
            cat >> "$SETTINGS_FILE" << EOF
EXTRA_RULES_${_i}_PORT='${EXTRA_RULES_PORT[$_i]:-}'
EXTRA_RULES_${_i}_IP='${EXTRA_RULES_IP[$_i]:-}'
EXTRA_RULES_${_i}_RATE='${EXTRA_RULES_RATE[$_i]:-1/second}'
EXTRA_RULES_${_i}_BURST='${EXTRA_RULES_BURST[$_i]:-1}'
EOF
        done
    fi
    chmod 600 "$SETTINGS_FILE"
}

load_settings() {
    [ -f "$SETTINGS_FILE" ] || return 0
    local _legacy_ios="" _ios_explicit=0
    while IFS= read -r _line; do
        [[ "$_line" =~ ^[[:space:]]*# ]] && continue
        [[ "$_line" =~ ^[[:space:]]*$ ]] && continue
        if [[ "$_line" =~ ^([A-Z_][A-Z0-9_]*)=\'([^\']*)\'$ ]]; then
            local _key="${BASH_REMATCH[1]}" _val="${BASH_REMATCH[2]}"
            case "$_key" in
                ZAPRET2_IOS) printf -v "$_key" '%s' "$_val"; _ios_explicit=1 ;;
                ZAPRET2_V2_IOS) _legacy_ios="$_val" ;;
                ZAPRET2_V2_IOS_MSS) ZAPRET2_IOS_MSS="$_val" ;;
                SERVER_IP|SERVER_PORT|NFT_RATE|NFT_BURST|NFT_METER_TIMEOUT|\
                NFT_TABLE|NFT_HOOK|TUNING_TG_CONNECT|TUNING_CLIENT_HANDSHAKE|\
                NFT_MODE|NFT_IOS_RATE|NFT_IOS_BURST|NFT_OTHER_RATE|NFT_OTHER_BURST|NFT_OTHER_ACTION|NFT_IOS_DETECT|\
                TUNING_CLIENT_KEEPALIVE|TUNING_APPLIED|NFT_SERVICE_ENABLED|\
                IOS_FIX_APPLIED|IOS_KA_TIME|IOS_KA_INTVL|IOS_KA_PROBES|\
                IOS_ORIG_TIME|IOS_ORIG_INTVL|IOS_ORIG_PROBES|\
                IOS2_FIX_APPLIED|IOS2_EXTERNAL_PORT|\
                IOS2_TARGET_PORT|IOS2_MSS|IOS2_TABLE|\
                DOCKER_BRIDGE_MODE|BRIDGE_WATCH_INTERVAL|EXTRA_RULES_COUNT|\
                ZAPRET2_QNUM|ZAPRET2_QUEUE_LIMIT|ZAPRET2_OUT_RANGE|ZAPRET2_IN_RANGE|ZAPRET2_SPLIT_LEN|\
                ZAPRET2_WIN_SYNACK|ZAPRET2_WIN_ACK|ZAPRET2_FWMARK|\
                ZAPRET2_PROFILE|ZAPRET2_V2_WIN|ZAPRET2_V2_LEN|\
                ZAPRET2_V2_RELEASE|ZAPRET2_IOS_MSS|\
                ZAPRET2_V3_HOLD|ZAPRET2_V3_TOTAL|ZAPRET2_V3_CHOP|ZAPRET2_PREV_PROFILE|\
                ZAPRET2_EXTRA_PORTS|\
                ZAPRET2_APPLIED|ZAPRET2_SERVICE_ENABLED|\
                ZAPRET2_DEBUG|ZAPRET2_DEBUG_LOG|\
                MEKO_OPT_APPLIED|\
                MEKO_ORIG_KEEPALIVE_TIME|MEKO_ORIG_KEEPALIVE_INTVL|MEKO_ORIG_KEEPALIVE_PROBES|\
                MEKO_ORIG_SOMAXCONN|MEKO_ORIG_TCP_MAX_SYN_BACKLOG|MEKO_ORIG_NETDEV_MAX_BACKLOG|\
                MEKO_ORIG_TCP_FASTOPEN|MEKO_ORIG_FILE_MAX|\
                MEKO_ORIG_DEFAULT_QDISC|MEKO_ORIG_TCP_CONGESTION|NFT_IOS_LIMIT_ENABLED|NFT_OTHER_LIMIT_ENABLED)
                    printf -v "$_key" '%s' "$_val"
                    ;;
                EXTRA_RULES_*_PORT)
                    local _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_PORT}"
                    EXTRA_RULES_PORT[_idx]="$_val"
                    ;;
                EXTRA_RULES_*_IP)
                    local _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_IP}"
                    EXTRA_RULES_IP[_idx]="$_val"
                    ;;
                EXTRA_RULES_*_RATE)
                    local _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_RATE}"
                    EXTRA_RULES_RATE[_idx]="$_val"
                    ;;
                EXTRA_RULES_*_BURST)
                    local _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_BURST}"
                    EXTRA_RULES_BURST[_idx]="$_val"
                    ;;
            esac
        fi
    done < "$SETTINGS_FILE"
    [[ "$EXTRA_RULES_COUNT" =~ ^[0-9]+$ ]] || EXTRA_RULES_COUNT=0
    case "$NFT_MODE" in
        classic|smart) ;;
        *) NFT_MODE="classic" ;;
    esac
    case "$NFT_OTHER_ACTION" in
        reject|drop|icmp-host-unreachable) ;;
        *) NFT_OTHER_ACTION="icmp-host-unreachable" ;;
    esac
    case "$NFT_IOS_DETECT" in
        fingerprint|ttl) ;;
        *) NFT_IOS_DETECT="fingerprint" ;;
    esac
    # Профиль Zapret2: старые установки без ключа остаются на v1.
    case "${ZAPRET2_PROFILE:-}" in
        v1|v2|v3) ;;
        *) ZAPRET2_PROFILE="v1" ;;
    esac
    [[ "${ZAPRET2_V2_WIN:-}" =~ ^[0-9]+$ ]] || ZAPRET2_V2_WIN="768"
    [[ "${ZAPRET2_V2_LEN:-}" =~ ^[0-9]+$ ]] || ZAPRET2_V2_LEN="256"
    [[ "${ZAPRET2_V2_RELEASE:-}" =~ ^[0-9]+$ ]] || ZAPRET2_V2_RELEASE="1400"
    # До v1.8.9 ключ назывался ZAPRET2_V2_IOS и принимал on|off.
    if [ "$_ios_explicit" = 0 ] && [ -n "$_legacy_ios" ]; then
        case "$_legacy_ios" in
            on) ZAPRET2_IOS="split" ;;
            off) ZAPRET2_IOS="normal" ;;
            *) ZAPRET2_IOS="exclude" ;;
        esac
    fi
    case "$ZAPRET2_IOS" in
        exclude|split|normal) ;;
        *) ZAPRET2_IOS="exclude" ;;
    esac
    [[ "${ZAPRET2_IOS_MSS:-}" =~ ^[0-9]+$ ]] || ZAPRET2_IOS_MSS="92"
    [[ "${ZAPRET2_V3_HOLD:-}" =~ ^[0-9]+$ ]] || ZAPRET2_V3_HOLD="500"
    [[ "${ZAPRET2_V3_TOTAL:-}" =~ ^[0-9]+$ ]] || ZAPRET2_V3_TOTAL="55296"
    [[ "${ZAPRET2_V3_CHOP:-}" =~ ^[0-9]+$ ]] || ZAPRET2_V3_CHOP="92"
    case "${ZAPRET2_PREV_PROFILE:-}" in
        v1|v2) ;;
        *) ZAPRET2_PREV_PROFILE="v2" ;;
    esac
    if ! zapret2_validate_extra_ports "${ZAPRET2_EXTRA_PORTS:-}"; then
        ZAPRET2_EXTRA_PORTS=""
    fi
}

# ── Zapret2 настройки по умолчанию ─────────────────────────────
ZAPRET2_DIR="/opt/zapret2"
ZAPRET2_ETC_DIR="/etc/zapret2"
ZAPRET2_BIN="${ZAPRET2_DIR}/bin/nfqws2"
ZAPRET2_LUA_DIR="${ZAPRET2_DIR}/lua"
ZAPRET2_CONF="${ZAPRET2_ETC_DIR}/mtproto.conf"
ZAPRET2_LUA="${ZAPRET2_LUA_DIR}/mtproto.lua"
ZAPRET2_SERVICE="mtpr-zapret2.service"
ZAPRET2_NFT_TABLE="MTProto"
ZAPRET2_FWMARK="0x40000000"
ZAPRET2_QNUM="200"
ZAPRET2_OUT_RANGE="a"
ZAPRET2_IN_RANGE="a"
ZAPRET2_SPLIT_LEN="400"
ZAPRET2_DEBUG="false"
ZAPRET2_DEBUG_LOG="/var/log/nfqws2-mtproto.log"
ZAPRET2_WIN_SYNACK="1400"
ZAPRET2_WIN_ACK="10"
ZAPRET2_PROFILE="v1"
ZAPRET2_V2_WIN="768"
ZAPRET2_V2_LEN="256"
ZAPRET2_V2_RELEASE="1400"
ZAPRET2_IOS="exclude"
ZAPRET2_IOS_MSS="92"
ZAPRET2_V3_HOLD="500"
ZAPRET2_V3_TOTAL="55296"
ZAPRET2_V3_CHOP="92"
ZAPRET2_PREV_PROFILE="v2"
ZAPRET2_EXTRA_PORTS=""
ZAPRET2_APPLIED="false"
ZAPRET2_SERVICE_ENABLED="false"

# ── Watcher Docker bridge (zapret2) + авто-детект режима сети ──
WATCHER_SCRIPT="/usr/local/sbin/mtpr-zapret2-watch.sh"
WATCHER_UNIT="mtpr-zapret2-watch.service"
DETECTED_NETWORK_MODE="host"
DETECTED_NETWORK_READY="false"
DETECTED_CONTAINER=""

# ── Проверка статуса Zapret2 ────────────────────────────────
zapret2_status() {
    if [ "${ZAPRET2_APPLIED:-false}" != "true" ]; then
        echo -e "${DIM}не установлен${NC}"
        return
    fi
    if ! [ -x "$ZAPRET2_BIN" ]; then
        echo -e "${YELLOW}бинарник не найден${NC}"
        return
    fi
    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
        local _dbg=""
        [ "${ZAPRET2_DEBUG:-false}" = "true" ] && _dbg=" ${YELLOW}debug${NC}"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
            echo -e "${GREEN}активен${NC} (v3 hold=${ZAPRET2_V3_HOLD} total=${ZAPRET2_V3_TOTAL} sh=${ZAPRET2_V3_CHOP} iOS=${ZAPRET2_IOS}/${ZAPRET2_IOS_MSS})${_dbg}"
        elif [ "${ZAPRET2_PROFILE:-v1}" = "v2" ]; then
            echo -e "${GREEN}активен${NC} (v2 win=${ZAPRET2_V2_WIN} len=${ZAPRET2_V2_LEN} release=${ZAPRET2_V2_RELEASE} iOS=${ZAPRET2_IOS}/${ZAPRET2_IOS_MSS})${_dbg}"
        else
            echo -e "${GREEN}активен${NC} (v1 out-range=${ZAPRET2_OUT_RANGE} len=${ZAPRET2_SPLIT_LEN} win=${ZAPRET2_WIN_SYNACK}/${ZAPRET2_WIN_ACK} iOS=${ZAPRET2_IOS}/${ZAPRET2_IOS_MSS})${_dbg}"
        fi
    else
        echo -e "${YELLOW}установлен, остановлен${NC} (профиль ${ZAPRET2_PROFILE:-v1})"
    fi
}

# ── Определение архитектуры для загрузки бинарника ──────────
zapret2_detect_arch() {
    local _arch
    _arch=$(uname -m)
    case "$_arch" in
        x86_64)  echo "amd64" ;;
        aarch64) echo "arm64" ;;
        arm64)   echo "arm64" ;;
        *)       echo "" ;;
    esac
}

# ── Поиск свободной NFQUEUE ──────────────────────────────────
zapret2_find_free_queue() {
    local _start="${1:-200}"
    local _end="${2:-299}"
    local _q

    modprobe nfnetlink_queue 2>/dev/null || true

    for ((_q=_start; _q<=_end; _q++)); do
        if ! awk -v q="$_q" '$1 == q { found=1 } END { exit found ? 0 : 1 }' /proc/net/netfilter/nfnetlink_queue 2>/dev/null; then
            echo "$_q"
            return 0
        fi
    done
    return 1
}

# ── Проверка занятости очереди ──────────────────────────────
zapret2_queue_in_use() {
    local _q="${1:-200}"
    modprobe nfnetlink_queue 2>/dev/null || true
    awk -v q="$_q" '$1 == q { found=1 } END { exit found ? 0 : 1 }' /proc/net/netfilter/nfnetlink_queue 2>/dev/null
}

# ── Потолок пакетов соединения в очереди ────────────────────
# Стратегии нужны только первые пакеты: рукопожатие и начало данных клиента.
# Соединение, которое так и не отпустили (сканер, зависший клиент), иначе
# гнало бы в Lua каждый свой пакет. FIN/SYN/RST идут в очередь всегда — по ним
# nfqws2 закрывает свои записи. Пустой результат — потолок выключен.
zapret2_limit_match() {
    local _l="${ZAPRET2_QUEUE_LIMIT:-64}"
    [[ "$_l" =~ ^[0-9]+$ ]] && [ "$_l" -gt 0 ] || return 0
    echo "tcp flags & (fin | syn | rst) == 0 ct packets > ${_l}"
}

# Потолку нужен учёт пакетов conntrack: без него правило молча не срабатывает.
# Новые ядра включают учёт сами, старые — нет.
# На чистом сервере без Docker модуль conntrack ещё не загружен,
# поэтому /proc/sys/net/netfilter отсутствует и sysctl падает.
zapret2_conntrack_module() {
    [ -e /proc/sys/net/netfilter/nf_conntrack_acct ] && return 0
    modprobe nf_conntrack 2>/dev/null || true
    modprobe nf_conntrack_netlink 2>/dev/null || true
    [ -e /proc/sys/net/netfilter/nf_conntrack_acct ]
}

zapret2_conntrack_acct() {
    if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
        zapret2_conntrack_module ||
            { log_error "Zapret2: модуль conntrack недоступен — правила v3 не применить"; return 1; }
        sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null ||
            { log_error "Zapret2: не удалось включить учёт пакетов conntrack"; return 1; }
        return 0
    fi
    [ -n "$(zapret2_limit_match)" ] || return 0
    zapret2_conntrack_module || true
    sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null 2>&1 || true
}

# Трафик до контейнера идёт через forward, хост-порт может отличаться от порта контейнера.
zapret2_is_bridge_target() {
    [ "${DETECTED_NETWORK_MODE:-}" = "bridge" ] || [ "${NFT_HOOK:-input}" = "forward" ]
}

# ── Проверка наличия следов неудачной установки ────────────
zapret2_has_residue() {
    nft list table ip "${ZAPRET2_NFT_TABLE}" &>/dev/null 2>&1 && return 0
    systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1 && return 0
    systemctl is-enabled "$ZAPRET2_SERVICE" &>/dev/null 2>&1 && return 0
    [ -f "/etc/systemd/system/${ZAPRET2_SERVICE}" ] && return 0
    [ -f "/usr/local/sbin/mtpr-zapret2-start.sh" ] && return 0
    [ -d "$ZAPRET2_DIR" ] && return 0
    [ -d "$ZAPRET2_ETC_DIR" ] && return 0
    pgrep -f "$ZAPRET2_BIN" >/dev/null 2>&1 && return 0
    pgrep -x nfqws2 >/dev/null 2>&1 && return 0
    return 1
}

# ── Очистка следов неудачной установки ──────────────────────
zapret2_cleanup_failed_install() {
    systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
    systemctl disable "$ZAPRET2_SERVICE" 2>/dev/null || true

    pkill -9 -f "$ZAPRET2_BIN" 2>/dev/null || true
    pkill -9 -x nfqws2 2>/dev/null || true

    nft delete table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || true

    rm -f "/etc/systemd/system/${ZAPRET2_SERVICE}"
    rm -f "/usr/local/sbin/mtpr-zapret2-start.sh"
    systemctl daemon-reload 2>/dev/null || true
    systemctl reset-failed "$ZAPRET2_SERVICE" 2>/dev/null || true

    ZAPRET2_APPLIED="false"
    ZAPRET2_SERVICE_ENABLED="false"
    save_settings

    log_success "Следы неудачной установки zapret2 очищены"
}

# ── Скачивание и установка бинарника nfqws2 ────────────────
zapret2_bundle_fresh() {
    [ -x "$ZAPRET2_BIN" ] || return 1
    "$ZAPRET2_BIN" --version 2>/dev/null | head -1 | grep -q "v1.0.7"
}

zapret2_download_bundle() {
    local _arch
    _arch=$(zapret2_detect_arch)
    if [ -z "$_arch" ]; then
        log_error "Неподдерживаемая архитектура: $(uname -m)"
        return 1
    fi

    local _zapret_arch
    case "$_arch" in
        amd64) _zapret_arch="linux-x86_64" ;;
        arm64) _zapret_arch="linux-arm64" ;;
        *)     log_error "Неподдерживаемая архитектура: $_arch"; return 1 ;;
    esac

    local _ver="v1.0.7"
    local _sha="547a5dce3f4820721a425680ea3f7f3971b7e9c772b8c795dd2d623148da0928"
    local _url="https://github.com/bol-van/zapret2/releases/download/${_ver}/zapret2-${_ver}.tar.gz"
    local _tmp="/tmp/zapret2-release.tar.gz"
    local _tmpdir="/tmp/zapret2-unpack-$$"

    log_info "Архитектура: ${_arch} (${_zapret_arch})"
    log_info "Скачивание: ${_url}"

    if ! curl -fsSL --max-time 120 -o "$_tmp" "$_url"; then
        log_error "Не удалось скачать zapret2 релиз"
        rm -f "$_tmp"
        return 1
    fi

    if ! echo "${_sha}  ${_tmp}" | sha256sum -c - >/dev/null 2>&1; then
        log_error "Контрольная сумма архива zapret2 не совпала"
        rm -f "$_tmp"
        return 1
    fi

    log_info "Распаковка..."
    rm -rf "$_tmpdir"
    mkdir -p "$_tmpdir"
    if ! tar xzf "$_tmp" -C "$_tmpdir"; then
        log_error "Не удалось распаковать архив"
        rm -f "$_tmp"
        rm -rf "$_tmpdir"
        return 1
    fi
    rm -f "$_tmp"

    local _root
    _root=$(find "$_tmpdir" -maxdepth 1 -mindepth 1 -type d | head -1)
    if [ -z "$_root" ]; then
        log_error "Не удалось найти корень архива"
        rm -rf "$_tmpdir"
        return 1
    fi
    log_info "Корень архива: ${_root}"

    local _bindir="${_root}/binaries/${_zapret_arch}"
    if [ ! -d "$_bindir" ]; then
        log_error "Бинарники для ${_zapret_arch} не найдены в архиве"
        log_info "Доступные архитектуры:"
        ls -1 "${_root}/binaries/" 2>/dev/null | sed 's/^/    /'
        rm -rf "$_tmpdir"
        return 1
    fi

    if [ ! -f "${_bindir}/nfqws2" ]; then
        log_error "nfqws2 не найден в ${_bindir}"
        rm -rf "$_tmpdir"
        return 1
    fi

    local _luasrc=""
    local _lua_candidates=(
        "${_root}/nfq2/lua"
        "${_root}/lua"
        "${_root}/nfq/lua"
    )
    for _candidate in "${_lua_candidates[@]}"; do
        if [ -d "$_candidate" ]; then
            if ls "$_candidate"/zapret-lib.lua* &>/dev/null; then
                _luasrc="$_candidate"
                break
            fi
        fi
    done

    if [ -z "$_luasrc" ]; then
        log_error "Lua файлы не найдены в архиве"
        find "$_root" -name 'zapret-lib*' -type f 2>/dev/null | head -10 | sed 's/^/    /'
        rm -rf "$_tmpdir"
        return 1
    fi
    log_info "Lua файлы: ${_luasrc}"

    mkdir -p "${ZAPRET2_DIR}/bin" "${ZAPRET2_LUA_DIR}" "${ZAPRET2_ETC_DIR}"

    cp -f "${_bindir}/nfqws2" "${ZAPRET2_DIR}/bin/"
    [ -f "${_bindir}/mdig" ] && cp -f "${_bindir}/mdig" "${ZAPRET2_DIR}/bin/"
    [ -f "${_bindir}/ip2net" ] && cp -f "${_bindir}/ip2net" "${ZAPRET2_DIR}/bin/"
    chmod +x "${ZAPRET2_DIR}/bin/"*

    local _lua_files="zapret-lib zapret-antidpi zapret-auto"
    for _name in $_lua_files; do
        if [ -f "${_luasrc}/${_name}.lua" ]; then
            cp -f "${_luasrc}/${_name}.lua" "${ZAPRET2_LUA_DIR}/"
        elif [ -f "${_luasrc}/${_name}.lua.gz" ]; then
            cp -f "${_luasrc}/${_name}.lua.gz" "${ZAPRET2_LUA_DIR}/"
        else
            log_warning "Lua файл ${_name}.lua не найден"
        fi
    done

    echo "zapret2 ${_ver} ($(date -u +%Y-%m-%d))" > "${ZAPRET2_DIR}/version"

    rm -rf "$_tmpdir"

    if [ -x "$ZAPRET2_BIN" ]; then
        local _version_out
        _version_out=$("$ZAPRET2_BIN" --version 2>&1 | head -1 || echo "ok")
        log_success "nfqws2 установлен: ${_version_out}"
    else
        log_error "Бинарник nfqws2 не работает"
        return 1
    fi

    log_success "zapret2 ${_ver} установлен в ${ZAPRET2_DIR}"
}

# В bridge DNAT меняет порт между forward и postrouting: для v3 фильтр
# должен видеть и внешний порт, а не только порт контейнера.
zapret2_v3_bridge_filter_ports() {
    local _ports="$1"
    if ! zapret2_is_bridge_target || [ -z "${DETECTED_CONTAINER:-}" ]; then
        printf '%s\n' "$_ports"
        return
    fi
    { docker inspect -f '{{range $port, $binds := .NetworkSettings.Ports}}{{range $binds}}{{printf "%s %s\n" $port .HostPort}}{{end}}{{end}}' \
        "$DETECTED_CONTAINER" 2>/dev/null || true; } | awk -v ports="$_ports" '
        BEGIN { n = split(ports, list, ","); printf "%s", ports }
        $1 ~ /^[0-9]+\/tcp$/ && $2 ~ /^[0-9]+$/ && !seen[$2] {
            sub(/\/tcp$/, "", $1)
            for (i = 1; i <= n; i++) {
                split(list[i], range, "-")
                if ($1 + 0 >= range[1] + 0 && $1 + 0 <= (range[2] == "" ? range[1] : range[2]) + 0) {
                    if ($1 != $2) printf ",%s", $2
                    seen[$2] = 1
                    break
                }
            }
        }
        END { printf "\n" }'
}

# ── Запись конфига Zapret2 (использует SERVER_PORT) ────────
zapret2_write_conf() {
    local _port
    [ "$DETECTED_NETWORK_READY" = "true" ] || detect_network_mode
    _port="$(zapret2_filter_ports)"
    [ "${ZAPRET2_PROFILE:-v1}" = "v3" ] && _port="$(zapret2_v3_bridge_filter_ports "$_port")"
    mkdir -p "$ZAPRET2_ETC_DIR"
    local _debug_line=""
    if [ "${ZAPRET2_DEBUG:-false}" = "true" ]; then
        _debug_line="--debug=@${ZAPRET2_DEBUG_LOG}"
    fi

    # v2 и v3 работают по всему потоку: окно считается внутри lua.
    local _out="${ZAPRET2_OUT_RANGE}" _in="${ZAPRET2_IN_RANGE}"
    case "${ZAPRET2_PROFILE:-v1}" in
        v2|v3) _out="a"; _in="a" ;;
    esac

    local _exclude_line=""
    if [ -f "$(zapret2_exclude_file)" ]; then
        _exclude_line="--ipset-exclude=$(zapret2_exclude_file)"
    fi

    if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
        local _ios="split" _bridge=""
        [ "$ZAPRET2_IOS" = "normal" ] && _ios="all"
        zapret2_is_bridge_target && _bridge=":bridge=1"
        cat > "$ZAPRET2_CONF" << EOF
--qnum ${ZAPRET2_QNUM}
--fwmark=${ZAPRET2_FWMARK}
--server
${_debug_line}
--lua-init=@${ZAPRET2_LUA_DIR}/zapret-lib.lua
--lua-init=@${ZAPRET2_LUA_DIR}/mtproto.lua
--filter-tcp=${_port}
${_exclude_line}
--out-range=${_out}
--in-range=${_in}
--payload-disable=all
--lua-desync=paws:mode=ts:hold=${ZAPRET2_V3_HOLD}:total=${ZAPRET2_V3_TOTAL}:seg=1300:tsback=120000:seqoff=1073741824:sh=${ZAPRET2_V3_CHOP}:shlimit=8192:ios=${_ios}${_bridge}
--new
EOF
    else
        cat > "$ZAPRET2_CONF" << EOF
--qnum ${ZAPRET2_QNUM}
--fwmark=${ZAPRET2_FWMARK}
--server
${_debug_line}
--lua-init=@${ZAPRET2_LUA_DIR}/zapret-lib.lua
--lua-init=@${ZAPRET2_LUA_DIR}/zapret-antidpi.lua
--lua-init=@${ZAPRET2_LUA_DIR}/mtproto.lua
--filter-tcp=${_port}
${_exclude_line}
--out-range=${_out}
--in-range=${_in}
--payload-disable=all
--lua-desync=lets_resend
--new
EOF
    fi
    log_success "Конфиг записан: ${ZAPRET2_CONF} (порт=${_port} профиль=${ZAPRET2_PROFILE:-v1})"
}

# ── Проверка параметров профиля v2 ──────────────────────────
zapret2_validate_v2() {
    local _win="${1:-$ZAPRET2_V2_WIN}" _len="${2:-$ZAPRET2_V2_LEN}"
    [[ "$_win" =~ ^[0-9]+$ ]] && [[ "$_len" =~ ^[0-9]+$ ]] &&
        [ "$_len" -ge 1 ] && [ "$_len" -lt "$_win" ] && [ "$_win" -le 1400 ]
}

# Порт или диапазон портов: 443, 8443, 9000-9100.
zapret2_validate_port_item() {
    local _p="$1" _a _b
    [[ "$_p" =~ ^[0-9]{1,5}(-[0-9]{1,5})?$ ]] || return 1
    _a="${_p%%-*}"
    _b="${_p##*-}"
    [ "$((10#$_a))" -ge 1 ] && [ "$((10#$_a))" -le 65535 ] || return 1
    [ "$((10#$_b))" -ge "$((10#$_a))" ] && [ "$((10#$_b))" -le 65535 ] || return 1
}

# Список портов через запятую; пустой список допустим.
zapret2_validate_extra_ports() {
    local _list="${1:-}" _item
    [ -z "$_list" ] && return 0
    case "$_list" in
        ,*|*,|*,,*) return 1 ;;
    esac
    local IFS=,
    for _item in $_list; do
        _item="${_item//[[:space:]]/}"
        zapret2_validate_port_item "$_item" || return 1
    done
}

# Главный порт и дополнительные без дублей.
zapret2_filter_ports() {
    local _main="${SERVER_PORT:-443}" _out _item
    _out="$_main"
    local IFS=,
    for _item in ${ZAPRET2_EXTRA_PORTS:-}; do
        _item="${_item//[[:space:]]/}"
        [ -z "$_item" ] && continue
        case ",$_out," in
            *",$_item,"*) continue ;;
        esac
        _out="${_out},${_item}"
    done
    printf '%s\n' "$_out"
}

# Для nft: один порт как есть, несколько — в фигурных скобках.
zapret2_nft_port_spec() {
    local _list="${1:-}"
    [ -n "$_list" ] || _list="$(zapret2_filter_ports)"
    if [[ "$_list" == *,* ]]; then
        printf '{ %s }\n' "${_list//,/, }"
    else
        printf '%s\n' "$_list"
    fi
}

# Режим iOS и MSS дробления ServerHello.
zapret2_validate_ios() {
    local _mode="${1:-$ZAPRET2_IOS}" _mss="${2:-$ZAPRET2_IOS_MSS}"
    case "$_mode" in exclude|split|normal) ;; *) return 1 ;; esac
    [[ "$_mss" =~ ^[0-9]+$ ]] && [ "$_mss" -ge 64 ] && [ "$_mss" -le 1460 ]
}

# Параметры профиля v3: окно, объём служебного потока, фрагмент ответа.
zapret2_validate_v3() {
    local _hold="${1:-$ZAPRET2_V3_HOLD}" _total="${2:-$ZAPRET2_V3_TOTAL}" _chop="${3:-$ZAPRET2_V3_CHOP}"
    [[ "$_hold" =~ ^[0-9]+$ ]] && [ "$_hold" -ge 100 ] && [ "$_hold" -le 4000 ] || return 1
    if [ "$_total" != "0" ]; then
        [[ "$_total" =~ ^[0-9]+$ ]] && [ "$_total" -ge 4096 ] && [ "$_total" -le 200000 ] || return 1
    fi
    if [ "$_chop" != "0" ]; then
        [[ "$_chop" =~ ^[0-9]+$ ]] && [ "$_chop" -ge 32 ] && [ "$_chop" -le 1460 ] || return 1
    fi
}

# Порог окна v2 и общие параметры iOS.
zapret2_validate_v2_extra() {
    local _release="${1:-$ZAPRET2_V2_RELEASE}" _ios="${2:-$ZAPRET2_IOS}" _mss="${3:-$ZAPRET2_IOS_MSS}"
    [[ "$_release" =~ ^[1-9][0-9]{0,4}$ ]] && [ "$_release" -le 65535 ] &&
        zapret2_validate_ios "$_ios" "$_mss"
}

# ── IP-исключения Zapret2 (v1 и v2) ────────────────────────
zapret2_validate_ipv4() {
    local _ip="$1" _o
    [[ "$_ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
    IFS=. read -r -a _octets <<< "$_ip"
    for _o in "${_octets[@]}"; do
        [ "$((10#$_o))" -le 255 ] || return 1
    done
}

zapret2_exclude_file() {
    printf '%s/zapret2-exclude.list\n' "$ZAPRET2_ETC_DIR"
}

zapret2_exclude_attached() {
    grep -qxF -- "--ipset-exclude=$(zapret2_exclude_file)" "$ZAPRET2_CONF" 2>/dev/null
}

zapret2_exclude_normalize() {
    local _input="$1" _ip="${1%%/*}" _prefix=32 _a _b _c _d _net
    zapret2_validate_ipv4 "$_ip" || return 1
    if [[ "$_input" == */* ]]; then
        _prefix="${_input#*/}"
        [[ "$_prefix" =~ ^[0-9]{1,2}$ ]] && [ "$_prefix" -le 32 ] || return 1
        _prefix=$((10#$_prefix))
    fi
    IFS=. read -r _a _b _c _d <<< "$_ip"
    _net=$(( (10#$_a << 24) | (10#$_b << 16) | (10#$_c << 8) | 10#$_d ))
    _net=$(( (_net >> (32 - _prefix)) << (32 - _prefix) ))
    printf '%d.%d.%d.%d' "$((_net >> 24))" "$((_net >> 16 & 255))" "$((_net >> 8 & 255))" "$((_net & 255))"
    [ "$_prefix" -eq 32 ] || printf '/%d' "$_prefix"
    printf '\n'
}

zapret2_exclude_change() (
    local _action="$1" _entry="$2" _file="$3" _tmp _lock
    mkdir -p "$ZAPRET2_ETC_DIR" || return 1
    exec {_lock}>"${_file}.lock" && flock -x "$_lock" || return 1
    if [ ! -e "$_file" ]; then
        [ "$_action" = add ] || return 0
        install -m 644 /dev/null "$_file" || return 1
    fi

    _tmp=$(mktemp "${_file}.XXXXXX") || return 1
    trap 'rm -f -- "$_tmp"' EXIT
    # Файл подключается к работающему nfqws2 до сохранения нового списка.
    awk -v entry="$_entry" -v action="$_action" '
        $0 == entry {if (action == "remove") next; found = 1}
        {print}
        END {if (action == "add" && !found) print entry}
    ' "$_file" > "$_tmp" || return 1
    if [ "${ZAPRET2_APPLIED:-false}" = true ] && ! zapret2_exclude_attached; then
        zapret2_update_config || return 1
    fi
    if ! cmp -s "$_tmp" "$_file"; then
        chmod 644 "$_tmp" && mv -f "$_tmp" "$_file" || return 1
    fi
)

zapret2_exclude_command() {
    local _file _entry
    _file=$(zapret2_exclude_file)
    case "$#:${1:-list}" in
        0:list|1:list)
            if [ -r "$_file" ]; then awk 'NF && !/^[[:space:]]*#/' "$_file"; fi ;;
        2:add|2:remove)
            [ "$(id -u)" -eq 0 ] || { log_error "Нужен root"; return 1; }
            _entry=$(zapret2_exclude_normalize "$2") || { log_error "Укажите IPv4-адрес или подсеть IPv4 в формате CIDR"; return 1; }
            zapret2_exclude_change "$1" "$_entry" "$_file" || { log_error "Не удалось сохранить исключения Zapret2"; return 1; }
            log_success "Исключения Zapret2 сохранены" ;;
        *) log_error "Использование: zapret2-exclude list|add <IPv4/CIDR>|remove <IPv4/CIDR>"; return 1 ;;
    esac
}

# ── Запись Lua-скрипта профиля v2 (из MTProxyL) ─────────────
zapret2_write_v2_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    zapret2_validate_v2 "$ZAPRET2_V2_WIN" "$ZAPRET2_V2_LEN" &&
        zapret2_validate_v2_extra "$ZAPRET2_V2_RELEASE" "$ZAPRET2_IOS" "$ZAPRET2_IOS_MSS" || return 1
    local _ios_mss=0
    [ "$ZAPRET2_IOS" != "split" ] || _ios_mss="$ZAPRET2_IOS_MSS"
    mkdir -p "$(dirname "$_dst")"
    cat > "$_dst" << LUAEOF
-- Zapret2 MTProto fix v2 — MTProxyL
local win, len, release_at = ${ZAPRET2_V2_WIN}, ${ZAPRET2_V2_LEN}, ${ZAPRET2_V2_RELEASE}
local ios_mss, ios_limit = ${_ios_mss}, 8192
local sequence_space = 4294967296

local function get_wscale(options)
    local i = find_tcp_option(options, TCP_KIND_SCALE)
    local data = i and options[i].data
    return math.min(data and data:byte(1) or 0, 14)
end

local function ack_window(shift)
    local unit = 2 ^ shift
    return math.max(math.floor(win / unit + 0.5), math.floor(len / unit) + 1)
end

local function is_ios_syn(tcp)
    if tcp.th_win ~= 65535 or not tcp.options then return false end
    local o, n = tcp.options, #tcp.options
    if n == 8 and o[8].kind == 0 then n = 7 end
    return n == 7 and o[1].kind == 2 and o[2].kind == 1 and o[3].kind == 3 and
        o[4].kind == 1 and o[5].kind == 1 and o[6].kind == 8 and o[7].kind == 4
end

local function ios_client_data(ctx, state, tcp, payload)
    local offset = (tcp.th_seq - state.ack0) % sequence_space
    if state.hello_end then
        if state.ios_reply and offset >= state.hello_end and offset < sequence_space / 2 then
            instance_cutoff(ctx, nil)
        end
    elseif offset < 6 then
        -- Собираем первые шесть байт даже при разбитом заголовке TLS.
        local h = state.hello_header or {}
        state.hello_header = h
        for i = 1, math.min(#payload, 6 - offset) do h[offset + i] = payload:byte(i) end
        if h[1] and h[2] and h[3] and h[4] and h[5] and h[6] then
            local size = h[4] * 256 + h[5]
            if h[1] == 22 and h[2] == 3 and h[6] == 1 and size >= 4 and size <= 16384 then
                state.hello_end = 5 + size
            else
                instance_cutoff(ctx, nil)
            end
        end
    end
    return VERDICT_PASS
end

local function ios_server_data(ctx, desync, state, tcp, payload)
    if #payload == 0 then return VERDICT_PASS end
    local offset = (tcp.th_seq - state.ios_server_seq) % sequence_space
    if not state.hello_end or offset >= ios_limit then
        instance_cutoff(ctx, nil)
        return VERDICT_PASS
    end
    state.ios_reply = true
    local limit = math.min(#payload, ios_limit - offset)
    if limit <= ios_mss then return VERDICT_PASS end
    -- Инъекции получают штатную метку nfqws2 и проходят мимо очереди.
    for off = 0, limit - 1, ios_mss do
        local piece = payload:sub(off + 1, math.min(off + ios_mss, limit))
        if not rawsend_payload_segmented(desync, piece, off) then return VERDICT_PASS end
    end
    if limit < #payload and not rawsend_payload_segmented(desync, payload:sub(limit + 1), limit) then
        return VERDICT_PASS
    end
    return VERDICT_DROP
end

function lets_resend(ctx, desync)
    local dis = desync.dis
    local tcp = dis.tcp
    local payload = dis.payload or ""
    local state = desync.track and desync.track.lua_state
    if not tcp or not state then return VERDICT_PASS end
    local flags = tcp.th_flags
    if bitand(flags, TH_FIN + TH_RST) ~= 0 then return VERDICT_PASS end
    if not desync.outgoing and bitand(flags, TH_SYN + TH_ACK) == TH_SYN then
        state.ios = ios_mss > 0 and is_ios_syn(tcp)
        return VERDICT_PASS
    end

    if desync.outgoing then
        if bitand(flags, TH_SYN + TH_ACK) == TH_SYN + TH_ACK then
            state.ack0 = tcp.th_ack
            state.broken_upto = 0
            if state.ios then
                state.ios_server_seq = (tcp.th_seq + 1) % sequence_space
                return VERDICT_PASS
            end
            state.win_ack = ack_window(get_wscale(tcp.options))
            -- На SYN+ACK масштаб объявляется, а поле окна передаётся в байтах.
            wsize_rewrite(dis, {wsize = math.min(win, tcp.th_win)})
            return VERDICT_MODIFY
        end
        if not state.ack0 or bitand(flags, TH_ACK) == 0 then return VERDICT_PASS end
        if state.ios then return ios_server_data(ctx, desync, state, tcp, payload) end
        if #payload > 0 or (tcp.th_ack - state.ack0) % sequence_space >= release_at then
            instance_cutoff(ctx, nil)
            return VERDICT_PASS
        end
        wsize_rewrite(dis, {wsize = math.min(state.win_ack, tcp.th_win)})
        return VERDICT_MODIFY
    end

    if not state.ack0 or #payload == 0 then return VERDICT_PASS end
    if state.ios then return ios_client_data(ctx, state, tcp, payload) end
    local offset = (tcp.th_seq - state.ack0) % sequence_space
    if offset >= release_at or offset < state.broken_upto then return VERDICT_PASS end
    if #payload <= len then return VERDICT_PASS end

    local first = payload:sub(1, len)
    local middle = payload:sub(len + 1, 2 * len)
    local tail = payload:sub(2 * len + 1)
    if not rawsend_payload_segmented(desync, first) then return VERDICT_PASS end
    if #tail > 0 and not rawsend_payload_segmented(desync, tail, 2 * len) then return VERDICT_PASS end
    local saved_badsum = desync.arg.badsum
    desync.arg.badsum = true
    local sent = rawsend_payload_segmented(desync, middle, len)
    desync.arg.badsum = saved_badsum
    if not sent then return VERDICT_PASS end
    state.broken_upto = offset + #payload
    return VERDICT_DROP
end
LUAEOF
    [ "$_dst" != "$ZAPRET2_LUA" ] || log_success "Lua скрипт записан: ${ZAPRET2_LUA} (v2 win=${ZAPRET2_V2_WIN} len=${ZAPRET2_V2_LEN} release=${ZAPRET2_V2_RELEASE} iOS=${ZAPRET2_IOS}/${ZAPRET2_IOS_MSS})"
}

# ── Запись Lua-скрипта профиля v1 ───────────────────────────
zapret2_write_v1_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    local _ios_mss=0
    [ "$ZAPRET2_IOS" != "split" ] || _ios_mss="$ZAPRET2_IOS_MSS"
    mkdir -p "$(dirname "$_dst")"
    cat > "$_dst" << LUAEOF
-- Zapret2 MTProto fix — MTProxyL
-- Серверный обход: disorder + badsum + window control
-- https://github.com/Liafanx/MTProxyL
local ios_mss, ios_limit = ${_ios_mss}, 8192
local sequence_space = 4294967296

local function is_ios_syn(tcp)
    if tcp.th_win ~= 65535 or not tcp.options then return false end
    local o, n = tcp.options, #tcp.options
    if n == 8 and o[8].kind == 0 then n = 7 end
    return n == 7 and o[1].kind == 2 and o[2].kind == 1 and o[3].kind == 3 and
        o[4].kind == 1 and o[5].kind == 1 and o[6].kind == 8 and o[7].kind == 4
end

local function ios_client_data(ctx, state, tcp, payload)
    local offset = (tcp.th_seq - state.ack0) % sequence_space
    if state.hello_end then
        if state.ios_reply and offset >= state.hello_end and offset < sequence_space / 2 then
            instance_cutoff(ctx, nil)
        end
    elseif offset < 6 then
        -- Собираем первые шесть байт даже при разбитом заголовке TLS.
        local h = state.hello_header or {}
        state.hello_header = h
        for i = 1, math.min(#payload, 6 - offset) do h[offset + i] = payload:byte(i) end
        if h[1] and h[2] and h[3] and h[4] and h[5] and h[6] then
            local size = h[4] * 256 + h[5]
            if h[1] == 22 and h[2] == 3 and h[6] == 1 and size >= 4 and size <= 16384 then
                state.hello_end = 5 + size
            else
                instance_cutoff(ctx, nil)
            end
        end
    end
    return VERDICT_PASS
end

local function ios_server_data(ctx, desync, state, tcp, payload)
    if #payload == 0 then return VERDICT_PASS end
    local offset = (tcp.th_seq - state.ios_server_seq) % sequence_space
    if not state.hello_end or offset >= ios_limit then
        instance_cutoff(ctx, nil)
        return VERDICT_PASS
    end
    state.ios_reply = true
    local limit = math.min(#payload, ios_limit - offset)
    if limit <= ios_mss then return VERDICT_PASS end
    -- Инъекции получают штатную метку nfqws2 и проходят мимо очереди.
    for off = 0, limit - 1, ios_mss do
        local piece = payload:sub(off + 1, math.min(off + ios_mss, limit))
        if not rawsend_payload_segmented(desync, piece, off) then return VERDICT_PASS end
    end
    if limit < #payload and not rawsend_payload_segmented(desync, payload:sub(limit + 1), limit) then
        return VERDICT_PASS
    end
    return VERDICT_DROP
end

function lets_resend(ctx, desync)
    local dis = desync.dis
    local tcp = dis.tcp
    local payload = dis.payload or ""
    local state = desync.track and desync.track.lua_state
    if not tcp then return VERDICT_PASS end
    local flags = tcp.th_flags
    if bitand(flags, TH_FIN + TH_RST) ~= 0 then return VERDICT_PASS end

    -- Клиентский SYN: iOS обрабатываем только дроблением ServerHello.
    if state and not desync.outgoing and bitand(flags, TH_SYN + TH_ACK) == TH_SYN then
        state.ios = ios_mss > 0 and is_ios_syn(tcp)
        return VERDICT_PASS
    end

    if desync.outgoing then
        -- SYN+ACK: запоминаем ack и зажимаем окно
        if bitand(flags, TH_SYN + TH_ACK) == (TH_SYN + TH_ACK) then
            if not state then return VERDICT_PASS end
            state.ack0 = tcp.th_ack
            if state.ios then
                state.ios_server_seq = (tcp.th_seq + 1) % sequence_space
                return VERDICT_PASS
            end
            tcp.th_win = ${ZAPRET2_WIN_SYNACK}
            return VERDICT_MODIFY
        end
        if state and state.ios then return ios_server_data(ctx, desync, state, tcp, payload) end
        -- Пустые ACK: зажимаем окно, отпускаем после первого payload
        if bitand(flags, TH_SYN + TH_ACK) == TH_ACK then
            local ack0 = state and state.ack0
            if ack0 and (tcp.th_ack - ack0 >= ${ZAPRET2_WIN_SYNACK}) then
                instance_cutoff(ctx, true)
                desync.arg.fwmark = 0x40000
                rawsend_dissect_segmented(desync)
                return VERDICT_DROP
            end
            tcp.th_win = ${ZAPRET2_WIN_ACK}
            return VERDICT_MODIFY
        end
    elseif state and state.ios then
        if #payload == 0 then return VERDICT_PASS end
        return ios_client_data(ctx, state, tcp, payload)
    end

    -- Только первый data-пакет клиента
    if #payload == 0 or desync.track == nil or desync.track.pos.client.tcp.rseq ~= 1 then
        return VERDICT_PASS
    end

    -- Split на 3 части, средняя с badsum (disorder)
    local len = ${ZAPRET2_SPLIT_LEN}
    local first  = string.sub(payload, 1, len)
    local second = string.sub(payload, len + 1, 2 * len)
    local third  = string.sub(payload, 2 * len + 1)
    rawsend_payload_segmented(desync, first)
    rawsend_payload_segmented(desync, third, 2 * len)
    desync.arg["badsum"] = true
    rawsend_payload_segmented(desync, second, len)
    instance_cutoff(ctx, false)
    return VERDICT_DROP
end
LUAEOF
    [ "$_dst" != "$ZAPRET2_LUA" ] || log_success "Lua скрипт записан: ${ZAPRET2_LUA} (v1 iOS=${ZAPRET2_IOS}/${ZAPRET2_IOS_MSS})"
}

# ── Запись Lua-скрипта профиля v3 (paws, из MTProxyL) ───────
zapret2_write_paws_lua() {
    local _dst="${1:-$ZAPRET2_LUA}" _hold _total _chop
    _hold="$ZAPRET2_V3_HOLD" _total="$ZAPRET2_V3_TOTAL" _chop="$ZAPRET2_V3_CHOP"
    zapret2_validate_v3 "$_hold" "$_total" "$_chop" || {
        _hold="$ZAPRET2_V3_HOLD" _total="$ZAPRET2_V3_TOTAL" _chop="$ZAPRET2_V3_CHOP"
    }
    mkdir -p "$(dirname "$_dst")"
    cat > "$_dst" << LUAEOF
-- Zapret2 MTProto fix v3 — MTProxyL
-- Профиль ios+all: обработка всех клиентов на этапе рукопожатия.
-- https://github.com/Liafanx/MTProxyL

local SEQ_SPACE = 4294967296
local DEF_HOLD = ${_hold}
local DEF_TOTAL = ${_total}
local DEF_SEG = 1300
local DEF_TSBACK = 120000
local DEF_SEQOFF = 0x40000000
local DEF_HOLDWIN = ${_hold}
local DEF_SH = ${_chop}
local DEF_SHLIMIT = 8192
local DEF_BANNER = "SSH-2.0-OpenSSH_9.6p1 Ubuntu-3ubuntu13.5\r\n"
local TAIL_CAP = 8192
local bridge_pending = {}
local bridge_count, bridge_sweep_at = 0, 0

-- string.unpack в песочнице nfqws2 недоступен — считаем байты вручную.
local function u32be(d, pos)
	return d:byte(pos) * 16777216 + d:byte(pos + 1) * 65536 + d:byte(pos + 2) * 256 + d:byte(pos + 3)
end

local function u32bin(v)
	v = v % SEQ_SPACE
	return string.char(math.floor(v / 16777216) % 256,
		math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256)
end

local function is_ios_syn(tcp)
	if tcp.th_win ~= 65535 or not tcp.options then return false end
	local o, n = tcp.options, #tcp.options
	if n == 8 and o[8].kind == 0 then n = 7 end
	return n == 7 and o[1].kind == 2 and o[2].kind == 1 and o[3].kind == 3 and
		o[4].kind == 1 and o[5].kind == 1 and o[6].kind == 8 and o[7].kind == 4
end

local function bridge_state(dis, state, outgoing, flags)
	local tcp = dis.tcp
	local syn = bitand(flags, TH_SYN + TH_ACK)
	if syn ~= TH_SYN and syn ~= TH_SYN + TH_ACK then return state.bridge_flow end
	local now = os.time()
	if now >= bridge_sweep_at then
		for key, entry in pairs(bridge_pending) do
			if entry.expires <= now then
				bridge_pending[key], bridge_count = nil, bridge_count - 1
			end
		end
		bridge_sweep_at = now + 5
	end
	if not outgoing and syn == TH_SYN then
		if state.bridge_flow then return state.bridge_flow end
		local key = dis.ip.ip_src .. ":" .. tcp.th_sport .. ":" .. ((tcp.th_seq + 1) % SEQ_SPACE)
		local entry = bridge_pending[key]
		if entry then
			entry.flow = nil
			return nil
		end
		if bridge_count < 4096 then
			local flow = {}
			bridge_pending[key] = { flow = flow, expires = now + 30 }
			bridge_count = bridge_count + 1
			state.bridge_flow = flow
			return flow
		end
		return nil
	end
	if outgoing and syn == TH_SYN + TH_ACK then
		local key = dis.ip.ip_dst .. ":" .. tcp.th_dport .. ":" .. tcp.th_ack
		local entry = bridge_pending[key]
		local flow = entry and entry.expires > now and entry.flow
		if flow and (not state.bridge_flow or state.bridge_flow == flow) then
			bridge_pending[key], bridge_count = nil, bridge_count - 1
			state.bridge_flow = flow
		end
		return state.bridge_flow
	end
end

local function ts_shift(dis, delta)
	local tcp = dis.tcp
	if not tcp or not tcp.options then return false end
	local i = find_tcp_option(tcp.options, TCP_KIND_TS)
	if not i then return false end
	local d = tcp.options[i].data
	if not d or #d < 8 then return false end
	local tsval = u32be(d, 1)
	local tsecr = d:sub(5, 8)
	tcp.options[i].data = u32bin(tsval - delta) .. tsecr
	return true
end

local function piece(banner, off, len)
	local s = off == 0 and banner or ""
	if #s >= len then return s:sub(1, len) end
	local fill = "0123456789abcdef"
	local need = len - #s
	local reps = math.ceil(need / #fill)
	return s .. string.rep(fill, reps):sub(1, need)
end

local function fake_desync(desync, dis)
	return {
		dis = dis,
		arg = {},
		ifout = nil,
		fwmark = desync.fwmark,
		tcp_mss = desync.tcp_mss or 1400,
		outgoing = false,
		track = desync.track,
	}
end

local function send_fakes(desync, opt)
	local dis = deepcopy(desync.dis)
	local ok
	if opt.mode == "badseq" then
		dis.tcp.th_seq = (dis.tcp.th_seq + opt.seqoff) % SEQ_SPACE
		ok = true
	else
		ok = ts_shift(dis, opt.tsback)
	end
	if not ok then return 0 end
	dis.payload = ""
	local fake = {
		dis = dis,
		arg = {},
		ifout = desync.ifout,
		fwmark = desync.fwmark,
		tcp_mss = desync.tcp_mss or 1400,
		outgoing = true,
		track = desync.track,
	}
	local sent = 0
	for off = 0, opt.total - 1, opt.seg do
		local len = math.min(opt.seg, opt.total - off)
		if not rawsend_payload_segmented(fake, piece(opt.banner, off, len), off) then break end
		sent = sent + len
	end
	DLOG("paws: sent "..sent.." mode="..opt.mode.." ok="..tostring(ok).." seqoff="..opt.seqoff)
	return sent
end

local function flush_tail(desync, state)
	local list = state.paws_pending
	if not list then return 0 end
	local total = 0
	for i = 1, #list do
		local p = list[i]
		if rawsend_payload_segmented(fake_desync(desync, p.dis), p.dis.payload) then
			total = total + #p.dis.payload
		end
	end
	state.paws_pending = nil
	return total
end

local function stash(state, dis, payload, seq_off)
	if not state.paws_pending then state.paws_pending = {} end
	local used = state.paws_bytes or 0
	if used + #payload > TAIL_CAP then return false end
	local d = deepcopy(dis)
	d.payload = payload
	d.tcp.th_seq = (d.tcp.th_seq + seq_off) % SEQ_SPACE
	table.insert(state.paws_pending, { dis = d })
	state.paws_bytes = used + #payload
	return true
end

function paws(ctx, desync)
	local dis = desync.dis
	local tcp = dis.tcp
	local state = desync.track and desync.track.lua_state
	if not tcp or not state then return VERDICT_PASS end
	local flags = tcp.th_flags
	if bitand(flags, TH_FIN + TH_RST) ~= 0 then return VERDICT_PASS end
	-- DNAT меняет адрес/порт между forward и postrouting.
	if desync.arg.bridge and dis.ip then
		state = bridge_state(dis, state, desync.outgoing, flags)
		if not state then return VERDICT_PASS end
	end
	local payload = dis.payload or ""
	local hold = tonumber(desync.arg.hold) or DEF_HOLD
	local mode = desync.arg.mode or "ts"
	local ios_mode = desync.arg.ios or "all"

	if desync.outgoing then
		if bitand(flags, TH_SYN + TH_ACK) == TH_SYN + TH_ACK then
			if state.paws_ios then
				state.paws_sisn = tcp.th_seq
				state.paws_ok = true
				state.paws_ready = true
				DLOG("paws: ios chop only")
				return VERDICT_PASS
			end
			state.paws_client0 = tcp.th_ack
			state.paws_sisn = tcp.th_seq
			local has_ts = find_tcp_option(tcp.options, TCP_KIND_TS) ~= nil
			-- Клиентам без TCP-timestamps отправляем внеоконный вариант.
			local effmode = mode
			if mode ~= "chop" and mode ~= "badseq" and not has_ts then effmode = "badseq" end
			state.paws_effmode = effmode
			state.paws_ok = (effmode == "badseq") or (mode == "chop") or has_ts
			DLOG("paws: synack mode="..mode.." eff="..effmode.." ts="..tostring(has_ts))
			if mode == "chop" then state.paws_ready = true; return VERDICT_PASS end
			local hw = tonumber(desync.arg.holdwin) or DEF_HOLDWIN
			if state.paws_ok and hw > 0 then
				tcp.th_win = hw
				state.paws_holdwin = hw
				DLOG("paws: synack win "..hw)
				return VERDICT_MODIFY
			end
			return VERDICT_PASS
		end
		if state.paws_ok and not state.paws_ready and #payload == 0
				and bitand(flags, TH_ACK) ~= 0 then
			local acked = (tcp.th_ack - (state.paws_client0 or 0)) % SEQ_SPACE
			if state.paws_client0 and acked >= hold then
				send_fakes(desync, {
					mode = state.paws_effmode or mode,
					total = tonumber(desync.arg.total) or DEF_TOTAL,
					seg = tonumber(desync.arg.seg) or DEF_SEG,
					tsback = tonumber(desync.arg.tsback) or DEF_TSBACK,
					seqoff = tonumber(desync.arg.seqoff) or DEF_SEQOFF,
					banner = desync.arg.banner or DEF_BANNER,
				})
				state.paws_ready = true
				local sent = flush_tail(desync, state)
				DLOG("paws: tail flushed "..sent)
			end
			return VERDICT_PASS
		end
		if state.paws_ok and state.paws_ready and #payload > 0 and state.paws_sisn then
			local sh = tonumber(desync.arg.sh) or DEF_SH
			local lim = tonumber(desync.arg.shlimit) or DEF_SHLIMIT
			local offset = (tcp.th_seq - (state.paws_sisn + 1)) % SEQ_SPACE
			if sh > 0 and offset < lim then
				for off = 0, #payload - 1, sh do
					if not rawsend_payload_segmented(desync, payload:sub(off + 1, off + sh), off) then
						return VERDICT_PASS
					end
				end
				DLOG("paws: sh chopped "..#payload.." by "..sh.." at "..offset)
				return VERDICT_DROP
			end
		end
		return VERDICT_PASS
	end

	-- iOS в профиле v3: только фрагментация ответа, без придержания и служебного потока.
	if ios_mode ~= "all" and #payload == 0 and bitand(flags, TH_SYN + TH_ACK) == TH_SYN and is_ios_syn(tcp) then
		state.paws_ios = true
		DLOG("paws: ios client")
		return VERDICT_PASS
	end

	-- Входящие данные клиента.
	if #payload == 0 or not state.paws_client0 or not state.paws_ok then return VERDICT_PASS end
	if state.paws_ready then return VERDICT_PASS end
	local offset = (tcp.th_seq - state.paws_client0) % SEQ_SPACE
	if not state.paws_hold then
		if offset ~= 0 or #payload <= hold then return VERDICT_PASS end
		local head = payload:sub(1, hold)
		if not rawsend_payload_segmented(desync, head) then return VERDICT_PASS end
		if not stash(state, dis, payload:sub(hold + 1), hold) then return VERDICT_PASS end
		state.paws_hold = true
		DLOG("paws: hold "..hold.." of "..#payload)
		return VERDICT_DROP
	end
	if stash(state, dis, payload, 0) then return VERDICT_DROP end
	state.paws_ready = true
	flush_tail(desync, state)
	return VERDICT_PASS
end
LUAEOF
    [ "$?" -eq 0 ] || return 1
    [ "$_dst" != "$ZAPRET2_LUA" ] || log_success "Lua скрипт записан: ${ZAPRET2_LUA} (v3 hold=${_hold} total=${_total} sh=${_chop})"
}

# ── Запись Lua-скрипта по текущему профилю ──────────────────
zapret2_write_lua() {
    case "${ZAPRET2_PROFILE:-v1}" in
        v3) zapret2_write_paws_lua "$@" ;;
        v2) zapret2_write_v2_lua "$@" ;;
        *)  zapret2_write_v1_lua "$@" ;;
    esac
}

# Обновление Lua у уже установленного zapret2: если скрипт отличается от
# текущего, подменяем файл и перезапускаем службу. Нужно тем, кто обновил
# менеджер, но не трогал настройки: без этого старая копия Lua остаётся жить.
zapret2_refresh_lua() {
    [ "${ZAPRET2_APPLIED:-false}" = "true" ] || return 0
    [ -f "$ZAPRET2_LUA" ] || return 0
    local _tmp
    _tmp=$(mktemp 2>/dev/null) || return 0
    zapret2_write_lua "$_tmp" >/dev/null 2>&1 || { rm -f "$_tmp"; return 0; }
    if cmp -s "$_tmp" "$ZAPRET2_LUA"; then
        rm -f "$_tmp"
        return 0
    fi
    if install -m 644 "$_tmp" "$ZAPRET2_LUA"; then
        rm -f "$_tmp"
        log_info "Lua скрипт обновлён, zapret2 перезапускается"
        systemctl restart "$ZAPRET2_SERVICE" 2>/dev/null || true
    else
        rm -f "$_tmp"
        log_warning "Не удалось обновить Lua скрипт: ${ZAPRET2_LUA}"
    fi
}

# ── Создание systemd сервиса для Zapret2 ────────────────────
zapret2_write_service() {
    local _nft_script="/usr/local/sbin/mtpr-zapret2-start.sh"
    local _port
    _port="$(zapret2_nft_port_spec)"
    local _ct_mark="0x00040000"
    local _combined_mark
    printf -v _combined_mark '0x%08x' "$(( ZAPRET2_FWMARK | _ct_mark ))"

    [ "$DETECTED_NETWORK_READY" = "true" ] || detect_network_mode
    local _is_bridge="false"
    if [ "${DETECTED_NETWORK_MODE:-}" = "bridge" ] || [ "${NFT_HOOK:-input}" = "forward" ]; then
        _is_bridge="true"
    fi
    [ "${ZAPRET2_PROFILE:-v1}" = "v3" ] && _port="$(zapret2_nft_port_spec "$(zapret2_v3_bridge_filter_ports "$(zapret2_filter_ports)")")"
    local _is_precise="false"
    if [ "${DOCKER_BRIDGE_MODE:-simple}" = "precise" ]; then
        _is_precise="true"
    fi
    local _container="${DETECTED_CONTAINER:-}"

    cat > "$_nft_script" << NFTSTART
#!/bin/bash
set -e

TABLE="${ZAPRET2_NFT_TABLE}"
FWMARK="${ZAPRET2_FWMARK}"
PORT="${_port}"
QNUM="${ZAPRET2_QNUM}"
PROFILE="${ZAPRET2_PROFILE:-v1}"
V3_RULES_REV=3
CT_MARK="${_ct_mark}"
COMBINED_MARK="${_combined_mark}"
# Потолок пакетов соединения в очереди; пусто — без потолка.
LIMIT_MATCH="$(zapret2_limit_match)"
IS_BRIDGE="${_is_bridge}"
IS_PRECISE="${_is_precise}"
CONTAINER="${_container}"

# Учёт пакетов conntrack обязателен для правил v3.
if [ "\$PROFILE" = v3 ]; then
    modprobe nf_conntrack 2>/dev/null || true
    modprobe nf_conntrack_netlink 2>/dev/null || true
    sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null || {
        echo "Zapret2: не удалось включить учёт пакетов conntrack" >&2
        exit 1
    }
fi

# Удаляем старую таблицу если есть
nft delete table ip "\$TABLE" 2>/dev/null || true

# Применяем NFT правила
nft add table ip "\$TABLE"

nft "add chain ip \$TABLE predefrag { type filter hook output priority -401; policy accept; }"
# В v1 iOS-пакеты метятся на выходе и принимаются по combined mark.
# В v2 iOS-обхода нет: очередь просто пропускает уже помеченные пакеты.
if [ "\$PROFILE" = "v1" ]; then
    nft "add rule ip \$TABLE predefrag meta mark \$COMBINED_MARK counter accept"
fi
nft "add rule ip \$TABLE predefrag meta mark and \$FWMARK != 0x00000000 counter notrack"

if [ "\$PROFILE" = "v1" ]; then
    nft "add chain ip \$TABLE output { type route hook output priority mangle; policy accept; }"
    nft "add rule ip \$TABLE output meta mark and \$COMBINED_MARK == \$COMBINED_MARK ct mark set \$CT_MARK counter accept"
fi

if [ "\$IS_BRIDGE" = "true" ]; then
    DADDR_MATCH=""
    SADDR_MATCH=""
    REPLY_ADDR=""
    if [ "\$IS_PRECISE" = "true" ] && [ -n "\$CONTAINER" ]; then
        CIP=""
        for i in \$(seq 1 30); do
            RUNNING="\$(docker inspect -f '{{.State.Running}}' "\$CONTAINER" 2>/dev/null || true)"
            if [ "\$RUNNING" = "true" ]; then
                CIP="\$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{"\n"}}{{end}}' "\$CONTAINER" 2>/dev/null | awk 'NF' | paste -sd ',' -)"
                [ -n "\$CIP" ] && break
            fi
            sleep 1
        done
        if [ -n "\$CIP" ]; then
            DADDR_MATCH="ip daddr { \$CIP } "
            SADDR_MATCH="ip saddr { \$CIP } "
            REPLY_ADDR="ct reply ip saddr { \$CIP } "
            echo "MEKO MTProto: zapret2 bridge precise, IP контейнера \$CIP"
        else
            echo "MEKO MTProto: не удалось определить IP контейнера \$CONTAINER, правила без ip daddr/saddr" >&2
        fi
    fi

    nft "add chain ip \$TABLE forward { type filter hook forward priority mangle; policy accept; }"
    [ "\$PROFILE" = v3 ] || nft "add rule ip \$TABLE forward ct state invalid counter drop"
    if [ "\$PROFILE" = "v1" ]; then
        nft "add rule ip \$TABLE forward ct mark \$CT_MARK counter accept"
    fi
    [ -z "\$LIMIT_MATCH" ] || nft "add rule ip \$TABLE forward \$LIMIT_MATCH counter accept"
    if [ "\$PROFILE" = v3 ]; then
        nft "add rule ip \$TABLE forward \${DADDR_MATCH}tcp dport \$PORT ct state invalid counter drop"
        nft "add rule ip \$TABLE forward \${SADDR_MATCH}tcp sport \$PORT ct state invalid counter drop"
        nft "add rule ip \$TABLE forward \${DADDR_MATCH}meta mark and \$FWMARK == 0x00000000 tcp dport \$PORT ct direction original ct original packets 1-40 counter queue num \$QNUM bypass"
        nft "add chain ip \$TABLE postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }"
        nft "add rule ip \$TABLE postrouting meta iif != 0 meta mark and \$FWMARK == 0x00000000 meta l4proto tcp ct direction reply \${REPLY_ADDR}ct reply proto-src \$PORT ct reply packets 1-40 counter queue num \$QNUM bypass"
    else
        nft "add rule ip \$TABLE forward \${DADDR_MATCH}meta mark and \$FWMARK == 0x00000000 tcp dport \$PORT counter queue num \$QNUM bypass"
        nft "add rule ip \$TABLE forward \${SADDR_MATCH}meta mark and \$FWMARK == 0x00000000 tcp sport \$PORT counter queue num \$QNUM bypass"
    fi
else
    nft "add chain ip \$TABLE postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }"
    if [ "\$PROFILE" = "v1" ]; then
        nft "add rule ip \$TABLE postrouting ct mark \$CT_MARK counter accept"
    fi
    [ -z "\$LIMIT_MATCH" ] || nft "add rule ip \$TABLE postrouting \$LIMIT_MATCH counter accept"
    if [ "\$PROFILE" = v3 ]; then
        nft "add rule ip \$TABLE postrouting meta mark and \$FWMARK == 0x00000000 tcp sport \$PORT ct direction reply ct reply packets 1-40 counter queue num \$QNUM bypass"
    else
        nft "add rule ip \$TABLE postrouting meta mark and \$FWMARK == 0x00000000 tcp sport \$PORT counter queue num \$QNUM bypass"
    fi

    nft "add chain ip \$TABLE prerouting { type filter hook prerouting priority mangle; policy accept; }"
    [ "\$PROFILE" = v3 ] || nft "add rule ip \$TABLE prerouting ct state invalid counter drop"
    if [ "\$PROFILE" = "v1" ]; then
        nft "add rule ip \$TABLE prerouting ct mark \$CT_MARK counter accept"
    fi
    [ -z "\$LIMIT_MATCH" ] || nft "add rule ip \$TABLE prerouting \$LIMIT_MATCH counter accept"
    if [ "\$PROFILE" = v3 ]; then
        nft "add rule ip \$TABLE prerouting tcp dport \$PORT ct state invalid counter drop"
        nft "add rule ip \$TABLE prerouting meta mark and \$FWMARK == 0x00000000 tcp dport \$PORT ct direction original ct original packets 1-40 counter queue num \$QNUM bypass"
    else
        nft "add rule ip \$TABLE prerouting meta mark and \$FWMARK == 0x00000000 tcp dport \$PORT counter queue num \$QNUM bypass"
    fi
fi

echo "MEKO MTProto: NFT table \$TABLE applied (port=\$PORT qnum=\$QNUM fwmark=\$FWMARK ctmark=\$CT_MARK profile=\$PROFILE bridge=\$IS_BRIDGE precise=\$IS_PRECISE)"

# Учёт пакетов conntrack для потолка очереди (без него правило молча не работает)
[ -z "\$LIMIT_MATCH" ] || sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null 2>&1 || true

# Запускаем nfqws2
exec ${ZAPRET2_BIN} @${ZAPRET2_CONF}
NFTSTART
    chmod +x "$_nft_script"

    cat > "/etc/systemd/system/${ZAPRET2_SERVICE}" << EOF
[Unit]
Description=MEKO MTProto Zapret2 fix
After=network-online.target nftables.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=$_nft_script
ExecStop=/usr/sbin/nft delete table ip ${ZAPRET2_NFT_TABLE}
Restart=on-failure
RestartSec=2
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

    chmod 644 "/etc/systemd/system/${ZAPRET2_SERVICE}"
    systemctl daemon-reload
    systemctl reset-failed "${ZAPRET2_SERVICE}" 2>/dev/null || true
    log_success "Служба создана: ${ZAPRET2_SERVICE}"

    # Если bridge+precise, запускаем watcher
    if [ "$_is_bridge" = "true" ] && [ "$_is_precise" = "true" ] && [ -n "$_container" ]; then
        generate_bridge_watch_script "$_nft_script"
        cat > "/etc/systemd/system/${WATCHER_UNIT}" << EOF
[Unit]
Description=MEKO MTProto Docker bridge watcher
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=${WATCHER_SCRIPT}
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
        systemctl daemon-reload
        systemctl enable "$WATCHER_UNIT" 2>/dev/null || true
        systemctl restart "$WATCHER_UNIT" 2>/dev/null || true
        log_success "Установлена watcher-служба для точного Docker-режима (zapret2)"
    fi
}

zapret2_write_all() {
    zapret2_write_conf
    zapret2_write_lua
    zapret2_write_service
}

# SYN limiter v2/v3 живёт в цепочке MTPR_SYNFIX, nft-вариант — в таблице
# inet telemt_limit. Проверяем оба, иначе при переходе v3 -> v4 лимитер
# остаётся включённым и рубит SYN раньше zapret2.
_syn_limiter_present() {
    [ "${NFT_SERVICE_ENABLED:-false}" = "true" ] && return 0
    nft list table inet "${NFT_TABLE:-telemt_limit}" >/dev/null 2>&1 && return 0
    iptables -t filter -S MTPR_SYNFIX >/dev/null 2>&1 && return 0
    return 1
}

# Файл запускают и самостоятельно (`bash zapret2_fix.sh`), тогда rules.sh
# не подключён и remove_syn_fix не существует — дочитываем его сами.
_syn_limiter_remove() {
    if ! declare -f remove_syn_fix >/dev/null 2>&1; then
        local _rules
        _rules="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)/rules.sh"
        [ -r "$_rules" ] && . "$_rules"
    fi
    if declare -f remove_syn_fix >/dev/null 2>&1; then
        remove_syn_fix
        return $?
    fi
    log_warning "remove_syn_fix недоступна — SYN limiter не отключён, возможен конфликт"
    return 1
}

# ── Определение IP контейнера для bridge+precise режима ─────
docker_container_ip() {
    local _container="$1"
    [ -n "$_container" ] || return 1
    command -v docker >/dev/null 2>&1 || return 1

    local _cip="" _running="" _i
    for _i in $(seq 1 30); do
        _running=$(docker inspect -f '{{.State.Running}}' "$_container" 2>/dev/null || true)
        if [ "$_running" = "true" ]; then
            _cip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{"\n"}}{{end}}' "$_container" 2>/dev/null | awk 'NF {print; exit}')
            [ -n "$_cip" ] && break
        fi
        sleep 1
    done
    [ -n "$_cip" ] || return 1
    printf '%s\n' "$_cip"
}

# Все адреса контейнера: у него столько сетей, сколько подключено.
docker_container_ips() {
    local _container="$1" _running="" _cips="" _i
    [ -n "$_container" ] || return 1
    command -v docker >/dev/null 2>&1 || return 1
    for _i in $(seq 1 30); do
        _running=$(docker inspect -f '{{.State.Running}}' "$_container" 2>/dev/null || true)
        if [ "$_running" = "true" ]; then
            _cips=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{"\n"}}{{end}}' "$_container" 2>/dev/null | awk 'NF' | paste -sd ',' -)
            [ -n "$_cips" ] && break
        fi
        sleep 1
    done
    [ -n "$_cips" ] || return 1
    printf '%s\n' "$_cips"
}

# ── Определение режима сети и Docker-контейнера прокси ──────
# Заполняет DETECTED_NETWORK_MODE (bridge|host) и DETECTED_CONTAINER.
# Мостовой режим: явно задан NFT_HOOK=forward либо найден контейнер,
# публикующий порт прокси наружу (docker ps --filter publish=<port>).
detect_network_mode() {
    DETECTED_NETWORK_MODE="host"
    DETECTED_CONTAINER=""
    DETECTED_NETWORK_READY="true"

    if [ "${NFT_HOOK:-input}" = "forward" ]; then
        DETECTED_NETWORK_MODE="bridge"
    fi

    command -v docker >/dev/null 2>&1 || {
        [ "$DETECTED_NETWORK_MODE" = "bridge" ] || log_warning "Docker не найден — режим сети: host"
        return 0
    }
    docker info >/dev/null 2>&1 || {
        [ "$DETECTED_NETWORK_MODE" = "bridge" ] || log_warning "Docker недоступен — режим сети: host"
        return 0
    }

    local _port="${SERVER_PORT:-443}"
    local _cid=""
    _cid=$(docker ps --filter "publish=${_port}" --format '{{.ID}}' 2>/dev/null | head -1)
    if [ -z "$_cid" ]; then
        # Порт может быть внутренним портом контейнера: внешний отличается
        # (например, -p 8443:443). Тогда контейнер ищем по expose.
        _cid=$(docker ps --filter "expose=${_port}" --format '{{.ID}}' 2>/dev/null | head -1)
    fi

    if [ -n "$_cid" ]; then
        DETECTED_CONTAINER="$_cid"
        DETECTED_NETWORK_MODE="bridge"
    fi
}

# ── nftables в системе ──────────────────────────────────────
# Чистый Debian/Ubuntu идёт без nftables, а стартовый скрипт службы начинается
# с `nft add table` — без пакета служба падает на «nft: command not found».
zapret2_ensure_nft() {
    # $1 = auto: автоустановка (CLI) — ставим сами, без вопросов.
    local _mode="${1:-ask}"
    command -v nft >/dev/null 2>&1 && return 0

    local _pm=""
    if command -v apt-get >/dev/null 2>&1; then
        _pm="apt-get"
    elif command -v dnf >/dev/null 2>&1; then
        _pm="dnf"
    elif command -v yum >/dev/null 2>&1; then
        _pm="yum"
    elif command -v zypper >/dev/null 2>&1; then
        _pm="zypper"
    elif command -v apk >/dev/null 2>&1; then
        _pm="apk"
    else
        log_error "В системе нет nftables, а чем ставить пакеты — не найти. Поставьте nftables вручную."
        return 1
    fi

    echo ""
    log_warning "В системе нет nftables."
    log_info "Без него zapret2 не запустится: стартовый скрипт падает на «nft: command not found»."
    log_info "Нужен пакет nftables, команда: ${_pm} install nftables"
    if [ "$_mode" != "auto" ]; then
        echo -en "  ${BOLD}Установить nftables сейчас? [Y/n]:${NC} "
        local _ans=""
        { read -r _ans </dev/tty; } 2>/dev/null || true
        if [[ "$_ans" =~ ^[nN]$ ]]; then
            log_error "Отменено: без nftables фикс не поставить."
            return 1
        fi
    fi

    local _rc=0
    log_info "Ставлю nftables через ${_pm}..."
    case "$_pm" in
        apt-get)
            apt-get update -qq || true
            DEBIAN_FRONTEND=noninteractive apt-get install -y nftables || _rc=$?
            ;;
        dnf)    dnf install -y nftables || _rc=$? ;;
        yum)    yum install -y nftables || _rc=$? ;;
        zypper) zypper --non-interactive install nftables || _rc=$? ;;
        apk)    apk add nftables || _rc=$? ;;
    esac

    if [ "$_rc" -ne 0 ] || ! command -v nft >/dev/null 2>&1; then
        log_error "nftables не установился (код ${_rc}). Причина — в выводе ${_pm} выше."
        log_info "Поставьте вручную: ${_pm} install nftables — и запустите установку снова."
        return 1
    fi
    log_success "nftables установлен"
}

# ── Применение NFT правил для Zapret2 ──────────────────────
zapret2_apply_nft() {
    zapret2_ensure_nft || return 1

    local _table="${ZAPRET2_NFT_TABLE}"
    local _fwmark="${ZAPRET2_FWMARK}"
    local _port _port_list
    _port_list="$(zapret2_filter_ports)"
    [ "${ZAPRET2_PROFILE:-v1}" = "v3" ] && _port_list="$(zapret2_v3_bridge_filter_ports "$_port_list")"
    _port="$(zapret2_nft_port_spec "$_port_list")"
    local _ct_mark="0x00040000"
    local _combined_mark
    printf -v _combined_mark '0x%08x' "$(( _fwmark | _ct_mark ))"

    local _limit
    _limit=$(zapret2_limit_match)

    if [ -z "$_port" ]; then
        log_error "Порт не задан — невозможно применить NFT правила zapret2"
        return 1
    fi

    zapret2_conntrack_acct || return 1

    nft delete table ip "$_table" 2>/dev/null || true
    nft add table ip "$_table"

    nft "add chain ip $_table predefrag { type filter hook output priority -401; policy accept; }"
    if [ "${ZAPRET2_PROFILE:-v1}" = "v1" ]; then
        nft "add rule ip $_table predefrag meta mark ${_combined_mark} counter accept"
    fi
    nft "add rule ip $_table predefrag meta mark and $_fwmark != 0x00000000 counter notrack"

    if [ "${ZAPRET2_PROFILE:-v1}" = "v1" ]; then
        nft "add chain ip $_table output { type route hook output priority mangle; policy accept; }"
        nft "add rule ip $_table output meta mark and ${_combined_mark} == ${_combined_mark} ct mark set ${_ct_mark} counter accept"
    fi

    [ "$DETECTED_NETWORK_READY" = "true" ] || detect_network_mode
    if [ "${DETECTED_NETWORK_MODE:-}" = "bridge" ] || [ "${NFT_HOOK:-input}" = "forward" ]; then
        local _daddr_match="" _saddr_match="" _reply_addr=""
        if [ "${DOCKER_BRIDGE_MODE:-simple}" = "precise" ]; then
            local _cips
            _cips=$(docker_container_ips "$DETECTED_CONTAINER" 2>/dev/null || true)
            if [ -n "$_cips" ]; then
                _daddr_match="ip daddr { ${_cips} } "
                _saddr_match="ip saddr { ${_cips} } "
                _reply_addr="ct reply ip saddr { ${_cips} } "
                log_info "Zapret2 bridge/precise: адреса контейнера ${_cips}"
            else
                log_warning "Zapret2 bridge/precise: IP контейнера не определён, правила будут без ip daddr/saddr"
            fi
        fi

        nft "add chain ip $_table forward { type filter hook forward priority mangle; policy accept; }"
        [ "${ZAPRET2_PROFILE:-v1}" = "v3" ] || nft "add rule ip $_table forward ct state invalid counter drop"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v1" ]; then
            nft "add rule ip $_table forward ct mark ${_ct_mark} counter accept"
        fi
        [ -z "$_limit" ] || nft "add rule ip $_table forward ${_limit} counter accept"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
            nft "add rule ip $_table forward ${_daddr_match}tcp dport ${_port} ct state invalid counter drop" || return 1
            nft "add rule ip $_table forward ${_saddr_match}tcp sport ${_port} ct state invalid counter drop" || return 1
            nft "add rule ip $_table forward ${_daddr_match}meta mark and $_fwmark == 0x00000000 tcp dport ${_port} ct direction original ct original packets 1-40 counter queue num ${ZAPRET2_QNUM} bypass" || return 1
            nft "add chain ip $_table postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }" || return 1
            nft "add rule ip $_table postrouting meta iif != 0 meta mark and $_fwmark == 0x00000000 meta l4proto tcp ct direction reply ${_reply_addr}ct reply proto-src ${_port} ct reply packets 1-40 counter queue num ${ZAPRET2_QNUM} bypass" || return 1
        else
            nft "add rule ip $_table forward ${_daddr_match}meta mark and $_fwmark == 0x00000000 tcp dport ${_port} counter queue num ${ZAPRET2_QNUM} bypass"
            nft "add rule ip $_table forward ${_saddr_match}meta mark and $_fwmark == 0x00000000 tcp sport ${_port} counter queue num ${ZAPRET2_QNUM} bypass"
        fi
        log_success "NFT таблица ${_table} применена для Docker bridge (forward: порты=${_port_list} qnum=${ZAPRET2_QNUM} fwmark=${_fwmark} ctmark=${_ct_mark})"
    else
        nft "add chain ip $_table postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v1" ]; then
            nft "add rule ip $_table postrouting ct mark ${_ct_mark} counter accept"
        fi
        [ -z "$_limit" ] || nft "add rule ip $_table postrouting ${_limit} counter accept"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
            nft "add rule ip $_table postrouting meta mark and $_fwmark == 0x00000000 tcp sport ${_port} ct direction reply ct reply packets 1-40 counter queue num ${ZAPRET2_QNUM} bypass" || return 1
        else
            nft "add rule ip $_table postrouting meta mark and $_fwmark == 0x00000000 tcp sport ${_port} counter queue num ${ZAPRET2_QNUM} bypass"
        fi

        nft "add chain ip $_table prerouting { type filter hook prerouting priority mangle; policy accept; }"
        [ "${ZAPRET2_PROFILE:-v1}" = "v3" ] || nft "add rule ip $_table prerouting ct state invalid counter drop"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v1" ]; then
            nft "add rule ip $_table prerouting ct mark ${_ct_mark} counter accept"
        fi
        [ -z "$_limit" ] || nft "add rule ip $_table prerouting ${_limit} counter accept"
        if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
            nft "add rule ip $_table prerouting tcp dport ${_port} ct state invalid counter drop" || return 1
            nft "add rule ip $_table prerouting meta mark and $_fwmark == 0x00000000 tcp dport ${_port} ct direction original ct original packets 1-40 counter queue num ${ZAPRET2_QNUM} bypass" || return 1
        else
            nft "add rule ip $_table prerouting meta mark and $_fwmark == 0x00000000 tcp dport ${_port} counter queue num ${ZAPRET2_QNUM} bypass"
        fi
        log_success "NFT таблица ${_table} применена (порты=${_port_list} qnum=${ZAPRET2_QNUM} fwmark=${_fwmark} ctmark=${_ct_mark} профиль=${ZAPRET2_PROFILE:-v1})"
    fi

    zapret2_conntrack_acct
}

# ── Удаление NFT правил Zapret2 ─────────────────────────────
zapret2_remove_nft() {
    nft delete table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || true
    log_success "NFT таблица ${ZAPRET2_NFT_TABLE} удалена"
}

# ── Запуск Zapret2 ───────────────────────────────────────────
zapret2_start() {
    if [ ! -x "$ZAPRET2_BIN" ]; then
        log_error "Бинарник nfqws2 не найден: ${ZAPRET2_BIN}"
        return 1
    fi
    systemctl daemon-reload
    systemctl enable --now "$ZAPRET2_SERVICE" >/dev/null 2>&1 || true
    sleep 1

    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null; then
        ZAPRET2_SERVICE_ENABLED="true"
        save_settings
        log_success "zapret2 запущен и добавлен в автозапуск"
    else
        log_error "zapret2 не запустился"
        journalctl -u "$ZAPRET2_SERVICE" -n 10 --no-pager 2>/dev/null || true
        return 1
    fi
}

# ── Запуск существующего (если остановлен) ──────────────────
zapret2_start_existing() {
    if [ "${ZAPRET2_APPLIED:-false}" != "true" ] || [ ! -x "$ZAPRET2_BIN" ]; then
        log_error "Zapret2 не установлен — используйте [1] Установить"
        return 1
    fi
    systemctl daemon-reload
    systemctl enable "$ZAPRET2_SERVICE" >/dev/null 2>&1 || true
    zapret2_refresh_lua
    systemctl start "$ZAPRET2_SERVICE" 2>/dev/null || true
    sleep 1
    zapret2_apply_nft || return 1
    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null; then
        ZAPRET2_SERVICE_ENABLED="true"
        save_settings
        log_success "zapret2 запущен и NFT правила применены"
    else
        log_error "zapret2 не запустился"
        journalctl -u "$ZAPRET2_SERVICE" -n 10 --no-pager 2>/dev/null || true
        return 1
    fi
}

# ── Остановка Zapret2 ────────────────────────────────────────
zapret2_stop() {
    systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
    systemctl disable "$ZAPRET2_SERVICE" 2>/dev/null || true
    nft delete table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || true
    ZAPRET2_SERVICE_ENABLED="false"
    save_settings
    log_success "zapret2 остановлен"
}

# ── Проверка wscale и расчёт win ACK ──────────────────────
zapret2_check_wscale() {
    local _mode="${1:-ask}"   # ask, show, auto
    local _target=1280
    local _max_allowed=1399

    local _rmem_max
    _rmem_max=$(sysctl -n net.core.rmem_max 2>/dev/null || echo "212992")
    local _tcp_rmem_max
    _tcp_rmem_max=$(sysctl -n net.ipv4.tcp_rmem 2>/dev/null | awk '{print $3}')
    [ -z "$_tcp_rmem_max" ] && _tcp_rmem_max="$_rmem_max"

    local _buf_size
    if [ "$_tcp_rmem_max" -gt "$_rmem_max" ]; then
        _buf_size="$_tcp_rmem_max"
    else
        _buf_size="$_rmem_max"
    fi

    local _wscale=0
    local _shifted="$_buf_size"
    while [ "$_shifted" -gt 65535 ]; do
        _wscale=$((_wscale + 1))
        _shifted=$((_buf_size >> _wscale))
    done

    local _scale=$((1 << _wscale))
    local _win_ack_rec=$(( _max_allowed / _scale ))
    [ "$_win_ack_rec" -lt 1 ] && _win_ack_rec=1
    local _real_win=$((_win_ack_rec * _scale))

    local _impossible="false"
    if [ $(( 1 * _scale )) -ge 1400 ]; then
        _impossible="true"
        _win_ack_rec=1
        _real_win=$(( 1 * _scale ))
    fi

    echo ""
    echo -e "  ${BOLD}=== Проверка TCP буфера / wscale ===${NC}"
    echo ""
    echo -e "  net.core.rmem_max:       ${_rmem_max}"
    echo -e "  net.ipv4.tcp_rmem (max): ${_tcp_rmem_max}"
    echo -e "  Буфер для расчёта:       ${_buf_size}"
    echo ""
    echo -e "  Рассчитанный wscale:     ${_wscale}"
    echo -e "  2^wscale (гранулярность):${_scale} байт"
    echo -e "  Целевое окно:            < 1400 байт (идеал ~${_target})"
    echo ""

    local _current_win_ack="${ZAPRET2_WIN_ACK:-10}"
    local _current_real=$((_current_win_ack * _scale))

    echo -e "  Текущий win ACK:         ${_current_win_ack}  → реальное окно: ${_current_real} байт"
    echo -e "  Рекомендуемый win ACK:   ${_win_ack_rec}  → реальное окно: ${_real_win} байт"
    echo ""

    if [ "$_impossible" = "true" ]; then
        echo -e "  ${RED}⚠ КРИТИЧНО: 2^wscale = ${_scale} байт — минимальный шаг окна${NC}"
        echo -e "  ${RED}  уже >= 1400 байт. Дробление ClientHello невозможно!${NC}"
        echo -e "  ${RED}  Нужно уменьшить net.core.rmem_max / net.ipv4.tcp_rmem${NC}"
        echo -e "  ${RED}  чтобы ядро выбрало меньший wscale.${NC}"
        echo ""
        echo -e "  ${YELLOW}Пример для wscale=7 (подходит для win ACK=10):${NC}"
        echo -e "  ${DIM}  sysctl -w net.core.rmem_max=8388608${NC}"
        echo -e "  ${DIM}  sysctl -w net.ipv4.tcp_rmem='4096 131072 8388608'${NC}"
        echo -e "  ${DIM}  # Затем перезапустите zapret2${NC}"
    elif [ "$_current_real" -ge 1400 ]; then
        echo -e "  ${RED}⚠ Реальное окно (${_current_real} байт) >= 1400 байт${NC}"
        echo -e "  ${RED}  Дробление ClientHello НЕ произойдёт — обход не будет работать!${NC}"
    elif [ "$_real_win" -ge 512 ] && [ "$_current_real" -lt 1400 ]; then
        echo -e "  ${GREEN}✓ Реальное окно (${_current_real} байт) < 1400 — дробление будет работать${NC}"
    elif [ "$_real_win" -lt 512 ]; then
        echo -e "  ${YELLOW}⚠ Реальное окно (${_real_win} байт) — очень маленькое, возможны проблемы${NC}"
    fi

    # ── Логика применения изменений ──────────────────────────
    if [ "$_impossible" != "true" ]; then
        if [ "$_current_real" -ge 1400 ] && [ "$_win_ack_rec" != "$_current_win_ack" ]; then
            if [ "$_mode" = "auto" ]; then
                echo ""
                log_info "Автоматически применяем win ACK: ${_current_win_ack} → ${_win_ack_rec}"
                ZAPRET2_WIN_ACK="$_win_ack_rec"
                save_settings
                zapret2_update_config
            # режим "ask" — интерактивное подтверждение (вызовы только show/auto)
            elif [ "$_mode" = "ask" ]; then
                echo ""
                echo -e "  ${BOLD}Необходимо изменить win ACK: ${_current_win_ack} → ${_win_ack_rec}${NC}"
                echo -e "  ${DIM}(реальное окно: ${_current_real} → ${_real_win} байт)${NC}"
                echo -en "  Применить? [Y/n]: "
                local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
                if [[ ! "$_yn" =~ ^[nN]$ ]]; then
                    ZAPRET2_WIN_ACK="$_win_ack_rec"
                    save_settings
                    log_success "win ACK установлен: ${_win_ack_rec} (реальное окно: ${_real_win} байт)"
                    zapret2_update_config
                else
                    log_info "Значение не изменено"
                fi
            fi
        elif [ "$_win_ack_rec" != "$_current_win_ack" ] && [ "$_current_real" -lt 1400 ]; then
            if [ "$_mode" = "auto" ]; then
                echo ""
                log_info "Автоматически оптимизируем win ACK: ${_current_win_ack} → ${_win_ack_rec}"
                ZAPRET2_WIN_ACK="$_win_ack_rec"
                save_settings
                zapret2_update_config
            # режим "ask" — интерактивная оптимизация (вызовы только show/auto)
            elif [ "$_mode" = "ask" ]; then
                echo ""
                echo -e "  ${DIM}Текущее значение работает, но можно оптимизировать:${NC}"
                echo -e "  ${DIM}win ACK ${_current_win_ack} (${_current_real} байт) → ${_win_ack_rec} (${_real_win} байт)${NC}"
                echo -en "  Оптимизировать? [y/N]: "
                local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
                if [[ "$_yn" =~ ^[yY]$ ]]; then
                    ZAPRET2_WIN_ACK="$_win_ack_rec"
                    save_settings
                    log_success "win ACK установлен: ${_win_ack_rec} (реальное окно: ${_real_win} байт)"
                    zapret2_update_config
                fi
            fi
        fi
    fi
}

# ── Установка Zapret2 (главная функция) ─────────────────────
zapret2_install() {
    echo ""
    echo -e "  ${CYAN}${BOLD}Zapret2 MTProto fix${NC}"
    echo ""
    echo -e "  ${DIM}Серверный обход для MTProto прокси.${NC}"
    echo -e "  ${DIM}Метод: disorder + badsum + TCP window control.${NC}"
    echo -e "  ${DIM}Работает на сервере — клиент ничего не ставит.${NC}"
    echo ""

    zapret2_ensure_nft || return 1

    echo -e "  ${BOLD}Текущие параметры:${NC}"
    echo -e "    out-range:   ${ZAPRET2_OUT_RANGE}  ${DIM}(сколько исходящих пакетов обрабатывать)${NC}"
    echo -e "    split len:   ${ZAPRET2_SPLIT_LEN}  ${DIM}(размер частей при разрезке ClientHello)${NC}"
    echo -e "    win SYN+ACK: ${ZAPRET2_WIN_SYNACK}  ${DIM}(TCP window в SYN+ACK)${NC}"
    echo -e "    win ACK:     ${ZAPRET2_WIN_ACK}  ${DIM}(TCP window в пустых ACK)${NC}"
    echo ""

    if [ "${ZAPRET2_APPLIED:-false}" = "true" ] && [ -x "$ZAPRET2_BIN" ]; then
        echo -e "  ${YELLOW}Zapret2 уже установлен. Переустановить?${NC}"
        echo -en "  ${BOLD}Продолжить? [Y/n]:${NC} "
        local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
        [[ "$_yn" =~ ^[nN]$ ]] && { log_info "Отменено"; return 0; }
    fi

    # ── Запрос порта ──────────────────────────────────────────
    echo ""
    echo -en "  ${NC}${BOLD}Введите порт для Zapret2 fix ${GREEN}${BOLD}(Enter - 443; можно список: 443, 9443)${NC}${BOLD}:${NC} "
    local _user_port; { read -r _user_port </dev/tty; } 2>/dev/null || true
    _user_port="${_user_port//[[:space:]]/}"
    if [ -z "$_user_port" ]; then
        _user_port="443"
    elif ! zapret2_validate_extra_ports "$_user_port"; then
        log_error "Некорректный порт. Использую 443"
        _user_port="443"
    fi
    case "$_user_port" in
        *,*) SERVER_PORT="${_user_port%%,*}"; ZAPRET2_EXTRA_PORTS="${_user_port#*,}" ;;
        *)   SERVER_PORT="$_user_port"; ZAPRET2_EXTRA_PORTS="" ;;
    esac
    save_settings
    log_info "Порты установлены: $(zapret2_filter_ports)"

    # ── Профиль Zapret2 ──────────────────────────────────────
    echo ""
    echo -e "  ${BOLD}Профиль Zapret2:${NC}"
    echo -e "    ${GREEN}[1]${NC} v1 — старый (out-range + подгонка win ACK)"
    echo -e "    ${CYAN}[2]${NC} v2 — окно по wscale"
    echo -e "    ${CYAN}[3]${NC} v3 — ios+all, рукопожатие и служебный поток (по умолчанию)"
    echo -en "  ${BOLD}Выбор [1/2/3, Enter - v3]:${NC} "
    local _prof_in; { read -r _prof_in </dev/tty; } 2>/dev/null || true
    case "$_prof_in" in
        ""|3|v3|V3) ZAPRET2_PROFILE="v3" ;;
        1|v1|V1)    ZAPRET2_PROFILE="v1" ;;
        2|v2|V2)    ZAPRET2_PROFILE="v2" ;;
        *)
            log_warning "Неверный выбор, ставлю v3"
            ZAPRET2_PROFILE="v3"
            ;;
    esac
    [ "$ZAPRET2_PROFILE" = "v3" ] || ZAPRET2_PREV_PROFILE="$ZAPRET2_PROFILE"
    save_settings
    log_info "Профиль Zapret2: ${ZAPRET2_PROFILE}"

    echo -en "  ${BOLD}Скачать и установить zapret2 bundle? [Y/n]:${NC} "
    local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
    [[ "$_yn" =~ ^[nN]$ ]] && { log_info "Отменено"; return 0; }

    zapret2_download_bundle || return 1

    # Zapret2 fix заменяет SYN limiter — отключаем его если активен
    local _had_limiter="false"
    local _had_limiter_service="false"
    local _limiter_ports=""
    if _syn_limiter_present; then
        _had_limiter="true"
        _limiter_ports="$(cat "$PORT_FILE" 2>/dev/null || true)"
        [ -z "$_limiter_ports" ] && _limiter_ports="${SERVER_PORT:-443}"
        [ "${NFT_SERVICE_ENABLED:-false}" = "true" ] && _had_limiter_service="true"
        echo ""
        echo -e "  ${YELLOW}⚠ SYN limiter активен.${NC}"
        echo -e "  ${DIM}Zapret2 fix работает на уровне пакетов и заменяет SYN limiter.${NC}"
        echo -e "  ${DIM}Использование обоих одновременно не рекомендуется.${NC}"
        echo ""
        echo -en "  ${BOLD}Отключить SYN limiter? [Y/n]:${NC} "
        local _yn_syn; { read -r _yn_syn </dev/tty; } 2>/dev/null || true
        if [[ ! "$_yn_syn" =~ ^[nN]$ ]]; then
            if _syn_limiter_remove; then
                log_success "SYN limiter отключён"
            else
                _had_limiter="false"
                _had_limiter_service="false"
            fi
        else
            _had_limiter="false"
            _had_limiter_service="false"
            log_warning "SYN limiter оставлен — возможны конфликты"
        fi
    fi

    # Если переустановка — останавливаем работающую службу zapret2 перед проверкой очереди
    if [ "${ZAPRET2_APPLIED:-false}" = "true" ] || systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
        log_info "Остановка службы $ZAPRET2_SERVICE для переустановки..."
        systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
        nft delete table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || true
        pkill -f "$ZAPRET2_BIN" 2>/dev/null || true
        sleep 1
    fi

    # Проверяем занятость NFQUEUE
    if zapret2_queue_in_use "${ZAPRET2_QNUM}"; then
        local _old_q="$ZAPRET2_QNUM"
        local _new_q
        _new_q=$(zapret2_find_free_queue 250 299)
        [ -z "$_new_q" ] && _new_q=$(zapret2_find_free_queue 201 249)

        if [ -n "$_new_q" ]; then
            log_warning "NFQUEUE ${_old_q} уже занята"
            ZAPRET2_QNUM="$_new_q"
            save_settings
            log_success "Выбрана свободная очередь: ${ZAPRET2_QNUM}"
        else
            log_error "Не удалось найти свободную NFQUEUE в диапазоне 201..299"
            return 1
        fi
    fi

    zapret2_write_all

    if ! zapret2_start; then
        log_warning "zapret2 не запустился — выполняю откат"
        zapret2_cleanup_failed_install || true

        if [ "${_had_limiter:-false}" = "true" ]; then
            log_info "Возвращаю SYN limiter..."
            if declare -f install_nft_auto >/dev/null 2>&1; then
                install_nft_auto "${_limiter_ports:-443}" || log_warning "Не удалось вернуть SYN limiter"
            else
                log_warning "install_nft_auto недоступна — SYN limiter не возвращён"
            fi
        fi

        return 1
    fi

    ZAPRET2_APPLIED="true"
    ZAPRET2_SERVICE_ENABLED="true"
    save_settings

    # Менеджер показывает порт из этого файла; пишем после успешного запуска,
    # чтобы отменённая или упавшая установка его не оставляла.
    mkdir -p "$(dirname "$PORT_FILE")"
    echo "${_user_port:-${SERVER_PORT:-443}}" >"$PORT_FILE"

    # контрольная проверка
    if systemctl is-enabled "$ZAPRET2_SERVICE" >/dev/null 2>&1; then
        log_success "Автозапуск ${ZAPRET2_SERVICE} включён"
    else
        log_warning "Автозапуск ${ZAPRET2_SERVICE} не включился"
    fi

    # проверка wscale: если окно мешает дроблению — предложить поправить.
    # В v2 окно пересчитывается в lua от wscale, подгонка не нужна.
    if [ "$ZAPRET2_PROFILE" = "v1" ]; then
        zapret2_check_wscale "ask"
    fi

    echo ""
    log_success "Zapret2 MTProto fix установлен и запущен"
    echo ""
    echo -e "  ${BOLD}Что было сделано:${NC}"
    echo -e "    ${GREEN}✓${NC} Скачан и установлен nfqws2 в ${ZAPRET2_DIR}"
    echo -e "    ${GREEN}✓${NC} Создан конфиг ${ZAPRET2_CONF}"
    echo -e "    ${GREEN}✓${NC} Создан Lua скрипт ${ZAPRET2_LUA}"
    echo -e "    ${GREEN}✓${NC} Создана и запущена служба ${ZAPRET2_SERVICE}"
    echo -e "    ${GREEN}✓${NC} Применена NFT таблица ip ${ZAPRET2_NFT_TABLE}"
    echo ""
    echo -e "  ${DIM}Параметры можно изменить в меню [z] → Настройки.${NC}"
}

# ── Удаление Zapret2 ─────────────────────────────────────────
zapret2_remove() {
    if [ "${ZAPRET2_APPLIED:-false}" != "true" ]; then
        log_info "Zapret2 не установлен"
        return 0
    fi
    echo ""
    echo -e "  ${RED}${BOLD}Удаление Zapret2 MTProto fix${NC}"
    echo ""
    echo -e "  ${DIM}Будет удалено:${NC}"
    echo -e "  ${DIM}- Служба ${ZAPRET2_SERVICE}${NC}"
    echo -e "  ${DIM}- NFT таблица ip ${ZAPRET2_NFT_TABLE}${NC}"
    echo -e "  ${DIM}- Конфиг ${ZAPRET2_CONF}${NC}"
    echo -e "  ${DIM}- Lua скрипт ${ZAPRET2_LUA}${NC}"
    echo -e "  ${DIM}- Директория ${ZAPRET2_DIR}${NC}"
    echo ""
    echo -en "  ${BOLD}Продолжить? [y/N]:${NC} "
    local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
    [[ "$_yn" =~ ^[yY]$ ]] || { log_info "Отменено"; return 0; }

    zapret2_stop
    systemctl disable "$ZAPRET2_SERVICE" 2>/dev/null || true
    rm -f "/etc/systemd/system/${ZAPRET2_SERVICE}"
    rm -f "/usr/local/sbin/mtpr-zapret2-start.sh"
    systemctl daemon-reload 2>/dev/null || true
    systemctl reset-failed "$ZAPRET2_SERVICE" 2>/dev/null || true
    rm -f "$ZAPRET2_CONF"
    rm -f "$ZAPRET2_LUA"
    rm -rf "$ZAPRET2_DIR"
    rm -rf "$ZAPRET2_ETC_DIR"

    ZAPRET2_APPLIED="false"
    ZAPRET2_SERVICE_ENABLED="false"
    save_settings
    # Файл порта ведёт менеджер: после снятия фикса он не должен показывать
    # порт, на котором больше ничего не открыто.
    rm -f "$PORT_FILE"

    log_success "Zapret2 MTProto fix полностью удалён"
}

# ── Обновление конфигурации Zapret2 (пересоздаёт службу и NFT) ──
zapret2_update_config() {
    if [ "${ZAPRET2_APPLIED:-false}" != "true" ]; then
        log_warning "Zapret2 не установлен"
        return 1
    fi
    case "${ZAPRET2_PROFILE:-v1}" in
        v2) zapret2_validate_v2 && zapret2_validate_v2_extra ||
            { log_error "Параметры v2 некорректны: 1 <= len < win <= 1400, release 1..65535, iOS exclude|split|normal, MSS 64..1460"; return 1; } ;;
        v3) zapret2_validate_v3 ||
            { log_error "Параметры v3 некорректны: hold 100..4000, total 0 или 4096..200000, sh 0 или 32..1460"; return 1; } ;;
    esac
    local _was_active="false"
    systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1 && _was_active="true"

    zapret2_write_all
    systemctl daemon-reload
    systemctl enable "$ZAPRET2_SERVICE" >/dev/null 2>&1 || true
    if [ "$_was_active" != "true" ]; then
        log_info "Служба остановлена — изменения применятся при следующем запуске"
        return 0
    fi
    systemctl restart "$ZAPRET2_SERVICE" 2>/dev/null || true
    sleep 1
    zapret2_apply_nft
    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null; then
        log_success "Конфигурация обновлена, zapret2 перезапущен, NFT правила переприменены"
    else
        log_error "zapret2 не запустился после обновления конфигурации"
        journalctl -u "$ZAPRET2_SERVICE" -n 10 --no-pager 2>/dev/null || true
        return 1
    fi
}

# ── Переключение профиля Zapret2 (v1 / v2 / v3) ──────────────
zapret2_set_profile() {
    local _new="${1:-}"
    case "$_new" in
        v1|v2|v3) ;;
        *) log_error "Профиль должен быть v1, v2 или v3"; return 1 ;;
    esac
    if [ "$_new" = "${ZAPRET2_PROFILE:-v1}" ]; then
        log_info "Уже выбран профиль ${_new}"
        return 0
    fi
    local _v2_ok="true" _v3_ok="true"
    zapret2_validate_v2 && zapret2_validate_v2_extra || _v2_ok="false"
    zapret2_validate_v3 || _v3_ok="false"
    if [ "$_new" = "v2" ] && [ "$_v2_ok" != "true" ]; then
        log_error "Параметры v2 некорректны: нужно 1 <= len < win <= 1400, release 1..65535, iOS exclude|split|normal, MSS 64..1460 (win=${ZAPRET2_V2_WIN} len=${ZAPRET2_V2_LEN} release=${ZAPRET2_V2_RELEASE} mss=${ZAPRET2_IOS_MSS})"
        return 1
    fi
    if [ "$_new" = "v3" ] && [ "$_v3_ok" != "true" ]; then
        log_error "Параметры v3 некорректны: hold 100..4000, total 0 или 4096..200000, sh 0 или 32..1460 (hold=${ZAPRET2_V3_HOLD} total=${ZAPRET2_V3_TOTAL} sh=${ZAPRET2_V3_CHOP})"
        return 1
    fi

    local _old="${ZAPRET2_PROFILE:-v1}" _old_prev="${ZAPRET2_PREV_PROFILE:-v2}"
    if [ "$_new" = "v3" ] && [ "$_old" != "v3" ]; then
        ZAPRET2_PREV_PROFILE="$_old"
    elif [ "$_new" != "v3" ]; then
        ZAPRET2_PREV_PROFILE="$_new"
    fi
    if [ "${ZAPRET2_APPLIED:-false}" != "true" ]; then
        ZAPRET2_PROFILE="$_new"
        save_settings
        log_success "Профиль Zapret2: ${_new} (применится при установке)"
        return 0
    fi

    local _bk_dir _had_lua="false" _had_conf="false" _had_start="false"
    local _was_active="false"
    systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1 && _was_active="true"
    _bk_dir=$(mktemp -d 2>/dev/null) || { log_error "Не удалось создать временный каталог"; return 1; }
    if [ -f "$ZAPRET2_LUA" ]; then cp -a "$ZAPRET2_LUA" "$_bk_dir/mtproto.lua" && _had_lua="true"; fi
    if [ -f "$ZAPRET2_CONF" ]; then cp -a "$ZAPRET2_CONF" "$_bk_dir/mtproto.conf" && _had_conf="true"; fi
    if [ -f /usr/local/sbin/mtpr-zapret2-start.sh ]; then
        cp -a /usr/local/sbin/mtpr-zapret2-start.sh "$_bk_dir/start.sh" && _had_start="true"
    fi

    log_info "Переключаю Zapret2: ${_old} -> ${_new}..."
    ZAPRET2_PROFILE="$_new"
    save_settings
    zapret2_write_all
    systemctl daemon-reload 2>/dev/null || true

    # Служба была остановлена вручную — не поднимаем её ради смены профиля,
    # новые конфиг/lua применятся при следующем запуске.
    if [ "$_was_active" != "true" ]; then
        rm -rf "$_bk_dir"
        log_success "Профиль Zapret2 переключён на ${_new} (служба остановлена, применится при запуске)"
        return 0
    fi

    systemctl restart "$ZAPRET2_SERVICE" 2>/dev/null || true
    sleep 1
    zapret2_apply_nft >/dev/null 2>&1 || true

    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
        rm -rf "$_bk_dir"
        log_success "Zapret2 переключён на профиль ${_new}"
        return 0
    fi

    log_error "Профиль ${_new} не запустился — возвращаю ${_old}"
    ZAPRET2_PROFILE="$_old"
    ZAPRET2_PREV_PROFILE="$_old_prev"
    save_settings
    [ "$_had_lua" = "true" ] && cp -a "$_bk_dir/mtproto.lua" "$ZAPRET2_LUA"
    [ "$_had_conf" = "true" ] && cp -a "$_bk_dir/mtproto.conf" "$ZAPRET2_CONF"
    [ "$_had_start" = "true" ] && cp -a "$_bk_dir/start.sh" /usr/local/sbin/mtpr-zapret2-start.sh
    rm -rf "$_bk_dir"
    systemctl daemon-reload 2>/dev/null || true
    systemctl restart "$ZAPRET2_SERVICE" 2>/dev/null || true
    sleep 1
    zapret2_apply_nft >/dev/null 2>&1 || true
    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
        log_success "Откат на ${_old} выполнен"
    else
        log_error "Откат не помог, служба не работает — смотрите journalctl -u ${ZAPRET2_SERVICE}"
    fi
    return 1
}

# ── Меню настроек Zapret2 ────────────────────────────────────
show_zapret2_settings_menu() {
    while true; do
        clear 2>/dev/null || true
        echo -e "  ${BOLD}Настройки Zapret2 MTProto fix${NC}"
        echo ""
        echo -e "  ${DIM}Изменение параметров автоматически перезаписывает конфиг и Lua,${NC}"
        echo -e "  ${DIM}затем перезапускает zapret2.${NC}"
        echo ""
        echo -e "  ${DIM}[1]${NC} out-range  [${ZAPRET2_OUT_RANGE}]"
        echo -e "        ${DIM}Формат: -<режим><число>  Примеры: -n5  -s1  -d2${NC}"
        echo -e "  ${DIM}[2]${NC} split len  [${ZAPRET2_SPLIT_LEN}]  ${DIM}(50..1000)${NC}"
        echo -e "  ${DIM}[3]${NC} win SYN+ACK [${ZAPRET2_WIN_SYNACK}]  ${DIM}(10..65535)${NC}"
        echo -e "  ${DIM}[4]${NC} win ACK     [${ZAPRET2_WIN_ACK}]  ${DIM}(1..65535)${NC}"
        echo -e "  ${DIM}[5]${NC} in-range    [${ZAPRET2_IN_RANGE}]"
        echo -e "  ${DIM}[6]${NC} NFQUEUE num [${ZAPRET2_QNUM}]  ${DIM}(0..65535)${NC}"
        echo -e "  ${DIM}[7]${NC} fwmark      [${ZAPRET2_FWMARK}]"
        echo -e "  ${DIM}[8]${NC} Debug лог   [$([ "${ZAPRET2_DEBUG:-false}" = "true" ] && echo "включён" || echo "выключен")]"
        echo -e "  ${DIM}[9]${NC} потолок пакетов в очереди [${ZAPRET2_QUEUE_LIMIT}]  ${DIM}(0 — без потолка)${NC}"
        echo ""
        echo -e "  ${DIM}[p]${NC} профиль Zapret2 [${ZAPRET2_PROFILE}]  ${DIM}(v1 — старый, v2 — бета, v3 — ios+all)${NC}"
        echo -e "  ${DIM}[10]${NC} v2: win [${ZAPRET2_V2_WIN}]  ${DIM}(1..1400)${NC}"
        echo -e "  ${DIM}[11]${NC} v2: split len [${ZAPRET2_V2_LEN}]  ${DIM}(1..win-1)${NC}"
        echo -e "  ${DIM}[12]${NC} v2: порог окна [${ZAPRET2_V2_RELEASE}]  ${DIM}(1..65535)${NC}"
        echo -e "  ${DIM}[13]${NC} iOS-режим [${ZAPRET2_IOS}]  MSS [${ZAPRET2_IOS_MSS}]"
        echo -e "  ${DIM}[14]${NC} IP-исключения Zapret2"
        echo -e "  ${DIM}[15]${NC} v3: ${DIM}$([ "$ZAPRET2_PROFILE" = v3 ] && echo "выключить (вернуть ${ZAPRET2_PREV_PROFILE})" || echo "включить")${NC}"
        echo -e "  ${DIM}[16]${NC} v3: hold [${ZAPRET2_V3_HOLD}] total [${ZAPRET2_V3_TOTAL}] sh [${ZAPRET2_V3_CHOP}]"
        echo ""
        echo -e "  ${DIM}[0]${NC} вернуться"
        echo ""
        echo -en "  Выбор: "
        local _choice; { read -r _choice </dev/tty; } 2>/dev/null || true
        case "$_choice" in
            1)
                echo -en "  out-range [${ZAPRET2_OUT_RANGE}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                [ -n "$_v" ] && { ZAPRET2_OUT_RANGE="$_v"; save_settings; zapret2_update_config; } ;;
            2)
                echo -en "  split len [${ZAPRET2_SPLIT_LEN}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 50 ] && [ "$_v" -le 1000 ]; then
                    ZAPRET2_SPLIT_LEN="$_v"; save_settings; zapret2_update_config
                elif [ -n "$_v" ]; then
                    log_error "Диапазон 50..1000"
                fi ;;
            3)
                echo -en "  win SYN+ACK [${ZAPRET2_WIN_SYNACK}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 10 ] && [ "$_v" -le 65535 ]; then
                    ZAPRET2_WIN_SYNACK="$_v"; save_settings; zapret2_update_config
                elif [ -n "$_v" ]; then
                    log_error "Диапазон 10..65535"
                fi ;;
            4)
                echo -en "  win ACK [${ZAPRET2_WIN_ACK}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 1 ] && [ "$_v" -le 65535 ]; then
                    ZAPRET2_WIN_ACK="$_v"; save_settings; zapret2_update_config
                elif [ -n "$_v" ]; then
                    log_error "Диапазон 1..65535"
                fi ;;
            5)
                echo -en "  in-range [${ZAPRET2_IN_RANGE}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                [ -n "$_v" ] && { ZAPRET2_IN_RANGE="$_v"; save_settings; zapret2_update_config; } ;;
            6)
                echo -en "  NFQUEUE num [${ZAPRET2_QNUM}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 0 ] && [ "$_v" -le 65535 ]; then
                    ZAPRET2_QNUM="$_v"; save_settings; zapret2_update_config
                elif [ -n "$_v" ]; then
                    log_error "Диапазон 0..65535"
                fi ;;
            7)
                echo -en "  fwmark [${ZAPRET2_FWMARK}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^0x[0-9a-fA-F]+$ ]]; then
                    ZAPRET2_FWMARK="$_v"; save_settings; zapret2_update_config
                elif [ -n "$_v" ]; then
                    log_error "Формат fwmark: 0x... (шестнадцатеричное, например 0x40000000)"
                fi ;;
            8)
                if [ "${ZAPRET2_DEBUG:-false}" = "true" ]; then
                    echo -en "  Выключить debug? [Y/n]: "
                    local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
                    [[ ! "$_yn" =~ ^[nN]$ ]] && { ZAPRET2_DEBUG="false"; save_settings; zapret2_update_config; }
                else
                    echo -e "  ${YELLOW}Debug лог будет записываться в ${ZAPRET2_DEBUG_LOG}${NC}"
                    echo -en "  Включить debug? [Y/n]: "
                    local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
                    [[ ! "$_yn" =~ ^[nN]$ ]] && { ZAPRET2_DEBUG="true"; save_settings; zapret2_update_config; }
                fi ;;
            9)
                echo -en "  Пакетов соединения в очереди [${ZAPRET2_QUEUE_LIMIT}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -le 100000 ]; then
                    ZAPRET2_QUEUE_LIMIT="$_v"; save_settings; zapret2_update_config
                elif [ -n "$_v" ]; then
                    log_error "Диапазон 0..100000 (0 — без потолка)"
                fi ;;
            p|P|з|З)
                echo -en "  Профиль [v1/v2/v3, сейчас ${ZAPRET2_PROFILE}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                case "$_v" in
                    v1|v2|v3) zapret2_set_profile "$_v" ;;
                    "") ;;
                    *) log_error "Допустимо: v1, v2 или v3" ;;
                esac ;;
            10)
                echo -en "  v2 win [${ZAPRET2_V2_WIN}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 2 ] && [ "$_v" -le 1400 ] && [ "$_v" -gt "$ZAPRET2_V2_LEN" ]; then
                    ZAPRET2_V2_WIN="$_v"; save_settings
                    if [ "$ZAPRET2_PROFILE" = "v2" ]; then zapret2_update_config; else log_info "Сохранено, применится в профиле v2"; fi
                elif [ -n "$_v" ]; then
                    log_error "Нужно 2..1400 и больше len (${ZAPRET2_V2_LEN})"
                fi ;;
            11)
                echo -en "  v2 split len [${ZAPRET2_V2_LEN}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 1 ] && [ "$_v" -lt "$ZAPRET2_V2_WIN" ]; then
                    ZAPRET2_V2_LEN="$_v"; save_settings
                    if [ "$ZAPRET2_PROFILE" = "v2" ]; then zapret2_update_config; else log_info "Сохранено, применится в профиле v2"; fi
                elif [ -n "$_v" ]; then
                    log_error "Нужно 1..win-1 (win=${ZAPRET2_V2_WIN})"
                fi ;;
            12)
                echo -en "  v2 порог окна [${ZAPRET2_V2_RELEASE}]: "
                local _v; { read -r _v </dev/tty; } 2>/dev/null || true
                if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$_v" -ge 1 ] && [ "$_v" -le 65535 ]; then
                    ZAPRET2_V2_RELEASE="$_v"; save_settings
                    if [ "$ZAPRET2_PROFILE" = "v2" ]; then zapret2_update_config; else log_info "Сохранено, применится в профиле v2"; fi
                elif [ -n "$_v" ]; then
                    log_error "Диапазон 1..65535"
                fi ;;
            13)
                echo -en "  iOS-режим [exclude/split/normal, сейчас ${ZAPRET2_IOS}]: "
                local _v _mss; { read -r _v </dev/tty; } 2>/dev/null || true
                case "$_v" in
                    exclude|split|normal) ZAPRET2_IOS="$_v" ;;
                    "") ;;
                    *) log_error "Допустимо: exclude, split или normal"; pause_key; continue ;;
                esac
                echo -en "  MSS для iOS [${ZAPRET2_IOS_MSS}]: "
                { read -r _mss </dev/tty; } 2>/dev/null || true
                if [ -n "$_mss" ]; then
                    if [[ "$_mss" =~ ^[0-9]+$ ]] && [ "$_mss" -ge 64 ] && [ "$_mss" -le 1460 ]; then
                        ZAPRET2_IOS_MSS="$_mss"
                    else
                        log_error "MSS: 64..1460"; pause_key; continue
                    fi
                fi
                if ! zapret2_validate_ios; then
                    log_error "Параметры iOS некорректны"; pause_key; continue
                fi
                save_settings
                if [ "$ZAPRET2_APPLIED" = "true" ]; then zapret2_update_config; else log_info "Сохранено, применится при установке"; fi ;;
            14)
                show_zapret2_exclude_menu ;;
            15)
                if [ "$ZAPRET2_PROFILE" = "v3" ]; then
                    zapret2_set_profile "${ZAPRET2_PREV_PROFILE:-v2}"
                else
                    zapret2_set_profile v3
                fi ;;
            16)
                local _h _t _s _oh="$ZAPRET2_V3_HOLD" _ot="$ZAPRET2_V3_TOTAL" _os="$ZAPRET2_V3_CHOP"
                echo -en "  v3 hold (окно SYN+ACK) [${ZAPRET2_V3_HOLD}]: "
                { read -r _h </dev/tty; } 2>/dev/null || true
                echo -en "  v3 total (объём служебного потока, 0 — выкл) [${ZAPRET2_V3_TOTAL}]: "
                { read -r _t </dev/tty; } 2>/dev/null || true
                echo -en "  v3 sh (фрагмент ответа, 0 — выкл) [${ZAPRET2_V3_CHOP}]: "
                { read -r _s </dev/tty; } 2>/dev/null || true
                [ -n "$_h" ] && ZAPRET2_V3_HOLD="$_h"
                [ -n "$_t" ] && ZAPRET2_V3_TOTAL="$_t"
                [ -n "$_s" ] && ZAPRET2_V3_CHOP="$_s"
                if ! zapret2_validate_v3; then
                    ZAPRET2_V3_HOLD="$_oh"; ZAPRET2_V3_TOTAL="$_ot"; ZAPRET2_V3_CHOP="$_os"
                    log_error "Нужно: hold 100..4000, total 0 или 4096..200000, sh 0 или 32..1460"
                    pause_key; continue
                fi
                save_settings
                if [ "$ZAPRET2_PROFILE" = "v3" ]; then zapret2_update_config; else log_info "Сохранено, применится в профиле v3"; fi ;;
            0|"") return ;;
            *) log_warning "Неверный выбор: ${_choice}" ;;
        esac
        pause_key
    done
}

# ── Меню IP-исключений Zapret2 ──────────────────────────────
show_zapret2_exclude_menu() {
    local _action _entry _list _file
    _file=$(zapret2_exclude_file)
    while true; do
        clear 2>/dev/null || true
        echo -e "  ${BOLD}IP-исключения Zapret2${NC}"
        echo ""
        echo -e "  ${DIM}Клиентские IPv4-адреса и подсети, которые zapret2 не обрабатывает.${NC}"
        echo -e "  ${DIM}Файл: ${_file}${NC}"
        echo ""
        _list=$(zapret2_exclude_command list)
        if [ -n "$_list" ]; then
            echo "$_list" | sed 's/^/    /'
        else
            echo -e "    ${DIM}Список пуст${NC}"
        fi
        echo ""
        echo -e "  ${GREEN}[1]${NC} добавить IPv4 или подсеть"
        echo -e "  ${RED}[2]${NC} удалить запись"
        echo -e "  ${DIM}[0]${NC} назад"
        echo ""
        echo -en "  Выбор: "
        local _choice; { read -r _choice </dev/tty; } 2>/dev/null || true
        case "$_choice" in
            1) _action=add ;;
            2) _action=remove ;;
            0|"") return ;;
            *) continue ;;
        esac
        echo -en "  IPv4 или подсеть (например 1.2.3.4 или 10.0.0.0/8): "
        { read -r _entry </dev/tty; } 2>/dev/null || true
        [ -n "$_entry" ] || continue
        zapret2_exclude_command "$_action" "$_entry"
        pause_key
    done
}

# ── Главное меню Zapret2 ─────────────────────────────────────
show_zapret2_menu() {
    while true; do
        clear 2>/dev/null || true
        echo ""
        echo -e "  ${NC}${BOLD}Меню v0.31 | ${CYAN}${BOLD}V4.2 Zapret2 MTProto fix${NC} ${DIM}· профиль ${ZAPRET2_PROFILE}${NC}"
        echo -e "  ${DIM}══════════════════════════════"
        echo -e "  ${DIM}disorder + badsum + window control${NC}"
        echo ""
        echo -e "  Статус: $(zapret2_status)"
        echo ""

        if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
            echo -e "  ${BOLD}Текущие параметры:${NC}"
            if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
                echo -e "    v3 hold:       ${GREEN}${ZAPRET2_V3_HOLD}${NC}"
                echo -e "    v3 total:      ${GREEN}${ZAPRET2_V3_TOTAL}${NC}"
                echo -e "    v3 sh:         ${GREEN}${ZAPRET2_V3_CHOP}${NC}"
                echo -e "    iOS:           ${GREEN}${ZAPRET2_IOS}${NC} ${DIM}(MSS ${ZAPRET2_IOS_MSS})${NC}"
            elif [ "${ZAPRET2_PROFILE:-v1}" = "v2" ]; then
                echo -e "    win v2:        ${GREEN}${ZAPRET2_V2_WIN}${NC}"
                echo -e "    split len v2:  ${GREEN}${ZAPRET2_V2_LEN}${NC}"
                echo -e "    порог окна v2: ${GREEN}${ZAPRET2_V2_RELEASE}${NC}"
                echo -e "    iOS:           ${GREEN}${ZAPRET2_IOS}${NC} ${DIM}(MSS ${ZAPRET2_IOS_MSS})${NC}"
            else
                echo -e "    out-range:     ${GREEN}${ZAPRET2_OUT_RANGE}${NC}"
                echo -e "    in-range:      ${ZAPRET2_IN_RANGE}"
                echo -e "    split len:     ${GREEN}${ZAPRET2_SPLIT_LEN}${NC}"
                echo -e "    win SYN+ACK:   ${ZAPRET2_WIN_SYNACK}"
                echo -e "    win ACK:       ${ZAPRET2_WIN_ACK}"
                echo -e "    iOS:           ${GREEN}${ZAPRET2_IOS}${NC} ${DIM}(MSS ${ZAPRET2_IOS_MSS})${NC}"
            fi
            echo -e "    NFQUEUE num:   ${ZAPRET2_QNUM}"
            echo -e "    Потолок пакетов: ${ZAPRET2_QUEUE_LIMIT}"
            echo -e "    fwmark:        ${ZAPRET2_FWMARK}"
            echo -e "    Порт:          ${SERVER_PORT:-не задан}"
            local _excl_count=0
            [ ! -r "$(zapret2_exclude_file)" ] || _excl_count=$(awk 'NF && !/^[[:space:]]*#/' "$(zapret2_exclude_file)" | wc -l)
            echo -e "    IP-исключений: ${_excl_count}"
            echo -e "    Debug:         $([ "${ZAPRET2_DEBUG:-false}" = "true" ] && echo "${YELLOW}включён${NC}" || echo "${DIM}выключен${NC}")"
            echo ""

            local _svc_status="${DIM}не установлена${NC}"
            if systemctl is-enabled "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
                if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
                    _svc_status="${GREEN}работает${NC}"
                else
                    _svc_status="${YELLOW}остановлена${NC}"
                fi
            fi
            echo -e "  ${BOLD}Служба:${NC} ${_svc_status}"
            if nft list table ip "${ZAPRET2_NFT_TABLE}" &>/dev/null 2>&1; then
                echo -e "  ${BOLD}NFT:${NC}    ${GREEN}таблица ip ${ZAPRET2_NFT_TABLE} активна${NC}"
            else
                echo -e "  ${BOLD}NFT:${NC}    ${RED}таблица ip ${ZAPRET2_NFT_TABLE} не найдена${NC}"
            fi
            echo ""
        fi

        echo -e "  ${GREEN}[1]${NC}  Установить / Переустановить v4 zapret2 fix "
        if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
            echo -e "  ${CYAN}[2]${NC}  Перезапустить zapret2"
            echo -e "  ${CYAN}[3]${NC}  Остановить zapret2"
            echo -e "  ${CYAN}[4]${NC}  Настройки параметров"
            echo -e "  ${CYAN}[5]${NC}  Показать конфиг + Lua"
            echo -e "  ${CYAN}[6]${NC}  Логи службы (journalctl)"
            echo -e "  ${CYAN}[7]${NC}  Диагностика очереди / конфликтов"
            if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
                echo -e "  ${CYAN}[11]${NC} Переключить на Zapret2 v1 (стабильный)"
                echo -e "  ${CYAN}[15]${NC} Выключить v3 и вернуть ${ZAPRET2_PREV_PROFILE}"
            else
                echo -e "  ${CYAN}[15]${NC} Переключить на Zapret2 v3 (ios+all)"
                if [ "${ZAPRET2_PROFILE:-v1}" = "v2" ]; then
                    echo -e "  ${CYAN}[11]${NC} Переключить на Zapret2 v1 (стабильный)"
                else
                    echo -e "  ${CYAN}[11]${NC} Переключить на Zapret2 v2 (бета)"
                fi
            fi
            echo -e "  ${CYAN}[r]${NC}  Сбросить настройки к значениям по умолчанию"
            echo -e "  ${RED}[8]${NC}  Удалить zapret2"
        fi
        # Если есть следы неудачной установки, показываем пункт очистки
        if [ "${ZAPRET2_APPLIED:-false}" != "true" ] && zapret2_has_residue; then
            echo -e "  ${YELLOW}[8]${NC}  Очистить следы неудачной установки"
        fi
        echo -e "  ${DIM}[0]${NC}  Назад"
        echo ""
        echo -en "  Выбор: "
        local _choice; { read -r _choice </dev/tty; } 2>/dev/null || true
        case "$_choice" in
            1) zapret2_install ;;
            2)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    systemctl restart "$ZAPRET2_SERVICE" 2>/dev/null || true
                    sleep 1
                    zapret2_apply_nft
                    systemctl status "$ZAPRET2_SERVICE" --no-pager -l 2>/dev/null || true
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            3)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    if systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
                        zapret2_stop
                    else
                        zapret2_start_existing
                    fi
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            4)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    show_zapret2_settings_menu
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            5)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    echo ""
                    echo -e "  ${BOLD}=== ${ZAPRET2_CONF} ===${NC}"
                    cat "$ZAPRET2_CONF" 2>/dev/null || echo "  (файл не найден)"
                    echo ""
                    echo -e "  ${BOLD}=== ${ZAPRET2_LUA} ===${NC}"
                    cat "$ZAPRET2_LUA" 2>/dev/null || echo "  (файл не найден)"
                    echo ""
                    echo -e "  ${BOLD}=== NFT table ip ${ZAPRET2_NFT_TABLE} ===${NC}"
                    nft list table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || echo "  (таблица не найдена)"
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            6)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    echo ""
                    journalctl -u "$ZAPRET2_SERVICE" -n 30 --no-pager 2>/dev/null || log_warning "Логов нет"
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            7)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    echo ""
                    echo -e "  ${BOLD}=== systemd status ===${NC}"
                    systemctl status "$ZAPRET2_SERVICE" --no-pager -l 2>/dev/null || true
                    echo ""
                    echo -e "  ${BOLD}=== journal (последние 20 строк) ===${NC}"
                    journalctl -u "$ZAPRET2_SERVICE" -n 20 --no-pager 2>/dev/null || true
                    echo ""
                    echo -e "  ${BOLD}=== queue info ===${NC}"
                    modprobe nfnetlink_queue 2>/dev/null || true
                    echo -e "  ${DIM}Используемая очередь: ${ZAPRET2_QNUM}${NC}"
                    if grep -q "^ *${ZAPRET2_QNUM} " /proc/net/netfilter/nfnetlink_queue 2>/dev/null; then
                        echo -e "  ${GREEN}Очередь ${ZAPRET2_QNUM} активна${NC}"
                    else
                        echo -e "  ${YELLOW}Очередь ${ZAPRET2_QNUM} не найдена в системе${NC}"
                    fi
                    echo -e "  ${DIM}Все очереди:${NC}"
                    cat /proc/net/netfilter/nfnetlink_queue 2>/dev/null || echo "  queue info unavailable"
                    echo ""
                    echo -e "  ${BOLD}=== nft table ip ${ZAPRET2_NFT_TABLE} ===${NC}"
                    nft list table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || echo "  not found"
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            11)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    if [ "${ZAPRET2_PROFILE:-v1}" = "v2" ]; then
                        zapret2_set_profile v1
                    else
                        zapret2_set_profile v2
                    fi
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            15)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    if [ "${ZAPRET2_PROFILE:-v1}" = "v3" ]; then
                        zapret2_set_profile "${ZAPRET2_PREV_PROFILE:-v2}"
                    else
                        zapret2_set_profile v3
                    fi
                else
                    log_info "Zapret2 не установлен — используйте [1]"
                fi ;;
            r|R)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    echo ""
                    echo -e "  ${BOLD}Сброс настроек Zapret2 к значениям по умолчанию:${NC}"
                    echo -e "    out-range:   a"
                    echo -e "    in-range:    a"
                    echo -e "    split len:   400"
                    echo -e "    win SYN+ACK: 1400"
                    echo -e "    win ACK:     10"
                    echo -e "    v2 win/len:  768/256"
                    echo -e "    v2 порог:    1400  iOS: exclude (MSS 92)"
                    echo -e "    v3:          hold 500 total 55296 sh 92"
                    echo -e "    NFQUEUE:     200"
                    echo -e "    fwmark:      0x40000000"
                    echo ""
                    echo -en "  ${BOLD}Сбросить настройки и перезапустить? [y/N]:${NC} "
                    local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
                    if [[ "$_yn" =~ ^[yY]$ ]]; then
                        ZAPRET2_OUT_RANGE="a"
                        ZAPRET2_IN_RANGE="a"
                        ZAPRET2_SPLIT_LEN="400"
                        ZAPRET2_WIN_SYNACK="1400"
                        ZAPRET2_WIN_ACK="10"
                        ZAPRET2_V2_WIN="768"
                        ZAPRET2_V2_LEN="256"
                        ZAPRET2_V2_RELEASE="1400"
                        ZAPRET2_IOS="exclude"
                        ZAPRET2_IOS_MSS="92"
                        ZAPRET2_V3_HOLD="500"
                        ZAPRET2_V3_TOTAL="55296"
                        ZAPRET2_V3_CHOP="92"
                        ZAPRET2_QNUM="200"
                        ZAPRET2_FWMARK="0x40000000"
                        save_settings
                        zapret2_update_config
                        log_success "Настройки сброшены к значениям по умолчанию"
                    else
                        log_info "Отменено"
                    fi
                else
                    log_info "Zapret2 не установлен — сбрасывать нечего"
                fi ;;
            8)
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                    zapret2_remove
                elif zapret2_has_residue; then
                    echo ""
                    echo -en "  ${BOLD}Очистить следы неудачной установки zapret2? [Y/n]:${NC} "
                    local _yn; { read -r _yn </dev/tty; } 2>/dev/null || true
                    if [[ ! "$_yn" =~ ^[nN]$ ]]; then
                        zapret2_cleanup_failed_install
                    else
                        log_info "Отменено"
                    fi
                else
                    log_info "Ничего не обнаружено"
                fi ;;
            0|"") return ;;
            *) log_warning "Неверный выбор: ${_choice}" ;;
        esac
        pause_key
    done
}

# ── Генерация скрипта watcher для bridge (если не определён ранее) ──
generate_bridge_watch_script() {
    local _nft_script="${1:-/usr/local/sbin/mtpr-zapret2-start.sh}"
    cat > "$WATCHER_SCRIPT" << EOF
#!/bin/sh
set -eu

CONTAINER="${DETECTED_CONTAINER}"
NFT_SCRIPT="${_nft_script}"
INTERVAL="${BRIDGE_WATCH_INTERVAL}"

LAST_IP=""

echo "MEKO MTProto: слежение за контейнером \$CONTAINER (bridge precise)"

while true; do
    RUNNING="\$(docker inspect -f '{{.State.Running}}' "\$CONTAINER" 2>/dev/null || true)"

    if [ "\$RUNNING" = "true" ]; then
        IP="\$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{"\n"}}{{end}}' "\$CONTAINER" 2>/dev/null | awk 'NF {print; exit}')"

        if [ -n "\$IP" ] && [ "\$IP" != "\$LAST_IP" ]; then
            echo "Container IP changed: \${LAST_IP:-none} -> \$IP"
            if systemctl is-active mtpr-zapret2.service >/dev/null 2>&1 || systemctl is-enabled mtpr-zapret2.service >/dev/null 2>&1; then
                systemctl restart mtpr-zapret2.service || true
            elif [ -f "\$NFT_SCRIPT" ]; then
                /bin/sh "\$NFT_SCRIPT" || true
            fi
            LAST_IP="\$IP"
        fi
    else
        if [ -n "\$LAST_IP" ]; then
            echo "Container \$CONTAINER is not running"
            LAST_IP=""
        fi
    fi

    sleep "\$INTERVAL"
done
EOF
    chmod +x "$WATCHER_SCRIPT"
    log_success "Watcher-скрипт создан: ${WATCHER_SCRIPT}"
}

# ── Автоматическая установка zapret2 (без вопросов) ──────────
zapret2_install_auto() {
    local port="${1:-443}"
    local profile="${2:-v3}"
    port="${port//[[:space:]]/}"
    case "$profile" in
        v1|v2|v3) ;;
        *) profile="v3" ;;
    esac
    echo ""
    log_info "Автоустановка Zapret2 на порты $port (профиль $profile)..."

    zapret2_ensure_nft auto || return 1

    load_settings
    if ! zapret2_validate_extra_ports "$port"; then
        log_error "Некорректный порт или список портов: $port"
        return 1
    fi
    if [ "$profile" = "v2" ] && { ! zapret2_validate_v2 || ! zapret2_validate_v2_extra; }; then
        log_error "Параметры v2 некорректны: нужно 1 <= len < win <= 1400, release 1..65535, iOS exclude|split|normal, MSS 64..1460 (win=${ZAPRET2_V2_WIN} len=${ZAPRET2_V2_LEN} release=${ZAPRET2_V2_RELEASE} mss=${ZAPRET2_IOS_MSS})"
        return 1
    fi
    if [ "$profile" = "v3" ] && ! zapret2_validate_v3; then
        log_error "Параметры v3 некорректны: hold 100..4000, total 0 или 4096..200000, sh 0 или 32..1460 (hold=${ZAPRET2_V3_HOLD} total=${ZAPRET2_V3_TOTAL} sh=${ZAPRET2_V3_CHOP})"
        return 1
    fi

    case "$port" in
        *,*) SERVER_PORT="${port%%,*}"; ZAPRET2_EXTRA_PORTS="${port#*,}" ;;
        *)   SERVER_PORT="$port"; ZAPRET2_EXTRA_PORTS="" ;;
    esac
    if [ "$profile" = "v3" ] && [ "$ZAPRET2_PROFILE" != "v3" ]; then
        ZAPRET2_PREV_PROFILE="$ZAPRET2_PROFILE"
    fi
    ZAPRET2_PROFILE="$profile"
    save_settings

    # Переустановка поверх работающей службы: без остановки nfqws2 останется
    # со старым профилем и старой очередью, а find_free_queue увидит занятый порт.
    if [ "${ZAPRET2_APPLIED:-false}" = "true" ] || systemctl is-active "$ZAPRET2_SERVICE" &>/dev/null 2>&1; then
        systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
        nft delete table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || true
        pkill -f "$ZAPRET2_BIN" 2>/dev/null || true
        sleep 1
    fi

    if ! zapret2_bundle_fresh; then
        log_info "Скачивание zapret2 v1.0.7..."
        zapret2_download_bundle || { log_error "Не удалось скачать zapret2"; return 1; }
    fi

    if _syn_limiter_present; then
        log_info "Отключаем SYN limiter..."
        _syn_limiter_remove || true
    fi

    if zapret2_queue_in_use "${ZAPRET2_QNUM}"; then
        local _new_q
        _new_q=$(zapret2_find_free_queue 250 299)
        [ -z "$_new_q" ] && _new_q=$(zapret2_find_free_queue 201 249)
        if [ -n "$_new_q" ]; then
            ZAPRET2_QNUM="$_new_q"
            save_settings
            log_info "Выбрана свободная очередь: $ZAPRET2_QNUM"
        else
            log_warning "Не найдена свободная очередь, используем $ZAPRET2_QNUM (может быть конфликт)"
        fi
    fi

    zapret2_write_all

    if ! zapret2_start; then
        log_error "Не удалось запустить zapret2, откат..."
        zapret2_cleanup_failed_install || true
        return 1
    fi

    ZAPRET2_APPLIED="true"
    ZAPRET2_SERVICE_ENABLED="true"
    save_settings

    # Менеджер показывает порт из этого файла; пишем его здесь, чтобы путь
    # через меню и через CLI вели себя одинаково.
    mkdir -p "$(dirname "$PORT_FILE")"
    echo "$SERVER_PORT" >"$PORT_FILE"

    # Проверка и автоматическая корректировка wscale (только для v1)
    if [ "$ZAPRET2_PROFILE" = "v1" ]; then
        zapret2_check_wscale "auto"
    fi

    log_success "Zapret2 успешно установлен на порты $(zapret2_filter_ports) (профиль $ZAPRET2_PROFILE)"
}

# ── Загрузка настроек при старте ────────────────────────────
load_settings

# ── Запуск меню при прямом выполнении ───────────────────────
# Файл задуман и как библиотека (его source-ят main.sh / rules.sh и вызывают
# отдельные функции), и как самостоятельное меню (его запускают удалённо через
# `bash zapret2_fix.sh`). Без этого guard'а при source меню всплывало бы само.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    show_zapret2_menu
fi
