-- IKYY IMPORTER + UI PANEL (by ikyyXD / @sptzyy)
-- Mendukung import .rbxl, .rbxlx (tanpa export & tanpa Firebase) + XML/Bytecode guard + Dump Lua

if not game:IsLoaded() then
    game.Loaded:Wait()
end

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

local RBXLImporter = (function()
    if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
        return {
            unsupported = "Client Roblox ini tidak mendukung library buffer/bit32.",
            analyze = function() return {err = "buffer tidak tersedia"} end,
            import = function() return {ok = false, err = "buffer tidak tersedia"} end,
            scanFiles = function() return {} end,
            readFile = function() return nil end,
            dumpScripts = function() return false, "buffer tidak tersedia" end,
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
                    local nb = maxBits + 1 - w
                    for u = rankStart[w], rankStart[w] + len - 1 do
                        hsym[u + 1] = i
                        hnb[u + 1] = nb
                    end
                    rankStart[w] = rankStart[w] + len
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
            if mode == 0 then t = predefined(kind)
            elseif mode == 1 then t = rleTable(readu8(buf, pos)); pos = pos + 1
            elseif mode == 2 then t, pos = readFSE(buf, pos, limit, maxSym, maxAL)
            else t = ctx[kind]; if not t then error("ZSTD: repeat mode tanpa tabel sebelumnya", 0) end end
            ctx[kind] = t
            return t, pos
        end

        local function decodeBlock(buf, pos, blockEnd, dst, dp, dLen, ctx)
            local litBuf, litOff, litLen
            litBuf, litOff, litLen, pos = decodeLiterals(buf, pos, ctx)
            local b0 = readu8(buf, pos); pos = pos + 1
            local nbSeq = b0 == 0 and 0 or (b0 < 128 and b0 or (b0 < 255 and ((b0 - 128) * 256 + readu8(buf, pos)) or (readu8(buf, pos) + readu8(buf, pos + 1) * 256 + 32512)))
            if b0 >= 128 and b0 < 255 then pos = pos + 1 elseif b0 == 255 then pos = pos + 2 end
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
                    local ofCode, mlCode, llCode = ofSym[sOF + 1], mlSym[sML + 1], llSym[sLL + 1]
                    local v, ofv = readBack(buf, sStart, bp, ofCode); bp = v; ofv = POW2[ofCode] + (select(1, readBack(buf, sStart, bp, 0)))
                    -- fallback aman sesuai aslinya
                    local v1, bp1 = readBack(buf, sStart, bp, ofCode)
                    ofv = POW2[ofCode] + v1
                    local v2, bp2 = readBack(buf, sStart, bp1, ML_BITS[mlCode])
                    local mlen = ML_BASE[mlCode] + v2
                    local v3, bp3 = readBack(buf, sStart, bp2, LL_BITS[llCode])
                    local llen = LL_BASE[llCode] + v3
                    bp = bp3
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
                        bcopy(dst, dp, litBuf, litOff + lp, llen)
                        lp = lp + llen; dp = dp + llen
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
            local buf = bcreate(sLen + 8)
            bcopy(buf, 0, src, sOff, sLen)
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
                    if fcsFlag == 0 then if single == 1 then pos = pos + 1 end
                    elseif fcsFlag == 1 then pos = pos + 2 elseif fcsFlag == 2 then pos = pos + 4 else pos = pos + 8 end
                    local ctx = {rep1 = 1, rep2 = 4, rep3 = 8}
                    while true do
                        local h = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536; pos = pos + 3
                        local last = band(h, 1); local btype = band(rshift(h, 1), 3); local bsize = rshift(h, 3)
                        if btype == 0 then bcopy(dst, dp, buf, pos, bsize); dp = dp + bsize; pos = pos + bsize
                        elseif btype == 1 then if bsize > 0 then bfill(dst, dp, readu8(buf, pos), bsize) end; dp = dp + bsize; pos = pos + 1
                        elseif btype == 2 then dp = decodeBlock(buf, pos, pos + bsize, dst, dp, dLen, ctx); pos = pos + bsize
                        else error("ZSTD: tipe blok tidak dikenal", 0) end
                        if last == 1 then break end
                        if stopAt and dp >= stopAt then return dst end
                    end
                    if hasSum == 1 then pos = pos + 4 end
                elseif band(magic, 4294967280) == 407710288 then pos = pos + 8 + readu32(buf, pos + 4)
                else error("ZSTD: magic frame tidak dikenal", 0) end
            end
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
        local function be32(cb, base, n, i)
            return ((readu8(cb, base + i) * 256 + readu8(cb, base + n + i)) * 256
                + readu8(cb, base + 2 * n + i)) * 256 + readu8(cb, base + 3 * n + i)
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
            local offs, lens = {}, {}
            local p = p0
            for i = 1, n do
                local len = readu32(cb, p)
                offs[i] = p + 4; lens[i] = len; p = p + 4 + len
            end
            return function(i) return readstring(cb, offs[i + 1], lens[i + 1]) end
        end
        G[0x02] = function(cb, p0) return function(i) return readu8(cb, p0 + i) ~= 0 end end
        G[0x03] = function(cb, p0, pEnd, n) return function(i) return rint(cb, p0, n, i) end end
        G[0x04] = function(cb, p0, pEnd, n) return function(i) return rfloat(cb, p0, n, i) end end
        G[0x05] = function(cb, p0) return function(i) return readf64(cb, p0 + 8 * i) end end
        G[0x06] = function(cb, p0, pEnd, n) return function(i) return UDim.new(rfloat(cb, p0, n, i), rint(cb, p0 + 4 * n, n, i)) end end
        G[0x07] = function(cb, p0, pEnd, n) return function(i) return UDim2.new(rfloat(cb, p0, n, i), rint(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 4 * n, n, i), rint(cb, p0 + 12 * n, n, i)) end end
        G[0x0c] = function(cb, p0, pEnd, n) return function(i) return Color3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
        G[0x0d] = function(cb, p0, pEnd, n) return function(i) return Vector2.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i)) end end
        G[0x0e] = function(cb, p0, pEnd, n) return function(i) return Vector3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end
        G[0x12] = function(cb, p0, pEnd, n) return function(i) return be32(cb, p0, n, i) end end
        G[0x13] = function(cb, p0, pEnd, n)
            local arr, acc = {}, 0
            for i = 0, n - 1 do acc = acc + rint(cb, p0, n, i); arr[i + 1] = acc end
            return function(i) return arr[i + 1] end
        end
        G[0x1a] = function(cb, p0, pEnd, n) return function(i) return Color3.fromRGB(readu8(cb, p0 + i), readu8(cb, p0 + n + i), readu8(cb, p0 + 2 * n + i)) end end
        G[0x1c] = function(cb, p0, pEnd, n, model)
            local sstr = model and model.sstr or {}
            return function(i) return sstr[be32(cb, p0, n, i) + 1] end
        end
        -- Bytecode (.rbxl 0x1d): dibaca sebagai string mentah agar terdeteksi sebagai bytecode
        G[0x1d] = function(cb, p0, pEnd, n)
            local offs, lens = {}, {}
            local p = p0
            for i = 1, n do
                if p + 4 > pEnd then break end
                local len = readu32(cb, p)
                if p + 4 + len > pEnd then break end
                offs[i] = p + 4; lens[i] = len; p = p + 4 + len
            end
            return function(i)
                local o, l = offs[i + 1], lens[i + 1]
                return o and readstring(cb, o, l) or ""
            end
        end
        S.getters = G

        function S.binOpen(fb, flen)
            if flen < 32 then error("File terlalu kecil untuk .rbxl", 0) end
            if readstring(fb, 0, 14) ~= SIG then error("Header biner tidak valid", 0) end
            local bin = {fb = fb, flen = flen, chunks = {}, compression = "TANPA"}
            local pos = 32
            while pos + 16 <= flen do
                local name = readstring(fb, pos, 4)
                local zpos = string.find(name, "\0", 1, true)
                if zpos then name = string.sub(name, 1, zpos - 1) end
                local comp, unc = readu32(fb, pos + 4), readu32(fb, pos + 8)
                local dataOff, dataLen = pos + 16, (comp == 0) and unc or comp
                if dataOff + dataLen > flen then break end
                bin.chunks[#bin.chunks + 1] = {name = name, comp = comp, unc = unc, off = dataOff, len = dataLen}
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
            for i = 0, n - 1 do acc = acc + rint(buf, p, n, i); arr[i + 1] = acc end
            return arr
        end

        function S.binLoad(bin)
            local model = {classes = {}, classList = {}, parent = {}, kids = {}, roots = {}, nodeClass = {}, sstr = {}, count = 0}
            local prnt
            for _, ch in ipairs(bin.chunks) do
                if ch.name == "INST" then
                    local b, o = S.binChunk(bin, ch)
                    local cid = readu32(b, o); local nlen = readu32(b, o + 4)
                    local cname = readstring(b, o + 8, nlen); local p = o + 8 + nlen
                    local fmt = readu8(b, p); local count = readu32(b, p + 1); p = p + 5
                    local refs = readRefs(b, p, count)
                    local cls = {id = cid, name = cname, isService = (fmt == 1), count = count, refs = refs, props = {}}
                    model.classes[cid] = cls; model.classList[#model.classList + 1] = cls; model.count = model.count + count
                    for i = 1, count do model.nodeClass[refs[i] + 1] = cls end
                elseif ch.name == "PRNT" then prnt = ch
                elseif ch.name == "SSTR" then
                    local b, o = S.binChunk(bin, ch)
                    local count = readu32(b, o + 4); local p = o + 8; local arr = {}
                    for i = 1, count do
                        p = p + 16; local sl = readu32(b, p); arr[i] = readstring(b, p + 4, sl); p = p + 4 + sl
                    end
                    model.sstr = arr
                end
            end
            for _, ch in ipairs(bin.chunks) do
                if ch.name == "PROP" then
                    local b, o = S.binChunk(bin, ch)
                    local cid = readu32(b, o); local nlen = readu32(b, o + 4)
                    local pname = readstring(b, o + 8, nlen); local tid = readu8(b, o + 8 + nlen)
                    local cls = model.classes[cid]
                    if cls then cls.props[#cls.props + 1] = {name = pname, tid = tid, chunk = ch, head = 8 + nlen + 1} end
                end
            end
            if prnt then
                local b, o = S.binChunk(bin, prnt)
                local count = readu32(b, o + 1); local p = o + 5
                local childRefs = readRefs(b, p, count)
                local parentRefs = readRefs(b, p + 4 * count, count)
                for i = 1, count do
                    local c, pr = childRefs[i] + 1, parentRefs[i]
                    if pr < 0 then model.parent[c] = 0; model.roots[#model.roots + 1] = c
                    else
                        pr = pr + 1; model.parent[c] = pr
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
                    if ok and getter then cols[#cols + 1] = {name = pr.name, tid = pr.tid, get = getter} end
                end
            end
            return cols
        end

        S.binTypeNames = {
            [0x01] = "String", [0x02] = "Bool", [0x03] = "Int32", [0x04] = "Float32", [0x05] = "Float64",
            [0x06] = "UDim", [0x07] = "UDim2", [0x0c] = "Color3", [0x0d] = "Vector2", [0x0e] = "Vector3",
            [0x12] = "Enum", [0x13] = "Referent", [0x1a] = "Color3uint8", [0x1c] = "SharedString", [0x1d] = "Bytecode",
        }
    end

    -- Helper deteksi XML / Bytecode untuk Source
    local function isXmlLike(s)
        if type(s) ~= "string" or s == "" then return false end
        local head = string.match(string.sub(s, 1, 128), "^%s*(.-)$") or ""
        return string.find(head, "^<Item[%s>]", 1) ~= nil
            or string.find(head, "^<Properties[%s>]", 1) ~= nil
            or string.find(head, "^<ProtectedString", 1) ~= nil
            or string.find(head, "^<%?xml", 1) ~= nil
    end

    local function isBytecodeLike(s)
        if type(s) ~= "string" or s == "" then return false end
        if string.sub(s, 1, 4) == "\27Lua" or string.sub(s, 1, 4) == "RSB1" then return true end
        local checkLen = math.min(#s, 64)
        local bad = 0
        for i = 1, checkLen do
            local b = string.byte(s, i)
            if (b < 9) or (b > 13 and b < 32 and b ~= 27) then
                bad = bad + 1
            end
        end
        return bad >= 3
    end

    do
        local find, sub, byte, gsub, match = string.find, string.sub, string.byte, string.gsub, string.match
        local char, concat = string.char, table.concat
        local ENT = {amp = "&", lt = "<", gt = ">", quot = '"', apos = "'"}
        local function unescape(s)
            if not find(s, "&", 1, true) then return s end
            return gsub(s, "&(%a+);", function(n) return ENT[n] or ("&" .. n .. ";") end)
        end
        local function attr(tagText, name) return match(tagText, "%f[%w]" .. name .. '%s*=%s*"([^"]*)"') end

        local function readText(data, p, tag)
            local closeTag = "</" .. tag .. ">"
            local closePos = find(data, closeTag, p, true)
            if not closePos then error("tag penutup " .. closeTag .. " tidak ditemukan", 0) end
            local rawInner = sub(data, p, closePos - 1)
            local after = closePos + #closeTag

            if find(rawInner, "<![CDATA[", 1, true) then
                local parts, q, n = {}, 1, #rawInner
                local hadCdata = false
                while q <= n do
                    local cs = find(rawInner, "<![CDATA[", q, true)
                    if not cs then
                        parts[#parts + 1] = unescape(sub(rawInner, q))
                        break
                    end
                    hadCdata = true
                    if cs > q then parts[#parts + 1] = unescape(sub(rawInner, q, cs - 1)) end
                    local ce = find(rawInner, "]]>", cs + 9, true)
                    if not ce then
                        parts[#parts + 1] = sub(rawInner, cs + 9)
                        break
                    end
                    parts[#parts + 1] = sub(rawInner, cs + 9, ce - 1)
                    q = ce + 3
                end
                return concat(parts), after, hadCdata
            end

            return rawInner, after, false
        end

        local XD = {
            ["string"] = function(t, cdata) return "String", cdata and t or unescape(t) end,
            ["ProtectedString"] = function(t, cdata)
                local v = cdata and t or unescape(t)
                if isXmlLike(v) then return "XmlLeak", v end
                return "String", v
            end,
            ["bool"] = function(t) return "Bool", (match(t, "^%s*(%a+)") == "true") end,
            ["int"] = function(t) return "Int32", tonumber(t) or 0 end,
            ["float"] = function(t) return "Float32", tonumber(t) or 0 end,
            ["Ref"] = function(t) return "Referent", (match(t, "^%s*(.-)%s*$")) end,
            ["SharedString"] = function(t) return "SharedString", (match(t, "^%s*(.-)%s*$")) end,
        }

        function S.xmlWalk(data, handlers)
            local pn, pk, pv = {}, {}, {}
            local stack, depth, pos, itemCount, len = {}, 0, 1, 0, #data
            local function resolve(entry, np)
                local parentIdx = depth > 1 and (stack[depth - 1].idx or 0) or 0
                entry.idx = handlers.item(entry.class, entry.ref, parentIdx, pn, pk, pv, np, pos)
                itemCount = itemCount + 1
                if itemCount % 2000 == 0 then S.pace() end
            end
            while pos <= len do
                local lt = find(data, "<", pos, true); if not lt then break end
                local c = byte(data, lt + 1)
                if c == 63 then local e = find(data, "?>", lt, true); if not e then break end; pos = e + 2
                elseif c == 47 then
                    local gt = find(data, ">", lt, true); if not gt then break end
                    local tag = sub(data, lt + 2, gt - 1)
                    if tag == "Item" then
                        local top = stack[depth]
                        if top and top.idx == nil then resolve(top, 0) end
                        stack[depth] = nil; depth = depth - 1
                    elseif tag == "roblox" then break end
                    pos = gt + 1
                else
                    local gt = find(data, ">", lt, true); if not gt then break end
                    local _, _, tag = find(data, "^([%w_:%.%-]+)", lt + 1)
                    if not tag then pos = gt + 1
                    else
                        local selfClose = byte(data, gt - 1) == 47
                        if tag == "Item" then
                            local top = stack[depth]
                            if top and top.idx == nil then resolve(top, 0) end
                            local head = sub(data, lt, gt)
                            depth = depth + 1
                            stack[depth] = {class = unescape(attr(head, "class") or "Instance"), ref = attr(head, "referent")}
                            if selfClose then resolve(stack[depth], 0); stack[depth] = nil; depth = depth - 1 end
                            pos = gt + 1
                        elseif tag == "Properties" then
                            local np, top = 0, stack[depth]
                            if not selfClose then
                                local p = gt + 1
                                while true do
                                    local plt = find(data, "<", p, true); if not plt then break end
                                    if byte(data, plt + 1) == 47 then p = find(data, ">", plt, true) + 1; break end
                                    local pgt = find(data, ">", plt, true)
                                    local _, _, ptag = find(data, "^([%w_]+)", plt + 1)
                                    local pname = attr(sub(data, plt, pgt), "name")
                                    if byte(data, pgt - 1) == 47 then
                                        local dec = ptag and XD[ptag]
                                        if dec and pname then local ok, k, v = pcall(dec, "", false); if ok and k then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), k, v end end
                                        p = pgt + 1
                                    else
                                        local text, after, isCdata = readText(data, pgt + 1, ptag or "")
                                        local dec = ptag and XD[ptag]
                                        if dec and pname then local ok, k, v = pcall(dec, text, isCdata); if ok and k then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), k, v end end
                                        p = after
                                    end
                                end
                                pos = p
                            else pos = gt + 1 end
                            if top and top.idx == nil then resolve(top, np) end
                        else pos = gt + 1 end
                    end
                end
            end
            return itemCount
        end

        function S.detectFormat(head)
            if sub(head, 1, 8) == "<roblox!" then return "binary" end
            if find(head, "<roblox", 1, true) then return "xml" end
            return nil
        end
    end

    do
        local function setter(i, n, v) i[n] = v end
        S.X = S.X or {}
        function S.fn(name)
            local f = S.X[name]
            if type(f) == "function" then return f end
            return _G[name]
        end
        function S.store()
            local host = (type(ENV) == "table" and ENV) or _G
            local ok, cur = pcall(rawget, host, "ScriptStore")
            if ok and type(cur) == "table" then return cur end
            local t = setmetatable({}, {__mode = "k"})
            pcall(rawset, host, "ScriptStore", t)
            return t
        end
        function S.newCtx(opts)
            return {
                opts = opts or {}, fail = {}, failList = {},
                stats = {created = 0, scripts = 0, bytecode = 0, xmlLeak = 0, attached = 0},
                refI = {}, refN = {}, refK = {}, nref = 0,
            }
        end
        function S.noteFail(ctx, className, name, err)
            ctx.failList[#ctx.failList + 1] = className .. "." .. name .. ": " .. tostring(err)
        end
        function S.writeSource(ctx, inst, src)
            if type(src) ~= "string" then return end
            if isXmlLike(src) then
                ctx.stats.xmlLeak = ctx.stats.xmlLeak + 1
                S.noteFail(ctx, inst.ClassName, "Source", "terdeteksi XML mentah (dilewati)")
                return
            end
            if isBytecodeLike(src) then
                ctx.stats.bytecode = ctx.stats.bytecode + 1
                S.store()[inst] = "-- [BYTECODE TERKOMPILASI: tidak bisa didecompile ke Lua mentah]"
                return
            end
            S.store()[inst] = src
            ctx.stats.scripts = ctx.stats.scripts + 1
            pcall(setter, inst, "Source", src)
        end
    end

    do
        local clock, sub, format, concat = os.clock, string.sub, string.format, table.concat
        local CANCEL = {}; S.CANCEL = CANCEL
        local sess = nil
        function S.pace(force)
            local s = sess; if not s then return end
            if force or clock() - s.sliceStart >= s.budget then
                if s.cancel and s.cancel() then error(CANCEL, 0) end
                if s.report then s.report() end
                task.wait()
                s.sliceStart = clock()
            end
        end
        local function progress(stage, pct, detail) local s = sess; if s then s.stage, s.pct, s.detail = stage, pct, detail end end

        local function applyXmlProps(ctx, inst, pn, pk, pv, np)
            local isScript = inst:IsA("LuaSourceContainer")
            for i = 1, np do
                local name, kind, val = pn[i], pk[i], pv[i]
                if name == "Source" and isScript then
                    if kind == "XmlLeak" then
                        ctx.stats.xmlLeak = ctx.stats.xmlLeak + 1
                        S.noteFail(ctx, inst.ClassName, "Source", "terdeteksi XML mentah (dilewati)")
                    else
                        S.writeSource(ctx, inst, val)
                    end
                elseif name ~= "UniqueId" and name ~= "Capabilities" then
                    pcall(function() inst[name] = val end)
                end
            end
        end

        local function runXml(ctx, data)
            local g = {parent = {}, kids = {}, roots = {}, inst = {}, live = {}}
            local count, dataLen = 0, #data
            S.xmlWalk(data, {
                item = function(class, ref, parentIdx, pn, pk, pv, np, pos)
                    count = count + 1; local idx = count; g.parent[idx] = parentIdx
                    if parentIdx == 0 then g.roots[#g.roots + 1] = idx
                    else local k = g.kids[parentIdx] or {}; g.kids[parentIdx] = k; k[#k + 1] = idx end
                    local svc = pcall(function() return game:GetService(class) end) and (parentIdx == 0)
                    local inst
                    if svc then
                        local ok, s = pcall(game.GetService, game, class)
                        if ok and s then inst = s; g.live[idx] = true end
                    end
                    if not inst then
                        local ok, obj = pcall(Instance.new, class)
                        inst = ok and obj or Instance.new("Folder")
                        ctx.stats.created = ctx.stats.created + 1
                    end
                    g.inst[idx] = inst
                    applyXmlProps(ctx, inst, pn, pk, pv, np)
                    if count % 15 == 0 then progress("BUAT", 5 + 65 * ((pos or 0) / dataLen), class); S.pace() end
                    return idx
                end,
            })
            progress("PASANG", 75, "")
            local attached = 0
            for idx, inst in pairs(g.inst) do
                local pIdx = g.parent[idx]
                if pIdx == 0 and not g.live[idx] then
                    pcall(function() inst.Parent = workspace end); attached = attached + 1
                elseif pIdx > 0 and g.inst[pIdx] and not g.live[idx] then
                    pcall(function() inst.Parent = g.inst[pIdx] end); attached = attached + 1
                end
            end
            ctx.stats.attached = attached
        end

        local function runBinary(ctx, model)
            local g = {inst = {}, live = {}}
            for _, cls in ipairs(model.classList) do
                local cols = S.binColumns(model, cls)
                for i = 0, cls.count - 1 do
                    local idx = cls.refs[i + 1] + 1
                    local ok, obj = pcall(Instance.new, cls.name)
                    local inst = ok and obj or Instance.new("Folder")
                    g.inst[idx] = inst; ctx.stats.created = ctx.stats.created + 1
                    for _, c in ipairs(cols) do
                        local val = c.get(i)
                        if c.name == "Source" and inst:IsA("LuaSourceContainer") then
                            S.writeSource(ctx, inst, val)
                        elseif c.tid == 0x1d and inst:IsA("LuaSourceContainer") then
                            ctx.stats.bytecode = ctx.stats.bytecode + 1
                            S.store()[inst] = "-- [BYTECODE .RBXL: tidak bisa didecompile ke Lua mentah]"
                        else
                            pcall(function() inst[c.name] = val end)
                        end
                    end
                end
            end
            for idx, inst in pairs(g.inst) do
                local pIdx = model.parent[idx]
                if pIdx == 0 then pcall(function() inst.Parent = workspace end)
                elseif pIdx and g.inst[pIdx] then pcall(function() inst.Parent = g.inst[pIdx] end) end
            end
            ctx.stats.attached = ctx.stats.created
        end

        function S.runImport(data, opts)
            opts = opts or {}
            local t0, ctx = clock(), S.newCtx(opts)
            local result = {ok = false, fileName = opts.FileName}
            sess = {budget = opts.Budget or 0.012, cancel = opts.Cancel, sliceStart = clock()}
            sess.report = function() if opts.OnProgress then pcall(opts.OnProgress, sess.stage, sess.pct, sess.detail) end end
            local ok, err = pcall(function()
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
                progress("SELESAI", 100, "")
            end)
            local st = ctx.stats
            result.ok = ok; result.cancelled = (not ok) and err == CANCEL
            if not ok and not result.cancelled then result.err = tostring(err) end
            result.seconds = clock() - t0
            result.created, result.scripts = st.created, st.scripts
            result.bytecode, result.xmlLeak = st.bytecode, st.xmlLeak
            result.attached = st.attached
            result.report = format(
                "File: %s | %s\nStatus: %s (%.1fs)\nDibuat: %d | Lua: %d | Bytecode: %d | XML Leak: %d",
                tostring(result.fileName or "?"), tostring(result.format or "?"),
                result.ok and "SELESAI" or ("GAGAL: " .. tostring(result.err)),
                result.seconds, result.created, result.scripts, result.bytecode, result.xmlLeak
            )
            sess = nil
            return result
        end
    end

    local M = {version = "1.2-guard-rbxl", EXT = {rbxl = true, rbxlx = true}}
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
        local rf = S.X.readfile or readfile; if not rf then return nil, "readfile tidak tersedia" end
        local ok, data = pcall(rf, path)
        return (ok and type(data) == "string") and data or nil, (not ok or type(data) ~= "string") and tostring(data) or nil
    end
    function M.dumpScripts(outPath)
        local wf = S.X.writefile or writefile
        if type(wf) ~= "function" then return false, "writefile tidak tersedia" end
        local store = S.store()
        local chunks, n = {}, 0
        for inst, src in pairs(store) do
            if typeof(inst) == "Instance" and type(src) == "string" then
                n = n + 1
                chunks[#chunks + 1] = "-- [" .. n .. "] " .. inst:GetFullName() .. " (" .. inst.ClassName .. ")\n" .. src .. "\n\n"
            end
        end
        if n == 0 then return false, "ScriptStore kosong" end
        local ok, err = pcall(wf, outPath or "IKYY_Dumped_Scripts.lua", table.concat(chunks))
        return ok, ok and ("Tersimpan (" .. n .. " script)") or tostring(err)
    end
    function M.setEnv(t)
        for k, v in pairs(t or {}) do if type(v) == "function" then S.X[k] = v end end
    end
    return M
end)()

pcall(function()
    RBXLImporter.setEnv({
        listfiles = listfiles, isfolder = isfolder, readfile = readfile, writefile = writefile,
    })
end)

local function buildImporterPanel(importer)
    local Players = game:GetService("Players")
    local CoreGui = game:GetService("CoreGui")
    local parentGui = (pcall(function() return CoreGui.Parent end) and CoreGui) or Players.LocalPlayer:WaitForChild("PlayerGui")
    local old = parentGui:FindFirstChild("IKYY_Importer_Panel")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "IKYY_Importer_Panel"; gui.ResetOnSpawn = false; gui.Parent = parentGui

    local main = Instance.new("Frame", gui)
    main.Size = UDim2.new(0, 400, 0, 340); main.Position = UDim2.new(0.5, -200, 0.5, -170)
    main.BackgroundColor3 = Color3.fromRGB(15, 15, 18); main.Active = true; main.Draggable = true
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)

    local body = Instance.new("Frame", main)
    body.Size = UDim2.new(1, -20, 1, -54); body.Position = UDim2.new(0, 10, 0, 48); body.BackgroundTransparency = 1

    local searchBox = Instance.new("TextBox", body)
    searchBox.Size = UDim2.new(1, -86, 0, 32); searchBox.BackgroundColor3 = Color3.fromRGB(26, 26, 33)
    searchBox.PlaceholderText = "Cari file (.rbxl / .rbxlx)..."; searchBox.TextColor3 = Color3.new(1, 1, 1)
    Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 8)

    local scanBtn = Instance.new("TextButton", body)
    scanBtn.Size = UDim2.new(0, 78, 0, 32); scanBtn.Position = UDim2.new(1, -78, 0, 0)
    scanBtn.BackgroundColor3 = Color3.fromRGB(68, 96, 255); scanBtn.Text = "SCAN"; scanBtn.TextColor3 = Color3.new(1, 1, 1)
    Instance.new("UICorner", scanBtn).CornerRadius = UDim.new(0, 8)

    local listFrame = Instance.new("ScrollingFrame", body)
    listFrame.Size = UDim2.new(1, 0, 0, 130); listFrame.Position = UDim2.new(0, 0, 0, 40)
    listFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 26); listFrame.ScrollBarThickness = 4
    Instance.new("UICorner", listFrame).CornerRadius = UDim.new(0, 8)
    local layout = Instance.new("UIListLayout", listFrame); layout.Padding = UDim.new(0, 4)

    local barBg = Instance.new("Frame", body)
    barBg.Size = UDim2.new(1, 0, 0, 10); barBg.Position = UDim2.new(0, 0, 0, 178)
    barBg.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)
    local barFill = Instance.new("Frame", barBg)
    barFill.Size = UDim2.new(0, 0, 1, 0); barFill.BackgroundColor3 = Color3.fromRGB(80, 210, 140)
    Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

    local statusLbl = Instance.new("TextLabel", body)
    statusLbl.Size = UDim2.new(1, 0, 0, 56); statusLbl.Position = UDim2.new(0, 0, 0, 194)
    statusLbl.BackgroundTransparency = 1; statusLbl.Text = "Siap. Tekan SCAN untuk mencari file .rbxl/.rbxlx."
    statusLbl.TextColor3 = Color3.fromRGB(190, 195, 215); statusLbl.TextWrapped = true
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left; statusLbl.TextYAlignment = Enum.TextYAlignment.Top

    local importBtn = Instance.new("TextButton", body)
    importBtn.Size = UDim2.new(0.48, -4, 0, 30); importBtn.Position = UDim2.new(0, 0, 1, -30)
    importBtn.BackgroundColor3 = Color3.fromRGB(38, 165, 105); importBtn.Text = "IMPORT"; importBtn.TextColor3 = Color3.new(1, 1, 1)
    Instance.new("UICorner", importBtn).CornerRadius = UDim.new(0, 8)

    local dumpBtn = Instance.new("TextButton", body)
    dumpBtn.Size = UDim2.new(0.28, -4, 0, 30); dumpBtn.Position = UDim2.new(0.48, 2, 1, -30)
    dumpBtn.BackgroundColor3 = Color3.fromRGB(90, 120, 255); dumpBtn.Text = "DUMP LUA"; dumpBtn.TextColor3 = Color3.new(1, 1, 1)
    Instance.new("UICorner", dumpBtn).CornerRadius = UDim.new(0, 8)

    local cancelBtn = Instance.new("TextButton", body)
    cancelBtn.Size = UDim2.new(0.24, -2, 0, 30); cancelBtn.Position = UDim2.new(0.76, 2, 1, -30)
    cancelBtn.BackgroundColor3 = Color3.fromRGB(160, 45, 65); cancelBtn.Text = "CLOSE"; cancelBtn.TextColor3 = Color3.new(1, 1, 1)
    Instance.new("UICorner", cancelBtn).CornerRadius = UDim.new(0, 8)

    local allFiles, selectedFile, busy, cancelled = {}, nil, false, false

    local function renderList()
        for _, ch in ipairs(listFrame:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
        local q = string.lower(searchBox.Text or ""); local count = 0
        for _, f in ipairs(allFiles) do
            if q == "" or string.find(string.lower(f.name), q, 1, true) then
                count = count + 1
                local row = Instance.new("TextButton", listFrame)
                row.Size = UDim2.new(1, -8, 0, 28)
                row.BackgroundColor3 = (selectedFile == f) and Color3.fromRGB(58, 82, 190) or Color3.fromRGB(30, 30, 38)
                row.Text = string.format("[%s] %s", string.upper(f.ext), f.name)
                row.TextColor3 = Color3.new(1, 1, 1); row.TextXAlignment = Enum.TextXAlignment.Left
                Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
                row.MouseButton1Click:Connect(function() selectedFile = f; statusLbl.Text = "Terpilih: " .. f.path; renderList() end)
            end
        end
        listFrame.CanvasSize = UDim2.new(0, 0, 0, count * 32)
    end

    scanBtn.MouseButton1Click:Connect(function()
        if busy then return end
        allFiles = importer.scanFiles({"ZADataStorage/Copy Map", "Delta/Workspace", "workspace"}, 2, importer.EXT)
        selectedFile = allFiles[1]; renderList()
        statusLbl.Text = "Ditemukan " .. tostring(#allFiles) .. " file."
    end)
    searchBox:GetPropertyChangedSignal("Text"):Connect(renderList)
    cancelBtn.MouseButton1Click:Connect(function() cancelled = true; gui:Destroy() end)
    dumpBtn.MouseButton1Click:Connect(function()
        local ok, msg = importer.dumpScripts("IKYY_Dumped_Scripts.lua")
        statusLbl.Text = (ok and "Dump OK: " or "Dump gagal: ") .. tostring(msg)
    end)
    importBtn.MouseButton1Click:Connect(function()
        if busy or not selectedFile then statusLbl.Text = "Pilih file dulu."; return end
        busy = true; cancelled = false
        task.spawn(function()
            local data, err = importer.readFile(selectedFile.path)
            if not data then statusLbl.Text = "Gagal baca: " .. tostring(err); busy = false; return end
            local res = importer.import(data, {
                FileName = selectedFile.name,
                Cancel = function() return cancelled end,
                OnProgress = function(stage, pct, detail)
                    barFill.Size = UDim2.new(math.clamp((pct or 0) / 100, 0, 1), 0, 1, 0)
                    statusLbl.Text = string.format("[%s] %.0f%% %s", tostring(stage), tonumber(pct) or 0, tostring(detail or ""))
                end,
            })
            barFill.Size = UDim2.new(res.ok and 1 or 0, 0, 1, 0)
            statusLbl.Text = res.report; busy = false
        end)
    end)
end

ENV.RBXLImporter = RBXLImporter
buildImporterPanel(RBXLImporter)
return RBXLImporter
