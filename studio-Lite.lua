-- ==== IKYY BRIDGE IMPORTER (UI PANEL + FULL RBXL IMPORTER • NO CAMERA TOUCH) ====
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
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v22.1-FULL-RBXL-NOCAM"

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

local C = {
    bg0      = Color3.fromRGB(255, 255, 255),
    bg1      = Color3.fromRGB(250, 250, 252),
    bg2      = Color3.fromRGB(244, 244, 247),
    bg3      = Color3.fromRGB(238, 238, 242),
    border   = Color3.fromRGB(215, 215, 222),
    btnWhite = Color3.fromRGB(242, 242, 246),
    txt0     = Color3.fromRGB(15,  15,  15),
    txt2     = Color3.fromRGB(55,  55,  55),
    txt3     = Color3.fromRGB(90,  90,  90),
    ok       = Color3.fromRGB(20,  120, 70),
    warn     = Color3.fromRGB(140, 95,  10),
}

local totalLoaded = 0
local activeFile = nil
local scannedFiles = {}
local lastReport = ""

-- ════════════════════════════════
--   SOURCEBRIDGE
-- ════════════════════════════════
local SourceBridge = (function()
    local B = {}
    local CFG = {
        UseLinkedText = true,
        HideSLInternals = true,
        MaxSourceBytes = 8 * 1024 * 1024,
        DmMaxNodes = 150000,
        DmTimeBudget = 3,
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
        Session = { cache = {}, kind = {}, nameCount = nil, pathCount = nil }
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
--   RBXLIMPORTER (FULL FEATURED • CAMERA PROTECTED)
-- ════════════════════════════════
local RBXLImporter = (function()
    if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
        return {
            unsupported = "Client Roblox ini tidak mendukung library buffer/bit32.",
            EXT = { rbxl = true, rbxlx = true },
            EXT_ALL = { rbxl = true, rbxlx = true, rbxm = true, rbxmx = true },
            analyze = function() return { err = "buffer tidak tersedia" } end,
            import = function() return { ok = false, err = "buffer tidak tersedia" } end,
            scanFiles = function() return {} end,
            readFile = function() return nil end,
            setEnv = function() end,
        }
    end

    local S = { X = {}, pace = function() end }
    function S.store() return SourceBridge.store() end
    function S.fn(name)
        local f = S.X[name]
        if type(f) == "function" then return f end
        return getFn(name)
    end

    local function isProtectedCamera(className)
        return className == "Camera"
    end

    -- LZ4 & ZSTD
    do
        local floor = math.floor
        local band, rshift, lshift = bit32.band, bit32.rshift, bit32.lshift
        local readu8, readu16, readu32 = buffer.readu8, buffer.readu16, buffer.readu32
        local writeu8 = buffer.writeu8
        local bcopy, bfill, bcreate = buffer.copy, buffer.fill, buffer.create
        local POW2, MASK = {}, {}
        for i = 0, 52 do POW2[i] = 2 ^ i end
        for i = 0, 31 do MASK[i] = lshift(1, i) - 1 end
        MASK[32] = 4294967295

        local function copyMatch(dst, dp, off, ml)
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
            while sp < sEnd do
                local token = readu8(src, sp); sp += 1
                local lit = rshift(token, 4)
                if lit == 15 then
                    local b
                    repeat b = readu8(src, sp); sp += 1; lit += b until b ~= 255
                end
                if lit > 0 then
                    if sp + lit > sEnd or dp + lit > dLen then error("LZ4: literal melewati batas data", 0) end
                    if dp + lit >= cap and cap < dLen then bcopy(dst, dp, src, sp, cap - dp); return dst end
                    bcopy(dst, dp, src, sp, lit); sp += lit; dp += lit
                end
                if sp >= sEnd then break end
                local off = readu16(src, sp); sp += 2
                if off == 0 or off > dp then error("LZ4: offset tidak valid", 0) end
                local ml = band(token, 15)
                if ml == 15 then
                    local b
                    repeat b = readu8(src, sp); sp += 1; ml += b until b ~= 255
                end
                ml += 4
                if dp + ml > dLen then error("LZ4: match melewati batas data", 0) end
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
            for u = 0, size - 1 do
                local s = symAt[u]; if s == nil then error("ZSTD: FSE tidak valid", 0) end
                local ns = nextState[s]; nextState[s] = ns + 1; local bits = al - highbit(ns)
                sym[u + 1], nb[u + 1], base[u + 1] = s, bits, lshift(ns, bits) - size
            end
            return {al = al, sym = sym, nb = nb, base = base}
        end
        local PREDEF = {}
        local function predefined(kind)
            local t = PREDEF[kind]; if t then return t end
            t = (kind == "ll") and buildFSE(LL_DEFAULT, 35, 6) or (kind == "of" and buildFSE(OF_DEFAULT, 28, 5) or buildFSE(ML_DEFAULT, 52, 6))
            PREDEF[kind] = t; return t
        end
        local function rleTable(symbol) return {al = 0, sym = {symbol}, nb = {0}, base = {0}} end
        local function fwdBits(src, pos, bitPos, n, limit)
            local p = pos + rshift(bitPos, 3); local sh = band(bitPos, 7)
            local b0 = (p < limit) and readu8(src, p) or 0
            local b1 = (p + 1 < limit) and readu8(src, p + 1) or 0
            local b2 = (p + 2 < limit) and readu8(src, p + 2) or 0
            return band(rshift(b0 + b1 * 256 + b2 * 65536, sh), MASK[n])
        end
        local function readFSE(src, pos, limit, maxSym, maxAL)
            local al = fwdBits(src, pos, 0, 4, limit) + 5; if al > maxAL then error("ZSTD: FSE besar", 0) end
            local bitPos, remaining, threshold, nbBits = 4, lshift(1, al) + 1, lshift(1, al), al + 1
            local norm, sym, prev0 = {}, 0, false
            while remaining > 1 and sym <= maxSym do
                if prev0 then local rep; repeat rep = fwdBits(src, pos, bitPos, 2, limit); bitPos += 2; sym += rep until rep ~= 3 end
                local mx = (2 * threshold - 1) - remaining; local v = fwdBits(src, pos, bitPos, nbBits, limit); local count
                if band(v, threshold - 1) < mx then count = band(v, threshold - 1); bitPos += nbBits - 1 else count = v; if count >= threshold then count -= mx end; bitPos += nbBits end
                count -= 1; remaining -= (count < 0 and 1 or count); norm[sym] = count; sym += 1; prev0 = (count == 0)
                while remaining < threshold do nbBits -= 1; threshold = rshift(threshold, 1) end
            end
            return buildFSE(norm, sym - 1, al), pos + rshift(bitPos + 7, 3)
        end
        local function initBack(buf, start, size)
            local last = readu8(buf, start + size - 1); local hb = 7
            while band(rshift(last, hb), 1) == 0 do hb -= 1 end
            return (size - 1) * 8 + hb
        end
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
            local t
            if mode == 0 then t = predefined(kind)
            elseif mode == 1 then t = rleTable(readu8(buf, pos)); pos += 1
            elseif mode == 2 then t, pos = readFSE(buf, pos, limit, maxSym, maxAL)
            else t = ctx[kind] end
            ctx[kind] = t; return t, pos
        end
        local function decodeBlock(buf, pos, blockEnd, dst, dp, dLen, ctx)
            local litBuf, litOff, litLen; litBuf, litOff, litLen, pos = decodeLiterals(buf, pos, ctx)
            local b0 = readu8(buf, pos); pos += 1
            local nbSeq
            if b0 == 0 then nbSeq = 0
            elseif b0 < 128 then nbSeq = b0
            elseif b0 < 255 then nbSeq = (b0 - 128) * 256 + readu8(buf, pos); pos += 1
            else nbSeq = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + 32512; pos += 2 end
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
                    local off
                    if ofv > 3 then off = ofv - 3; rep3, rep2, rep1 = rep2, rep1, off
                    elseif llen == 0 then
                        if ofv == 1 then off = rep2; rep2, rep1 = rep1, off
                        elseif ofv == 2 then off = rep3; rep3, rep2, rep1 = rep2, rep1, off
                        else off = rep1 - 1; rep3, rep2, rep1 = rep2, rep1, off end
                    else
                        if ofv == 1 then off = rep1
                        elseif ofv == 2 then off = rep2; rep2, rep1 = rep1, off
                        else off = rep3; rep3, rep2, rep1 = rep2, rep1, off end
                    end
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
            if sLen >= 4 and readu32(src, sOff) == 4247762216 then
                return S.zstd(src, sOff, sLen, dLen, stopAt)
            end
            return S.lz4(src, sOff, sLen, dLen, stopAt)
        end
    end

    -- Binary Reader & Column Getters
    do
        local band, rshift, rrotate = bit32.band, bit32.rshift, bit32.rrotate
        local readu8, readu16, readi16, readu32, readi32 = buffer.readu8, buffer.readu16, buffer.readi16, buffer.readu32, buffer.readi32
        local readf32, readf64, readstring = buffer.readf32, buffer.readf64, buffer.readstring
        local wu32 = buffer.writeu32
        local SIG = "<roblox!\137\255\r\n\26\n"
        S.NIL = {}
        local CF_IDS = {
            [0x02] = {1,0,0, 0,1,0, 0,0,1}, [0x03] = {1,0,0, 0,0,-1, 0,1,0}, [0x05] = {1,0,0, 0,-1,0, 0,0,-1},
            [0x06] = {1,0,0, 0,0,1, 0,-1,0}, [0x07] = {0,1,0, 1,0,0, 0,0,-1}, [0x09] = {0,0,1, 1,0,0, 0,1,0},
            [0x0A] = {0,-1,0, 1,0,0, 0,0,1}, [0x0C] = {0,0,-1, 1,0,0, 0,-1,0}, [0x0D] = {0,1,0, 0,0,1, 1,0,0},
            [0x0E] = {0,0,-1, 0,1,0, 1,0,0}, [0x10] = {0,-1,0, 0,0,-1, 1,0,0}, [0x11] = {0,0,1, 0,-1,0, 1,0,0},
            [0x14] = {-1,0,0, 0,1,0, 0,0,-1}, [0x15] = {-1,0,0, 0,0,1, 0,1,0}, [0x17] = {-1,0,0, 0,-1,0, 0,0,1},
            [0x18] = {-1,0,0, 0,0,-1, 0,-1,0}, [0x19] = {0,1,0, -1,0,0, 0,0,1}, [0x1B] = {0,0,-1, -1,0,0, 0,1,0},
            [0x1C] = {0,-1,0, -1,0,0, 0,0,-1}, [0x1E] = {0,0,1, -1,0,0, 0,-1,0}, [0x1F] = {0,1,0, 0,0,-1, -1,0,0},
            [0x20] = {0,0,1, 0,1,0, -1,0,0}, [0x22] = {0,-1,0, 0,0,1, -1,0,0}, [0x23] = {0,0,-1, 0,-1,0, -1,0,0},
        }
        S.CF_IDS = CF_IDS
        local F32 = buffer.create(8)
        local function be32(cb, base, n, i) return ((readu8(cb, base + i) * 256 + readu8(cb, base + n + i)) * 256 + readu8(cb, base + 2 * n + i)) * 256 + readu8(cb, base + 3 * n + i) end
        local function rfloat(cb, base, n, i) wu32(F32, 0, rrotate(be32(cb, base, n, i), 1)); return readf32(F32, 0) end
        local function rint(cb, base, n, i) local v = be32(cb, base, n, i); local h = rshift(v, 1); return band(v, 1) == 1 and (-h - 1) or h end
        local G = {}
        G[0x01] = function(cb, p0, pEnd, n)
            local offs, lens, p = {}, {}, p0
            for i = 1, n do local len = readu32(cb, p); offs[i], lens[i] = p + 4, len; p += 4 + len end
            return function(i) return readstring(cb, offs[i + 1], lens[i + 1]) end
        end
        G[0x02] = function(cb, p0) return function(i) return readu8(cb, p0 + i) ~= 0 end end
        G[0x03] = function(cb, p0, _, n) return function(i) return rint(cb, p0, n, i) end end
        G[0x04] = function(cb, p0, _, n) return function(i) return rfloat(cb, p0, n, i) end end
        G[0x05] = function(cb, p0) return function(i) return readf64(cb, p0 + 8 * i) end end
        G[0x06] = function(cb, p0, _, n) return function(i) return UDim.new(rfloat(cb, p0, n, i), rint(cb, p0 + 4 * n, n, i)) end end
        G[0x07] = function(cb, p0, _, n) return function(i) return UDim2.new(rfloat(cb, p0, n, i), rint(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 4 * n, n, i), rint(cb, p0 + 12 * n, n, i)) end end
        G[0x0b] = function(cb, p0, _, n) return function(i) local ok, bc = pcall(BrickColor.new, be32(cb, p0, n, i)); return ok and bc or BrickColor.new(194) end end
        G[0x0c] = function(cb, p0, _, n) return function(i) return Color3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
        G[0x0d] = function(cb, p0, _, n) return function(i) return Vector2.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i)) end end
        G[0x0e] = function(cb, p0, _, n) return function(i) return Vector3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
        local function cframeColumn(cb, p0, n)
            local ids, rots, p = {}, {}, p0
            for i = 1, n do local id = readu8(cb, p); p += 1; ids[i] = id; if id == 0 then rots[i] = p; p += 36 end end
            local pos = p
            return function(i)
                local x, y, z = rfloat(cb, pos, n, i), rfloat(cb, pos + 4 * n, n, i), rfloat(cb, pos + 8 * n, n, i)
                local id = ids[i + 1]
                if id == 0 then local r = rots[i + 1]; return CFrame.new(x, y, z, readf32(cb, r), readf32(cb, r + 4), readf32(cb, r + 8), readf32(cb, r + 12), readf32(cb, r + 16), readf32(cb, r + 20), readf32(cb, r + 24), readf32(cb, r + 28), readf32(cb, r + 32)) end
                local m = CF_IDS[id]; if id == 2 or not m then return CFrame.new(x, y, z) end
                return CFrame.new(x, y, z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9])
            end
        end
        G[0x10] = function(cb, p0, _, n) return cframeColumn(cb, p0, n) end
        G[0x12] = function(cb, p0, _, n) return function(i) return be32(cb, p0, n, i) end end
        G[0x13] = function(cb, p0, _, n)
            local arr, acc = {}, 0
            for i = 0, n - 1 do acc += rint(cb, p0, n, i); arr[i + 1] = acc end
            return function(i) return arr[i + 1] end
        end
        G[0x1a] = function(cb, p0, _, n) return function(i) return Color3.fromRGB(readu8(cb, p0 + i), readu8(cb, p0 + n + i), readu8(cb, p0 + 2 * n + i)) end end
        G[0x1c] = function(cb, p0, _, n, model)
            local sstr = model and model.sstr or {}
            return function(i) return sstr[be32(cb, p0, n, i) + 1] end
        end
        G[0x1d] = G[0x01]
        G[0x22] = function(cb, p0, _, n)
            local p = p0 + 4 * n; local uriCount = readu32(cb, p); p += 4; local uris = {}
            for k = 1, uriCount do local l = readu32(cb, p); uris[k] = readstring(cb, p + 4, l); p += 4 + l end
            local map, c = {}, 0
            for i = 0, n - 1 do
                if be32(cb, p0, n, i) == 1 then c += 1; map[i + 1] = uris[c] end
            end
            return function(i) return map[i + 1] or S.NIL end
        end
        S.binTypeNames = {
            [0x01]="String",[0x02]="Bool",[0x03]="Int32",[0x04]="Float32",[0x05]="Float64",
            [0x06]="UDim",[0x07]="UDim2",[0x0b]="BrickColor",[0x0c]="Color3",[0x0d]="Vector2",
            [0x0e]="Vector3",[0x10]="CFrame",[0x12]="Enum",[0x13]="Referent",[0x1a]="Color3uint8",
            [0x1c]="SharedString",[0x1d]="Bytecode",[0x22]="Content",
        }

        function S.binOpen(fb, flen)
            if flen < 32 or readstring(fb, 0, 14) ~= SIG then error("Header .rbxl tidak valid", 0) end
            local bin = { fb = fb, flen = flen, version = readu16(fb, 14), classCount = readi32(fb, 16), instCount = readi32(fb, 20), chunks = {}, compression = "TANPA" }
            local pos = 32
            while pos + 16 <= flen do
                local name = readstring(fb, pos, 4):gsub("%z.*$", "")
                local comp, unc = readu32(fb, pos + 4), readu32(fb, pos + 8)
                local dataOff = pos + 16; local dataLen = (comp == 0) and unc or comp
                if dataOff + dataLen > flen then error("Chunk " .. name .. " terpotong", 0) end
                bin.chunks[#bin.chunks + 1] = { name = name, comp = comp, unc = unc, off = dataOff, len = dataLen }
                if comp ~= 0 and bin.compression == "TANPA" and dataLen >= 4 then
                    bin.compression = (readu32(fb, dataOff) == 4247762216) and "ZSTD" or "LZ4"
                end
                pos = dataOff + dataLen
                if name == "END" then break end
            end
            return bin
        end

        function S.binChunk(bin, ch)
            if ch.comp == 0 then return bin.fb, ch.off, ch.unc end
            return S.decompress(bin.fb, ch.off, ch.len, ch.unc), 0, ch.unc
        end

        local function readRefs(buf, p, n)
            local arr, acc = {}, 0
            for i = 0, n - 1 do acc += rint(buf, p, n, i); arr[i + 1] = acc end
            return arr
        end

        function S.binLoad(bin)
            local model = { kind = "binary", bin = bin, classes = {}, classList = {}, parent = {}, kids = {}, roots = {}, nodeClass = {}, sstr = {}, meta = {}, count = 0 }
            local prnt
            for _, ch in ipairs(bin.chunks) do
                if ch.name == "INST" then
                    local b, o = S.binChunk(bin, ch); local p = o
                    local cid = readu32(b, p); p += 4; local nlen = readu32(b, p); p += 4
                    local cname = readstring(b, p, nlen); p += nlen; local fmt = readu8(b, p); p += 1
                    local count = readu32(b, p); p += 4; local refs = readRefs(b, p, count)
                    local cls = { id = cid, name = cname, isService = (fmt == 1), count = count, refs = refs, props = {} }
                    model.classes[cid] = cls; model.classList[#model.classList + 1] = cls; model.count += count
                    for i = 1, count do model.nodeClass[refs[i] + 1] = cls end
                elseif ch.name == "PRNT" then prnt = ch
                elseif ch.name == "SSTR" then
                    local b, o = S.binChunk(bin, ch); local p = o + 4; local count = readu32(b, p); p += 4; local arr = {}
                    for i = 1, count do p += 16; local sl = readu32(b, p); arr[i] = readstring(b, p + 4, sl); p += 4 + sl end
                    model.sstr = arr
                end
            end
            for _, ch in ipairs(bin.chunks) do
                if ch.name == "PROP" then
                    local b, o = S.binChunk(bin, ch)
                    local cid = readu32(b, o); local nlen = readu32(b, o + 4)
                    local pname = readstring(b, o + 8, nlen); local tid = readu8(b, o + 8 + nlen)
                    local cls = model.classes[cid]
                    if cls then cls.props[#cls.props + 1] = { name = pname, tid = tid, chunk = ch, head = 8 + nlen + 1 } end
                end
            end
            if prnt then
                local b, o = S.binChunk(bin, prnt); local p = o + 1; local count = readu32(b, p); p += 4
                local childRefs, parentRefs = readRefs(b, p, count), readRefs(b, p + 4 * count, count)
                for i = 1, count do
                    local c, pr = childRefs[i] + 1, parentRefs[i]
                    if pr < 0 then model.parent[c] = 0; model.roots[#model.roots + 1] = c
                    else
                        pr += 1; model.parent[c] = pr
                        local k = model.kids[pr] or {}; model.kids[pr] = k; k[#k + 1] = c
                    end
                end
            end
            return model
        end

        function S.binColumns(model, cls)
            local cols = {}
            for _, pr in ipairs(cls.props) do
                local gf = G[pr.tid]
                if gf then
                    local b, o, l = S.binChunk(model.bin, pr.chunk)
                    local ok, getter = pcall(gf, b, o + pr.head, o + l, cls.count, model)
                    if ok and getter then cols[#cols + 1] = { name = pr.name, tid = pr.tid, get = getter } end
                end
            end
            return cols
        end
    end

    -- Importer Engine (Binary + XML + SL + Ref • Camera Protected)
    local function setPropSafe(inst, name, val)
        if pcall(function() inst[name] = val end) then return true end
        local sh = S.fn("sethiddenproperty")
        if sh and pcall(sh, inst, name, val) then return true end
        return false
    end

    local function isUnderCamera(idx, parentMap, nodeClass)
        local cur = idx
        for _ = 1, 64 do
            if not cur or cur <= 0 then return false end
            local cls = nodeClass[cur]
            if cls and isProtectedCamera(cls.name) then return true end
            cur = parentMap[cur]
        end
        return false
    end

    local function runBinary(ctx, model, opts)
        local g = { parent = model.parent, kids = model.kids, roots = model.roots, inst = {}, included = {} }
        local refsByNode = {}
        local store = SourceBridge.store()
        local kindNames = S.binTypeNames

        for _, r in ipairs(model.roots) do
            local stack = { r }
            while #stack > 0 do
                local x = table.remove(stack)
                g.included[x] = true
                for _, c in ipairs(model.kids[x] or {}) do stack[#stack + 1] = c end
            end
        end

        local total = model.count > 0 and model.count or 1
        local made = 0
        for _, cls in ipairs(model.classList) do
            local skipClass = isProtectedCamera(cls.name)
            local cols = skipClass and {} or S.binColumns(model, cls)
            for i = 0, cls.count - 1 do
                local idx = cls.refs[i + 1] + 1
                if g.included[idx] and not skipClass and not isUnderCamera(idx, model.parent, model.nodeClass) then
                    local inst
                    if cls.isService then
                        local okS, svc = pcall(game.GetService, game, cls.name)
                        inst = okS and svc or nil
                    end
                    if not inst then
                        local okI, ni = pcall(Instance.new, cls.name)
                        inst = okI and ni or nil
                    end
                    if not inst then
                        local ph = Instance.new("Folder")
                        ph:SetAttribute("RBXLImporter_OriginalClass", cls.name)
                        inst = ph
                        ctx.stats.placeholders += 1
                    else
                        ctx.stats.created += 1
                    end
                    g.inst[idx] = inst

                    for _, c in ipairs(cols) do
                        local okV, val = pcall(c.get, i)
                        if okV and val ~= nil and val ~= S.NIL then
                            if c.name == "Source" and inst:IsA("LuaSourceContainer") and type(val) == "string" then
                                SourceBridge.write(inst, val)
                                store[inst] = val
                                setPropSafe(inst, "Source", val)
                                ctx.stats.scripts += 1
                            elseif kindNames[c.tid] == "Referent" then
                                refsByNode[#refsByNode + 1] = { inst = inst, name = c.name, ref = val }
                            elseif c.name == "Tags" and type(val) == "string" then
                                for tg in string.gmatch(val, "[^\0]+") do pcall(inst.AddTag, inst, tg) end
                            elseif not (cls.isService and c.name == "Name") then
                                if setPropSafe(inst, c.name, val) then ctx.stats.propsSet += 1 else ctx.stats.propsFailed += 1 end
                            end
                        end
                    end
                    if inst:IsA("BasePart") then pcall(function() inst.Anchored = true end) end
                    made += 1
                    if made % 150 == 0 then
                        if opts.OnProgress then opts.OnProgress(0.15 + 0.55 * (made / total), "Membuat " .. made .. "/" .. total) end
                        task.wait()
                    end
                end
            end
        end

        local targetRoot = opts.Target or workspace
        for idx, inst in pairs(g.inst) do
            local pIdx = model.parent[idx]
            local cls = model.nodeClass[idx]
            if cls and cls.isService then
                ctx.stats.attached += 1
            elseif pIdx and pIdx > 0 and g.inst[pIdx] then
                pcall(function() inst.Parent = g.inst[pIdx] end)
                ctx.stats.attached += 1
            else
                pcall(function() inst.Parent = targetRoot end)
                ctx.stats.attached += 1
            end
        end

        for _, r in ipairs(refsByNode) do
            if r.ref and r.ref >= 0 and g.inst[r.ref + 1] then
                setPropSafe(r.inst, r.name, g.inst[r.ref + 1])
            end
        end

        return g
    end

    local function runXml(ctx, data, opts)
        local targetRoot = opts.Target or workspace
        local store = SourceBridge.store()
        local nodes, stack = {}, {}
        local count = 0
        for closeTag, head, inner in string.gmatch(data, "<(/?)Item([^>]*)>(.-)</Item>") do
            if closeTag == "" then
                count += 1
                local className = string.match(head, 'class="([^"]+)"') or "Folder"
                local skipCam = isProtectedCamera(className) or (stack[#stack] and stack[#stack].skipCam)
                if skipCam then
                    stack[#stack + 1] = { inst = nil, skipCam = true }
                else
                    local okI, inst = pcall(Instance.new, className)
                    if not okI or not inst then
                        inst = Instance.new("Folder")
                        inst:SetAttribute("RBXLImporter_OriginalClass", className)
                        ctx.stats.placeholders += 1
                    else
                        ctx.stats.created += 1
                    end
                    local propsBlock = string.match(inner, "<Properties>(.-)</Properties>")
                    if propsBlock then
                        for pType, pName, pVal in string.gmatch(propsBlock, '<(%w+)%s+name="([^"]+)">(.-)</%1>') do
                            if pName == "Source" and inst:IsA("LuaSourceContainer") then
                                SourceBridge.write(inst, pVal)
                                store[inst] = pVal
                                setPropSafe(inst, "Source", pVal)
                                ctx.stats.scripts += 1
                            elseif pType == "string" or pType == "ProtectedString" then
                                setPropSafe(inst, pName, pVal)
                            elseif pType == "bool" then
                                setPropSafe(inst, pName, pVal == "true")
                            elseif pType == "float" or pType == "double" or pType == "int" then
                                local n = tonumber(pVal); if n then setPropSafe(inst, pName, n) end
                            end
                        end
                    end
                    local parentInst = (stack[#stack] and stack[#stack].inst) or targetRoot
                    pcall(function() inst.Parent = parentInst end)
                    ctx.stats.attached += 1
                    nodes[count] = inst
                    stack[#stack + 1] = { inst = inst, skipCam = false }
                end
                if count % 150 == 0 then
                    if opts.OnProgress then opts.OnProgress(0.15 + 0.55 * math.min(1, count / 1000), "XML: " .. count) end
                    task.wait()
                end
            else
                table.remove(stack)
            end
        end
        return { inst = nodes }
    end

    local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
    local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")
    local SL_CACHE    = {}

    local function injectOneSL(scr)
        local src = SourceBridge.store()[scr] or SourceBridge.read(scr)
        if type(src) ~= "string" or src == "" then return end
        local uiText = (#src > 150000) and (string.sub(src, 1, 150000) .. "\n\n... [TERPOTONG]") or src
        local tb = scr:FindFirstChild("SL_CodeTextBox")
        if tb then
            pcall(function() tb.Text = uiText end)
            if scr.ClassName == "ModuleScript" then
                local ro = scr:FindFirstChild("SL_1ReadOnly")
                if ro then pcall(function() ro.ContentText = uiText; ro.Text = uiText end) end
            end
            return
        end
        if not serverFuncs then return end
        local assetMap = { Script = "InsertScriptScript", LocalScript = "InsertLocalScriptLocalScript", ModuleScript = "InsertModuleScriptModuleScript" }
        local assetName = assetMap[scr.ClassName]; if not assetName then return end
        if not SL_CACHE[assetName] then
            pcall(function()
                serverFuncs:InvokeServer("LoadAssetToPlayerGui", assetName)
                local guiF = LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(assetName, 3)
                if guiF then
                    SL_CACHE[assetName] = {}
                    for _, c in ipairs(guiF:GetChildren()) do SL_CACHE[assetName][#SL_CACHE[assetName] + 1] = c:Clone() end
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

    local function buildReport(res)
        return table.concat({
            "RBXL IMPORT REPORT",
            "File: " .. tostring(res.fileName or "?"),
            "Format: " .. tostring(res.format or "?") .. " (" .. tostring(res.compression or "-") .. ")",
            "Created: " .. tostring(res.created or 0) .. " | Attached: " .. tostring(res.attached or 0),
            "Scripts: " .. tostring(res.scripts or 0) .. " | Placeholders: " .. tostring(res.placeholders or 0),
            "Props OK/Fail: " .. tostring(res.propsSet or 0) .. "/" .. tostring(res.propsFailed or 0),
        }, "\n")
    end

    local M = {
        version = "2.0",
        EXT = { rbxl = true, rbxlx = true },
        EXT_ALL = { rbxl = true, rbxlx = true, rbxm = true, rbxmx = true },
        S = S,
    }

    function M.setEnv(t)
        for k, v in pairs(t or {}) do if type(v) == "function" then S.X[k] = v end end
    end

    function M.scanFiles(dirs, maxDepth, extSet)
        maxDepth = maxDepth or 3; local exts = extSet or M.EXT_ALL; local out, seen = {}, {}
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
        local rf = S.fn("readfile"); if not rf then return nil, "readfile tidak tersedia" end
        local ok, data = pcall(rf, path)
        return (ok and type(data) == "string") and data or nil, (not ok and tostring(data) or nil)
    end

    function M.analyze(data, opts)
        opts = opts or {}
        local head = string.sub(data, 1, 600)
        if string.sub(head, 1, 8) == "<roblox!" then
            local fb = buffer.fromstring(data)
            local bin = S.binOpen(fb, #data)
            local model = S.binLoad(bin)
            return { format = "binary", compression = bin.compression, total = model.count, classCount = #model.classList }
        elseif string.find(head, "<roblox", 1, true) then
            local _, n = string.gsub(data, "<Item[%s>]", "")
            return { format = "xml", compression = "XML", total = n, classCount = 0 }
        end
        return { err = "Format tidak dikenali" }
    end

    function M.import(data, opts)
        opts = opts or {}
        local t0 = os.clock()
        local ctx = { stats = { created = 0, attached = 0, placeholders = 0, propsSet = 0, propsFailed = 0, scripts = 0 } }
        local res = { ok = false, fileName = opts.FileName }
        local head = string.sub(data, 1, 600)
        local ok, err = pcall(function()
            local g
            if string.sub(head, 1, 8) == "<roblox!" then
                res.format = "binary"
                local bin = S.binOpen(buffer.fromstring(data), #data)
                res.compression = bin.compression
                g = runBinary(ctx, S.binLoad(bin), opts)
            elseif string.find(head, "<roblox", 1, true) then
                res.format = "xml"
                res.compression = "XML"
                g = runXml(ctx, data, opts)
            else
                error("Format file tidak dikenali", 0)
            end

            if opts.OnProgress then opts.OnProgress(0.82, "Inject script ke SL...") end
            local store = SourceBridge.store()
            local injected = 0
            for scr in pairs(store) do
                if typeof(scr) == "Instance" and scr:IsA("LuaSourceContainer") then
                    pcall(injectOneSL, scr)
                    injected += 1
                    if injected % 10 == 0 then task.wait() end
                end
            end
            res.slInjected = injected
        end)
        res.ok = ok
        res.err = (not ok) and tostring(err) or nil
        res.seconds = os.clock() - t0
        res.created = ctx.stats.created
        res.attached = ctx.stats.attached
        res.placeholders = ctx.stats.placeholders
        res.propsSet = ctx.stats.propsSet
        res.propsFailed = ctx.stats.propsFailed
        res.scripts = ctx.stats.scripts
        res.report = buildReport(res)
        return res
    end

    return M
end)()

pcall(function()
    RBXLImporter.setEnv({
        listfiles = listfiles, isfolder = isfolder, readfile = readfile, writefile = writefile,
        getcustomasset = getFn("getcustomasset") or getFn("getsynasset"),
        gethiddenproperty = getFn("gethiddenproperty"),
        sethiddenproperty = getFn("sethiddenproperty"),
    })
end)

local SCAN_DIRS = { "ZADataStorage/Copy Map", "workspace", "Delta/workspace", "delta/workspace", "Android/Delta/workspace", "/sdcard/Delta/workspace", "." }

-- ════════════════════════════════
--   UI PANEL (SCAN | IMPORT)
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer" }) do
    local old = CoreDest:FindFirstChild(name); if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"; ScreenGui.ResetOnSpawn = false; ScreenGui.IgnoreGuiInset = true; ScreenGui.DisplayOrder = 999; ScreenGui.Parent = CoreDest
SourceBridge.setGui(ScreenGui)

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p end
local function stroke(p, col, th) local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton"); b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10; b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent; return b
end
local function mkLbl(parent, txt, sz, pos, col, fs, font, xa)
    local l = Instance.new("TextLabel"); l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1; l.Text = txt
    l.TextColor3 = col or C.txt0; l.TextSize = fs or 10; l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xa or Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 18; l.Parent = parent; return l
end

local ToolbarBtn = mkBtn(ScreenGui, "", UDim2.new(0, 74, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); stroke(ToolbarBtn, C.border, 1.2)
local tbIcon = Instance.new("ImageLabel"); tbIcon.Size = UDim2.new(0, 16, 0, 16); tbIcon.Position = UDim2.new(0, 7, 0.5, -8)
tbIcon.BackgroundTransparency = 1; tbIcon.Image = "rbxassetid://6031280882"; tbIcon.ImageColor3 = C.txt0; tbIcon.ZIndex = 19; tbIcon.Parent = ToolbarBtn
mkLbl(ToolbarBtn, "IKYY", UDim2.new(1, -28, 1, 0), UDim2.new(0, 26, 0, 0), C.txt0, 10, Enum.Font.GothamBold)
local ActiveDot = Instance.new("Frame"); ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn; corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 350, 0, 315); Panel.Position = UDim2.new(0.5, -175, 0.5, -157)
Panel.BackgroundColor3 = C.bg1; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); stroke(Panel, C.border, 1.5)

local hdIcon = Instance.new("ImageLabel"); hdIcon.Size = UDim2.new(0, 18, 0, 18); hdIcon.Position = UDim2.new(0, 12, 0, 12)
hdIcon.BackgroundTransparency = 1; hdIcon.Image = "rbxassetid://6031280882"; hdIcon.ImageColor3 = C.txt0; hdIcon.ZIndex = 18; hdIcon.Parent = Panel
mkLbl(Panel, "IKYY IMPORTER", UDim2.new(1, -76, 0, 18), UDim2.new(0, 35, 0, 10), C.txt0, 12, Enum.Font.GothamBold)
mkLbl(Panel, "FULL RBXL -> IMPORT -> SL (" .. VERSION .. ")", UDim2.new(1, -76, 0, 11), UDim2.new(0, 35, 0, 27), C.txt2, 8)
local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11); corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1)

local scanBtn = mkBtn(Panel, "SCAN", UDim2.new(0.5, -16, 0, 34), UDim2.new(0, 12, 0, 48), C.btnWhite, C.txt0, 11); corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2)
local importBtn = mkBtn(Panel, "IMPORT", UDim2.new(0.5, -16, 0, 34), UDim2.new(0.5, 4, 0, 48), C.bg0, C.txt0, 11); corner(importBtn, 7); stroke(importBtn, C.border, 1.2)

local fileScroll = Instance.new("ScrollingFrame")
fileScroll.Size = UDim2.new(1, -24, 0, 152); fileScroll.Position = UDim2.new(0, 12, 0, 90)
fileScroll.BackgroundColor3 = C.bg2; fileScroll.BorderSizePixel = 0; fileScroll.ScrollBarThickness = 3
fileScroll.CanvasSize = UDim2.new(0, 0, 0, 0); fileScroll.ZIndex = 17; fileScroll.Parent = Panel; corner(fileScroll, 7); stroke(fileScroll, C.border, 1.2)
local listLayout = Instance.new("UIListLayout"); listLayout.Padding = UDim.new(0, 5); listLayout.Parent = fileScroll
local listPad = Instance.new("UIPadding"); listPad.PaddingLeft = UDim.new(0, 6); listPad.PaddingRight = UDim.new(0, 6); listPad.PaddingTop = UDim.new(0, 6); listPad.PaddingBottom = UDim.new(0, 6); listPad.Parent = fileScroll
listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() fileScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12) end)
local emptyLbl = mkLbl(fileScroll, "Klik SCAN untuk menampilkan file", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 10, Enum.Font.Gotham, Enum.TextXAlignment.Center)

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 56); statusCard.Position = UDim2.new(0, 12, 0, 248)
statusCard.BackgroundColor3 = C.bg2; statusCard.BorderSizePixel = 0; statusCard.ZIndex = 17; statusCard.Parent = Panel; corner(statusCard, 7); stroke(statusCard, C.border, 1.2)
local statusLbl = mkLbl(statusCard, "READY — Klik SCAN", UDim2.new(1, -14, 0, 16), UDim2.new(0, 7, 0, 6), C.txt0, 9, Enum.Font.GothamBold)
local barBg = Instance.new("Frame"); barBg.Size = UDim2.new(1, -14, 0, 10); barBg.Position = UDim2.new(0, 7, 0, 25); barBg.BackgroundColor3 = C.bg3; barBg.BorderSizePixel = 0; barBg.ZIndex = 17; barBg.Parent = statusCard; corner(barBg, 4)
local barFill = Instance.new("Frame"); barFill.Size = UDim2.new(0, 0, 1, 0); barFill.BackgroundColor3 = C.ok; barFill.BorderSizePixel = 0; barFill.ZIndex = 18; barFill.Parent = barBg; corner(barFill, 4)
local fileLbl = mkLbl(statusCard, "Target: - | Loaded: 0", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 38), C.txt2, 8)

local function setBar(pct, text)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(barFill, TweenInfo.new(0.2), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
    if text then statusLbl.Text = text end
end

local function refreshMeta()
    fileLbl.Text = string.format("Target: %s | Loaded: %d", activeFile and activeFile.name or "-", totalLoaded)
end

local rowButtons = {}
local function renderFiles(files)
    for _, c in ipairs(fileScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
    rowButtons = {}
    scannedFiles = files
    activeFile = files[1]
    if #files == 0 then
        emptyLbl.Visible = true; emptyLbl.Text = "Tidak ada file RBXL/RBXM"; refreshMeta(); return
    end
    emptyLbl.Visible = false
    for i, info in ipairs(files) do
        local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 34); row.BackgroundColor3 = (i == 1) and C.bg0 or C.bg3
        row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = fileScroll; corner(row, 6); stroke(row, (i == 1) and C.ok or C.border, 1)
        mkLbl(row, info.name, UDim2.new(1, -68, 0, 14), UDim2.new(0, 8, 0, 3), C.txt0, 9, Enum.Font.GothamBold)
        mkLbl(row, string.upper(info.ext) .. " • " .. info.path, UDim2.new(1, -68, 0, 12), UDim2.new(0, 8, 0, 18), C.txt2, 7)
        local pick = mkBtn(row, (i == 1) and "ACTIVE" or "PILIH", UDim2.new(0, 54, 0, 22), UDim2.new(1, -60, 0.5, -11), C.bg2, (i == 1) and C.ok or C.txt0, 8)
        corner(pick, 5); stroke(pick, C.border, 1)
        rowButtons[i] = { info = info, row = row, pick = pick }
        pick.MouseButton1Click:Connect(function()
            activeFile = info
            for _, rb in ipairs(rowButtons) do
                local sel = (rb.info == activeFile)
                rb.row.BackgroundColor3 = sel and C.bg0 or C.bg3
                rb.pick.Text = sel and "ACTIVE" or "PILIH"
                rb.pick.TextColor3 = sel and C.ok or C.txt0
            end
            refreshMeta()
        end)
    end
    refreshMeta()
end

scanBtn.MouseButton1Click:Connect(function()
    if scanBtn.Text == "..." then return end
    scanBtn.Text = "..."
    setBar(0.3, "SCANNING...")
    task.spawn(function()
        local found = RBXLImporter.scanFiles(SCAN_DIRS, 3, RBXLImporter.EXT_ALL)
        renderFiles(found)
        setBar(1, "TAMPIL: " .. #found .. " FILE")
        statusLbl.TextColor3 = (#found > 0) and C.ok or C.warn
        scanBtn.Text = "SCAN"
    end)
end)

importBtn.MouseButton1Click:Connect(function()
    if importBtn.Text == "..." then return end
    local target = activeFile or scannedFiles[1]
    if not target then
        statusLbl.TextColor3 = C.warn
        setBar(0, "Klik SCAN dulu")
        return
    end
    importBtn.Text = "..."
    statusLbl.TextColor3 = C.txt0
    task.spawn(function()
        setBar(0.1, "Membaca file...")
        local data, rerr = RBXLImporter.readFile(target.path)
        if not data or #data == 0 then
            statusLbl.TextColor3 = C.warn
            setBar(1, "ERR: " .. tostring(rerr or "readfile gagal"))
            importBtn.Text = "IMPORT"
            return
        end
        local info = RBXLImporter.analyze(data)
        if info.err then
            statusLbl.TextColor3 = C.warn
            setBar(1, "ERR: " .. tostring(info.err))
            importBtn.Text = "IMPORT"
            return
        end
        local res = RBXLImporter.import(data, {
            FileName = target.name,
            Target = workspace,
            OnProgress = function(p, t) setBar(p, t) end,
        })
        lastReport = res.report or ""
        if res.ok then
            totalLoaded += 1
            statusLbl.TextColor3 = C.ok
            setBar(1, string.format("OK: %d obj • %d scr", res.created or 0, res.scripts or 0))
        else
            statusLbl.TextColor3 = C.warn
            setBar(1, "ERR: " .. tostring(res.err))
        end
        refreshMeta()
        importBtn.Text = "IMPORT"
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

-- HOOKS (__namecall + require)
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
                elseif self.Name == "SaveScriptSourceServerFunction" then
                    local target, newSource = tostring(args[1] or ""), tostring(args[2] or "")
                    for obj in pairs(SourceBridge.store()) do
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
    end
end)

togglePanel(false)
print("[IKYY Studio] Full RBXL Importer " .. VERSION .. " loaded (Camera protected)!")
