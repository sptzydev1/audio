-- ==== SCRIPT IMPORT by ikyy (AUTO-DETECT + MODERN UI)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local ALLOWED_PLACE_ID = 0
if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
	warn("[IKYY Importer] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
	return
end

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService       = game:GetService("HttpService")
local InsertService     = game:GetService("InsertService")
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
	or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v20.0"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}

-- ════════════════════════════════
--   PALETTE (White & Soft Gray — IKYY Style)
-- ════════════════════════════════
local C = {
	bg0        = Color3.fromRGB(255, 255, 255),
	bg1        = Color3.fromRGB(250, 250, 252),
	bg2        = Color3.fromRGB(244, 244, 247),
	bg3        = Color3.fromRGB(238, 238, 242),
	bg4        = Color3.fromRGB(230, 230, 236),
	border     = Color3.fromRGB(215, 215, 222),
	borderHi   = Color3.fromRGB(190, 190, 200),
	borderGlow = Color3.fromRGB(220, 220, 228),
	btnWhite   = Color3.fromRGB(242, 242, 246),
	btnWhiteH  = Color3.fromRGB(228, 228, 235),
	txt0       = Color3.fromRGB(15,  15,  15),
	txt1       = Color3.fromRGB(25,  25,  25),
	txt2       = Color3.fromRGB(55,  55,  55),
	txt3       = Color3.fromRGB(90,  90,  90),
	hiWhite    = Color3.fromRGB(255, 255, 255),
	ok         = Color3.fromRGB(20,  120, 70),
	warn       = Color3.fromRGB(140, 95,  10),
}

local totalLoaded = 0

-- ════════════════════════════════
--   AUTO-DETECT SCRIPTS & BUILDER
-- ════════════════════════════════
local function detectRuntimeScripts()
	local roots = {
		ReplicatedStorage,
		LocalPlayer:FindFirstChildOfClass("PlayerGui"),
		LocalPlayer:FindFirstChild("PlayerScripts"),
		LocalPlayer:FindFirstChild("Backpack"),
	}
	local results = {}
	local seen = {}

	for _, root in ipairs(roots) do
		if root then
			for _, desc in ipairs(root:GetDescendants()) do
				if not seen[desc] and (desc:IsA("LocalScript") or desc:IsA("ModuleScript") or desc:IsA("Script")) then
					seen[desc] = true
					table.insert(results, {
						name = desc.Name,
						path = desc:GetFullName(),
						ftype = desc.ClassName,
						instance = desc,
						sizeBytes = 0,
					})
				end
			end
		end
	end

	table.sort(results, function(a, b)
		if a.ftype == b.ftype then
			return a.name:lower() < b.name:lower()
		end
		return a.ftype < b.ftype
	end)

	return results
end

local function detectCenzBuilder()
	local candidates = {
		rawget(getfenv(0), "CenzGUIBuilder"),
		rawget(getfenv(1), "CenzGUIBuilder"),
		rawget(_G, "CenzGUIBuilder"),
	}
	for _, cand in ipairs(candidates) do
		if type(cand) == "table" and type(cand.Build) == "function" then
			return cand
		end
	end
	return nil
end

-- ════════════════════════════════
--   RBXM PARSER
-- ════════════════════════════════
local function Buffer(str, allowOverflows)
	local S = {
		Offset = 0,
		Source = str or "",
		Length = #(str or ""),
		AllowOverflows = (allowOverflows == nil) and true or allowOverflows,
	}

	function S:read(len, shift)
		len = len or 1
		shift = (shift == nil) and true or shift
		if len <= 0 then return "" end
		local d = string.sub(self.Source, self.Offset + 1, self.Offset + len)
		if shift then self:seek(len) end
		return d
	end

	function S:seek(len)
		self.Offset = math.clamp(self.Offset + (len or 0), 0, self.Length)
	end

	function S:readNumber(fmt, shift)
		fmt = fmt or "I1"
		local sz = string.packsize(fmt)
		local c = self:read(sz, shift)
		if #c < sz then return 0 end
		return string.unpack(fmt, c)
	end

	return S
end

local function transformInt(x)
	return (x % 2 == 0) and (x / 2) or (-(x + 1) / 2)
end

local function rbxF32(x)
	x = bit32.rrotate(x, 1)
	return string.unpack(">f", string.pack(">I4", x))
end

local basicTypes = {}

function basicTypes.String(b)
	local len = b:readNumber("<I4")
	if len <= 0 then return "" end
	return b:read(len)
end

function basicTypes.Int32(b)
	return transformInt(b:readNumber(">I4"))
end

function basicTypes.Int64(b)
	return transformInt(b:readNumber(">I8"))
end

function basicTypes.Float32(b)
	return rbxF32(b:readNumber(">I4"))
end

function basicTypes.Float64(b)
	return b:readNumber("<d")
end

function basicTypes.InterleaveArrayWithSize(b, count, sizeof)
	if count < 0 then return Buffer("", false) end
	local stream = b:read(count * sizeof)
	local out = table.create(count)
	for i = 1, count do
		local chunk = table.create(sizeof)
		for s = 0, sizeof - 1 do
			local bp = i + (count * s)
			chunk[s + 1] = string.sub(stream, bp, bp)
		end
		out[i] = table.concat(chunk)
	end
	return Buffer(table.concat(out), false)
end

function basicTypes.Int32Array(b, count)
	if count < 1 then return {} end
	local o = table.create(count)
	local s = basicTypes.InterleaveArrayWithSize(b, count, 4)
	for i = 1, count do o[i] = basicTypes.Int32(s) end
	return o
end

function basicTypes.RbxF32Array(b, count)
	if count < 1 then return {} end
	local o = table.create(count)
	local s = basicTypes.InterleaveArrayWithSize(b, count, 4)
	for i = 1, count do o[i] = basicTypes.Float32(s) end
	return o
end

function basicTypes.RefArray(b, count)
	if count < 1 then return {} end
	local o = table.create(count)
	local refs = basicTypes.Int32Array(b, count)
	local last = 0
	for i = 1, count do
		local r = last + (refs[i] or 0)
		o[i] = r
		last = r
	end
	return o
end

local function lz4(data)
	local is = Buffer(data, false)
	local compLen = string.unpack("<I4", is:read(4))
	local decLen = string.unpack("<I4", is:read(4))
	local reserved = string.unpack("<I4", is:read(4))
	if reserved ~= 0 then error("not lz4") end
	if compLen == 0 then return is:read(decLen) end

	local out = {}
	local outLen = 0
	while outLen < decLen and is.Offset < is.Length do
		local tokenByte = is:read(1)
		if #tokenByte == 0 then break end
		local token = string.byte(tokenByte)
		local litLen = bit32.rshift(token, 4)
		local matLen = bit32.band(token, 15) + 4
		if litLen >= 15 then
			repeat
				local nbByte = is:read(1)
				if #nbByte == 0 then break end
				local nb = string.byte(nbByte)
				litLen = litLen + nb
			until nb ~= 0xFF
		end
		if litLen > 0 then
			local lit = is:read(litLen)
			for i = 1, #lit do
				outLen += 1
				out[outLen] = string.sub(lit, i, i)
			end
		end
		if outLen >= decLen or is.Offset + 2 > is.Length then break end
		local offset = string.unpack("<I2", is:read(2))
		if matLen >= 19 then
			repeat
				local nbByte = is:read(1)
				if #nbByte == 0 then break end
				local nb = string.byte(nbByte)
				matLen = matLen + nb
			until nb ~= 0xFF
		end
		local startIdx = outLen - offset + 1
		for i = 0, matLen - 1 do
			if outLen >= decLen then break end
			local srcChar = out[startIdx + (i % offset)]
			if srcChar then
				outLen += 1
				out[outLen] = srcChar
			end
		end
	end
	return table.concat(out)
end

local function b64encode(str)
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local out = {}
	for i = 1, #str, 3 do
		local b0, b1, b2 = string.byte(str, i, i + 2)
		local b = bit32.lshift(b0 or 0, 16) + bit32.lshift(b1 or 0, 8) + (b2 or 0)
		table.insert(out, chars:sub(bit32.extract(b, 18, 6) + 1, bit32.extract(b, 18, 6) + 1))
		table.insert(out, chars:sub(bit32.extract(b, 12, 6) + 1, bit32.extract(b, 12, 6) + 1))
		table.insert(out, b1 and chars:sub(bit32.extract(b, 6, 6) + 1, bit32.extract(b, 6, 6) + 1) or "=")
		table.insert(out, b2 and chars:sub(bit32.band(b, 63) + 1, bit32.band(b, 63) + 1) or "=")
	end
	return table.concat(out)
end

local function zstd(stream)
	local z = b64encode(stream)
	local json = '{"m":null,"t":"buffer","zbase64":"' .. z .. '"}'
	return buffer.tostring(HttpService:JSONDecode(json))
end

local function parseRBXMForSources(data)
	local sources = {}
	local rb = Buffer(data, false)
	if rb:read(8) ~= "<roblox!" or rb:read(6) ~= string.char(137, 255, 13, 10, 26, 10) then
		return sources, "Invalid header"
	end
	if rb:read(2) ~= (string.char(0) .. string.char(0)) then
		return sources, "Invalid version"
	end
	rb:readNumber("<i4")
	rb:readNumber("<i4")
	if rb:read(8) ~= string.char(0, 0, 0, 0, 0, 0, 0, 0) then
		return sources, "Invalid reserved header"
	end

	local classRefs, virtualInstances, chunkInfo = {}, {}, {}
	local _EC = "END" .. string.char(0)
	local valid = {
		[_EC] = true, ["INST"] = true, ["META"] = true,
		["PRNT"] = true, ["PROP"] = true, ["SIGN"] = true, ["SSTR"] = true,
	}
	for k in pairs(valid) do chunkInfo[k] = {} end

	local last_chunk
	repeat
		local header = rb:read(4)
		if not valid[header] then return sources, "Invalid chunk" end
		local chunk = { Header = header }
		local lz4Header = rb:read(16, false)
		local compressed = string.unpack("<I4", string.sub(lz4Header, 1, 4))
		local decompressed = string.unpack("<I4", string.sub(lz4Header, 5, 8))
		local zstd_check = string.sub(lz4Header, 13, 16)
		local dataChunk
		if compressed == 0 then
			dataChunk = rb:read(decompressed + 12)
		elseif zstd_check == string.char(40, 181, 47, 253) then
			rb:seek(12)
			dataChunk = zstd(rb:read(compressed))
		else
			dataChunk = lz4(rb:read(compressed + 12))
		end
		chunk.Data = Buffer(dataChunk, false)
		table.insert(chunkInfo[header], chunk)
		last_chunk = chunk
	until last_chunk and last_chunk.Header == _EC

	for _, chunk in ipairs(chunkInfo["INST"] or {}) do
		local buf = chunk.Data
		local classID = buf:readNumber("<I4")
		local className = basicTypes.String(buf)
		if buf:read(1) == "\1" then return sources, "Contains services" end
		local count = buf:readNumber("<I4")
		local refs = basicTypes.RefArray(buf, count)
		classRefs[classID] = { Name = className, Sizeof = count, Refs = refs }
		for _, ref in ipairs(refs) do
			virtualInstances[ref] = { ClassId = classID, ClassName = className, Ref = ref, Properties = {}, Children = {} }
		end
	end

	for _, chunk in ipairs(chunkInfo["PROP"] or {}) do
		local buf = chunk.Data
		local classID = buf:readNumber("<I4")
		local classref = classRefs[classID]
		if classref then
			local refs, sizeof = classref.Refs, classref.Sizeof
			local name = basicTypes.String(buf)
			if string.byte(buf:read(1, false) or "\0") == 0x1E then buf:seek(1) end
			local typeByte = buf:read(1)
			if #typeByte > 0 then
				local typeID = string.byte(typeByte)
				local props = {}
				if typeID == 0x01 or typeID == 0x1D then
					for i = 1, sizeof do props[i] = basicTypes.String(buf) end
				elseif typeID == 0x02 then
					for i = 1, sizeof do props[i] = (buf:read(1) ~= string.char(0)) end
				elseif typeID == 0x03 then
					props = basicTypes.Int32Array(buf, sizeof)
				elseif typeID == 0x04 then
					props = basicTypes.RbxF32Array(buf, sizeof)
				elseif typeID == 0x05 then
					for i = 1, sizeof do props[i] = basicTypes.Float64(buf) end
				elseif typeID == 0x13 then
					props = basicTypes.RefArray(buf, sizeof)
				end
				if name == "Source" or name == "ContentText" or name == "Name" then
					for i, v in ipairs(refs) do
						if virtualInstances[v] and props[i] ~= nil then
							virtualInstances[v].Properties[name] = props[i]
						end
					end
				end
			end
		end
	end

	for _, chunk in ipairs(chunkInfo["PRNT"] or {}) do
		local buf = chunk.Data
		if buf:read(1) == string.char(0) then
			local count = buf:readNumber("<I4")
			local cr = basicTypes.RefArray(buf, count)
			local pr = basicTypes.RefArray(buf, count)
			for i = 1, count do
				local child, parent = virtualInstances[cr[i]], virtualInstances[pr[i]]
				if child and parent then table.insert(parent.Children, child) end
			end
		end
	end

	local hasParentSet = {}
	for _, inst in pairs(virtualInstances) do
		for _, child in ipairs(inst.Children or {}) do
			hasParentSet[child.Ref] = true
		end
	end

	local function buildSourceMap(node, path)
		local src = node.Properties["Source"] or node.Properties["ContentText"]
		if type(src) == "string" and #src > 0 then sources[path] = src end
		for _, child in ipairs(node.Children or {}) do
			buildSourceMap(child, path .. "." .. child.ClassName .. ":" .. (child.Properties["Name"] or "unnamed"))
		end
	end

	for _, inst in pairs(virtualInstances) do
		if not hasParentSet[inst.Ref] then
			buildSourceMap(inst, inst.ClassName .. ":" .. (inst.Properties["Name"] or "root"))
		end
	end

	return sources, nil
end

-- ════════════════════════════════
--   STUDIO LITE & FILE LOADER
-- ════════════════════════════════
local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

local function safeReadFile(p)
	if type(readfile) ~= "function" then return nil end
	local ok, d = pcall(readfile, p)
	return (ok and type(d) == "string") and d or nil
end

local function safeListFiles(p)
	if type(listfiles) ~= "function" then return nil end
	local ok, f = pcall(listfiles, p)
	return (ok and type(f) == "table") and f or nil
end

local function getFileName(p)
	return tostring(p):match("([^/\\]+)$") or tostring(p)
end

local function getFileType(n)
	n = tostring(n):lower()
	if n:match("%.rbxlx?$") then return "RBXL"
	elseif n:match("%.rbxmx?$") then return "RBXM" end
	return nil
end

local function looksFolder(p)
	return not getFileName(p):match("%.[%a%d]+$")
end

local SCAN_PATHS = {
	"workspace", "Delta/workspace", "delta/workspace",
	"Android/Delta/workspace", "/sdcard/Delta/workspace",
	"/sdcard/Android/Delta/workspace", "../workspace", ".", "",
}

local function scanDeep(folder, depth, results, seen)
	if depth > 4 or seen[folder] then return end
	seen[folder] = true
	local list = safeListFiles(folder)
	if not list then return end
	for _, path in ipairs(list) do
		local name = getFileName(path)
		local ftype = getFileType(name)
		if ftype and not seen[path] then
			seen[path] = true
			local raw = safeReadFile(path)
			table.insert(results, { name = name, path = path, ftype = ftype, folder = folder, sizeBytes = raw and #raw or 0 })
		elseif looksFolder(path) then
			scanDeep(path, depth + 1, results, seen)
		end
	end
end

local function scanAll()
	local results, seen = {}, {}
	for _, p in ipairs(SCAN_PATHS) do
		if safeListFiles(p) then scanDeep(p, 0, results, seen) end
	end
	return results
end

local function loadFile(fileInfo)
	local data = safeReadFile(fileInfo.path)
	if not data or #data == 0 then return false, "readfile gagal" end
	local sourceMap = {}
	if fileInfo.ftype ~= "RBXL" then
		local ok, sources = pcall(parseRBXMForSources, data)
		if ok and type(sources) == "table" then sourceMap = sources end
	end
	if type(getcustomasset) == "function" then
		local ok1, aid = pcall(getcustomasset, fileInfo.path)
		if ok1 and aid then
			local ok2, objs = pcall(function() return game:GetObjects(aid) end)
			if ok2 and objs and #objs > 0 then
				for _, o in ipairs(objs) do o.Parent = workspace end
				return true, #objs .. " object(s) loaded"
			end
		end
	end
	return false, "Load gagal di executor ini"
end

-- ════════════════════════════════
--   DESTROY OLD GUI & BUILD GUI
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer" }) do
	local old = CoreDest:FindFirstChild(name)
	if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 7)
	c.Parent = p
	return c
end

local function glow(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or C.borderGlow
	s.Thickness = (th or 1) + 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Transparency = 0.35
	s.Parent = p
	return s
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or C.border
	s.Thickness = th or 1.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p

	local gradient = Instance.new("UIGradient")
	gradient.Name = "IKYYShimmer"
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(245, 245, 250)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(245, 245, 250)),
		ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
	})
	gradient.Rotation = 120
	gradient.Parent = s

	task.spawn(function()
		gradient.Offset = Vector2.new(-1, 0)
		TweenService:Create(
			gradient,
			TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
			{ Offset = Vector2.new(1, 0) }
		):Play()
	end)
	return s
end

local function shimmerBtn(btn)
	local gradient = Instance.new("UIGradient")
	gradient.Name = "IKYYBtnShimmer"
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,    Color3.fromRGB(236, 236, 242)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(246, 246, 250)),
		ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(246, 246, 250)),
		ColorSequenceKeypoint.new(1,    Color3.fromRGB(236, 236, 242)),
	})
	gradient.Rotation = 45
	gradient.Parent = btn

	task.spawn(function()
		gradient.Offset = Vector2.new(-1.2, 0)
		TweenService:Create(
			gradient,
			TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
			{ Offset = Vector2.new(1.2, 0) }
		):Play()
	end)
	return gradient
end

local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
	local l = Instance.new("TextLabel")
	l.Size = sz
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextColor3 = col or C.txt0
	l.TextSize = fs or 10
	l.Font = font or Enum.Font.Gotham
	l.TextXAlignment = xalign or Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.ZIndex = 18
	l.Parent = parent
	return l
end

local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
	local b = Instance.new("TextButton")
	b.Size = sz
	b.Position = pos
	b.BackgroundColor3 = bg
	b.BorderSizePixel = 0
	b.Text = txt
	b.TextColor3 = tc or C.txt0
	b.TextSize = fs or 10
	b.Font = Enum.Font.GothamBold
	b.AutoButtonColor = false
	b.ZIndex = 18
	b.Parent = parent
	return b
end

local function addHover(btn, n, h)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play()
	end)
end

-- Toolbar Icon
local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7)
glow(ToolbarBtn, C.borderGlow, 0.5)
stroke(ToolbarBtn, C.border, 1.2)
addHover(ToolbarBtn, C.bg0, C.bg2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6)
ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3
ActiveDot.BorderSizePixel = 0
ActiveDot.ZIndex = 21
ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

-- Main Panel (360 x 360)
local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 360, 0, 360)
Panel.Position = UDim2.new(0.5, -180, 0.5, -180)
Panel.BackgroundColor3 = C.bg0
Panel.BorderSizePixel = 0
Panel.Visible = false
Panel.ClipsDescendants = false
Panel.ZIndex = 15
Panel.Parent = ScreenGui
corner(Panel, 12)
glow(Panel, C.borderGlow, 1)
stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0)
mainCard.BackgroundColor3 = C.bg1
mainCard.BorderSizePixel = 0
mainCard.ZIndex = 16
mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "AUTO-DETECT + RBXL/RBXM (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- Mode Switch (FILES / SCRIPTS)
local currentMode = "SCRIPTS"
local tabFilesBtn = mkBtn(mainCard, "FILES", UDim2.new(0.5, -15, 0, 22), UDim2.new(0, 12, 0, 42), C.bg2, C.txt0, 9)
corner(tabFilesBtn, 6)
stroke(tabFilesBtn, C.border, 1)

local tabScriptsBtn = mkBtn(mainCard, "SCRIPTS", UDim2.new(0.5, -15, 0, 22), UDim2.new(0.5, 3, 0, 42), C.bg0, C.txt0, 9)
corner(tabScriptsBtn, 6)
stroke(tabScriptsBtn, C.border, 1)

-- Search Box
local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 26)
leftSearchRow.Position = UDim2.new(0, 12, 0, 69)
leftSearchRow.BackgroundColor3 = C.bg2
leftSearchRow.BorderSizePixel = 0
leftSearchRow.ZIndex = 17
leftSearchRow.Parent = mainCard
corner(leftSearchRow, 7)
stroke(leftSearchRow, C.border, 1.2)

local leftSearchInput = Instance.new("TextBox")
leftSearchInput.Size = UDim2.new(1, -14, 1, 0)
leftSearchInput.Position = UDim2.new(0, 7, 0, 0)
leftSearchInput.BackgroundTransparency = 1
leftSearchInput.Text = ""
leftSearchInput.PlaceholderText = "Search scripts / files..."
leftSearchInput.PlaceholderColor3 = C.txt3
leftSearchInput.TextColor3 = C.txt0
leftSearchInput.Font = Enum.Font.Gotham
leftSearchInput.TextSize = 10
leftSearchInput.TextXAlignment = Enum.TextXAlignment.Left
leftSearchInput.ClearTextOnFocus = false
leftSearchInput.ZIndex = 18
leftSearchInput.Parent = leftSearchRow

-- List Container
local leftFileScroll = Instance.new("ScrollingFrame")
leftFileScroll.Size = UDim2.new(1, -24, 0, 114)
leftFileScroll.Position = UDim2.new(0, 12, 0, 100)
leftFileScroll.BackgroundColor3 = C.bg2
leftFileScroll.BorderSizePixel = 0
leftFileScroll.ScrollBarThickness = 3
leftFileScroll.ScrollBarImageColor3 = C.borderHi
leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leftFileScroll.ZIndex = 17
leftFileScroll.Parent = mainCard
corner(leftFileScroll, 7)
stroke(leftFileScroll, C.border, 1.2)

local leftFileLayout = Instance.new("UIListLayout")
leftFileLayout.Padding = UDim.new(0, 5)
leftFileLayout.SortOrder = Enum.SortOrder.LayoutOrder
leftFileLayout.Parent = leftFileScroll

local leftFilePad = Instance.new("UIPadding")
leftFilePad.PaddingLeft = UDim.new(0, 6)
leftFilePad.PaddingRight = UDim.new(0, 6)
leftFilePad.PaddingTop = UDim.new(0, 6)
leftFilePad.PaddingBottom = UDim.new(0, 6)
leftFilePad.Parent = leftFileScroll

leftFileLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, leftFileLayout.AbsoluteContentSize.Y + 12)
end)

local leftEmptyLbl = Instance.new("TextLabel")
leftEmptyLbl.Size = UDim2.new(1, -12, 1, 0)
leftEmptyLbl.Position = UDim2.new(0, 6, 0, 0)
leftEmptyLbl.BackgroundTransparency = 1
leftEmptyLbl.Text = "Auto-detect siap..."
leftEmptyLbl.TextColor3 = C.txt2
leftEmptyLbl.Font = Enum.Font.Gotham
leftEmptyLbl.TextSize = 10
leftEmptyLbl.TextWrapped = true
leftEmptyLbl.TextXAlignment = Enum.TextXAlignment.Center
leftEmptyLbl.TextYAlignment = Enum.TextYAlignment.Center
leftEmptyLbl.ZIndex = 18
leftEmptyLbl.Parent = leftFileScroll

-- Action Buttons (SCAN & BUILD GUI)
local scanBtn = mkBtn(mainCard, "SCAN", UDim2.new(0.5, -15, 0, 32), UDim2.new(0, 12, 0, 220), C.btnWhite, C.txt0, 10)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

local buildGuiBtn = mkBtn(mainCard, "BUILD GUI", UDim2.new(0.5, -15, 0, 32), UDim2.new(0.5, 3, 0, 220), C.btnWhite, C.txt0, 10)
corner(buildGuiBtn, 7)
stroke(buildGuiBtn, C.border, 1.2)
shimmerBtn(buildGuiBtn)
addHover(buildGuiBtn, C.btnWhite, C.btnWhiteH)

-- Progress & status box
local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 88)
progContainer.Position = UDim2.new(0, 12, 0, 258)
progContainer.BackgroundColor3 = C.bg2
progContainer.BorderSizePixel = 0
progContainer.ZIndex = 17
progContainer.Parent = mainCard
corner(progContainer, 7)
stroke(progContainer, C.border, 1.2)

local progText = lbl(progContainer, "READY — " .. (serverFuncs and "Studio Lite" or "Standalone"), UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 6), C.txt0, 9, "GothamBold", "Left")

local progBarBg = Instance.new("Frame")
progBarBg.Size = UDim2.new(1, -14, 0, 13)
progBarBg.Position = UDim2.new(0, 7, 0, 23)
progBarBg.BackgroundColor3 = C.bg3
progBarBg.BorderSizePixel = 0
progBarBg.ZIndex = 17
progBarBg.Parent = progContainer
corner(progBarBg, 5)
stroke(progBarBg, C.border, 1)

local progBarFill = Instance.new("Frame")
progBarFill.Size = UDim2.new(0, 0, 1, 0)
progBarFill.BackgroundColor3 = C.bg0
progBarFill.BorderSizePixel = 0
progBarFill.ZIndex = 18
progBarFill.Parent = progBarBg
corner(progBarFill, 4)
shimmerBtn(progBarFill)

local progPercent = lbl(progContainer, "0%", UDim2.new(1, -14, 0, 11), UDim2.new(0, 7, 0, 39), C.txt1, 8, "GothamBold", "Right")
local selectedInfo = lbl(progContainer, "Item: Belum dipilih", UDim2.new(1, -14, 0, 13), UDim2.new(0, 7, 0, 51), C.txt1, 8, "Gotham", "Left")

local infoBar = Instance.new("Frame")
infoBar.Size = UDim2.new(1, -14, 0, 14)
infoBar.Position = UDim2.new(0, 7, 0, 68)
infoBar.BackgroundTransparency = 1
infoBar.ZIndex = 17
infoBar.Parent = progContainer

local filesInfo = lbl(infoBar, "ITEMS 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 86, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local statusInfo = lbl(infoBar, "LOADED: 0", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.txt1, 8, "Gotham", "Right")

local allCards = {}

local function clearCards()
	for _, c in ipairs(leftFileScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	allCards = {}
end

local function addCard(entry)
	leftEmptyLbl.Visible = false

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundColor3 = C.bg3
	row.BorderSizePixel = 0
	row.ZIndex = 18
	row.Parent = leftFileScroll
	corner(row, 6)
	stroke(row, C.border, 1)

	table.insert(allCards, { entry = entry, row = row })

	local badge = Instance.new("Frame")
	badge.Size = UDim2.new(0, 54, 0, 18)
	badge.Position = UDim2.new(0, 5, 0.5, -9)
	badge.BackgroundColor3 = C.bg0
	badge.BorderSizePixel = 0
	badge.ZIndex = 19
	badge.Parent = row
	corner(badge, 4)
	stroke(badge, C.border, 1)

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Size = UDim2.new(1, 0, 1, 0)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Text = entry.ftype
	badgeLbl.TextColor3 = C.txt0
	badgeLbl.Font = Enum.Font.GothamBold
	badgeLbl.TextSize = 7
	badgeLbl.ZIndex = 20
	badgeLbl.Parent = badge

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -118, 0, 13)
	nameLbl.Position = UDim2.new(0, 64, 0, 3)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = entry.name
	nameLbl.TextColor3 = C.txt0
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 9
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.ZIndex = 19
	nameLbl.Parent = row

	local pathLbl = Instance.new("TextLabel")
	pathLbl.Size = UDim2.new(1, -118, 0, 11)
	pathLbl.Position = UDim2.new(0, 64, 0, 18)
	pathLbl.BackgroundTransparency = 1
	pathLbl.Text = entry.path
	pathLbl.TextColor3 = C.txt2
	pathLbl.Font = Enum.Font.Gotham
	pathLbl.TextSize = 7
	pathLbl.TextXAlignment = Enum.TextXAlignment.Left
	pathLbl.TextTruncate = Enum.TextTruncate.AtEnd
	pathLbl.ZIndex = 19
	pathLbl.Parent = row

	local isScript = entry.instance ~= nil
	local selBtn = mkBtn(row, isScript and "INSPECT" or "LOAD", UDim2.new(0, 50, 0, 22), UDim2.new(1, -55, 0.5, -11), C.bg0, C.txt0, 8)
	corner(selBtn, 5)
	stroke(selBtn, C.border, 1)
	shimmerBtn(selBtn)
	addHover(selBtn, C.bg0, C.bg4)

	selBtn.MouseButton1Click:Connect(function()
		selectedInfo.Text = "Item: " .. entry.name
		if isScript then
			local src = _G.MA_IMPORTER_SOURCES[entry.instance]
			progText.Text = src and ("Cached src (" .. #src .. " chars)") or ("Detected " .. entry.ftype)
			progText.TextColor3 = C.ok
		else
			local ok, msg = loadFile(entry)
			progText.Text = tostring(msg)
			progText.TextColor3 = ok and C.ok or C.warn
			if ok then
				totalLoaded += 1
				statusInfo.Text = "LOADED: " .. tostring(totalLoaded)
			end
		end
	end)
end

local function filterCards(query)
	query = tostring(query or ""):lower():gsub("^%s*", ""):gsub("%s*$", "")
	local anyVisible = false
	for _, item in ipairs(allCards) do
		local vis = (query == "")
			or (item.entry.name:lower():find(query, 1, true) ~= nil)
			or (item.entry.path:lower():find(query, 1, true) ~= nil)
			or (item.entry.ftype:lower():find(query, 1, true) ~= nil)
		item.row.Visible = vis
		if vis then anyVisible = true end
	end
	leftEmptyLbl.Visible = not anyVisible
end

leftSearchInput:GetPropertyChangedSignal("Text"):Connect(function()
	filterCards(leftSearchInput.Text)
end)

local function setProgress(pct, text, count, totalBytes)
	pct = math.clamp(pct or 0, 0, 1)
	TweenService:Create(
		progBarFill,
		TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.new(pct, 0, 1, 0) }
	):Play()
	progPercent.Text = math.floor(pct * 100) .. "%"
	if text then progText.Text = text end
	if count ~= nil then filesInfo.Text = "ITEMS " .. tostring(count) end
	if totalBytes ~= nil then
		mbInfo.Text = string.format("MB: %.2f", totalBytes / (1024 * 1024))
	end
end

local function runAutoScan()
	clearCards()
	leftEmptyLbl.Visible = true
	leftEmptyLbl.Text = "Memindai..."
	setProgress(0.2, "SCANNING...", 0, 0)

	local items = (currentMode == "SCRIPTS") and detectRuntimeScripts() or scanAll()
	local totalBytes = 0
	for _, it in ipairs(items) do
		totalBytes += (it.sizeBytes or 0)
		addCard(it)
	end

	if #items == 0 then
		leftEmptyLbl.Visible = true
		leftEmptyLbl.Text = (currentMode == "SCRIPTS") and "Tidak ada script terdeteksi" or "Tidak ada file .rbxl/.rbxm"
		setProgress(1, "EMPTY", 0, 0)
		progText.TextColor3 = C.warn
	else
		setProgress(1, "DONE — " .. #items .. " ITEM(S)", #items, totalBytes)
		progText.TextColor3 = C.ok
	end
end

tabFilesBtn.MouseButton1Click:Connect(function()
	currentMode = "FILES"
	tabFilesBtn.BackgroundColor3 = C.bg0
	tabScriptsBtn.BackgroundColor3 = C.bg2
	runAutoScan()
end)

tabScriptsBtn.MouseButton1Click:Connect(function()
	currentMode = "SCRIPTS"
	tabScriptsBtn.BackgroundColor3 = C.bg0
	tabFilesBtn.BackgroundColor3 = C.bg2
	runAutoScan()
end)

scanBtn.MouseButton1Click:Connect(runAutoScan)

buildGuiBtn.MouseButton1Click:Connect(function()
	local builder = detectCenzBuilder()
	if builder then
		local ok, guiOrErr = pcall(function()
			return builder.Build(CoreDest, {
				PersonalEnabled = true,
				GlobalEnabled = true,
				RequestByIdEnabled = true,
			})
		end)
		if ok and typeof(guiOrErr) == "Instance" then
			guiOrErr.Enabled = true
			progText.Text = "CenzGUIBuilder built!"
			progText.TextColor3 = C.ok
			return
		end
	end
	progText.Text = "CenzGUIBuilder tidak ada (IKYY UI aktif)"
	progText.TextColor3 = C.warn
end)

local panelOpen = false
local function togglePanel(f)
	panelOpen = (f ~= nil) and f or (not panelOpen)
	Panel.Visible = panelOpen
	ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
CloseBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
		drag = true
		dragStart = i.Position
		startPos = Panel.Position
	end
end)
Panel.InputChanged:Connect(function(i)
	if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then
		local d = i.Position - dragStart
		Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end)
Panel.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
		drag = false
	end
end)

runAutoScan()
togglePanel(true)
print("[IKYY Studio] Auto-Detect + Modern UI " .. VERSION .. " loaded!")
-- ====by ikyy
