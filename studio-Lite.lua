-- PlaceKit + RBXLImporter + IKYY UI (No Firebase, Unlimited, Native saveinstance only, by ikyy)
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
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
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
local VERSION = "r2.1.10-NOFB-NATIVE2-IMP"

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
local readfile   = getFn("readfile")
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
        readfile     = type(readfile) == "function",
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

-- ════════════════════════════════
--   RBXL IMPORTER (NO SOURCE, FORCE ANCHORED ON, SHADOW OFF, SL SYNC)
-- ════════════════════════════════
local RBXLImporter = (function()
    if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
        return {
            unsupported = "Client Roblox ini tidak mendukung library buffer/bit32.",
            EXT = { rbxl = true, rbxlx = true },
            analyze = function() return { err = "buffer tidak tersedia" } end,
            import = function() return { ok = false, err = "buffer tidak tersedia" } end,
            scanFiles = function() return {} end,
            readFile = function() return nil, "buffer tidak tersedia" end,
            setEnv = function() end,
        }
    end

    local S = {}
    do
        local floor = math.floor
        local band, rshift, lshift = bit32.band, bit32.rshift, bit32.lshift
        local readu8, readu16, readu32 = buffer.readu8, buffer.readu16, buffer.readu32
        local writeu8 = buffer.writeu8
        local bcopy, bfill, bcreate = buffer.copy, buffer.fill, buffer.create
        S.X = S.X or {}
        S.pace = S.pace or function() end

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
                    at = at + n
                    left = left - n
                end
            end
        end
        S.copyMatch = copyMatch

        function S.lz4(src, sOff, sLen, dLen, stopAt)
            local cap = dLen
            if stopAt and stopAt < dLen then cap = stopAt end
            local dst = bcreate(cap > 0 and cap or 1)
            local sp, sEnd, dp = sOff, sOff + sLen, 0
            while sp < sEnd do
                local token = readu8(src, sp); sp = sp + 1
                local lit = rshift(token, 4)
                if lit == 15 then
                    local b
                    repeat
                        b = readu8(src, sp); sp = sp + 1
                        lit = lit + b
                    until b ~= 255
                end
                if lit > 0 then
                    if sp + lit > sEnd or dp + lit > dLen then error("LZ4: literal melewati batas data", 0) end
                    if dp + lit >= cap and cap < dLen then
                        bcopy(dst, dp, src, sp, cap - dp)
                        return dst
                    end
                    bcopy(dst, dp, src, sp, lit)
                    sp = sp + lit
                    dp = dp + lit
                end
                if sp >= sEnd then break end
                local off = readu16(src, sp); sp = sp + 2
                if off == 0 or off > dp then error("LZ4: offset tidak valid", 0) end
                local ml = band(token, 15)
                if ml == 15 then
                    local b
                    repeat
                        b = readu8(src, sp); sp = sp + 1
                        ml = ml + b
                    until b ~= 255
                end
                ml = ml + 4
                if dp + ml > dLen then error("LZ4: match melewati batas data", 0) end
                if dp + ml >= cap and cap < dLen then
                    copyMatch(dst, dp, off, cap - dp)
                    return dst
                end
                copyMatch(dst, dp, off, ml)
                dp = dp + ml
            end
            if dp ~= dLen and not (stopAt and dp >= cap) then
                error("LZ4: ukuran hasil tidak cocok (" .. dp .. " dari " .. dLen .. ")", 0)
            end
            return dst
        end

        local function highbit(x)
            local n = 0
            while x > 1 do x = rshift(x, 1); n = n + 1 end
            return n
        end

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
        local ML_DEFAULT = {[0]=1,4,3,2,2,2,2,2,2}
        for i = 9, 45 do ML_DEFAULT[i] = 1 end
        for i = 46, 52 do ML_DEFAULT[i] = -1 end

        local function buildFSE(norm, maxSym, al)
            local size = lshift(1, al)
            local symAt, nextState = {}, {}
            local high = size - 1
            for s = 0, maxSym do
                local c = norm[s] or 0
                if c == -1 then
                    symAt[high] = s
                    high = high - 1
                    nextState[s] = 1
                else
                    nextState[s] = c
                end
            end
            local step = rshift(size, 1) + rshift(size, 3) + 3
            local mask = size - 1
            local pos = 0
            for s = 0, maxSym do
                local c = norm[s] or 0
                for _ = 1, c do
                    symAt[pos] = s
                    pos = band(pos + step, mask)
                    while pos > high do pos = band(pos + step, mask) end
                end
            end
            local sym, nb, base = {}, {}, {}
            for u = 0, size - 1 do
                local s = symAt[u]
                if s == nil then error("ZSTD: distribusi FSE tidak valid", 0) end
                local ns = nextState[s]
                nextState[s] = ns + 1
                local bits = al - highbit(ns)
                sym[u + 1] = s
                nb[u + 1] = bits
                base[u + 1] = lshift(ns, bits) - size
            end
            return {al = al, sym = sym, nb = nb, base = base}
        end

        local PREDEF = {}
        local function predefined(kind)
            local t = PREDEF[kind]
            if t then return t end
            if kind == "ll" then t = buildFSE(LL_DEFAULT, 35, 6)
            elseif kind == "of" then t = buildFSE(OF_DEFAULT, 28, 5)
            else t = buildFSE(ML_DEFAULT, 52, 6) end
            PREDEF[kind] = t
            return t
        end

        local function rleTable(symbol)
            return {al = 0, sym = {symbol}, nb = {0}, base = {0}}
        end

        local function fwdBits(src, pos, bitPos, n, limit)
            local p = pos + rshift(bitPos, 3)
            local sh = band(bitPos, 7)
            local b0 = (p < limit) and readu8(src, p) or 0
            local b1 = (p + 1 < limit) and readu8(src, p + 1) or 0
            local b2 = (p + 2 < limit) and readu8(src, p + 2) or 0
            local v = b0 + b1 * 256 + b2 * 65536
            return band(rshift(v, sh), MASK[n])
        end

        local function readFSE(src, pos, limit, maxSym, maxAL)
            local al = fwdBits(src, pos, 0, 4, limit) + 5
            if al > maxAL then error("ZSTD: accuracy log FSE terlalu besar", 0) end
            local bitPos = 4
            local remaining = lshift(1, al) + 1
            local threshold = lshift(1, al)
            local nbBits = al + 1
            local norm = {}
            local sym = 0
            local prev0 = false
            while remaining > 1 and sym <= maxSym do
                if prev0 then
                    local rep
                    repeat
                        rep = fwdBits(src, pos, bitPos, 2, limit)
                        bitPos = bitPos + 2
                        sym = sym + rep
                    until rep ~= 3
                    if sym > maxSym then error("ZSTD: simbol FSE melebihi batas", 0) end
                end
                local mx = (2 * threshold - 1) - remaining
                local v = fwdBits(src, pos, bitPos, nbBits, limit)
                local count
                if band(v, threshold - 1) < mx then
                    count = band(v, threshold - 1)
                    bitPos = bitPos + nbBits - 1
                else
                    count = v
                    if count >= threshold then count = count - mx end
                    bitPos = bitPos + nbBits
                end
                count = count - 1
                if count < 0 then remaining = remaining - 1 else remaining = remaining - count end
                norm[sym] = count
                sym = sym + 1
                prev0 = (count == 0)
                while remaining < threshold do
                    nbBits = nbBits - 1
                    threshold = rshift(threshold, 1)
                end
            end
            if remaining ~= 1 then error("ZSTD: tabel FSE rusak", 0) end
            return buildFSE(norm, sym - 1, al), pos + rshift(bitPos + 7, 3)
        end

        local function initBack(buf, start, size)
            if size < 1 then error("ZSTD: bitstream kosong", 0) end
            local last = readu8(buf, start + size - 1)
            if last == 0 then error("ZSTD: bitstream tidak valid", 0) end
            local hb = 7
            while band(rshift(last, hb), 1) == 0 do hb = hb - 1 end
            return (size - 1) * 8 + hb
        end

        local function readBack(buf, start, bp, n)
            if n == 0 then return 0, bp end
            local lo = bp - n
            if lo >= 0 then
                local p = start + rshift(lo, 3)
                local sh = band(lo, 7)
                local need = sh + n
                local v = readu8(buf, p)
                if need > 8 then v = v + readu8(buf, p + 1) * 256 end
                if need > 16 then v = v + readu8(buf, p + 2) * 65536 end
                if need > 24 then v = v + readu8(buf, p + 3) * 16777216 end
                if need <= 32 then
                    return band(rshift(v, sh), MASK[n]), lo
                end
                v = v + readu8(buf, p + 4) * 4294967296
                return floor(v / POW2[sh]) % POW2[n], lo
            end
            if bp <= 0 then return 0, lo end
            local v = readu8(buf, start)
            if bp > 8 then v = v + readu8(buf, start + 1) * 256 end
            if bp > 16 then v = v + readu8(buf, start + 2) * 65536 end
            if bp > 24 then v = v + readu8(buf, start + 3) * 16777216 end
            return band(v, MASK[bp]) * POW2[-lo], lo
        end

        local function decodeFSEWeights(buf, pos, compSize)
            local limit = pos + compSize
            local tab, p2 = readFSE(buf, pos, limit, 255, 6)
            local sStart, sSize = p2, limit - p2
            if sSize <= 0 then error("ZSTD: bobot Huffman tanpa bitstream", 0) end
            local bp = initBack(buf, sStart, sSize)
            local al = tab.al
            local sym, nbA, baseA = tab.sym, tab.nb, tab.base
            local s1, s2
            s1, bp = readBack(buf, sStart, bp, al)
            s2, bp = readBack(buf, sStart, bp, al)
            local weights, nw = {}, 0
            local v
            while true do
                weights[nw] = sym[s1 + 1]; nw = nw + 1
                v, bp = readBack(buf, sStart, bp, nbA[s1 + 1])
                s1 = baseA[s1 + 1] + v
                if bp < 0 then weights[nw] = sym[s2 + 1]; nw = nw + 1; break end
                weights[nw] = sym[s2 + 1]; nw = nw + 1
                v, bp = readBack(buf, sStart, bp, nbA[s2 + 1])
                s2 = baseA[s2 + 1] + v
                if bp < 0 then weights[nw] = sym[s1 + 1]; nw = nw + 1; break end
                if nw > 255 then error("ZSTD: bobot Huffman terlalu banyak", 0) end
            end
            return weights, nw
        end

        local function huffFromWeights(weights, nw)
            local total = 0
            for i = 0, nw - 1 do
                local w = weights[i]
                if w > 12 then error("ZSTD: bobot Huffman tidak valid", 0) end
                if w > 0 then total = total + lshift(1, w - 1) end
            end
            if total == 0 then error("ZSTD: bobot Huffman kosong", 0) end
            local maxBits = highbit(total) + 1
            if maxBits > 12 then error("ZSTD: Huffman terlalu dalam", 0) end
            local left = lshift(1, maxBits) - total
            local lw = highbit(left) + 1
            if lshift(1, lw - 1) ~= left then error("ZSTD: jumlah bobot Huffman bukan pangkat dua", 0) end
            weights[nw] = lw
            local ns = nw + 1
            local rankCount, rankStart = {}, {}
            for w = 1, maxBits do rankCount[w] = 0 end
            for i = 0, ns - 1 do
                local w = weights[i]
                if w > 0 then rankCount[w] = rankCount[w] + 1 end
            end
            local acc = 0
            for w = 1, maxBits do
                rankStart[w] = acc
                acc = acc + rankCount[w] * lshift(1, w - 1)
            end
            local hsym, hnb = {}, {}
            for i = 0, ns - 1 do
                local w = weights[i]
                if w > 0 then
                    local len = lshift(1, w - 1)
                    local st = rankStart[w]
                    local nb = maxBits + 1 - w
                    for u = st, st + len - 1 do
                        hsym[u + 1] = i
                        hnb[u + 1] = nb
                    end
                    rankStart[w] = st + len
                end
            end
            return {maxBits = maxBits, sym = hsym, nb = hnb}
        end

        local function readHuffTree(buf, pos)
            local hb = readu8(buf, pos)
            local weights, nw, consumed
            if hb >= 128 then
                nw = hb - 127
                weights = {}
                for i = 0, nw - 1 do
                    local byte = readu8(buf, pos + 1 + rshift(i, 1))
                    weights[i] = (band(i, 1) == 0) and rshift(byte, 4) or band(byte, 15)
                end
                consumed = 1 + rshift(nw + 1, 1)
            else
                weights, nw = decodeFSEWeights(buf, pos + 1, hb)
                consumed = 1 + hb
            end
            return huffFromWeights(weights, nw), consumed
        end

        local function decodeHuffStream(buf, start, size, huff, out, outOff, count)
            local bp = initBack(buf, start, size)
            local maxBits = huff.maxBits
            local hsym, hnb = huff.sym, huff.nb
            local mask = MASK[maxBits]
            for i = 0, count - 1 do
                local lo = bp - maxBits
                local v
                if lo >= 0 then
                    local p = start + rshift(lo, 3)
                    local x = readu8(buf, p) + readu8(buf, p + 1) * 256 + readu8(buf, p + 2) * 65536
                    v = band(rshift(x, band(lo, 7)), mask)
                elseif bp > 0 then
                    local x = readu8(buf, start) + readu8(buf, start + 1) * 256
                    v = band(x, MASK[bp]) * POW2[-lo]
                else
                    v = 0
                end
                local idx = v + 1
                writeu8(out, outOff + i, hsym[idx])
                bp = bp - hnb[idx]
            end
            if bp ~= 0 then error("ZSTD: aliran Huffman tidak habis tepat", 0) end
        end

        local function decodeLiterals(buf, pos, ctx)
            local b0 = readu8(buf, pos)
            local ltype = band(b0, 3)
            local sf = band(rshift(b0, 2), 3)
            if ltype <= 1 then
                local regen, hdr
                if sf == 0 or sf == 2 then
                    regen = rshift(b0, 3); hdr = 1
                elseif sf == 1 then
                    regen = rshift(b0, 4) + readu8(buf, pos + 1) * 16; hdr = 2
                else
                    regen = rshift(b0, 4) + readu8(buf, pos + 1) * 16 + readu8(buf, pos + 2) * 4096; hdr = 3
                end
                if ltype == 0 then return buf, pos + hdr, regen, pos + hdr + regen end
                local tmp = bcreate(regen > 0 and regen or 1)
                if regen > 0 then bfill(tmp, 0, readu8(buf, pos + hdr), regen) end
                return tmp, 0, regen, pos + hdr + 1
            end
            local hdr, regen, comp, nstreams
            if sf <= 1 then
                local v = b0 + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536
                hdr = 3; regen = band(rshift(v, 4), 1023); comp = band(rshift(v, 14), 1023); nstreams = (sf == 0) and 1 or 4
            elseif sf == 2 then
                local v = readu32(buf, pos)
                hdr = 4; regen = band(rshift(v, 4), 16383); comp = band(rshift(v, 18), 16383); nstreams = 4
            else
                local v0 = readu32(buf, pos); local v1 = readu8(buf, pos + 4)
                hdr = 5; regen = band(rshift(v0, 4), 262143); comp = rshift(v0, 22) + v1 * 1024; nstreams = 4
            end
            local sStart, sSize = pos + hdr, comp
            local huff
            if ltype == 2 then
                local used; huff, used = readHuffTree(buf, sStart); sStart = sStart + used; sSize = comp - used; ctx.huff = huff
            else
                huff = ctx.huff; if not huff then error("ZSTD: literal treeless tanpa tabel Huffman sebelumnya", 0) end
            end
            if sSize < 1 then error("ZSTD: stream literal kosong", 0) end
            local out = ctx.lit
            if not out or buffer.len(out) < regen then out = bcreate(regen < 131072 and 131072 or regen); ctx.lit = out end
            if nstreams == 1 then
                decodeHuffStream(buf, sStart, sSize, huff, out, 0, regen)
            else
                local s1 = readu16(buf, sStart); local s2 = readu16(buf, sStart + 2); local s3 = readu16(buf, sStart + 4)
                local s4 = sSize - 6 - s1 - s2 - s3
                if s4 < 1 then error("ZSTD: ukuran stream literal tidak valid", 0) end
                local seg = floor((regen + 3) / 4); local p = sStart + 6
                decodeHuffStream(buf, p, s1, huff, out, 0, seg)
                decodeHuffStream(buf, p + s1, s2, huff, out, seg, seg)
                decodeHuffStream(buf, p + s1 + s2, s3, huff, out, seg * 2, seg)
                decodeHuffStream(buf, p + s1 + s2 + s3, s4, huff, out, seg * 3, regen - seg * 3)
            end
            return out, 0, regen, pos + hdr + comp
        end

        local function pickTable(mode, kind, buf, pos, limit, maxSym, maxAL, ctx)
            local t
            if mode == 0 then t = predefined(kind)
            elseif mode == 1 then t = rleTable(readu8(buf, pos)); pos = pos + 1
            elseif mode == 2 then t, pos = readFSE(buf, pos, limit, maxSym, maxAL)
            else t = ctx[kind]; if not t then error("ZSTD: repeat mode tanpa tabel sebelumnya", 0) end end
            ctx[kind] = t; return t, pos
        end

        local function decodeBlock(buf, pos, blockEnd, dst, dp, dLen, ctx)
            local litBuf, litOff, litLen
            litBuf, litOff, litLen, pos = decodeLiterals(buf, pos, ctx)
            local b0 = readu8(buf, pos); pos = pos + 1
            local nbSeq
            if b0 == 0 then nbSeq = 0
            elseif b0 < 128 then nbSeq = b0
            elseif b0 < 255 then nbSeq = (b0 - 128) * 256 + readu8(buf, pos); pos = pos + 1
            else nbSeq = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + 32512; pos = pos + 2 end
            local lp = 0
            if nbSeq > 0 then
                local modes = readu8(buf, pos); pos = pos + 1
                local ll, of, ml
                ll, pos = pickTable(rshift(modes, 6), "ll", buf, pos, blockEnd, 35, 9, ctx)
                of, pos = pickTable(band(rshift(modes, 4), 3), "of", buf, pos, blockEnd, 31, 8, ctx)
                ml, pos = pickTable(band(rshift(modes, 2), 3), "ml", buf, pos, blockEnd, 52, 9, ctx)
                local sStart, sSize = pos, blockEnd - pos
                local bp = initBack(buf, sStart, sSize)
                local llSym, llNb, llBase = ll.sym, ll.nb, ll.base
                local ofSym, ofNb, ofBase = of.sym, of.nb, of.base
                local mlSym, mlNb, mlBase = ml.sym, ml.nb, ml.base
                local sLL, sOF, sML
                sLL, bp = readBack(buf, sStart, bp, ll.al)
                sOF, bp = readBack(buf, sStart, bp, of.al)
                sML, bp = readBack(buf, sStart, bp, ml.al)
                local rep1, rep2, rep3 = ctx.rep1, ctx.rep2, ctx.rep3
                for i = 1, nbSeq do
                    local ofCode = ofSym[sOF + 1]; local mlCode = mlSym[sML + 1]; local llCode = llSym[sLL + 1]
                    local v, ofv; v, bp = readBack(buf, sStart, bp, ofCode); ofv = POW2[ofCode] + v
                    local mlen; v, bp = readBack(buf, sStart, bp, ML_BITS[mlCode]); mlen = ML_BASE[mlCode] + v
                    local llen; v, bp = readBack(buf, sStart, bp, LL_BITS[llCode]); llen = LL_BASE[llCode] + v
                    local off
                    if ofv > 3 then off = ofv - 3; rep3 = rep2; rep2 = rep1; rep1 = off
                    elseif llen == 0 then
                        if ofv == 1 then off = rep2; rep2 = rep1; rep1 = off
                        elseif ofv == 2 then off = rep3; rep3 = rep2; rep2 = rep1; rep1 = off
                        else off = rep1 - 1; rep3 = rep2; rep2 = rep1; rep1 = off end
                    else
                        if ofv == 1 then off = rep1 elseif ofv == 2 then off = rep2; rep2 = rep1; rep1 = off else off = rep3; rep3 = rep2; rep2 = rep1; rep1 = off end
                    end
                    if llen > 0 then
                        if lp + llen > litLen or dp + llen > dLen then error("ZSTD: literal melewati batas", 0) end
                        bcopy(dst, dp, litBuf, litOff + lp, llen); lp = lp + llen; dp = dp + llen
                    end
                    if off < 1 or off > dp then error("ZSTD: offset melebihi history", 0) end
                    if dp + mlen > dLen then error("ZSTD: match melewati batas", 0) end
                    copyMatch(dst, dp, off, mlen); dp = dp + mlen
                    if i < nbSeq then
                        v, bp = readBack(buf, sStart, bp, llNb[sLL + 1]); sLL = llBase[sLL + 1] + v
                        v, bp = readBack(buf, sStart, bp, mlNb[sML + 1]); sML = mlBase[sML + 1] + v
                        v, bp = readBack(buf, sStart, bp, ofNb[sOF + 1]); sOF = ofBase[sOF + 1] + v
                    end
                end
                if bp < 0 then error("ZSTD: bitstream sequence overflow", 0) end
                ctx.rep1, ctx.rep2, ctx.rep3 = rep1, rep2, rep3
            end
            local rest = litLen - lp
            if rest > 0 then
                if dp + rest > dLen then error("ZSTD: literal sisa melewati batas", 0) end
                bcopy(dst, dp, litBuf, litOff + lp, rest); dp = dp + rest
            end
            return dp
        end

        function S.zstd(src, sOff, sLen, dLen, stopAt)
            local buf = bcreate(sLen + 8); bcopy(buf, 0, src, sOff, sLen)
            if stopAt and stopAt + 131072 < dLen then dLen = stopAt + 131072 end
            local dst = bcreate(dLen > 0 and dLen or 1)
            local pos, dp = 0, 0
            while pos + 4 <= sLen and dp < dLen do
                local magic = readu32(buf, pos)
                if magic == 4247762216 then
                    local fhd = readu8(buf, pos + 4); pos = pos + 5
                    local fcsFlag = rshift(fhd, 6); local single = band(rshift(fhd, 5), 1); local hasSum = band(rshift(fhd, 2), 1); local didFlag = band(fhd, 3)
                    if single == 0 then pos = pos + 1 end
                    if didFlag == 1 then pos = pos + 1 elseif didFlag == 2 then pos = pos + 2 elseif didFlag == 3 then pos = pos + 4 end
                    if fcsFlag == 0 then if single == 1 then pos = pos + 1 end elseif fcsFlag == 1 then pos = pos + 2 elseif fcsFlag == 2 then pos = pos + 4 else pos = pos + 8 end
                    local ctx = {rep1 = 1, rep2 = 4, rep3 = 8}
                    while true do
                        local h = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536; pos = pos + 3
                        local last = band(h, 1); local btype = band(rshift(h, 1), 3); local bsize = rshift(h, 3)
                        if btype == 0 then if dp + bsize > dLen then error("ZSTD: blok raw melewati batas", 0) end; bcopy(dst, dp, buf, pos, bsize); dp = dp + bsize; pos = pos + bsize
                        elseif btype == 1 then if dp + bsize > dLen then error("ZSTD: blok RLE melewati batas", 0) end; if bsize > 0 then bfill(dst, dp, readu8(buf, pos), bsize) end; dp = dp + bsize; pos = pos + 1
                        elseif btype == 2 then dp = decodeBlock(buf, pos, pos + bsize, dst, dp, dLen, ctx); pos = pos + bsize
                        else error("ZSTD: tipe blok tidak dikenal", 0) end
                        if last == 1 then break end
                        if stopAt and dp >= stopAt then return dst end
                    end
                    if hasSum == 1 then pos = pos + 4 end
                elseif band(magic, 4294967280) == 407710288 then pos = pos + 8 + readu32(buf, pos + 4)
                else error("ZSTD: magic frame tidak dikenal", 0) end
            end
            if dp ~= dLen and not (stopAt and dp >= stopAt) then error("ZSTD: ukuran hasil tidak cocok (" .. dp .. " dari " .. dLen .. ")", 0) end
            return dst
        end

        function S.decompress(src, sOff, sLen, dLen, stopAt)
            if sLen >= 4 and readu32(src, sOff) == 4247762216 then return S.zstd(src, sOff, sLen, dLen, stopAt) end
            return S.lz4(src, sOff, sLen, dLen, stopAt)
        end
    end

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
        local function rint(cb, base, n, i) local v = be32(cb, base, n, i); local h = rshift(v, 1); if band(v, 1) == 1 then return -h - 1 end; return h end

        local G = {}
        G[0x01] = function(cb, p0, pEnd, n) local offs, lens, p = {}, {}, p0; for i = 1, n do if p + 4 > pEnd then error("PROP String terpotong", 0) end; local len = readu32(cb, p); if p + 4 + len > pEnd then error("PROP String terpotong", 0) end; offs[i] = p + 4; lens[i] = len; p = p + 4 + len end; return function(i) return readstring(cb, offs[i + 1], lens[i + 1]) end end
        G[0x02] = function(cb, p0) return function(i) return readu8(cb, p0 + i) ~= 0 end end
        G[0x03] = function(cb, p0, pEnd, n) return function(i) return rint(cb, p0, n, i) end end
        G[0x04] = function(cb, p0, pEnd, n) return function(i) return rfloat(cb, p0, n, i) end end
        G[0x05] = function(cb, p0) return function(i) return readf64(cb, p0 + 8 * i) end end
        G[0x06] = function(cb, p0, pEnd, n) return function(i) return UDim.new(rfloat(cb, p0, n, i), rint(cb, p0 + 4 * n, n, i)) end end
        G[0x07] = function(cb, p0, pEnd, n) return function(i) return UDim2.new(rfloat(cb, p0, n, i), rint(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 4 * n, n, i), rint(cb, p0 + 12 * n, n, i)) end end
        G[0x08] = function(cb, p0) return function(i) local b = p0 + 24 * i; return Ray.new(Vector3.new(readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8)), Vector3.new(readf32(cb, b + 12), readf32(cb, b + 16), readf32(cb, b + 20))) end end
        G[0x09] = function(cb, p0) return function(i) local v = readu8(cb, p0 + i); local list = {}; if band(v, 1) ~= 0 then list[#list + 1] = Enum.NormalId.Front end; if band(v, 2) ~= 0 then list[#list + 1] = Enum.NormalId.Bottom end; if band(v, 4) ~= 0 then list[#list + 1] = Enum.NormalId.Left end; if band(v, 8) ~= 0 then list[#list + 1] = Enum.NormalId.Back end; if band(v, 16) ~= 0 then list[#list + 1] = Enum.NormalId.Top end; if band(v, 32) ~= 0 then list[#list + 1] = Enum.NormalId.Right end; return Faces.new(table.unpack(list)) end end
        G[0x0a] = function(cb, p0) return function(i) local v = readu8(cb, p0 + i); local list = {}; if band(v, 1) ~= 0 then list[#list + 1] = Enum.Axis.X end; if band(v, 2) ~= 0 then list[#list + 1] = Enum.Axis.Y end; if band(v, 4) ~= 0 then list[#list + 1] = Enum.Axis.Z end; return Axes.new(table.unpack(list)) end end
        G[0x0b] = function(cb, p0, pEnd, n) return function(i) local num = be32(cb, p0, n, i); local ok, bc = pcall(BrickColor.new, num); return ok and bc or BrickColor.new(194) end end
        G[0x0c] = function(cb, p0, pEnd, n) return function(i) return Color3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
        G[0x0d] = function(cb, p0, pEnd, n) return function(i) return Vector2.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i)) end end
        G[0x0e] = function(cb, p0, pEnd, n) return function(i) return Vector3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
        local function cframeColumn(cb, p0, n)
            local ids, rots, p = {}, {}, p0
            for i = 1, n do local id = readu8(cb, p); p = p + 1; ids[i] = id; if id == 0 then rots[i] = p; p = p + 36 end end
            local pos = p
            return function(i)
                local x, y, z = rfloat(cb, pos, n, i), rfloat(cb, pos + 4 * n, n, i), rfloat(cb, pos + 8 * n, n, i)
                local id = ids[i + 1]
                if id == 0 then local r = rots[i + 1]; return CFrame.new(x, y, z, readf32(cb, r), readf32(cb, r + 4), readf32(cb, r + 8), readf32(cb, r + 12), readf32(cb, r + 16), readf32(cb, r + 20), readf32(cb, r + 24), readf32(cb, r + 28), readf32(cb, r + 32)) end
                local m = CF_IDS[id]; if id == 2 or not m then return CFrame.new(x, y, z) end
                return CFrame.new(x, y, z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9])
            end, pos + 12 * n
        end
        G[0x10] = function(cb, p0, pEnd, n) return cframeColumn(cb, p0, n) end
        G[0x12] = function(cb, p0, pEnd, n) return function(i) return be32(cb, p0, n, i) end end
        G[0x13] = function(cb, p0, pEnd, n) local arr, acc = {}, 0; for i = 0, n - 1 do acc = acc + rint(cb, p0, n, i); arr[i + 1] = acc end; return function(i) return arr[i + 1] end end
        G[0x14] = function(cb, p0) return function(i) local b = p0 + 6 * i; return Vector3int16.new(readi16(cb, b), readi16(cb, b + 2), readi16(cb, b + 4)) end end
        G[0x15] = function(cb, p0, pEnd, n) local offs, cnts, p = {}, {}, p0; for i = 1, n do local c = readu32(cb, p); offs[i] = p + 4; cnts[i] = c; p = p + 4 + c * 12 end; return function(i) local b, c, kps = offs[i + 1], cnts[i + 1], {}; for k = 0, c - 1 do local q = b + k * 12; kps[k + 1] = NumberSequenceKeypoint.new(readf32(cb, q), readf32(cb, q + 4), readf32(cb, q + 8)) end; local ok, ns = pcall(NumberSequence.new, kps); return ok and ns or NumberSequence.new(0) end end
        G[0x16] = function(cb, p0, pEnd, n) local offs, cnts, p = {}, {}, p0; for i = 1, n do local c = readu32(cb, p); offs[i] = p + 4; cnts[i] = c; p = p + 4 + c * 20 end; return function(i) local b, c, kps = offs[i + 1], cnts[i + 1], {}; for k = 0, c - 1 do local q = b + k * 20; kps[k + 1] = ColorSequenceKeypoint.new(readf32(cb, q), Color3.new(readf32(cb, q + 4), readf32(cb, q + 8), readf32(cb, q + 12))) end; local ok, cs = pcall(ColorSequence.new, kps); return ok and cs or ColorSequence.new(Color3.new(1, 1, 1)) end end
        G[0x17] = function(cb, p0) return function(i) local a, b = readf32(cb, p0 + 8 * i), readf32(cb, p0 + 8 * i + 4); local ok, nr = pcall(NumberRange.new, a, b); return ok and nr or NumberRange.new(0, 0) end end
        G[0x18] = function(cb, p0, pEnd, n) return function(i) return Rect.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 12 * n, n, i)) end end
        G[0x19] = function(cb, p0, pEnd, n) local offs, flags, p = {}, {}, p0; for i = 1, n do local f = readu8(cb, p); flags[i] = f; offs[i] = p + 1; p = p + 1; if band(f, 1) ~= 0 then p = p + 20; if band(f, 2) ~= 0 then p = p + 4 end end end; return function(i) local f = flags[i + 1]; if band(f, 1) == 0 then return S.NIL end; local b = offs[i + 1]; local ok, pp; if band(f, 2) ~= 0 then ok, pp = pcall(PhysicalProperties.new, readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8), readf32(cb, b + 12), readf32(cb, b + 16), readf32(cb, b + 20)) end; if not ok then ok, pp = pcall(PhysicalProperties.new, readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8), readf32(cb, b + 12), readf32(cb, b + 16)) end; return ok and pp or S.NIL end end
        G[0x1a] = function(cb, p0, pEnd, n) return function(i) return Color3.fromRGB(readu8(cb, p0 + i), readu8(cb, p0 + n + i), readu8(cb, p0 + 2 * n + i)) end end
        G[0x1b] = function(cb, p0, pEnd, n) return function(i) local v = 0; for k = 0, 7 do v = v * 256 + readu8(cb, p0 + k * n + i) end; local low = v % 2; local half = (v - low) / 2; return low == 1 and -(half + 1) or half end end
        G[0x1c] = function(cb, p0, pEnd, n, model) local sstr = model and model.sstr or {}; return function(i) return sstr[be32(cb, p0, n, i) + 1] end end
        G[0x1e] = function(cb, p0, pEnd, n) if readu8(cb, p0) ~= 0x10 then error("OptionalCoordinateFrame: tipe CFrame tidak ditemukan", 0) end; local getCF, p = cframeColumn(cb, p0 + 1, n); if readu8(cb, p) ~= 0x02 then error("OptionalCoordinateFrame: array bool tidak ditemukan", 0) end; local flagBase = p + 1; return function(i) return readu8(cb, flagBase + i) ~= 0 and getCF(i) or S.NIL end end
        local fontCache = {}
        local function makeFont(family, weight, style)
            local key = family .. "|" .. weight .. "|" .. style; local f = fontCache[key]; if f then return f end
            local w, st; for _, it in ipairs(Enum.FontWeight:GetEnumItems()) do if it.Value == weight then w = it break end end; for _, it in ipairs(Enum.FontStyle:GetEnumItems()) do if it.Value == style then st = it break end end
            local ok, fnt = pcall(Font.new, family, w or Enum.FontWeight.Regular, st or Enum.FontStyle.Normal); if not ok then fnt = Font.new("rbxasset://fonts/families/SourceSansPro.json") end
            fontCache[key] = fnt; return fnt
        end
        S.makeFont = makeFont
        G[0x20] = function(cb, p0, pEnd, n) local fam, wt, st, p = {}, {}, {}, p0; for i = 1, n do local l = readu32(cb, p); fam[i] = readstring(cb, p + 4, l); p = p + 4 + l; wt[i] = readu16(cb, p); st[i] = readu8(cb, p + 2); p = p + 3; local l2 = readu32(cb, p); p = p + 4 + l2 end; return function(i) return makeFont(fam[i + 1], wt[i + 1], st[i + 1]) end end
        G[0x22] = function(cb, p0, pEnd, n) local p = p0 + 4 * n; local uriCount = readu32(cb, p); p = p + 4; local uris = {}; for k = 1, uriCount do local l = readu32(cb, p); uris[k] = readstring(cb, p + 4, l); p = p + 4 + l end; local map, c, types, c1, c2 = {}, 0, {}, 0, 0; for i = 0, n - 1 do local t = be32(cb, p0, n, i); types[i] = t; if t == 1 then c1 = c1 + 1 elseif t == 2 then c2 = c2 + 1 end end; local uriCode = (c1 ~= uriCount and c2 == uriCount and uriCount > 0) and 2 or 1; for i = 0, n - 1 do if types[i] == uriCode then c = c + 1; map[i + 1] = uris[c] end end; return function(i) local uri = map[i + 1]; if uri == nil or uri == "" then return S.NIL end; if Content and Content.fromUri then local ok, ct = pcall(Content.fromUri, uri); if ok then return ct end end; return uri end end
        S.binTypeNames = {
            [0x01] = "String", [0x02] = "Bool", [0x03] = "Int32", [0x04] = "Float32", [0x05] = "Float64",
            [0x06] = "UDim", [0x07] = "UDim2", [0x08] = "Ray", [0x09] = "Faces", [0x0a] = "Axes",
            [0x0b] = "BrickColor", [0x0c] = "Color3", [0x0d] = "Vector2", [0x0e] = "Vector3", [0x10] = "CFrame",
            [0x12] = "Enum", [0x13] = "Referent", [0x14] = "Vector3int16", [0x15] = "NumberSequence",
            [0x16] = "ColorSequence", [0x17] = "NumberRange", [0x18] = "Rect", [0x19] = "PhysicalProperties",
            [0x1a] = "Color3uint8", [0x1b] = "Int64", [0x1c] = "SharedString", [0x1d] = "Bytecode",
            [0x1e] = "OptionalCoordinateFrame", [0x1f] = "UniqueId", [0x20] = "Font", [0x22] = "Content",
        }
        function S.binOpen(fb, flen)
            if flen < 32 then error("File terlalu kecil untuk .rbxl", 0) end
            if readstring(fb, 0, 14) ~= SIG then error("Header biner tidak valid", 0) end
            local bin = {fb = fb, flen = flen, version = readu16(fb, 14), classCount = readi32(fb, 16), instCount = readi32(fb, 20), chunks = {}, compression = "TANPA"}
            local pos, chunks = 32, bin.chunks
            while pos + 16 <= flen do
                local name = readstring(fb, pos, 4); local zpos = string.find(name, "\0", 1, true); if zpos then name = string.sub(name, 1, zpos - 1) end
                local comp = readu32(fb, pos + 4); local unc = readu32(fb, pos + 8); local dataOff = pos + 16; local dataLen = (comp == 0) and unc or comp
                if dataOff + dataLen > flen then error("Chunk " .. name .. " terpotong", 0) end
                chunks[#chunks + 1] = {name = name, comp = comp, unc = unc, off = dataOff, len = dataLen}
                if comp ~= 0 and bin.compression == "TANPA" and dataLen >= 4 then bin.compression = (readu32(fb, dataOff) == 4247762216) and "ZSTD" or "LZ4" end
                pos = dataOff + dataLen; if name == "END" then break end
            end
            if #chunks == 0 or chunks[#chunks].name ~= "END" then error("Chunk END tidak ditemukan", 0) end
            return bin
        end
        function S.binChunk(bin, ch) if ch.comp == 0 then return bin.fb, ch.off, ch.unc end; return S.decompress(bin.fb, ch.off, ch.len, ch.unc), 0, ch.unc end
        function S.binPrefix(bin, ch, want) if ch.comp == 0 then return bin.fb, ch.off end; if want > ch.unc then want = ch.unc end; return S.decompress(bin.fb, ch.off, ch.len, ch.unc, want), 0 end
        local function readRefs(buf, p, n) local arr, acc = {}, 0; for i = 0, n - 1 do acc = acc + rint(buf, p, n, i); arr[i + 1] = acc; if i % 20000 == 19999 then S.pace() end end; return arr end
        function S.binLoad(bin)
            local model = {kind = "binary", bin = bin, classes = {}, classList = {}, props = {}, parent = {}, kids = {}, roots = {}, nodeClass = {}, sstr = {}, meta = {}, count = 0}
            local prnt
            for _, ch in ipairs(bin.chunks) do
                local nm = ch.name
                if nm == "INST" then
                    local b, o = S.binChunk(bin, ch); local p = o; local cid = readu32(b, p); p = p + 4; local nlen = readu32(b, p); p = p + 4; local cname = readstring(b, p, nlen); p = p + nlen; local fmt = readu8(b, p); p = p + 1; local count = readu32(b, p); p = p + 4; local refs = readRefs(b, p, count)
                    local cls = {id = cid, name = cname, isService = (fmt == 1), count = count, refs = refs, props = {}}
                    model.classes[cid] = cls; model.classList[#model.classList + 1] = cls; model.count = model.count + count
                    for i = 1, count do model.nodeClass[refs[i] + 1] = cls end; S.pace()
                elseif nm == "PRNT" then prnt = ch
                elseif nm == "SSTR" then
                    local b, o = S.binChunk(bin, ch); local p = o + 4; local count = readu32(b, p); p = p + 4; local arr = {}; for i = 1, count do p = p + 16; local sl = readu32(b, p); arr[i] = readstring(b, p + 4, sl); p = p + 4 + sl end; model.sstr = arr
                end
            end
            for _, ch in ipairs(bin.chunks) do
                if ch.name == "PROP" then
                    local want = ch.unc < 400 and ch.unc or 400; local b, o = S.binPrefix(bin, ch, want); local cid = readu32(b, o); local nlen = readu32(b, o + 4); local pname = readstring(b, o + 8, nlen); local tid = readu8(b, o + 8 + nlen)
                    local cls = model.classes[cid]; if cls and pname ~= "Source" then cls.props[#cls.props + 1] = {name = pname, tid = tid, chunk = ch, head = 8 + nlen + 1} end; S.pace()
                end
            end
            if not prnt then error("Chunk PRNT tidak ditemukan", 0) end
            do
                local b, o = S.binChunk(bin, prnt); local p = o + 1; local count = readu32(b, p); p = p + 4; local childRefs = readRefs(b, p, count); local parentRefs = readRefs(b, p + 4 * count, count)
                local parent, kids, roots = model.parent, model.kids, model.roots
                for i = 1, count do local c, pr = childRefs[i] + 1, parentRefs[i]; if pr < 0 then parent[c] = 0; roots[#roots + 1] = c else pr = pr + 1; parent[c] = pr; local k = kids[pr]; if not k then k = {}; kids[pr] = k end; k[#k + 1] = c end; if i % 20000 == 0 then S.pace() end end
            end
            return model
        end
        function S.binColumns(model, cls)
            local cols, bin = {}, model.bin
            for _, pr in ipairs(cls.props) do
                local gf = G[pr.tid]
                if gf then local b, o, l = S.binChunk(bin, pr.chunk); local ok, getter = pcall(gf, b, o + pr.head, o + l, cls.count, model); cols[#cols + 1] = {name = pr.name, tid = pr.tid, get = ok and getter or nil} end
            end
            return cols
        end
    end

    do
        local find, sub, byte, gsub, match, gmatch = string.find, string.sub, string.byte, string.gsub, string.match, string.gmatch
        local char, concat = string.char, table.concat
        local band, rshift = bit32.band, bit32.rshift
        local floor = math.floor
        local B64 = {}; do local alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"; for i = 1, #alpha do B64[byte(alpha, i)] = i - 1 end end
        function S.base64decode(s)
            if find(s, "%s") then s = gsub(s, "%s+", "") end; local n = #s; if n == 0 then return "" end
            local out, oi, i = {}, 0, 1
            while i + 3 <= n do
                local a, b, c, d = byte(s, i, i + 3); local va, vb, vc, vd = B64[a], B64[b], B64[c], B64[d]
                if not (va and vb) then error("base64 tidak valid", 0) end
                if c == 61 then oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16))
                elseif d == 61 then oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16), (vb % 16) * 16 + floor(vc / 4))
                else oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16), (vb % 16) * 16 + floor(vc / 4), (vc % 4) * 64 + vd) end
                i = i + 4
            end
            return concat(out)
        end
        local ENT = {amp = "&", lt = "<", gt = ">", quot = '"', apos = "'"}
        local function unescape(s) if not find(s, "&", 1, true) then return s end; return gsub(s, "&(%a+);", function(n) return ENT[n] or ("&" .. n .. ";") end) end
        local function num(t) return tonumber(t) or 0 end
        local function child(inner, tag) return match(inner, "<" .. tag .. ">([^<]*)</" .. tag .. ">") end
        local function childNum(inner, tag) return num(child(inner, tag)) end
        local function parseCF(inner) return CFrame.new(childNum(inner, "X"), childNum(inner, "Y"), childNum(inner, "Z"), childNum(inner, "R00"), childNum(inner, "R01"), childNum(inner, "R02"), childNum(inner, "R10"), childNum(inner, "R11"), childNum(inner, "R12"), childNum(inner, "R20"), childNum(inner, "R21"), childNum(inner, "R22")) end
        local XD = {
            ["string"] = function(t, cdata) return "String", cdata and t or unescape(t) end,
            ["bool"] = function(t) return "Bool", (match(t, "^%s*(%a+)") == "true") end,
            ["int"] = function(t) return "Int32", floor(num(t)) end,
            ["float"] = function(t) return "Float32", num(t) end,
            ["double"] = function(t) return "Float64", num(t) end,
            ["token"] = function(t) return "Enum", floor(num(t)) end,
            ["BrickColor"] = function(t) return "BrickColor", floor(num(t)) end,
            ["Ref"] = function(t) return "Referent", (match(t, "^%s*(.-)%s*$")) end,
            ["SharedString"] = function(t) return "SharedString", (match(t, "^%s*(.-)%s*$")) end,
            ["BinaryString"] = function(t) return "String", S.base64decode(t) end,
            ["Vector2"] = function(t) return "Vector2", Vector2.new(childNum(t, "X"), childNum(t, "Y")) end,
            ["Vector3"] = function(t) return "Vector3", Vector3.new(childNum(t, "X"), childNum(t, "Y"), childNum(t, "Z")) end,
            ["CoordinateFrame"] = function(t) return "CFrame", parseCF(t) end,
            ["UDim2"] = function(t) return "UDim2", UDim2.new(childNum(t, "XS"), floor(childNum(t, "XO")), childNum(t, "YS"), floor(childNum(t, "YO"))) end,
            ["Color3"] = function(t) if find(t, "<R>", 1, true) then return "Color3", Color3.new(childNum(t, "R"), childNum(t, "G"), childNum(t, "B")) end; local v = floor(num(t)); return "Color3uint8", Color3.fromRGB(band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)) end,
        }
        XD["ProtectedString"] = XD["string"]; XD["CFrame"] = XD["CoordinateFrame"]; XD["Color3uint8"] = XD["Color3"]
        local function attr(tagText, name) return match(tagText, "%f[%w]" .. name .. '%s*=%s*"([^"]*)"') end
        local function readText(data, p, tag)
            local close = find(data, "</" .. tag .. ">", p, true); if not close then error("tag penutup tidak ditemukan", 0) end
            return sub(data, p, close - 1), close + #tag + 3, false
        end
        function S.xmlWalk(data, handlers)
            local pn, pk, pv = {}, {}, {}; local stack, depth, pos, itemCount, len = {}, 0, 1, 0, #data
            local function resolve(entry, np)
                local parentIdx = depth > 1 and (stack[depth - 1].idx or 0) or 0
                entry.idx = handlers.item(entry.class, entry.ref, parentIdx, pn, pk, pv, np, pos)
                itemCount = itemCount + 1; if itemCount % 2000 == 0 then S.pace() end
            end
            while pos <= len do
                local lt = find(data, "<", pos, true); if not lt then break end; local c = byte(data, lt + 1)
                if c == 47 then local gt = find(data, ">", lt, true); if not gt then break end; local tag = sub(data, lt + 2, gt - 1); if tag == "Item" then local top = stack[depth]; if top and top.idx == nil then resolve(top, 0) end; stack[depth] = nil; depth = depth - 1 elseif tag == "roblox" then break end; pos = gt + 1
                else
                    local gt = find(data, ">", lt, true); if not gt then break end; local _, _, tag = find(data, "^([%w_:%.%-]+)", lt + 1)
                    if tag == "Item" then local top = stack[depth]; if top and top.idx == nil then resolve(top, 0) end; local head = sub(data, lt, gt); depth = depth + 1; stack[depth] = {class = unescape(attr(head, "class") or "Instance"), ref = attr(head, "referent")}; pos = gt + 1
                    elseif tag == "Properties" then
                        local np, top = 0, stack[depth]; local p = gt + 1
                        while true do
                            local plt = find(data, "<", p, true); if not plt then break end
                            if byte(data, plt + 1) == 47 then p = find(data, ">", plt, true) + 1; break end
                            local pgt = find(data, ">", plt, true); local _, _, ptag = find(data, "^([%w_]+)", plt + 1); local pname = attr(sub(data, plt, pgt), "name")
                            if pname == "Source" then local _, after = readText(data, pgt + 1, ptag); p = after
                            else local text, after, isCdata = readText(data, pgt + 1, ptag); local dec = XD[ptag]; if dec and pname then local ok, k, v = pcall(dec, text, isCdata); if ok and k then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), k, v end end; p = after end
                        end
                        pos = p; if top and top.idx == nil then resolve(top, np) end
                    else pos = gt + 1 end
                end
            end
            return itemCount
        end
        function S.detectFormat(head) if sub(head, 1, 8) == "<roblox!" then return "binary" end; if find(head, "<roblox", 1, true) then return "xml" end; return nil end
    end

    do
        local clock, sub, format, concat = os.clock, string.sub, string.format, table.concat
        local CANCEL = {}; S.CANCEL = CANCEL
        local SCRIPT_CLASSES = { Script = true, LocalScript = true, ModuleScript = true }
        local IGNORE_SERVICES = { Players = true, NetworkClient = true, NetworkServer = true, CoreGui = true, CorePackages = true, RobloxPluginGuiService = true, Visit = true, DataModel = true, LogService = true, Stats = true }
        local SKIP = { Source = true, UniqueId = true, HistoryId = true, SourceAssetId = true, ScriptGuid = true, Attributes = true }
        local sess = nil

        function S.pace(force)
            local s = sess; if not s then return end
            local now = clock()
            if force or now - s.sliceStart >= s.budget then
                if s.cancel and s.cancel() then error(CANCEL, 0) end
                if s.report then s.report() end
                if s.yield then s.yield() else task.wait() end
                s.sliceStart = clock()
            end
        end
        local function progress(stage, pct, detail) local s = sess; if s then s.stage, s.pct, s.detail = stage, pct, detail end end

        local function slApplyProps(inst)
            if not inst then return end
            local ok, isPart = pcall(inst.IsA, inst, "BasePart")
            if ok and isPart then
                pcall(function() inst.Anchored = true end)
                pcall(function() inst.CastShadow = false end)
            end
        end

        local function serviceInstance(className)
            if IGNORE_SERVICES[className] then return nil end
            local okF, found = pcall(function() return game:FindService(className) end)
            if okF and found then return found end
            local ok, svc = pcall(game.GetService, game, className)
            return (ok and svc) and svc or nil
        end

        local function realize(ctx, g, idx, className, names, kinds, vals, n)
            local parentIdx = g.parent[idx]
            local inst = g.inst[idx]
            local isLive = g.live[idx] == true
            if not inst then
                local ok, created = pcall(Instance.new, className)
                if not ok or not created then return end
                inst = created; g.inst[idx] = inst; ctx.stats.created += 1
            end
            for i = 1, n do
                local pname, val = names[i], vals[i]
                if pname and not SKIP[pname] and not (isLive and pname == "Name") then
                    if pname == "Anchored" then val = true elseif pname == "CastShadow" then val = false end
                    pcall(function() inst[pname] = val end)
                end
            end
            slApplyProps(inst)
            if parentIdx == 0 then
                if not isLive then pcall(function() inst.Parent = ctx.opts.Target or Workspace end) end
            else
                local pInst = g.inst[parentIdx]
                if pInst and not isLive then pcall(function() inst.Parent = pInst end) end
            end
        end

        local function runBinary(ctx, model)
            local g = { parent = model.parent, kids = model.kids, roots = model.roots, inst = {}, live = {}, included = {} }
            for _, r in ipairs(model.roots) do
                local cls = model.nodeClass[r]
                local svc = cls and cls.isService and serviceInstance(cls.name) or nil
                if svc then g.inst[r] = svc; g.live[r] = true end
                local stack, sp = { r }, 1
                while sp > 0 do
                    local x = stack[sp]; stack[sp] = nil; sp -= 1; g.included[x] = true
                    local kids = model.kids[x]
                    if kids then
                        for _, c in ipairs(kids) do
                            if not SCRIPT_CLASSES[model.nodeClass[c].name] then sp += 1; stack[sp] = c end
                        end
                    end
                end
            end
            local an, ak, av = {}, {}, {}
            local made = 0
            for _, cls in ipairs(model.classList) do
                local cols = S.binColumns(model, cls)
                for i = 0, cls.count - 1 do
                    local idx = cls.refs[i + 1] + 1
                    if g.included[idx] then
                        local n = 0
                        for _, c in ipairs(cols) do
                            if c.get then n += 1; an[n], ak[n], av[n] = c.name, S.binTypeNames[c.tid], c.get(i) end
                        end
                        realize(ctx, g, idx, cls.name, an, ak, av, n)
                        made += 1
                        if made % 25 == 0 then progress("BUAT", 15 + 75 * (made / math.max(1, model.count)), cls.name); S.pace() end
                    end
                end
            end
            local synced = 0
            for _, inst in pairs(g.inst) do
                if inst and inst ~= Workspace then slApplyProps(inst); synced += 1 end
            end
            ctx.stats.slSynced = synced
        end

        local function runXml(ctx, data)
            local g = { parent = {}, kids = {}, roots = {}, inst = {}, live = {}, included = {} }
            local count = 0
            S.xmlWalk(data, {
                item = function(class, ref, parentIdx, pn, pk, pv, np, pos)
                    count += 1; local idx = count; g.parent[idx] = parentIdx
                    if SCRIPT_CLASSES[class] then return idx end
                    if parentIdx == 0 then
                        local svc = serviceInstance(class)
                        if svc then g.inst[idx] = svc; g.live[idx] = true end
                    end
                    realize(ctx, g, idx, class, pn, pk, pv, np)
                    if count % 25 == 0 then progress("BUAT", 15 + 75 * ((pos or 0) / math.max(1, #data)), class); S.pace() end
                    return idx
                end,
            })
            ctx.stats.slSynced = count
        end

        function S.runImport(data, opts)
            opts = opts or {}; opts.Scripts = false
            local t0, ctx = clock(), { opts = opts, stats = { created = 0, slSynced = 0 } }
            local result = { ok = false, fileName = opts.FileName }
            sess = { budget = opts.Budget or 0.012, cancel = opts.Cancel, yield = opts.Yield, sliceStart = clock() }
            sess.report = function() if opts.OnProgress then pcall(opts.OnProgress, sess.stage, sess.pct, sess.detail) end end
            local ok, err = pcall(function()
                progress("BACA", 5, ""); sess.report()
                local fmt = S.detectFormat(sub(data, 1, 600))
                if not fmt then error("Format tidak dikenali", 0) end
                result.format = fmt
                if fmt == "binary" then
                    local fb = buffer.fromstring(data)
                    local bin = S.binOpen(fb, #data)
                    result.compression = bin.compression
                    runBinary(ctx, S.binLoad(bin))
                else
                    result.compression = "XML"
                    runXml(ctx, data)
                end
                progress("SELESAI", 100, "Anchor ON + Shadow OFF"); sess.report()
            end)
            result.ok = ok
            result.cancelled = (not ok) and err == CANCEL
            if not ok and not result.cancelled then result.err = tostring(err) end
            result.seconds = clock() - t0
            result.created = ctx.stats.created
            result.slSynced = ctx.stats.slSynced
            result.report = format("File: %s | Format: %s | Dibuat: %d | SL Sync: %d", tostring(result.fileName), tostring(result.format), result.created, result.slSynced)
            sess = nil
            return result
        end
    end

    local M = { version = "1.6-ui-rbxl-sl-sync", EXT = { rbxl = true, rbxlx = true } }
    function M.import(data, opts) return S.runImport(data, opts) end
    function M.scanFiles(dirs, maxDepth, extSet)
        maxDepth = maxDepth or 2; local exts, out, seen = extSet or M.EXT, {}, {}
        local function visit(dir, depth)
            local lf = S.X.listfiles or listfiles; if not lf then return end
            local ok, list = pcall(lf, dir); if not ok or type(list) ~= "table" then return end
            for _, p in ipairs(list) do
                local isf = S.X.isfolder or isfolder
                if isf and pcall(isf, p) and isf(p) then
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
        local rf = S.X.readfile or readfile; if not rf then return nil, "readfile tidak tersedia" end
        local ok, data = pcall(rf, path)
        return (ok and type(data) == "string") and data or nil, (not ok or type(data) ~= "string") and tostring(data) or nil
    end
    function M.setEnv(t) for k, v in pairs(t or {}) do if type(v) == "function" then S.X[k] = v end end end
    return M
end)()

pcall(function()
    RBXLImporter.setEnv({
        listfiles = listfiles, isfolder = isfolder, readfile = readfile, writefile = writefile,
        sethiddenproperty = getFn("sethiddenproperty"), gethiddenproperty = getFn("gethiddenproperty"),
        getcustomasset = getFn("getcustomasset") or getFn("getsynasset"), delfile = getFn("delfile"),
    })
end)
ENV.RBXLImporter = RBXLImporter

-- ════════════════════════════════
--   PLACEKIT CORE (NATIVE saveinstance ONLY)
-- ════════════════════════════════
local PlaceKit = {}
PlaceKit.Importer = RBXLImporter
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

local function normName(s) return (tostring(s):lower():gsub("[^%w]", "")) end
function PlaceKit.isInternalName(name)
    local n = tostring(name)
    for _, pat in ipairs(PlaceKit.INTERNAL_PATTERNS) do if n:find(pat) then return true end end
    return false
end
function PlaceKit.findServices()
    local list = {}
    for _, def in ipairs(PlaceKit.CATALOG) do
        local ok, svc = pcall(function() return game:FindService(def[1]) end)
        if not (ok and typeof(svc) == "Instance") then svc = nil end
        if svc or def[3] == true then
            list[#list + 1] = {
                name = def[1], desc = def[2], serverSide = (def[3] == true), instance = svc,
                mirrors = {}, useMirror = false, mirrorOff = false, manualInst = nil,
                kids = {}, excluded = {}, items = nil, scripts = nil,
            }
        end
    end
    return list
end
function PlaceKit.recount(e)
    local items, scripts = 0, 0
    for _, k in ipairs(e.kids) do
        if e.excluded[k.inst] ~= true then items += k.n; scripts += k.scripts end
    end
    e.items, e.scripts = items, scripts
end
function PlaceKit.scanEntry(e)
    local kids, budget = {}, 0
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
    if e.useMirror then for _, m in ipairs(e.mirrors) do addFrom(m.inst, true) end end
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
function PlaceKit.discoverMirrors(list)
    for _, e in ipairs(list) do e.mirrors = {}; e.useMirror = false end
end
function PlaceKit.buildIgnore(list)
    local ignore, seen = {}, {}
    local function add(inst) if inst and not seen[inst] then seen[inst] = true; ignore[#ignore + 1] = inst end end
    for _, entry in ipairs(list) do
        if entry.instance then
            for _, inst in ipairs(SourceBridge.collectInternalRoots(entry.instance)) do add(inst) end
        end
        for inst, ex in pairs(entry.excluded) do if ex == true then add(inst) end end
    end
    return ignore
end
function PlaceKit.cleanName(text)
    local s = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local lower = s:lower()
    if lower:sub(-6) == ".rbxlx" then s = s:sub(1, -7) elseif lower:sub(-5) == ".rbxl" then s = s:sub(1, -6) end
    s = s:gsub('[<>:"/\\|%?%*]', "_"):gsub("%c", "_"):gsub("^[%s%.]+", ""):gsub("[%s%.]+$", "")
    return s == "" and "Place" or s:sub(1, 80)
end
function PlaceKit.resolveFileName(custom)
    local s = PlaceKit.cleanName(custom)
    if s == "Place" and tostring(custom or "") == "" then
        local okN, n = pcall(function() return game.Name end)
        if okN and type(n) == "string" and n ~= "" then s = PlaceKit.cleanName(n) end
    end
    return s
end
function PlaceKit.writeDiagnostics(dir, failures)
    local execName, caps = getExecutorInfo()
    local lines = {
        "COPY MAP BY RIZA r2.1.10 - DIAGNOSTIK EXPORT (NATIVE ONLY)",
        "waktu: " .. os.date("%Y-%m-%d %H:%M:%S"),
        "embedded_engine: disabled",
        "executor: " .. execName,
        string.format("caps: saveinstance=%s writefile=%s isfile=%s listfiles=%s", tostring(caps.saveinstance), tostring(caps.writefile), tostring(caps.isfile), tostring(caps.listfiles)),
    }
    for i, f in ipairs(failures) do lines[#lines + 1] = i .. ". [" .. tostring(f.tag) .. "] " .. tostring(f.msg):sub(1, 1500) end
    local logPath = (dir or "ZADataStorage") .. "/diagnostik.txt"
    if writefile and pcall(writefile, logPath, table.concat(lines, "\n")) then return logPath end
    return nil
end
function PlaceKit.export(selected, hooks)
    hooks = hooks or {}
    local count = #selected
    if count == 0 then return false, "tidak ada service dipilih", {} end
    local S = { fraction = 0.15, stage = "write", title = "Menyiapkan export (saveinstance)", detail = "", items = 0, scripts = 0, services = count, bytes = 0 }
    local function push() if type(hooks.update) == "function" then pcall(hooks.update, S) end end
    push()

    local dir = PREFERRED_OUTPUT_DIR
    if not ensureOutputDir(dir) then dir = OUTPUT_DIR end
    local baseName = PlaceKit.resolveFileName(hooks.fileName)
    local safeBase = sanitizeFileName(baseName)
    local path = nextFilePath(baseName, dir, ".rbxl")
    local ignore = PlaceKit.buildIgnore(selected)

    local native = getFn("saveinstance")
    if type(native) ~= "function" then
        local failures = { { tag = "saveinstance executor", msg = "executor tidak punya saveinstance" } }
        local logPath = PlaceKit.writeDiagnostics(dir, failures)
        return false, "[saveinstance executor] tidak tersedia", { log = logPath }
    end

    local function snapshotRbxl()
        local snap = {}
        if type(listfiles) ~= "function" then return snap end
        for _, r in ipairs({ "", "workspace", "Workspace", "Delta/Workspace", "delta/workspace", dir, OUTPUT_DIR }) do
            local okL, files = pcall(listfiles, r)
            if okL and type(files) == "table" then
                for _, f in ipairs(files) do
                    local s = normPath(f)
                    if s:lower():match("%.rbxlx?$") then snap[s] = true end
                end
            end
        end
        return snap
    end
    local beforeSnap = snapshotRbxl()

    local function fileExists(p)
        if type(isfile) ~= "function" then return false end
        local e = false; pcall(function() e = (isfile(p) == true) end); return e
    end
    local function locateOutput(result)
        local cand = {}
        if type(result) == "string" and result ~= "" then cand[#cand + 1] = result; cand[#cand + 1] = result .. ".rbxl" end
        for _, r in ipairs({ dir, OUTPUT_DIR, "workspace", "Workspace", "Delta/Workspace", "delta/workspace", "" }) do
            for _, ext in ipairs({ ".rbxl", ".rbxlx" }) do
                cand[#cand + 1] = (r == "" and "" or (normPath(r) .. "/")) .. safeBase .. ext
            end
        end
        cand[#cand + 1] = path
        for _, p in ipairs(cand) do if fileExists(p) then return p end end
        if type(listfiles) == "function" then
            local afterSnap = snapshotRbxl()
            for p in pairs(afterSnap) do if not beforeSnap[p] then return p end end
        end
        return nil
    end

    S.stage, S.title, S.detail, S.fraction = "write", "Menyalin map (saveinstance)", "Menjalankan executor...", 0.65
    push()

    local started = os.clock()
    local ok, result = pcall(native, {
        FilePath = path, FileName = safeBase, IgnoreList = ignore,
        ShowStatus = true, SavePlayers = false, RemovePlayerCharacters = true, Binary = true,
    })
    if not ok then ok, result = pcall(native) end
    if not ok then
        local logPath = PlaceKit.writeDiagnostics(dir, { { tag = "saveinstance executor", msg = tostring(result) } })
        return false, "[saveinstance executor] " .. tostring(result), { log = logPath }
    end

    local finalPath = locateOutput(result)
    if not finalPath then
        local logPath = PlaceKit.writeDiagnostics(dir, { { tag = "saveinstance executor", msg = "selesai tetapi file tidak muncul (result=" .. tostring(result) .. ", target=" .. tostring(path) .. ")" } })
        return false, "[saveinstance executor] saveinstance selesai tetapi file tidak muncul", { log = logPath }
    end

    S.fraction, S.stage, S.title, S.detail = 1, "done", "Selesai", ""
    push()
    return true, finalPath, { name = tostring(finalPath):match("[^/\\]+$") or tostring(finalPath), seconds = os.clock() - started }
end

-- ════════════════════════════════
--   IKYY COMBINED UI (EXPORT + IMPORT RBXL)
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_PlaceKit" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_PlaceKit"; ScreenGui.ResetOnSpawn = false; ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999; ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; ScreenGui.Parent = CoreDest

local function corner(p, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p; return c end
local function glow(p, col, th) local s = Instance.new("UIStroke"); s.Color = col or C.borderGlow; s.Thickness = (th or 1) + 1; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Transparency = 0.35; s.Parent = p; return s end
local function stroke(p, col, th) local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s end
local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
    local l = Instance.new("TextLabel"); l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1; l.Text = txt; l.TextColor3 = col or C.txt0; l.TextSize = fs or 10; l.Font = Enum.Font[font or "Gotham"]; l.TextXAlignment = Enum.TextXAlignment[xalign or "Left"]; l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 18; l.Parent = parent; return l
end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton"); b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0; b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10; b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent; return b
end
local function addHover(btn, n, h)
    btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play() end)
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); glow(ToolbarBtn, C.borderGlow, 0.5); stroke(ToolbarBtn, C.border, 1.2); addHover(ToolbarBtn, C.bg0, C.bg2)
local ActiveDot = Instance.new("Frame"); ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1); ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn; corner(ActiveDot, 10)

local Panel = Instance.new("Frame"); Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 360, 0, 376); Panel.Position = UDim2.new(0.5, -180, 0.5, -188); Panel.BackgroundColor3 = C.bg0; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); glow(Panel, C.borderGlow, 1); stroke(Panel, C.border, 1.5)
local mainCard = Instance.new("Frame"); mainCard.Size = UDim2.new(1, 0, 1, 0); mainCard.BackgroundColor3 = C.bg1; mainCard.BorderSizePixel = 0; mainCard.ZIndex = 16; mainCard.Parent = Panel; corner(mainCard, 12)

lbl(mainCard, "IKYY PLACEKIT", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 9), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "EXPORT + IMPORT RBXL (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 26), C.txt2, 8, "Gotham", "Left")
local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11); corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1); addHover(CloseBtn, C.bg2, C.bg4)

local tabExport = mkBtn(mainCard, "EXPORT", UDim2.new(0.5, -15, 0, 24), UDim2.new(0, 12, 0, 40), C.btnWhiteH, C.txt0, 9); corner(tabExport, 6); stroke(tabExport, C.border, 1)
local tabImport = mkBtn(mainCard, "IMPORT RBXL", UDim2.new(0.5, -15, 0, 24), UDim2.new(0.5, 3, 0, 40), C.bg2, C.txt2, 9); corner(tabImport, 6); stroke(tabImport, C.border, 1)

-- EXPORT VIEW
local expView = Instance.new("Frame"); expView.Size = UDim2.new(1, 0, 0, 204); expView.Position = UDim2.new(0, 0, 0, 70); expView.BackgroundTransparency = 1; expView.ZIndex = 17; expView.Parent = mainCard
local nameRow = Instance.new("Frame"); nameRow.Size = UDim2.new(1, -24, 0, 28); nameRow.Position = UDim2.new(0, 12, 0, 0); nameRow.BackgroundColor3 = C.bg2; nameRow.BorderSizePixel = 0; nameRow.ZIndex = 17; nameRow.Parent = expView; corner(nameRow, 7); stroke(nameRow, C.border, 1.2)
local fileNameInput = Instance.new("TextBox"); fileNameInput.Size = UDim2.new(1, -14, 1, 0); fileNameInput.Position = UDim2.new(0, 7, 0, 0); fileNameInput.BackgroundTransparency = 1; fileNameInput.PlaceholderText = "Nama file .rbxl (kosong = otomatis)..."; fileNameInput.PlaceholderColor3 = C.txt3; fileNameInput.TextColor3 = C.txt0; fileNameInput.Font = Enum.Font.Gotham; fileNameInput.TextSize = 10; fileNameInput.TextXAlignment = Enum.TextXAlignment.Left; fileNameInput.ClearTextOnFocus = false; fileNameInput.ZIndex = 18; fileNameInput.Parent = nameRow

local svcScroll = Instance.new("ScrollingFrame"); svcScroll.Size = UDim2.new(1, -24, 0, 126); svcScroll.Position = UDim2.new(0, 12, 0, 34); svcScroll.BackgroundColor3 = C.bg2; svcScroll.BorderSizePixel = 0; svcScroll.ScrollBarThickness = 3; svcScroll.CanvasSize = UDim2.new(0, 0, 0, 0); svcScroll.ZIndex = 17; svcScroll.Parent = expView; corner(svcScroll, 7); stroke(svcScroll, C.border, 1.2)
local svcLayout = Instance.new("UIListLayout"); svcLayout.Padding = UDim.new(0, 5); svcLayout.SortOrder = Enum.SortOrder.LayoutOrder; svcLayout.Parent = svcScroll
local svcPad = Instance.new("UIPadding"); svcPad.PaddingLeft = UDim.new(0, 6); svcPad.PaddingRight = UDim.new(0, 6); svcPad.PaddingTop = UDim.new(0, 6); svcPad.PaddingBottom = UDim.new(0, 6); svcPad.Parent = svcScroll
svcLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() svcScroll.CanvasSize = UDim2.new(0, 0, 0, svcLayout.AbsoluteContentSize.Y + 12) end)

local scanBtn = mkBtn(expView, "SCAN", UDim2.new(0.5, -15, 0, 32), UDim2.new(0, 12, 0, 166), C.btnWhite, C.txt0, 10); corner(scanBtn, 7); stroke(scanBtn, C.border, 1.2); addHover(scanBtn, C.btnWhite, C.btnWhiteH)
local exportBtn = mkBtn(expView, "EXPORT", UDim2.new(0.5, -15, 0, 32), UDim2.new(0.5, 3, 0, 166), C.btnWhite, C.txt0, 10); corner(exportBtn, 7); stroke(exportBtn, C.border, 1.2); addHover(exportBtn, C.btnWhite, C.btnWhiteH)

-- IMPORT VIEW
local impView = Instance.new("Frame"); impView.Size = UDim2.new(1, 0, 0, 204); impView.Position = UDim2.new(0, 0, 0, 70); impView.BackgroundTransparency = 1; impView.Visible = false; impView.ZIndex = 17; impView.Parent = mainCard
local impSearchRow = Instance.new("Frame"); impSearchRow.Size = UDim2.new(1, -24, 0, 28); impSearchRow.Position = UDim2.new(0, 12, 0, 0); impSearchRow.BackgroundColor3 = C.bg2; impSearchRow.BorderSizePixel = 0; impSearchRow.ZIndex = 17; impSearchRow.Parent = impView; corner(impSearchRow, 7); stroke(impSearchRow, C.border, 1.2)
local impSearchInput = Instance.new("TextBox"); impSearchInput.Size = UDim2.new(1, -14, 1, 0); impSearchInput.Position = UDim2.new(0, 7, 0, 0); impSearchInput.BackgroundTransparency = 1; impSearchInput.Text = ""; impSearchInput.PlaceholderText = "Search files (.rbxl / .rbxlx)..."; impSearchInput.PlaceholderColor3 = C.txt3; impSearchInput.TextColor3 = C.txt0; impSearchInput.Font = Enum.Font.Gotham; impSearchInput.TextSize = 10; impSearchInput.TextXAlignment = Enum.TextXAlignment.Left; impSearchInput.ClearTextOnFocus = false; impSearchInput.ZIndex = 18; impSearchInput.Parent = impSearchRow

local impScroll = Instance.new("ScrollingFrame"); impScroll.Size = UDim2.new(1, -24, 0, 126); impScroll.Position = UDim2.new(0, 12, 0, 34); impScroll.BackgroundColor3 = C.bg2; impScroll.BorderSizePixel = 0; impScroll.ScrollBarThickness = 3; impScroll.CanvasSize = UDim2.new(0, 0, 0, 0); impScroll.ZIndex = 17; impScroll.Parent = impView; corner(impScroll, 7); stroke(impScroll, C.border, 1.2)
local impLayout = Instance.new("UIListLayout"); impLayout.Padding = UDim.new(0, 5); impLayout.SortOrder = Enum.SortOrder.LayoutOrder; impLayout.Parent = impScroll
local impPad = Instance.new("UIPadding"); impPad.PaddingLeft = UDim.new(0, 6); impPad.PaddingRight = UDim.new(0, 6); impPad.PaddingTop = UDim.new(0, 6); impPad.PaddingBottom = UDim.new(0, 6); impPad.Parent = impScroll
impLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() impScroll.CanvasSize = UDim2.new(0, 0, 0, impLayout.AbsoluteContentSize.Y + 12) end)
local impEmptyLbl = lbl(impScroll, "Tekan SCAN FILE untuk mencari .rbxl / .rbxlx", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 9, "Gotham", "Left")

local impScanBtn = mkBtn(impView, "SCAN FILE", UDim2.new(1, -112, 0, 32), UDim2.new(0, 12, 0, 166), C.btnWhite, C.txt0, 10); corner(impScanBtn, 7); stroke(impScanBtn, C.border, 1.2); addHover(impScanBtn, C.btnWhite, C.btnWhiteH)
local impCancelBtn = mkBtn(impView, "BATAL", UDim2.new(0, 82, 0, 32), UDim2.new(1, -94, 0, 166), C.bg2, C.txt0, 10); corner(impCancelBtn, 7); stroke(impCancelBtn, C.border, 1.2); addHover(impCancelBtn, C.bg2, C.bg4)

-- SHARED PROGRESS
local progContainer = Instance.new("Frame"); progContainer.Size = UDim2.new(1, -24, 0, 88); progContainer.Position = UDim2.new(0, 12, 0, 278); progContainer.BackgroundColor3 = C.bg2; progContainer.BorderSizePixel = 0; progContainer.ZIndex = 17; progContainer.Parent = mainCard; corner(progContainer, 7); stroke(progContainer, C.border, 1.2)
local progText = lbl(progContainer, "READY — NATIVE + RBXL IMPORTER", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 6), C.txt0, 9, "GothamBold", "Left")
local progBarBg = Instance.new("Frame"); progBarBg.Size = UDim2.new(1, -14, 0, 13); progBarBg.Position = UDim2.new(0, 7, 0, 23); progBarBg.BackgroundColor3 = C.bg3; progBarBg.BorderSizePixel = 0; progBarBg.ZIndex = 17; progBarBg.Parent = progContainer; corner(progBarBg, 5); stroke(progBarBg, C.border, 1)
local progBarFill = Instance.new("Frame"); progBarFill.Size = UDim2.new(0, 0, 1, 0); progBarFill.BackgroundColor3 = C.ok; progBarFill.BorderSizePixel = 0; progBarFill.ZIndex = 18; progBarFill.Parent = progBarBg; corner(progBarFill, 4)
local progPercent = lbl(progContainer, "0%", UDim2.new(1, -14, 0, 11), UDim2.new(0, 7, 0, 39), C.txt1, 8, "GothamBold", "Right")
local selectedInfo = lbl(progContainer, "Output: " .. OUTPUT_DIR, UDim2.new(1, -14, 0, 13), UDim2.new(0, 7, 0, 51), C.txt1, 8, "Gotham", "Left")
local infoBar = Instance.new("Frame"); infoBar.Size = UDim2.new(1, -14, 0, 14); infoBar.Position = UDim2.new(0, 7, 0, 68); infoBar.BackgroundTransparency = 1; infoBar.ZIndex = 17; infoBar.Parent = progContainer
local svcInfo = lbl(infoBar, "SVC 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local itemsInfo = lbl(infoBar, "ANC: ON | SHD: OFF", UDim2.new(0, 120, 1, 0), UDim2.new(0, 74, 0, 0), C.txt1, 8, "Gotham", "Left")
local exportedInfo = lbl(infoBar, "DONE: 0", UDim2.new(0, 88, 1, 0), UDim2.new(1, -88, 0, 0), C.ok, 8, "GothamBold", "Right")

local services, selectedMap, exportedCount, loadedCount, busy, cancelled = {}, {}, 0, 0, false, false
local allFileCards = {}

local function setProgress(pct, text)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(progBarFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
    progPercent.Text = math.floor(pct * 100) .. "%"
    if text then progText.Text = text end
end

local function rebuildServiceList()
    for _, c in ipairs(svcScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
    local activeSvc = 0
    for _, e in ipairs(services) do
        local isSelected = selectedMap[e.name] == true
        if isSelected then activeSvc += 1 end
        local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 32); row.BackgroundColor3 = C.bg3; row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = svcScroll; corner(row, 6); stroke(row, C.border, 1)
        lbl(row, e.name, UDim2.new(1, -110, 0, 14), UDim2.new(0, 8, 0, 2), C.txt0, 9, "GothamBold", "Left")
        lbl(row, string.format("%d items | %d scripts", e.items or 0, e.scripts or 0), UDim2.new(1, -110, 0, 11), UDim2.new(0, 8, 0, 17), C.txt2, 7, "Gotham", "Left")
        local tog = mkBtn(row, isSelected and "ON" or "OFF", UDim2.new(0, 48, 0, 22), UDim2.new(1, -54, 0.5, -11), isSelected and Color3.fromRGB(225, 245, 235) or C.bg0, isSelected and C.ok or C.txt2, 8); corner(tog, 5); stroke(tog, C.border, 1)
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
    busy = true; scanBtn.Text = "SCANNING..."; progText.TextColor3 = C.warn; setProgress(0.2, "Mencari service...")
    task.spawn(function()
        services = PlaceKit.findServices()
        PlaceKit.discoverMirrors(services)
        for i, e in ipairs(services) do
            if selectedMap[e.name] == nil then selectedMap[e.name] = (e.name == "Workspace" or e.name == "Lighting" or e.name == "ReplicatedStorage" or e.serverSide) end
            PlaceKit.scanEntry(e)
            setProgress(0.2 + 0.8 * (i / math.max(1, #services)), "Scan " .. e.name)
        end
        rebuildServiceList()
        setProgress(1, "DONE — " .. #services .. " SERVICE"); progText.TextColor3 = C.ok
        scanBtn.Text = "SCAN"; busy = false
    end)
end

exportBtn.MouseButton1Click:Connect(function()
    if busy then return end
    if #services == 0 then runScan(); return end
    local selected = {}
    for _, e in ipairs(services) do if selectedMap[e.name] == true then selected[#selected + 1] = e end end
    if #selected == 0 then progText.Text = "Pilih minimal 1 service"; progText.TextColor3 = C.warn; return end
    busy = true; exportBtn.Text = "EXPORTING..."; progText.TextColor3 = C.warn
    task.spawn(function()
        local ok, res, meta = PlaceKit.export(selected, {
            fileName = fileNameInput.Text,
            update = function(S) setProgress(S.fraction, S.title) end,
        })
        if ok then
            exportedCount += 1; exportedInfo.Text = "DONE: " .. exportedCount
            selectedInfo.Text = "Saved: " .. tostring(meta.name or res)
            progText.Text = "EXPORT SUKSES"; progText.TextColor3 = C.ok; setProgress(1)
        else
            progText.Text = tostring(res); progText.TextColor3 = C.warn
        end
        exportBtn.Text = "EXPORT"; busy = false
    end)
end)
scanBtn.MouseButton1Click:Connect(runScan)

local function buildFileCard(fileInfo)
    impEmptyLbl.Visible = false
    local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 34); row.BackgroundColor3 = C.bg3; row.BorderSizePixel = 0; row.ZIndex = 18; row.Parent = impScroll; corner(row, 6); stroke(row, C.border, 1)
    table.insert(allFileCards, { fileInfo = fileInfo, row = row })
    lbl(row, fileInfo.name, UDim2.new(1, -102, 0, 14), UDim2.new(0, 8, 0, 2), C.txt0, 9, "GothamBold", "Left")
    lbl(row, fileInfo.path, UDim2.new(1, -102, 0, 11), UDim2.new(0, 8, 0, 18), C.txt2, 7, "Gotham", "Left")
    local selBtn = mkBtn(row, "SELECT", UDim2.new(0, 50, 0, 22), UDim2.new(1, -56, 0.5, -11), C.bg0, C.txt0, 8); corner(selBtn, 5); stroke(selBtn, C.border, 1)
    selBtn.MouseButton1Click:Connect(function()
        if busy then return end
        busy = true; cancelled = false; selBtn.Text = "LOADING..."
        selectedInfo.Text = "File: " .. fileInfo.name; progText.TextColor3 = C.warn; setProgress(0.05, "MEMBACA FILE...")
        task.spawn(function()
            local data, err = RBXLImporter.readFile(fileInfo.path)
            if not data then
                progText.Text = "Gagal baca: " .. tostring(err); busy = false; selBtn.Text = "SELECT"; return
            end
            local res = RBXLImporter.import(data, {
                FileName = fileInfo.name, Scripts = false, StudioLite = true,
                Cancel = function() return cancelled end,
                OnProgress = function(stage, pct, detail) setProgress((tonumber(pct) or 0) / 100, string.format("[%s] %s", tostring(stage), tostring(detail or ""))) end,
            })
            if res.ok then
                loadedCount += 1; exportedInfo.Text = "LOADED: " .. loadedCount
                progText.Text = string.format("DONE — %d inst (SL SYNC)", res.created or 0); progText.TextColor3 = C.ok; setProgress(1)
            else
                progText.Text = res.cancelled and "DIBATALKAN" or ("GAGAL: " .. tostring(res.err or "?")); progText.TextColor3 = C.warn
            end
            busy = false; selBtn.Text = "SELECT"
        end)
    end)
end

impSearchInput:GetPropertyChangedSignal("Text"):Connect(function()
    local q = impSearchInput.Text:lower():gsub("^%s*", ""):gsub("%s*$", "")
    local anyVis = false
    for _, entry in ipairs(allFileCards) do
        local vis = (q == "") or entry.fileInfo.name:lower():find(q, 1, true) ~= nil or entry.fileInfo.path:lower():find(q, 1, true) ~= nil
        entry.row.Visible = vis; if vis then anyVis = true end
    end
    impEmptyLbl.Visible = not anyVis
end)

impCancelBtn.MouseButton1Click:Connect(function()
    if busy then cancelled = true; progText.Text = "Membatalkan import..."; progText.TextColor3 = C.warn end
end)

impScanBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true; impScanBtn.Text = "SCANNING..."; setProgress(0.2, "Memindai folder...")
    for _, c in ipairs(impScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
    allFileCards = {}; impEmptyLbl.Visible = true
    task.spawn(function()
        local found = RBXLImporter.scanFiles({ PREFERRED_OUTPUT_DIR, "Delta/Workspace", "workspace", ".", "" }, 2, RBXLImporter.EXT)
        for _, f in ipairs(found) do buildFileCard(f) end
        impEmptyLbl.Text = #found == 0 and "Tidak ditemukan file .rbxl / .rbxlx" or ""
        impEmptyLbl.Visible = (#found == 0)
        setProgress(1, #found == 0 and "NO FILES FOUND" or ("DONE — " .. #found .. " FILE(S)"))
        progText.TextColor3 = #found == 0 and C.warn or C.ok
        impScanBtn.Text = "SCAN FILE"; busy = false
    end)
end)

local function setTab(mode)
    local isExp = (mode == "export")
    expView.Visible = isExp
    impView.Visible = not isExp
    tabExport.BackgroundColor3 = isExp and C.btnWhiteH or C.bg2
    tabImport.BackgroundColor3 = (not isExp) and C.btnWhiteH or C.bg2
    tabExport.TextColor3 = isExp and C.txt0 or C.txt2
    tabImport.TextColor3 = (not isExp) and C.txt0 or C.txt2
end
tabExport.MouseButton1Click:Connect(function() setTab("export") end)
tabImport.MouseButton1Click:Connect(function() setTab("import") end)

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
Panel.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end)

setTab("export")
togglePanel(false)
local execName, caps = getExecutorInfo()
print(string.format("[IKYY Studio] PlaceKit + RBXLImporter %s loaded! exec=%s | saveinstance=%s readfile=%s listfiles=%s", VERSION, execName, tostring(caps.saveinstance), tostring(caps.readfile), tostring(caps.listfiles)))
return PlaceKit
