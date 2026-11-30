-- Penablox Recode Custom Resolver
-- Tailored to AntiAimEngine (84 deg limits, moving desync) and RageEngine plist overrides

local resolver_tab = menu.new_tab("Resolver", "rbxassetid://10734975692")
local main_sec = resolver_tab:new_section("Resolver Settings", "Left")
local extra_sec = resolver_tab:new_section("Debug & Failsafes", "Right")

local opt_enabled = main_sec:new_toggle("Enable Custom Resolver", true)
local opt_mode = main_sec:new_combobox("Mode", { "Adaptive", "Freestanding", "Brute-force" }, "Adaptive")
local opt_moving = main_sec:new_toggle("Resolve Moving Desync", true)
local opt_defensive = main_sec:new_toggle("Defensive Yaw/Pitch Fix", true)
local opt_jitter = main_sec:new_toggle("Anti-Jitter Detection", true)
local opt_baim = main_sec:new_slider("BAim After Misses", 0, 5, 2, 0, " misses")

local opt_safepoint = extra_sec:new_toggle("Safe Point on Jitter/Miss", true)
local opt_hud = extra_sec:new_toggle("Show Status HUD", true)

-- Create Drawing text objects once outside the paint callback
local hud_status = Drawing.new("Text")
hud_status.Size = 14
hud_status.Font = Drawing.Fonts.UI
hud_status.Outline = true
hud_status.Transparency = 1
hud_status.Visible = false

local hud_target = Drawing.new("Text")
hud_target.Size = 13
hud_target.Font = Drawing.Fonts.UI
hud_target.Outline = true
hud_target.Transparency = 1
hud_target.Visible = false

-- Brute-force sequence tailored to AntiAimEngine's 84 deg cap
local BRUTE_OFFSETS = { 84, -84, 58, -58, 0, 29, -29 }

type TargetRecord = {
    misses: number,
    stage: number,
    side: number,
    last_offset: number,
    last_mode: string,
    last_hit_offset: number?,
    last_hit_time: number,
    prev_eye_yaw: number?,
    pre_def_yaw: number?,
    def_ticks: number,
    stable_pitch: number?,
    pitch_flick_ticks: number,
    yaw_deltas: { number },
    jitter_detected: boolean,
    fs_side: number,
    fs_time: number,
}

local records: { [number]: TargetRecord } = {}

local function normalize_deg(angle: number): number
    return ((angle + 180) % 360 + 360) % 360 - 180
end

local function get_record(slot: number): TargetRecord
    local rec = records[slot]
    if not rec then
        rec = {
            misses = 0,
            stage = 1,
            side = 1,
            last_offset = 0,
            last_mode = "idle",
            last_hit_offset = nil,
            last_hit_time = 0,
            prev_eye_yaw = nil,
            pre_def_yaw = nil,
            def_ticks = 0,
            stable_pitch = nil,
            pitch_flick_ticks = 0,
            yaw_deltas = {},
            jitter_detected = false,
            fs_side = 0,
            fs_time = 0,
        }
        records[slot] = rec
    end
    return rec
end

local function reset_all_records()
    table.clear(records)
    plist.reset_all()
end

extra_sec:new_button("Reset Resolver Data", function()
    reset_all_records()
    notify("Resolver", "Cleared all resolver records", 2, false)
end)

-- Compute freestanding side using trace.line occlusion checks
local function get_freestanding_side(rec: TargetRecord, local_pos: Vector3, enemy_head: Vector3, now: number): number
    if now - rec.fs_time < 0.06 then
        return rec.fs_side
    end
    rec.fs_time = now

    local flat = Vector3.new(enemy_head.X - local_pos.X, 0, enemy_head.Z - local_pos.Z)
    if flat.Magnitude < 0.5 then
        rec.fs_side = 0
        return 0
    end

    local fwd = flat.Unit
    local right = Vector3.new(-fwd.Z, 0, fwd.X)
    local frac_left = trace.line(local_pos, enemy_head - right * 2.1)
    local frac_right = trace.line(local_pos, enemy_head + right * 2.1)

    if frac_left < 0.92 and frac_right >= 0.92 then
        rec.fs_side = 1
    elseif frac_right < 0.92 and frac_left >= 0.92 then
        rec.fs_side = -1
    else
        rec.fs_side = 0
    end
    return rec.fs_side
end

-- Update jitter detector using a sliding window of yaw deltas
local function update_jitter_state(rec: TargetRecord, yaw_delta: number)
    table.insert(rec.yaw_deltas, yaw_delta)
    if #rec.yaw_deltas > 10 then
        table.remove(rec.yaw_deltas, 1)
    end

    if #rec.yaw_deltas < 4 then
        rec.jitter_detected = false
        return
    end

    local reversals = 0
    local prev_sign = 0
    for i = 1, #rec.yaw_deltas do
        local d = rec.yaw_deltas[i]
        local sign = if d > 25 then 1 elseif d < -25 then -1 else 0
        if sign ~= 0 then
            if prev_sign ~= 0 and sign ~= prev_sign then
                reversals += 1
            end
            prev_sign = sign
        end
    end

    rec.jitter_detected = reversals >= 3
end

-- Combat callbacks
client.set_event_callback("aim_hit", function(e)
    if not e or e.target == nil then return end
    local rec = get_record(e.target)
    rec.misses = 0
    rec.stage = 1
    rec.last_hit_offset = rec.last_offset
    rec.last_hit_time = globals.realtime()
end)

client.set_event_callback("aim_miss", function(e)
    if not e or e.target == nil then return end
    local rec = get_record(e.target)
    if e.reason == "resolver" then
        rec.misses += 1
        rec.stage = (rec.stage % #BRUTE_OFFSETS) + 1
        rec.side = -rec.side
    end
end)

client.set_event_callback("player_spawn", function(e)
    if e and e.slot ~= nil then
        records[e.slot] = nil
        plist.reset(e.slot)
    end
end)

client.set_event_callback("round_start", function()
    reset_all_records()
end)

-- 64Hz resolver simulation loop
events.on_tick(function()
    if not opt_enabled:get() then
        plist.reset_all()
        return
    end

    local local_player = entity.get_local_player()
    if not local_player then return end

    local local_eye = entity.get_player_hitbox_position(local_player, "head")
    if not local_eye then
        local lp_pos = entity.get_player_position(local_player)
        if lp_pos then
            local_eye = lp_pos + Vector3.new(0, 4.5, 0)
        end
    end

    local now = globals.realtime()
    local mode = opt_mode:get()
    local baim_threshold = opt_baim:get()
    local enemies = entity.get_enemies()

    for _, enemy in ipairs(enemies) do
        local slot = entity.get_player_slot(enemy)
        if slot == nil then continue end

        if not entity.is_alive(enemy) then
            plist.reset(enemy)
            continue
        end

        local rec = get_record(slot)
        local info = entity.get_info(enemy)
        local anim = entity.get_anim_state(enemy)
        local pitch_deg, eye_yaw_deg = entity.get_player_angles_deg(enemy)
        if not eye_yaw_deg then
            eye_yaw_deg = (anim and anim.eye_angles_y) or (info and info.yaw) or 0
        end
        pitch_deg = pitch_deg or 0

        local speed = (info and info.speed) or movement.get_speed(enemy) or 0
        local net_desync = (anim and anim.desync) or (info and info.desync_delta) or 0

        -- Track yaw delta for jitter and defensive flick detection
        local yaw_delta = if rec.prev_eye_yaw ~= nil then normalize_deg(eye_yaw_deg - rec.prev_eye_yaw) else 0
        update_jitter_state(rec, yaw_delta)

        if opt_defensive:get() then
            -- Detect >100 deg defensive yaw flicks
            if rec.prev_eye_yaw ~= nil and math.abs(yaw_delta) > 100 then
                if rec.def_ticks <= 0 then
                    rec.pre_def_yaw = rec.prev_eye_yaw
                end
                rec.def_ticks = 6
            elseif rec.def_ticks > 0 then
                rec.def_ticks -= 1
                if rec.def_ticks <= 0 then
                    rec.pre_def_yaw = nil
                end
            end

            -- Detect sudden defensive pitch flicks (e.g. Down -> Up/Zero)
            if rec.stable_pitch == nil then
                rec.stable_pitch = pitch_deg
            elseif math.abs(pitch_deg - rec.stable_pitch) > 55 and rec.pitch_flick_ticks == 0 then
                rec.pitch_flick_ticks = 5
            elseif rec.pitch_flick_ticks > 0 then
                rec.pitch_flick_ticks -= 1
            else
                rec.stable_pitch = rec.stable_pitch + (pitch_deg - rec.stable_pitch) * 0.25
            end
        else
            rec.def_ticks = 0
            rec.pitch_flick_ticks = 0
        end

        rec.prev_eye_yaw = eye_yaw_deg

        -- Apply defensive pitch correction when flicking
        if rec.pitch_flick_ticks > 0 and rec.stable_pitch ~= nil then
            plist.set(enemy, "Force pitch", true)
            plist.set(enemy, "Force pitch value", rec.stable_pitch)
        else
            plist.set(enemy, "Force pitch", false)
        end

        -- Determine yaw resolution strategy
        local use_abs_yaw = false
        local abs_yaw = eye_yaw_deg
        local resolved_offset = 0

        if rec.def_ticks > 0 and rec.pre_def_yaw ~= nil then
            -- Counter defensive yaw flick using pre-flick yaw + brute step
            use_abs_yaw = true
            local def_step = if rec.misses == 0 then 0 else BRUTE_OFFSETS[(rec.misses - 1) % #BRUTE_OFFSETS + 1]
            abs_yaw = normalize_deg(rec.pre_def_yaw - def_step)
            resolved_offset = def_step
            rec.last_mode = "defensive"
        elseif mode == "Brute-force" then
            resolved_offset = BRUTE_OFFSETS[rec.stage]
            rec.last_mode = "brute"
        elseif opt_jitter:get() and rec.jitter_detected then
            -- Counter 2-way/center jitter: center on first shot, brute clusters on misses
            local jitter_seq = { 0, 58, -58, 84, -84 }
            resolved_offset = jitter_seq[(rec.misses % #jitter_seq) + 1]
            rec.last_mode = "jitter"
        elseif speed > 1.2 and opt_moving:get() then
            -- Fix RageEngine's 0-deg moving_lby flaw: keep resolving desync while moving
            if rec.misses == 0 then
                if math.abs(net_desync) >= 8 then
                    resolved_offset = math.clamp(math.round(-net_desync), -84, 84)
                    rec.last_mode = "move_net"
                elseif rec.last_hit_offset ~= nil and (now - rec.last_hit_time) < 5 then
                    resolved_offset = rec.last_hit_offset
                    rec.last_mode = "move_mem"
                else
                    resolved_offset = rec.side * 84
                    rec.last_mode = "move_pred"
                end
            else
                resolved_offset = BRUTE_OFFSETS[rec.stage]
                rec.last_mode = "move_brute"
            end
        else
            -- Standing / Freestanding / Adaptive logic
            local enemy_head = entity.get_player_hitbox_position(enemy, "head")
            local fs = if (local_eye and enemy_head) then get_freestanding_side(rec, local_eye, enemy_head, now) else 0

            if rec.misses == 0 then
                if mode == "Freestanding" and fs ~= 0 then
                    resolved_offset = fs * 84
                    rec.last_mode = "freestand"
                elseif rec.last_hit_offset ~= nil and (now - rec.last_hit_time) < 5 then
                    resolved_offset = rec.last_hit_offset
                    rec.last_mode = "memory"
                elseif math.abs(net_desync) >= 8 then
                    resolved_offset = math.clamp(math.round(-net_desync), -84, 84)
                    rec.last_mode = "net_twist"
                elseif fs ~= 0 then
                    resolved_offset = fs * 84
                    rec.last_mode = "freestand"
                else
                    resolved_offset = rec.side * 58
                    rec.last_mode = "default"
                end
            else
                resolved_offset = BRUTE_OFFSETS[rec.stage]
                rec.last_mode = "brute"
            end
        end

        rec.last_offset = resolved_offset

        -- Apply yaw override via plist
        plist.set(enemy, "Force body yaw", true)
        if use_abs_yaw then
            plist.set(enemy, "Override yaw", abs_yaw)
        else
            plist.set(enemy, "Override yaw", nil)
            plist.set(enemy, "Override yaw offset", resolved_offset)
        end

        -- Force BAim and Safe Point when needed
        if baim_threshold > 0 and rec.misses >= baim_threshold then
            plist.set(enemy, "Override prefer body aim", "Force")
        else
            plist.set(enemy, "Override prefer body aim", "-")
        end

        if opt_safepoint:get() and ((rec.jitter_detected and rec.misses >= 1) or rec.misses >= 2) then
            plist.set(enemy, "Override safe point", "Force")
        else
            plist.set(enemy, "Override safe point", "-")
        end
    end
end)

-- Update pre-created Drawing objects inside paint
client.set_event_callback("paint", function()
    local show = opt_enabled:get() and opt_hud:get()
    if not show then
        hud_status.Visible = false
        hud_target.Visible = false
        return
    end

    local _, sh = render.screen_size()
    local base_y = sh * 0.56

    hud_status.Text = `CUSTOM RESOLVER [{string.upper(opt_mode:get())}]`
    hud_status.Color = color(0, 255, 160)
    hud_status.Position = vector(18, base_y)
    hud_status.Visible = true

    local cur = rage.get_target()
    if cur and cur.slot ~= nil then
        local rec = get_record(cur.slot)
        local name = (cur.player and cur.player.Name) or `Slot {cur.slot}`
        hud_target.Text = `Target: {name} | Mode: {rec.last_mode} | Off: {rec.last_offset}° | Miss: {rec.misses}`
        hud_target.Color = if rec.misses > 0 then color(255, 110, 90) else color(230, 235, 245)
        hud_target.Position = vector(18, base_y + 18)
        hud_target.Visible = true
    else
        hud_target.Visible = false
    end
end)

client.set_event_callback("shutdown", function()
    plist.reset_all()
    hud_status:Destroy()
    hud_target:Destroy()
end)
