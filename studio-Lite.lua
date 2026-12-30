-- ==== IKYY STUDIO + SOURCEBRIDGE + RBXLIMPORTER (v20.1) ====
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
local VERSION = "v20.1"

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

local listfiles = getFn("listfiles")
local isfolder  = getFn("isfolder")
local readfile  = getFn("readfile")
local writefile = getFn("writefile")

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
--   SOURCEBRIDGE
-- ════════════════════════════════
local SourceBridge = (function()
    local B = {}
    local CFG = {
        UseGC = true,
        UseUpvalues = true,
        UseGuiProviders = true,
        UseDataModelScan = true,
        UseLinkedText = true,
        HideSLInternals = true,
        LinkMaxDepth = 3,
        LinkMaxNodes = 120,
        AllowStitchedLines = true,
        AllowUnverifiedLineStitch = false,
        MaxSourceBytes = 8 * 1024 * 1024,
        GcMaxObjects = 700000,
        GcTimeBudget = 4,
        GcYieldEvery = 3000,
        KeyedScanMax = 8000,
        UpvalueMaxFunctions = 40000,
        UpvalueTimeBudget = 2,
        GuiMaxNodes = 80000,
        GuiTimeBudget = 3,
        DmMaxNodes = 150000,
        DmTimeBudget = 3,
        TitleMaxLevel = 4,
        TitlePaneMaxNodes = 1500,
    }
    B.cfg = CFG

    local ScriptEditorService
    pcall(function() ScriptEditorService = game:GetService("ScriptEditorService") end)

    local generatorGui = nil
    function B.setGui(g) generatorGui = g end

    local function isScriptClass(d)
        local c = d.ClassName
        return c == "Script" or c == "LocalScript" or c == "ModuleScript"
    end

    local function isLuaSource(obj)
        local ok, r = pcall(function()
            return typeof(obj) == "Instance" and isScriptClass(obj)
        end)
        return ok and r == true
    end
    B.isLuaSource = isLuaSource

    local function usableSource(text)
        return type(text) == "string" and #text <= CFG.MaxSourceBytes
    end

    local LUA_TOKENS = {
        "local ", "function", "print(", "game", "script", "--", "return",
        "require", "Instance.new", "task.", "wait(", "if ", "for ", "while ",
    }

    local function plausibleSource(text, strict)
        if not usableSource(text) or #text == 0 then return false end
        if text:find("\0", 1, true) then return false end
        if text:find("[\1-\8\14-\31]") then return false end
        if not strict then return true end
        if text:find("\n", 1, true) then return true end
        for _, tok in ipairs(LUA_TOKENS) do
            if text:find(tok, 1, true) then return true end
        end
        return false
    end

    local function stripRichText(s)
        s = s:gsub("<br%s*/?>", "\n")
        s = s:gsub("<[^<>]*>", "")
        s = s:gsub("&lt;", "<")
        s = s:gsub("&gt;", ">")
        s = s:gsub("&quot;", "\"")
        s = s:gsub("&apos;", "'")
        s = s:gsub("&amp;", "&")
        return s
    end

    local function rejectGeneratedFailure(text)
        if type(text) ~= "string" then return nil end
        local t = text:gsub("^%s+", "")
        if t:find("^%-%-%s*[Ff]ailed to get script bytecode")
            or t:find("^%-%-%s*Your Executor does NOT have a Decompiler")
            or t:find("^%-%-%[%[%s*Failed to decompile") then
            return nil
        end
        return text
    end

    local Session
    local captured = setmetatable({}, {__mode = "k"})
    function B.newSession()
        Session = {
            cache = {}, kind = {}, info = {},
            gc = nil, gui = nil, dm = nil,
            nameCount = nil, pathCount = nil, universeLower = nil,
        }
        return Session
    end
    B.newSession()

    function B.store()
        local t = B._store
        if t then return t end
        local host = (type(ENV) == "table" and ENV) or _G
        local ok, cur = pcall(rawget, host, "ScriptStore")
        if ok and type(cur) == "table" then
            t = cur
        else
            t = setmetatable({}, {__mode = "k"})
            pcall(rawset, host, "ScriptStore", t)
        end
        B._store = t
        return t
    end

    local function ensureUniverse()
        local S = Session
        if S.nameCount then return end
        local names, paths = {}, {}
        local ok, nodes = pcall(function() return game:GetDescendants() end)
        if ok then
            local t0 = os.clock()
            for i, d in ipairs(nodes) do
                if i > CFG.DmMaxNodes then break end
                if i % 5000 == 0 then
                    if os.clock() - t0 > CFG.DmTimeBudget then break end
                    task.wait()
                end
                if isScriptClass(d) then
                    names[d.Name] = (names[d.Name] or 0) + 1
                    local okf, f = pcall(function() return d:GetFullName():lower() end)
                    if okf then paths[f] = (paths[f] or 0) + 1 end
                end
            end
        end
        S.nameCount, S.pathCount = names, paths
        local lower = {}
        for n in pairs(names) do lower[n:lower()] = true end
        S.universeLower = lower
    end

    local function nameIsUnique(scr)
        ensureUniverse()
        return (Session.nameCount[scr.Name] or 0) <= 1
    end

    local function pathIsUnique(scr)
        ensureUniverse()
        local ok, f = pcall(function() return scr:GetFullName():lower() end)
        if not ok then return false end
        return (Session.pathCount[f] or 0) <= 1
    end

    local function providerCaptured(scr)
        local text = captured[scr]
        if usableSource(text) then return text, "CAPTURED_EDITOR" end
        return nil
    end

    local function providerEditorService(scr)
        if not ScriptEditorService then return nil end
        local ok, doc = pcall(function() return ScriptEditorService:FindScriptDocument(scr) end)
        if ok and doc then
            local ok2, text = pcall(function() return doc:GetText() end)
            if ok2 and usableSource(text) then return text, "EDITOR_DOC" end
        end
        local ok4, text4 = pcall(function() return ScriptEditorService:GetEditorSource(scr) end)
        if ok4 and usableSource(text4) then return text4, "EDITOR" end
        return nil
    end

    local function providerProperty(scr)
        local ok, text = pcall(function() return scr.Source end)
        if ok and usableSource(text) and #text > 0 then return text, "SOURCE" end
        local ghp = getFn("gethiddenproperty")
        if ghp then
            local ok2, t2 = pcall(ghp, scr, "Source")
            if ok2 and usableSource(t2) and #t2 > 0 then return t2, "SOURCE_HIDDEN" end
        end
        return nil
    end

    local function providerStore(scr)
        local v = B.store()[scr]
        if usableSource(v) and #v > 0 then return v, "STORE" end
        local g = _G.MA_IMPORTER_SOURCES and _G.MA_IMPORTER_SOURCES[scr]
        if usableSource(g) and #g > 0 then return g, "MA_STORE" end
        return nil
    end

    local sourceNames = {
        source = true, scriptsource = true, script_source = true,
        sourcecode = true, sourcetext = true, code = true, codetext = true,
    }

    local function providerStorage(scr)
        local okAttr, attrs = pcall(function() return scr:GetAttributes() end)
        if okAttr and type(attrs) == "table" then
            for key, value in pairs(attrs) do
                if sourceNames[tostring(key):lower()] and usableSource(value) and #value > 0 then
                    return value, "ATTRIBUTE"
                end
            end
        end
        local okC, children = pcall(function() return scr:GetChildren() end)
        if okC then
            for _, d in ipairs(children) do
                if d.ClassName == "StringValue" and sourceNames[tostring(d.Name):lower()] then
                    local okv, v = pcall(function() return d.Value end)
                    if okv and usableSource(v) and #v > 0 then return v, "STRINGVALUE_DIRECT" end
                end
            end
        end
        return nil
    end

    local function providerLinkedText(scr)
        if not CFG.UseLinkedText then return nil end
        local ok, kids = pcall(function() return scr:GetChildren() end)
        if not ok then return nil end
        for _, node in ipairs(kids) do
            local cls = node.ClassName
            local n = tostring(node.Name):lower()
            if n == "sl_codetextbox" or sourceNames[n] or (cls == "TextBox" and node.Parent == scr) then
                if cls == "StringValue" then
                    local okv, v = pcall(function() return node.Value end)
                    if okv and type(v) == "string" and #v > 0 then return v, "LINKED_TEXT" end
                else
                    local okT, raw = pcall(function() return node.Text end)
                    if okT and type(raw) == "string" and #raw > 0 then
                        local rich = false
                        pcall(function() rich = node.RichText == true end)
                        return rich and stripRichText(raw) or raw, "LINKED_TEXT"
                    end
                end
            end
        end
        return nil
    end

    local PROVIDERS = {
        providerCaptured,
        providerEditorService,
        providerProperty,
        providerStore,
        providerLinkedText,
        providerStorage,
    }

    function B.read(scr)
        if not isLuaSource(scr) then return nil, "NOT_SCRIPT" end
        local c = Session.cache[scr]
        if c ~= nil then return c ~= false and c or nil, c ~= false and Session.kind[scr] or "UNAVAILABLE" end
        for _, p in ipairs(PROVIDERS) do
            local ok, text, kind = pcall(p, scr)
            if ok and usableSource(text) then
                text = rejectGeneratedFailure(text)
                if text then
                    Session.cache[scr] = text
                    Session.kind[scr] = kind or "BRIDGE"
                    return text, Session.kind[scr]
                end
            end
        end
        Session.cache[scr] = false
        Session.kind[scr] = "UNAVAILABLE"
        return nil, "UNAVAILABLE"
    end

    function B.write(scr, text)
        if not isLuaSource(scr) or type(text) ~= "string" then return end
        local clean = text:gsub("%z*$", "")
        B.store()[scr] = clean
        _G.MA_IMPORTER_SOURCES[scr] = clean
        Session.cache[scr] = clean
        Session.kind[scr] = "STORE"
    end

    return B
end)()

-- ════════════════════════════════
--   RBXLIMPORTER (LZ4/ZSTD + SCAN/READ + BRIDGE STORE)
-- ════════════════════════════════
local RBXLImporter = (function()
    if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
        return {
            unsupported = "buffer/bit32 tidak tersedia",
            scanFiles = function() return {} end,
            readFile = function() return nil end,
            setEnv = function() end,
            S = { store = function() return SourceBridge.store() end },
        }
    end

    local S = { X = {}, pace = function() end }
    function S.store() return SourceBridge.store() end
    function S.fn(name)
        local f = S.X[name]; if type(f) == "function" then return f end
        return getFn(name)
    end

    do
        local floor = math.floor
        local band, rshift, lshift = bit32.band, bit32.rshift, bit32.lshift
        local readu8, readu16, readu32 = buffer.readu8, buffer.readu16, buffer.readu32
        local writeu8 = buffer.writeu8
        local bcopy, bfill, bcreate = buffer.copy, buffer.fill, buffer.create
        local POW2, MASK = {}, {}
        for i = 0, 52 do POW2[i] = 2 ^ i end
        for i = 0, 31 do MASK[i] = lshift(1, i) - 1 end; MASK[32] = 4294967295

        local function copyMatch(dst, dp, off, ml)
            if off >= ml then bcopy(dst, dp, dst, dp - off, ml)
            elseif off == 1 then bfill(dst, dp, readu8(dst, dp - 1), ml)
            else
                local from, at, left = dp - off, dp, ml
                while left > 0 do local n = (left < off) and left or off; bcopy(dst, at, dst, from, n); at += n; left -= n end
            end
        end

        function S.lz4(src, sOff, sLen, dLen, stopAt)
            local cap = (stopAt and stopAt < dLen) and stopAt or dLen
            local dst = bcreate(cap > 0 and cap or 1); local sp, sEnd, dp = sOff, sOff + sLen, 0
            while sp < sEnd do
                local token = readu8(src, sp); sp += 1; local lit = rshift(token, 4)
                if lit == 15 then local b; repeat b = readu8(src, sp); sp += 1; lit += b until b ~= 255 end
                if lit > 0 then
                    if sp + lit > sEnd or dp + lit > dLen then error("LZ4: literal melewati batas", 0) end
                    if dp + lit >= cap and cap < dLen then bcopy(dst, dp, src, sp, cap - dp); return dst end
                    bcopy(dst, dp, src, sp, lit); sp += lit; dp += lit
                end
                if sp >= sEnd then break end
                local off = readu16(src, sp); sp += 2; if off == 0 or off > dp then error("LZ4: offset tidak valid", 0) end
                local ml = band(token, 15)
                if ml == 15 then local b; repeat b = readu8(src, sp); sp += 1; ml += b until b ~= 255 end
                ml += 4
                if dp + ml > dLen then error("LZ4: match melewati batas", 0) end
                if dp + ml >= cap and cap < dLen then copyMatch(dst, dp, off, cap - dp); return dst end
                copyMatch(dst, dp, off, ml); dp += ml
            end
            return dst
        end

        function S.decompress(src, sOff, sLen, dLen, stopAt)
            return S.lz4(src, sOff, sLen, dLen, stopAt)
        end
    end

    local M = {
        version = "1.0",
        EXT = {rbxl = true, rbxlx = true},
        EXT_MODEL = {rbxm = true, rbxmx = true},
        BLOCKED = {rbxl = false, rbxlx = false},
        S = S,
    }
    function M.setEnv(t)
        for k, v in pairs(t or {}) do
            if type(v) == "function" then S.X[k] = v end
        end
    end
    function M.scanFiles(dirs, maxDepth, extSet)
        maxDepth = maxDepth or 3; local exts = extSet or M.EXT_MODEL; local out, seen = {}, {}
        local function visit(dir, depth)
            local lf = S.fn("listfiles"); if not lf then return end
            local ok, list = pcall(lf, dir); if not ok or type(list) ~= "table" then return end
            for _, p in ipairs(list) do
                local isf = S.fn("isfolder"); local isFolder = isf and (pcall(isf, p) and isf(p) == true) or false
                if isFolder then if depth < maxDepth then visit(p, depth + 1) end
                else
                    local ext = string.match(p, "%.(%w+)$")
                    if ext and exts[string.lower(ext)] and not seen[p] then
                        seen[p] = true
                        out[#out + 1] = {path = p, name = string.match(p, "([^/\\]+)$") or p, ext = string.lower(ext)}
                    end
                end
            end
        end
        for _, d in ipairs(dirs) do visit(d, 0) end
        return out
    end
    function M.readFile(path)
        local rf = S.fn("readfile"); if not rf then return nil, "readfile tidak tersedia" end
        local ok, data = pcall(rf, path)
        return (ok and type(data) == "string") and data or nil, (not ok and tostring(data) or nil)
    end
    return M
end)()

pcall(function()
    RBXLImporter.setEnv({
        listfiles = listfiles, isfolder = isfolder, readfile = readfile, writefile = writefile,
        sethiddenproperty = getFn("sethiddenproperty"), gethiddenproperty = getFn("gethiddenproperty"),
        hookmetamethod = getFn("hookmetamethod"), getnamecallmethod = getFn("getnamecallmethod"),
        checkcaller = getFn("checkcaller"), newcclosure = getFn("newcclosure"), hookfunction = getFn("hookfunction"),
        getrenv = getFn("getrenv"), getgenv = getFn("getgenv"), getcustomasset = getFn("getcustomasset") or getFn("getsynasset"),
        delfile = getFn("delfile"),
    })
end)

-- ════════════════════════════════
--   RBXM PARSER (ASLI IKYY)
-- ════════════════════════════════
local function Buffer(str, allowOverflows)
    local S = {Offset = 0, Source = str or "", Length = #(str or ""), AllowOverflows = (allowOverflows == nil) and true or allowOverflows}
    function S:read(len, shift)
        len = len or 1; shift = (shift == nil) and true or shift
        if len <= 0 then return "" end
        local d = string.sub(self.Source, self.Offset + 1, self.Offset + len)
        if shift then self:seek(len) end
        return d
    end
    function S:seek(len) self.Offset = math.clamp(self.Offset + (len or 0), 0, self.Length) end
    function S:readNumber(fmt, shift) fmt = fmt or "I1"; local sz = string.packsize(fmt); local c = self:read(sz, shift); if #c < sz then return 0 end; return string.unpack(fmt, c) end
    return S
end

local function transformInt(x) return (x % 2 == 0) and (x / 2) or (-(x + 1) / 2) end
local function rbxF32(x) x = bit32.rrotate(x, 1); return string.unpack(">f", string.pack(">I4", x)) end
local basicTypes = {}
function basicTypes.String(b) local len = b:readNumber("<I4"); if len <= 0 then return "" end; return b:read(len) end
function basicTypes.Int32(b) return transformInt(b:readNumber(">I4")) end
function basicTypes.Int64(b) return transformInt(b:readNumber(">I8")) end
function basicTypes.Float32(b) return rbxF32(b:readNumber(">I4")) end
function basicTypes.Float64(b) return b:readNumber("<d") end
function basicTypes.InterleaveArrayWithSize(b, count, sizeof)
    if count < 0 then return Buffer("", false) end
    local stream = b:read(count * sizeof); local out = table.create(count)
    for i = 1, count do
        local chunk = table.create(sizeof)
        for s = 0, sizeof - 1 do local bp = i + (count * s); chunk[s + 1] = string.sub(stream, bp, bp) end
        out[i] = table.concat(chunk)
    end
    return Buffer(table.concat(out), false)
end
function basicTypes.Int32Array(b, count) if count < 1 then return {} end; local o = table.create(count); local s = basicTypes.InterleaveArrayWithSize(b, count, 4); for i = 1, count do o[i] = basicTypes.Int32(s) end; return o end
function basicTypes.Int64Array(b, count) if count < 1 then return {} end; local o = table.create(count); local s = basicTypes.InterleaveArrayWithSize(b, count, 8); for i = 1, count do o[i] = basicTypes.Int64(s) end; return o end
function basicTypes.RbxF32Array(b, count) if count < 1 then return {} end; local o = table.create(count); local s = basicTypes.InterleaveArrayWithSize(b, count, 4); for i = 1, count do o[i] = basicTypes.Float32(s) end; return o end
function basicTypes.RefArray(b, count) if count < 1 then return {} end; local o = table.create(count); local refs = basicTypes.Int32Array(b, count); local last = 0; for i = 1, count do local r = last + (refs[i] or 0); o[i] = r; last = r end; return o end

local function lz4(data)
    local is = Buffer(data, false); local compLen = string.unpack("<I4", is:read(4)); local decLen = string.unpack("<I4", is:read(4)); local reserved = string.unpack("<I4", is:read(4))
    if reserved ~= 0 then error("not lz4") end; if compLen == 0 then return is:read(decLen) end
    local out, outLen = {}, 0
    while outLen < decLen and is.Offset < is.Length do
        local tokenByte = is:read(1); if #tokenByte == 0 then break end
        local token = string.byte(tokenByte); local litLen = bit32.rshift(token, 4); local matLen = bit32.band(token, 15) + 4
        if litLen >= 15 then repeat local nbByte = is:read(1); if #nbByte == 0 then break end; local nb = string.byte(nbByte); litLen += nb until nb ~= 0xFF end
        if litLen > 0 then local lit = is:read(litLen); for i = 1, #lit do outLen += 1; out[outLen] = string.sub(lit, i, i) end end
        if outLen >= decLen or is.Offset + 2 > is.Length then break end
        local offset = string.unpack("<I2", is:read(2))
        if matLen >= 19 then repeat local nbByte = is:read(1); if #nbByte == 0 then break end; local nb = string.byte(nbByte); matLen += nb until nb ~= 0xFF end
        local startIdx = outLen - offset + 1
        for i = 0, matLen - 1 do if outLen >= decLen then break end; local srcChar = out[startIdx + (i % offset)]; if srcChar then outLen += 1; out[outLen] = srcChar end end
    end
    return table.concat(out)
end

local function b64encode(str)
    local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"; local out = {}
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
    return buffer.tostring(HttpService:JSONDecode('{"m":null,"t":"buffer","zbase64":"' .. b64encode(stream) .. '"}'))
end

local function parseRBXMForSources(data)
    local sources = {}; local rb = Buffer(data, false)
    if rb:read(8) ~= "<roblox!" or rb:read(6) ~= string.char(137, 255, 13, 10, 26, 10) then return sources, "Invalid header" end
    if rb:read(2) ~= (string.char(0) .. string.char(0)) then return sources, "Invalid version" end
    rb:readNumber("<i4"); rb:readNumber("<i4")
    if rb:read(8) ~= string.char(0, 0, 0, 0, 0, 0, 0, 0) then return sources, "Invalid reserved header" end
    local classRefs, virtualInstances, chunkInfo = {}, {}, {}; local _EC = "END" .. string.char(0)
    local valid = {[_EC] = true, ["INST"] = true, ["META"] = true, ["PRNT"] = true, ["PROP"] = true, ["SIGN"] = true, ["SSTR"] = true}
    for k in pairs(valid) do chunkInfo[k] = {} end
    local last_chunk
    repeat
        local header = rb:read(4); if not valid[header] then return sources, "Invalid chunk" end
        local chunk = {Header = header}; local lz4Header = rb:read(16, false)
        local compressed = string.unpack("<I4", string.sub(lz4Header, 1, 4)); local decompressed = string.unpack("<I4", string.sub(lz4Header, 5, 8))
        local zstd_check = string.sub(lz4Header, 13, 16); local dataChunk
        if compressed == 0 then dataChunk = rb:read(decompressed + 12)
        else
            if zstd_check == string.char(40, 181, 47, 253) then rb:seek(12); dataChunk = zstd(rb:read(compressed))
            else dataChunk = lz4(rb:read(compressed + 12)) end
        end
        chunk.Data = Buffer(dataChunk, false); table.insert(chunkInfo[header], chunk); last_chunk = chunk
    until last_chunk and last_chunk.Header == _EC
    for _, chunk in ipairs(chunkInfo["INST"] or {}) do
        local buf = chunk.Data; local classID = buf:readNumber("<I4"); local className = basicTypes.String(buf)
        if buf:read(1) == "\1" then return sources, "Contains services" end
        local count = buf:readNumber("<I4"); local refs = basicTypes.RefArray(buf, count)
        classRefs[classID] = {Name = className, Sizeof = count, Refs = refs}
        for _, ref in ipairs(refs) do virtualInstances[ref] = {ClassId = classID, ClassName = className, Ref = ref, Properties = {}, Children = {}} end
    end
    for _, chunk in ipairs(chunkInfo["PROP"] or {}) do
        local buf = chunk.Data; local classID = buf:readNumber("<I4"); local classref = classRefs[classID]
        if classref then
            local refs, sizeof, name = classref.Refs, classref.Sizeof, basicTypes.String(buf)
            if string.byte(buf:read(1, false) or "\0") == 0x1E then buf:seek(1) end
            local typeByte = buf:read(1)
            if #typeByte > 0 then
                local typeID = string.byte(typeByte); local props = {}
                if typeID == 0x01 or typeID == 0x1D then for i = 1, sizeof do props[i] = basicTypes.String(buf) end
                elseif typeID == 0x02 then for i = 1, sizeof do props[i] = (buf:read(1) ~= string.char(0)) end
                elseif typeID == 0x03 then props = basicTypes.Int32Array(buf, sizeof)
                elseif typeID == 0x04 then props = basicTypes.RbxF32Array(buf, sizeof)
                elseif typeID == 0x05 then for i = 1, sizeof do props[i] = basicTypes.Float64(buf) end
                elseif typeID == 0x13 then props = basicTypes.RefArray(buf, sizeof) end
                if name == "Source" or name == "ContentText" or name == "Name" then
                    for i, v in ipairs(refs) do if virtualInstances[v] and props[i] ~= nil then virtualInstances[v].Properties[name] = props[i] end end
                end
            end
        end
    end
    for _, chunk in ipairs(chunkInfo["PRNT"] or {}) do
        local buf = chunk.Data
        if buf:read(1) == string.char(0) then
            local count = buf:readNumber("<I4"); local cr = basicTypes.RefArray(buf, count); local pr = basicTypes.RefArray(buf, count)
            for i = 1, count do local child, parent = virtualInstances[cr[i]], virtualInstances[pr[i]]; if child and parent then table.insert(parent.Children, child) end end
        end
    end
    local hasParentSet = {}
    for _, inst in pairs(virtualInstances) do for _, child in ipairs(inst.Children or {}) do hasParentSet[child.Ref] = true end end
    local function buildSourceMap(node, path)
        local src = node.Properties["Source"] or node.Properties["ContentText"]
        if type(src) == "string" and #src > 0 then sources[path] = src end
        for _, child in ipairs(node.Children or {}) do
            buildSourceMap(child, path .. "." .. child.ClassName .. ":" .. (child.Properties["Name"] or "unnamed"))
        end
    end
    for _, inst in pairs(virtualInstances) do
        if not hasParentSet[inst.Ref] then buildSourceMap(inst, inst.ClassName .. ":" .. (inst.Properties["Name"] or "root")) end
    end
    return sources, nil
end

-- ════════════════════════════════
--   STUDIO LITE + SOURCEBRIDGE HOOK
-- ════════════════════════════════
local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

local function triggerServerLoad(idStr)
    if not serverFuncs or not idStr or idStr == "" then return end
    local id = tostring(idStr):match("%d+")
    if id then pcall(function() serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(id)) end) end
end

local SL_CACHE = {}

local function injectStudioLiteUI(scr, sourceMap)
    if not scr or not scr:IsA("LuaSourceContainer") then return end
    local path = scr.ClassName .. ":" .. scr.Name
    local realSource = sourceMap and sourceMap[path]
    if not realSource then realSource = SourceBridge.read(scr) end
    if type(realSource) == "string" and #realSource > 0 then
        realSource = realSource:gsub("%z*$", "")
    else
        realSource = "-- [IKYY Importer] Source tidak ditemukan."
    end
    SourceBridge.write(scr, realSource)

    local UI_TEXT = realSource
    if #UI_TEXT > 150000 then
        UI_TEXT = "-- [IKYY Importer] Source terlalu panjang.\n\n" .. string.sub(UI_TEXT, 1, 150000) .. "\n\n... [TERPOTONG]"
    end

    local existingTB = scr:FindFirstChild("SL_CodeTextBox")
    if existingTB then
        pcall(function() existingTB.Text = UI_TEXT end)
        if scr.ClassName == "ModuleScript" then
            local ro = scr:FindFirstChild("SL_1ReadOnly")
            if ro then pcall(function() ro.ContentText = UI_TEXT; ro.Text = UI_TEXT end) end
        end
        return
    end
    if not serverFuncs then return end
    local map = {Script = "InsertScriptScript", LocalScript = "InsertLocalScriptLocalScript", ModuleScript = "InsertModuleScriptModuleScript"}
    local assetName = map[scr.ClassName]; if not assetName then return end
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
        if tb then
            tb.Text = UI_TEXT
            if scr.ClassName == "ModuleScript" then
                local ro = scr:FindFirstChild("SL_1ReadOnly")
                if ro then pcall(function() ro.ContentText = UI_TEXT; ro.Text = UI_TEXT end) end
            end
        end
    end)
end

local function injectAllScripts(root, sourceMap)
    if not root then return 0 end
    local list = {}
    if root:IsA("LuaSourceContainer") then table.insert(list, root) end
    for _, d in ipairs(root:GetDescendants()) do if d:IsA("LuaSourceContainer") then table.insert(list, d) end end
    local count = 0
    for _, s in ipairs(list) do pcall(injectStudioLiteUI, s, sourceMap); count += 1; task.wait(0.02) end
    return count
end

local function ApplyStudioLiteProperties(obj)
    if not obj then return end
    pcall(function()
        if obj:IsA("BasePart") then
            local oa, oc = obj.Anchored, obj.CanCollide
            obj.Anchored = true
            if obj:GetAttribute("SL_Anchored") == nil then obj:SetAttribute("SL_Anchored", oa) end
            if obj:GetAttribute("SL_CanCollide") == nil then obj:SetAttribute("SL_CanCollide", oc) end
        end
    end)
    for _, child in ipairs(obj:GetChildren()) do ApplyStudioLiteProperties(child) end
end

local function LoadAssetsToSLServer(obj)
    if not obj then return end
    local function scan(node)
        pcall(function()
            if node:IsA("MeshPart") then triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureID)
            elseif node:IsA("Decal") or node:IsA("Texture") then triggerServerLoad(node.Texture)
            elseif node:IsA("SpecialMesh") then triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureId)
            elseif node:IsA("Clothing") or node:IsA("ShirtGraphic") then
                local prop = (node.ClassName == "ShirtGraphic") and node.Graphic or node[node.ClassName .. "Template"]
                triggerServerLoad(prop)
            elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then triggerServerLoad(node.AssetId) end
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
    return data
end

local function loadFile(fileInfo)
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then return false, "readfile gagal" end
    local sourceMap = {}
    local ok, sources = pcall(parseRBXMForSources, data)
    if ok and type(sources) == "table" then sourceMap = sources end
    if type(getcustomasset) == "function" then
        local ok1, aid = pcall(getcustomasset, fileInfo.path)
        if ok1 and aid then
            local ok2, objs = pcall(function() return game:GetObjects(aid) end)
            if ok2 and objs and #objs > 0 then return true, insertObjects(objs, sourceMap) .. " object(s) loaded" end
        end
    end
    local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
    if ok3 and o3 and #o3 > 0 then return true, insertObjects(o3, sourceMap) .. " object(s) loaded" end
    return false, "Semua metode load gagal"
end

-- ════════════════════════════════
--   ANIMATION PLAYER
-- ════════════════════════════════
local currentTrack, currentAnimId, loopEnabled = nil, "", false
local function getAnimator()
    local char = LocalPlayer.Character; if not char then return nil, "Character belum ada" end
    local humanoid = char:FindFirstChildOfClass("Humanoid"); if not humanoid then return nil, "Humanoid tidak ditemukan" end
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if not animator then animator = Instance.new("Animator"); animator.Parent = humanoid end
    return animator, nil
end
local function normalizeAnimId(raw) local digits = tostring(raw or ""):match("%d+"); if not digits then return nil end; return "rbxassetid://" .. digits, digits end
local function stopCurrentAnimation() if currentTrack then pcall(function() currentTrack:Stop(0.15); currentTrack:Destroy() end); currentTrack = nil end end
local function playAnimationById(rawId, speedNum)
    local animId, digits = normalizeAnimId(rawId); if not animId then return false, "ID animasi tidak valid" end
    local animator, err = getAnimator(); if not animator then return false, err end
    stopCurrentAnimation()
    local anim = Instance.new("Animation"); anim.AnimationId = animId
    local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
    if not ok or not track then return false, "Gagal LoadAnimation" end
    local speed = tonumber(speedNum); if not speed or speed <= 0 then speed = 1 end
    track.Looped = loopEnabled; track:Play(0.15, 1, speed)
    currentTrack, currentAnimId = track, digits
    return true, "Playing ID " .. digits .. " (x" .. tostring(speed) .. ")"
end
LocalPlayer.CharacterAdded:Connect(function() currentTrack = nil end)

-- ════════════════════════════════
--   FILE SCANNER (RBXM ONLY)
-- ════════════════════════════════
local SCAN_PATHS = {"workspace", "Delta/workspace", "delta/workspace", "Android/Delta/workspace", "/sdcard/Delta/workspace", "/sdcard/Android/Delta/workspace", "../workspace", ".", ""}
local function scanAll()
    local found = RBXLImporter.scanFiles(SCAN_PATHS, 4, RBXLImporter.EXT_MODEL)
    local results = {}
    for _, f in ipairs(found) do
        local raw = safeReadFile(f.path)
        table.insert(results, {name = f.name, path = f.path, ftype = "RBXM", sizeBytes = raw and #raw or 0})
    end
    return results
end

-- ════════════════════════════════
--   GUI (IKYY STYLE + ICON)
-- ════════════════════════════════
for _, name in ipairs({"MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer"}) do
    local old = CoreDest:FindFirstChild(name); if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"; ScreenGui.ResetOnSpawn = false; ScreenGui.IgnoreGuiInset = true; ScreenGui.DisplayOrder = 999; ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.Parent = CoreDest

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p; return c end
local function glow(p, col, th) local s = Instance.new("UIStroke"); s.Color = col or C.borderGlow; s.Thickness = (th or 1) + 1; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Transparency = 0.35; s.Parent = p; return s end
local function stroke(p, col, th)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
    local gradient = Instance.new("UIGradient"); gradient.Name = "IKYYShimmer"
    gradient.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(225,225,232)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255,255,255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(225,225,232))})
    gradient.Rotation = 120; gradient.Parent = s
    task.spawn(function() gradient.Offset = Vector2.new(-1, 0); TweenService:Create(gradient, TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Offset = Vector2.new(1, 0)}):Play() end)
    return s
end
local function shimmerBtn(btn)
    local gradient = Instance.new("UIGradient"); gradient.Name = "IKYYBtnShimmer"
    gradient.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(236,236,242)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255,255,255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(236,236,242))})
    gradient.Rotation = 45; gradient.Parent = btn
    task.spawn(function() gradient.Offset = Vector2.new(-1.2, 0); TweenService:Create(gradient, TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Offset = Vector2.new(1.2, 0)}):Play() end)
end
local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
    local l = Instance.new("TextLabel"); l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1; l.Text = txt; l.TextColor3 = col or C.txt0; l.TextSize = fs or 10; l.Font = font or Enum.Font.Gotham; l.TextXAlignment = xalign or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 18; l.Parent = parent; return l
end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton"); b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0; b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10; b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent; return b
end
local function addHover(btn, n, h)
    btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), {BackgroundColor3 = h}):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), {BackgroundColor3 = n}):Play() end)
end

-- Toolbar Icon + Label
local ToolbarBtn = mkBtn(ScreenGui, "", UDim2.new(0, 74, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); glow(ToolbarBtn, C.borderGlow, 0.5); stroke(ToolbarBtn, C.border, 1.2); addHover(ToolbarBtn, C.bg0, C.bg2)
local ToolbarIcon = Instance.new("ImageLabel")
ToolbarIcon.Size = UDim2.new(0, 16, 0, 16); ToolbarIcon.Position = UDim2.new(0, 7, 0.5, -8); ToolbarIcon.BackgroundTransparency = 1; ToolbarIcon.Image = "rbxassetid://6031280882"; ToolbarIcon.ImageColor3 = C.txt0; ToolbarIcon.ZIndex = 19; ToolbarIcon.Parent = ToolbarBtn
lbl(ToolbarBtn, "IKYY", UDim2.new(1, -28, 1, 0), UDim2.new(0, 26, 0, 0), C.txt0, 10, "GothamBold", "Left")

local ActiveDot = Instance.new("Frame"); ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1); ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn; corner(ActiveDot, 10)

local Panel = Instance.new("Frame"); Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 360, 0, 360); Panel.Position = UDim2.new(0.5, -180, 0.5, -180); Panel.BackgroundColor3 = C.bg0; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui; corner(Panel, 12); glow(Panel, C.borderGlow, 1); stroke(Panel, C.border, 1.5)
local mainCard = Instance.new("Frame"); mainCard.Size = UDim2.new(1, 0, 1, 0); mainCard.BackgroundColor3 = C.bg1; mainCard.BorderSizePixel = 0; mainCard.ZIndex = 16; mainCard.Parent = Panel; corner(mainCard, 12)

local PanelIcon = Instance.new("ImageLabel"); PanelIcon.Size = UDim2.new(0, 18, 0, 18); PanelIcon.Position = UDim2.new(0, 12, 0, 12); PanelIcon.BackgroundTransparency = 1; PanelIcon.Image = "rbxassetid://6031280882"; PanelIcon.ImageColor3 = C.txt0; PanelIcon.ZIndex = 18; PanelIcon.Parent = mainCard
lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -76, 0, 18), UDim2.new(0, 35, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "RBXM + BRIDGE + ANIM (" .. VERSION .. ")", UDim2.new(1, -76, 0, 11), UDim2.new(0, 35, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11); corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1); addHover(CloseBtn, C.bg2, C.bg4)

local tabBar = Instance.new("Frame"); tabBar.Size = UDim2.new(1, -24, 0, 26); tabBar.Position = UDim2.new(0, 12, 0, 42); tabBar.BackgroundColor3 = C.bg2; tabBar.BorderSizePixel = 0; tabBar.ZIndex = 17; tabBar.Parent = mainCard; corner(tabBar, 7); stroke(tabBar, C.border, 1)
local tabImportBtn = mkBtn(tabBar, "IMPORTER", UDim2.new(0.5, -3, 1, -4), UDim2.new(0, 2, 0, 2), C.bg0, C.txt0, 9); corner(tabImportBtn, 5); addHover(tabImportBtn, C.bg0, C.bg4)
local tabAnimBtn = mkBtn(tabBar, "PLAY ANIM", UDim2.new(0.5, -3, 1, -4), UDim2.new(0.5, 1, 0, 2), C.bg2, C.txt2, 9); corner(tabAnimBtn, 5); addHover(tabAnimBtn, C.bg2, C.bg4)

-- TAB 1: IMPORTER
local importTab = Instance.new("Frame"); importTab.Size = UDim2.new(1, 0, 1, -74); importTab.Position = UDim2.new(0, 0, 0, 74); importTab.BackgroundTransparency = 1; importTab.ZIndex = 17; importTab.Parent = mainCard
local leftSearchRow = Instance.new("Frame"); leftSearchRow.Size = UDim2.new(1, -24, 0, 26); leftSearchRow.Position = UDim2.new(0, 12, 0, 0); leftSearchRow.BackgroundColor3 = C.bg2; leftSearchRow.BorderSizePixel = 0; leftSearchRow.ZIndex = 17; leftSearchRow.Parent = importTab; corner(leftSearchRow, 7); stroke(leftSearchRow, C.border, 1.2)
local leftSearchInput = Instance.new("TextBox"); leftSearchInput.Size = UDim2.new(1, -14, 1, 0); leftSearchInput.Position = UDim2.new(0, 7, 0, 0); leftSearchInput.BackgroundTransparency = 1; leftSearchInput.PlaceholderText = "Search .rbxm files..."; leftSearchInput.PlaceholderColor3 = C.txt3; leftSearchInput.TextColor3 = C.txt0; leftSearchInput.Font = Enum.Font.Gotham; leftSearchInput.TextSize = 10; leftSearchInput.TextXAlignment = Enum.TextXAlignment.Left; leftSearchInput.ClearTextOnFocus = false; leftSearchInput.ZIndex = 18; leftSearchInput.Parent = leftSearchRow

local leftFileScroll = Instance.new("ScrollingFrame"); leftFileScroll.Size = UDim2.new(1, -24, 0, 114); leftFileScroll.Position = UDim2.new(0, 12, 0, 32); leftFileScroll.BackgroundColor3 = C.bg2; leftFileScroll.BorderSizePixel = 0; leftFileScroll.ScrollBarThickness = 3; leftFileScroll.ScrollBarImageColor3 = C.borderHi; leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0); leftFileScroll.ZIndex = 17; leftFileScroll.Parent = importTab; corner(leftFileScroll, 7); stroke(leftFileScroll, C.border, 1.2)
local leftFileLayout = Instance.new("UIListLayout"); leftFileLayout.Padding = UDim.new(0, 5); leftFileLayout.SortOrder = Enum.SortOrder.LayoutOrder; leftFileLayout.Parent = leftFileScroll
local leftFilePad = Instance.new("UIPadding"); leftFilePad.PaddingLeft = UDim.new(0, 6); leftFilePad.PaddingRight = UDim.new(0, 6); leftFilePad.PaddingTop = UDim.new(0, 6); leftFilePad.PaddingBottom = UDim.new(0, 6); leftFilePad.Parent = leftFileScroll
leftFileLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, leftFileLayout.AbsoluteContentSize.Y + 12) end)

local leftEmptyLbl = Instance.new("TextLabel"); leftEmptyLbl.Size = UDim2.new(1, -12, 1, 0); leftEmptyLbl.Position = UDim2.new(0, 6, 0, 0); leftEmptyLbl.BackgroundTransparency = 1; leftEmptyLbl.Text = "Tekan SCAN untuk mencari file .rbxm"; leftEmptyLbl.TextColor3 = C.txt2; leftEmptyLbl.Font = Enum.Font.Gotham; leftEmptyLbl.TextSize = 10; leftEmptyLbl.TextWrapped = true; leftEmptyLbl.ZIndex = 18; leftEmptyLbl.Parent = leftFileScroll

local scanBtn = mkBtn(importTab, "SCAN", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, 152), C.btnWhite, C.txt0, 11); corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2); shimmerBtn(scanBtn); addHover(scanBtn, C.btnWhite, C.btnWhiteH)

local progContainer = Instance.new("Frame"); progContainer.Size = UDim2.new(1, -24, 0, 86); progContainer.Position = UDim2.new(0, 12, 0, 190); progContainer.BackgroundColor3 = C.bg2; progContainer.BorderSizePixel = 0; progContainer.ZIndex = 17; progContainer.Parent = importTab; corner(progContainer, 7); stroke(progContainer, C.border, 1.2)
local progText = lbl(progContainer, "READY — " .. (serverFuncs and "Studio Lite" or "Standalone"), UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 6), C.txt0, 9, "GothamBold", "Left")
local progBarBg = Instance.new("Frame"); progBarBg.Size = UDim2.new(1, -14, 0, 13); progBarBg.Position = UDim2.new(0, 7, 0, 23); progBarBg.BackgroundColor3 = C.bg3; progBarBg.BorderSizePixel = 0; progBarBg.ZIndex = 17; progBarBg.Parent = progContainer; corner(progBarBg, 5); stroke(progBarBg, C.border, 1)
local progBarFill = Instance.new("Frame"); progBarFill.Size = UDim2.new(0, 0, 1, 0); progBarFill.BackgroundColor3 = C.bg0; progBarFill.BorderSizePixel = 0; progBarFill.ZIndex = 18; progBarFill.Parent = progBarBg; corner(progBarFill, 4); shimmerBtn(progBarFill)
local progPercent = lbl(progContainer, "0%", UDim2.new(1, -14, 0, 11), UDim2.new(0, 7, 0, 39), C.txt1, 8, "GothamBold", "Right")
local selectedInfo = lbl(progContainer, "File: Belum dipilih", UDim2.new(1, -14, 0, 13), UDim2.new(0, 7, 0, 51), C.txt1, 8, "Gotham", "Left")
local infoBar = Instance.new("Frame"); infoBar.Size = UDim2.new(1, -14, 0, 14); infoBar.Position = UDim2.new(0, 7, 0, 67); infoBar.BackgroundTransparency = 1; infoBar.ZIndex = 17; infoBar.Parent = progContainer
local filesInfo = lbl(infoBar, "FILES 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 86, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local statusInfo = lbl(infoBar, "LOADED: 0", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.txt1, 8, "Gotham", "Right")

-- TAB 2: PLAY ANIM
local animTab = Instance.new("Frame"); animTab.Size = UDim2.new(1, 0, 1, -74); animTab.Position = UDim2.new(0, 0, 0, 74); animTab.BackgroundTransparency = 1; animTab.Visible = false; animTab.ZIndex = 17; animTab.Parent = mainCard
local animCard = Instance.new("Frame"); animCard.Size = UDim2.new(1, -24, 0, 184); animCard.Position = UDim2.new(0, 12, 0, 0); animCard.BackgroundColor3 = C.bg2; animCard.BorderSizePixel = 0; animCard.ZIndex = 17; animCard.Parent = animTab; corner(animCard, 7); stroke(animCard, C.border, 1.2)
lbl(animCard, "ANIMATION ID", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 8), C.txt1, 9, "GothamBold", "Left")
local animIdBoxFrame = Instance.new("Frame"); animIdBoxFrame.Size = UDim2.new(1, -16, 0, 32); animIdBoxFrame.Position = UDim2.new(0, 8, 0, 24); animIdBoxFrame.BackgroundColor3 = C.bg0; animIdBoxFrame.BorderSizePixel = 0; animIdBoxFrame.ZIndex = 18; animIdBoxFrame.Parent = animCard; corner(animIdBoxFrame, 6); stroke(animIdBoxFrame, C.border, 1)
local animIdInput = Instance.new("TextBox"); animIdInput.Size = UDim2.new(1, -14, 1, 0); animIdInput.Position = UDim2.new(0, 7, 0, 0); animIdInput.BackgroundTransparency = 1; animIdInput.PlaceholderText = "Masukkan ID (contoh: 507770239)"; animIdInput.PlaceholderColor3 = C.txt3; animIdInput.TextColor3 = C.txt0; animIdInput.Font = Enum.Font.Gotham; animIdInput.TextSize = 10; animIdInput.TextXAlignment = Enum.TextXAlignment.Left; animIdInput.ClearTextOnFocus = false; animIdInput.ZIndex = 19; animIdInput.Parent = animIdBoxFrame
lbl(animCard, "SPEED", UDim2.new(0, 110, 0, 14), UDim2.new(0, 8, 0, 64), C.txt1, 9, "GothamBold", "Left")
local speedBoxFrame = Instance.new("Frame"); speedBoxFrame.Size = UDim2.new(0, 110, 0, 30); speedBoxFrame.Position = UDim2.new(0, 8, 0, 80); speedBoxFrame.BackgroundColor3 = C.bg0; speedBoxFrame.BorderSizePixel = 0; speedBoxFrame.ZIndex = 18; speedBoxFrame.Parent = animCard; corner(speedBoxFrame, 6); stroke(speedBoxFrame, C.border, 1)
local speedInput = Instance.new("TextBox"); speedInput.Size = UDim2.new(1, -12, 1, 0); speedInput.Position = UDim2.new(0, 6, 0, 0); speedInput.BackgroundTransparency = 1; speedInput.Text = "1"; speedInput.TextColor3 = C.txt0; speedInput.Font = Enum.Font.GothamBold; speedInput.TextSize = 10; speedInput.ClearTextOnFocus = false; speedInput.ZIndex = 19; speedInput.Parent = speedBoxFrame
local loopBtn = mkBtn(animCard, "LOOP: OFF", UDim2.new(1, -134, 0, 30), UDim2.new(0, 126, 0, 80), C.bg3, C.txt2, 9); corner(loopBtn, 6); stroke(loopBtn, C.border, 1); addHover(loopBtn, C.bg3, C.bg4)
local playAnimBtn = mkBtn(animCard, "PLAY", UDim2.new(0.5, -12, 0, 34), UDim2.new(0, 8, 0, 120), C.btnWhite, C.txt0, 10); corner(playAnimBtn, 6); stroke(playAnimBtn, C.border, 1); shimmerBtn(playAnimBtn); addHover(playAnimBtn, C.btnWhite, C.btnWhiteH)
local stopAnimBtn = mkBtn(animCard, "STOP", UDim2.new(0.5, -12, 0, 34), UDim2.new(0.5, 4, 0, 120), C.bg3, C.txt0, 10); corner(stopAnimBtn, 6); stroke(stopAnimBtn, C.border, 1); addHover(stopAnimBtn, C.bg3, C.bg4)

local animStatusCard = Instance.new("Frame"); animStatusCard.Size = UDim2.new(1, -24, 0, 84); animStatusCard.Position = UDim2.new(0, 12, 0, 192); animStatusCard.BackgroundColor3 = C.bg2; animStatusCard.BorderSizePixel = 0; animStatusCard.ZIndex = 17; animStatusCard.Parent = animTab; corner(animStatusCard, 7); stroke(animStatusCard, C.border, 1.2)
local animStatusLbl = lbl(animStatusCard, "ANIM STATUS: IDLE", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 8), C.txt0, 9, "GothamBold", "Left")
local animLastLbl = lbl(animStatusCard, "Active ID: -", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 28), C.txt2, 8, "Gotham", "Left")
local animHintLbl = lbl(animStatusCard, "Catatan: ID harus dapat diakses karakter di game ini.", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 0, 48), C.txt3, 8, "Gotham", "Left"); animHintLbl.TextWrapped = true

local function setTab(tabName)
    local isImport = (tabName == "import")
    importTab.Visible = isImport; animTab.Visible = not isImport
    tabImportBtn.BackgroundColor3 = isImport and C.bg0 or C.bg2; tabImportBtn.TextColor3 = isImport and C.txt0 or C.txt2
    tabAnimBtn.BackgroundColor3 = (not isImport) and C.bg0 or C.bg2; tabAnimBtn.TextColor3 = (not isImport) and C.txt0 or C.txt2
end
tabImportBtn.MouseButton1Click:Connect(function() setTab("import") end)
tabAnimBtn.MouseButton1Click:Connect(function() setTab("anim") end)

loopBtn.MouseButton1Click:Connect(function()
    loopEnabled = not loopEnabled
    loopBtn.Text = loopEnabled and "LOOP: ON" or "LOOP: OFF"
    loopBtn.BackgroundColor3 = loopEnabled and Color3.fromRGB(225, 245, 235) or C.bg3
    loopBtn.TextColor3 = loopEnabled and C.ok or C.txt2
    if currentTrack then pcall(function() currentTrack.Looped = loopEnabled end) end
end)
playAnimBtn.MouseButton1Click:Connect(function()
    local ok, msg = playAnimationById(animIdInput.Text, speedInput.Text)
    animStatusLbl.Text = ok and "ANIM STATUS: PLAYING" or "ANIM STATUS: ERROR"
    animStatusLbl.TextColor3 = ok and C.ok or C.warn
    animLastLbl.Text = ok and ("Active ID: " .. currentAnimId) or msg
end)
stopAnimBtn.MouseButton1Click:Connect(function()
    stopCurrentAnimation()
    animStatusLbl.Text = "ANIM STATUS: STOPPED"; animStatusLbl.TextColor3 = C.txt1; animLastLbl.Text = "Active ID: -"
end)

-- FILE CARDS & SCAN
local allFileCards = {}
local function buildFileCard(fileInfo)
    leftEmptyLbl.Visible = false
    local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 36); row.BackgroundColor3 = C.bg3; row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = leftFileScroll; corner(row, 6); stroke(row, C.border, 1)
    table.insert(allFileCards, {fileInfo = fileInfo, row = row})
    local badge = Instance.new("Frame"); badge.Size = UDim2.new(0, 38, 0, 18); badge.Position = UDim2.new(0, 5, 0.5, -9); badge.BackgroundColor3 = C.bg0; badge.BorderSizePixel = 0; badge.ZIndex = 19; badge.Parent = row; corner(badge, 4); stroke(badge, C.border, 1)
    local badgeLbl = Instance.new("TextLabel"); badgeLbl.Size = UDim2.new(1, 0, 1, 0); badgeLbl.BackgroundTransparency = 1; badgeLbl.Text = fileInfo.ftype; badgeLbl.TextColor3 = C.txt0; badgeLbl.Font = Enum.Font.GothamBold; badgeLbl.TextSize = 8; badgeLbl.ZIndex = 20; badgeLbl.Parent = badge
    local nameLbl = Instance.new("TextLabel"); nameLbl.Size = UDim2.new(1, -104, 0, 14); nameLbl.Position = UDim2.new(0, 48, 0, 3); nameLbl.BackgroundTransparency = 1; nameLbl.Text = fileInfo.name; nameLbl.TextColor3 = C.txt0; nameLbl.Font = Enum.Font.GothamBold; nameLbl.TextSize = 9; nameLbl.TextXAlignment = Enum.TextXAlignment.Left; nameLbl.TextTruncate = Enum.TextTruncate.AtEnd; nameLbl.ZIndex = 19; nameLbl.Parent = row
    local pathLbl = Instance.new("TextLabel"); pathLbl.Size = UDim2.new(1, -104, 0, 11); pathLbl.Position = UDim2.new(0, 48, 0, 19); pathLbl.BackgroundTransparency = 1; pathLbl.Text = fileInfo.path; pathLbl.TextColor3 = C.txt2; pathLbl.Font = Enum.Font.Gotham; pathLbl.TextSize = 7; pathLbl.TextXAlignment = Enum.TextXAlignment.Left; pathLbl.TextTruncate = Enum.TextTruncate.AtEnd; pathLbl.ZIndex = 19; pathLbl.Parent = row
    local selBtn = mkBtn(row, "SELECT", UDim2.new(0, 50, 0, 24), UDim2.new(1, -55, 0.5, -12), C.bg0, C.txt0, 8); corner(selBtn, 5); stroke(selBtn, C.border, 1); shimmerBtn(selBtn); addHover(selBtn, C.bg0, C.bg4)
    selBtn.MouseButton1Click:Connect(function()
        if selBtn.Text == "LOADING..." then return end
        selBtn.Text = "LOADING..."; selBtn.TextColor3 = C.txt1; selectedInfo.Text = "File: " .. fileInfo.name
        task.spawn(function()
            local ok, msg = loadFile(fileInfo)
            if ok then
                selBtn.Text = "DONE"; selBtn.TextColor3 = C.ok; selBtn.BackgroundColor3 = Color3.fromRGB(225, 245, 235)
                totalLoaded += 1; statusInfo.Text = "LOADED: " .. tostring(totalLoaded); progText.Text = msg; progText.TextColor3 = C.ok
            else
                selBtn.Text = "FAIL"; selBtn.TextColor3 = C.warn; selBtn.BackgroundColor3 = Color3.fromRGB(250, 238, 215)
                progText.Text = tostring(msg); progText.TextColor3 = C.warn
            end
            task.wait(1.5); selBtn.Text = "SELECT"; selBtn.TextColor3 = C.txt0; selBtn.BackgroundColor3 = C.bg0
        end)
    end)
end

local function filterCards(query)
    query = tostring(query or ""):lower():gsub("^%s*", ""):gsub("%s*$", "")
    local anyVisible = false
    for _, entry in ipairs(allFileCards) do
        local vis = (query == "") or (entry.fileInfo.name:lower():find(query, 1, true) ~= nil) or (entry.fileInfo.path:lower():find(query, 1, true) ~= nil)
        entry.row.Visible = vis; if vis then anyVisible = true end
    end
    leftEmptyLbl.Visible = not anyVisible
end
leftSearchInput:GetPropertyChangedSignal("Text"):Connect(function() filterCards(leftSearchInput.Text) end)

local function setProgress(pct, text, filesCount, totalBytes)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(progBarFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(pct, 0, 1, 0)}):Play()
    progPercent.Text = math.floor(pct * 100) .. "%"
    if text then progText.Text = text end
    if filesCount ~= nil then filesInfo.Text = "FILES " .. tostring(filesCount) end
    if totalBytes ~= nil then mbInfo.Text = string.format("MB: %.2f", totalBytes / (1024 * 1024)) end
end

scanBtn.MouseButton1Click:Connect(function()
    if not scanBtn.Active then return end
    scanBtn.Text = "SCANNING..."; scanBtn.TextColor3 = C.txt1; scanBtn.Active = false; progText.TextColor3 = C.warn
    setProgress(0.1, "SCANNING...", 0, 0)
    for _, c in ipairs(leftFileScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
    allFileCards = {}; leftEmptyLbl.Visible = true; leftEmptyLbl.Text = "Memindai folder..."; totalLoaded = 0; statusInfo.Text = "LOADED: 0"
    task.spawn(function()
        setProgress(0.4, "SCANNING 40%...", 0, 0); task.wait(0.1)
        local found = scanAll(); local totalBytes = 0
        for _, f in ipairs(found) do totalBytes += (f.sizeBytes or 0) end
        setProgress(0.85, "LOADING FILES...", #found, totalBytes)
        for _, f in ipairs(found) do buildFileCard(f) end
        if #found == 0 then
            leftEmptyLbl.Visible = true; leftEmptyLbl.Text = "Tidak ditemukan file .rbxm"; setProgress(1, "NO FILES FOUND", 0, 0); progText.TextColor3 = C.warn
        else
            setProgress(1, "DONE — " .. #found .. " FILE(S)", #found, totalBytes); progText.TextColor3 = C.ok
        end
        scanBtn.Text = "SCAN"; scanBtn.TextColor3 = C.txt0; scanBtn.Active = true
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
Panel.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = true; dragStart = i.Position; startPos = Panel.Position end end)
Panel.InputChanged:Connect(function(i) if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then local d = i.Position - dragStart; Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y) end end)
Panel.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseButton1 then drag = false end end)

-- HOOKS (__namecall + require + GetObjects + LoadAsset)
task.spawn(function()
    if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" and type(checkcaller) == "function" then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod(); local args = {...}
            if not checkcaller() and method == "InvokeServer" and typeof(self) == "Instance" then
                if self.Name == "GetScriptSourceServerFunction" then
                    local target = tostring(args[1] or "")
                    for obj, src in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target and type(src) == "string" and src ~= "" then return src end
                    end
                elseif self.Name == "SaveScriptSourceServerFunction" then
                    local target, newSource = tostring(args[1] or ""), tostring(args[2] or "")
                    for obj, _ in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target then
                            SourceBridge.write(obj, newSource); break
                        end
                    end
                end
            end
            return oldNamecall(self, ...)
        end)
    end
    if type(hookfunction) == "function" then
        local targetRequire = (type(getrenv) == "function" and getrenv().require) or require
        if targetRequire then
            local oldRequire
            oldRequire = hookfunction(targetRequire, function(module)
                if typeof(module) == "Instance" and module:IsA("ModuleScript") then
                    local src = SourceBridge.read(module)
                    if type(src) == "string" and src ~= "" then
                        local fn = loadstring(src)
                        if fn then local ok, res = pcall(fn); if ok then return res end end
                    end
                end
                return oldRequire(module)
            end)
        end
        local oldGetObjects
        oldGetObjects = hookfunction(game.GetObjects, function(self, url, ...)
            local assetId = tostring(url or ""):match("%d+"); if assetId then triggerServerLoad(assetId) end
            local objects = oldGetObjects(self, url, ...)
            if type(objects) == "table" then
                for _, obj in ipairs(objects) do
                    pcall(function() injectAllScripts(obj, {}); ApplyStudioLiteProperties(obj); LoadAssetsToSLServer(obj) end)
                end
            end
            return objects
        end)
        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfunction(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then pcall(function() injectAllScripts(obj, {}); ApplyStudioLiteProperties(obj); LoadAssetsToSLServer(obj) end) end
                return obj
            end)
        end
    end
end)

togglePanel(false)
print("[IKYY Studio] RBXM Importer + SourceBridge + Play Anim " .. VERSION .. " loaded!")
