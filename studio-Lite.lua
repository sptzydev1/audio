-- ==== IKYY TXT -> SCREENGUI -> SL IMPORTER (COMPLETE v20.4-RESILIENT-BUNDLE)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui           = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
	or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v20.4-RESILIENT-BUNDLE"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}
_G.MA_IMPORTER_BUNDLES = _G.MA_IMPORTER_BUNDLES or {}

local C = {
	bg0        = Color3.fromRGB(255, 255, 255),
	bg1        = Color3.fromRGB(250, 250, 252),
	bg2        = Color3.fromRGB(244, 244, 247),
	bg3        = Color3.fromRGB(238, 238, 242),
	border     = Color3.fromRGB(215, 215, 222),
	btnWhite   = Color3.fromRGB(242, 242, 246),
	txt0       = Color3.fromRGB(15,  15,  15),
	txt1       = Color3.fromRGB(25,  25,  25),
	txt2       = Color3.fromRGB(55,  55,  55),
	txt3       = Color3.fromRGB(90,  90,  90),
	ok         = Color3.fromRGB(20,  120, 70),
	warn       = Color3.fromRGB(140, 95,  10),
}

local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

-- ════════════════════════════════
--   TXT SCANNER
-- ════════════════════════════════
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

local function looksFolder(p)
	return not getFileName(p):match("%.[%a%d]+$")
end

local SCAN_PATHS = {
	"workspace", "Delta/workspace", "delta/workspace",
	"Android/Delta/workspace", "/sdcard/Delta/workspace",
	"/sdcard/Android/Delta/workspace", "../workspace", ".", "",
}

local function scanTxtDeep(folder, depth, results, seen)
	if depth > 4 or seen[folder] then return end
	seen[folder] = true
	local list = safeListFiles(folder)
	if not list then return end

	for _, path in ipairs(list) do
		local name = getFileName(path)
		if name:lower():match("%.txt$") and not seen[path] then
			seen[path] = true
			local raw = safeReadFile(path)
			table.insert(results, { name = name, path = path, sizeBytes = raw and #raw or 0 })
		elseif looksFolder(path) then
			scanTxtDeep(path, depth + 1, results, seen)
		end
	end
end

local function scanTxtFiles()
	local results, seen = {}, {}
	for _, p in ipairs(SCAN_PATHS) do
		if safeListFiles(p) then scanTxtDeep(p, 0, results, seen) end
	end
	table.sort(results, function(a, b) return a.name:lower() < b.name:lower() end)
	return results
end

-- ════════════════════════════════
--   RESILIENT BUNDLE PARSER & RUNNER
-- ════════════════════════════════
local function isBundledLuauTxt(content)
	return content:find("object%.", 1, false) ~= nil
		or content:find("CenzMusicBoot", 1, true) ~= nil
		or content:find("devirt:", 1, true) ~= nil
		or content:find("fn%d+%s*=", 1, false) ~= nil
end

local function sanitizeBundleSource(rawSource)
	local src = tostring(rawSource or "")
	-- Buang BOM & null bytes yang sering memicu Malformed string
	src = src:gsub("^\239\187\191", ""):gsub("%z", "")
	-- Normalisasi CRLF
	src = src:gsub("\r\n", "\n")
	-- Hapus blok boot gate agar tidak hang
	src = src:gsub("CenzMusicBoot.-InvokeServer%b()%s*", "")
	src = src:gsub("local%s+fn2%s*=.-end%s*", "", 1)
	src = src:gsub("local%s+fn3%s*=.-end%s*", "", 1)
	-- Patch devirt error
	src = src:gsub(
		'error%s*%(%s*["\']devirt:[^"\']*["\']%s*%)',
		'warn("[IKYY-EXEC] devirt branch bypassed")'
	)
	-- Perbaiki string literal terpotong di akhir baris (mis. `..."\n` -> `""\n`)
	local fixedLines = {}
	for line in (src .. "\n"):gmatch("(.-)\n") do
		local quoteCount = select(2, line:gsub('"', ""))
		if quoteCount % 2 == 1 and not line:match("%[%[") then
			line = line .. '"'
		end
		table.insert(fixedLines, line)
	end
	src = table.concat(fixedLines, "\n")

	if src:match("object%.LibraryView%s*=%s*function") and not src:match("end%s*$") then
		src = src .. "\nend"
	end
	return src
end

local function compileWithSandbox(code, chunkName, env)
	local loader = loadstring or load
	local fn, err = loader(code, chunkName)
	if not fn then
		return nil, tostring(err)
	end
	if setfenv then pcall(setfenv, fn, env) end
	local ok, runErr = pcall(fn)
	if not ok then
		return nil, "RUNTIME: " .. tostring(runErr)
	end
	return fn, nil
end

local function executeBundleTxt(fileInfo, content, executeModules)
	local cleaned = sanitizeBundleSource(content)
	local modules = {}
	local registry = {}
	local compileErrors = {}

	local objectProxy = setmetatable({}, {
		__index = function(self, name)
			local slot = {
				register = function(_, fn)
					modules[name] = fn
				end,
			}
			rawset(self, name, slot)
			return slot
		end,
	})

	local baseEnv = (getfenv and getfenv()) or _G
	local env = setmetatable({
		object = objectProxy,
		registry = registry,
		CenzMusicBoot = {
			InvokeServer = function() return true end,
		},
	}, { __index = baseEnv })

	-- 1) Coba compile seluruh bundle dulu
	local _, fullErr = compileWithSandbox(cleaned, "@bundle:" .. fileInfo.name, env)

	-- 2) Jika gagal (mis. ada string rusak di baris tertentu), ekstrak & compile per modul object.<Name>
	local extractedCount = 0
	if fullErr then
		for modName, fnHead, body in cleaned:gmatch("(object%.([%w_]+)%s*=%s*function%s*%b())(.-)(\nend)") do
			extractedCount += 1
			local modCode = "local object = arguments_object or object\n" .. fnHead .. body .. "\nend"
			local _, modErr = compileWithSandbox(modCode, "@mod:" .. modName, env)
			if modErr then
				table.insert(compileErrors, modName .. ": " .. modErr)
			end
		end
	end

	local modCount, modNames = 0, {}
	for k, v in pairs(modules) do
		if type(v) == "function" then
			modCount += 1
			table.insert(modNames, k)
			if executeModules then
				pcall(v, function() end)
			end
		end
	end
	table.sort(modNames)

	local execStatus
	if not fullErr then
		execStatus = executeModules and "EXECUTED" or "LOADED"
	elseif modCount > 0 then
		execStatus = string.format("PARTIAL(%d ok,%d err)", modCount, #compileErrors)
	else
		local shortErr = tostring(fullErr):match("([^\n]+)") or tostring(fullErr)
		execStatus = "COMPILE_ERR: " .. shortErr:sub(1, 48)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = fileInfo.name:gsub("%.txt$", "") .. "_Bundle"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui:SetAttribute("BundleMode", true)
	gui:SetAttribute("ExecStatus", execStatus)
	gui:SetAttribute("ModuleCount", modCount)
	gui:SetAttribute("ExtractedBlocks", extractedCount)
	gui:SetAttribute("CompileErrorCount", #compileErrors)
	gui:SetAttribute("SourceLength", #content)

	_G.MA_IMPORTER_SOURCES[gui] = cleaned
	_G.MA_IMPORTER_BUNDLES[gui.Name] = {
		status = execStatus,
		fullError = fullErr,
		compileErrors = compileErrors,
		modules = modules,
		moduleNames = modNames,
	}

	if #compileErrors > 0 then
		warn("[IKYY-EXEC] Partial errors in " .. fileInfo.name .. ":\n" .. table.concat(compileErrors, "\n"))
	elseif fullErr then
		warn("[IKYY-EXEC] Full compile error in " .. fileInfo.name .. ": " .. tostring(fullErr))
	end

	return gui, modCount, execStatus
end

-- ════════════════════════════════
--   MANUAL TXT TREE PARSER & BUILDER
-- ════════════════════════════════
local KNOWN_UI_CLASSES = {
	ScreenGui = true, Frame = true, TextLabel = true, TextButton = true, TextBox = true,
	ImageLabel = true, ImageButton = true, ScrollingFrame = true, ViewportFrame = true,
	CanvasGroup = true, Folder = true, UICorner = true, UIStroke = true, UIGradient = true,
	UIPadding = true, UIListLayout = true, UIGridLayout = true, UIPageLayout = true,
	UIAspectRatioConstraint = true, UIScale = true, LocalScript = true, ModuleScript = true, Script = true,
}

local PROP_ALIASES = {
	BackgroundColor = "BackgroundColor3",
	BorderColor = "BorderColor3",
	TextColor = "TextColor3",
	ImageColor = "ImageColor3",
	CornerRadius = "CornerRadius",
	Thickness = "Thickness",
	Color = "Color",
	Padding = "Padding",
}

local function trimStr(s)
	return tostring(s or ""):match("^%s*(.-)%s*$")
end

local function decodeValue(raw)
	raw = trimStr(raw):gsub(",$", "")
	if raw == "" then return nil end
	if raw == "true" then return true end
	if raw == "false" then return false end

	local n = tonumber(raw)
	if n ~= nil then return n end

	local q = raw:match("^[\"'](.-)[\"']$")
	if q ~= nil then return q end

	local eName, eItem = raw:match("^Enum%.([%w_]+)%.([%w_]+)$")
	if eName and eItem and Enum[eName] then return Enum[eName][eItem] end

	local a, b, c, d = raw:match("^UDim2%.new%s*%(([^,]+),([^,]+),([^,]+),([^%)]+)%)$")
	if a then
		return UDim2.new(tonumber(trimStr(a)) or 0, tonumber(trimStr(b)) or 0, tonumber(trimStr(c)) or 0, tonumber(trimStr(d)) or 0)
	end

	local fx, fy = raw:match("^UDim2%.fromOffset%s*%(([^,]+),([^%)]+)%)$")
	if fx then return UDim2.fromOffset(tonumber(trimStr(fx)) or 0, tonumber(trimStr(fy)) or 0) end

	local sx, sy = raw:match("^UDim2%.fromScale%s*%(([^,]+),([^%)]+)%)$")
	if sx then return UDim2.fromScale(tonumber(trimStr(sx)) or 0, tonumber(trimStr(sy)) or 0) end

	local us, uo = raw:match("^UDim%.new%s*%(([^,]+),([^%)]+)%)$")
	if us then return UDim.new(tonumber(trimStr(us)) or 0, tonumber(trimStr(uo)) or 0) end

	local vx, vy = raw:match("^Vector2%.new%s*%(([^,]+),([^%)]+)%)$")
	if vx then return Vector2.new(tonumber(trimStr(vx)) or 0, tonumber(trimStr(vy)) or 0) end

	local r, g, bl = raw:match("^Color3%.fromRGB%s*%(([^,]+),([^,]+),([^%)]+)%)$")
	if r then return Color3.fromRGB(tonumber(trimStr(r)) or 255, tonumber(trimStr(g)) or 255, tonumber(trimStr(bl)) or 255) end

	local hex = raw:match("^Color3%.fromHex%s*%([\"']?#?([%x]+)[\"']?%)$")
	if hex then return Color3.fromHex(hex) end

	return raw
end

local function setSafeProp(inst, prop, rawVal)
	if not inst or prop == "Name" or prop == "Parent" then return end
	local name = PROP_ALIASES[prop] or prop
	local val = decodeValue(rawVal)
	if val == nil then return end

	pcall(function()
		if name == "CornerRadius" and inst:IsA("UICorner") and typeof(val) == "UDim" then
			inst.CornerRadius = val
		elseif name == "Padding" and inst:IsA("UIListLayout") and typeof(val) == "UDim" then
			inst.Padding = val
		elseif name == "Padding" and inst:IsA("UIPadding") and typeof(val) == "UDim" then
			inst.PaddingTop, inst.PaddingBottom, inst.PaddingLeft, inst.PaddingRight = val, val, val, val
		else
			inst[name] = val
		end
	end)
end

local function parseManualTxtTree(content)
	local items, indexByKey, current = {}, {}, nil

	local function getOrCreate(key, className, name, parentRef)
		local cls = KNOWN_UI_CLASSES[className] and className or "Frame"
		local item = indexByKey[key]
		if not item then
			item = { key = key, className = cls, name = trimStr(name) ~= "" and trimStr(name) or key, parentRef = parentRef and trimStr(parentRef) or nil, props = {} }
			table.insert(items, item)
			indexByKey[key] = item
		else
			if className and KNOWN_UI_CLASSES[className] then item.className = className end
			if name and trimStr(name) ~= "" then item.name = trimStr(name) end
			if parentRef and trimStr(parentRef) ~= "" then item.parentRef = trimStr(parentRef) end
		end
		current = item
		return item
	end

	for line in (content .. "\n"):gmatch("(.-)\r?\n") do
		local t = trimStr(line)
		if t ~= "" and not t:match("^%-%-%-[^:]") then
			local mCls, mName, mParent = t:match("^%-%-%-%s*([%w_]+)%s*:%s*([^%(%-%r\n]+)%s*%(([^%)]+)%)%s*%-%-%-$")
			if mCls and mName then
				getOrCreate(trimStr(mName), mCls, mName, mParent)
			else
				mCls, mName = t:match("^%-%-%-%s*([%w_]+)%s*:%s*(.-)%s*%-%-%-$")
				if mCls and mName then getOrCreate(trimStr(mName), mCls, mName, nil) end
			end

			local varName, cls = t:match("([%w_]+)%s*=%s*Instance%.new%s*%(%s*[\"']([%w_]+)[\"']%s*%)")
			if varName and cls then getOrCreate(varName, cls, varName, nil) end

			local vKey, prop, val = t:match("^([%w_]+)%.([%w_]+)%s*=%s*(.+)$")
			if vKey and prop and val then
				local target = indexByKey[vKey]
				if target then
					if prop == "Name" then
						local parsed = decodeValue(val)
						if type(parsed) == "string" and parsed ~= "" then target.name = parsed; indexByKey[parsed] = target end
					elseif prop == "Parent" then
						local pVal = trimStr(val):gsub(",$", "")
						target.parentRef = pVal:match("^[\"'](.-)[\"']$") or pVal
					else
						target.props[prop] = val
					end
				end
			elseif current then
				local prop2, val2 = t:match("^([%w_]+)%s*[:=]%s*(.+)$")
				if prop2 and val2 and not prop2:match("^%-%-") then
					if prop2 == "Name" then
						local parsed = decodeValue(val2)
						if type(parsed) == "string" and parsed ~= "" then current.name = parsed; indexByKey[parsed] = current end
					elseif prop2 == "Parent" then
						local pVal = trimStr(val2):gsub(",$", "")
						current.parentRef = pVal:match("^[\"'](.-)[\"']$") or pVal
					else
						current.props[prop2] = val2
					end
				end
			end
		end
	end
	return items
end

local function buildScreenGuiFromTxt(fileInfo, content, executeBundles)
	if isBundledLuauTxt(content) then
		return executeBundleTxt(fileInfo, content, executeBundles)
	end

	local items = parseManualTxtTree(content)
	local gui = Instance.new("ScreenGui")
	gui.Name = fileInfo.name:gsub("%.txt$", "")
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true

	local createdByKey, createdByName = {}, {}
	for i, it in ipairs(items) do
		if it.className == "ScreenGui" then
			gui.Name = it.name
			for p, v in pairs(it.props) do setSafeProp(gui, p, v) end
			createdByKey[it.key], createdByName[it.name] = gui, gui
		else
			local inst = Instance.new(it.className)
			inst.Name = it.name
			if inst:IsA("GuiObject") then inst.Active = true; inst.BorderSizePixel = 0; inst.ZIndex = i end
			for p, v in pairs(it.props) do setSafeProp(inst, p, v) end
			if inst:IsA("LuaSourceContainer") and it.props.Source then
				_G.MA_IMPORTER_SOURCES[inst] = tostring(decodeValue(it.props.Source) or "")
			end
			createdByKey[it.key], createdByName[it.name] = inst, inst
		end
	end

	for _, it in ipairs(items) do
		if it.className ~= "ScreenGui" then
			local inst = createdByKey[it.key]
			if inst then
				local parentInst = gui
				if it.parentRef then
					local leaf = it.parentRef:match("([%w_]+)$") or it.parentRef
					parentInst = createdByKey[it.parentRef] or createdByKey[leaf] or createdByName[it.parentRef] or createdByName[leaf] or gui
				end
				if parentInst == inst then parentInst = gui end
				inst.Parent = parentInst
			end
		end
	end

	gui:SetAttribute("DetectedNodeCount", #items)
	gui:SetAttribute("SourceLength", #content)
	_G.MA_IMPORTER_SOURCES[gui] = content
	return gui, #items, "MANUAL_TREE"
end

-- ════════════════════════════════
--   IMPORT KE STUDIO LITE (SL)
-- ════════════════════════════════
local function applySLProperties(root)
	if not root then return end
	for _, desc in ipairs(root:GetDescendants()) do
		pcall(function()
			if desc:IsA("BasePart") or desc:IsA("MeshPart") then
				desc.Anchored = true
				desc.CastShadow = false
			elseif desc:IsA("GuiObject") then
				desc.Active = true
			end
		end)
	end
end

local function importGuiToSL(gui, hidePreview)
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	if not gui:GetAttribute("BundleMode") then
		gui.Enabled = not hidePreview
	end
	applySLProperties(gui)

	local targetFolder = slFolder and slFolder:FindFirstChild("ImportedGuis")
	local dest = targetFolder or LocalPlayer:WaitForChild("PlayerGui")
	local old = dest:FindFirstChild(gui.Name)
	if old then old:Destroy() end
	gui.Parent = dest
	return dest:GetFullName()
end

-- ════════════════════════════════
--   UI (IKYY MODERN WHITE/GRAY)
-- ════════════════════════════════
for _, name in ipairs({ "IKYY_Importer", "IKYY_TxtImporter" }) do
	local old = CoreDest:FindFirstChild(name)
	if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_TxtImporter"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 7)
	c.Parent = p
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or C.border
	s.Thickness = th or 1.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
	local l = Instance.new("TextLabel")
	l.Size, l.Position = sz, pos
	l.BackgroundTransparency = 1
	l.Text, l.TextColor3, l.TextSize = txt, col or C.txt0, fs or 10
	l.Font = font or Enum.Font.Gotham
	l.TextXAlignment = xalign or Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.ZIndex = 18
	l.Parent = parent
	return l
end

local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
	local b = Instance.new("TextButton")
	b.Size, b.Position = sz, pos
	b.BackgroundColor3, b.BorderSizePixel = bg, 0
	b.Text, b.TextColor3, b.TextSize = txt, tc or C.txt0, fs or 10
	b.Font, b.AutoButtonColor, b.ZIndex = Enum.Font.GothamBold, false, 18
	b.Parent = parent
	return b
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); stroke(ToolbarBtn, C.border, 1.2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size, ActiveDot.Position = UDim2.new(0, 6, 0, 6), UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3, ActiveDot.BorderSizePixel, ActiveDot.ZIndex = C.txt3, 0, 21
ActiveDot.Parent = ToolbarBtn; corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size, Panel.Position = UDim2.new(0, 360, 0, 360), UDim2.new(0.5, -180, 0.5, -180)
Panel.BackgroundColor3, Panel.BorderSizePixel, Panel.Visible, Panel.ZIndex = C.bg0, 0, false, 15
Panel.Parent = ScreenGui; corner(Panel, 12); stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size, mainCard.BackgroundColor3, mainCard.BorderSizePixel, mainCard.ZIndex = UDim2.new(1, 0, 1, 0), C.bg1, 0, 16
mainCard.Parent = Panel; corner(mainCard, 12)

lbl(mainCard, "IKYY TXT -> SL", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "TREE + BUNDLE EXEC (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1)

local searchBox = Instance.new("TextBox")
searchBox.Size, searchBox.Position = UDim2.new(1, -24, 0, 28), UDim2.new(0, 12, 0, 44)
searchBox.BackgroundColor3, searchBox.PlaceholderText = C.bg2, "Cari file .txt..."
searchBox.PlaceholderColor3, searchBox.TextColor3 = C.txt3, C.txt0
searchBox.Font, searchBox.TextSize, searchBox.ClearTextOnFocus, searchBox.ZIndex = Enum.Font.Gotham, 10, false, 18
searchBox.Parent = mainCard; corner(searchBox, 7); stroke(searchBox, C.border, 1.2)

local listScroll = Instance.new("ScrollingFrame")
listScroll.Size, listScroll.Position = UDim2.new(1, -24, 0, 134), UDim2.new(0, 12, 0, 78)
listScroll.BackgroundColor3, listScroll.BorderSizePixel, listScroll.ScrollBarThickness, listScroll.ZIndex = C.bg2, 0, 3, 17
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0); listScroll.Parent = mainCard
corner(listScroll, 7); stroke(listScroll, C.border, 1.2)

local listLayout = Instance.new("UIListLayout"); listLayout.Padding = UDim.new(0, 5); listLayout.Parent = listScroll
local listPad = Instance.new("UIPadding")
listPad.PaddingLeft, listPad.PaddingRight, listPad.PaddingTop, listPad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
listPad.Parent = listScroll
listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	listScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
end)

local emptyLbl = lbl(listScroll, "Tekan SCAN TXT untuk mencari file .txt", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 10, "Gotham", "Center")

local hidePreviewOnImport = false
local executeBundles = true

local scanBtn = mkBtn(mainCard, "SCAN TXT", UDim2.new(0.46, -14, 0, 34), UDim2.new(0, 12, 0, 218), C.btnWhite, C.txt0, 10)
corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2)

local execBtn = mkBtn(mainCard, "EXEC: ON", UDim2.new(0.27, -6, 0, 34), UDim2.new(0.46, 0, 0, 218), C.bg2, C.txt0, 8)
corner(execBtn, 7); stroke(execBtn, C.border, 1.2)
execBtn.MouseButton1Click:Connect(function()
	executeBundles = not executeBundles
	execBtn.Text = executeBundles and "EXEC: ON" or "EXEC: OFF"
end)

local hideBtn = mkBtn(mainCard, "GUI: ON", UDim2.new(0.27, -12, 0, 34), UDim2.new(0.73, 0, 0, 218), C.bg2, C.txt0, 8)
corner(hideBtn, 7); stroke(hideBtn, C.border, 1.2)
hideBtn.MouseButton1Click:Connect(function()
	hidePreviewOnImport = not hidePreviewOnImport
	hideBtn.Text = hidePreviewOnImport and "GUI: OFF" or "GUI: ON"
end)

local statusBox = Instance.new("Frame")
statusBox.Size, statusBox.Position = UDim2.new(1, -24, 0, 88), UDim2.new(0, 12, 0, 260)
statusBox.BackgroundColor3, statusBox.BorderSizePixel, statusBox.ZIndex = C.bg2, 0, 17
statusBox.Parent = mainCard; corner(statusBox, 7); stroke(statusBox, C.border, 1.2)

local statusLbl = lbl(statusBox, "READY — " .. (serverFuncs and "SL Detected" or "PlayerGui Fallback"), UDim2.new(1, -14, 0, 16), UDim2.new(0, 7, 0, 8), C.txt0, 9, "GothamBold", "Left")
local fileLbl   = lbl(statusBox, "TXT: Belum dipilih", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 28), C.txt1, 8, "Gotham", "Left")
local countLbl  = lbl(statusBox, "FILES: 0 | IMPORTED: 0", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 48), C.txt2, 8, "Gotham", "Left")

local importedCount, cards = 0, {}

local function rebuildList(files)
	for _, c in ipairs(listScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	cards = {}
	emptyLbl.Visible = (#files == 0)
	countLbl.Text = string.format("FILES: %d | IMPORTED: %d", #files, importedCount)

	for _, f in ipairs(files) do
		local row = Instance.new("Frame")
		row.Size, row.BackgroundColor3, row.BorderSizePixel, row.ZIndex = UDim2.new(1, 0, 0, 36), C.bg3, 0, 18
		row.Parent = listScroll; corner(row, 6); stroke(row, C.border, 1)

		lbl(row, f.name, UDim2.new(1, -84, 0, 14), UDim2.new(0, 8, 0, 3), C.txt0, 9, "GothamBold", "Left")
		lbl(row, f.path, UDim2.new(1, -84, 0, 12), UDim2.new(0, 8, 0, 19), C.txt2, 7, "Gotham", "Left")

		local runBtn = mkBtn(row, "BUILD+SL", UDim2.new(0, 66, 0, 24), UDim2.new(1, -72, 0.5, -12), C.bg0, C.txt0, 8)
		corner(runBtn, 5); stroke(runBtn, C.border, 1)

		runBtn.MouseButton1Click:Connect(function()
			runBtn.Text = "BUSY..."
			fileLbl.Text = "TXT: " .. f.name
			statusLbl.Text = "Membaca .txt..."
			statusLbl.TextColor3 = C.warn

			task.spawn(function()
				local raw = safeReadFile(f.path)
				if not raw or #raw == 0 then
					statusLbl.Text = "Gagal membaca file .txt"
					statusLbl.TextColor3 = C.warn
					runBtn.Text = "BUILD+SL"
					return
				end

				local gui, count, modeTag = buildScreenGuiFromTxt(f, raw, executeBundles)
				local destPath = importGuiToSL(gui, hidePreviewOnImport)

				importedCount += 1
				countLbl.Text = string.format("FILES: %d | IMPORTED: %d", #files, importedCount)
				statusLbl.Text = string.format("%s (%d) -> %s", modeTag, count, destPath)
				statusLbl.TextColor3 = (tostring(modeTag):find("ERR") and C.warn) or C.ok
				runBtn.Text = "DONE"
				task.wait(1.2)
				runBtn.Text = "BUILD+SL"
			end)
		end)
		table.insert(cards, { file = f, row = row })
	end
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = searchBox.Text:lower()
	local any = false
	for _, item in ipairs(cards) do
		local vis = (q == "") or item.file.name:lower():find(q, 1, true) ~= nil or item.file.path:lower():find(q, 1, true) ~= nil
		item.row.Visible = vis
		if vis then any = true end
	end
	emptyLbl.Visible = not any
end)

scanBtn.MouseButton1Click:Connect(function()
	statusLbl.Text = "Scanning .txt..."
	statusLbl.TextColor3 = C.warn
	task.spawn(function()
		local files = scanTxtFiles()
		rebuildList(files)
		if #files == 0 then
			emptyLbl.Text = "Tidak ada file .txt ditemukan"
			statusLbl.Text = "NO TXT FOUND"
			statusLbl.TextColor3 = C.warn
		else
			statusLbl.Text = "FOUND " .. #files .. " TXT FILE(S)"
			statusLbl.TextColor3 = C.ok
		end
	end)
end)

local panelOpen = false
local function togglePanel(force)
	panelOpen = (force ~= nil) and force or (not panelOpen)
	Panel.Visible = panelOpen
	ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
CloseBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
		drag, dragStart, startPos = true, i.Position, Panel.Position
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

togglePanel(true)
print("[IKYY Studio] TXT -> ScreenGui -> SL Importer " .. VERSION .. " ready!")
