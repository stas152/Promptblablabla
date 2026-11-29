--!optimize 2
--!native

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedEngine = ReplicatedStorage:WaitForChild("SharedEngine")

-- Fast math references
local abs = math.abs
local rad = math.rad
local deg = math.deg
local clamp = math.clamp
local round = math.round
local sqrt = math.sqrt
local min = math.min
local clock = os.clock
local PI = math.pi
local TAU = math.pi * 2

-- Normalize angle to [-PI, PI]
local function normalizeAngle(angle: number): number
    return ((angle + PI) % TAU + TAU) % TAU - PI
end

-- Helper: Locate ModuleScript dynamically by signature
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

-- 1. Locate RageEngine ("t")
local _, rageEngine = findRawModule(function(mod)
    return typeof(mod.GetResolvedEnemyYaw) == "function" and typeof(mod.FireAimbotEvent) == "function"
end)

assert(rageEngine, "[-] RageEngine module not found in SharedEngine")

--------------------------------------------------------------------------------
-- Resolver State Machine & Records
--------------------------------------------------------------------------------
type ResolverRecord = {
    misses: number,
    cycleIndex: number,
    side: number,
    baseSide: number,
    lastHitSide: number?,
    lastHitOffsetDeg: number?,
    lastHitTime: number,
    lastMissTime: number,
    detectedMode: string,
    lastResolvedOffsetDeg: number,

    -- Kinematics & Velocity
    lastEnemyPos: Vector3?,
    lastEnemyTime: number,
    resolvedSpeed: number,
    isMoving: boolean,
    lastMoveTime: number,
    nextLbyUpdateTime: number,

    -- Eye Yaw & Defensive Flick Detection
    lastEyeYaw: number?,
    lastEyeYawTime: number,
    defensiveActive: boolean,
    defensiveTicks: number,
    preDefensiveEyeYaw: number?,
    defensiveFlickYaw: number?,

    -- Jitter Detection & Clusters
    jitterDetected: boolean,
    jitterType: string,
    jitterClusterPos: number,
    jitterClusterNeg: number,
    jitterMean: number,
    lastJitterTime: number,
    twistHistory: { number },
    twistHistoryIdx: number,
    twistHistoryCount: number,

    -- Frame Caching
    cachedTime: number,
    cachedEyeYaw: number?,
    cachedNetTwist: number?,
    cachedYaw: number?,
    cachedTwist: number?,
}

local records: { [number]: ResolverRecord } = table.create(257)

local function initRecord(): ResolverRecord
    local hist = table.create(16, 0)
    return {
        misses = 0,
        cycleIndex = 1,
        side = 1,
        baseSide = 1,
        lastHitSide = nil,
        lastHitOffsetDeg = nil,
        lastHitTime = 0,
        lastMissTime = 0,
        detectedMode = "default",
        lastResolvedOffsetDeg = 58,
        lastEnemyPos = nil,
        lastEnemyTime = 0,
        resolvedSpeed = 0,
        isMoving = false,
        lastMoveTime = 0,
        nextLbyUpdateTime = 0,
        lastEyeYaw = nil,
        lastEyeYawTime = 0,
        defensiveActive = false,
        defensiveTicks = 0,
        preDefensiveEyeYaw = nil,
        defensiveFlickYaw = nil,
        jitterDetected = false,
        jitterType = "none",
        jitterClusterPos = 1.012290966,
        jitterClusterNeg = -1.012290966,
        jitterMean = 0,
        lastJitterTime = 0,
        twistHistory = hist,
        twistHistoryIdx = 1,
        twistHistoryCount = 0,
        cachedTime = 0,
        cachedEyeYaw = nil,
        cachedNetTwist = nil,
        cachedYaw = nil,
        cachedTwist = nil,
    }
end

for i = 0, 256 do
    records[i] = initRecord()
end

--------------------------------------------------------------------------------
-- Resolver Implementation
--------------------------------------------------------------------------------
local CustomResolver = {}

function CustomResolver.ResetResolverState(slot: number?)
    if slot ~= nil then
        records[slot] = initRecord()
    else
        for i = 0, 256 do
            records[i] = initRecord()
        end
    end
end

function CustomResolver.GetResolverState(slot: number): ResolverRecord?
    return records[slot]
end

function CustomResolver.GetResolvedEnemyPitch(slot: number?, rawPitch: number?): number
    local p = rawPitch or 0
    if p ~= p then p = 0 end
    return clamp(p, -1.55, 1.55)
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
        rec = initRecord()
        records[slot] = rec
    end

    -- Resolving parameters matching engine conventions
    local eyeYaw = if typeof(a3) == "number" then a3 else (a2 or 0)
    if eyeYaw ~= eyeYaw then eyeYaw = 0 end

    local twist = if typeof(netTwist) == "number" and netTwist == netTwist then netTwist else nil
    local vDelta = normalizeAngle(eyeYaw - (a2 or 0))
    local activeTwist = twist or vDelta

    -- 1. Cache lookup
    if rec.cachedTime > 0 and (curTime - rec.cachedTime < 0.015) 
        and rec.cachedEyeYaw == eyeYaw 
        and rec.cachedNetTwist == twist 
        and rec.cachedYaw 
    then
        return rec.cachedYaw, rec.cachedTwist or 0
    end

    -- 2. Kinematic Speed Tracking
    local speed = 0
    if enemyPos and rec.lastEnemyPos and rec.lastEnemyTime > 0 then
        local dt = curTime - rec.lastEnemyTime
        if dt > 0.001 and dt < 0.35 then
            local dx = enemyPos.X - rec.lastEnemyPos.X
            local dz = enemyPos.Z - rec.lastEnemyPos.Z
            speed = sqrt(dx * dx + dz * dz) / dt
        end
    end
    if enemyPos then
        rec.lastEnemyPos = enemyPos
        rec.lastEnemyTime = curTime
        rec.resolvedSpeed = speed
    end

    -- Helper to commit and cache result
    local function commit(resYaw: number, resTwist: number, mode: string): (number, number)
        rec.cachedTime = curTime
        rec.cachedEyeYaw = eyeYaw
        rec.cachedNetTwist = twist
        rec.cachedYaw = resYaw
        rec.cachedTwist = resTwist
        rec.detectedMode = mode
        return resYaw, resTwist
    end

    -- 3. Moving target resolution (> 1.2 studs/s breaks desync)
    if speed > 1.2 then
        rec.isMoving = true
        rec.lastMoveTime = curTime
        rec.nextLbyUpdateTime = curTime + 0.22
        rec.side = 0
        rec.lastResolvedOffsetDeg = 0
        return commit(eyeYaw, 0, "moving_lby")
    else
        if rec.isMoving then
            rec.isMoving = false
            rec.nextLbyUpdateTime = curTime + 0.22
        end
    end

    -- 4. Standing LBY periodic update prediction (1.1s cycle, 0.12s window)
    if rec.nextLbyUpdateTime > 0 and curTime >= rec.nextLbyUpdateTime then
        if curTime - rec.nextLbyUpdateTime < 0.12 then
            rec.lastResolvedOffsetDeg = 0
            return commit(eyeYaw, 0, "lby_update_predict")
        else
            rec.nextLbyUpdateTime = curTime + 1.1
        end
    end

    -- 5. Defensive Anti-Aim / Flick Detection (yaw jumps > 100°)
    local yawDelta = if rec.lastEyeYaw then abs(normalizeAngle(eyeYaw - rec.lastEyeYaw)) else 0
    if yawDelta > 1.745 then
        rec.defensiveTicks = 5
        rec.defensiveActive = true
        if rec.preDefensiveEyeYaw == nil or (curTime - (rec.lastEyeYawTime or 0) > 0.4) then
            rec.preDefensiveEyeYaw = rec.lastEyeYaw
        end
        rec.defensiveFlickYaw = eyeYaw
    elseif rec.defensiveTicks > 0 then
        rec.defensiveTicks -= 1
        if rec.defensiveTicks <= 0 then
            rec.defensiveActive = false
            rec.preDefensiveEyeYaw = nil
        end
    else
        rec.defensiveActive = false
    end
    rec.lastEyeYaw = eyeYaw
    rec.lastEyeYawTime = curTime

    -- Handle Defensive flick if active
    if rec.defensiveActive and rec.preDefensiveEyeYaw then
        local defSide = if rec.side == 0 then 1 else rec.side
        local stage = rec.misses % 4
        if stage == 0 then
            local offsetDeg = defSide * 58
            local offsetRad = rad(offsetDeg)
            rec.lastResolvedOffsetDeg = offsetDeg
            return commit(normalizeAngle(rec.preDefensiveEyeYaw - offsetRad), offsetRad, "defensive_counter")
        elseif stage == 1 then
            local flickBase = rec.defensiveFlickYaw or eyeYaw
            local offsetDeg = -defSide * 58
            local offsetRad = rad(offsetDeg)
            rec.lastResolvedOffsetDeg = offsetDeg
            return commit(normalizeAngle(flickBase - offsetRad), offsetRad, "defensive_flick_inv")
        elseif stage == 2 then
            rec.lastResolvedOffsetDeg = 0
            return commit(rec.preDefensiveEyeYaw, 0, "defensive_center")
        else
            local offsetDeg = -defSide * 86
            local offsetRad = rad(offsetDeg)
            rec.lastResolvedOffsetDeg = offsetDeg
            return commit(normalizeAngle(rec.preDefensiveEyeYaw - offsetRad), offsetRad, "defensive_86deg")
        end
    end

    -- 6. Jitter Analysis (Track sign switches in 16-tick sliding window)
    rec.twistHistory[rec.twistHistoryIdx] = activeTwist
    rec.twistHistoryIdx = (rec.twistHistoryIdx % 16) + 1
    rec.twistHistoryCount = min(16, rec.twistHistoryCount + 1)

    local count = rec.twistHistoryCount
    if count >= 4 then
        local signFlips = 0
        local posSum, posCount = 0, 0
        local negSum, negCount = 0, 0
        local totalSum = 0
        local lastSign = 0

        for j = 1, count do
            local val = rec.twistHistory[j]
            totalSum += val
            local curSign = if val > 0.08 then 1 elseif val < -0.08 then -1 else 0
            if curSign > 0 then
                posSum += val
                posCount += 1
            elseif curSign < 0 then
                negSum += val
                negCount += 1
            end
            if lastSign ~= 0 and curSign ~= 0 and curSign ~= lastSign then
                signFlips += 1
            end
            if curSign ~= 0 then
                lastSign = curSign
            end
        end

        local flipRatio = signFlips / (count - 1)
        if signFlips >= 2 and posCount > 0 and negCount > 0 then
            rec.jitterDetected = true
            rec.lastJitterTime = curTime
            rec.jitterMean = totalSum / count
            rec.jitterClusterPos = posSum / posCount
            rec.jitterClusterNeg = negSum / negCount
            rec.jitterType = if flipRatio > 0.65 then "2way" elseif flipRatio > 0.35 then "delayed" else "random"
        elseif curTime - (rec.lastJitterTime or 0) > 1.2 then
            rec.jitterDetected = false
            rec.jitterType = "none"
        end
    end

    -- 7. Jitter Resolver Logic
    if rec.jitterDetected and rec.jitterType ~= "none" then
        local jStage = rec.misses % 5
        local posDeg = round(deg(rec.jitterClusterPos or 1.01229))
        local negDeg = round(deg(rec.jitterClusterNeg or -1.01229))
        local resolvedOffsetDeg = 58

        if jStage == 0 then
            if rec.jitterType == "2way" and rec.lastHitOffsetDeg ~= nil and (curTime - (rec.lastHitTime or 0) < 0.25) then
                resolvedOffsetDeg = -rec.lastHitOffsetDeg
                rec.detectedMode = "jitter_phase_flip"
            elseif rec.lastHitOffsetDeg ~= nil and (curTime - (rec.lastHitTime or 0) < 4) then
                resolvedOffsetDeg = rec.lastHitOffsetDeg
                rec.detectedMode = "jitter_hit_memory"
            else
                local sign = if twist and twist > 0.08 then 1 elseif twist and twist < -0.08 then -1 else 1
                resolvedOffsetDeg = if sign > 0 then -posDeg else -negDeg
                rec.detectedMode = "jitter_phase_predict"
            end
        elseif jStage == 1 then
            if rec.jitterType == "2way" then
                local sign = if twist and twist > 0.08 then 1 elseif twist and twist < -0.08 then -1 else 1
                resolvedOffsetDeg = if sign > 0 then negDeg else posDeg
            else
                resolvedOffsetDeg = if (rec.lastResolvedOffsetDeg or 58) > 0 then negDeg else posDeg
            end
            rec.detectedMode = "jitter_2way_recover"
        elseif jStage == 2 then
            resolvedOffsetDeg = if (rec.lastResolvedOffsetDeg or 58) > 0 then negDeg else posDeg
            rec.detectedMode = "jitter_cluster_flip"
        elseif jStage == 3 then
            resolvedOffsetDeg = clamp(round(deg(-(rec.jitterMean or 0))), -35, 35)
            rec.detectedMode = "jitter_center_mean"
        else
            resolvedOffsetDeg = if (rec.baseSide or 1) > 0 then 84 else -84
            rec.detectedMode = "jitter_max_limit"
        end

        rec.lastResolvedOffsetDeg = resolvedOffsetDeg
        local radOffset = rad(resolvedOffsetDeg)
        return commit(normalizeAngle(eyeYaw - radOffset), radOffset, rec.detectedMode)
    end

    -- 8. Standard / Asymmetrical Desync Resolver
    local deltaDeg = if twist and abs(twist) >= 1.25 then 86 else 58
    local finalOffsetDeg = deltaDeg

    -- Hit memory TTL (5 seconds)
    if rec.misses == 0 and rec.lastHitSide ~= nil and (curTime - (rec.lastHitTime or 0) < 5) then
        rec.side = rec.lastHitSide
        rec.baseSide = rec.side
        finalOffsetDeg = rec.lastHitOffsetDeg or (rec.side * deltaDeg)
        rec.detectedMode = "memory_hit"
    elseif twist and abs(twist) >= 0.12 then
        -- Exact net twist inversion
        local exactDeg = clamp(round(deg(-twist)), -86, 86)
        local sign = if twist > 0 then -1 else 1
        rec.side = sign
        rec.baseSide = sign

        if rec.misses == 0 then
            finalOffsetDeg = exactDeg
            rec.detectedMode = "net_twist_exact"
        else
            -- Structured recovery on miss without breaking steady angles
            local brute = rec.misses % 5
            if brute == 1 then
                finalOffsetDeg = -sign * deltaDeg
                rec.detectedMode = "flip_limit"
            elseif brute == 2 then
                finalOffsetDeg = sign * 84
                rec.detectedMode = "max_limit_84"
            elseif brute == 3 then
                finalOffsetDeg = -sign * 84
                rec.detectedMode = "max_limit_inv_84"
            elseif brute == 4 then
                finalOffsetDeg = 0
                rec.detectedMode = "center_zero"
            else
                finalOffsetDeg = exactDeg
                rec.detectedMode = "net_twist_exact"
            end
        end
    else
        -- Zero/low delta fallback
        if abs(vDelta) > 0.25 then
            local vSign = if vDelta > 0.25 then -1 else 1
            rec.side = vSign
            rec.baseSide = vSign
            finalOffsetDeg = vSign * deltaDeg
            rec.detectedMode = "vdelta_direct"
        else
            rec.side = rec.baseSide or 1
            finalOffsetDeg = rec.side * deltaDeg
            rec.detectedMode = "stand_default"
        end
    end

    rec.lastResolvedOffsetDeg = finalOffsetDeg
    local offsetRad = rad(finalOffsetDeg)
    return commit(normalizeAngle(eyeYaw - offsetRad), offsetRad, rec.detectedMode)
end

--------------------------------------------------------------------------------
-- RageEngine Mounting & Event Listener
--------------------------------------------------------------------------------
rageEngine.GetResolvedEnemyYaw = CustomResolver.GetResolvedEnemyYaw
rageEngine.GetResolvedEnemyPitch = CustomResolver.GetResolvedEnemyPitch
rageEngine.ResetResolverState = CustomResolver.ResetResolverState
rageEngine.GetResolverState = CustomResolver.GetResolverState

local originalFireEvent = rageEngine.FireAimbotEvent
rageEngine.FireAimbotEvent = function(eventName, data)
    if data and data.target ~= nil then
        local rec = records[data.target]
        if rec then
            if eventName == "aim_hit" then
                rec.misses = 0
                rec.cycleIndex = 1
                rec.lastHitSide = rec.side
                rec.lastHitOffsetDeg = rec.lastResolvedOffsetDeg
                rec.lastHitTime = data.time or clock()
                rec.cachedTime = 0
            elseif eventName == "aim_miss" and data.reason == "resolver" then
                rec.misses += 1
                rec.cycleIndex += 1
                rec.lastMissTime = data.time or clock()
                rec.cachedTime = 0
            end
        end
    end
    return originalFireEvent(eventName, data)
end

print("[+] Clean resolver successfully mounted into RageEngine")

return CustomResolver
