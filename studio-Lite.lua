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
local VERSION = "v20.0+RBXL"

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
--   RBXLIMPORTER MODULE (LZ4, ZSTD, BIN & XML)
-- ════════════════════════════════
local RBXLImporter = (function()
if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
    return {
        unsupported = "Client Roblox ini tidak mendukung library buffer/bit32 (update Roblox).",
        analyze = function() return {err = "buffer tidak tersedia"} end,
        import = function() return {ok = false, err = "buffer tidak tersedia"} end,
        scanFiles = function() return {} end,
        readFile = function() return nil end,
        setEnv = function() end,
    }
end

local S = {}
S.X = {}
S.pace = S.pace or function() end

local function getEnvFn(name)
    local f = S.X[name]
    if type(f) == "function" then return f end
    local okG, g = pcall(function() return getgenv and getgenv() end)
    if okG and type(g) == "table" then
        local v = g[name]
        if type(v) == "function" then return v end
    end
    local okL, v2 = pcall(function() return _G[name] end)
    if okL and type(v2) == "function" then return v2 end
    return nil
end
S.fn = getEnvFn

local storeRef = setmetatable({}, {__mode = "k"})
function S.store()
    local host = (type(S.X.getgenv) == "function" and pcall(S.X.getgenv) and S.X.getgenv()) or _G
    local ok, cur = pcall(rawget, host, "ScriptStore")
    if ok and type(cur) == "table" then
        storeRef = cur
        return cur
    end
    return storeRef
end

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
    if dp ~= dLen and not (stopAt and dp >= cap) then error("LZ4: ukuran hasil tidak cocok (" .. dp .. " dari " .. dLen .. ")", 0) end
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
        if bp < 0 then
            weights[nw] = sym[s2 + 1]; nw = nw + 1
            break
        end
        weights[nw] = sym[s2 + 1]; nw = nw + 1
        v, bp = readBack(buf, sStart, bp, nbA[s2 + 1])
        s2 = baseA[s2 + 1] + v
        if bp < 0 then
            weights[nw] = sym[s1 + 1]; nw = nw + 1
            break
        end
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
        if ltype == 0 then
            return buf, pos + hdr, regen, pos + hdr + regen
        end
        local tmp = bcreate(regen > 0 and regen or 1)
        if regen > 0 then bfill(tmp, 0, readu8(buf, pos + hdr), regen) end
        return tmp, 0, regen, pos + hdr + 1
    end
    local hdr, regen, comp, nstreams
    if sf <= 1 then
        local v = b0 + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536
        hdr = 3
        regen = band(rshift(v, 4), 1023)
        comp = band(rshift(v, 14), 1023)
        nstreams = (sf == 0) and 1 or 4
    elseif sf == 2 then
        local v = readu32(buf, pos)
        hdr = 4
        regen = band(rshift(v, 4), 16383)
        comp = band(rshift(v, 18), 16383)
        nstreams = 4
    else
        local v0 = readu32(buf, pos)
        local v1 = readu8(buf, pos + 4)
        hdr = 5
        regen = band(rshift(v0, 4), 262143)
        comp = rshift(v0, 22) + v1 * 1024
        nstreams = 4
    end
    local sStart = pos + hdr
    local sSize = comp
    local huff
    if ltype == 2 then
        local used
        huff, used = readHuffTree(buf, sStart)
        sStart = sStart + used
        sSize = comp - used
        ctx.huff = huff
    else
        huff = ctx.huff
        if not huff then error("ZSTD: literal treeless tanpa tabel Huffman sebelumnya", 0) end
    end
    if sSize < 1 then error("ZSTD: stream literal kosong", 0) end
    local out = ctx.lit
    if not out or buffer.len(out) < regen then
        out = bcreate(regen < 131072 and 131072 or regen)
        ctx.lit = out
    end
    if nstreams == 1 then
        decodeHuffStream(buf, sStart, sSize, huff, out, 0, regen)
    else
        local s1 = readu16(buf, sStart)
        local s2 = readu16(buf, sStart + 2)
        local s3 = readu16(buf, sStart + 4)
        local s4 = sSize - 6 - s1 - s2 - s3
        if s4 < 1 then error("ZSTD: ukuran stream literal tidak valid", 0) end
        local seg = floor((regen + 3) / 4)
        local p = sStart + 6
        decodeHuffStream(buf, p, s1, huff, out, 0, seg)
        decodeHuffStream(buf, p + s1, s2, huff, out, seg, seg)
        decodeHuffStream(buf, p + s1 + s2, s3, huff, out, seg * 2, seg)
        decodeHuffStream(buf, p + s1 + s2 + s3, s4, huff, out, seg * 3, regen - seg * 3)
    end
    return out, 0, regen, pos + hdr + comp
end
local function pickTable(mode, kind, buf, pos, limit, maxSym, maxAL, ctx)
    local t
    if mode == 0 then
        t = predefined(kind)
    elseif mode == 1 then
        t = rleTable(readu8(buf, pos))
        pos = pos + 1
    elseif mode == 2 then
        t, pos = readFSE(buf, pos, limit, maxSym, maxAL)
    else
        t = ctx[kind]
        if not t then error("ZSTD: repeat mode tanpa tabel sebelumnya", 0) end
    end
    ctx[kind] = t
    return t, pos
end
local function decodeBlock(buf, pos, blockEnd, dst, dp, dLen, ctx)
    local litBuf, litOff, litLen
    litBuf, litOff, litLen, pos = decodeLiterals(buf, pos, ctx)
    local b0 = readu8(buf, pos); pos = pos + 1
    local nbSeq
    if b0 == 0 then
        nbSeq = 0
    elseif b0 < 128 then
        nbSeq = b0
    elseif b0 < 255 then
        nbSeq = (b0 - 128) * 256 + readu8(buf, pos); pos = pos + 1
    else
        nbSeq = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + 32512; pos = pos + 2
    end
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
            local ofCode = ofSym[sOF + 1]
            local mlCode = mlSym[sML + 1]
            local llCode = llSym[sLL + 1]
            local v
            local ofv
            v, bp = readBack(buf, sStart, bp, ofCode)
            ofv = POW2[ofCode] + v
            local mlen
            v, bp = readBack(buf, sStart, bp, ML_BITS[mlCode])
            mlen = ML_BASE[mlCode] + v
            local llen
            v, bp = readBack(buf, sStart, bp, LL_BITS[llCode])
            llen = LL_BASE[llCode] + v
            local off
            if ofv > 3 then
                off = ofv - 3
                rep3 = rep2; rep2 = rep1; rep1 = off
            elseif llen == 0 then
                if ofv == 1 then
                    off = rep2; rep2 = rep1; rep1 = off
                elseif ofv == 2 then
                    off = rep3; rep3 = rep2; rep2 = rep1; rep1 = off
                else
                    off = rep1 - 1; rep3 = rep2; rep2 = rep1; rep1 = off
                end
            else
                if ofv == 1 then
                    off = rep1
                elseif ofv == 2 then
                    off = rep2; rep2 = rep1; rep1 = off
                else
                    off = rep3; rep3 = rep2; rep2 = rep1; rep1 = off
                end
            end
            if llen > 0 then
                if lp + llen > litLen or dp + llen > dLen then error("ZSTD: literal melewati batas", 0) end
                bcopy(dst, dp, litBuf, litOff + lp, llen)
                lp = lp + llen
                dp = dp + llen
            end
            if off < 1 or off > dp then error("ZSTD: offset melebihi history", 0) end
            if dp + mlen > dLen then error("ZSTD: match melewati batas", 0) end
            copyMatch(dst, dp, off, mlen)
            dp = dp + mlen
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
        bcopy(dst, dp, litBuf, litOff + lp, rest)
        dp = dp + rest
    end
    return dp
end
function S.zstd(src, sOff, sLen, dLen, stopAt)
    local buf = bcreate(sLen + 8)
    bcopy(buf, 0, src, sOff, sLen)
    if stopAt and stopAt + 131072 < dLen then dLen = stopAt + 131072 end
    local dst = bcreate(dLen > 0 and dLen or 1)
    local pos, dp = 0, 0
    while pos + 4 <= sLen and dp < dLen do
        local magic = readu32(buf, pos)
        if magic == 4247762216 then
            local fhd = readu8(buf, pos + 4)
            pos = pos + 5
            local fcsFlag = rshift(fhd, 6)
            local single = band(rshift(fhd, 5), 1)
            local hasSum = band(rshift(fhd, 2), 1)
            local didFlag = band(fhd, 3)
            if single == 0 then pos = pos + 1 end
            if didFlag == 1 then pos = pos + 1 elseif didFlag == 2 then pos = pos + 2 elseif didFlag == 3 then pos = pos + 4 end
            if fcsFlag == 0 then
                if single == 1 then pos = pos + 1 end
            elseif fcsFlag == 1 then pos = pos + 2
            elseif fcsFlag == 2 then pos = pos + 4
            else pos = pos + 8 end
            local ctx = {rep1 = 1, rep2 = 4, rep3 = 8}
            while true do
                local h = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536
                pos = pos + 3
                local last = band(h, 1)
                local btype = band(rshift(h, 1), 3)
                local bsize = rshift(h, 3)
                if btype == 0 then
                    if dp + bsize > dLen then error("ZSTD: blok raw melewati batas", 0) end
                    bcopy(dst, dp, buf, pos, bsize)
                    dp = dp + bsize
                    pos = pos + bsize
                elseif btype == 1 then
                    if dp + bsize > dLen then error("ZSTD: blok RLE melewati batas", 0) end
                    if bsize > 0 then bfill(dst, dp, readu8(buf, pos), bsize) end
                    dp = dp + bsize
                    pos = pos + 1
                elseif btype == 2 then
                    dp = decodeBlock(buf, pos, pos + bsize, dst, dp, dLen, ctx)
                    pos = pos + bsize
                else
                    error("ZSTD: tipe blok tidak dikenal", 0)
                end
                if last == 1 then break end
                if stopAt and dp >= stopAt then return dst end
            end
            if hasSum == 1 then pos = pos + 4 end
        elseif band(magic, 4294967280) == 407710288 then
            pos = pos + 8 + readu32(buf, pos + 4)
        else
            error("ZSTD: magic frame tidak dikenal", 0)
        end
    end
    if dp ~= dLen and not (stopAt and dp >= stopAt) then error("ZSTD: ukuran hasil tidak cocok (" .. dp .. " dari " .. dLen .. ")", 0) end
    return dst
end
function S.decompress(src, sOff, sLen, dLen, stopAt)
    if sLen >= 4 and readu32(src, sOff) == 4247762216 then
        return S.zstd(src, sOff, sLen, dLen, stopAt)
    end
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
    [0x02] = {1,0,0, 0,1,0, 0,0,1}, [0x03] = {1,0,0, 0,0,-1, 0,1,0}, [0x05] = {1,0,0, 0,-1,0, 0,0,-1}, [0x06] = {1,0,0, 0,0,1, 0,-1,0},
    [0x07] = {0,1,0, 1,0,0, 0,0,-1}, [0x09] = {0,0,1, 1,0,0, 0,1,0}, [0x0A] = {0,-1,0, 1,0,0, 0,0,1}, [0x0C] = {0,0,-1, 1,0,0, 0,-1,0},
    [0x0D] = {0,1,0, 0,0,1, 1,0,0}, [0x0E] = {0,0,-1, 0,1,0, 1,0,0}, [0x10] = {0,-1,0, 0,0,-1, 1,0,0}, [0x11] = {0,0,1, 0,-1,0, 1,0,0},
    [0x14] = {-1,0,0, 0,1,0, 0,0,-1}, [0x15] = {-1,0,0, 0,0,1, 0,1,0}, [0x17] = {-1,0,0, 0,-1,0, 0,0,1}, [0x18] = {-1,0,0, 0,0,-1, 0,-1,0},
    [0x19] = {0,1,0, -1,0,0, 0,0,1}, [0x1B] = {0,0,-1, -1,0,0, 0,1,0}, [0x1C] = {0,-1,0, -1,0,0, 0,0,-1}, [0x1E] = {0,0,1, -1,0,0, 0,-1,0},
    [0x1F] = {0,1,0, 0,0,-1, -1,0,0}, [0x20] = {0,0,1, 0,1,0, -1,0,0}, [0x22] = {0,-1,0, 0,0,1, -1,0,0}, [0x23] = {0,0,-1, 0,-1,0, -1,0,0},
}
S.CF_IDS = CF_IDS
local F32 = buffer.create(8)
local function be32(cb, base, n, i)
    return ((readu8(cb, base + i) * 256 + readu8(cb, base + n + i)) * 256 + readu8(cb, base + 2 * n + i)) * 256 + readu8(cb, base + 3 * n + i)
end
local function rfloat(cb, base, n, i)
    wu32(F32, 0, rrotate(be32(cb, base, n, i), 1))
    return readf32(F32, 0)
end
local function rint(cb, base, n, i)
    local v = be32(cb, base, n, i)
    local h = rshift(v, 1)
    if band(v, 1) == 1 then return -h - 1 end
    return h
end
S.rint, S.be32, S.rfloat = rint, be32, rfloat
local G = {}
G[0x01] = function(cb, p0, pEnd, n)
    local offs, lens, p = {}, {}, p0
    for i = 1, n do
        if p + 4 > pEnd then error("PROP String terpotong", 0) end
        local len = readu32(cb, p)
        if p + 4 + len > pEnd then error("PROP String terpotong", 0) end
        offs[i], lens[i], p = p + 4, len, p + 4 + len
    end
    return function(i) return readstring(cb, offs[i + 1], lens[i + 1]) end
end
G[0x02] = function(cb, p0) return function(i) return readu8(cb, p0 + i) ~= 0 end end
G[0x03] = function(cb, p0, pEnd, n) return function(i) return rint(cb, p0, n, i) end end
G[0x04] = function(cb, p0, pEnd, n) return function(i) return rfloat(cb, p0, n, i) end end
G[0x05] = function(cb, p0) return function(i) return readf64(cb, p0 + 8 * i) end end
G[0x06] = function(cb, p0, pEnd, n) return function(i) return UDim.new(rfloat(cb, p0, n, i), rint(cb, p0 + 4 * n, n, i)) end end
G[0x07] = function(cb, p0, pEnd, n)
    return function(i) return UDim2.new(rfloat(cb, p0, n, i), rint(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 4 * n, n, i), rint(cb, p0 + 12 * n, n, i)) end
end
G[0x08] = function(cb, p0)
    return function(i)
        local b = p0 + 24 * i
        return Ray.new(Vector3.new(readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8)), Vector3.new(readf32(cb, b + 12), readf32(cb, b + 16), readf32(cb, b + 20)))
    end
end
G[0x09] = function(cb, p0)
    return function(i)
        local v, list = readu8(cb, p0 + i), {}
        if band(v, 1) ~= 0 then list[#list + 1] = Enum.NormalId.Front end
        if band(v, 2) ~= 0 then list[#list + 1] = Enum.NormalId.Bottom end
        if band(v, 4) ~= 0 then list[#list + 1] = Enum.NormalId.Left end
        if band(v, 8) ~= 0 then list[#list + 1] = Enum.NormalId.Back end
        if band(v, 16) ~= 0 then list[#list + 1] = Enum.NormalId.Top end
        if band(v, 32) ~= 0 then list[#list + 1] = Enum.NormalId.Right end
        return Faces.new(table.unpack(list))
    end
end
G[0x0a] = function(cb, p0)
    return function(i)
        local v, list = readu8(cb, p0 + i), {}
        if band(v, 1) ~= 0 then list[#list + 1] = Enum.Axis.X end
        if band(v, 2) ~= 0 then list[#list + 1] = Enum.Axis.Y end
        if band(v, 4) ~= 0 then list[#list + 1] = Enum.Axis.Z end
        return Axes.new(table.unpack(list))
    end
end
G[0x0b] = function(cb, p0, pEnd, n)
    return function(i)
        local ok, bc = pcall(BrickColor.new, be32(cb, p0, n, i))
        return ok and bc or BrickColor.new(194)
    end
end
G[0x0c] = function(cb, p0, pEnd, n) return function(i) return Color3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
G[0x0d] = function(cb, p0, pEnd, n) return function(i) return Vector2.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i)) end end
G[0x0e] = function(cb, p0, pEnd, n) return function(i) return Vector3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
local function cframeColumn(cb, p0, n)
    local ids, rots, p = {}, {}, p0
    for i = 1, n do
        local id = readu8(cb, p); p = p + 1
        ids[i] = id
        if id == 0 then rots[i] = p; p = p + 36 end
    end
    local pos = p
    return function(i)
        local x, y, z = rfloat(cb, pos, n, i), rfloat(cb, pos + 4 * n, n, i), rfloat(cb, pos + 8 * n, n, i)
        local id = ids[i + 1]
        if id == 0 then
            local r = rots[i + 1]
            return CFrame.new(x, y, z, readf32(cb, r), readf32(cb, r + 4), readf32(cb, r + 8), readf32(cb, r + 12), readf32(cb, r + 16), readf32(cb, r + 20), readf32(cb, r + 24), readf32(cb, r + 28), readf32(cb, r + 32))
        end
        local m = CF_IDS[id]
        if id == 2 or not m then return CFrame.new(x, y, z) end
        return CFrame.new(x, y, z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9])
    end, pos + 12 * n
end
G[0x10] = function(cb, p0, pEnd, n) return (cframeColumn(cb, p0, n)) end
G[0x12] = function(cb, p0, pEnd, n) return function(i) return be32(cb, p0, n, i) end end
G[0x13] = function(cb, p0, pEnd, n)
    local arr, acc = {}, 0
    for i = 0, n - 1 do acc = acc + rint(cb, p0, n, i); arr[i + 1] = acc end
    return function(i) return arr[i + 1] end
end
G[0x14] = function(cb, p0)
    return function(i) local b = p0 + 6 * i; return Vector3int16.new(readi16(cb, b), readi16(cb, b + 2), readi16(cb, b + 4)) end
end
G[0x15] = function(cb, p0, pEnd, n)
    local offs, cnts, p = {}, {}, p0
    for i = 1, n do local c = readu32(cb, p); offs[i], cnts[i], p = p + 4, c, p + 4 + c * 12 end
    return function(i)
        local b, c, kps = offs[i + 1], cnts[i + 1], {}
        for k = 0, c - 1 do local q = b + k * 12; kps[k + 1] = NumberSequenceKeypoint.new(readf32(cb, q), readf32(cb, q + 4), readf32(cb, q + 8)) end
        local ok, ns = pcall(NumberSequence.new, kps)
        return ok and ns or NumberSequence.new(0)
    end
end
G[0x16] = function(cb, p0, pEnd, n)
    local offs, cnts, p = {}, {}, p0
    for i = 1, n do local c = readu32(cb, p); offs[i], cnts[i], p = p + 4, c, p + 4 + c * 20 end
    return function(i)
        local b, c, kps = offs[i + 1], cnts[i + 1], {}
        for k = 0, c - 1 do local q = b + k * 20; kps[k + 1] = ColorSequenceKeypoint.new(readf32(cb, q), Color3.new(readf32(cb, q + 4), readf32(cb, q + 8), readf32(cb, q + 12))) end
        local ok, cs = pcall(ColorSequence.new, kps)
        return ok and cs or ColorSequence.new(Color3.new(1, 1, 1))
    end
end
G[0x17] = function(cb, p0)
    return function(i)
        local ok, nr = pcall(NumberRange.new, readf32(cb, p0 + 8 * i), readf32(cb, p0 + 8 * i + 4))
        return ok and nr or NumberRange.new(0, 0)
    end
end
G[0x18] = function(cb, p0, pEnd, n) return function(i) return Rect.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 12 * n, n, i)) end end
G[0x19] = function(cb, p0, pEnd, n)
    local offs, flags, p = {}, {}, p0
    for i = 1, n do
        local f = readu8(cb, p); flags[i], offs[i], p = f, p + 1, p + 1
        if band(f, 1) ~= 0 then p = p + 20; if band(f, 2) ~= 0 then p = p + 4 end end
    end
    return function(i)
        local f = flags[i + 1]
        if band(f, 1) == 0 then return S.NIL end
        local b = offs[i + 1]
        local ok, pp
        if band(f, 2) ~= 0 then ok, pp = pcall(PhysicalProperties.new, readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8), readf32(cb, b + 12), readf32(cb, b + 16), readf32(cb, b + 20)) end
        if not ok then ok, pp = pcall(PhysicalProperties.new, readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8), readf32(cb, b + 12), readf32(cb, b + 16)) end
        return ok and pp or S.NIL
    end
end
G[0x1a] = function(cb, p0, pEnd, n) return function(i) return Color3.fromRGB(readu8(cb, p0 + i), readu8(cb, p0 + n + i), readu8(cb, p0 + 2 * n + i)) end end
G[0x1b] = function(cb, p0, pEnd, n)
    return function(i)
        local v = 0
        for k = 0, 7 do v = v * 256 + readu8(cb, p0 + k * n + i) end
        local low = v % 2
        local half = (v - low) / 2
        return low == 1 and -(half + 1) or half
    end
end
G[0x1c] = function(cb, p0, pEnd, n, model)
    local sstr = model and model.sstr or {}
    return function(i) return sstr[be32(cb, p0, n, i) + 1] end
end
G[0x1e] = function(cb, p0, pEnd, n)
    if readu8(cb, p0) ~= 0x10 then error("OptionalCoordinateFrame: tipe CFrame tidak ditemukan", 0) end
    local getCF, p = cframeColumn(cb, p0 + 1, n)
    if readu8(cb, p) ~= 0x02 then error("OptionalCoordinateFrame: array bool tidak ditemukan", 0) end
    local flagBase = p + 1
    return function(i) return readu8(cb, flagBase + i) ~= 0 and getCF(i) or S.NIL end
end
local fontCache = {}
local function makeFont(family, weight, style)
    local key = family .. "|" .. weight .. "|" .. style
    if fontCache[key] then return fontCache[key] end
    local w, st
    for _, it in ipairs(Enum.FontWeight:GetEnumItems()) do if it.Value == weight then w = it break end end
    for _, it in ipairs(Enum.FontStyle:GetEnumItems()) do if it.Value == style then st = it break end end
    local ok, fnt = pcall(Font.new, family, w or Enum.FontWeight.Regular, st or Enum.FontStyle.Normal)
    fnt = ok and fnt or Font.new("rbxasset://fonts/families/SourceSansPro.json")
    fontCache[key] = fnt
    return fnt
end
S.makeFont = makeFont
G[0x20] = function(cb, p0, pEnd, n)
    local fam, wt, st, p = {}, {}, {}, p0
    for i = 1, n do
        local l = readu32(cb, p); fam[i] = readstring(cb, p + 4, l); p = p + 4 + l
        wt[i], st[i], p = readu16(cb, p), readu8(cb, p + 2), p + 3
        local l2 = readu32(cb, p); p = p + 4 + l2
    end
    return function(i) return makeFont(fam[i + 1], wt[i + 1], st[i + 1]) end
end
G[0x22] = function(cb, p0, pEnd, n)
    local p = p0 + 4 * n
    local uriCount = readu32(cb, p); p = p + 4
    local uris = {}
    for k = 1, uriCount do local l = readu32(cb, p); uris[k] = readstring(cb, p + 4, l); p = p + 4 + l end
    local map, c, types, c1, c2 = {}, 0, {}, 0, 0
    for i = 0, n - 1 do
        local t = be32(cb, p0, n, i); types[i] = t
        if t == 1 then c1 = c1 + 1 elseif t == 2 then c2 = c2 + 1 end
    end
    local uriCode = (c1 ~= uriCount and c2 == uriCount and uriCount > 0) and 2 or 1
    S.contentCode = uriCode
    for i = 0, n - 1 do if types[i] == uriCode then c = c + 1; map[i + 1] = uris[c] end end
    return function(i)
        local uri = map[i + 1]
        if uri == nil or uri == "" then return S.NIL end
        if Content and Content.fromUri then
            local ok, ct = pcall(Content.fromUri, uri)
            if ok then return ct end
        end
        return uri
    end
end
S.getters = G
function S.binOpen(fb, flen)
    if flen < 32 then error("File terlalu kecil untuk .rbxl", 0) end
    if readstring(fb, 0, 14) ~= SIG then error("Header .rbxl tidak valid", 0) end
    local bin = {fb = fb, flen = flen, version = readu16(fb, 14), classCount = readi32(fb, 16), instCount = readi32(fb, 20), chunks = {}, compression = "TANPA"}
    local pos, chunks = 32, bin.chunks
    while pos + 16 <= flen do
        local name = readstring(fb, pos, 4)
        local zpos = string.find(name, "\0", 1, true)
        if zpos then name = string.sub(name, 1, zpos - 1) end
        local comp, unc = readu32(fb, pos + 4), readu32(fb, pos + 8)
        local dataOff = pos + 16
        local dataLen = (comp == 0) and unc or comp
        if dataOff + dataLen > flen then error("Chunk " .. name .. " terpotong (file rusak/tidak lengkap)", 0) end
        chunks[#chunks + 1] = {name = name, comp = comp, unc = unc, off = dataOff, len = dataLen}
        if comp ~= 0 and bin.compression == "TANPA" and dataLen >= 4 then
            bin.compression = (readu32(fb, dataOff) == 4247762216) and "ZSTD" or "LZ4"
        end
        pos = dataOff + dataLen
        if name == "END" then break end
    end
    if #chunks == 0 or chunks[#chunks].name ~= "END" then error("Chunk END tidak ditemukan (file terpotong)", 0) end
    return bin
end
function S.binChunk(bin, ch)
    if ch.comp == 0 then return bin.fb, ch.off, ch.unc end
    return S.decompress(bin.fb, ch.off, ch.len, ch.unc), 0, ch.unc
end
function S.binPrefix(bin, ch, want)
    if ch.comp == 0 then return bin.fb, ch.off end
    if want > ch.unc then want = ch.unc end
    return S.decompress(bin.fb, ch.off, ch.len, ch.unc, want), 0
end
local function readRefs(buf, p, n)
    local arr, acc = {}, 0
    for i = 0, n - 1 do acc = acc + rint(buf, p, n, i); arr[i + 1] = acc; if i % 20000 == 19999 then S.pace() end end
    return arr
end
function S.binLoad(bin)
    local model = {kind = "binary", bin = bin, classes = {}, classList = {}, props = {}, parent = {}, kids = {}, roots = {}, nodeClass = {}, sstr = {}, meta = {}, count = 0}
    local prnt
    for _, ch in ipairs(bin.chunks) do
        local nm = ch.name
        if nm == "INST" then
            local b, o = S.binChunk(bin, ch)
            local p = o
            local cid = readu32(b, p); p = p + 4
            local nlen = readu32(b, p); p = p + 4
            local cname = readstring(b, p, nlen); p = p + nlen
            local fmt = readu8(b, p); p = p + 1
            local count = readu32(b, p); p = p + 4
            local refs = readRefs(b, p, count)
            local cls = {id = cid, name = cname, isService = (fmt == 1), count = count, refs = refs, props = {}}
            model.classes[cid], model.classList[#model.classList + 1], model.count = cls, cls, model.count + count
            for i = 1, count do model.nodeClass[refs[i] + 1] = cls end
            S.pace()
        elseif nm == "PRNT" then
            prnt = ch
        elseif nm == "SSTR" then
            local b, o = S.binChunk(bin, ch)
            local p = o + 4
            local count = readu32(b, p); p = p + 4
            local arr, hashes = {}, {}
            for i = 1, count do hashes[i] = readstring(b, p, 16); p = p + 16; local sl = readu32(b, p); arr[i] = readstring(b, p + 4, sl); p = p + 4 + sl end
            model.sstr, model.sstrHash = arr, hashes
        elseif nm == "META" then
            local b, o = S.binChunk(bin, ch)
            local p = o
            local count = readu32(b, p); p = p + 4
            for _ = 1, count do local kl = readu32(b, p); local k = readstring(b, p + 4, kl); p = p + 4 + kl; local vl = readu32(b, p); local v = readstring(b, p + 4, vl); p = p + 4 + vl; model.meta[k] = v end
        end
    end
    for _, ch in ipairs(bin.chunks) do
        if ch.name == "PROP" then
            local want = ch.unc < 400 and ch.unc or 400
            local b, o = S.binPrefix(bin, ch, want)
            local cid = readu32(b, o); local nlen = readu32(b, o + 4); local pname = readstring(b, o + 8, nlen); local tid = readu8(b, o + 8 + nlen)
            local cls = model.classes[cid]
            if cls then cls.props[#cls.props + 1] = {name = pname, tid = tid, chunk = ch, head = 8 + nlen + 1} end
            S.pace()
        end
    end
    if not prnt then error("Chunk PRNT tidak ditemukan", 0) end
    do
        local b, o = S.binChunk(bin, prnt)
        local p = o + 1
        local count = readu32(b, p); p = p + 4
        local childRefs = readRefs(b, p, count)
        local parentRefs = readRefs(b, p + 4 * count, count)
        local parent, kids, roots = model.parent, model.kids, model.roots
        for i = 1, count do
            local c, pr = childRefs[i] + 1, parentRefs[i]
            if pr < 0 then parent[c] = 0; roots[#roots + 1] = c
            else pr = pr + 1; parent[c] = pr; local k = kids[pr]; if not k then k = {}; kids[pr] = k end; k[#k + 1] = c end
            if i % 20000 == 0 then S.pace() end
        end
    end
    return model
end
function S.binColumns(model, cls)
    local cols, bin = {}, model.bin
    for _, pr in ipairs(cls.props) do
        local gf = G[pr.tid]
        if gf then
            local b, o, l = S.binChunk(bin, pr.chunk)
            local ok, getter = pcall(gf, b, o + pr.head, o + l, cls.count, model)
            if ok and getter then cols[#cols + 1] = {name = pr.name, tid = pr.tid, get = getter, cb = b, p0 = o + pr.head, pEnd = o + l, n = cls.count}
            else cols[#cols + 1] = {name = pr.name, tid = pr.tid, bad = tostring(getter)} end
        else
            cols[#cols + 1] = {name = pr.name, tid = pr.tid, unsupported = true}
        end
    end
    return cols
end
S.binTypeNames = {
    [0x01] = "String", [0x02] = "Bool", [0x03] = "Int32", [0x04] = "Float32", [0x05] = "Float64", [0x06] = "UDim", [0x07] = "UDim2", [0x08] = "Ray",
    [0x09] = "Faces", [0x0a] = "Axes", [0x0b] = "BrickColor", [0x0c] = "Color3", [0x0d] = "Vector2", [0x0e] = "Vector3", [0x10] = "CFrame",
    [0x12] = "Enum", [0x13] = "Referent", [0x14] = "Vector3int16", [0x15] = "NumberSequence", [0x16] = "ColorSequence", [0x17] = "NumberRange",
    [0x18] = "Rect", [0x19] = "PhysicalProperties", [0x1a] = "Color3uint8", [0x1b] = "Int64", [0x1c] = "SharedString", [0x1d] = "Bytecode",
    [0x1e] = "OptionalCoordinateFrame", [0x1f] = "UniqueId", [0x20] = "Font", [0x22] = "Content",
}
end

do
local find, sub, byte, gsub, match, gmatch = string.find, string.sub, string.byte, string.gsub, string.match, string.gmatch
local char, concat = string.char, table.concat
local band, rshift = bit32.band, bit32.rshift
local floor = math.floor
local B64 = {}
do local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"; for i = 1, #alphabet do B64[byte(alphabet, i)] = i - 1 end end
function S.base64decode(s)
    if find(s, "%s") then s = gsub(s, "%s+", "") end
    local n = #s; if n == 0 then return "" end
    local out, oi, i = {}, 0, 1
    while i + 3 <= n do
        local a, b, c, d = byte(s, i, i + 3); local va, vb, vc, vd = B64[a], B64[b], B64[c], B64[d]
        if not (va and vb) then error("base64 tidak valid", 0) end
        if c == 61 then oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16))
        elseif d == 61 then if not vc then error("base64 tidak valid", 0) end; oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16), (vb % 16) * 16 + floor(vc / 4))
        else if not (vc and vd) then error("base64 tidak valid", 0) end; oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16), (vb % 16) * 16 + floor(vc / 4), (vc % 4) * 64 + vd) end
        i = i + 4
        if oi >= 4096 then out = {concat(out)}; oi = 1 end
    end
    return concat(out)
end
local ENT = {amp = "&", lt = "<", gt = ">", quot = '"', apos = "'"}
local function utf8char(cp) if cp < 128 then return char(cp) end; if utf8 and utf8.char then local ok, ch = pcall(utf8.char, cp); if ok then return ch end end; return "?" end
local function unescape(s)
    if not find(s, "&", 1, true) then return s end
    s = gsub(s, "&#[xX](%x+);", function(h) return utf8char(tonumber(h, 16)) end)
    s = gsub(s, "&#(%d+);", function(d) return utf8char(tonumber(d)) end)
    s = gsub(s, "&(%a+);", function(n) return ENT[n] or ("&" .. n .. ";") end)
    return s
end
local function num(t)
    if t == nil then return 0 end; local v = tonumber(t); if v then return v end
    t = gsub(t, "%s+", ""); local u = t:upper()
    if u == "INF" or u == "+INF" then return math.huge end; if u == "-INF" then return -math.huge end; if u == "NAN" or u == "-NAN" then return 0 / 0 end
    return 0
end
local function child(inner, tag) return match(inner, "<" .. tag .. ">([^<]*)</" .. tag .. ">") end
local function childNum(inner, tag) return num(child(inner, tag)) end
local function parseCF(inner) return CFrame.new(childNum(inner, "X"), childNum(inner, "Y"), childNum(inner, "Z"), childNum(inner, "R00"), childNum(inner, "R01"), childNum(inner, "R02"), childNum(inner, "R10"), childNum(inner, "R11"), childNum(inner, "R12"), childNum(inner, "R20"), childNum(inner, "R21"), childNum(inner, "R22")) end
local function faceList(v)
    local list = {}
    if band(v, 1) ~= 0 then list[#list + 1] = Enum.NormalId.Front end; if band(v, 2) ~= 0 then list[#list + 1] = Enum.NormalId.Bottom end; if band(v, 4) ~= 0 then list[#list + 1] = Enum.NormalId.Left end
    if band(v, 8) ~= 0 then list[#list + 1] = Enum.NormalId.Back end; if band(v, 16) ~= 0 then list[#list + 1] = Enum.NormalId.Top end; if band(v, 32) ~= 0 then list[#list + 1] = Enum.NormalId.Right end
    return list
end
local XD = {
    ["string"] = function(t, cdata) return "String", cdata and t or unescape(t) end,
    ["BinaryString"] = function(t) return "String", S.base64decode(t) end,
    ["bool"] = function(t) return "Bool", (match(t, "^%s*(%a+)") == "true") end,
    ["int"] = function(t) return "Int32", floor(num(t)) end, ["int64"] = function(t) return "Int64", num(t) end,
    ["float"] = function(t) return "Float32", num(t) end, ["double"] = function(t) return "Float64", num(t) end,
    ["token"] = function(t) return "Enum", floor(num(t)) end, ["BrickColor"] = function(t) return "BrickColor", floor(num(t)) end,
    ["Ref"] = function(t) return "Referent", (match(t, "^%s*(.-)%s*$")) end, ["SharedString"] = function(t) return "SharedString", (match(t, "^%s*(.-)%s*$")) end,
    ["Vector2"] = function(t) return "Vector2", Vector2.new(childNum(t, "X"), childNum(t, "Y")) end,
    ["Vector3"] = function(t) return "Vector3", Vector3.new(childNum(t, "X"), childNum(t, "Y"), childNum(t, "Z")) end,
    ["Vector3int16"] = function(t) return "Vector3int16", Vector3int16.new(floor(childNum(t, "X")), floor(childNum(t, "Y")), floor(childNum(t, "Z"))) end,
    ["Color3"] = function(t) if find(t, "<R>", 1, true) then return "Color3", Color3.new(childNum(t, "R"), childNum(t, "G"), childNum(t, "B")) end; local v = floor(num(t)); return "Color3uint8", Color3.fromRGB(band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)) end,
    ["Color3uint8"] = function(t) local v = floor(num(t)); return "Color3uint8", Color3.fromRGB(band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)) end,
    ["CoordinateFrame"] = function(t) return "CFrame", parseCF(t) end,
    ["OptionalCoordinateFrame"] = function(t) local inner = match(t, "<CFrame>(.-)</CFrame>"); return "OptionalCoordinateFrame", inner and parseCF(inner) or S.NIL end,
    ["UDim"] = function(t) return "UDim", UDim.new(childNum(t, "S"), floor(childNum(t, "O"))) end,
    ["UDim2"] = function(t) return "UDim2", UDim2.new(childNum(t, "XS"), floor(childNum(t, "XO")), childNum(t, "YS"), floor(childNum(t, "YO"))) end,
    ["Rect2D"] = function(t) local mn, mx = match(t, "<min>(.-)</min>"), match(t, "<max>(.-)</max>"); return mn and mx and "Rect", mn and mx and Rect.new(childNum(mn, "X"), childNum(mn, "Y"), childNum(mx, "X"), childNum(mx, "Y")) end,
    ["Ray"] = function(t) local o, d = match(t, "<origin>(.-)</origin>"), match(t, "<direction>(.-)</direction>"); return o and d and "Ray", o and d and Ray.new(Vector3.new(childNum(o, "X"), childNum(o, "Y"), childNum(o, "Z")), Vector3.new(childNum(d, "X"), childNum(d, "Y"), childNum(d, "Z"))) end,
    ["NumberRange"] = function(t) local a, b = match(t, "^%s*(%S+)%s+(%S+)"); local ok, nr = pcall(NumberRange.new, num(a), num(b or a)); return "NumberRange", ok and nr or NumberRange.new(0, 0) end,
    ["NumberSequence"] = function(t) local v, kps = {}, {}; for x in gmatch(t, "%S+") do v[#v + 1] = num(x) end; for i = 1, #v - 2, 3 do kps[#kps + 1] = NumberSequenceKeypoint.new(v[i], v[i + 1], v[i + 2]) end; local ok, ns = pcall(NumberSequence.new, kps); return "NumberSequence", ok and ns or NumberSequence.new(0) end,
    ["ColorSequence"] = function(t) local v, kps = {}, {}; for x in gmatch(t, "%S+") do v[#v + 1] = num(x) end; for i = 1, #v - 4, 5 do kps[#kps + 1] = ColorSequenceKeypoint.new(v[i], Color3.new(v[i + 1], v[i + 2], v[i + 3])) end; local ok, cs = pcall(ColorSequence.new, kps); return "ColorSequence", ok and cs or ColorSequence.new(Color3.new(1, 1, 1)) end,
    ["PhysicalProperties"] = function(t) if child(t, "CustomPhysics") ~= "true" then return "PhysicalProperties", S.NIL end; local ok, pp = pcall(PhysicalProperties.new, childNum(t, "Density"), childNum(t, "Friction"), childNum(t, "Elasticity"), childNum(t, "FrictionWeight"), childNum(t, "ElasticityWeight")); return "PhysicalProperties", ok and pp or S.NIL end,
    ["Faces"] = function(t) return "Faces", Faces.new(table.unpack(faceList(floor(childNum(t, "faces"))))) end,
    ["Axes"] = function(t) local v, list = floor(childNum(t, "axes")), {}; if band(v, 1) ~= 0 then list[#list + 1] = Enum.Axis.X end; if band(v, 2) ~= 0 then list[#list + 1] = Enum.Axis.Y end; if band(v, 4) ~= 0 then list[#list + 1] = Enum.Axis.Z end; return "Axes", Axes.new(table.unpack(list)) end,
    ["Font"] = function(t) local fam = match(t, "<Family>.-<url>(.-)</url>") or "rbxasset://fonts/families/SourceSansPro.json"; local w = floor(childNum(t, "Weight")); if w == 0 then w = 400 end; return "Font", S.makeFont(unescape(fam), w, (child(t, "Style") == "Italic" or child(t, "Style") == "1") and 1 or 0) end,
    ["Content"] = function(t) local url = match(t, "<url>(.-)</url>") or match(t, "<uri>(.-)</uri>"); return "String", url and unescape(url) or "" end,
}
XD["ProtectedString"] = XD["string"]
XD["CFrame"] = XD["CoordinateFrame"]
XD["ContentId"] = XD["Content"]
local function attr(tagText, name) return match(tagText, "%f[%w]" .. name .. '%s*=%s*"([^"]*)"') end
local function readText(data, p, tag)
    if sub(data, p, p + 8) == "<![CDATA[" then
        local parts, q = {}, p
        while sub(data, q, q + 8) == "<![CDATA[" do local ce = find(data, "]]>", q + 9, true); if not ce then error("CDATA tidak ditutup", 0) end; parts[#parts + 1] = sub(data, q + 9, ce - 1); q = ce + 3 end
        local close = find(data, "</" .. tag .. ">", q, true); if not close then error("tag penutup </" .. tag .. "> tidak ditemukan", 0) end
        return concat(parts), close + #tag + 3, true
    end
    local close = find(data, "</" .. tag .. ">", p, true); if not close then error("tag penutup </" .. tag .. "> tidak ditemukan", 0) end
    return sub(data, p, close - 1), close + #tag + 3, false
end
function S.xmlWalk(data, handlers)
    local pn, pk, pv, stack, depth, pos, itemCount, len = {}, {}, {}, {}, 0, 1, 0, #data
    local function resolve(entry, np, raw, rawBad)
        entry.idx = handlers.item(entry.class, entry.ref, depth > 1 and (stack[depth - 1].idx or 0) or 0, pn, pk, pv, np, pos, raw, rawBad)
        itemCount = itemCount + 1; if itemCount % 2000 == 0 then S.pace() end
    end
    while pos <= len do
        local lt = find(data, "<", pos, true); if not lt then break end
        local c = byte(data, lt + 1)
        if c == 63 then local e = find(data, "?>", lt, true); if not e then break end; pos = e + 2
        elseif c == 33 then local e = find(data, sub(data, lt, lt + 3) == "<!--" and "-->" or (sub(data, lt, lt + 8) == "<![CDATA[" and "]]>" or ">"), lt + 1, true); if not e then break end; pos = e + 3
        elseif c == 47 then local gt = find(data, ">", lt, true); if not gt then break end; if sub(data, lt + 2, gt - 1) == "Item" then local top = stack[depth]; if top and top.idx == nil then resolve(top, 0) end; stack[depth] = nil; depth = depth - 1 elseif sub(data, lt + 2, gt - 1) == "roblox" then break end; pos = gt + 1
        else
            local gt = find(data, ">", lt, true); if not gt then break end
            local _, _, tag = find(data, "^([%w_:%.%-]+)", lt + 1)
            if not tag then pos = gt + 1
            else
                local selfClose = byte(data, gt - 1) == 47
                if tag == "Item" then
                    local top = stack[depth]; if top and top.idx == nil then resolve(top, 0) end
                    local head = sub(data, lt, gt); depth = depth + 1; stack[depth] = {class = unescape(attr(head, "class") or "Instance"), ref = attr(head, "referent")}
                    if selfClose then resolve(stack[depth], 0); stack[depth] = nil; depth = depth - 1 end
                    pos = gt + 1
                elseif tag == "Properties" then
                    local np, top = 0, stack[depth]
                    local rawp, rawBad = (top and handlers.wantRaw and handlers.wantRaw(top.class)) and {} or nil, false
                    if not selfClose then
                        local p = gt + 1
                        while true do
                            local plt = find(data, "<", p, true); if not plt then error("<Properties> tidak ditutup", 0) end
                            if byte(data, plt + 1) == 47 then p = find(data, ">", plt, true) + 1; break end
                            local pgt = find(data, ">", plt, true); local _, _, ptag = find(data, "^([%w_]+)", plt + 1); local pname = attr(sub(data, plt, pgt), "name")
                            if not ptag then p = pgt + 1
                            elseif byte(data, pgt - 1) == 47 then
                                local dec = XD[ptag]; if dec and pname then local ok, kind, val = pcall(dec, ""); if ok and kind then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), kind, val end end
                                if rawp then if ptag == "SharedString" then rawBad = true elseif ptag ~= "Ref" and pname ~= "Name" and pname ~= "Source" then rawp[#rawp + 1] = sub(data, plt, pgt) end end
                                p = pgt + 1
                            else
                                local text, after, isCdata = readText(data, pgt + 1, ptag); local dec = XD[ptag]
                                if dec and pname then local ok, kind, val = pcall(dec, text, isCdata); if ok and kind then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), kind, val end end
                                if rawp then if ptag == "SharedString" then rawBad = true elseif ptag ~= "Ref" and pname ~= "Name" and pname ~= "Source" then rawp[#rawp + 1] = sub(data, plt, after - 1) end end
                                p = after
                            end
                        end
                        pos = p
                    else pos = gt + 1 end
                    if top and top.idx == nil then resolve(top, np, rawp and concat(rawp) or nil, rawBad) end
                elseif tag == "SharedStrings" then
                    local map, p = {}, gt + 1
                    if not selfClose then
                        while true do
                            local slt = find(data, "<", p, true); if not slt then break end
                            if byte(data, slt + 1) == 47 then p = find(data, ">", slt, true) + 1; break end
                            local sgt = find(data, ">", slt, true); local key = attr(sub(data, slt, sgt), "md5"); local text, after = readText(data, sgt + 1, "SharedString")
                            if key then local ok, bytes = pcall(S.base64decode, text); if ok then map[key] = bytes end end
                            p = after
                        end
                    end
                    if handlers.sharedStrings then handlers.sharedStrings(map) end
                    pos = p
                else pos = gt + 1 end
            end
        end
    end
    return itemCount
end
function S.xmlScan(data)
    local total, depth, roots, rootCur, classes, pos, n = 0, 0, {}, nil, {}, 1, 0
    while true do
        local s, e, closing = find(data, "<(/?)Item[ >]", pos); if not s then break end
        pos, n = e + 1, n + 1; if n % 20000 == 0 then S.pace() end
        if closing == "/" then depth = depth - 1
        else
            local _, _, cls = find(data, 'class="([^"]*)"', e, false); depth = depth + 1; total = total + 1
            if cls then classes[cls] = (classes[cls] or 0) + 1 end
            if depth == 1 then rootCur = {class = cls or "?", count = 0}; roots[#roots + 1] = rootCur end
            if rootCur then rootCur.count = rootCur.count + 1 end
        end
    end
    return {total = total, roots = roots, classes = classes}
end
function S.detectFormat(head)
    if sub(head, 1, 8) == "<roblox!" then return "binary" end
    if find(head, "<roblox", 1, true) then return "xml" end
    return nil
end
end

do
local pcall, typeof, ipairs, pairs, type = pcall, typeof, ipairs, pairs, type
local sub, sort, concat, format = string.sub, table.sort, table.concat, string.format
local clock = os.clock
local CANCEL = {}
local IGNORE_SERVICES = {Players = true, NetworkClient = true, NetworkServer = true, CoreGui = true, CorePackages = true, RobloxPluginGuiService = true, Visit = true, DataModel = true, LogService = true, Stats = true}
local SKIP = {UniqueId = true, HistoryId = true, SourceAssetId = true, ScriptGuid = true, Capabilities = true, DefinesCapabilities = true, SecurityCapabilities = true, formFactorRaw = true, FormFactor = true, NeedsPivotMigration = true, ModelMeshCFrame = true, ModelMeshData = true, ModelMeshSize = true, ModelInPrimary = true, CollisionGroupId = true, PhysicalConfigData = true, LinkedSource = true, Attributes = true, AttributesReplicate = true, DefinesCapabilities2 = true}
S.SKIP = SKIP
local ALIAS_PART = {size = "Size", Color3uint8 = "Color", shape = "Shape", MaterialVariantSerialized = "MaterialVariant"}
local ALIAS_MODEL = {WorldPivotData = "WorldPivot"}
local PRIO = {Name = -100, MeshId = -50, MeshContent = -50, InitialSize = -40, Font = -5, BrickColor = -5, FontFace = 5, Color3uint8 = 5}
local function setterP(i, n, v) i[n] = v end
local function hset() return S.X.sethiddenproperty or sethiddenproperty end
S.hset = hset
local sess = nil
function S.pace(force)
    local s = sess; if not s then return end
    local now = clock()
    if force or now - s.sliceStart >= s.budget then
        if s.cancel and s.cancel() then error(CANCEL, 0) end
        if s.report then s.report() end
        if s.yield then s.yield() else task.wait() end
        s.sliceStart = clock()
        if s.cancel and s.cancel() then error(CANCEL, 0) end
    end
end
local function slContainer(className)
    local key = (className == "ServerScriptService") and "sss" or "ss"
    local function try(tbl)
        if type(tbl) ~= "table" then return nil end
        local okv, v = pcall(function() return tbl[key] end)
        if okv and typeof(v) == "Instance" then local oka, alive = pcall(function() return v:IsDescendantOf(game) end); if oka and alive then return v end end
    end
    local okR, renv = pcall(function() return getrenv() end)
    if okR and type(renv) == "table" then local c = try(renv._G); if c then return c end end
    local c2 = try(_G); if c2 then return c2 end
    local okC, kids = pcall(function() return game:GetChildren() end)
    if okC then for _, ch in ipairs(kids) do local okN, hit = pcall(function() return ch.Name == className and ch.ClassName ~= className end); if okN and hit then return ch end end end
end
local function serviceInstance(className, create)
    if IGNORE_SERVICES[className] then return nil, "ignored" end
    if className == "ServerScriptService" or className == "ServerStorage" then local c = slContainer(className); if c then return c end end
    local okF, found = pcall(function() return game:FindService(className) end); if okF and found then return found end
    if create == false then return nil, "absent" end
    local ok, svc = pcall(game.GetService, game, className); return (ok and svc) and svc or nil, "missing"
end
local function makeNode(ctx, className, parentLive)
    local ok, inst = pcall(Instance.new, className); if ok and inst then return inst, "new" end
    if parentLive then local okf, ex = pcall(parentLive.FindFirstChildOfClass, parentLive, className); if okf and ex then return ex, "merged" end end
    local okp, ph = pcall(Instance.new, "Folder")
    if okp and ph then pcall(ph.SetAttribute, ph, "RBXLImporter_OriginalClass", className); ctx.placeholdersByClass[className] = (ctx.placeholdersByClass[className] or 0) + 1; return ph, "placeholder" end
    return nil, "fail"
end
local function noteFail(ctx, className, name, err)
    local key = className .. "." .. name
    ctx.stats.propsFailed = ctx.stats.propsFailed + 1
    local f = ctx.fail[key]; if f then f.n = f.n + 1; return end
    err = tostring(err or "?"); if #err > 110 then err = sub(err, 1, 110) .. "..." end
    f = {n = 1, err = err, key = key}; ctx.fail[key] = f; ctx.failList[#ctx.failList + 1] = f
end
local function classInfo(ctx, className, inst)
    if ctx.classInfo[className] then return ctx.classInfo[className] end
    local function isa(c) local ok, r = pcall(inst.IsA, inst, c); return ok and r == true end
    local ci = {class = className, plans = {}, part = isa("BasePart"), script = isa("LuaSourceContainer"), model = isa("Model")}
    ctx.classInfo[className] = ci; return ci
end
local function planFor(ci, pname)
    if ci.plans[pname] then return ci.plans[pname] end
    local p = {name = pname, prio = PRIO[pname] or 0}
    if SKIP[pname] then p.skip = true
    elseif pname == "Source" and ci.script then p.special = "source"
    elseif (pname == "MeshId" or pname == "MeshContent") and ci.class == "MeshPart" then p.special = "meshid"
    elseif pname == "CollisionGroup" and ci.part then p.special = "collision"
    elseif ci.part and ALIAS_PART[pname] then p.name = ALIAS_PART[pname]
    elseif ci.model and ALIAS_MODEL[pname] then p.name = ALIAS_MODEL[pname] end
    ci.plans[pname] = p; return p
end
local function setMeshId(ctx, inst, value)
    if value == nil or value == "" then return inst end
    if ctx.meshDirect ~= false and pcall(setterP, inst, "MeshId", value) then ctx.meshDirect = true; ctx.stats.meshes = ctx.stats.meshes + 1; return inst end
    ctx.meshDirect = false
    local sh0 = hset()
    if sh0 and pcall(sh0, inst, "MeshId", value) then ctx.stats.meshes = ctx.stats.meshes + 1; return inst end
    return inst
end
local function applyProps(ctx, inst, ci, names, kinds, vals, n, isXml, skipName)
    local className, opts = ci.class, ctx.opts
    for i = 1, n do
        local p = planFor(ci, names[i])
        if not p.skip and not (skipName and p.name == "Name") then
            local kind, value = kinds[i], vals[i]
            if kind == "Referent" then
                if value ~= nil and value ~= -1 and value ~= "null" and value ~= "" then
                    local k = ctx.nref + 1; ctx.nref = k; ctx.refI[k], ctx.refN[k], ctx.refK[k] = inst, p.name, value
                end
            elseif kind == "SharedString" and isXml then
                local k = ctx.nss + 1; ctx.nss = k; ctx.ssI[k], ctx.ssN[k], ctx.ssK[k] = inst, p.name, value
            elseif p.special == "source" then
                if opts.Scripts ~= false and type(value) == "string" then
                    S.store()[inst] = value; ctx.stats.srcBytes = (ctx.stats.srcBytes or 0) + #value; ctx.stats.scripts = ctx.stats.scripts + 1
                    pcall(setterP, inst, "Source", value)
                end
            elseif p.special == "meshid" then
                local uri = typeof(value) == "Content" and (pcall(function() return value.Uri end) and value.Uri) or value
                if type(uri) == "string" and uri ~= "" then inst = setMeshId(ctx, inst, uri) end
            elseif value ~= S.NIL then
                if kind == "Enum" then
                    local okE, items = pcall(function() return Enum[p.name]:GetEnumItems() end)
                    if okE then for _, it in ipairs(items) do if it.Value == value then value = it; break end end end
                end
                local ok, err = pcall(setterP, inst, p.name, value)
                if ok then ctx.stats.propsSet = ctx.stats.propsSet + 1
                else local sh = hset(); if sh and pcall(sh, inst, p.name, value) then ctx.stats.propsSet = ctx.stats.propsSet + 1 else noteFail(ctx, className, p.name, err) end end
            end
        end
    end
    return inst
end
local function realize(ctx, g, idx, className, names, kinds, vals, n, isXml)
    local parentIdx = g.parent[idx]
    local mapped = g.inst[idx] ~= nil and g.live[idx] == true
    local inst, mode
    if mapped then inst, mode = g.inst[idx], "mapped"
    else
        local parentLive = (parentIdx ~= 0 and g.live[parentIdx]) and g.inst[parentIdx] or nil
        inst, mode = makeNode(ctx, className, parentLive)
        if not inst then g.inst[idx] = nil; return end
        if mode == "merged" then g.live[idx] = true; ctx.stats.merged = ctx.stats.merged + 1
        elseif mode == "placeholder" then ctx.stats.placeholders = ctx.stats.placeholders + 1
        else ctx.stats.created = ctx.stats.created + 1 end
        g.inst[idx] = inst
    end
    g.inst[idx] = applyProps(ctx, inst, classInfo(ctx, className, inst), names, kinds, vals, n, isXml, mode == "mapped" or mode == "merged")
    ctx.classCounts[className] = (ctx.classCounts[className] or 0) + 1
end
local function phaseAttach(ctx, g)
    local looseTarget = ctx.opts.Target or workspace
    local stack, sp = {}, 0
    for _, r in ipairs(g.roots) do if g.included[r] and g.inst[r] then sp = sp + 1; stack[sp] = {r, g.live[r] and g.inst[r] or looseTarget, not g.live[r]} end end
    while sp > 0 do
        local item = stack[sp]; stack[sp] = nil; sp = sp - 1
        local idx, par, attach = item[1], item[2], item[3]
        local node = g.inst[idx]
        if node then
            if attach then pcall(setterP, node, "Parent", par); ctx.stats.attached = (ctx.stats.attached or 0) + 1 end
            local kids = g.kids[idx]
            if kids then for _, c in ipairs(kids) do if g.included[c] and g.inst[c] then sp = sp + 1; stack[sp] = {c, node, not g.live[c]} end end end
        end
    end
end
local function runBinary(ctx, model)
    local opts = ctx.opts
    local g = {parent = model.parent, kids = model.kids, roots = model.roots, inst = {}, live = {}, included = {}}
    ctx.classCounts = {}
    local serviceCounts = {}
    for _, r in ipairs(model.roots) do
        local cls = model.nodeClass[r]
        local svcName = (cls.isService or serviceInstance(cls.name, false)) and cls.name or "Workspace"
        if opts.Services == nil or opts.Services[svcName] then
            local svcInst = serviceInstance(svcName, true)
            if svcInst and cls.isService then g.inst[r], g.live[r] = svcInst, true end
            local st, sp = {r}, 1
            while sp > 0 do local x = st[sp]; st[sp] = nil; sp = sp - 1; g.included[x] = true; local kids = model.kids[x]; if kids then for _, c in ipairs(kids) do sp = sp + 1; st[sp] = c end end end
            serviceCounts[svcName] = (serviceCounts[svcName] or 0) + 1
        end
    end
    ctx.serviceCounts = serviceCounts
    local an, ak, av = {}, {}, {}
    for _, cls in ipairs(model.classList) do
        local cols = S.binColumns(model, cls)
        local use = {}
        for _, c in ipairs(cols) do if c.get then c.kname = S.binTypeNames[c.tid]; use[#use + 1] = c end end
        for i = 0, cls.count - 1 do
            local idx = cls.refs[i + 1] + 1
            if g.included[idx] then
                local n = 0
                for k = 1, #use do local c = use[k]; n = n + 1; an[n], ak[n], av[n] = c.name, c.kname, c.get(i) end
                realize(ctx, g, idx, cls.name, an, ak, av, n, false)
            end
        end
        S.pace()
    end
    phaseAttach(ctx, g)
    return g
end
local function runXml(ctx, data)
    local opts = ctx.opts
    local g = {parent = {}, kids = {}, roots = {}, inst = {}, live = {}, included = {}}
    ctx.classCounts, ctx.serviceCounts = {}, {}
    local refMap, count = {}, 0
    local handlers = {}
    handlers.item = function(class, ref, parentIdx, pn, pk, pv, np)
        count = count + 1; local idx = count; g.parent[idx] = parentIdx
        if parentIdx == 0 then g.roots[#g.roots + 1] = idx else local k = g.kids[parentIdx]; if not k then k = {}; g.kids[parentIdx] = k end; k[#k + 1] = idx end
        local incl = (parentIdx == 0) and (opts.Services == nil or opts.Services[class] or opts.Services["Workspace"]) or g.included[parentIdx]
        g.included[idx] = incl and true or false
        if incl then
            if ref then refMap[ref] = idx end
            if parentIdx == 0 then local svc = serviceInstance(class, false); if svc then g.inst[idx], g.live[idx] = svc, true end end
            realize(ctx, g, idx, class, pn, pk, pv, np, true)
        end
        return idx
    end
    S.xmlWalk(data, handlers)
    phaseAttach(ctx, g)
    for k = 1, ctx.nref do local target = refMap[ctx.refK[k]]; if target and g.included[target] then pcall(setterP, ctx.refI[k], ctx.refN[k], g.inst[target]) end end
    return g
end
function S.runImport(data, opts)
    opts = opts or {}
    if type(data) == "table" then local h = data; data = h.data; h.data = nil end
    local t0 = clock()
    local ctx = {opts = opts, fail = {}, failList = {}, classInfo = {}, stats = {created = 0, merged = 0, placeholders = 0, propsSet = 0, propsFailed = 0, scripts = 0}, refI = {}, refN = {}, refK = {}, nref = 0, ssI = {}, ssN = {}, ssK = {}, nss = 0, placeholdersByClass = {}}
    local result = {ok = false, fileName = opts.FileName}
    sess = {budget = opts.Budget or 0.010, cancel = opts.Cancel, yield = opts.Yield, sliceStart = clock()}
    local ok, err = pcall(function()
        local fmt = S.detectFormat(sub(data, 1, 600))
        if not fmt then error("Format file tidak dikenali", 0) end
        result.format = fmt
        if fmt == "binary" then
            local bin = S.binOpen(buffer.fromstring(data), #data)
            result.compression = bin.compression
            runBinary(ctx, S.binLoad(bin))
        else
            result.compression = "XML"
            runXml(ctx, data)
        end
    end)
    sess = nil
    result.ok = ok
    result.cancelled = (not ok and err == CANCEL)
    if not ok and not result.cancelled then result.err = tostring(err) end
    result.seconds = clock() - t0
    result.created, result.merged, result.placeholders = ctx.stats.created, ctx.stats.merged, ctx.stats.placeholders
    result.propsSet, result.propsFailed, result.scripts = ctx.stats.propsSet, ctx.stats.propsFailed, ctx.stats.scripts
    result.services = {}
    for name, c in pairs(ctx.serviceCounts or {}) do result.services[#result.services + 1] = {name = name, count = c} end
    sort(result.services, function(a, b) return a.count > b.count end)
    result.report = format("RBXL IMPORT: %s | Format=%s | Dibuat=%d | Properti=%d | Script=%d | Durasi=%.1fs", tostring(result.ok), tostring(result.format), result.created or 0, result.propsSet or 0, result.scripts or 0, result.seconds or 0)
    return result
end
function S.runAnalyze(data, opts)
    opts = opts or {}
    if type(data) == "table" then local h = data; data = h.data; h.data = nil end
    local info = {size = #data}
    local ok, err = pcall(function()
        local fmt = S.detectFormat(sub(data, 1, 600)); if not fmt then error("Format file tidak dikenali", 0) end
        info.format = fmt
        if fmt == "binary" then
            local bin = S.binOpen(buffer.fromstring(data), #data)
            local model = S.binLoad(bin)
            info.compression, info.version, info.instCount, info.classCount, info.total, info.meta = bin.compression, bin.version, bin.instCount, bin.classCount, model.count, model.meta
        else
            local sc = S.xmlScan(data)
            info.compression, info.total, info.instCount = "XML", sc.total, sc.total
        end
    end)
    if not ok then info.err = tostring(err) end
    return info
end
end

local M = {}
M.version = "1.0"
M.EXT = {rbxl = true, rbxlx = true}
M.EXT_MODEL = {rbxm = true, rbxmx = true}
M.BLOCKED = {rbxm = true, rbxmx = true}
function M.analyze(data, opts) return S.runAnalyze(data, opts) end
function M.import(data, opts)
    local fname = opts and opts.FileName
    if fname then
        local ext = string.match(tostring(fname), "%.(%w+)$")
        if opts.AllowModel then
            if ext and not M.EXT_MODEL[string.lower(ext)] then return {ok = false, err = "format ." .. string.lower(ext) .. " bukan model (hanya .rbxm / .rbxmx)"} end
        elseif ext and M.BLOCKED[string.lower(ext)] then
            return {ok = false, err = "format ." .. string.lower(ext) .. " diblokir (hanya .rbxl / .rbxlx)"}
        end
    end
    return S.runImport(data, opts)
end
function M.scanFiles(dirs, maxDepth, extSet)
    maxDepth, extSet = maxDepth or 2, extSet or M.EXT
    local out, seen = {}, {}
    local function visit(dir, depth)
        local lf = S.fn("listfiles"); if not lf then return end
        local ok, list = pcall(lf, dir); if not ok or type(list) ~= "table" then return end
        for _, p in ipairs(list) do
            local isf = S.fn("isfolder")
            if isf and pcall(isf, p) and isf(p) then
                if depth < maxDepth then visit(p, depth + 1) end
            else
                local ext = string.match(p, "%.(%w+)$")
                if ext and extSet[string.lower(ext)] and not seen[p] then
                    seen[p] = true
                    out[#out + 1] = {path = p, name = string.match(p, "([^/\\]+)$") or p, ext = string.lower(ext)}
                end
            end
        end
    end
    for _, d in ipairs(dirs) do visit(d, 0) end
    table.sort(out, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    return out
end
function M.readFile(path)
    local rf = S.fn("readfile"); if not rf then return nil, "readfile tidak tersedia di executor ini" end
    local ok, data = pcall(rf, path)
    return ok and type(data) == "string" and data or nil, (not ok or type(data) ~= "string") and tostring(data) or nil
end
function M.setEnv(t)
    for k, v in pairs(t or {}) do if type(v) == "function" then S.X[k] = v end end
end
M.S = S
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
--   RBXM PARSER (LEGACY SOURCE MAP)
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

    function S:append(s)
        self.Source = self.Source .. s
        self.Length = #self.Source
    end

    function S:toEnd()
        self.Offset = self.Length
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

function basicTypes.Int64Array(b, count)
    if count < 1 then return {} end
    local o = table.create(count)
    local s = basicTypes.InterleaveArrayWithSize(b, count, 8)
    for i = 1, count do o[i] = basicTypes.Int64(s) end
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
                outLen = outLen + 1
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
                outLen = outLen + 1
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
        else
            if zstd_check == string.char(40, 181, 47, 253) then
                rb:seek(12)
                dataChunk = zstd(rb:read(compressed))
            else
                dataChunk = lz4(rb:read(compressed + 12))
            end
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
            virtualInstances[ref] = {
                ClassId = classID,
                ClassName = className,
                Ref = ref,
                Properties = {},
                Children = {},
            }
        end
    end

    for _, chunk in ipairs(chunkInfo["PROP"] or {}) do
        local buf = chunk.Data
        local classID = buf:readNumber("<I4")
        local classref = classRefs[classID]
        if classref then
            local refs = classref.Refs
            local sizeof = classref.Sizeof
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
                local child = virtualInstances[cr[i]]
                local parent = virtualInstances[pr[i]]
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
        if type(src) == "string" and #src > 0 then
            sources[path] = src
        end
        for _, child in ipairs(node.Children or {}) do
            local childName = child.Properties["Name"] or "unnamed"
            buildSourceMap(child, path .. "." .. child.ClassName .. ":" .. childName)
        end
    end

    for _, inst in pairs(virtualInstances) do
        if not hasParentSet[inst.Ref] then
            local rootName = inst.Properties["Name"] or "root"
            buildSourceMap(inst, inst.ClassName .. ":" .. rootName)
        end
    end

    return sources, nil
end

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
    if not realSource then
        pcall(function() realSource = scr.Source end)
    end

    if type(realSource) == "string" and #realSource > 0 then
        local _np = string.char(0)
        realSource = realSource:gsub(_np .. "*$", "")
    else
        realSource = "-- [IKYY Importer] Source tidak ditemukan."
    end

    _G.MA_IMPORTER_SOURCES[scr] = realSource
    local UI_TEXT = realSource
    if #UI_TEXT > 150000 then
        UI_TEXT = "-- [IKYY Importer] Source terlalu panjang.\n\n"
            .. string.sub(UI_TEXT, 1, 150000)
            .. "\n\n... [TERPOTONG]"
    end

    local existingTB = scr:FindFirstChild("SL_CodeTextBox")
    if existingTB then
        pcall(function() existingTB.Text = UI_TEXT end)
        if scr.ClassName == "ModuleScript" then
            local ro = scr:FindFirstChild("SL_1ReadOnly")
            if ro then
                pcall(function()
                    ro.ContentText = UI_TEXT
                    ro.Text = UI_TEXT
                end)
            end
        end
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
        if tb then
            tb.Text = UI_TEXT
            if scr.ClassName == "ModuleScript" then
                local ro = scr:FindFirstChild("SL_1ReadOnly")
                if ro then
                    ro.ContentText = UI_TEXT
                    ro.Text = UI_TEXT
                end
            end
        end
    end)
end

local function injectAllScripts(root, sourceMap)
    if not root then return 0 end
    local list = {}
    if root:IsA("LuaSourceContainer") then table.insert(list, root) end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("LuaSourceContainer") then table.insert(list, d) end
    end
    local count = 0
    for _, s in ipairs(list) do
        pcall(injectStudioLiteUI, s, sourceMap)
        count += 1
        task.wait(0.02)
    end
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
    for _, child in ipairs(obj:GetChildren()) do
        ApplyStudioLiteProperties(child)
    end
end

local function LoadAssetsToSLServer(obj)
    if not obj then return end
    local function scan(node)
        pcall(function()
            if node:IsA("MeshPart") then
                triggerServerLoad(node.MeshId)
                triggerServerLoad(node.TextureID)
            elseif node:IsA("Decal") or node:IsA("Texture") then
                triggerServerLoad(node.Texture)
            elseif node:IsA("SpecialMesh") then
                triggerServerLoad(node.MeshId)
                triggerServerLoad(node.TextureId)
            elseif node:IsA("Clothing") or node:IsA("ShirtGraphic") then
                local prop = (node.ClassName == "ShirtGraphic") and node.Graphic or node[node.ClassName .. "Template"]
                triggerServerLoad(prop)
            elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then
                triggerServerLoad(node.AssetId)
            end
        end)
        for _, child in ipairs(node:GetChildren()) do
            scan(child)
        end
    end
    scan(obj)
end

local function insertObjects(objects, sourceMap)
    local count = 0
    for _, obj in ipairs(objects) do
        pcall(function()
            local target = workspace
            if target == workspace and obj:IsA("Service") then
                target = ReplicatedStorage
            end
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
    local data, err = RBXLImporter.readFile(p)
    if data then return data end
    if type(readfile) ~= "function" then return nil end
    local ok, d = pcall(readfile, p)
    return (ok and type(d) == "string") and d or nil
end

local function loadFile(fileInfo)
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then
        return false, "readfile gagal"
    end

    local analysis = RBXLImporter.analyze(data, { FileName = fileInfo.name })
    local fmt = (analysis and analysis.format) or fileInfo.ftype or "RBXM"

    local sourceMap = {}
    local ok, sources = pcall(parseRBXMForSources, data)
    if ok and type(sources) == "table" then sourceMap = sources end

    if type(getcustomasset) == "function" then
        local ok1, aid = pcall(getcustomasset, fileInfo.path)
        if ok1 and aid then
            local ok2, objs = pcall(function() return game:GetObjects(aid) end)
            if ok2 and objs and #objs > 0 then
                local n = insertObjects(objs, sourceMap)
                return true, string.format("%s: %d object(s) loaded", fmt, n)
            end
        end
    end

    local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
    if ok3 and o3 and #o3 > 0 then
        local n = insertObjects(o3, sourceMap)
        return true, string.format("%s: %d object(s) loaded", fmt, n)
    end

    local isModelExt = (fileInfo.ext == "rbxm" or fileInfo.ext == "rbxmx")
    local impRes = RBXLImporter.import(data, {
        FileName = fileInfo.name,
        Target = workspace,
        AllowModel = isModelExt,
        Scripts = true,
    })
    if impRes and impRes.ok then
        injectAllScripts(workspace, sourceMap)
        ApplyStudioLiteProperties(workspace)
        LoadAssetsToSLServer(workspace)
        return true, string.format("RBXLImporter (%s): %d dibuat, %d prop", fmt, impRes.created or 0, impRes.propsSet or 0)
    end

    return false, (impRes and impRes.err) or "Semua metode load gagal"
end

-- ════════════════════════════════
--   FILE SCANNER
-- ════════════════════════════════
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
    "workspace",
    "Delta/workspace",
    "delta/workspace",
    "Android/Delta/workspace",
    "/sdcard/Delta/workspace",
    "/sdcard/Android/Delta/workspace",
    "ZADataStorage/Copy Map",
    "../workspace",
    ".",
    "",
}

local ALL_EXT = { rbxm = true, rbxmx = true, rbxl = true, rbxlx = true }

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
            local info = RBXLImporter.analyze(raw or "", { FileName = name })
            table.insert(results, {
                name = name,
                path = path,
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
    local importerHits = RBXLImporter.scanFiles(SCAN_PATHS, 4, ALL_EXT)
    for _, item in ipairs(importerHits or {}) do
        if not seen[item.path] then
            seen[item.path] = true
            local raw = safeReadFile(item.path)
            local info = RBXLImporter.analyze(raw or "", { FileName = item.name })
            table.insert(results, {
                name = item.name,
                path = item.path,
                ext = item.ext or "",
                ftype = (item.ext == "rbxl" or item.ext == "rbxlx") and "RBXL" or "RBXM",
                compression = info and info.compression or nil,
                folder = "RBXLImporter",
                sizeBytes = raw and #raw or 0,
            })
        end
    end

    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then
            scanDeep(p, 0, results, seen)
        end
    end
    return results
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
        local tween = TweenService:Create(
            gradient,
            TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Offset = Vector2.new(1, 0) }
        )
        tween:Play()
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
        local tween = TweenService:Create(
            gradient,
            TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Offset = Vector2.new(1.2, 0) }
        )
        tween:Play()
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

-- Letak icon tetap seperti sebelumnya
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

-- Panel utama persegi empat lebih kecil & rapi di tengah layar (360 x 360)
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
mainCard.Position = UDim2.new(0, 0, 0, 0)
mainCard.BackgroundColor3 = C.bg1
mainCard.BorderSizePixel = 0
mainCard.ZIndex = 16
mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "RBXM / RBXL + RBXLImporter (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- Kolom pencarian
local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 28)
leftSearchRow.Position = UDim2.new(0, 12, 0, 44)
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
leftSearchInput.PlaceholderText = "Search files..."
leftSearchInput.PlaceholderColor3 = C.txt3
leftSearchInput.TextColor3 = C.txt0
leftSearchInput.Font = Enum.Font.Gotham
leftSearchInput.TextSize = 10
leftSearchInput.TextXAlignment = Enum.TextXAlignment.Left
leftSearchInput.ClearTextOnFocus = false
leftSearchInput.ZIndex = 18
leftSearchInput.Parent = leftSearchRow

-- Daftar file
local leftFileScroll = Instance.new("ScrollingFrame")
leftFileScroll.Size = UDim2.new(1, -24, 0, 134)
leftFileScroll.Position = UDim2.new(0, 12, 0, 78)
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
leftEmptyLbl.Text = "Tekan SCAN untuk mencari file"
leftEmptyLbl.TextColor3 = C.txt2
leftEmptyLbl.Font = Enum.Font.Gotham
leftEmptyLbl.TextSize = 10
leftEmptyLbl.TextWrapped = true
leftEmptyLbl.TextXAlignment = Enum.TextXAlignment.Center
leftEmptyLbl.TextYAlignment = Enum.TextYAlignment.Center
leftEmptyLbl.ZIndex = 18
leftEmptyLbl.Parent = leftFileScroll

-- Tombol SCAN
local scanBtn = mkBtn(mainCard, "SCAN", UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 0, 218), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

-- Progress & status box
local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 88)
progContainer.Position = UDim2.new(0, 12, 0, 260)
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
local selectedInfo = lbl(progContainer, "File: Belum dipilih", UDim2.new(1, -14, 0, 13), UDim2.new(0, 7, 0, 51), C.txt1, 8, "Gotham", "Left")

local infoBar = Instance.new("Frame")
infoBar.Size = UDim2.new(1, -14, 0, 14)
infoBar.Position = UDim2.new(0, 7, 0, 68)
infoBar.BackgroundTransparency = 1
infoBar.BorderSizePixel = 0
infoBar.ZIndex = 17
infoBar.Parent = progContainer

local filesInfo = lbl(infoBar, "FILES 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 86, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local statusInfo = lbl(infoBar, "LOADED: 0", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.txt1, 8, "Gotham", "Right")

local allFileCards = {}

local function buildFileCard(fileInfo)
    leftEmptyLbl.Visible = false

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 36)
    row.BackgroundColor3 = C.bg3
    row.BorderSizePixel = 0
    row.ZIndex = 18
    row.Parent = leftFileScroll
    corner(row, 6)
    stroke(row, C.border, 1)

    table.insert(allFileCards, { fileInfo = fileInfo, row = row })

    local badge = Instance.new("Frame")
    badge.Size = UDim2.new(0, 38, 0, 18)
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
    badgeLbl.Text = fileInfo.ftype
    badgeLbl.TextColor3 = C.txt0
    badgeLbl.Font = Enum.Font.GothamBold
    badgeLbl.TextSize = 8
    badgeLbl.ZIndex = 20
    badgeLbl.Parent = badge

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -104, 0, 14)
    nameLbl.Position = UDim2.new(0, 48, 0, 3)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = fileInfo.name
    nameLbl.TextColor3 = C.txt0
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 9
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.ZIndex = 19
    nameLbl.Parent = row

    local pathLbl = Instance.new("TextLabel")
    pathLbl.Size = UDim2.new(1, -104, 0, 11)
    pathLbl.Position = UDim2.new(0, 48, 0, 19)
    pathLbl.BackgroundTransparency = 1
    pathLbl.Text = fileInfo.compression and (fileInfo.compression .. " • " .. fileInfo.path) or fileInfo.path
    pathLbl.TextColor3 = C.txt2
    pathLbl.Font = Enum.Font.Gotham
    pathLbl.TextSize = 7
    pathLbl.TextXAlignment = Enum.TextXAlignment.Left
    pathLbl.TextTruncate = Enum.TextTruncate.AtEnd
    pathLbl.ZIndex = 19
    pathLbl.Parent = row

    local selBtn = mkBtn(row, "SELECT", UDim2.new(0, 50, 0, 24), UDim2.new(1, -55, 0.5, -12), C.bg0, C.txt0, 8)
    corner(selBtn, 5)
    stroke(selBtn, C.border, 1)
    shimmerBtn(selBtn)
    addHover(selBtn, C.bg0, C.bg4)

    selBtn.MouseButton1Click:Connect(function()
        if selBtn.Text == "LOADING..." then return end
        selBtn.Text = "LOADING..."
        selBtn.TextColor3 = C.txt1
        selectedInfo.Text = "File: " .. fileInfo.name

        task.spawn(function()
            local ok, msg = loadFile(fileInfo)
            if ok then
                selBtn.Text = "DONE"
                selBtn.TextColor3 = C.ok
                selBtn.BackgroundColor3 = Color3.fromRGB(225, 245, 235)
                totalLoaded += 1
                statusInfo.Text = "LOADED: " .. tostring(totalLoaded)
                progText.Text = msg
                progText.TextColor3 = C.ok
            else
                selBtn.Text = "FAIL"
                selBtn.TextColor3 = C.warn
                selBtn.BackgroundColor3 = Color3.fromRGB(250, 238, 215)
                progText.Text = tostring(msg)
                progText.TextColor3 = C.warn
            end

            task.wait(1.5)
            selBtn.Text = "SELECT"
            selBtn.TextColor3 = C.txt0
            selBtn.BackgroundColor3 = C.bg0
        end)
    end)
end

local function filterCards(query)
    query = tostring(query or ""):lower():gsub("^%s*", ""):gsub("%s*$", "")
    local anyVisible = false
    for _, entry in ipairs(allFileCards) do
        local n = entry.fileInfo.name:lower()
        local p = entry.fileInfo.path:lower()
        local vis = (query == "") or (n:find(query, 1, true) ~= nil) or (p:find(query, 1, true) ~= nil)
        entry.row.Visible = vis
        if vis then anyVisible = true end
    end
    leftEmptyLbl.Visible = not anyVisible
end

leftSearchInput:GetPropertyChangedSignal("Text"):Connect(function()
    filterCards(leftSearchInput.Text)
end)

local function setProgress(pct, text, filesCount, totalBytes)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(
        progBarFill,
        TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = UDim2.new(pct, 0, 1, 0) }
    ):Play()
    progPercent.Text = math.floor(pct * 100) .. "%"
    if text then progText.Text = text end
    if filesCount ~= nil then filesInfo.Text = "FILES " .. tostring(filesCount) end
    if totalBytes ~= nil then
        mbInfo.Text = string.format("MB: %.2f", totalBytes / (1024 * 1024))
    end
end

scanBtn.MouseButton1Click:Connect(function()
    if not scanBtn.Active then return end
    scanBtn.Text = "SCANNING..."
    scanBtn.TextColor3 = C.txt1
    scanBtn.Active = false
    progText.TextColor3 = C.warn

    setProgress(0.1, "SCANNING...", 0, 0)

    for _, c in ipairs(leftFileScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    allFileCards = {}
    leftEmptyLbl.Visible = true
    leftEmptyLbl.Text = "Memindai folder..."
    totalLoaded = 0
    statusInfo.Text = "LOADED: 0"

    task.spawn(function()
        setProgress(0.35, "SCANNING 35%...", 0, 0)
        task.wait(0.1)
        setProgress(0.65, "SCANNING 65%...", 0, 0)
        task.wait(0.1)

        local found = scanAll()
        local totalBytes = 0
        for _, f in ipairs(found) do
            totalBytes += (f.sizeBytes or 0)
        end

        setProgress(0.85, "LOADING FILES...", #found, totalBytes)
        for _, f in ipairs(found) do
            buildFileCard(f)
        end

        if #found == 0 then
            leftEmptyLbl.Visible = true
            leftEmptyLbl.Text = "Tidak ditemukan file .rbxm / .rbxl"
            setProgress(1, "NO FILES FOUND", 0, 0)
            progText.TextColor3 = C.warn
        else
            setProgress(1, "DONE — " .. #found .. " FILE(S)", #found, totalBytes)
            progText.TextColor3 = C.ok
        end

        scanBtn.Text = "SCAN"
        scanBtn.TextColor3 = C.txt0
        scanBtn.Active = true
    end)
end)

local panelOpen = false
local function togglePanel(f)
    if f ~= nil then
        panelOpen = f
    else
        panelOpen = not panelOpen
    end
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

task.spawn(function()
    if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" and type(checkcaller) == "function" then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            local args = { ... }
            if not checkcaller() and method == "InvokeServer" and typeof(self) == "Instance" then
                if self.Name == "GetScriptSourceServerFunction" then
                    local target = tostring(args[1] or "")
                    for obj, src in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target then
                            if type(src) == "string" and src ~= "" then return src end
                        end
                    end
                    for _, place in ipairs({
                        workspace, ReplicatedStorage, _G.sss, _G.ss,
                        game:GetService("StarterGui"), game:GetService("StarterPlayer"),
                        LocalPlayer:FindFirstChild("PlayerGui"), LocalPlayer:FindFirstChild("Backpack"),
                    }) do
                        if place then
                            for _, obj in ipairs(place:GetDescendants()) do
                                if obj:IsA("LuaSourceContainer") and (obj.ClassName .. obj.Name) == target then
                                    local src = _G.MA_IMPORTER_SOURCES[obj]
                                    if type(src) == "string" and src ~= "" then return src end
                                end
                            end
                        end
                    end
                elseif self.Name == "SaveScriptSourceServerFunction" then
                    local target = tostring(args[1] or "")
                    local newSource = tostring(args[2] or "")
                    for obj, _ in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target then
                            _G.MA_IMPORTER_SOURCES[obj] = newSource
                            break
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
                    local src = _G.MA_IMPORTER_SOURCES[module]
                    if type(src) == "string" and src ~= "" then
                        local fn = loadstring(src)
                        if fn then
                            local ok, res = pcall(fn)
                            if ok then return res end
                        end
                    end
                end
                return oldRequire(module)
            end)
        end

        local oldGetObjects
        oldGetObjects = hookfunction(game.GetObjects, function(self, url, ...)
            local assetId = tostring(url or ""):match("%d+")
            if assetId then triggerServerLoad(assetId) end
            local objects = oldGetObjects(self, url, ...)
            if type(objects) == "table" then
                for _, obj in ipairs(objects) do
                    pcall(function() injectAllScripts(obj, {}) end)
                    pcall(function() ApplyStudioLiteProperties(obj) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                end
            end
            return objects
        end)

        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfunction(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then
                    pcall(function() injectAllScripts(obj, {}) end)
                    pcall(function() ApplyStudioLiteProperties(obj) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                end
                return obj
            end)
        end
    end
end)

_G.IKYY_RBXLImporter = RBXLImporter
togglePanel(false)
print("[IKYY Studio] RBXM/RBXL Importer " .. VERSION .. " loaded!")
-- ====by ikyy
