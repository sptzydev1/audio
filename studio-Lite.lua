-- IKYY Place & RBXL Suite (All-in-One Single-File by ikyy / @sptzyy)
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Player = Players.LocalPlayer or Players.PlayerAdded:Wait()
local PlayerGui = Player:WaitForChild("PlayerGui")

local ENV = _G
pcall(function()
	if type(getgenv) == "function" then
		local e = getgenv()
		if type(e) == "table" then ENV = e end
	end
end)

local function getFn(name)
	local f
	pcall(function() f = ENV[name] end)
	if type(f) == "function" then return f end
	pcall(function() f = _G[name] end)
	if type(f) == "function" then return f end
	return nil
end

local makefolder     = getFn("makefolder")
local isfolder       = getFn("isfolder")
local isfile         = getFn("isfile")
local listfiles      = getFn("listfiles")
local readfile       = getFn("readfile")
local writefile      = getFn("writefile")
local gethui         = getFn("gethui")
local setclipboard   = getFn("setclipboard") or getFn("toclipboard")
local loadstringFn   = getFn("loadstring") or loadstring
local getcustomasset = getFn("getcustomasset") or getFn("getsynasset")

-- Opsional: tempel payload engine RBXM eksternal jika punya.
-- Jika kosong, skrip otomatis fallback ke saveinstance (export) dan GetObjects (import).
local ENGINE_SOURCE = ""

local PREFERRED_OUTPUT_DIR = "ZADataStorage/Copy Map"
local OUTPUT_DIRS = {
	"ZADataStorage/Copy Map",
	"ZADataStorage",
	"Delta/Workspace",
	"delta/workspace",
	"workspace",
	"Workspace",
	"RBXM_Generator",
	"/sdcard/Delta/Workspace",
	"/sdcard/delta/workspace",
}

local function normPath(p)
	p = tostring(p or ""):gsub("\\", "/")
	while p:find("//", 1, true) do p = p:gsub("//", "/") end
	return p
end

local function ensureOutputDir(path)
	path = normPath(path)
	if isfolder then
		local ok, r = pcall(isfolder, path)
		if ok and r == true then return true end
	end
	if makefolder then pcall(makefolder, path) end
	if isfolder then
		local ok, r = pcall(isfolder, path)
		return ok and r == true
	end
	return false
end

local OUTPUT_DIR = ensureOutputDir(PREFERRED_OUTPUT_DIR) and PREFERRED_OUTPUT_DIR or "RBXM_Generator"
ensureOutputDir(OUTPUT_DIR)

-- === 1. SOURCEBRIDGE ===
local SourceBridge = {}
function SourceBridge.store()
	ENV.ScriptStore = ENV.ScriptStore or setmetatable({}, {__mode = "k"})
	return ENV.ScriptStore
end

function SourceBridge.resolveByText(raw, root)
	root = root or game
	local s = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then return nil, "Path kosong." end
	s = s:gsub("^game%.", ""):gsub("^Workspace%.", "Workspace.")
	local cur = root
	for seg in s:gmatch("[^%.]+") do
		if not cur then return nil, "Segment tidak ditemukan: " .. seg end
		cur = cur:FindFirstChild(seg)
	end
	if not cur then return nil, "Instance tidak ditemukan." end
	return cur, nil
end

function SourceBridge.read(scr)
	if not (typeof(scr) == "Instance" and scr:IsA("LuaSourceContainer")) then
		return nil, "NOT_SCRIPT"
	end
	local store = SourceBridge.store()
	if type(store[scr]) == "string" and #store[scr] > 0 then
		return store[scr], "STORE"
	end
	local ok, src = pcall(function() return scr.Source end)
	if ok and type(src) == "string" and #src > 0 then
		return src, "SOURCE"
	end
	return nil, "UNREADABLE"
end

function SourceBridge.capture(scr)
	if not (typeof(scr) == "Instance" and scr:IsA("LuaSourceContainer")) then
		return false, "Target bukan LuaSourceContainer."
	end
	local ok, src = pcall(function() return scr.Source end)
	if not ok or type(src) ~= "string" then
		return false, "Source tidak bisa dibaca."
	end
	SourceBridge.store()[scr] = src
	return true, string.format("Captured %s (%dB)", scr:GetFullName(), #src)
end

function SourceBridge.diagnose(root, maxLines)
	root = root or game
	maxLines = maxLines or 30
	local lines = {}
	local total, readable, stored = 0, 0, 0
	local store = SourceBridge.store()
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			total += 1
			local hasStore = type(store[d]) == "string" and #store[d] > 0
			local ok, src = pcall(function() return d.Source end)
			local hasSrc = ok and type(src) == "string" and #src > 0
			if hasStore then stored += 1 end
			if hasSrc then readable += 1 end
			if #lines < maxLines and (hasSrc or hasStore) then
				lines[#lines + 1] = string.format("[%s%s] %s (%dB)",
					hasSrc and "SRC" or "-",
					hasStore and "+BUF" or "",
					d:GetFullName(),
					hasSrc and #src or (hasStore and #store[d] or 0)
				)
			end
		end
	end
	table.insert(lines, 1, string.format("Root: %s | Total: %d | Readable: %d | Stored: %d",
		root:GetFullName(), total, readable, stored))
	return lines, {total = total, readable = readable, stored = stored}
end

-- === 2. PLACEKIT (EXPORT) ===
local PlaceKit = {}
PlaceKit.CATALOG = {
	{"Workspace", "Map, Terrain, Camera", false},
	{"Lighting", "Cahaya, Sky, Atmosphere", false},
	{"ReplicatedStorage", "Modul dan remote bersama", false},
	{"ServerScriptService", "Script server", true},
	{"ServerStorage", "Penyimpanan server", true},
	{"StarterGui", "GUI awal pemain", false},
	{"StarterPlayer", "StarterPlayerScripts", false},
	{"SoundService", "Suara dan efek audio", false},
}

function PlaceKit.fetchMapName()
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if ok and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
		return info.Name
	end
	return tostring(game.Name or "Place")
end

function PlaceKit.resolveFileName(custom)
	local s = tostring(custom or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then s = PlaceKit.fetchMapName() end
	s = s:gsub('[<>:"/\\|%?%*]', "_")
	return s ~= "" and s or ("Place_" .. tostring(game.PlaceId))
end

function PlaceKit.discoverMirrors(entries)
	local roots = {}
	for _, name in ipairs({"ReplicatedStorage", "Workspace", "StarterGui"}) do
		local ok, svc = pcall(function() return game:FindService(name) end)
		if ok and svc then roots[#roots + 1] = svc end
	end
	for _, e in ipairs(entries) do
		e.mirrors = {}
		for _, r in ipairs(roots) do
			local m = r:FindFirstChild(e.name .. "_Mirror") or r:FindFirstChild("__Mirror_" .. e.name)
			if m then e.mirrors[#e.mirrors + 1] = m end
		end
		e.useMirror = (not e.instance) and (#e.mirrors > 0)
	end
end

function PlaceKit.findServices()
	local list = {}
	for _, def in ipairs(PlaceKit.CATALOG) do
		local ok, svc = pcall(function() return game:FindService(def[1]) end)
		local inst = (ok and typeof(svc) == "Instance") and svc or nil
		if inst or def[3] then
			list[#list + 1] = {
				name = def[1],
				desc = def[2],
				serverSide = def[3],
				instance = inst,
				mirrors = {},
				useMirror = false,
				items = 0,
				scripts = 0,
			}
		end
	end
	PlaceKit.discoverMirrors(list)
	return list
end

function PlaceKit.scanEntry(entry)
	local target = entry.useMirror and entry.mirrors[1] or entry.instance
	local items, scripts = 0, 0
	if target then
		for _, d in ipairs(target:GetDescendants()) do
			items += 1
			if d:IsA("LuaSourceContainer") then scripts += 1 end
		end
	end
	entry.items = items
	entry.scripts = scripts
end

function PlaceKit.cancel()
	ENV.CMR_cancel = true
end

local function loadEngine()
	if type(ENGINE_SOURCE) == "string" and #ENGINE_SOURCE > 32 then
		local fn = loadstringFn and loadstringFn(ENGINE_SOURCE, "IKYY_Engine")
		if type(fn) == "function" then
			local ok, mod = pcall(fn)
			if ok and type(mod) == "table" then return mod end
		end
	end
	return nil
end

function PlaceKit.export(selected, hooks)
	hooks = hooks or {}
	ENV.CMR_cancel = false
	local t0 = os.clock()
	local fname = PlaceKit.resolveFileName(hooks.fileName)
	local outPath = normPath(OUTPUT_DIR .. "/" .. fname .. ".rbxl")
	ensureOutputDir(OUTPUT_DIR)

	if hooks.update then
		hooks.update({fraction = 0.15, title = "Menyiapkan service", stage = "PREP"})
	end

	local engine = loadEngine()
	local extras = {}
	for _, e in ipairs(selected) do
		if ENV.CMR_cancel then
			return false, "Dibatalkan user.", {seconds = os.clock() - t0}
		end
		local target = e.useMirror and e.mirrors[1] or e.instance
		if target then extras[#extras + 1] = target end
	end

	if engine and type(engine.serialize) == "function" then
		if hooks.update then
			hooks.update({fraction = 0.55, title = "Serializing RBXL", stage = "ENGINE"})
		end
		local ok, data = pcall(engine.serialize, extras)
		if ok and type(data) == "string" and #data > 0 and writefile then
			writefile(outPath, data)
			if hooks.update then
				hooks.update({fraction = 1, title = "Selesai", stage = "DONE"})
			end
			return true, outPath, {name = fname .. ".rbxl", services = #extras, bytes = #data, seconds = os.clock() - t0}
		end
	end

	local saveInst = getFn("saveinstance")
	if type(saveInst) == "function" then
		if hooks.update then
			hooks.update({fraction = 0.5, title = "Export via saveinstance", stage = "FALLBACK"})
		end
		local ok, err = pcall(saveInst, {
			mode = "invalid",
			ExtraInstances = extras,
			Binary = true,
			FilePath = outPath,
			ShowStatus = false,
		})
		if hooks.update then
			hooks.update({fraction = 1, title = "Selesai", stage = "DONE"})
		end
		if not ok then
			return false, tostring(err), {seconds = os.clock() - t0}
		end
		return true, outPath, {name = fname .. ".rbxl", services = #extras, bytes = 0, seconds = os.clock() - t0}
	end

	return false, "Engine RBXM kosong & saveinstance tidak tersedia di executor.", {seconds = os.clock() - t0}
end

-- === 3. RBXLIMPORTER ===
local RBXLImporter = {}
RBXLImporter.EXT = {rbxl = true, rbxlx = true, rbxm = true, rbxmx = true}

function RBXLImporter.scanFiles(dirs)
	local out, seen = {}, {}
	if type(listfiles) ~= "function" then return out end
	for _, d in ipairs(dirs or OUTPUT_DIRS) do
		local ok, files = pcall(listfiles, normPath(d))
		if ok and type(files) == "table" then
			for _, p in ipairs(files) do
				local np = normPath(p)
				local ext = np:match("%.([%w]+)$")
				if ext and RBXLImporter.EXT[ext:lower()] and not seen[np] then
					seen[np] = true
					out[#out + 1] = {
						path = np,
						name = np:match("([^/]+)$") or np,
						ext = ext:lower(),
					}
				end
			end
		end
	end
	return out
end

function RBXLImporter.readFile(path)
	if type(readfile) ~= "function" then return nil, "readfile tidak tersedia." end
	local ok, data = pcall(readfile, normPath(path))
	if not ok or type(data) ~= "string" then return nil, tostring(data) end
	return data, nil
end

function RBXLImporter.analyze(data, opts)
	opts = opts or {}
	local isBin = data:sub(1, 8) == "<roblox!"
	local isXml = data:find("<roblox", 1, true) ~= nil
	local comp = "none"
	if isBin then
		if data:find("ZSTD", 1, true) then comp = "zstd"
		elseif data:find("LZ4", 1, true) then comp = "lz4" end
	end
	local scripts, parts = 0, 0
	for _ in data:gmatch("Script") do scripts += 1 end
	for _ in data:gmatch("Part") do parts += 1 end
	return {
		format = isBin and "binary" or (isXml and "xml" or "unknown"),
		compression = comp,
		size = #data,
		total = scripts + parts,
		scripts = math.min(scripts, 9999),
		parts = math.min(parts, 9999),
	}
end

function RBXLImporter.import(data, opts)
	opts = opts or {}
	local t0 = os.clock()
	local target = opts.Target or Workspace
	if opts.OnProgress then opts.OnProgress("PREP", 20, opts.FileName or "") end

	local engine = loadEngine()
	if engine and type(engine.deserialize) == "function" then
		if opts.OnProgress then opts.OnProgress("DESERIALIZE", 60, "") end
		local ok, objs = pcall(engine.deserialize, data)
		if ok and type(objs) == "table" then
			for _, o in ipairs(objs) do
				if typeof(o) == "Instance" then o.Parent = target end
			end
			if opts.OnProgress then opts.OnProgress("DONE", 100, "") end
			return {ok = true, created = #objs, seconds = os.clock() - t0, report = "Engine import: " .. #objs .. " instance."}
		end
	end

	local getObjs = getFn("GetObjects") or function(assetId) return game:GetObjects(assetId) end
	if type(writefile) == "function" and type(getcustomasset) == "function" then
		local tmpPath = normPath(OUTPUT_DIR .. "/_tmp_import.rbxm")
		local wok, werr = pcall(writefile, tmpPath, data)
		if wok then
			local aok, assetId = pcall(getcustomasset, tmpPath)
			if aok and assetId then
				if opts.OnProgress then opts.OnProgress("GETOBJECTS", 75, tostring(assetId)) end
				local gok, objs = pcall(getObjs, assetId)
				if gok and type(objs) == "table" then
					for _, o in ipairs(objs) do
						if typeof(o) == "Instance" then o.Parent = target end
					end
					if opts.OnProgress then opts.OnProgress("DONE", 100, "") end
					return {ok = true, created = #objs, seconds = os.clock() - t0, report = "GetObjects import: " .. #objs .. " instance."}
				end
			end
		else
			return {ok = false, err = tostring(werr)}
		end
	end

	return {ok = false, err = "Import gagal: engine RBXM & getcustomasset/GetObjects tidak tersedia."}
end

-- === 4. UI PANEL (IKYY DARK GLASSMORPHISM) ===
local function getUiParent()
	if gethui then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	local ok, cg = pcall(function() return CoreGui end)
	if ok and cg and pcall(function() return cg:GetChildren() end) then return cg end
	return PlayerGui
end

local UI_NAME = "IKYY_PlaceSuite_AllInOne"
local oldGui = getUiParent():FindFirstChild(UI_NAME)
if oldGui then oldGui:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = UI_NAME
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = getUiParent()

local Theme = {
	bg = Color3.fromRGB(15, 17, 23),
	panel = Color3.fromRGB(22, 25, 34),
	card = Color3.fromRGB(30, 34, 46),
	stroke = Color3.fromRGB(56, 65, 92),
	accent = Color3.fromRGB(99, 102, 241),
	accent2 = Color3.fromRGB(34, 197, 94),
	danger = Color3.fromRGB(239, 68, 68),
	text = Color3.fromRGB(241, 245, 249),
	muted = Color3.fromRGB(148, 163, 184),
}

local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = inst
end

local function stroke(inst, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or Theme.stroke
	s.Thickness = th or 1
	s.Parent = inst
end

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 560, 0, 410)
main.Position = UDim2.new(0.5, -280, 0.5, -205)
main.BackgroundColor3 = Theme.bg
main.BackgroundTransparency = 0.06
main.Active = true
main.Parent = sg
corner(main, 12)
stroke(main, Theme.stroke, 1.2)

local topbar = Instance.new("Frame")
topbar.Size = UDim2.new(1, 0, 0, 42)
topbar.BackgroundColor3 = Theme.panel
topbar.BorderSizePixel = 0
topbar.Parent = main
corner(topbar, 12)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -120, 1, 0)
title.Position = UDim2.new(0, 14, 0, 0)
title.BackgroundTransparency = 1
title.Text = "IKYY SUITE  •  All-in-One Export / Import / Bridge"
title.TextColor3 = Theme.text
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topbar

local function topBtn(txt, xOff, col)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 32, 0, 26)
	b.Position = UDim2.new(1, xOff, 0.5, -13)
	b.BackgroundColor3 = col
	b.Text = txt
	b.TextColor3 = Theme.text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = topbar
	corner(b, 6)
	return b
end

local btnMin = topBtn("—", -74, Theme.card)
local btnClose = topBtn("✕", -38, Theme.danger)

do
	local dragging, dragStart, startPos
	topbar.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true; dragStart = inp.Position; startPos = main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local d = inp.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	topbar.InputEnded:Connect(function() dragging = false end)
end

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -20, 0, 32)
tabBar.Position = UDim2.new(0, 10, 0, 48)
tabBar.BackgroundTransparency = 1
tabBar.Parent = main

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.Parent = tabBar

local body = Instance.new("Frame")
body.Size = UDim2.new(1, -20, 1, -126)
body.Position = UDim2.new(0, 10, 0, 86)
body.BackgroundTransparency = 1
body.Parent = main

local pages, tabBtns = {}, {}
local function makePage(name)
	local p = Instance.new("ScrollingFrame")
	p.Name = name
	p.Size = UDim2.new(1, 0, 1, 0)
	p.BackgroundTransparency = 1
	p.ScrollBarThickness = 4
	p.Visible = false
	p.Parent = body
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 6)
	l.Parent = p
	pages[name] = p

	local tb = Instance.new("TextButton")
	tb.Size = UDim2.new(0, 108, 1, 0)
	tb.BackgroundColor3 = Theme.card
	tb.Text = name
	tb.TextColor3 = Theme.muted
	tb.Font = Enum.Font.GothamSemibold
	tb.TextSize = 12
	tb.Parent = tabBar
	corner(tb, 7)
	stroke(tb, Theme.stroke, 1)
	tabBtns[name] = tb

	tb.MouseButton1Click:Connect(function()
		for k, pg in pairs(pages) do pg.Visible = (k == name) end
		for k, b in pairs(tabBtns) do
			local active = (k == name)
			b.BackgroundColor3 = active and Theme.accent or Theme.card
			b.TextColor3 = active and Theme.text or Theme.muted
		end
	end)
	return p
end

local pExport = makePage("Export Map")
local pImport = makePage("Import RBXL")
local pBridge = makePage("SourceBridge")
local pLog    = makePage("Log")
tabBtns["Export Map"].BackgroundColor3 = Theme.accent
tabBtns["Export Map"].TextColor3 = Theme.text
pExport.Visible = true

local footer = Instance.new("Frame")
footer.Size = UDim2.new(1, -20, 0, 34)
footer.Position = UDim2.new(0, 10, 1, -40)
footer.BackgroundColor3 = Theme.panel
footer.Parent = main
corner(footer, 8)
stroke(footer, Theme.stroke, 1)

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -180, 0, 8)
barBg.Position = UDim2.new(0, 10, 0.5, -4)
barBg.BackgroundColor3 = Theme.card
barBg.Parent = footer
corner(barBg, 4)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Theme.accent2
barFill.Parent = barBg
corner(barFill, 4)

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(0, 162, 1, 0)
statusLbl.Position = UDim2.new(1, -168, 0, 0)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "Ready • " .. OUTPUT_DIR
statusLbl.TextColor3 = Theme.muted
statusLbl.Font = Enum.Font.Code
statusLbl.TextSize = 10
statusLbl.TextTruncate = Enum.TextTruncate.AtEnd
statusLbl.TextXAlignment = Enum.TextXAlignment.Right
statusLbl.Parent = footer

local logBox = Instance.new("TextBox")
logBox.Size = UDim2.new(1, -4, 0, 230)
logBox.BackgroundColor3 = Theme.panel
logBox.TextColor3 = Theme.text
logBox.Font = Enum.Font.Code
logBox.TextSize = 11
logBox.MultiLine = true
logBox.ClearTextOnFocus = false
logBox.TextEditable = false
logBox.TextXAlignment = Enum.TextXAlignment.Left
logBox.TextYAlignment = Enum.TextYAlignment.Top
logBox.Text = ""
logBox.Parent = pLog
corner(logBox, 8)

local function appendLog(msg)
	local stamp = os.date("%H:%M:%S")
	logBox.Text = (logBox.Text == "" and "" or logBox.Text .. "\n") .. "[" .. stamp .. "] " .. tostring(msg)
end

local function setProgress(frac, lbl)
	frac = math.clamp(tonumber(frac) or 0, 0, 1)
	TweenService:Create(barFill, TweenInfo.new(0.12), {Size = UDim2.new(frac, 0, 1, 0)}):Play()
	if lbl then statusLbl.Text = tostring(lbl) end
end

local function makeActionBtn(parent, txt, col, w)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w or 120, 0, 30)
	b.BackgroundColor3 = col or Theme.accent
	b.Text = txt
	b.TextColor3 = Theme.text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = parent
	corner(b, 7)
	return b
end

-- Export Page
do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -4, 0, 34)
	row.BackgroundTransparency = 1
	row.Parent = pExport

	local nameBox = Instance.new("TextBox")
	nameBox.Size = UDim2.new(1, -245, 1, 0)
	nameBox.BackgroundColor3 = Theme.card
	nameBox.PlaceholderText = "Nama file output (kosong = nama map otomatis)"
	nameBox.Text = ""
	nameBox.TextColor3 = Theme.text
	nameBox.PlaceholderColor3 = Theme.muted
	nameBox.Font = Enum.Font.Gotham
	nameBox.TextSize = 11
	nameBox.Parent = row
	corner(nameBox, 7)
	stroke(nameBox, Theme.stroke, 1)

	local bName = makeActionBtn(row, "Fetch Name", Theme.card, 74)
	bName.Position = UDim2.new(1, -239, 0.5, -15)
	local bExport = makeActionBtn(row, "Export RBXL", Theme.accent2, 86)
	bExport.Position = UDim2.new(1, -160, 0.5, -15)
	local bCancel = makeActionBtn(row, "Cancel", Theme.danger, 68)
	bCancel.Position = UDim2.new(1, -68, 0.5, -15)

	local svcHolder = Instance.new("Frame")
	svcHolder.Size = UDim2.new(1, -4, 0, 210)
	svcHolder.BackgroundColor3 = Theme.panel
	svcHolder.Parent = pExport
	corner(svcHolder, 8)
	stroke(svcHolder, Theme.stroke, 1)

	local svcScroll = Instance.new("ScrollingFrame")
	svcScroll.Size = UDim2.new(1, -8, 1, -8)
	svcScroll.Position = UDim2.new(0, 4, 0, 4)
	svcScroll.BackgroundTransparency = 1
	svcScroll.ScrollBarThickness = 3
	svcScroll.Parent = svcHolder
	local sl = Instance.new("UIListLayout")
	sl.Padding = UDim.new(0, 4)
	sl.Parent = svcScroll

	local entries = PlaceKit.findServices()
	local selectedMap = {}

	local function rebuildServices()
		for _, ch in ipairs(svcScroll:GetChildren()) do
			if ch:IsA("Frame") then ch:Destroy() end
		end
		local totalH = 0
		for _, e in ipairs(entries) do
			if selectedMap[e.name] == nil then
				selectedMap[e.name] = (e.name == "Workspace" or e.name == "Lighting" or e.name == "ReplicatedStorage" or e.name == "StarterGui" or e.serverSide)
			end
			local item = Instance.new("Frame")
			item.Size = UDim2.new(1, -4, 0, 28)
			item.BackgroundColor3 = Theme.card
			item.Parent = svcScroll
			corner(item, 6)

			local chk = Instance.new("TextButton")
			chk.Size = UDim2.new(0, 22, 0, 22)
			chk.Position = UDim2.new(0, 4, 0.5, -11)
			chk.BackgroundColor3 = selectedMap[e.name] and Theme.accent2 or Theme.bg
			chk.Text = selectedMap[e.name] and "✓" or ""
			chk.TextColor3 = Theme.text
			chk.Font = Enum.Font.GothamBold
			chk.Parent = item
			corner(chk, 5)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -115, 1, 0)
			lbl.Position = UDim2.new(0, 32, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = e.name .. (e.useMirror and " [Mirror]" or "")
			lbl.TextColor3 = Theme.text
			lbl.Font = Enum.Font.GothamSemibold
			lbl.TextSize = 11
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = item

			local scanB = Instance.new("TextButton")
			scanB.Size = UDim2.new(0, 72, 0, 20)
			scanB.Position = UDim2.new(1, -78, 0.5, -10)
			scanB.BackgroundColor3 = Theme.panel
			scanB.Text = (e.items and e.items > 0) and (e.items .. " obj") or "Scan"
			scanB.TextColor3 = Theme.muted
			scanB.Font = Enum.Font.Code
			scanB.TextSize = 10
			scanB.Parent = item
			corner(scanB, 5)

			chk.MouseButton1Click:Connect(function()
				selectedMap[e.name] = not selectedMap[e.name]
				rebuildServices()
			end)
			scanB.MouseButton1Click:Connect(function()
				scanB.Text = "..."
				task.spawn(function()
					pcall(PlaceKit.scanEntry, e)
					rebuildServices()
				end)
			end)
			totalH += 32
		end
		svcScroll.CanvasSize = UDim2.new(0, 0, 0, totalH)
	end
	rebuildServices()

	bName.MouseButton1Click:Connect(function()
		local n = PlaceKit.fetchMapName()
		nameBox.Text = n
		appendLog("Map Name: " .. n)
	end)

	local exporting = false
	bExport.MouseButton1Click:Connect(function()
		if exporting then return end
		exporting = true
		local picked = {}
		for _, e in ipairs(entries) do
			if selectedMap[e.name] then picked[#picked + 1] = e end
		end
		appendLog("Export " .. #picked .. " service...")
		task.spawn(function()
			local ok, pathOrErr, info = PlaceKit.export(picked, {
				fileName = nameBox.Text,
				update = function(st) setProgress(st.fraction, st.title or st.stage) end,
			})
			exporting = false
			if ok then
				appendLog("EXPORT OK: " .. tostring(pathOrErr) .. string.format(" (%.1fs)", info.seconds or 0))
				setProgress(1, "Export OK")
			else
				appendLog("EXPORT GAGAL: " .. tostring(pathOrErr))
				setProgress(0, "Export gagal")
			end
		end)
	end)

	bCancel.MouseButton1Click:Connect(function()
		PlaceKit.cancel()
		appendLog("Cancel diminta.")
	end)
end

-- Import Page
do
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -4, 0, 32)
	bar.BackgroundTransparency = 1
	bar.Parent = pImport

	local bScan = makeActionBtn(bar, "Scan Files", Theme.accent, 96)
	bScan.Position = UDim2.new(0, 0, 0, 0)
	local bAnalyze = makeActionBtn(bar, "Analyze", Theme.card, 92)
	bAnalyze.Position = UDim2.new(0, 102, 0, 0)
	local bImport = makeActionBtn(bar, "Import Selected", Theme.accent2, 128)
	bImport.Position = UDim2.new(0, 200, 0, 0)

	local fileList = Instance.new("ScrollingFrame")
	fileList.Size = UDim2.new(1, -4, 0, 210)
	fileList.BackgroundColor3 = Theme.panel
	fileList.ScrollBarThickness = 3
	fileList.Parent = pImport
	corner(fileList, 8)
	stroke(fileList, Theme.stroke, 1)
	local fl = Instance.new("UIListLayout")
	fl.Padding = UDim.new(0, 4)
	fl.Parent = fileList

	local scanned, selectedFile = {}, nil
	local function doScan()
		for _, ch in ipairs(fileList:GetChildren()) do
			if ch:IsA("TextButton") then ch:Destroy() end
		end
		scanned = RBXLImporter.scanFiles(OUTPUT_DIRS)
		local y = 0
		for _, f in ipairs(scanned) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -8, 0, 26)
			b.BackgroundColor3 = (selectedFile == f) and Theme.accent or Theme.card
			b.Text = "  [" .. f.ext:upper() .. "] " .. f.name
			b.TextColor3 = Theme.text
			b.Font = Enum.Font.Code
			b.TextSize = 11
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.Parent = fileList
			corner(b, 6)
			b.MouseButton1Click:Connect(function()
				selectedFile = f
				doScan()
			end)
			y += 30
		end
		fileList.CanvasSize = UDim2.new(0, 0, 0, y)
		appendLog("Scan RBXL/RBXM: " .. #scanned .. " file.")
	end

	bScan.MouseButton1Click:Connect(doScan)

	bAnalyze.MouseButton1Click:Connect(function()
		if not selectedFile then appendLog("Pilih file dulu."); return end
		task.spawn(function()
			local data, err = RBXLImporter.readFile(selectedFile.path)
			if not data then appendLog("Baca gagal: " .. tostring(err)); return end
			local info = RBXLImporter.analyze(data, {FileName = selectedFile.name})
			appendLog(string.format("Analyze %s -> fmt=%s comp=%s size=%dB scripts=%d parts=%d",
				selectedFile.name, info.format, info.compression, info.size, info.scripts, info.parts))
		end)
	end)

	bImport.MouseButton1Click:Connect(function()
		if not selectedFile then appendLog("Pilih file dulu."); return end
		task.spawn(function()
			setProgress(0.05, "Reading " .. selectedFile.name)
			local data, err = RBXLImporter.readFile(selectedFile.path)
			if not data then appendLog("Baca gagal: " .. tostring(err)); return end
			local res = RBXLImporter.import(data, {
				FileName = selectedFile.name,
				Target = Workspace,
				OnProgress = function(stage, pct, detail)
					setProgress((pct or 0) / 100, (stage or "") .. " " .. (detail or ""))
				end,
			})
			appendLog(res.ok and ("IMPORT OK: created=" .. tostring(res.created)) or ("IMPORT GAGAL: " .. tostring(res.err)))
			setProgress(res.ok and 1 or 0, res.ok and "Import OK" or "Import gagal")
		end)
	end)
end

-- SourceBridge Page
do
	local pathBox = Instance.new("TextBox")
	pathBox.Size = UDim2.new(1, -4, 0, 30)
	pathBox.BackgroundColor3 = Theme.card
	pathBox.PlaceholderText = "Full path target script (mis. StarterGui.Main.LocalScript)"
	pathBox.TextColor3 = Theme.text
	pathBox.PlaceholderColor3 = Theme.muted
	pathBox.Font = Enum.Font.Code
	pathBox.TextSize = 11
	pathBox.Parent = pBridge
	corner(pathBox, 7)

	local bRow = Instance.new("Frame")
	bRow.Size = UDim2.new(1, -4, 0, 32)
	bRow.BackgroundTransparency = 1
	bRow.Parent = pBridge

	local bDiag = makeActionBtn(bRow, "Diagnose Game", Theme.accent, 130)
	bDiag.Position = UDim2.new(0, 0, 0, 0)
	local bCap = makeActionBtn(bRow, "Capture Editor", Theme.accent2, 130)
	bCap.Position = UDim2.new(0, 136, 0, 0)
	local bCopyLog = makeActionBtn(bRow, "Copy Log", Theme.card, 100)
	bCopyLog.Position = UDim2.new(0, 272, 0, 0)

	bDiag.MouseButton1Click:Connect(function()
		task.spawn(function()
			local root = (pathBox.Text ~= "" and SourceBridge.resolveByText(pathBox.Text, game)) or game
			local lines = SourceBridge.diagnose(root, 25)
			logBox.Text = table.concat(lines, "\n")
			appendLog("Diagnose selesai.")
			tabBtns["Log"].MouseButton1Click:Fire()
		end)
	end)

	bCap.MouseButton1Click:Connect(function()
		local scr, err = SourceBridge.resolveByText(pathBox.Text, game)
		if not scr then appendLog("Target tidak ketemu: " .. tostring(err)); return end
		local ok, msg = SourceBridge.capture(scr)
		appendLog((ok and "CAPTURE OK: " or "CAPTURE GAGAL: ") .. msg)
	end)

	bCopyLog.MouseButton1Click:Connect(function()
		if setclipboard then
			pcall(setclipboard, logBox.Text)
			appendLog("Log disalin ke clipboard.")
		else
			appendLog("Clipboard API tidak tersedia.")
		end
	end)
end

local mini = false
btnMin.MouseButton1Click:Connect(function()
	mini = not mini
	body.Visible = not mini
	footer.Visible = not mini
	main.Size = mini and UDim2.new(0, 560, 0, 42) or UDim2.new(0, 560, 0, 410)
end)
btnClose.MouseButton1Click:Connect(function() sg:Destroy() end)

appendLog("All-in-One Panel siap. Output dir: " .. OUTPUT_DIR)
