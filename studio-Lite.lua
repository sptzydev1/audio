-- ==== SCRIPT IMPOORT by ikyy PAKE INI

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
local VERSION = "v20.0+RBXL-FIX-COPY"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}
_G.IKYY_CONSOLE_LOGS = _G.IKYY_CONSOLE_LOGS or {}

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

local function appendConsoleLog(msg)
    local line = string.format("[%s] %s", os.date("%H:%M:%S"), tostring(msg or ""))
    table.insert(_G.IKYY_CONSOLE_LOGS, line)
    if #_G.IKYY_CONSOLE_LOGS > 200 then
        table.remove(_G.IKYY_CONSOLE_LOGS, 1)
    end
    _G.IKYY_LAST_CONSOLE = line
end

local function copyToClipboard(text)
    local payload = tostring(text or "")
    local fns = {
        setclipboard,
        toclipboard,
        set_clipboard,
        (type(Clipboard) == "table" and Clipboard.set) or nil,
        (type(getgenv) == "function" and type(getgenv().setclipboard) == "function" and getgenv().setclipboard) or nil,
    }
    for _, fn in ipairs(fns) do
        if type(fn) == "function" then
            local ok = pcall(fn, payload)
            if ok then return true end
        end
    end
    return false
end

-- ════════════════════════════════
--   RBXLIMPORTER MODULE (SAFE GUARDED)
-- ════════════════════════════════
local RBXLImporter = (function()
if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
    return {
        unsupported = "Client Roblox ini tidak mendukung library buffer/bit32.",
        analyze = function() return {err = "buffer tidak tersedia"} end,
        import = function() return {ok = false, err = "buffer tidak tersedia"} end,
        scanFiles = function() return {} end,
        readFile = function() return nil end,
        setEnv = function() end,
    }
end

local S = { X = {}, NIL = {} }
S.pace = function() end

local function getEnvFn(name)
    local f = S.X[name]
    if type(f) == "function" then return f end
    local okG, g = pcall(function() return getgenv and getgenv() end)
    if okG and type(g) == "table" and type(g[name]) == "function" then return g[name] end
    if type(_G[name]) == "function" then return _G[name] end
    return nil
end
S.fn = getEnvFn

local storeRef = setmetatable({}, {__mode = "k"})
function S.store()
    local host = (type(S.X.getgenv) == "function" and pcall(S.X.getgenv) and S.X.getgenv()) or _G
    local ok, cur = pcall(rawget, host, "ScriptStore")
    if ok and type(cur) == "table" then storeRef = cur; return cur end
    return storeRef
end

local floor = math.floor
local band, rshift, lshift, rrotate = bit32.band, bit32.rshift, bit32.lshift, bit32.rrotate
local readu8, readu16, readi32, readu32 = buffer.readu8, buffer.readu16, buffer.readi32, buffer.readu32
local readf32, readf64, readstring = buffer.readf32, buffer.readf64, buffer.readstring
local writeu8, wu32 = buffer.writeu8, buffer.writeu32
local bcopy, bfill, bcreate = buffer.copy, buffer.fill, buffer.create

local POW2, MASK = {}, {}
for i = 0, 52 do POW2[i] = 2 ^ i end
for i = 0, 31 do MASK[i] = lshift(1, i) - 1 end
MASK[32] = 4294967295

local function copyMatch(dst, dp, off, ml)
    if off <= 0 or ml <= 0 then return end
    if off >= ml then
        bcopy(dst, dp, dst, dp - off, ml)
    elseif off == 1 then
        bfill(dst, dp, readu8(dst, dp - 1), ml)
    else
        local from, at, left = dp - off, dp, ml
        while left > 0 do
            local n = (left < off) and left or off
            bcopy(dst, at, dst, from, n)
            at += n; left -= n
        end
    end
end

function S.lz4(src, sOff, sLen, dLen, stopAt)
    local cap = (stopAt and stopAt < dLen) and stopAt or dLen
    local dst = bcreate(cap > 0 and cap or 1)
    local sp, sEnd, dp = sOff, sOff + sLen, 0
    while sp < sEnd and dp < cap do
        local token = readu8(src, sp); sp += 1
        local lit = rshift(token, 4)
        if lit == 15 then
            local b
            repeat
                if sp >= sEnd then break end
                b = readu8(src, sp); sp += 1; lit += b
            until b ~= 255
        end
        if lit > 0 then
            local n = math.min(lit, sEnd - sp, cap - dp)
            if n > 0 then bcopy(dst, dp, src, sp, n); sp += n; dp += n end
        end
        if sp + 2 > sEnd or dp >= cap then break end
        local off = readu16(src, sp); sp += 2
        if off == 0 or off > dp then break end
        local ml = band(token, 15)
        if ml == 15 then
            local b
            repeat
                if sp >= sEnd then break end
                b = readu8(src, sp); sp += 1; ml += b
            until b ~= 255
        end
        ml += 4
        local n = math.min(ml, cap - dp)
        copyMatch(dst, dp, off, n)
        dp += n
    end
    return dst
end

local SIG = "<roblox!\137\255\r\n\26\n"
local F32 = bcreate(8)
local function be32(cb, base, n, i)
    if base + 3 * n + i >= buffer.len(cb) then return 0 end
    return ((readu8(cb, base + i) * 256 + readu8(cb, base + n + i)) * 256 + readu8(cb, base + 2 * n + i)) * 256 + readu8(cb, base + 3 * n + i)
end
local function rfloat(cb, base, n, i)
    wu32(F32, 0, rrotate(be32(cb, base, n, i), 1))
    return readf32(F32, 0)
end
local function rint(cb, base, n, i)
    local v = be32(cb, base, n, i)
    local h = rshift(v, 1)
    return (band(v, 1) == 1) and (-h - 1) or h
end

local function readRefsSafe(buf, p, n)
    local arr, acc = {}, 0
    local cap = buffer.len(buf)
    if type(n) ~= "number" or n <= 0 then return arr end
    if p + 4 * n > cap then
        n = math.max(0, floor((cap - p) / 4))
    end
    for i = 0, n - 1 do
        acc += rint(buf, p, n, i)
        arr[i + 1] = acc
        if i % 25000 == 24999 then S.pace() end
    end
    return arr
end

function S.detectFormat(head)
    if string.sub(head, 1, 8) == "<roblox!" then return "binary" end
    if string.find(head, "<roblox", 1, true) then return "xml" end
    return nil
end

function S.binOpen(fb, flen)
    if type(flen) ~= "number" or flen < 32 then error("File terlalu kecil untuk .rbxl", 0) end
    if readstring(fb, 0, 14) ~= SIG then error("Header .rbxl tidak valid", 0) end
    local bin = {
        fb = fb, flen = flen,
        version = readu16(fb, 14),
        classCount = readi32(fb, 16),
        instCount = readi32(fb, 20),
        chunks = {},
        compression = "TANPA",
    }
    local pos = 32
    while pos + 16 <= flen do
        local name = readstring(fb, pos, 4)
        local zpos = string.find(name, "\0", 1, true)
        if zpos then name = string.sub(name, 1, zpos - 1) end
        local comp, unc = readu32(fb, pos + 4), readu32(fb, pos + 8)
        local dataOff = pos + 16
        local dataLen = (comp == 0) and unc or comp
        if dataOff + dataLen > flen then break end
        bin.chunks[#bin.chunks + 1] = { name = name, comp = comp, unc = unc, off = dataOff, len = dataLen }
        if comp ~= 0 and bin.compression == "TANPA" and dataLen >= 4 then
            bin.compression = (readu32(fb, dataOff) == 4247762216) and "ZSTD" or "LZ4"
        end
        pos = dataOff + dataLen
        if name == "END" then break end
    end
    return bin
end

function S.runAnalyze(data, opts)
    local info = { size = #data }
    local ok, err = pcall(function()
        local fmt = S.detectFormat(string.sub(data, 1, 600))
        if not fmt then error("Format tidak dikenali", 0) end
        info.format = fmt
        if fmt == "binary" then
            local bin = S.binOpen(buffer.fromstring(data), #data)
            info.compression = bin.compression
            info.version = bin.version
            info.instCount = bin.instCount
            info.classCount = bin.classCount
        else
            info.compression = "XML"
        end
    end)
    if not ok then info.err = tostring(err) end
    return info
end

local M = { version = "1.1-safe", EXT = { rbxl = true, rbxlx = true }, EXT_MODEL = { rbxm = true, rbxmx = true } }
function M.analyze(data, opts) return S.runAnalyze(data, opts) end
function M.import(data, opts)
    local info = S.runAnalyze(data, opts)
    if info.err then return { ok = false, err = info.err } end
    if info.compression == "ZSTD" then
        return { ok = false, err = "RBXL ZSTD terlalu besar untuk parser Lua murni (gunakan GetObjects/Studio Lite)" }
    end
    return { ok = false, err = "Gunakan jalur GetObjects/customasset untuk file ini" }
end
function M.scanFiles(dirs, maxDepth, extSet)
    maxDepth = maxDepth or 2
    extSet = extSet or { rbxl = true, rbxlx = true, rbxm = true, rbxmx = true }
    local out, seen = {}, {}
    local function visit(dir, depth)
        local lf = getEnvFn("listfiles"); if not lf then return end
        local ok, list = pcall(lf, dir); if not ok or type(list) ~= "table" then return end
        for _, p in ipairs(list) do
            local isf = getEnvFn("isfolder")
            if isf and pcall(isf, p) and isf(p) then
                if depth < maxDepth then visit(p, depth + 1) end
            else
                local ext = string.match(tostring(p), "%.(%w+)$")
                if ext and extSet[string.lower(ext)] and not seen[p] then
                    seen[p] = true
                    out[#out + 1] = { path = p, name = string.match(p, "([^/\\]+)$") or p, ext = string.lower(ext) }
                end
            end
        end
    end
    for _, d in ipairs(dirs) do visit(d, 0) end
    table.sort(out, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    return out
end
function M.readFile(path)
    local rf = getEnvFn("readfile"); if not rf then return nil, "readfile tidak tersedia" end
    local ok, data = pcall(rf, path)
    return (ok and type(data) == "string") and data or nil, (not ok or type(data) ~= "string") and tostring(data) or nil
end
function M.setEnv(t)
    for k, v in pairs(t or {}) do if type(v) == "function" then S.X[k] = v end end
end
return M
end)()

RBXLImporter.setEnv({
    listfiles = listfiles,
    isfolder = isfolder,
    readfile = readfile,
    writefile = writefile,
    delfile = delfile,
    getcustomasset = getcustomasset,
    getsynasset = getsynasset,
    getgenv = getgenv,
    sethiddenproperty = sethiddenproperty,
    gethiddenproperty = gethiddenproperty,
})

-- ════════════════════════════════
--   STUDIO LITE INTEGRATION
-- ════════════════════════════════
local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

local function triggerServerLoad(idStr)
    if not serverFuncs or not idStr or idStr == "" then return end
    local id = tostring(idStr):match("%d+")
    if id then
        pcall(function()
            serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(id))
        end)
    end
end

local SL_CACHE = {}

local function injectStudioLiteUI(scr, sourceMap)
    if not scr or not scr:IsA("LuaSourceContainer") then return end
    local path = scr.ClassName .. ":" .. scr.Name
    local realSource = sourceMap and sourceMap[path]
    if not realSource then pcall(function() realSource = scr.Source end) end

    if type(realSource) == "string" and #realSource > 0 then
        realSource = realSource:gsub(string.char(0) .. "*$", "")
    else
        realSource = "-- [IKYY Importer] Source tidak ditemukan."
    end

    _G.MA_IMPORTER_SOURCES[scr] = realSource
    local UI_TEXT = (#realSource > 150000) and (string.sub(realSource, 1, 150000) .. "\n\n... [TERPOTONG]") or realSource

    local existingTB = scr:FindFirstChild("SL_CodeTextBox")
    if existingTB then
        pcall(function() existingTB.Text = UI_TEXT end)
        return
    end

    if not serverFuncs then return end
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
                for _, c in ipairs(guiF:GetChildren()) do table.insert(SL_CACHE[assetName], c:Clone()) end
                serverFuncs:InvokeServer("ClearAssetFromPlayerGui", assetName)
            end
        end)
    end

    if not SL_CACHE[assetName] then return end
    pcall(function()
        for _, c in ipairs(SL_CACHE[assetName]) do c:Clone().Parent = scr end
        local tb = scr:FindFirstChild("SL_CodeTextBox")
        if tb then tb.Text = UI_TEXT end
    end)
end

local function injectAllScripts(root, sourceMap)
    if not root then return 0 end
    local count = 0
    if root:IsA("LuaSourceContainer") then pcall(injectStudioLiteUI, root, sourceMap); count += 1 end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("LuaSourceContainer") then
            pcall(injectStudioLiteUI, d, sourceMap)
            count += 1
            if count % 25 == 0 then task.wait() end
        end
    end
    return count
end

local function ApplyStudioLiteProperties(obj)
    if not obj then return end
    pcall(function()
        if obj:IsA("BasePart") then obj.Anchored = true end
    end)
    for _, child in ipairs(obj:GetChildren()) do ApplyStudioLiteProperties(child) end
end

local function LoadAssetsToSLServer(obj)
    if not obj then return end
    local function scan(node)
        pcall(function()
            if node:IsA("MeshPart") then
                triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureID)
            elseif node:IsA("Decal") or node:IsA("Texture") then
                triggerServerLoad(node.Texture)
            elseif node:IsA("SpecialMesh") then
                triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureId)
            end
        end)
        for _, child in ipairs(node:GetChildren()) do scan(child) end
    end
    scan(obj)
end

local function insertObjects(objects, sourceMap)
    local count = 0
    for _, obj in ipairs(objects) do
        pcall(function()
            local target = obj:IsA("Service") and ReplicatedStorage or workspace
            obj.Parent = target
            injectAllScripts(obj, sourceMap)
            ApplyStudioLiteProperties(obj)
            LoadAssetsToSLServer(obj)
            count += 1
        end)
    end
    return count
end

local function safeReadFile(p)
    local data = RBXLImporter.readFile(p)
    if data then return data end
    if type(readfile) ~= "function" then return nil end
    local ok, d = pcall(readfile, p)
    return (ok and type(d) == "string") and d or nil
end

local function loadFile(fileInfo)
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then return false, "readfile gagal" end

    local analysis = RBXLImporter.analyze(data, { FileName = fileInfo.name })
    local fmt = (analysis and analysis.format) or fileInfo.ftype or "RBXL"

    if type(getcustomasset) == "function" then
        local ok1, aid = pcall(getcustomasset, fileInfo.path)
        if ok1 and aid then
            local ok2, objs = pcall(function() return game:GetObjects(aid) end)
            if ok2 and type(objs) == "table" and #objs > 0 then
                local n = insertObjects(objs, {})
                return true, string.format("%s: %d object(s) loaded", fmt, n)
            elseif not ok2 then
                return false, "GetObjects gagal (" .. tostring(objs) .. ")"
            end
        end
    end

    local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
    if ok3 and type(o3) == "table" and #o3 > 0 then
        local n = insertObjects(o3, {})
        return true, string.format("%s: %d object(s) loaded", fmt, n)
    end

    local impRes = RBXLImporter.import(data, { FileName = fileInfo.name })
    return false, (impRes and impRes.err) or "RBXL tidak didukung executor"
end

-- ════════════════════════════════
--   FILE SCANNER
-- ════════════════════════════════
local function safeListFiles(p)
    if type(listfiles) ~= "function" then return nil end
    local ok, f = pcall(listfiles, p)
    return (ok and type(f) == "table") and f or nil
end

local function getFileName(p) return tostring(p):match("([^/\\]+)$") or tostring(p) end
local function getFileType(n)
    n = tostring(n):lower()
    if n:match("%.rbxmx?$") then return "RBXM" end
    if n:match("%.rbxlx?$") then return "RBXL" end
    return nil
end

local function looksFolder(p)
    if type(isfolder) == "function" then
        local ok, res = pcall(isfolder, p)
        if ok then return res end
    end
    return not getFileName(p):match("%.[%a%d]+$")
end

local SCAN_PATHS = {
    "workspace", "Delta/workspace", "delta/workspace", "Android/Delta/workspace",
    "/sdcard/Delta/workspace", "/sdcard/Android/Delta/workspace", "ZADataStorage/Copy Map",
    "../workspace", ".", "",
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
            local info = raw and RBXLImporter.analyze(raw, { FileName = name }) or nil
            table.insert(results, {
                name = name, path = path,
                ext = string.match(name:lower(), "%.(%w+)$") or "",
                ftype = ftype,
                compression = info and info.compression or nil,
                folder = folder,
                sizeBytes = raw and #raw or 0,
            })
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

-- ════════════════════════════════
--   GUI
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

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p; return c end
local function stroke(p, col, th)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s
end
local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
    local l = Instance.new("TextLabel"); l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1; l.Text = txt; l.TextColor3 = col or C.txt0; l.TextSize = fs or 10; l.Font = font or Enum.Font.Gotham; l.TextXAlignment = xalign or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 18; l.Parent = parent; return l
end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton"); b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0; b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10; b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent; return b
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); stroke(ToolbarBtn, C.border, 1.2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1); ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 360, 0, 360); Panel.Position = UDim2.new(0.5, -180, 0.5, -180); Panel.BackgroundColor3 = C.bg0; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0); mainCard.BackgroundColor3 = C.bg1; mainCard.BorderSizePixel = 0; mainCard.ZIndex = 16; mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "RBXM / RBXL + RBXLImporter (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1)

local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 28); leftSearchRow.Position = UDim2.new(0, 12, 0, 44); leftSearchRow.BackgroundColor3 = C.bg2; leftSearchRow.BorderSizePixel = 0; leftSearchRow.ZIndex = 17; leftSearchRow.Parent = mainCard
corner(leftSearchRow, 7); stroke(leftSearchRow, C.border, 1.2)

local leftSearchInput = Instance.new("TextBox")
leftSearchInput.Size = UDim2.new(1, -14, 1, 0); leftSearchInput.Position = UDim2.new(0, 7, 0, 0); leftSearchInput.BackgroundTransparency = 1; leftSearchInput.PlaceholderText = "Search files..."; leftSearchInput.PlaceholderColor3 = C.txt3; leftSearchInput.TextColor3 = C.txt0; leftSearchInput.Font = Enum.Font.Gotham; leftSearchInput.TextSize = 10; leftSearchInput.TextXAlignment = Enum.TextXAlignment.Left; leftSearchInput.ClearTextOnFocus = false; leftSearchInput.ZIndex = 18; leftSearchInput.Parent = leftSearchRow

local leftFileScroll = Instance.new("ScrollingFrame")
leftFileScroll.Size = UDim2.new(1, -24, 0, 134); leftFileScroll.Position = UDim2.new(0, 12, 0, 78); leftFileScroll.BackgroundColor3 = C.bg2; leftFileScroll.BorderSizePixel = 0; leftFileScroll.ScrollBarThickness = 3; leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0); leftFileScroll.ZIndex = 17; leftFileScroll.Parent = mainCard
corner(leftFileScroll, 7); stroke(leftFileScroll, C.border, 1.2)

local leftFileLayout = Instance.new("UIListLayout"); leftFileLayout.Padding = UDim.new(0, 5); leftFileLayout.SortOrder = Enum.SortOrder.LayoutOrder; leftFileLayout.Parent = leftFileScroll
local leftFilePad = Instance.new("UIPadding"); leftFilePad.PaddingLeft = UDim.new(0, 6); leftFilePad.PaddingRight = UDim.new(0, 6); leftFilePad.PaddingTop = UDim.new(0, 6); leftFilePad.PaddingBottom = UDim.new(0, 6); leftFilePad.Parent = leftFileScroll
leftFileLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, leftFileLayout.AbsoluteContentSize.Y + 12) end)

local leftEmptyLbl = lbl(leftFileScroll, "Tekan SCAN untuk mencari file", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 10, "Gotham", "Center")

local scanBtn = mkBtn(mainCard, "SCAN", UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 0, 218), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2)

local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 88); progContainer.Position = UDim2.new(0, 12, 0, 260); progContainer.BackgroundColor3 = C.bg2; progContainer.BorderSizePixel = 0; progContainer.ZIndex = 17; progContainer.Parent = mainCard
corner(progContainer, 7); stroke(progContainer, C.border, 1.2)

local progText = lbl(progContainer, "READY — " .. (serverFuncs and "Studio Lite" or "Standalone"), UDim2.new(1, -64, 0, 14), UDim2.new(0, 7, 0, 6), C.txt0, 9, "GothamBold", "Left")

local copyConsoleBtn = mkBtn(progContainer, "COPY", UDim2.new(0, 44, 0, 16), UDim2.new(1, -51, 0, 5), C.bg0, C.txt0, 8)
corner(copyConsoleBtn, 4); stroke(copyConsoleBtn, C.border, 1)

local progBarBg = Instance.new("Frame"); progBarBg.Size = UDim2.new(1, -14, 0, 13); progBarBg.Position = UDim2.new(0, 7, 0, 23); progBarBg.BackgroundColor3 = C.bg3; progBarBg.BorderSizePixel = 0; progBarBg.ZIndex = 17; progBarBg.Parent = progContainer; corner(progBarBg, 5)
local progBarFill = Instance.new("Frame"); progBarFill.Size = UDim2.new(0, 0, 1, 0); progBarFill.BackgroundColor3 = C.bg0; progBarFill.BorderSizePixel = 0; progBarFill.ZIndex = 18; progBarFill.Parent = progBarBg; corner(progBarFill, 4)

local progPercent = lbl(progContainer, "0%", UDim2.new(1, -14, 0, 11), UDim2.new(0, 7, 0, 39), C.txt1, 8, "GothamBold", "Right")
local selectedInfo = lbl(progContainer, "File: Belum dipilih", UDim2.new(1, -14, 0, 13), UDim2.new(0, 7, 0, 51), C.txt1, 8, "Gotham", "Left")

local infoBar = Instance.new("Frame"); infoBar.Size = UDim2.new(1, -14, 0, 14); infoBar.Position = UDim2.new(0, 7, 0, 68); infoBar.BackgroundTransparency = 1; infoBar.ZIndex = 17; infoBar.Parent = progContainer
local filesInfo = lbl(infoBar, "FILES 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 86, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local statusInfo = lbl(infoBar, "LOADED: 0", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.txt1, 8, "Gotham", "Right")

copyConsoleBtn.MouseButton1Click:Connect(function()
    local textToCopy = (#_G.IKYY_CONSOLE_LOGS > 0)
        and table.concat(_G.IKYY_CONSOLE_LOGS, "\n")
        or table.concat({
            progText.Text,
            selectedInfo.Text,
            string.format("%s | %s | %s", filesInfo.Text, mbInfo.Text, statusInfo.Text),
        }, "\n")
    local ok = copyToClipboard(textToCopy)
    copyConsoleBtn.Text = ok and "COPIED" or "NO CLIP"
    copyConsoleBtn.TextColor3 = ok and C.ok or C.warn
    task.delay(1.2, function()
        if copyConsoleBtn and copyConsoleBtn.Parent then
            copyConsoleBtn.Text = "COPY"
            copyConsoleBtn.TextColor3 = C.txt0
        end
    end)
end)

local allFileCards = {}
local function buildFileCard(fileInfo)
    leftEmptyLbl.Visible = false
    local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 36); row.BackgroundColor3 = C.bg3; row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = leftFileScroll; corner(row, 6); stroke(row, C.border, 1)
    table.insert(allFileCards, { fileInfo = fileInfo, row = row })

    local badge = Instance.new("Frame"); badge.Size = UDim2.new(0, 38, 0, 18); badge.Position = UDim2.new(0, 5, 0.5, -9); badge.BackgroundColor3 = C.bg0; badge.BorderSizePixel = 0; badge.ZIndex = 19; badge.Parent = row; corner(badge, 4)
    lbl(badge, fileInfo.ftype, UDim2.new(1, 0, 1, 0), UDim2.new(0, 0, 0, 0), C.txt0, 8, "GothamBold", "Center")
    lbl(row, fileInfo.name, UDim2.new(1, -104, 0, 14), UDim2.new(0, 48, 0, 3), C.txt0, 9, "GothamBold", "Left")
    lbl(row, fileInfo.compression and (fileInfo.compression .. " • " .. fileInfo.path) or fileInfo.path, UDim2.new(1, -104, 0, 11), UDim2.new(0, 48, 0, 19), C.txt2, 7, "Gotham", "Left")

    local selBtn = mkBtn(row, "SELECT", UDim2.new(0, 50, 0, 24), UDim2.new(1, -55, 0.5, -12), C.bg0, C.txt0, 8); corner(selBtn, 5); stroke(selBtn, C.border, 1)
    selBtn.MouseButton1Click:Connect(function()
        if selBtn.Text == "LOADING..." then return end
        selBtn.Text = "LOADING..."
        selectedInfo.Text = "File: " .. fileInfo.name
        appendConsoleLog("Loading: " .. fileInfo.name)
        task.spawn(function()
            local ok, msg = loadFile(fileInfo)
            if ok then
                selBtn.Text = "DONE"; selBtn.TextColor3 = C.ok; totalLoaded += 1
                statusInfo.Text = "LOADED: " .. tostring(totalLoaded)
                progText.Text = msg; progText.TextColor3 = C.ok
            else
                selBtn.Text = "FAIL"; selBtn.TextColor3 = C.warn
                progText.Text = tostring(msg); progText.TextColor3 = C.warn
            end
            appendConsoleLog((ok and "OK: " or "ERR: ") .. tostring(msg))
            task.wait(1.5)
            selBtn.Text = "SELECT"; selBtn.TextColor3 = C.txt0
        end)
    end)
end

local function filterCards(query)
    query = tostring(query or ""):lower():gsub("^%s*", ""):gsub("%s*$", "")
    local anyVisible = false
    for _, entry in ipairs(allFileCards) do
        local vis = (query == "") or (entry.fileInfo.name:lower():find(query, 1, true) ~= nil) or (entry.fileInfo.path:lower():find(query, 1, true) ~= nil)
        entry.row.Visible = vis
        if vis then anyVisible = true end
    end
    leftEmptyLbl.Visible = not anyVisible
end
leftSearchInput:GetPropertyChangedSignal("Text"):Connect(function() filterCards(leftSearchInput.Text) end)

local function setProgress(pct, text, filesCount, totalBytes)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(progBarFill, TweenInfo.new(0.25), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
    progPercent.Text = math.floor(pct * 100) .. "%"
    if text then
        progText.Text = text
        appendConsoleLog(text)
    end
    if filesCount ~= nil then filesInfo.Text = "FILES " .. tostring(filesCount) end
    if totalBytes ~= nil then mbInfo.Text = string.format("MB: %.2f", totalBytes / (1024 * 1024)) end
end

scanBtn.MouseButton1Click:Connect(function()
    if not scanBtn.Active then return end
    scanBtn.Text = "SCANNING..."; scanBtn.Active = false
    for _, c in ipairs(leftFileScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
    allFileCards = {}; totalLoaded = 0; statusInfo.Text = "LOADED: 0"
    appendConsoleLog("SCAN started")
    task.spawn(function()
        local found = scanAll()
        local totalBytes = 0
        for _, f in ipairs(found) do totalBytes += (f.sizeBytes or 0); buildFileCard(f) end
        setProgress(1, #found == 0 and "NO FILES FOUND" or ("DONE — " .. #found .. " FILE(S)"), #found, totalBytes)
        scanBtn.Text = "SCAN"; scanBtn.Active = true
    end)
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
        drag = true; dragStart = i.Position; startPos = Panel.Position
    end
end)
Panel.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
end)

appendConsoleLog("IKYY Importer " .. VERSION .. " loaded")
togglePanel(false)
print("[IKYY Studio] RBXM/RBXL Importer " .. VERSION .. " loaded!")
