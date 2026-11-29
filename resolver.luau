local Players = game:GetService("Players")

local abs = math.abs
local acos = math.acos
local rad = math.rad
local deg = math.deg
local sqrt = math.sqrt
local clamp = math.clamp
local round = math.round
local min = math.min
local max = math.max

local TICK_INTERVAL = 1 / 64
local DEFAULT_MAX_FOV = 180
local DEFAULT_MAX_DISTANCE = 1000
local TARGET_SWITCH_HYSTERESIS = 3
local BRUTE_ANGLES = { 84, -84, 58, -58, 29, -29, 0 }

local function normalizeDeg(angle)
	return (angle + 180) % 360 - 180
end

local function createRecord()
	return {
		lastUpdateTime = 0,
		misses = 0,
		prevMisses = 0,
		bruteIndex = 1,
		missTwist = 0,
		lastSide = 1,
		isMoving = false,
		nextLbyTime = 0,
		prevPos = nil,
		prevPosTime = 0,
		lastEyeYaw = nil,
		lastEyePitch = nil,
		stablePitch = -70,
		upPitchStreak = 0,
		pitchDefTicks = 0,
		yawDefTicks = 0,
		preDefensiveYaw = nil,
		altDefensiveYaw = nil,
		yawOscCount = 0,
		prevDeltaYaw = 0,
		defYawActive = false,
		defYawConfirmed = false,
		defYawOffset = nil,
		defYawPhase = 0,
		defYawAnchorMisses = 0,
		flickMode = 1,
		flickMissStreak = 0,
		flickTotalMisses = 0,
		lastWasFlickedTick = false,
		lastShotMode = nil,
		lastDefOffset = nil,
		lastDefRawTwist = nil,
		spinCount = 0,
		spinDelta = 0,
		mode = "ZERO",
		resolvedOffset = 0,
		resolvedPitchRad = nil,
		lockedOffset = nil,
	}
end

local function pickInitialBruteIndex(missedOffset)
	local preferFlip = abs(missedOffset) >= 15
	for i = 1, #BRUTE_ANGLES do
		local candidate = BRUTE_ANGLES[i]
		if abs(normalizeDeg(candidate - missedOffset)) >= 30 then
			if not preferFlip or (candidate * missedOffset) <= 0 then
				return i
			end
		end
	end
	return 1
end

local function stepResolver(rec, now, enemyPos, eyeYaw, eyePitch, rawTwist)
	rawTwist = rawTwist or 0

	-- Process hit/miss feedback before rec.misses is mutated
	if rec.lastShotMode == "DEF_YAW" then
		if rec.misses == 0 then
			rec.defYawConfirmed = true
			rec.defYawOffset = rec.lastDefOffset
			rec.defYawAnchorMisses = 0
			rec.flickMissStreak = 0
			rec.flickTotalMisses = 0
		elseif rec.misses > rec.prevMisses then
			if rec.defYawConfirmed and rec.lastWasFlickedTick then
				-- Keep confirmed base yaw during flicks; cycle flick strategy instead
				rec.flickMissStreak = rec.flickMissStreak + 1
				rec.flickTotalMisses = rec.flickTotalMisses + 1
				if rec.flickMissStreak >= 2 then
					rec.flickMode = (rec.flickMode % 4) + 1
					rec.flickMissStreak = 0
				end
				if rec.flickTotalMisses >= 10 then
					rec.defYawConfirmed = false
					rec.defYawOffset = nil
					rec.flickTotalMisses = 0
				end
			else
				rec.defYawAnchorMisses = rec.defYawAnchorMisses + 1
				rec.defYawConfirmed = false
				rec.defYawOffset = nil
				rec.defYawPhase = rec.defYawPhase + 1
			end
		end
	elseif rec.lastShotMode ~= nil and rec.misses > rec.prevMisses and rec.yawDefTicks > 0 then
		-- Standard mode missed while yaw flick is active; latch DEF_YAW
		rec.defYawActive = true
	end

	-- Calculate horizontal movement speed
	local posSpeed = 0
	if rec.prevPos then
		local dtPos = now - rec.prevPosTime
		if dtPos > 0.005 and dtPos < 0.35 then
			local dx = enemyPos.X - rec.prevPos.X
			local dz = enemyPos.Z - rec.prevPos.Z
			posSpeed = sqrt(dx * dx + dz * dz) / dtPos
		end
	end
	rec.prevPos = enemyPos
	rec.prevPosTime = now

	if abs(rawTwist) >= 8 then
		rec.lastSide = (rawTwist > 0) and -1 or 1
	end

	-- A. Defensive Pitch Detection
	local deltaPitch = 0
	if rec.lastEyePitch ~= nil then
		deltaPitch = eyePitch - rec.lastEyePitch
	end
	rec.lastEyePitch = eyePitch

	if abs(deltaPitch) < 35 then
		if eyePitch <= 20 then
			rec.stablePitch = eyePitch
			rec.upPitchStreak = 0
		else
			rec.upPitchStreak = rec.upPitchStreak + 1
			if rec.upPitchStreak >= 8 then
				rec.stablePitch = eyePitch
			end
		end
	else
		rec.upPitchStreak = 0
	end

	if abs(deltaPitch) >= 45 or (rec.stablePitch <= -35 and eyePitch >= 20) then
		rec.pitchDefTicks = 5
	elseif rec.pitchDefTicks > 0 then
		rec.pitchDefTicks = rec.pitchDefTicks - 1
	end

	-- B. Defensive Yaw Flick Detection (with spin filter & oscillation tracking)
	local deltaYaw = 0
	if rec.lastEyeYaw ~= nil then
		deltaYaw = normalizeDeg(eyeYaw - rec.lastEyeYaw)
	end
	local absDeltaYaw = abs(deltaYaw)

	if rec.lastEyeYaw ~= nil then
		if absDeltaYaw >= 15 and absDeltaYaw <= 95 then
			if rec.prevDeltaYaw ~= 0 and (deltaYaw * rec.prevDeltaYaw) < 0 then
				rec.yawOscCount = min(rec.yawOscCount + 1, 6)
			end
			rec.prevDeltaYaw = deltaYaw
		elseif absDeltaYaw < 5 then
			rec.yawOscCount = 0
			rec.prevDeltaYaw = 0
		end
	end

	if absDeltaYaw >= 10 and absDeltaYaw <= 90 then
		if rec.spinCount == 0 or (deltaYaw * rec.spinDelta > 0 and abs(deltaYaw - rec.spinDelta) < 25) then
			rec.spinCount = min(rec.spinCount + 1, 10)
		else
			rec.spinCount = 1
		end
		rec.spinDelta = deltaYaw
	else
		rec.spinCount = max(0, rec.spinCount - 1)
	end

	if rec.lastEyeYaw ~= nil and absDeltaYaw > 105 and rec.spinCount < 3 then
		if rec.yawDefTicks == 0 or rec.preDefensiveYaw == nil then
			if rec.yawOscCount >= 1 or rec.misses >= 2 then
				rec.preDefensiveYaw = eyeYaw
				rec.altDefensiveYaw = rec.lastEyeYaw
			else
				rec.preDefensiveYaw = rec.lastEyeYaw
				rec.altDefensiveYaw = eyeYaw
			end
			rec.defYawPhase = 0
			rec.defYawAnchorMisses = 0
			rec.defYawConfirmed = false
			rec.defYawOffset = nil
			rec.flickMode = 1
			rec.flickMissStreak = 0
			rec.flickTotalMisses = 0
		elseif not rec.defYawConfirmed and rec.defYawAnchorMisses >= 1 then
			local diffFromPre = abs(normalizeDeg(eyeYaw - rec.preDefensiveYaw))
			local lastDiffFromPre = abs(normalizeDeg(rec.lastEyeYaw - rec.preDefensiveYaw))
			if diffFromPre > 15 and diffFromPre < 90 and lastDiffFromPre > 105 then
				rec.altDefensiveYaw = rec.preDefensiveYaw
				rec.preDefensiveYaw = rec.lastEyeYaw
				rec.defYawAnchorMisses = 0
				rec.defYawPhase = 0
			end
		end
		rec.yawDefTicks = 8
	elseif rec.yawDefTicks > 0 then
		if rec.preDefensiveYaw ~= nil and absDeltaYaw < 20 and abs(normalizeDeg(eyeYaw - rec.preDefensiveYaw)) < 35 then
			rec.preDefensiveYaw = eyeYaw
		end
		rec.yawDefTicks = rec.yawDefTicks - 1
		if rec.yawDefTicks == 0 then
			rec.preDefensiveYaw = nil
			rec.altDefensiveYaw = nil
			rec.defYawActive = false
			rec.defYawConfirmed = false
			rec.defYawOffset = nil
			rec.defYawPhase = 0
			rec.defYawAnchorMisses = 0
			rec.flickMode = 1
			rec.flickMissStreak = 0
			rec.flickTotalMisses = 0
		end
	end
	rec.lastEyeYaw = eyeYaw

	-- Reset stale brute state when network twist switches significantly
	if rec.misses > 0 and abs(rawTwist) >= 8 and abs(normalizeDeg(rawTwist - rec.missTwist)) > 20 then
		rec.misses = 0
		rec.bruteIndex = 1
	end

	local hasTwist = abs(rawTwist) >= 8
	if hasTwist and rec.lastDefRawTwist ~= nil and abs(normalizeDeg(rawTwist - rec.lastDefRawTwist)) > 20 then
		rec.defYawConfirmed = false
		rec.defYawOffset = nil
		rec.defYawPhase = 0
	end

	local useBrute = (rec.misses >= 2) or (rec.misses >= 1 and not hasTwist)
	local useDefYaw = rec.yawDefTicks > 0
		and rec.preDefensiveYaw ~= nil
		and (not hasTwist or rec.defYawActive or rec.misses >= 1)

	local finalOffset = 0
	local triedDefOffset = nil
	local isFlickedTick = false

	if useDefYaw then
		local twistGuess = hasTwist and clamp(round(-rawTwist), -84, 84) or 0
		local candidateOffsets
		if hasTwist then
			candidateOffsets = { -twistGuess, twistGuess, 0 }
		else
			candidateOffsets = {
				-rec.lastSide * 58,
				-rec.lastSide * 84,
				rec.lastSide * 58,
				rec.lastSide * 84,
				0,
			}
		end

		if not rec.defYawConfirmed and rec.defYawAnchorMisses >= #candidateOffsets and rec.altDefensiveYaw ~= nil then
			local prev = rec.preDefensiveYaw
			rec.preDefensiveYaw = rec.altDefensiveYaw
			rec.altDefensiveYaw = prev
			rec.defYawAnchorMisses = 0
			rec.defYawPhase = 0
		end

		rec.mode = "DEF_YAW"
		rec.defYawActive = true

		local preYaw = rec.preDefensiveYaw
		local defOffset
		if rec.defYawConfirmed and rec.defYawOffset ~= nil then
			defOffset = rec.defYawOffset
		else
			local idx = (rec.defYawPhase % #candidateOffsets) + 1
			defOffset = candidateOffsets[idx]
		end
		triedDefOffset = defOffset

		local targetBase = normalizeDeg(preYaw + defOffset)
		local anchorYawOffset = round(normalizeDeg(eyeYaw - targetBase))
		isFlickedTick = abs(normalizeDeg(eyeYaw - preYaw)) > 45

		if rec.defYawConfirmed and isFlickedTick then
			if rec.flickMode == 1 then
				finalOffset = anchorYawOffset
			elseif rec.flickMode == 2 then
				finalOffset = clamp(anchorYawOffset, -84, 84)
			elseif rec.flickMode == 3 then
				finalOffset = (defOffset ~= 0) and (-defOffset) or twistGuess
			else
				finalOffset = (defOffset ~= 0) and defOffset or -twistGuess
			end
		else
			finalOffset = anchorYawOffset
		end
	elseif useBrute then
		rec.mode = "BRUTE"
		finalOffset = BRUTE_ANGLES[rec.bruteIndex] or 0
	elseif posSpeed > 1.2 then
		rec.isMoving = true
		rec.nextLbyTime = now + 0.22
		rec.lockedOffset = nil
		rec.mode = "MOVE"
		finalOffset = clamp(round(-rawTwist), -84, 84)
	elseif hasTwist then
		rec.isMoving = false
		rec.lockedOffset = nil
		rec.mode = (rec.pitchDefTicks > 0) and "DEF_PITCH" or "TWIST"
		finalOffset = clamp(round(-rawTwist), -84, 84)
	elseif rec.lockedOffset ~= nil then
		-- Keep the brute-forced offset that already landed a head hit
		rec.isMoving = false
		rec.mode = "BRUTE_LOCK"
		finalOffset = rec.lockedOffset
	elseif rec.isMoving then
		rec.isMoving = false
		rec.nextLbyTime = now + 0.22
		rec.mode = "LBY_STOP"
		finalOffset = 0
	elseif rec.nextLbyTime > 0 and now >= rec.nextLbyTime then
		local delta = now - rec.nextLbyTime
		if delta < 0.12 then
			rec.nextLbyTime = now + 1.1
			rec.mode = "LBY_STEP"
			finalOffset = 0
		else
			rec.nextLbyTime = (delta < 0.5) and (now + 1.1) or 0
			rec.mode = (rec.pitchDefTicks > 0) and "DEF_PITCH" or "ZERO"
			finalOffset = clamp(round(-rawTwist), -84, 84)
		end
	else
		rec.mode = (rec.pitchDefTicks > 0) and "DEF_PITCH" or "ZERO"
		finalOffset = clamp(round(-rawTwist), -84, 84)
	end

	rec.resolvedOffset = finalOffset
	rec.prevMisses = rec.misses
	rec.lastShotMode = rec.mode
	rec.lastDefOffset = triedDefOffset
	rec.lastDefRawTwist = rawTwist
	rec.lastWasFlickedTick = isFlickedTick

	local forcedPitchRad = nil
	if rec.pitchDefTicks > 0 then
		forcedPitchRad = clamp(rad(round(rec.stablePitch)), -1.55, 1.55)
	end
	rec.resolvedPitchRad = forcedPitchRad

	return finalOffset, forcedPitchRad
end

local function registerHit(rec, isHeadHit)
	if not rec then
		return
	end
	if isHeadHit and rec.mode == "BRUTE" then
		rec.lockedOffset = rec.resolvedOffset
	end
	rec.misses = 0
	rec.bruteIndex = 1
end

local function registerMiss(rec, rawTwist)
	if not rec then
		return
	end
	rec.lockedOffset = nil
	rec.misses = rec.misses + 1
	rec.missTwist = rawTwist or 0
	if rec.mode ~= "BRUTE" then
		rec.bruteIndex = pickInitialBruteIndex(rec.resolvedOffset)
	else
		rec.bruteIndex = (rec.bruteIndex % #BRUTE_ANGLES) + 1
	end
end

local records = {}
local currentTarget = nil

Players.PlayerRemoving:Connect(function(player)
	records[player] = nil
	if currentTarget == player then
		currentTarget = nil
	end
end)

local function getTargetData(localPlayer, player)
	if not localPlayer or player == localPlayer then
		return nil
	end
	if localPlayer.Team ~= nil and player.Team == localPlayer.Team then
		return nil
	end

	local character = player.Character
	if not character or character:FindFirstChildOfClass("ForceField") then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end

	local aimPart = character:FindFirstChild("Head") or root
	return character, root, aimPart
end

local function getViewOriginAndDirection(localPlayer)
	local camera = workspace.CurrentCamera
	if camera then
		return camera.CFrame.Position, camera.CFrame.LookVector
	end

	local localChar = localPlayer and localPlayer.Character
	local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")
	if localRoot then
		return localRoot.Position, localRoot.CFrame.LookVector
	end

	return nil, nil
end

-- Select the highest-priority target using crosshair angle, distance, and sticky hysteresis
local function selectTarget(maxFov, maxDistance)
	local localPlayer = Players.LocalPlayer
	local origin, lookVec = getViewOriginAndDirection(localPlayer)
	if not localPlayer or not origin or not lookVec then
		currentTarget = nil
		return nil, nil
	end

	local fovLimit = maxFov or DEFAULT_MAX_FOV
	local distLimit = maxDistance or DEFAULT_MAX_DISTANCE
	local bestPlayer = nil
	local bestScore = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		local _, _, aimPart = getTargetData(localPlayer, player)
		if aimPart then
			local delta = aimPart.Position - origin
			local dist = delta.Magnitude
			if dist > 0.001 and dist <= distLimit then
				local dir = delta / dist
				local fovAngle = deg(acos(clamp(lookVec:Dot(dir), -1, 1)))
				if fovAngle <= fovLimit then
					local score = fovAngle + dist * 0.08
					if player == currentTarget then
						score = score - TARGET_SWITCH_HYSTERESIS
					end
					if score < bestScore then
						bestScore = score
						bestPlayer = player
					end
				end
			end
		end
	end

	currentTarget = bestPlayer
	return bestPlayer, bestPlayer and records[bestPlayer] or nil
end

-- Keep resolver history warm for all alive enemies and update the active target
client.set_event_callback("paint", function()
	local now = os.clock()
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		currentTarget = nil
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local character, root, aimPart = getTargetData(localPlayer, player)
		if character and root and aimPart then
			local rec = records[player]
			if not rec then
				rec = createRecord()
				records[player] = rec
			end

			if (now - rec.lastUpdateTime) >= TICK_INTERVAL then
				rec.lastUpdateTime = now
				local pitchRad, yawRad = aimPart.CFrame:ToEulerAnglesYXZ()
				local rawTwist = character:GetAttribute("Twist")
					or character:GetAttribute("Desync")
					or 0

				stepResolver(rec, now, root.Position, deg(yawRad), deg(pitchRad), rawTwist)
			end
		else
			records[player] = nil
			if currentTarget == player then
				currentTarget = nil
			end
		end
	end

	selectTarget()
end)

return {
	CreateRecord = createRecord,
	Step = stepResolver,
	RegisterHit = registerHit,
	RegisterMiss = registerMiss,
	SelectTarget = selectTarget,
	GetTarget = function()
		return currentTarget, currentTarget and records[currentTarget] or nil
	end,
	GetRecords = function()
		return records
	end,
}
