local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerGui = if player then player:WaitForChild("PlayerGui") else game:GetService("CoreGui")

local function httpGet(url: string): string?
	local req = request or http_request or (syn and syn.request)
	if not req then
		return nil
	end

	local ok, res = pcall(req, {
		Url = url,
		Method = "GET",
	})

	if ok and type(res) == "table" and res.Success ~= false and (res.StatusCode == nil or (res.StatusCode >= 200 and res.StatusCode < 300)) and type(res.Body) == "string" and #res.Body > 0 then
		return res.Body
	end
	return nil
end

-- Parent the ScreenGui where we are actually allowed to write, with a fallback to PlayerGui
local function mountScreenGui(guiInstance: ScreenGui)
	if gethui then
		local okHidden, hiddenUi = pcall(gethui)
		if okHidden and hiddenUi and pcall(function()
			guiInstance.Parent = hiddenUi
		end) then
			return
		end
	end

	local okCore, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if okCore and coreGui and pcall(function()
		guiInstance.Parent = coreGui
	end) then
		return
	end

	guiInstance.Parent = playerGui
end

local ASSET_FOLDER = "AsterUI"

local function ensureAssetFolder(): string
	if isfolder and makefolder and not isfolder(ASSET_FOLDER) then
		pcall(makefolder, ASSET_FOLDER)
	end
	return ASSET_FOLDER
end

-- Treat an empty or unreadable cache file as missing so that it is downloaded again
local function fileIsUsable(path: string): boolean
	if not isfile or not isfile(path) then
		return false
	end
	if not readfile then
		return true
	end
	local ok, data = pcall(readfile, path)
	if ok and type(data) == "string" and #data > 0 then
		return true
	end
	if delfile then
		pcall(delfile, path)
	end
	return false
end

-- Safely resolve custom asset with write flush check and pcall
local function safeGetCustomAsset(path: string): string?
	if not (getcustomasset and isfile) then
		return nil
	end
	if not isfile(path) then
		task.wait()
		if not isfile(path) then
			return nil
		end
	end
	local ok, assetId = pcall(getcustomasset, path)
	if ok and type(assetId) == "string" and assetId ~= "" then
		return assetId
	end
	return nil
end

local function loadManropeFont(): string
	local fallback = "rbxasset://fonts/families/GothamSSm.json"
	if not (writefile and getcustomasset and isfile and isfolder and makefolder) then
		return fallback
	end

	local folder = ensureAssetFolder()
	local baseUrl = "https://raw.githubusercontent.com/stas152/Promptblablabla/main/static/"
	local weights = {
		{ File = "Manrope-ExtraLight.ttf", Name = "ExtraLight", Weight = 200 },
		{ File = "Manrope-Light.ttf", Name = "Light", Weight = 300 },
		{ File = "Manrope-Regular.ttf", Name = "Regular", Weight = 400 },
		{ File = "Manrope-Medium.ttf", Name = "Medium", Weight = 500 },
		{ File = "Manrope-SemiBold.ttf", Name = "SemiBold", Weight = 600 },
		{ File = "Manrope-Bold.ttf", Name = "Bold", Weight = 700 },
		{ File = "Manrope-ExtraBold.ttf", Name = "ExtraBold", Weight = 800 },
	}

	local faces = {}
	for _, item in ipairs(weights) do
		local filePath = folder .. "/" .. item.File
		if not fileIsUsable(filePath) then
			local fontData = httpGet(baseUrl .. item.File)
			if not fontData then
				return fallback
			end
			if not pcall(writefile, filePath, fontData) then
				return fallback
			end
		end

		local assetId = safeGetCustomAsset(filePath)
		if not assetId then
			return fallback
		end

		table.insert(faces, {
			name = item.Name,
			weight = item.Weight,
			style = "normal",
			assetId = assetId,
		})
	end

	local jsonPath = folder .. "/Manrope.json"
	local okWrite = pcall(writefile, jsonPath, HttpService:JSONEncode({
		name = "Manrope",
		faces = faces,
	}))
	if not okWrite then
		return fallback
	end

	return safeGetCustomAsset(jsonPath) or fallback
end

local CRC_TABLE = {}
for i = 0, 255 do
	local c = i
	for _ = 1, 8 do
		if bit32.band(c, 1) == 1 then
			c = bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
		else
			c = bit32.rshift(c, 1)
		end
	end
	CRC_TABLE[i] = c
end

local function crc32(data: string): number
	local c = 0xFFFFFFFF
	for i = 1, #data do
		local b = string.byte(data, i)
		c = bit32.bxor(CRC_TABLE[bit32.band(bit32.bxor(c, b), 0xFF)], bit32.rshift(c, 8))
	end
	return bit32.bxor(c, 0xFFFFFFFF)
end

local function u32be(n: number): string
	return string.char(
		bit32.band(bit32.rshift(n, 24), 0xFF),
		bit32.band(bit32.rshift(n, 16), 0xFF),
		bit32.band(bit32.rshift(n, 8), 0xFF),
		bit32.band(n, 0xFF)
	)
end

local function readU32BE(s: string, i: number): number
	local a, b, c, d = string.byte(s, i, i + 3)
	return ((a * 256 + b) * 256 + c) * 256 + d
end

local B64_ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_MAP = {}
for i = 1, #B64_ALPHA do
	B64_MAP[string.byte(B64_ALPHA, i)] = i - 1
end

local function base64Encode(data: string): string
	local out = {}
	for i = 1, #data, 3 do
		local b1, b2, b3 = string.byte(data, i), string.byte(data, i + 1), string.byte(data, i + 2)
		local n = bit32.bor(bit32.lshift(b1, 16), bit32.lshift(b2 or 0, 8), b3 or 0)
		local a1 = bit32.extract(n, 18, 6)
		local a2 = bit32.extract(n, 12, 6)
		local a3 = bit32.extract(n, 6, 6)
		local a4 = bit32.extract(n, 0, 6)
		out[#out + 1] = string.sub(B64_ALPHA, a1 + 1, a1 + 1)
		out[#out + 1] = string.sub(B64_ALPHA, a2 + 1, a2 + 1)
		out[#out + 1] = if b2 then string.sub(B64_ALPHA, a3 + 1, a3 + 1) else "="
		out[#out + 1] = if b3 then string.sub(B64_ALPHA, a4 + 1, a4 + 1) else "="
	end
	return table.concat(out)
end

local function base64Decode(str: string): string?
	str = string.gsub(str, "%s+", "")
	if #str == 0 or (#str % 4) ~= 0 then
		return nil
	end
	local out = {}
	for i = 1, #str, 4 do
		local c1, c2, c3, c4 = string.byte(str, i, i + 3)
		local v1, v2 = B64_MAP[c1], B64_MAP[c2]
		if v1 == nil or v2 == nil then return nil end
		local v3 = if c3 == 61 then 0 else B64_MAP[c3]
		local v4 = if c4 == 61 then 0 else B64_MAP[c4]
		if v3 == nil or v4 == nil then return nil end
		local n = bit32.bor(bit32.lshift(v1, 18), bit32.lshift(v2, 12), bit32.lshift(v3, 6), v4)
		out[#out + 1] = string.char(bit32.extract(n, 16, 8))
		if c3 ~= 61 then out[#out + 1] = string.char(bit32.extract(n, 8, 8)) end
		if c4 ~= 61 then out[#out + 1] = string.char(bit32.extract(n, 0, 8)) end
	end
	return table.concat(out)
end

local CFG_PREFIX = "ASTRA1:"
local CFG_SECRET = "AstraUniversal_Key_2026"

local function xorStream(payload: string, salt: string): string
	local out = table.create(#payload)
	local state = 0x5A
	for i = 1, 4 do
		state = (state * 33 + string.byte(salt, i)) % 256
	end
	for i = 1, #payload do
		local kByte = string.byte(CFG_SECRET, ((i - 1) % #CFG_SECRET) + 1)
		local sByte = string.byte(salt, ((i - 1) % 4) + 1)
		local mask = bit32.bxor(kByte, sByte, state)
		out[i] = string.char(bit32.bxor(string.byte(payload, i), mask))
		state = (state * 73 + kByte + i) % 256
	end
	return table.concat(out)
end

local function serializeEnumKey(key: (Enum.KeyCode | Enum.UserInputType)?): string?
	if key == nil then return nil end
	if key.EnumType == Enum.KeyCode then
		return "KeyCode:" .. key.Name
	elseif key.EnumType == Enum.UserInputType then
		return "InputType:" .. key.Name
	end
	return nil
end

local function isValidKey(key: any): boolean
	return typeof(key) == "EnumItem"
		and (key.EnumType == Enum.KeyCode or key.EnumType == Enum.UserInputType)
end

local function deserializeEnumKey(str: any): (Enum.KeyCode | Enum.UserInputType)?
	if type(str) ~= "string" then return nil end
	local kind, name = string.match(str, "^([^:]+):(.+)$")
	if kind == "KeyCode" then
		local ok, item = pcall(function() return (Enum.KeyCode :: any)[name] end)
		return if ok then item else nil
	elseif kind == "InputType" then
		local ok, item = pcall(function() return (Enum.UserInputType :: any)[name] end)
		return if ok then item else nil
	end
	return nil
end

local function makeChunk(chunkType: string, data: string): string
	return u32be(#data) .. chunkType .. data .. u32be(crc32(chunkType .. data))
end

local function packStoredPng(width: number, height: number, colorType: number, rawScan: string): string
	local s1, s2 = 1, 0
	for i = 1, #rawScan do
		s1 = (s1 + string.byte(rawScan, i)) % 65521
		s2 = (s2 + s1) % 65521
	end

	local zlibParts = { "\120\001" }
	local idx = 1
	while idx <= #rawScan do
		local chunkEnd = math.min(idx + 65534, #rawScan)
		local chunk = rawScan:sub(idx, chunkEnd)
		local len = #chunk
		local nlen = bit32.bxor(len, 0xFFFF)
		local bfinal = if chunkEnd == #rawScan then 1 else 0
		table.insert(zlibParts, string.char(
			bfinal,
			bit32.band(len, 0xFF),
			bit32.rshift(len, 8),
			bit32.band(nlen, 0xFF),
			bit32.rshift(nlen, 8)
		) .. chunk)
		idx = chunkEnd + 1
	end
	table.insert(zlibParts, u32be(bit32.bor(bit32.lshift(s2, 16), s1)))

	local ihdr = u32be(width) .. u32be(height) .. string.char(8, colorType, 0, 0, 0)
	return "\137PNG\r\n\026\n"
		.. makeChunk("IHDR", ihdr)
		.. makeChunk("IDAT", table.concat(zlibParts))
		.. makeChunk("IEND", "")
end

local function buildHuffmanTree(lengths: { number }, count: number)
	local blCount = { [0] = 0 }
	local maxBits = 0
	for i = 1, count do
		local l = lengths[i] or 0
		if l > 0 then
			blCount[l] = (blCount[l] or 0) + 1
			if l > maxBits then
				maxBits = l
			end
		end
	end

	local nextCode = {}
	local code = 0
	for bits = 1, maxBits do
		code = (code + (blCount[bits - 1] or 0)) * 2
		nextCode[bits] = code
	end

	local root = {}
	for i = 1, count do
		local len = lengths[i] or 0
		if len > 0 then
			local c = nextCode[len]
			nextCode[len] = c + 1
			local node = root
			for b = len - 1, 0, -1 do
				local bit = bit32.extract(c, b, 1)
				if not node[bit] then
					node[bit] = {}
				end
				node = node[bit]
			end
			node.sym = i - 1
		end
	end

	return root
end

local function inflateZlib(zlibData: string): { number }?
	local cmf, flg = string.byte(zlibData, 1, 2)
	if not cmf or not flg then
		return nil
	end
	if (cmf * 256 + flg) % 31 ~= 0 or (cmf % 16) ~= 8 then
		return nil
	end

	local pos = if bit32.band(flg, 0x20) ~= 0 then 7 else 3
	local bitbuf = 0
	local bitcnt = 0

	local function readBits(n: number): number
		if n == 0 then
			return 0
		end
		while bitcnt < n do
			local b = string.byte(zlibData, pos) or 0
			pos += 1
			bitbuf = bit32.bor(bitbuf, bit32.lshift(b, bitcnt))
			bitcnt += 8
		end
		local val = bit32.band(bitbuf, bit32.lshift(1, n) - 1)
		bitbuf = bit32.rshift(bitbuf, n)
		bitcnt -= n
		return val
	end

	local function decodeSym(tree): number?
		local node = tree
		local guard = 0
		while node and node.sym == nil do
			node = node[readBits(1)]
			guard += 1
			if guard > 64 then
				return nil
			end
		end
		if not node then
			return nil
		end
		return node.sym
	end

	local fixedLitLengths = {}
	for i = 1, 144 do fixedLitLengths[i] = 8 end
	for i = 145, 256 do fixedLitLengths[i] = 9 end
	for i = 257, 280 do fixedLitLengths[i] = 7 end
	for i = 281, 288 do fixedLitLengths[i] = 8 end
	local fixedLitTree = buildHuffmanTree(fixedLitLengths, 288)

	local fixedDistLengths = {}
	for i = 1, 32 do fixedDistLengths[i] = 5 end
	local fixedDistTree = buildHuffmanTree(fixedDistLengths, 32)

	local clOrder = { 17, 18, 19, 1, 9, 8, 10, 7, 11, 6, 12, 5, 13, 4, 14, 3, 15, 2, 16 }
	local lenBase = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
	local lenExtra = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
	local distBase = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
	local distExtra = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }

	local out = {}
	repeat
		local bfinal = readBits(1)
		local btype = readBits(2)

		if btype == 0 then
			bitbuf = 0
			bitcnt = 0
			local l1, l2 = string.byte(zlibData, pos, pos + 1)
			if not l1 or not l2 then
				return nil
			end
			pos += 4
			local len = l1 + l2 * 256
			for i = 0, len - 1 do
				out[#out + 1] = string.byte(zlibData, pos + i)
			end
			pos += len
		elseif btype == 1 or btype == 2 then
			local litTree, distTree
			if btype == 1 then
				litTree, distTree = fixedLitTree, fixedDistTree
			else
				local hlit = readBits(5) + 257
				local hdist = readBits(5) + 1
				local hclen = readBits(4) + 4

				local clLengths = {}
				for i = 1, hclen do
					clLengths[clOrder[i]] = readBits(3)
				end
				local clTree = buildHuffmanTree(clLengths, 19)

				local allLengths = {}
				local total = hlit + hdist
				while #allLengths < total do
					local sym = decodeSym(clTree)
					if sym == nil then
						return nil
					elseif sym < 16 then
						allLengths[#allLengths + 1] = sym
					elseif sym == 16 then
						local prev = allLengths[#allLengths] or 0
						local rep = 3 + readBits(2)
						for _ = 1, rep do
							allLengths[#allLengths + 1] = prev
						end
					elseif sym == 17 then
						local rep = 3 + readBits(3)
						for _ = 1, rep do
							allLengths[#allLengths + 1] = 0
						end
					else
						local rep = 11 + readBits(7)
						for _ = 1, rep do
							allLengths[#allLengths + 1] = 0
						end
					end
				end

				local litLengths, distLengths = {}, {}
				for i = 1, hlit do litLengths[i] = allLengths[i] end
				for i = 1, hdist do distLengths[i] = allLengths[hlit + i] end
				litTree = buildHuffmanTree(litLengths, hlit)
				distTree = buildHuffmanTree(distLengths, hdist)
			end

			while true do
				local sym = decodeSym(litTree)
				if sym == nil then
					return nil
				elseif sym < 256 then
					out[#out + 1] = sym
				elseif sym == 256 then
					break
				else
					local lIdx = sym - 256
					local length = lenBase[lIdx] + readBits(lenExtra[lIdx])
					local dSym = decodeSym(distTree)
					if dSym == nil then
						return nil
					end
					local dIdx = dSym + 1
					local dist = distBase[dIdx] + readBits(distExtra[dIdx])
					if not length or dist <= 0 or dist > #out then
						return nil
					end
					for _ = 1, length do
						out[#out + 1] = out[#out - dist + 1]
					end
				end
			end
		else
			return nil
		end
	until bfinal == 1

	return out
end

local function paeth(a: number, b: number, c: number): number
	local p = a + b - c
	local pa = math.abs(p - a)
	local pb = math.abs(p - b)
	local pc = math.abs(p - c)
	if pa <= pb and pa <= pc then
		return a
	elseif pb <= pc then
		return b
	end
	return c
end

local function ensureWhitePng(pngBytes: string): string
	if pngBytes:sub(1, 8) ~= "\137PNG\r\n\026\n" then
		return pngBytes
	end

	local pos = 9
	local chunks = {}
	local idatParts = {}
	local width, height, bitDepth, colorType, interlace = 0, 0, 0, 0, 0

	while pos + 7 <= #pngBytes do
		local len = readU32BE(pngBytes, pos)
		if pos + len + 10 > #pngBytes then
			return pngBytes
		end
		local cType = pngBytes:sub(pos + 4, pos + 7)
		local data = pngBytes:sub(pos + 8, pos + 7 + len)
		pos += 12 + len

		if cType == "IHDR" then
			width = readU32BE(data, 1)
			height = readU32BE(data, 5)
			bitDepth, colorType, _, _, interlace = string.byte(data, 9, 13)
		elseif cType == "IDAT" then
			table.insert(idatParts, data)
		end

		table.insert(chunks, { Type = cType, Data = data })
		if cType == "IEND" then
			break
		end
	end

	if colorType == 3 then
		-- Invert the palette only when it is actually dark
		local invertPalette = false
		for _, ch in ipairs(chunks) do
			if ch.Type == "PLTE" and #ch.Data >= 3 then
				local sum, count = 0, 0
				for i = 1, #ch.Data - 2, 3 do
					local r, g, b = string.byte(ch.Data, i, i + 2)
					sum += (r + g + b) / 3
					count += 1
				end
				invertPalette = count > 0 and (sum / count) < 128
			end
		end

		local out = { "\137PNG\r\n\026\n" }
		for _, ch in ipairs(chunks) do
			if ch.Type == "PLTE" and invertPalette then
				local newBytes = {}
				for i = 1, #ch.Data do
					newBytes[i] = string.char(255 - string.byte(ch.Data, i))
				end
				table.insert(out, makeChunk("PLTE", table.concat(newBytes)))
			else
				table.insert(out, makeChunk(ch.Type, ch.Data))
			end
		end
		return table.concat(out)
	end

	local bppMap = { [0] = 1, [2] = 3, [4] = 2, [6] = 4 }
	local bpp = bppMap[colorType]
	if not bpp or bitDepth ~= 8 or interlace ~= 0 then
		return pngBytes
	end

	local raw = inflateZlib(table.concat(idatParts))
	if not raw then
		return pngBytes
	end

	local stride = width * bpp
	local pixels = table.create(height * stride)
	local lumSum, lumCount = 0, 0

	for y = 0, height - 1 do
		local rowStart = y * (stride + 1) + 1
		local fType = raw[rowStart]
		local outRowOffset = y * stride
		local prevRowOffset = (y - 1) * stride

		for x = 1, stride do
			local val = raw[rowStart + x]
			local a = if x > bpp then pixels[outRowOffset + x - bpp] else 0
			local b = if y > 0 then pixels[prevRowOffset + x] else 0
			local c = if (y > 0 and x > bpp) then pixels[prevRowOffset + x - bpp] else 0

			if fType == 1 then
				val = (val + a) % 256
			elseif fType == 2 then
				val = (val + b) % 256
			elseif fType == 3 then
				val = (val + math.floor((a + b) / 2)) % 256
			elseif fType == 4 then
				val = (val + paeth(a, b, c)) % 256
			end

			pixels[outRowOffset + x] = val
		end

		if colorType == 6 then
			for x = 0, width - 1 do
				local idx = outRowOffset + x * 4 + 1
				if pixels[idx + 3] > 32 then
					lumSum += (pixels[idx] + pixels[idx + 1] + pixels[idx + 2]) / 3
					lumCount += 1
				end
			end
		elseif colorType == 4 then
			for x = 0, width - 1 do
				local idx = outRowOffset + x * 2 + 1
				if pixels[idx + 1] > 32 then
					lumSum += pixels[idx]
					lumCount += 1
				end
			end
		elseif colorType == 2 then
			for x = 0, width - 1 do
				local idx = outRowOffset + x * 3 + 1
				lumSum += (pixels[idx] + pixels[idx + 1] + pixels[idx + 2]) / 3
				lumCount += 1
			end
		elseif colorType == 0 then
			for x = 0, width - 1 do
				lumSum += pixels[outRowOffset + x + 1]
				lumCount += 1
			end
		end
	end

	if lumCount > 0 and (lumSum / lumCount) >= 128 then
		return pngBytes
	end

	local scanlines = {}
	for y = 0, height - 1 do
		local rowChars = { "\0" }
		local offset = y * stride
		for x = 1, stride do
			local isAlpha = (colorType == 6 and x % 4 == 0) or (colorType == 4 and x % 2 == 0)
			local v = pixels[offset + x]
			rowChars[#rowChars + 1] = string.char(if isAlpha then v else (255 - v))
		end
		scanlines[#scanlines + 1] = table.concat(rowChars)
	end

	return packStoredPng(width, height, colorType, table.concat(scanlines))
end

local function loadCustomIcon(fileName: string, url: string): string
	if not (writefile and getcustomasset and isfile and isfolder and makefolder) then
		return "rbxassetid://0"
	end

	local folder = ensureAssetFolder()

	local whitePath = folder .. "/white_" .. fileName
	if not fileIsUsable(whitePath) then
		local data = httpGet(url)
		if type(data) ~= "string" or #data == 0 then
			return "rbxassetid://0"
		end

		local okInv, whiteData = pcall(ensureWhitePng, data)
		pcall(writefile, whitePath, if okInv and type(whiteData) == "string" then whiteData else data)
	end

	return safeGetCustomAsset(whitePath) or "rbxassetid://0"
end

local function distToSegment(px: number, py: number, x1: number, y1: number, x2: number, y2: number): number
	local dx, dy = x2 - x1, y2 - y1
	local lenSq = dx * dx + dy * dy
	if lenSq == 0 then
		return math.sqrt((px - x1) ^ 2 + (py - y1) ^ 2)
	end
	local t = math.clamp(((px - x1) * dx + (py - y1) * dy) / lenSq, 0, 1)
	local projX = x1 + t * dx
	local projY = y1 + t * dy
	return math.sqrt((px - projX) ^ 2 + (py - projY) ^ 2)
end

local function loadCheckmarkIcon(): string
	if not (writefile and getcustomasset and isfile and isfolder and makefolder) then
		return ""
	end

	local folder = ensureAssetFolder()

	local path = folder .. "/checkmark_9x7.png"
			if not fileIsUsable(path) then
		local scale = 3
		local width, height = 9 * scale, 7 * scale
		local radius = 1.25 / 2
		local aa = 0.25
		local rows = {}

		for y = 0, height - 1 do
			local row = { "\0" }
			local vy = (y + 0.5) / scale
			for x = 0, width - 1 do
				local vx = (x + 0.5) / scale
				local d1 = distToSegment(vx, vy, 1, 3.5, 3.3, 6)
				local d2 = distToSegment(vx, vy, 3.3, 6, 8, 1)
				local d = math.min(d1, d2)
				local alpha = math.clamp((radius + aa - d) / (aa * 2), 0, 1)
				row[#row + 1] = string.char(255, 255, 255, math.round(alpha * 255))
			end
			rows[#rows + 1] = table.concat(row)
		end

		pcall(writefile, path, packStoredPng(width, height, 6, table.concat(rows)))
	end

	return safeGetCustomAsset(path) or ""
end

local function resolveIconAsset(iconSource: (string | number)?): string
	if type(iconSource) == "number" then
		return "rbxassetid://" .. tostring(iconSource)
	end
	if type(iconSource) ~= "string" or iconSource == "" then
		return ""
	end

	if string.match(iconSource, "^%d+$") then
		return "rbxassetid://" .. iconSource
	end

	if string.match(iconSource, "^https?://") then
		local cacheName = string.format("icon_%08x.png", crc32(iconSource))
		return loadCustomIcon(cacheName, iconSource)
	end

	if isfile and getcustomasset then
		local localPath = if isfile(iconSource)
			then iconSource
			elseif isfile(ASSET_FOLDER .. "/" .. iconSource) then (ASSET_FOLDER .. "/" .. iconSource)
			else nil

		if localPath then
			local assetId = safeGetCustomAsset(localPath)
			if assetId then
				return assetId
			end
		end
	end

	return iconSource
end

local MANROPE_FONT = loadManropeFont()
local SETTINGS_ICON = loadCustomIcon(
	"settings.png",
	"https://raw.githubusercontent.com/stas152/Promptblablabla/main/settings.png"
)
local CHEVRON_DOWN_ICON = loadCustomIcon(
	"chevron-down.png",
	"https://raw.githubusercontent.com/stas152/Promptblablabla/main/chevron-down.png"
)
local CHECKMARK_ICON = loadCustomIcon(
	"check.png",
	"https://raw.githubusercontent.com/stas152/Promptblablabla/main/check.png"
)
if CHECKMARK_ICON == "" or CHECKMARK_ICON == "rbxassetid://0" then
	CHECKMARK_ICON = loadCheckmarkIcon()
end
local X_ICON = loadCustomIcon(
	"x.png",
	"https://raw.githubusercontent.com/stas152/Promptblablabla/main/x.png"
)

local function loadCloseIcon(): string
	if not (writefile and getcustomasset and isfile and isfolder and makefolder) then
		return ""
	end

	local folder = ensureAssetFolder()

	local path = folder .. "/close_11x11.png"
			if not fileIsUsable(path) then
		local scale = 3
		local width, height = 11 * scale, 11 * scale
		local radius = 0.46
		local aa = 0.25
		local rows = {}

		for y = 0, height - 1 do
			local row = { "\0" }
			local vy = (y + 0.5) / scale
			for x = 0, width - 1 do
				local vx = (x + 0.5) / scale
				local d1 = distToSegment(vx, vy, 2.75, 2.75, 8.25, 8.25)
				local d2 = distToSegment(vx, vy, 8.25, 2.75, 2.75, 8.25)
				local d = math.min(d1, d2)
				local alpha = math.clamp((radius + aa - d) / (aa * 2), 0, 1)
				row[#row + 1] = string.char(255, 255, 255, math.round(alpha * 255))
			end
			rows[#rows + 1] = table.concat(row)
		end

		pcall(writefile, path, packStoredPng(width, height, 6, table.concat(rows)))
	end

	return safeGetCustomAsset(path) or ""
end

local CLOSE_ICON = loadCloseIcon()
if X_ICON == "" or X_ICON == "rbxassetid://0" then
	X_ICON = CLOSE_ICON
end

local COLORS = {
	Background = Color3.fromHex("#1a1a1a"),
	Sidebar = Color3.fromHex("#141414"),
	SubtabsBar = Color3.fromHex("#161616"),
	Border = Color3.fromHex("#262626"),
	CardBg = Color3.fromHex("#171717"),
	CardHeader = Color3.fromHex("#1c1c1c"),
	CardBorder = Color3.fromHex("#282828"),
	Title = Color3.fromHex("#ffffff"),
	Subtitle = Color3.fromHex("#888888"),
	TabActiveBg = Color3.fromHex("#252525"),
	SubtabText = Color3.fromHex("#7c7c7c"),
	SubtabActiveText = Color3.fromHex("#ffffff"),
	SubtabActiveBorder = Color3.fromHex("#303030"),
	CheckboxBg = Color3.fromHex("#191919"),
	CheckboxBorder = Color3.fromHex("#303030"),
	CheckboxLabel = Color3.fromHex("#9c9c9c"),
	CheckboxLabelActive = Color3.fromHex("#ffffff"),
	KeybindLabel = Color3.fromHex("#9c9c9c"),
	KeybindBg = Color3.fromHex("#161616"),
	KeybindBgActive = Color3.fromHex("#1e1e1e"),
	KeybindBorder = Color3.fromHex("#2d2d2d"),
	KeybindBorderHover = Color3.fromHex("#3f3f3f"),
	KeybindBorderActive = Color3.fromHex("#555555"),
	KeybindText = Color3.fromHex("#c6c6c6"),
	KeybindTextEmpty = Color3.fromHex("#5e5e5e"),
	KeybindTextEmptyHover = Color3.fromHex("#9c9c9c"),
	KeybindTextActive = Color3.fromHex("#ffffff"),
	KeybindMenuBg = Color3.fromHex("#151515"),
	KeybindOption = Color3.fromHex("#8c8c8c"),
	KeybindOptionHover = Color3.fromHex("#cfcfcf"),
	KeybindOptionActive = Color3.fromHex("#ffffff"),
	ColorLabel = Color3.fromHex("#9c9c9c"),
	ColorLabelActive = Color3.fromHex("#ffffff"),
	ColorSwatchBorder = Color3.fromHex("#303030"),
	ColorSwatchBorderHover = Color3.fromHex("#555555"),
	ColorSwatchBorderOpen = Color3.fromHex("#4a4a4a"),
	ColorPopoverBg = Color3.fromHex("#151515"),
	ColorPopoverBorder = Color3.fromHex("#2d2d2d"),
	SliderLabel = Color3.fromHex("#9c9c9c"),
	SliderValue = Color3.fromHex("#ffffff"),
	SliderTrackBg = Color3.fromHex("#181818"),
	SliderTrackBorder = Color3.fromHex("#2d2d2d"),
	DropdownLabel = Color3.fromHex("#9c9c9c"),
	DropdownBg = Color3.fromHex("#161616"),
	DropdownBgOpen = Color3.fromHex("#1e1e1e"),
	DropdownBorder = Color3.fromHex("#2d2d2d"),
	DropdownBorderOpen = Color3.fromHex("#4a4a4a"),
	DropdownText = Color3.fromHex("#cecece"),
	DropdownTextActive = Color3.fromHex("#ffffff"),
	DropdownTextEmpty = Color3.fromHex("#666666"),
	DropdownArrow = Color3.fromHex("#777777"),
	DropdownMenuBg = Color3.fromHex("#151515"),
	DropdownOption = Color3.fromHex("#8c8c8c"),
	DropdownOptionHover = Color3.fromHex("#cfcfcf"),
	DropdownOptionActive = Color3.fromHex("#ffffff"),
	DropdownOptionHoverBg = Color3.fromHex("#222222"),
	TextboxLabel = Color3.fromHex("#9c9c9c"),
	TextboxBg = Color3.fromHex("#161616"),
	TextboxBorder = Color3.fromHex("#2d2d2d"),
	TextboxText = Color3.fromHex("#ffffff"),
	TextboxPlaceholder = Color3.fromHex("#5a5a5a"),
	ToastBg = Color3.fromHex("#171717"),
	ToastBorder = Color3.fromHex("#2d2d2d"),
	ToastText = Color3.fromHex("#d6d6d6"),
	ToastSuccess = Color3.fromHex("#4ade80"),
	ToastError = Color3.fromHex("#f87171"),
	EspPreviewBg = Color3.fromHex("#131313"),
	AccentContrast = Color3.fromHex("#121212"),
	SettingsBtn = Color3.fromHex("#777777"),
	SettingsBtnHover = Color3.fromHex("#cccccc"),
	SettingsBtnActive = Color3.fromHex("#ffffff"),
	CloseBtn = Color3.fromHex("#6e6e6e"),
	CloseBtnHover = Color3.fromHex("#ffffff"),
}

local GRADIENTS = {
	Default = ColorSequence.new(
		Color3.fromHex("#a8a8a8"),
		Color3.fromHex("#4a4a4a")
	),
	Active = ColorSequence.new(
		Color3.fromHex("#ffffff"),
		Color3.fromHex("#8a8a8a")
	),
	SubtabActiveBg = ColorSequence.new(
		Color3.fromHex("#282828"),
		Color3.fromHex("#1d1d1d")
	),
	SliderThumb = ColorSequence.new(
		Color3.fromHex("#f2f2f2"),
		Color3.fromHex("#b5b5b5")
	),
	HueSpectrum = ColorSequence.new({
		ColorSequenceKeypoint.new(0.000, Color3.fromRGB(255, 0, 0)),
		ColorSequenceKeypoint.new(0.167, Color3.fromRGB(255, 255, 0)),
		ColorSequenceKeypoint.new(0.333, Color3.fromRGB(0, 255, 0)),
		ColorSequenceKeypoint.new(0.500, Color3.fromRGB(0, 255, 255)),
		ColorSequenceKeypoint.new(0.667, Color3.fromRGB(0, 0, 255)),
		ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255, 0, 255)),
		ColorSequenceKeypoint.new(1.000, Color3.fromRGB(255, 0, 0)),
	}),
}

local currentAccentColor = Color3.new(1, 1, 1)
local currentAccentContrast = COLORS.AccentContrast
local accentGradients: { UIGradient } = {}
local accentContrastVisuals: { GuiObject } = {}
local accentCheckVisuals: { GuiObject } = {}

local Library = {
	Toggles = {},
	Options = {},
	Connections = {},
	Unloaded = false,
}

local function trackConn(conn: RBXScriptConnection): RBXScriptConnection
	table.insert(Library.Connections, conn)
	return conn
end

local gui: Frame? = nil
local isGuiOpen = true
local currentDragOffsetX, currentDragOffsetY = 0, 0
local syncUiSettingsModalPos: (() -> ())? = nil
local settingsBtn: ImageButton? = nil
local bindSettingsBtn: (() -> ())? = nil
local libraryConfig: { [string]: any } = {}
local closeUiSettings: (() -> ())? = nil
local activePopupClose: (() -> ())? = nil
local activeListeningCancel: (() -> ())? = nil
local suppressEscapePopupClose = false
local notify: (text: string, toastType: string?, duration: number?) -> (() -> ())? = nil
local notifyImpl: (string, string?, number?) -> (() -> ())? = nil
local closeAllPopups, isPointInGui, findAncestorCard
local setGuiOpen, setAccentColor, setUiSettingsOpen
local createCard, createDivider, createCheckbox, createKeybindWidget, createKeybind
local createColorpicker, createSlider, createDropdown, createMultiDropdown
local createTextbox, createEspPreview

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AstraGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
mountScreenGui(screenGui)

local BASE_SCALE = 1

local toastContainer = Instance.new("Frame")
toastContainer.Name = "ToastContainer"
toastContainer.AnchorPoint = Vector2.new(0.5, 0)
toastContainer.Position = UDim2.fromScale(0.5, 0.74)
toastContainer.Size = UDim2.new(1, -32, 0, 0)
toastContainer.AutomaticSize = Enum.AutomaticSize.Y
toastContainer.BackgroundTransparency = 1
toastContainer.BorderSizePixel = 0
toastContainer.ZIndex = 200
toastContainer.Parent = screenGui

local toastContainerLayout = Instance.new("UIListLayout")
toastContainerLayout.FillDirection = Enum.FillDirection.Vertical
toastContainerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastContainerLayout.VerticalAlignment = Enum.VerticalAlignment.Top
toastContainerLayout.Padding = UDim.new(0, 8)
toastContainerLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastContainerLayout.Parent = toastContainer

local toastOrder = 0
local activeToastSlot: Frame? = nil

function Library:Notify(textOrOpts: string | { [string]: any }, durationOrType: (number | string)?, maybeType: string?)
	if Library.Unloaded then
		return nil
	end

	local text = ""
	local toastType = "info"
	local duration = 2.6

	if type(textOrOpts) == "table" then
		local title = textOrOpts.Title or textOrOpts.Text or ""
		local desc = textOrOpts.Description
		text = if desc and desc ~= "" then (title ~= "" and (title .. " — " .. desc) or desc) else title
		toastType = textOrOpts.Type or "info"
		duration = textOrOpts.Time or textOrOpts.Duration or 4
	else
		text = tostring(textOrOpts)
		if type(durationOrType) == "number" then
			duration = durationOrType
			toastType = maybeType or "info"
		elseif type(durationOrType) == "string" then
			toastType = durationOrType
			duration = if type(maybeType) == "number" then maybeType else 2.6
		end
	end

	return notifyImpl(text, toastType, duration)
end

local function createColumnsContainer(parent: Instance)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "CardsScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 3
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.ScrollBarImageColor3 = Color3.fromHex("#2f2f2f")
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = parent

	local scrollContent = Instance.new("Frame")
	scrollContent.Name = "ScrollContent"
	scrollContent.Size = UDim2.new(1, 0, 0, 0)
	scrollContent.AutomaticSize = Enum.AutomaticSize.Y
	scrollContent.BackgroundTransparency = 1
	scrollContent.BorderSizePixel = 0
	scrollContent.Parent = scroll

	local scrollPadding = Instance.new("UIPadding")
	scrollPadding.PaddingTop = UDim.new(0, 8)
	scrollPadding.PaddingBottom = UDim.new(0, 8)
	scrollPadding.PaddingLeft = UDim.new(0, 8)
	scrollPadding.PaddingRight = UDim.new(0, 8)
	scrollPadding.Parent = scrollContent

	local cardsGrid = Instance.new("Frame")
	cardsGrid.Name = "CardsGrid"
	cardsGrid.Size = UDim2.new(1, 0, 0, 0)
	cardsGrid.AutomaticSize = Enum.AutomaticSize.Y
	cardsGrid.BackgroundTransparency = 1
	cardsGrid.BorderSizePixel = 0
	cardsGrid.Parent = scrollContent

	local gridLayout = Instance.new("UIListLayout")
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	gridLayout.Padding = UDim.new(0, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = cardsGrid

	local leftColumn = Instance.new("Frame")
	leftColumn.Name = "LeftColumn"
	leftColumn.LayoutOrder = 1
	leftColumn.Size = UDim2.new(0.5, -4, 0, 0)
	leftColumn.AutomaticSize = Enum.AutomaticSize.Y
	leftColumn.BackgroundTransparency = 1
	leftColumn.BorderSizePixel = 0
	leftColumn.Parent = cardsGrid

	local leftLayout = Instance.new("UIListLayout")
	leftLayout.FillDirection = Enum.FillDirection.Vertical
	leftLayout.Padding = UDim.new(0, 8)
	leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	leftLayout.Parent = leftColumn

	local rightColumn = Instance.new("Frame")
	rightColumn.Name = "RightColumn"
	rightColumn.LayoutOrder = 2
	rightColumn.Size = UDim2.new(0.5, -4, 0, 0)
	rightColumn.AutomaticSize = Enum.AutomaticSize.Y
	rightColumn.BackgroundTransparency = 1
	rightColumn.BorderSizePixel = 0
	rightColumn.Parent = cardsGrid

	local rightLayout = Instance.new("UIListLayout")
	rightLayout.FillDirection = Enum.FillDirection.Vertical
	rightLayout.Padding = UDim.new(0, 8)
	rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightLayout.Parent = rightColumn

	return leftColumn, rightColumn, scroll
end

local function wrapGroupbox(cardObj: { Card: Frame, Header: Frame, Body: Frame })
	local Groupbox = {}
	local function checkIdx(idx: string, kind: string)
		if Library.Toggles[idx] or Library.Options[idx] then
			warn("AstraUI: duplicate element index '" .. tostring(idx) .. "' (" .. kind .. ")")
		end
	end

	function Groupbox:AddToggle(idx: string, cfg: { [string]: any })
		cfg = cfg or {}
		checkIdx(idx, "Toggle")
		local callbacks = {}
		local toggle = { Type = "Toggle", Value = cfg.Default == true }

		local ctrl = createCheckbox(cardObj.Body, cfg.Text or idx, toggle.Value, function(val)
			toggle.Value = val
			if cfg.Callback then cfg.Callback(val) end
			for _, fn in ipairs(callbacks) do fn(val) end
		end)

		function toggle:SetValue(val: boolean) ctrl.SetValue(val, false) end
		function toggle:OnChanged(fn: (boolean) -> ()) table.insert(callbacks, fn); return toggle end
		function toggle:AddKeyPicker(keyIdx: string, keyCfg: { [string]: any })
			keyCfg = keyCfg or {}
			checkIdx(keyIdx, "KeyPicker")
			local obj
			-- Wrap callback to keep Value synced on rebind
			local kb = ctrl:AddKeybind(keyCfg.Default, keyCfg.Mode, function(active, key, mode, reason)
				if obj then
					obj.Value = key
				end
				if keyCfg.Callback then
					keyCfg.Callback(active, key, mode, reason)
				end
			end)
			obj = {
				Type = "KeyPicker",
				Value = kb.GetKey(),
				SetValue = function(_, k)
					kb.SetKey(k)
					obj.Value = kb.GetKey()
				end,
				GetKey = kb.GetKey,
				GetMode = kb.GetMode,
				SetKey = function(_, k)
					kb.SetKey(k)
				end,
				SetMode = function(_, m)
					kb.SetMode(m)
				end,
				GetState = kb.IsActive,
			}
			Library.Options[keyIdx] = obj
			return obj
		end
		toggle.AddKeybind = toggle.AddKeyPicker

		Library.Toggles[idx] = toggle
		return toggle
	end

	function Groupbox:AddSlider(idx: string, cfg: { [string]: any })
		cfg = cfg or {}
		checkIdx(idx, "Slider")
		local callbacks = {}
		local step = cfg.Step or (if cfg.Rounding ~= nil then 10 ^ (-cfg.Rounding) else 1)
		local slider = { Type = "Slider", Value = cfg.Default or cfg.Min or 0 }

		local min = cfg.Min or 0
		local max = cfg.Max or 100
		if max <= min then
			warn("AstraUI: AddSlider '" .. tostring(idx) .. "' requires Max > Min, using Max = Min + 100")
			max = min + 100
		end

		local ctrl = createSlider(cardObj.Body, cfg.Text or idx, min, max, slider.Value, step, cfg.Suffix or cfg.Unit or "", function(val)
			slider.Value = val
			if cfg.Callback then cfg.Callback(val) end
			for _, fn in ipairs(callbacks) do fn(val) end
		end)

		slider.Value = ctrl.GetValue()
		function slider:SetValue(val: number) ctrl.SetValue(val, false) end
		function slider:OnChanged(fn: (number) -> ()) table.insert(callbacks, fn); return slider end
		Library.Options[idx] = slider
		return slider
	end

	function Groupbox:AddDropdown(idx: string, cfg: { [string]: any })
		cfg = cfg or {}
		checkIdx(idx, "Dropdown")
		local callbacks = {}
		local values = cfg.Values
		if type(values) ~= "table" or #values == 0 then
			warn("AstraUI: AddDropdown '" .. tostring(idx) .. "' requires a non-empty Values table")
			values = { "None" }
		end
		local def = cfg.Default
		if not cfg.Multi and type(def) == "number" then def = values[def] end

		local dropdown = { Type = "Dropdown", Value = def }
		local cb = function(val)
			dropdown.Value = val
			if cfg.Callback then cfg.Callback(val) end
			for _, fn in ipairs(callbacks) do fn(val) end
		end

		local ctrl = if cfg.Multi
			then createMultiDropdown(cardObj.Body, cfg.Text or idx, values, def, cfg.Placeholder, cb)
			else createDropdown(cardObj.Body, cfg.Text or idx, values, def, cb)

		dropdown.Value = ctrl.GetValue()
		function dropdown:SetValue(val: any) ctrl.SetValue(val, false) end
		function dropdown:OnChanged(fn: (any) -> ()) table.insert(callbacks, fn); return dropdown end
		Library.Options[idx] = dropdown
		return dropdown
	end

	function Groupbox:AddInput(idx: string, cfg: { [string]: any })
		cfg = cfg or {}
		checkIdx(idx, "Input")
		local callbacks = {}
		local inputObj = { Type = "Input", Value = cfg.Default or "" }

		local ctrl = createTextbox(cardObj.Body, cfg.Text or idx, cfg.Placeholder, inputObj.Value, function(val, enterPressed)
			if cfg.Finished and not enterPressed then return end
			inputObj.Value = val
			if cfg.Callback then cfg.Callback(val, enterPressed) end
			for _, fn in ipairs(callbacks) do fn(val) end
		end)

		function inputObj:SetValue(val: string)
			ctrl.SetValue(val)
			if cfg.Finished then
				inputObj.Value = val
				if cfg.Callback then cfg.Callback(val, true) end
				for _, fn in ipairs(callbacks) do fn(val) end
			end
		end
		function inputObj:OnChanged(fn: (string) -> ()) table.insert(callbacks, fn); return inputObj end
		Library.Options[idx] = inputObj
		return inputObj
	end
	Groupbox.AddTextbox = Groupbox.AddInput

	function Groupbox:AddColorPicker(idx: string, cfg: { [string]: any })
		cfg = cfg or {}
		checkIdx(idx, "ColorPicker")
		local callbacks = {}
		local picker = { Type = "ColorPicker", Value = cfg.Default or Color3.new(1, 1, 1) }

		local ctrl = createColorpicker(cardObj.Body, cfg.Text or idx, picker.Value, function(col)
			picker.Value = col
			if cfg.Callback then cfg.Callback(col) end
			for _, fn in ipairs(callbacks) do fn(col) end
		end)

		function picker:SetValue(col: Color3) ctrl.SetValue(col, true) end
		function picker:OnChanged(fn: (Color3) -> ()) table.insert(callbacks, fn); return picker end
		Library.Options[idx] = picker
		return picker
	end

	function Groupbox:AddKeyPicker(idx: string, cfg: { [string]: any })
		cfg = cfg or {}
		checkIdx(idx, "KeyPicker")
		local obj
		-- Wrap callback to keep Value synced on rebind
		local kb = createKeybind(cardObj.Body, cfg.Text or idx, cfg.Default, cfg.Mode, function(active, key, mode, reason)
			if obj then
				obj.Value = key
			end
			if cfg.Callback then
				cfg.Callback(active, key, mode, reason)
			end
		end, cfg.ShowModes)
		obj = {
			Type = "KeyPicker",
			Value = kb.GetKey(),
			SetValue = function(_, k)
				kb.SetKey(k)
				obj.Value = kb.GetKey()
			end,
			GetKey = kb.GetKey,
			GetMode = kb.GetMode,
			SetKey = function(_, k)
				kb.SetKey(k)
			end,
			SetMode = function(_, m)
				kb.SetMode(m)
			end,
			GetState = kb.IsActive,
		}
		Library.Options[idx] = obj
		return obj
	end

	function Groupbox:AddDivider() return createDivider(cardObj.Body) end
	function Groupbox:AddEspPreview(cfg) return createEspPreview(cardObj.Body, cfg) end

	return Groupbox
end

local function attachColumnMethods(target: { [string]: any }, leftGetter: () -> Frame, rightGetter: () -> Frame, beforeAddCheck: (() -> boolean)?)
	local counts = { Left = 0, Right = 0 }

	function target:AddGroupbox(titleOrCfg: (string | { [string]: any }), side: string?)
		if beforeAddCheck and not beforeAddCheck() then
			return nil
		end
		local title = titleOrCfg
		if type(titleOrCfg) == "table" then
			title = titleOrCfg.Title or titleOrCfg.Text or "Groupbox"
			side = side or titleOrCfg.Side
		end
		side = side or "Auto"
		if side ~= "Left" and side ~= "Right" and side ~= "Auto" then
			warn("AstraUI: invalid side '" .. tostring(side) .. "', falling back to Auto")
			side = "Auto"
		end
		if side == "Auto" then
			local leftHeight = leftGetter().AbsoluteSize.Y
			local rightHeight = rightGetter().AbsoluteSize.Y
			if leftHeight == rightHeight then
				side = counts.Left <= counts.Right and "Left" or "Right"
			else
				side = leftHeight <= rightHeight and "Left" or "Right"
			end
		end
		counts[side] += 1
		return wrapGroupbox(createCard(if side == "Left" then leftGetter() else rightGetter(), tostring(title)))
	end

	function target:AddLeftGroupbox(title: string)
		return self:AddGroupbox(title, "Left")
	end

	function target:AddRightGroupbox(title: string)
		return self:AddGroupbox(title, "Right")
	end
end

function Library:CreateWindow(config: { [string]: any }?)
	config = config or {}
	libraryConfig = config
	local Window = {}

	gui = Instance.new("Frame")
	gui.Name = "Gui"
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.Position = UDim2.fromScale(0.5, 0.5)
	gui.Size = UDim2.fromOffset(570, 400)
	gui.BackgroundTransparency = 1
	gui.BorderSizePixel = 0
	gui.Parent = screenGui

	local guiCorner = Instance.new("UICorner")
	guiCorner.CornerRadius = UDim.new(0, 10)
	guiCorner.Parent = gui

	local guiStroke = Instance.new("UIStroke")
	guiStroke.Color = COLORS.Border
	guiStroke.Thickness = 1
	guiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	guiStroke.Parent = gui

local container = Instance.new("CanvasGroup")
container.Name = "Container"
container.Size = UDim2.fromScale(1, 1)
container.BackgroundColor3 = COLORS.Background
container.BorderSizePixel = 0
container.Parent = gui

local containerCorner = Instance.new("UICorner")
containerCorner.CornerRadius = UDim.new(0, 10)
containerCorner.Parent = container

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Position = UDim2.fromOffset(0, 0)
sidebar.Size = UDim2.new(0, 149, 1, 0)
sidebar.BackgroundColor3 = COLORS.Sidebar
sidebar.BorderSizePixel = 0
sidebar.Parent = container

local titlebar = Instance.new("Frame")
titlebar.Name = "Titlebar"
titlebar.Position = UDim2.fromOffset(0, 0)
titlebar.Size = UDim2.new(1, 0, 0, 53)
titlebar.BackgroundTransparency = 1
titlebar.BorderSizePixel = 0
titlebar.Parent = sidebar

local titlePadding = Instance.new("UIPadding")
titlePadding.PaddingLeft = UDim.new(0, 14)
titlePadding.Parent = titlebar

local titleLayout = Instance.new("UIListLayout")
titleLayout.FillDirection = Enum.FillDirection.Vertical
titleLayout.VerticalAlignment = Enum.VerticalAlignment.Center
titleLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
titleLayout.Padding = UDim.new(0, 0)
titleLayout.SortOrder = Enum.SortOrder.LayoutOrder
titleLayout.Parent = titlebar

local titleMain = Instance.new("TextLabel")
titleMain.Name = "TitleMain"
titleMain.LayoutOrder = 1
	titleMain.Size = UDim2.new(1, 0, 0, 19)
titleMain.BackgroundTransparency = 1
titleMain.Text = config.Title or "Astra"
titleMain.TextColor3 = COLORS.Title
	titleMain.TextSize = 20
titleMain.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.SemiBold)
titleMain.TextXAlignment = Enum.TextXAlignment.Left
titleMain.TextYAlignment = Enum.TextYAlignment.Center
titleMain.Parent = titlebar

local titleSub = Instance.new("TextLabel")
titleSub.Name = "TitleSub"
titleSub.LayoutOrder = 2
	titleSub.Size = UDim2.new(1, 0, 0, 12)
titleSub.BackgroundTransparency = 1
titleSub.Text = config.SubTitle or "Universal"
titleSub.TextColor3 = COLORS.Subtitle
	titleSub.TextSize = 13
titleSub.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Regular)
titleSub.TextXAlignment = Enum.TextXAlignment.Left
titleSub.TextYAlignment = Enum.TextYAlignment.Center
titleSub.Parent = titlebar

local dragOffsetX, dragOffsetY = 0, 0
local isDraggingGui = false
local dragStartPos = Vector2.zero
local startOffsetX, startOffsetY = 0, 0

local function applyGuiDrag(x: number, y: number)
	dragOffsetX = x
	dragOffsetY = y
	currentDragOffsetX = x
	currentDragOffsetY = y
	if gui then
		gui.Position = UDim2.new(0.5, x, 0.5, y)
	end
	if syncUiSettingsModalPos then
		syncUiSettingsModalPos()
	end
end

trackConn(titlebar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDraggingGui = true
		dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
		startOffsetX = dragOffsetX
		startOffsetY = dragOffsetY
	end
end))

trackConn(UserInputService.InputChanged:Connect(function(input)
	if not isDraggingGui or not gui then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local screenSize = screenGui.AbsoluteSize
		local guiSize = gui.AbsoluteSize
		local baseLeft = (screenSize.X - guiSize.X) * 0.5
		local baseTop = (screenSize.Y - guiSize.Y) * 0.5

		local minX, maxX = -baseLeft, screenSize.X - baseLeft - guiSize.X
		local minY, maxY = -baseTop, screenSize.Y - baseTop - guiSize.Y

		applyGuiDrag(
			math.clamp(startOffsetX + (input.Position.X - dragStartPos.X), math.min(minX, maxX), math.max(minX, maxX)),
			math.clamp(startOffsetY + (input.Position.Y - dragStartPos.Y), math.min(minY, maxY), math.max(minY, maxY))
		)
	end
end))

	trackConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDraggingGui = false
		end
	end))

trackConn(UserInputService.WindowFocusReleased:Connect(function()
	isDraggingGui = false
end))

local sidebarHeaderDivider = Instance.new("Frame")
sidebarHeaderDivider.Name = "Divider"
sidebarHeaderDivider.Position = UDim2.fromOffset(0, 53)
sidebarHeaderDivider.Size = UDim2.new(1, 0, 0, 1)
sidebarHeaderDivider.BackgroundColor3 = COLORS.Border
sidebarHeaderDivider.BorderSizePixel = 0
sidebarHeaderDivider.Parent = sidebar

local tabsContainer = Instance.new("Frame")
tabsContainer.Name = "Tabs"
tabsContainer.Position = UDim2.fromOffset(0, 54)
tabsContainer.Size = UDim2.new(1, 0, 1, -95)
tabsContainer.BackgroundTransparency = 1
tabsContainer.BorderSizePixel = 0
tabsContainer.Parent = sidebar

local tabsPadding = Instance.new("UIPadding")
tabsPadding.PaddingTop = UDim.new(0, 8)
tabsPadding.PaddingBottom = UDim.new(0, 8)
tabsPadding.PaddingLeft = UDim.new(0, 6)
tabsPadding.PaddingRight = UDim.new(0, 6)
tabsPadding.Parent = tabsContainer

local tabsLayout = Instance.new("UIListLayout")
tabsLayout.FillDirection = Enum.FillDirection.Vertical
tabsLayout.Padding = UDim.new(0, 1)
tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabsLayout.Parent = tabsContainer

closeAllPopups = function(keepModal: boolean?)
	if activePopupClose then
		activePopupClose()
	end
	if activeListeningCancel then
		activeListeningCancel()
	end
	if not keepModal and closeUiSettings then
		closeUiSettings()
	end
end

local tabButtons = {}
local activeTabId: string? = nil
local tabAnimToken = 0
local tabCount = 0
local content: Frame? = nil

local function animatePanel(panel: CanvasGroup?, show: boolean, instant: boolean?, tokenCheck: (() -> boolean)?)
	if not panel then
		return
	end
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	if instant then
		panel.Visible = show
		panel.GroupTransparency = if show then 0 else 1
		return
	end

	if show then
		panel.GroupTransparency = 1
		panel.Visible = true
		TweenService:Create(panel, info, { GroupTransparency = 0 }):Play()
	elseif panel.Visible then
		local t = TweenService:Create(panel, info, { GroupTransparency = 1 })
		t:Play()
		t.Completed:Connect(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and (not tokenCheck or tokenCheck()) then
				panel.Visible = false
			end
		end)
	end
end

local function setActiveTab(activeId: string, instant: boolean?)
	if not instant and activeId == activeTabId then
		return
	end
	if not instant then
		closeAllPopups()
	end

	activeTabId = activeId
	tabAnimToken += 1
	local myToken = tabAnimToken
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	for id, item in pairs(tabButtons) do
		local isActive = (id == activeId)
		local bgTrans = if isActive then 0 elseif item.Hovered then 0.65 else 1
		local defTrans = if isActive then 1 else 0
		local actTrans = if isActive then 0 else 1

		if instant then
			item.Button.BackgroundTransparency = bgTrans
			item.Icon.ImageTransparency = defTrans
			item.IconActive.ImageTransparency = actTrans
			item.Label.TextTransparency = defTrans
			item.LabelActive.TextTransparency = actTrans
		else
			TweenService:Create(item.Button, info, { BackgroundTransparency = bgTrans }):Play()
			TweenService:Create(item.Icon, info, { ImageTransparency = defTrans }):Play()
			TweenService:Create(item.IconActive, info, { ImageTransparency = actTrans }):Play()
			TweenService:Create(item.Label, info, { TextTransparency = defTrans }):Play()
			TweenService:Create(item.LabelActive, info, { TextTransparency = actTrans }):Play()
		end
	end

	local isStillTab = function()
		return tabAnimToken == myToken
	end
	for id, item in pairs(tabButtons) do
		animatePanel(item.Panel, id == activeId, instant, isStillTab)
	end
end

function Window:AddTab(name: string, iconSource: (string | number)?)
	tabCount += 1
	local tabId = "tab" .. tostring(tabCount)
	local resolvedIcon = resolveIconAsset(iconSource)
	local hasIcon = (resolvedIcon ~= "" and resolvedIcon ~= "rbxassetid://0")

	local tabBtn = Instance.new("TextButton")
	tabBtn.Name = "Tab_" .. tabId
	tabBtn.LayoutOrder = tabCount
	tabBtn.Size = UDim2.new(1, 0, 0, 30)
	tabBtn.BackgroundColor3 = COLORS.TabActiveBg
	tabBtn.BackgroundTransparency = 1
	tabBtn.BorderSizePixel = 0
	tabBtn.AutoButtonColor = false
	tabBtn.Text = ""
	tabBtn.Parent = tabsContainer

	local tabCorner = Instance.new("UICorner")
	tabCorner.CornerRadius = UDim.new(0, 6)
	tabCorner.Parent = tabBtn

	local tabPadding = Instance.new("UIPadding")
	tabPadding.PaddingTop = UDim.new(0, 6)
	tabPadding.PaddingBottom = UDim.new(0, 6)
	tabPadding.PaddingLeft = UDim.new(0, 10)
	tabPadding.PaddingRight = UDim.new(0, 10)
	tabPadding.Parent = tabBtn

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBtn

	local iconLabel = Instance.new("ImageLabel")
	iconLabel.Name = "Icon"
	iconLabel.LayoutOrder = 1
	iconLabel.Size = UDim2.fromOffset(14, 14)
	iconLabel.BackgroundTransparency = 1
	iconLabel.Visible = hasIcon
	iconLabel.Image = resolvedIcon
	iconLabel.ImageColor3 = Color3.new(1, 1, 1)
	iconLabel.ScaleType = Enum.ScaleType.Fit
	iconLabel.Parent = tabBtn

	local iconGradient = Instance.new("UIGradient")
	iconGradient.Rotation = 90
	iconGradient.Color = GRADIENTS.Default
	iconGradient.Parent = iconLabel

	local iconActive = Instance.new("ImageLabel")
	iconActive.Name = "IconActive"
	iconActive.Size = UDim2.fromScale(1, 1)
	iconActive.BackgroundTransparency = 1
	iconActive.Image = resolvedIcon
	iconActive.ImageColor3 = Color3.new(1, 1, 1)
	iconActive.ImageTransparency = 1
	iconActive.ScaleType = Enum.ScaleType.Fit
	iconActive.ZIndex = 2
	iconActive.Parent = iconLabel

	local iconActiveGradient = Instance.new("UIGradient")
	iconActiveGradient.Rotation = 90
	iconActiveGradient.Color = GRADIENTS.Active
	iconActiveGradient.Parent = iconActive
	table.insert(accentGradients, iconActiveGradient)

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.LayoutOrder = 2
	label.Size = if hasIcon then UDim2.new(1, -22, 1, 0) else UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = name
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 16
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = tabBtn

	local textGradient = Instance.new("UIGradient")
	textGradient.Rotation = 90
	textGradient.Color = GRADIENTS.Default
	textGradient.Parent = label

	local labelActive = Instance.new("TextLabel")
	labelActive.Name = "LabelActive"
	labelActive.Size = UDim2.fromScale(1, 1)
	labelActive.BackgroundTransparency = 1
	labelActive.Text = name
	labelActive.TextColor3 = Color3.new(1, 1, 1)
	labelActive.TextTransparency = 1
	labelActive.TextSize = 16
	labelActive.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	labelActive.TextXAlignment = Enum.TextXAlignment.Left
	labelActive.TextYAlignment = Enum.TextYAlignment.Center
	labelActive.ZIndex = 2
	labelActive.Parent = label

	local textActiveGradient = Instance.new("UIGradient")
	textActiveGradient.Rotation = 90
	textActiveGradient.Color = GRADIENTS.Active
	textActiveGradient.Parent = labelActive
	table.insert(accentGradients, textActiveGradient)

	local tabGroup = Instance.new("CanvasGroup")
	tabGroup.Name = "TabPanel_" .. tabId
	tabGroup.Size = UDim2.fromScale(1, 1)
	tabGroup.BackgroundTransparency = 1
	tabGroup.BorderSizePixel = 0
	tabGroup.GroupTransparency = 1
	tabGroup.Visible = false
	tabGroup.Parent = content :: Instance

	local tabData = {
		Button = tabBtn,
		Icon = iconLabel,
		IconActive = iconActive,
		Label = label,
		LabelActive = labelActive,
		Panel = tabGroup,
		Hovered = false,
	}
	tabButtons[tabId] = tabData

	tabBtn.MouseEnter:Connect(function()
		tabData.Hovered = true
		if activeTabId ~= tabId then
			TweenService:Create(tabBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 0.65,
			}):Play()
		end
	end)

	tabBtn.MouseLeave:Connect(function()
		tabData.Hovered = false
		if activeTabId ~= tabId then
			TweenService:Create(tabBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		end
	end)

	tabBtn.MouseButton1Click:Connect(function()
		setActiveTab(tabId, false)
	end)

	local Tab = {}
	local leftCol: Frame? = nil
	local rightCol: Frame? = nil
	local subtabState: any = nil
	local topbar: Frame? = nil

	local function ensureColumns()
		if not leftCol then
			leftCol, rightCol = createColumnsContainer(tabGroup)
		end
		return leftCol, rightCol :: Frame
	end

	attachColumnMethods(Tab, function() return ensureColumns() end, function()
		local _, right = ensureColumns()
		return right
	end, function()
		if subtabState then
			warn("AstraUI: cannot add direct groupboxes to a tab that already has subtabs")
			return false
		end
		if not leftCol then
			leftCol, rightCol = createColumnsContainer(tabGroup)
		end
		return true
	end)

	function Tab:AddSubtab(subName: string)
		if leftCol then
			warn("AstraUI: cannot add subtabs to a tab that already has direct groupboxes")
			return nil
		end
		if not subtabState then
			topbar = Instance.new("Frame")
			topbar.Name = "Topbar"
			topbar.Size = UDim2.new(1, 0, 0, 53)
			topbar.BackgroundColor3 = COLORS.SubtabsBar
			topbar.BorderSizePixel = 0
			topbar.Parent = tabGroup

			local subtabPad = Instance.new("UIPadding")
			subtabPad.PaddingLeft = UDim.new(0, 8)
			subtabPad.PaddingRight = UDim.new(0, 8)
			subtabPad.Parent = topbar

			local subtabList = Instance.new("UIListLayout")
			subtabList.FillDirection = Enum.FillDirection.Horizontal
			subtabList.VerticalAlignment = Enum.VerticalAlignment.Center
			subtabList.Padding = UDim.new(0, 4)
			subtabList.SortOrder = Enum.SortOrder.LayoutOrder
			subtabList.Parent = topbar

			local divider = Instance.new("Frame")
			divider.Name = "Divider"
			divider.Position = UDim2.fromOffset(0, 53)
			divider.Size = UDim2.new(1, 0, 0, 1)
			divider.BackgroundColor3 = COLORS.Border
			divider.BorderSizePixel = 0
			divider.Parent = tabGroup

			local body = Instance.new("Frame")
			body.Name = "Body"
			body.Position = UDim2.fromOffset(0, 54)
			body.Size = UDim2.new(1, 0, 1, -54)
			body.BackgroundTransparency = 1
			body.BorderSizePixel = 0
			body.Parent = tabGroup

			subtabState = { Buttons = {}, Panels = {}, ActiveId = nil, Token = 0, Count = 0 }

			local function setActiveSubtab(id: string, instant: boolean?)
				if not instant and subtabState and subtabState.ActiveId == id then
					return
				end
				if not instant then
					closeAllPopups()
				end
				if not subtabState then
					return
				end
				subtabState.ActiveId = id
				subtabState.Token += 1
				local myToken = subtabState.Token
				local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

				for subId, item in pairs(subtabState.Buttons) do
					local isActive = (subId == id)
					if instant then
						item.Button.BackgroundTransparency = if isActive then 0 else 1
						item.Stroke.Transparency = if isActive then 0 else 1
						item.Label.TextColor3 = if isActive then COLORS.SubtabActiveText else COLORS.SubtabText
					else
						TweenService:Create(item.Button, info, { BackgroundTransparency = if isActive then 0 else 1 }):Play()
						TweenService:Create(item.Stroke, info, { Transparency = if isActive then 0 else 1 }):Play()
						TweenService:Create(item.Label, info, {
							TextColor3 = if isActive then COLORS.SubtabActiveText else COLORS.SubtabText,
						}):Play()
					end
				end

				for subId, panel in pairs(subtabState.Panels) do
					animatePanel(panel, subId == id, instant, function()
						return subtabState ~= nil and subtabState.Token == myToken
					end)
				end
			end

			subtabState.SetActive = setActiveSubtab
			subtabState.Body = body
		end

		subtabState.Count += 1
		local subId = "sub" .. tostring(subtabState.Count)
		local btn = Instance.new("TextButton")
		btn.Name = "Subtab_" .. subId
		btn.LayoutOrder = subtabState.Count
		btn.Size = UDim2.fromOffset(0, 28)
		btn.AutomaticSize = Enum.AutomaticSize.X
		btn.BackgroundColor3 = Color3.new(1, 1, 1)
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.Parent = topbar :: Instance

		local btnPad = Instance.new("UIPadding")
		btnPad.PaddingLeft = UDim.new(0, 10)
		btnPad.PaddingRight = UDim.new(0, 10)
		btnPad.Parent = btn

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 6)
		btnCorner.Parent = btn

		local btnGradient = Instance.new("UIGradient")
		btnGradient.Rotation = 90
		btnGradient.Color = GRADIENTS.SubtabActiveBg
		btnGradient.Parent = btn

		local stroke = Instance.new("UIStroke")
		stroke.Color = COLORS.SubtabActiveBorder
		stroke.Thickness = 1
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Transparency = 1
		stroke.Parent = btn

		local subLabel = Instance.new("TextLabel")
		subLabel.Name = "Label"
		subLabel.Size = UDim2.new(0, 0, 1, 0)
		subLabel.AutomaticSize = Enum.AutomaticSize.X
		subLabel.BackgroundTransparency = 1
		subLabel.Text = subName
		subLabel.TextColor3 = COLORS.SubtabText
		subLabel.TextSize = 15
		subLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
		subLabel.TextXAlignment = Enum.TextXAlignment.Center
		subLabel.TextYAlignment = Enum.TextYAlignment.Center
		subLabel.Parent = btn

		local panel = Instance.new("CanvasGroup")
		panel.Name = "SubtabPanel_" .. subId
		panel.Size = UDim2.fromScale(1, 1)
		panel.BackgroundTransparency = 1
		panel.BorderSizePixel = 0
		panel.GroupTransparency = 1
		panel.Visible = false
		panel.Parent = subtabState.Body

		subtabState.Buttons[subId] = { Button = btn, Label = subLabel, Stroke = stroke, Hovered = false }
		subtabState.Panels[subId] = panel

		btn.MouseButton1Click:Connect(function()
			subtabState.SetActive(subId, false)
		end)

		if not subtabState.ActiveId then
			subtabState.SetActive(subId, true)
		end

		local Subtab = {}
		local subLeft: Frame? = nil
		local subRight: Frame? = nil

		local function ensureSubColumns()
			if not subLeft then
				subLeft, subRight = createColumnsContainer(panel)
			end
			return subLeft, subRight :: Frame
		end

		attachColumnMethods(Subtab, function() return ensureSubColumns() end, function()
			local _, right = ensureSubColumns()
			return right
		end)

		return Subtab
	end

	if tabCount == 1 then
		setActiveTab(tabId, true)
	end

	return Tab
end

setAccentColor = function(color: Color3)
	local dimColor = color:Lerp(Color3.new(0, 0, 0), 0.46)
	local lum = 0.2126 * color.R + 0.7152 * color.G + 0.0722 * color.B
	currentAccentColor = color
	currentAccentContrast = if lum > 0.52 then COLORS.AccentContrast else Color3.new(1, 1, 1)

	GRADIENTS.Active = ColorSequence.new(color, dimColor)

	for _, grad in ipairs(accentGradients) do
		if grad.Parent then
			grad.Color = GRADIENTS.Active
		end
	end

	for _, obj in ipairs(accentContrastVisuals) do
		if obj.Parent then
			if obj:IsA("ImageLabel") then
				obj.ImageColor3 = currentAccentContrast
			else
				obj.BackgroundColor3 = currentAccentContrast
			end
		end
	end

	for _, obj in ipairs(accentCheckVisuals) do
		if obj.Parent then
			if obj:IsA("ImageLabel") then
				obj.ImageColor3 = color
			else
				obj.TextColor3 = color
			end
		end
	end
end

local userProfile = Instance.new("Frame")
userProfile.Name = "UserProfile"
userProfile.AnchorPoint = Vector2.new(0, 1)
userProfile.Position = UDim2.fromScale(0, 1)
userProfile.Size = UDim2.new(1, 0, 0, 41)
userProfile.BackgroundTransparency = 1
userProfile.BorderSizePixel = 0
userProfile.Parent = sidebar

local profilePadding = Instance.new("UIPadding")
profilePadding.PaddingTop = UDim.new(0, 8)
profilePadding.PaddingBottom = UDim.new(0, 8)
profilePadding.PaddingLeft = UDim.new(0, 10)
profilePadding.PaddingRight = UDim.new(0, 10)
profilePadding.Parent = userProfile

local userAvatar = Instance.new("Frame")
userAvatar.Name = "Avatar"
userAvatar.AnchorPoint = Vector2.new(0, 0.5)
userAvatar.Position = UDim2.fromScale(0, 0.5)
userAvatar.Size = UDim2.fromOffset(24, 24)
userAvatar.BackgroundColor3 = Color3.new(1, 1, 1)
userAvatar.BorderSizePixel = 0
userAvatar.Parent = userProfile

local avatarCorner = Instance.new("UICorner")
avatarCorner.CornerRadius = UDim.new(1, 0)
avatarCorner.Parent = userAvatar

local avatarGradient = Instance.new("UIGradient")
avatarGradient.Rotation = 45
avatarGradient.Color = ColorSequence.new(
	Color3.fromHex("#4a4a4a"),
	Color3.fromHex("#222222")
)
avatarGradient.Parent = userAvatar

local avatarIcon = Instance.new("ImageLabel")
avatarIcon.Name = "Icon"
avatarIcon.AnchorPoint = Vector2.new(0.5, 0.5)
avatarIcon.Position = UDim2.fromScale(0.5, 0.5)
avatarIcon.Size = UDim2.fromOffset(12, 12)
avatarIcon.BackgroundTransparency = 1
avatarIcon.Image = "rbxassetid://0"
avatarIcon.ImageColor3 = Color3.fromHex("#999999")
avatarIcon.ScaleType = Enum.ScaleType.Fit
avatarIcon.Parent = userAvatar

local avatarImg = Instance.new("ImageLabel")
avatarImg.Name = "AvatarImage"
avatarImg.Size = UDim2.fromScale(1, 1)
avatarImg.BackgroundTransparency = 1
avatarImg.ScaleType = Enum.ScaleType.Crop
avatarImg.Visible = false
avatarImg.ZIndex = 2
avatarImg.Parent = userAvatar

local avatarImgCorner = Instance.new("UICorner")
avatarImgCorner.CornerRadius = UDim.new(1, 0)
avatarImgCorner.Parent = avatarImg

local avatarUserId = tonumber(config.Uid) or (if player then player.UserId else 1)
if config.Avatar then
	avatarImg.Image = resolveIconAsset(config.Avatar)
	avatarImg.Visible = (avatarImg.Image ~= "" and avatarImg.Image ~= "rbxassetid://0")
elseif avatarUserId > 0 then
	task.spawn(function()
		local ok, thumb, isReady = pcall(function()
			return Players:GetUserThumbnailAsync(
				avatarUserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
		end)

		if not avatarImg.Parent then
			return
		end

		if ok and type(thumb) == "string" and thumb ~= "" and isReady then
			avatarImg.Image = thumb
			avatarImg.Visible = true
		else
			avatarImg.Image = string.format(
				"rbxthumb://type=AvatarHeadShot&id=%d&w=100&h=100",
				avatarUserId
			)
			avatarImg.Visible = true
		end
	end)
end

local userInfo = Instance.new("Frame")
userInfo.Name = "Info"
userInfo.AnchorPoint = Vector2.new(0, 0.5)
userInfo.Position = UDim2.new(0, 31, 0.5, 0)
userInfo.Size = UDim2.new(1, -51, 0, 27)
userInfo.BackgroundTransparency = 1
userInfo.BorderSizePixel = 0
userInfo.Parent = userProfile

local infoLayout = Instance.new("UIListLayout")
infoLayout.FillDirection = Enum.FillDirection.Vertical
infoLayout.VerticalAlignment = Enum.VerticalAlignment.Center
infoLayout.Padding = UDim.new(0, 1)
infoLayout.SortOrder = Enum.SortOrder.LayoutOrder
infoLayout.Parent = userInfo

local userName = Instance.new("TextLabel")
userName.Name = "UserName"
userName.LayoutOrder = 1
userName.Size = UDim2.new(1, 0, 0, 14)
userName.BackgroundTransparency = 1
local displayName = if player then (if player.DisplayName ~= "" then player.DisplayName else player.Name) else "Guest"
userName.Text = config.UserName or displayName
userName.TextColor3 = Color3.fromHex("#ffffff")
userName.TextSize = 14
userName.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
userName.TextXAlignment = Enum.TextXAlignment.Left
userName.TextYAlignment = Enum.TextYAlignment.Center
userName.TextTruncate = Enum.TextTruncate.AtEnd
userName.Parent = userInfo

local userUid = Instance.new("TextLabel")
userUid.Name = "UserUid"
userUid.LayoutOrder = 2
userUid.Size = UDim2.new(1, 0, 0, 12)
userUid.BackgroundTransparency = 1
local uidValue = if config.Uid ~= nil then config.Uid else (if player then player.UserId else 0)
userUid.Text = "uid: " .. tostring(uidValue)
userUid.TextColor3 = Color3.fromHex("#888888")
userUid.TextSize = 12
userUid.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
userUid.TextXAlignment = Enum.TextXAlignment.Left
userUid.TextYAlignment = Enum.TextYAlignment.Center
userUid.Parent = userInfo

settingsBtn = Instance.new("ImageButton")
settingsBtn.Name = "SettingsBtn"
settingsBtn.AnchorPoint = Vector2.new(1, 0.5)
settingsBtn.Position = UDim2.fromScale(1, 0.5)
settingsBtn.Size = UDim2.fromOffset(13, 13)
settingsBtn.BackgroundTransparency = 1
settingsBtn.AutoButtonColor = false
settingsBtn.Image = SETTINGS_ICON
settingsBtn.ImageColor3 = Color3.fromHex("#777777")
settingsBtn.ScaleType = Enum.ScaleType.Fit
settingsBtn.Parent = userProfile
if bindSettingsBtn then
	bindSettingsBtn()
end

local sidebarDivider = Instance.new("Frame")
sidebarDivider.Name = "SidebarDivider"
sidebarDivider.Position = UDim2.fromOffset(149, 0)
sidebarDivider.Size = UDim2.new(0, 1, 1, 0)
sidebarDivider.BackgroundColor3 = COLORS.Border
sidebarDivider.BorderSizePixel = 0
sidebarDivider.Parent = container

content = Instance.new("Frame")
content.Name = "Content"
content.Position = UDim2.fromOffset(150, 0)
content.Size = UDim2.new(1, -150, 1, 0)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.Parent = container

	local guiAnimToken = 0

	setGuiOpen = function(state: boolean)
		if state == isGuiOpen then
			return
		end
		isGuiOpen = state
		guiAnimToken += 1
		local myToken = guiAnimToken

		local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

		if state then
			gui.Visible = true
			TweenService:Create(container, info, { GroupTransparency = 0 }):Play()
			TweenService:Create(guiStroke, info, { Transparency = 0 }):Play()
		else
			closeAllPopups()

			local closeTween = TweenService:Create(container, info, { GroupTransparency = 1 })
			closeTween:Play()
			TweenService:Create(guiStroke, info, { Transparency = 1 }):Play()

			closeTween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed and guiAnimToken == myToken and not isGuiOpen then
					gui.Visible = false
				end
			end)
		end
	end

	-- Sync ToggleKey passed to CreateWindow
	if Library._uiKeybind and isValidKey(config.ToggleKey) then
		Library._uiKeybind.SetKey(config.ToggleKey)
	end

	return Window
end

function Library:ExportConfig(): string
	local data = { t = {}, o = {}, u = {} }

	for idx, toggle in pairs(Library.Toggles) do
		data.t[idx] = toggle.Value == true
	end

	for idx, opt in pairs(Library.Options) do
		if opt.Type == "ColorPicker" and typeof(opt.Value) == "Color3" then
			data.o[idx] = { c = opt.Value:ToHex() }
		elseif opt.Type == "KeyPicker" then
			local k = if opt.GetKey then opt.GetKey() else opt.Value
			local m = if opt.GetMode then opt.GetMode() else opt.Mode
			data.o[idx] = { k = serializeEnumKey(k), m = m }
		else
			data.o[idx] = opt.Value
		end
	end

	if Library._accentPicker then
		data.u.a = currentAccentColor:ToHex()
	end
	if Library._uiKeybind then
		data.u.k = serializeEnumKey(Library._uiKeybind.GetKey())
	end

	local json = HttpService:JSONEncode(data)
	local salt = string.char(math.random(0, 255), math.random(0, 255), math.random(0, 255), math.random(0, 255))
	local packet = u32be(crc32(json)) .. json
	return CFG_PREFIX .. base64Encode(salt .. xorStream(packet, salt))
end

function Library:ImportConfig(configKey: string): (boolean, string?)
	if type(configKey) ~= "string" then
		return false, "Invalid config format"
	end

	local clean = string.gsub(configKey, "%s+", "")
	if string.sub(clean, 1, #CFG_PREFIX) ~= CFG_PREFIX then
		return false, "Invalid config prefix"
	end

	local raw = base64Decode(string.sub(clean, #CFG_PREFIX + 1))
	if not raw or #raw < 9 then
		return false, "Corrupted config data"
	end

	local salt = string.sub(raw, 1, 4)
	local decrypted = xorStream(string.sub(raw, 5), salt)
	local storedCrc = readU32BE(decrypted, 1)
	local json = string.sub(decrypted, 5)

	if crc32(json) ~= storedCrc then
		return false, "Checksum mismatch"
	end

	local ok, data = pcall(function()
		return HttpService:JSONDecode(json)
	end)
	if not ok or type(data) ~= "table" then
		return false, "Failed to parse config"
	end

	-- Options first: setting the mode of a keybind resets its active state, so toggles come after
	if type(data.o) == "table" then
		for idx, val in pairs(data.o) do
			local opt = Library.Options[idx]
			if opt then
				if opt.Type == "ColorPicker" and type(val) == "table" and type(val.c) == "string" then
					local okCol, col = pcall(Color3.fromHex, val.c)
					if okCol and opt.SetValue then
						opt:SetValue(col)
					end
				elseif opt.Type == "KeyPicker" and type(val) == "table" then
					if opt.SetMode and type(val.m) == "string" then
						opt:SetMode(val.m)
					end
					if opt.SetValue then
						opt:SetValue(deserializeEnumKey(val.k))
					end
				elseif opt.SetValue then
					-- Only pass values that match the option type
					if (opt.Type == "Slider" and type(val) == "number")
						or (opt.Type == "Input" and type(val) == "string")
						or (opt.Type == "Dropdown" and (type(val) == "string" or type(val) == "table")) then
						opt:SetValue(val)
					end
				end
			end
		end
	end

	if type(data.t) == "table" then
		for idx, val in pairs(data.t) do
			local toggle = Library.Toggles[idx]
			if toggle and toggle.SetValue then
				toggle:SetValue(val == true)
			end
		end
	end

	if type(data.u) == "table" then
		if type(data.u.a) == "string" and Library._accentPicker then
			local okCol, col = pcall(Color3.fromHex, data.u.a)
			if okCol then
				Library._accentPicker.SetValue(col, true)
			end
		end
		if Library._uiKeybind then
			-- Also clear the key when the config has none
			Library._uiKeybind.SetKey(deserializeEnumKey(data.u.k))
		end
	end

	return true, nil
end

isPointInGui = function(guiObj: GuiObject, pos: Vector2): boolean
	if not guiObj.Visible then
		return false
	end
	local p = guiObj.AbsolutePosition
	local s = guiObj.AbsoluteSize
	return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

findAncestorCard = function(instance: Instance): GuiObject?
	local curr = instance.Parent
	while curr do
		if curr:IsA("GuiObject") and string.sub(curr.Name, 1, 5) == "Card_" then
			return curr
		end
		curr = curr.Parent
	end
	return nil
end

local KEY_DISPLAY_NAMES = {
	[Enum.KeyCode.LeftAlt] = "LAlt",
	[Enum.KeyCode.RightAlt] = "RAlt",
	[Enum.KeyCode.LeftShift] = "LShift",
	[Enum.KeyCode.RightShift] = "RShift",
	[Enum.KeyCode.LeftControl] = "LCtrl",
	[Enum.KeyCode.RightControl] = "RCtrl",
	[Enum.KeyCode.LeftSuper] = "LWin",
	[Enum.KeyCode.RightSuper] = "RWin",
	[Enum.KeyCode.CapsLock] = "Caps",
	[Enum.KeyCode.Space] = "Space",
	[Enum.KeyCode.Tab] = "Tab",
	[Enum.KeyCode.Backspace] = "Back",
	[Enum.KeyCode.Return] = "Enter",
	[Enum.KeyCode.Insert] = "Ins",
	[Enum.KeyCode.Delete] = "Del",
	[Enum.KeyCode.Home] = "Home",
	[Enum.KeyCode.End] = "End",
	[Enum.KeyCode.PageUp] = "PgUp",
	[Enum.KeyCode.PageDown] = "PgDn",
	[Enum.KeyCode.Up] = "Up",
	[Enum.KeyCode.Down] = "Down",
	[Enum.KeyCode.Left] = "Left",
	[Enum.KeyCode.Right] = "Right",
	[Enum.KeyCode.Backquote] = "`",
	[Enum.KeyCode.Minus] = "-",
	[Enum.KeyCode.Equals] = "=",
	[Enum.KeyCode.LeftBracket] = "[",
	[Enum.KeyCode.RightBracket] = "]",
	[Enum.KeyCode.BackSlash] = "\\",
	[Enum.KeyCode.Semicolon] = ";",
	[Enum.KeyCode.Quote] = "'",
	[Enum.KeyCode.Comma] = ",",
	[Enum.KeyCode.Period] = ".",
	[Enum.KeyCode.Slash] = "/",
	[Enum.KeyCode.Zero] = "0",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6",
	[Enum.KeyCode.Seven] = "7",
	[Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9",
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}

local KEYBIND_MODES = { "Hold", "Toggle", "Always" }

local function formatKeybind(key: any): string
	if not isValidKey(key) then
		return "None"
	end
	return KEY_DISPLAY_NAMES[key] or key.Name
end

local function matchesKeybindInput(input: InputObject, key: any): boolean
	if not isValidKey(key) then
		return false
	end
	if key.EnumType == Enum.KeyCode then
		return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == key
	elseif key.EnumType == Enum.UserInputType then
		return input.UserInputType == key
	end
	return false
end

function createKeybindWidget(
	row: Frame,
	defaultKey: (Enum.KeyCode | Enum.UserInputType)?,
	defaultMode: string?,
	showModes: boolean?,
	callback: ((boolean, (Enum.KeyCode | Enum.UserInputType)?, string, string?) -> ())?,
	onWidthChanged: ((number) -> ())?,
	ignoreGameProcessed: boolean?
)
	local modesEnabled = if showModes == false then false else true
	local currentKey: (Enum.KeyCode | Enum.UserInputType)? = defaultKey
	local currentMode = if defaultMode == "Hold" or defaultMode == "Toggle" or defaultMode == "Always"
		then defaultMode
		else "Toggle"
	local isActive = (currentMode == "Always")
	local isListening = false
	local listeningArmed = false
	local isMenuOpen = false
	local isHovered = false
	local menuAnimToken = 0
	local suppressNextMenuClick = false

	local wrapper = Instance.new("Frame")
	wrapper.Name = "Keybind"
	wrapper.AnchorPoint = Vector2.new(1, 0.5)
	wrapper.Position = UDim2.fromScale(1, 0.5)
	wrapper.Size = UDim2.fromOffset(26, 19)
	wrapper.BackgroundTransparency = 1
	wrapper.BorderSizePixel = 0
	wrapper.ZIndex = 2
	wrapper.Parent = row

	local btn = Instance.new("TextButton")
	btn.Name = "Button"
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundColor3 = COLORS.KeybindBg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = wrapper

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 4)
	btnCorner.Parent = btn

	local btnStroke = Instance.new("UIStroke")
	btnStroke.Color = COLORS.KeybindBorder
	btnStroke.Thickness = 1
	btnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	btnStroke.Parent = btn

	local btnLabel = Instance.new("TextLabel")
	btnLabel.Name = "Label"
	btnLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	btnLabel.Position = UDim2.fromScale(0.5, 0.5)
	btnLabel.Size = UDim2.fromScale(1, 1)
	btnLabel.BackgroundTransparency = 1
	btnLabel.Text = formatKeybind(currentKey)
	btnLabel.TextColor3 = if currentKey == nil then COLORS.KeybindTextEmpty else COLORS.KeybindText
	btnLabel.TextSize = 13
	btnLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	btnLabel.TextXAlignment = Enum.TextXAlignment.Center
	btnLabel.TextYAlignment = Enum.TextYAlignment.Center
	btnLabel.Parent = btn

	local currentWidth = 26
	local widthRequestId = 0

	local function applyButtonWidth(textWidth: number, instant: boolean?)
		local targetWidth = math.max(26, math.ceil(textWidth) + 12)
		if targetWidth ~= currentWidth then
			currentWidth = targetWidth
			if instant then
				wrapper.Size = UDim2.fromOffset(targetWidth, 19)
			else
				TweenService:Create(
					wrapper,
					TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = UDim2.fromOffset(targetWidth, 19) }
				):Play()
			end
			if onWidthChanged then
				onWidthChanged(targetWidth + 2)
			end
		end
	end

	local function updateWidthForText(textStr: string, instant: boolean?)
		if btnLabel.TextBounds.X > 0 then
			applyButtonWidth(btnLabel.TextBounds.X, instant)
		else
			applyButtonWidth(#textStr * 6, instant)
		end

		widthRequestId += 1
		local reqId = widthRequestId
		task.spawn(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Text = textStr
			params.Font = btnLabel.FontFace
			params.Size = btnLabel.TextSize
			params.Width = 0

			local ok, bounds = pcall(function()
				return TextService:GetTextBoundsAsync(params)
			end)
			if ok and reqId == widthRequestId and bounds.X > 0 then
				applyButtonWidth(bounds.X, instant)
			end
		end)
	end

	btnLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
		if btnLabel.TextBounds.X > 0 then
			applyButtonWidth(btnLabel.TextBounds.X, false)
		end
	end)

	local function updateButtonVisual(instant: boolean?)
		local displayStr = if isListening then "..." else formatKeybind(currentKey)
		if btnLabel.Text ~= displayStr then
			btnLabel.Text = displayStr
		end
		updateWidthForText(displayStr, instant)

		local isHighlighted = isListening or isMenuOpen
		local targetBg = if isHighlighted then COLORS.KeybindBgActive else COLORS.KeybindBg
		local targetBorder = if isHighlighted
			then COLORS.KeybindBorderActive
			elseif isHovered then COLORS.KeybindBorderHover
			else COLORS.KeybindBorder

		local targetTextColor
		if isHighlighted then
			targetTextColor = COLORS.KeybindTextActive
		elseif currentKey == nil then
			targetTextColor = if isHovered then COLORS.KeybindTextEmptyHover else COLORS.KeybindTextEmpty
		else
			targetTextColor = if isHovered then COLORS.KeybindTextActive else COLORS.KeybindText
		end

		if instant then
			btn.BackgroundColor3 = targetBg
			btnStroke.Color = targetBorder
			btnLabel.TextColor3 = targetTextColor
		else
			local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(btn, info, { BackgroundColor3 = targetBg }):Play()
			TweenService:Create(btnStroke, info, { Color = targetBorder }):Play()
			TweenService:Create(btnLabel, info, { TextColor3 = targetTextColor }):Play()
		end
	end

	local optionHeight = 18
	local optionGap = 1
	local menuPad = 3
	local menuHeight = menuPad * 2 + #KEYBIND_MODES * optionHeight + (#KEYBIND_MODES - 1) * optionGap

	local menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.AnchorPoint = Vector2.new(1, 0)
	menu.Position = UDim2.new(1, 0, 1, -4)
	menu.Size = UDim2.fromOffset(84, menuHeight)
	menu.BackgroundColor3 = COLORS.KeybindMenuBg
	menu.BackgroundTransparency = 1
	menu.BorderSizePixel = 0
	menu.Visible = false
	menu.ZIndex = 70
	menu.Parent = wrapper

	local menuCorner = Instance.new("UICorner")
	menuCorner.CornerRadius = UDim.new(0, 5)
	menuCorner.Parent = menu

	local menuStroke = Instance.new("UIStroke")
	menuStroke.Color = COLORS.KeybindBorder
	menuStroke.Thickness = 1
	menuStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	menuStroke.Transparency = 1
	menuStroke.Parent = menu

	local menuPadding = Instance.new("UIPadding")
	menuPadding.PaddingTop = UDim.new(0, menuPad)
	menuPadding.PaddingBottom = UDim.new(0, menuPad)
	menuPadding.PaddingLeft = UDim.new(0, menuPad)
	menuPadding.PaddingRight = UDim.new(0, menuPad)
	menuPadding.Parent = menu

	local menuLayout = Instance.new("UIListLayout")
	menuLayout.FillDirection = Enum.FillDirection.Vertical
	menuLayout.Padding = UDim.new(0, optionGap)
	menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
	menuLayout.Parent = menu

	local optionRows = {}

	local function refreshModeOptions(instant: boolean?)
		local stdInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, opt in ipairs(optionRows) do
			local active = (opt.Mode == currentMode)
			local targetColor = if active
				then COLORS.KeybindOptionActive
				elseif opt.Hovered then COLORS.KeybindOptionHover
				else COLORS.KeybindOption
			local checkTrans = if active then 0 else 1
			local checkScaleTarget = if active then 1 else 0.7

			if instant then
				opt.Label.TextColor3 = targetColor
				opt.CheckScale.Scale = checkScaleTarget
				if isMenuOpen then
					if opt.CheckVisual:IsA("ImageLabel") then
						opt.CheckVisual.ImageTransparency = checkTrans
					else
						opt.CheckVisual.TextTransparency = checkTrans
					end
				end
			else
				TweenService:Create(opt.Label, stdInfo, { TextColor3 = targetColor }):Play()
				local scaleInfo = TweenInfo.new(
					0.22,
					if active then Enum.EasingStyle.Back else Enum.EasingStyle.Quad,
					Enum.EasingDirection.Out
				)
				TweenService:Create(opt.CheckScale, scaleInfo, { Scale = checkScaleTarget }):Play()

				if isMenuOpen then
					if opt.CheckVisual:IsA("ImageLabel") then
						TweenService:Create(opt.CheckVisual, stdInfo, { ImageTransparency = checkTrans }):Play()
					else
						TweenService:Create(opt.CheckVisual, stdInfo, { TextTransparency = checkTrans }):Play()
					end
				end
			end
		end
	end

	local setMenuOpen: (boolean) -> ()
	local function closeMenuSelf()
		setMenuOpen(false)
	end

	local setListening: (boolean) -> ()
	local function cancelListeningSelf()
		setListening(false)
	end

	setMenuOpen = function(state: boolean)
		if not modesEnabled or state == isMenuOpen then
			return
		end

		if state then
			if activePopupClose and activePopupClose ~= closeMenuSelf then
				activePopupClose()
			end
			activePopupClose = closeMenuSelf
			if isListening then
				setListening(false)
			end
		elseif activePopupClose == closeMenuSelf then
			activePopupClose = nil
		end

		isMenuOpen = state
		menuAnimToken += 1
		local myToken = menuAnimToken

		local card = findAncestorCard(row)
		local menuInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

		if state then
			row.ZIndex = 60
			if card then
				card.ZIndex = 20
			end
			menu.Visible = true
			updateButtonVisual(false)

			TweenService:Create(menu, menuInfo, {
				Position = UDim2.new(1, 0, 1, 4),
				BackgroundTransparency = 0,
			}):Play()
			TweenService:Create(menuStroke, menuInfo, { Transparency = 0 }):Play()

			for _, opt in ipairs(optionRows) do
				local active = (opt.Mode == currentMode)
				TweenService:Create(opt.Label, menuInfo, { TextTransparency = 0 }):Play()
				if opt.CheckVisual:IsA("ImageLabel") then
					TweenService:Create(opt.CheckVisual, menuInfo, { ImageTransparency = if active then 0 else 1 }):Play()
				else
					TweenService:Create(opt.CheckVisual, menuInfo, { TextTransparency = if active then 0 else 1 }):Play()
				end
			end
		else
			updateButtonVisual(false)

			local closeTween = TweenService:Create(menu, menuInfo, {
				Position = UDim2.new(1, 0, 1, -4),
				BackgroundTransparency = 1,
			})
			closeTween:Play()
			TweenService:Create(menuStroke, menuInfo, { Transparency = 1 }):Play()

			for _, opt in ipairs(optionRows) do
				TweenService:Create(opt.Label, menuInfo, { TextTransparency = 1 }):Play()
				if opt.CheckVisual:IsA("ImageLabel") then
					TweenService:Create(opt.CheckVisual, menuInfo, { ImageTransparency = 1 }):Play()
				else
					TweenService:Create(opt.CheckVisual, menuInfo, { TextTransparency = 1 }):Play()
				end
			end

			closeTween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed and menuAnimToken == myToken and not isMenuOpen then
					menu.Visible = false
					if not isListening then
						row.ZIndex = 1
						-- Do not drop the card below another popup that is already open
						if card and activePopupClose == nil then
							card.ZIndex = 1
						end
					end
				end
			end)
		end
	end

	setListening = function(state: boolean)
		if state == isListening then
			return
		end

		if state then
			if activeListeningCancel and activeListeningCancel ~= cancelListeningSelf then
				activeListeningCancel()
			end
			activeListeningCancel = cancelListeningSelf
			if activePopupClose then
				activePopupClose()
			end
			if currentMode == "Hold" and isActive then
				isActive = false
				if callback then
					callback(false, currentKey, currentMode, "Trigger")
				end
			end
		elseif activeListeningCancel == cancelListeningSelf then
			activeListeningCancel = nil
		end

		isListening = state
		listeningArmed = false

		local card = findAncestorCard(row)
		if state then
			row.ZIndex = 60
			if card then
				card.ZIndex = 20
			end
			task.defer(function()
				if isListening then
					listeningArmed = true
				end
			end)
		elseif not isMenuOpen then
			row.ZIndex = 1
			if card and activePopupClose == nil then
				card.ZIndex = 1
			end
		end

		updateButtonVisual(false)
	end

	for index, modeName in ipairs(KEYBIND_MODES) do
		local optBtn = Instance.new("TextButton")
		optBtn.Name = "Mode_" .. modeName
		optBtn.LayoutOrder = index
		optBtn.Size = UDim2.new(1, 0, 0, optionHeight)
		optBtn.BackgroundColor3 = COLORS.DropdownOptionHoverBg
		optBtn.BackgroundTransparency = 1
		optBtn.BorderSizePixel = 0
		optBtn.AutoButtonColor = false
		optBtn.Text = ""
		optBtn.Parent = menu

		local optCorner = Instance.new("UICorner")
		optCorner.CornerRadius = UDim.new(0, 3)
		optCorner.Parent = optBtn

		local optPadding = Instance.new("UIPadding")
		optPadding.PaddingLeft = UDim.new(0, 6)
		optPadding.PaddingRight = UDim.new(0, 6)
		optPadding.Parent = optBtn

		local optLabel = Instance.new("TextLabel")
		optLabel.Name = "Label"
		optLabel.Size = UDim2.new(1, -15, 1, 0)
		optLabel.BackgroundTransparency = 1
		optLabel.Text = modeName
		optLabel.TextColor3 = COLORS.KeybindOption
		optLabel.TextTransparency = 1
		optLabel.TextSize = 13
		optLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
		optLabel.TextXAlignment = Enum.TextXAlignment.Left
		optLabel.TextYAlignment = Enum.TextYAlignment.Center
		optLabel.Parent = optBtn

		local checkHolder = Instance.new("Frame")
		checkHolder.Name = "Check"
		checkHolder.AnchorPoint = Vector2.new(1, 0.5)
		checkHolder.Position = UDim2.fromScale(1, 0.5)
		checkHolder.Size = UDim2.fromOffset(11, 9)
		checkHolder.BackgroundTransparency = 1
		checkHolder.Parent = optBtn

		local checkScale = Instance.new("UIScale")
		checkScale.Scale = if modeName == currentMode then 1 else 0.7
		checkScale.Parent = checkHolder

		local checkVisual: GuiObject
		if CHECKMARK_ICON ~= "" and CHECKMARK_ICON ~= "rbxassetid://0" then
			local checkImg = Instance.new("ImageLabel")
			checkImg.Name = "Icon"
			checkImg.Size = UDim2.fromScale(1, 1)
			checkImg.BackgroundTransparency = 1
			checkImg.Image = CHECKMARK_ICON
			checkImg.ImageColor3 = currentAccentColor
			checkImg.ImageTransparency = 1
			checkImg.ScaleType = Enum.ScaleType.Fit
			checkImg.Parent = checkHolder
			checkVisual = checkImg
			table.insert(accentCheckVisuals, checkVisual)
		else
			local checkTxt = Instance.new("TextLabel")
			checkTxt.Name = "Icon"
			checkTxt.Size = UDim2.fromScale(1, 1)
			checkTxt.BackgroundTransparency = 1
			checkTxt.Text = "✓"
			checkTxt.TextColor3 = currentAccentColor
			checkTxt.TextTransparency = 1
			checkTxt.TextSize = 11
			checkTxt.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Bold)
			checkTxt.Parent = checkHolder
			checkVisual = checkTxt
			table.insert(accentCheckVisuals, checkVisual)
		end

		local optData = {
			Mode = modeName,
			Button = optBtn,
			Label = optLabel,
			CheckVisual = checkVisual,
			CheckScale = checkScale,
			Hovered = false,
		}
		table.insert(optionRows, optData)

		optBtn.MouseEnter:Connect(function()
			optData.Hovered = true
			local hoverInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if currentMode ~= modeName then
				TweenService:Create(optLabel, hoverInfo, { TextColor3 = COLORS.KeybindOptionHover }):Play()
			end
		end)

		optBtn.MouseLeave:Connect(function()
			optData.Hovered = false
			local hoverInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if currentMode ~= modeName then
				TweenService:Create(optLabel, hoverInfo, { TextColor3 = COLORS.KeybindOption }):Play()
			end
		end)

		optBtn.MouseButton1Click:Connect(function()
			if currentMode ~= modeName then
				currentMode = modeName
				isActive = (modeName == "Always")
				refreshModeOptions(false)
				if callback then
					callback(isActive, currentKey, currentMode, "Mode")
				end
				if notify then
					notify("Mode changed — " .. modeName, "success", 2.6)
				end
			end
			setMenuOpen(false)
		end)
	end

	btn.MouseEnter:Connect(function()
		isHovered = true
		updateButtonVisual(false)
	end)

	btn.MouseLeave:Connect(function()
		isHovered = false
		updateButtonVisual(false)
	end)

	btn.MouseButton1Click:Connect(function()
		if isListening then
			setListening(false)
		else
			setListening(true)
		end
	end)

	btn.MouseButton2Click:Connect(function()
		if suppressNextMenuClick then
			suppressNextMenuClick = false
			return
		end
		if isListening then
			setListening(false)
		end
		setMenuOpen(not isMenuOpen)
	end)

	local inputBeganConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if isListening and listeningArmed then
			if UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			local uType = input.UserInputType
			if uType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Unknown then
					return
				end
				if input.KeyCode == Enum.KeyCode.Escape then
					suppressEscapePopupClose = true
					task.defer(function()
						suppressEscapePopupClose = false
					end)
					currentKey = nil
					if notify then
						notify("Keybind cleared — Binding was cancelled", "error", 2.6)
					end
				else
					currentKey = input.KeyCode
					if notify then
						notify("Keybind updated — " .. formatKeybind(currentKey), "success", 2.6)
					end
				end
				isActive = (currentMode == "Always")
				setListening(false)
				if callback then
					callback(isActive, currentKey, currentMode, "Bind")
				end
			elseif uType == Enum.UserInputType.MouseButton2 or uType == Enum.UserInputType.MouseButton3 then
				if uType == Enum.UserInputType.MouseButton2 then
					local pos = Vector2.new(input.Position.X, input.Position.Y)
					if isPointInGui(btn, pos) then
						suppressNextMenuClick = true
					end
				end
				currentKey = uType
				isActive = (currentMode == "Always")
				setListening(false)
				if notify then
					notify("Keybind updated — " .. formatKeybind(currentKey), "success", 2.6)
				end
				if callback then
					callback(isActive, currentKey, currentMode, "Bind")
				end
			elseif uType == Enum.UserInputType.MouseButton1 or uType == Enum.UserInputType.Touch then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				if not isPointInGui(btn, pos) then
					setListening(false)
				end
			end
			return
		end

		if isMenuOpen and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch) then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			if not isPointInGui(btn, pos) and not isPointInGui(menu, pos) then
				setMenuOpen(false)
			end
		end

		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end

		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			return
		end

		if (ignoreGameProcessed or not gameProcessed) and not isListening and currentKey ~= nil then
			if input.UserInputType == Enum.UserInputType.MouseButton2 and isGuiOpen and gui then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				if isPointInGui(gui, pos) then
					return
				end
			end

			if matchesKeybindInput(input, currentKey) then
				if currentMode == "Hold" then
					if not isActive then
						isActive = true
						if callback then
							callback(true, currentKey, currentMode, "Trigger")
						end
					end
				elseif currentMode == "Toggle" then
					isActive = not isActive
					if callback then
						callback(isActive, currentKey, currentMode, "Trigger")
					end
				end
			end
		end
	end)

	local inputEndedConn = UserInputService.InputEnded:Connect(function(input)
		-- Clear the suppressed menu click only after the button is released
		if input.UserInputType == Enum.UserInputType.MouseButton2 and suppressNextMenuClick then
			task.delay(0.08, function()
				suppressNextMenuClick = false
			end)
		end
		if not isListening and currentKey ~= nil and currentMode == "Hold" then
			if matchesKeybindInput(input, currentKey) and isActive then
				isActive = false
				if callback then
					callback(false, currentKey, currentMode, "Trigger")
				end
			end
		end
	end)

	-- Release Hold state if the game window loses focus
	local focusLostConn = UserInputService.WindowFocusReleased:Connect(function()
		if currentMode == "Hold" and isActive then
			isActive = false
			if callback then
				callback(false, currentKey, currentMode, "Trigger")
			end
		end
	end)

	wrapper.Destroying:Connect(function()
		if activePopupClose == closeMenuSelf then
			activePopupClose = nil
		end
		if activeListeningCancel == cancelListeningSelf then
			activeListeningCancel = nil
		end
		inputBeganConn:Disconnect()
		inputEndedConn:Disconnect()
		focusLostConn:Disconnect()
	end)

	refreshModeOptions(true)
	updateButtonVisual(true)

	return {
		Instance = wrapper,
		SetKey = function(newKey: (Enum.KeyCode | Enum.UserInputType)?)
			currentKey = newKey
			isActive = (currentMode == "Always")
			updateButtonVisual(false)
			if callback then
				callback(isActive, currentKey, currentMode, "Bind")
			end
		end,
		GetKey = function(): (Enum.KeyCode | Enum.UserInputType)?
			return currentKey
		end,
		SetMode = function(mode: string)
			if mode == "Hold" or mode == "Toggle" or mode == "Always" then
				currentMode = mode
				isActive = (mode == "Always")
				refreshModeOptions(false)
				if callback then
					callback(isActive, currentKey, currentMode, "Mode")
				end
			end
		end,
		GetMode = function(): string
			return currentMode
		end,
		IsActive = function(): boolean
			return isActive
		end,
		SetActive = function(state: boolean)
			isActive = state == true
		end,
		SetMenuOpen = setMenuOpen,
	}
end

trackConn(UserInputService.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
		local focused = UserInputService:GetFocusedTextBox()
		if focused then
			focused:ReleaseFocus(false)
			return
		end
		if activeListeningCancel == nil and not suppressEscapePopupClose then
			closeAllPopups()
		end
	end
end))

function createCard(parent: Instance, title: string)
	local card = Instance.new("Frame")
	card.Name = "Card_" .. title
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = COLORS.CardBg
	card.BorderSizePixel = 0
	card.Parent = parent

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 8)
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = COLORS.CardBorder
	cardStroke.Thickness = 1
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Parent = card

	local cardLayout = Instance.new("UIListLayout")
	cardLayout.FillDirection = Enum.FillDirection.Vertical
	cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cardLayout.Parent = card

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, 32)
	header.BackgroundColor3 = COLORS.CardHeader
	header.BorderSizePixel = 0
	header.Parent = card

	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 7)
	headerCorner.Parent = header

	local headerBottomFix = Instance.new("Frame")
	headerBottomFix.Name = "BottomFix"
	headerBottomFix.AnchorPoint = Vector2.new(0, 1)
	headerBottomFix.Position = UDim2.fromScale(0, 1)
	headerBottomFix.Size = UDim2.new(1, 0, 0, 7)
	headerBottomFix.BackgroundColor3 = COLORS.CardHeader
	headerBottomFix.BorderSizePixel = 0
	headerBottomFix.ZIndex = 1
	headerBottomFix.Parent = header

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Position = UDim2.fromOffset(10, 0)
	titleLabel.Size = UDim2.new(1, -20, 1, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = title
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.TextSize = 15
	titleLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.SemiBold)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextYAlignment = Enum.TextYAlignment.Center
	titleLabel.ZIndex = 2
	titleLabel.Parent = header

	local titleGradient = Instance.new("UIGradient")
	titleGradient.Rotation = 90
	titleGradient.Color = ColorSequence.new(
		Color3.fromHex("#ffffff"),
		Color3.fromHex("#8a8a8a")
	)
	titleGradient.Parent = titleLabel

	local headerDivider = Instance.new("Frame")
	headerDivider.Name = "Divider"
	headerDivider.LayoutOrder = 2
	headerDivider.Size = UDim2.new(1, 0, 0, 1)
	headerDivider.BackgroundColor3 = COLORS.CardBorder
	headerDivider.BorderSizePixel = 0
	headerDivider.Parent = card

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.LayoutOrder = 3
	body.Size = UDim2.new(1, 0, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Parent = card

	local bodyConstraint = Instance.new("UISizeConstraint")
	bodyConstraint.MinSize = Vector2.new(0, 20)
	bodyConstraint.Parent = body

	local bodyPadding = Instance.new("UIPadding")
	bodyPadding.PaddingTop = UDim.new(0, 10)
	bodyPadding.PaddingBottom = UDim.new(0, 10)
	bodyPadding.PaddingLeft = UDim.new(0, 10)
	bodyPadding.PaddingRight = UDim.new(0, 10)
	bodyPadding.Parent = body

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.FillDirection = Enum.FillDirection.Vertical
	bodyLayout.Padding = UDim.new(0, 6)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = body

	return {
		Card = card,
		Header = header,
		Body = body,
	}
end

-- Take the highest existing order + 1 so that deleting a child cannot create duplicates
local function nextLayoutOrder(parent: Instance): number
	local maxOrder = 0
	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("GuiObject") then
			maxOrder = math.max(maxOrder, child.LayoutOrder)
		end
	end
	return maxOrder + 1
end

function createDivider(parent: Instance)
	local wrapper = Instance.new("Frame")
	wrapper.Name = "CardDivider"
	wrapper.LayoutOrder = nextLayoutOrder(parent)
	wrapper.Size = UDim2.new(1, 0, 0, 5)
	wrapper.BackgroundTransparency = 1
	wrapper.BorderSizePixel = 0
	wrapper.Parent = parent

	local line = Instance.new("Frame")
	line.Name = "Line"
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.Position = UDim2.fromScale(0, 0.5)
	line.Size = UDim2.new(1, 0, 0, 1)
	line.BackgroundColor3 = COLORS.CardBorder
	line.BorderSizePixel = 0
	line.Parent = wrapper

	return wrapper
end

function createCheckbox(parent: Instance, text: string, defaultValue: boolean?, callback: ((boolean) -> ())?)
	local isChecked = if defaultValue == true then true else false
	local isHovered = false

	local row = Instance.new("Frame")
	row.Name = "Checkbox_" .. text
	row.LayoutOrder = nextLayoutOrder(parent)
	row.Size = UDim2.new(1, 0, 0, 16)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ZIndex = 1
	row.Parent = parent

	local item = Instance.new("TextButton")
	item.Name = "Toggle"
	item.AnchorPoint = Vector2.new(0, 0.5)
	item.Position = UDim2.fromScale(0, 0.5)
	item.Size = UDim2.new(1, 0, 0, 16)
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.AutoButtonColor = false
	item.Text = ""
	item.Parent = row

	local itemLayout = Instance.new("UIListLayout")
	itemLayout.FillDirection = Enum.FillDirection.Horizontal
	itemLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	itemLayout.Padding = UDim.new(0, 7)
	itemLayout.SortOrder = Enum.SortOrder.LayoutOrder
	itemLayout.Parent = item

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.LayoutOrder = 1
	box.Size = UDim2.fromOffset(14, 14)
	box.BackgroundColor3 = COLORS.CheckboxBg
	box.BorderSizePixel = 0
	box.ClipsDescendants = true
	box.Parent = item

	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 3)
	boxCorner.Parent = box

	local boxScale = Instance.new("UIScale")
	boxScale.Scale = 1
	boxScale.Parent = box

	local boxStroke = Instance.new("UIStroke")
	boxStroke.Color = COLORS.CheckboxBorder
	boxStroke.Thickness = 1
	boxStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	boxStroke.Transparency = if isChecked then 1 else 0
	boxStroke.Parent = box

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BackgroundTransparency = if isChecked then 0 else 1
	fill.BorderSizePixel = 0
	fill.ZIndex = 1
	fill.Parent = box

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 3)
	fillCorner.Parent = fill

	local fillGradient = Instance.new("UIGradient")
	fillGradient.Rotation = 90
	fillGradient.Color = GRADIENTS.Active
	fillGradient.Parent = fill
	table.insert(accentGradients, fillGradient)

	local checkWrap = Instance.new("Frame")
	checkWrap.Name = "Check"
	checkWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	checkWrap.Position = UDim2.fromScale(0.5, 0.5)
	checkWrap.Size = UDim2.fromOffset(11, 9)
	checkWrap.BackgroundTransparency = 1
	checkWrap.ZIndex = 2
	checkWrap.Parent = box

	local checkScale = Instance.new("UIScale")
	checkScale.Scale = if isChecked then 1 else 0.5
	checkScale.Parent = checkWrap

	local checkVisuals = {}
	if CHECKMARK_ICON ~= "" and CHECKMARK_ICON ~= "rbxassetid://0" then
		local checkImg = Instance.new("ImageLabel")
		checkImg.Name = "Icon"
		checkImg.Size = UDim2.fromScale(1, 1)
		checkImg.BackgroundTransparency = 1
		checkImg.Image = CHECKMARK_ICON
		checkImg.ImageColor3 = currentAccentContrast
		checkImg.ImageTransparency = if isChecked then 0 else 1
		checkImg.ScaleType = Enum.ScaleType.Fit
		checkImg.Parent = checkWrap
		table.insert(checkVisuals, checkImg)
		table.insert(accentContrastVisuals, checkImg)
	else
		local leg1 = Instance.new("Frame")
		leg1.AnchorPoint = Vector2.new(0.5, 0.5)
		leg1.Position = UDim2.fromOffset(2, 4)
		leg1.Size = UDim2.fromOffset(3, 1)
		leg1.Rotation = 45
		leg1.BackgroundColor3 = currentAccentContrast
		leg1.BackgroundTransparency = if isChecked then 0 else 1
		leg1.BorderSizePixel = 0
		leg1.Parent = checkWrap

		local leg2 = Instance.new("Frame")
		leg2.AnchorPoint = Vector2.new(0.5, 0.5)
		leg2.Position = UDim2.fromOffset(5, 3)
		leg2.Size = UDim2.fromOffset(6, 1)
		leg2.Rotation = -45
		leg2.BackgroundColor3 = currentAccentContrast
		leg2.BackgroundTransparency = if isChecked then 0 else 1
		leg2.BorderSizePixel = 0
		leg2.Parent = checkWrap

		table.insert(checkVisuals, leg1)
		table.insert(checkVisuals, leg2)
		table.insert(accentContrastVisuals, leg1)
		table.insert(accentContrastVisuals, leg2)
	end

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.LayoutOrder = 2
	label.Size = UDim2.new(1, -21, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = if isChecked then COLORS.CheckboxLabelActive else COLORS.CheckboxLabel
	label.TextSize = 15
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = item

	local keybindObj = nil

	local function setValue(state: boolean, instant: boolean?)
		local changed = (state ~= isChecked)
		isChecked = state
		-- Keep the bound keybind widget in sync so its next trigger toggles correctly
		if keybindObj then
			keybindObj.SetActive(state)
		end
		local fillTrans = if state then 0 else 1
		local strokeTrans = if state then 1 else 0
		local strokeColor = if (not state and isHovered) then COLORS.KeybindBorderHover else COLORS.CheckboxBorder
		local labelColor = if state
			then COLORS.CheckboxLabelActive
			elseif isHovered then COLORS.DropdownOptionHover
			else COLORS.CheckboxLabel
		local targetScale = if state then 1 else 0.5

		if instant then
			fill.BackgroundTransparency = fillTrans
			boxStroke.Transparency = strokeTrans
			boxStroke.Color = strokeColor
			label.TextColor3 = labelColor
			checkScale.Scale = targetScale
			for _, obj in ipairs(checkVisuals) do
				if obj:IsA("ImageLabel") then
					obj.ImageTransparency = fillTrans
				else
					obj.BackgroundTransparency = fillTrans
				end
			end
		else
			local standardInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local checkInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local scaleInfo = TweenInfo.new(
				0.24,
				if state then Enum.EasingStyle.Back else Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)

			TweenService:Create(fill, standardInfo, { BackgroundTransparency = fillTrans }):Play()
			TweenService:Create(boxStroke, standardInfo, { Transparency = strokeTrans, Color = strokeColor }):Play()
			TweenService:Create(label, standardInfo, { TextColor3 = labelColor }):Play()
			TweenService:Create(checkScale, scaleInfo, { Scale = targetScale }):Play()
			for _, obj in ipairs(checkVisuals) do
				if obj:IsA("ImageLabel") then
					TweenService:Create(obj, checkInfo, { ImageTransparency = fillTrans }):Play()
				else
					TweenService:Create(obj, checkInfo, { BackgroundTransparency = fillTrans }):Play()
				end
			end
		end

		if changed and callback then
			callback(state)
		end
	end

	item.MouseEnter:Connect(function()
		isHovered = true
		if not isChecked then
			local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(boxStroke, info, { Color = COLORS.KeybindBorderHover }):Play()
			TweenService:Create(label, info, { TextColor3 = COLORS.DropdownOptionHover }):Play()
		end
	end)

	item.MouseLeave:Connect(function()
		isHovered = false
		if not isChecked then
			local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(boxStroke, info, { Color = COLORS.CheckboxBorder }):Play()
			TweenService:Create(label, info, { TextColor3 = COLORS.CheckboxLabel }):Play()
		end
	end)

	item.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			TweenService:Create(boxScale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.9 }):Play()
		end
	end)

	item.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			TweenService:Create(boxScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)

	item.MouseButton1Click:Connect(function()
		setValue(not isChecked, false)
	end)

	local function addKeybind(
		self,
		defaultKey: (Enum.KeyCode | Enum.UserInputType)?,
		defaultMode: string?,
		keybindCallback: ((boolean, (Enum.KeyCode | Enum.UserInputType)?, string, string?) -> ())?
	)
		if keybindObj then
			return keybindObj
		end

		row.Size = UDim2.new(1, 0, 0, 19)

		local function updateToggleWidth(keybindVisualWidth: number)
			item.Size = UDim2.new(1, -(keybindVisualWidth + 8), 0, 14)
		end

		keybindObj = createKeybindWidget(
			row,
			defaultKey,
			defaultMode,
			true,
			function(active, key, mode, reason)
				if reason == "Trigger" and (mode == "Toggle" or mode == "Hold") then
					setValue(active, false)
				elseif reason == "Mode" and mode == "Always" then
					setValue(true, false)
				end
				if keybindCallback then
					keybindCallback(active, key, mode, reason)
				end
			end,
			updateToggleWidth
		)
		updateToggleWidth(keybindObj.Instance.Size.X.Offset + 2)

		-- A checkbox bound in Always mode must start checked
		if defaultMode == "Always" then
			setValue(true, true)
		end

		return keybindObj
	end

	return {
		Instance = row,
		SetValue = setValue,
		GetValue = function(): boolean
			return isChecked
		end,
		AddKeybind = addKeybind,
		GetKeybind = function()
			return keybindObj
		end,
	}
end

function createKeybind(
	parent: Instance,
	text: string,
	defaultKey: (Enum.KeyCode | Enum.UserInputType)?,
	defaultMode: string?,
	callback: ((boolean, (Enum.KeyCode | Enum.UserInputType)?, string, string?) -> ())?,
	showModes: boolean?,
	ignoreGameProcessed: boolean?
)
	local row = Instance.new("Frame")
	row.Name = "Keybind_" .. text
	row.LayoutOrder = nextLayoutOrder(parent)
	row.Size = UDim2.new(1, 0, 0, 19)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ZIndex = 1
	row.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.fromScale(0, 0.5)
	label.Size = UDim2.new(1, -36, 0, 14)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = COLORS.KeybindLabel
	label.TextSize = 15
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = row

	local function updateLabelWidth(keybindVisualWidth: number)
		label.Size = UDim2.new(1, -(keybindVisualWidth + 8), 0, 14)
	end

	local widget = createKeybindWidget(row, defaultKey, defaultMode, showModes, callback, updateLabelWidth, ignoreGameProcessed)
	updateLabelWidth(widget.Instance.Size.X.Offset + 2)

	-- Match the CSS rule that pulls a keybind row closer to a previous keybind row
	local previousRow
	for _, child in ipairs(parent:GetChildren()) do
		if child ~= row and child:IsA("Frame") and child.LayoutOrder == row.LayoutOrder - 1 then
			previousRow = child
			break
		end
	end
	if previousRow then
		for _, child in ipairs(previousRow:GetChildren()) do
			if child:IsA("Frame") and child.Name == "Keybind" then
				row.Size = UDim2.new(1, 0, 0, 16)
				label.Position = UDim2.new(0, 0, 0.5, -1.5)
				widget.Instance.Position = UDim2.new(1, 0, 0.5, -1.5)
				break
			end
		end
	end

	return {
		Instance = row,
		SetKey = widget.SetKey,
		GetKey = widget.GetKey,
		SetMode = widget.SetMode,
		GetMode = widget.GetMode,
		IsActive = widget.IsActive,
		SetMenuOpen = widget.SetMenuOpen,
	}
end

function createColorpicker(
	parent: Instance,
	text: string,
	defaultColor: Color3?,
	callback: ((Color3) -> ())?,
	openUpward: boolean?,
	onRelease: ((Color3) -> ())?
)
	local currentColor = defaultColor or Color3.new(1, 1, 1)
	local hue, sat, val = currentColor:ToHSV()

	local item = Instance.new("Frame")
	item.Name = "Colorpicker_" .. text
	item.LayoutOrder = nextLayoutOrder(parent)
	item.Size = UDim2.new(1, 0, 0, 18)
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.ZIndex = 1
	item.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.fromScale(0, 0.5)
	label.Size = UDim2.new(1, -26, 0, 14)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = COLORS.ColorLabel
	label.TextSize = 15
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = item

	local swatchBtn = Instance.new("TextButton")
	swatchBtn.Name = "Swatch"
	swatchBtn.AnchorPoint = Vector2.new(1, 0.5)
	swatchBtn.Position = UDim2.fromScale(1, 0.5)
	swatchBtn.Size = UDim2.fromOffset(18, 18)
	swatchBtn.BackgroundColor3 = currentColor
	swatchBtn.BorderSizePixel = 0
	swatchBtn.AutoButtonColor = false
	swatchBtn.Text = ""
	swatchBtn.Parent = item

	local swatchCorner = Instance.new("UICorner")
	swatchCorner.CornerRadius = UDim.new(0, 4)
	swatchCorner.Parent = swatchBtn

	local swatchStroke = Instance.new("UIStroke")
	swatchStroke.Color = COLORS.ColorSwatchBorder
	swatchStroke.Thickness = 1
	swatchStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	swatchStroke.Parent = swatchBtn

	local swatchScale = Instance.new("UIScale")
	swatchScale.Scale = 1
	swatchScale.Parent = swatchBtn

	local swatchSheen = Instance.new("Frame")
	swatchSheen.Name = "Sheen"
	swatchSheen.Size = UDim2.fromScale(1, 1)
	swatchSheen.BackgroundColor3 = Color3.new(1, 1, 1)
	swatchSheen.BorderSizePixel = 0
	swatchSheen.Parent = swatchBtn

	local sheenCorner = Instance.new("UICorner")
	sheenCorner.CornerRadius = UDim.new(0, 4)
	sheenCorner.Parent = swatchSheen

	local sheenGradient = Instance.new("UIGradient")
	sheenGradient.Rotation = 90
	sheenGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0, 0, 0))
	sheenGradient.Transparency = NumberSequence.new(0.7, 0.6)
	sheenGradient.Parent = swatchSheen

	local popoverWidth, popoverHeight = 168, 124

	local popover = Instance.new("Frame")
	popover.Name = "ColorPopover_" .. text
	popover.AnchorPoint = Vector2.new(1, 0)
	popover.Position = UDim2.fromOffset(0, 0)
	popover.Size = UDim2.fromOffset(popoverWidth, popoverHeight)
	popover.BackgroundColor3 = COLORS.ColorPopoverBg
	popover.BackgroundTransparency = 1
	popover.BorderSizePixel = 0
	popover.Visible = false
	popover.ZIndex = 100
	popover.Parent = screenGui

	local popoverCorner = Instance.new("UICorner")
	popoverCorner.CornerRadius = UDim.new(0, 6)
	popoverCorner.Parent = popover

	local popoverStroke = Instance.new("UIStroke")
	popoverStroke.Color = COLORS.ColorPopoverBorder
	popoverStroke.Thickness = 1
	popoverStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	popoverStroke.Transparency = 1
	popoverStroke.Parent = popover

	local popoverContent = Instance.new("Frame")
	popoverContent.Name = "Content"
	popoverContent.Size = UDim2.fromScale(1, 1)
	popoverContent.BackgroundTransparency = 1
	popoverContent.BorderSizePixel = 0
	popoverContent.Parent = popover

	local popoverPadding = Instance.new("UIPadding")
	popoverPadding.PaddingTop = UDim.new(0, 8)
	popoverPadding.PaddingBottom = UDim.new(0, 8)
	popoverPadding.PaddingLeft = UDim.new(0, 8)
	popoverPadding.PaddingRight = UDim.new(0, 8)
	popoverPadding.Parent = popoverContent

	local areaBtn = Instance.new("TextButton")
	areaBtn.Name = "ColorArea"
	areaBtn.Position = UDim2.fromOffset(0, 0)
	areaBtn.Size = UDim2.new(1, 0, 0, 92)
	areaBtn.BackgroundTransparency = 1
	areaBtn.BorderSizePixel = 0
	areaBtn.AutoButtonColor = false
	areaBtn.Text = ""
	areaBtn.Parent = popoverContent

	local areaCorner = Instance.new("UICorner")
	areaCorner.CornerRadius = UDim.new(0, 4)
	areaCorner.Parent = areaBtn

	local areaStroke = Instance.new("UIStroke")
	areaStroke.Color = COLORS.ColorPopoverBorder
	areaStroke.Thickness = 1
	areaStroke.Transparency = 1
	areaStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	areaStroke.Parent = areaBtn

	local areaClip = Instance.new("CanvasGroup")
	areaClip.Name = "Gradients"
	areaClip.Size = UDim2.fromScale(1, 1)
	areaClip.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
	areaClip.BackgroundTransparency = 0
	areaClip.GroupTransparency = 1
	areaClip.BorderSizePixel = 0
	areaClip.Parent = areaBtn

	local areaClipCorner = Instance.new("UICorner")
	areaClipCorner.CornerRadius = UDim.new(0, 4)
	areaClipCorner.Parent = areaClip

	local whiteLayer = Instance.new("Frame")
	whiteLayer.Name = "White"
	whiteLayer.Size = UDim2.fromScale(1, 1)
	whiteLayer.BackgroundColor3 = Color3.new(1, 1, 1)
	whiteLayer.BorderSizePixel = 0
	whiteLayer.ZIndex = 1
	whiteLayer.Parent = areaClip

	local whiteGrad = Instance.new("UIGradient")
	whiteGrad.Rotation = 0
	whiteGrad.Transparency = NumberSequence.new(0, 1)
	whiteGrad.Parent = whiteLayer

	local blackLayer = Instance.new("Frame")
	blackLayer.Name = "Black"
	blackLayer.Size = UDim2.fromScale(1, 1)
	blackLayer.BackgroundColor3 = Color3.new(0, 0, 0)
	blackLayer.BorderSizePixel = 0
	blackLayer.ZIndex = 2
	blackLayer.Parent = areaClip

	local blackGrad = Instance.new("UIGradient")
	blackGrad.Rotation = 90
	blackGrad.Transparency = NumberSequence.new(1, 0)
	blackGrad.Parent = blackLayer

	local areaHandle = Instance.new("Frame")
	areaHandle.Name = "Handle"
	areaHandle.AnchorPoint = Vector2.new(0.5, 0.5)
	areaHandle.Position = UDim2.fromScale(sat, 1 - val)
	areaHandle.Size = UDim2.fromOffset(6, 6)
	areaHandle.BackgroundTransparency = 1
	areaHandle.BorderSizePixel = 0
	areaHandle.ZIndex = 4
	areaHandle.Parent = areaBtn

	local areaHandleCorner = Instance.new("UICorner")
	areaHandleCorner.CornerRadius = UDim.new(1, 0)
	areaHandleCorner.Parent = areaHandle

	local areaHandleStroke = Instance.new("UIStroke")
	areaHandleStroke.Color = Color3.new(1, 1, 1)
	areaHandleStroke.Thickness = 2
	areaHandleStroke.Transparency = 1
	areaHandleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	areaHandleStroke.Parent = areaHandle

	local areaHandleShadow = Instance.new("Frame")
	areaHandleShadow.Name = "Shadow"
	areaHandleShadow.AnchorPoint = Vector2.new(0.5, 0.5)
	areaHandleShadow.Position = UDim2.fromScale(0.5, 0.5)
	areaHandleShadow.Size = UDim2.fromOffset(10, 10)
	areaHandleShadow.BackgroundTransparency = 1
	areaHandleShadow.BorderSizePixel = 0
	areaHandleShadow.ZIndex = 3
	areaHandleShadow.Parent = areaHandle

	local areaShadowCorner = Instance.new("UICorner")
	areaShadowCorner.CornerRadius = UDim.new(1, 0)
	areaShadowCorner.Parent = areaHandleShadow

	local areaShadowStroke = Instance.new("UIStroke")
	areaShadowStroke.Color = Color3.new(0, 0, 0)
	areaShadowStroke.Thickness = 1
	areaShadowStroke.Transparency = 1
	areaShadowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	areaShadowStroke.Parent = areaHandleShadow

	local hueHitbox = Instance.new("TextButton")
	hueHitbox.Name = "HueHitbox"
	hueHitbox.Position = UDim2.fromOffset(0, 98)
	hueHitbox.Size = UDim2.new(1, 0, 0, 12)
	hueHitbox.BackgroundTransparency = 1
	hueHitbox.BorderSizePixel = 0
	hueHitbox.AutoButtonColor = false
	hueHitbox.Text = ""
	hueHitbox.Parent = popoverContent

	local hueBar = Instance.new("Frame")
	hueBar.Name = "HueBar"
	hueBar.AnchorPoint = Vector2.new(0, 0.5)
	hueBar.Position = UDim2.fromScale(0, 0.5)
	hueBar.Size = UDim2.new(1, 0, 0, 8)
	hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
	hueBar.BackgroundTransparency = 1
	hueBar.BorderSizePixel = 0
	hueBar.Parent = hueHitbox

	local hueCorner = Instance.new("UICorner")
	hueCorner.CornerRadius = UDim.new(0, 4)
	hueCorner.Parent = hueBar

	local hueStroke = Instance.new("UIStroke")
	hueStroke.Color = COLORS.ColorPopoverBorder
	hueStroke.Thickness = 1
	hueStroke.Transparency = 1
	hueStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	hueStroke.Parent = hueBar

	local hueGradient = Instance.new("UIGradient")
	hueGradient.Rotation = 0
	hueGradient.Color = GRADIENTS.HueSpectrum
	hueGradient.Parent = hueBar

	local hueHandle = Instance.new("Frame")
	hueHandle.Name = "Handle"
	hueHandle.AnchorPoint = Vector2.new(0.5, 0.5)
	hueHandle.Position = UDim2.new(hue, 2 - 4 * hue, 0.5, 0)
	hueHandle.Size = UDim2.fromOffset(4, 12)
	hueHandle.BackgroundColor3 = Color3.new(1, 1, 1)
	hueHandle.BackgroundTransparency = 1
	hueHandle.BorderSizePixel = 0
	hueHandle.ZIndex = 4
	hueHandle.Parent = hueHitbox

	local hueHandleCorner = Instance.new("UICorner")
	hueHandleCorner.CornerRadius = UDim.new(0, 2)
	hueHandleCorner.Parent = hueHandle

	local hueHandleGrad = Instance.new("UIGradient")
	hueHandleGrad.Rotation = 90
	hueHandleGrad.Color = GRADIENTS.SliderThumb
	hueHandleGrad.Parent = hueHandle

	local hueHandleStroke = Instance.new("UIStroke")
	hueHandleStroke.Color = Color3.new(0, 0, 0)
	hueHandleStroke.Thickness = 1
	hueHandleStroke.Transparency = 1
	hueHandleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	hueHandleStroke.Parent = hueHandle

	local isOpen = false
	local isHovered = false
	local animToken = 0
	local posFollowConn: RBXScriptConnection? = nil

	local function getPopoverLayout()
		local absPos = swatchBtn.AbsolutePosition
		local absSize = swatchBtn.AbsoluteSize
		local rightX = math.round(absPos.X + absSize.X)
		local topY = math.round(absPos.Y)
		local bottomY = math.round(absPos.Y + absSize.Y)

		local shouldOpenUp = openUpward
		if shouldOpenUp == nil then
			local screenH = screenGui.AbsoluteSize.Y
			shouldOpenUp = (screenH > 0) and (bottomY + 6 + popoverHeight > screenH - 8) and (topY - 6 - popoverHeight >= 8)
		end

		if shouldOpenUp then
			return Vector2.new(1, 1), UDim2.fromOffset(rightX, topY + 6), UDim2.fromOffset(rightX, topY - 6)
		else
			return Vector2.new(1, 0), UDim2.fromOffset(rightX, bottomY - 6), UDim2.fromOffset(rightX, bottomY + 6)
		end
	end

	local function applyColorVisual(fireCallback: boolean?)
		currentColor = Color3.fromHSV(hue, sat, val)
		swatchBtn.BackgroundColor3 = currentColor
		areaClip.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		areaHandle.Position = UDim2.fromScale(sat, 1 - val)
		hueHandle.Position = UDim2.new(hue, 2 - 4 * hue, 0.5, 0)

		if fireCallback and callback then
			callback(currentColor)
		end
	end

	local function updateSwatchVisual()
		local targetBorder = if isOpen
			then COLORS.ColorSwatchBorderOpen
			elseif isHovered then COLORS.ColorSwatchBorderHover
			else COLORS.ColorSwatchBorder
		TweenService:Create(
			swatchStroke,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Color = targetBorder }
		):Play()
	end

	local draggingArea = false
	local draggingHue = false
	local setOpen: (boolean) -> ()
	local function closeSelf()
		setOpen(false)
	end

	setOpen = function(state: boolean)
		if state == isOpen then
			return
		end

		if state then
			if activePopupClose and activePopupClose ~= closeSelf then
				activePopupClose()
			end
			activePopupClose = closeSelf
			if activeListeningCancel then
				activeListeningCancel()
			end
		elseif activePopupClose == closeSelf then
			activePopupClose = nil
		end

		isOpen = state
		animToken += 1
		local myToken = animToken

		local info = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local anchor, closedPos, openPos = getPopoverLayout()

		updateSwatchVisual()

		if posFollowConn then
			posFollowConn:Disconnect()
			posFollowConn = nil
		end

		if state then
			popover.AnchorPoint = anchor
			popover.Position = closedPos
			popover.Visible = true

			posFollowConn = swatchBtn:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
				if isOpen then
					local newAnchor, _, newOpenPos = getPopoverLayout()
					popover.AnchorPoint = newAnchor
					popover.Position = newOpenPos
				end
			end)

			TweenService:Create(label, info, { TextColor3 = COLORS.ColorLabelActive }):Play()
			TweenService:Create(popover, info, {
				Position = openPos,
				BackgroundTransparency = 0,
			}):Play()
			TweenService:Create(popoverStroke, info, { Transparency = 0 }):Play()
			TweenService:Create(areaClip, info, { GroupTransparency = 0 }):Play()
			TweenService:Create(areaStroke, info, { Transparency = 0 }):Play()
			TweenService:Create(areaHandleStroke, info, { Transparency = 0 }):Play()
			TweenService:Create(areaShadowStroke, info, { Transparency = 0.45 }):Play()
			TweenService:Create(hueBar, info, { BackgroundTransparency = 0 }):Play()
			TweenService:Create(hueStroke, info, { Transparency = 0 }):Play()
			TweenService:Create(hueHandle, info, { BackgroundTransparency = 0 }):Play()
			TweenService:Create(hueHandleStroke, info, { Transparency = 0.45 }):Play()
		else
			draggingArea = false
			draggingHue = false
			TweenService:Create(label, info, { TextColor3 = COLORS.ColorLabel }):Play()
			local closeTween = TweenService:Create(popover, info, {
				Position = closedPos,
				BackgroundTransparency = 1,
			})
			closeTween:Play()
			TweenService:Create(popoverStroke, info, { Transparency = 1 }):Play()
			TweenService:Create(areaClip, info, { GroupTransparency = 1 }):Play()
			TweenService:Create(areaStroke, info, { Transparency = 1 }):Play()
			TweenService:Create(areaHandleStroke, info, { Transparency = 1 }):Play()
			TweenService:Create(areaShadowStroke, info, { Transparency = 1 }):Play()
			TweenService:Create(hueBar, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(hueStroke, info, { Transparency = 1 }):Play()
			TweenService:Create(hueHandle, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(hueHandleStroke, info, { Transparency = 1 }):Play()

			closeTween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed and animToken == myToken and not isOpen then
					popover.Visible = false
				end
			end)
		end
	end

	swatchBtn.MouseEnter:Connect(function()
		isHovered = true
		updateSwatchVisual()
	end)

	swatchBtn.MouseLeave:Connect(function()
		isHovered = false
		updateSwatchVisual()
	end)

	swatchBtn.MouseButton1Down:Connect(function()
		TweenService:Create(
			swatchScale,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = 0.92 }
		):Play()
	end)

	swatchBtn.MouseButton1Up:Connect(function()
		TweenService:Create(
			swatchScale,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	end)

	swatchBtn.MouseButton1Click:Connect(function()
		TweenService:Create(
			swatchScale,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		setOpen(not isOpen)
	end)

	local function updateAreaFromPos(pos: Vector2)
		local size = areaBtn.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local absPos = areaBtn.AbsolutePosition
		sat = math.clamp((pos.X - absPos.X) / size.X, 0, 1)
		val = 1 - math.clamp((pos.Y - absPos.Y) / size.Y, 0, 1)
		applyColorVisual(true)
	end

	local function updateHueFromX(posX: number)
		local width = hueBar.AbsoluteSize.X
		if width <= 4 then
			return
		end
		hue = math.clamp((posX - (hueBar.AbsolutePosition.X + 2)) / (width - 4), 0, 0.9999)
		applyColorVisual(true)
	end

	areaBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingArea = true
			updateAreaFromPos(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	hueHitbox.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingHue = true
			updateHueFromX(input.Position.X)
		end
	end)

	local inputChangedConn = UserInputService.InputChanged:Connect(function(input)
		if not (draggingArea or draggingHue) then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if draggingArea then
				updateAreaFromPos(Vector2.new(input.Position.X, input.Position.Y))
			elseif draggingHue then
				updateHueFromX(input.Position.X)
			end
		end
	end)

	local inputEndedConn = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if (draggingArea or draggingHue) and onRelease then
				onRelease(currentColor)
			end
			draggingArea = false
			draggingHue = false
		end
	end)

	local outsideClickConn = UserInputService.InputBegan:Connect(function(input)
		if not isOpen then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			if not isPointInGui(swatchBtn, pos) and not isPointInGui(popover, pos) then
				Library._pickerJustClosed = true
				task.defer(function()
					Library._pickerJustClosed = false
				end)
				setOpen(false)
			end
		end
	end)

	-- Release color picker drag state if the window loses focus
	local focusLostConn = UserInputService.WindowFocusReleased:Connect(function()
		draggingArea = false
		draggingHue = false
	end)

	item.Destroying:Connect(function()
		if activePopupClose == closeSelf then
			activePopupClose = nil
		end
		if posFollowConn then
			posFollowConn:Disconnect()
		end
		inputChangedConn:Disconnect()
		inputEndedConn:Disconnect()
		outsideClickConn:Disconnect()
		focusLostConn:Disconnect()
		popover:Destroy()
	end)

	return {
		Instance = item,
		Popover = popover,
		IsOpen = function(): boolean
			return isOpen
		end,
		SetValue = function(color: Color3, fireCallback: boolean?)
			local h, s, v = color:ToHSV()
			if s > 0 then
				hue = h
			end
			sat, val = s, v
			applyColorVisual(fireCallback)
		end,
		GetValue = function(): Color3
			return currentColor
		end,
		SetOpen = setOpen,
	}
end

function createSlider(
	parent: Instance,
	text: string,
	min: number,
	max: number,
	defaultValue: number?,
	step: number?,
	unit: string?,
	callback: ((number) -> ())?
)
	local stepVal = if step and step > 0 then step else 1
	local suffix = unit or ""

	local function countDecimals(value: number): number
		local str = string.lower(tostring(value))
		local mantissa, expStr = string.match(str, "^([^e]+)e%-(%d+)$")
		local baseStr = mantissa or str
		local dotPos = string.find(baseStr, "%.")
		-- Sum fractional digits in the mantissa with the negative exponent
		return (if dotPos then (#baseStr - dotPos) else 0) + (if expStr then (tonumber(expStr) or 0) else 0)
	end

	-- Take the fractional digits of Min into account too (Min = 0.25, Step = 1 must show 0.25)
	local decimals = math.max(countDecimals(stepVal), countDecimals(min))
	local roundFactor = 10 ^ decimals

	local function snapValue(val: number): number
		local snapped = min + math.round((val - min) / stepVal) * stepVal
		snapped = math.clamp(snapped, min, max)
		if decimals > 0 then
			snapped = math.round(snapped * roundFactor) / roundFactor
		end
		return snapped
	end

	local function formatValue(val: number): string
		if decimals > 0 then
			return (string.format("%." .. tostring(decimals) .. "f", val):gsub("%.?0+$", "")) .. suffix
		end
		return tostring(math.round(val)) .. suffix
	end

	local currentValue = snapValue(if defaultValue ~= nil then defaultValue else min)

	local item = Instance.new("Frame")
	item.Name = "Slider_" .. text
	item.LayoutOrder = nextLayoutOrder(parent)
	item.Size = UDim2.new(1, 0, 0, 29)
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.Parent = parent

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(0, 0)
	header.Size = UDim2.new(1, 0, 0, 14)
	header.BackgroundTransparency = 1
	header.BorderSizePixel = 0
	header.Parent = item

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, -50, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = COLORS.SliderLabel
	label.TextSize = 15
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = header

	local valueLabel = Instance.new("TextLabel")
	valueLabel.Name = "Value"
	valueLabel.AnchorPoint = Vector2.new(1, 0)
	valueLabel.Position = UDim2.fromScale(1, 0)
	valueLabel.Size = UDim2.new(0, 0, 1, 0)
	valueLabel.AutomaticSize = Enum.AutomaticSize.X
	valueLabel.BackgroundTransparency = 1
	valueLabel.Text = formatValue(currentValue)
	valueLabel.TextColor3 = COLORS.SliderValue
	valueLabel.TextSize = 14
	valueLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.SemiBold)
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right
	valueLabel.TextYAlignment = Enum.TextYAlignment.Center
	valueLabel.Parent = header

	local trackHitbox = Instance.new("TextButton")
	trackHitbox.Name = "TrackHitbox"
	trackHitbox.Position = UDim2.fromOffset(0, 15)
	trackHitbox.Size = UDim2.new(1, 0, 0, 14)
	trackHitbox.BackgroundTransparency = 1
	trackHitbox.BorderSizePixel = 0
	trackHitbox.AutoButtonColor = false
	trackHitbox.Text = ""
	trackHitbox.Parent = item

	local trackFrame = Instance.new("Frame")
	trackFrame.Name = "Track"
	trackFrame.AnchorPoint = Vector2.new(0, 0.5)
	trackFrame.Position = UDim2.fromScale(0, 0.5)
	trackFrame.Size = UDim2.new(1, 0, 0, 8)
	trackFrame.BackgroundTransparency = 1
	trackFrame.BorderSizePixel = 0
	trackFrame.ZIndex = 1
	trackFrame.Parent = trackHitbox

	local trackStrokeCorner = Instance.new("UICorner")
	trackStrokeCorner.CornerRadius = UDim.new(0, 4)
	trackStrokeCorner.Parent = trackFrame

	local trackStroke = Instance.new("UIStroke")
	trackStroke.Color = COLORS.SliderTrackBorder
	trackStroke.Thickness = 1
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Parent = trackFrame

	local track = Instance.new("CanvasGroup")
	track.Name = "TrackClip"
	track.Size = UDim2.fromScale(1, 1)
	track.BackgroundColor3 = COLORS.SliderTrackBg
	track.BorderSizePixel = 0
	track.Parent = trackFrame

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 4)
	trackCorner.Parent = track

	local initialPercent = if max > min then math.clamp((currentValue - min) / (max - min), 0, 1) else 0

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(initialPercent, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fillGradient = Instance.new("UIGradient")
	fillGradient.Rotation = 90
	fillGradient.Color = GRADIENTS.Active
	fillGradient.Parent = fill
	table.insert(accentGradients, fillGradient)

	local thumb = Instance.new("Frame")
	thumb.Name = "Thumb"
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	thumb.Position = UDim2.new(initialPercent, 2 - 4 * initialPercent, 0.5, 0)
	thumb.Size = UDim2.fromOffset(4, 14)
	thumb.BackgroundColor3 = Color3.new(1, 1, 1)
	thumb.BorderSizePixel = 0
	thumb.ZIndex = 2
	thumb.Parent = trackHitbox

	local thumbCorner = Instance.new("UICorner")
	thumbCorner.CornerRadius = UDim.new(0, 2)
	thumbCorner.Parent = thumb

	local thumbGradient = Instance.new("UIGradient")
	thumbGradient.Rotation = 90
	thumbGradient.Color = GRADIENTS.SliderThumb
	thumbGradient.Parent = thumb

	local thumbScale = Instance.new("UIScale")
	thumbScale.Scale = 1
	thumbScale.Parent = thumb

	local function applyVisual(percent: number, instant: boolean?)
		local targetFillSize = UDim2.fromScale(percent, 1)
		local targetThumbPos = UDim2.new(percent, 2 - 4 * percent, 0.5, 0)

		if instant then
			fill.Size = targetFillSize
			thumb.Position = targetThumbPos
		else
			local tweenInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(fill, tweenInfo, { Size = targetFillSize }):Play()
			TweenService:Create(thumb, tweenInfo, { Position = targetThumbPos }):Play()
		end
	end

	local function setValue(newValue: number, instant: boolean?)
		local snapped = snapValue(newValue)
		local changed = (snapped ~= currentValue)
		currentValue = snapped

		local percent = if max > min then math.clamp((currentValue - min) / (max - min), 0, 1) else 0
		valueLabel.Text = formatValue(currentValue)
		applyVisual(percent, instant)

		if changed and callback then
			callback(currentValue)
		end
	end

	local function updateFromX(inputX: number, instant: boolean?)
		local width = trackFrame.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local percent = math.clamp((inputX - trackFrame.AbsolutePosition.X) / width, 0, 1)
		local rawValue = min + (max - min) * percent
		setValue(rawValue, instant)
	end

	local isDragging = false
	local isHovered = false
	local thumbScaleTweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	trackHitbox.MouseEnter:Connect(function()
		isHovered = true
		TweenService:Create(trackStroke, thumbScaleTweenInfo, { Color = COLORS.KeybindBorderHover }):Play()
		if not isDragging then
			TweenService:Create(thumbScale, thumbScaleTweenInfo, { Scale = 1.08 }):Play()
		end
	end)

	trackHitbox.MouseLeave:Connect(function()
		isHovered = false
		if not isDragging then
			TweenService:Create(trackStroke, thumbScaleTweenInfo, { Color = COLORS.SliderTrackBorder }):Play()
			TweenService:Create(thumbScale, thumbScaleTweenInfo, { Scale = 1 }):Play()
		end
	end)

	trackHitbox.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = true
			TweenService:Create(thumbScale, thumbScaleTweenInfo, { Scale = 1.15 }):Play()
			updateFromX(input.Position.X, false)
		end
	end)

	local inputChangedConn = UserInputService.InputChanged:Connect(function(input)
		if not isDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			updateFromX(input.Position.X, true)
		end
	end)

	local inputEndedConn = UserInputService.InputEnded:Connect(function(input)
		if not isDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = false
			TweenService:Create(trackStroke, thumbScaleTweenInfo, {
				Color = if isHovered then COLORS.KeybindBorderHover else COLORS.SliderTrackBorder,
			}):Play()
			TweenService:Create(thumbScale, thumbScaleTweenInfo, {
				Scale = if isHovered then 1.08 else 1,
			}):Play()
		end
	end)

	-- Release drag state if the game window loses focus
	local focusLostConn = UserInputService.WindowFocusReleased:Connect(function()
		if isDragging then
			isDragging = false
			TweenService:Create(trackStroke, thumbScaleTweenInfo, {
				Color = if isHovered then COLORS.KeybindBorderHover else COLORS.SliderTrackBorder,
			}):Play()
			TweenService:Create(thumbScale, thumbScaleTweenInfo, {
				Scale = if isHovered then 1.08 else 1,
			}):Play()
		end
	end)

	item.Destroying:Connect(function()
		inputChangedConn:Disconnect()
		inputEndedConn:Disconnect()
		focusLostConn:Disconnect()
	end)

	return {
		Instance = item,
		SetValue = setValue,
		GetValue = function(): number
			return currentValue
		end,
	}
end

local function createDropdownBase(
	parent: Instance,
	text: string,
	options: { string },
	isMulti: boolean,
	defaultVal: any,
	placeholder: string?,
	callback: ((any) -> ())?
)
	local emptyText = placeholder or "None"
	local selectedMap: { [string]: boolean } = {}

	if isMulti then
		if type(defaultVal) == "table" then
			for k, v in pairs(defaultVal) do
				if type(k) == "number" and type(v) == "string" then
					selectedMap[v] = true
				elseif type(k) == "string" and v == true then
					selectedMap[k] = true
				end
			end
		end
	else
		local initial = if type(defaultVal) == "string" and table.find(options, defaultVal) then defaultVal else options[1]
		if initial then
			selectedMap[initial] = true
		end
	end

	local function getSelectedList(): { string }
		local list = {}
		for _, opt in ipairs(options) do
			if selectedMap[opt] then
				table.insert(list, opt)
			end
		end
		return list
	end

	local function getSingleValue(): string
		for _, opt in ipairs(options) do
			if selectedMap[opt] then
				return opt
			end
		end
		return ""
	end

	local btnHeight = 24

	local item = Instance.new("Frame")
	item.Name = (if isMulti then "MultiDropdown_" else "Dropdown_") .. text
	item.LayoutOrder = nextLayoutOrder(parent)
	item.Size = UDim2.new(1, 0, 0, 14 + 4 + btnHeight)
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.ZIndex = 1
	item.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Position = UDim2.fromOffset(0, 0)
	label.Size = UDim2.new(1, 0, 0, 14)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = COLORS.DropdownLabel
	label.TextSize = 15
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = item

	local wrapper = Instance.new("Frame")
	wrapper.Name = "Wrapper"
	wrapper.Position = UDim2.fromOffset(0, 18)
	wrapper.Size = UDim2.new(1, 0, 0, btnHeight)
	wrapper.BackgroundTransparency = 1
	wrapper.BorderSizePixel = 0
	wrapper.Parent = item

	local btn = Instance.new("TextButton")
	btn.Name = "Button"
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundColor3 = COLORS.DropdownBg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = wrapper

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 4)
	btnCorner.Parent = btn

	local btnStroke = Instance.new("UIStroke")
	btnStroke.Color = COLORS.DropdownBorder
	btnStroke.Thickness = 1
	btnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	btnStroke.Parent = btn

	local btnPadding = Instance.new("UIPadding")
	btnPadding.PaddingLeft = UDim.new(0, 8)
	btnPadding.PaddingRight = UDim.new(0, 8)
	btnPadding.Parent = btn

	local selectedLabel = Instance.new("TextLabel")
	selectedLabel.Name = "Selected"
	selectedLabel.Size = UDim2.new(1, -16, 1, 0)
	selectedLabel.BackgroundTransparency = 1
	selectedLabel.Text = ""
	selectedLabel.TextColor3 = COLORS.DropdownText
	selectedLabel.TextSize = 13
	selectedLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	selectedLabel.TextXAlignment = Enum.TextXAlignment.Left
	selectedLabel.TextYAlignment = Enum.TextYAlignment.Center
	selectedLabel.TextTruncate = Enum.TextTruncate.AtEnd
	selectedLabel.Parent = btn

	local arrowImg = Instance.new("ImageLabel")
	arrowImg.Name = "Arrow"
	arrowImg.AnchorPoint = Vector2.new(1, 0.5)
	arrowImg.Position = UDim2.fromScale(1, 0.5)
	arrowImg.Size = UDim2.fromOffset(10, 10)
	arrowImg.BackgroundTransparency = 1
	arrowImg.Image = CHEVRON_DOWN_ICON
	arrowImg.ImageColor3 = COLORS.DropdownArrow
	arrowImg.ScaleType = Enum.ScaleType.Fit
	arrowImg.Parent = btn

	local optionHeight = 19
	local optionGap = 1
	local menuPad = 3
	local maxMenuHeight = menuPad * 2 + 6 * optionHeight + 5 * optionGap
	local menuHeight = math.min(maxMenuHeight, menuPad * 2 + #options * optionHeight + math.max(#options - 1, 0) * optionGap)

	local menu = Instance.new("ScrollingFrame")
	menu.Name = "Menu"
	menu.Position = UDim2.new(0, 0, 1, -3)
	menu.Size = UDim2.new(1, 0, 0, menuHeight)
	menu.BackgroundColor3 = COLORS.DropdownMenuBg
	menu.BackgroundTransparency = 1
	menu.BorderSizePixel = 0
	menu.ScrollBarThickness = 2
	menu.ScrollBarImageColor3 = Color3.fromHex("#3a3a3a")
	menu.ScrollBarImageTransparency = 1
	menu.ScrollingDirection = Enum.ScrollingDirection.Y
	menu.CanvasSize = UDim2.fromScale(0, 0)
	menu.AutomaticCanvasSize = Enum.AutomaticSize.Y
	menu.Visible = false
	menu.ZIndex = 50
	menu.Parent = wrapper

	local menuCorner = Instance.new("UICorner")
	menuCorner.CornerRadius = UDim.new(0, 5)
	menuCorner.Parent = menu

	local menuStroke = Instance.new("UIStroke")
	menuStroke.Color = COLORS.DropdownBorder
	menuStroke.Thickness = 1
	menuStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	menuStroke.Transparency = 1
	menuStroke.Parent = menu

	local menuPadding = Instance.new("UIPadding")
	menuPadding.PaddingTop = UDim.new(0, menuPad)
	menuPadding.PaddingBottom = UDim.new(0, menuPad)
	menuPadding.PaddingLeft = UDim.new(0, menuPad)
	menuPadding.PaddingRight = UDim.new(0, menuPad)
	menuPadding.Parent = menu

	local menuLayout = Instance.new("UIListLayout")
	menuLayout.FillDirection = Enum.FillDirection.Vertical
	menuLayout.Padding = UDim.new(0, optionGap)
	menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
	menuLayout.Parent = menu

	local isOpen = false
	local isBtnHovered = false
	local animToken = 0
	local optionRows = {}

	local function refreshHeaderText(instant: boolean?)
		local list = getSelectedList()
		local isEmpty = (#list == 0)
		selectedLabel.Text = if isEmpty then emptyText else table.concat(list, ", ")

		local targetColor = if isEmpty
			then COLORS.DropdownTextEmpty
			elseif isOpen then COLORS.DropdownTextActive
			else COLORS.DropdownText

		if instant then
			selectedLabel.TextColor3 = targetColor
		else
			TweenService:Create(
				selectedLabel,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ TextColor3 = targetColor }
			):Play()
		end
	end

	local function refreshOptionsVisual(instant: boolean?)
		local stdInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

		for _, row in ipairs(optionRows) do
			local active = (selectedMap[row.Value] == true)
			local targetColor = if active
				then COLORS.DropdownOptionActive
				elseif row.Hovered then COLORS.DropdownOptionHover
				else COLORS.DropdownOption
			local checkTrans = if active then 0 else 1
			local checkScaleTarget = if active then 1 else 0.7

			if instant then
				row.Label.TextColor3 = targetColor
				row.CheckScale.Scale = checkScaleTarget
				if isOpen then
					if row.CheckVisual:IsA("ImageLabel") then
						row.CheckVisual.ImageTransparency = checkTrans
					else
						row.CheckVisual.TextTransparency = checkTrans
					end
				end
			else
				TweenService:Create(row.Label, stdInfo, { TextColor3 = targetColor }):Play()
				local scaleInfo = TweenInfo.new(
					0.22,
					if active then Enum.EasingStyle.Back else Enum.EasingStyle.Quad,
					Enum.EasingDirection.Out
				)
				TweenService:Create(row.CheckScale, scaleInfo, { Scale = checkScaleTarget }):Play()

				if isOpen then
					if row.CheckVisual:IsA("ImageLabel") then
						TweenService:Create(row.CheckVisual, stdInfo, { ImageTransparency = checkTrans }):Play()
					else
						TweenService:Create(row.CheckVisual, stdInfo, { TextTransparency = checkTrans }):Play()
					end
				end
			end
		end
	end

	local setOpen: (boolean) -> ()
	local function closeSelf()
		setOpen(false)
	end

	setOpen = function(state: boolean)
		if state == isOpen then
			return
		end

		if state then
			if activePopupClose and activePopupClose ~= closeSelf then
				activePopupClose()
			end
			activePopupClose = closeSelf
			if activeListeningCancel then
				activeListeningCancel()
			end
		elseif activePopupClose == closeSelf then
			activePopupClose = nil
		end

		isOpen = state
		animToken += 1
		local myToken = animToken

		local card = findAncestorCard(item)
		local btnInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local arrowInfo = TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local menuInfo = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

		if state then
			item.ZIndex = 60
			if card then
				card.ZIndex = 20
			end
			menu.Visible = true

			TweenService:Create(btn, btnInfo, { BackgroundColor3 = COLORS.DropdownBgOpen }):Play()
			TweenService:Create(btnStroke, btnInfo, { Color = COLORS.DropdownBorderOpen }):Play()
			refreshHeaderText(false)

			TweenService:Create(arrowImg, arrowInfo, {
				Rotation = 180,
				ImageColor3 = COLORS.DropdownTextActive,
			}):Play()

			TweenService:Create(menu, menuInfo, {
				Position = UDim2.new(0, 0, 1, 3),
				BackgroundTransparency = 0,
				ScrollBarImageTransparency = 0,
			}):Play()
			TweenService:Create(menuStroke, menuInfo, { Transparency = 0 }):Play()

			for _, row in ipairs(optionRows) do
				local active = (selectedMap[row.Value] == true)
				row.Button.BackgroundTransparency = 1
				TweenService:Create(row.Label, menuInfo, { TextTransparency = 0 }):Play()
				if row.CheckVisual:IsA("ImageLabel") then
					TweenService:Create(row.CheckVisual, menuInfo, { ImageTransparency = if active then 0 else 1 }):Play()
				else
					TweenService:Create(row.CheckVisual, menuInfo, { TextTransparency = if active then 0 else 1 }):Play()
				end
			end
		else
			TweenService:Create(btn, btnInfo, { BackgroundColor3 = COLORS.DropdownBg }):Play()
			TweenService:Create(btnStroke, btnInfo, {
				Color = if isBtnHovered then COLORS.KeybindBorderHover else COLORS.DropdownBorder,
			}):Play()
			refreshHeaderText(false)

			TweenService:Create(arrowImg, arrowInfo, {
				Rotation = 0,
				ImageColor3 = COLORS.DropdownArrow,
			}):Play()

			local closeTween = TweenService:Create(menu, menuInfo, {
				Position = UDim2.new(0, 0, 1, -3),
				BackgroundTransparency = 1,
				ScrollBarImageTransparency = 1,
			})
			closeTween:Play()
			TweenService:Create(menuStroke, menuInfo, { Transparency = 1 }):Play()

			for _, row in ipairs(optionRows) do
				TweenService:Create(row.Button, menuInfo, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(row.Label, menuInfo, { TextTransparency = 1 }):Play()
				if row.CheckVisual:IsA("ImageLabel") then
					TweenService:Create(row.CheckVisual, menuInfo, { ImageTransparency = 1 }):Play()
				else
					TweenService:Create(row.CheckVisual, menuInfo, { TextTransparency = 1 }):Play()
				end
			end

			closeTween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed and animToken == myToken and not isOpen then
					menu.Visible = false
					item.ZIndex = 1
					-- Do not drop the card below another popup that is already open
					if card and activePopupClose == nil then
						card.ZIndex = 1
					end
				end
			end)
		end
	end

	for index, optText in ipairs(options) do
		local optBtn = Instance.new("TextButton")
		optBtn.Name = "Option_" .. optText
		optBtn.LayoutOrder = index
		optBtn.Size = UDim2.new(1, 0, 0, optionHeight)
		optBtn.BackgroundColor3 = COLORS.DropdownOptionHoverBg
		optBtn.BackgroundTransparency = 1
		optBtn.BorderSizePixel = 0
		optBtn.AutoButtonColor = false
		optBtn.Text = ""
		optBtn.Parent = menu

		local optCorner = Instance.new("UICorner")
		optCorner.CornerRadius = UDim.new(0, 3)
		optCorner.Parent = optBtn

		local optPadding = Instance.new("UIPadding")
		optPadding.PaddingLeft = UDim.new(0, 7)
		optPadding.PaddingRight = UDim.new(0, 7)
		optPadding.Parent = optBtn

		local optLabel = Instance.new("TextLabel")
		optLabel.Name = "Label"
		optLabel.Size = UDim2.new(1, -15, 1, 0)
		optLabel.BackgroundTransparency = 1
		optLabel.Text = optText
		optLabel.TextColor3 = COLORS.DropdownOption
		optLabel.TextTransparency = 1
		optLabel.TextSize = 13
		optLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
		optLabel.TextXAlignment = Enum.TextXAlignment.Left
		optLabel.TextYAlignment = Enum.TextYAlignment.Center
		optLabel.TextTruncate = Enum.TextTruncate.AtEnd
		optLabel.Parent = optBtn

		local checkHolder = Instance.new("Frame")
		checkHolder.Name = "Check"
		checkHolder.AnchorPoint = Vector2.new(1, 0.5)
		checkHolder.Position = UDim2.fromScale(1, 0.5)
		checkHolder.Size = UDim2.fromOffset(11, 9)
		checkHolder.BackgroundTransparency = 1
		checkHolder.Parent = optBtn

		local checkScale = Instance.new("UIScale")
		checkScale.Scale = if selectedMap[optText] then 1 else 0.7
		checkScale.Parent = checkHolder

		local checkVisual: GuiObject
		if CHECKMARK_ICON ~= "" and CHECKMARK_ICON ~= "rbxassetid://0" then
			local checkImg = Instance.new("ImageLabel")
			checkImg.Name = "Icon"
			checkImg.Size = UDim2.fromScale(1, 1)
			checkImg.BackgroundTransparency = 1
			checkImg.Image = CHECKMARK_ICON
			checkImg.ImageColor3 = currentAccentColor
			checkImg.ImageTransparency = 1
			checkImg.ScaleType = Enum.ScaleType.Fit
			checkImg.Parent = checkHolder
			checkVisual = checkImg
			table.insert(accentCheckVisuals, checkVisual)
		else
			local checkTxt = Instance.new("TextLabel")
			checkTxt.Name = "Icon"
			checkTxt.Size = UDim2.fromScale(1, 1)
			checkTxt.BackgroundTransparency = 1
			checkTxt.Text = "✓"
			checkTxt.TextColor3 = currentAccentColor
			checkTxt.TextTransparency = 1
			checkTxt.TextSize = 11
			checkTxt.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Bold)
			checkTxt.Parent = checkHolder
			checkVisual = checkTxt
			table.insert(accentCheckVisuals, checkVisual)
		end

		local rowData = {
			Value = optText,
			Button = optBtn,
			Label = optLabel,
			CheckVisual = checkVisual,
			CheckScale = checkScale,
			Hovered = false,
		}
		table.insert(optionRows, rowData)

		optBtn.MouseEnter:Connect(function()
			rowData.Hovered = true
			local hoverInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if not selectedMap[optText] then
				TweenService:Create(optLabel, hoverInfo, { TextColor3 = COLORS.DropdownOptionHover }):Play()
			end
		end)

		optBtn.MouseLeave:Connect(function()
			rowData.Hovered = false
			local hoverInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if not selectedMap[optText] then
				TweenService:Create(optLabel, hoverInfo, { TextColor3 = COLORS.DropdownOption }):Play()
			end
		end)

		optBtn.MouseButton1Click:Connect(function()
			if isMulti then
				selectedMap[optText] = not selectedMap[optText]
				refreshHeaderText(false)
				refreshOptionsVisual(false)
				if callback then
					callback(getSelectedList())
				end
			else
				local changed = not selectedMap[optText]
				if changed then
					table.clear(selectedMap)
					selectedMap[optText] = true
					refreshHeaderText(false)
					refreshOptionsVisual(false)
					if callback then
						callback(optText)
					end
				end
				setOpen(false)
			end
		end)
	end

	refreshHeaderText(true)
	refreshOptionsVisual(true)

	btn.MouseEnter:Connect(function()
		isBtnHovered = true
		if not isOpen then
			TweenService:Create(btnStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Color = COLORS.KeybindBorderHover,
			}):Play()
		end
	end)

	btn.MouseLeave:Connect(function()
		isBtnHovered = false
		if not isOpen then
			TweenService:Create(btnStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Color = COLORS.DropdownBorder,
			}):Play()
		end
	end)

	btn.MouseButton1Click:Connect(function()
		setOpen(not isOpen)
	end)

	local outsideClickConn = UserInputService.InputBegan:Connect(function(input)
		if not isOpen then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			if not isPointInGui(btn, pos) and not isPointInGui(menu, pos) then
				setOpen(false)
			end
		end
	end)

	item.Destroying:Connect(function()
		if activePopupClose == closeSelf then
			activePopupClose = nil
		end
		outsideClickConn:Disconnect()
	end)

	local function setValue(value: any, instant: boolean?)
		table.clear(selectedMap)
		if isMulti then
			if type(value) == "table" then
				for k, v in pairs(value) do
					if type(k) == "number" and type(v) == "string" and table.find(options, v) then
						selectedMap[v] = true
					elseif type(k) == "string" and v == true and table.find(options, k) then
						selectedMap[k] = true
					end
				end
			end
			refreshHeaderText(instant)
			refreshOptionsVisual(instant)
			if callback then
				callback(getSelectedList())
			end
		else
			if type(value) == "string" and table.find(options, value) then
				selectedMap[value] = true
			end
			refreshHeaderText(instant)
			refreshOptionsVisual(instant)
			if callback then
				callback(getSingleValue())
			end
		end
	end

	return {
		Instance = item,
		SetValue = setValue,
		GetValue = function()
			return if isMulti then getSelectedList() else getSingleValue()
		end,
		SetOpen = setOpen,
	}
end

function createDropdown(
	parent: Instance,
	text: string,
	options: { string },
	defaultValue: string?,
	callback: ((string) -> ())?
)
	return createDropdownBase(parent, text, options, false, defaultValue, nil, callback)
end

function createMultiDropdown(
	parent: Instance,
	text: string,
	options: { string },
	defaultValues: { string }?,
	placeholder: string?,
	callback: (({ string }) -> ())?
)
	return createDropdownBase(parent, text, options, true, defaultValues, placeholder, callback)
end

local function attachTextboxAnim(boxFrame: Frame, boxStroke: UIStroke, textBox: TextBox)
	local hovered = false
	local focused = false

	local function refresh()
		local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local targetBorder = if focused
			then COLORS.KeybindBorderActive
			elseif hovered then COLORS.KeybindBorderHover
			else COLORS.TextboxBorder
		local targetBg = if focused then COLORS.KeybindBgActive else COLORS.TextboxBg
		TweenService:Create(boxStroke, info, { Color = targetBorder }):Play()
		TweenService:Create(boxFrame, info, { BackgroundColor3 = targetBg }):Play()
	end

	boxFrame.MouseEnter:Connect(function()
		hovered = true
		refresh()
	end)
	boxFrame.MouseLeave:Connect(function()
		hovered = false
		refresh()
	end)
	textBox.Focused:Connect(function()
		focused = true
		refresh()
	end)
	textBox.FocusLost:Connect(function()
		focused = false
		refresh()
	end)
end

function createTextbox(
	parent: Instance,
	text: string,
	placeholder: string?,
	defaultValue: string?,
	callback: ((string, boolean) -> ())?
)
	local item = Instance.new("Frame")
	item.Name = "Textbox_" .. text
	item.LayoutOrder = nextLayoutOrder(parent)
	item.Size = UDim2.new(1, 0, 0, 42)
	item.BackgroundTransparency = 1
	item.BorderSizePixel = 0
	item.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Position = UDim2.fromOffset(0, 0)
	label.Size = UDim2.new(1, 0, 0, 14)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = COLORS.TextboxLabel
	label.TextSize = 15
	label.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = item

	local inputBox = Instance.new("Frame")
	inputBox.Name = "InputBox"
	inputBox.Position = UDim2.fromOffset(0, 18)
	inputBox.Size = UDim2.new(1, 0, 0, 24)
	inputBox.BackgroundColor3 = COLORS.TextboxBg
	inputBox.BorderSizePixel = 0
	inputBox.ClipsDescendants = true
	inputBox.Parent = item

	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 4)
	boxCorner.Parent = inputBox

	local boxStroke = Instance.new("UIStroke")
	boxStroke.Color = COLORS.TextboxBorder
	boxStroke.Thickness = 1
	boxStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	boxStroke.Parent = inputBox

	local boxPadding = Instance.new("UIPadding")
	boxPadding.PaddingLeft = UDim.new(0, 8)
	boxPadding.PaddingRight = UDim.new(0, 8)
	boxPadding.Parent = inputBox

	local textBox = Instance.new("TextBox")
	textBox.Name = "Input"
	textBox.Size = UDim2.fromScale(1, 1)
	textBox.BackgroundTransparency = 1
	textBox.BorderSizePixel = 0
	textBox.ClearTextOnFocus = false
	textBox.Text = defaultValue or ""
	textBox.PlaceholderText = placeholder or "Enter..."
	textBox.PlaceholderColor3 = COLORS.TextboxPlaceholder
	textBox.TextColor3 = COLORS.TextboxText
	textBox.TextSize = 14
	textBox.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
	textBox.TextXAlignment = Enum.TextXAlignment.Left
	textBox.TextYAlignment = Enum.TextYAlignment.Center
	textBox.ClipsDescendants = true
	textBox.Parent = inputBox

	attachTextboxAnim(inputBox, boxStroke, textBox)

	if callback then
		local lastSentText = textBox.Text

		textBox:GetPropertyChangedSignal("Text"):Connect(function()
			lastSentText = textBox.Text
			callback(textBox.Text, false)
		end)

		textBox.FocusLost:Connect(function(enterPressed)
			-- Do not repeat the callback when the text did not change
			if textBox.Text ~= lastSentText then
				lastSentText = textBox.Text
				callback(textBox.Text, enterPressed)
			end
		end)
	end

	return {
		Instance = item,
		TextBox = textBox,
		SetValue = function(value: string)
			textBox.Text = value
		end,
		GetValue = function(): string
			return textBox.Text
		end,
	}
end

local function isAncestryVisible(obj: Instance): boolean
	local curr: Instance? = obj
	while curr do
		if curr:IsA("GuiObject") and not curr.Visible then
			return false
		elseif curr:IsA("ScreenGui") and not curr.Enabled then
			return false
		end
		curr = curr.Parent
	end
	return true
end

local function createMannequin(): Model
	local model = Instance.new("Model")
	model.Name = "AestheticMannequin"

	local function makePart(name: string, size: Vector3, cf: CFrame, isTorso: boolean?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Anchored = true
		part.CanCollide = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Material = Enum.Material.SmoothPlastic
		part.Color = if isTorso then Color3.fromRGB(83, 87, 97) else Color3.fromRGB(164, 169, 181)
		part.Parent = model
		return part
	end

	local hrp = makePart("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 0, 0), true)
	hrp.Transparency = 1
	local torso = makePart("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 0, 0), true)
	local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.5, 0), false)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.2, 1.2, 1.2)
	headMesh.Parent = head

	local leftArm = makePart("Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 0, 0), false)
	local rightArm = makePart("Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 0, 0), false)
	local leftLeg = makePart("Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, -2, 0), false)
	local rightLeg = makePart("Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, -2, 0), false)

	local function makeMotor(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = c0
		m.C1 = c1
		m.Parent = p0
	end

	makeMotor("RootJoint", hrp, torso, CFrame.Angles(-math.pi / 2, 0, math.pi), CFrame.Angles(-math.pi / 2, 0, math.pi))
	makeMotor("Neck", torso, head, CFrame.new(0, 1, 0) * CFrame.Angles(-math.pi / 2, 0, math.pi), CFrame.new(0, -0.5, 0) * CFrame.Angles(-math.pi / 2, 0, math.pi))
	makeMotor("Right Shoulder", torso, rightArm, CFrame.new(1, 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0), CFrame.new(-0.5, 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0))
	makeMotor("Left Shoulder", torso, leftArm, CFrame.new(-1, 0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0), CFrame.new(0.5, 0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	makeMotor("Right Hip", torso, rightLeg, CFrame.new(1, -1, 0) * CFrame.Angles(0, math.pi / 2, 0), CFrame.new(0.5, 1, 0) * CFrame.Angles(0, math.pi / 2, 0))
	makeMotor("Left Hip", torso, leftLeg, CFrame.new(-1, -1, 0) * CFrame.Angles(0, -math.pi / 2, 0), CFrame.new(-0.5, 1, 0) * CFrame.Angles(0, -math.pi / 2, 0))

	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.AutoRotate = false
	hum.PlatformStand = true
	pcall(function() hum.EvaluateStateMachine = false end)
	hum.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = hum

	model.PrimaryPart = hrp
	return model
end

function createEspPreview(parent: Instance, options: { [string]: any }?)
	options = options or {}

	local row = Instance.new("Frame")
	row.Name = "PlayerPreview"
	row.LayoutOrder = nextLayoutOrder(parent)
	row.Size = UDim2.new(1, 0, 0, 200)
	row.BackgroundColor3 = COLORS.EspPreviewBg
	row.BorderSizePixel = 0
	row.ClipsDescendants = true
	row.Parent = parent

	local rowCorner = Instance.new("UICorner")
	rowCorner.CornerRadius = UDim.new(0, 6)
	rowCorner.Parent = row

	local rowStroke = Instance.new("UIStroke")
	rowStroke.Color = COLORS.CardBorder
	rowStroke.Thickness = 1
	rowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rowStroke.Parent = row

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "AvatarViewport"
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.ImageTransparency = 0
	viewport.BorderSizePixel = 0
	viewport.Ambient = Color3.fromRGB(190, 193, 208)
	viewport.LightColor = Color3.fromRGB(248, 248, 255)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Parent = row

	local world = Instance.new("WorldModel")
	world.Name = "PreviewWorld"
	world.Parent = viewport

	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local hit = Instance.new("TextButton")
	hit.Name = "Hitbox"
	hit.Size = UDim2.fromScale(1, 1)
	hit.BackgroundTransparency = 1
	hit.BorderSizePixel = 0
	hit.AutoButtonColor = false
	hit.Text = ""
	hit.ZIndex = 9
	hit.Parent = row

	local overlayLayer = Instance.new("Frame")
	overlayLayer.Name = "EspOverlay"
	overlayLayer.Size = UDim2.fromScale(1, 1)
	overlayLayer.BackgroundTransparency = 1
	overlayLayer.BorderSizePixel = 0
	overlayLayer.ClipsDescendants = true
	overlayLayer.ZIndex = 5
	overlayLayer.Parent = row

	local p = {
		Row = row,
		Viewport = viewport,
		World = world,
		Camera = camera,
		Yaw = math.pi,
		Pitch = 0,
		Zoom = 1,
		AutoRotate = options.LockAutoRotate == true,
		LockAutoRotate = options.LockAutoRotate == true,
		Destroyed = false,
		Monochrome = false,
		Overlay = nil :: Frame?,
		CustomLayers = {} :: { [string]: { Setup: any, Render: any, State: any } },
		CustomOrder = {} :: { string },
		ModelHooks = {} :: { [string]: (Model, any) -> () },
		LastContext = nil :: { [string]: any }?,
		AnimationId = options.AnimationId,
		AutoAnimate = options.AutoAnimate ~= false,
		AnimationSpeed = tonumber(options.AnimationSpeed) or 1,
		AnimationLooped = options.AnimationLooped ~= false,
		DefaultPlayerAnimId = nil :: string?,
		CurrentTrack = nil :: AnimationTrack?,
		AnimationInstance = nil :: Animation?,
		Animator = nil :: Animator?,
		RigType = Enum.HumanoidRigType.R6,
		AvatarConnections = {} :: { RBXScriptConnection },
		Connections = {} :: { RBXScriptConnection },
		Corners = {} :: { Vector3 },
		BasePivot = CFrame.new(),
		Model = nil :: Model?,
		Player = nil :: Player?,
		Generation = 0,
		AvatarRefresh = 0,
		RenderState = nil :: { [string]: number }?,
	}
	p.Overlay = overlayLayer

	local function clearConnections(list: { RBXScriptConnection })
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
		table.clear(list)
	end

	function p:SetAutoRotate(value: boolean) self.AutoRotate = self.LockAutoRotate or value == true end
	function p:SetZoom(value: number) self.Zoom = math.clamp(tonumber(value) or 1, 0.65, 1.4) end
	function p:Reset() self.Yaw = math.pi; self.Pitch = 0; self.Zoom = 1 end

	function p:_updateContext(sz, halfFov)
		local tanHalf = math.tan(halfFov)
		local aspect = sz.X / math.max(sz.Y, 1)
		local camCF = self.Camera.CFrame

		-- Project world coordinates into 2D viewport space
		local function project(worldPos: Vector3)
			local localPos = camCF:PointToObjectSpace(worldPos)
			local depth = -localPos.Z
			if depth <= 0.05 then
				return nil
			end
			return Vector2.new(
				sz.X * 0.5 + (localPos.X / (depth * tanHalf * aspect)) * sz.X * 0.5,
				sz.Y * 0.5 - (localPos.Y / (depth * tanHalf)) * sz.Y * 0.5
			)
		end

		local lo = Vector2.new(math.huge, math.huge)
		local hi = -lo
		for _, point in ipairs(self.Corners) do
			local screen = project(point)
			if screen then
				lo = Vector2.new(math.min(lo.X, screen.X), math.min(lo.Y, screen.Y))
				hi = Vector2.new(math.max(hi.X, screen.X), math.max(hi.Y, screen.Y))
			end
		end
		if lo.X == math.huge then
			lo, hi = Vector2.zero, Vector2.zero
		end

		self.LastContext = {
			Size = sz,
			Project = project,
			X = lo.X,
			Y = lo.Y,
			W = math.max(hi.X - lo.X, 0),
			H = math.max(hi.Y - lo.Y, 0),
			Left = lo.X,
			Top = lo.Y,
			Right = hi.X,
			Bottom = hi.Y,
			CenterX = (lo.X + hi.X) * 0.5,
			CenterY = (lo.Y + hi.Y) * 0.5,
			GetPart2D = function(partName: string)
				if not self.Model then
					return nil
				end
				local part = self.Model:FindFirstChild(partName)
				if not part or not part:IsA("BasePart") then
					return nil
				end
				return project(part.CFrame.Position)
			end,
		}
		return self.LastContext
	end

	function p:_renderCustom()
		if not self.LastContext then
			return
		end
		for _, id in ipairs(self.CustomOrder) do
			local layer = self.CustomLayers[id]
			if layer and layer.Render then
				pcall(layer.Render, self.LastContext, layer.State, self)
			end
		end
	end

	function p:AddCustom(id: string, setupFn: any, renderFn: any)
		if self.CustomLayers[id] then
			self:RemoveCustom(id)
		end
		local state = {}
		local layer = { Setup = setupFn, Render = renderFn, State = state }
		self.CustomLayers[id] = layer
		table.insert(self.CustomOrder, id)
		if setupFn then
			pcall(setupFn, overlayLayer, state, self)
		end
		return state
	end

	function p:OnModel(id: string, fn: (Model, any) -> ())
		self.ModelHooks[id] = fn
		if self.Model and fn then
			pcall(fn, self.Model, self)
		end
	end

	function p:_applyModelHooks()
		if not self.Model then
			return
		end
		for _, fn in pairs(self.ModelHooks) do
			pcall(fn, self.Model, self)
		end
	end

	function p:Apply(idOrFn: (string | (() -> ()))?, data: any?)
		if type(idOrFn) == "function" then
			pcall(idOrFn, self)
		elseif type(idOrFn) == "string" then
			local layer = self.CustomLayers[idOrFn]
			if layer and data ~= nil then
				layer.State = data
			end
			local hook = self.ModelHooks[idOrFn]
			if hook and self.Model then
				pcall(hook, self.Model, self)
			end
		end
		self:_renderCustom()
	end

	function p:RemoveCustom(id: string)
		local layer = self.CustomLayers[id]
		if layer and layer.State and layer.State.Gui and layer.State.Gui.Parent then
			layer.State.Gui:Destroy()
		end
		self.CustomLayers[id] = nil
		for i, item in ipairs(self.CustomOrder) do
			if item == id then
				table.remove(self.CustomOrder, i)
				break
			end
		end
	end

	function p:ClearCustom()
		-- Collect the ids first: RemoveCustom mutates CustomLayers
		local ids = {}
		for id in pairs(self.CustomLayers) do
			table.insert(ids, id)
		end
		for _, id in ipairs(ids) do
			self:RemoveCustom(id)
		end
		table.clear(self.ModelHooks)
	end

	function p:GetOverlay(): Frame?
		return self.Overlay
	end

	function p:GetModel(): Model?
		return self.Model
	end

	function p:StopAnimation()
		if self.CurrentTrack then
			pcall(function()
				self.CurrentTrack:Stop(0.1)
				self.CurrentTrack:Destroy()
			end)
			self.CurrentTrack = nil
		end
		if self.AnimationInstance then
			self.AnimationInstance:Destroy()
			self.AnimationInstance = nil
		end
		if self.Model then
			for _, d in ipairs(self.Model:GetDescendants()) do
				if d:IsA("Motor6D") then
					d.Transform = CFrame.new()
				end
			end
		end
	end

	function p:_applyAnimation()
		self:StopAnimation()
		if not self.Animator or not self.Model then
			return
		end

		local resolvedId: string? = nil
		if type(self.AnimationId) == "table" then
			resolvedId = self.AnimationId[self.RigType.Name]
		elseif type(self.AnimationId) == "string" and self.AnimationId ~= "" then
			resolvedId = self.AnimationId
		elseif self.AutoAnimate then
			resolvedId = self.DefaultPlayerAnimId
				or (if self.RigType == Enum.HumanoidRigType.R15 then "rbxassetid://507766388" else "rbxassetid://180435571")
		end

		if not resolvedId or resolvedId == "" then
			return
		end

		local anim = Instance.new("Animation")
		anim.AnimationId = resolvedId
		anim.Parent = self.Model

		local ok, track = pcall(function()
			return (self.Animator :: Animator):LoadAnimation(anim)
		end)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = self.AnimationLooped
			track:Play(0.1, 1, self.AnimationSpeed)
			self.CurrentTrack = track
			self.AnimationInstance = anim
		else
			anim:Destroy()
		end
	end

	function p:PlayAnimation(animId: string | { R6: string?, R15: string? }, looped: boolean?, speed: number?)
		self.AnimationId = animId
		if looped ~= nil then
			self.AnimationLooped = looped
		end
		if speed ~= nil then
			self.AnimationSpeed = speed
		end
		self:_applyAnimation()
	end

	function p:SetAnimationSpeed(speed: number)
		self.AnimationSpeed = speed
		if self.CurrentTrack then
			self.CurrentTrack:AdjustSpeed(speed)
		end
	end

	function p:_model(model: Model)
		if self.Destroyed then
			model:Destroy()
			return
		end

		local body, allowed, byName = {}, {}, {}
		for _, name in ipairs({
			"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
			"UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
			"RightUpperArm", "RightLowerArm", "RightHand",
			"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
		}) do
			local part = model:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				table.insert(body, part)
				allowed[part] = true
				byName[name] = part
			end
		end

		local torso = byName.LowerTorso or byName.Torso
		if not torso or not byName.Head or #body < 6 then
			model:Destroy()
			return self:_model(createMannequin())
		end

		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			allowed[root] = true
		else
			root = nil
		end

		local accessories = {}
		for _, item in ipairs(model:GetChildren()) do
			if item:IsA("Accessory") then
				local handle = item:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					allowed[handle] = true
					accessories[handle] = item
				else
					item:Destroy()
				end
			elseif item:IsA("Tool") then
				item:Destroy()
			end
		end

		local graph, joints = {}, {}
		local function link(a: BasePart, b: BasePart, c0: CFrame, c1: CFrame)
			if not allowed[a] or not allowed[b] or a == b then
				return
			end
			graph[a] = graph[a] or {}
			graph[b] = graph[b] or {}
			table.insert(graph[a], { Part = b, Offset = c0 * c1:Inverse() })
			table.insert(graph[b], { Part = a, Offset = c1 * c0:Inverse() })
		end

		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Motor6D") or d:IsA("Weld") or d:IsA("ManualWeld") then
				if d.Part0 and d.Part1 and allowed[d.Part0] and allowed[d.Part1] then
					link(d.Part0, d.Part1, d.C0, d.C1)
					d.Enabled = true
					table.insert(joints, { Joint = d, C0 = d.C0, C1 = d.C1 })
				else
					d:Destroy()
				end
			end
		end

		local attachments = {}
		for _, part in ipairs(body) do
			for _, a in ipairs(part:GetChildren()) do
				if a:IsA("Attachment") then
					local other = attachments[a.Name]
					if other and a.Name:sub(-13) == "RigAttachment" then
						link(other.Parent :: BasePart, part, other.CFrame, a.CFrame)
					else
						attachments[a.Name] = a
					end
				end
			end
		end

		for handle in pairs(accessories) do
			for _, a in ipairs(handle:GetChildren()) do
				local target = a:IsA("Attachment") and attachments[a.Name]
				if target then
					link(target.Parent :: BasePart, handle, target.CFrame, a.CFrame)
				end
			end
		end

		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ParticleEmitter")
				or d:IsA("Trail") or d:IsA("Beam") or d:IsA("WeldConstraint")
				-- Keep RigidConstraint: modern accessories and layered clothing use it
				or (d:IsA("Constraint") and not d:IsA("RigidConstraint")) then
				d:Destroy()
			elseif d:IsA("BasePart") then
				if not allowed[d] then
					d:Destroy()
				else
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
					d.LocalTransparencyModifier = 0
					if d == root then
						d.Transparency = 1
					end
					if self.Monochrome then
						d.Material = Enum.Material.SmoothPlastic
						d.Color = if d.Name:find("Torso") then Color3.fromRGB(83, 87, 97) else Color3.fromRGB(164, 169, 181)
						if d:IsA("MeshPart") then
							pcall(function() d.TextureID = "" end)
						end
					end
				end
			elseif self.Monochrome and (d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance")
				or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic")) then
				d:Destroy()
			elseif self.Monochrome and d:IsA("SpecialMesh") then
				pcall(function() d.TextureId = "" end)
			elseif d:IsA("Humanoid") then
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				d.AutoRotate = false
				d.PlatformStand = true
				pcall(function() d.EvaluateStateMachine = false end)
			end
		end

		local frames = {}
		if model.Name == "AestheticMannequin" then
			for _, part in ipairs(body) do
				frames[part] = part.CFrame
			end
		else
			local seed: BasePart = if root and graph[root] then root else torso
			frames[seed] = CFrame.new()
			local queue = { seed }
			local index = 1
			while index <= #queue do
				local part = queue[index]
				index += 1
				for _, edge in ipairs(graph[part] or {}) do
					if not frames[edge.Part] then
						frames[edge.Part] = frames[part] * edge.Offset
						table.insert(queue, edge.Part)
					end
				end
			end
			for _, part in ipairs(body) do
				if not frames[part] then
					model:Destroy()
					return self:_model(createMannequin())
				end
			end
		end

		if root and not frames[root] then
			frames[root] = frames[torso]
		end
		for part, frame in pairs(frames) do
			part.CFrame = frame
		end
		for _, saved in ipairs(joints) do
			if saved.Joint.Parent then
				saved.Joint.C0 = saved.C0
				saved.Joint.C1 = saved.C1
			end
		end

		local points = {}
		local lo = Vector3.new(math.huge, math.huge, math.huge)
		local hi = -lo
		for _, part in ipairs(body) do
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local point = part.CFrame:PointToWorldSpace(Vector3.new(part.Size.X * x / 2, part.Size.Y * y / 2, part.Size.Z * z / 2))
						table.insert(points, point)
						lo = Vector3.new(math.min(lo.X, point.X), math.min(lo.Y, point.Y), math.min(lo.Z, point.Z))
						hi = Vector3.new(math.max(hi.X, point.X), math.max(hi.Y, point.Y), math.max(hi.Z, point.Z))
					end
				end
			end
		end

		local center = (lo + hi) / 2
		local size = hi - lo
		for handle, item in pairs(accessories) do
			local position = frames[handle] and frames[handle].Position
			if not position or handle.Size.Magnitude > size.Magnitude * 0.8
				or math.abs(position.X - center.X) > size.X * 0.8
				or math.abs(position.Y - center.Y) > size.Y * 0.65
				or math.abs(position.Z - center.Z) > math.max(size.Z, size.Y * 0.35) then
				allowed[handle] = nil
				item:Destroy()
			end
		end

		model:PivotTo(CFrame.new(-center) * model:GetPivot())
		for i, point in ipairs(points) do
			points[i] = point - center
		end

		local anchorPart: BasePart = root or torso
		model.PrimaryPart = anchorPart
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = (d == anchorPart)
			end
		end

		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum then
			hum = Instance.new("Humanoid")
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.AutoRotate = false
			hum.PlatformStand = true
			pcall(function() hum.EvaluateStateMachine = false end)
			hum.Parent = model
		end
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)

		if self.Model then
			self:StopAnimation()
			self.Model:Destroy()
		end
		self.Model = model
		self.Corners = points
		self.BasePivot = model:GetPivot()
		self.Animator = animator
		self.RigType = hum.RigType
		self.RenderState = nil
		model.Parent = world
		self:_applyAnimation()
		self:_applyModelHooks()
	end

	function p:SetPlayer(targetPlayer: Player?)
		clearConnections(self.AvatarConnections)
		self.Player = targetPlayer
		self.Generation += 1

		local gen = self.Generation
		if not targetPlayer or not targetPlayer:IsA("Player") then
			self:_model(createMannequin())
			return
		end

		local function refresh(character: Model?)
			if self.Destroyed or self.Generation ~= gen or not character then
				return
			end
			self.AvatarRefresh += 1
			local ticket = self.AvatarRefresh
			local hum = character:FindFirstChildOfClass("Humanoid")

			if not self.Model then
				self:_model(createMannequin())
			end

			local animId: string? = nil
			local animate = character:FindFirstChild("Animate")
			local idleFolder = animate and animate:FindFirstChild("idle")
			if idleFolder then
				local animObj = idleFolder:FindFirstChildWhichIsA("Animation")
				if animObj and animObj.AnimationId ~= "" then
					animId = animObj.AnimationId
				end
			end
			self.DefaultPlayerAnimId = animId

			task.spawn(function()
				local model: Model? = nil
				local description: HumanoidDescription? = nil
				local ok = pcall(function()
					if character.Archivable then
						model = character:Clone()
					end
					if not model and hum then
						description = hum:GetAppliedDescription()
						model = Players:CreateHumanoidModelFromDescriptionAsync(description, hum.RigType)
					end
				end)
				if description then
					description:Destroy()
				end
				if self.Destroyed or self.Generation ~= gen or self.AvatarRefresh ~= ticket or targetPlayer.Character ~= character then
					if model then
						model:Destroy()
					end
					return
				end
				if ok and model then
					self:_model(model)
				else
					if model then
						model:Destroy()
					end
					self:_model(createMannequin())
				end
			end)
		end

		table.insert(self.AvatarConnections, targetPlayer.CharacterAdded:Connect(function(character)
			task.defer(function()
				if not self.Destroyed and self.Generation == gen then
					refresh(character)
				end
			end)
		end))
		table.insert(self.AvatarConnections, targetPlayer.CharacterAppearanceLoaded:Connect(refresh))
		if targetPlayer.Character then
			refresh(targetPlayer.Character)
		else
			self:_model(createMannequin())
		end
	end

	function p:Destroy()
		if self.Destroyed then
			return
		end
		self:StopAnimation()
		self:ClearCustom()
		self.Destroyed = true
		clearConnections(self.AvatarConnections)
		clearConnections(self.Connections)
		if self.Row.Parent then
			self.Row:Destroy()
		end
	end

	local isDragging = false
	local dragStart = Vector2.zero
	local startYaw, startPitch = p.Yaw, p.Pitch

	table.insert(p.Connections, hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = true
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startYaw, startPitch = p.Yaw, p.Pitch
		end
	end))

	table.insert(p.Connections, UserInputService.InputChanged:Connect(function(input)
		if not isDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			p.Yaw = startYaw + (input.Position.X - dragStart.X) * 0.012
			p.Pitch = math.clamp(startPitch + (input.Position.Y - dragStart.Y) * 0.01, -1.35, 1.35)
		end
	end))

	table.insert(p.Connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = false
		end
	end))

	table.insert(p.Connections, UserInputService.WindowFocusReleased:Connect(function()
		isDragging = false
	end))

	table.insert(p.Connections, hit.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			p:SetZoom(p.Zoom + input.Position.Z * 0.07)
		end
	end))

	table.insert(p.Connections, RunService.PreRender:Connect(function(dt)
		if p.Destroyed or not p.Model or not isAncestryVisible(row) then
			return
		end
		local sz = viewport.AbsoluteSize
		if sz.X < 10 or sz.Y < 10 then
			return
		end

		if (p.LockAutoRotate or p.AutoRotate) and not isDragging then
			p.Yaw = (p.Yaw + dt * 0.5) % (math.pi * 2)
		end

		local previous = p.RenderState
		local cameraDirty = not previous or previous.X ~= sz.X or previous.Y ~= sz.Y
			or previous.Yaw ~= p.Yaw or previous.Pitch ~= p.Pitch or previous.Zoom ~= p.Zoom
		if not cameraDirty and #p.CustomOrder == 0 then
			return
		end

		p.RenderState = { X = sz.X, Y = sz.Y, Yaw = p.Yaw, Pitch = p.Pitch, Zoom = p.Zoom }
		local rotation = CFrame.Angles(p.Pitch, p.Yaw, 0)

		local half = math.rad(camera.FieldOfView / 2)
		local required, safeRequired, nearest = 0.1, 0.1, -math.huge
		local padX = math.min(34, sz.X * 0.28)
		local padY = math.min(36, sz.Y * 0.2)
		local tx = math.tan(half) * (sz.X / sz.Y) * (1 - 2 * padX / sz.X)
		local ty = math.tan(half) * (1 - 2 * padY / sz.Y)
		local safeX = math.tan(half) * (sz.X / sz.Y) * (1 - 2 * math.min(32, sz.X * 0.27) / sz.X)
		local safeY = math.tan(half) * (1 - 2 * math.min(34, sz.Y * 0.2) / sz.Y)

		for _, cornerPoint in ipairs(p.Corners) do
			local point = rotation:PointToWorldSpace(cornerPoint)
			nearest = math.max(nearest, point.Z)
			required = math.max(required, point.Z + math.max(math.abs(point.X) / tx, math.abs(point.Y) / ty))
			safeRequired = math.max(safeRequired, point.Z + math.max(math.abs(point.X) / safeX, math.abs(point.Y) / safeY))
		end

		local distance = math.max(nearest + 0.2, safeRequired, required / p.Zoom)
		camera.CFrame = rotation:Inverse() * CFrame.new(0, 0, distance)
		viewport.LightDirection = rotation:Inverse():VectorToWorldSpace(Vector3.new(-1, -1, -1))

		if #p.CustomOrder > 0 then
			p:_updateContext(sz, half)
			p:_renderCustom()
		end
	end))

	row.Destroying:Connect(function()
		p:Destroy()
	end)

	p:_model(createMannequin())
	p:SetPlayer(Players.LocalPlayer)
	return p
end

local uiSettingsModal = Instance.new("Frame")
uiSettingsModal.Name = "UISettingsModal"
uiSettingsModal.AnchorPoint = Vector2.new(0, 1)
uiSettingsModal.Position = UDim2.new(0.5, -129, 0.5, 198)
uiSettingsModal.Size = UDim2.fromOffset(190, 114)
uiSettingsModal.BackgroundTransparency = 1
uiSettingsModal.BorderSizePixel = 0
uiSettingsModal.Visible = false
uiSettingsModal.ZIndex = 90
uiSettingsModal.Parent = screenGui

local uiModalCorner = Instance.new("UICorner")
uiModalCorner.CornerRadius = UDim.new(0, 8)
uiModalCorner.Parent = uiSettingsModal

local uiModalStroke = Instance.new("UIStroke")
uiModalStroke.Color = COLORS.CardBorder
uiModalStroke.Thickness = 1
uiModalStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
uiModalStroke.Transparency = 1
uiModalStroke.Parent = uiSettingsModal

local uiModalGroup = Instance.new("CanvasGroup")
uiModalGroup.Name = "Group"
uiModalGroup.Size = UDim2.fromScale(1, 1)
uiModalGroup.BackgroundColor3 = COLORS.CardBg
uiModalGroup.GroupTransparency = 1
uiModalGroup.BorderSizePixel = 0
uiModalGroup.Parent = uiSettingsModal

local uiModalGroupCorner = Instance.new("UICorner")
uiModalGroupCorner.CornerRadius = UDim.new(0, 8)
uiModalGroupCorner.Parent = uiModalGroup

local uiModalLayout = Instance.new("UIListLayout")
uiModalLayout.FillDirection = Enum.FillDirection.Vertical
uiModalLayout.SortOrder = Enum.SortOrder.LayoutOrder
uiModalLayout.Parent = uiModalGroup

local uiModalHeader = Instance.new("Frame")
uiModalHeader.Name = "Header"
uiModalHeader.LayoutOrder = 1
uiModalHeader.Size = UDim2.new(1, 0, 0, 30)
uiModalHeader.BackgroundColor3 = COLORS.CardHeader
uiModalHeader.BorderSizePixel = 0
uiModalHeader.Parent = uiModalGroup

local uiHeaderCorner = Instance.new("UICorner")
uiHeaderCorner.CornerRadius = UDim.new(0, 7)
uiHeaderCorner.Parent = uiModalHeader

local uiHeaderBottomFix = Instance.new("Frame")
uiHeaderBottomFix.Name = "BottomFix"
uiHeaderBottomFix.AnchorPoint = Vector2.new(0, 1)
uiHeaderBottomFix.Position = UDim2.fromScale(0, 1)
uiHeaderBottomFix.Size = UDim2.new(1, 0, 0, 7)
uiHeaderBottomFix.BackgroundColor3 = COLORS.CardHeader
uiHeaderBottomFix.BorderSizePixel = 0
uiHeaderBottomFix.ZIndex = 1
uiHeaderBottomFix.Parent = uiModalHeader

local uiModalTitle = Instance.new("TextLabel")
uiModalTitle.Name = "Title"
uiModalTitle.Position = UDim2.fromOffset(10, 0)
uiModalTitle.Size = UDim2.new(1, -36, 1, 0)
uiModalTitle.BackgroundTransparency = 1
uiModalTitle.Text = "UI Settings"
uiModalTitle.TextColor3 = Color3.new(1, 1, 1)
	uiModalTitle.TextSize = 15
uiModalTitle.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.SemiBold)
uiModalTitle.TextXAlignment = Enum.TextXAlignment.Left
uiModalTitle.TextYAlignment = Enum.TextYAlignment.Center
uiModalTitle.ZIndex = 2
uiModalTitle.Parent = uiModalHeader

local uiModalTitleGrad = Instance.new("UIGradient")
uiModalTitleGrad.Rotation = 90
uiModalTitleGrad.Color = ColorSequence.new(
	Color3.fromHex("#ffffff"),
	Color3.fromHex("#8a8a8a")
)
uiModalTitleGrad.Parent = uiModalTitle

local uiCloseBtn = Instance.new("TextButton")
uiCloseBtn.Name = "CloseBtn"
uiCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
uiCloseBtn.Position = UDim2.new(1, -10, 0.5, 0)
uiCloseBtn.Size = UDim2.fromOffset(16, 16)
uiCloseBtn.BackgroundTransparency = 1
uiCloseBtn.AutoButtonColor = false
uiCloseBtn.Text = ""
uiCloseBtn.ZIndex = 2
uiCloseBtn.Parent = uiModalHeader

local closeVisuals = {}
if X_ICON ~= "" and X_ICON ~= "rbxassetid://0" then
	local closeImg = Instance.new("ImageLabel")
	closeImg.Name = "Icon"
	closeImg.AnchorPoint = Vector2.new(0.5, 0.5)
	closeImg.Position = UDim2.fromScale(0.5, 0.5)
	closeImg.Size = UDim2.fromOffset(14, 14)
	closeImg.BackgroundTransparency = 1
	closeImg.Image = X_ICON
	closeImg.ImageColor3 = COLORS.CloseBtn
	closeImg.ScaleType = Enum.ScaleType.Fit
	closeImg.Parent = uiCloseBtn
	table.insert(closeVisuals, closeImg)
else
	for _, rot in ipairs({ 45, -45 }) do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = UDim2.fromOffset(11, 1)
		line.Rotation = rot
		line.BackgroundColor3 = COLORS.CloseBtn
		line.BorderSizePixel = 0
		line.Parent = uiCloseBtn
		table.insert(closeVisuals, line)
	end
end

local uiModalDivider = Instance.new("Frame")
uiModalDivider.Name = "Divider"
uiModalDivider.LayoutOrder = 2
uiModalDivider.Size = UDim2.new(1, 0, 0, 1)
uiModalDivider.BackgroundColor3 = COLORS.CardBorder
uiModalDivider.BorderSizePixel = 0
uiModalDivider.Parent = uiModalGroup

local uiModalBody = Instance.new("Frame")
uiModalBody.Name = "Body"
uiModalBody.LayoutOrder = 3
uiModalBody.Size = UDim2.new(1, 0, 1, -31)
uiModalBody.BackgroundTransparency = 1
uiModalBody.BorderSizePixel = 0
uiModalBody.Parent = uiModalGroup

local uiBodyPadding = Instance.new("UIPadding")
uiBodyPadding.PaddingTop = UDim.new(0, 8)
uiBodyPadding.PaddingBottom = UDim.new(0, 8)
uiBodyPadding.PaddingLeft = UDim.new(0, 10)
uiBodyPadding.PaddingRight = UDim.new(0, 10)
uiBodyPadding.Parent = uiModalBody

local uiBodyLayout = Instance.new("UIListLayout")
uiBodyLayout.FillDirection = Enum.FillDirection.Vertical
uiBodyLayout.Padding = UDim.new(0, 5)
uiBodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
uiBodyLayout.Parent = uiModalBody

local uiKeybind = createKeybind(uiModalBody, "Open / Close UI", libraryConfig.ToggleKey or Enum.KeyCode.LeftAlt, "Toggle", function(_, _, _, reason)
	if reason == "Trigger" and setGuiOpen then
		setGuiOpen(not isGuiOpen)
	end
end, false, true)

local accentColorPicker = createColorpicker(uiModalBody, "Accent Color", Color3.fromHex("#FFFFFF"), function(color)
	setAccentColor(color)
end, true, function(color)
	if notify then
		notify("Accent color updated — #" .. color:ToHex():upper(), "success", 2.6)
	end
end)

local cfgkeyRow = Instance.new("Frame")
cfgkeyRow.Name = "Textbox_Cfgkey"
cfgkeyRow.LayoutOrder = nextLayoutOrder(uiModalBody)
cfgkeyRow.Size = UDim2.new(1, 0, 0, 20)
cfgkeyRow.BackgroundTransparency = 1
cfgkeyRow.BorderSizePixel = 0
cfgkeyRow.Parent = uiModalBody

local cfgkeyLabel = Instance.new("TextLabel")
cfgkeyLabel.Name = "Label"
cfgkeyLabel.Size = UDim2.new(1, -118, 1, 0)
cfgkeyLabel.BackgroundTransparency = 1
cfgkeyLabel.Text = "Cfgkey"
cfgkeyLabel.TextColor3 = COLORS.TextboxLabel
cfgkeyLabel.TextSize = 15
cfgkeyLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
cfgkeyLabel.TextXAlignment = Enum.TextXAlignment.Left
cfgkeyLabel.TextYAlignment = Enum.TextYAlignment.Center
cfgkeyLabel.Parent = cfgkeyRow

local cfgkeyBoxFrame = Instance.new("Frame")
cfgkeyBoxFrame.Name = "InputBox"
cfgkeyBoxFrame.AnchorPoint = Vector2.new(1, 0.5)
cfgkeyBoxFrame.Position = UDim2.fromScale(1, 0.5)
cfgkeyBoxFrame.Size = UDim2.fromOffset(110, 20)
cfgkeyBoxFrame.BackgroundColor3 = COLORS.TextboxBg
cfgkeyBoxFrame.BorderSizePixel = 0
cfgkeyBoxFrame.ClipsDescendants = true
cfgkeyBoxFrame.Parent = cfgkeyRow

local cfgkeyCorner = Instance.new("UICorner")
cfgkeyCorner.CornerRadius = UDim.new(0, 4)
cfgkeyCorner.Parent = cfgkeyBoxFrame

local cfgkeyStroke = Instance.new("UIStroke")
cfgkeyStroke.Color = COLORS.TextboxBorder
cfgkeyStroke.Thickness = 1
cfgkeyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
cfgkeyStroke.Parent = cfgkeyBoxFrame

local cfgkeyPad = Instance.new("UIPadding")
cfgkeyPad.PaddingLeft = UDim.new(0, 6)
cfgkeyPad.PaddingRight = UDim.new(0, 6)
cfgkeyPad.Parent = cfgkeyBoxFrame

local cfgkeyInput = Instance.new("TextBox")
cfgkeyInput.Name = "Input"
cfgkeyInput.Size = UDim2.fromScale(1, 1)
cfgkeyInput.BackgroundTransparency = 1
cfgkeyInput.BorderSizePixel = 0
cfgkeyInput.ClearTextOnFocus = false
cfgkeyInput.Text = ""
cfgkeyInput.PlaceholderText = "Enter..."
cfgkeyInput.PlaceholderColor3 = COLORS.TextboxPlaceholder
cfgkeyInput.TextColor3 = COLORS.TextboxText
	cfgkeyInput.TextSize = 13
cfgkeyInput.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Medium)
cfgkeyInput.TextXAlignment = Enum.TextXAlignment.Left
cfgkeyInput.TextYAlignment = Enum.TextYAlignment.Center
cfgkeyInput.ClipsDescendants = true
cfgkeyInput.Parent = cfgkeyBoxFrame

attachTextboxAnim(cfgkeyBoxFrame, cfgkeyStroke, cfgkeyInput)

Library._uiKeybind = uiKeybind
Library._accentPicker = accentColorPicker

local updatingCfgBox = false
local lastGeneratedKey: string? = nil

local function generateAndShowConfig()
	local key = Library:ExportConfig()
	lastGeneratedKey = key
	updatingCfgBox = true
	cfgkeyInput.Text = key
	updatingCfgBox = false

	local copied = false
	if setclipboard then
		copied = pcall(setclipboard, key)
	end

	Library:Notify(
		if copied then "Config key copied to clipboard!" else "Config key generated in Cfgkey box!",
		"success",
		3
	)
end

cfgkeyInput:GetPropertyChangedSignal("Text"):Connect(function()
	if updatingCfgBox then
		return
	end
	local trimmed = string.match(cfgkeyInput.Text, "^%s*(.-)%s*$") or ""
	if string.lower(trimmed) == "getcfg" then
		generateAndShowConfig()
	elseif trimmed ~= lastGeneratedKey then
		lastGeneratedKey = nil
	end
end)

cfgkeyInput.FocusLost:Connect(function()
	if updatingCfgBox then
		return
	end
	local trimmed = string.match(cfgkeyInput.Text, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return
	end
	if string.lower(trimmed) == "getcfg" then
		generateAndShowConfig()
		return
	end
	if trimmed == lastGeneratedKey then
		return
	end

	local ok, err = Library:ImportConfig(trimmed)
	if ok then
		Library:Notify("Config loaded and applied!", "success", 3)
	else
		Library:Notify("Config error — " .. tostring(err), "error", 3)
	end
end)

local isUiSettingsOpen = false
local isSettingsHovered = false
local uiSettingsAnimToken = 0

local function getModalUiPosition(offsetBottom: number): UDim2
	if not gui then
		return UDim2.new(0.5, -129, 0.5, 198 - offsetBottom)
	end
	local guiAbsPos = gui.AbsolutePosition
	local guiAbsSize = gui.AbsoluteSize
	return UDim2.fromOffset(guiAbsPos.X + 156 * BASE_SCALE, guiAbsPos.Y + guiAbsSize.Y - offsetBottom * BASE_SCALE)
end

local function updateSettingsBtnVisual()
	if not settingsBtn then return end
	local targetColor = if isUiSettingsOpen
		then COLORS.SettingsBtnActive
		elseif isSettingsHovered then COLORS.SettingsBtnHover
		else COLORS.SettingsBtn
	TweenService:Create(
		settingsBtn,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ ImageColor3 = targetColor }
	):Play()
end

setUiSettingsOpen = function(state: boolean)
	if state == isUiSettingsOpen then
		return
	end
	isUiSettingsOpen = state
	uiSettingsAnimToken += 1
	local myToken = uiSettingsAnimToken

	local modalInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local gearInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	updateSettingsBtnVisual()
	if settingsBtn then
		TweenService:Create(settingsBtn, gearInfo, { Rotation = if state then 90 else 0 }):Play()
	end

	if state then
		if activePopupClose then
			activePopupClose()
		end
		if activeListeningCancel then
			activeListeningCancel()
		end

		uiSettingsModal.Position = getModalUiPosition(2)
		uiSettingsModal.Visible = true
		TweenService:Create(uiSettingsModal, modalInfo, { Position = getModalUiPosition(8) }):Play()
		TweenService:Create(uiModalGroup, modalInfo, { GroupTransparency = 0 }):Play()
		TweenService:Create(uiModalStroke, modalInfo, { Transparency = 0 }):Play()
	else
		if activePopupClose then
			activePopupClose()
		end
		if activeListeningCancel then
			activeListeningCancel()
		end

		local closeTween = TweenService:Create(uiSettingsModal, modalInfo, { Position = getModalUiPosition(2) })
		closeTween:Play()
		TweenService:Create(uiModalGroup, modalInfo, { GroupTransparency = 1 }):Play()
		TweenService:Create(uiModalStroke, modalInfo, { Transparency = 1 }):Play()

		closeTween.Completed:Connect(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and uiSettingsAnimToken == myToken and not isUiSettingsOpen then
				uiSettingsModal.Visible = false
			end
		end)
	end
end

syncUiSettingsModalPos = function()
	if isUiSettingsOpen and uiSettingsModal then
		uiSettingsModal.Position = getModalUiPosition(8)
	end
end

closeUiSettings = function()
	setUiSettingsOpen(false)
end

bindSettingsBtn = function()
	if not settingsBtn then return end

	settingsBtn.MouseEnter:Connect(function()
		isSettingsHovered = true
		updateSettingsBtnVisual()
	end)

	settingsBtn.MouseLeave:Connect(function()
		isSettingsHovered = false
		updateSettingsBtnVisual()
	end)

	settingsBtn.MouseButton1Click:Connect(function()
		setUiSettingsOpen(not isUiSettingsOpen)
	end)
end

uiCloseBtn.MouseEnter:Connect(function()
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, obj in ipairs(closeVisuals) do
		if obj:IsA("ImageLabel") then
			TweenService:Create(obj, info, { ImageColor3 = COLORS.CloseBtnHover }):Play()
		else
			TweenService:Create(obj, info, { BackgroundColor3 = COLORS.CloseBtnHover }):Play()
		end
	end
end)

uiCloseBtn.MouseLeave:Connect(function()
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, obj in ipairs(closeVisuals) do
		if obj:IsA("ImageLabel") then
			TweenService:Create(obj, info, { ImageColor3 = COLORS.CloseBtn }):Play()
		else
			TweenService:Create(obj, info, { BackgroundColor3 = COLORS.CloseBtn }):Play()
		end
	end
end)

uiCloseBtn.MouseButton1Click:Connect(function()
	setUiSettingsOpen(false)
end)

trackConn(UserInputService.InputBegan:Connect(function(input)
	if not isUiSettingsOpen or activeListeningCancel ~= nil then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local insideModal = isPointInGui(uiSettingsModal, pos)
		local insideBtn = settingsBtn ~= nil and isPointInGui(settingsBtn, pos)
		local insidePicker = accentColorPicker.IsOpen() and isPointInGui(accentColorPicker.Popover, pos)
		if Library._pickerJustClosed then
			return
		end
		if not insideModal and not insideBtn and not insidePicker then
			setUiSettingsOpen(false)
		end
	end
end))

notifyImpl = function(text: string, toastType: string?, duration: number?)
	if activeToastSlot and activeToastSlot.Parent then
		activeToastSlot:Destroy()
	end
	activeToastSlot = nil

	local kind = toastType or "info"
	local lifeTime = if duration ~= nil then duration else 2.6
	toastOrder += 1

	local slot = Instance.new("Frame")
	slot.Name = "ToastSlot"
	slot.LayoutOrder = toastOrder
	slot.Size = UDim2.fromOffset(0, 27)
	slot.AutomaticSize = Enum.AutomaticSize.X
	slot.BackgroundTransparency = 1
	slot.BorderSizePixel = 0
	slot.Parent = toastContainer
	activeToastSlot = slot

	local toast = Instance.new("TextButton")
	toast.Name = "Toast"
	toast.Position = UDim2.fromOffset(0, 10)
	toast.Size = UDim2.new(0, 0, 1, 0)
	toast.AutomaticSize = Enum.AutomaticSize.X
	toast.BackgroundColor3 = COLORS.ToastBg
	toast.BackgroundTransparency = 1
	toast.BorderSizePixel = 0
	toast.AutoButtonColor = false
	toast.Text = ""
	toast.Parent = slot

	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 8)
	toastCorner.Parent = toast

	local toastStroke = Instance.new("UIStroke")
	toastStroke.Color = COLORS.ToastBorder
	toastStroke.Thickness = 1
	toastStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	toastStroke.Transparency = 1
	toastStroke.Parent = toast

	local toastPadding = Instance.new("UIPadding")
	toastPadding.PaddingTop = UDim.new(0, 6)
	toastPadding.PaddingBottom = UDim.new(0, 6)
	toastPadding.PaddingLeft = UDim.new(0, 10)
	toastPadding.PaddingRight = UDim.new(0, 10)
	toastPadding.Parent = toast

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Horizontal
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	toastLayout.Padding = UDim.new(0, 4)
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Parent = toast

	local iconWrap = Instance.new("Frame")
	iconWrap.Name = "Icon"
	iconWrap.LayoutOrder = 1
	iconWrap.Size = UDim2.fromOffset(16, 16)
	iconWrap.BackgroundTransparency = 1
	iconWrap.BorderSizePixel = 0
	iconWrap.Parent = toast

	local textLabel = Instance.new("TextLabel")
	textLabel.Name = "Text"
	textLabel.LayoutOrder = 2
	textLabel.Size = UDim2.fromOffset(0, 18)
	textLabel.AutomaticSize = Enum.AutomaticSize.X
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextColor3 = COLORS.ToastText
	textLabel.TextTransparency = 1
	textLabel.TextSize = 15
	textLabel.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Regular)
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.TextYAlignment = Enum.TextYAlignment.Center
	textLabel.TextTruncate = Enum.TextTruncate.AtEnd
	textLabel.Parent = toast

	local maxScreenW = if screenGui.AbsoluteSize.X > 0 then screenGui.AbsoluteSize.X else 800
	local textMaxConstraint = Instance.new("UISizeConstraint")
	textMaxConstraint.MaxSize = Vector2.new(math.max(200, maxScreenW - 76), 18)
	textMaxConstraint.Parent = textLabel

	local fadeItems: { { Obj: Instance, Prop: string, Show: number } } = {
		{ Obj = toast, Prop = "BackgroundTransparency", Show = 0 },
		{ Obj = toastStroke, Prop = "Transparency", Show = 0 },
		{ Obj = textLabel, Prop = "TextTransparency", Show = 0 },
	}

	if kind == "success" then
		if CHECKMARK_ICON ~= "" and CHECKMARK_ICON ~= "rbxassetid://0" then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Image = CHECKMARK_ICON
			img.ImageColor3 = COLORS.ToastSuccess
			img.ImageTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Parent = iconWrap
			table.insert(fadeItems, { Obj = img, Prop = "ImageTransparency", Show = 0 })
		else
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Text = "✓"
			lbl.TextColor3 = COLORS.ToastSuccess
			lbl.TextTransparency = 1
			lbl.TextSize = 14
			lbl.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Bold)
			lbl.Parent = iconWrap
			table.insert(fadeItems, { Obj = lbl, Prop = "TextTransparency", Show = 0 })
		end
	elseif kind == "error" then
		if X_ICON ~= "" and X_ICON ~= "rbxassetid://0" then
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Image = X_ICON
			img.ImageColor3 = COLORS.ToastError
			img.ImageTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Parent = iconWrap
			table.insert(fadeItems, { Obj = img, Prop = "ImageTransparency", Show = 0 })
		else
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Text = "×"
			lbl.TextColor3 = COLORS.ToastError
			lbl.TextTransparency = 1
			lbl.TextSize = 16
			lbl.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Bold)
			lbl.Parent = iconWrap
			table.insert(fadeItems, { Obj = lbl, Prop = "TextTransparency", Show = 0 })
		end
	else
		local infoColor = currentAccentColor
		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromOffset(12, 12)
		circle.BackgroundTransparency = 1
		circle.BorderSizePixel = 0
		circle.Parent = iconWrap

		local circleCorner = Instance.new("UICorner")
		circleCorner.CornerRadius = UDim.new(1, 0)
		circleCorner.Parent = circle

		local circleStroke = Instance.new("UIStroke")
		circleStroke.Color = infoColor
		circleStroke.Thickness = 1.2
		circleStroke.Transparency = 1
		circleStroke.Parent = circle

		local infoLbl = Instance.new("TextLabel")
		infoLbl.Size = UDim2.fromScale(1, 1)
		infoLbl.BackgroundTransparency = 1
		infoLbl.Text = "i"
		infoLbl.TextColor3 = infoColor
		infoLbl.TextTransparency = 1
		infoLbl.TextSize = 11
		infoLbl.FontFace = Font.new(MANROPE_FONT, Enum.FontWeight.Bold)
		infoLbl.Parent = circle

		table.insert(fadeItems, { Obj = circleStroke, Prop = "Transparency", Show = 0 })
		table.insert(fadeItems, { Obj = infoLbl, Prop = "TextTransparency", Show = 0 })
	end

	local tweenInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(toast, tweenInfo, { Position = UDim2.fromOffset(0, 0) }):Play()
	for _, item in ipairs(fadeItems) do
		TweenService:Create(item.Obj, tweenInfo, { [item.Prop] = item.Show }):Play()
	end

	local dismissed = false
	local function dismiss()
		if dismissed or not slot.Parent then
			return
		end
		dismissed = true

		local hideTween = TweenService:Create(toast, tweenInfo, { Position = UDim2.fromOffset(0, 8) })
		hideTween:Play()
		for _, item in ipairs(fadeItems) do
			TweenService:Create(item.Obj, tweenInfo, { [item.Prop] = 1 }):Play()
		end

		hideTween.Completed:Connect(function()
			if activeToastSlot == slot then
				activeToastSlot = nil
			end
			slot:Destroy()
		end)
	end

	toast.MouseButton1Click:Connect(dismiss)
	if lifeTime > 0 then
		task.delay(lifeTime, dismiss)
	end

	return dismiss
end

notify = function(t, k, d)
	return Library:Notify(t, k, d)
end

function Library:Unload()
	if Library.Unloaded then
		return
	end
	Library.Unloaded = true
	for _, conn in ipairs(Library.Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Library.Connections)
	table.clear(Library.Toggles)
	table.clear(Library.Options)
	table.clear(accentGradients)
	table.clear(accentContrastVisuals)
	table.clear(accentCheckVisuals)
	if screenGui then
		screenGui:Destroy()
	end
	gui = nil
	isGuiOpen = true
end

return Library
