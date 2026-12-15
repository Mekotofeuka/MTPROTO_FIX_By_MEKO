#!/bin/bash
# data/zapret2_fix.sh — Zapret2 MTProto fix для MTPROTO_FIX_By_MEKO
# Профиль v6 (по умолчанию): MEKO stateless EARLY 1-BYTE seq=S0 + опция combo win keep-wscale
# Профили v3.1/v3/v2/v1, мульти-очереди jhash, доп. экземпляры по портам, сетевые фильтры и sysctl:
# перенесены и адаптированы из https://github.com/Liafanx/MTProxyL (спасибо @Liafanx / Васе)

# ── Цвета ─────────────────────────────────────────────────────
if [ -z "${_MEKO_COMMON_LOADED:-}" ]; then
    if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != "dumb" ]; then
        RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'
        BLUE='\033[0;34m'; CYAN='\033[0;36m'
        BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'
    else
        RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''
        BOLD=''; DIM=''; NC=''
    fi
fi

# ── Логирование ─────────────────────────────────────────────
log_info()    { echo -e "  ${BLUE}[i]${NC} $1"; }
log_success() { echo -e "  ${GREEN}[✓]${NC} $1"; }
log_warning() { echo -e "  ${YELLOW}[!]${NC} $1" >&2; }
log_error()   { echo -e "  ${RED}[✗]${NC} $1" >&2; }

_z2_read_tty() {
    local _var="$1" _prompt="${2:-}" _val=""
    if [ -n "$_prompt" ]; then echo -en "$_prompt"; fi
    if { IFS= read -r _val </dev/tty; } 2>/dev/null; then
        printf -v "$_var" '%s' "$_val"
        return 0
    fi
    return 1
}

pause_key() {
    echo ""
    if { : </dev/tty; } 2>/dev/null; then
        echo -en "  Нажмите любую клавишу для возврата в меню"
        { read -rsn1 </dev/tty; } 2>/dev/null || true
        { IFS= read -r -t 0.05 _ </dev/tty; } 2>/dev/null || true
        echo ""
    fi
}

# ── Пути и дефолты ────────────────────────────────────────────
INSTALL_DIR="${INSTALL_DIR:-/opt/mtpr-simple}"
SETTINGS_FILE="${INSTALL_DIR}/settings.conf"
PORT_FILE="${INSTALL_DIR}/port"

ZAPRET2_RELEASE="v1.0.9"
ZAPRET2_RELEASE_SHA256="00144e38f19ad1a82e5671310fcf854f0a27a7af3a17e2038b027336eb8caac6"

ZAPRET2_DIR="/opt/zapret2"
ZAPRET2_ETC_DIR="/etc/zapret2"
ZAPRET2_BIN="${ZAPRET2_DIR}/bin/nfqws2"
ZAPRET2_LUA_DIR="${ZAPRET2_DIR}/lua"
ZAPRET2_CONF="${ZAPRET2_ETC_DIR}/mtproto.conf"
ZAPRET2_LUA="${ZAPRET2_LUA_DIR}/mtproto.lua"
ZAPRET2_SERVICE="mtpr-zapret2.service"
ZAPRET2_START_SCRIPT="/usr/local/sbin/mtpr-zapret2-start.sh"
ZAPRET2_NFT_TABLE="MTProto"
ZAPRET2_SYSCTL_FILE="/etc/sysctl.d/99-mtpr-zapret2.conf"
ZAPRET2_MODPROBE_CT_FILE="/etc/modules-load.d/mtpr-zapret2-conntrack.conf"
ZAPRET2_INSTANCE_DIR="${ZAPRET2_ETC_DIR}/instances"

ZAPRET2_FWMARK="0x40000000"
ZAPRET2_QNUM="200"
ZAPRET2_QUEUE_LIMIT="64"
ZAPRET2_OUT_RANGE="a"
ZAPRET2_IN_RANGE="a"
ZAPRET2_SPLIT_LEN="400"
ZAPRET2_DEBUG="false"
ZAPRET2_DEBUG_LOG="/var/log/nfqws2-mtproto.log"
ZAPRET2_WIN_SYNACK="1400"
ZAPRET2_WIN_ACK="10"
ZAPRET2_PROFILE="v6"
ZAPRET2_PREV_PROFILE="v3.1"

ZAPRET2_PORT=""
ZAPRET2_EXTRA_PORTS=""
ZAPRET2_FILTER_IP_ENABLED="false"
ZAPRET2_FILTER_IP=""
ZAPRET2_EXCLUDE_IFACES=""
ZAPRET2_HOOK="auto"
ZAPRET2_INSTANCES="auto"
ZAPRET2_UID="0"
ZAPRET2_GID="0"

# Профиль v6 (MEKO stateless SYN+ACK-only)
ZAPRET2_V6_MODE="seq0"
ZAPRET2_V6_WIN="32"

# Профиль v3.1 (MTProxyL v1.8.25)
ZAPRET2_DEFAULT_V31_HOLD="500"
ZAPRET2_DEFAULT_V31_TOTAL="3584"
ZAPRET2_DEFAULT_V31_SEG="1280"
ZAPRET2_DEFAULT_V31_CHOP="0"
ZAPRET2_DEFAULT_V31_SH_LIMIT="2048"
ZAPRET2_DEFAULT_V31_OTHER_FRAGMENT="off"
ZAPRET2_DEFAULT_V31_NOTS="badack"
ZAPRET2_DEFAULT_V31_SHORTCH="0"
ZAPRET2_DEFAULT_V31_IOS="normal"
ZAPRET2_DEFAULT_V31_IOS_MSS="92"
ZAPRET2_DEFAULT_V31_IN_BYTES="4096"
ZAPRET2_DEFAULT_V31_OUT_BYTES="8192"
ZAPRET2_DEFAULT_V31_MAX_PKTS="16"
ZAPRET2_DEFAULT_V31_FB="0"
ZAPRET2_DEFAULT_V31_FB_FAIL="3"
ZAPRET2_DEFAULT_V31_FB_STALL="5000"
ZAPRET2_DEFAULT_V31_FB_GRACE="2000"
ZAPRET2_DEFAULT_V31_FB_FWIN="120000"
ZAPRET2_DEFAULT_V31_FB_TTL="1800"
ZAPRET2_DEFAULT_V31_FB_BURST="3"
ZAPRET2_DEFAULT_V31_FB_BWIN="7100"
ZAPRET2_DEFAULT_V31_FB_WIN="6100"
ZAPRET2_DEFAULT_V31_FB_MID="32000"
ZAPRET2_DEFAULT_V31_FB_BMID="2"
ZAPRET2_DEFAULT_V31_FB_RESET="66000"

ZAPRET2_V31_HOLD="$ZAPRET2_DEFAULT_V31_HOLD"
ZAPRET2_V31_TOTAL="$ZAPRET2_DEFAULT_V31_TOTAL"
ZAPRET2_V31_SEG="$ZAPRET2_DEFAULT_V31_SEG"
ZAPRET2_V31_CHOP="$ZAPRET2_DEFAULT_V31_CHOP"
ZAPRET2_V31_SH_LIMIT="$ZAPRET2_DEFAULT_V31_SH_LIMIT"
ZAPRET2_V31_OTHER_FRAGMENT="$ZAPRET2_DEFAULT_V31_OTHER_FRAGMENT"
ZAPRET2_V31_NOTS="$ZAPRET2_DEFAULT_V31_NOTS"
ZAPRET2_V31_SHORTCH="$ZAPRET2_DEFAULT_V31_SHORTCH"
ZAPRET2_V31_IOS="$ZAPRET2_DEFAULT_V31_IOS"
ZAPRET2_V31_IOS_MSS="$ZAPRET2_DEFAULT_V31_IOS_MSS"
ZAPRET2_V31_IN_BYTES="$ZAPRET2_DEFAULT_V31_IN_BYTES"
ZAPRET2_V31_OUT_BYTES="$ZAPRET2_DEFAULT_V31_OUT_BYTES"
ZAPRET2_V31_FB="$ZAPRET2_DEFAULT_V31_FB"
ZAPRET2_V31_FB_FAIL="$ZAPRET2_DEFAULT_V31_FB_FAIL"
ZAPRET2_V31_FB_STALL="$ZAPRET2_DEFAULT_V31_FB_STALL"
ZAPRET2_V31_FB_GRACE="$ZAPRET2_DEFAULT_V31_FB_GRACE"
ZAPRET2_V31_FB_FWIN="$ZAPRET2_DEFAULT_V31_FB_FWIN"
ZAPRET2_V31_FB_TTL="$ZAPRET2_DEFAULT_V31_FB_TTL"
ZAPRET2_V31_FB_BURST="$ZAPRET2_DEFAULT_V31_FB_BURST"
ZAPRET2_V31_FB_BWIN="$ZAPRET2_DEFAULT_V31_FB_BWIN"
ZAPRET2_V31_FB_WIN="$ZAPRET2_DEFAULT_V31_FB_WIN"
ZAPRET2_V31_FB_MID="$ZAPRET2_DEFAULT_V31_FB_MID"
ZAPRET2_V31_FB_BMID="$ZAPRET2_DEFAULT_V31_FB_BMID"
ZAPRET2_V31_FB_RESET="$ZAPRET2_DEFAULT_V31_FB_RESET"

# Профили v3 / v2 / v1 (обратная совместимость)
ZAPRET2_DEFAULT_V3_QUEUE_BYTES="12288"
ZAPRET2_V3_HOLD="500"
ZAPRET2_V3_TOTAL="55296"
ZAPRET2_V3_CHOP="92"
ZAPRET2_V3_IN_BYTES="12288"
ZAPRET2_V3_OUT_BYTES="12288"
ZAPRET2_V3_OTHER_FRAGMENT="on"
ZAPRET2_V2_WIN="768"
ZAPRET2_V2_LEN="256"
ZAPRET2_V2_RELEASE="1400"
ZAPRET2_IOS="exclude"
ZAPRET2_IOS_MSS="92"

ZAPRET2_APPLIED="false"
ZAPRET2_SERVICE_ENABLED="false"
ZAPRET2_ORIG_TW_REUSE=""
ZAPRET2_ORIG_CT_MAX=""
ZAPRET2_ORIG_CT_BKT=""
ZAPRET2_ORIG_CT_ESTAB=""
ZAPRET2_ORIG_CT_TW=""
ZAPRET2_ORIG_CT_LIBERAL=""

WATCHER_SCRIPT="/usr/local/sbin/mtpr-zapret2-watch.sh"
WATCHER_UNIT="mtpr-zapret2-watch.service"
DETECTED_NETWORK_MODE="host"
DETECTED_NETWORK_READY="false"
DETECTED_CONTAINER=""

# ── Подключение генераторов Lua (data/zapret2_lua.sh) ─────────
_zapret2_load_lua_lib() {
    declare -F zapret2_write_lua >/dev/null 2>&1 && return 0
    local _dir _cand
    _dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
    for _cand in "${_dir}/zapret2_lua.sh" "${INSTALL_DIR}/data/zapret2_lua.sh"; do
        if [ -r "$_cand" ]; then
            # shellcheck source=/dev/null
            source "$_cand" && return 0
        fi
    done
    mkdir -p "${INSTALL_DIR}/data" 2>/dev/null || true
    local _tmp="${INSTALL_DIR}/data/zapret2_lua.sh.tmp.$$"
    if curl -fsSL --max-time 30 \
        "https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main/data/zapret2_lua.sh" \
        -o "$_tmp" 2>/dev/null && [ -s "$_tmp" ]; then
        chmod +x "$_tmp" 2>/dev/null || true
        mv -f "$_tmp" "${INSTALL_DIR}/data/zapret2_lua.sh"
        # shellcheck source=/dev/null
        source "${INSTALL_DIR}/data/zapret2_lua.sh" && return 0
    fi
    rm -f "$_tmp" 2>/dev/null || true
    log_error "Не удалось загрузить data/zapret2_lua.sh"
    return 1
}

# ── Сохранение и загрузка settings.conf ───────────────────────
save_settings() {
    mkdir -p "$INSTALL_DIR"
    local _tmp="${SETTINGS_FILE}.tmp.$$"
    cat > "$_tmp" << EOF
# MTProto Manager — настройки (дополнено Zapret2)
SERVER_IP='${SERVER_IP:-}'
SERVER_PORT='${SERVER_PORT:-}'
ZAPRET2_PORT='${ZAPRET2_PORT:-}'
ZAPRET2_EXTRA_PORTS='${ZAPRET2_EXTRA_PORTS:-}'
ZAPRET2_FILTER_IP_ENABLED='${ZAPRET2_FILTER_IP_ENABLED:-false}'
ZAPRET2_FILTER_IP='${ZAPRET2_FILTER_IP:-}'
ZAPRET2_EXCLUDE_IFACES='${ZAPRET2_EXCLUDE_IFACES:-}'
ZAPRET2_HOOK='${ZAPRET2_HOOK:-auto}'
ZAPRET2_INSTANCES='${ZAPRET2_INSTANCES:-auto}'
ZAPRET2_UID='${ZAPRET2_UID:-0}'
ZAPRET2_GID='${ZAPRET2_GID:-0}'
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
ZAPRET2_PROFILE='${ZAPRET2_PROFILE:-v6}'
ZAPRET2_V6_MODE='${ZAPRET2_V6_MODE:-seq0}'
ZAPRET2_V6_WIN='${ZAPRET2_V6_WIN:-32}'
ZAPRET2_V31_HOLD='${ZAPRET2_V31_HOLD:-500}'
ZAPRET2_V31_TOTAL='${ZAPRET2_V31_TOTAL:-3584}'
ZAPRET2_V31_SEG='${ZAPRET2_V31_SEG:-1280}'
ZAPRET2_V31_CHOP='${ZAPRET2_V31_CHOP:-0}'
ZAPRET2_V31_SH_LIMIT='${ZAPRET2_V31_SH_LIMIT:-2048}'
ZAPRET2_V31_OTHER_FRAGMENT='${ZAPRET2_V31_OTHER_FRAGMENT:-off}'
ZAPRET2_V31_NOTS='${ZAPRET2_V31_NOTS:-badack}'
ZAPRET2_V31_SHORTCH='${ZAPRET2_V31_SHORTCH:-0}'
ZAPRET2_V31_IOS='${ZAPRET2_V31_IOS:-normal}'
ZAPRET2_V31_IOS_MSS='${ZAPRET2_V31_IOS_MSS:-92}'
ZAPRET2_V31_IN_BYTES='${ZAPRET2_V31_IN_BYTES:-4096}'
ZAPRET2_V31_OUT_BYTES='${ZAPRET2_V31_OUT_BYTES:-8192}'
ZAPRET2_V31_FB='${ZAPRET2_V31_FB:-0}'
ZAPRET2_V31_FB_FAIL='${ZAPRET2_V31_FB_FAIL:-3}'
ZAPRET2_V31_FB_STALL='${ZAPRET2_V31_FB_STALL:-5000}'
ZAPRET2_V31_FB_GRACE='${ZAPRET2_V31_FB_GRACE:-2000}'
ZAPRET2_V31_FB_FWIN='${ZAPRET2_V31_FB_FWIN:-120000}'
ZAPRET2_V31_FB_TTL='${ZAPRET2_V31_FB_TTL:-1800}'
ZAPRET2_V31_FB_BURST='${ZAPRET2_V31_FB_BURST:-3}'
ZAPRET2_V31_FB_BWIN='${ZAPRET2_V31_FB_BWIN:-7100}'
ZAPRET2_V31_FB_WIN='${ZAPRET2_V31_FB_WIN:-6100}'
ZAPRET2_V31_FB_MID='${ZAPRET2_V31_FB_MID:-32000}'
ZAPRET2_V31_FB_BMID='${ZAPRET2_V31_FB_BMID:-2}'
ZAPRET2_V31_FB_RESET='${ZAPRET2_V31_FB_RESET:-66000}'
ZAPRET2_V2_WIN='${ZAPRET2_V2_WIN:-768}'
ZAPRET2_V2_LEN='${ZAPRET2_V2_LEN:-256}'
ZAPRET2_V2_RELEASE='${ZAPRET2_V2_RELEASE:-1400}'
ZAPRET2_IOS='${ZAPRET2_IOS:-exclude}'
ZAPRET2_IOS_MSS='${ZAPRET2_IOS_MSS:-92}'
ZAPRET2_V3_HOLD='${ZAPRET2_V3_HOLD:-500}'
ZAPRET2_V3_TOTAL='${ZAPRET2_V3_TOTAL:-55296}'
ZAPRET2_V3_CHOP='${ZAPRET2_V3_CHOP:-92}'
ZAPRET2_V3_IN_BYTES='${ZAPRET2_V3_IN_BYTES:-12288}'
ZAPRET2_V3_OUT_BYTES='${ZAPRET2_V3_OUT_BYTES:-12288}'
ZAPRET2_V3_OTHER_FRAGMENT='${ZAPRET2_V3_OTHER_FRAGMENT:-on}'
ZAPRET2_PREV_PROFILE='${ZAPRET2_PREV_PROFILE:-v3.1}'
ZAPRET2_APPLIED='${ZAPRET2_APPLIED:-false}'
ZAPRET2_SERVICE_ENABLED='${ZAPRET2_SERVICE_ENABLED:-false}'
ZAPRET2_FWMARK='${ZAPRET2_FWMARK:-0x40000000}'
ZAPRET2_DEBUG='${ZAPRET2_DEBUG:-false}'
ZAPRET2_DEBUG_LOG='${ZAPRET2_DEBUG_LOG:-/var/log/nfqws2-mtproto.log}'
ZAPRET2_ORIG_TW_REUSE='${ZAPRET2_ORIG_TW_REUSE:-}'
ZAPRET2_ORIG_CT_MAX='${ZAPRET2_ORIG_CT_MAX:-}'
ZAPRET2_ORIG_CT_BKT='${ZAPRET2_ORIG_CT_BKT:-}'
ZAPRET2_ORIG_CT_ESTAB='${ZAPRET2_ORIG_CT_ESTAB:-}'
ZAPRET2_ORIG_CT_TW='${ZAPRET2_ORIG_CT_TW:-}'
ZAPRET2_ORIG_CT_LIBERAL='${ZAPRET2_ORIG_CT_LIBERAL:-}'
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
    if [[ "${EXTRA_RULES_COUNT:-0}" =~ ^[0-9]+$ ]] && [ "${EXTRA_RULES_COUNT:-0}" -gt 0 ]; then
        local _i
        for _i in $(seq 1 "$EXTRA_RULES_COUNT"); do
            cat >> "$_tmp" << EOF
EXTRA_RULES_${_i}_PORT='${EXTRA_RULES_PORT[$_i]:-}'
EXTRA_RULES_${_i}_IP='${EXTRA_RULES_IP[$_i]:-}'
EXTRA_RULES_${_i}_RATE='${EXTRA_RULES_RATE[$_i]:-1/second}'
EXTRA_RULES_${_i}_BURST='${EXTRA_RULES_BURST[$_i]:-1}'
EOF
        done
    fi
    chmod 600 "$_tmp"
    mv -f "$_tmp" "$SETTINGS_FILE"
}

load_settings() {
    [ -f "$SETTINGS_FILE" ] || return 0
    local _legacy_ios="" _ios_explicit=0 _line _key _val _idx
    while IFS= read -r _line; do
        [[ "$_line" =~ ^[[:space:]]*# ]] && continue
        [[ "$_line" =~ ^[[:space:]]*$ ]] && continue
        if [[ "$_line" =~ ^([A-Z_][A-Z0-9_]*)=\'([^\']*)\'$ ]]; then
            _key="${BASH_REMATCH[1]}"; _val="${BASH_REMATCH[2]}"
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
                IOS2_FIX_APPLIED|IOS2_EXTERNAL_PORT|IOS2_TARGET_PORT|IOS2_MSS|IOS2_TABLE|\
                DOCKER_BRIDGE_MODE|BRIDGE_WATCH_INTERVAL|EXTRA_RULES_COUNT|\
                ZAPRET2_PORT|ZAPRET2_EXTRA_PORTS|ZAPRET2_FILTER_IP_ENABLED|ZAPRET2_FILTER_IP|\
                ZAPRET2_EXCLUDE_IFACES|ZAPRET2_HOOK|ZAPRET2_INSTANCES|ZAPRET2_UID|ZAPRET2_GID|\
                ZAPRET2_QNUM|ZAPRET2_QUEUE_LIMIT|ZAPRET2_OUT_RANGE|ZAPRET2_IN_RANGE|ZAPRET2_SPLIT_LEN|\
                ZAPRET2_WIN_SYNACK|ZAPRET2_WIN_ACK|ZAPRET2_FWMARK|\
                ZAPRET2_PROFILE|ZAPRET2_PREV_PROFILE|ZAPRET2_V6_MODE|ZAPRET2_V6_WIN|\
                ZAPRET2_V31_HOLD|ZAPRET2_V31_TOTAL|ZAPRET2_V31_SEG|ZAPRET2_V31_CHOP|ZAPRET2_V31_SH_LIMIT|\
                ZAPRET2_V31_OTHER_FRAGMENT|ZAPRET2_V31_NOTS|ZAPRET2_V31_SHORTCH|ZAPRET2_V31_IOS|ZAPRET2_V31_IOS_MSS|\
                ZAPRET2_V31_IN_BYTES|ZAPRET2_V31_OUT_BYTES|ZAPRET2_V31_FB|ZAPRET2_V31_FB_FAIL|ZAPRET2_V31_FB_STALL|\
                ZAPRET2_V31_FB_GRACE|ZAPRET2_V31_FB_FWIN|ZAPRET2_V31_FB_TTL|ZAPRET2_V31_FB_BURST|ZAPRET2_V31_FB_BWIN|\
                ZAPRET2_V31_FB_WIN|ZAPRET2_V31_FB_MID|ZAPRET2_V31_FB_BMID|ZAPRET2_V31_FB_RESET|\
                ZAPRET2_V2_WIN|ZAPRET2_V2_LEN|ZAPRET2_V2_RELEASE|ZAPRET2_IOS_MSS|\
                ZAPRET2_V3_HOLD|ZAPRET2_V3_TOTAL|ZAPRET2_V3_CHOP|ZAPRET2_V3_IN_BYTES|ZAPRET2_V3_OUT_BYTES|ZAPRET2_V3_OTHER_FRAGMENT|\
                ZAPRET2_APPLIED|ZAPRET2_SERVICE_ENABLED|ZAPRET2_DEBUG|ZAPRET2_DEBUG_LOG|\
                ZAPRET2_ORIG_TW_REUSE|ZAPRET2_ORIG_CT_MAX|ZAPRET2_ORIG_CT_BKT|ZAPRET2_ORIG_CT_ESTAB|ZAPRET2_ORIG_CT_TW|ZAPRET2_ORIG_CT_LIBERAL|\
                MEKO_OPT_APPLIED|MEKO_ORIG_KEEPALIVE_TIME|MEKO_ORIG_KEEPALIVE_INTVL|MEKO_ORIG_KEEPALIVE_PROBES|\
                MEKO_ORIG_SOMAXCONN|MEKO_ORIG_TCP_MAX_SYN_BACKLOG|MEKO_ORIG_NETDEV_MAX_BACKLOG|\
                MEKO_ORIG_TCP_FASTOPEN|MEKO_ORIG_FILE_MAX|MEKO_ORIG_DEFAULT_QDISC|MEKO_ORIG_TCP_CONGESTION|\
                NFT_IOS_LIMIT_ENABLED|NFT_OTHER_LIMIT_ENABLED)
                    printf -v "$_key" '%s' "$_val"
                    ;;
                EXTRA_RULES_*_PORT)
                    _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_PORT}"
                    EXTRA_RULES_PORT[_idx]="$_val" ;;
                EXTRA_RULES_*_IP)
                    _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_IP}"
                    EXTRA_RULES_IP[_idx]="$_val" ;;
                EXTRA_RULES_*_RATE)
                    _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_RATE}"
                    EXTRA_RULES_RATE[_idx]="$_val" ;;
                EXTRA_RULES_*_BURST)
                    _idx="${_key#EXTRA_RULES_}"; _idx="${_idx%_BURST}"
                    EXTRA_RULES_BURST[_idx]="$_val" ;;
            esac
        fi
    done < "$SETTINGS_FILE"

    [[ "${EXTRA_RULES_COUNT:-0}" =~ ^[0-9]+$ ]] || EXTRA_RULES_COUNT=0
    case "${ZAPRET2_PROFILE:-v6}" in v6|v3.1|v3|v2|v1) ;; *) ZAPRET2_PROFILE="v6" ;; esac
    case "${ZAPRET2_V6_MODE:-seq0}" in seq0|combo|win) ;; *) ZAPRET2_V6_MODE="seq0" ;; esac
    [[ "${ZAPRET2_V6_WIN:-32}" =~ ^[0-9]+$ ]] && [ "$ZAPRET2_V6_WIN" -ge 1 ] && [ "$ZAPRET2_V6_WIN" -le 99 ] || ZAPRET2_V6_WIN="32"
    if [ "$_ios_explicit" = 0 ] && [ -n "$_legacy_ios" ]; then
        case "$_legacy_ios" in on) ZAPRET2_IOS="split" ;; off) ZAPRET2_IOS="normal" ;; *) ZAPRET2_IOS="exclude" ;; esac
    fi
    case "${ZAPRET2_IOS:-exclude}" in bypass|exclude|split|normal) ;; *) ZAPRET2_IOS="exclude" ;; esac
    case "${ZAPRET2_V31_IOS:-normal}" in bypass|exclude|split|normal) ;; *) ZAPRET2_V31_IOS="normal" ;; esac
    case "${ZAPRET2_V31_NOTS:-badack}" in badack|badsum|badseq|datanoack|chop) ;; *) ZAPRET2_V31_NOTS="badack" ;; esac
    case "${ZAPRET2_HOOK:-auto}" in auto|host|forward) ;; *) ZAPRET2_HOOK="auto" ;; esac
    [[ "${ZAPRET2_UID:-0}" =~ ^[0-9]+$ ]] || ZAPRET2_UID="0"
    [[ "${ZAPRET2_GID:-0}" =~ ^[0-9]+$ ]] || ZAPRET2_GID="0"
    zapret2_validate_extra_ports "${ZAPRET2_EXTRA_PORTS:-}" || ZAPRET2_EXTRA_PORTS=""
}

# ── Валидации и сетевые хелперы ───────────────────────────────
zapret2_validate_port_num() {
    [[ "${1:-}" =~ ^[0-9]{1,5}$ ]] || return 1
    local _n=$((10#$1))
    [ "$_n" -ge 1 ] && [ "$_n" -le 65535 ]
}

zapret2_validate_port_item() {
    local _item="$1" _a _b
    if [[ "$_item" =~ ^[0-9]{1,5}$ ]]; then
        zapret2_validate_port_num "$_item"
    elif [[ "$_item" =~ ^([0-9]{1,5})-([0-9]{1,5})$ ]]; then
        _a=$((10#${BASH_REMATCH[1]})); _b=$((10#${BASH_REMATCH[2]}))
        [ "$_a" -ge 1 ] && [ "$_b" -le 65535 ] && [ "$_a" -le "$_b" ]
    else
        return 1
    fi
}

zapret2_validate_extra_ports() {
    local _raw="${1:-}" _item
    [ -z "$_raw" ] && return 0
    local -a _parts=()
    IFS=',' read -ra _parts <<< "$_raw"
    for _item in "${_parts[@]}"; do
        _item="${_item//[[:space:]]/}"
        [ -n "$_item" ] || return 1
        zapret2_validate_port_item "$_item" || return 1
    done
    return 0
}

zapret2_validate_ipv4() {
    local _ip="${1:-}" _o
    [[ "$_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    local -a _oct=()
    IFS='.' read -ra _oct <<< "$_ip"
    for _o in "${_oct[@]}"; do
        [ "$((10#$_o))" -le 255 ] || return 1
    done
    return 0
}

zapret2_validate_ipv4_list() {
    local _raw="${1:-}" _item
    [ -n "$_raw" ] || return 1
    local -a _items=()
    IFS=',' read -ra _items <<< "$_raw"
    for _item in "${_items[@]}"; do
        _item="${_item//[[:space:]]/}"
        zapret2_validate_ipv4 "$_item" || return 1
    done
    return 0
}

zapret2_validate_ifaces() {
    local _raw="${1:-}" _if
    [ -z "$_raw" ] && return 0
    local -a _ifs=()
    read -ra _ifs <<< "$_raw"
    for _if in "${_ifs[@]}"; do
        [[ "$_if" =~ ^[a-zA-Z0-9._+-]{1,15}$ ]] || return 1
    done
    return 0
}

zapret2_validate_v6() {
    case "${1:-}" in seq0|combo|win) ;; *) return 1 ;; esac
    [[ "${2:-}" =~ ^[0-9]{1,2}$ ]] && [ "$((10#$2))" -ge 1 ] && [ "$((10#$2))" -le 99 ]
}

zapret2_validate_v3_bytes() {
    [[ "${1:-}" =~ ^[0-9]{1,7}$ ]] && [ "$((10#$1))" -le 1048576 ]
}

zapret2_validate_v31() {
    local _hold="$1" _total="$2" _seg="$3" _chop="$4" _shlim="$5" _nots="$6" _fb="$7" _inb="$8" _outb="$9"
    [[ "$_hold" =~ ^[0-9]{1,5}$ ]] && [ "$((10#$_hold))" -ge 1 ] && [ "$((10#$_hold))" -le 65535 ] || return 1
    [[ "$_total" =~ ^[0-9]{1,6}$ ]] && { [ "$((10#$_total))" -eq 0 ] || { [ "$((10#$_total))" -ge 512 ] && [ "$((10#$_total))" -le 200000 ]; }; } || return 1
    [[ "$_seg" =~ ^[0-9]{1,4}$ ]] && [ "$((10#$_seg))" -ge 256 ] && [ "$((10#$_seg))" -le 1460 ] || return 1
    [[ "$_chop" =~ ^[0-9]{1,4}$ ]] && { [ "$((10#$_chop))" -eq 0 ] || { [ "$((10#$_chop))" -ge 32 ] && [ "$((10#$_chop))" -le 1460 ]; }; } || return 1
    [[ "$_shlim" =~ ^[0-9]{1,5}$ ]] && [ "$((10#$_shlim))" -ge 256 ] && [ "$((10#$_shlim))" -le 65535 ] || return 1
    case "$_nots" in badack|badsum|badseq|datanoack|chop) ;; *) return 1 ;; esac
    case "$_fb" in 0|1) ;; *) return 1 ;; esac
    zapret2_validate_v3_bytes "$_inb" && zapret2_validate_v3_bytes "$_outb"
}

zapret2_validate_v3() {
    local _hold="$1" _total="$2" _chop="$3"
    [[ "$_hold" =~ ^[0-9]{1,5}$ ]] && [ "$((10#$_hold))" -ge 2 ] && [ "$((10#$_hold))" -le 65535 ] || return 1
    [[ "$_total" =~ ^[0-9]{1,6}$ ]] && { [ "$((10#$_total))" -eq 0 ] || { [ "$((10#$_total))" -ge 1024 ] && [ "$((10#$_total))" -le 200000 ]; }; } || return 1
    [[ "$_chop" =~ ^[0-9]{1,4}$ ]] && { [ "$((10#$_chop))" -eq 0 ] || { [ "$((10#$_chop))" -ge 32 ] && [ "$((10#$_chop))" -le 1460 ]; }; }
}

zapret2_validate_v2() {
    local _win="$1" _len="$2"
    [[ "$_win" =~ ^[0-9]{1,4}$ ]] && [[ "$_len" =~ ^[0-9]{1,4}$ ]] &&
        [ "$((10#$_len))" -ge 1 ] && [ "$((10#$_len))" -lt "$((10#$_win))" ] && [ "$((10#$_win))" -le 1400 ]
}

zapret2_validate_v2_extra() {
    [[ "${1:-}" =~ ^[0-9]{1,5}$ ]] && [ "$((10#$1))" -ge 1 ] && [ "$((10#$1))" -le 65535 ]
}

zapret2_validate_ios() {
    case "${1:-}" in bypass|exclude|split|normal) ;; *) return 1 ;; esac
    [[ "${2:-}" =~ ^[0-9]{1,4}$ ]] && [ "$((10#$2))" -ge 32 ] && [ "$((10#$2))" -le 1460 ]
}

zapret2_ios_fingerprint() {
    echo 'tcp window 65535 @th,160,32 & 0xff000000 0x02000000 @th,192,32 & 0xffff0000 0x01030000 @th,224,32 & 0xffffff00 0x01010800 @th,320,32 0x04020000'
}

zapret2_detect_local_ip() {
    local _ip
    _ip=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')
    zapret2_validate_ipv4 "${_ip:-}" && echo "$_ip"
}

zapret2_main_port() {
    local _p=""
    if [ -n "${ZAPRET2_PORT:-}" ]; then
        _p="$ZAPRET2_PORT"
    elif [ -n "${SERVER_PORT:-}" ]; then
        _p="$SERVER_PORT"
    elif [ -f "$PORT_FILE" ]; then
        _p=$(tr -d '[:space:]' < "$PORT_FILE" 2>/dev/null || true)
    fi
    if zapret2_validate_port_num "$_p"; then
        echo "$((10#$_p))"
    else
        echo "443"
    fi
}

zapret2_filter_ports() {
    local _main; _main=$(zapret2_main_port)
    local _out="${_main}" _item
    if [ -n "${ZAPRET2_EXTRA_PORTS:-}" ]; then
        local -a _parts=()
        IFS=',' read -ra _parts <<< "$ZAPRET2_EXTRA_PORTS"
        for _item in "${_parts[@]}"; do
            _item="${_item//[[:space:]]/}"
            [ -z "$_item" ] || [ "$_item" = "$_main" ] && continue
            _out="${_out},${_item}"
        done
    fi
    echo "$_out"
}

zapret2_nft_port_spec() {
    local _ports="${1:-$(zapret2_filter_ports)}"
    if [[ "$_ports" == *,* ]] || [[ "$_ports" == *-* ]]; then
        echo "{ ${_ports//,/, } }"
    else
        echo "$_ports"
    fi
}

zapret2_ip_match() {
    local _dir="$1"
    [ "${ZAPRET2_FILTER_IP_ENABLED:-false}" = "true" ] && [ -n "${ZAPRET2_FILTER_IP:-}" ] || return 0
    if [[ "$ZAPRET2_FILTER_IP" == *,* ]]; then
        printf 'ip %s { %s } ' "$_dir" "${ZAPRET2_FILTER_IP//,/, }"
    else
        printf 'ip %s %s ' "$_dir" "$ZAPRET2_FILTER_IP"
    fi
}

# ── Очереди NFQUEUE и мульти-очереди jhash ────────────────────
zapret2_queue_in_use() {
    local _q="${1:-200}"
    awk -v q="$_q" '$1 == q { found=1 } END { exit found ? 0 : 1 }' /proc/net/netfilter/nfnetlink_queue 2>/dev/null
}

zapret2_range_in_use() {
    local _q="${1:-200}" _n="${2:-$(zapret2_instance_count)}" _i
    for ((_i = 0; _i < _n; _i++)); do
        zapret2_queue_in_use "$(( _q + _i ))" && return 0
    done
    return 1
}

zapret2_find_free_queue() {
    local _start="${1:-200}" _end="${2:-299}" _n="${3:-1}" _q
    modprobe nfnetlink_queue 2>/dev/null || true
    for ((_q = _start; _q <= _end - _n + 1; _q++)); do
        if ! zapret2_range_in_use "$_q" "$_n"; then
            echo "$_q"
            return 0
        fi
    done
    return 1
}

_ZAPRET2_JHASH_QUEUE_OK=""
zapret2_jhash_queue_supported() {
    [ -n "$_ZAPRET2_JHASH_QUEUE_OK" ] && { [ "$_ZAPRET2_JHASH_QUEUE_OK" = 1 ]; return; }
    local _probe='add table ip _z2_jhash_probe
add chain ip _z2_jhash_probe prerouting { type filter hook prerouting priority mangle; policy accept; }
add rule ip _z2_jhash_probe prerouting tcp dport 443 queue flags bypass to jhash ip saddr mod 2 seed 0x5a7e1234 map { 0 : 200, 1 : 201 }'
    if unshare -n nft -f - <<< "$_probe" >/dev/null 2>&1; then
        _ZAPRET2_JHASH_QUEUE_OK=1
        return 0
    fi
    if nft -c -f - <<< "$_probe" >/dev/null 2>&1; then
        local _kver _maj _min
        _kver=$(uname -r 2>/dev/null || echo "0.0")
        _maj="${_kver%%.*}"; _min="${_kver#*.}"; _min="${_min%%[^0-9]*}"
        if [[ "$_maj" =~ ^[0-9]+$ ]] && [[ "$_min" =~ ^[0-9]+$ ]] &&
           { [ "$_maj" -gt 5 ] || { [ "$_maj" -eq 5 ] && [ "$_min" -ge 10 ]; }; }; then
            _ZAPRET2_JHASH_QUEUE_OK=1
            return 0
        fi
    fi
    _ZAPRET2_JHASH_QUEUE_OK=0
    return 1
}

zapret2_instance_count() {
    local _n="${ZAPRET2_INSTANCES:-auto}"
    if [[ "$_n" =~ ^[0-9]+$ ]] && [ "$_n" -ge 1 ]; then
        [ "$_n" -le 16 ] || _n=16
    else
        _n=$(nproc 2>/dev/null || echo 1)
        [[ "$_n" =~ ^[0-9]+$ ]] && [ "$_n" -ge 1 ] || _n=1
        [ "$_n" -le 8 ] || _n=8
    fi
    if [ "$_n" -gt 1 ] && ! zapret2_jhash_queue_supported; then
        echo 1; return 0
    fi
    echo "$_n"
}

zapret2_queue_spec() {
    local _n; _n=$(zapret2_instance_count)
    if [ "$_n" -gt 1 ]; then
        echo "${ZAPRET2_QNUM}-$(( ZAPRET2_QNUM + _n - 1 ))"
    else
        echo "$ZAPRET2_QNUM"
    fi
}

zapret2_instance_conf() {
    local _i="${1:-0}"
    if [ "$_i" -eq 0 ]; then
        echo "$ZAPRET2_CONF"
    else
        echo "${ZAPRET2_CONF%.conf}-${_i}.conf"
    fi
}

_zapret2_jhash_queue_expr() {
    local _direction="$1" _queue="$2"
    if [[ "$_queue" != *-* ]]; then
        printf 'queue num %s bypass' "$_queue"
        return 0
    fi
    local _first="${_queue%-*}" _last="${_queue#*-}" _cnt _i _map="" _hfield="saddr"
    _cnt=$(( _last - _first + 1 ))
    [ "$_direction" != "reply" ] || _hfield="daddr"
    for ((_i = 0; _i < _cnt; _i++)); do
        _map="${_map:+${_map}, }${_i} : $(( _first + _i ))"
    done
    printf 'queue flags bypass to jhash ip %s mod %s seed 0x5a7e1234 map { %s }' "$_hfield" "$_cnt" "$_map"
}

# ── Conntrack и Sysctl ────────────────────────────────────────
zapret2_conntrack_module() {
    [ -r /proc/sys/net/netfilter/nf_conntrack_acct ] && return 0
    modprobe nf_conntrack 2>/dev/null || true
    [ -r /proc/sys/net/netfilter/nf_conntrack_acct ]
}

zapret2_conntrack_acct() {
    [ "$ZAPRET2_PROFILE" = v6 ] && return 0
    zapret2_conntrack_module || {
        log_error "Модуль nf_conntrack недоступен"
        return 1
    }
    local _cur
    _cur=$(sysctl -n net.netfilter.nf_conntrack_acct 2>/dev/null || echo 0)
    [ "$_cur" = 1 ] && return 0
    sysctl -w net.netfilter.nf_conntrack_acct=1 >/dev/null 2>&1 || {
        log_error "Не удалось включить net.netfilter.nf_conntrack_acct=1"
        return 1
    }
}

zapret2_apply_sysctl() {
    modprobe nf_conntrack 2>/dev/null || true
    local _save=false _mem_kb _tgt_max _tgt_bkt _cur_max _cur_bkt _cur_est _cur_tw
    local _want_est=3600 _want_tw=30
    local _hash="/sys/module/nf_conntrack/parameters/hashsize"

    if [ -z "${ZAPRET2_ORIG_TW_REUSE:-}" ]; then
        ZAPRET2_ORIG_TW_REUSE=$(sysctl -n net.ipv4.tcp_tw_reuse 2>/dev/null || echo "2")
        _save=true
    fi
    if [ -z "${ZAPRET2_ORIG_CT_MAX:-}" ] && [ -r /proc/sys/net/netfilter/nf_conntrack_max ]; then
        ZAPRET2_ORIG_CT_MAX=$(sysctl -n net.netfilter.nf_conntrack_max 2>/dev/null || true)
        ZAPRET2_ORIG_CT_BKT=$(sysctl -n net.netfilter.nf_conntrack_buckets 2>/dev/null || true)
        ZAPRET2_ORIG_CT_ESTAB=$(sysctl -n net.netfilter.nf_conntrack_tcp_timeout_established 2>/dev/null || true)
        ZAPRET2_ORIG_CT_TW=$(sysctl -n net.netfilter.nf_conntrack_tcp_timeout_time_wait 2>/dev/null || true)
        ZAPRET2_ORIG_CT_LIBERAL=$(sysctl -n net.netfilter.nf_conntrack_tcp_be_liberal 2>/dev/null || true)
        _save=true
    fi

    _mem_kb=$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo 2>/dev/null || echo 1048576)
    _tgt_max=262144
    [ "$_mem_kb" -lt 2097152 ] && _tgt_max=131072
    [ "$_mem_kb" -ge 8388608 ] && _tgt_max=524288
    _tgt_bkt=$(( _tgt_max / 4 ))

    local _need_v31_ct=false _need_acct=false _pf
    [ "$ZAPRET2_PROFILE" = v3.1 ] && _need_v31_ct=true
    [ "$ZAPRET2_PROFILE" != v6 ] && _need_acct=true
    for _pf in "${ZAPRET2_INSTANCE_DIR}"/*/profile; do
        [ -f "$_pf" ] || continue
        case "$(cat "$_pf" 2>/dev/null)" in
            v3.1) _need_v31_ct=true; _need_acct=true ;;
            v3|v2|v1) _need_acct=true ;;
        esac
    done

    mkdir -p /etc/sysctl.d /etc/modules-load.d 2>/dev/null || true
    printf 'nf_conntrack\n' > "$ZAPRET2_MODPROBE_CT_FILE" 2>/dev/null || true
    {
        echo "# MTPROTO_FIX_By_MEKO Zapret2 sysctl"
        echo "net.ipv4.tcp_tw_reuse = 1"
        if [ -r /proc/sys/net/netfilter/nf_conntrack_max ]; then
            [ "$_need_acct" = true ] && echo "net.netfilter.nf_conntrack_acct = 1"
            echo "net.netfilter.nf_conntrack_max = ${_tgt_max}"
            echo "net.netfilter.nf_conntrack_tcp_timeout_established = ${_want_est}"
            echo "net.netfilter.nf_conntrack_tcp_timeout_time_wait = ${_want_tw}"
            [ "$_need_v31_ct" = true ] && echo "net.netfilter.nf_conntrack_tcp_be_liberal = 0"
        fi
    } > "$ZAPRET2_SYSCTL_FILE" 2>/dev/null || true

    sysctl -w net.ipv4.tcp_tw_reuse=1 >/dev/null 2>&1 || true
    _cur_max=$(sysctl -n net.netfilter.nf_conntrack_max 2>/dev/null || true)
    if [[ "$_cur_max" =~ ^[0-9]+$ ]] && [ "$_cur_max" -lt "$_tgt_max" ]; then
        sysctl -w "net.netfilter.nf_conntrack_max=${_tgt_max}" >/dev/null 2>&1 || true
    fi
    _cur_bkt=$(sysctl -n net.netfilter.nf_conntrack_buckets 2>/dev/null || true)
    if [[ "$_cur_bkt" =~ ^[0-9]+$ ]] && [ "$_cur_bkt" -lt "$_tgt_bkt" ] && [ -w "$_hash" ] && [ /proc/self/ns/net -ef /proc/1/ns/net ]; then
        printf '%s\n' "$_tgt_bkt" > "$_hash" 2>/dev/null || true
    fi
    _cur_est=$(sysctl -n net.netfilter.nf_conntrack_tcp_timeout_established 2>/dev/null || true)
    if [[ "$_cur_est" =~ ^[0-9]+$ ]] && [ "$_cur_est" -gt "$_want_est" ]; then
        sysctl -w "net.netfilter.nf_conntrack_tcp_timeout_established=${_want_est}" >/dev/null 2>&1 || true
    fi
    _cur_tw=$(sysctl -n net.netfilter.nf_conntrack_tcp_timeout_time_wait 2>/dev/null || true)
    if [[ "$_cur_tw" =~ ^[0-9]+$ ]] && [ "$_cur_tw" -gt "$_want_tw" ]; then
        sysctl -w "net.netfilter.nf_conntrack_tcp_timeout_time_wait=${_want_tw}" >/dev/null 2>&1 || true
    fi
    if [ "$_need_v31_ct" = true ]; then
        sysctl -w net.netfilter.nf_conntrack_tcp_be_liberal=0 >/dev/null 2>&1 || true
    elif [ -n "${ZAPRET2_ORIG_CT_LIBERAL:-}" ]; then
        sysctl -w "net.netfilter.nf_conntrack_tcp_be_liberal=${ZAPRET2_ORIG_CT_LIBERAL}" >/dev/null 2>&1 || true
    fi
    [ "$_save" = true ] && [ "${ZAPRET2_ADDITIONAL:-false}" != true ] && save_settings 2>/dev/null || true
    return 0
}

zapret2_remove_sysctl() {
    [ -f "$ZAPRET2_SYSCTL_FILE" ] || [ -f "$ZAPRET2_MODPROBE_CT_FILE" ] || return 0
    rm -f "$ZAPRET2_SYSCTL_FILE" "$ZAPRET2_MODPROBE_CT_FILE"
    sysctl -w "net.ipv4.tcp_tw_reuse=${ZAPRET2_ORIG_TW_REUSE:-2}" >/dev/null 2>&1 || true
    [ -n "${ZAPRET2_ORIG_CT_MAX:-}" ] && sysctl -w "net.netfilter.nf_conntrack_max=${ZAPRET2_ORIG_CT_MAX}" >/dev/null 2>&1 || true
    [ -n "${ZAPRET2_ORIG_CT_ESTAB:-}" ] && sysctl -w "net.netfilter.nf_conntrack_tcp_timeout_established=${ZAPRET2_ORIG_CT_ESTAB}" >/dev/null 2>&1 || true
    [ -n "${ZAPRET2_ORIG_CT_TW:-}" ] && sysctl -w "net.netfilter.nf_conntrack_tcp_timeout_time_wait=${ZAPRET2_ORIG_CT_TW}" >/dev/null 2>&1 || true
    [ -n "${ZAPRET2_ORIG_CT_LIBERAL:-}" ] && sysctl -w "net.netfilter.nf_conntrack_tcp_be_liberal=${ZAPRET2_ORIG_CT_LIBERAL}" >/dev/null 2>&1 || true
    local _hash="/sys/module/nf_conntrack/parameters/hashsize"
    if [[ "${ZAPRET2_ORIG_CT_BKT:-}" =~ ^[0-9]+$ ]] && [ -w "$_hash" ] && [ /proc/self/ns/net -ef /proc/1/ns/net ]; then
        printf '%s\n' "$ZAPRET2_ORIG_CT_BKT" > "$_hash" 2>/dev/null || true
    fi
    ZAPRET2_ORIG_TW_REUSE=""; ZAPRET2_ORIG_CT_MAX=""; ZAPRET2_ORIG_CT_BKT=""
    ZAPRET2_ORIG_CT_ESTAB=""; ZAPRET2_ORIG_CT_TW=""; ZAPRET2_ORIG_CT_LIBERAL=""
    log_success "Параметры ядра zapret2 откачены и удалены"
}

# ── Docker bridge и детектор сети ─────────────────────────────
docker_container_ips() {
    local _name="$1"
    command -v docker >/dev/null 2>&1 || return 1
    docker inspect -f '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' "$_name" 2>/dev/null | grep -E '^[0-9]+\.'
}

detect_network_mode() {
    DETECTED_NETWORK_MODE="host"
    DETECTED_NETWORK_READY="true"
    DETECTED_CONTAINER=""
    if [ "${ZAPRET2_HOOK:-auto}" = "host" ]; then
        return 0
    fi
    if [ "${ZAPRET2_HOOK:-auto}" = "forward" ]; then
        DETECTED_NETWORK_MODE="bridge"
        return 0
    fi
    if command -v docker >/dev/null 2>&1; then
        local _port _cid _net
        _port=$(zapret2_main_port)
        _cid=$(docker ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | awk -v p=":${_port}->" 'index($0, p) > 0 {print $1; exit}')
        if [ -n "$_cid" ]; then
            _net=$(docker inspect -f '{{.HostConfig.NetworkMode}}' "$_cid" 2>/dev/null || echo "")
            if [ -n "$_net" ] && [ "$_net" != "host" ]; then
                DETECTED_NETWORK_MODE="bridge"
                DETECTED_CONTAINER="$_cid"
            fi
        fi
    fi
    return 0
}

zapret2_is_bridge_target() {
    [ "${ZAPRET2_HOOK:-auto}" = "forward" ] && return 0
    [ "${ZAPRET2_HOOK:-auto}" = "host" ] && return 1
    [ "$DETECTED_NETWORK_READY" = "true" ] || detect_network_mode
    [ "$DETECTED_NETWORK_MODE" = "bridge" ]
}

zapret2_v3_bridge_filter_ports() {
    local _ports="$1"
    if ! zapret2_is_bridge_target || [ -z "${DETECTED_CONTAINER:-}" ] || ! command -v docker >/dev/null 2>&1; then
        echo "$_ports"; return 0
    fi
    local _cport
    _cport=$(docker port "$DETECTED_CONTAINER" 2>/dev/null | awk -F'/' '$2 ~ /^tcp/ {print $1}' | paste -sd ',' -)
    if [ -n "$_cport" ]; then
        echo "${_ports},${_cport}" | tr ',' '\n' | sort -u | paste -sd ',' -
    else
        echo "$_ports"
    fi
}

# ── IP-исключения ─────────────────────────────────────────────
zapret2_exclude_file() { echo "${ZAPRET2_ETC_DIR}/exclude.ipv4"; }

zapret2_exclude_attached() {
    local _f; _f=$(zapret2_exclude_file)
    [ -s "$_f" ] && grep -Eq '^[0-9]' "$_f"
}

zapret2_exclude_normalize() {
    local _raw="${1:-}" _ip _mask=""
    _raw="${_raw//[[:space:]]/}"
    if [[ "$_raw" == */* ]]; then
        _ip="${_raw%/*}"; _mask="${_raw#*/}"
        [[ "$_mask" =~ ^[0-9]{1,2}$ ]] && [ "$((10#$_mask))" -ge 0 ] && [ "$((10#$_mask))" -le 32 ] || return 1
    else
        _ip="$_raw"
    fi
    zapret2_validate_ipv4 "$_ip" || return 1
    if [ -n "$_mask" ]; then echo "${_ip}/${_mask}"; else echo "$_ip"; fi
}

zapret2_exclude_change() {
    local _action="$1" _entry="$2" _file _tmp
    _file=$(zapret2_exclude_file)
    mkdir -p "$(dirname "$_file")" || return 1
    touch "$_file" || return 1
    _tmp=$(mktemp) || return 1
    if [ "$_action" = add ]; then
        if grep -qxF "$_entry" "$_file"; then
            rm -f "$_tmp"
            log_info "Запись уже есть в исключениях: $_entry"
            return 0
        fi
        { cat "$_file"; echo "$_entry"; } | grep -E '^[0-9]' | sort -u > "$_tmp"
    else
        grep -vxF "$_entry" "$_file" > "$_tmp" || true
    fi
    chmod 644 "$_tmp"
    chmod 755 "$(dirname "$_file")" 2>/dev/null || true
    mv -f "$_tmp" "$_file"
    if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
        zapret2_update_config
    fi
    log_success "IP-исключения обновлены (${_action}: ${_entry})"
}

zapret2_exclude_command() {
    local _action="${1:-list}" _entry
    case "$_action" in
        list)
            local _f; _f=$(zapret2_exclude_file)
            [ -s "$_f" ] && cat "$_f" || true
            ;;
        add|remove)
            _entry=$(zapret2_exclude_normalize "${2:-}") || {
                log_error "Укажите IPv4 или CIDR (например 1.2.3.4 или 10.0.0.0/8)"
                return 1
            }
            zapret2_exclude_change "$_action" "$_entry"
            ;;
        *)
            log_error "Использование: exclude list | add <ip/cidr> | remove <ip/cidr>"
            return 1
            ;;
    esac
}

# ── Скачивание и установка бинарника nfqws2 v1.0.9 ────────────
zapret2_detect_arch() {
    case "$(uname -m)" in
        x86_64|amd64) echo "amd64" ;;
        aarch64|arm64) echo "arm64" ;;
        *) echo "" ;;
    esac
}

zapret2_bundle_fresh() {
    [ -x "$ZAPRET2_BIN" ] || return 1
    "$ZAPRET2_BIN" --version 2>&1 | head -1 | grep -qF "$ZAPRET2_RELEASE"
}

zapret2_ensure_nft() {
    if command -v nft >/dev/null 2>&1; then return 0; fi
    log_info "Установка nftables..."
    if command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nftables
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q nftables
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q nftables
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache nftables
    else
        log_error "Не найден пакетный менеджер для установки nftables"
        return 1
    fi
}

zapret2_download_bundle() (
    local _arch _zapret_arch _ver="$ZAPRET2_RELEASE" _sha="$ZAPRET2_RELEASE_SHA256"
    _arch=$(zapret2_detect_arch)
    case "$_arch" in
        amd64) _zapret_arch="linux-x86_64" ;;
        arm64) _zapret_arch="linux-arm64" ;;
        *) log_error "Неподдерживаемая архитектура: $(uname -m)"; return 1 ;;
    esac

    local _url="https://github.com/bol-van/zapret2/releases/download/${_ver}/zapret2-${_ver}.tar.gz"
    local _tmpdir; _tmpdir=$(mktemp -d) || return 1
    trap 'rm -rf -- "$_tmpdir"' EXIT
    local _tar="${_tmpdir}/zapret2.tar.gz"

    log_info "Скачивание zapret2 ${_ver} (${_zapret_arch})..."
    if ! curl -fsSL --max-time 120 -o "$_tar" "$_url"; then
        log_error "Не удалось скачать ${_url}"
        return 1
    fi
    if ! printf '%s  %s\n' "$_sha" "$_tar" | sha256sum -c - >/dev/null 2>&1; then
        log_error "Контрольная сумма архива zapret2 ${_ver} не совпала"
        return 1
    fi

    tar -xzf "$_tar" -C "$_tmpdir" || { log_error "Не удалось распаковать архив zapret2"; return 1; }
    local _root; _root=$(find "$_tmpdir" -maxdepth 1 -mindepth 1 -type d | head -1)
    local _bindir="${_root}/binaries/${_zapret_arch}"
    [ -f "${_bindir}/nfqws2" ] || { log_error "nfqws2 не найден в ${_bindir}"; return 1; }

    local _luasrc="" _c
    for _c in "${_root}/lua" "${_root}/nfq2/lua" "${_root}/nfq/lua"; do
        if [ -d "$_c" ] && ls "$_c"/zapret-lib.lua* >/dev/null 2>&1; then
            _luasrc="$_c"; break
        fi
    done
    [ -n "$_luasrc" ] || { log_error "Lua-библиотеки zapret2 не найдены в архиве"; return 1; }

    mkdir -p "${ZAPRET2_DIR}/bin" "${ZAPRET2_LUA_DIR}" "${ZAPRET2_ETC_DIR}" || return 1
    install -m 755 "${_bindir}/nfqws2" "${ZAPRET2_DIR}/bin/nfqws2" || return 1
    [ -f "${_bindir}/mdig" ] && install -m 755 "${_bindir}/mdig" "${ZAPRET2_DIR}/bin/mdig"
    [ -f "${_bindir}/ip2net" ] && install -m 755 "${_bindir}/ip2net" "${ZAPRET2_DIR}/bin/ip2net"

    local _name
    for _name in zapret-lib zapret-antidpi zapret-auto; do
        if [ -f "${_luasrc}/${_name}.lua" ]; then
            cp -f "${_luasrc}/${_name}.lua" "${ZAPRET2_LUA_DIR}/"
        elif [ -f "${_luasrc}/${_name}.lua.gz" ]; then
            cp -f "${_luasrc}/${_name}.lua.gz" "${ZAPRET2_LUA_DIR}/"
        fi
    done
    printf 'zapret2 %s (%s)\n' "$_ver" "$(date -u +%Y-%m-%d)" > "${ZAPRET2_DIR}/version"
    local _vout; _vout=$("$ZAPRET2_BIN" --version 2>&1 | head -1 || echo "ok")
    log_success "nfqws2 установлен: ${_vout}"
)

# ── Генерация конфигов nfqws2 (поддержка мульти-очередей) ─────
zapret2_write_instance_conf() {
    local _i="$1" _port="$2" _dst="${3:-}" _profile="${4:-$ZAPRET2_PROFILE}"
    local _qnum=$(( ZAPRET2_QNUM + _i ))
    local _live; _live=$(zapret2_instance_conf "$_i")
    [ -n "$_dst" ] || _dst="$_live"
    local _out="$ZAPRET2_OUT_RANGE" _in="$ZAPRET2_IN_RANGE"
    if [ "$_profile" = v6 ] || [ "$_profile" = v3.1 ] || [ "$_profile" = v3 ] || [ "$_profile" = v2 ]; then
        _out=a; _in=a
    fi

    mkdir -p "$(dirname "$_dst")" || return 1
    {
        echo "--qnum ${_qnum}"
        echo "--fwmark=${ZAPRET2_FWMARK}"
        echo "--server"
        [ "${ZAPRET2_UID:-0}" = "0" ] && [ "${ZAPRET2_GID:-0}" = "0" ] || echo "--uid=${ZAPRET2_UID}:${ZAPRET2_GID}"
        if [ "${ZAPRET2_DEBUG:-false}" = "true" ]; then
            echo "--debug=@${ZAPRET2_DEBUG_LOG}"
        fi
        echo "--lua-init=@${ZAPRET2_LUA_DIR}/zapret-lib.lua"
        if [ "$_profile" = v1 ] || [ "$_profile" = v2 ]; then
            echo "--lua-init=@${ZAPRET2_LUA_DIR}/zapret-antidpi.lua"
        fi
        echo "--lua-init=@${ZAPRET2_LUA}"
        echo "--filter-tcp=${_port}"
        if [ "$_profile" != v6 ] && [ "${ZAPRET2_ADDITIONAL:-false}" != true ] && zapret2_exclude_attached; then
            echo "--ipset-exclude=$(zapret2_exclude_file)"
        fi
        echo "--out-range=${_out}"
        echo "--in-range=${_in}"
        echo "--payload-disable=all"

        case "$_profile" in
            v6)
                echo "--lua-desync=meko_v6:mode=${ZAPRET2_V6_MODE}:win=${ZAPRET2_V6_WIN}"
                ;;
            v3.1)
                local _ios_arg="all" _chop="$ZAPRET2_V31_CHOP" _bridge="" _other=""
                zapret2_is_bridge_target && _bridge=":bridge=1"
                [ "${ZAPRET2_V31_OTHER_FRAGMENT:-off}" != off ] || _other=":other_fragment=off"
                case "${ZAPRET2_V31_IOS:-normal}" in
                    bypass|exclude) _ios_arg="bypass" ;;
                    split) _ios_arg="split"; [ "$_chop" = "0" ] && _chop="${ZAPRET2_V31_IOS_MSS:-92}" ;;
                    *) _ios_arg="all" ;;
                esac
                echo "--lua-desync=paws:mode=ts:iosmode=ts:nots=${ZAPRET2_V31_NOTS}:fake=ssh:hold=${ZAPRET2_V31_HOLD}:shortch=${ZAPRET2_V31_SHORTCH}:holdwin=${ZAPRET2_V31_HOLD}:total=${ZAPRET2_V31_TOTAL}:seg=${ZAPRET2_V31_SEG}:tsback=120000:seqoff=1073741824:sh=${_chop}:shlimit=${ZAPRET2_V31_SH_LIMIT}:ios=${_ios_arg}:fb=${ZAPRET2_V31_FB}:fb_fail=${ZAPRET2_V31_FB_FAIL}:fb_stall=${ZAPRET2_V31_FB_STALL}:fb_grace=${ZAPRET2_V31_FB_GRACE}:fb_fwin=${ZAPRET2_V31_FB_FWIN}:fb_ttl=${ZAPRET2_V31_FB_TTL}:fb_burst=${ZAPRET2_V31_FB_BURST}:fb_bwin=${ZAPRET2_V31_FB_BWIN}:fb_win=${ZAPRET2_V31_FB_WIN}:fb_mid=${ZAPRET2_V31_FB_MID}:fb_bmid=${ZAPRET2_V31_FB_BMID}:fb_reset=${ZAPRET2_V31_FB_RESET}${_bridge}${_other}"
                ;;
            v3)
                local _ios_arg="split" _bridge="" _other=""
                zapret2_is_bridge_target && _bridge=":bridge=1"
                [ "${ZAPRET2_V3_OTHER_FRAGMENT:-on}" != off ] || _other=":other_fragment=off"
                case "${ZAPRET2_IOS:-exclude}" in
                    bypass) _ios_arg="bypass" ;;
                    normal) _ios_arg="all" ;;
                    *) _ios_arg="split" ;;
                esac
                echo "--lua-desync=paws:mode=ts:hold=${ZAPRET2_V3_HOLD}:total=${ZAPRET2_V3_TOTAL}:seg=1300:tsback=120000:seqoff=1073741824:sh=${ZAPRET2_V3_CHOP}:shlimit=8192:ios=${_ios_arg}${_bridge}${_other}"
                ;;
            v2)
                echo "--lua-desync=lets_resend"
                ;;
            *)
                echo "--lua-desync=lets_resend"
                ;;
        esac
        echo "--new"
    } > "$_dst"
}

zapret2_write_conf() {
    local _ports _n _i
    _ports=$(zapret2_filter_ports)
    if [ "$ZAPRET2_PROFILE" = v6 ] || [ "$ZAPRET2_PROFILE" = v3 ] || [ "$ZAPRET2_PROFILE" = v3.1 ]; then
        _ports=$(zapret2_v3_bridge_filter_ports "$_ports")
    fi
    local _excl; _excl=$(zapret2_exclude_file)
    [ -f "$_excl" ] && chmod 644 "$_excl" 2>/dev/null || true
    _n=$(zapret2_instance_count)
    # Удаляем лишние старые инстанс-конфиги
    rm -f "${ZAPRET2_CONF%.conf}-"*.conf 2>/dev/null || true
    for ((_i = 0; _i < _n; _i++)); do
        zapret2_write_instance_conf "$_i" "$_ports" "" "$ZAPRET2_PROFILE" || return 1
    done
    # Проверка конфигурации через nfqws2 --dry-run
    if [ -x "$ZAPRET2_BIN" ]; then
        local _chk; _chk=$(mktemp) || return 1
        { echo "--dry-run"; grep -v '^--debug=' "$ZAPRET2_CONF"; } > "$_chk"
        if ! "$ZAPRET2_BIN" "@${_chk}" >/dev/null 2>&1; then
            log_error "Ошибка проверки конфигурации nfqws2 (${ZAPRET2_PROFILE}):"
            "$ZAPRET2_BIN" "@${_chk}" 2>&1 | tail -10 >&2
            rm -f "$_chk"
            return 1
        fi
        rm -f "$_chk"
    fi
    if [ "${ZAPRET2_ADDITIONAL:-false}" != true ]; then
        log_success "Конфиг nfqws2 записан: ${ZAPRET2_CONF} (профиль=${ZAPRET2_PROFILE}, порты=${_ports}, очередей=${_n})"
    fi
}

# ── Генерация стартового скрипта и systemd unit ───────────────
zapret2_write_service() {
    local _n _i _script="$ZAPRET2_START_SCRIPT" _unit_path="/etc/systemd/system/${ZAPRET2_SERVICE}"
    _n=$(zapret2_instance_count)
    mkdir -p "$(dirname "$_script")" || return 1
    {
        echo '#!/bin/bash'
        echo 'set -euo pipefail'
        if [ "$_n" -eq 1 ]; then
            printf 'exec %q "@%s"\n' "$ZAPRET2_BIN" "$(zapret2_instance_conf 0)"
        else
            echo 'PIDS=()'
            echo 'cleanup() { for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null || true; done; wait 2>/dev/null || true; }'
            echo 'trap "cleanup; exit 0" TERM INT'
            echo 'trap cleanup EXIT'
            for ((_i = 0; _i < _n; _i++)); do
                printf '%q "@%s" &\n' "$ZAPRET2_BIN" "$(zapret2_instance_conf "$_i")"
                echo 'PIDS+=($!)'
            done
            echo 'wait -n'
            echo 'rc=$?'
            echo 'cleanup'
            echo 'exit "$rc"'
        fi
    } > "$_script"
    chmod 755 "$_script" || return 1

    cat > "$_unit_path" << EOF
[Unit]
Description=Zapret2 MTProto fix (${ZAPRET2_PROFILE})
After=network-online.target nftables.service
Wants=network-online.target
StartLimitIntervalSec=0

[Service]
Type=simple
ExecStart=${_script}
Restart=on-failure
RestartSec=3
SuccessExitStatus=143
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload 2>/dev/null || true
    if [ "${ZAPRET2_ADDITIONAL:-false}" != true ]; then
        log_success "Служба записана: ${_unit_path} (экземпляров nfqws2: ${_n})"
    fi
}

zapret2_write_all() {
    _zapret2_load_lua_lib || return 1
    zapret2_write_lua || return 1
    zapret2_write_conf || return 1
    zapret2_write_service || return 1
}

# ── NFT-правила (v6 stateless + v3.1/v3/v2/v1 + dry-run unshare) ──
_zapret2_iface_accept() {
    local _table="$1" _chain="$2" _dir="$3" _if
    [ -n "${ZAPRET2_EXCLUDE_IFACES:-}" ] || return 0
    local -a _ifs=()
    read -ra _ifs <<< "$ZAPRET2_EXCLUDE_IFACES"
    for _if in "${_ifs[@]}"; do
        [ -n "$_if" ] || continue
        nft "add rule ip $_table $_chain $_dir \"$_if\" counter accept"
    done
}

_zapret2_v3_bytes_match() {
    local _dir="$1" _limit
    case "$_dir" in
        original) _limit="${ZAPRET2_V3_IN_BYTES:-$ZAPRET2_DEFAULT_V3_QUEUE_BYTES}" ;;
        reply)    _limit="${ZAPRET2_V3_OUT_BYTES:-$ZAPRET2_DEFAULT_V3_QUEUE_BYTES}" ;;
        *) return 1 ;;
    esac
    zapret2_validate_v3_bytes "$_limit" || _limit="$ZAPRET2_DEFAULT_V3_QUEUE_BYTES"
    _limit=$((10#$_limit))
    [ "$_limit" -gt 0 ] || return 0
    printf 'ct %s bytes 0-%s' "$_dir" "$_limit"
}

_zapret2_v31_bytes_match() {
    local _dir="$1" _limit _def
    case "$_dir" in
        original) _def="$ZAPRET2_DEFAULT_V31_IN_BYTES"; _limit="${ZAPRET2_V31_IN_BYTES:-$_def}" ;;
        reply)    _def="$ZAPRET2_DEFAULT_V31_OUT_BYTES"; _limit="${ZAPRET2_V31_OUT_BYTES:-$_def}" ;;
        *) return 1 ;;
    esac
    zapret2_validate_v3_bytes "$_limit" || _limit="$_def"
    _limit=$((10#$_limit))
    [ "$_limit" -gt 0 ] || return 0
    printf 'ct %s bytes 0-%s ct %s packets 1-%s' "$_dir" "$_limit" "$_dir" "${ZAPRET2_DEFAULT_V31_MAX_PKTS:-16}"
}

_zapret2_v3_queue_rules() {
    local _table="$1" _chain="$2" _base="$3" _dir="$4" _bytes="$5" _queue="$6"
    local _qact; _qact=$(_zapret2_jhash_queue_expr "$_dir" "$_queue")
    nft "add rule ip $_table $_chain ${_base}ct direction $_dir tcp flags & (syn | fin | rst) != 0 counter ${_qact}" || return 1
    nft "add rule ip $_table $_chain ${_base}ct direction $_dir tcp flags & (syn | fin | rst) == 0 ${_bytes:+$_bytes }counter ${_qact}"
}

_zapret2_v31_invalid_rules() {
    local _table="$1" _fwmark="$2" _daddr="$3" _port="$4" _queue="$5" _create_pre="${6:-false}"
    local _qact; _qact=$(_zapret2_jhash_queue_expr original "$_queue")
    if [ "$_create_pre" = "true" ]; then
        nft "add chain ip $_table prerouting { type filter hook prerouting priority mangle; policy accept; }" || return 1
        _zapret2_iface_accept "$_table" prerouting iifname || return 1
    fi
    nft "add rule ip $_table prerouting meta mark and $_fwmark == 0x00000000 ${_daddr}tcp dport $_port ip dscp 0x3f ct state != invalid ip dscp set 0" || return 1
    nft "add rule ip $_table prerouting meta mark and $_fwmark == 0x00000000 ${_daddr}tcp dport $_port ct state invalid tcp flags & (fin | syn | rst | ack) == ack limit rate 200/second ip dscp set 0x3f counter ${_qact}" || return 1
    nft "add chain ip $_table prerouting_invalid { type filter hook prerouting priority mangle + 1; policy accept; }" || return 1
    _zapret2_iface_accept "$_table" prerouting_invalid iifname || return 1
    nft "add rule ip $_table prerouting_invalid ${_daddr}tcp dport $_port ct state invalid counter drop"
}

zapret2_limit_match() {
    [ "$ZAPRET2_PROFILE" != v6 ] && [ "$ZAPRET2_PROFILE" != v3 ] && [ "$ZAPRET2_PROFILE" != v3.1 ] || return 0
    local _l="${ZAPRET2_QUEUE_LIMIT:-64}"
    [[ "$_l" =~ ^[0-9]+$ ]] && [ "$_l" -gt 0 ] || return 0
    echo "tcp flags & (fin | syn | rst) == 0 ct packets > ${_l}"
}

_zapret2_apply_nft_v6() {
    local _table="$1" _fwmark="$2" _port="$3" _qspec="$4"
    local _qact; _qact=$(_zapret2_jhash_queue_expr reply "$_qspec")
    local _synack="tcp flags & (syn | ack) == syn,ack"

    nft delete table ip "$_table" 2>/dev/null || true
    nft add table ip "$_table" || return 1
    nft "add chain ip $_table predefrag { type filter hook output priority -401; policy accept; }" || return 1
    nft "add rule ip $_table predefrag meta mark and $_fwmark != 0x00000000 counter notrack" || return 1

    local _has_excl=false _elems=""
    if [ "${ZAPRET2_ADDITIONAL:-false}" != true ] && zapret2_exclude_attached; then
        _elems=$(grep -E '^[0-9]' "$(zapret2_exclude_file)" | paste -sd ',' -)
        if [ -n "$_elems" ]; then
            nft "add set ip $_table exclude_v4 { type ipv4_addr; flags interval; auto-merge; elements = { ${_elems//,/, } }; }" || return 1
            _has_excl=true
        fi
    fi

    nft "add chain ip $_table postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }" || return 1
    if zapret2_is_bridge_target; then
        local _reply_addr=""
        if [ "${DOCKER_BRIDGE_MODE:-simple}" = "precise" ] && [ -n "${DETECTED_CONTAINER:-}" ]; then
            local _cips; _cips=$(docker_container_ips "$DETECTED_CONTAINER" 2>/dev/null | paste -sd ',' -)
            [ -n "$_cips" ] && _reply_addr="ct reply ip saddr { ${_cips//,/, } } "
        fi
        _zapret2_iface_accept "$_table" postrouting iifname || return 1
        _zapret2_iface_accept "$_table" postrouting oifname || return 1
        [ "$_has_excl" = true ] && nft "add rule ip $_table postrouting ip daddr @exclude_v4 counter accept"
        nft "add rule ip $_table postrouting meta iif != 0 ct direction reply meta mark and $_fwmark == 0x00000000 meta l4proto tcp ${_reply_addr}ct original proto-dst ${_port} ${_synack} counter ${_qact}" || return 1
    else
        local _sa; _sa=$(zapret2_ip_match saddr)
        _zapret2_iface_accept "$_table" postrouting oifname || return 1
        [ "$_has_excl" = true ] && nft "add rule ip $_table postrouting ip daddr @exclude_v4 counter accept"
        nft "add rule ip $_table postrouting meta mark and $_fwmark == 0x00000000 ${_sa}tcp sport ${_port} ${_synack} counter ${_qact}" || return 1
    fi
    return 0
}

_zapret2_apply_nft_now() {
    [ "${ZAPRET2_ADDITIONAL:-false}" = true ] || zapret2_apply_sysctl
    zapret2_conntrack_acct || return 1

    local _table="$ZAPRET2_NFT_TABLE" _fwmark="$ZAPRET2_FWMARK"
    local _port; _port=$(zapret2_nft_port_spec)
    local _qspec; _qspec=$(zapret2_queue_spec)

    if [ "$ZAPRET2_PROFILE" = v6 ]; then
        _zapret2_apply_nft_v6 "$_table" "$_fwmark" "$_port" "$_qspec" || return 1
        if [ "${ZAPRET2_ADDITIONAL:-false}" != true ]; then
            log_success "NFT таблица ${_table} применена (v6 SYN+ACK-only, порты=${_port}, qnum=${_qspec})"
        fi
        return 0
    fi

    local _ct_mark="0x00040000" _combined_mark _ios_mark="0x00080000" _ios_fp _r
    _ios_fp=$(zapret2_ios_fingerprint)
    printf -v _combined_mark '0x%08x' "$(( _fwmark | _ct_mark ))"
    local _syn_match="tcp flags & (fin | syn | rst | ack) == syn"

    nft delete table ip "$_table" 2>/dev/null || true
    nft add table ip "$_table" || return 1
    nft "add chain ip $_table predefrag { type filter hook output priority -401; policy accept; }" || return 1
    if [ "$ZAPRET2_PROFILE" = v1 ]; then
        nft "add rule ip $_table predefrag meta mark ${_combined_mark} counter accept"
        nft "add chain ip $_table output { type route hook output priority mangle; policy accept; }"
        nft "add rule ip $_table output meta mark and ${_combined_mark} == ${_combined_mark} ct mark set ${_ct_mark} counter accept"
    fi
    nft "add rule ip $_table predefrag meta mark and $_fwmark != 0x00000000 counter notrack" || return 1

    local _is_v3x=false _in_m="" _out_m=""
    if [ "$ZAPRET2_PROFILE" = v3.1 ]; then
        _is_v3x=true
        _in_m=$(_zapret2_v31_bytes_match original); _out_m=$(_zapret2_v31_bytes_match reply)
    elif [ "$ZAPRET2_PROFILE" = v3 ]; then
        _is_v3x=true
        _in_m=$(_zapret2_v3_bytes_match original); _out_m=$(_zapret2_v3_bytes_match reply)
    fi

    if zapret2_is_bridge_target; then
        local _daddr_match="" _saddr_match="" _reply_addr=""
        if [ "${DOCKER_BRIDGE_MODE:-simple}" = "precise" ] && [ -n "${DETECTED_CONTAINER:-}" ]; then
            local _cips; _cips=$(docker_container_ips "$DETECTED_CONTAINER" 2>/dev/null | paste -sd ',' -)
            if [ -n "$_cips" ]; then
                _daddr_match="ip daddr { ${_cips//,/, } } "
                _saddr_match="ip saddr { ${_cips//,/, } } "
                _reply_addr="ct reply ip saddr { ${_cips//,/, } } "
            fi
        fi
        nft "add chain ip $_table forward { type filter hook forward priority mangle; policy accept; }" || return 1
        _zapret2_iface_accept "$_table" forward iifname
        _zapret2_iface_accept "$_table" forward oifname
        if [ "$ZAPRET2_PROFILE" != v3.1 ]; then
            local _pub_ip; _pub_ip=$(zapret2_ip_match daddr)
            nft "add chain ip $_table prerouting { type filter hook prerouting priority mangle; policy accept; }" || return 1
            _zapret2_iface_accept "$_table" prerouting iifname
            nft "add rule ip $_table prerouting ${_pub_ip}tcp dport ${_port} ct state invalid counter drop" || return 1
        fi
        if [ "$_is_v3x" = true ]; then
            _zapret2_v3_queue_rules "$_table" forward "${_daddr_match}ct direction original meta mark and $_fwmark == 0x00000000 meta l4proto tcp ct original proto-dst ${_port} " original "$_in_m" "$_qspec" || return 1
            nft "add chain ip $_table postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }" || return 1
            _zapret2_iface_accept "$_table" postrouting iifname
            _zapret2_iface_accept "$_table" postrouting oifname
            _zapret2_v3_queue_rules "$_table" postrouting "meta iif != 0 ct direction reply meta mark and $_fwmark == 0x00000000 meta l4proto tcp ${_reply_addr}ct original proto-dst ${_port} " reply "$_out_m" "$_qspec" || return 1
            if [ "$ZAPRET2_PROFILE" = v3.1 ]; then
                local _br_da; _br_da=$(zapret2_ip_match daddr)
                _zapret2_v31_invalid_rules "$_table" "$_fwmark" "$_br_da" "$_port" "$_qspec" true || return 1
            fi
        else
            case "$ZAPRET2_IOS" in
                bypass|exclude)
                    nft "add rule ip $_table forward ${_daddr_match}meta l4proto tcp ct original proto-dst ${_port} ${_syn_match} ${_ios_fp} counter ct mark set ${_ios_mark}"
                    nft "add rule ip $_table forward ${_daddr_match}ct mark ${_ios_mark} counter accept"
                    nft "add rule ip $_table forward ${_saddr_match}ct mark ${_ios_mark} counter accept" ;;
            esac
            local _lim; _lim=$(zapret2_limit_match)
            [ -n "$_lim" ] && nft "add rule ip $_table forward ${_lim} counter accept"
            local _qin _qout
            _qin=$(_zapret2_jhash_queue_expr original "$_qspec")
            _qout=$(_zapret2_jhash_queue_expr reply "$_qspec")
            nft "add rule ip $_table forward ${_daddr_match}ct direction original meta mark and $_fwmark == 0x00000000 meta l4proto tcp ct original proto-dst ${_port} counter ${_qin}"
            nft "add rule ip $_table forward ${_saddr_match}ct direction reply meta mark and $_fwmark == 0x00000000 meta l4proto tcp ct original proto-dst ${_port} counter ${_qout}"
        fi
        if [ "${ZAPRET2_ADDITIONAL:-false}" != true ]; then
            log_success "NFT таблица ${_table} применена в bridge-режиме (${ZAPRET2_PROFILE}, порты=${_port}, qnum=${_qspec})"
        fi
        return 0
    fi

    local _sa _da; _sa=$(zapret2_ip_match saddr); _da=$(zapret2_ip_match daddr)
    nft "add chain ip $_table postrouting { type filter hook postrouting priority srcnat + 1; policy accept; }" || return 1
    _zapret2_iface_accept "$_table" postrouting oifname
    nft "add chain ip $_table prerouting { type filter hook prerouting priority mangle; policy accept; }" || return 1
    _zapret2_iface_accept "$_table" prerouting iifname

    if [ "$_is_v3x" = true ]; then
        _zapret2_v3_queue_rules "$_table" postrouting "meta mark and $_fwmark == 0x00000000 ${_sa}tcp sport ${_port} " reply "$_out_m" "$_qspec" || return 1
        if [ "$ZAPRET2_PROFILE" = v3.1 ]; then
            _zapret2_v31_invalid_rules "$_table" "$_fwmark" "$_da" "$_port" "$_qspec" false || return 1
        else
            nft "add rule ip $_table prerouting ${_da}tcp dport ${_port} ct state invalid counter drop" || return 1
        fi
        _zapret2_v3_queue_rules "$_table" prerouting "meta mark and $_fwmark == 0x00000000 ${_da}tcp dport ${_port} " original "$_in_m" "$_qspec" || return 1
    else
        nft "add rule ip $_table prerouting ${_da}tcp dport ${_port} ct state invalid counter drop"
        case "$ZAPRET2_IOS" in
            bypass|exclude)
                nft "add rule ip $_table prerouting ${_da}tcp dport ${_port} ${_syn_match} ${_ios_fp} counter ct mark set ${_ios_mark}"
                nft "add rule ip $_table prerouting ct mark ${_ios_mark} counter accept"
                nft "add rule ip $_table postrouting ct mark ${_ios_mark} counter accept" ;;
        esac
        local _lim; _lim=$(zapret2_limit_match)
        [ -n "$_lim" ] && nft "add rule ip $_table postrouting ${_lim} counter accept"
        [ -n "$_lim" ] && nft "add rule ip $_table prerouting ${_lim} counter accept"
        local _qin _qout
        _qin=$(_zapret2_jhash_queue_expr original "$_qspec")
        _qout=$(_zapret2_jhash_queue_expr reply "$_qspec")
        nft "add rule ip $_table postrouting meta mark and $_fwmark == 0x00000000 ${_sa}tcp sport ${_port} counter ${_qout}"
        nft "add rule ip $_table prerouting meta mark and $_fwmark == 0x00000000 ${_da}tcp dport ${_port} counter ${_qin}"
    fi
    if [ "${ZAPRET2_ADDITIONAL:-false}" != true ]; then
        log_success "NFT таблица ${_table} применена (${ZAPRET2_PROFILE}, порты=${_port}, qnum=${_qspec})"
    fi
}

zapret2_apply_nft() {
    zapret2_ensure_nft || return 1
    if unshare -n true 2>/dev/null; then
        local _rec; _rec=$(mktemp) || return 1
        if ! (
            zapret2_apply_sysctl() { :; }
            zapret2_conntrack_acct() { :; }
            log_success() { :; }; log_info() { :; }; log_warning() { :; }
            nft() { [ "$1" = delete ] && return 0; { printf '%q ' nft "$@"; echo; } >> "$_rec"; }
            _zapret2_apply_nft_now
        ) >/dev/null 2>&1 || [ ! -s "$_rec" ]; then
            log_error "Не удалось сформировать NFT-правила Zapret2"
            rm -f "$_rec"
            return 1
        fi
        if ! unshare -n bash -e "$_rec" >/dev/null 2>&1; then
            log_error "Новые NFT-правила Zapret2 не прошли проверку в unshare -n — прежние правила сохранены"
            unshare -n bash -e "$_rec" 2>&1 | tail -5 >&2 || true
            rm -f "$_rec"
            return 1
        fi
        rm -f "$_rec"
    fi
    _zapret2_apply_nft_now
}

zapret2_remove_nft() {
    nft delete table ip "${ZAPRET2_NFT_TABLE}" 2>/dev/null || true
    log_success "NFT таблица ${ZAPRET2_NFT_TABLE} удалена"
}

# ── Служба и управление жизненным циклом ──────────────────────
zapret2_has_residue() {
    [ -f "/etc/systemd/system/${ZAPRET2_SERVICE}" ] ||
        [ -f "$ZAPRET2_START_SCRIPT" ] ||
        [ -d "$ZAPRET2_DIR" ] ||
        [ -d "$ZAPRET2_ETC_DIR" ] ||
        nft list table ip "$ZAPRET2_NFT_TABLE" >/dev/null 2>&1 ||
        zapret2_have_instances
}

zapret2_status() {
    load_settings 2>/dev/null || true
    local _inst_note="" _cnt=0 _f
    for _f in "${ZAPRET2_INSTANCE_DIR}"/*/profile; do
        [ -f "$_f" ] && _cnt=$((_cnt + 1))
    done
    [ "$_cnt" -gt 0 ] && _inst_note=" +${_cnt} экз."
    if systemctl is-active "$ZAPRET2_SERVICE" >/dev/null 2>&1 && nft list table ip "$ZAPRET2_NFT_TABLE" >/dev/null 2>&1; then
        local _p=""
        case "$ZAPRET2_PROFILE" in
            v6)
                _p="v6 MEKO (${ZAPRET2_V6_MODE})"
                [ "$ZAPRET2_V6_MODE" != seq0 ] && _p="v6 MEKO (${ZAPRET2_V6_MODE} win=${ZAPRET2_V6_WIN})"
                ;;
            v3.1) _p="v3.1 (hold=${ZAPRET2_V31_HOLD} total=${ZAPRET2_V31_TOTAL} nots=${ZAPRET2_V31_NOTS})" ;;
            v3)   _p="v3 (hold=${ZAPRET2_V3_HOLD} total=${ZAPRET2_V3_TOTAL} sh=${ZAPRET2_V3_CHOP})" ;;
            v2)   _p="v2 (win=${ZAPRET2_V2_WIN} len=${ZAPRET2_V2_LEN})" ;;
            *)    _p="v1 (split=${ZAPRET2_SPLIT_LEN})" ;;
        esac
        echo -e "${GREEN}активен${NC} (${_p}, порты=$(zapret2_filter_ports), q=$(zapret2_queue_spec)${_inst_note})"
    elif [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
        echo -e "${YELLOW}установлен, не активен${NC} (${ZAPRET2_PROFILE}${_inst_note})"
    else
        echo -e "${DIM}не установлен${NC}${_inst_note}"
    fi
}

zapret2_start() {
    [ -x "$ZAPRET2_BIN" ] || { log_error "Бинарник nfqws2 не найден: ${ZAPRET2_BIN}"; return 1; }
    systemctl daemon-reload
    systemctl reset-failed "$ZAPRET2_SERVICE" 2>/dev/null || true
    systemctl enable "$ZAPRET2_SERVICE" >/dev/null 2>&1 || true
    systemctl restart "$ZAPRET2_SERVICE" 2>/dev/null || true
    sleep 1
    if systemctl is-active "$ZAPRET2_SERVICE" >/dev/null 2>&1; then
        ZAPRET2_SERVICE_ENABLED="true"
        save_settings
        log_success "Zapret2 запущен и добавлен в автозапуск"
    else
        log_error "Zapret2 не запустился"
        journalctl -u "$ZAPRET2_SERVICE" -n 15 --no-pager 2>/dev/null || true
        return 1
    fi
}

zapret2_start_existing() {
    [ -x "$ZAPRET2_BIN" ] || { log_error "Бинарник nfqws2 не найден: ${ZAPRET2_BIN} (выполните установку)"; return 1; }
    DETECTED_NETWORK_READY="false"
    detect_network_mode
    zapret2_write_all || return 1
    zapret2_apply_nft || return 1
    zapret2_start
}

zapret2_stop() {
    systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
    systemctl disable "$ZAPRET2_SERVICE" 2>/dev/null || true
    nft delete table ip "$ZAPRET2_NFT_TABLE" 2>/dev/null || true
    ZAPRET2_SERVICE_ENABLED="false"
    save_settings 2>/dev/null || true
    log_success "Zapret2 остановлен"
}

zapret2_update_config() {
    [ "${ZAPRET2_APPLIED:-false}" = "true" ] || return 0
    DETECTED_NETWORK_READY="false"
    detect_network_mode
    zapret2_write_all || return 1
    zapret2_apply_nft || return 1
    zapret2_start || return 1
    if zapret2_is_bridge_target && [ "${DOCKER_BRIDGE_MODE:-simple}" = "precise" ]; then
        generate_bridge_watch_script
    else
        remove_bridge_watch_service
    fi
}

zapret2_set_profile() {
    local _p="$1"
    case "$_p" in v6|v3.1|v3|v2|v1) ;; *) log_error "Неизвестный профиль Zapret2: $_p (доступны: v6, v3.1, v3, v2, v1)"; return 1 ;; esac
    [ "$ZAPRET2_PROFILE" != "$_p" ] && ZAPRET2_PREV_PROFILE="$ZAPRET2_PROFILE"
    ZAPRET2_PROFILE="$_p"
    save_settings
    log_success "Выбран профиль Zapret2: ${_p}"
    if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
        zapret2_update_config
    fi
}

# ── Снятие старых SYN-лимитеров перед установкой Zapret2 ──────
_syn_limiter_remove() {
    local _u _num _h
    for _u in mtpr-synfix.service mtpr-nft-synfix.service; do
        if systemctl is-active "$_u" >/dev/null 2>&1 || systemctl is-enabled "$_u" >/dev/null 2>&1; then
            systemctl stop "$_u" 2>/dev/null || true
            systemctl disable "$_u" 2>/dev/null || true
        fi
    done
    if command -v iptables >/dev/null 2>&1; then
        while iptables -C INPUT -j MTPR_SYNFIX 2>/dev/null; do
            iptables -D INPUT -j MTPR_SYNFIX 2>/dev/null || break
        done
        if iptables -L MTPR_SYNFIX -n >/dev/null 2>&1; then
            iptables -F MTPR_SYNFIX 2>/dev/null || true
            iptables -X MTPR_SYNFIX 2>/dev/null || true
        fi
        local _u32="32 & 0x000FFFFF = 0x0002FFFF && 40 & 0xFF000000 = 0x02000000 && 44 & 0xFFFF0000 = 0x01030000 && 48 & 0xFFFFFF00 = 0x01010800 && 60 & 0xFFFFFFFF = 0x04020000"
        while IFS= read -r _num; do
            [ -n "$_num" ] && iptables -t mangle -D PREROUTING "$_num" 2>/dev/null || true
        done < <(iptables -t mangle -L PREROUTING --line-numbers -n 2>/dev/null | grep "$_u32" | awk '{print $1}' | tac)
    fi
    if command -v nft >/dev/null 2>&1; then
        nft delete table inet mtpr_synfix 2>/dev/null || true
        nft delete table inet "${NFT_TABLE:-telemt_limit}" 2>/dev/null || true
        for _h in $(nft -a list chain ip mangle PREROUTING 2>/dev/null | grep 'xt match "u32".*meta mark set 0x400' | grep -o 'handle [0-9]*' | awk '{print $2}'); do
            nft delete rule ip mangle PREROUTING handle "$_h" 2>/dev/null || true
        done
    fi
}

# ── Watcher для Docker bridge ─────────────────────────────────
generate_bridge_watch_script() {
    cat > "$WATCHER_SCRIPT" << 'EOF'
#!/bin/bash
set -uo pipefail
source /opt/mtpr-simple/data/zapret2_fix.sh
load_settings 2>/dev/null || true
_last=""
while true; do
    detect_network_mode || true
    _cur=""
    if [ -n "${DETECTED_CONTAINER:-}" ]; then
        _cur=$(docker_container_ips "$DETECTED_CONTAINER" 2>/dev/null | sort | paste -sd ',' - || true)
    fi
    if [ "$_cur" != "$_last" ] && [ -n "$_cur" ]; then
        zapret2_apply_nft >/dev/null 2>&1 || true
        _last="$_cur"
    fi
    sleep "${BRIDGE_WATCH_INTERVAL:-5}"
done
EOF
    chmod 755 "$WATCHER_SCRIPT"
    cat > "/etc/systemd/system/${WATCHER_UNIT}" << EOF
[Unit]
Description=Zapret2 Docker bridge IP watcher
After=docker.service ${ZAPRET2_SERVICE}

[Service]
Type=simple
ExecStart=${WATCHER_SCRIPT}
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload 2>/dev/null || true
    systemctl enable --now "$WATCHER_UNIT" >/dev/null 2>&1 || true
}

remove_bridge_watch_service() {
    systemctl stop "$WATCHER_UNIT" 2>/dev/null || true
    systemctl disable "$WATCHER_UNIT" 2>/dev/null || true
    rm -f "/etc/systemd/system/${WATCHER_UNIT}" "$WATCHER_SCRIPT"
    systemctl daemon-reload 2>/dev/null || true
    systemctl reset-failed "$WATCHER_UNIT" 2>/dev/null || true
}

# ── Установка (интерактивная и автоматическая) ────────────────
zapret2_install() {
    load_settings 2>/dev/null || true
    detect_network_mode
    _syn_limiter_remove

    # Останавливаем собственный экземпляр до поиска свободной очереди
    if systemctl is-active "$ZAPRET2_SERVICE" >/dev/null 2>&1; then
        systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
    fi

    if ! zapret2_bundle_fresh; then
        zapret2_download_bundle || return 1
    else
        log_info "nfqws2 ${ZAPRET2_RELEASE} уже установлен"
    fi

    local _n; _n=$(zapret2_instance_count)
    if zapret2_range_in_use "$ZAPRET2_QNUM" "$_n"; then
        local _free
        _free=$(zapret2_find_free_queue 250 299 "$_n" || zapret2_find_free_queue 201 249 "$_n") || {
            log_error "Не удалось найти ${_n} свободных очередей NFQUEUE"
            return 1
        }
        log_warning "Очередь ${ZAPRET2_QNUM} занята — переходим на ${_free}"
        ZAPRET2_QNUM="$_free"
    fi

    zapret2_write_all || return 1
    zapret2_apply_nft || return 1
    if ! zapret2_start; then
        zapret2_remove_nft 2>/dev/null || true
        return 1
    fi

    if zapret2_is_bridge_target && [ "${DOCKER_BRIDGE_MODE:-simple}" = "precise" ]; then
        generate_bridge_watch_script
    else
        remove_bridge_watch_service
    fi

    ZAPRET2_APPLIED="true"
    ZAPRET2_SERVICE_ENABLED="true"
    save_settings
    log_success "Zapret2 (${ZAPRET2_PROFILE}) установлен на порты: $(zapret2_filter_ports) (NFQUEUE $(zapret2_queue_spec))"
}

zapret2_install_auto() {
    local _port="${1:-443}" _profile="${2:-v6}"
    load_settings 2>/dev/null || true
    if [ -n "$_port" ]; then
        if [[ "$_port" == *,* ]]; then
            local _first="${_port%%,*}" _rest="${_port#*,}"
            _first="${_first//[[:space:]]/}"
            if zapret2_validate_port_num "$_first"; then
                ZAPRET2_PORT="$((10#$_first))"
                SERVER_PORT="$ZAPRET2_PORT"
                if zapret2_validate_extra_ports "$_rest"; then
                    ZAPRET2_EXTRA_PORTS="${_rest//[[:space:]]/}"
                fi
            fi
        elif zapret2_validate_port_num "$_port"; then
            ZAPRET2_PORT="$((10#$_port))"
            SERVER_PORT="$ZAPRET2_PORT"
        fi
    fi
    case "${_profile:-v6}" in
        v6|v3.1|v3|v2|v1) ZAPRET2_PROFILE="$_profile" ;;
        *) ZAPRET2_PROFILE="v6" ;;
    esac
    save_settings
    zapret2_install
}

# ── Дополнительные экземпляры Zapret2 по публичным TCP-портам ─
zapret2_instance_unit() { printf 'mtpr-zapret2@%s.service\n' "$1"; }

zapret2_have_instances() {
    local _f
    for _f in "${ZAPRET2_INSTANCE_DIR}"/*/profile; do
        [ -f "$_f" ] && return 0
    done
    return 1
}

_zapret2_port_overlaps() {
    local _p="$1" _list="$2" _item _a _b
    local -a _parts=()
    IFS=',' read -ra _parts <<< "$_list"
    for _item in "${_parts[@]}"; do
        _item="${_item//[[:space:]]/}"
        [ -n "$_item" ] || continue
        if [[ "$_item" == *-* ]]; then
            _a="${_item%-*}"; _b="${_item#*-}"
            (( _p >= _a && _p <= _b )) && return 0
        elif [ "$_p" = "$_item" ]; then
            return 0
        fi
    done
    return 1
}

zapret2_check_instance_port() {
    local _port="$1"
    if [ "${ZAPRET2_APPLIED:-false}" = "true" ] || nft list table ip "$ZAPRET2_NFT_TABLE" >/dev/null 2>&1; then
        if _zapret2_port_overlaps "$_port" "$(zapret2_filter_ports)"; then
            log_error "Порт ${_port} уже занят основным экземпляром Zapret2 ($(zapret2_filter_ports))"
            return 1
        fi
    fi
    return 0
}

zapret2_instance_queue() {
    local _q _f _res
    modprobe nfnetlink_queue 2>/dev/null || true
    for ((_q = 1000; _q <= 65520; _q += 16)); do
        for _f in "${ZAPRET2_INSTANCE_DIR}"/*/queue; do
            [ -f "$_f" ] || continue
            read -r _res < "$_f" || continue
            [ "$_res" = "$_q" ] && continue 2
        done
        zapret2_range_in_use "$_q" 16 && continue
        if (( _q + 15 < ZAPRET2_QNUM || _q >= ZAPRET2_QNUM + 16 )); then
            echo "$_q"; return 0
        fi
    done
    log_error "Свободный диапазон NFQUEUE не найден"
    return 1
}

zapret2_instance_status() {
    local _f _port _prof _act _found=0
    for _f in "${ZAPRET2_INSTANCE_DIR}"/*/profile; do
        [ -f "$_f" ] || continue
        _found=1
        _port="${_f%/profile}"; _port="${_port##*/}"
        read -r _prof < "$_f" || continue
        if systemctl is-active "$(zapret2_instance_unit "$_port")" >/dev/null 2>&1; then
            _act="${GREEN}работает${NC}"
        else
            _act="${DIM}остановлен${NC}"
        fi
        echo -e "  :${_port}  профиль=${BOLD}${_prof}${NC}  ${_act}"
    done
    [ "$_found" -eq 1 ] || echo -e "  ${DIM}Дополнительных экземпляров нет${NC}"
}

_zapret2_instance_run() (
    local _port="$1" _dir="$2" _profile="$3" _queue="$4" _unit
    _unit=$(zapret2_instance_unit "$_port")
    local ZAPRET2_PORT="$_port" ZAPRET2_EXTRA_PORTS="" ZAPRET2_PROFILE="$_profile"
    local ZAPRET2_QNUM="$_queue" ZAPRET2_SERVICE="$_unit" ZAPRET2_NFT_TABLE="MTProto_${_port}"
    local ZAPRET2_ETC_DIR="$_dir" ZAPRET2_CONF="$_dir/mtproto.conf"
    local ZAPRET2_START_SCRIPT="$_dir/start.sh" ZAPRET2_DEBUG_LOG="$_dir/nfqws2.log"
    local ZAPRET2_LUA="$_dir/mtproto.lua" ZAPRET2_ADDITIONAL="true"
    local ZAPRET2_INSTANCES="1"

    _zapret2_load_lua_lib || return 1
    zapret2_write_lua && zapret2_write_conf && zapret2_write_service || return 1
    if zapret2_apply_nft && systemctl start "$_unit" && systemctl enable "$_unit" >/dev/null 2>&1; then
        sleep 1
        if systemctl is-active "$_unit" >/dev/null 2>&1; then
            log_success "Доп. экземпляр Zapret2 :${_port} запущен (${_profile}, qnum=${_queue})"
            return 0
        fi
    fi
    zapret2_instance_stop "$_port" || true
    log_error "Доп. экземпляр Zapret2 :${_port} не запустился"
    return 1
)

zapret2_instance_start() {
    local _port="$1" _dir="${ZAPRET2_INSTANCE_DIR}/${_port}" _prof _queue _unit
    zapret2_check_instance_port "$_port" || return 1
    _unit=$(zapret2_instance_unit "$_port")
    if systemctl is-active "$_unit" >/dev/null 2>&1; then
        log_info "Экземпляр :${_port} уже работает"
        return 0
    fi
    if ! zapret2_bundle_fresh; then
        zapret2_download_bundle || return 1
    fi
    read -r _prof < "$_dir/profile" || return 1
    if [ ! -f "$_dir/queue" ]; then
        _queue=$(zapret2_instance_queue) || return 1
        printf '%s\n' "$_queue" > "$_dir/queue" || return 1
    else
        read -r _queue < "$_dir/queue" || return 1
    fi
    ( ZAPRET2_PROFILE="$_prof" ZAPRET2_ADDITIONAL="true" zapret2_apply_sysctl ) || return 1
    _zapret2_instance_run "$_port" "$_dir" "$_prof" "$_queue"
}

zapret2_instance_stop() {
    local _port="$1" _unit
    _unit=$(zapret2_instance_unit "$_port")
    systemctl stop "$_unit" 2>/dev/null || true
    systemctl disable "$_unit" >/dev/null 2>&1 || true
    nft delete table ip "MTProto_${_port}" 2>/dev/null || true
    log_success "Экземпляр Zapret2 :${_port} остановлен"
}

zapret2_instance_remove() {
    local _port="$1" _dir="${ZAPRET2_INSTANCE_DIR}/${_port}"
    zapret2_instance_stop "$_port" || true
    rm -f -- "/etc/systemd/system/$(zapret2_instance_unit "$_port")"
    systemctl daemon-reload 2>/dev/null || true
    systemctl reset-failed "$(zapret2_instance_unit "$_port")" 2>/dev/null || true
    rm -rf -- "$_dir"
    if ! zapret2_have_instances && [ "${ZAPRET2_APPLIED:-false}" != "true" ]; then
        zapret2_remove_sysctl
        save_settings 2>/dev/null || true
    fi
    log_success "Экземпляр Zapret2 :${_port} удалён"
}

zapret2_instance_command() {
    local _act="${1:-status}" _port="${2:-}" _prof="${3:-v6}" _dir
    case "$_act" in
        status) zapret2_instance_status; return 0 ;;
        add|start|stop|remove) ;;
        *) log_error "Использование: instance add <port> [v6|v3.1|v3|v2|v1] | start|stop|remove <port> | status"; return 1 ;;
    esac
    zapret2_validate_port_num "$_port" || { log_error "Некорректный TCP-порт: $_port"; return 1; }
    _dir="${ZAPRET2_INSTANCE_DIR}/${_port}"
    if [ "$_act" = add ]; then
        case "$_prof" in v6|v3.1|v3|v2|v1) ;; *) log_error "Неизвестный профиль: $_prof"; return 1 ;; esac
        [ ! -f "$_dir/profile" ] || { log_error "Экземпляр :${_port} уже существует"; return 1; }
        zapret2_check_instance_port "$_port" || return 1
        mkdir -p "$_dir" || return 1
        printf '%s\n' "$_prof" > "$_dir/profile" || return 1
        log_success "Добавлен экземпляр Zapret2 :${_port} (${_prof})"
        zapret2_instance_start "$_port"
        return $?
    fi
    [ -f "$_dir/profile" ] || { log_error "Экземпляр :${_port} не найден"; return 1; }
    case "$_act" in
        start)  zapret2_instance_start "$_port" ;;
        stop)   zapret2_instance_stop "$_port" ;;
        remove) zapret2_instance_remove "$_port" ;;
    esac
}

# ── Чистое удаление без хвостов ───────────────────────────────
zapret2_full_cleanup() {
    local _f _port _tbl _unit
    # 1) Все доп. экземпляры (и по каталогу, и по оставшимся systemd/nft)
    for _f in "${ZAPRET2_INSTANCE_DIR}"/*/profile; do
        [ -f "$_f" ] || continue
        _port="${_f%/profile}"; _port="${_port##*/}"
        zapret2_instance_remove "$_port" || true
    done
    for _unit in /etc/systemd/system/mtpr-zapret2@*.service; do
        [ -f "$_unit" ] || continue
        _unit=$(basename "$_unit")
        systemctl stop "$_unit" 2>/dev/null || true
        systemctl disable "$_unit" >/dev/null 2>&1 || true
        rm -f "/etc/systemd/system/${_unit}"
    done
    while IFS= read -r _tbl; do
        [ -n "$_tbl" ] && nft delete table ip "$_tbl" 2>/dev/null || true
    done < <(nft list tables ip 2>/dev/null | awk '$3 ~ /^MTProto(_[0-9]+)?$/ {print $3}')
    nft delete table ip "$ZAPRET2_NFT_TABLE" 2>/dev/null || true

    # 2) Основная служба и watcher
    systemctl stop "$ZAPRET2_SERVICE" 2>/dev/null || true
    systemctl disable "$ZAPRET2_SERVICE" >/dev/null 2>&1 || true
    rm -f "/etc/systemd/system/${ZAPRET2_SERVICE}" "$ZAPRET2_START_SCRIPT"
    remove_bridge_watch_service
    systemctl daemon-reload 2>/dev/null || true
    systemctl reset-failed "$ZAPRET2_SERVICE" 2>/dev/null || true

    # 3) Sysctl откат и удаление конфигов/бинарников/логов
    zapret2_remove_sysctl
    rm -f "$ZAPRET2_DEBUG_LOG"
    rm -rf "$ZAPRET2_DIR" "$ZAPRET2_ETC_DIR"

    ZAPRET2_APPLIED="false"
    ZAPRET2_SERVICE_ENABLED="false"
    [ -d "$INSTALL_DIR" ] && save_settings 2>/dev/null || true
    log_success "Zapret2 полностью удалён без остатков"
}

zapret2_remove() { zapret2_full_cleanup; }
zapret2_cleanup_failed_install() { zapret2_full_cleanup; }

# ── Сброс параметров Zapret2 к дефолту ────────────────────────
zapret2_reset_defaults() {
    ZAPRET2_PROFILE="v6"
    ZAPRET2_V6_MODE="seq0"
    ZAPRET2_V6_WIN="32"
    ZAPRET2_V31_HOLD="$ZAPRET2_DEFAULT_V31_HOLD"
    ZAPRET2_V31_TOTAL="$ZAPRET2_DEFAULT_V31_TOTAL"
    ZAPRET2_V31_SEG="$ZAPRET2_DEFAULT_V31_SEG"
    ZAPRET2_V31_CHOP="$ZAPRET2_DEFAULT_V31_CHOP"
    ZAPRET2_V31_SH_LIMIT="$ZAPRET2_DEFAULT_V31_SH_LIMIT"
    ZAPRET2_V31_OTHER_FRAGMENT="$ZAPRET2_DEFAULT_V31_OTHER_FRAGMENT"
    ZAPRET2_V31_NOTS="$ZAPRET2_DEFAULT_V31_NOTS"
    ZAPRET2_V31_SHORTCH="$ZAPRET2_DEFAULT_V31_SHORTCH"
    ZAPRET2_V31_IOS="$ZAPRET2_DEFAULT_V31_IOS"
    ZAPRET2_V31_IOS_MSS="$ZAPRET2_DEFAULT_V31_IOS_MSS"
    ZAPRET2_V31_IN_BYTES="$ZAPRET2_DEFAULT_V31_IN_BYTES"
    ZAPRET2_V31_OUT_BYTES="$ZAPRET2_DEFAULT_V31_OUT_BYTES"
    ZAPRET2_V31_FB="$ZAPRET2_DEFAULT_V31_FB"
    ZAPRET2_V3_HOLD="500"; ZAPRET2_V3_TOTAL="55296"; ZAPRET2_V3_CHOP="92"
    ZAPRET2_V3_IN_BYTES="12288"; ZAPRET2_V3_OUT_BYTES="12288"; ZAPRET2_V3_OTHER_FRAGMENT="on"
    ZAPRET2_V2_WIN="768"; ZAPRET2_V2_LEN="256"; ZAPRET2_V2_RELEASE="1400"
    ZAPRET2_IOS="exclude"; ZAPRET2_IOS_MSS="92"
    ZAPRET2_FILTER_IP_ENABLED="false"; ZAPRET2_FILTER_IP=""
    ZAPRET2_EXCLUDE_IFACES=""; ZAPRET2_HOOK="auto"; ZAPRET2_INSTANCES="auto"
    ZAPRET2_UID="0"; ZAPRET2_GID="0"; ZAPRET2_DEBUG="false"
    save_settings
    log_success "Настройки Zapret2 сброшены к значениям по умолчанию (профиль v6)"
    if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then zapret2_update_config; fi
}

# ── Диагностика wscale / NFT / очередей ───────────────────────
zapret2_check_wscale() {
    local _rmem _wmem _sc
    _rmem=$(sysctl -n net.ipv4.tcp_rmem 2>/dev/null || echo "?")
    _wmem=$(sysctl -n net.ipv4.tcp_wmem 2>/dev/null || echo "?")
    _sc=$(sysctl -n net.ipv4.tcp_window_scaling 2>/dev/null || echo "?")
    echo -e "  ${BOLD}TCP wscale:${NC} scaling=${_sc} · rmem=[${_rmem}] · wmem=[${_wmem}]"
    echo -e "  ${BOLD}nf_conntrack:${NC} acct=$(sysctl -n net.netfilter.nf_conntrack_acct 2>/dev/null || echo "n/a") · be_liberal=$(sysctl -n net.netfilter.nf_conntrack_tcp_be_liberal 2>/dev/null || echo "n/a") · max=$(sysctl -n net.netfilter.nf_conntrack_max 2>/dev/null || echo "n/a")"
    if zapret2_jhash_queue_supported; then
        echo -e "  ${BOLD}jhash multi-queue:${NC} ${GREEN}поддерживается${NC}"
    else
        echo -e "  ${BOLD}jhash multi-queue:${NC} ${YELLOW}нет (1 очередь)${NC}"
    fi
}

# ── Интерактивные меню ────────────────────────────────────────
_z2_ensure_common() {
    declare -f meko_menu >/dev/null 2>&1 && return 0
    local _dir
    _dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)"
    if [ -r "/opt/mtpr-simple/data/common.sh" ]; then
        # shellcheck source=/dev/null
        . "/opt/mtpr-simple/data/common.sh"
    elif [ -r "${_dir}/common.sh" ]; then
        # shellcheck source=/dev/null
        . "${_dir}/common.sh"
    fi
}

_zapret2_profile_label() {
    case "$ZAPRET2_PROFILE" in
        v6)   echo "v6 — MEKO 1-byte seq=S0 ★" ;;
        v3.1) echo "v3.1 — MTProxyL PAWS 3.5 КБ" ;;
        v3)   echo "v3 — PAWS 55 КБ" ;;
        v2)   echo "v2 — адаптивное окно wscale" ;;
        *)    echo "v1 — фиксированное окно" ;;
    esac
}

show_zapret2_profile_menu() {
    _z2_ensure_common
    local _c="" _hdr=""
    if declare -f meko_menu >/dev/null 2>&1; then
        _hdr=$(meko_header "Выбор профиля Zapret2" "Текущий: ${ZAPRET2_PROFILE}")
        meko_menu _c "$_hdr" "назад" "" \
            "1|v6 (MEKO 1-byte seq=S0) ★|SYN+ACK 1 байт seq=S0, 0% CPU на данных, plain/dd/ee|green" \
            "2|v3.1 (MTProxyL PAWS)|Компактный PAWS 3.5 КБ + эскалация nots + fallback|" \
            "3|v3 (PAWS 55 КБ)|Предыдущий профиль PAWS + нарезка ServerHello|" \
            "4|v2 (окно по wscale)|Адаптивный зажим окна + iOS-профиль|" \
            "5|v1 (фиксированное окно)|Старый профиль|dim" \
            "0|Назад|Вернуться без изменений|dim" || return 0
    else
        clear 2>/dev/null || true
        echo -e "\n  ${BOLD}Выбор профиля Zapret2${NC}\n"
        echo -e "  ${GREEN}[1]${NC} ${BOLD}v6 (MEKO 1-byte seq=S0) ★${NC}"
        echo -e "  ${CYAN}[2]${NC} ${BOLD}v3.1 (MTProxyL PAWS)${NC}"
        echo -e "  ${CYAN}[3]${NC} ${BOLD}v3 (PAWS 55 КБ)${NC}"
        echo -e "  ${CYAN}[4]${NC} ${BOLD}v2 (окно по wscale)${NC}"
        echo -e "  ${DIM}[5] v1 (фиксированное окно)${NC}"
        echo -e "  ${DIM}[0] Назад${NC}\n"
        _z2_read_tty _c "  Выбор [1-5, 0]: " || return 0
    fi
    case "$_c" in
        1) zapret2_set_profile v6 ;;
        2) zapret2_set_profile v3.1 ;;
        3) zapret2_set_profile v3 ;;
        4) zapret2_set_profile v2 ;;
        5) zapret2_set_profile v1 ;;
        0|""|__BACK__|q|Q) return 0 ;;
        *) log_warning "Неверный выбор" ;;
    esac
    pause_key
}

show_zapret2_profile_params() {
    local _c="" _v=""
    while true; do
        clear 2>/dev/null || true
        echo -e "\n  ${BOLD}ПАРАМЕТРЫ ПРОФИЛЯ ZAPRET2 (${ZAPRET2_PROFILE})${NC}\n"
        case "$ZAPRET2_PROFILE" in
            v6)
                echo -e "  ${CYAN}[1]${NC} Режим v6        [${BOLD}${ZAPRET2_V6_MODE}${NC}]  ${DIM}(seq0 = 1Б 0-RTT | combo = win+1Б | win = только окно)${NC}"
                echo -e "  ${CYAN}[2]${NC} Окно keep-wscale [${BOLD}${ZAPRET2_V6_WIN}${NC}]    ${DIM}(1..99 байт, используется в combo и win)${NC}"
                echo -e "  ${DIM}[0] Назад${NC}\n"
                _z2_read_tty _c "  Выбор [0-2]: " || return 0
                case "$_c" in
                    1)
                        _z2_read_tty _v "  Режим (seq0/combo/win) [${ZAPRET2_V6_MODE}]: " || return 0
                        [ -n "$_v" ] || continue
                        if zapret2_validate_v6 "$_v" "$ZAPRET2_V6_WIN"; then
                            ZAPRET2_V6_MODE="$_v"; save_settings; zapret2_update_config
                        else log_error "Допустимо: seq0, combo или win"; fi ;;
                    2)
                        _z2_read_tty _v "  Окно keep-wscale (1..99) [${ZAPRET2_V6_WIN}]: " || return 0
                        [ -n "$_v" ] || continue
                        if zapret2_validate_v6 "$ZAPRET2_V6_MODE" "$_v"; then
                            ZAPRET2_V6_WIN="$_v"; save_settings; zapret2_update_config
                        else log_error "Окно должно быть от 1 до 99"; fi ;;
                    0|"") return 0 ;;
                esac ;;
            v3.1)
                echo -e "  ${CYAN}[1]${NC} hold (окно)     [${ZAPRET2_V31_HOLD}]"
                echo -e "  ${CYAN}[2]${NC} total (PAWS Б)  [${ZAPRET2_V31_TOTAL}]"
                echo -e "  ${CYAN}[3]${NC} seg (сегмент)   [${ZAPRET2_V31_SEG}]"
                echo -e "  ${CYAN}[4]${NC} sh (нарезка SH) [${ZAPRET2_V31_CHOP}]  ${DIM}(0 = выкл, 32..1460)${NC}"
                echo -e "  ${CYAN}[5]${NC} nots режим      [${ZAPRET2_V31_NOTS}]  ${DIM}(badack/badsum/datanoack/badseq/chop)${NC}"
                echo -e "  ${CYAN}[6]${NC} fallback SYN    [$([ "$ZAPRET2_V31_FB" = 1 ] && echo "вкл" || echo "выкл")]"
                echo -e "  ${CYAN}[7]${NC} iOS режим       [${ZAPRET2_V31_IOS}]  ${DIM}(normal/split/bypass)${NC}"
                echo -e "  ${CYAN}[8]${NC} Бюджет очереди  [${ZAPRET2_V31_IN_BYTES}/${ZAPRET2_V31_OUT_BYTES}]"
                echo -e "  ${DIM}[0] Назад${NC}\n"
                _z2_read_tty _c "  Выбор [0-8]: " || return 0
                case "$_c" in
                    1) _z2_read_tty _v "  hold [${ZAPRET2_V31_HOLD}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v31 "$_v" "$ZAPRET2_V31_TOTAL" "$ZAPRET2_V31_SEG" "$ZAPRET2_V31_CHOP" "$ZAPRET2_V31_SH_LIMIT" "$ZAPRET2_V31_NOTS" "$ZAPRET2_V31_FB" "$ZAPRET2_V31_IN_BYTES" "$ZAPRET2_V31_OUT_BYTES" && { ZAPRET2_V31_HOLD="$_v"; save_settings; zapret2_update_config; } ;;
                    2) _z2_read_tty _v "  total (0 или 512..200000) [${ZAPRET2_V31_TOTAL}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v31 "$ZAPRET2_V31_HOLD" "$_v" "$ZAPRET2_V31_SEG" "$ZAPRET2_V31_CHOP" "$ZAPRET2_V31_SH_LIMIT" "$ZAPRET2_V31_NOTS" "$ZAPRET2_V31_FB" "$ZAPRET2_V31_IN_BYTES" "$ZAPRET2_V31_OUT_BYTES" && { ZAPRET2_V31_TOTAL="$_v"; save_settings; zapret2_update_config; } ;;
                    3) _z2_read_tty _v "  seg (256..1460) [${ZAPRET2_V31_SEG}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v31 "$ZAPRET2_V31_HOLD" "$ZAPRET2_V31_TOTAL" "$_v" "$ZAPRET2_V31_CHOP" "$ZAPRET2_V31_SH_LIMIT" "$ZAPRET2_V31_NOTS" "$ZAPRET2_V31_FB" "$ZAPRET2_V31_IN_BYTES" "$ZAPRET2_V31_OUT_BYTES" && { ZAPRET2_V31_SEG="$_v"; save_settings; zapret2_update_config; } ;;
                    4) _z2_read_tty _v "  sh (0 или 32..1460) [${ZAPRET2_V31_CHOP}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v31 "$ZAPRET2_V31_HOLD" "$ZAPRET2_V31_TOTAL" "$ZAPRET2_V31_SEG" "$_v" "$ZAPRET2_V31_SH_LIMIT" "$ZAPRET2_V31_NOTS" "$ZAPRET2_V31_FB" "$ZAPRET2_V31_IN_BYTES" "$ZAPRET2_V31_OUT_BYTES" && { ZAPRET2_V31_CHOP="$_v"; save_settings; zapret2_update_config; } ;;
                    5) _z2_read_tty _v "  nots (badack/badsum/datanoack/badseq/chop) [${ZAPRET2_V31_NOTS}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v31 "$ZAPRET2_V31_HOLD" "$ZAPRET2_V31_TOTAL" "$ZAPRET2_V31_SEG" "$ZAPRET2_V31_CHOP" "$ZAPRET2_V31_SH_LIMIT" "$_v" "$ZAPRET2_V31_FB" "$ZAPRET2_V31_IN_BYTES" "$ZAPRET2_V31_OUT_BYTES" && { ZAPRET2_V31_NOTS="$_v"; save_settings; zapret2_update_config; } ;;
                    6) [ "$ZAPRET2_V31_FB" = 1 ] && ZAPRET2_V31_FB=0 || ZAPRET2_V31_FB=1
                       save_settings; zapret2_update_config ;;
                    7) _z2_read_tty _v "  iOS (normal/split/bypass) [${ZAPRET2_V31_IOS}]: " || return 0
                       case "$_v" in normal|split|bypass|exclude) ZAPRET2_V31_IOS="$_v"; save_settings; zapret2_update_config ;; esac ;;
                    8) local _bi _bo
                       _z2_read_tty _bi "  Бюджет вход [${ZAPRET2_V31_IN_BYTES}]: " || return 0
                       _z2_read_tty _bo "  Бюджет выход [${ZAPRET2_V31_OUT_BYTES}]: " || return 0
                       _bi="${_bi:-$ZAPRET2_V31_IN_BYTES}"; _bo="${_bo:-$ZAPRET2_V31_OUT_BYTES}"
                       zapret2_validate_v3_bytes "$_bi" && zapret2_validate_v3_bytes "$_bo" && { ZAPRET2_V31_IN_BYTES="$_bi"; ZAPRET2_V31_OUT_BYTES="$_bo"; save_settings; zapret2_update_config; } ;;
                    0|"") return 0 ;;
                esac ;;
            v3)
                echo -e "  ${CYAN}[1]${NC} hold  [${ZAPRET2_V3_HOLD}]   ${CYAN}[2]${NC} total [${ZAPRET2_V3_TOTAL}]   ${CYAN}[3]${NC} chop [${ZAPRET2_V3_CHOP}]"
                echo -e "  ${DIM}[0] Назад${NC}\n"
                _z2_read_tty _c "  Выбор [0-3]: " || return 0
                case "$_c" in
                    1) _z2_read_tty _v "  hold [${ZAPRET2_V3_HOLD}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v3 "$_v" "$ZAPRET2_V3_TOTAL" "$ZAPRET2_V3_CHOP" && { ZAPRET2_V3_HOLD="$_v"; save_settings; zapret2_update_config; } ;;
                    2) _z2_read_tty _v "  total [${ZAPRET2_V3_TOTAL}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v3 "$ZAPRET2_V3_HOLD" "$_v" "$ZAPRET2_V3_CHOP" && { ZAPRET2_V3_TOTAL="$_v"; save_settings; zapret2_update_config; } ;;
                    3) _z2_read_tty _v "  chop [${ZAPRET2_V3_CHOP}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v3 "$ZAPRET2_V3_HOLD" "$ZAPRET2_V3_TOTAL" "$_v" && { ZAPRET2_V3_CHOP="$_v"; save_settings; zapret2_update_config; } ;;
                    0|"") return 0 ;;
                esac ;;
            v2)
                echo -e "  ${CYAN}[1]${NC} win [${ZAPRET2_V2_WIN}]  ${CYAN}[2]${NC} len [${ZAPRET2_V2_LEN}]  ${CYAN}[3]${NC} release [${ZAPRET2_V2_RELEASE}]"
                echo -e "  ${DIM}[0] Назад${NC}\n"
                _z2_read_tty _c "  Выбор [0-3]: " || return 0
                case "$_c" in
                    1) _z2_read_tty _v "  win [${ZAPRET2_V2_WIN}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v2 "$_v" "$ZAPRET2_V2_LEN" && { ZAPRET2_V2_WIN="$_v"; save_settings; zapret2_update_config; } ;;
                    2) _z2_read_tty _v "  len [${ZAPRET2_V2_LEN}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v2 "$ZAPRET2_V2_WIN" "$_v" && { ZAPRET2_V2_LEN="$_v"; save_settings; zapret2_update_config; } ;;
                    3) _z2_read_tty _v "  release [${ZAPRET2_V2_RELEASE}]: " || return 0
                       [ -n "$_v" ] && zapret2_validate_v2_extra "$_v" && { ZAPRET2_V2_RELEASE="$_v"; save_settings; zapret2_update_config; } ;;
                    0|"") return 0 ;;
                esac ;;
            *)
                echo -e "  ${CYAN}[1]${NC} split [${ZAPRET2_SPLIT_LEN}]  ${CYAN}[2]${NC} win_synack [${ZAPRET2_WIN_SYNACK}]  ${CYAN}[3]${NC} win_ack [${ZAPRET2_WIN_ACK}]"
                echo -e "  ${DIM}[0] Назад${NC}\n"
                _z2_read_tty _c "  Выбор [0-3]: " || return 0
                case "$_c" in
                    1) _z2_read_tty _v "  split [${ZAPRET2_SPLIT_LEN}]: " || return 0
                       [[ "$_v" =~ ^[0-9]+$ ]] && { ZAPRET2_SPLIT_LEN="$_v"; save_settings; zapret2_update_config; } ;;
                    2) _z2_read_tty _v "  win_synack [${ZAPRET2_WIN_SYNACK}]: " || return 0
                       [[ "$_v" =~ ^[0-9]+$ ]] && { ZAPRET2_WIN_SYNACK="$_v"; save_settings; zapret2_update_config; } ;;
                    3) _z2_read_tty _v "  win_ack [${ZAPRET2_WIN_ACK}]: " || return 0
                       [[ "$_v" =~ ^[0-9]+$ ]] && { ZAPRET2_WIN_ACK="$_v"; save_settings; zapret2_update_config; } ;;
                    0|"") return 0 ;;
                esac ;;
        esac
        pause_key
    done
}

show_zapret2_settings_menu() {
    _z2_ensure_common
    local _c="" _v="" _last="" _hdr="" _fip _dbg
    while true; do
        _fip=$([ "$ZAPRET2_FILTER_IP_ENABLED" = true ] && echo "$ZAPRET2_FILTER_IP" || echo "выкл")
        _dbg=$([ "$ZAPRET2_DEBUG" = true ] && echo "вкл" || echo "выкл")
        if declare -f meko_menu >/dev/null 2>&1; then
            _hdr=$(meko_header "Настройки Zapret2" "Сеть, порты и очереди NFQUEUE")
            meko_menu _c "$_hdr" "назад" "$_last" \
                "1|Осн. порт: $(zapret2_main_port)|Пусто = автоопределение порта прокси|" \
                "2|Доп. порты: ${ZAPRET2_EXTRA_PORTS:-нет}|Список или диапазон (8443,2053-2096)|" \
                "3|Фильтр IP: ${_fip}|IPv4 через запятую, auto или off|" \
                "4|Мимо VPN: ${ZAPRET2_EXCLUDE_IFACES:-нет}|Интерфейсы вне очереди (wg0 tun0 awg0)|" \
                "5|Цепочка NFT: ${ZAPRET2_HOOK}|auto / host / forward|" \
                "6|NFQUEUE: ${ZAPRET2_QNUM}|Начальный номер очереди (1..65000)|" \
                "7|Экземпляры: ${ZAPRET2_INSTANCES} ($(zapret2_instance_count))|Количество процессов nfqws2 (auto или 1..16)|" \
                "8|fwmark: ${ZAPRET2_FWMARK}|Метка пакетов (по умолчанию 0x40000000)|" \
                "9|UID:GID: ${ZAPRET2_UID}:${ZAPRET2_GID}|Пользователь процесса nfqws2|" \
                "10|Debug лог: ${_dbg}|Включить/выключить отладочный журнал|" \
                "11|Сбросить настройки|Вернуть значения по умолчанию|yellow" \
                "0|Назад|Вернуться в меню Zapret2|dim" || return 0
        else
            clear 2>/dev/null || true
            echo -e "\n  ${BOLD}Настройки Zapret2${NC}\n"
            echo -e "  ${CYAN}[1]${NC} Осн. порт [$(zapret2_main_port)]"
            echo -e "  ${CYAN}[2]${NC} Доп. порты [${ZAPRET2_EXTRA_PORTS:-нет}]"
            echo -e "  ${CYAN}[3]${NC} Фильтр IP [${_fip}]"
            echo -e "  ${CYAN}[4]${NC} Мимо VPN [${ZAPRET2_EXCLUDE_IFACES:-нет}]"
            echo -e "  ${CYAN}[5]${NC} Цепочка NFT [${ZAPRET2_HOOK}]"
            echo -e "  ${CYAN}[6]${NC} NFQUEUE [${ZAPRET2_QNUM}]"
            echo -e "  ${CYAN}[7]${NC} Экземпляры [${ZAPRET2_INSTANCES} -> $(zapret2_instance_count)]"
            echo -e "  ${CYAN}[8]${NC} fwmark [${ZAPRET2_FWMARK}]"
            echo -e "  ${CYAN}[9]${NC} UID:GID [${ZAPRET2_UID}:${ZAPRET2_GID}]"
            echo -e "  ${CYAN}[10]${NC} Debug лог [${_dbg}]"
            echo -e "  ${YELLOW}[11]${NC} Сбросить настройки"
            echo -e "  ${DIM}[0] Назад${NC}\n"
            _z2_read_tty _c "  Выбор [0-11]: " || return 0
        fi
        case "$_c" in
            1) _last=1; _z2_read_tty _v "  Основной порт (пусто = авто): " || return 0
               if [ -z "$_v" ] || zapret2_validate_port_num "$_v"; then ZAPRET2_PORT="$_v"; save_settings; zapret2_update_config; else log_error "Некорректный порт"; fi ;;
            2) _last=2; _z2_read_tty _v "  Доп. порты (8443,2053-2096 или пусто): " || return 0
               if zapret2_validate_extra_ports "$_v"; then ZAPRET2_EXTRA_PORTS="$_v"; save_settings; zapret2_update_config; else log_error "Некорректный список портов"; fi ;;
            3) _last=3; _z2_read_tty _v "  IPv4 (через запятую, auto или off): " || return 0
               case "${_v,,}" in
                   "") ;;
                   off|нет|выкл) ZAPRET2_FILTER_IP_ENABLED="false"; save_settings; zapret2_update_config ;;
                   auto) _v=$(zapret2_detect_local_ip || true)
                         if [ -n "$_v" ]; then ZAPRET2_FILTER_IP="$_v"; ZAPRET2_FILTER_IP_ENABLED="true"; save_settings; zapret2_update_config; else log_error "Не удалось определить IPv4"; fi ;;
                   *) if zapret2_validate_ipv4_list "$_v"; then ZAPRET2_FILTER_IP="$_v"; ZAPRET2_FILTER_IP_ENABLED="true"; save_settings; zapret2_update_config; else log_error "Некорректный IPv4"; fi ;;
               esac ;;
            4) _last=4; _z2_read_tty _v "  Интерфейсы через пробел (напр. wg0 tun0 awg0; пусто = убрать): " || return 0
               if zapret2_validate_ifaces "$_v"; then ZAPRET2_EXCLUDE_IFACES="$_v"; save_settings; zapret2_update_config; else log_error "Некорректные имена интерфейсов"; fi ;;
            5) _last=5; _z2_read_tty _v "  Цепочка NFT (auto/host/forward) [${ZAPRET2_HOOK}]: " || return 0
               case "$_v" in auto|host|forward) ZAPRET2_HOOK="$_v"; save_settings; zapret2_update_config ;; esac ;;
            6) _last=6; _z2_read_tty _v "  Начальный номер NFQUEUE (1..65000) [${ZAPRET2_QNUM}]: " || return 0
               if [[ "$_v" =~ ^[0-9]+$ ]] && [ "$((10#$_v))" -ge 1 ] && [ "$((10#$_v))" -le 65000 ]; then ZAPRET2_QNUM="$((10#$_v))"; save_settings; zapret2_update_config; else log_error "Некорректный номер очереди"; fi ;;
            7) _last=7; _z2_read_tty _v "  Экземпляры nfqws2 (auto или 1..16) [${ZAPRET2_INSTANCES}]: " || return 0
               if [ "$_v" = auto ]; then ZAPRET2_INSTANCES="auto"; save_settings; zapret2_update_config
               elif [[ "$_v" =~ ^[0-9]+$ ]] && [ "$((10#$_v))" -ge 1 ] && [ "$((10#$_v))" -le 16 ]; then ZAPRET2_INSTANCES="$((10#$_v))"; save_settings; zapret2_update_config
               else log_error "Укажите auto или 1..16"; fi ;;
            8) _last=8; _z2_read_tty _v "  fwmark (0x...) [${ZAPRET2_FWMARK}]: " || return 0
               if [[ "$_v" =~ ^0x[0-9a-fA-F]+$ ]]; then ZAPRET2_FWMARK="$_v"; save_settings; zapret2_update_config; else log_error "Формат: 0x40000000"; fi ;;
            9) _last=9; _z2_read_tty _v "  UID:GID [${ZAPRET2_UID}:${ZAPRET2_GID}]: " || return 0
               if [[ "$_v" =~ ^([0-9]+):([0-9]+)$ ]]; then ZAPRET2_UID="$((10#${BASH_REMATCH[1]}))"; ZAPRET2_GID="$((10#${BASH_REMATCH[2]}))"; save_settings; zapret2_update_config; else log_error "Формат: 0:0"; fi ;;
            10) _last=10; [ "$ZAPRET2_DEBUG" = true ] && ZAPRET2_DEBUG="false" || ZAPRET2_DEBUG="true"
                save_settings; zapret2_update_config ;;
            11) _last=11; zapret2_reset_defaults ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
        esac
        pause_key
    done
}

show_zapret2_exclude_menu() {
    _z2_ensure_common
    local _c="" _e="" _hdr="" _list=""
    while true; do
        _list=$(zapret2_exclude_command list)
        if declare -f meko_menu >/dev/null 2>&1; then
            _hdr=$(meko_header "IP-исключения Zapret2")
            _hdr+=$'\n'"${_list:-  (список пуст)}"
            meko_menu _c "$_hdr" "назад" "" \
                "1|Добавить IPv4 / CIDR|Добавить адрес в обход Zapret2|green" \
                "2|Удалить запись|Убрать адрес из исключений|red" \
                "0|Назад|Вернуться в меню Zapret2|dim" || return 0
        else
            clear 2>/dev/null || true
            echo -e "\n  ${BOLD}IP-исключения Zapret2${NC}\n"
            printf '%s\n\n' "${_list:-  (список пуст)}"
            echo -e "  ${GREEN}[1]${NC} Добавить   ${RED}[2]${NC} Удалить   ${DIM}[0] Назад${NC}\n"
            _z2_read_tty _c "  Выбор [0-2]: " || return 0
        fi
        case "$_c" in
            1) _z2_read_tty _e "  IPv4 или CIDR: " || return 0; [ -n "$_e" ] && zapret2_exclude_command add "$_e" ;;
            2) _z2_read_tty _e "  IPv4 или CIDR: " || return 0; [ -n "$_e" ] && zapret2_exclude_command remove "$_e" ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
        esac
        pause_key
    done
}

show_zapret2_instances_menu() {
    _z2_ensure_common
    local _c="" _p="" _prof="" _yn="" _hdr="" _st=""
    while true; do
        _st=$(zapret2_instance_status)
        if declare -f meko_menu >/dev/null 2>&1; then
            _hdr=$(meko_header "Экземпляры Zapret2" "Дополнительные порты")
            [ -n "$_st" ] && _hdr+=$'\n'"$_st"
            meko_menu _c "$_hdr" "назад" "" \
                "1|Добавить экземпляр|Завести отдельный порт и профиль|green" \
                "2|Запустить|Запустить экземпляр по порту|" \
                "3|Остановить|Остановить экземпляр по порту|yellow" \
                "4|Удалить|Удалить службу и конфиг порта|red" \
                "0|Назад|Вернуться в меню Zapret2|dim" || return 0
        else
            clear 2>/dev/null || true
            echo -e "\n  ${BOLD}Экземпляры Zapret2 по портам${NC}\n"
            printf '%s\n\n' "$_st"
            echo -e "  ${GREEN}[1]${NC} Добавить  ${CYAN}[2]${NC} Старт  ${YELLOW}[3]${NC} Стоп  ${RED}[4]${NC} Удалить  ${DIM}[0] Назад${NC}\n"
            _z2_read_tty _c "  Выбор [0-4]: " || return 0
        fi
        case "$_c" in
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
            1) _z2_read_tty _p "  Публичный TCP-порт: " || return 0
               _z2_read_tty _prof "  Профиль (v6/v3.1/v3/v2/v1) [v6]: " || return 0
               zapret2_instance_command add "$_p" "${_prof:-v6}" ;;
            2) _z2_read_tty _p "  Порт: " || return 0; zapret2_instance_command start "$_p" ;;
            3) _z2_read_tty _p "  Порт: " || return 0; zapret2_instance_command stop "$_p" ;;
            4) _z2_read_tty _p "  Порт: " || return 0
               _z2_read_tty _yn "  Удалить экземпляр :${_p}? [y/N]: " || return 0
               [[ "$_yn" =~ ^[yY]$ ]] && zapret2_instance_command remove "$_p" ;;
        esac
        pause_key
    done
}

show_zapret2_menu() {
    _z2_ensure_common
    load_settings 2>/dev/null || true
    local _c="" _last="" _hdr="" _st_short="" _z2_full=""
    while true; do
        _z2_full=$(zapret2_status)
        if [[ "$_z2_full" == *"активен"* ]] && [[ "$_z2_full" != *"не активен"* ]]; then
            _st_short="${GREEN}активен${NC}"
        elif [[ "$_z2_full" == *"не активен"* ]]; then
            _st_short="${YELLOW}остановлен${NC}"
        else
            _st_short="${DIM}не установлен${NC}"
        fi

        if declare -f meko_menu >/dev/null 2>&1; then
            _hdr=$(meko_header "Zapret2 MTProto Fix")
            _hdr+=$'\n'"  ${BOLD}Статус:${NC}  ${_st_short}"
            _hdr+=$'\n'"  ${BOLD}Профиль:${NC} ${BOLD}${ZAPRET2_PROFILE}${NC}"
            _hdr+=$'\n'"  ${BOLD}Порты:${NC}   ${DIM}$(zapret2_filter_ports) · q=$(zapret2_queue_spec) (×$(zapret2_instance_count))${NC}"

            local -a _items=(
                "1|Выбрать профиль|v6 MEKO / v3.1 / v3 / v2 / v1|"
                "2|Параметры профиля ${ZAPRET2_PROFILE}|Тонкая настройка текущего профиля|"
                "3|IP-исключения|Адреса и подсети вне обработки Zapret2|"
                "4|Сетевые настройки|Порты, IP, VPN-интерфейсы, NFQUEUE, очереди|"
                "5|Установить / обновить|Поставить или переустановить Zapret2|green"
                "6|Доп. экземпляры|Отдельные инстансы Zapret2 по портам|"
            )
            if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                _items+=(
                    "7|Перезапустить|Перезапустить службу Zapret2|"
                    "8|Остановить|Остановить службу без удаления|yellow"
                    "9|Удалить полностью|Служба, nft-таблица, конфиги без хвостов|red"
                )
            elif zapret2_has_residue; then
                _items+=("9|Очистить следы Zapret2|Удалить остаточные файлы и правила|yellow")
            fi
            _items+=(
                "10|Диагностика|systemd, NFQUEUE, NFT и wscale|"
                "11|Конфиг, Lua и NFT|Показать текущие правила и скрипт|"
                "12|Логи службы|Последние записи journalctl и debug|"
                "0|Назад|Вернуться в предыдущее меню|dim"
            )
            meko_menu _c "$_hdr" "назад" "$_last" "${_items[@]}" || return 0
        else
            clear 2>/dev/null || true
            echo -e "\n  ${BOLD}Zapret2 MTProto Fix${NC}\n"
            echo -e "  Статус:  ${_st_short}"
            echo -e "  Профиль: ${BOLD}$(_zapret2_profile_label)${NC}"
            echo -e "  Порты:   ${DIM}$(zapret2_filter_ports) · q=$(zapret2_queue_spec)${NC}\n"
            echo -e "  ${CYAN}[1]${NC} Выбрать профиль"
            echo -e "  ${CYAN}[2]${NC} Параметры профиля ${ZAPRET2_PROFILE}"
            echo -e "  ${CYAN}[3]${NC} IP-исключения"
            echo -e "  ${CYAN}[4]${NC} Сетевые настройки"
            echo -e "  ${GREEN}[5]${NC} Установить / обновить"
            echo -e "  ${CYAN}[6]${NC} Доп. экземпляры"
            if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then
                echo -e "  ${CYAN}[7]${NC} Перезапустить"
                echo -e "  ${YELLOW}[8]${NC} Остановить"
                echo -e "  ${RED}[9]${NC} Удалить полностью"
            elif zapret2_has_residue; then
                echo -e "  ${YELLOW}[9]${NC} Очистить следы Zapret2"
            fi
            echo -e "  ${CYAN}[10]${NC} Диагностика"
            echo -e "  ${CYAN}[11]${NC} Конфиг, Lua и NFT"
            echo -e "  ${CYAN}[12]${NC} Логи службы"
            echo -e "  ${DIM}[0] Назад${NC}\n"
            _z2_read_tty _c "  Выбор [0-12]: " || return 0
        fi

        case "$_c" in
            1) _last=1; show_zapret2_profile_menu ;;
            2) _last=2; show_zapret2_profile_params ;;
            3) _last=3; show_zapret2_exclude_menu ;;
            4) _last=4; show_zapret2_settings_menu ;;
            5) _last=5; zapret2_install; pause_key ;;
            6) _last=6; show_zapret2_instances_menu ;;
            7) _last=7; [ "${ZAPRET2_APPLIED:-false}" = "true" ] && zapret2_start_existing; pause_key ;;
            8) _last=8; [ "${ZAPRET2_APPLIED:-false}" = "true" ] && zapret2_stop; pause_key ;;
            9) _last=9; zapret2_full_cleanup; pause_key ;;
            10)
                _last=10
                echo ""
                systemctl status "$ZAPRET2_SERVICE" --no-pager -l 2>/dev/null || true
                echo ""; zapret2_check_wscale
                echo ""; echo -e "  ${BOLD}NFQUEUE:${NC}"
                cat /proc/net/netfilter/nfnetlink_queue 2>/dev/null || echo "  (нет)"
                echo ""; echo -e "  ${BOLD}NFT ip ${ZAPRET2_NFT_TABLE}:${NC}"
                nft list table ip "$ZAPRET2_NFT_TABLE" 2>/dev/null || echo "  (нет)"
                pause_key ;;
            11)
                _last=11
                echo ""; echo -e "  ${BOLD}=== ${ZAPRET2_CONF} ===${NC}"
                cat "$ZAPRET2_CONF" 2>/dev/null || echo "  (нет)"
                echo ""; echo -e "  ${BOLD}=== ${ZAPRET2_LUA} (первые 60 строк) ===${NC}"
                head -n 60 "$ZAPRET2_LUA" 2>/dev/null || echo "  (нет)"
                echo ""; echo -e "  ${BOLD}=== NFT ===${NC}"
                nft list table ip "$ZAPRET2_NFT_TABLE" 2>/dev/null || echo "  (нет)"
                pause_key ;;
            12)
                _last=12
                echo ""; journalctl -u "$ZAPRET2_SERVICE" -n 30 --no-pager 2>/dev/null || true
                [ "$ZAPRET2_DEBUG" = true ] && [ -f "$ZAPRET2_DEBUG_LOG" ] && tail -n 50 "$ZAPRET2_DEBUG_LOG"
                pause_key ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
        esac
    done
}

# ── Неинтерактивный CLI (только при прямом запуске) ───────────
_zapret2_cli_main() {
    load_settings 2>/dev/null || true
    local _cmd="${1:-menu}"; shift || true
    case "$_cmd" in
        menu)        show_zapret2_menu ;;
        status)      zapret2_status; zapret2_instance_status ;;
        install)     zapret2_install_auto "${1:-}" "${2:-v6}" ;;
        remove|uninstall|clean) zapret2_full_cleanup ;;
        restart)     zapret2_start_existing ;;
        stop)        zapret2_stop ;;
        set-profile) zapret2_set_profile "${1:-v6}" ;;
        set-v6)
            local _m="${1:-seq0}" _w="${2:-$ZAPRET2_V6_WIN}"
            zapret2_validate_v6 "$_m" "$_w" || { log_error "Использование: set-v6 <seq0|combo|win> [1..99]"; return 1; }
            ZAPRET2_V6_MODE="$_m"; ZAPRET2_V6_WIN="$_w"; save_settings
            if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then zapret2_update_config; fi
            log_success "v6 обновлён: mode=${_m}, win=${_w}" ;;
        set-net)
            local _k="${1:-}" _v="${2:-}"
            case "$_k" in
                port)         [ -z "$_v" ] || zapret2_validate_port_num "$_v" || return 1; ZAPRET2_PORT="$_v" ;;
                extra-ports)  zapret2_validate_extra_ports "$_v" || return 1; ZAPRET2_EXTRA_PORTS="$_v" ;;
                exclude-ifaces) zapret2_validate_ifaces "$_v" || return 1; ZAPRET2_EXCLUDE_IFACES="$_v" ;;
                instances)    if [ "$_v" = auto ]; then ZAPRET2_INSTANCES="auto"; elif [[ "$_v" =~ ^[0-9]+$ ]] && [ "$((10#$_v))" -ge 1 ] && [ "$((10#$_v))" -le 16 ]; then ZAPRET2_INSTANCES="$((10#$_v))"; else return 1; fi ;;
                hook)         case "$_v" in auto|host|forward) ZAPRET2_HOOK="$_v" ;; *) return 1 ;; esac ;;
                filter-ip)    if [ "$_v" = off ] || [ -z "$_v" ]; then ZAPRET2_FILTER_IP_ENABLED="false"; ZAPRET2_FILTER_IP=""; else zapret2_validate_ipv4_list "$_v" || return 1; ZAPRET2_FILTER_IP="$_v"; ZAPRET2_FILTER_IP_ENABLED="true"; fi ;;
                debug)        case "$_v" in true|false) ZAPRET2_DEBUG="$_v" ;; *) return 1 ;; esac ;;
                *)            log_error "Ключи set-net: port, extra-ports, exclude-ifaces, instances, hook, filter-ip, debug"; return 1 ;;
            esac
            save_settings
            if [ "${ZAPRET2_APPLIED:-false}" = "true" ]; then zapret2_update_config; fi ;;
        exclude)     zapret2_exclude_command "$@" ;;
        instance)    zapret2_instance_command "$@" ;;
        reset)       zapret2_reset_defaults ;;
        *)           log_error "Команды: menu|status|install|remove|restart|stop|set-profile|set-v6|set-net|exclude|instance|reset"; return 1 ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    _zapret2_cli_main "$@"
fi
