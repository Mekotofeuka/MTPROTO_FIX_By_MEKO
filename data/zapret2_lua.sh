#!/bin/bash
# data/zapret2_lua.sh — генераторы Lua-скриптов для профилей Zapret2 (v6, v3.1, v3, v2, v1)
# Профиль v6 (stateless EARLY 1-BYTE seq=S0 + опция combo win keep-wscale): MEKO
# Профили v3.1, v3, v2, v1: перенесены и адаптированы из https://github.com/Liafanx/MTProxyL (спасибо @Liafanx / Васе)
[ -n "${_MEKO_ZAPRET2_LUA_LOADED:-}" ] && return 0
_MEKO_ZAPRET2_LUA_LOADED=1

# Общий блок iOS для профилей v1/v2.
# ios_mss = 0 — блок не активен, поток обрабатывается как обычный.
_zapret2_ios_lua() {
    local _mss="${1:-0}"
    cat << LUAEOF
local ios_mss, ios_limit = ${_mss}, 8192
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
    if not state.ios_server_seq then return VERDICT_PASS end
    local offset = (tcp.th_seq - state.ios_server_seq) % sequence_space
    if not state.hello_end or offset >= ios_limit then
        instance_cutoff(ctx, nil)
        return VERDICT_PASS
    end
    state.ios_reply = true
    local limit = math.min(#payload, ios_limit - offset)
    if limit <= ios_mss then return VERDICT_PASS end
    for off = 0, limit - 1, ios_mss do
        local piece = payload:sub(off + 1, math.min(off + ios_mss, limit))
        if not rawsend_payload_segmented(desync, piece, off) then return VERDICT_PASS end
    end
    if limit < #payload and not rawsend_payload_segmented(desync, payload:sub(limit + 1), limit) then
        return VERDICT_PASS
    end
    return VERDICT_DROP
end
LUAEOF
}

# ── Профиль v6 (MEKO stateless SYN+ACK-only: EARLY 1-BYTE seq=S0 + опция combo win keep-wscale) ──
zapret2_write_v6_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    local _mode="${ZAPRET2_V6_MODE:-seq0}"
    local _win="${ZAPRET2_V6_WIN:-32}"
    case "$_mode" in seq0|combo|win) ;; *) _mode="seq0" ;; esac
    [[ "$_win" =~ ^[0-9]+$ ]] && [ "$_win" -ge 1 ] && [ "$_win" -le 99 ] || _win=32

    cat > "$_dst" << LUAEOF || return 1
-- Zapret2 MTProto fix v6 (MEKO stateless SYN+ACK-only)
-- Режимы:
--   seq0  — чистый RFC 793 EARLY 1-BYTE seq=S0 (0 extra RTT, TS + no-TS одним пакетом, plain/dd/ee)
--   combo — RFC 7323 keep-wscale th_win + RFC 793 EARLY 1-BYTE seq=S0 (двойная страховка)
--   win   — только RFC 7323 keep-wscale th_win (0 фейков, сохраняет полный wscale)
local DEF_MODE = "${_mode}"
local DEF_WIN = ${_win}
LUAEOF
    cat >> "$_dst" << 'LUAEOF' || return 1

local function keep_ts_only(tcp)
	if not tcp.options then return false end
	local i = find_tcp_option(tcp.options, TCP_KIND_TS)
	if not i then
		tcp.options = {}
		return false
	end
	local d = tcp.options[i].data
	if not d or #d < 8 then
		tcp.options = {}
		return false
	end
	tcp.options = { { kind = 1 }, { kind = 1 }, { kind = 8, data = d:sub(1, 8) } }
	return true
end

function meko_v6(ctx, desync)
	local dis = desync.dis
	local tcp = dis and dis.tcp
	if not tcp or not desync.outgoing then return VERDICT_PASS end
	if bitand(tcp.th_flags, TH_SYN + TH_ACK) ~= TH_SYN + TH_ACK then return VERDICT_PASS end

	local mode = (desync.arg and desync.arg.mode) or DEF_MODE
	local win = tonumber(desync.arg and desync.arg.win) or DEF_WIN

	if mode == "win" then
		if win > 0 and win < tcp.th_win then
			tcp.th_win = win
			return VERDICT_MODIFY
		end
		return VERDICT_PASS
	end

	local sdis = dis
	if mode == "combo" and win > 0 then
		sdis = deepcopy(dis)
		sdis.tcp.th_win = math.min(win, sdis.tcp.th_win)
	end

	-- 1) Отправляем реальный SYN+ACK (нетронутый в seq0, или с keep-wscale th_win в combo)
	if not rawsend_dissect_segmented(desync, sdis) then return VERDICT_PASS end

	-- 2) RFC 793 EARLY 1-BYTE seq=S0: внутри пространства SYN (единый пакет для TS и no-TS, валидный checksum)
	local fdis = deepcopy(dis)
	fdis.tcp.th_flags = TH_ACK
	keep_ts_only(fdis.tcp)
	if fdis.ip and fdis.ip.ip_id then fdis.ip.ip_id = (fdis.ip.ip_id + 23000) % 65536 end
	local fake = {
		dis = fdis,
		arg = {},
		ifout = desync.ifout,
		fwmark = desync.fwmark,
		tcp_mss = desync.tcp_mss or 1400,
		outgoing = true,
		track = desync.track,
	}
	rawsend_payload_segmented(fake, "\x00", 0)
	return VERDICT_DROP
end
LUAEOF
    [ "$?" -eq 0 ] || return 1
    if [ "$_dst" = "$ZAPRET2_LUA" ]; then
        log_success "Lua скрипт zapret2 v6 записан: ${ZAPRET2_LUA} (mode=${_mode}, win=${_win})"
    fi
}

# ── Профиль v3.1 (из Liafanx/MTProxyL v1.8.25) ────────────────
zapret2_write_v31_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    cat > "$_dst" << LUAEOF || return 1
-- Zapret2 MTProto fix v3.1 — из Liafanx/MTProxyL (https://github.com/Liafanx/MTProxyL)
-- Компактный PAWS + nots (badack/badsum/badseq/datanoack/chop) + per-IP эскалация по fake_acked + адаптивный fallback SYN-лимитер.
local SEQ_SPACE = 4294967296
local DEF_HOLD = ${ZAPRET2_V31_HOLD:-500}
local DEF_SHORT_CH = ${ZAPRET2_V31_SHORTCH:-0}
local DEF_TOTAL = ${ZAPRET2_V31_TOTAL:-3584}
local DEF_SEG = ${ZAPRET2_V31_SEG:-1280}
local DEF_TSBACK = 120000
local DEF_SEQOFF = 0x40000000
local DEF_HOLDWIN = ${ZAPRET2_V31_HOLD:-500}
local DEF_SH = ${ZAPRET2_V31_CHOP:-0}
local DEF_SHLIMIT = ${ZAPRET2_V31_SH_LIMIT:-2048}
local DEF_IOS_SPLIT_SH = ${ZAPRET2_V31_IOS_MSS:-92}
local DEF_BANNER = "SSH-2.0-OpenSSH_9.6p1 Ubuntu-3ubuntu13.5\r\n"
local TAIL_CAP = 8192

local DEF_FB_FAIL = ${ZAPRET2_V31_FB_FAIL:-3}
local DEF_FB_STALL = ${ZAPRET2_V31_FB_STALL:-5000}
local DEF_FB_GRACE = ${ZAPRET2_V31_FB_GRACE:-2000}
local DEF_FB_FWIN = ${ZAPRET2_V31_FB_FWIN:-120000}
local DEF_FB_TTL = ${ZAPRET2_V31_FB_TTL:-1800}
local DEF_FB_BURST = ${ZAPRET2_V31_FB_BURST:-3}
local DEF_FB_BWIN = ${ZAPRET2_V31_FB_BWIN:-7100}
local DEF_FB_WIN = ${ZAPRET2_V31_FB_WIN:-6100}
local DEF_FB_MID = ${ZAPRET2_V31_FB_MID:-32000}
local DEF_FB_BMID = ${ZAPRET2_V31_FB_BMID:-2}
local DEF_FB_RESET = ${ZAPRET2_V31_FB_RESET:-66000}
local FB_MAX_IPS = 8192
local FB_MAX_PENDING = 24
local FA_FAIL_ESCALATE = 3
local FA_NEXT = {ts="badack", badack="datanoack", datanoack="badseq", badseq="badsum"}
local FA_RANK = {ts=0, badack=1, datanoack=2, badseq=3, badsum=4}
local function fa_next_mode(mode, base, bucket)
	if bucket == "nots" and base == "badsum" then
		if mode == "badsum" then return "badack" end
		if mode == "badseq" then return nil end
	end
	return FA_NEXT[mode]
end
local function fa_rank(mode, base, bucket)
	if bucket == "nots" and base == "badsum" and mode == "badsum" then return 0 end
	return FA_RANK[mode] or 0
end
LUAEOF
    cat >> "$_dst" << 'LUAEOF'

local bridge_pending = {}
local bridge_count, bridge_sweep_at = 0, 0
local fb_ips = {}
local fb_ip_count = 0
local fb_sweep_at = 0
local cached_cfg = nil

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

local function reset_flow_state(state, keep_syn)
	if not keep_syn then
		state.paws_ios = nil
		state.paws_syn_seq = nil
		state.fb_entry, state.fb_ip_st, state.fb_ip, state.fb_syn_now = nil, nil, nil, nil
	end
	state.paws_ok = nil
	state.paws_ready = nil
	state.paws_client0 = nil
	state.paws_sisn = nil
	state.paws_has_ts = nil
	state.paws_effmode = nil
	state.paws_holdwin = nil
	state.paws_fake_sent = nil
	state.paws_fake_acked = nil
	state.paws_sfin = nil
	state.paws_hold = nil
	state.paws_pending = nil
	state.paws_bytes = nil
	state.paws_fa_bucket = nil
	state.fb_real_sh = nil
end

local function fb_log(msg)
	if io and io.stdout then
		io.stdout:write(msg .. "\n")
		io.stdout:flush()
	end
end

local function fb_cfg(arg)
	if cached_cfg then return cached_cfg end
	cached_cfg = {
		fail_thresh = tonumber(arg.fb_fail) or DEF_FB_FAIL,
		stall_ms = tonumber(arg.fb_stall) or DEF_FB_STALL,
		closed_grace = tonumber(arg.fb_grace) or DEF_FB_GRACE,
		fail_win = tonumber(arg.fb_fwin) or DEF_FB_FWIN,
		ttl_ms = (tonumber(arg.fb_ttl) or DEF_FB_TTL) * 1000,
		burst = tonumber(arg.fb_burst) or DEF_FB_BURST,
		bwin = tonumber(arg.fb_bwin) or DEF_FB_BWIN,
		win = tonumber(arg.fb_win) or DEF_FB_WIN,
		mid = tonumber(arg.fb_mid) or DEF_FB_MID,
		bmid = tonumber(arg.fb_bmid) or DEF_FB_BMID,
		reset = tonumber(arg.fb_reset) or DEF_FB_RESET,
	}
	return cached_cfg
end

local function fb_sweep(now)
	local dead = {}
	for ip, st in pairs(fb_ips) do
		if st.fb_active and now >= st.fb_until then
			st.fb_active = false
			fb_log(string.format("[fb] OFF ip=%s drops=%d ok=%d", ip, st.fb_drops, st.fb_ok))
		end
		if st.fa_nots_mode and now >= st.fa_nots_until then
			fb_log(string.format("[nots] OFF ip=%s bucket=nots mode=%s ok=%d fails=%d",
				ip, st.fa_nots_mode, st.fa_nots_ok, st.fa_nots_fails))
			st.fa_nots_mode = nil
		end
		if st.fa_ts_mode and now >= st.fa_ts_until then
			fb_log(string.format("[nots] OFF ip=%s bucket=ts mode=%s ok=%d fails=%d",
				ip, st.fa_ts_mode, st.fa_ts_ok, st.fa_ts_fails))
			st.fa_ts_mode = nil
		end
		if not st.fb_active and not st.fa_nots_mode and not st.fa_ts_mode and (now - st.last_seen) >= 1800000 then
			dead[#dead + 1] = ip
		elseif #st.pending > 0 and (now - st.last_seen) >= 60000 then
			st.pending = {}
		end
	end
	for i = 1, #dead do
		fb_ips[dead[i]] = nil
		fb_ip_count = fb_ip_count - 1
	end
	fb_sweep_at = now + 30000
end

local function fb_get_ip(ip, now)
	local st = fb_ips[ip]
	if st then
		st.last_seen = now
		return st
	end
	if fb_ip_count >= FB_MAX_IPS then
		fb_sweep(now)
		if fb_ip_count >= FB_MAX_IPS then
			return nil
		end
	end
	st = {
		pending = {},
		consec_fail = 0,
		last_fail_at = 0,
		last_ok_at = 0,
		last_seen = now,
		fb_until = 0,
		fb_active = false,
		fb_drops = 0,
		fb_ok = 0,
		fb_triggers = 0,
		burst_left = 0,
		wave_burst = 0,
		last_pass = 0,
		block_until = 0,
		fa_nots_mode = nil,
		fa_nots_until = 0,
		fa_nots_at = 0,
		fa_nots_ok = 0,
		fa_nots_fails = 0,
		nots_base_fails = 0,
		nots_base_last_fail = 0,
		fa_ts_mode = nil,
		fa_ts_until = 0,
		fa_ts_at = 0,
		fa_ts_ok = 0,
		fa_ts_fails = 0,
	}
	fb_ips[ip] = st
	fb_ip_count = fb_ip_count + 1
	return st
end

local function fa_escalate(ip_st, ip, now, ttl_ms, bucket, nots_mode, cur_mode, reason, detail)
	if not ip_st then return false end
	local next_mode = fa_next_mode(cur_mode, nots_mode, bucket)
	if not next_mode then return false end
	local next_rank = fa_rank(next_mode, nots_mode, bucket)
	if bucket == "ts" then
		if ip_st.fa_ts_mode and now < ip_st.fa_ts_until then
			local cur_rank = fa_rank(ip_st.fa_ts_mode, nots_mode, bucket)
			if cur_rank > next_rank then return false end
			if cur_rank == next_rank then
				ip_st.fa_ts_until = now + ttl_ms
				return false
			end
		end
		ip_st.fa_ts_mode = next_mode
		ip_st.fa_ts_until = now + ttl_ms
		ip_st.fa_ts_at = now
		ip_st.fa_ts_ok = 0
		ip_st.fa_ts_fails = 0
	else
		if ip_st.fa_nots_mode and now < ip_st.fa_nots_until then
			local cur_rank = fa_rank(ip_st.fa_nots_mode, nots_mode, bucket)
			if cur_rank > next_rank then return false end
			if cur_rank == next_rank then
				ip_st.fa_nots_until = now + ttl_ms
				return false
			end
		end
		ip_st.fa_nots_mode = next_mode
		ip_st.fa_nots_until = now + ttl_ms
		ip_st.fa_nots_at = now
		ip_st.fa_nots_ok = 0
		ip_st.fa_nots_fails = 0
		ip_st.nots_base_fails, ip_st.nots_base_last_fail = 0, 0
	end
	ip_st.consec_fail = 0
	fb_log(string.format("[nots] ON ip=%s bucket=%s %s->%s reason=%s%s ttl=%ds",
		ip, bucket, cur_mode, next_mode, reason, detail or "", math.floor(ttl_ms / 1000)))
	return true
end

local function fb_mark_ok(state, now)
	local e = state.fb_entry
	local ip_st = state.fb_ip_st
	if not e or e.ok then return end
	e.ok = true
	e.done = true
	if ip_st then
		ip_st.last_ok_at = now
		ip_st.consec_fail = 0
		if ip_st.fb_active and now < ip_st.fb_until then
			ip_st.fb_ok = ip_st.fb_ok + 1
			if ip_st.fb_ok == 1 then
				fb_log(string.format("[fb] RECOVERED ip=%s drops=%d", state.fb_ip or "?", ip_st.fb_drops))
			end
		end
		if state.paws_fa_bucket == "nots" then
			ip_st.nots_base_fails, ip_st.nots_base_last_fail = 0, 0
		end
		if state.paws_fa_bucket == "nots" and ip_st.fa_nots_mode == state.paws_effmode and now < ip_st.fa_nots_until then
			ip_st.fa_nots_ok = ip_st.fa_nots_ok + 1
			if ip_st.fa_nots_ok == 1 then
				fb_log(string.format("[nots] RECOVERED ip=%s bucket=nots mode=%s after=%dms",
					state.fb_ip or "?", state.paws_effmode, math.floor(now - (ip_st.fa_nots_at or now))))
			end
		elseif state.paws_fa_bucket == "ts" and ip_st.fa_ts_mode == state.paws_effmode and now < ip_st.fa_ts_until then
			ip_st.fa_ts_ok = ip_st.fa_ts_ok + 1
			if ip_st.fa_ts_ok == 1 then
				fb_log(string.format("[nots] RECOVERED ip=%s bucket=ts mode=%s after=%dms",
					state.fb_ip or "?", state.paws_effmode, math.floor(now - (ip_st.fa_ts_at or now))))
			end
		end
	end
end

local function fb_eval_pending(ip_st, ip, now, cfg, fb_enabled, nots_fb_enabled, nots_fb_ttl_ms, nots_mode)
	local pend = ip_st.pending
	if #pend == 0 then return end
	local keep = {}
	local last_ok = ip_st.last_ok_at
	for i = 1, #pend do
		local e = pend[i]
		if e.done or e.ok then
		elseif e.start_at <= last_ok then
			e.done = true
		else
			local had_paws = (e.paws_at ~= nil)
			local had_sa_retry = ((e.sa_cnt or 0) >= 2 and not e.got_data)
			local age_start = now - e.start_at
			local failed = false
			local reason = nil

			if had_paws then
				if e.closed_at and age_start >= cfg.closed_grace then
					failed = true
					reason = "paws_cls"
				elseif (now - e.paws_at) >= cfg.stall_ms then
					failed = true
					reason = "paws_stall"
				end
			elseif fb_enabled and had_sa_retry then
				if (e.closed_at and age_start >= cfg.closed_grace) or age_start >= cfg.stall_ms then
					failed = true
					reason = "sa_norep"
				end
			elseif e.closed_at or age_start >= 15000 then
				e.done = true
			end

			if failed then
				e.done = true
				local escalated = false
				if (reason == "paws_stall" or reason == "paws_cls") then
					if e.fa_bucket == "nots" and ip_st.fa_nots_mode and now < ip_st.fa_nots_until and e.effmode == ip_st.fa_nots_mode then
						ip_st.fa_nots_fails = ip_st.fa_nots_fails + 1
						if nots_fb_enabled and ip_st.fa_nots_ok == 0 and ip_st.fa_nots_fails >= FA_FAIL_ESCALATE and fa_next_mode(ip_st.fa_nots_mode, nots_mode, "nots") then
							escalated = fa_escalate(ip_st, ip, now, nots_fb_ttl_ms, "nots", nots_mode, ip_st.fa_nots_mode, "fail3_" .. reason, "")
						end
					elseif e.fa_bucket == "nots" and not (ip_st.fa_nots_mode and now < ip_st.fa_nots_until) and e.effmode == nots_mode and fa_next_mode(nots_mode, nots_mode, "nots") then
						if ip_st.nots_base_last_fail > 0 and (now - ip_st.nots_base_last_fail) > cfg.fail_win then
							ip_st.nots_base_fails, ip_st.nots_base_last_fail = 0, 0
						end
						ip_st.nots_base_fails = ip_st.nots_base_fails + 1
						ip_st.nots_base_last_fail = now
						if nots_fb_enabled and ip_st.nots_base_fails >= FA_FAIL_ESCALATE then
							escalated = fa_escalate(ip_st, ip, now, nots_fb_ttl_ms, "nots", nots_mode, nots_mode, "fail3_" .. reason, "")
						end
					elseif e.fa_bucket == "ts" and ip_st.fa_ts_mode and now < ip_st.fa_ts_until and e.effmode == ip_st.fa_ts_mode then
						ip_st.fa_ts_fails = ip_st.fa_ts_fails + 1
						if nots_fb_enabled and ip_st.fa_ts_ok == 0 and ip_st.fa_ts_fails >= FA_FAIL_ESCALATE and fa_next_mode(ip_st.fa_ts_mode, nots_mode, "ts") then
							escalated = fa_escalate(ip_st, ip, now, nots_fb_ttl_ms, "ts", nots_mode, ip_st.fa_ts_mode, "fail3_" .. reason, "")
						end
					end
				end
				if fb_enabled and not escalated then
					if ip_st.last_fail_at > 0 and (now - ip_st.last_fail_at) > cfg.fail_win then
						ip_st.consec_fail = 0
					end
					ip_st.consec_fail = ip_st.consec_fail + 1
					ip_st.last_fail_at = now
					if ip_st.fb_active and now < ip_st.fb_until then
						ip_st.fb_until = now + cfg.ttl_ms
					elseif ip_st.consec_fail >= cfg.fail_thresh then
						ip_st.fb_active = true
						ip_st.fb_until = now + cfg.ttl_ms
						ip_st.fb_drops = 0
						ip_st.fb_ok = 0
						ip_st.fb_triggers = ip_st.fb_triggers + 1
						ip_st.consec_fail = 0
						ip_st.burst_left = 0
						ip_st.wave_burst = cfg.burst
						ip_st.last_pass = now
						ip_st.block_until = now + cfg.win
						fb_log(string.format("[fb] ON ip=%s reason=%s fails=%d ttl=%ds triggers=%d",
							ip, reason, cfg.fail_thresh, math.floor(cfg.ttl_ms / 1000), ip_st.fb_triggers))
					end
				end
			elseif not e.done then
				keep[#keep + 1] = e
			end
		end
	end
	ip_st.pending = keep
end

local function fb_syn_check(ip_st, now, cfg)
	if ip_st.last_pass > 0 then
		local idle = now - ip_st.last_pass
		if idle >= cfg.reset then
			ip_st.burst_left = cfg.burst
			ip_st.wave_burst = cfg.burst
			ip_st.block_until = 0
		elseif cfg.mid > 0 and idle >= cfg.mid then
			if ip_st.burst_left < cfg.bmid then
				ip_st.burst_left = cfg.bmid
				ip_st.wave_burst = cfg.bmid
			end
			ip_st.block_until = 0
		end
	end

	if now < ip_st.block_until then
		ip_st.fb_drops = ip_st.fb_drops + 1
		return false
	end

	ip_st.last_pass = now
	if ip_st.burst_left > 0 then
		ip_st.burst_left = ip_st.burst_left - 1
		if ip_st.burst_left == 0 then
			local cd = (ip_st.wave_burst >= cfg.burst) and cfg.bwin or cfg.win
			ip_st.block_until = now + cd
		end
		return true
	end

	ip_st.block_until = now + cfg.win
	return true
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
	if opt.total <= 0 then return 0 end
	local dis = deepcopy(desync.dis)
	local ok
	if opt.mode == "badseq" then
		dis.tcp.th_seq = (dis.tcp.th_seq + opt.seqoff) % SEQ_SPACE
		ok = true
	elseif opt.mode == "badack" then
		dis.tcp.th_ack = (dis.tcp.th_ack + 66000) % SEQ_SPACE
		ok = true
	elseif opt.mode == "datanoack" then
		dis.tcp.th_flags = 0x08
		ok = true
	elseif opt.mode == "badsum" then
		ok = true
	else
		ok = ts_shift(dis, opt.tsback)
	end
	if not ok then return 0 end
	if dis.ip and dis.ip.ip_id then dis.ip.ip_id = (dis.ip.ip_id + 32768) % 65536 end
	dis.payload = ""
	local fake = {
		dis = dis,
		arg = (opt.mode == "badsum") and { badsum = true } or {},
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
	DLOG("paws: sent "..sent.." mode="..opt.mode.." ok="..tostring(ok))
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
	local orig_state = desync.track and desync.track.lua_state
	if not tcp or not orig_state then return VERDICT_PASS end
	local flags = tcp.th_flags
	local payload = dis.payload or ""
	local fb_enabled = (tonumber(desync.arg.fb) or 0) > 0
	local ios_mode = desync.arg.ios or "all"
	local nots_mode = desync.arg.nots or "badack"
	local nots_fb_enabled = (desync.arg.nots_fb ~= "0")
	local nots_fb_ttl_ms = (tonumber(desync.arg.nots_fb_ttl) or tonumber(desync.arg.fb_ttl) or DEF_FB_TTL) * 1000

	if not desync.outgoing and #payload == 0 and bitand(flags, TH_SYN + TH_ACK) == TH_SYN then
		local ios_syn = is_ios_syn(tcp)
		local fb_ip, fb_ip_st, fb_now
		local fb_need_register = false
		if fb_enabled and not (ios_syn and ios_mode == "bypass") then
			if dis.ip then
				fb_ip = ntop(dis.ip.ip_src)
			elseif dis.ip6 then
				fb_ip = ntop(dis.ip6.ip6_src)
			end
			if fb_ip then
				fb_now = clock_getfloattime() * 1000
				if fb_now >= fb_sweep_at then
					fb_sweep(fb_now)
				end
				if not (orig_state.fb_syn_seq == tcp.th_seq and orig_state.fb_syn_at and (fb_now - orig_state.fb_syn_at) < 15000) then
					fb_ip_st = fb_get_ip(fb_ip, fb_now)
					if fb_ip_st then
						local cfg = fb_cfg(desync.arg)
						if fb_ip_st.fb_active and fb_now >= fb_ip_st.fb_until then
							fb_ip_st.fb_active = false
							fb_log(string.format("[fb] OFF ip=%s drops=%d ok=%d", fb_ip, fb_ip_st.fb_drops, fb_ip_st.fb_ok))
						end
						if fb_ip_st.fa_nots_mode and fb_now >= fb_ip_st.fa_nots_until then
							fb_log(string.format("[nots] OFF ip=%s bucket=nots mode=%s ok=%d fails=%d",
								fb_ip, fb_ip_st.fa_nots_mode, fb_ip_st.fa_nots_ok, fb_ip_st.fa_nots_fails))
							fb_ip_st.fa_nots_mode = nil
						end
						if fb_ip_st.fa_ts_mode and fb_now >= fb_ip_st.fa_ts_until then
							fb_log(string.format("[nots] OFF ip=%s bucket=ts mode=%s ok=%d fails=%d",
								fb_ip, fb_ip_st.fa_ts_mode, fb_ip_st.fa_ts_ok, fb_ip_st.fa_ts_fails))
							fb_ip_st.fa_ts_mode = nil
						end
						fb_eval_pending(fb_ip_st, fb_ip, fb_now, cfg, true, nots_fb_enabled, nots_fb_ttl_ms, nots_mode)
						if fb_ip_st.fb_active and fb_now < fb_ip_st.fb_until then
							if not fb_syn_check(fb_ip_st, fb_now, cfg) then
								return VERDICT_DROP
							end
						end
						fb_need_register = true
					end
				end
			end
		end

		local state = orig_state
		if desync.arg.bridge and dis.ip then
			state = bridge_state(dis, orig_state, false, flags)
			if not state then return VERDICT_PASS end
		end
		if state.paws_syn_seq and state.paws_syn_seq ~= tcp.th_seq then
			reset_flow_state(state, false)
		end
		state.paws_syn_seq = tcp.th_seq
		state.paws_ios = ios_syn or nil
		if ios_syn then
			DLOG("paws: ios client")
		end
		if not fb_enabled and nots_fb_enabled and not (ios_syn and ios_mode == "bypass") then
			local now = clock_getfloattime() * 1000
			if now >= fb_sweep_at then fb_sweep(now) end
			local ip = dis.ip and ntop(dis.ip.ip_src) or (dis.ip6 and ntop(dis.ip6.ip6_src))
			if ip then
				state.fb_ip = ip
				state.fb_syn_now = now
				local ip_st = fb_ips[ip]
				if ip_st then
					ip_st.last_seen = now
					if ip_st.fa_nots_mode and now >= ip_st.fa_nots_until then
						fb_log(string.format("[nots] OFF ip=%s bucket=nots mode=%s ok=%d fails=%d",
							ip, ip_st.fa_nots_mode, ip_st.fa_nots_ok, ip_st.fa_nots_fails))
						ip_st.fa_nots_mode = nil
					end
					if ip_st.fa_ts_mode and now >= ip_st.fa_ts_until then
						fb_log(string.format("[nots] OFF ip=%s bucket=ts mode=%s ok=%d fails=%d",
							ip, ip_st.fa_ts_mode, ip_st.fa_ts_ok, ip_st.fa_ts_fails))
						ip_st.fa_ts_mode = nil
					end
					fb_eval_pending(ip_st, ip, now, fb_cfg(desync.arg), false, true, nots_fb_ttl_ms, nots_mode)
				end
				state.fb_ip_st = ip_st
			end
		end
		if fb_need_register and fb_ip_st then
			orig_state.fb_syn_seq = tcp.th_seq
			orig_state.fb_syn_at = fb_now
			state.fb_ip = fb_ip
			state.fb_ip_st = fb_ip_st
			local entry = {
				start_at = fb_now,
				paws_at = nil,
				sa_cnt = 0,
				got_data = false,
				closed_at = nil,
				ok = false,
				done = false,
			}
			if #fb_ip_st.pending >= FB_MAX_PENDING then
				table.remove(fb_ip_st.pending, 1)
			end
			fb_ip_st.pending[#fb_ip_st.pending + 1] = entry
			state.fb_entry = entry
		end
		return VERDICT_PASS
	end

	local state = orig_state
	if desync.arg.bridge and dis.ip then
		state = bridge_state(dis, orig_state, desync.outgoing, flags)
		if not state then return VERDICT_PASS end
	end

	local is_ct_invalid = not desync.outgoing and dis.ip and dis.ip.ip_tos
			and bitand(dis.ip.ip_tos, 0xfc) == 0xfc
	if is_ct_invalid then
		local bucket = state.paws_has_ts and "ts" or "nots"
		if nots_fb_enabled and fa_next_mode(state.paws_effmode, nots_mode, bucket)
				and state.paws_ready and state.paws_fake_sent and state.paws_fake_sent > 0
				and not state.fb_real_sh and not state.paws_sfin and state.paws_sisn
				and bitand(flags, TH_FIN + TH_SYN + TH_RST + TH_ACK) == TH_ACK then
			local s_acked = (tcp.th_ack - state.paws_sisn) % SEQ_SPACE
			if s_acked >= 64 and s_acked <= state.paws_fake_sent + 1 then
				if not state.paws_fake_acked then
					state.paws_fake_acked = true
					local now = clock_getfloattime() * 1000
					local ip = state.fb_ip or ntop(dis.ip.ip_src)
					local ip_st = state.fb_ip_st or (ip and fb_get_ip(ip, now))
					if ip_st and ip then
						fa_escalate(ip_st, ip, now, nots_fb_ttl_ms, bucket, nots_mode, state.paws_effmode,
							"fake_acked", string.format(" ack=%d", s_acked))
					end
					if state.fb_entry then
						state.fb_entry.done = true
					end
				end
			end
		end
		return VERDICT_DROP
	end

	if bitand(flags, TH_FIN + TH_RST) ~= 0 then
		if desync.outgoing then state.paws_sfin = true end
		if state.fb_entry and not state.fb_entry.ok and not state.fb_entry.closed_at then
			if not desync.outgoing and state.fb_real_sh and state.paws_sisn
					and bitand(flags, TH_ACK) ~= 0 and bitand(flags, TH_RST) == 0 then
				local s_acked = (tcp.th_ack - state.paws_sisn) % SEQ_SPACE
				if s_acked >= 100 and s_acked < SEQ_SPACE / 2 then
					fb_mark_ok(state, clock_getfloattime() * 1000)
					return VERDICT_PASS
				end
			end
			state.fb_entry.closed_at = clock_getfloattime() * 1000
		end
		return VERDICT_PASS
	end

	local hold = tonumber(desync.arg.hold) or DEF_HOLD
	local short_ch = tonumber(desync.arg.shortch) or DEF_SHORT_CH
	local mode = desync.arg.mode or "ts"
	local fragment_others = desync.arg.other_fragment ~= "off"
	if state.paws_ios and ios_mode == "bypass" then
		instance_cutoff(ctx, nil)
		return VERDICT_PASS
	end

	if desync.outgoing then
		if bitand(flags, TH_SYN + TH_ACK) == TH_SYN + TH_ACK then
			if fb_enabled and state.fb_entry then
				state.fb_entry.sa_cnt = state.fb_entry.sa_cnt + 1
			end
			if state.paws_sisn and state.paws_sisn ~= tcp.th_seq then
				reset_flow_state(state, true)
			end
			if state.paws_ios and ios_mode ~= "all" then
				state.paws_sisn = tcp.th_seq
				state.paws_ok = true
				state.paws_ready = true
				DLOG("paws: ios chop only")
				return VERDICT_PASS
			end
			state.paws_client0 = tcp.th_ack
			state.paws_sisn = tcp.th_seq
			local has_ts = find_tcp_option(tcp.options, TCP_KIND_TS) ~= nil
			state.paws_has_ts = has_ts
			local effmode = mode
			if state.paws_ios and desync.arg.iosmode and has_ts then
				effmode = desync.arg.iosmode
			elseif mode ~= "chop" and not has_ts then
				effmode = nots_mode
				state.paws_fa_bucket = "nots"
			end
			if nots_fb_enabled and fa_next_mode(effmode, nots_mode, has_ts and "ts" or "nots") then
				local ip_st = state.fb_ip_st or (state.fb_ip and fb_ips[state.fb_ip])
				if ip_st then
					local now = clock_getfloattime() * 1000
					if not has_ts and ip_st.fa_nots_mode and now < ip_st.fa_nots_until then
						effmode = ip_st.fa_nots_mode
						state.paws_fa_bucket = "nots"
					elseif has_ts and ip_st.fa_ts_mode and now < ip_st.fa_ts_until then
						effmode = ip_st.fa_ts_mode
						state.paws_fa_bucket = "ts"
					end
				end
			end
			state.paws_effmode = effmode
			if not fb_enabled and nots_fb_enabled and state.paws_fa_bucket and not state.fb_entry and state.fb_ip then
				local now = state.fb_syn_now or (clock_getfloattime() * 1000)
				local ip_st = state.fb_ip_st or fb_get_ip(state.fb_ip, now)
				if ip_st then
					state.fb_ip_st = ip_st
					local entry = {
						start_at = now,
						paws_at = nil,
						sa_cnt = 0,
						got_data = false,
						closed_at = nil,
						ok = false,
						done = false,
						effmode = effmode,
						fa_bucket = state.paws_fa_bucket,
					}
					if #ip_st.pending >= FB_MAX_PENDING then
						table.remove(ip_st.pending, 1)
					end
					ip_st.pending[#ip_st.pending + 1] = entry
					state.fb_entry = entry
				end
			elseif state.fb_entry then
				state.fb_entry.effmode = effmode
				state.fb_entry.fa_bucket = state.paws_fa_bucket
			end
			if effmode == "chop" then
				state.paws_ok = true
				state.paws_ready = true
				DLOG("paws: synack chop-only ts="..tostring(has_ts))
				return VERDICT_PASS
			end
			state.paws_ok = (effmode == "badseq") or (effmode == "badack") or (effmode == "datanoack") or (effmode == "badsum") or has_ts
			DLOG("paws: synack mode="..mode.." eff="..effmode.." ts="..tostring(has_ts))
			local hw = tonumber(desync.arg.holdwin) or DEF_HOLDWIN
			if state.paws_ok and hw > 0 then
				tcp.th_win = hw
				state.paws_holdwin = hw
				DLOG("paws: synack win "..hw)
				return VERDICT_MODIFY
			end
			return VERDICT_PASS
		end
		if #payload > 0 and state.paws_sisn and not state.fb_real_sh then
			state.fb_real_sh = true
		end
		if state.paws_ok and not state.paws_ready and not state.fb_real_sh and #payload == 0
				and bitand(flags, TH_ACK) ~= 0 then
			local acked = (tcp.th_ack - (state.paws_client0 or 0)) % SEQ_SPACE
			if state.paws_client0 and acked >= hold then
				local fake_sent = send_fakes(desync, {
					mode = state.paws_effmode or mode,
					total = tonumber(desync.arg.total) or DEF_TOTAL,
					seg = tonumber(desync.arg.seg) or DEF_SEG,
					tsback = tonumber(desync.arg.tsback) or DEF_TSBACK,
					seqoff = tonumber(desync.arg.seqoff) or DEF_SEQOFF,
					banner = desync.arg.banner or DEF_BANNER,
				})
				if fake_sent > 0 then
					state.paws_fake_sent = fake_sent
				end
				if fake_sent > 0 and state.fb_entry and not state.fb_entry.paws_at then
					state.fb_entry.paws_at = clock_getfloattime() * 1000
				end
				state.paws_ready = true
				local sent = flush_tail(desync, state)
				DLOG("paws: tail flushed "..sent)
			end
			return VERDICT_PASS
		end
		if state.paws_ok and state.paws_ready and #payload > 0 and state.paws_sisn then
			local sh = tonumber(desync.arg.sh) or DEF_SH
			if state.paws_ios and ios_mode == "split" and sh <= 0 then
				sh = DEF_IOS_SPLIT_SH
			end
			local lim = tonumber(desync.arg.shlimit) or DEF_SHLIMIT
			local offset = (tcp.th_seq - (state.paws_sisn + 1)) % SEQ_SPACE
			if sh <= 0 or (not fragment_others and not state.paws_ios) or offset >= lim then
				instance_cutoff(ctx, true)
				return VERDICT_PASS
			end
			local limit = math.min(#payload, lim - offset)
			if limit <= sh then
				if offset + #payload >= lim then instance_cutoff(ctx, true) end
				return VERDICT_PASS
			end
			for off = 0, limit - 1, sh do
				local chunk = payload:sub(off + 1, math.min(off + sh, limit))
				if not rawsend_payload_segmented(desync, chunk, off) then
					return VERDICT_PASS
				end
			end
			if limit < #payload and not rawsend_payload_segmented(desync, payload:sub(limit + 1), limit) then
				return VERDICT_PASS
			end
			if offset + #payload >= lim then
				instance_cutoff(ctx, true)
			end
			DLOG("paws: sh chopped "..limit.."/"..#payload.." by "..sh.." at "..offset)
			return VERDICT_DROP
		end
		return VERDICT_PASS
	end

	if state.fb_entry and not state.fb_entry.ok then
		if #payload > 0 then
			state.fb_entry.got_data = true
		end
		if state.fb_real_sh and state.paws_sisn and bitand(flags, TH_ACK) ~= 0 then
			local s_acked = (tcp.th_ack - state.paws_sisn) % SEQ_SPACE
			if s_acked >= 100 and s_acked < SEQ_SPACE / 2 then
				fb_mark_ok(state, clock_getfloattime() * 1000)
				if state.paws_ready then
					instance_cutoff(ctx, false)
				end
				return VERDICT_PASS
			end
		end
	elseif state.paws_ready then
		instance_cutoff(ctx, false)
		return VERDICT_PASS
	end

	if #payload == 0 or not state.paws_client0 or not state.paws_ok then return VERDICT_PASS end
	if state.paws_ready then return VERDICT_PASS end
	local offset = (tcp.th_seq - state.paws_client0) % SEQ_SPACE
	if short_ch > 0 and offset == 0 and #payload >= 6
			and payload:byte(1) == 0x16 and payload:byte(2) == 0x03 and payload:byte(6) == 0x01 then
		local ch_len = 5 + payload:byte(4) * 256 + payload:byte(5)
		if ch_len <= short_ch then
			state.paws_ready = true
			DLOG("paws: short CH "..ch_len.." <= "..short_ch..", skip PAWS")
			return VERDICT_PASS
		end
	end
	if not state.paws_hold then
		local lim_hold = state.paws_holdwin or hold
		if offset ~= 0 or #payload <= lim_hold then return VERDICT_PASS end
		local head = payload:sub(1, lim_hold)
		if not rawsend_payload_segmented(desync, head) then return VERDICT_PASS end
		if not stash(state, dis, payload:sub(lim_hold + 1), lim_hold) then return VERDICT_PASS end
		state.paws_hold = true
		DLOG("paws: hold "..lim_hold.." of "..#payload)
		return VERDICT_DROP
	end
	if stash(state, dis, payload, 0) then return VERDICT_DROP end
	state.paws_ready = true
	flush_tail(desync, state)
	return VERDICT_PASS
end
LUAEOF
    [ "$?" -eq 0 ] || return 1
    if [ "$_dst" = "$ZAPRET2_LUA" ]; then log_success "Lua скрипт v3.1 записан: ${ZAPRET2_LUA}"; fi
}

# ── Профиль v3 (из Liafanx/MTProxyL) ──────────────────────────
zapret2_write_paws_lua() {
    local _dst="${1:-$ZAPRET2_LUA}" _hold _total _chop
    _hold="${ZAPRET2_V3_HOLD:-500}" _total="${ZAPRET2_V3_TOTAL:-2560}" _chop="${ZAPRET2_V3_CHOP:-92}"
    zapret2_validate_v3 "$_hold" "$_total" "$_chop" || {
        _hold="${ZAPRET2_DEFAULT_V3_HOLD:-500}"
        _total="${ZAPRET2_DEFAULT_V3_TOTAL:-2560}"
        _chop="${ZAPRET2_DEFAULT_V3_CHOP:-92}"
    }
    cat > "$_dst" << LUAEOF
-- Zapret2 MTProto fix v3 — из Liafanx/MTProxyL (https://github.com/Liafanx/MTProxyL)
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
LUAEOF
    cat >> "$_dst" << 'LUAEOF'
local bridge_pending = {}
local bridge_count, bridge_sweep_at = 0, 0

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
	if opt.total <= 0 then return 0 end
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
	DLOG("paws: sent "..sent.." mode="..opt.mode.." ok="..tostring(ok))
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
	if desync.arg.bridge and dis.ip then
		state = bridge_state(dis, state, desync.outgoing, flags)
		if not state then return VERDICT_PASS end
	end
	local payload = dis.payload or ""
	local hold = tonumber(desync.arg.hold) or DEF_HOLD
	local mode = desync.arg.mode or "ts"
	local ios_mode = desync.arg.ios or "all"
	local fragment_others = desync.arg.other_fragment ~= "off"
	if state.paws_ios and ios_mode == "bypass" then return VERDICT_PASS end

	if desync.outgoing then
		if bitand(flags, TH_SYN + TH_ACK) == TH_SYN + TH_ACK then
			if state.paws_ios and ios_mode ~= "all" then
				state.paws_sisn = tcp.th_seq
				state.paws_ok = true
				state.paws_ready = true
				return VERDICT_PASS
			end
			state.paws_client0 = tcp.th_ack
			state.paws_sisn = tcp.th_seq
			local has_ts = find_tcp_option(tcp.options, TCP_KIND_TS) ~= nil
			local effmode = mode
			if mode ~= "chop" and mode ~= "badseq" and not has_ts then effmode = "badseq" end
			state.paws_effmode = effmode
			state.paws_ok = (effmode == "badseq") or (mode == "chop") or has_ts
			if mode == "chop" then state.paws_ready = true; return VERDICT_PASS end
			local hw = tonumber(desync.arg.holdwin) or DEF_HOLDWIN
			if state.paws_ok and hw > 0 then
				tcp.th_win = hw
				state.paws_holdwin = hw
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
				flush_tail(desync, state)
			end
			return VERDICT_PASS
		end
		if state.paws_ok and state.paws_ready and #payload > 0 and state.paws_sisn then
			local sh = tonumber(desync.arg.sh) or DEF_SH
			local lim = tonumber(desync.arg.shlimit) or DEF_SHLIMIT
			local offset = (tcp.th_seq - (state.paws_sisn + 1)) % SEQ_SPACE
			if sh > 0 and offset < lim and (fragment_others or state.paws_ios) then
				for off = 0, #payload - 1, sh do
					if not rawsend_payload_segmented(desync, payload:sub(off + 1, off + sh), off) then
						return VERDICT_PASS
					end
				end
				return VERDICT_DROP
			end
		end
		return VERDICT_PASS
	end

	if (ios_mode ~= "all" or not fragment_others) and #payload == 0 and bitand(flags, TH_SYN + TH_ACK) == TH_SYN and is_ios_syn(tcp) then
		state.paws_ios = true
		return VERDICT_PASS
	end

	if #payload == 0 or not state.paws_client0 or not state.paws_ok then return VERDICT_PASS end
	if state.paws_ready then return VERDICT_PASS end
	local offset = (tcp.th_seq - state.paws_client0) % SEQ_SPACE
	if not state.paws_hold then
		if offset ~= 0 or #payload <= hold then return VERDICT_PASS end
		local head = payload:sub(1, hold)
		if not rawsend_payload_segmented(desync, head) then return VERDICT_PASS end
		if not stash(state, dis, payload:sub(hold + 1), hold) then return VERDICT_PASS end
		state.paws_hold = true
		return VERDICT_DROP
	end
	if stash(state, dis, payload, 0) then return VERDICT_DROP end
	state.paws_ready = true
	flush_tail(desync, state)
	return VERDICT_PASS
end
LUAEOF
    [ "$?" -eq 0 ] || return 1
    if [ "$_dst" = "$ZAPRET2_LUA" ]; then log_success "Lua скрипт v3 записан: ${ZAPRET2_LUA}"; fi
}

# ── Профиль v2 (из Liafanx/MTProxyL) ──────────────────────────
zapret2_write_v2_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    zapret2_validate_v2 "$ZAPRET2_V2_WIN" "$ZAPRET2_V2_LEN" &&
        zapret2_validate_v2_extra "$ZAPRET2_V2_RELEASE" || return 1
    local _ios_mss=0
    [ "$ZAPRET2_IOS" != split ] || _ios_mss="$ZAPRET2_IOS_MSS"
    cat > "$_dst" << LUAEOF
-- Zapret2 MTProto fix v2 — из Liafanx/MTProxyL
local win, len, release_at = ${ZAPRET2_V2_WIN}, ${ZAPRET2_V2_LEN}, ${ZAPRET2_V2_RELEASE}
$(_zapret2_ios_lua "$_ios_mss")

local function get_wscale(options)
    local i = find_tcp_option(options, TCP_KIND_SCALE)
    local data = i and options[i].data
    return math.min(data and data:byte(1) or 0, 14)
end

local function ack_window(shift)
    local unit = 2 ^ shift
    return math.max(math.floor(win / unit + 0.5), math.floor(len / unit) + 1)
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
    [ "$?" -eq 0 ] || return 1
    if [ "$_dst" = "$ZAPRET2_LUA" ]; then log_success "Lua скрипт v2 записан: ${ZAPRET2_LUA}"; fi
}

# ── Профиль v1 (классический) ─────────────────────────────────
zapret2_write_v1_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    local _ios_mss=0
    [ "$ZAPRET2_IOS" != split ] || _ios_mss="$ZAPRET2_IOS_MSS"
    cat > "$_dst" << LUAEOF
-- Zapret2 MTProto fix v1 — disorder + badsum + window control
$(_zapret2_ios_lua "$_ios_mss")

function lets_resend(ctx, desync)
    local dis = desync.dis
    local tcp = dis.tcp
    local payload = dis.payload or ""
    local state = desync.track and desync.track.lua_state
    if not tcp then return VERDICT_PASS end
    local flags = tcp.th_flags
    if bitand(flags, TH_FIN + TH_RST) ~= 0 then return VERDICT_PASS end

    if state and not desync.outgoing and bitand(flags, TH_SYN + TH_ACK) == TH_SYN then
        state.ios = ios_mss > 0 and is_ios_syn(tcp)
        return VERDICT_PASS
    end

    if desync.outgoing then
        if bitand(flags, TH_SYN + TH_ACK) == (TH_SYN + TH_ACK) then
            if not state then return VERDICT_PASS end
            state.ack0 = tcp.th_ack
            if state.ios then
                state.ios_server_seq = (tcp.th_seq + 1) % sequence_space
                return VERDICT_PASS
            end
            tcp.th_win = ${ZAPRET2_WIN_SYNACK:-1400}
            return VERDICT_MODIFY
        end
        if state and state.ios then return ios_server_data(ctx, desync, state, tcp, payload) end
        if bitand(flags, TH_SYN + TH_ACK) == TH_ACK then
            local ack0 = state and state.ack0
            if ack0 and (tcp.th_ack - ack0 >= ${ZAPRET2_WIN_SYNACK:-1400}) then
                instance_cutoff(ctx, true)
                desync.arg.fwmark = 0x40000
                rawsend_dissect_segmented(desync)
                return VERDICT_DROP
            end
            tcp.th_win = ${ZAPRET2_WIN_ACK:-10}
            return VERDICT_MODIFY
        end
    elseif state and state.ios then
        if #payload == 0 then return VERDICT_PASS end
        return ios_client_data(ctx, state, tcp, payload)
    end

    if #payload == 0 or desync.track == nil or desync.track.pos.client.tcp.rseq ~= 1 then
        return VERDICT_PASS
    end

    local len = ${ZAPRET2_SPLIT_LEN:-400}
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
    [ "$?" -eq 0 ] || return 1
    if [ "$_dst" = "$ZAPRET2_LUA" ]; then log_success "Lua скрипт v1 записан: ${ZAPRET2_LUA}"; fi
}

# ── Диспетчер генерации Lua по текущему профилю ───────────────
zapret2_write_lua() {
    local _dst="${1:-$ZAPRET2_LUA}"
    mkdir -p "$(dirname "$_dst")" || return 1
    case "${ZAPRET2_PROFILE:-v6}" in
        v6)   zapret2_write_v6_lua "$_dst" || return 1 ;;
        v3.1) zapret2_write_v31_lua "$_dst" || return 1 ;;
        v3)   zapret2_write_paws_lua "$_dst" || return 1 ;;
        v2)   zapret2_write_v2_lua "$_dst" || return 1 ;;
        *)    zapret2_write_v1_lua "$_dst" || return 1 ;;
    esac
    chmod 644 "$_dst" 2>/dev/null || true
}
