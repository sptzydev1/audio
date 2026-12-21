-- ==== IKYY TXT -> SCREENGUI -> SL IMPORTER

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
	or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v20.0-TXT"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}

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
	ok         = Color3.fromRGB(20,  120, 70),
	warn       = Color3.fromRGB(140, 95,  10),
}

local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

-- ════════════════════════════════
--   TXT SCANNER (KHUSUS .TXT)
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
			table.insert(results, {
				name = name,
				path = path,
				sizeBytes = raw and #raw or 0,
			})
		elseif looksFolder(path) then
			scanTxtDeep(path, depth + 1, results, seen)
		end
	end
end

local function scanTxtFiles()
	local results, seen = {}, {}
	for _, p in ipairs(SCAN_PATHS) do
		if safeListFiles(p) then
			scanTxtDeep(p, 0, results, seen)
		end
	end
	table.sort(results, function(a, b) return a.name:lower() < b.name:lower() end)
	return results
end

-- ════════════════════════════════
--   TXT -> SCREENGUI PARSER & BUILDER
-- ════════════════════════════════
local function inferScriptClass(name, code)
	local lowerName = name:lower()
	if lowerName:find("module") or code:match("return%s*{") then
		return "ModuleScript"
	end
	if lowerName:find("local") or code:match("UserInputService") or code:match("LocalPlayer") then
		return "LocalScript"
	end
	return "Script"
end

local function parseTxtEntries(content)
	local entries = {}
	local currentClass, currentName, buf = nil, nil, {}

	local function flush()
		if currentClass and currentName then
			table.insert(entries, {
				className = currentClass,
				name = currentName,
				source = table.concat(buf, "\n"),
			})
		end
		buf = {}
	end

	for line in (content .. "\n"):gmatch("(.-)\r?\n") do
		local tag, itemName = line:match("^%-%-%-%s*([%a]+)%s*:%s*(.-)%s*%-%-%-$")
		if tag then
			flush()
			local t = tag:upper()
			currentClass = (t == "LOCAL" or t == "LOCALSCRIPT") and "LocalScript"
				or (t == "MODULE" or t == "MODULESCRIPT") and "ModuleScript"
				or (t == "SCRIPT") and "Script"
				or (t == "GUI" or t == "SCREENGUI") and "ScreenGui"
				or "LocalScript"
			currentName = itemName ~= "" and itemName or ("Imported_" .. tostring(#entries + 1))
		else
			table.insert(buf, line)
		end
	end
	flush()

	if #entries == 0 then
		table.insert(entries, {
			className = inferScriptClass("ImportedTxt", content),
			name = "ImportedTxt",
			source = content,
		})
	end

	return entries
end

local function buildScreenGuiFromTxt(fileInfo, content)
	local guiName = fileInfo.name:gsub("%.txt$", "")
	local entries = parseTxtEntries(content)

	local gui = Instance.new("ScreenGui")
	gui.Name = guiName ~= "" and guiName or "IKYY_TxtGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local scriptsFolder = Instance.new("Folder")
	scriptsFolder.Name = "DetectedScripts"
	scriptsFolder.Parent = gui

	local scriptCount = 0
	for _, entry in ipairs(entries) do
		if entry.className == "ScreenGui" then
			gui.Name = entry.name
		else
			local inst = Instance.new(entry.className)
			inst.Name = entry.name
			inst.Parent = scriptsFolder
			_G.MA_IMPORTER_SOURCES[inst] = entry.source
			scriptCount += 1
		end
	end

	return gui, scriptCount
end

-- ════════════════════════════════
--   IMPORT KE STUDIO LITE (SL)
-- ════════════════════════════════
local SL_CACHE = {}

local function applySLProperties(root)
	if not root then return end
	for _, desc in ipairs(root:GetDescendants()) do
		pcall(function()
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CastShadow = false
			elseif desc:IsA("MeshPart") then
				desc.Anchored = true
				desc.CastShadow = false
			end
		end)
	end
end

local function injectSLScriptUI(scr)
	if not scr or not scr:IsA("LuaSourceContainer") or not serverFuncs then return end
	local src = _G.MA_IMPORTER_SOURCES[scr] or ""
	if #src > 150000 then
		src = string.sub(src, 1, 150000) .. "\n-- [TERPOTONG]"
	end

	local map = {
		Script = "InsertScriptScript",
		LocalScript = "InsertLocalScriptLocalScript",
		ModuleScript = "InsertModuleScriptModuleScript",
	}
	local assetName = map[scr.ClassName]
	if not assetName then return end

	if not SL_CACHE[assetName] then
		pcall(function()
			serverFuncs:InvokeServer("LoadAssetToPlayerGui", assetName)
			local guiF = LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(assetName, 3)
			if guiF then
				SL_CACHE[assetName] = {}
				for _, c in ipairs(guiF:GetChildren()) do
					table.insert(SL_CACHE[assetName], c:Clone())
				end
				serverFuncs:InvokeServer("ClearAssetFromPlayerGui", assetName)
			end
		end)
	end

	if not SL_CACHE[assetName] then return end
	pcall(function()
		for _, c in ipairs(SL_CACHE[assetName]) do
			c:Clone().Parent = scr
		end
		local tb = scr:FindFirstChild("SL_CodeTextBox")
		if tb then tb.Text = src end
		if scr.ClassName == "ModuleScript" then
			local ro = scr:FindFirstChild("SL_1ReadOnly")
			if ro then
				ro.ContentText = src
				ro.Text = src
			end
		end
	end)
end

local function importGuiToSL(gui)
	applySLProperties(gui)
	local targetFolder = slFolder and slFolder:FindFirstChild("ImportedGuis")
	local dest = targetFolder or LocalPlayer:WaitForChild("PlayerGui")

	local old = dest:FindFirstChild(gui.Name)
	if old then old:Destroy() end
	gui.Parent = dest

	for _, desc in ipairs(gui:GetDescendants()) do
		if desc:IsA("LuaSourceContainer") then
			pcall(injectSLScriptUI, desc)
			task.wait(0.02)
		end
	end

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
	return c
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col or C.border
	s.Thickness = th or 1.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p

	local g = Instance.new("UIGradient")
	g.Name = "IKYYShimmer"
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
	})
	g.Rotation = 120
	g.Parent = s
	return s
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

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7)
stroke(ToolbarBtn, C.border, 1.2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6)
ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3
ActiveDot.BorderSizePixel = 0
ActiveDot.ZIndex = 21
ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 360, 0, 360)
Panel.Position = UDim2.new(0.5, -180, 0.5, -180)
Panel.BackgroundColor3 = C.bg0
Panel.BorderSizePixel = 0
Panel.Visible = false
Panel.ZIndex = 15
Panel.Parent = ScreenGui
corner(Panel, 12)
stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0)
mainCard.BackgroundColor3 = C.bg1
mainCard.BorderSizePixel = 0
mainCard.ZIndex = 16
mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY TXT -> SL", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "TXT -> SCREENGUI -> SL (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -24, 0, 28)
searchBox.Position = UDim2.new(0, 12, 0, 44)
searchBox.BackgroundColor3 = C.bg2
searchBox.Text = ""
searchBox.PlaceholderText = "Cari file .txt..."
searchBox.PlaceholderColor3 = C.txt3
searchBox.TextColor3 = C.txt0
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 10
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.ZIndex = 18
searchBox.Parent = mainCard
corner(searchBox, 7)
stroke(searchBox, C.border, 1.2)

local listScroll = Instance.new("ScrollingFrame")
listScroll.Size = UDim2.new(1, -24, 0, 134)
listScroll.Position = UDim2.new(0, 12, 0, 78)
listScroll.BackgroundColor3 = C.bg2
listScroll.BorderSizePixel = 0
listScroll.ScrollBarThickness = 3
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
listScroll.ZIndex = 17
listScroll.Parent = mainCard
corner(listScroll, 7)
stroke(listScroll, C.border, 1.2)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.Parent = listScroll

local listPad = Instance.new("UIPadding")
listPad.PaddingLeft = UDim.new(0, 6)
listPad.PaddingRight = UDim.new(0, 6)
listPad.PaddingTop = UDim.new(0, 6)
listPad.PaddingBottom = UDim.new(0, 6)
listPad.Parent = listScroll

listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	listScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
end)

local emptyLbl = lbl(listScroll, "Tekan SCAN TXT untuk mencari file .txt", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 10, "Gotham", "Center")

local scanBtn = mkBtn(mainCard, "SCAN TXT", UDim2.new(1, -24, 0, 34), UDim2.new(0, 12, 0, 218), C.btnWhite, C.txt0, 10)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)

local statusBox = Instance.new("Frame")
statusBox.Size = UDim2.new(1, -24, 0, 88)
statusBox.Position = UDim2.new(0, 12, 0, 260)
statusBox.BackgroundColor3 = C.bg2
statusBox.BorderSizePixel = 0
statusBox.ZIndex = 17
statusBox.Parent = mainCard
corner(statusBox, 7)
stroke(statusBox, C.border, 1.2)

local statusLbl = lbl(statusBox, "READY — " .. (serverFuncs and "SL Detected" or "PlayerGui Fallback"), UDim2.new(1, -14, 0, 16), UDim2.new(0, 7, 0, 8), C.txt0, 9, "GothamBold", "Left")
local fileLbl   = lbl(statusBox, "TXT: Belum dipilih", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 28), C.txt1, 8, "Gotham", "Left")
local countLbl  = lbl(statusBox, "FILES: 0 | IMPORTED: 0", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 48), C.txt2, 8, "Gotham", "Left")

local importedCount = 0
local cards = {}

local function rebuildList(files)
	for _, c in ipairs(listScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	cards = {}
	emptyLbl.Visible = (#files == 0)
	countLbl.Text = string.format("FILES: %d | IMPORTED: %d", #files, importedCount)

	for _, f in ipairs(files) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 36)
		row.BackgroundColor3 = C.bg3
		row.BorderSizePixel = 0
		row.ZIndex = 18
		row.Parent = listScroll
		corner(row, 6)
		stroke(row, C.border, 1)

		lbl(row, f.name, UDim2.new(1, -84, 0, 14), UDim2.new(0, 8, 0, 3), C.txt0, 9, "GothamBold", "Left")
		lbl(row, f.path, UDim2.new(1, -84, 0, 12), UDim2.new(0, 8, 0, 19), C.txt2, 7, "Gotham", "Left")

		local runBtn = mkBtn(row, "BUILD+SL", UDim2.new(0, 66, 0, 24), UDim2.new(1, -72, 0.5, -12), C.bg0, C.txt0, 8)
		corner(runBtn, 5)
		stroke(runBtn, C.border, 1)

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

				statusLbl.Text = "Building ScreenGui..."
				local gui, scriptCount = buildScreenGuiFromTxt(f, raw)

				statusLbl.Text = "Importing to SL..."
				local destPath = importGuiToSL(gui)

				importedCount += 1
				countLbl.Text = string.format("FILES: %d | IMPORTED: %d", #files, importedCount)
				statusLbl.Text = string.format("OK (%d scripts) -> %s", scriptCount, destPath)
				statusLbl.TextColor3 = C.ok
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

togglePanel(true)
print("[IKYY Studio] TXT -> ScreenGui -> SL Importer ready!")
