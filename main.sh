#!/bin/bash
set -eo pipefail

INSTALL_DIR="/opt/mtpr-simple"
if [ -f "${INSTALL_DIR}/data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "${INSTALL_DIR}/data/common.sh"
elif [ -f "$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)/data/common.sh" ]; then
    # shellcheck source=/dev/null
    . "$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)/data/common.sh"
else
    RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'; BLUE='\033[0;34m'
    CYAN='\033[0;36m'; GRAY='\033[0;90m'; BOLD='\033[1m'; DIM='\033[2m'; NC='\033[0m'
    log_info() { echo -e "  ${BLUE}[i]${NC} $1"; }
    log_success() { echo -e "  ${GREEN}[✓]${NC} $1"; }
    log_error() { echo -e "  ${RED}[✗]${NC} $1" >&2; }
    log_warning() { echo -e "  ${YELLOW}[!]${NC} $1"; }
    MEKO_VERSION="2.3"
fi

# wait_key <подсказка> — ждём нажатия клавиши; без доступа к /dev/tty дальше работать нечем
wait_key() {
    echo -e "  ${GRAY}$1${NC}"
    { read -rsn1 </dev/tty; } 2>/dev/null || { echo; log_error "Нет доступа к терминалу для ввода. Выход."; exit 1; }
    IFS= read -r -t 0.05 _ </dev/tty 2>/dev/null || true
}

# ── Режим CLI ────────────────────────────────────────────────
# MEKOPR_CLI=true       — запуск из командной строки (не меню)
# MEKOPR_ASSUME_YES=true — подтверждение запросов без ввода (только CLI, -y)
MEKOPR_CLI=false
MEKOPR_ASSUME_YES=false

# Ранний разбор аргументов: до CLI-диспетчера в файле есть интерактивные
# блоки (например, запрос пути к конфигу Telemt), которые в CLI запускаться не должны.
case "${1:-}" in
    "" | --menu|-m|menu)
        # запуск без аргументов или явный вызов меню — интерактивный режим
        ;;
    *)
        MEKOPR_CLI=true
        ;;
esac

trim() {
    local var="$1"
    var="${var#"${var%%[![:space:]]*}"}"
    var="${var%"${var##*[![:space:]]}"}"
    printf '%s' "$var"
}

# ── Проверка root ────────────────────────────────────────────
check_root() {
    if [ "$(id -u)" -ne 0 ]; then
        log_error "Требуются права root"
        exit 1
    fi
}
check_root

# ── Каталог установки (глобально: нужен и CLI-путям удаления) ─
INSTALL_DIR="/opt/mtpr-simple"

# ── Путь к нашему собственному файлу (для самообновления) ────
# Под `bash -s` (скрипт из пайпа) $0 и BASH_SOURCE пусты, поэтому
# при неудаче берём файл из каталога установки; симлинк (mekopr) разыменовываем,
# иначе обновление заменило бы ссылку обычным файлом.
SELF_PATH="${BASH_SOURCE[0]:-}"
if [ -z "$SELF_PATH" ] || [ ! -f "$SELF_PATH" ]; then
    SELF_PATH="$INSTALL_DIR/main.sh"
fi
if [ -L "$SELF_PATH" ] && command -v readlink >/dev/null 2>&1; then
    _self_real="$(readlink -f "$SELF_PATH" 2>/dev/null || true)"
    if [ -n "$_self_real" ] && [ -f "$_self_real" ]; then
        SELF_PATH="$_self_real"
    fi
fi

RULES_SCRIPT="$INSTALL_DIR/data/rules.sh"
RULES_LOADED=0

ensure_rules_loaded() {
    [ "$RULES_LOADED" -eq 1 ] && return 0

    if [ -f "$RULES_SCRIPT" ]; then
        # shellcheck source=/dev/null
        source "$RULES_SCRIPT"
        RULES_LOADED=1
        if [ -f "$INSTALL_DIR/data/zapret2_fix.sh" ]; then
            source "$INSTALL_DIR/data/zapret2_fix.sh"
            if declare -f load_settings >/dev/null 2>&1; then load_settings 2>/dev/null || true; fi
        fi
        return 0
    fi

    log_warning "Файл $RULES_SCRIPT не найден, скачиваю с GitHub..."
    mkdir -p "$INSTALL_DIR/data"
    if curl -fsSL --max-time 15 "https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main/data/rules.sh" -o "$RULES_SCRIPT" && [ -s "$RULES_SCRIPT" ]; then
        chmod +x "$RULES_SCRIPT"
        # shellcheck source=/dev/null
        source "$RULES_SCRIPT"
        RULES_LOADED=1
        if curl -fsSL --max-time 15 "https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main/data/zapret2_fix.sh" -o "$INSTALL_DIR/data/zapret2_fix.sh" && [ -s "$INSTALL_DIR/data/zapret2_fix.sh" ]; then
            curl -fsSL --max-time 15 "https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main/data/zapret2_lua.sh" -o "$INSTALL_DIR/data/zapret2_lua.sh" || true
            chmod +x "$INSTALL_DIR/data/zapret2_fix.sh" "$INSTALL_DIR/data/zapret2_lua.sh" 2>/dev/null || true
            source "$INSTALL_DIR/data/zapret2_fix.sh"
            if declare -f load_settings >/dev/null 2>&1; then load_settings 2>/dev/null || true; fi
        fi
        log_success "rules.sh успешно загружен"
        return 0
    else
        log_error "Не удалось скачать rules.sh (проверьте подключение к GitHub)"
        echo -e "  ${YELLOW}Вы можете вручную поместить файл rules.sh по пути:${NC}"
        echo -e "  ${BOLD}${RULES_SCRIPT}${NC}"
        echo -e "  ${YELLOW}После этого повторите попытку.${NC}"
        return 1
    fi
}

# ── Загрузка дополнительных меню (data/*.sh) ─────────────────
EXTRA_BASE_URL="https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main"

# ensure_data_script <относительный путь, напр. data/backup_panel.sh>
# Если файла нет (например, при обновлении со старой версии) — скачать.
ensure_data_script() {
    local rel="$1"
    local dest="$INSTALL_DIR/$rel"
    if [ -s "$dest" ]; then
        return 0
    fi
    log_warning "Файл $dest не найден, скачиваю с GitHub..."
    mkdir -p "$(dirname "$dest")"
    if curl -fsSL --max-time 20 "$EXTRA_BASE_URL/$rel" -o "$dest"; then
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

# run_menu_script <абсолютный путь> [аргументы…] — запуск отдельного меню в дочернем bash
run_menu_script() {
    local script="$1"; shift
    if [ ! -f "$script" ]; then
        log_error "Файл не найден: $script"
        return 1
    fi
    if { : </dev/tty; } 2>/dev/null; then
        bash "$script" "$@" </dev/tty || true
    else
        log_warning "Нет доступа к /dev/tty — запуск без интерактивного ввода"
        bash "$script" "$@" || true
    fi
    return 0
}

# ── Остальные переменные и функции (правила — в rules.sh) ──
CONFIG_PATH_FILE="$INSTALL_DIR/config_path"
MTG_CONFIG_PATH_FILE="$INSTALL_DIR/mtg_config_path"

# ── Функции для работы с TOML ──────────────────────────────
_toml_get_value() {
    local _key="$1" _file="$2"
    [ -f "$_file" ] || return 0
    awk -v k="$_key" '
        /^[[:space:]]*#/ { next }
        $1 == k && $2 == "=" { gsub(/[^0-9]/, "", $3); print $3; exit }
    ' "$_file" 2>/dev/null
}

_is_excluded_path() {
    local _path="$1"
    case "$_path" in
        *telemt-panel*|*telemt_panel*) return 0 ;;
    esac
    return 1
}

_looks_like_telemt_config() {
    local _file="$1"
    [ -f "$_file" ] || return 1
    grep -qE '^\[access\.users\]|^\[censorship\]|^\[general\.modes\]|^tls_domain[[:space:]]*=' "$_file" 2>/dev/null
}

# ── Функции для MTG ──────────────────────────────────────────

get_mtg_config_path() {
    local path
    if [ -f "$MTG_CONFIG_PATH_FILE" ] && [ -s "$MTG_CONFIG_PATH_FILE" ]; then
        path=$(cat "$MTG_CONFIG_PATH_FILE")
        if [ "$path" != "skip" ]; then
            echo "$path"
            return 0
        fi
    fi
    echo "/etc/mtg.toml"
}

is_mtg_installed() {
    command -v mtg >/dev/null 2>&1
}

get_mtg_version() {
    if command -v mtg >/dev/null 2>&1; then
        mtg --version 2>/dev/null | head -1 | awk '{print $1}'
    else
        echo ""
    fi
}

get_mtg_port() {
    local _cfg="$1"
    _cfg=$(trim "$_cfg")
    if [ -z "$_cfg" ] || [ ! -f "$_cfg" ]; then
        echo ""
        return 1
    fi
    local _port
    _port=$(grep -E '^bind-to[[:space:]]*=' "$_cfg" 2>/dev/null | head -1 | sed -E 's/^[[:space:]]*bind-to[[:space:]]*=[[:space:]]*"//; s/".*$//' | awk -F: '{print $2}')
    if [ -z "$_port" ]; then
        _port=$(_toml_get_value "port" "$_cfg")
    fi
    if [[ "$_port" =~ ^[0-9]+$ ]]; then
        echo "$_port"
    else
        echo ""
    fi
}

is_telemt_installed() {
    command -v telemt >/dev/null 2>&1
}

get_telemt_version() {
    if command -v telemt >/dev/null 2>&1; then
        telemt --version 2>/dev/null | head -1 | awk '{print $2}'
    else
        echo ""
    fi
}

# ── Расширенное обнаружение Telemt ──────────────────────────
detect_all_telemt_configs() {
    local FOUND_CONFIGS=""
    local SEEN_PATHS=""
    
    if pgrep -x telemt &>/dev/null || timeout 2 systemctl is-active telemt.service &>/dev/null 2>&1; then
        local _args_list
        _args_list=$( (COLUMNS=1024 timeout 3 ps -eww -o args 2>/dev/null || COLUMNS=1024 timeout 3 ps -eo args 2>/dev/null) | grep '[t]elemt' | grep -v 'telemt-panel' | grep -v 'telemt_panel' | grep -oE '/[^ ]+\.toml' | sort -u)
        for _arg in $_args_list; do
            _arg=$(trim "$_arg")
            if [ -n "$_arg" ] && [ -f "$_arg" ] && ! _is_excluded_path "$_arg" && _looks_like_telemt_config "$_arg"; then
                case "$SEEN_PATHS" in *"$_arg"*) ;; *)
                    SEEN_PATHS="${SEEN_PATHS}${_arg}\n"
                    FOUND_CONFIGS="${FOUND_CONFIGS}${_arg}:"
                ;; esac
            fi
        done
    fi
    
    local _cf
    for _cf in /etc/telemt/telemt.toml /etc/telemt/config.toml /etc/telemt.toml /opt/telemt/config.toml /opt/telemt/telemt.toml; do
        _cf=$(trim "$_cf")
        if [ -n "$_cf" ] && [ -f "$_cf" ] && ! _is_excluded_path "$_cf" && _looks_like_telemt_config "$_cf"; then
            case "$SEEN_PATHS" in *"$_cf"*) ;; *)
                SEEN_PATHS="${SEEN_PATHS}${_cf}\n"
                FOUND_CONFIGS="${FOUND_CONFIGS}${_cf}:"
            ;; esac
        fi
    done
    
    if [ -f "$CONFIG_PATH_FILE" ] && [ -s "$CONFIG_PATH_FILE" ]; then
        local _saved_path
        _saved_path=$(trim "$(cat "$CONFIG_PATH_FILE")") || _saved_path=""
        if [ -n "$_saved_path" ] && [ "$_saved_path" != "skip" ] && [ -f "$_saved_path" ] && _looks_like_telemt_config "$_saved_path"; then
            case "$SEEN_PATHS" in *"$_saved_path"*) ;; *)
                SEEN_PATHS="${SEEN_PATHS}${_saved_path}\n"
                FOUND_CONFIGS="${FOUND_CONFIGS}${_saved_path}:"
            ;; esac
        fi
    fi
    
    FOUND_CONFIGS=$(trim "${FOUND_CONFIGS%:}")
    echo "$FOUND_CONFIGS"
}

get_port_from_config() {
    local _cfg="$1"
    _cfg=$(trim "$_cfg")
    
    if [ -z "$_cfg" ] || [ ! -f "$_cfg" ]; then
        echo ""
        return 1
    fi
    
    local _port
    _port=$(grep -E '^[[:space:]]*port[[:space:]]*=' "$_cfg" 2>/dev/null | head -1 | sed -E 's/^[[:space:]]*port[[:space:]]*=[[:space:]]*//; s/[^0-9]//g') || _port=""
    
    if [ -z "$_port" ]; then
        _port=$(_toml_get_value "port" "$_cfg")
    fi
    
    if [ -z "$_port" ]; then
        _port=$(grep -E '^[[:space:]]*port[[:space:]]*=' "$_cfg" 2>/dev/null | head -1 | awk -F'=' '{print $2}' | tr -d ' "')
    fi
    
    if [[ "$_port" =~ ^[0-9]+$ ]]; then
        echo "$_port"
    else
        echo ""
    fi
    
    return 0
}

# Считает IP во всех блоках "active_ips" (формат ответа API менялся).
# Пустой вывод = онлайн неизвестен (API не ответил), это не ноль.
_telemt_online_from_json() {
    local _quotes
    _quotes=$(LC_ALL=C tr '\n' ' ' |
        { grep -o '"active_ips"[[:space:]]*:[[:space:]]*\[[^]]*\]' || true; } |
        sed 's/^"active_ips"[[:space:]]*:[[:space:]]*//' |
        LC_ALL=C tr -cd '"' | LC_ALL=C wc -c)
    echo "$(( _quotes / 2 ))"
}

get_telemt_online_for_config() {
    local _cfg="$1"
    _cfg=$(trim "$_cfg")

    if [ -z "$_cfg" ] || [ ! -f "$_cfg" ]; then
        echo ""
        return 1
    fi

    local _api_listen=""
    _api_listen=$(awk '/^\[server\.api\][[:space:]]*$/{f=1;next} f&&/^\[/{f=0} f&&/^[[:space:]]*listen[[:space:]]*=/{sub(/#.*/,"");sub(/^[^=]*=[[:space:]]*/,"");gsub(/["[:space:]]/,"");print;exit}' "$_cfg" 2>/dev/null || true)
    [ -n "$_api_listen" ] || _api_listen="127.0.0.1:9091"

    local _json
    _json=$(curl -s --connect-timeout 1 --max-time 3 \
        "http://${_api_listen}/v1/stats/users/active-ips" 2>/dev/null) || {
        echo ""
        return 1
    }

    case "$_json" in
        *'"ok":true'*) ;;
        *) echo ""; return 1 ;;
    esac

    printf '%s\n' "$_json" | _telemt_online_from_json
}

is_mss_enabled_for_config() {
    local _cfg="$1"
    _cfg=$(trim "$_cfg")
    if [ -z "$_cfg" ] || [ ! -f "$_cfg" ]; then
        return 1
    fi
    if grep -qE '^[[:space:]]*client_mss[[:space:]]*=' "$_cfg"; then
        return 0
    fi
    return 1
}

is_mss_bulk_enabled_for_config() {
    local _cfg="$1"
    _cfg=$(trim "$_cfg")
    if [ -z "$_cfg" ] || [ ! -f "$_cfg" ]; then
        return 1
    fi
    if grep -qE '^[[:space:]]*mss_bulk[[:space:]]*=' "$_cfg"; then
        return 0
    fi
    return 1
}

is_synlimit_enabled_for_config() {
    local _cfg="$1"
    _cfg=$(trim "$_cfg")
    if [ -z "$_cfg" ] || [ ! -f "$_cfg" ]; then
        return 1
    fi
    if grep -qE '^[[:space:]]*synlimit[[:space:]]*=' "$_cfg"; then
        return 0
    fi
    return 1
}

# ── Тихий автодетект конфига Telemt (без блокирующего запроса на старте) ──
CONFIG_TELEMT=""
if [ -f "$CONFIG_PATH_FILE" ] && [ -s "$CONFIG_PATH_FILE" ]; then
    CONFIG_TELEMT=$(cat "$CONFIG_PATH_FILE" 2>/dev/null || true)
    if [ "$CONFIG_TELEMT" = "skip" ]; then CONFIG_TELEMT=""; fi
fi
if [ -z "$CONFIG_TELEMT" ] || [ ! -f "$CONFIG_TELEMT" ]; then
    if declare -f meko_detect_telemt_live >/dev/null 2>&1; then
        meko_detect_telemt_live || true
        if [ -n "${MEKO_TELEMT_CFG:-}" ] && [ -f "$MEKO_TELEMT_CFG" ]; then
            CONFIG_TELEMT="$MEKO_TELEMT_CFG"
        fi
    else
        _detected_configs=$(detect_all_telemt_configs 2>/dev/null || true)
        _detected_path=${_detected_configs%%:*}
        if [ -n "$_detected_path" ] && [ -f "$_detected_path" ]; then
            CONFIG_TELEMT="$_detected_path"
        fi
    fi
fi


# ── Пункт 3: Базовая оптимизация (применить / откатить) ─────
#   Перед изменениями сохраняем состояние «как было» в OPT_SNAPSHOT_DIR,
#   чтобы откат возвращал прежние файлы, а не просто удалял наши.
OPT_SNAPSHOT_DIR="$INSTALL_DIR/opt-snapshot"
OPT_SYSCTL_FILE="/etc/sysctl.d/99-custom.conf"
OPT_LIMITS_DIR="/etc/systemd/system/telemt.service.d"
OPT_LIMITS_FILE="$OPT_LIMITS_DIR/limits.conf"
OPT_TELEMT_MAX_CONNECTIONS=16384
OPT_TELEMT_HANDSHAKE_TIMEOUT=15
OPT_NOFILE_LIMIT=65535

# _opt_snapshot_save — сохранить состояние «до». Повторный вызов снапшот не перезатирает.
_opt_snapshot_save() {
    [ -d "$OPT_SNAPSHOT_DIR" ] && return 0
    if ! mkdir -p "$OPT_SNAPSHOT_DIR"; then
        log_warning "Не удалось создать $OPT_SNAPSHOT_DIR — откат будет удалять только наши файлы"
        return 1
    fi

    if [ -f "$OPT_SYSCTL_FILE" ]; then
        cp -a "$OPT_SYSCTL_FILE" "$OPT_SNAPSHOT_DIR/sysctl.conf" 2>/dev/null || true
    else
        : > "$OPT_SNAPSHOT_DIR/sysctl.absent"
    fi

    if [ -f "$OPT_LIMITS_FILE" ]; then
        cp -a "$OPT_LIMITS_FILE" "$OPT_SNAPSHOT_DIR/limits.conf" 2>/dev/null || true
    else
        : > "$OPT_SNAPSHOT_DIR/limits.absent"
    fi

    if [ -n "$CONFIG_TELEMT" ] && [ -f "$CONFIG_TELEMT" ]; then
        cp -a "$CONFIG_TELEMT" "$OPT_SNAPSHOT_DIR/telemt.toml" 2>/dev/null || true
        printf '%s\n' "$CONFIG_TELEMT" > "$OPT_SNAPSHOT_DIR/telemt.path"
    fi

    date '+%Y-%m-%d %H:%M:%S' > "$OPT_SNAPSHOT_DIR/created_at" 2>/dev/null || true
    log_info "Снапшот состояния сохранён: $OPT_SNAPSHOT_DIR"
    return 0
}

# _opt_write_sysctl — записать файл сетевых параметров (без применения)
_opt_write_sysctl() {
    cat >"$OPT_SYSCTL_FILE" <<EOF
net.ipv4.tcp_fastopen=3
net.core.somaxconn=65535
net.ipv4.tcp_max_syn_backlog=65535
net.core.netdev_max_backlog=65535
fs.file-max=2097152
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
net.ipv4.tcp_keepalive_time=45
net.ipv4.tcp_keepalive_intvl=15
net.ipv4.tcp_keepalive_probes=3
EOF
}

# _opt_pause — пауза меню оптимизации
_opt_pause() {
    echo ""
    echo -e "  ${GRAY}Нажмите любую клавишу для продолжения...${NC}"
    { read -rsn1 </dev/tty; } 2>/dev/null || true
    IFS= read -r -t 0.05 _ </dev/tty 2>/dev/null || true
}

# optimization_status — подробный статус: применена ли и что именно задано
optimization_status() {
    echo ""
    echo -e "  ${BOLD}${CYAN}Базовая оптимизация — статус${NC}"
    echo -e "  ${DIM}══════════════════════════════════════════${NC}"

    if is_optimization_applied; then
        echo -e "    Состояние: ${GREEN}применена${NC}"
    else
        echo -e "    Состояние: ${YELLOW}не применена${NC}"
    fi

    if [ -f "$OPT_SYSCTL_FILE" ]; then
        echo -e "    ${CYAN}$OPT_SYSCTL_FILE:${NC} есть"
    else
        echo -e "    ${CYAN}$OPT_SYSCTL_FILE:${NC} нет"
    fi
    echo -e "    ${CYAN}congestion control:${NC} $(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo 'н/д')"
    echo -e "    ${CYAN}default qdisc:${NC} $(sysctl -n net.core.default_qdisc 2>/dev/null || echo 'н/д')"
    echo -e "    ${CYAN}tcp_fastopen:${NC} $(sysctl -n net.ipv4.tcp_fastopen 2>/dev/null || echo 'н/д')"

    if [ -f "$OPT_LIMITS_FILE" ]; then
        echo -e "    ${CYAN}$OPT_LIMITS_FILE:${NC} есть"
    else
        echo -e "    ${CYAN}$OPT_LIMITS_FILE:${NC} нет"
    fi

    if [ -d "$OPT_SNAPSHOT_DIR" ]; then
        echo -e "    ${CYAN}Снапшот для отката:${NC} есть ($(cat "$OPT_SNAPSHOT_DIR/created_at" 2>/dev/null || echo 'дата н/д'))"
    else
        echo -e "    ${CYAN}Снапшот для отката:${NC} ${DIM}нет (откат удалит только наши файлы)${NC}"
    fi
    echo ""
}

apply_basic_optimization() {
    echo ""
    log_info "Выполнение базовой оптимизации системы и Telemt..."

    _opt_snapshot_save || true

    if [ -n "$CONFIG_TELEMT" ] && [ -f "$CONFIG_TELEMT" ]; then
        systemctl stop telemt 2>/dev/null || true

        if grep -q '^max_connections *=.*' "$CONFIG_TELEMT"; then
            if ! grep -q "^max_connections *= *$OPT_TELEMT_MAX_CONNECTIONS" "$CONFIG_TELEMT"; then
                sed -i "s/^max_connections *= *.*/max_connections = $OPT_TELEMT_MAX_CONNECTIONS/" "$CONFIG_TELEMT"
            fi
        elif grep -q '\[server\]' "$CONFIG_TELEMT"; then
            sed -i "/\[server\]/a max_connections = $OPT_TELEMT_MAX_CONNECTIONS" "$CONFIG_TELEMT"
        fi

        if grep -q '^client_handshake *=.*' "$CONFIG_TELEMT"; then
            if ! grep -q "^client_handshake *= *$OPT_TELEMT_HANDSHAKE_TIMEOUT" "$CONFIG_TELEMT"; then
                sed -i "s/^client_handshake *= *.*/client_handshake = $OPT_TELEMT_HANDSHAKE_TIMEOUT/" "$CONFIG_TELEMT"
            fi
        fi

        systemctl restart telemt 2>/dev/null || true
        log_info "Параметры Telemt обновлены (max_connections, client_handshake)"
    else
        log_warning "Файл конфига Telemt не найден или не указан, пропускаем оптимизацию параметров Telemt"
    fi

    if [ ! -f /etc/sysctl.conf ]; then
        touch /etc/sysctl.conf
        chmod 644 /etc/sysctl.conf
        log_info "Создан /etc/sysctl.conf"
    fi

    mkdir -p "$OPT_LIMITS_DIR"
    if ! grep -q "LimitNOFILE=$OPT_NOFILE_LIMIT" "$OPT_LIMITS_FILE" 2>/dev/null; then
        cat >"$OPT_LIMITS_FILE" <<EOF
[Service]
LimitNOFILE=$OPT_NOFILE_LIMIT
EOF
    fi

    systemctl daemon-reload 2>/dev/null || true

    _opt_write_sysctl
    sysctl --system >/dev/null 2>&1 || log_info "sysctl --system выполнен без изменений"

    if [ "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)" != "bbr" ]; then
        log_warning "Ядро не подтвердило tcp_congestion_control=bbr (модуль tcp_bbr может быть недоступен)"
    fi

    log_success "Базовая оптимизация выполнена"
}

# remove_basic_optimization — вернуть состояние «как было» (или удалить наши файлы)
remove_basic_optimization() {
    echo ""
    log_info "Откат базовой оптимизации..."

    local rc=0
    local restored_sysctl=0 restored_limits=0 restored_telemt=0

    if [ -f "$OPT_SNAPSHOT_DIR/sysctl.conf" ]; then
        cp -a "$OPT_SNAPSHOT_DIR/sysctl.conf" "$OPT_SYSCTL_FILE" || rc=1
        restored_sysctl=1
    elif [ -f "$OPT_SYSCTL_FILE" ]; then
        rm -f "$OPT_SYSCTL_FILE" || rc=1
    fi

    if [ -f "$OPT_SNAPSHOT_DIR/limits.conf" ]; then
        mkdir -p "$OPT_LIMITS_DIR"
        cp -a "$OPT_SNAPSHOT_DIR/limits.conf" "$OPT_LIMITS_FILE" || rc=1
        restored_limits=1
    elif [ -f "$OPT_LIMITS_FILE" ]; then
        rm -f "$OPT_LIMITS_FILE" || rc=1
        rmdir "$OPT_LIMITS_DIR" 2>/dev/null || true
    fi

    local _cfg="$CONFIG_TELEMT"
    if [ -f "$OPT_SNAPSHOT_DIR/telemt.path" ]; then
        _cfg="$(cat "$OPT_SNAPSHOT_DIR/telemt.path" 2>/dev/null || true)"
    fi
    if [ -f "$OPT_SNAPSHOT_DIR/telemt.toml" ] && [ -n "$_cfg" ] && [ -f "$_cfg" ]; then
        systemctl stop telemt 2>/dev/null || true
        cp -a "$OPT_SNAPSHOT_DIR/telemt.toml" "$_cfg" || rc=1
        systemctl restart telemt 2>/dev/null || true
        restored_telemt=1
    fi

    systemctl daemon-reload 2>/dev/null || true
    sysctl --system >/dev/null 2>&1 || true

    rm -rf "$OPT_SNAPSHOT_DIR" 2>/dev/null || true

    echo ""
    if [ "$restored_sysctl" -eq 1 ]; then
        log_info "Восстановлен прежний $OPT_SYSCTL_FILE"
    else
        log_info "Удалён $OPT_SYSCTL_FILE (до оптимизации его не было)"
    fi
    if [ "$restored_limits" -eq 1 ]; then
        log_info "Восстановлен прежний $OPT_LIMITS_FILE"
    else
        log_info "Удалён $OPT_LIMITS_FILE (до оптимизации его не было)"
    fi
    if [ "$restored_telemt" -eq 1 ]; then
        log_info "Восстановлены прежние параметры Telemt"
    else
        log_info "Конфиг Telemt не менялся (снапшота нет)"
    fi

    if [ "$rc" -eq 0 ]; then
        log_success "Базовая оптимизация отменена"
        return 0
    fi
    log_warning "Откат выполнен частично — проверьте сообщения выше"
    return 1
}

# optimization_menu — подменю: применить / откатить / статус
optimization_menu() {
    local _choice="" _hdr="" _st="" _last=""
    while true; do
        if is_optimization_applied; then
            _st="${GREEN}применена${NC}"
        else
            _st="${YELLOW}не применена${NC}"
        fi
        if declare -f meko_menu >/dev/null 2>&1; then
            _hdr=$(meko_header "Базовая оптимизация" "BBR, keepalive и очереди TCP")
            _hdr+=$'\n'"  ${BOLD}Статус:${NC} ${_st}"
            meko_menu _choice "$_hdr" "назад" "$_last" \
                "1|Применить оптимизацию|Включить BBR, fq, TCP fastopen и лимиты|green" \
                "2|Откатить оптимизацию|Удалить /etc/sysctl.d/99-custom.conf|yellow" \
                "3|Подробный статус|Показать текущие sysctl-параметры|" \
                "0|Назад|Вернуться в главное меню|dim" || return 0
        else
            clear 2>/dev/null || true
            echo ""
            echo -e "  ${BOLD}${CYAN}Базовая оптимизация сервера${NC}"
            echo -e "  ${DIM}────────────────────────────────────${NC}"
            echo -e "  Статус: ${_st}"
            echo ""
            echo -e "  ${CYAN}[1]${NC} Применить оптимизацию"
            echo -e "  ${CYAN}[2]${NC} Откатить оптимизацию"
            echo -e "  ${CYAN}[3]${NC} Подробный статус"
            echo -e "  ${DIM}[0] Назад${NC}"
            echo ""
            echo -en "  ${BOLD}Выбор:${NC} "
            { read -r _choice </dev/tty; } 2>/dev/null || { echo; return 0; }
        fi
        case "$_choice" in
            1) _last=1; apply_basic_optimization; _opt_pause ;;
            2) _last=2; remove_basic_optimization || true; _opt_pause ;;
            3) _last=3; optimization_status; _opt_pause ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
            *) echo -e "  ${RED}[✗]${NC} Неверный выбор"; _opt_pause ;;
        esac
    done
}

# ── Пункт 4: Удаление компонентов MEKO Manager ───────────────
#   Области (scope): meko | fix | all | fix-only | telemt | meko-telemt | fix-telemt | mtdd
#   Внутри — четыре независимых флага: менеджер / фиксы / Telemt / mtdd.
remove_mekopr() {
    local scope="${1:-fix}"
    local _do_meko=false _do_fix=false _do_telemt=false _do_mtdd=false

    case "$scope" in
        meko)        _do_meko=true ;;
        fix)         _do_meko=true; _do_fix=true ;;
        all)         _do_meko=true; _do_fix=true; _do_telemt=true; _do_mtdd=true ;;
        fix-only)    _do_fix=true ;;
        telemt)      _do_telemt=true ;;
        mtdd)        _do_mtdd=true ;;
        meko-telemt) _do_meko=true; _do_telemt=true ;;
        fix-telemt)  _do_fix=true; _do_telemt=true ;;
        *)
            log_error "Неверная область удаления: $scope"
            echo -e "  ${DIM}Доступно: meko | fix | all | fix-only | telemt | mtdd | meko-telemt | fix-telemt${NC}"
            return 2
            ;;
    esac

    echo ""
    log_warning "${BOLD}ВНИМАНИЕ:${NC} Будет выполнено удаление!"
    echo ""
    echo -e "  ${BOLD}Что будет удалено:${NC}"
    if [ "$_do_telemt" = true ]; then
        echo -e "  • ${RED}Telemt${NC}: служба/контейнер, конфиг, образы (полное удаление)"
    fi
    if [ "$_do_mtdd" = true ]; then
        echo -e "  • ${RED}mtdd${NC}: служба, бинарник, конфиг, пользователи (полное удаление)"
    fi
    if [ "$_do_fix" = true ]; then
        echo -e "  • Все iptables-правила и цепочка ${CYAN}${SYNFIX_CHAIN:-MTPR_SYNFIX}${NC}"
        echo -e "  • Все nftables-правила (mtpr_synfix, mtpr_block, Zapret2)"
        echo -e "  • Правила ${CYAN}GEOIP-обхода${NC} и ежедневная cron-задача геобазы (если ставились)"
        echo -e "  • Службы ${CYAN}Zapret2${NC}, шейпинг и блокировка IP (если ставились)"
    fi
    if [ "$_do_meko" = true ]; then
        echo -e "  • Файлы MEKO Manager в ${CYAN}$INSTALL_DIR${NC} и лаунчеры ${CYAN}mekopr/meko${NC}"
    fi
    if [ "$_do_telemt" = false ] && [ "$_do_mtdd" = false ]; then
        echo -e "  ${GRAY}  Telemt, mtdd и их конфиги не затрагиваются${NC}"
    fi
    echo ""
    log_warning "Это действие нельзя отменить!"

    if [ "$MEKOPR_ASSUME_YES" != true ]; then
        echo -en "  ${BOLD}Продолжить удаление? [y/N]:${NC} "
        local confirm
        { read -r confirm </dev/tty; } 2>/dev/null || { echo; log_error "Нет доступа к терминалу для ввода. Выход."; exit 1; }
        if [[ ! "$confirm" =~ ^[yY]$ ]]; then
            log_info "Удаление отменено"
            return 0
        fi
    fi

    log_info "Начинаем удаление (область: $scope)..."

    # ── Telemt ───────────────────────────────────────────────
    if [ "$_do_telemt" = true ]; then
        local _tmenu="$INSTALL_DIR/proxys/telemt1.sh"
        if [ -f "$_tmenu" ]; then
            log_info "Удаляю Telemt (служба/контейнер, конфиг, образы)..."
            bash "$_tmenu" --purge-silent || log_warning "Telemt удалён не полностью — проверьте вручную"
        else
            log_warning "$_tmenu не найден — удалите Telemt вручную (меню прокси)"
        fi
    fi

    # ── mtdd ─────────────────────────────────────────────────
    if [ "$_do_mtdd" = true ]; then
        local _mmenu="$INSTALL_DIR/proxys/mtdd1.sh"
        log_info "Удаляю mtdd (служба, бинарник, конфиг, пользователи)..."
        if [ -f "$_mmenu" ]; then
            bash "$_mmenu" --purge-silent || log_warning "mtdd удалён не полностью — проверьте вручную"
        elif [ -x /usr/local/bin/mtdd-ctl ]; then
            /usr/local/bin/mtdd-ctl uninstall --yes || log_warning "mtdd удалён не полностью — проверьте вручную"
        else
            log_warning "mtdd не найден — удалять нечего"
        fi
    fi

    # ── Фиксы и правила ──────────────────────────────────────
    if [ "$_do_fix" = true ]; then
        if [ -f "$INSTALL_DIR/data/shaping.sh" ]; then
            log_info "Снимаю ограничение скорости (шейпинг)..."
            bash "$INSTALL_DIR/data/shaping.sh" --remove || log_warning "Не удалось снять шейпинг (продолжаю удаление)"
        fi

        if [ -f "$INSTALL_DIR/data/security.sh" ]; then
            log_info "Снимаю блокировку IP/подсетей (безопасность)..."
            bash "$INSTALL_DIR/data/security.sh" --disable-nft || log_warning "Не удалось снять правила блокировки (продолжаю удаление)"
        fi

        # Zapret2: полный чистый снос служб, доп. экземпляров, NFT, sysctl и файлов
        log_info "Полная очистка Zapret2 (службы, доп. экземпляры, NFT, sysctl, файлы)..."
        if ensure_rules_loaded && declare -f zapret2_full_cleanup >/dev/null 2>&1; then
            zapret2_full_cleanup || log_warning "Zapret2 очищен не полностью — проверьте вручную"
        else
            local _z2_unit _z2_tbl
            for _z2_unit in mtpr-zapret2-watch.service mtpr-zapret2.service; do
                systemctl stop "$_z2_unit" >/dev/null 2>&1 || true
                systemctl disable "$_z2_unit" >/dev/null 2>&1 || true
                rm -f "/etc/systemd/system/$_z2_unit" || true
            done
            for _z2_unit in /etc/systemd/system/mtpr-zapret2@*.service; do
                [ -f "$_z2_unit" ] || continue
                _z2_unit=$(basename "$_z2_unit")
                systemctl stop "$_z2_unit" >/dev/null 2>&1 || true
                systemctl disable "$_z2_unit" >/dev/null 2>&1 || true
                rm -f "/etc/systemd/system/$_z2_unit" || true
            done
            rm -f /usr/local/sbin/mtpr-zapret2-watch.sh /usr/local/sbin/mtpr-zapret2-start.sh \
                  /etc/sysctl.d/99-mtpr-zapret2.conf /etc/modules-load.d/mtpr-zapret2-conntrack.conf \
                  /var/log/nfqws2-mtproto.log || true
            rm -rf /opt/zapret2 /etc/zapret2 || true
            while IFS= read -r _z2_tbl; do
                [ -n "$_z2_tbl" ] && nft delete table ip "$_z2_tbl" >/dev/null 2>&1 || true
            done < <(nft list tables ip 2>/dev/null | awk '$3 ~ /^MTProto(_[0-9]+)?$/ {print $3}')
            nft delete table ip MTProto >/dev/null 2>&1 || true
            systemctl daemon-reload >/dev/null 2>&1 || true
        fi

        if ensure_rules_loaded; then
            if declare -f remove_geoip_bypass >/dev/null 2>&1; then
                log_info "Удаляю GEOIP-обход SYN-лимита (правило, cron-задача)..."
                remove_geoip_bypass || log_warning "Не удалось полностью удалить GEOIP-обход"
            fi
            remove_syn_fix || log_warning "Не удалось полностью снять SYN-фикс"
        else
            log_warning "rules.sh не загружен, пропускаем удаление правил"
        fi
    fi

    # ── Файлы менеджера и лаунчеры (только когда удаляем сам менеджер) ──
    local _rm_files_ok=false
    if [ "$_do_meko" = true ]; then
        log_info "Удаление файлов конфигурации и лаунчеров..."

        # Лаунчеры: снимаем только свои ссылки, чужие файлы не трогаем
        local _link _target
        for _link in /usr/local/bin/mekopr /usr/local/bin/meko /usr/local/bin/mekomanager; do
            [ -n "$INSTALL_DIR" ] || continue   # защита: пустой INSTALL_DIR иначе даёт шаблон /* 
            [ -L "$_link" ] || continue
            _target="$(readlink -f "$_link" 2>/dev/null || true)"
            case "$_target" in
                "$INSTALL_DIR"/*) rm -f "$_link" && log_info "Удалён лаунчер $_link" ;;
            esac
        done

        if rm -rf "$INSTALL_DIR" 2>/dev/null; then
            log_success "Каталог $INSTALL_DIR удалён"
            _rm_files_ok=true
        else
            log_warning "Не удалось полностью удалить $INSTALL_DIR — проверьте вручную"
        fi
    fi

    # ── Итог ────────────────────────────────────────────────
    if [ "$_do_meko" = true ]; then
        if [ "$_rm_files_ok" = true ]; then
            case "$scope" in
                meko)        log_success "MEKO Manager удалён (правила, Telemt и mtdd оставлены на месте)!" ;;
                fix)         log_success "MEKO Manager и фиксы удалены с сервера!" ;;
                all)         log_success "MEKO Manager, фиксы, Telemt и mtdd удалены с сервера!" ;;
                meko-telemt) log_success "MEKO Manager и Telemt удалены (фиксы оставлены на месте)!" ;;
            esac
        else
            log_warning "Удаление завершено частично — проверьте оставшиеся файлы вручную"
        fi
    else
        case "$scope" in
            fix-only)   log_success "Фиксы удалены (MEKO Manager, Telemt и mtdd оставлены на месте)!" ;;
            telemt)     log_success "Telemt удалён (MEKO Manager и фиксы оставлены на месте)!" ;;
            mtdd)       log_success "mtdd удалён (MEKO Manager и фиксы оставлены на месте)!" ;;
            fix-telemt) log_success "Фиксы и Telemt удалены (MEKO Manager оставлен на месте)!" ;;
        esac
    fi

    # Менеджер удалён — работать дальше нечем, выходим из скрипта.
    if [ "$_do_meko" = true ]; then
        if [ "$MEKOPR_ASSUME_YES" != true ]; then
            echo ""
            log_info "Для завершения работы скрипта нажмите Enter..."
            { read -r </dev/tty; } 2>/dev/null || true
        fi
        log_info "Удаление скрипта $(basename "${SELF_PATH:-$0}")..."
        rm -f "${SELF_PATH:-$0}" 2>/dev/null || true
        exit 0
    fi

    # Менеджер остался на месте — возвращаемся в меню.
    return 0
}

# ── Подменю удаления: выбор области ──────────────────────────
remove_mekopr_menu() {
    local choice="" hdr="" last=""
    while true; do
        if declare -f meko_menu >/dev/null 2>&1; then
            hdr=$(meko_header "Удаление компонентов" "Выберите, что удалить")
            meko_menu choice "$hdr" "назад" "$last" \
                "---Один компонент" \
                "1|Только MEKO Manager|Фиксы и прокси останутся работать|" \
                "2|Только фиксы|Zapret2, SYN-фикс, nftables, GEOIP, шейпинг|" \
                "3|Только Telemt|Служба/контейнер, конфиг и образы|" \
                "4|Только mtdd|Служба, бинарник, конфиг и пользователи|" \
                "---Комбинации" \
                "5|MEKO Manager + фиксы|Удалить менеджер и все фиксы|" \
                "6|MEKO Manager + Telemt|Удалить менеджер и Telemt|" \
                "7|Фиксы + Telemt|Удалить фиксы и Telemt|" \
                "8|Удалить всё полностью|Менеджер + фиксы + Telemt + mtdd|red" \
                "0|Назад|Вернуться в главное меню|dim" || return 0
        else
            clear 2>/dev/null || true
            echo ""
            echo -e "  ${CYAN}${BOLD}Удаление компонентов${NC}"
            echo -e "  ${DIM}────────────────────────────────────${NC}"
            echo -e "  ${CYAN}[1]${NC} Только MEKO Manager"
            echo -e "  ${CYAN}[2]${NC} Только фиксы"
            echo -e "  ${CYAN}[3]${NC} Только Telemt"
            echo -e "  ${CYAN}[4]${NC} Только mtdd"
            echo -e "  ${CYAN}[5]${NC} MEKO Manager + фиксы"
            echo -e "  ${CYAN}[6]${NC} MEKO Manager + Telemt"
            echo -e "  ${CYAN}[7]${NC} Фиксы + Telemt"
            echo -e "  ${RED}[8]${NC} ${RED}Удалить всё полностью${NC}"
            echo -e "  ${DIM}[0] Назад${NC}"
            echo ""
            echo -en "  ${BOLD}Выбор:${NC} "
            { read -r choice </dev/tty; } 2>/dev/null || { echo; return 1; }
        fi
        case "$choice" in
            1) last=1; remove_mekopr meko ;;
            2) last=2; remove_mekopr fix-only; _opt_pause ;;
            3) last=3; remove_mekopr telemt; _opt_pause ;;
            4) last=4; remove_mekopr mtdd; _opt_pause ;;
            5) last=5; remove_mekopr fix ;;
            6) last=6; remove_mekopr meko-telemt ;;
            7) last=7; remove_mekopr fix-telemt; _opt_pause ;;
            8) last=8; remove_mekopr all ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
            *) log_error "Неверный выбор"; sleep 0.2 ;;
        esac
    done
}

# ── Очистка экрана и шапка ──────────────────────────────────
clear_screen() {
    if [ -t 1 ] && [ "${TERM:-}" != "dumb" ]; then
        printf '\033[2J\033[3J\033[H'
    fi
}

is_mtprotozig_installed() {
    command -v mtbuddy >/dev/null 2>&1
}

get_mtprotozig_online() {
    if is_mtprotozig_installed; then
        sudo journalctl -u mtproto-proxy -n 50 2>/dev/null | grep -o 'users_total=[0-9]*' | tail -1 | cut -d'=' -f2
    else
        echo ""
    fi
}

# ── mtdd (движок ugDeDe/mtdd) ───────────────────────────────
MTDD_CONFIG_PATH="/etc/mtdd/config.json"
MTDD_ENV_PATH="/etc/mtdd/credentials.env"

is_mtdd_installed() {
    [ -x /usr/local/bin/mtdd ]
}

get_mtdd_version() {
    if is_mtdd_installed; then
        /usr/local/bin/mtdd --version 2>/dev/null | head -1 | awk '{print $2}'
    fi
}

get_mtdd_port() {
    local _port=""
    [ -f "$MTDD_CONFIG_PATH" ] || { echo ""; return 1; }
    _port=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("proxy_port",""))' \
        "$MTDD_CONFIG_PATH" 2>/dev/null)
    if [ -z "$_port" ]; then
        _port=$(grep -oE '"proxy_port"[[:space:]]*:[[:space:]]*[0-9]+' "$MTDD_CONFIG_PATH" 2>/dev/null |
            head -1 | grep -oE '[0-9]+')
    fi
    case "$_port" in
        '' | *[!0-9]*) echo "" ; return 1 ;;
    esac
    printf '%s\n' "$_port"
}

# Онлайн = уникальные IP, прошедшие авторизацию (метрика mtdd_unique_ips_seen).
# Метрики закрыты токеном из credentials.env. Пустой вывод = неизвестно, не ноль.
get_mtdd_online() {
    is_mtdd_installed || { echo ""; return 1; }
    local _tok _val
    _tok=$(sed -n 's/^MTDD_METRICS_TOKEN=//p' "$MTDD_ENV_PATH" 2>/dev/null | head -1 | tr -d '"')
    _val=$(curl -s --connect-timeout 1 --max-time 3 \
        -H "Authorization: Bearer $_tok" \
        "http://127.0.0.1:9091/metrics" 2>/dev/null |
        awk '$1 == "mtdd_unique_ips_seen" {print $2; exit}')
    case "$_val" in
        '' | *[!0-9.]*) echo "" ; return 1 ;;
    esac
    printf '%s\n' "${_val%%.*}"
}

show_header_body() {
    local _cols="${1:-80}" _val_max _wide=0
    if [ "$_cols" -lt 24 ] 2>/dev/null; then _cols=80; fi
    [ "$_cols" -ge 74 ] && _wide=1
    _val_max=$(( _cols - 12 ))
    [ "$_val_max" -lt 18 ] && _val_max=18

    ensure_rules_loaded 2>/dev/null || true

    echo ""
    if [ "$_wide" -eq 1 ]; then
        echo -e "  ${NC}${BOLD}MEKO ${CYAN}| ${NC}${BOLD}MTProto & WEB Manager ${CYAN}v${MEKO_VERSION:-2.3}${NC}"
    else
        echo -e "  ${CYAN}${BOLD}MEKO Manager v${MEKO_VERSION:-2.3}${NC}"
    fi
    if declare -f meko_hr >/dev/null 2>&1; then
        COLUMNS="$_cols" meko_hr
    else
        echo -e "  ${DIM}────────────────────────────────────${NC}"
    fi

    local os_name="" os_version="" os_pretty=""
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        os_name="${NAME%% *}"; os_version="$VERSION_ID"; os_pretty="${PRETTY_NAME:-}"
    elif [ -f /etc/debian_version ]; then
        os_name="Debian"; os_version=$(cat /etc/debian_version)
    fi

    local server_ip=""
    if command -v ip >/dev/null 2>&1; then
        server_ip=$(ip route get 1 2>/dev/null | grep -o 'src [0-9.]*' | awk '{print $2}' | head -1 || true)
    fi
    [ -n "$server_ip" ] || server_ip=$(hostname -I 2>/dev/null | awk '{print $1}' || true)
    [ -n "$server_ip" ] || server_ip="н/д"

    if [ "$_wide" -eq 1 ] && [ -n "$os_pretty" ]; then
        echo -e "  ${BOLD}Сервер:${NC}  ${CYAN}${server_ip}${NC}  ${DIM}· ${os_pretty}${NC}"
    else
        local _srv_extra=""
        [ -n "$os_name" ] && _srv_extra="${os_name}${os_version:+ $os_version}"
        if [ -n "$_srv_extra" ] && [ $(( ${#server_ip} + ${#_srv_extra} + 3 )) -le "$_val_max" ]; then
            echo -e "  ${BOLD}Сервер:${NC}  ${CYAN}${server_ip}${NC} ${DIM}(${_srv_extra})${NC}"
        else
            echo -e "  ${BOLD}Сервер:${NC}  ${CYAN}${server_ip}${NC}"
        fi
    fi

    if declare -f meko_detect_tls_stack >/dev/null 2>&1; then
        meko_detect_tls_stack || true
        if [ "$_wide" -eq 1 ] && [ "${MEKO_PQ_SELFSTEAL_OK:-false}" = false ] && [ -n "${MEKO_SSL_SYS:-}" ]; then
            echo -e "  ${BOLD}OpenSSL:${NC} ${YELLOW}${MEKO_SSL_SYS}${NC} ${DIM}(для SelfSteal нужен OpenSSL 3.5+ или Caddy)${NC}"
        elif [ -n "${MEKO_PQ_SUMMARY:-}" ]; then
            echo -e "  ${BOLD}OpenSSL:${NC} ${MEKO_PQ_SUMMARY}"
        fi
    fi

    local iptables_status="inactive" nft_status="inactive" z2_line="" fix_shown=false
    if ensure_rules_loaded 2>/dev/null; then
        iptables_status=$(get_synfix_status 2>/dev/null || echo "inactive")
        nft_status=$(get_nft_fix_status 2>/dev/null || echo "inactive")
    fi
    if declare -f zapret2_status >/dev/null 2>&1; then
        z2_line=$(zapret2_status 2>/dev/null || true)
    fi

    if [ -n "$z2_line" ] && [[ "$z2_line" != *"не установлен"* ]]; then
        if [ "$_wide" -eq 1 ]; then
            echo -e "  ${BOLD}Фикс:${NC}    ${z2_line}"
        else
            local _z2_ports="" _z2_prof="${ZAPRET2_PROFILE:-v6}"
            declare -f zapret2_filter_ports >/dev/null 2>&1 && _z2_ports=$(zapret2_filter_ports 2>/dev/null || true)
            if [[ "$z2_line" == *"активен"* ]] && [[ "$z2_line" != *"не активен"* ]]; then
                local _z2_short="${_z2_prof}${_z2_ports:+ :${_z2_ports}}"
                declare -f _meko_clip >/dev/null 2>&1 && _z2_short=$(_meko_clip "$_z2_short" $(( _val_max - 10 )))
                echo -e "  ${BOLD}Фикс:${NC}    ${GREEN}активен${NC} ${DIM}(${_z2_short})${NC}"
            else
                echo -e "  ${BOLD}Фикс:${NC}    ${YELLOW}остановлен${NC} ${DIM}(${_z2_prof})${NC}"
            fi
        fi
        fix_shown=true
    fi
    if [ "$iptables_status" != "inactive" ]; then
        echo -e "  ${BOLD}SYN ipt:${NC} ${GREEN}${iptables_status}${NC}"
        fix_shown=true
    fi
    if [ "$nft_status" != "inactive" ]; then
        echo -e "  ${BOLD}SYN nft:${NC} ${GREEN}${nft_status}${NC}"
        fix_shown=true
    fi
    if [ "$fix_shown" = false ]; then
        if [ "$_wide" -eq 1 ]; then
            echo -e "  ${BOLD}Фикс:${NC}    ${GRAY}не установлен${NC} ${DIM}(рекомендуется MEKO v6 — пункт [1])${NC}"
        else
            echo -e "  ${BOLD}Фикс:${NC}    ${GRAY}не установлен${NC}"
        fi
    fi

    local any_proxy=false
    if declare -f meko_detect_telemt_live >/dev/null 2>&1; then
        meko_detect_telemt_live || true
    else
        MEKO_TELEMT_FOUND=false
    fi

    if [ "${MEKO_TELEMT_FOUND:-false}" = true ]; then
        any_proxy=true
        local mode_lbl="MTProto"
        case "${MEKO_TELEMT_MODE:-mtproto}" in
            web)  mode_lbl="только WEB" ;;
            both) mode_lbl="MTProto + WEB" ;;
        esac
        local st_lbl="${YELLOW}остановлен${NC}"
        if [ "${MEKO_TELEMT_RUNNING:-false}" = true ]; then st_lbl="${GREEN}работает${NC}"; fi

        if [ "$_wide" -eq 1 ]; then
            local _tline="v${MEKO_TELEMT_VER:-?} · ${st_lbl} · ${mode_lbl}"
            if [ "${MEKO_TELEMT_MODE:-}" = "web" ]; then
                _tline+=" · ${CYAN}${MEKO_TELEMT_WEB_HOST:-:443}${NC} ${DIM}(:443)${NC}"
            else
                _tline+=" · порт ${CYAN}${MEKO_TELEMT_PORT:-?}${NC}"
                [ -n "${MEKO_TELEMT_SNI:-}" ] && _tline+=" · SNI ${DIM}${MEKO_TELEMT_SNI}${NC}"
                if [ "${MEKO_TELEMT_MODE:-}" = "both" ] && [ -n "${MEKO_TELEMT_WEB_HOST:-}" ]; then
                    _tline+=" · WEB ${CYAN}${MEKO_TELEMT_WEB_HOST}${NC}"
                fi
            fi
            echo -e "  ${BOLD}Telemt:${NC}  ${_tline}"
        else
            echo -e "  ${BOLD}Telemt:${NC}  v${MEKO_TELEMT_VER:-?} · ${st_lbl}"
            if [ "${MEKO_TELEMT_MODE:-}" = "web" ]; then
                echo -e "  ${BOLD}Режим:${NC}   ${mode_lbl} ${DIM}(:443)${NC}"
                if [ -n "${MEKO_TELEMT_WEB_HOST:-}" ]; then
                    local _wh="$MEKO_TELEMT_WEB_HOST"
                    declare -f _meko_clip >/dev/null 2>&1 && _wh=$(_meko_clip "$_wh" "$_val_max")
                    echo -e "  ${BOLD}WEB:${NC}     ${CYAN}${_wh}${NC}"
                fi
            else
                echo -e "  ${BOLD}Режим:${NC}   ${mode_lbl} ${CYAN}:${MEKO_TELEMT_PORT:-?}${NC}"
                if [ -n "${MEKO_TELEMT_SNI:-}" ]; then
                    local _sni="$MEKO_TELEMT_SNI"
                    declare -f _meko_clip >/dev/null 2>&1 && _sni=$(_meko_clip "$_sni" "$_val_max")
                    echo -e "  ${BOLD}SNI:${NC}     ${DIM}${_sni}${NC}"
                fi
                if [ "${MEKO_TELEMT_MODE:-}" = "both" ] && [ -n "${MEKO_TELEMT_WEB_HOST:-}" ]; then
                    local _wh="$MEKO_TELEMT_WEB_HOST"
                    declare -f _meko_clip >/dev/null 2>&1 && _wh=$(_meko_clip "$_wh" "$_val_max")
                    echo -e "  ${BOLD}WEB:${NC}     ${CYAN}${_wh}${NC}"
                fi
            fi
        fi

        if [ -n "${MEKO_TELEMT_CFG:-}" ] && [ -f "$MEKO_TELEMT_CFG" ]; then
            local _on_str=""
            if [ "${MEKO_TELEMT_API_ENABLED:-false}" = true ]; then
                local _online
                _online=$(get_telemt_online_for_config "$MEKO_TELEMT_CFG" 2>/dev/null || true)
                if [[ "$_online" =~ ^[0-9]+$ ]]; then
                    _on_str="${CYAN}${_online}${NC} чел."
                else
                    _on_str="${DIM}н/д (API молчит)${NC}"
                fi
            else
                _on_str="${DIM}н/д (API выкл.)${NC}"
            fi

            local _bad=()
            is_mss_enabled_for_config "$MEKO_TELEMT_CFG" 2>/dev/null && _bad+=("MSS")
            is_mss_bulk_enabled_for_config "$MEKO_TELEMT_CFG" 2>/dev/null && _bad+=("MSS_BULK")
            is_synlimit_enabled_for_config "$MEKO_TELEMT_CFG" 2>/dev/null && _bad+=("Synlimit")

            if [ "$_wide" -eq 1 ]; then
                echo -e "  ${BOLD}Онлайн:${NC}  ${_on_str}  ${DIM}· конфиг: ${MEKO_TELEMT_CFG}${NC}"
                if [ ${#_bad[@]} -gt 0 ]; then
                    echo -e "  ${YELLOW}⚠ Опции:${NC} ${RED}включены ${_bad[*]}${NC} ${DIM}(отключить: Прокси → Telemt → [10])${NC}"
                else
                    echo -e "  ${BOLD}Опции:${NC}   ${GREEN}MSS / BULK / Synlimit отключены${NC}"
                fi
            else
                echo -e "  ${BOLD}Онлайн:${NC}  ${_on_str}"
                if [ ${#_bad[@]} -gt 0 ]; then
                    echo -e "  ${YELLOW}⚠ Откл. в Telemt:${NC} ${RED}${_bad[*]}${NC}"
                fi
            fi
        fi
    fi

    if is_mtdd_installed; then
        any_proxy=true
        local mtdd_ver mtdd_port mtdd_on
        mtdd_ver=$(get_mtdd_version 2>/dev/null || true)
        mtdd_port=$(get_mtdd_port 2>/dev/null || true)
        mtdd_on=$(get_mtdd_online 2>/dev/null || true)
        echo -e "  ${BOLD}mtdd:${NC}    v${mtdd_ver:-?} · :${CYAN}${mtdd_port:-?}${NC} · ${CYAN}${mtdd_on:-н/д}${NC}"
    fi

    if is_mtprotozig_installed; then
        any_proxy=true
        local zig_on
        zig_on=$(get_mtprotozig_online 2>/dev/null || echo "0")
        echo -e "  ${BOLD}Zig:${NC}     активен · ${CYAN}${zig_on:-0}${NC} чел."
    fi

    if is_mtg_installed; then
        any_proxy=true
        local mtg_ver mtg_cfg mtg_port=""
        mtg_ver=$(get_mtg_version 2>/dev/null || true)
        mtg_cfg=$(get_mtg_config_path 2>/dev/null || true)
        if [ -f "$mtg_cfg" ]; then mtg_port=$(get_mtg_port "$mtg_cfg" 2>/dev/null || true); fi
        echo -e "  ${BOLD}MTG:${NC}     v${mtg_ver:-?} · :${CYAN}${mtg_port:-?}${NC}"
    fi

    if [ "$any_proxy" = false ]; then
        if [ "$_wide" -eq 1 ]; then
            echo -e "  ${BOLD}Прокси:${NC}  ${GRAY}не установлены${NC} ${DIM}(поставить: пункт [2] Прокси и конфиги)${NC}"
        else
            echo -e "  ${BOLD}Прокси:${NC}  ${GRAY}не установлены${NC}"
        fi
    fi
}

show_header() {
    [ "${MEKOPR_CLI:-false}" = true ] || clear_screen
    local _cols=80
    if declare -f meko_term_cols >/dev/null 2>&1; then
        _cols=$(meko_term_cols)
    fi
    show_header_body "$_cols"
}

is_optimization_applied() {
    local check_count=0

    if [ ! -f /etc/sysctl.d/99-custom.conf ]; then
        return 1
    fi

    [ "$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)" = "bbr" ] \
        && check_count=$((check_count + 1))

    [ "$(sysctl -n net.core.default_qdisc 2>/dev/null)" = "fq" ] \
        && check_count=$((check_count + 1))

    [ "$(sysctl -n net.ipv4.tcp_fastopen 2>/dev/null)" = "3" ] \
        && check_count=$((check_count + 1))

    [ "$check_count" -ge 2 ]
}

open_proxy_menu() {
    local PROXY_MENU_SCRIPT="$INSTALL_DIR/proxys/proxymenu.sh"
    if [ -f "$PROXY_MENU_SCRIPT" ]; then
        # Дочерний запуск, НЕ exec: иначе главное меню заменяется прокси-меню
        # и стек меню растёт на каждый заход (issue #35).
        run_menu_script "$PROXY_MENU_SCRIPT"
    else
        log_error "Файл $PROXY_MENU_SCRIPT не найден"
        wait_key "Нажмите любую клавишу для возврата в меню..."
    fi
}

check_censor() {
    echo ""
    log_info "Проверка ограничений на сервере..."
    echo ""
    local _cc_tmp
    _cc_tmp="$(mktemp /tmp/censorcheck.XXXXXX.sh 2>/dev/null || true)"
    if [ -z "$_cc_tmp" ]; then
        log_error "Не удалось создать временный файл"
    elif ! wget -qO "$_cc_tmp" https://raw.githubusercontent.com/Nokola-Tesla/censorcheck/main/censorcheck.sh; then
        log_error "Не удалось скачать censorcheck.sh"
        rm -f "$_cc_tmp"
    elif [ ! -s "$_cc_tmp" ]; then
        log_error "Скачанный censorcheck.sh пуст"
        rm -f "$_cc_tmp"
    else
        bash "$_cc_tmp" || true
        rm -f "$_cc_tmp"
    fi
    echo ""
    wait_key "Нажмите любую клавишу для возврата в меню..."
}

# ── Плоское меню фикса MEKO v6 (1 клик + расширенные + устаревшие отдельно) ──
fix_hub_menu() {
    if ! ensure_rules_loaded; then
        log_error "Не удалось загрузить data/rules.sh"
        wait_key "Нажмите любую клавишу для возврата..."
        return 1
    fi
    if [ -r "${INSTALL_DIR}/data/zapret2_fix.sh" ] && ! declare -f show_zapret2_menu >/dev/null 2>&1; then
        # shellcheck source=/dev/null
        . "${INSTALL_DIR}/data/zapret2_fix.sh"
    fi

    local fc="" last="" hdr="" ipt_st nft_st z2_st
    while true; do
        if declare -f load_settings >/dev/null 2>&1; then load_settings 2>/dev/null || true; fi
        ipt_st=$(get_synfix_status 2>/dev/null || echo "inactive")
        nft_st=$(get_nft_fix_status 2>/dev/null || echo "inactive")
        z2_st=""
        if declare -f zapret2_status >/dev/null 2>&1; then
            z2_st=$(zapret2_status 2>/dev/null || true)
        fi

        if declare -f meko_menu >/dev/null 2>&1; then
            local _fcols
            _fcols=$(meko_term_cols)
            hdr=$(meko_header "Фикс ТСПУ — MEKO v6" "Защита от 2-мин блокировки")
            if [ -n "$z2_st" ]; then
                if [ "$_fcols" -ge 74 ]; then
                    hdr+=$'\n'"  ${BOLD}Статус:${NC} ${z2_st}"
                elif [[ "$z2_st" == *"активен"* ]] && [[ "$z2_st" != *"не активен"* ]]; then
                    hdr+=$'\n'"  ${BOLD}Статус:${NC} ${GREEN}активен${NC} ${DIM}(${ZAPRET2_PROFILE:-v6})${NC}"
                elif [[ "$z2_st" == *"не активен"* ]]; then
                    hdr+=$'\n'"  ${BOLD}Статус:${NC} ${YELLOW}остановлен${NC} ${DIM}(${ZAPRET2_PROFILE:-v6})${NC}"
                else
                    hdr+=$'\n'"  ${BOLD}Статус:${NC} ${DIM}не установлен${NC}"
                fi
            fi
            [ "$ipt_st" != "inactive" ] && hdr+=$'\n'"  ${BOLD}SYN ipt:${NC} ${YELLOW}${ipt_st}${NC}"
            [ "$nft_st" != "inactive" ] && hdr+=$'\n'"  ${BOLD}SYN nft:${NC} ${YELLOW}${nft_st}${NC}"

            local -a _items=(
                "1|Поставить MEKO v6 ★|1 клик: SYN+ACK 1 байт seq=S0, 0% CPU на данных|green"
                "2|Выбрать профиль Zapret2|v6 MEKO / v3.1 / v3 / v2 / v1|"
                "3|Настройки и диагностика|Порты, параметры, IP-исключения, логи|"
            )
            if [ "${ZAPRET2_APPLIED:-false}" = "true" ] || [ "$ipt_st" != "inactive" ] || [ "$nft_st" != "inactive" ]; then
                _items+=("4|Удалить активный фикс|Остановить службу и очистить правила|red")
            fi
            _items+=(
                "5|Устаревшие фиксы|SYN FIX V3/V2 iptables/nftables, бэкап правил|dim"
                "0|Назад|Вернуться в главное меню|dim"
            )
            meko_menu fc "$hdr" "назад" "$last" "${_items[@]}" || return 0
        else
            clear_screen
            echo ""
            echo -e "  ${CYAN}${BOLD}Фикс ТСПУ — MEKO v6${NC}"
            echo -e "  ${DIM}────────────────────────────────────${NC}"
            [ -n "$z2_st" ] && echo -e "  Статус: ${z2_st}"
            echo -e "  ${GREEN}[1]${NC} Поставить MEKO v6 ★"
            echo -e "  ${CYAN}[2]${NC} Выбрать профиль Zapret2"
            echo -e "  ${CYAN}[3]${NC} Настройки и диагностика"
            if [ "${ZAPRET2_APPLIED:-false}" = "true" ] || [ "$ipt_st" != "inactive" ] || [ "$nft_st" != "inactive" ]; then
                echo -e "  ${RED}[4]${NC} Удалить активный фикс"
            fi
            echo -e "  ${DIM}[5] Устаревшие фиксы${NC}"
            echo -e "  ${DIM}[0] Назад${NC}"
            echo ""
            echo -en "  ${BOLD}Выбор (0 — назад):${NC} "
            { read -r fc </dev/tty; } 2>/dev/null || return 0
        fi

        case "$fc" in
            1)
                last=1
                local det_port="443" p_in=""
                if declare -f meko_detect_primary_port >/dev/null 2>&1; then
                    det_port=$(meko_detect_primary_port 2>/dev/null || echo "443")
                fi
                echo ""
                echo -en "  ${BOLD}Порт(ы) прокси [${det_port}]:${NC} "
                { read -r p_in </dev/tty; } 2>/dev/null || continue
                p_in=$(trim "$p_in")
                if [ -z "$p_in" ]; then p_in="$det_port"; fi
                if declare -f zapret2_install_auto >/dev/null 2>&1; then
                    zapret2_install_auto "$p_in" "v6" || true
                else
                    install_syn_fix -auto_install -type v4 -profile v6 -port "$p_in" || true
                fi
                wait_key "Нажмите любую клавишу..."
                ;;
            2)
                last=2
                if declare -f show_zapret2_profile_menu >/dev/null 2>&1; then show_zapret2_profile_menu || true; fi
                ;;
            3)
                last=3
                if declare -f show_zapret2_menu >/dev/null 2>&1; then show_zapret2_menu || true; fi
                ;;
            4)
                last=4
                if [ "${ZAPRET2_APPLIED:-false}" = "true" ] && declare -f zapret2_full_cleanup >/dev/null 2>&1; then
                    zapret2_full_cleanup || true
                fi
                if [ "$ipt_st" != "inactive" ] || [ "$nft_st" != "inactive" ]; then
                    remove_syn_fix || true
                fi
                wait_key "Нажмите любую клавишу..."
                ;;
            5)
                last=5
                install_syn_fix || true
                ;;
            ""|__REFRESH__) continue ;;
            0|__BACK__|q|Q) return 0 ;;
            *) log_warning "Неверный выбор"; sleep 0.2 ;;
        esac
    done
}

# ── Подсказка при выходе из главного меню ────────────────────
_print_exit_hint() {
    echo ""
    echo -e "  ${DIM}Чтобы снова открыть меню, введите: ${CYAN}${BOLD}meko${NC} ${DIM}(или ${CYAN}mekopr${NC}${DIM})${NC}"
    echo ""
}

# ── Главное меню ─────────────────────────────────────────────
main_menu() {
    if [[ "${1:-}" == "-auto_install" ]]; then
        local forced_port="${2:-443}"
        log_info "Запуск автоустановки MEKO v6 (порт ${forced_port})..."
        if ensure_rules_loaded; then
            install_syn_fix -auto_install -type v4 -profile v6 -port "$forced_port"
        else
            log_error "Невозможно выполнить автоустановку: rules.sh не загружен"
            wait_key "Нажмите любую клавишу..."
        fi
        return 0
    fi

    local choice="" last_choice="" opt_state="" hdr="" cols=80 rc=0
    while true; do
        opt_state="не применена"
        if is_optimization_applied; then opt_state="применена"; fi

        if declare -f meko_menu >/dev/null 2>&1; then
            cols=$(meko_term_cols)
            hdr=$(show_header_body "$cols")
            rc=0
            meko_menu choice "$hdr" "выход" "$last_choice" \
                "---Прокси и фикс" \
                "1|Фикс ТСПУ (MEKO v6)|Поставить в 1 клик, выбрать профиль Zapret2 или настроить|green" \
                "2|Прокси и конфиги|Telemt (MTProto и WEB), mtdd, Zig, MTG, панель управления|" \
                "3|Базовая оптимизация|Сейчас: ${opt_state} (BBR, keepalive, сетевые буферы)|" \
                "---Диагностика и сеть" \
                "4|Проверить домен (SNI/PQ)|Проверить домен для FakeTLS, чтобы не падал на iOS|" \
                "5|Проверить доступ к сайтам|Посмотреть, что открывается и что режется с сервера|" \
                "6|Дополнительно|GEOIP-обход, лимит скорости, Caddy PQ, VPN, WARP, бэкап, защита|" \
                "---Управление" \
                "7|Управление нодами|Управлять сразу несколькими серверами из одного меню|" \
                "8|Обновить MEKO Manager|Скачать свежую версию скриптов с GitHub|" \
                "9|Удалить компоненты|Удалить менеджер, фиксы, Telemt или mtdd|red" \
                "0|Выход|Закрыть меню (открыть снова: meko или mekopr)|dim" || rc=$?
            if [ "$rc" -ne 0 ]; then
                if [ "$rc" -eq 130 ]; then
                    _print_exit_hint
                    exit 0
                fi
                echo ""
                log_error "Нет доступа к терминалу для ввода. Выход."
                exit 1
            fi
        else
            show_header
            echo ""
            echo -e "  ${DIM}── Прокси и фикс${NC}"
            echo -e "  ${GREEN}[1]${NC} ${BOLD}Фикс ТСПУ (MEKO v6)${NC}"
            echo -e "  ${CYAN}[2]${NC} ${BOLD}Прокси и конфиги${NC}"
            echo -e "  ${CYAN}[3]${NC} ${BOLD}Базовая оптимизация${NC} ${DIM}(${opt_state})${NC}"
            echo -e "  ${DIM}── Диагностика и сеть${NC}"
            echo -e "  ${CYAN}[4]${NC} ${BOLD}Проверить домен (SNI/PQ)${NC}"
            echo -e "  ${CYAN}[5]${NC} ${BOLD}Проверить доступ к сайтам${NC}"
            echo -e "  ${CYAN}[6]${NC} ${BOLD}Дополнительно${NC}"
            echo -e "  ${DIM}── Управление${NC}"
            echo -e "  ${CYAN}[7]${NC} ${BOLD}Управление нодами${NC}"
            echo -e "  ${CYAN}[8]${NC} ${BOLD}Обновить MEKO Manager${NC}"
            echo -e "  ${RED}[9]${NC} ${RED}${BOLD}Удалить компоненты${NC}"
            echo -e "  ${DIM}[0] Выход${NC}"
            echo ""
            echo -en "  ${BOLD}Выбор (0 — выход):${NC} "
            { read -r choice </dev/tty; } 2>/dev/null || { echo; log_error "Нет доступа к терминалу для ввода. Выход."; exit 1; }
        fi

        case "$choice" in
        1) last_choice=1; fix_hub_menu ;;
        2) last_choice=2; open_proxy_menu ;;
        3) last_choice=3; optimization_menu ;;
        4)
            last_choice=4
            echo ""
            local _ssl_bin="openssl" _ssl_ver=""
            if declare -f meko_detect_tls_stack >/dev/null 2>&1; then
                meko_detect_tls_stack
                if meko_ver_ge "${MEKO_SSL_SYS:-}" "3.5"; then
                    _ssl_ver="$MEKO_SSL_SYS"
                elif [ -n "${MEKO_SSL_CUSTOM_BIN:-}" ]; then
                    _ssl_bin="$MEKO_SSL_CUSTOM_BIN"
                    _ssl_ver="$MEKO_SSL_CUSTOM"
                else
                    _ssl_ver="${MEKO_SSL_SYS:-}"
                fi
            else
                _ssl_ver=$(openssl version 2>/dev/null | awk '{print $2}')
            fi
            if [ -z "$_ssl_ver" ] || [ "$(printf '%s\n3.5\n' "$_ssl_ver" | sort -V | head -1)" != "3.5" ]; then
                echo -e "  ${YELLOW}[!]${NC} Для локальной PQ-проверки домена нужен бинарник OpenSSL 3.5+ (найден: ${_ssl_ver:-нет})."
                echo -e "  ${DIM}    Если OpenSSL 3.5 встроен в nginx — SelfSteal работает нормально; домен можно проверить через @Sni_checker_bot.${NC}"
                echo ""
                wait_key "Нажмите любую клавишу для возврата в меню..."
                continue
            fi
            CHECKER_SCRIPT="$INSTALL_DIR/proxy_checker.py"
            if [ -f "$CHECKER_SCRIPT" ]; then
                chmod +x "$CHECKER_SCRIPT"
                OPENSSL_BIN="$_ssl_bin" python3 "$CHECKER_SCRIPT" || true
            else
                log_error "Файл $CHECKER_SCRIPT не найден"
                wait_key "Нажмите любую клавишу для возврата в меню..."
            fi
            ;;
        5) last_choice=5; check_censor ;;
        6)
            last_choice=6
            echo ""
            if ensure_data_script "data/extra_menu.sh"; then
                run_menu_script "$INSTALL_DIR/data/extra_menu.sh"
            else
                wait_key "Нажмите любую клавишу для возврата в меню..."
            fi
            ;;
        7) last_choice=7; echo ""; install_node_manager ;;
        8) last_choice=8; echo ""; update_script ;;
        9) last_choice=9; remove_mekopr_menu ;;
        ""|__REFRESH__)
            continue
            ;;
        0|__BACK__|q|Q)
            _print_exit_hint
            exit 0
            ;;
        *)
            log_error "Неверный выбор"
            sleep 0.2
            ;;
        esac
    done
}

# ── Обновление скрипта ──────────────────────────────────────────
update_script() {
    echo ""
    if ! declare -f meko_sync_files >/dev/null 2>&1; then
        ensure_data_script "data/common.sh" && . "${INSTALL_DIR}/data/common.sh" || {
            log_error "Не удалось загрузить data/common.sh для обновления"
            return 1
        }
    fi
    if ! meko_sync_files "$INSTALL_DIR"; then
        [ "$MEKOPR_CLI" = true ] || wait_key "Нажмите любую клавишу для возврата в меню..."
        return 1
    fi
    ln -sf "${INSTALL_DIR}/main.sh" /usr/local/bin/mekopr 2>/dev/null || true
    ln -sf "${INSTALL_DIR}/main.sh" /usr/local/bin/meko 2>/dev/null || true
    log_success "MEKO Manager успешно обновлён!"
    if [ "$MEKOPR_CLI" != true ]; then
        echo ""
        wait_key "Нажмите любую клавишу для перезапуска меню..."
        exec bash "${INSTALL_DIR}/main.sh"
    fi
    return 0
}

# ── Установка/обновление Node Manager ──────────────────────────
install_node_manager() {
    local BASE_URL="https://raw.githubusercontent.com/Mekotofeuka/MTPROTO_FIX_By_MEKO/main"
    local MANIFEST_URL="$BASE_URL/remote_ctl/manifest.txt"
    local MANIFEST_FILE="/tmp/node_manager_manifest.txt"
    local NODE_DIR="$INSTALL_DIR/remote_ctl"
    local MANAGER_SCRIPT="$NODE_DIR/node_manager.sh"

    echo ""
    echo -e "  ${GREEN}[✓]${NC} Скачиваем манифест Node Manager..."
    if ! curl -fsSL "$MANIFEST_URL" -o "$MANIFEST_FILE"; then
        echo -e "  ${RED}[✗]${NC} Не удалось загрузить информацию о необходимых файлах"
        return 1
    fi

    echo -e "  ${BLUE}[i]${NC} Загрузка данных..."
    echo ""

    mkdir -p "$NODE_DIR"

    download_node_file() {
        local file="$1"
        local desc="$2"
        local url="$BASE_URL/remote_ctl/$file"
        local dest="$NODE_DIR/$file"
        local name
        name=$(basename "$file") || name=""
        local dir
        dir=$(dirname "$dest") || dir=""
        mkdir -p "$dir"

        local size
        size=$(curl -sI "$url" 2>/dev/null | grep -i "Content-Length" | awk '{print $2}' | tr -d '\r') || size=""
        local size_str="?"
        if [ -n "$size" ] && [ "$size" -gt 0 ] 2>/dev/null; then
            if [ "$size" -gt 1048576 ]; then
                local mb=$((size / 1048576))
                local remainder=$(((size % 1048576) / 104857))
                if [ "$remainder" -gt 0 ]; then
                    size_str="${mb}.${remainder} MB"
                else
                    size_str="${mb} MB"
                fi
            elif [ "$size" -gt 1024 ]; then
                size_str="$((size / 1024)) KB"
            else
                size_str="$size B"
            fi
        fi

        echo -e "  ${CYAN}⏳${NC}${BOLD} Загрузка ${GREEN}${BOLD}${name}${NC}${BOLD} (${desc})"

        if curl -fsSL "$url" -o "$dest" 2>/dev/null; then
            echo -e "  ${GREEN}${BOLD}✓${NC}${BOLD} Скачан успешно:${NC} ${GREEN}${BOLD}${name}${NC} (${size_str})"
            chmod +x "$dest" 2>/dev/null || true
            return 0
        else
            echo -e "  ${RED}✗${NC} ${RED}${name}${NC} — ошибка загрузки"
            return 1
        fi
    }

    echo -e "  ${BOLD}Чтение файлов из репозитория для загрузки и подготовка к установке...${NC}"
    echo ""

    FILES_TO_DOWNLOAD=()
    while IFS='|' read -r file_path description; do
        [[ "$file_path" =~ ^[[:space:]]*#.*$ ]] && continue
        [ -z "$file_path" ] && continue

        file_path="${file_path#"${file_path%%[![:space:]]*}"}"
        file_path="${file_path%"${file_path##*[![:space:]]}"}"
        description="${description#"${description%%[![:space:]]*}"}"
        description="${description%"${description##*[![:space:]]}"}"

        FILES_TO_DOWNLOAD+=("$file_path|$description")

    done < "$MANIFEST_FILE"

    echo -e "  ${BOLD}Файлы для загрузки (${#FILES_TO_DOWNLOAD[@]} шт.):${NC}"
    for entry in "${FILES_TO_DOWNLOAD[@]}"; do
        IFS='|' read -r file_path desc <<< "$entry"
        echo -e "    ${DIM}• ${file_path}${NC} (${desc})"
    done
    echo ""

    echo -e "  ${BOLD}Загрузка файлов...${NC}"
    echo ""

    for entry in "${FILES_TO_DOWNLOAD[@]}"; do
        IFS='|' read -r file_path description <<< "$entry"
        download_node_file "$file_path" "$description"
    done

    echo ""
    local failed=0
    for entry in "${FILES_TO_DOWNLOAD[@]}"; do
        IFS='|' read -r file_path description <<< "$entry"
        if [ ! -f "$NODE_DIR/$file_path" ]; then
            echo -e "  ${RED}[✗]${NC} Файл не найден: $file_path"
            failed=1
        fi
    done

    if [ $failed -eq 1 ]; then
        echo -e "  ${RED}[✗]${NC} Установка не удалась: некоторые файлы не загружены"
        echo -e "  ${YELLOW}Проверьте подключение к интернету и доступность репозитория.${NC}"
        echo -e "  ${YELLOW}Попробуйте установить позже.${NC}"
        rm -f "$MANIFEST_FILE"
        return 1
    fi

    echo -ne "  ${CYAN}[+]${NC} Установка прав выполнения... "
    chmod +x "$NODE_DIR/"*.sh 2>/dev/null || true
    chmod +x "$NODE_DIR/"*/*.sh 2>/dev/null || true
    echo -e "${GREEN}✓${NC}"

    # ── Создание команды mekomanager ────────────────────────────
    if [ -f "$MANAGER_SCRIPT" ]; then
        if [ ! -L /usr/local/bin/mekomanager ] || [ "$(readlink /usr/local/bin/mekomanager)" != "$MANAGER_SCRIPT" ]; then
            ln -sf "$MANAGER_SCRIPT" /usr/local/bin/mekomanager
            log_success "Создана команда mekomanager -> $MANAGER_SCRIPT (написав её в консоли вы можете открывать меню Node Manager )"
        else
            log_info "Команда mekomanager уже существует и указывает на правильный файл."
        fi
    else
        log_warning "Файл $MANAGER_SCRIPT не найден, команда mekomanager не создана."
    fi

    rm -f "$MANIFEST_FILE"

    echo -e "  ${GREEN}[✓]${NC} Node Manager успешно установлен в $NODE_DIR"
    echo ""

    if [ -f "$MANAGER_SCRIPT" ]; then
        echo -e "${NC}${BOLD}Для открытия Node Manager не через меню используйте команду: ${GREEN}${BOLD} mekomanager"
        echo -e ""
        wait_key "Нажмите любую клавишу для запуска Node Manager"
        exec bash "$MANAGER_SCRIPT"
    else
        log_error "Не удалось найти $MANAGER_SCRIPT после установки."
        wait_key "Нажмите любую клавишу для возврата в меню..."
    fi
}

# ── CLI: онлайн (Telemt / Mtproto.zig / MTG) ──────────────────
cli_online() {
    MEKOPR_CLI=true
    local found=0

    echo ""
    echo -e "  ${BOLD}${CYAN}Текущий онлайн${NC}"
    echo -e "  ${DIM}══════════════════════════════════════════${NC}"

    if is_telemt_installed; then
        local configs
        configs="$(detect_all_telemt_configs 2>/dev/null || true)"
        if [ -n "$configs" ]; then
            local _cfg
            while IFS= read -r _cfg; do
                [ -n "$_cfg" ] || continue
                local _port _online
                _port="$(get_port_from_config "$_cfg" 2>/dev/null || true)"
                _online="$(get_telemt_online_for_config "$_cfg" 2>/dev/null || true)"
                [[ "$_online" =~ ^[0-9]+$ ]] || _online="н/д"
                if [ -n "$_port" ]; then
                    echo -e "    ${BOLD}Telemt${NC} ${DIM}($_cfg, порт $_port)${NC}: ${CYAN}${_online}${NC} человек"
                else
                    echo -e "    ${BOLD}Telemt${NC} ${DIM}($_cfg)${NC}: ${CYAN}${_online}${NC} человек"
                fi
                found=1
            done <<< "$(printf '%s\n' "$configs" | tr ':' '\n')"
        fi
        if [ "$found" -eq 0 ]; then
            echo -e "    ${BOLD}Telemt${NC}: ${YELLOW}установлен, но конфиг не найден${NC}"
            found=1
        fi
    fi

    if is_mtprotozig_installed; then
        local _zig_online
        _zig_online="$(get_mtprotozig_online 2>/dev/null || echo 0)"
        [ -n "$_zig_online" ] || _zig_online=0
        echo -e "    ${BOLD}Mtproto.zig${NC}: ${CYAN}${_zig_online}${NC} человек"
        found=1
    fi

    if is_mtg_installed; then
        echo -e "    ${BOLD}MTG${NC}: ${DIM}установлен (счётчик онлайна движок не отдаёт)${NC}"
        found=1
    fi

    if is_mtdd_installed; then
        local _mtdd_online _mtdd_port
        _mtdd_online="$(get_mtdd_online 2>/dev/null || true)"
        _mtdd_port="$(get_mtdd_port 2>/dev/null || true)"
        [[ "$_mtdd_online" =~ ^[0-9]+$ ]] || _mtdd_online="н/д"
        if [ -n "$_mtdd_port" ]; then
            echo -e "    ${BOLD}mtdd${NC} ${DIM}(порт $_mtdd_port)${NC}: ${CYAN}${_mtdd_online}${NC} IP"
        else
            echo -e "    ${BOLD}mtdd${NC}: ${CYAN}${_mtdd_online}${NC} IP"
        fi
        found=1
    fi

    if [ "$found" -eq 0 ]; then
        echo -e "    ${YELLOW}Ни Telemt, ни Mtproto.zig, ни MTG, ни mtdd не установлены${NC}"
    fi
    echo ""
    return 0
}

# ── CLI: открыть конкретное меню ─────────────────────────────
# _cli_open <раздел> [аргументы…] — запускает меню из каталога установки
_cli_open() {
    MEKOPR_CLI=true
    local target="${1:-}"
    [ -n "$target" ] && shift

    local rel=""
    case "$target" in
        telemt)          rel="proxys/telemt1.sh" ;;
        proxy|proxies)   rel="proxys/proxymenu.sh" ;;
        zig|mtprotozig)  rel="proxys/mtprotozig1.sh" ;;
        mtg)             rel="proxys/mtgv2_1.sh" ;;
        mtdd)            rel="proxys/mtdd1.sh" ;;
        docker)          rel="proxys/telemt_in_docker1.sh" ;;
        panel)           rel="proxys/telemt_panel_amirotin.sh" ;;
        fix|rules)       rel="data/rules.sh" ;;
        geoip)           rel="data/rules.sh"; set -- -geoip "$@" ;;
        shaping)         rel="data/shaping.sh" ;;
        security|sec)    rel="data/security.sh" ;;
        backup)          rel="data/backup_panel.sh"; set -- --scope all "$@" ;;
        services)        rel="data/services_menu.sh" ;;
        extra)           rel="data/extra_menu.sh" ;;
        caddy)           rel="proxys/caddy_pq.sh" ;;
        vpn)             rel="install_vpn.sh" ;;
        nodes|node|manager) rel="remote_ctl/node_manager.sh" ;;
        *) log_error "Неизвестный раздел: $target"; _cli_usage; return 2 ;;
    esac

    local script="$INSTALL_DIR/$rel"
    ensure_data_script "$rel" || return 1
    run_menu_script "$script" "$@"
    return $?
}

# ── CLI: справка ──────────────────────────────────────────────
_cli_usage() {
    echo ""
    echo -e "  ${BOLD}MEKO Manager — командная строка${NC}"
    echo ""
    echo -e "  ${CYAN}mekopr${NC}                             открыть главное меню"
    echo -e "  ${CYAN}mekopr online${NC}                      текущий онлайн (Telemt / Mtproto.zig / MTG / mtdd)"
    echo -e "  ${CYAN}mekopr status${NC}                      краткий статус системы"
    echo ""
    echo -e "  ${BOLD}Открыть раздел напрямую:${NC}"
    echo -e "  ${CYAN}mekopr telemt${NC}                      меню Telemt"
    echo -e "  ${CYAN}mekopr proxy${NC}                       меню прокси и конфигов"
    echo -e "  ${CYAN}mekopr zig | mtg | docker | panel${NC}  меню Mtproto.zig / MTG / Telemt в Docker / панель"
    echo -e "  ${CYAN}mekopr mtdd${NC}                        меню mtdd (MTProto / FakeTLS)"
    echo -e "  ${CYAN}mekopr fix${NC}                         меню установки/удаления MTProto FIX"
    echo -e "  ${CYAN}mekopr geoip${NC}                       меню GEOIP-обхода SYN-лимита"
    echo -e "  ${CYAN}mekopr nodes${NC}                       меню управления нодами"
    echo -e "  ${CYAN}mekopr security${NC}                    меню безопасности (TLS-отпечатки, блокировка)"
    echo -e "  ${CYAN}mekopr shaping${NC}                     меню ограничения скорости"
    echo -e "  ${CYAN}mekopr backup${NC}                      меню бэкапа и восстановления"
    echo -e "  ${CYAN}mekopr services${NC}                    Cloudflare WARP / AdGuard Home"
    echo -e "  ${CYAN}mekopr caddy${NC}                       Caddy как PQ-заглушка"
    echo -e "  ${CYAN}mekopr extra${NC}                       меню «Дополнительно»"
    echo ""
    echo -e "  ${BOLD}Установка и удаление:${NC}"
    echo -e "  ${CYAN}mekopr install${NC} [флаги install.sh]  полная установка/обновление MEKO Manager"
    echo -e "  ${CYAN}mekopr remove [область] -y${NC}         удаление без вопросов (по умолчанию: fix)"
    echo -e "  ${CYAN}mekopr update${NC}                      обновить скрипт с GitHub"
    echo -e "  ${CYAN}mekopr help${NC}                        эта справка"
    echo ""
    echo -e "  ${DIM}Области удаления (любая комбинация компонентов):${NC}"
    echo -e "    ${BOLD}meko${NC}        — только файлы менеджера и сам скрипт"
    echo -e "    ${BOLD}fix-only${NC}    — только фиксы (SYN-фикс, nftables, GEOIP, Zapret2, шейпинг)"
    echo -e "    ${BOLD}telemt${NC}      — только Telemt (служба/контейнер, конфиг, образы)"
    echo -e "    ${BOLD}mtdd${NC}        — только mtdd (служба, бинарник, конфиг)"
    echo -e "    ${BOLD}fix${NC}         — менеджер + фиксы"
    echo -e "    ${BOLD}meko-telemt${NC}  — менеджер + Telemt"
    echo -e "    ${BOLD}fix-telemt${NC}   — фиксы + Telemt"
    echo -e "    ${BOLD}all${NC}         — всё: менеджер + фиксы + Telemt + mtdd"
    echo ""
    echo -e "  ${DIM}Примеры:${NC}"
    echo -e "    mekopr online"
    echo -e "    mekopr telemt"
    echo -e "    mekopr install -fix -fix-type v3 -port 8443"
    echo -e "    mekopr install -telemt -domain my.domain -port 443"
    echo -e "    mekopr remove all -y"
    echo ""
}

# ── CLI: полная установка/обновление ─────────────────────────
cli_install() {
    MEKOPR_CLI=true
    local tmp rc
    tmp="$(mktemp /tmp/mekopr-install.XXXXXX.sh 2>/dev/null)" || { log_error "Не удалось создать временный файл"; return 1; }
    log_info "Скачиваю установщик MEKO Manager..."
    if ! curl -fsSL --max-time 90 "$EXTRA_BASE_URL/install.sh" -o "$tmp" || [ ! -s "$tmp" ]; then
        rm -f "$tmp" 2>/dev/null || true
        log_error "Не удалось скачать $EXTRA_BASE_URL/install.sh"
        return 1
    fi
    log_info "Запускаю установку MEKO Manager..."
    echo ""
    rc=0
    bash "$tmp" "$@" || rc=$?
    rm -f "$tmp" 2>/dev/null || true
    if [ "$rc" -eq 0 ]; then
        echo ""
        log_success "Установка MEKO Manager завершена."
    else
        echo ""
        log_error "Установка MEKO Manager завершилась с кодом $rc"
    fi
    return "$rc"
}

# ── CLI: удаление ─────────────────────────────────────────────
cli_remove() {
    MEKOPR_CLI=true
    local scope="" assume_yes=false
    while [ $# -gt 0 ]; do
        case "$1" in
            meko|fix|all|fix-only|telemt|mtdd|meko-telemt|fix-telemt) scope="$1" ;;
            -y|--yes) assume_yes=true ;;
            -h|--help) _cli_usage; return 0 ;;
            *) log_error "Неизвестный аргумент: $1"; _cli_usage; return 2 ;;
        esac
        shift
    done
    [ -n "$scope" ] || scope="fix"
    if [ "$assume_yes" != true ]; then
        log_error "Для удаления из командной строки требуется подтверждение -y (--yes)"
        echo -e "  Например: ${BOLD}mekopr --remove $scope -y${NC}"
        return 2
    fi
    MEKOPR_ASSUME_YES=true
    remove_mekopr "$scope"
}

# ── CLI: краткий статус ───────────────────────────────────────
cli_status() {
    MEKOPR_CLI=true
    show_header
    return 0
}

# ── Запуск ────────────────────────────────────────────────────
if [ $# -gt 0 ]; then
    case "$1" in
        --install|-i|install)
            shift
            cli_install "$@"
            exit $?
            ;;
        --remove|--uninstall|-r|remove|uninstall)
            shift
            cli_remove "$@"
            exit $?
            ;;
        --update|-u|update)
            update_script
            exit $?
            ;;
        online|--online)
            cli_online
            exit $?
            ;;
        --status|-s|status)
            cli_status
            exit $?
            ;;
        --help|-h|help)
            _cli_usage
            exit 0
            ;;
        --menu|-m|menu)
            shift
            main_menu "$@"
            exit $?
            ;;
        telemt|proxy|proxies|zig|mtprotozig|mtg|mtdd|docker|panel|fix|rules|geoip|shaping|security|sec|backup|services|extra|caddy|vpn|nodes|node|manager)
            _cli_open "$@"
            exit $?
            ;;
        *)
            log_error "Неизвестная команда: $1"
            _cli_usage
            exit 2
            ;;
    esac
else
    main_menu "$@"
fi
