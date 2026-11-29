--!optimize 2
--!native

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedEngine = ReplicatedStorage:WaitForChild("SharedEngine")

-- Math optimizations
local abs = math.abs
local rad = math.rad
local deg = math.deg
local clamp = math.clamp
local sqrt = math.sqrt
local clock = os.clock
local PI = math.pi
local TAU = math.pi * 2

-- Normalize angle to [-PI, PI]
local function normalizeAngle(angle: number): number
    return ((angle + PI) % TAU + TAU) % TAU - PI
end

-- Helper: Locate raw ModuleScript inside SharedEngine by signature
local function findRawModule(signatureCheck: (any) -> boolean): (ModuleScript?, any?)
    for _, desc in ipairs(SharedEngine:GetDescendants()) do
        if desc:IsA("ModuleScript") then
            local ok, result = pcall(require, desc)
            if ok and type(result) == "table" and signatureCheck(result) then
                return desc, result
            end
        end
    end
    return nil, nil
end

-- Locate RageEngine ("t")
local _, rageEngine = findRawModule(function(mod)
    return typeof(mod.GetResolvedEnemyYaw) == "function" and typeof(mod.FireAimbotEvent) == "function"
end)

assert(rageEngine, "[-] RageEngine module not found in SharedEngine")

--------------------------------------------------------------------------------
-- Resolver State & Data Structures
--------------------------------------------------------------------------------
type TargetRecord = {
    misses: number,
    hits: number,
    side: number,
    detectedMode: string,
    lastHitTime: number,
    lastMissTime: number,
    
    -- Movement & Speed
    lastPos: Vector3?,
    lastTime: number,
    speed: number,
    isMoving: boolean,
    nextLbyTime: number,

    -- Angle tracking
    lastEyeYaw: number?,
    lastEyeYawTime: number,
    defensiveTicks: number,
    preDefensiveYaw: number?,

    -- Cache
    cachedTime: number,
    cachedEyeYaw: number?,
    cachedNetTwist: number?,
    cachedYaw: number?,
    cachedTwist: number?,
}

local records: { [number]: TargetRecord } = table.create(257)

local function createRecord(): TargetRecord
    return {
        misses = 0,
        hits = 0,
        side = 1,
        detectedMode = "default",
        lastHitTime = 0,
        lastMissTime = 0,
        lastPos = nil,
        lastTime = 0,
        speed = 0,
        isMoving = false,
        nextLbyTime = 0,
        lastEyeYaw = nil,
        lastEyeYawTime = 0,
        defensiveTicks = 0,
        preDefensiveYaw = nil,
        cachedTime = 0,
        cachedEyeYaw = nil,
        cachedNetTwist = nil,
        cachedYaw = nil,
        cachedTwist = nil,
    }
end

for i = 0, 256 do
    records[i] = createRecord()
end

--------------------------------------------------------------------------------
-- Resolver Core
--------------------------------------------------------------------------------
local CustomResolver = {}

function CustomResolver.ResetResolverState(slot: number?)
    if slot then
        records[slot] = createRecord()
    else
        for i = 0, 256 do
            records[i] = createRecord()
        end
    end
end

function CustomResolver.GetResolverState(slot: number): TargetRecord?
    return records[slot]
end

function CustomResolver.GetResolvedEnemyPitch(slot: number?, rawPitch: number?): number
    local pitch = rawPitch or 0
    if pitch ~= pitch then pitch = 0 end
    return clamp(pitch, -1.55, 1.55)
end

function CustomResolver.GetResolvedEnemyYaw(
    slot: number,
    a2: number?,
    a3: any,
    enemyPos: Vector3?,
    localPos: Vector3?,
    netTwist: number?,
    currentTimeArg: number?
): (number, number)
    local curTime = currentTimeArg or clock()
    local rec = records[slot]
    if not rec then
        rec = createRecord()
        records[slot] = rec
    end

    -- Determine correct eyeYaw from parameters
    local eyeYaw = if typeof(a3) == "number" then a3 else (a2 or 0)
    if eyeYaw ~= eyeYaw then eyeYaw = 0 end

    local twist = if typeof(netTwist) == "number" and netTwist == netTwist then netTwist else 0

    -- Frame-cache check
    if rec.cachedTime > 0 
        and (curTime - rec.cachedTime < 0.015) 
        and rec.cachedEyeYaw == eyeYaw 
        and rec.cachedNetTwist == twist 
        and rec.cachedYaw 
    then
        return rec.cachedYaw, rec.cachedTwist or 0
    end

    -- 1. Velocity & Movement calculation
    if enemyPos and rec.lastPos and rec.lastTime > 0 then
        local dt = curTime - rec.lastTime
        if dt > 0.001 and dt < 0.35 then
            local dx = enemyPos.X - rec.lastPos.X
            local dz = enemyPos.Z - rec.lastPos.Z
            rec.speed = sqrt(dx * dx + dz * dz) / dt
        end
    end
    if enemyPos then
        rec.lastPos = enemyPos
        rec.lastTime = curTime
    end

    -- 2. Moving target resolution
    if rec.speed > 1.2 then
        rec.isMoving = true
        rec.nextLbyTime = curTime + 0.22
        rec.detectedMode = "moving"
        rec.cachedTime = curTime
        rec.cachedEyeYaw = eyeYaw
        rec.cachedNetTwist = twist
        rec.cachedYaw = eyeYaw
        rec.cachedTwist = 0
        return eyeYaw, 0
    else
        if rec.isMoving then
            rec.isMoving = false
            rec.nextLbyTime = curTime + 0.22
        end
    end

    -- 3. Standing LBY update window prediction (every 1.1s for 0.12s)
    if rec.nextLbyTime > 0 and curTime >= rec.nextLbyTime then
        if curTime - rec.nextLbyTime < 0.12 then
            rec.detectedMode = "lby_update"
            rec.cachedTime = curTime
            rec.cachedEyeYaw = eyeYaw
            rec.cachedNetTwist = twist
            rec.cachedYaw = eyeYaw
            rec.cachedTwist = 0
            return eyeYaw, 0
        else
            rec.nextLbyTime = curTime + 1.1
        end
    end

    -- 4. Defensive Anti-Aim (100°+ sudden flicks)
    if rec.lastEyeYaw then
        local delta = abs(normalizeAngle(eyeYaw - rec.lastEyeYaw))
        if delta > 1.65 then
            rec.defensiveTicks = 5
            if not rec.preDefensiveYaw or (curTime - rec.lastEyeYawTime > 0.4) then
                rec.preDefensiveYaw = rec.lastEyeYaw
            end
        elseif rec.defensiveTicks > 0 then
            rec.defensiveTicks -= 1
            if rec.defensiveTicks <= 0 then
                rec.preDefensiveYaw = nil
            end
        end
    end
    rec.lastEyeYaw = eyeYaw
    rec.lastEyeYawTime = curTime

    -- 5. Body Twist resolution (Inversion & Jitter filtering)
    local resolvedTwist = 0
    local resolvedYaw = eyeYaw
    local absTwist = abs(twist)

    if absTwist >= 0.05 then
        -- Primary heuristic: true body twist is inverted relative to networked fake twist
        local baseInvert = -twist

        if rec.misses == 0 then
            resolvedTwist = baseInvert
            rec.detectedMode = "twist_invert"
        else
            -- Brute-force fallback on miss
            local bruteStage = rec.misses % 4
            if bruteStage == 1 then
                resolvedTwist = twist -- Direct twist
                rec.detectedMode = "brute_direct"
            elseif bruteStage == 2 then
                local side = if baseInvert > 0 then 1 else -1
                resolvedTwist = side * 1.012290966 -- 58° desync limit
                rec.detectedMode = "brute_58deg"
            elseif bruteStage == 3 then
                local side = if baseInvert > 0 then 1 else -1
                resolvedTwist = -side * 1.46607657 -- Inverted 84° limit
                rec.detectedMode = "brute_84deg_inv"
            else
                resolvedTwist = baseInvert
                rec.detectedMode = "twist_invert"
            end
        end
        resolvedYaw = normalizeAngle(eyeYaw - resolvedTwist)
    else
        -- Zero network twist: use defensive base yaw or default side
        local baseYaw = rec.preDefensiveYaw or eyeYaw
        local side = if rec.misses % 2 == 1 then -rec.side else rec.side
        local offset = side * 1.012290966 -- 58°
        resolvedTwist = offset
        resolvedYaw = normalizeAngle(baseYaw - offset)
        rec.detectedMode = if rec.preDefensiveYaw then "defensive_counter" else "static_delta"
    end

    -- Update cache
    rec.cachedTime = curTime
    rec.cachedEyeYaw = eyeYaw
    rec.cachedNetTwist = twist
    rec.cachedYaw = resolvedYaw
    rec.cachedTwist = resolvedTwist

    return resolvedYaw, resolvedTwist
end

--------------------------------------------------------------------------------
-- Hook into RageEngine
--------------------------------------------------------------------------------
rageEngine.GetResolvedEnemyYaw = CustomResolver.GetResolvedEnemyYaw
rageEngine.GetResolvedEnemyPitch = CustomResolver.GetResolvedEnemyPitch
rageEngine.ResetResolverState = CustomResolver.ResetResolverState
rageEngine.GetResolverState = CustomResolver.GetResolverState

-- Listen to hit/miss events for bruteforce adaptation
local oldFireEvent = rageEngine.FireAimbotEvent
rageEngine.FireAimbotEvent = function(eventName, data)
    if data and data.target ~= nil then
        local rec = records[data.target]
        if rec then
            if eventName == "aim_hit" then
                rec.hits += 1
                rec.misses = 0
                rec.lastHitTime = data.time or clock()
                rec.cachedTime = 0
            elseif eventName == "aim_miss" and data.reason == "resolver" then
                rec.misses += 1
                rec.lastMissTime = data.time or clock()
                rec.cachedTime = 0
            end
        end
    end
    return oldFireEvent(eventName, data)
end

print("[+] Clean resolver successfully mounted into RageEngine")

return CustomResolver
