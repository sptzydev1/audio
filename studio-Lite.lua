-- PlaceKit + IKYY UI (No Firebase, Unlimited, Native saveinstance only, by ikyy)
if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ALLOWED_PLACE_ID = 0
if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
    warn("[IKYY PlaceKit] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
    return
end

local Players            = game:GetService("Players")
local Workspace          = game:GetService("Workspace")
local HttpService        = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService   = game:GetService("UserInputService")
local CoreGui            = game:GetService("CoreGui")
local TweenService       = game:GetService("TweenService")

local LP = Players.LocalPlayer
while not LP do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LP = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LP:WaitForChild("PlayerGui")
local VERSION = "r2.1.10-NOFB-NATIVE2"

local ENV = _G
pcall(function()
    if type(getgenv) == "function" then
        local e = getgenv()
        if type(e) == "table" then ENV = e end
    end
end)

local function getFn(name)
    local f
    pcall(function()
        if type(ENV) == "table" then f = rawget(ENV, name) end
    end)
    if type(f) == "function" then return f end
    pcall(function() f = ENV[name] end)
    if type(f) == "function" then return f end
    pcall(function() f = _G[name] end)
    if type(f) == "function" then return f end
    return nil
end

local makefolder = getFn("makefolder")
local isfolder   = getFn("isfolder")
local isfile     = getFn("isfile")
local writefile  = getFn("writefile")
local listfiles  = getFn("listfiles")

local function getExecutorInfo()
    local execName = "unknown"
    for _, idFn in ipairs({ "identifyexecutor", "getexecutorname" }) do
        local fn = getFn(idFn)
        if type(fn) == "function" then
            local ok, n, v = pcall(fn)
            if ok and n then
                execName = tostring(n) .. (v and (" " .. tostring(v)) or "")
                break
            end
        end
    end
    local caps = {
        saveinstance = type(getFn("saveinstance")) == "function",
        writefile    = type(writefile) == "function",
        isfile       = type(isfile) == "function",
        isfolder     = type(isfolder) == "function",
        makefolder   = type(makefolder) == "function",
        listfiles    = type(listfiles) == "function",
    }
    return execName, caps
end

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
    ok         = Color3.fromRGB(20,  120, 70),
    warn       = Color3.fromRGB(140, 95,  10),
}

-- ════════════════════════════════
--   PATH & FILE HELPERS
-- ════════════════════════════════
local PREFERRED_OUTPUT_DIR = "ZADataStorage/Copy Map"
local OUTPUT_DIRS = {
    "Delta/Workspace",
    "delta/workspace",
    "workspace",
    "Workspace",
    "RBXM_Generator",
    "/sdcard/Delta/Workspace",
    "/sdcard/delta/workspace",
    "/sdcard/Android/Delta/Workspace",
}

local function normPath(p)
    p = tostring(p or ""):gsub("\\", "/")
    while p:find("//", 1, true) do p = p:gsub("//", "/") end
    return p
end

local function sanitizeFileName(name)
    local s = tostring(name or "Model")
    s = s:gsub("[<>:\"/\\|%?%*]", "_"):gsub("[%c]", "_"):gsub("%s+$", "")
    if s == "" then s = "Model" end
    if #s > 80 then s = s:sub(1, 80) end
    return s
end

local function tryIsFolder(path)
    if not isfolder then return nil end
    local ok, result = pcall(isfolder, path)
    return ok and result == true or nil
end

local function tryMakeFolder(path)
    if not makefolder then return false end
    return pcall(makefolder, path)
end

local function ensureOutputDir(path)
    path = normPath(path)
    if tryIsFolder(path) == true then return true end
    local current = ""
    for part in path:gmatch("[^/]+") do
        current = (current == "" and path:sub(1, 1) == "/" and "/" or current)
            .. (current == "/" and "" or (current ~= "" and "/" or ""))
            .. part
        if tryIsFolder(current) ~= true then
            pcall(tryMakeFolder, current)
        end
    end
    return tryIsFolder(path) == true
end

local function chooseOutputDir()
    if ensureOutputDir(PREFERRED_OUTPUT_DIR) then return normPath(PREFERRED_OUTPUT_DIR) end
    for _, path in ipairs(OUTPUT_DIRS) do
        if tryIsFolder(path) == true then return normPath(path) end
    end
    for _, path in ipairs(OUTPUT_DIRS) do
        if ensureOutputDir(path) then return normPath(path) end
    end
    return "RBXM_Generator"
end

local OUTPUT_DIR = chooseOutputDir()

local function nextFilePath(baseName, dir, ext)
    ext = ext or ".rbxl"
    local safe = sanitizeFileName(baseName)
    local root = normPath(dir or OUTPUT_DIR)
    local path = root .. "/" .. safe .. ext
    if not isfile then return path end
    local ok, exists = pcall(isfile, path)
    if ok and exists then
        for i = 2, 9999 do
            local candidate = root .. "/" .. safe .. "_" .. i .. ext
            local e = false
            pcall(function() e = isfile(candidate) == true end)
            if not e then return candidate end
        end
    end
    return path
end

-- ════════════════════════════════
--   SOURCE BRIDGE FALLBACK
-- ════════════════════════════════
local SourceBridge = ENV.SourceBridge or {
    isSLInternal = function(inst)
        local ok, r = pcall(function()
            local n = inst.Name
            if type(n) ~= "string" or n:sub(1, 3) ~= "SL_" then return false end
            local p = inst.Parent
            if not p then return false end
            local c = p.ClassName
            return c == "Script" or c == "LocalScript" or c == "ModuleScript"
        end)
        return ok and r == true
    end,
    collectInternalRoots = function(root)
        local list = {}
        if not root then return list end
        local ok, desc = pcall(function() return root:GetDescendants() end)
        if ok then
            for _, d in ipairs(desc) do
                local n = tostring(d.Name)
                if n:sub(1, 3) == "SL_" and d.Parent then
                    local c = d.Parent.ClassName
                    if c == "Script" or c == "LocalScript" or c == "ModuleScript" then
                        list[#list + 1] = d
                    end
                end
            end
        end
        return list
    end,
}

-- Engine bawaan (ENGINE_SOURCE) dinonaktifkan; ekspor langsung memakai saveinstance executor.

-- ════════════════════════════════
--   PLACEKIT CORE
-- ════════════════════════════════
local PlaceKit = {}
PlaceKit.YIELD_SLICE = 0.02
PlaceKit.CATALOG = {
    { "Workspace",           "Map, Terrain, Camera",                             false },
    { "Players",             "Pengaturan Players",                               false },
    { "Lighting",            "Cahaya, Sky, Atmosphere",                          false },
    { "MaterialService",     "Material dan variant",                             false },
    { "ReplicatedFirst",     "Dimuat paling awal",                               false },
    { "ReplicatedStorage",   "Modul dan remote bersama",                         false },
    { "ServerScriptService", "Script server",                                    true },
    { "ServerStorage",       "Penyimpanan server",                               true },
    { "StarterGui",          "GUI awal pemain",                                  false },
    { "StarterPack",         "Tool awal pemain",                                 false },
    { "StarterPlayer",       "StarterPlayerScripts dan StarterCharacterScripts", false },
    { "Teams",               "Tim",                                              false },
    { "SoundService",        "Suara dan efek audio",                             false },
    { "Chat",                "Chat klasik",                                      false },
    { "TextChatService",     "Chat baru",                                        false },
    { "LocalizationService", "Tabel lokalisasi",                                 false },
    { "TestService",         "Pengujian",                                        false },
    { "VoiceChatService",    "Voice chat",                                       false },
}
PlaceKit.INTERNAL_PATTERNS = { "^SL_", "^SLVM", "^StudioLite", "^Studio_Lite" }

local SCRIPT_CLASS = { Script = true, LocalScript = true, ModuleScript = true }
local MIRROR_CLASS = { Folder = true, Model = true, Configuration = true }
local SCAN_SKIP = { CoreGui = true, CorePackages = true, RobloxPluginGuiService = true, PluginGuiService = true }

local function normName(s)
    return (tostring(s):lower():gsub("[^%w]", ""))
end

function PlaceKit.isInternalName(name)
    local n = tostring(name)
    for _, pat in ipairs(PlaceKit.INTERNAL_PATTERNS) do
        if n:find(pat) then return true end
    end
    return false
end

function PlaceKit.findServices()
    local list = {}
    for _, def in ipairs(PlaceKit.CATALOG) do
        local ok, svc = pcall(function() return game:FindService(def[1]) end)
        if not (ok and typeof(svc) == "Instance") then svc = nil end
        if svc or def[3] == true then
            list[#list + 1] = {
                name = def[1], desc = def[2], serverSide = (def[3] == true),
                instance = svc,
                mirrors = {}, useMirror = false, mirrorOff = false, manualInst = nil,
                kids = {}, excluded = {},
                items = nil, scripts = nil,
            }
        end
    end
    return list
end

function PlaceKit.studioLiteContainer(className)
    local key = (className == "ServerScriptService") and "sss" or "ss"
    local function try(tbl)
        if type(tbl) ~= "table" then return nil end
        local okv, v = pcall(function() return tbl[key] end)
        if okv and typeof(v) == "Instance" then
            local oka, alive = pcall(function() return v:IsDescendantOf(game) end)
            if oka and alive then return v end
        end
        return nil
    end
    local okR, renv = pcall(function() return getrenv() end)
    if okR and type(renv) == "table" then
        local c = try(renv._G)
        if c then return c end
    end
    local c2 = try(_G)
    if c2 then return c2 end
    local okK, kids = pcall(function() return game:GetChildren() end)
    if okK then
        for _, ch in ipairs(kids) do
            local okN, hit = pcall(function() return ch.Name == className and ch.ClassName ~= className end)
            if okN and hit then return ch end
        end
    end
    return nil
end

function PlaceKit.discoverMirrors(list)
    local targets = {}
    for _, e in ipairs(list) do
        e.mirrors = {}
        e.useMirror = false
        if e.serverSide then targets[#targets + 1] = { key = normName(e.name), entry = e } end
    end
    if #targets == 0 then return end
    local found = {}
    local function consider(d)
        local key = normName(d.Name)
        for _, t in ipairs(targets) do
            local exact = (key == t.key)
            if exact or key:find(t.key, 1, true) then
                local e = t.entry
                local inside = false
                if e.instance then
                    local okI, r = pcall(function() return d:IsDescendantOf(e.instance) end)
                    inside = okI and r == true
                end
                if not inside then
                    local arr = found[e]
                    if not arr then arr = {}; found[e] = arr end
                    arr[#arr + 1] = { inst = d, exact = exact }
                end
            end
        end
    end
    local steps = 0
    local okR, roots = pcall(function() return game:GetChildren() end)
    if okR then
        for _, root in ipairs(roots) do
            if not SCAN_SKIP[root.ClassName] then
                local okD, desc = pcall(function() return root:GetDescendants() end)
                if okD then
                    for i = 1, #desc do
                        local d = desc[i]
                        if MIRROR_CLASS[d.ClassName] then consider(d) end
                        steps += 1
                        if steps % 4000 == 0 then task.wait() end
                    end
                end
            end
        end
    end
    local nilFn = getFn("getnilinstances")
    if nilFn then
        local okN, nils = pcall(nilFn)
        if okN and type(nils) == "table" then
            for i = 1, math.min(#nils, 30000) do
                local d = nils[i]
                if typeof(d) == "Instance" and MIRROR_CLASS[d.ClassName] then consider(d) end
                if i % 4000 == 0 then task.wait() end
            end
        end
    end
    for _, t in ipairs(targets) do
        local e = t.entry
        local okS, cont = pcall(PlaceKit.studioLiteContainer, e.name)
        if okS and cont then
            local inside = false
            if e.instance then
                local okI, r = pcall(function() return cont:IsDescendantOf(e.instance) end)
                inside = okI and r == true
            end
            if not inside then
                local arr = found[e]
                if not arr then arr = {}; found[e] = arr end
                local dup = false
                for _, x in ipairs(arr) do
                    if x.inst == cont then x.exact = true; dup = true; break end
                end
                if not dup then arr[#arr + 1] = { inst = cont, exact = true } end
            end
        end
    end
    for _, t in ipairs(targets) do
        local e = t.entry
        local arr = found[e] or {}
        for _, c in ipairs(arr) do
            local okC, desc = pcall(function() return c.inst:GetDescendants() end)
            c.count = (okC and type(desc) == "table") and #desc or 0
            c.path = c.inst:GetFullName()
        end
        table.sort(arr, function(a, b)
            if a.exact ~= b.exact then return a.exact end
            return a.count > b.count
        end)
        local kept = {}
        for _, c in ipairs(arr) do
            if c.count > 0 then
                local nested = false
                for _, k in ipairs(kept) do
                    local okI, r = pcall(function() return c.inst:IsDescendantOf(k.inst) end)
                    if okI and r == true then nested = true; break end
                end
                if not nested then kept[#kept + 1] = c end
            end
        end
        e.mirrors = kept
        e.useMirror = (#kept > 0) and (not e.mirrorOff)
        if e.manualInst and not e.mirrorOff then
            PlaceKit.setManual(e, e.manualInst)
        end
    end
end

function PlaceKit.setManual(e, inst)
    local okC, desc = pcall(function() return inst:GetDescendants() end)
    local count = (okC and type(desc) == "table") and #desc or 0
    e.manualInst = inst
    e.mirrorOff = false
    local kept = { { inst = inst, exact = true, count = count, path = inst:GetFullName(), manual = true } }
    for _, c in ipairs(e.mirrors) do
        if not c.manual and c.inst ~= inst then kept[#kept + 1] = c end
    end
    e.mirrors = kept
    e.useMirror = true
end

function PlaceKit.recount(e)
    local items, scripts = 0, 0
    for _, k in ipairs(e.kids) do
        if e.excluded[k.inst] ~= true then
            items += k.n
            scripts += k.scripts
        end
    end
    e.items, e.scripts = items, scripts
end

function PlaceKit.scanEntry(e)
    local kids = {}
    local budget = 0
    local function addFrom(container, fromMirror)
        local okC, children = pcall(function() return container:GetChildren() end)
        if not okC or type(children) ~= "table" then return end
        for _, k in ipairs(children) do
            local n, sc = 1, 0
            local okD, desc = pcall(function() return k:GetDescendants() end)
            if okD and type(desc) == "table" then
                n += #desc
                for i = 1, #desc do
                    local d = desc[i]
                    if SCRIPT_CLASS[d.ClassName] and not SourceBridge.isSLInternal(d) then sc += 1 end
                end
                budget += #desc
            end
            if SCRIPT_CLASS[k.ClassName] and not SourceBridge.isSLInternal(k) then sc += 1 end
            kids[#kids + 1] = { inst = k, name = k.Name, class = k.ClassName, n = n, scripts = sc, mirror = fromMirror }
            budget += 1
            if budget >= 3000 then budget = 0; task.wait() end
        end
    end
    if e.instance then addFrom(e.instance, false) end
    if e.useMirror then
        for _, m in ipairs(e.mirrors) do addFrom(m.inst, true) end
    end
    for _, k in ipairs(kids) do
        if e.excluded[k.inst] == nil then
            local isChar = false
            if e.name == "Workspace" and k.class == "Model" then
                local okP, pl = pcall(function() return Players:GetPlayerFromCharacter(k.inst) end)
                isChar = (okP and pl ~= nil)
            end
            e.excluded[k.inst] = isChar or (k.class == "Player") or PlaceKit.isInternalName(k.name)
        end
    end
    e.kids = kids
    PlaceKit.recount(e)
end

function PlaceKit.buildIgnore(list)
    local ignore, seen = {}, {}
    local function add(inst)
        if inst and not seen[inst] then seen[inst] = true; ignore[#ignore + 1] = inst end
    end
    for _, entry in ipairs(list) do
        if entry.instance then
            for _, inst in ipairs(SourceBridge.collectInternalRoots(entry.instance)) do add(inst) end
        end
        if entry.useMirror then
            for _, m in ipairs(entry.mirrors) do
                for _, inst in ipairs(SourceBridge.collectInternalRoots(m.inst)) do add(inst) end
            end
        end
        for inst, ex in pairs(entry.excluded) do
            if ex == true then add(inst) end
        end
    end
    pcall(function()
        for _, child in ipairs(Workspace:GetChildren()) do
            local n = tostring(child.Name):lower()
            if n == "rbxmworkspacegenerator" or n:find("flycamera", 1, true) then add(child) end
        end
    end)
    return ignore
end

PlaceKit.mapName = nil
PlaceKit.mapSource = nil
local GENERIC_MAP_NAMES = {
    ["ugc"] = true, ["game"] = true, ["place"] = true, ["baseplate"] = true,
    ["untitled game"] = true, ["untitled"] = true, ["unnamed"] = true, ["roblox"] = true,
}

function PlaceKit.cleanName(text)
    local s = tostring(text or "")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    local lower = s:lower()
    if lower:sub(-6) == ".rbxlx" then s = s:sub(1, -7)
    elseif lower:sub(-5) == ".rbxl" then s = s:sub(1, -6) end
    s = s:gsub('[<>:"/\\|%?%*]', "_"):gsub("%c", "_")
    s = s:gsub("^[%s%.]+", ""):gsub("[%s%.]+$", "")
    local okLen, len = pcall(utf8.len, s)
    if okLen and len and len > 80 then
        local okOff, off = pcall(utf8.offset, s, 81)
        if okOff and off then s = s:sub(1, off - 1) end
    elseif not okLen or not len then
        if #s > 80 then s = s:sub(1, 80) end
    end
    return s:gsub("[%s%.]+$", "")
end

function PlaceKit.fetchMapName()
    local cands = {}
    local function add(src, n)
        if type(n) ~= "string" then return end
        local clean = PlaceKit.cleanName(n)
        if clean ~= "" then cands[#cands + 1] = { name = n, clean = clean, src = src } end
    end
    local universeId = tonumber(game.GameId) or 0
    if universeId > 0 then
        local req = getFn("request") or getFn("http_request")
        if not req then
            pcall(function() if syn and type(syn.request) == "function" then req = syn.request end end)
        end
        if req then
            for _, host in ipairs({ "https://games.roblox.com", "https://games.roproxy.com" }) do
                local got = false
                pcall(function()
                    local res = req({ Url = host .. "/v1/games?universeIds=" .. tostring(universeId), Method = "GET" })
                    if type(res) == "table" and type(res.Body) == "string" and (res.StatusCode == nil or res.StatusCode == 200) then
                        local data = HttpService:JSONDecode(res.Body)
                        local first = type(data) == "table" and type(data.data) == "table" and data.data[1]
                        if type(first) == "table" and type(first.name) == "string" and first.name ~= "" then
                            add("experience", first.name); got = true
                        end
                    end
                end)
                if got then break end
            end
        end
    end
    pcall(function()
        local info = MarketplaceService:GetProductInfo(game.PlaceId)
        if type(info) == "table" then add("place", info.Name) end
    end)
    pcall(function() add("game", game.Name) end)
    local pick
    for _, c in ipairs(cands) do
        if not GENERIC_MAP_NAMES[string.lower(c.clean)] then pick = c; break end
    end
    pick = pick or cands[1]
    PlaceKit.mapName = pick and pick.name or "Place"
    PlaceKit.mapSource = pick and pick.src or "bawaan"
    return PlaceKit.mapName
end

function PlaceKit.getMapName()
    return PlaceKit.mapName or PlaceKit.fetchMapName()
end

function PlaceKit.resolveFileName(custom)
    local s = PlaceKit.cleanName(custom)
    if s == "" then s = PlaceKit.cleanName(PlaceKit.getMapName()) end
    if s == "" then s = "Place" end
    return s
end

function PlaceKit.writeDiagnostics(dir, failures)
    local execName, caps = getExecutorInfo()
    local lines = { "COPY MAP BY RIZA r2.1.10 - DIAGNOSTIK EXPORT (NATIVE ONLY)" }
    pcall(function() lines[#lines + 1] = "waktu: " .. os.date("%Y-%m-%d %H:%M:%S") end)
    lines[#lines + 1] = "embedded_engine: disabled"
    lines[#lines + 1] = "executor: " .. execName
    lines[#lines + 1] = string.format(
        "caps: saveinstance=%s writefile=%s isfile=%s isfolder=%s makefolder=%s listfiles=%s",
        tostring(caps.saveinstance), tostring(caps.writefile), tostring(caps.isfile),
        tostring(caps.isfolder), tostring(caps.makefolder), tostring(caps.listfiles)
    )
    pcall(function() lines[#lines + 1] = "roblox: " .. tostring(version()) end)
    pcall(function()
        lines[#lines + 1] = "perangkat: touch=" .. tostring(UserInputService.TouchEnabled) .. " keyboard=" .. tostring(UserInputService.KeyboardEnabled)
    end)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "percobaan export:"
    for i, f in ipairs(failures) do
        lines[#lines + 1] = i .. ". [" .. tostring(f.tag) .. "] " .. tostring(f.msg):sub(1, 1500)
    end
    local logPath = (dir or "ZADataStorage") .. "/diagnostik.txt"
    if writefile and pcall(writefile, logPath, table.concat(lines, "\n")) then return logPath end
    return nil
end

function PlaceKit.export(selected, hooks)
    hooks = hooks or {}
    local function isVirtual(e)
        return e.useMirror == true and type(e.mirrors) == "table" and #e.mirrors > 0
    end
    local processing = {}
    for _, e in ipairs(selected) do
        if e.instance and not isVirtual(e) then processing[#processing + 1] = e end
    end
    for _, e in ipairs(selected) do
        if isVirtual(e) then processing[#processing + 1] = e end
    end
    local count = #processing
    if count == 0 then return false, "tidak ada service dipilih", {} end

    local S = {
        fraction = 0.15, stage = "write", title = "Menyiapkan export (saveinstance)", detail = "",
        row = nil, rowState = nil, rowFraction = 0,
        items = 0, scripts = 0, services = count, bytes = 0,
    }
    local function push(force)
        if type(hooks.update) == "function" then pcall(hooks.update, S) end
    end
    push(true)

    local dir = PREFERRED_OUTPUT_DIR
    if not ensureOutputDir(dir) then dir = OUTPUT_DIR end
    local baseName = PlaceKit.resolveFileName(hooks.fileName)
    local safeBase = sanitizeFileName(baseName)
    local path = nextFilePath(baseName, dir, ".rbxl")

    local instances, virtualSpecs = {}, {}
    for _, entry in ipairs(processing) do
        if isVirtual(entry) then
            local children = {}
            for _, k in ipairs(entry.kids) do
                if entry.excluded[k.inst] ~= true then children[#children + 1] = k.inst end
            end
            virtualSpecs[#virtualSpecs + 1] = { Name = entry.name, ClassName = entry.name, Children = children }
        else
            instances[#instances + 1] = entry.instance
        end
    end

    local ignore = PlaceKit.buildIgnore(processing)
    local options = {
        mode = "invalid", ExtraInstances = instances, VirtualRoots = virtualSpecs,
        IsModel = false, Binary = true, XML = false,
        FilePath = path, FileName = safeBase, IgnoreList = ignore,
        YieldSlice = PlaceKit.YIELD_SLICE, AvoidFileOverwrite = false,
        IgnoreDefaultProperties = true, IgnoreNotArchivable = false, NilInstances = false,
        SavePlayers = false, SavePlayerCharacters = false, RemovePlayerCharacters = true,
        ShowStatus = true, ReadMe = false, Decompile = false,
    }

    local started = os.clock()
    local finalPath = nil
    local failures = {}
    local function note(tag, msg)
        failures[#failures + 1] = { tag = tag, msg = tostring(msg or "gagal"), short = tostring(msg or "gagal"):match("^[^\n]*") or "gagal" }
    end
    local function fileExists(p)
        if type(isfile) ~= "function" then return false end
        local e = false; pcall(function() e = (isfile(p) == true) end); return e
    end

    local function snapshotRbxl()
        local snap = {}
        if type(listfiles) ~= "function" then return snap end
        local roots = { "", "workspace", "Workspace", "Delta/Workspace", "delta/workspace", dir, OUTPUT_DIR }
        for _, r in ipairs(roots) do
            local okL, files = pcall(listfiles, r)
            if okL and type(files) == "table" then
                for _, f in ipairs(files) do
                    local s = normPath(f)
                    if s:lower():match("%.rbxlx?$") then
                        snap[s] = true
                    end
                end
            end
        end
        return snap
    end
    local beforeSnap = snapshotRbxl()

    local function locateOutput(result)
        local cand = {}
        if type(result) == "string" and result ~= "" then
            cand[#cand + 1] = result
            cand[#cand + 1] = result .. ".rbxl"
        end
        local roots = { dir, OUTPUT_DIR, "workspace", "Workspace", "Delta/Workspace", "delta/workspace", "" }
        local exts = { ".rbxl", ".rbxlx" }
        for _, r in ipairs(roots) do
            for _, ext in ipairs(exts) do
                if r == "" then
                    cand[#cand + 1] = safeBase .. ext
                else
                    cand[#cand + 1] = normPath(r) .. "/" .. safeBase .. ext
                end
            end
        end
        cand[#cand + 1] = path
        cand[#cand + 1] = path .. ".rbxl"
        for _, p in ipairs(cand) do
            if fileExists(p) then return p end
        end
        if type(listfiles) == "function" then
            local afterSnap = snapshotRbxl()
            for p in pairs(afterSnap) do
                if not beforeSnap[p] then return p end
            end
        end
        return nil
    end

    local native = getFn("saveinstance")
    if type(native) ~= "function" then
        note("saveinstance executor", "executor ini tidak punya saveinstance (engine bawaan nonaktif)")
        local okLog, logPath = pcall(PlaceKit.writeDiagnostics, dir, failures)
        return false, "[saveinstance executor] tidak tersedia", { log = okLog and logPath or nil }
    end

    S.stage, S.title, S.detail, S.fraction = "write", "Menyalin map (saveinstance)", "Menjalankan executor...", 0.65
    push(true)

    local ok, result = pcall(native, options)
    if not ok then
        local err1 = tostring(result)
        ok, result = pcall(native, {
            FilePath = path,
            FileName = safeBase,
            IgnoreList = ignore,
            ShowStatus = true,
            SavePlayers = false,
            RemovePlayerCharacters = true,
        })
        if not ok then
            local err2 = tostring(result)
            ok, result = pcall(native)
            if not ok then
                note("saveinstance executor", err1 .. " | fallback: " .. err2 .. " | noarg: " .. tostring(result))
            end
        end
    end

    if ok then
        finalPath = locateOutput(result)
        if not finalPath then
            note("saveinstance executor", "saveinstance selesai tetapi file tidak muncul (result=" .. tostring(result) .. ", target=" .. tostring(path) .. ")")
        end
    end

    if not finalPath then
        local okLog, logPath = pcall(PlaceKit.writeDiagnostics, dir, failures)
        local first = failures[1]
        local msg = first and ("[" .. tostring(first.tag) .. "] " .. first.short) or "export gagal"
        return false, msg, { log = okLog and logPath or nil }
    end

    S.fraction, S.stage, S.title, S.detail = 1, "done", "Selesai", ""
    push(true)
    return true, finalPath, {
        name = tostring(finalPath):match("[^/\\]+$") or tostring(finalPath),
        services = count, items = S.items, scripts = S.scripts,
        bytes = S.bytes, seconds = os.clock() - started, engine = "saveinstance executor",
    }
end

-- ════════════════════════════════
--   IKYY UI (360x360)
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_PlaceKit" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_PlaceKit"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p; return c
end
local function glow(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.borderGlow; s.Thickness = (th or 1) + 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Transparency = 0.35; s.Parent = p; return s
end
local function stroke(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
    local g = Instance.new("UIGradient")
    g.Name = "IKYYShimmer"
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(245, 245, 250)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.6, Color3.fromRGB(245, 245, 250)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
    })
    g.Rotation = 120; g.Parent = s
    task.spawn(function()
        g.Offset = Vector2.new(-1, 0)
        TweenService:Create(g, TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Offset = Vector2.new(1, 0) }):Play()
    end)
    return s
end
local function shimmerBtn(btn)
    local g = Instance.new("UIGradient")
    g.Name = "IKYYBtnShimmer"
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,    Color3.fromRGB(236, 236, 242)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(246, 246, 250)),
        ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(246, 246, 250)),
        ColorSequenceKeypoint.new(1,    Color3.fromRGB(236, 236, 242)),
    })
    g.Rotation = 45; g.Parent = btn
    task.spawn(function()
        g.Offset = Vector2.new(-1.2, 0)
        TweenService:Create(g, TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Offset = Vector2.new(1.2, 0) }):Play()
    end)
    return g
end
local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
    local l = Instance.new("TextLabel")
    l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1
    l.Text = txt; l.TextColor3 = col or C.txt0; l.TextSize = fs or 10
    l.Font = font or Enum.Font.Gotham; l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 18; l.Parent = parent; return l
end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton")
    b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10
    b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent; return b
end
local function addHover(btn, n, h)
    btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play() end)
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); glow(ToolbarBtn, C.borderGlow, 0.5); stroke(ToolbarBtn, C.border, 1.2); addHover(ToolbarBtn, C.bg0, C.bg2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 360, 0, 360)
Panel.Position = UDim2.new(0.5, -180, 0.5, -180)
Panel.BackgroundColor3 = C.bg0; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); glow(Panel, C.borderGlow, 1); stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0); mainCard.BackgroundColor3 = C.bg1; mainCard.BorderSizePixel = 0; mainCard.ZIndex = 16; mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY PLACEKIT", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "NO FIREBASE (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1); addHover(CloseBtn, C.bg2, C.bg4)

local nameRow = Instance.new("Frame")
nameRow.Size = UDim2.new(1, -24, 0, 28); nameRow.Position = UDim2.new(0, 12, 0, 44)
nameRow.BackgroundColor3 = C.bg2; nameRow.BorderSizePixel = 0; nameRow.ZIndex = 17; nameRow.Parent = mainCard
corner(nameRow, 7); stroke(nameRow, C.border, 1.2)

local fileNameInput = Instance.new("TextBox")
fileNameInput.Size = UDim2.new(1, -14, 1, 0); fileNameInput.Position = UDim2.new(0, 7, 0, 0)
fileNameInput.BackgroundTransparency = 1; fileNameInput.Text = ""
fileNameInput.PlaceholderText = "Nama file .rbxl (kosong = otomatis)..."
fileNameInput.PlaceholderColor3 = C.txt3; fileNameInput.TextColor3 = C.txt0
fileNameInput.Font = Enum.Font.Gotham; fileNameInput.TextSize = 10
fileNameInput.TextXAlignment = Enum.TextXAlignment.Left; fileNameInput.ClearTextOnFocus = false
fileNameInput.ZIndex = 18; fileNameInput.Parent = nameRow

local svcScroll = Instance.new("ScrollingFrame")
svcScroll.Size = UDim2.new(1, -24, 0, 134); svcScroll.Position = UDim2.new(0, 12, 0, 78)
svcScroll.BackgroundColor3 = C.bg2; svcScroll.BorderSizePixel = 0; svcScroll.ScrollBarThickness = 3
svcScroll.ScrollBarImageColor3 = C.borderHi; svcScroll.CanvasSize = UDim2.new(0, 0, 0, 0); svcScroll.ZIndex = 17; svcScroll.Parent = mainCard
corner(svcScroll, 7); stroke(svcScroll, C.border, 1.2)

local svcLayout = Instance.new("UIListLayout")
svcLayout.Padding = UDim.new(0, 5); svcLayout.SortOrder = Enum.SortOrder.LayoutOrder; svcLayout.Parent = svcScroll

local svcPad = Instance.new("UIPadding")
svcPad.PaddingLeft = UDim.new(0, 6); svcPad.PaddingRight = UDim.new(0, 6)
svcPad.PaddingTop = UDim.new(0, 6); svcPad.PaddingBottom = UDim.new(0, 6); svcPad.Parent = svcScroll

svcLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    svcScroll.CanvasSize = UDim2.new(0, 0, 0, svcLayout.AbsoluteContentSize.Y + 12)
end)

local scanBtn = mkBtn(mainCard, "SCAN", UDim2.new(0.5, -15, 0, 36), UDim2.new(0, 12, 0, 218), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2); shimmerBtn(scanBtn); addHover(scanBtn, C.btnWhite, C.btnWhiteH)

local exportBtn = mkBtn(mainCard, "EXPORT", UDim2.new(0.5, -15, 0, 36), UDim2.new(0.5, 3, 0, 218), C.btnWhite, C.txt0, 11)
corner(exportBtn, 7); stroke(exportBtn, C.border, 1.2); shimmerBtn(exportBtn); addHover(exportBtn, C.btnWhite, C.btnWhiteH)

local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 88); progContainer.Position = UDim2.new(0, 12, 0, 260)
progContainer.BackgroundColor3 = C.bg2; progContainer.BorderSizePixel = 0; progContainer.ZIndex = 17; progContainer.Parent = mainCard
corner(progContainer, 7); stroke(progContainer, C.border, 1.2)

local progText = lbl(progContainer, "READY — UNLIMITED", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 6), C.txt0, 9, "GothamBold", "Left")

local progBarBg = Instance.new("Frame")
progBarBg.Size = UDim2.new(1, -14, 0, 13); progBarBg.Position = UDim2.new(0, 7, 0, 23)
progBarBg.BackgroundColor3 = C.bg3; progBarBg.BorderSizePixel = 0; progBarBg.ZIndex = 17; progBarBg.Parent = progContainer
corner(progBarBg, 5); stroke(progBarBg, C.border, 1)

local progBarFill = Instance.new("Frame")
progBarFill.Size = UDim2.new(0, 0, 1, 0); progBarFill.BackgroundColor3 = C.bg0; progBarFill.BorderSizePixel = 0; progBarFill.ZIndex = 18; progBarFill.Parent = progBarBg
corner(progBarFill, 4); shimmerBtn(progBarFill)

local progPercent = lbl(progContainer, "0%", UDim2.new(1, -14, 0, 11), UDim2.new(0, 7, 0, 39), C.txt1, 8, "GothamBold", "Right")
local selectedInfo = lbl(progContainer, "Output: " .. OUTPUT_DIR, UDim2.new(1, -14, 0, 13), UDim2.new(0, 7, 0, 51), C.txt1, 8, "Gotham", "Left")

local infoBar = Instance.new("Frame")
infoBar.Size = UDim2.new(1, -14, 0, 14); infoBar.Position = UDim2.new(0, 7, 0, 68)
infoBar.BackgroundTransparency = 1; infoBar.ZIndex = 17; infoBar.Parent = progContainer

local svcInfo = lbl(infoBar, "SVC 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local itemsInfo = lbl(infoBar, "ITEMS: 0", UDim2.new(0, 96, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local exportedInfo = lbl(infoBar, "DONE: 0 (∞)", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.ok, 8, "GothamBold", "Right")

local services, selectedMap, exportedCount, busy = {}, {}, 0, false

local function setProgress(pct, text)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(progBarFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
    progPercent.Text = math.floor(pct * 100) .. "%"
    if text then progText.Text = text end
end

local function rebuildServiceList()
    for _, c in ipairs(svcScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    local activeSvc = 0
    for _, e in ipairs(services) do
        local isSelected = selectedMap[e.name] == true
        if isSelected then activeSvc += 1 end

        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 34); row.BackgroundColor3 = C.bg3; row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = svcScroll
        corner(row, 6); stroke(row, C.border, 1)

        local badge = Instance.new("Frame")
        badge.Size = UDim2.new(0, 44, 0, 18); badge.Position = UDim2.new(0, 5, 0.5, -9)
        badge.BackgroundColor3 = C.bg0; badge.BorderSizePixel = 0; badge.ZIndex = 19; badge.Parent = row
        corner(badge, 4); stroke(badge, C.border, 1)

        local badgeLbl = Instance.new("TextLabel")
        badgeLbl.Size = UDim2.new(1, 0, 1, 0); badgeLbl.BackgroundTransparency = 1
        badgeLbl.Text = e.serverSide and "SRV" or "CLI"; badgeLbl.TextColor3 = C.txt0
        badgeLbl.Font = Enum.Font.GothamBold; badgeLbl.TextSize = 8; badgeLbl.ZIndex = 20; badgeLbl.Parent = badge

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, -112, 0, 14); nameLbl.Position = UDim2.new(0, 54, 0, 3)
        nameLbl.BackgroundTransparency = 1; nameLbl.Text = e.name; nameLbl.TextColor3 = C.txt0
        nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 9; nameLbl.TextXAlignment = Enum.TextXAlignment.Left; nameLbl.ZIndex = 19; nameLbl.Parent = row

        local subLbl = Instance.new("TextLabel")
        subLbl.Size = UDim2.new(1, -112, 0, 11); subLbl.Position = UDim2.new(0, 54, 0, 18)
        subLbl.BackgroundTransparency = 1
        subLbl.Text = string.format("%d items | %d scripts%s", e.items or 0, e.scripts or 0, (e.useMirror and #e.mirrors > 0) and " [Mirror]" or "")
        subLbl.TextColor3 = C.txt2; subLbl.Font = Enum.Font.Gotham; subLbl.TextSize = 7; subLbl.TextXAlignment = Enum.TextXAlignment.Left; subLbl.ZIndex = 19; subLbl.Parent = row

        local tog = mkBtn(row, isSelected and "ON" or "OFF", UDim2.new(0, 50, 0, 22), UDim2.new(1, -55, 0.5, -11),
            isSelected and Color3.fromRGB(225, 245, 235) or C.bg0, isSelected and C.ok or C.txt2, 8)
        corner(tog, 5); stroke(tog, C.border, 1); addHover(tog, tog.BackgroundColor3, C.bg4)
        tog.MouseButton1Click:Connect(function()
            if busy then return end
            selectedMap[e.name] = not (selectedMap[e.name] == true)
            rebuildServiceList()
        end)
    end
    svcInfo.Text = "SVC " .. activeSvc
end

local function runScan()
    if busy then return end
    busy = true
    scanBtn.Text = "SCANNING..."; progText.TextColor3 = C.warn
    setProgress(0.2, "Mencari service...")
    task.spawn(function()
        services = PlaceKit.findServices()
        PlaceKit.discoverMirrors(services)
        for i, e in ipairs(services) do
            if selectedMap[e.name] == nil then
                selectedMap[e.name] = (e.name == "Workspace" or e.name == "Lighting" or e.name == "ReplicatedStorage" or e.serverSide)
            end
            PlaceKit.scanEntry(e)
            setProgress(0.2 + 0.8 * (i / math.max(1, #services)), "Scan " .. e.name)
        end
        rebuildServiceList()
        local totalItems = 0
        for _, e in ipairs(services) do totalItems += (e.items or 0) end
        itemsInfo.Text = "ITEMS: " .. totalItems
        setProgress(1, "DONE — " .. #services .. " SERVICE"); progText.TextColor3 = C.ok
        scanBtn.Text = "SCAN"; busy = false
    end)
end

exportBtn.MouseButton1Click:Connect(function()
    if busy then return end
    if #services == 0 then runScan(); return end
    local selected = {}
    for _, e in ipairs(services) do
        if selectedMap[e.name] == true then selected[#selected + 1] = e end
    end
    if #selected == 0 then
        progText.Text = "Pilih minimal 1 service"; progText.TextColor3 = C.warn
        return
    end
    busy = true; exportBtn.Text = "EXPORTING..."; progText.TextColor3 = C.warn
    task.spawn(function()
        local ok, res, meta = PlaceKit.export(selected, {
            fileName = fileNameInput.Text,
            update = function(S)
                setProgress(S.fraction, S.title .. (S.detail ~= "" and (" — " .. S.detail) or ""))
                if S.items and S.items > 0 then itemsInfo.Text = "ITEMS: " .. S.items end
            end,
        })
        if ok then
            exportedCount += 1
            exportedInfo.Text = "DONE: " .. exportedCount .. " (∞)"
            selectedInfo.Text = "Saved: " .. tostring(meta.name or res)
            progText.Text = "EXPORT SUKSES"; progText.TextColor3 = C.ok
            setProgress(1)
        else
            progText.Text = tostring(res); progText.TextColor3 = C.warn
        end
        exportBtn.Text = "EXPORT"; busy = false
    end)
end)

scanBtn.MouseButton1Click:Connect(runScan)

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

togglePanel(false)
local execName, caps = getExecutorInfo()
print(string.format(
    "[IKYY Studio] PlaceKit UI %s loaded! exec=%s | saveinstance=%s writefile=%s isfile=%s listfiles=%s",
    VERSION, execName, tostring(caps.saveinstance), tostring(caps.writefile), tostring(caps.isfile), tostring(caps.listfiles)
))
