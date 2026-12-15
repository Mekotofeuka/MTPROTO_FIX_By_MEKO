#!/bin/bash
# data/common.sh — единое ядро MEKO Manager (UI, кросс-ОС загрузка архивом, автодетект прокси)
[ -n "${_MEKO_COMMON_LOADED:-}" ] && return 0
_MEKO_COMMON_LOADED=1

MEKO_VERSION="${MEKO_VERSION:-2.3}"
INSTALL_DIR="${INSTALL_DIR:-/opt/mtpr-simple}"
MEKO_REPO="${MEKO_REPO:-Mekotofeuka/MTPROTO_FIX_By_MEKO}"
MEKO_BRANCH="${MEKO_BRANCH:-main}"
BASE_URL="${BASE_URL:-https://raw.githubusercontent.com/${MEKO_REPO}/${MEKO_BRANCH}}"

# ── Цвета (только когда stdout — терминал и не запрещены NO_COLOR / TERM=dumb) ──
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != "dumb" ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[0;33m'
    BLUE='\033[0;34m'
    CYAN='\033[0;36m'
    GRAY='\033[0;90m'
    BOLD='\033[1m'
    DIM='\033[2m'
    NC='\033[0m'
else
    RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; GRAY=''; BOLD=''; DIM=''; NC=''
fi
export RED GREEN YELLOW BLUE CYAN GRAY BOLD DIM NC

# ── Логи ─────────────────────────────────────────────────────
log_info()    { echo -e "  ${BLUE}[i]${NC} $1"; }
log_success() { echo -e "  ${GREEN}[✓]${NC} $1"; }
log_warning() { echo -e "  ${YELLOW}[!]${NC} $1"; }
log_error()   { echo -e "  ${RED}[✗]${NC} $1" >&2; }

# ── TTY и UI-примитивы ───────────────────────────────────────
meko_has_tty() {
    { : </dev/tty; } 2>/dev/null
}

meko_clear() {
    [ -t 1 ] && [ "${TERM:-}" != "dumb" ] || return 0
    printf '\033[2J\033[3J\033[H'
}

meko_term_cols() {
    local c=""
    if command -v tput >/dev/null 2>&1; then
        c=$(tput cols 2>/dev/null || true)
    fi
    if ! [[ "$c" =~ ^[0-9]+$ ]] && meko_has_tty; then
        c=$(stty size </dev/tty 2>/dev/null | awk '{print $2}' || true)
    fi
    if ! [[ "$c" =~ ^[0-9]+$ ]] || [ "$c" -lt 20 ]; then
        c="${COLUMNS:-80}"
    fi
    [[ "$c" =~ ^[0-9]+$ ]] || c=80
    printf '%s' "$c"
}

meko_term_rows() {
    local r=""
    if command -v tput >/dev/null 2>&1; then
        r=$(tput lines 2>/dev/null || true)
    fi
    if ! [[ "$r" =~ ^[0-9]+$ ]] && meko_has_tty; then
        r=$(stty size </dev/tty 2>/dev/null | awk '{print $1}' || true)
    fi
    if ! [[ "$r" =~ ^[0-9]+$ ]] || [ "$r" -lt 10 ]; then
        r="${LINES:-24}"
    fi
    [[ "$r" =~ ^[0-9]+$ ]] || r=24
    printf '%s' "$r"
}

meko_hr() {
    local cols w line="" max_w=44
    cols=$(meko_term_cols)
    [ "$cols" -ge 74 ] && max_w=64
    w=$(( cols - 4 ))
    [ "$w" -gt "$max_w" ] && w=$max_w
    [ "$w" -lt 24 ] && w=24
    printf -v line '%*s' "$w" ''
    printf '  %b%s%b\n' "${DIM}" "${line// /─}" "${NC}"
}

meko_header() {
    local title="$1" subtitle="${2:-}"
    echo ""
    echo -e "  ${CYAN}${BOLD}${title}${NC}"
    [ -n "$subtitle" ] && echo -e "  ${DIM}${subtitle}${NC}"
    meko_hr
}

meko_section() {
    echo -e "  ${DIM}── $1${NC}"
}

_meko_clip() {
    local s="$1" max="$2"
    [ "$max" -lt 8 ] && max=8
    if [ "${#s}" -gt "$max" ]; then
        printf '%s…' "${s:0:$((max - 1))}"
    else
        printf '%s' "$s"
    fi
}

# Гибридный TUI-выбор: стрелки ↑/↓ (j/k) + Enter/→ + ←/0/q назад + прямой ввод цифр.
# Использование: meko_menu <out_var> <header_text> <back_word> <init_key> <items...>
# Формат item: "---Секция" ИЛИ "key|label|hint|color" (color: "" | green | red | yellow | dim)
meko_menu() {
    local __mm_out="$1" __mm_hdr="$2" __mm_back="${3:-назад}" __mm_init="${4:-}"
    shift 4

    local -a __mm_raw=("$@")
    local -a __mm_keys=() __mm_labels=() __mm_hints=() __mm_colors=() __mm_sel_idx=()
    local __mm_i=0 __mm_item __mm_k __mm_l __mm_h __mm_c __mm_sel=0

    for __mm_item in "${__mm_raw[@]}"; do
        if [[ "$__mm_item" == ---* ]]; then
            __mm_keys+=("__SEC__")
            __mm_labels+=("${__mm_item#---}")
            __mm_hints+=("")
            __mm_colors+=("")
        else
            IFS='|' read -r __mm_k __mm_l __mm_h __mm_c <<< "$__mm_item"
            __mm_keys+=("$__mm_k")
            __mm_labels+=("$__mm_l")
            __mm_hints+=("${__mm_h:-}")
            __mm_colors+=("${__mm_c:-}")
            __mm_sel_idx+=("$__mm_i")
            if [ -n "$__mm_init" ] && [ "$__mm_k" = "$__mm_init" ]; then
                __mm_sel=$(( ${#__mm_sel_idx[@]} - 1 ))
            fi
        fi
        __mm_i=$(( __mm_i + 1 ))
    done

    local __mm_nsel=${#__mm_sel_idx[@]}
    if [ "$__mm_nsel" -eq 0 ]; then
        printf -v "$__mm_out" '%s' ""
        return 1
    fi

    if ! meko_has_tty || [ ! -t 1 ] || [ "${TERM:-}" = "dumb" ]; then
        [ -n "$__mm_hdr" ] && printf '%b\n' "$__mm_hdr"
        for (( __mm_i=0; __mm_i<${#__mm_keys[@]}; __mm_i++ )); do
            if [ "${__mm_keys[$__mm_i]}" = "__SEC__" ]; then
                echo ""
                echo -e "  ${DIM}── ${__mm_labels[$__mm_i]}${NC}"
            elif [ -n "${__mm_hints[$__mm_i]}" ]; then
                echo -e "  [${__mm_keys[$__mm_i]}] ${__mm_labels[$__mm_i]} — ${__mm_hints[$__mm_i]}"
            else
                echo -e "  [${__mm_keys[$__mm_i]}] ${__mm_labels[$__mm_i]}"
            fi
        done
        echo ""
        local __mm_fb=""
        if ! meko_read __mm_fb "  Выбор (0 — ${__mm_back}): "; then
            printf -v "$__mm_out" '%s' ""
            return 1
        fi
        __mm_fb=$(meko_trim "$__mm_fb")
        printf -v "$__mm_out" '%s' "$__mm_fb"
        return 0
    fi

    local __mm_cols __mm_rows __mm_mlbl __mm_mhint __mm_crow __mm_chint __mm_key __mm_k2 __mm_k3 __mm_ch __mm_cand __mm_match __mm_multi __mm_line __mm_hl __mm_lshow __mm_tcol __mm_xcol __mm_wide __mm_colw __mm_item_w __mm_pad_n __mm_pad __mm_hmax __mm_hshow __mm_cur_clipped
    local -a __mm_hdr_lines=()
    if [ -n "$__mm_hdr" ]; then
        while IFS= read -r __mm_line; do
            # Пропускаем ведущую пустую строку шапки, чтобы не тратить высоту экрана
            [ ${#__mm_hdr_lines[@]} -eq 0 ] && [ -z "$__mm_line" ] && continue
            __mm_hdr_lines+=("$__mm_line")
        done <<< "$__mm_hdr"
    fi
    local __mm_voff=0 __mm_hdr_n __mm_hdr_max __mm_foot_n __mm_avail __mm_total __mm_vstart __mm_vend __mm_scr_hint

    # Alternate screen buffer: 0 мусора в scrollback даже при открытой клавиатуре телефона
    printf '\033[?1049h\033[2J\033[H\033[?25l'
    trap 'printf "\033[?25h\033[?1049l"; trap - RETURN INT TERM' RETURN
    trap 'printf "\033[?25h\033[?1049l"; trap - RETURN INT TERM; return 130' INT TERM

    while true; do
        __mm_cols=$(meko_term_cols)
        __mm_rows=$(meko_term_rows)
        __mm_wide=0
        [ "$__mm_cols" -ge 74 ] && __mm_wide=1

        if [ "$__mm_wide" -eq 1 ]; then
            __mm_mlbl=32
            __mm_colw=0
            for __mm_i in "${__mm_sel_idx[@]}"; do
                __mm_lshow=$(_meko_clip "${__mm_labels[$__mm_i]}" "$__mm_mlbl")
                __mm_item_w=$(( 5 + ${#__mm_keys[$__mm_i]} + ${#__mm_lshow} + 1 ))
                [ "$__mm_item_w" -gt "$__mm_colw" ] && __mm_colw=$__mm_item_w
            done
            __mm_hmax=$(( __mm_cols - 2 - __mm_colw - 4 ))
            [ "$__mm_hmax" -lt 16 ] && __mm_wide=0
        fi
        if [ "$__mm_wide" -eq 0 ]; then
            __mm_mlbl=$(( __mm_cols - 10 ))
            [ "$__mm_mlbl" -lt 18 ] && __mm_mlbl=18
        fi
        __mm_mhint=$(( __mm_cols - 5 ))
        [ "$__mm_mhint" -lt 18 ] && __mm_mhint=18

        __mm_crow=${__mm_sel_idx[$__mm_sel]}
        __mm_total=${#__mm_keys[@]}
        __mm_hdr_n=${#__mm_hdr_lines[@]}
        __mm_foot_n=3

        # Ограничиваем шапку, если окно очень низкое (например, открыта клавиатура телефона)
        __mm_hdr_max=$(( __mm_rows - __mm_foot_n - 6 ))
        [ "$__mm_hdr_max" -lt 2 ] && __mm_hdr_max=2
        [ "$__mm_hdr_n" -gt "$__mm_hdr_max" ] && __mm_hdr_n=$__mm_hdr_max

        __mm_avail=$(( __mm_rows - __mm_hdr_n - __mm_foot_n - 1 ))
        [ "$__mm_avail" -lt 3 ] && __mm_avail=3

        if [ "$__mm_total" -le "$__mm_avail" ]; then
            __mm_vstart=0
            __mm_vend=$(( __mm_total - 1 ))
            __mm_voff=0
        else
            if [ "$__mm_crow" -lt "$__mm_voff" ]; then
                __mm_voff=$__mm_crow
                [ "$__mm_voff" -gt 0 ] && [ "${__mm_keys[$((__mm_voff - 1))]}" = "__SEC__" ] && __mm_voff=$(( __mm_voff - 1 ))
            elif [ "$__mm_crow" -ge $(( __mm_voff + __mm_avail )) ]; then
                __mm_voff=$(( __mm_crow - __mm_avail + 1 ))
            fi
            [ "$__mm_voff" -lt 0 ] && __mm_voff=0
            if [ $(( __mm_voff + __mm_avail )) -gt "$__mm_total" ]; then
                __mm_voff=$(( __mm_total - __mm_avail ))
            fi
            __mm_vstart=$__mm_voff
            __mm_vend=$(( __mm_voff + __mm_avail - 1 ))
        fi

        printf '\033[H'
        for (( __mm_i=0; __mm_i<__mm_hdr_n; __mm_i++ )); do
            printf '%b\033[K\n' "${__mm_hdr_lines[$__mm_i]}"
        done
        if [ "$__mm_hdr_n" -gt 0 ]; then
            printf '\033[K\n'
        fi

        __mm_cur_clipped=0
        for (( __mm_i=__mm_vstart; __mm_i<=__mm_vend; __mm_i++ )); do
            if [ "${__mm_keys[$__mm_i]}" = "__SEC__" ]; then
                printf '  %b── %s%b\033[K\n' "${DIM}" "$(_meko_clip "${__mm_labels[$__mm_i]}" $((__mm_cols - 6)))" "${NC}"
                continue
            fi
            __mm_tcol="${CYAN}"
            __mm_xcol="${BOLD}"
            __mm_hl="${CYAN}${BOLD}\033[7m"
            __mm_lshow=$(_meko_clip "${__mm_labels[$__mm_i]}" "$__mm_mlbl")
            case "${__mm_colors[$__mm_i]}" in
                green)  __mm_tcol="${GREEN}";  __mm_hl="${GREEN}${BOLD}\033[7m" ;;
                red)    __mm_tcol="${RED}";    __mm_xcol="${RED}${BOLD}"; __mm_hl="${RED}${BOLD}\033[7m" ;;
                yellow) __mm_tcol="${YELLOW}"; __mm_hl="${YELLOW}${BOLD}\033[7m" ;;
                dim)    __mm_tcol="${DIM}";    __mm_xcol="${DIM}"; __mm_hl="${GRAY}${BOLD}\033[7m" ;;
            esac
            [ -z "${CYAN}" ] && __mm_hl=""

            if [ "$__mm_wide" -eq 1 ]; then
                __mm_item_w=$(( 5 + ${#__mm_keys[$__mm_i]} + ${#__mm_lshow} + 1 ))
                __mm_pad_n=$(( __mm_colw - __mm_item_w + 2 ))
                [ "$__mm_pad_n" -lt 2 ] && __mm_pad_n=2
                printf -v __mm_pad '%*s' "$__mm_pad_n" ''
                __mm_hshow=""
                if [ -n "${__mm_hints[$__mm_i]}" ]; then
                    __mm_hshow=$(_meko_clip "${__mm_hints[$__mm_i]}" "$__mm_hmax")
                    if [ "$__mm_i" -eq "$__mm_crow" ] && [ "${#__mm_hints[$__mm_i]}" -gt "$__mm_hmax" ]; then
                        __mm_cur_clipped=1
                    fi
                fi
                if [ "$__mm_i" -eq "$__mm_crow" ]; then
                    if [ -n "$__mm_hshow" ]; then
                        printf '  %b▸ [%s] %s %b%s%b%s%b\033[K\n' "$__mm_hl" "${__mm_keys[$__mm_i]}" "$__mm_lshow" "${NC}" "$__mm_pad" "${DIM}" "$__mm_hshow" "${NC}"
                    else
                        printf '  %b▸ [%s] %s %b\033[K\n' "$__mm_hl" "${__mm_keys[$__mm_i]}" "$__mm_lshow" "${NC}"
                    fi
                else
                    if [ -n "$__mm_hshow" ]; then
                        printf '    %b[%s]%b %b%s%b %s%b%s%b\033[K\n' "$__mm_tcol" "${__mm_keys[$__mm_i]}" "${NC}" "$__mm_xcol" "$__mm_lshow" "${NC}" "$__mm_pad" "${DIM}" "$__mm_hshow" "${NC}"
                    else
                        printf '    %b[%s]%b %b%s%b\033[K\n' "$__mm_tcol" "${__mm_keys[$__mm_i]}" "${NC}" "$__mm_xcol" "$__mm_lshow" "${NC}"
                    fi
                fi
            else
                if [ "$__mm_i" -eq "$__mm_crow" ]; then
                    printf '  %b▸ [%s] %s %b\033[K\n' "$__mm_hl" "${__mm_keys[$__mm_i]}" "$__mm_lshow" "${NC}"
                else
                    printf '    %b[%s]%b %b%s%b\033[K\n' "$__mm_tcol" "${__mm_keys[$__mm_i]}" "${NC}" "$__mm_xcol" "$__mm_lshow" "${NC}"
                fi
            fi
        done

        printf '\033[K\n'
        __mm_chint="${__mm_hints[$__mm_crow]}"
        if [ "$__mm_wide" -eq 0 ] || [ "$__mm_cur_clipped" -eq 1 ]; then
            if [ -n "$__mm_chint" ]; then
                printf '  %b↳ %s%b\033[K\n' "${DIM}" "$(_meko_clip "$__mm_chint" "$__mm_mhint")" "${NC}"
            else
                printf '\033[K\n'
            fi
        fi
        __mm_scr_hint=""
        if [ "$__mm_total" -gt "$__mm_avail" ]; then
            __mm_scr_hint=" ($((__mm_sel + 1))/${__mm_nsel})"
        fi
        if [ "$__mm_cols" -lt 48 ]; then
            printf '  %b↑↓ · Enter/→ · 0/← %s%s%b\033[K\033[J' "${GRAY}" "$__mm_back" "$__mm_scr_hint" "${NC}"
        else
            printf '  %b↑↓ выбор · Enter/→ открыть · 0/← %s · r обновить%s%b\033[K\033[J' "${GRAY}" "$__mm_back" "$__mm_scr_hint" "${NC}"
        fi

        __mm_key=""
        if ! IFS= read -rsn1 __mm_key </dev/tty 2>/dev/null; then
            printf '\033[?25h\033[?1049l'
            printf -v "$__mm_out" '%s' ""
            return 1
        fi

        case "$__mm_key" in
            "")
                printf '\033[?25h\033[?1049l'
                printf -v "$__mm_out" '%s' "${__mm_keys[$__mm_crow]}"
                return 0
                ;;
            $'\x1b')
                __mm_k2=""
                if IFS= read -rsn1 -t 0.05 __mm_k2 </dev/tty 2>/dev/null; then
                    if [ "$__mm_k2" = "[" ] || [ "$__mm_k2" = "O" ]; then
                        __mm_k3=""
                        IFS= read -rsn1 -t 0.05 __mm_k3 </dev/tty 2>/dev/null || true
                        case "$__mm_k3" in
                            A) __mm_sel=$(( (__mm_sel - 1 + __mm_nsel) % __mm_nsel )) ;;
                            B) __mm_sel=$(( (__mm_sel + 1) % __mm_nsel )) ;;
                            C)
                                printf '\033[?25h\033[?1049l'
                                printf -v "$__mm_out" '%s' "${__mm_keys[$__mm_crow]}"
                                return 0
                                ;;
                            D)
                                printf '\033[?25h\033[?1049l'
                                printf -v "$__mm_out" '%s' "__BACK__"
                                return 0
                                ;;
                            H) __mm_sel=0 ;;
                            F) __mm_sel=$(( __mm_nsel - 1 )) ;;
                        esac
                    fi
                else
                    printf '\033[?25h\033[?1049l'
                    printf -v "$__mm_out" '%s' "__BACK__"
                    return 0
                fi
                ;;
            k|K) __mm_sel=$(( (__mm_sel - 1 + __mm_nsel) % __mm_nsel )) ;;
            j|J) __mm_sel=$(( (__mm_sel + 1) % __mm_nsel )) ;;
            *)
                __mm_cand="$__mm_key"
                __mm_multi=0
                for __mm_i in "${__mm_sel_idx[@]}"; do
                    if [ "${#__mm_keys[$__mm_i]}" -gt 1 ] && [[ "${__mm_keys[$__mm_i]}" == "${__mm_cand}"* ]]; then
                        __mm_multi=1
                        break
                    fi
                done
                if [ "$__mm_multi" -eq 1 ]; then
                    __mm_ch=""
                    if IFS= read -rsn1 -t 0.25 __mm_ch </dev/tty 2>/dev/null; then
                        if [[ "$__mm_ch" =~ ^[0-9a-zA-Z]$ ]]; then
                            __mm_cand="${__mm_cand}${__mm_ch}"
                        fi
                    fi
                fi
                __mm_match=""
                for __mm_i in "${__mm_sel_idx[@]}"; do
                    if [ "${__mm_keys[$__mm_i]}" = "$__mm_cand" ] || [ "${__mm_keys[$__mm_i],,}" = "${__mm_cand,,}" ]; then
                        __mm_match="${__mm_keys[$__mm_i]}"
                        break
                    fi
                done
                if [ -n "$__mm_match" ]; then
                    printf '\033[?25h\033[?1049l'
                    printf -v "$__mm_out" '%s' "$__mm_match"
                    return 0
                fi
                case "$__mm_key" in
                    r|R)
                        printf '\033[?25h\033[?1049l'
                        printf -v "$__mm_out" '%s' "__REFRESH__"
                        return 0
                        ;;
                    q|Q|0)
                        printf '\033[?25h\033[?1049l'
                        printf -v "$__mm_out" '%s' "__BACK__"
                        return 0
                        ;;
                esac
                ;;
        esac
    done
}

meko_trim() {
    local v="$1"
    v="${v#"${v%%[![:space:]]*}"}"
    v="${v%"${v##*[![:space:]]}"}"
    printf '%s' "$v"
}

meko_read() {
    local __mr_var="$1" __mr_prompt="${2:-}" __mr_val=""
    [ -n "$__mr_prompt" ] && echo -en "$__mr_prompt" >&2
    if ! meko_has_tty; then
        printf -v "$__mr_var" '%s' ""
        return 1
    fi
    if ! { IFS= read -r __mr_val </dev/tty; } 2>/dev/null; then
        echo "" >&2
        printf -v "$__mr_var" '%s' ""
        return 1
    fi
    printf -v "$__mr_var" '%s' "$__mr_val"
    return 0
}

meko_pause() {
    meko_has_tty || return 0
    echo -e "  ${GRAY}${1:-Нажмите любую клавишу для продолжения...}${NC}"
    { read -rsn1 </dev/tty; } 2>/dev/null || true
    IFS= read -r -t 0.05 _ </dev/tty 2>/dev/null || true
}

meko_confirm() {
    local prompt="$1" def="${2:-n}" ans=""
    if ! meko_read ans "$prompt"; then
        [ "$def" = "y" ] && return 0 || return 1
    fi
    ans=$(meko_trim "$ans")
    [ -z "$ans" ] && ans="$def"
    case "$ans" in
        y|Y|yes|YES|д|Д|да|ДА) return 0 ;;
        *) return 1 ;;
    esac
}

# ── Кросс-ОС утилиты ─────────────────────────────────────────
meko_dnf_elrepo_opt() {
    # elrepo виснет на металлинке в Alma/Rocky; на Fedora elrepo нет и флаг валит dnf.
    [ -f /etc/yum.repos.d/elrepo.repo ] && printf '%s' "--disablerepo=elrepo"
}

meko_ensure_base_deps() {
    local missing=() cmd elrepo_opt
    command -v curl >/dev/null 2>&1 || missing+=(curl)
    command -v tar  >/dev/null 2>&1 || missing+=(tar)
    command -v gzip >/dev/null 2>&1 || missing+=(gzip)
    [ ${#missing[@]} -eq 0 ] && return 0

    elrepo_opt=$(meko_dnf_elrepo_opt)
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -qq >/dev/null 2>&1 || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}" ca-certificates >/dev/null 2>&1 || true
    elif command -v dnf >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        dnf install -y -q --setopt=timeout=15 --setopt=retries=1 $elrepo_opt "${missing[@]}" ca-certificates >/dev/null 2>&1 || true
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q "${missing[@]}" ca-certificates >/dev/null 2>&1 || true
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache "${missing[@]}" ca-certificates bash >/dev/null 2>&1 || true
    fi

    for cmd in curl; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            log_error "Не удалось установить $cmd — установите вручную и повторите"
            return 1
        fi
    done
    return 0
}

meko_is_valid_host() {
    [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$ ]]
}

meko_is_valid_port() {
    [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

# ── Загрузка и синхронизация файлов (1 архив + фолбэк на манифест) ──
_meko_wait_one() {
    if (( BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 3) )); then
        wait -n || true
    else
        local pid
        pid=$(jobs -rp | head -1)
        [ -n "$pid" ] && wait "$pid" || true
    fi
    return 0
}

_meko_apply_staged_tree() {
    local src_root="$1" target_dir="$2" skip_name="${3:-}"
    local manifest="${src_root}/data/manifest.txt"
    [ -s "$manifest" ] || { log_error "В пакете отсутствует data/manifest.txt"; return 1; }

    local files=() file_path desc fname
    while IFS='|' read -r file_path desc; do
        file_path=$(meko_trim "$file_path")
        [[ -z "$file_path" || "$file_path" == \#* ]] && continue
        [[ "$file_path" == /* || "$file_path" == *..* ]] && { log_error "Небезопасный путь в манифесте: $file_path"; return 1; }
        fname=$(basename "$file_path")
        [ -n "$skip_name" ] && [ "$fname" = "$skip_name" ] && continue
        [ -f "${src_root}/${file_path}" ] || { log_error "В пакете нет файла: ${file_path}"; return 1; }
        if [[ "$file_path" == *.sh ]]; then
            if ! bash -n "${src_root}/${file_path}" 2>/dev/null; then
                log_error "Синтаксическая ошибка в ${file_path} — установка отменена"
                return 1
            fi
        fi
        files+=("$file_path")
    done < "$manifest"

    [ ${#files[@]} -gt 0 ] || { log_error "Манифест пуст"; return 1; }

    mkdir -p "$target_dir" "$target_dir/data" "$target_dir/proxys"
    cp -f "$manifest" "${target_dir}/data/manifest.txt" 2>/dev/null || true

    local f dest tmp_dest
    for f in "${files[@]}"; do
        dest="${target_dir}/${f}"
        mkdir -p "$(dirname "$dest")"
        tmp_dest="${dest}.new.$$"
        cp -f "${src_root}/${f}" "$tmp_dest" || { rm -f "$tmp_dest"; return 1; }
        mv -f "$tmp_dest" "$dest" || { rm -f "$tmp_dest"; return 1; }
    done

    chmod +x "${target_dir}/main.sh" 2>/dev/null || true
    chmod +x "${target_dir}"/install*.sh 2>/dev/null || true
    chmod +x "${target_dir}"/proxys/*.sh 2>/dev/null || true
    chmod +x "${target_dir}"/data/*.sh 2>/dev/null || true
    chmod +x "${target_dir}"/*.py 2>/dev/null || true
    return 0
}

_meko_sync_via_archive() {
    local target_dir="$1" skip_name="${2:-}"
    command -v tar >/dev/null 2>&1 && command -v gzip >/dev/null 2>&1 || return 1

    local stage archive url root_dir
    stage=$(mktemp -d /tmp/meko-stage.XXXXXX 2>/dev/null) || return 1
    archive="${stage}/repo.tar.gz"
    url="https://codeload.github.com/${MEKO_REPO}/tar.gz/refs/heads/${MEKO_BRANCH}"

    if ! curl -fsSL --retry 2 --connect-timeout 10 --max-time 60 "$url" -o "$archive" 2>/dev/null; then
        rm -rf "$stage"
        return 1
    fi
    if [ ! -s "$archive" ]; then
        rm -rf "$stage"
        return 1
    fi

    local paths
    paths=$(tar -tzf "$archive" 2>/dev/null) || { rm -rf "$stage"; return 1; }
    if printf '%s\n' "$paths" | grep -qE '(^|/)\.\.(/|$)|^/'; then
        log_error "Архив содержит небезопасные пути"
        rm -rf "$stage"
        return 2
    fi

    mkdir -p "${stage}/src"
    if ! tar -xzf "$archive" -C "${stage}/src" 2>/dev/null; then
        rm -rf "$stage"
        return 1
    fi

    root_dir=$(find "${stage}/src" -mindepth 1 -maxdepth 1 -type d | head -1)
    if [ -z "$root_dir" ] || [ ! -f "${root_dir}/main.sh" ]; then
        rm -rf "$stage"
        return 1
    fi

    local rc=0
    _meko_apply_staged_tree "$root_dir" "$target_dir" "$skip_name" || rc=$?
    rm -rf "$stage"
    return "$rc"
}

_meko_sync_via_manifest() {
    local target_dir="$1" skip_name="${2:-}"
    local stage manifest
    stage=$(mktemp -d /tmp/meko-manifest.XXXXXX 2>/dev/null) || return 1
    manifest="${stage}/data/manifest.txt"
    mkdir -p "${stage}/data" "${stage}/proxys"

    if ! curl -fsSL --connect-timeout 10 --max-time 60 "${BASE_URL}/data/manifest.txt" -o "$manifest" 2>/dev/null; then
        rm -rf "$stage"
        return 1
    fi

    local files=() file_path desc fname
    while IFS='|' read -r file_path desc; do
        file_path=$(meko_trim "$file_path")
        [[ -z "$file_path" || "$file_path" == \#* ]] && continue
        fname=$(basename "$file_path")
        [ -n "$skip_name" ] && [ "$fname" = "$skip_name" ] && continue
        files+=("$file_path")
    done < "$manifest"

    local f
    for f in "${files[@]}"; do
        (
            mkdir -p "$(dirname "${stage}/${f}")"
            curl -fsSL --retry 2 --connect-timeout 10 --max-time 60 "${BASE_URL}/${f}" -o "${stage}/${f}" 2>/dev/null || rm -f "${stage}/${f}"
        ) &
        while [ "$(jobs -rp | wc -l)" -ge 6 ]; do
            _meko_wait_one
        done
    done
    wait || true

    local rc=0
    _meko_apply_staged_tree "$stage" "$target_dir" "$skip_name" || rc=$?
    rm -rf "$stage"
    return "$rc"
}

meko_sync_files() {
    local target_dir="${1:-$INSTALL_DIR}" skip_name="${2:-}"
    if [ -n "${MEKO_LOCAL_SRC:-}" ] && [ -d "${MEKO_LOCAL_SRC}" ]; then
        log_info "Установка из локального источника ${MEKO_LOCAL_SRC}..."
        _meko_apply_staged_tree "${MEKO_LOCAL_SRC}" "$target_dir" "$skip_name"
        return $?
    fi

    log_info "Загрузка пакета MEKO Manager (${MEKO_BRANCH})..."
    if _meko_sync_via_archive "$target_dir" "$skip_name"; then
        log_success "Пакет загружен и проверен (архив)"
        return 0
    fi

    log_warning "Архив недоступен — загрузка файлов по манифесту..."
    if _meko_sync_via_manifest "$target_dir" "$skip_name"; then
        log_success "Файлы загружены и проверены"
        return 0
    fi
    log_error "Не удалось загрузить файлы MEKO Manager"
    return 1
}

# ── Единый автодетект Telemt и остальных прокси ──────────────
_meko_is_telemt_cfg() {
    local f="$1"
    [ -f "$f" ] || return 1
    case "$f" in *telemt-panel*|*telemt_panel*) return 1 ;; esac
    grep -qE '^\[access\.users\]|^\[censorship\]|^\[\[server\.listeners\]\]|^\[web\]' "$f" 2>/dev/null
}

_meko_toml_str() {
    local file="$1" key="$2"
    [ -f "$file" ] || return 0
    awk -v k="$key" '
        /^[[:space:]]*#/ { next }
        {
            line=$0; sub(/#.*/, "", line)
            if (line ~ "^[[:space:]]*" k "[[:space:]]*=") {
                sub(/^[^=]*=[[:space:]]*/, "", line)
                gsub(/^["'\'']|["'\''][[:space:]]*$/, "", line)
                print line; exit
            }
        }
    ' "$file" 2>/dev/null
}

_meko_telemt_port_from_cfg() {
    local cfg="$1" p=""
    [ -f "$cfg" ] || return 0
    p=$(awk '
        /^[[:space:]]*#/ { next }
        /^\[\[server\.listeners\]\]/ { in_l=1; lport=""; is_web=0; next }
        in_l && /^\[/ {
            if (!is_web && lport != "") { print lport; exit }
            in_l=0
        }
        in_l && /^[[:space:]]*transport[[:space:]]*=[[:space:]]*"web"/ { is_web=1 }
        in_l && /^[[:space:]]*port[[:space:]]*=/ {
            v=$0; sub(/#.*/,"",v); sub(/^[^=]*=/,"",v); gsub(/[^0-9]/,"",v); lport=v
        }
        END { if (in_l && !is_web && lport != "") print lport }
    ' "$cfg" 2>/dev/null)
    if [ -z "$p" ]; then
        p=$(awk '
            /^[[:space:]]*#/ { next }
            /^\[server\][[:space:]]*$/ { ins=1; next }
            ins && /^\[/ { ins=0 }
            ins && /^[[:space:]]*port[[:space:]]*=/ {
                v=$0; sub(/#.*/,"",v); sub(/^[^=]*=/,"",v); gsub(/[^0-9]/,"",v); print v; exit
            }
        ' "$cfg" 2>/dev/null)
    fi
    printf '%s' "$p"
}

meko_detect_telemt_live() {
    MEKO_TELEMT_FOUND=false
    MEKO_TELEMT_BIN=""
    MEKO_TELEMT_VER=""
    MEKO_TELEMT_CFG=""
    MEKO_TELEMT_PORT=""
    MEKO_TELEMT_SNI=""
    MEKO_TELEMT_MODE=""
    MEKO_TELEMT_WEB_HOST=""
    MEKO_TELEMT_API_ENABLED=false
    MEKO_TELEMT_API_LISTEN=""
    MEKO_TELEMT_RUNNING=false

    local line tok prev=""
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        case "$line" in *telemt*) ;; *) continue ;; esac
        case "$line" in *grep*|*awk*|*sed*|*telemt1.sh*|*telemt-panel*|*telemt_panel*) continue ;; esac
        local bin_cand="${line%% *}"
        if [[ "$(basename "$bin_cand" 2>/dev/null)" == telemt* ]] && [ -x "$bin_cand" ]; then
            MEKO_TELEMT_BIN="$bin_cand"
            MEKO_TELEMT_RUNNING=true
            MEKO_TELEMT_FOUND=true
            prev=""
            for tok in $line; do
                if [[ "$tok" == *.toml ]] && _meko_is_telemt_cfg "$tok"; then
                    MEKO_TELEMT_CFG="$tok"
                    break
                fi
                if [ "$prev" = "-c" ] || [ "$prev" = "--config" ]; then
                    _meko_is_telemt_cfg "$tok" && { MEKO_TELEMT_CFG="$tok"; break; }
                fi
                prev="$tok"
            done
            break
        fi
    done < <(COLUMNS=1024 ps -eww -o args= 2>/dev/null || COLUMNS=1024 ps -eo args 2>/dev/null || true)

    if [ -z "$MEKO_TELEMT_BIN" ]; then
        local cand
        for cand in "$(command -v telemt 2>/dev/null)" /usr/local/bin/telemt /usr/bin/telemt /opt/telemt/telemt /bin/telemt; do
            if [ -n "$cand" ] && [ -x "$cand" ]; then
                MEKO_TELEMT_BIN="$cand"
                MEKO_TELEMT_FOUND=true
                break
            fi
        done
    fi

    if [ -z "$MEKO_TELEMT_CFG" ]; then
        local saved_cfg=""
        if [ -f "${INSTALL_DIR}/config_path" ]; then
            saved_cfg=$(cat "${INSTALL_DIR}/config_path" 2>/dev/null || true)
            [ "$saved_cfg" = "skip" ] && saved_cfg=""
        fi
        if [ -n "$saved_cfg" ] && _meko_is_telemt_cfg "$saved_cfg"; then
            MEKO_TELEMT_CFG="$saved_cfg"
            MEKO_TELEMT_FOUND=true
        fi
    fi
    if [ -z "$MEKO_TELEMT_CFG" ] && command -v systemctl >/dev/null 2>&1; then
        local exec_line
        exec_line=$(systemctl cat telemt 2>/dev/null | grep -E '^[[:space:]]*ExecStart=' | head -1 || true)
        for tok in $exec_line; do
            if [[ "$tok" == *.toml ]] && _meko_is_telemt_cfg "$tok"; then
                MEKO_TELEMT_CFG="$tok"
                MEKO_TELEMT_FOUND=true
                break
            fi
        done
    fi
    if [ -z "$MEKO_TELEMT_CFG" ]; then
        local cp
        for cp in /etc/telemt/telemt.toml /opt/telemt/telemt.toml /etc/telemt.toml; do
            if _meko_is_telemt_cfg "$cp"; then
                MEKO_TELEMT_CFG="$cp"
                MEKO_TELEMT_FOUND=true
                break
            fi
        done
    fi

    if [ -n "$MEKO_TELEMT_BIN" ] && [ -x "$MEKO_TELEMT_BIN" ]; then
        MEKO_TELEMT_VER=$("$MEKO_TELEMT_BIN" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)
    fi

    if [ -n "$MEKO_TELEMT_CFG" ] && [ -f "$MEKO_TELEMT_CFG" ]; then
        MEKO_TELEMT_SNI=$(_meko_toml_str "$MEKO_TELEMT_CFG" "tls_domain")
        MEKO_TELEMT_PORT=$(_meko_telemt_port_from_cfg "$MEKO_TELEMT_CFG")

        local has_web=false has_mtproto=false
        if awk '/^\[web\][[:space:]]*$/{f=1;next} f&&/^\[/{f=0} f&&/^[[:space:]]*enabled[[:space:]]*=[[:space:]]*true/{ok=1} END{exit !ok}' "$MEKO_TELEMT_CFG" 2>/dev/null; then
            has_web=true
            MEKO_TELEMT_WEB_HOST=$(awk '/^\[\[web\.vhosts\]\]/{f=1;next} f&&/^\[/{f=0} f&&/^[[:space:]]*host[[:space:]]*=/{sub(/#.*/,"");sub(/^[^=]*=[[:space:]]*/,"");gsub(/["[:space:]]/,"");print;exit}' "$MEKO_TELEMT_CFG" 2>/dev/null)
        fi
        if [ "$has_web" = false ]; then
            has_mtproto=true
        elif awk '
            /^\[\[server\.listeners\]\]/{if(in_l && !w) mt=1; in_l=1; w=0; next}
            in_l && /^\[/{if(!w) mt=1; in_l=0}
            in_l && /^[[:space:]]*transport[[:space:]]*=[[:space:]]*"web"/{w=1}
            END{if(in_l && !w) mt=1; exit !mt}
        ' "$MEKO_TELEMT_CFG" 2>/dev/null; then
            has_mtproto=true
        fi

        if [ "$has_web" = true ] && [ "$has_mtproto" = true ]; then
            MEKO_TELEMT_MODE="both"
        elif [ "$has_web" = true ]; then
            MEKO_TELEMT_MODE="web"
        else
            MEKO_TELEMT_MODE="mtproto"
        fi

        if awk '/^\[server\.api\][[:space:]]*$/{f=1;next} f&&/^\[/{f=0} f&&/^[[:space:]]*enabled[[:space:]]*=[[:space:]]*true/{ok=1} END{exit !ok}' "$MEKO_TELEMT_CFG" 2>/dev/null; then
            MEKO_TELEMT_API_ENABLED=true
            MEKO_TELEMT_API_LISTEN=$(awk '/^\[server\.api\][[:space:]]*$/{f=1;next} f&&/^\[/{f=0} f&&/^[[:space:]]*listen[[:space:]]*=/{sub(/#.*/,"");sub(/^[^=]*=[[:space:]]*/,"");gsub(/["[:space:]]/,"");print;exit}' "$MEKO_TELEMT_CFG" 2>/dev/null)
        fi
    fi
}

meko_ver_ge() {
    local have="$1" need="$2"
    [ -n "$have" ] || return 1
    [ "$(printf '%s\n%s\n' "$need" "$have" | sort -V | head -1)" = "$need" ]
}

# Определяет OpenSSL системы, встроенный OpenSSL в nginx -V, кастомные сборки и Caddy PQ.
meko_detect_tls_stack() {
    MEKO_SSL_SYS=""
    MEKO_SSL_NGINX=""
    MEKO_SSL_CUSTOM=""
    MEKO_SSL_CUSTOM_BIN=""
    MEKO_CADDY_OK=false
    MEKO_PQ_SELFSTEAL_OK=false
    MEKO_PQ_SUMMARY=""

    if command -v openssl >/dev/null 2>&1; then
        MEKO_SSL_SYS=$(openssl version 2>/dev/null | awk '{print $2}' | cut -d'-' -f1 | cut -d'+' -f1)
    fi

    if command -v nginx >/dev/null 2>&1; then
        local nv
        nv=$(nginx -V 2>&1 || true)
        MEKO_SSL_NGINX=$(printf '%s\n' "$nv" | grep -oE '(running|built) with OpenSSL [0-9]+\.[0-9]+\.[0-9]+' | tail -1 | awk '{print $4}')
    fi

    local cand cv
    for cand in /usr/local/bin/openssl /usr/local/ssl/bin/openssl /usr/local/openssl/bin/openssl /opt/openssl/bin/openssl /opt/openssl-*/bin/openssl; do
        [ -x "$cand" ] || continue
        cv=$("$cand" version 2>/dev/null | awk '{print $2}' | cut -d'-' -f1 | cut -d'+' -f1)
        if meko_ver_ge "$cv" "3.5"; then
            MEKO_SSL_CUSTOM="$cv"
            MEKO_SSL_CUSTOM_BIN="$cand"
            break
        fi
    done

    if command -v caddy >/dev/null 2>&1; then
        MEKO_CADDY_OK=true
    fi

    if meko_ver_ge "$MEKO_SSL_SYS" "3.5"; then
        MEKO_PQ_SELFSTEAL_OK=true
        MEKO_PQ_SUMMARY="${GREEN}${BOLD}${MEKO_SSL_SYS}${NC} ${DIM}(PQ OK)${NC}"
    elif meko_ver_ge "$MEKO_SSL_NGINX" "3.5"; then
        MEKO_PQ_SELFSTEAL_OK=true
        MEKO_PQ_SUMMARY="${DIM}${MEKO_SSL_SYS:-?}${NC} · ${GREEN}${BOLD}Nginx ${MEKO_SSL_NGINX} (PQ OK)${NC}"
    elif meko_ver_ge "$MEKO_SSL_CUSTOM" "3.5"; then
        MEKO_PQ_SELFSTEAL_OK=true
        MEKO_PQ_SUMMARY="${DIM}${MEKO_SSL_SYS:-?}${NC} · ${GREEN}${BOLD}кастом ${MEKO_SSL_CUSTOM} (PQ OK)${NC}"
    elif [ "$MEKO_CADDY_OK" = true ]; then
        MEKO_PQ_SELFSTEAL_OK=true
        MEKO_PQ_SUMMARY="${DIM}${MEKO_SSL_SYS:-?}${NC} · ${GREEN}${BOLD}Caddy (PQ OK)${NC}"
    elif [ -n "$MEKO_SSL_SYS" ]; then
        MEKO_PQ_SUMMARY="${YELLOW}${MEKO_SSL_SYS}${NC} ${DIM}(нет PQ)${NC}"
    fi
}

meko_detect_primary_port() {
    meko_detect_telemt_live
    if [ "${MEKO_TELEMT_MODE:-}" = "web" ]; then
        printf '443'
        return 0
    fi
    if meko_is_valid_port "${MEKO_TELEMT_PORT:-}"; then
        printf '%s' "$MEKO_TELEMT_PORT"
        return 0
    fi
    if [ -f "${INSTALL_DIR}/port" ]; then
        local p
        p=$(head -1 "${INSTALL_DIR}/port" 2>/dev/null | cut -d',' -f1 | tr -d '[:space:]')
        meko_is_valid_port "$p" && { printf '%s' "$p"; return 0; }
    fi
    local f p2
    for f in /etc/mtdd/config.toml /etc/mtg.toml; do
        if [ -f "$f" ]; then
            p2=$(grep -oE ':[0-9]{2,5}' "$f" 2>/dev/null | head -1 | tr -d ':')
            meko_is_valid_port "$p2" && { printf '%s' "$p2"; return 0; }
        fi
    done
    printf '443'
}
