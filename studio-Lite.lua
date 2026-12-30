-- ==== IKYY BRIDGE IMPORTER (FULL UPDATED SINGLE-FILE) ====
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
local VERSION = "v21.1-FULL"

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

local totalLoaded = 0
local selectedFiles = {}

-- ════════════════════════════════
--   SOURCEBRIDGE (FULL)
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
        local ok, r = pcall(function() return typeof(obj) == "Instance" and isScriptClass(obj) end)
        return ok and r == true
    end
    B.isLuaSource = isLuaSource

    local function isSLInternalRoot(inst)
        if not CFG.HideSLInternals then return false end
        local ok, r = pcall(function()
            local n = inst.Name
            if type(n) ~= "string" or n:sub(1, 3) ~= "SL_" then return false end
            local p = inst.Parent
            return p ~= nil and isScriptClass(p)
        end)
        return ok and r == true
    end

    local function isSLInternal(inst)
        local cur = inst
        for _ = 1, 60 do
            if not cur then return false end
            if isSLInternalRoot(cur) then return true end
            cur = cur.Parent
        end
        return false
    end
    B.isSLInternal = isSLInternal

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
        s = s:gsub("<br%s*/?>", "\n"):gsub("<[^<>]*>", "")
        return s:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", "\""):gsub("&apos;", "'"):gsub("&amp;", "&")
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
    local captured = setmetatable({}, { __mode = "k" })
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
        if B._store then return B._store end
        local host = (type(ENV) == "table" and ENV) or _G
        local ok, cur = pcall(rawget, host, "ScriptStore")
        local t = (ok and type(cur) == "table") and cur or setmetatable({}, { __mode = "k" })
        if t ~= cur then pcall(rawset, host, "ScriptStore", t) end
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
        if Session.cache[scr] ~= nil then
            return Session.cache[scr] or nil, Session.kind[scr] or "UNAVAILABLE"
        end
        for _, p in ipairs(PROVIDERS) do
            local ok, text, kind = pcall(p, scr)
            if ok and usableSource(text) then
                text = rejectGeneratedFailure(text)
                if text then
                    Session.cache[scr], Session.kind[scr] = text, kind or "BRIDGE"
                    return text, Session.kind[scr]
                end
            end
        end
        Session.cache[scr], Session.kind[scr] = false, "UNAVAILABLE"
        return nil, "UNAVAILABLE"
    end

    function B.write(scr, text)
        if not isLuaSource(scr) or type(text) ~= "string" then return end
        local clean = text:gsub("%z*$", "")
        B.store()[scr] = clean
        _G.MA_IMPORTER_SOURCES[scr] = clean
        Session.cache[scr], Session.kind[scr] = clean, "STORE"
    end

    function B.collectScripts(root)
        local list, skipped = {}, 0
        if not root then return list, skipped end
        if isLuaSource(root) then
            if isSLInternal(root) then skipped += 1 else list[1] = root end
        end
        local ok, desc = pcall(function() return root:GetDescendants() end)
        if ok then
            for _, d in ipairs(desc) do
                if isScriptClass(d) then
                    if isSLInternal(d) then skipped += 1 else list[#list + 1] = d end
                end
            end
        end
        return list, skipped
    end

    function B.capture(scr, text)
        if not isLuaSource(scr) or type(text) ~= "string" then return false end
        captured[scr] = text
        B.write(scr, text)
        return true
    end

    function B.diagnose(root)
        ensureUniverse()
        local list, skipped = B.collectScripts(root)
        local found, missing = 0, 0
        for _, s in ipairs(list) do
            local src = B.read(s)
            if src and #src > 0 then found += 1 else missing += 1 end
        end
        return { total = #list, skipped = skipped, found = found, missing = missing }
    end

    return B
end)()

-- ════════════════════════════════
--   RBXLIMPORTER (FULL LZ4 + ZSTD + BRIDGE STORE)
-- ════════════════════════════════
local RBXLImporter = (function()
    if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
        return {
            unsupported = "buffer/bit32 tidak tersedia",
            EXT_ALL = { rbxl = true, rbxlx = true, rbxm = true, rbxmx = true },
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
        S.copyMatch = copyMatch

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

        local function highbit(x) local n = 0; while x > 1 do x = rshift(x, 1); n += 1 end; return n end
        local LL_BASE, LL_BITS, ML_BASE, ML_BITS = {}, {}, {}, {}
        do
            for i = 0, 15 do LL_BASE[i] = i; LL_BITS[i] = 0 end
            local lb = {16,18,20,22,24,28,32,40,48,64,128,256,512,1024,2048,4096,8192,16384,32768,65536}
            local lbits = {1,1,1,1,2,2,3,3,4,6,7,8,9,10,11,12,13,14,15,16}
            for i = 1, 20 do LL_BASE[15 + i] = lb[i]; LL_BITS[15 + i] = lbits[i] end
            for i = 0, 31 do ML_BASE[i] = i + 3; ML_BITS[i] = 0 end
            local mb = {35,37,39,41,43,47,51,59,67,83,99,131,259,515,1027,2051,4099,8195,16387,32771,65539}
            local mbits = {1,1,1,1,2,2,3,3,4,4,5,7,8,9,10,11,12,13,14,15,16}
            for i = 1, 21 do ML_BASE[31 + i] = mb[i]; ML_BITS[31 + i] = mbits[i] end
        end
        local LL_DEFAULT = {[0]=4,3,2,2,2,2,2,2,2,2,2,2,2,1,1,1,2,2,2,2,2,2,2,2,2,3,2,1,1,1,1,1,-1,-1,-1,-1}
        local OF_DEFAULT = {[0]=1,1,1,1,1,1,2,2,2,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,-1,-1,-1,-1,-1}
        local ML_DEFAULT = {[0]=1,4,3,2,2,2,2,2,2}; for i = 9, 45 do ML_DEFAULT[i] = 1 end; for i = 46, 52 do ML_DEFAULT[i] = -1 end

        local function buildFSE(norm, maxSym, al)
            local size = lshift(1, al); local symAt, nextState = {}, {}; local high = size - 1
            for s = 0, maxSym do local c = norm[s] or 0; if c == -1 then symAt[high] = s; high -= 1; nextState[s] = 1 else nextState[s] = c end end
            local step = rshift(size, 1) + rshift(size, 3) + 3; local mask = size - 1; local pos = 0
            for s = 0, maxSym do local c = norm[s] or 0; for _ = 1, c do symAt[pos] = s; pos = band(pos + step, mask); while pos > high do pos = band(pos + step, mask) end end end
            local sym, nb, base = {}, {}, {}
            for u = 0, size - 1 do local s = symAt[u]; if s == nil then error("ZSTD: FSE tidak valid", 0) end; local ns = nextState[s]; nextState[s] = ns + 1; local bits = al - highbit(ns); sym[u + 1], nb[u + 1], base[u + 1] = s, bits, lshift(ns, bits) - size end
            return {al = al, sym = sym, nb = nb, base = base}
        end
        local PREDEF = {}
        local function predefined(kind) local t = PREDEF[kind]; if t then return t end; t = (kind == "ll") and buildFSE(LL_DEFAULT, 35, 6) or (kind == "of" and buildFSE(OF_DEFAULT, 28, 5) or buildFSE(ML_DEFAULT, 52, 6)); PREDEF[kind] = t; return t end
        local function rleTable(symbol) return {al = 0, sym = {symbol}, nb = {0}, base = {0}} end
        local function fwdBits(src, pos, bitPos, n, limit) local p = pos + rshift(bitPos, 3); local sh = band(bitPos, 7); local b0 = (p < limit) and readu8(src, p) or 0; local b1 = (p + 1 < limit) and readu8(src, p + 1) or 0; local b2 = (p + 2 < limit) and readu8(src, p + 2) or 0; return band(rshift(b0 + b1 * 256 + b2 * 65536, sh), MASK[n]) end
        local function readFSE(src, pos, limit, maxSym, maxAL)
            local al = fwdBits(src, pos, 0, 4, limit) + 5; if al > maxAL then error("ZSTD: FSE besar", 0) end
            local bitPos, remaining, threshold, nbBits = 4, lshift(1, al) + 1, lshift(1, al), al + 1; local norm, sym, prev0 = {}, 0, false
            while remaining > 1 and sym <= maxSym do
                if prev0 then local rep; repeat rep = fwdBits(src, pos, bitPos, 2, limit); bitPos += 2; sym += rep until rep ~= 3 end
                local mx = (2 * threshold - 1) - remaining; local v = fwdBits(src, pos, bitPos, nbBits, limit); local count
                if band(v, threshold - 1) < mx then count = band(v, threshold - 1); bitPos += nbBits - 1 else count = v; if count >= threshold then count -= mx end; bitPos += nbBits end
                count -= 1; remaining -= (count < 0 and 1 or count); norm[sym] = count; sym += 1; prev0 = (count == 0)
                while remaining < threshold do nbBits -= 1; threshold = rshift(threshold, 1) end
            end
            return buildFSE(norm, sym - 1, al), pos + rshift(bitPos + 7, 3)
        end
        local function initBack(buf, start, size) local last = readu8(buf, start + size - 1); local hb = 7; while band(rshift(last, hb), 1) == 0 do hb -= 1 end; return (size - 1) * 8 + hb end
        local function readBack(buf, start, bp, n)
            if n == 0 then return 0, bp end; local lo = bp - n
            if lo >= 0 then
                local p = start + rshift(lo, 3); local sh = band(lo, 7); local need = sh + n; local v = readu8(buf, p)
                if need > 8 then v += readu8(buf, p + 1) * 256 end; if need > 16 then v += readu8(buf, p + 2) * 65536 end; if need > 24 then v += readu8(buf, p + 3) * 16777216 end
                if need <= 32 then return band(rshift(v, sh), MASK[n]), lo end
                v += readu8(buf, p + 4) * 4294967296; return floor(v / POW2[sh]) % POW2[n], lo
            end
            if bp <= 0 then return 0, lo end
            local v = readu8(buf, start); if bp > 8 then v += readu8(buf, start + 1) * 256 end; if bp > 16 then v += readu8(buf, start + 2) * 65536 end; if bp > 24 then v += readu8(buf, start + 3) * 16777216 end
            return band(v, MASK[bp]) * POW2[-lo], lo
        end
        local function decodeFSEWeights(buf, pos, compSize)
            local limit = pos + compSize; local tab, p2 = readFSE(buf, pos, limit, 255, 6); local sStart, sSize = p2, limit - p2; local bp = initBack(buf, sStart, sSize)
            local al = tab.al; local sym, nbA, baseA = tab.sym, tab.nb, tab.base; local s1, s2; s1, bp = readBack(buf, sStart, bp, al); s2, bp = readBack(buf, sStart, bp, al)
            local weights, nw, v = {}, 0
            while true do
                weights[nw] = sym[s1 + 1]; nw += 1; v, bp = readBack(buf, sStart, bp, nbA[s1 + 1]); s1 = baseA[s1 + 1] + v
                if bp < 0 then weights[nw] = sym[s2 + 1]; nw += 1; break end
                weights[nw] = sym[s2 + 1]; nw += 1; v, bp = readBack(buf, sStart, bp, nbA[s2 + 1]); s2 = baseA[s2 + 1] + v
                if bp < 0 then weights[nw] = sym[s1 + 1]; nw += 1; break end
            end
            return weights, nw
        end
        local function huffFromWeights(weights, nw)
            local total = 0; for i = 0, nw - 1 do local w = weights[i]; if w > 0 then total += lshift(1, w - 1) end end
            local maxBits = highbit(total) + 1; local left = lshift(1, maxBits) - total; weights[nw] = highbit(left) + 1; local ns = nw + 1
            local rankCount, rankStart = {}, {}; for w = 1, maxBits do rankCount[w] = 0 end; for i = 0, ns - 1 do local w = weights[i]; if w > 0 then rankCount[w] += 1 end end
            local acc = 0; for w = 1, maxBits do rankStart[w] = acc; acc += rankCount[w] * lshift(1, w - 1) end
            local hsym, hnb = {}, {}
            for i = 0, ns - 1 do local w = weights[i]; if w > 0 then local len = lshift(1, w - 1); local st = rankStart[w]; local nb = maxBits + 1 - w; for u = st, st + len - 1 do hsym[u + 1] = i; hnb[u + 1] = nb end; rankStart[w] = st + len end end
            return {maxBits = maxBits, sym = hsym, nb = hnb}
        end
        local function readHuffTree(buf, pos)
            local hb = readu8(buf, pos); local weights, nw, consumed
            if hb >= 128 then nw = hb - 127; weights = {}; for i = 0, nw - 1 do local byte = readu8(buf, pos + 1 + rshift(i, 1)); weights[i] = (band(i, 1) == 0) and rshift(byte, 4) or band(byte, 15) end; consumed = 1 + rshift(nw + 1, 1)
            else weights, nw = decodeFSEWeights(buf, pos + 1, hb); consumed = 1 + hb end
            return huffFromWeights(weights, nw), consumed
        end
        local function decodeHuffStream(buf, start, size, huff, out, outOff, count)
            local bp = initBack(buf, start, size); local maxBits = huff.maxBits; local hsym, hnb = huff.sym, huff.nb; local mask = MASK[maxBits]
            for i = 0, count - 1 do
                local lo = bp - maxBits; local v
                if lo >= 0 then local p = start + rshift(lo, 3); local x = readu8(buf, p) + readu8(buf, p + 1) * 256 + readu8(buf, p + 2) * 65536; v = band(rshift(x, band(lo, 7)), mask)
                elseif bp > 0 then local x = readu8(buf, start) + readu8(buf, start + 1) * 256; v = band(x, MASK[bp]) * POW2[-lo] else v = 0 end
                local idx = v + 1; writeu8(out, outOff + i, hsym[idx]); bp -= hnb[idx]
            end
        end
        local function decodeLiterals(buf, pos, ctx)
            local b0 = readu8(buf, pos); local ltype = band(b0, 3); local sf = band(rshift(b0, 2), 3)
            if ltype <= 1 then
                local regen, hdr = (sf == 0 or sf == 2) and rshift(b0, 3) or (sf == 1 and (rshift(b0, 4) + readu8(buf, pos + 1) * 16) or (rshift(b0, 4) + readu8(buf, pos + 1) * 16 + readu8(buf, pos + 2) * 4096)), (sf == 0 or sf == 2) and 1 or (sf == 1 and 2 or 3)
                if ltype == 0 then return buf, pos + hdr, regen, pos + hdr + regen end
                local tmp = bcreate(regen > 0 and regen or 1); if regen > 0 then bfill(tmp, 0, readu8(buf, pos + hdr), regen) end; return tmp, 0, regen, pos + hdr + 1
            end
            local hdr, regen, comp, nstreams
            if sf <= 1 then local v = b0 + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536; hdr, regen, comp, nstreams = 3, band(rshift(v, 4), 1023), band(rshift(v, 14), 1023), (sf == 0) and 1 or 4
            elseif sf == 2 then local v = readu32(buf, pos); hdr, regen, comp, nstreams = 4, band(rshift(v, 4), 16383), band(rshift(v, 18), 16383), 4
            else local v0, v1 = readu32(buf, pos), readu8(buf, pos + 4); hdr, regen, comp, nstreams = 5, band(rshift(v0, 4), 262143), rshift(v0, 22) + v1 * 1024, 4 end
            local sStart, sSize = pos + hdr, comp; local huff
            if ltype == 2 then local used; huff, used = readHuffTree(buf, sStart); sStart += used; sSize = comp - used; ctx.huff = huff else huff = ctx.huff end
            local out = ctx.lit; if not out or buffer.len(out) < regen then out = bcreate(regen < 131072 and 131072 or regen); ctx.lit = out end
            if nstreams == 1 then decodeHuffStream(buf, sStart, sSize, huff, out, 0, regen)
            else
                local s1, s2, s3 = readu16(buf, sStart), readu16(buf, sStart + 2), readu16(buf, sStart + 4)
                local s4 = sSize - 6 - s1 - s2 - s3; local seg = floor((regen + 3) / 4); local p = sStart + 6
                decodeHuffStream(buf, p, s1, huff, out, 0, seg); decodeHuffStream(buf, p + s1, s2, huff, out, seg, seg)
                decodeHuffStream(buf, p + s1 + s2, s3, huff, out, seg * 2, seg); decodeHuffStream(buf, p + s1 + s2 + s3, s4, huff, out, seg * 3, regen - seg * 3)
            end
            return out, 0, regen, pos + hdr + comp
        end
        local function pickTable(mode, kind, buf, pos, limit, maxSym, maxAL, ctx)
            local t = (mode == 0) and predefined(kind) or (mode == 1 and rleTable(readu8(buf, pos)) or (mode == 2 and select(1, readFSE(buf, pos, limit, maxSym, maxAL)) or ctx[kind]))
            if mode == 1 then pos += 1 elseif mode == 2 then _, pos = readFSE(buf, pos, limit, maxSym, maxAL) end
            ctx[kind] = t; return t, pos
        end
        local function decodeBlock(buf, pos, blockEnd, dst, dp, dLen, ctx)
            local litBuf, litOff, litLen; litBuf, litOff, litLen, pos = decodeLiterals(buf, pos, ctx)
            local b0 = readu8(buf, pos); pos += 1; local nbSeq = b0 == 0 and 0 or (b0 < 128 and b0 or (b0 < 255 and ((b0 - 128) * 256 + readu8(buf, pos)) or (readu8(buf, pos) + readu8(buf, pos + 1) * 256 + 32512)))
            if b0 >= 128 and b0 < 255 then pos += 1 elseif b0 >= 255 then pos += 2 end
            local lp = 0
            if nbSeq > 0 then
                local modes = readu8(buf, pos); pos += 1; local ll, of, ml
                ll, pos = pickTable(rshift(modes, 6), "ll", buf, pos, blockEnd, 35, 9, ctx)
                of, pos = pickTable(band(rshift(modes, 4), 3), "of", buf, pos, blockEnd, 31, 8, ctx)
                ml, pos = pickTable(band(rshift(modes, 2), 3), "ml", buf, pos, blockEnd, 52, 9, ctx)
                local sStart, sSize = pos, blockEnd - pos; local bp = initBack(buf, sStart, sSize)
                local sLL, sOF, sML; sLL, bp = readBack(buf, sStart, bp, ll.al); sOF, bp = readBack(buf, sStart, bp, of.al); sML, bp = readBack(buf, sStart, bp, ml.al)
                local rep1, rep2, rep3 = ctx.rep1, ctx.rep2, ctx.rep3
                for i = 1, nbSeq do
                    local ofCode, mlCode, llCode = of.sym[sOF + 1], ml.sym[sML + 1], ll.sym[sLL + 1]
                    local v, ofv, mlen, llen
                    v, bp = readBack(buf, sStart, bp, ofCode); ofv = POW2[ofCode] + v
                    v, bp = readBack(buf, sStart, bp, ML_BITS[mlCode]); mlen = ML_BASE[mlCode] + v
                    v, bp = readBack(buf, sStart, bp, LL_BITS[llCode]); llen = LL_BASE[llCode] + v
                    local off = ofv > 3 and (ofv - 3) or (llen == 0 and (ofv == 1 and rep2 or (ofv == 2 and rep3 or rep1 - 1)) or (ofv == 1 and rep1 or (ofv == 2 and rep2 or rep3)))
                    if ofv > 3 then rep3, rep2, rep1 = rep2, rep1, off elseif llen == 0 or ofv ~= 1 then rep3, rep2, rep1 = rep2, rep1, off end
                    if llen > 0 then bcopy(dst, dp, litBuf, litOff + lp, llen); lp += llen; dp += llen end
                    copyMatch(dst, dp, off, mlen); dp += mlen
                    if i < nbSeq then
                        v, bp = readBack(buf, sStart, bp, ll.nb[sLL + 1]); sLL = ll.base[sLL + 1] + v
                        v, bp = readBack(buf, sStart, bp, ml.nb[sML + 1]); sML = ml.base[sML + 1] + v
                        v, bp = readBack(buf, sStart, bp, of.nb[sOF + 1]); sOF = of.base[sOF + 1] + v
                    end
                end
                ctx.rep1, ctx.rep2, ctx.rep3 = rep1, rep2, rep3
            end
            local rest = litLen - lp; if rest > 0 then bcopy(dst, dp, litBuf, litOff + lp, rest); dp += rest end
            return dp
        end
        function S.zstd(src, sOff, sLen, dLen, stopAt)
            local buf = bcreate(sLen + 8); bcopy(buf, 0, src, sOff, sLen)
            if stopAt and stopAt + 131072 < dLen then dLen = stopAt + 131072 end
            local dst = bcreate(dLen > 0 and dLen or 1); local pos, dp = 0, 0
            while pos + 4 <= sLen and dp < dLen do
                local magic = readu32(buf, pos)
                if magic == 4247762216 then
                    local fhd = readu8(buf, pos + 4); pos += 5
                    local fcsFlag, single, hasSum, didFlag = rshift(fhd, 6), band(rshift(fhd, 5), 1), band(rshift(fhd, 2), 1), band(fhd, 3)
                    if single == 0 then pos += 1 end
                    if didFlag == 1 then pos += 1 elseif didFlag == 2 then pos += 2 elseif didFlag == 3 then pos += 4 end
                    if fcsFlag == 0 then if single == 1 then pos += 1 end elseif fcsFlag == 1 then pos += 2 elseif fcsFlag == 2 then pos += 4 else pos += 8 end
                    local ctx = {rep1 = 1, rep2 = 4, rep3 = 8}
                    while true do
                        local h = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536; pos += 3
                        local last, btype, bsize = band(h, 1), band(rshift(h, 1), 3), rshift(h, 3)
                        if btype == 0 then bcopy(dst, dp, buf, pos, bsize); dp += bsize; pos += bsize
                        elseif btype == 1 then if bsize > 0 then bfill(dst, dp, readu8(buf, pos), bsize) end; dp += bsize; pos += 1
                        elseif btype == 2 then dp = decodeBlock(buf, pos, pos + bsize, dst, dp, dLen, ctx); pos += bsize
                        else error("ZSTD: blok tidak dikenal", 0) end
                        if last == 1 then break end
                        if stopAt and dp >= stopAt then return dst end
                    end
                    if hasSum == 1 then pos += 4 end
                elseif band(magic, 4294967280) == 407710288 then pos += 8 + readu32(buf, pos + 4)
                else error("ZSTD: magic tidak dikenal", 0) end
            end
            return dst
        end
        function S.decompress(src, sOff, sLen, dLen, stopAt)
            return (sLen >= 4 and readu32(src, sOff) == 4247762216) and S.zstd(src, sOff, sLen, dLen, stopAt) or S.lz4(src, sOff, sLen, dLen, stopAt)
        end
    end

    local M = {
        EXT_ALL = { rbxl = true, rbxlx = true, rbxm = true, rbxmx = true },
        S = S,
    }
    function M.setEnv(t)
        for k, v in pairs(t or {}) do
            if type(v) == "function" then S.X[k] = v end
        end
    end
    function M.scanFiles(dirs, maxDepth, extSet)
        maxDepth = maxDepth or 3
        local exts = extSet or M.EXT_ALL
        local out, seen = {}, {}
        local function visit(dir, depth)
            local lf = S.fn("listfiles"); if not lf then return end
            local ok, list = pcall(lf, dir); if not ok or type(list) ~= "table" then return end
            for _, p in ipairs(list) do
                local isf = S.fn("isfolder")
                local isFolder = isf and (pcall(isf, p) and isf(p) == true) or false
                if isFolder then
                    if depth < maxDepth then visit(p, depth + 1) end
                else
                    local ext = string.match(p, "%.(%w+)$")
                    if ext and exts[string.lower(ext)] and not seen[p] then
                        seen[p] = true
                        out[#out + 1] = {
                            path = p,
                            name = string.match(p, "([^/\\]+)$") or p,
                            ext = string.lower(ext),
                        }
                    end
                end
            end
        end
        for _, d in ipairs(dirs) do visit(d, 0) end
        table.sort(out, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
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
        getcustomasset = getFn("getcustomasset") or getFn("getsynasset"),
        gethiddenproperty = getFn("gethiddenproperty"),
    })
end)

-- ════════════════════════════════
--   RBXM BINARY SOURCE PARSER
-- ════════════════════════════════
local function Buffer(str)
    local S = { Offset = 0, Source = str or "", Length = #(str or "") }
    function S:read(len, shift)
        len = len or 1; shift = (shift == nil) and true or shift
        if len <= 0 then return "" end
        local d = string.sub(self.Source, self.Offset + 1, self.Offset + len)
        if shift then self.Offset = math.clamp(self.Offset + len, 0, self.Length) end
        return d
    end
    function S:seek(len) self.Offset = math.clamp(self.Offset + (len or 0), 0, self.Length) end
    function S:readNumber(fmt, shift)
        local sz = string.packsize(fmt or "I1")
        local c = self:read(sz, shift)
        return (#c < sz) and 0 or string.unpack(fmt or "I1", c)
    end
    return S
end

local function transformInt(x) return (x % 2 == 0) and (x / 2) or (-(x + 1) / 2) end
local function rbxF32(x) return string.unpack(">f", string.pack(">I4", bit32.rrotate(x, 1))) end
local basicTypes = {}
function basicTypes.String(b) local len = b:readNumber("<I4"); return len <= 0 and "" or b:read(len) end
function basicTypes.Int32(b) return transformInt(b:readNumber(">I4")) end
function basicTypes.Int64(b) return transformInt(b:readNumber(">I8")) end
function basicTypes.Float32(b) return rbxF32(b:readNumber(">I4")) end
function basicTypes.Float64(b) return b:readNumber("<d") end
function basicTypes.InterleaveArrayWithSize(b, count, sizeof)
    if count < 0 then return Buffer("") end
    local stream = b:read(count * sizeof); local out = table.create(count)
    for i = 1, count do
        local chunk = table.create(sizeof)
        for s = 0, sizeof - 1 do local bp = i + (count * s); chunk[s + 1] = string.sub(stream, bp, bp) end
        out[i] = table.concat(chunk)
    end
    return Buffer(table.concat(out))
end
function basicTypes.Int32Array(b, count) if count < 1 then return {} end; local o = table.create(count); local s = basicTypes.InterleaveArrayWithSize(b, count, 4); for i = 1, count do o[i] = basicTypes.Int32(s) end; return o end
function basicTypes.Int64Array(b, count) if count < 1 then return {} end; local o = table.create(count); local s = basicTypes.InterleaveArrayWithSize(b, count, 8); for i = 1, count do o[i] = basicTypes.Int64(s) end; return o end
function basicTypes.RbxF32Array(b, count) if count < 1 then return {} end; local o = table.create(count); local s = basicTypes.InterleaveArrayWithSize(b, count, 4); for i = 1, count do o[i] = basicTypes.Float32(s) end; return o end
function basicTypes.RefArray(b, count) if count < 1 then return {} end; local o = table.create(count); local refs = basicTypes.Int32Array(b, count); local last = 0; for i = 1, count do local r = last + (refs[i] or 0); o[i] = r; last = r end; return o end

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

local function zstdViaJson(stream)
    local ok, res = pcall(function()
        return buffer.tostring(HttpService:JSONDecode('{"m":null,"t":"buffer","zbase64":"' .. b64encode(stream) .. '"}'))
    end)
    if ok then return res end
    local src = buffer.fromstring(stream)
    return buffer.tostring(RBXLImporter.S.zstd(src, 0, #stream, 4 * 1024 * 1024))
end

local function parseRBXMForSources(data)
    local sources = {}; local rb = Buffer(data)
    if rb:read(8) ~= "<roblox!" or rb:read(6) ~= string.char(137, 255, 13, 10, 26, 10) then return sources end
    if rb:read(2) ~= string.char(0, 0) then return sources end
    rb:readNumber("<i4"); rb:readNumber("<i4")
    if rb:read(8) ~= string.char(0, 0, 0, 0, 0, 0, 0, 0) then return sources end
    local classRefs, virtualInstances, chunkInfo = {}, {}, {}; local _EC = "END" .. string.char(0)
    local valid = { [_EC] = true, INST = true, META = true, PRNT = true, PROP = true, SIGN = true, SSTR = true }
    for k in pairs(valid) do chunkInfo[k] = {} end
    local last
    repeat
        local hdr = rb:read(4); if not valid[hdr] then return sources end
        local lz4Hdr = rb:read(16, false)
        local comp = string.unpack("<I4", string.sub(lz4Hdr, 1, 4))
        local decomp = string.unpack("<I4", string.sub(lz4Hdr, 5, 8))
        local zchk = string.sub(lz4Hdr, 13, 16)
        local payload
        if comp == 0 then payload = rb:read(decomp + 12)
        elseif zchk == string.char(40, 181, 47, 253) then rb:seek(12); payload = zstdViaJson(rb:read(comp))
        else
            local raw = rb:read(comp + 12)
            local okL, dec = pcall(function()
                return buffer.tostring(RBXLImporter.S.lz4(buffer.fromstring(raw), 12, comp, decomp))
            end)
            payload = okL and dec or ""
        end
        last = { Header = hdr, Data = Buffer(payload) }
        table.insert(chunkInfo[hdr], last)
    until last.Header == _EC

    for _, chunk in ipairs(chunkInfo.INST) do
        local buf = chunk.Data; local classID = buf:readNumber("<I4"); local className = basicTypes.String(buf)
        if buf:read(1) == "\1" then return sources end
        local count = buf:readNumber("<I4"); local refs = basicTypes.RefArray(buf, count)
        classRefs[classID] = { Name = className, Sizeof = count, Refs = refs }
        for _, ref in ipairs(refs) do
            virtualInstances[ref] = { ClassName = className, Ref = ref, Properties = {}, Children = {} }
        end
    end

    for _, chunk in ipairs(chunkInfo.PROP) do
        local buf = chunk.Data; local classID = buf:readNumber("<I4"); local cr = classRefs[classID]
        if cr then
            local refs, sizeof, name = cr.Refs, cr.Sizeof, basicTypes.String(buf)
            if string.byte(buf:read(1, false) or "\0") == 0x1E then buf:seek(1) end
            local tb = buf:read(1)
            if #tb > 0 then
                local tid = string.byte(tb); local props = {}
                if tid == 0x01 or tid == 0x1D then for i = 1, sizeof do props[i] = basicTypes.String(buf) end
                elseif tid == 0x02 then for i = 1, sizeof do props[i] = buf:read(1) ~= string.char(0) end
                elseif tid == 0x03 then props = basicTypes.Int32Array(buf, sizeof)
                elseif tid == 0x04 then props = basicTypes.RbxF32Array(buf, sizeof)
                elseif tid == 0x05 then for i = 1, sizeof do props[i] = basicTypes.Float64(buf) end
                elseif tid == 0x13 then props = basicTypes.RefArray(buf, sizeof) end
                if name == "Source" or name == "ContentText" or name == "Name" then
                    for i, v in ipairs(refs) do if virtualInstances[v] and props[i] ~= nil then virtualInstances[v].Properties[name] = props[i] end end
                end
            end
        end
    end

    for _, chunk in ipairs(chunkInfo.PRNT) do
        local buf = chunk.Data
        if buf:read(1) == string.char(0) then
            local count = buf:readNumber("<I4"); local cr = basicTypes.RefArray(buf, count); local pr = basicTypes.RefArray(buf, count)
            for i = 1, count do
                local child, parent = virtualInstances[cr[i]], virtualInstances[pr[i]]
                if child and parent then table.insert(parent.Children, child) end
            end
        end
    end

    local hasParent = {}
    for _, inst in pairs(virtualInstances) do
        for _, ch in ipairs(inst.Children) do hasParent[ch.Ref] = true end
    end

    local function walk(node, path)
        local src = node.Properties.Source or node.Properties.ContentText
        if type(src) == "string" and #src > 0 then sources[path] = src end
        for _, ch in ipairs(node.Children) do
            walk(ch, path .. "." .. ch.ClassName .. ":" .. (ch.Properties.Name or "unnamed"))
        end
    end
    for _, inst in pairs(virtualInstances) do
        if not hasParent[inst.Ref] then walk(inst, inst.ClassName .. ":" .. (inst.Properties.Name or "root")) end
    end
    return sources
end

-- ════════════════════════════════
--   STUDIO LITE + IMPORT ENGINE
-- ════════════════════════════════
local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")
local SL_CACHE    = {}

local function triggerServerLoad(idStr)
    if not serverFuncs or not idStr or idStr == "" then return end
    local id = tostring(idStr):match("%d+")
    if id then pcall(function() serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(id)) end) end
end

local function injectStudioLiteUI(scr, sourceMap)
    if not scr or not scr:IsA("LuaSourceContainer") then return end
    local realSource = (sourceMap and sourceMap[scr.ClassName .. ":" .. scr.Name]) or SourceBridge.read(scr)
    if type(realSource) == "string" and #realSource > 0 then
        realSource = realSource:gsub("%z*$", "")
    else
        realSource = "-- [IKYY Importer] Source tidak ditemukan."
    end
    SourceBridge.write(scr, realSource)

    local uiText = (#realSource > 150000)
        and (string.sub(realSource, 1, 150000) .. "\n\n... [TERPOTONG]")
        or realSource

    local tb = scr:FindFirstChild("SL_CodeTextBox")
    if tb then
        pcall(function() tb.Text = uiText end)
        return
    end
    if not serverFuncs then return end
    local map = {
        Script = "InsertScriptScript",
        LocalScript = "InsertLocalScriptLocalScript",
        ModuleScript = "InsertModuleScriptModuleScript",
    }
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
    if SL_CACHE[assetName] then
        pcall(function()
            for _, c in ipairs(SL_CACHE[assetName]) do c:Clone().Parent = scr end
            local codeBox = scr:FindFirstChild("SL_CodeTextBox")
            if codeBox then codeBox.Text = uiText end
        end)
    end
end

local function applyPropsAndAssets(root, sourceMap)
    local scripts = {}
    if root:IsA("LuaSourceContainer") then table.insert(scripts, root) end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("LuaSourceContainer") then table.insert(scripts, d) end
        pcall(function()
            if d:IsA("BasePart") then d.Anchored = true end
            if d:IsA("MeshPart") then triggerServerLoad(d.MeshId); triggerServerLoad(d.TextureID)
            elseif d:IsA("Decal") or d:IsA("Texture") then triggerServerLoad(d.Texture)
            elseif d:IsA("SpecialMesh") then triggerServerLoad(d.MeshId); triggerServerLoad(d.TextureId)
            elseif d:IsA("UnionOperation") or d:IsA("PartOperation") then triggerServerLoad(d.AssetId) end
        end)
    end
    for _, s in ipairs(scripts) do
        pcall(injectStudioLiteUI, s, sourceMap)
        task.wait(0.01)
    end
end

local function importFile(fileInfo)
    local data = RBXLImporter.readFile(fileInfo.path)
    if not data or #data == 0 then return false, "readfile gagal" end
    local sourceMap = parseRBXMForSources(data)

    local objs
    if type(getcustomasset) == "function" then
        local okA, aid = pcall(getcustomasset, fileInfo.path)
        if okA and aid then
            local okO, res = pcall(function() return game:GetObjects(aid) end)
            if okO and type(res) == "table" and #res > 0 then objs = res end
        end
    end
    if not objs then
        local okO, res = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
        if okO and type(res) == "table" and #res > 0 then objs = res end
    end
    if not objs then return false, "GetObjects gagal" end

    local count = 0
    for _, obj in ipairs(objs) do
        pcall(function()
            obj.Parent = obj:IsA("Service") and ReplicatedStorage or workspace
            applyPropsAndAssets(obj, sourceMap)
            count += 1
        end)
    end
    return true, string.format("%d obj (Bridge Sync)", count)
end

local SCAN_DIRS = {
    "ZADataStorage/Copy Map",
    "workspace",
    "Delta/workspace",
    "delta/workspace",
    "Android/Delta/workspace",
    "/sdcard/Delta/workspace",
    ".",
}

-- ════════════════════════════════
--   UI PANEL (FITUR BARU SAJA)
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer" }) do
    local old = CoreDest:FindFirstChild(name); if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = CoreDest
SourceBridge.setGui(ScreenGui)

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p end
local function stroke(p, col, th) local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton")
    b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10; b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent
    return b
end
local function mkLbl(parent, txt, sz, pos, col, fs, font, xa)
    local l = Instance.new("TextLabel")
    l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1; l.Text = txt
    l.TextColor3 = col or C.txt0; l.TextSize = fs or 10; l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd
    l.ZIndex = 18; l.Parent = parent
    return l
end

local ToolbarBtn = mkBtn(ScreenGui, "", UDim2.new(0, 76, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); stroke(ToolbarBtn, C.border, 1.2)
local tbIcon = Instance.new("ImageLabel")
tbIcon.Size = UDim2.new(0, 16, 0, 16); tbIcon.Position = UDim2.new(0, 7, 0.5, -8)
tbIcon.BackgroundTransparency = 1; tbIcon.Image = "rbxassetid://6031280882"; tbIcon.ImageColor3 = C.txt0; tbIcon.ZIndex = 19; tbIcon.Parent = ToolbarBtn
mkLbl(ToolbarBtn, "IKYY", UDim2.new(1, -28, 1, 0), UDim2.new(0, 26, 0, 0), C.txt0, 10, Enum.Font.GothamBold)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 360, 0, 360); Panel.Position = UDim2.new(0.5, -180, 0.5, -180)
Panel.BackgroundColor3 = C.bg1; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); stroke(Panel, C.border, 1.5)

local hdIcon = Instance.new("ImageLabel")
hdIcon.Size = UDim2.new(0, 18, 0, 18); hdIcon.Position = UDim2.new(0, 12, 0, 12)
hdIcon.BackgroundTransparency = 1; hdIcon.Image = "rbxassetid://6031280882"; hdIcon.ImageColor3 = C.txt0; hdIcon.ZIndex = 18; hdIcon.Parent = Panel
mkLbl(Panel, "IKYY BRIDGE IMPORTER", UDim2.new(1, -80, 0, 18), UDim2.new(0, 35, 0, 10), C.txt0, 12, Enum.Font.GothamBold)
mkLbl(Panel, "RBXL / RBXM + SOURCEBRIDGE (" .. VERSION .. ")", UDim2.new(1, -80, 0, 11), UDim2.new(0, 35, 0, 27), C.txt2, 8)

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1)

local searchBoxBg = Instance.new("Frame")
searchBoxBg.Size = UDim2.new(1, -24, 0, 28); searchBoxBg.Position = UDim2.new(0, 12, 0, 46)
searchBoxBg.BackgroundColor3 = C.bg2; searchBoxBg.BorderSizePixel = 0; searchBoxBg.ZIndex = 17; searchBoxBg.Parent = Panel
corner(searchBoxBg, 7); stroke(searchBoxBg, C.border, 1.2)
local searchInput = Instance.new("TextBox")
searchInput.Size = UDim2.new(1, -14, 1, 0); searchInput.Position = UDim2.new(0, 7, 0, 0)
searchInput.BackgroundTransparency = 1; searchInput.PlaceholderText = "Cari .rbxl / .rbxlx / .rbxm / .rbxmx..."
searchInput.PlaceholderColor3 = C.txt3; searchInput.TextColor3 = C.txt0; searchInput.Font = Enum.Font.Gotham
searchInput.TextSize = 10; searchInput.TextXAlignment = Enum.TextXAlignment.Left; searchInput.ClearTextOnFocus = false
searchInput.ZIndex = 18; searchInput.Parent = searchBoxBg

local fileScroll = Instance.new("ScrollingFrame")
fileScroll.Size = UDim2.new(1, -24, 0, 152); fileScroll.Position = UDim2.new(0, 12, 0, 80)
fileScroll.BackgroundColor3 = C.bg2; fileScroll.BorderSizePixel = 0; fileScroll.ScrollBarThickness = 3
fileScroll.CanvasSize = UDim2.new(0, 0, 0, 0); fileScroll.ZIndex = 17; fileScroll.Parent = Panel
corner(fileScroll, 7); stroke(fileScroll, C.border, 1.2)
local listLayout = Instance.new("UIListLayout"); listLayout.Padding = UDim.new(0, 5); listLayout.Parent = fileScroll
local listPad = Instance.new("UIPadding"); listPad.PaddingLeft = UDim.new(0, 6); listPad.PaddingRight = UDim.new(0, 6); listPad.PaddingTop = UDim.new(0, 6); listPad.PaddingBottom = UDim.new(0, 6); listPad.Parent = fileScroll
listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    fileScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
end)
local emptyLbl = mkLbl(fileScroll, "Tekan SCAN untuk memindai file RBXL/RBXM", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 10, Enum.Font.Gotham, Enum.TextXAlignment.Center)

local scanBtn = mkBtn(Panel, "SCAN", UDim2.new(0.45, -14, 0, 32), UDim2.new(0, 12, 0, 238), C.btnWhite, C.txt0, 10)
corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2)
local importSelBtn = mkBtn(Panel, "IMPORT TERPILIH", UDim2.new(0.55, -14, 0, 32), UDim2.new(0.45, 2, 0, 238), C.bg0, C.txt0, 10)
corner(importSelBtn, 7); stroke(importSelBtn, C.border, 1.2)

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 72); statusCard.Position = UDim2.new(0, 12, 0, 276)
statusCard.BackgroundColor3 = C.bg2; statusCard.BorderSizePixel = 0; statusCard.ZIndex = 17; statusCard.Parent = Panel
corner(statusCard, 7); stroke(statusCard, C.border, 1.2)
local statusLbl = mkLbl(statusCard, "READY — SourceBridge Active", UDim2.new(1, -14, 0, 15), UDim2.new(0, 7, 0, 6), C.txt0, 9, Enum.Font.GothamBold)
local barBg = Instance.new("Frame"); barBg.Size = UDim2.new(1, -14, 0, 12); barBg.Position = UDim2.new(0, 7, 0, 25); barBg.BackgroundColor3 = C.bg3; barBg.BorderSizePixel = 0; barBg.ZIndex = 17; barBg.Parent = statusCard; corner(barBg, 4)
local barFill = Instance.new("Frame"); barFill.Size = UDim2.new(0, 0, 1, 0); barFill.BackgroundColor3 = C.ok; barFill.BorderSizePixel = 0; barFill.ZIndex = 18; barFill.Parent = barBg; corner(barFill, 4)
local metaLbl = mkLbl(statusCard, "FILES: 0 | SELECTED: 0 | LOADED: 0", UDim2.new(1, -14, 0, 16), UDim2.new(0, 7, 0, 44), C.txt2, 8)

local fileCards = {}
local function updateMeta(filesCount)
    local selCount = 0
    for _, v in pairs(selectedFiles) do if v then selCount += 1 end end
    metaLbl.Text = string.format("FILES: %d | SELECTED: %d | LOADED: %d", filesCount or #fileCards, selCount, totalLoaded)
end

local function setBar(pct, text)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(barFill, TweenInfo.new(0.2), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
    if text then statusLbl.Text = text end
end

local function buildCard(info)
    emptyLbl.Visible = false
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 36); row.BackgroundColor3 = C.bg3; row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = fileScroll
    corner(row, 6); stroke(row, C.border, 1)

    local chk = mkBtn(row, "[ ]", UDim2.new(0, 30, 0, 22), UDim2.new(0, 6, 0.5, -11), C.bg0, C.txt0, 9)
    corner(chk, 4); stroke(chk, C.border, 1)

    mkLbl(row, info.name, UDim2.new(1, -104, 0, 14), UDim2.new(0, 42, 0, 4), C.txt0, 9, Enum.Font.GothamBold)
    mkLbl(row, string.upper(info.ext) .. " • " .. info.path, UDim2.new(1, -104, 0, 12), UDim2.new(0, 42, 0, 19), C.txt2, 7)

    local impBtn = mkBtn(row, "IMPORT", UDim2.new(0, 54, 0, 22), UDim2.new(1, -60, 0.5, -11), C.bg0, C.txt0, 8)
    corner(impBtn, 5); stroke(impBtn, C.border, 1)

    local function toggleSel()
        local active = not selectedFiles[info.path]
        selectedFiles[info.path] = active or nil
        chk.Text = active and "[x]" or "[ ]"
        chk.TextColor3 = active and C.ok or C.txt0
        updateMeta()
    end
    chk.MouseButton1Click:Connect(toggleSel)

    impBtn.MouseButton1Click:Connect(function()
        if impBtn.Text == "..." then return end
        impBtn.Text = "..."
        task.spawn(function()
            setBar(0.5, "IMPORTING " .. info.name .. "...")
            local ok, msg = importFile(info)
            if ok then
                totalLoaded += 1
                impBtn.Text = "OK"; impBtn.TextColor3 = C.ok
                statusLbl.TextColor3 = C.ok
                setBar(1, info.name .. ": " .. msg)
            else
                impBtn.Text = "ERR"; impBtn.TextColor3 = C.warn
                statusLbl.TextColor3 = C.warn
                setBar(1, info.name .. ": " .. tostring(msg))
            end
            updateMeta()
            task.wait(1.2)
            impBtn.Text = "IMPORT"; impBtn.TextColor3 = C.txt0; statusLbl.TextColor3 = C.txt0
        end)
    end)

    table.insert(fileCards, { info = info, row = row })
end

searchInput:GetPropertyChangedSignal("Text"):Connect(function()
    local q = searchInput.Text:lower():gsub("^%s*", ""):gsub("%s*$", "")
    local any = false
    for _, c in ipairs(fileCards) do
        local vis = (q == "") or c.info.name:lower():find(q, 1, true) or c.info.path:lower():find(q, 1, true)
        c.row.Visible = vis
        if vis then any = true end
    end
    emptyLbl.Visible = not any
end)

scanBtn.MouseButton1Click:Connect(function()
    if scanBtn.Text == "..." then return end
    scanBtn.Text = "..."
    selectedFiles = {}
    for _, c in ipairs(fileScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
    fileCards = {}
    emptyLbl.Visible = true; emptyLbl.Text = "Scanning..."
    setBar(0.25, "SCANNING DIRS...")

    task.spawn(function()
        local found = RBXLImporter.scanFiles(SCAN_DIRS, 3, RBXLImporter.EXT_ALL)
        for _, f in ipairs(found) do buildCard(f) end
        emptyLbl.Visible = (#found == 0)
        if #found == 0 then emptyLbl.Text = "Tidak ada file RBXL/RBXM ditemukan" end
        updateMeta(#found)
        setBar(1, "FOUND " .. #found .. " FILE(S)")
        scanBtn.Text = "SCAN"
    end)
end)

importSelBtn.MouseButton1Click:Connect(function()
    local queue = {}
    for _, c in ipairs(fileCards) do
        if selectedFiles[c.info.path] then table.insert(queue, c.info) end
    end
    if #queue == 0 then
        statusLbl.TextColor3 = C.warn
        setBar(0, "Pilih minimal 1 file ([x]) dulu")
        return
    end
    importSelBtn.Text = "..."
    task.spawn(function()
        for i, f in ipairs(queue) do
            setBar((i - 1) / #queue, string.format("[%d/%d] %s", i, #queue, f.name))
            local ok, msg = importFile(f)
            if ok then totalLoaded += 1 end
            statusLbl.Text = (ok and "OK: " or "ERR: ") .. msg
            updateMeta()
            task.wait(0.05)
        end
        setBar(1, "SELESAI IMPORT " .. #queue .. " FILE")
        importSelBtn.Text = "IMPORT TERPILIH"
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
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
end)

-- ════════════════════════════════
--   HOOKS (__namecall + require + GetObjects + LoadAsset)
-- ════════════════════════════════
task.spawn(function()
    if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" and type(checkcaller) == "function" then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod(); local args = {...}
            if not checkcaller() and method == "InvokeServer" and typeof(self) == "Instance" then
                if self.Name == "GetScriptSourceServerFunction" then
                    local target = tostring(args[1] or "")
                    for obj, src in pairs(SourceBridge.store()) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target and type(src) == "string" and src ~= "" then
                            return src
                        end
                    end
                    for obj, src in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target and type(src) == "string" and src ~= "" then
                            return src
                        end
                    end
                elseif self.Name == "SaveScriptSourceServerFunction" then
                    local target, newSource = tostring(args[1] or ""), tostring(args[2] or "")
                    for obj, _ in pairs(SourceBridge.store()) do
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
                    pcall(function() applyPropsAndAssets(obj, {}) end)
                end
            end
            return objects
        end)

        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfunction(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then pcall(function() applyPropsAndAssets(obj, {}) end) end
                return obj
            end)
        end
    end
end)

togglePanel(false)
print("[IKYY Studio] Full Bridge Importer " .. VERSION .. " loaded!")
