-- RBXLImporter Standalone (by ikyyXD / @sptzyy)
-- Hanya fitur Import .rbxl / .rbxlx (tanpa Firebase, tanpa export, tanpa SourceBridge)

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
            unsupported = "Client Roblox ini tidak mendukung library buffer/bit32 (update Roblox).",
            analyze = function() return {err = "buffer tidak tersedia"} end,
            import = function() return {ok = false, err = "buffer tidak tersedia"} end,
            scanFiles = function() return {} end,
            readFile = function() return nil end,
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
                    local v, ofv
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
            if dp ~= dLen and not (stopAt and dp >= stopAt) then
                error("ZSTD: ukuran hasil tidak cocok (" .. dp .. " dari " .. dLen .. ")", 0)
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
                if p + 4 > pEnd then error("PROP String terpotong", 0) end
                local len = readu32(cb, p)
                if p + 4 + len > pEnd then error("PROP String terpotong", 0) end
                offs[i] = p + 4; lens[i] = len; p = p + 4 + len
            end
            return function(i) return readstring(cb, offs[i + 1], lens[i + 1]) end
        end
        G[0x02] = function(cb, p0) return function(i) return readu8(cb, p0 + i) ~= 0 end end
        G[0x03] = function(cb, p0, pEnd, n) return function(i) return rint(cb, p0, n, i) end end
        G[0x04] = function(cb, p0, pEnd, n) return function(i) return rfloat(cb, p0, n, i) end end
        G[0x05] = function(cb, p0) return function(i) return readf64(cb, p0 + 8 * i) end end
        G[0x06] = function(cb, p0, pEnd, n)
            return function(i) return UDim.new(rfloat(cb, p0, n, i), rint(cb, p0 + 4 * n, n, i)) end
        end
        G[0x07] = function(cb, p0, pEnd, n)
            return function(i)
                return UDim2.new(rfloat(cb, p0, n, i), rint(cb, p0 + 8 * n, n, i),
                    rfloat(cb, p0 + 4 * n, n, i), rint(cb, p0 + 12 * n, n, i))
            end
        end
        G[0x08] = function(cb, p0)
            return function(i)
                local b = p0 + 24 * i
                return Ray.new(Vector3.new(readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8)),
                    Vector3.new(readf32(cb, b + 12), readf32(cb, b + 16), readf32(cb, b + 20)))
            end
        end
        G[0x09] = function(cb, p0)
            return function(i)
                local v = readu8(cb, p0 + i)
                local list = {}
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
                local v = readu8(cb, p0 + i)
                local list = {}
                if band(v, 1) ~= 0 then list[#list + 1] = Enum.Axis.X end
                if band(v, 2) ~= 0 then list[#list + 1] = Enum.Axis.Y end
                if band(v, 4) ~= 0 then list[#list + 1] = Enum.Axis.Z end
                return Axes.new(table.unpack(list))
            end
        end
        G[0x0b] = function(cb, p0, pEnd, n)
            return function(i)
                local num = be32(cb, p0, n, i)
                local ok, bc = pcall(BrickColor.new, num)
                return ok and bc or BrickColor.new(194)
            end
        end
        G[0x0c] = function(cb, p0, pEnd, n)
            return function(i) return Color3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end
        end
        G[0x0d] = function(cb, p0, pEnd, n)
            return function(i) return Vector2.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i)) end
        end
        G[0x0e] = function(cb, p0, pEnd, n)
            return function(i) return Vector3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end
        end

        local function cframeColumn(cb, p0, n)
            local ids, rots = {}, {}
            local p = p0
            for i = 1, n do
                local id = readu8(cb, p); p = p + 1
                ids[i] = id
                if id == 0 then rots[i] = p; p = p + 36 end
            end
            local pos = p
            local function get(i)
                local x, y, z = rfloat(cb, pos, n, i), rfloat(cb, pos + 4 * n, n, i), rfloat(cb, pos + 8 * n, n, i)
                local id = ids[i + 1]
                if id == 0 then
                    local r = rots[i + 1]
                    return CFrame.new(x, y, z,
                        readf32(cb, r), readf32(cb, r + 4), readf32(cb, r + 8),
                        readf32(cb, r + 12), readf32(cb, r + 16), readf32(cb, r + 20),
                        readf32(cb, r + 24), readf32(cb, r + 28), readf32(cb, r + 32))
                end
                local m = CF_IDS[id]
                if id == 2 or not m then return CFrame.new(x, y, z) end
                return CFrame.new(x, y, z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9])
            end
            return get, pos + 12 * n
        end

        G[0x10] = function(cb, p0, pEnd, n) return cframeColumn(cb, p0, n) end
        G[0x12] = function(cb, p0, pEnd, n) return function(i) return be32(cb, p0, n, i) end end
        G[0x13] = function(cb, p0, pEnd, n)
            local arr, acc = {}, 0
            for i = 0, n - 1 do acc = acc + rint(cb, p0, n, i); arr[i + 1] = acc end
            return function(i) return arr[i + 1] end
        end
        G[0x14] = function(cb, p0)
            return function(i)
                local b = p0 + 6 * i
                return Vector3int16.new(readi16(cb, b), readi16(cb, b + 2), readi16(cb, b + 4))
            end
        end
        G[0x15] = function(cb, p0, pEnd, n)
            local offs, cnts = {}, {}
            local p = p0
            for i = 1, n do
                local c = readu32(cb, p); offs[i] = p + 4; cnts[i] = c; p = p + 4 + c * 12
            end
            return function(i)
                local b, c = offs[i + 1], cnts[i + 1]
                local kps = {}
                for k = 0, c - 1 do
                    local q = b + k * 12
                    kps[k + 1] = NumberSequenceKeypoint.new(readf32(cb, q), readf32(cb, q + 4), readf32(cb, q + 8))
                end
                local ok, ns = pcall(NumberSequence.new, kps)
                return ok and ns or NumberSequence.new(0)
            end
        end
        G[0x16] = function(cb, p0, pEnd, n)
            local offs, cnts = {}, {}
            local p = p0
            for i = 1, n do
                local c = readu32(cb, p); offs[i] = p + 4; cnts[i] = c; p = p + 4 + c * 20
            end
            return function(i)
                local b, c = offs[i + 1], cnts[i + 1]
                local kps = {}
                for k = 0, c - 1 do
                    local q = b + k * 20
                    kps[k + 1] = ColorSequenceKeypoint.new(readf32(cb, q), Color3.new(readf32(cb, q + 4), readf32(cb, q + 8), readf32(cb, q + 12)))
                end
                local ok, cs = pcall(ColorSequence.new, kps)
                return ok and cs or ColorSequence.new(Color3.new(1, 1, 1))
            end
        end
        G[0x17] = function(cb, p0)
            return function(i)
                local a, b = readf32(cb, p0 + 8 * i), readf32(cb, p0 + 8 * i + 4)
                local ok, nr = pcall(NumberRange.new, a, b)
                return ok and nr or NumberRange.new(0, 0)
            end
        end
        G[0x18] = function(cb, p0, pEnd, n)
            return function(i)
                return Rect.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 12 * n, n, i))
            end
        end
        G[0x19] = function(cb, p0, pEnd, n)
            local offs, flags = {}, {}
            local p = p0
            for i = 1, n do
                local f = readu8(cb, p); flags[i] = f; offs[i] = p + 1; p = p + 1
                if band(f, 1) ~= 0 then p = p + 20; if band(f, 2) ~= 0 then p = p + 4 end end
            end
            return function(i)
                local f = flags[i + 1]
                if band(f, 1) == 0 then return S.NIL end
                local b = offs[i + 1]
                local ok, pp
                if band(f, 2) ~= 0 then
                    ok, pp = pcall(PhysicalProperties.new, readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8), readf32(cb, b + 12), readf32(cb, b + 16), readf32(cb, b + 20))
                end
                if not ok then
                    ok, pp = pcall(PhysicalProperties.new, readf32(cb, b), readf32(cb, b + 4), readf32(cb, b + 8), readf32(cb, b + 12), readf32(cb, b + 16))
                end
                return ok and pp or S.NIL
            end
        end
        G[0x1a] = function(cb, p0, pEnd, n)
            return function(i) return Color3.fromRGB(readu8(cb, p0 + i), readu8(cb, p0 + n + i), readu8(cb, p0 + 2 * n + i)) end
        end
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
            local f = fontCache[key]
            if f then return f end
            local w, st
            for _, it in ipairs(Enum.FontWeight:GetEnumItems()) do if it.Value == weight then w = it break end end
            for _, it in ipairs(Enum.FontStyle:GetEnumItems()) do if it.Value == style then st = it break end end
            local ok, fnt = pcall(Font.new, family, w or Enum.FontWeight.Regular, st or Enum.FontStyle.Normal)
            if not ok then fnt = Font.new("rbxasset://fonts/families/SourceSansPro.json") end
            fontCache[key] = fnt
            return fnt
        end
        S.makeFont = makeFont

        G[0x20] = function(cb, p0, pEnd, n)
            local fam, wt, st = {}, {}, {}
            local p = p0
            for i = 1, n do
                local l = readu32(cb, p); fam[i] = readstring(cb, p + 4, l); p = p + 4 + l
                wt[i] = readu16(cb, p); st[i] = readu8(cb, p + 2); p = p + 3
                local l2 = readu32(cb, p); p = p + 4 + l2
            end
            return function(i) return makeFont(fam[i + 1], wt[i + 1], st[i + 1]) end
        end
        G[0x22] = function(cb, p0, pEnd, n)
            local p = p0 + 4 * n
            local uriCount = readu32(cb, p); p = p + 4
            local uris = {}
            for k = 1, uriCount do
                local l = readu32(cb, p); uris[k] = readstring(cb, p + 4, l); p = p + 4 + l
            end
            local map, c = {}, 0
            local types, c1, c2 = {}, 0, 0
            for i = 0, n - 1 do
                local t = be32(cb, p0, n, i); types[i] = t
                if t == 1 then c1 = c1 + 1 elseif t == 2 then c2 = c2 + 1 end
            end
            local uriCode = (c1 ~= uriCount and c2 == uriCount and uriCount > 0) and 2 or 1
            S.contentCode = uriCode
            for i = 0, n - 1 do
                if types[i] == uriCode then c = c + 1; map[i + 1] = uris[c] end
            end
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
            local bin = {
                fb = fb, flen = flen,
                version = readu16(fb, 14), classCount = readi32(fb, 16), instCount = readi32(fb, 20),
                chunks = {}, compression = "TANPA",
            }
            local pos = 32
            local chunks = bin.chunks
            while pos + 16 <= flen do
                local name = readstring(fb, pos, 4)
                local zpos = string.find(name, "\0", 1, true)
                if zpos then name = string.sub(name, 1, zpos - 1) end
                local comp = readu32(fb, pos + 4)
                local unc = readu32(fb, pos + 8)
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
            for i = 0, n - 1 do
                acc = acc + rint(buf, p, n, i); arr[i + 1] = acc
                if i % 20000 == 19999 then S.pace() end
            end
            return arr
        end

        function S.binLoad(bin)
            local model = {
                kind = "binary", bin = bin, classes = {}, classList = {}, props = {},
                parent = {}, kids = {}, roots = {}, nodeClass = {}, sstr = {}, meta = {}, count = 0,
            }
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
                    model.classes[cid] = cls; model.classList[#model.classList + 1] = cls; model.count = model.count + count
                    for i = 1, count do model.nodeClass[refs[i] + 1] = cls end
                    S.pace()
                elseif nm == "PRNT" then
                    prnt = ch
                elseif nm == "SSTR" then
                    local b, o = S.binChunk(bin, ch)
                    local p = o + 4
                    local count = readu32(b, p); p = p + 4
                    local arr, hashes = {}, {}
                    for i = 1, count do
                        hashes[i] = readstring(b, p, 16); p = p + 16
                        local sl = readu32(b, p); arr[i] = readstring(b, p + 4, sl); p = p + 4 + sl
                    end
                    model.sstr = arr; model.sstrHash = hashes
                elseif nm == "META" then
                    local b, o = S.binChunk(bin, ch)
                    local p = o
                    local count = readu32(b, p); p = p + 4
                    for _ = 1, count do
                        local kl = readu32(b, p); local k = readstring(b, p + 4, kl); p = p + 4 + kl
                        local vl = readu32(b, p); local v = readstring(b, p + 4, vl); p = p + 4 + vl
                        model.meta[k] = v
                    end
                end
            end
            for _, ch in ipairs(bin.chunks) do
                if ch.name == "PROP" then
                    local want = ch.unc < 400 and ch.unc or 400
                    local b, o = S.binPrefix(bin, ch, want)
                    local cid = readu32(b, o)
                    local nlen = readu32(b, o + 4)
                    local pname = readstring(b, o + 8, nlen)
                    local tid = readu8(b, o + 8 + nlen)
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
                    local c = childRefs[i] + 1
                    local pr = parentRefs[i]
                    if pr < 0 then
                        parent[c] = 0; roots[#roots + 1] = c
                    else
                        pr = pr + 1; parent[c] = pr
                        local k = kids[pr]; if not k then k = {}; kids[pr] = k end
                        k[#k + 1] = c
                    end
                    if i % 20000 == 0 then S.pace() end
                end
            end
            return model
        end

        function S.binColumns(model, cls)
            local cols = {}
            local bin = model.bin
            for _, pr in ipairs(cls.props) do
                local gf = G[pr.tid]
                if gf then
                    local b, o, l = S.binChunk(bin, pr.chunk)
                    local ok, getter = pcall(gf, b, o + pr.head, o + l, cls.count, model)
                    if ok and getter then
                        cols[#cols + 1] = {name = pr.name, tid = pr.tid, get = getter, cb = b, p0 = o + pr.head, pEnd = o + l, n = cls.count}
                    else
                        cols[#cols + 1] = {name = pr.name, tid = pr.tid, bad = tostring(getter)}
                    end
                else
                    cols[#cols + 1] = {name = pr.name, tid = pr.tid, unsupported = true}
                end
            end
            return cols
        end

        S.binTypeNames = {
            [0x01] = "String", [0x02] = "Bool", [0x03] = "Int32", [0x04] = "Float32", [0x05] = "Float64",
            [0x06] = "UDim", [0x07] = "UDim2", [0x08] = "Ray", [0x09] = "Faces", [0x0a] = "Axes",
            [0x0b] = "BrickColor", [0x0c] = "Color3", [0x0d] = "Vector2", [0x0e] = "Vector3", [0x10] = "CFrame",
            [0x12] = "Enum", [0x13] = "Referent", [0x14] = "Vector3int16", [0x15] = "NumberSequence",
            [0x16] = "ColorSequence", [0x17] = "NumberRange", [0x18] = "Rect", [0x19] = "PhysicalProperties",
            [0x1a] = "Color3uint8", [0x1b] = "Int64", [0x1c] = "SharedString", [0x1d] = "Bytecode",
            [0x1e] = "OptionalCoordinateFrame", [0x1f] = "UniqueId", [0x20] = "Font", [0x22] = "Content",
        }
    end

    do
        local readu8, readu32, readstring, writeu8 = buffer.readu8, buffer.readu32, buffer.readstring, buffer.writeu8
        local band, rshift = bit32.band, bit32.rshift
        local concat, pack, rep, char = table.concat, string.pack, string.rep, string.char
        local ARR = {
            [0x02] = {1}, [0x09] = {1}, [0x0a] = {1}, [0x1a] = {1, 1, 1},
            [0x03] = {4}, [0x04] = {4}, [0x12] = {4}, [0x0b] = {4},
            [0x06] = {4, 4}, [0x07] = {4, 4, 4, 4}, [0x0d] = {4, 4}, [0x0e] = {4, 4, 4},
            [0x0c] = {4, 4, 4}, [0x18] = {4, 4, 4, 4}, [0x1b] = {8},
        }
        local SEQ = {[0x05] = 8, [0x08] = 24, [0x14] = 6, [0x17] = 8}

        local function sliceArrays(cb, p0, n, widths, sel)
            local m = #sel
            local total = 0
            for _, w in ipairs(widths) do total = total + w * m end
            local ob = buffer.create(total > 0 and total or 1)
            local op, base = 0, p0
            for _, w in ipairs(widths) do
                for k = 0, w - 1 do
                    local rowBase = base + k * n
                    for j = 1, m do
                        writeu8(ob, op, readu8(cb, rowBase + sel[j])); op = op + 1
                    end
                end
                base = base + w * n
            end
            return buffer.tostring(ob)
        end

        local function recSlicer(cb, offs, lens)
            return function(sel)
                local parts = {}
                for j = 1, #sel do
                    local i = sel[j] + 1
                    parts[j] = readstring(cb, offs[i], lens[i])
                end
                return concat(parts)
            end
        end

        local function cframeParts(cb, p0, n)
            local offs, lens = {}, {}
            local p = p0
            for i = 1, n do
                local id = readu8(cb, p); offs[i] = p
                if id == 0 then lens[i] = 37; p = p + 37 else lens[i] = 1; p = p + 1 end
            end
            return offs, lens, p
        end

        function S.makeSlicer(c)
            local tid, cb, p0, n = c.tid, c.cb, c.p0, c.n
            if not cb then return nil end
            local widths = ARR[tid]
            if widths then return function(sel) return sliceArrays(cb, p0, n, widths, sel) end end
            local sw = SEQ[tid]
            if sw then
                return function(sel)
                    local parts = {}
                    for j = 1, #sel do parts[j] = readstring(cb, p0 + sw * sel[j], sw) end
                    return concat(parts)
                end
            end
            if tid == 0x01 then
                local offs, lens, p = {}, {}, p0
                for i = 1, n do local len = readu32(cb, p); offs[i] = p; lens[i] = 4 + len; p = p + 4 + len end
                return recSlicer(cb, offs, lens)
            elseif tid == 0x15 or tid == 0x16 then
                local rw = (tid == 0x15) and 12 or 20
                local offs, lens, p = {}, {}, p0
                for i = 1, n do local cnt = readu32(cb, p); offs[i] = p; lens[i] = 4 + cnt * rw; p = p + 4 + cnt * rw end
                return recSlicer(cb, offs, lens)
            elseif tid == 0x19 then
                local offs, lens, p = {}, {}, p0
                for i = 1, n do
                    local f = readu8(cb, p); local len = 1
                    if band(f, 1) ~= 0 then len = len + 20; if band(f, 2) ~= 0 then len = len + 4 end end
                    offs[i] = p; lens[i] = len; p = p + len
                end
                return recSlicer(cb, offs, lens)
            elseif tid == 0x20 then
                local offs, lens, p = {}, {}, p0
                for i = 1, n do
                    local start = p; local l = readu32(cb, p); p = p + 4 + l + 3
                    local l2 = readu32(cb, p); p = p + 4 + l2; offs[i] = start; lens[i] = p - start
                end
                return recSlicer(cb, offs, lens)
            elseif tid == 0x10 then
                local offs, lens, pos = cframeParts(cb, p0, n)
                return function(sel)
                    local parts = {}
                    for j = 1, #sel do local i = sel[j] + 1; parts[j] = readstring(cb, offs[i], lens[i]) end
                    parts[#parts + 1] = sliceArrays(cb, pos, n, {4, 4, 4}, sel)
                    return concat(parts)
                end
            elseif tid == 0x1e then
                if readu8(cb, p0) ~= 0x10 then return nil end
                local offs, lens, pos = cframeParts(cb, p0 + 1, n)
                local flagBase = pos + 12 * n + 1
                if readu8(cb, flagBase - 1) ~= 0x02 then return nil end
                return function(sel)
                    local parts = {"\16"}
                    for j = 1, #sel do local i = sel[j] + 1; parts[#parts + 1] = readstring(cb, offs[i], lens[i]) end
                    parts[#parts + 1] = sliceArrays(cb, pos, n, {4, 4, 4}, sel)
                    parts[#parts + 1] = "\2"
                    for j = 1, #sel do parts[#parts + 1] = char(readu8(cb, flagBase + sel[j])) end
                    return concat(parts)
                end
            elseif tid == 0x1c then
                return function(sel, remap)
                    if not remap then return nil end
                    local m = #sel
                    local ob = buffer.create(m * 4 > 0 and m * 4 or 1)
                    for j = 1, m do
                        local i = sel[j]
                        local v = ((readu8(cb, p0 + i) * 256 + readu8(cb, p0 + n + i)) * 256 + readu8(cb, p0 + 2 * n + i)) * 256 + readu8(cb, p0 + 3 * n + i)
                        local nv = remap(v)
                        writeu8(ob, j - 1, rshift(nv, 24))
                        writeu8(ob, m + j - 1, band(rshift(nv, 16), 255))
                        writeu8(ob, 2 * m + j - 1, band(rshift(nv, 8), 255))
                        writeu8(ob, 3 * m + j - 1, band(nv, 255))
                    end
                    return buffer.tostring(ob)
                end
            end
            if tid == 0x22 then
                local okS, fn = pcall(function()
                    local blen = buffer.len(cb)
                    local q = p0 + 4 * n
                    if q + 4 > blen then return nil end
                    local uriCount = readu32(cb, q); q = q + 4
                    local uOff, uLen = {}, {}
                    for k = 1, uriCount do
                        if q + 4 > blen then return nil end
                        local l = readu32(cb, q); uOff[k] = q; uLen[k] = 4 + l; q = q + 4 + l
                    end
                    if q > blen then return nil end
                    local uIdx, c2 = {}, 0
                    local tArr, n1, n2 = {}, 0, 0
                    for i = 0, n - 1 do
                        local t = ((readu8(cb, p0 + i) * 256 + readu8(cb, p0 + n + i)) * 256 + readu8(cb, p0 + 2 * n + i)) * 256 + readu8(cb, p0 + 3 * n + i)
                        tArr[i] = t
                        if t == 1 then n1 = n1 + 1 elseif t == 2 then n2 = n2 + 1 end
                    end
                    local uriCode = (n1 ~= uriCount and n2 == uriCount and uriCount > 0) and 2 or 1
                    local uriByte = char(uriCode)
                    for i = 0, n - 1 do
                        if tArr[i] == uriCode and c2 < uriCount then c2 = c2 + 1; uIdx[i] = c2 else uIdx[i] = 0 end
                    end
                    return function(sel)
                        local m = #sel
                        local types, recs = {}, {}
                        for j = 1, m do
                            local u = uIdx[sel[j]]
                            if u and u > 0 then types[j] = uriByte; recs[#recs + 1] = readstring(cb, uOff[u], uLen[u]) else types[j] = "\0" end
                        end
                        return rep("\0", 3 * m) .. concat(types) .. pack("<I4", #recs) .. concat(recs) .. "\0\0\0\0\0\0\0\0"
                    end
                end)
                if okS and fn then return fn end
            end
            return nil
        end

        local function u32(x) return pack("<I4", x) end
        local function lstr(s) return u32(#s) .. s end
        local function chunk(name, data) return name .. rep("\0", 4 - #name) .. u32(0) .. u32(#data) .. u32(0) .. data end
        local function seqRefs(m) return m == 1 and rep("\0", 4) or (rep("\0", 3 * m) .. "\0" .. rep("\2", m - 1)) end
        local function nullRefs(m) return rep("\0", 3 * m) .. "\1" .. rep("\0", m - 1) end

        function S.buildMini(className, m, columns, sstr)
            local out = {"<roblox!\137\255\r\n\26\n" .. pack("<I2i4i4", 0, 1, m) .. rep("\0", 8)}
            if sstr and #sstr > 0 then
                local parts = {u32(0), u32(#sstr)}
                for _, e in ipairs(sstr) do parts[#parts + 1] = e.hash or rep("\0", 16); parts[#parts + 1] = lstr(e.str) end
                out[#out + 1] = chunk("SSTR", concat(parts))
            end
            out[#out + 1] = chunk("INST", u32(0) .. lstr(className) .. "\0" .. u32(m) .. seqRefs(m))
            for _, c in ipairs(columns) do out[#out + 1] = chunk("PROP", u32(0) .. lstr(c.name) .. char(c.tid) .. c.bytes) end
            out[#out + 1] = chunk("PRNT", "\0" .. u32(m) .. seqRefs(m) .. nullRefs(m))
            out[#out + 1] = chunk("END", "</roblox>")
            return concat(out)
        end

        local tmpCounter = 0
        function S.nativeLoad(ctx, str, ext)
            local opts = ctx.opts
            ext = ext or "rbxm"
            if not ctx.tier1Dead then
                local ok, res = pcall(function()
                    return game:GetService("SerializationService"):DeserializeInstancesAsync(buffer.fromstring(str))
                end)
                if ok and type(res) == "table" and #res > 0 then
                    ctx.nativeTier = ctx.nativeTier or "SerializationService"
                    return res
                end
                if not ctx.nativeTier then ctx.tier1Dead = true end
            end
            local wf = S.fn("writefile")
            local gca = S.fn("getcustomasset") or S.fn("getsynasset")
            if not (wf and gca) then return nil, "writefile/getcustomasset tidak tersedia" end
            tmpCounter = tmpCounter + 1
            local dir = opts.TempDir or "ZADataStorage/RBXM"
            local path = dir .. "/_native_" .. tostring(os.time()) .. "_" .. tostring(tmpCounter) .. "." .. ext
            if not pcall(wf, path, str) then return nil, "writefile gagal" end
            local result
            local oku, url = pcall(gca, path)
            if oku and url then
                local okg, objs = pcall(function() return game:GetObjects(url) end)
                if okg and type(objs) == "table" and #objs > 0 then result = objs end
            end
            if not result then
                local okg2, objs2 = pcall(function() return game:GetObjects("rbxasset://" .. path) end)
                if okg2 and type(objs2) == "table" and #objs2 > 0 then result = objs2 end
            end
            local df = S.fn("delfile")
            if df then pcall(df, path) end
            if result then ctx.nativeTier = ctx.nativeTier or "GetObjects"; return result end
            return nil, "engine menolak mini-rbxm"
        end
    end

    do
        local find, sub, byte, gsub, match, gmatch = string.find, string.sub, string.byte, string.gsub, string.match, string.gmatch
        local char, concat = string.char, table.concat
        local band, rshift = bit32.band, bit32.rshift
        local floor = math.floor
        local B64 = {}
        do
            local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
            for i = 1, #alphabet do B64[byte(alphabet, i)] = i - 1 end
        end

        function S.base64decode(s)
            if find(s, "%s") then s = gsub(s, "%s+", "") end
            local n = #s
            if n == 0 then return "" end
            local out, oi = {}, 0
            local i = 1
            while i + 3 <= n do
                local a, b, c, d = byte(s, i, i + 3)
                local va, vb, vc, vd = B64[a], B64[b], B64[c], B64[d]
                if not (va and vb) then error("base64 tidak valid", 0) end
                if c == 61 then oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16))
                elseif d == 61 then
                    if not vc then error("base64 tidak valid", 0) end
                    oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16), (vb % 16) * 16 + floor(vc / 4))
                else
                    if not (vc and vd) then error("base64 tidak valid", 0) end
                    oi = oi + 1; out[oi] = char(va * 4 + floor(vb / 16), (vb % 16) * 16 + floor(vc / 4), (vc % 4) * 64 + vd)
                end
                i = i + 4
                if oi >= 4096 then out = {concat(out)}; oi = 1 end
            end
            return concat(out)
        end

        local ENT = {amp = "&", lt = "<", gt = ">", quot = '"', apos = "'"}
        local function utf8char(cp)
            if cp < 128 then return char(cp) end
            if utf8 and utf8.char then local ok, ch = pcall(utf8.char, cp); if ok then return ch end end
            return "?"
        end
        local function unescape(s)
            if not find(s, "&", 1, true) then return s end
            s = gsub(s, "&#[xX](%x+);", function(h) return utf8char(tonumber(h, 16)) end)
            s = gsub(s, "&#(%d+);", function(d) return utf8char(tonumber(d)) end)
            s = gsub(s, "&(%a+);", function(n) return ENT[n] or ("&" .. n .. ";") end)
            return s
        end
        S.xmlUnescape = unescape

        local function num(t)
            if t == nil then return 0 end
            local v = tonumber(t)
            if v then return v end
            t = gsub(t, "%s+", "")
            local u = t:upper()
            if u == "INF" or u == "+INF" then return math.huge end
            if u == "-INF" then return -math.huge end
            if u == "NAN" or u == "-NAN" then return 0 / 0 end
            return 0
        end
        local function child(inner, tag) return match(inner, "<" .. tag .. ">([^<]*)</" .. tag .. ">") end
        local function childNum(inner, tag) return num(child(inner, tag)) end
        local function parseCF(inner)
            return CFrame.new(childNum(inner, "X"), childNum(inner, "Y"), childNum(inner, "Z"),
                childNum(inner, "R00"), childNum(inner, "R01"), childNum(inner, "R02"),
                childNum(inner, "R10"), childNum(inner, "R11"), childNum(inner, "R12"),
                childNum(inner, "R20"), childNum(inner, "R21"), childNum(inner, "R22"))
        end
        local function faceList(v)
            local list = {}
            if band(v, 1) ~= 0 then list[#list + 1] = Enum.NormalId.Front end
            if band(v, 2) ~= 0 then list[#list + 1] = Enum.NormalId.Bottom end
            if band(v, 4) ~= 0 then list[#list + 1] = Enum.NormalId.Left end
            if band(v, 8) ~= 0 then list[#list + 1] = Enum.NormalId.Back end
            if band(v, 16) ~= 0 then list[#list + 1] = Enum.NormalId.Top end
            if band(v, 32) ~= 0 then list[#list + 1] = Enum.NormalId.Right end
            return list
        end

        local XD = {
            ["string"] = function(t, cdata) return "String", cdata and t or unescape(t) end,
            ["bool"] = function(t) return "Bool", (match(t, "^%s*(%a+)") == "true") end,
            ["int"] = function(t) return "Int32", floor(num(t)) end,
            ["int64"] = function(t) return "Int64", num(t) end,
            ["float"] = function(t) return "Float32", num(t) end,
            ["double"] = function(t) return "Float64", num(t) end,
            ["token"] = function(t) return "Enum", floor(num(t)) end,
            ["BrickColor"] = function(t) return "BrickColor", floor(num(t)) end,
            ["Ref"] = function(t) return "Referent", (match(t, "^%s*(.-)%s*$")) end,
            ["SharedString"] = function(t) return "SharedString", (match(t, "^%s*(.-)%s*$")) end,
            ["BinaryString"] = function(t) return "String", S.base64decode(t) end,
            ["Vector2"] = function(t) return "Vector2", Vector2.new(childNum(t, "X"), childNum(t, "Y")) end,
            ["Vector3"] = function(t) return "Vector3", Vector3.new(childNum(t, "X"), childNum(t, "Y"), childNum(t, "Z")) end,
            ["Vector3int16"] = function(t) return "Vector3int16", Vector3int16.new(floor(childNum(t, "X")), floor(childNum(t, "Y")), floor(childNum(t, "Z"))) end,
            ["CoordinateFrame"] = function(t) return "CFrame", parseCF(t) end,
            ["UDim"] = function(t) return "UDim", UDim.new(childNum(t, "S"), floor(childNum(t, "O"))) end,
            ["UDim2"] = function(t) return "UDim2", UDim2.new(childNum(t, "XS"), floor(childNum(t, "XO")), childNum(t, "YS"), floor(childNum(t, "YO"))) end,
            ["Faces"] = function(t) return "Faces", Faces.new(table.unpack(faceList(floor(childNum(t, "faces"))))) end,
            ["Axes"] = function(t)
                local v = floor(childNum(t, "axes")); local list = {}
                if band(v, 1) ~= 0 then list[#list + 1] = Enum.Axis.X end
                if band(v, 2) ~= 0 then list[#list + 1] = Enum.Axis.Y end
                if band(v, 4) ~= 0 then list[#list + 1] = Enum.Axis.Z end
                return "Axes", Axes.new(table.unpack(list))
            end,
            ["OptionalCoordinateFrame"] = function(t)
                local inner = match(t, "<CFrame>(.-)</CFrame>")
                return "OptionalCoordinateFrame", inner and parseCF(inner) or S.NIL
            end,
            ["Rect2D"] = function(t)
                local mn, mx = match(t, "<min>(.-)</min>"), match(t, "<max>(.-)</max>")
                if not (mn and mx) then return nil end
                return "Rect", Rect.new(childNum(mn, "X"), childNum(mn, "Y"), childNum(mx, "X"), childNum(mx, "Y"))
            end,
            ["Ray"] = function(t)
                local o, d = match(t, "<origin>(.-)</origin>"), match(t, "<direction>(.-)</direction>")
                if not (o and d) then return nil end
                return "Ray", Ray.new(Vector3.new(childNum(o, "X"), childNum(o, "Y"), childNum(o, "Z")), Vector3.new(childNum(d, "X"), childNum(d, "Y"), childNum(d, "Z")))
            end,
            ["NumberRange"] = function(t)
                local a, b = match(t, "^%s*(%S+)%s+(%S+)"); a, b = num(a), num(b or a)
                local ok, nr = pcall(NumberRange.new, a, b)
                return "NumberRange", ok and nr or NumberRange.new(0, 0)
            end,
            ["NumberSequence"] = function(t)
                local v = {}; for x in gmatch(t, "%S+") do v[#v + 1] = num(x) end
                local kps = {}; for i = 1, #v - 2, 3 do kps[#kps + 1] = NumberSequenceKeypoint.new(v[i], v[i + 1], v[i + 2]) end
                local ok, ns = pcall(NumberSequence.new, kps)
                return "NumberSequence", ok and ns or NumberSequence.new(0)
            end,
            ["ColorSequence"] = function(t)
                local v = {}; for x in gmatch(t, "%S+") do v[#v + 1] = num(x) end
                local kps = {}; for i = 1, #v - 4, 5 do kps[#kps + 1] = ColorSequenceKeypoint.new(v[i], Color3.new(v[i + 1], v[i + 2], v[i + 3])) end
                local ok, cs = pcall(ColorSequence.new, kps)
                return "ColorSequence", ok and cs or ColorSequence.new(Color3.new(1, 1, 1))
            end,
            ["PhysicalProperties"] = function(t)
                if child(t, "CustomPhysics") ~= "true" then return "PhysicalProperties", S.NIL end
                local d, f, e, fw, ew = childNum(t, "Density"), childNum(t, "Friction"), childNum(t, "Elasticity"), childNum(t, "FrictionWeight"), childNum(t, "ElasticityWeight")
                local aa = child(t, "AcousticAbsorption")
                local ok, pp
                if aa then ok, pp = pcall(PhysicalProperties.new, d, f, e, fw, ew, num(aa)) end
                if not ok then ok, pp = pcall(PhysicalProperties.new, d, f, e, fw, ew) end
                return "PhysicalProperties", ok and pp or S.NIL
            end,
            ["Font"] = function(t)
                local fam = match(t, "<Family>.-<url>(.-)</url>") or "rbxasset://fonts/families/SourceSansPro.json"
                local w = floor(childNum(t, "Weight")); if w == 0 then w = 400 end
                local st = child(t, "Style") or "Normal"
                return "Font", S.makeFont(unescape(fam), w, (st == "Italic" or st == "1") and 1 or 0)
            end,
            ["Content"] = function(t)
                local url = match(t, "<url>(.-)</url>")
                if url then return "String", unescape(url) end
                local uri = match(t, "<uri>(.-)</uri>")
                if uri then
                    if Content and Content.fromUri then local ok, ct = pcall(Content.fromUri, unescape(uri)); if ok then return "Content", ct end end
                    return "String", unescape(uri)
                end
                return "String", ""
            end,
        }
        XD["ProtectedString"] = XD["string"]
        XD["CFrame"] = XD["CoordinateFrame"]
        XD["ContentId"] = XD["Content"]
        XD["Color3"] = function(t)
            if find(t, "<R>", 1, true) then return "Color3", Color3.new(childNum(t, "R"), childNum(t, "G"), childNum(t, "B")) end
            local v = floor(num(t))
            return "Color3uint8", Color3.fromRGB(band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255))
        end
        XD["Color3uint8"] = XD["Color3"]
        S.xmlDecoders = XD

        local function attr(tagText, name) return match(tagText, "%f[%w]" .. name .. '%s*=%s*"([^"]*)"') end
        local function readText(data, p, tag)
            if sub(data, p, p + 8) == "<![CDATA[" then
                local parts, q = {}, p
                while sub(data, q, q + 8) == "<![CDATA[" do
                    local ce = find(data, "]]>", q + 9, true)
                    if not ce then error("CDATA tidak ditutup", 0) end
                    parts[#parts + 1] = sub(data, q + 9, ce - 1); q = ce + 3
                end
                local close = find(data, "</" .. tag .. ">", q, true)
                if not close then error("tag penutup </" .. tag .. "> tidak ditemukan", 0) end
                return concat(parts), close + #tag + 3, true
            end
            local close = find(data, "</" .. tag .. ">", p, true)
            if not close then error("tag penutup </" .. tag .. "> tidak ditemukan", 0) end
            return sub(data, p, close - 1), close + #tag + 3, false
        end

        function S.xmlWalk(data, handlers)
            local pn, pk, pv = {}, {}, {}
            local stack, depth, pos, itemCount, len = {}, 0, 1, 0, #data
            local function resolve(entry, np, raw, rawBad)
                local parentIdx = depth > 1 and (stack[depth - 1].idx or 0) or 0
                entry.idx = handlers.item(entry.class, entry.ref, parentIdx, pn, pk, pv, np, pos, raw, rawBad)
                itemCount = itemCount + 1
                if itemCount % 2000 == 0 then S.pace() end
            end
            while pos <= len do
                local lt = find(data, "<", pos, true)
                if not lt then break end
                local c = byte(data, lt + 1)
                if c == 63 then
                    local e = find(data, "?>", lt, true); if not e then break end; pos = e + 2
                elseif c == 33 then
                    local e = sub(data, lt, lt + 3) == "<!--" and find(data, "-->", lt + 4, true)
                        or (sub(data, lt, lt + 8) == "<![CDATA[" and find(data, "]]>", lt + 9, true) or find(data, ">", lt, true))
                    if not e then break end
                    pos = e + (sub(data, lt, lt + 3) == "<!--" and 3 or (sub(data, lt, lt + 8) == "<![CDATA[" and 3 or 1))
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
                            local rawp, rawBad = (top and handlers.wantRaw and handlers.wantRaw(top.class)) and {} or nil, false
                            if not selfClose then
                                local p = gt + 1
                                while true do
                                    local plt = find(data, "<", p, true); if not plt then error("<Properties> tidak ditutup", 0) end
                                    if byte(data, plt + 1) == 47 then p = find(data, ">", plt, true) + 1; break end
                                    local pgt = find(data, ">", plt, true)
                                    local _, _, ptag = find(data, "^([%w_]+)", plt + 1)
                                    local pname = attr(sub(data, plt, pgt), "name")
                                    if not ptag then p = pgt + 1
                                    elseif byte(data, pgt - 1) == 47 then
                                        local dec = XD[ptag]
                                        if dec and pname then local ok, k, v = pcall(dec, ""); if ok and k then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), k, v end end
                                        if rawp then if ptag == "SharedString" then rawBad = true elseif ptag ~= "Ref" and pname ~= "Name" and pname ~= "Source" then rawp[#rawp + 1] = sub(data, plt, pgt) end end
                                        p = pgt + 1
                                    else
                                        local text, after, isCdata = readText(data, pgt + 1, ptag)
                                        local dec = XD[ptag]
                                        if dec and pname then local ok, k, v = pcall(dec, text, isCdata); if ok and k then np = np + 1; pn[np], pk[np], pv[np] = unescape(pname), k, v end end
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
                                    local sgt = find(data, ">", slt, true)
                                    local key = attr(sub(data, slt, sgt), "md5")
                                    local text, after = readText(data, sgt + 1, "SharedString")
                                    if key then local ok, bytes = pcall(S.base64decode, text); if ok then map[key] = bytes end end
                                    p = after
                                end
                            end
                            if handlers.sharedStrings then handlers.sharedStrings(map) end
                            pos = p
                        elseif tag == "Meta" or tag == "External" then
                            local close = not selfClose and find(data, "</" .. tag .. ">", gt, true)
                            pos = close and (close + #tag + 3) or (gt + 1)
                        else pos = gt + 1 end
                    end
                end
            end
            return itemCount
        end

        function S.xmlScan(data)
            local total, depth, pos, n = 0, 0, 1, 0
            local roots, rootCur, classes = {}, nil, {}
            while true do
                local s, e, closing = find(data, "<(/?)Item[ >]", pos)
                if not s then break end
                pos = e + 1; n = n + 1
                if n % 20000 == 0 then S.pace() end
                if closing == "/" then depth = depth - 1
                else
                    local _, _, cls = find(data, 'class="([^"]*)"', e, false)
                    depth = depth + 1; total = total + 1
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
        local readu8, readu32, readi32, readf32, readf64, readstring = buffer.readu8, buffer.readu32, buffer.readi32, buffer.readf32, buffer.readf64, buffer.readstring
        local function setter(i, n, v) i[n] = v end
        local function getter(i, n) return i[n] end
        local function hset() return S.X.sethiddenproperty or sethiddenproperty end
        local function hget() return S.X.gethiddenproperty or gethiddenproperty end
        S.hset, S.hget = hset, hget

        local SKIP = {
            UniqueId = true, HistoryId = true, SourceAssetId = true, ScriptGuid = true,
            Capabilities = true, DefinesCapabilities = true, SecurityCapabilities = true,
            formFactorRaw = true, FormFactor = true, NeedsPivotMigration = true,
            ModelMeshCFrame = true, ModelMeshData = true, ModelMeshSize = true, ModelInPrimary = true,
            CollisionGroupId = true, PhysicalConfigData = true, LinkedSource = true,
            Attributes = true, AttributesReplicate = true, DefinesCapabilities2 = true,
        }
        S.SKIP = SKIP
        local ALIAS_PART = {size = "Size", Color3uint8 = "Color", shape = "Shape", MaterialVariantSerialized = "MaterialVariant"}
        local ALIAS_MODEL = {WorldPivotData = "WorldPivot"}
        local PRIO = {Name = -100, MeshId = -50, MeshContent = -50, InitialSize = -40, Font = -5, BrickColor = -5, FontFace = 5, Color3uint8 = 5}

        local function decodeAttributes(bytes)
            local out, len = {}, #bytes
            if len < 4 then return out end
            local buf = buffer.fromstring(bytes)
            pcall(function()
                local p = 0
                local count = readu32(buf, p); p = p + 4
                for _ = 1, count do
                    local kl = readu32(buf, p); p = p + 4
                    local key = readstring(buf, p, kl); p = p + kl
                    local tid = readu8(buf, p); p = p + 1
                    local val
                    if tid == 2 then local l = readu32(buf, p); val = readstring(buf, p + 4, l); p = p + 4 + l
                    elseif tid == 3 then val = readu8(buf, p) ~= 0; p = p + 1
                    elseif tid == 5 then val = readf32(buf, p); p = p + 4
                    elseif tid == 6 then val = readf64(buf, p); p = p + 8
                    elseif tid == 9 then val = UDim.new(readf32(buf, p), readi32(buf, p + 4)); p = p + 8
                    elseif tid == 10 then val = UDim2.new(readf32(buf, p), readi32(buf, p + 4), readf32(buf, p + 8), readi32(buf, p + 12)); p = p + 16
                    elseif tid == 14 then val = BrickColor.new(readu32(buf, p)); p = p + 4
                    elseif tid == 15 then val = Color3.new(readf32(buf, p), readf32(buf, p + 4), readf32(buf, p + 8)); p = p + 12
                    elseif tid == 16 then val = Vector2.new(readf32(buf, p), readf32(buf, p + 4)); p = p + 8
                    elseif tid == 17 then val = Vector3.new(readf32(buf, p), readf32(buf, p + 4), readf32(buf, p + 8)); p = p + 12
                    elseif tid == 20 then
                        local x, y, z = readf32(buf, p), readf32(buf, p + 4), readf32(buf, p + 8)
                        local id = readu8(buf, p + 12); p = p + 13
                        if id == 0 then
                            val = CFrame.new(x, y, z, readf32(buf, p), readf32(buf, p + 4), readf32(buf, p + 8), readf32(buf, p + 12), readf32(buf, p + 16), readf32(buf, p + 20), readf32(buf, p + 24), readf32(buf, p + 28), readf32(buf, p + 32))
                            p = p + 36
                        else
                            local m = S.CF_IDS[id]
                            val = m and CFrame.new(x, y, z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]) or CFrame.new(x, y, z)
                        end
                    elseif tid == 23 then
                        local c = readu32(buf, p); p = p + 4; local kps = {}
                        for k = 1, c do kps[k] = NumberSequenceKeypoint.new(readf32(buf, p + 4), readf32(buf, p + 8), readf32(buf, p)); p = p + 12 end
                        val = NumberSequence.new(kps)
                    elseif tid == 25 then
                        local c = readu32(buf, p); p = p + 4; local kps = {}
                        for k = 1, c do kps[k] = ColorSequenceKeypoint.new(readf32(buf, p + 4), Color3.new(readf32(buf, p + 8), readf32(buf, p + 12), readf32(buf, p + 16))); p = p + 20 end
                        val = ColorSequence.new(kps)
                    elseif tid == 27 then val = NumberRange.new(readf32(buf, p), readf32(buf, p + 4)); p = p + 8
                    elseif tid == 28 then val = Rect.new(readf32(buf, p), readf32(buf, p + 4), readf32(buf, p + 8), readf32(buf, p + 12)); p = p + 16
                    else return end
                    out[#out + 1] = {key, val}
                end
            end)
            return out
        end
        S.decodeAttributes = decodeAttributes

        function S.newCtx(opts)
            return {
                opts = opts or {}, fail = {}, failList = {}, enumCache = {}, typeCache = {}, classInfo = {},
                stats = {created = 0, merged = 0, placeholders = 0, propsSet = 0, propsFailed = 0, scripts = 0, tags = 0, attrs = 0, meshes = 0},
                refI = {}, refN = {}, refK = {}, nref = 0, ssI = {}, ssN = {}, ssK = {}, nss = 0,
                unanchored = {}, meshTemplates = {}, groups = {}, scriptQ = {}, slTemplates = {}, assets = {}, sl = nil, fallbackServices = {}, placeholdersByClass = {},
            }
        end

        function S.noteFail(ctx, className, name, err)
            local key = className .. "." .. name
            local f = ctx.fail[key]
            ctx.stats.propsFailed = ctx.stats.propsFailed + 1
            if f then f.n = f.n + 1; return end
            err = tostring(err or "?")
            if #err > 110 then err = string.sub(err, 1, 110) .. "..." end
            f = {n = 1, err = err, key = key}
            ctx.fail[key] = f; ctx.failList[#ctx.failList + 1] = f
        end

        function S.classInfo(ctx, className, inst)
            local ci = ctx.classInfo[className]
            if ci then return ci end
            local function isa(c) local ok, r = pcall(inst.IsA, inst, c); return ok and r == true end
            ci = {class = className, plans = {}, part = isa("BasePart"), script = isa("LuaSourceContainer"), model = isa("Model")}
            ctx.classInfo[className] = ci
            return ci
        end

        local function planFor(ci, pname)
            local p = ci.plans[pname]
            if p then return p end
            p = {name = pname, prio = PRIO[pname] or 0}
            if SKIP[pname] then p.skip = true
            elseif pname == "Tags" then p.special = "tags"
            elseif pname == "AttributesSerialize" then p.special = "attrs"
            elseif pname == "Source" and ci.script then p.special = "source"
            elseif (pname == "MeshId" or pname == "MeshContent") and ci.class == "MeshPart" then p.special = "meshid"
            elseif pname == "CollisionGroup" and ci.part then p.special = "collision"
            elseif ci.part and ALIAS_PART[pname] then p.name = ALIAS_PART[pname]
            elseif ci.model and ALIAS_MODEL[pname] then p.name = ALIAS_MODEL[pname] end
            ci.plans[pname] = p
            return p
        end

        local function currentValue(ctx, inst, name)
            local ok, cur = pcall(getter, inst, name)
            if ok then return true, cur end
            local gh = hget()
            if gh then local ok2, v = pcall(gh, inst, name); if ok2 then return true, v end end
            return false
        end

        local function enumItem(ctx, inst, className, name, num)
            local key = className .. "." .. name
            local info = ctx.enumCache[key]
            if info == nil then
                info = false
                local ok, cur = currentValue(ctx, inst, name)
                if ok and typeof(cur) == "EnumItem" then
                    local map = {}; for _, it in ipairs(cur.EnumType:GetEnumItems()) do map[it.Value] = it end
                    info = {map = map}
                else
                    local oke, items = pcall(function() return Enum[name]:GetEnumItems() end)
                    if oke and type(items) == "table" then
                        local map = {}; for _, it in ipairs(items) do map[it.Value] = it end
                        info = {map = map}
                    end
                end
                ctx.enumCache[key] = info
            end
            return info and info.map[num] or nil
        end

        local function propType(ctx, inst, className, name)
            local key = className .. "." .. name
            local t = ctx.typeCache[key]
            if t == nil then local ok, cur = currentValue(ctx, inst, name); t = ok and typeof(cur) or false; ctx.typeCache[key] = t end
            return t
        end

        local function srcFn(name)
            local f = S.X[name]
            if type(f) == "function" then return f end
            return S.fn and S.fn(name) or nil
        end

        local function srcReadBack(inst, src)
            local okr, got = pcall(function() return inst.Source end)
            if not okr then local gh = hget(); if gh then okr, got = pcall(gh, inst, "Source") end end
            return okr and type(got) == "string" and (got == src) or nil
        end

        local function srcAssignOnce(inst, src)
            if pcall(setter, inst, "Source", src) then return "langsung" end
            local shs = hset()
            if shs and pcall(shs, inst, "Source", src) then return "sethiddenproperty" end
            local ssc = srcFn("setscriptable")
            if ssc then
                local okS, was = pcall(ssc, inst, "Source", true)
                if okS then
                    local okA = pcall(setter, inst, "Source", src)
                    if was == false then pcall(ssc, inst, "Source", false) end
                    if okA then return "setscriptable" end
                end
            end
            return nil
        end

        local function forceSource(inst, src, memo)
            local firstHow, how = nil, srcAssignOnce(inst, src)
            if how then
                local v = srcReadBack(inst, src)
                if v ~= false then return how, v end
                firstHow = how
            end
            if memo and memo.fails >= 8 then return firstHow, firstHow and false or nil end
            local gi = srcFn("getthreadidentity") or srcFn("get_thread_identity") or srcFn("getidentity")
            local si = srcFn("setthreadidentity") or srcFn("set_thread_identity") or srcFn("setidentity")
            if si then
                local okG, old = false, nil
                if gi then okG, old = pcall(gi) end
                local ids, seen = {}, {}
                if memo and memo.id then ids[1] = memo.id; seen[memo.id] = true end
                for _, id in ipairs({8, 7, 6, 5, 4}) do if not seen[id] then ids[#ids + 1] = id; seen[id] = true end end
                local picked, pickedV, pickedId
                for _, id in ipairs(ids) do
                    if pcall(si, id) then
                        local h = srcAssignOnce(inst, src)
                        if h then
                            local v = srcReadBack(inst, src)
                            if v ~= false then picked, pickedV, pickedId = h .. "+identity" .. id, v, id; break end
                            firstHow = firstHow or (h .. "+identity" .. id)
                        end
                    end
                end
                if okG and type(old) == "number" then pcall(si, old) end
                if picked then if memo then memo.id = pickedId end; return picked, pickedV end
            end
            return firstHow, firstHow and false or nil
        end
        S.forceSource = forceSource

        local function writeSource(ctx, inst, src)
            S.store()[inst] = src
            ctx.stats.srcBytes = (ctx.stats.srcBytes or 0) + #src
            local okk, key = pcall(function() return inst.ClassName .. "\0" .. inst.Name end)
            if okk then
                ctx.srcKeys = ctx.srcKeys or {}
                local cnt = (ctx.srcKeys[key] or 0) + 1
                ctx.srcKeys[key] = cnt
                if cnt == 2 then ctx.stats.dupKeys = (ctx.stats.dupKeys or 0) + 1 end
            end
            ctx.srcMemo = ctx.srcMemo or {fails = 0}
            local how, verified = forceSource(inst, src, ctx.srcMemo)
            ctx.srcMemo.fails = (how == nil or verified == false) and (ctx.srcMemo.fails + 1) or 0
            local direct = how ~= nil
            ctx.stats.scripts = ctx.stats.scripts + 1
            if direct then
                ctx.stats.scriptsDirect = (ctx.stats.scriptsDirect or 0) + 1
                ctx.srcHow = ctx.srcHow or {}
                ctx.srcHow[how] = (ctx.srcHow[how] or 0) + 1
                if verified == true then ctx.stats.srcVerified = (ctx.stats.srcVerified or 0) + 1
                elseif verified == false then ctx.stats.srcMismatch = (ctx.stats.srcMismatch or 0) + 1 end
            end
            ctx.scriptQ[#ctx.scriptQ + 1] = inst
            if not direct and not ctx.sl then
                S.noteFail(ctx, inst.ClassName, "Source", "Script.Source tidak bisa ditulis di executor ini (source tetap tersimpan di ScriptStore)")
            end
        end

        local function setMeshId(ctx, inst, value)
            if value == nil or value == "" then return inst end
            if ctx.meshDirect ~= false then
                if pcall(setter, inst, "MeshId", value) then ctx.meshDirect = true; ctx.stats.meshes = ctx.stats.meshes + 1; return inst end
                if ctx.meshDirect == nil then ctx.meshDirect = false end
            end
            local sh0 = hset()
            if ctx.meshHidden ~= false and sh0 then
                if pcall(sh0, inst, "MeshId", value) then ctx.meshHidden = true; ctx.stats.meshes = ctx.stats.meshes + 1; return inst end
                ctx.meshHidden = false
            end
            local tpl = ctx.meshTemplates[value]
            if tpl == nil then
                tpl = false
                local okS, svc = pcall(game.GetService, game, "AssetService")
                if okS and svc then
                    local ok, mp = pcall(svc.CreateMeshPartAsync, svc, value)
                    if not ok and Content and Content.fromUri then
                        local okc, ct = pcall(Content.fromUri, value)
                        if okc then ok, mp = pcall(svc.CreateMeshPartAsync, svc, ct) end
                    end
                    if ok and mp then tpl = mp end
                end
                ctx.meshTemplates[value] = tpl
            end
            if tpl then
                local ok, c = pcall(tpl.Clone, tpl)
                if ok and c then pcall(inst.Destroy, inst); ctx.stats.meshes = ctx.stats.meshes + 1; return c end
            end
            S.noteFail(ctx, "MeshPart", "MeshId", "tidak bisa diatur (executor tanpa akses tulis & AssetService gagal)")
            return inst
        end
        S.setMeshId = setMeshId

        local function setProp(ctx, inst, className, name, value)
            local ok, err = pcall(setter, inst, name, value)
            if ok then ctx.stats.propsSet = ctx.stats.propsSet + 1; return true end
            local tv = typeof(value)
            if tv == "string" and Content and Content.fromUri then
                local okc, ct = pcall(Content.fromUri, value)
                if okc and pcall(setter, inst, name, ct) then ctx.stats.propsSet = ctx.stats.propsSet + 1; return true end
            elseif tv == "Content" then
                local okc, uri = pcall(function() return value.Uri end)
                if okc and type(uri) == "string" and pcall(setter, inst, name, uri) then ctx.stats.propsSet = ctx.stats.propsSet + 1; return true end
            end
            local sh, herr = hset()
            if sh then
                local okh, e2 = pcall(sh, inst, name, value)
                if okh then ctx.stats.propsSet = ctx.stats.propsSet + 1; return true end
                herr = e2
            end
            S.noteFail(ctx, className, name, tostring(err) .. (sh and (" | sethiddenproperty: " .. tostring(herr)) or " | executor ini tidak punya sethiddenproperty"))
            return false
        end

        local plansTmp = {}
        function S.applyProps(ctx, inst, ci, names, kinds, vals, n, isXml, skipName)
            local className = ci.class
            local skipScripts = (ctx.opts.Scripts == false)
            if ci.script then ctx.stats.scriptNodes = (ctx.stats.scriptNodes or 0) + 1 end
            local anyPrio = false
            for i = 1, n do local p = planFor(ci, names[i]); plansTmp[i] = p; if p.prio ~= 0 then anyPrio = true end end
            for stage = 1, (anyPrio and 3 or 1) do
                for i = 1, n do
                    local p, pr = plansTmp[i], plansTmp[i].prio
                    local run = (not anyPrio) or (stage == 1 and pr < 0) or (stage == 2 and pr == 0) or (stage == 3 and pr > 0)
                    if run and not p.skip and not (skipName and p.name == "Name") then
                        local kind, value, special = kinds[i], vals[i], p.special
                        if kind == "Referent" then
                            if value ~= nil and value ~= -1 and value ~= "null" and value ~= "" then
                                local k = ctx.nref + 1; ctx.nref = k; ctx.refI[k], ctx.refN[k], ctx.refK[k] = inst, p.name, value
                            end
                        elseif kind == "SharedString" and isXml then
                            local k = ctx.nss + 1; ctx.nss = k; ctx.ssI[k], ctx.ssN[k], ctx.ssK[k] = inst, p.name, value
                        elseif special == "tags" then
                            if type(value) == "string" then
                                local tp, tlen = 1, #value
                                while tp <= tlen do
                                    local z = string.find(value, "\0", tp, true)
                                    local piece = z and string.sub(value, tp, z - 1) or string.sub(value, tp)
                                    tp = z and (z + 1) or (tlen + 1)
                                    if piece ~= "" and pcall(inst.AddTag, inst, piece) then ctx.stats.tags = ctx.stats.tags + 1 end
                                end
                            end
                        elseif special == "attrs" then
                            if type(value) == "string" then
                                for _, kv in ipairs(decodeAttributes(value)) do
                                    if pcall(inst.SetAttribute, inst, kv[1], kv[2]) then ctx.stats.attrs = ctx.stats.attrs + 1 end
                                end
                            end
                        elseif special == "source" then
                            if not skipScripts and type(value) == "string" then writeSource(ctx, inst, value) end
                        elseif special == "collision" then
                            if type(value) == "string" then
                                local ok = pcall(setter, inst, "CollisionGroup", value)
                                if not ok and not ctx.groups[value] then
                                    ctx.groups[value] = true
                                    pcall(function() game:GetService("PhysicsService"):RegisterCollisionGroup(value) end)
                                    ok = pcall(setter, inst, "CollisionGroup", value)
                                end
                                if ok then ctx.stats.propsSet = ctx.stats.propsSet + 1 else S.noteFail(ctx, className, "CollisionGroup", "grup '" .. value .. "' tidak terdaftar") end
                            end
                        elseif special == "meshid" then
                            local uri = value
                            if typeof(value) == "Content" then local okU, u = pcall(function() return value.Uri end); uri = okU and u or nil end
                            if type(uri) == "string" and uri ~= "" then
                                if ctx.sl then S.collectAsset(ctx, "MeshPart", "MeshId", uri) end
                                inst = setMeshId(ctx, inst, uri)
                            end
                        else
                            local name = p.name
                            if value == S.NIL then
                                if kind == "PhysicalProperties" then
                                    if not pcall(setter, inst, name, nil) then S.noteFail(ctx, className, name, "nil tidak diterima") else ctx.stats.propsSet = ctx.stats.propsSet + 1 end
                                end
                            else
                                local ok = true
                                if kind == "Enum" then
                                    local item = enumItem(ctx, inst, className, name, value)
                                    if item == nil then ok = false; S.noteFail(ctx, className, name, "enum tidak dikenal (nilai " .. tostring(value) .. ")") else value = item end
                                elseif isXml and kind == "Int32" then
                                    local t = propType(ctx, inst, className, name)
                                    if t == "BrickColor" then local okb, bc = pcall(BrickColor.new, value); if okb then value = bc end
                                    elseif t == "EnumItem" then local item = enumItem(ctx, inst, className, name, value); if item then value = item end end
                                elseif isXml and kind == "BrickColor" then
                                    local okb, bc = pcall(BrickColor.new, value); if okb then value = bc end
                                end
                                if ok then
                                    local rawV = value
                                    if setProp(ctx, inst, className, name, value) and ctx.sl then S.collectAsset(ctx, className, name, rawV) end
                                    if ctx.repair and S.repairAsset then inst = S.repairAsset(ctx, inst, className, name, rawV, kind) end
                                end
                            end
                        end
                    end
                end
            end
            return inst
        end
        S.setProp = setProp
    end

    do
        local SL_ASSET = {Script = "InsertScriptScript", LocalScript = "InsertLocalScriptLocalScript", ModuleScript = "InsertModuleScriptModuleScript"}
        local HOOK_VERSION = "9.7"

        function S.truncSet()
            S._trunc = S._trunc or setmetatable({}, {__mode = "k"})
            return S._trunc
        end

        local function checkFull(ctx, scr, obj, text)
            local okr, got = pcall(function() return obj.Text end)
            if not okr or type(got) ~= "string" then return end
            if #got >= #text then return end
            local _, cr = string.gsub(text, "\r", "")
            if #got + cr >= #text then return end
            ctx.stats.slShort = (ctx.stats.slShort or 0) + 1
            S.truncSet()[scr] = true
            ctx.shortList = ctx.shortList or {}
            if #ctx.shortList < 20 then
                local okn, nm = pcall(function() return scr:GetFullName() end)
                ctx.shortList[#ctx.shortList + 1] = (okn and nm or "?") .. " (" .. #got .. "/" .. #text .. ")"
            end
        end

        function S.fn(name)
            local f = S.X[name]
            if type(f) == "function" then return f end
            local okg, g = pcall(function() return getgenv and getgenv() end)
            if okg and type(g) == "table" and type(g[name]) == "function" then return g[name] end
            if type(_G[name]) == "function" then return _G[name] end
            return nil
        end

        -- Mandiri tanpa SourceBridge
        function S.store()
            local host = (type(ENV) == "table" and ENV) or _G
            local ok, cur = pcall(rawget, host, "ScriptStore")
            if ok and type(cur) == "table" then return cur end
            local t = setmetatable({}, {__mode = "k"})
            pcall(rawset, host, "ScriptStore", t)
            return t
        end

        function S.slEnv()
            local ok, env = pcall(function()
                local rs = game:GetService("ReplicatedStorage")
                local folder = rs:FindFirstChild("StudioLiteFolder")
                if not folder then return nil end
                return {rs = rs, folder = folder, serverFuncs = folder:FindFirstChild("ServerFunctions")}
            end)
            return ok and env or nil
        end

        local function loadTemplate(ctx, env, className)
            local assetName = SL_ASSET[className]
            if not assetName then return nil end
            local cache = ctx.slTemplates
            if cache[assetName] ~= nil then return cache[assetName] or nil end
            cache[assetName] = false
            if not env.serverFuncs then return nil end
            pcall(function()
                local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui", 5)
                env.serverFuncs:InvokeServer("LoadAssetToPlayerGui", assetName)
                local guiF = pg:WaitForChild(assetName, 3)
                if guiF then
                    local list = {}; for _, c in ipairs(guiF:GetChildren()) do list[#list + 1] = c:Clone() end
                    if #list > 0 then cache[assetName] = list end
                end
                env.serverFuncs:InvokeServer("ClearAssetFromPlayerGui", assetName)
            end)
            return cache[assetName] or nil
        end

        local function setTextSafe(obj, text)
            local ok = pcall(function() obj.Text = text end)
            pcall(function() obj.ContentText = text end)
            return ok
        end

        local function injectOne(ctx, env, scr, text)
            local existing = scr:FindFirstChild("SL_CodeTextBox")
            if existing then
                setTextSafe(existing, text); checkFull(ctx, scr, existing, text)
                if scr.ClassName == "ModuleScript" then local ro = scr:FindFirstChild("SL_1ReadOnly"); if ro then setTextSafe(ro, text) end end
                return "ok"
            end
            local tpl = loadTemplate(ctx, env, scr.ClassName)
            if tpl then
                for _, c in ipairs(tpl) do pcall(function() c:Clone().Parent = scr end) end
                local tb = scr:FindFirstChild("SL_CodeTextBox")
                if tb then
                    setTextSafe(tb, text); checkFull(ctx, scr, tb, text)
                    if scr.ClassName == "ModuleScript" then local ro = scr:FindFirstChild("SL_1ReadOnly"); if ro then setTextSafe(ro, text) end end
                    return "ok"
                end
            end
            local okc, tb = pcall(Instance.new, "TextBox")
            if okc and tb then
                pcall(function()
                    tb.Name = "SL_CodeTextBox"; tb.Visible = false; tb.MultiLine = true; tb.ClearTextOnFocus = false; tb.Text = text; tb.Parent = scr
                end)
                return "plain"
            end
            return "fail"
        end

        function S.phaseScripts(ctx, progressFn)
            local q, n = ctx.scriptQ, #ctx.scriptQ
            if n == 0 then return end
            local reg, env = S.store(), ctx.sl
            for i = 1, n do
                local scr = q[i]; local text = reg[scr]
                if scr and text and env then
                    local r = injectOne(ctx, env, scr, text)
                    if r == "ok" then ctx.stats.slInjected = (ctx.stats.slInjected or 0) + 1
                    elseif r == "plain" then ctx.stats.slPlain = (ctx.stats.slPlain or 0) + 1
                    else ctx.stats.slFailed = (ctx.stats.slFailed or 0) + 1 end
                end
                if i % 5 == 0 then if progressFn then progressFn(i, n) end; S.pace() end
            end
            ctx.scriptQ = {}
        end

        local function ownerOf(reg, caller)
            local cur = caller
            for _ = 1, 8 do
                if typeof(cur) ~= "Instance" then return nil end
                local src = reg[cur]
                if type(src) == "string" then return cur, src end
                local okp, par = pcall(function() return cur.Parent end)
                if not okp then return nil end
                cur = par
            end
        end

        local function candidates(reg, target)
            local list = {}
            for obj, src in pairs(reg) do
                if typeof(obj) == "Instance" then
                    local okk, key = pcall(function() return obj.ClassName .. obj.Name end)
                    if okk and key == target and type(src) == "string" then list[#list + 1] = obj end
                end
            end
            if #list > 1 then
                table.sort(list, function(a, b)
                    local oka, na = pcall(a.GetFullName, a); local okb, nb = pcall(b.GetFullName, b)
                    return (oka and na or "") < (okb and nb or "")
                end)
            end
            return list
        end

        function S.lookupSource(target, caller)
            local reg = S.store()
            local obj, src = ownerOf(reg, caller)
            if obj then return src end
            for _, o in ipairs(candidates(reg, target)) do
                local s2 = reg[o]; if type(s2) == "string" and s2 ~= "" then return s2 end
            end
        end

        function S.saveSource(target, newSource, caller)
            local reg = S.store()
            local obj, cur = ownerOf(reg, caller)
            if not obj then obj = candidates(reg, target)[1]; cur = obj and reg[obj] end
            if not obj then return false end
            if S.truncSet()[obj] and type(cur) == "string" and #newSource < #cur and string.sub(cur, 1, #newSource) == newSource then return true end
            reg[obj] = newSource
            return true
        end

        local moduleCache = setmetatable({}, {__mode = "k"})
        function S.requireModule(module)
            local src = S.store()[module]
            if type(src) ~= "string" or src == "" then return false end
            local st = moduleCache[module]
            if st then if st.loading then error("Requested module was required recursively", 2) end; return true, st.value end
            local ls = loadstring
            if not ls then return false end
            local f = ls(src, "@" .. tostring(module.Name))
            if not f then return false end
            pcall(function()
                local base = (getfenv and getfenv(f)) or _G
                setfenv(f, setmetatable({script = module}, {__index = base}))
            end)
            st = {loading = true}; moduleCache[module] = st
            local okR, res = pcall(f)
            if not okR then moduleCache[module] = nil; error(tostring(res), 0) end
            st.loading = false; st.value = res
            return true, res
        end

        function S.installHooks()
            local status = {namecall = false, require = false, skipped = false}
            local okg, g = pcall(function() return getgenv and getgenv() end)
            local genv = (okg and type(g) == "table") and g or nil
            if genv and (genv.__RIZA_IMPORTER_HOOKED or genv.__RBXM_GEN_SL_HOOKED == HOOK_VERSION) then status.skipped = true; return status end
            if genv then genv.__RBXM_GEN_SL_HOOKED = HOOK_VERSION end
            local hookmeta, getnm, checkc, newcc, getcs = S.fn("hookmetamethod"), S.fn("getnamecallmethod"), S.fn("checkcaller"), S.fn("newcclosure"), S.fn("getcallingscript")
            if hookmeta and getnm then
                local old
                local function handler(self, ...)
                    if getnm() == "InvokeServer" and (not checkc or not checkc()) then
                        local okn, nm = pcall(function() return self.Name end)
                        if okn and (nm == "GetScriptSourceServerFunction" or nm == "SaveScriptSourceServerFunction") then
                            local args = {...}
                            local caller = getcs and select(2, pcall(getcs)) or nil
                            if nm == "GetScriptSourceServerFunction" then
                                local src = S.lookupSource(tostring(args[1]), caller); if src then return src end
                            else S.saveSource(tostring(args[1]), tostring(args[2]), caller) end
                        end
                    end
                    return old(self, ...)
                end
                local wrapped = handler
                if newcc then local okw, w = pcall(newcc, handler); if okw and w then wrapped = w end end
                local okh, res = pcall(hookmeta, game, "__namecall", wrapped)
                if okh then old = res; status.namecall = true end
            end
            local hookfn = S.fn("hookfunction")
            if hookfn then
                local getrenv = S.fn("getrenv")
                status.require = pcall(function()
                    local target = (getrenv and getrenv() or {}).require or require
                    local oldRequire
                    oldRequire = hookfn(target, function(module, ...)
                        if typeof(module) == "Instance" and module:IsA("ModuleScript") then
                            local handled, result = S.requireModule(module)
                            if handled then return result end
                        end
                        return oldRequire(module, ...)
                    end)
                end)
            end
            return status
        end

        local ASSET_RULES = {
            MeshPart = {MeshId = true, TextureID = true, MeshContent = true, TextureContent = true},
            Decal = {Texture = true, TextureContent = true}, Texture = {Texture = true, TextureContent = true},
            SpecialMesh = {MeshId = true, TextureId = true}, Shirt = {ShirtTemplate = true, ShirtTemplateContent = true},
            Pants = {PantsTemplate = true, PantsTemplateContent = true}, ShirtGraphic = {Graphic = true, TextureContent = true},
            CharacterMesh = {OverlayTextureId = true, OverlayTextureContent = true},
            UnionOperation = {AssetId = true, Content = true}, PartOperation = {AssetId = true, Content = true},
            NegateOperation = {AssetId = true, Content = true}, IntersectOperation = {AssetId = true, Content = true},
        }
        function S.assetRule(className) return ASSET_RULES[className] end
        function S.collectAsset(ctx, className, propName, value)
            if not ctx.sl then return end
            if typeof(value) == "Content" then local okU, u = pcall(function() return value.Uri end); value = okU and u or nil end
            if type(value) ~= "string" then return end
            local rule = ASSET_RULES[className]
            if rule and rule[propName] then
                local id = string.match(value, "%d+")
                if id and #id >= 3 then ctx.assets[id] = true end
            end
        end
        function S.phaseAssets(ctx, progressFn)
            local env = ctx.sl
            if not env or not env.serverFuncs then return end
            local ids = {}; for id in pairs(ctx.assets) do ids[#ids + 1] = id end
            table.sort(ids)
            local n = #ids; if n == 0 then return end
            local BATCH, i = 6, 1
            while i <= n do
                local pending, last = 0, math.min(i + BATCH - 1, n)
                for k = i, last do
                    pending = pending + 1
                    task.spawn(function()
                        pcall(function() env.serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(ids[k])) end)
                        pending = pending - 1; ctx.stats.assetsLoaded = (ctx.stats.assetsLoaded or 0) + 1
                    end)
                end
                local t0 = os.clock()
                while pending > 0 and os.clock() - t0 < 6 do S.pace(true) end
                i = last + 1
                if progressFn then progressFn(math.min(i - 1, n), n) end
            end
            ctx.assets = {}
        end
    end

    do
        local clock, sub, format, concat, sort = os.clock, string.sub, string.format, table.concat, table.sort
        local CANCEL = {}; S.CANCEL = CANCEL
        local SCRIPT_CLASSES = {Script = true, LocalScript = true, ModuleScript = true}
        local PART_CLASSES = {Part = true, MeshPart = true, UnionOperation = true, WedgePart = true, CornerWedgePart = true, TrussPart = true, SpawnLocation = true, Seat = true, VehicleSeat = true, NegateOperation = true, Terrain = false}
        local IGNORE_SERVICES = {Players = true, NetworkClient = true, NetworkServer = true, CoreGui = true, CorePackages = true, RobloxPluginGuiService = true, Visit = true, DataModel = true, LogService = true, Stats = true}
        local PROTECTED_CLASSES = {Terrain = true, Camera = true}
        S.IGNORE_SERVICES = IGNORE_SERVICES
        local function setterP(i, n, v) i[n] = v end
        local function getterP(i, n) return i[n] end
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
        local function progress(stage, pct, detail) local s = sess; if s then s.stage, s.pct, s.detail = stage, pct, detail end end

        local function slContainer(className)
            local key = (className == "ServerScriptService") and "sss" or "ss"
            local function try(tbl)
                if type(tbl) ~= "table" then return nil end
                local okv, v = pcall(function() return tbl[key] end)
                if okv and typeof(v) == "Instance" then
                    local oka, alive = pcall(function() return v:IsDescendantOf(game) end)
                    if oka and alive then return v end
                end
            end
            local okR, renv = pcall(function() return getrenv() end)
            if okR and type(renv) == "table" then local c = try(renv._G); if c then return c end end
            local c2 = try(_G); if c2 then return c2 end
            local okC, kids = pcall(function() return game:GetChildren() end)
            if okC then
                for _, ch in ipairs(kids) do
                    local okN, hit = pcall(function() return ch.Name == className and ch.ClassName ~= className end)
                    if okN and hit then return ch end
                end
            end
        end

        local function serviceInstance(className, create)
            if IGNORE_SERVICES[className] then return nil, "ignored" end
            if className == "ServerScriptService" or className == "ServerStorage" then local c = slContainer(className); if c then return c end end
            local okF, found = pcall(function() return game:FindService(className) end)
            if okF and found then return found end
            if create == false then return nil, "absent" end
            local ok, svc = pcall(game.GetService, game, className)
            return (ok and svc) and svc or nil, "missing"
        end

        local function makeNode(ctx, className, parentLive)
            local ok, inst = pcall(Instance.new, className)
            if ok and inst then return inst, "new" end
            if parentLive then local okf, ex = pcall(parentLive.FindFirstChildOfClass, parentLive, className); if okf and ex then return ex, "merged" end end
            local okp, ph = pcall(Instance.new, "Folder")
            if okp and ph then
                pcall(ph.SetAttribute, ph, "RBXLImporter_OriginalClass", className)
                ctx.placeholdersByClass[className] = (ctx.placeholdersByClass[className] or 0) + 1
                return ph, "placeholder"
            end
            return nil, "fail"
        end

        local function dropClass(opts, className, parentIsRootWorkspace)
            if opts.Scripts == false and SCRIPT_CLASSES[className] then return true end
            if opts.Terrain == false and className == "Terrain" then return true end
            if className == "Camera" and parentIsRootWorkspace and not opts.ImportCamera then return true end
            return false
        end

        local function postParts(ctx, inst, ci)
            if not ci.part then return end
            if ctx.sl and ctx.opts.SLAnchor ~= false then
                local okA, a = pcall(getterP, inst, "Anchored"); local okC, cc = pcall(getterP, inst, "CanCollide")
                local okg, cur = pcall(inst.GetAttribute, inst, "SL_Anchored")
                if okA and okg and cur == nil then pcall(inst.SetAttribute, inst, "SL_Anchored", a) end
                okg, cur = pcall(inst.GetAttribute, inst, "SL_CanCollide")
                if okC and okg and cur == nil then pcall(inst.SetAttribute, inst, "SL_CanCollide", cc) end
                if pcall(setterP, inst, "Anchored", true) then ctx.stats.slAnchored = (ctx.stats.slAnchored or 0) + 1 end
            elseif ctx.opts.AnchorDuringLoad ~= false then
                local okA, a = pcall(getterP, inst, "Anchored")
                if okA and a == false and pcall(setterP, inst, "Anchored", true) then ctx.unanchored[#ctx.unanchored + 1] = inst end
            end
        end

        local function realize(ctx, g, idx, className, names, kinds, vals, n, isXml)
            local parentIdx = g.parent[idx]
            local mapped = g.inst[idx] ~= nil and g.live[idx] == true
            local inst, mode
            if mapped then
                inst, mode = g.inst[idx], "mapped"
                local okc, cn = pcall(function() return inst.ClassName end)
                if okc and cn ~= className then ctx.mappedAlt = ctx.mappedAlt or {}; ctx.mappedAlt[className] = cn; return end
            else
                local parentLive = (parentIdx ~= 0 and g.live[parentIdx]) and g.inst[parentIdx] or nil
                inst, mode = makeNode(ctx, className, parentLive)
                if not inst then ctx.stats.failedCreate = (ctx.stats.failedCreate or 0) + 1; g.inst[idx] = nil; return end
                if mode == "merged" then g.live[idx] = true; ctx.stats.merged = ctx.stats.merged + 1; if ctx.opts.Mode == "replace" and className == "Terrain" then pcall(function() inst:Clear() end) end
                elseif mode == "placeholder" then ctx.stats.placeholders = ctx.stats.placeholders + 1
                else ctx.stats.created = ctx.stats.created + 1 end
                g.inst[idx] = inst
            end
            local ci = S.classInfo(ctx, className, inst)
            local newInst = S.applyProps(ctx, inst, ci, names, kinds, vals, n, isXml, mode == "mapped" or mode == "merged")
            if newInst ~= inst then inst = newInst; g.inst[idx] = inst end
            if mode == "new" then postParts(ctx, inst, ci) end
            ctx.classCounts[className] = (ctx.classCounts[className] or 0) + 1
        end

        local UNIT_MAX = 250
        local function computeSizes(g, roots)
            local size, order, n, stack, sp = {}, {}, 0, {}, 0
            for _, r in ipairs(roots) do sp = sp + 1; stack[sp] = r end
            while sp > 0 do
                local x = stack[sp]; stack[sp] = nil; sp = sp - 1; n = n + 1; order[n] = x
                local kids = g.kids[x]
                if kids then for _, c in ipairs(kids) do if g.inst[c] and g.included[c] then sp = sp + 1; stack[sp] = c end end end
                if n % 20000 == 0 then S.pace() end
            end
            for i = n, 1, -1 do
                local x, total = order[i], 1
                local kids = g.kids[x]
                if kids then for _, c in ipairs(kids) do local sc = size[c]; if sc then total = total + sc end end end
                size[x] = total
                if i % 20000 == 0 then S.pace() end
            end
            return size, n
        end

        local function isProtected(ch)
            local okc, cls = pcall(function() return ch.ClassName end)
            if okc and PROTECTED_CLASSES[cls] then return true end
            local okn, nm = pcall(function() return ch.Name end)
            if okn and type(nm) == "string" and sub(nm, 1, 3) == "SL_" then return true end
            local okp, hum = pcall(function() return ch:FindFirstChildOfClass("Humanoid") ~= nil end)
            return okp and hum or false
        end

        local function replaceExisting(par, node)
            local okn, nm = pcall(function() return node.Name end); local okc, cls = pcall(function() return node.ClassName end)
            if not (okn and okc) then return end
            local okk, kids = pcall(par.GetChildren, par); if not okk then return end
            for _, ch in ipairs(kids) do
                if ch ~= node then
                    local a, b = pcall(function() return ch.Name == nm and ch.ClassName == cls end)
                    if a and b and not isProtected(ch) then pcall(ch.Destroy, ch) end
                end
            end
        end

        local function phaseAttach(ctx, g)
            local opts = ctx.opts
            local tasks, tpar, ttop, tp = {}, {}, {}, 0
            local function push(idx, par, top) tp = tp + 1; tasks[tp], tpar[tp], ttop[tp] = idx, par, top end
            local startList, rootsForSize = {}, {}
            local looseTarget = opts.Target or (pcall(game.GetService, game, "Workspace") and game:GetService("Workspace") or workspace)
            for _, r in ipairs(g.roots) do
                if g.included[r] and g.inst[r] then startList[#startList + 1] = {r, g.live[r] == true}; rootsForSize[#rootsForSize + 1] = r end
            end
            local size, totalNodes = computeSizes(g, rootsForSize)
            local liveCount = 0; for _, e in ipairs(startList) do if g.live[e[1]] then liveCount = liveCount + 1 end end
            local total, done = math.max(1, totalNodes - liveCount), 0
            local function pushChildren(idx, node, top)
                local kids = g.kids[idx]; if not kids then return end
                for i = #kids, 1, -1 do local c = kids[i]; if g.included[c] and g.inst[c] then push(c, node, top) end end
            end
            for i = #startList, 1, -1 do
                local r, isLive = startList[i][1], startList[i][2]
                if isLive then pushChildren(r, g.inst[r], true) else push(r, looseTarget, true) end
            end
            local function assemble(idx)
                local stack, sp = {idx}, 1
                while sp > 0 do
                    local x = stack[sp]; stack[sp] = nil; sp = sp - 1
                    local px, kids = g.inst[x], g.kids[x]
                    if kids then
                        for _, c in ipairs(kids) do
                            local ci = g.inst[c]
                            if ci and g.included[c] and not g.live[c] then
                                if not pcall(setterP, ci, "Parent", px) then ctx.stats.parentFail = (ctx.stats.parentFail or 0) + 1 end
                                sp = sp + 1; stack[sp] = c
                            end
                        end
                    end
                end
            end
            local counter = 0
            while tp > 0 do
                local idx, par, top = tasks[tp], tpar[tp], ttop[tp]; tasks[tp], tpar[tp], ttop[tp] = nil, nil, nil; tp = tp - 1
                local node = g.inst[idx]
                if node then
                    if g.live[idx] then pushChildren(idx, node, false)
                    else
                        local sz = size[idx] or 1
                        if sz <= UNIT_MAX then assemble(idx) end
                        if opts.Mode == "replace" and top then replaceExisting(par, node) end
                        if not pcall(setterP, node, "Parent", par) then ctx.stats.parentFail = (ctx.stats.parentFail or 0) + 1 end
                        if sz <= UNIT_MAX then done = done + sz else done = done + 1; pushChildren(idx, node, false) end
                        local nm = top and (pcall(function() return node.Name end) and tostring(node.Name) or "") or ""
                        progress("PASANG", 60 + 30 * (done / total), nm)
                    end
                end
                counter = counter + 1; if counter % 4 == 0 then S.pace() end
            end
            ctx.stats.attached = done
        end

        local function phaseRefs(ctx, g, resolve)
            local n = ctx.nref
            for k = 1, n do
                local inst, name, key = ctx.refI[k], ctx.refN[k], ctx.refK[k]
                local target = resolve(key)
                if target then
                    local ok, err = pcall(setterP, inst, name, target)
                    if not ok then
                        local shr = S.hset(); local done = shr and pcall(shr, inst, name, target)
                        if not done then S.noteFail(ctx, pcall(function() return inst.ClassName end) and inst.ClassName or "?", name, err) end
                    else ctx.stats.refsSet = (ctx.stats.refsSet or 0) + 1 end
                else ctx.stats.refsMissing = (ctx.stats.refsMissing or 0) + 1 end
                if k % 500 == 0 then progress("REF", 90 + 3 * (k / n), ""); S.pace() end
            end
            ctx.refI, ctx.refN, ctx.refK, ctx.nref = {}, {}, {}, 0
        end

        local function phaseSharedStrings(ctx, ssMap)
            for k = 1, ctx.nss do
                local inst, name, key = ctx.ssI[k], ctx.ssN[k], ctx.ssK[k]
                local bytes = ssMap and ssMap[key]
                if bytes then S.setProp(ctx, inst, pcall(function() return inst.ClassName end) and inst.ClassName or "?", name, bytes) end
                if k % 200 == 0 then S.pace() end
            end
            ctx.ssI, ctx.ssN, ctx.ssK, ctx.nss = {}, {}, {}, 0
        end

        local function restoreAnchors(ctx)
            local list, n = ctx.unanchored, #ctx.unanchored
            local i = ctx.anchorPos or 0
            while i < n do
                i = i + 1; ctx.anchorPos = i
                pcall(setterP, list[i], "Anchored", false)
                if i % 1000 == 0 and sess and not sess.finishing then progress("PULIH", 98 + 2 * (i / n), ""); S.pace() end
            end
        end

        local NATIVE_SKIP_CLASS = {Terrain = true, StarterPlayerScripts = true, StarterCharacterScripts = true}
        local NATIVE_SKIP_PROP = {UniqueId = true, HistoryId = true, ScriptGuid = true, SourceAssetId = true, CollisionGroupId = true, Capabilities = true, DefinesCapabilities = true, SecurityCapabilities = true}
        local ASSET_NAMES = {}
        for _, nm in ipairs({"MeshId", "MeshContent", "TextureID", "TextureId", "TextureContent", "Texture", "ColorMap", "NormalMap", "MetalnessMap", "RoughnessMap", "ShirtTemplate", "PantsTemplate", "Graphic", "Image", "ImageContent", "HoverImage", "PressedImage", "SoundId", "AnimationId", "OverlayTextureId", "BaseTextureId", "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId", "CageMeshId", "ReferenceMeshId", "Video", "SoundGroupId"}) do ASSET_NAMES[nm] = true end

        local function assetUri(v)
            if typeof(v) == "Content" then local okU, u = pcall(function() return v.Uri end); v = okU and u or nil end
            return (type(v) == "string" and v ~= "") and v or nil
        end
        local function assetLooksValid(u)
            return string.find(u, "^rbxassetid://") or string.find(u, "^rbxasset://") or string.find(u, "^rbxthumb://") or string.find(u, "^https?://") or string.find(u, "^rbxhttp://") or string.find(u, "^%d+$")
        end
        local function assetKey(u)
            local id = string.match(u, "rbxassetid://(%d+)") or string.match(u, "[%?&]id=(%d+)") or string.match(u, "^(%d+)$")
            return id and ("id:" .. id) or u
        end
        function S.isAssetProp(name, kindName) return ASSET_NAMES[name] or kindName == "Content" or (#name > 7 and string.sub(name, -7) == "Content") end
        local function assetCandidates(name)
            local t = {name}
            if name == "MeshContent" then t[#t + 1] = "MeshId" end
            if name == "TextureID" then t[#t + 1] = "TextureContent" end
            if string.sub(name, -7) == "Content" and #name > 7 then
                local b = string.sub(name, 1, -8); t[#t + 1] = b .. "ID"; t[#t + 1] = b .. "Id"; t[#t + 1] = b
            end
            return t
        end
        local function assetTry(inst, name, want)
            if pcall(setterP, inst, name, want) then return true end
            if Content and Content.fromUri then local okc, ct = pcall(Content.fromUri, want); if okc and pcall(setterP, inst, name, ct) then return true end end
            local sh = S.hset and S.hset(); if sh and pcall(sh, inst, name, want) then return true end
            local ssc = S.fn("setscriptable")
            if ssc then local okS, was = pcall(ssc, inst, name, true); if okS then local ok2 = pcall(setterP, inst, name, want); if was == false then pcall(ssc, inst, name, false) end; if ok2 then return true end end end
            return false
        end
        local function assetRead(inst, name)
            local ok, cur = pcall(getterP, inst, name); if ok then return true, assetUri(cur) end
            local gh = S.hget and S.hget(); if gh then local ok2, v = pcall(gh, inst, name); if ok2 then return true, assetUri(v) end end
            return false, nil
        end
        local function assetForceWrite(inst, name, want)
            local wantKey = assetKey(want)
            local function verified() local okR, cu = assetRead(inst, name); return okR and (cu ~= nil and assetKey(cu) == wantKey) or (not okR) end
            if assetTry(inst, name, want) and verified() then return true end
            local si = S.fn("setthreadidentity") or S.fn("set_thread_identity") or S.fn("setidentity"); if not si then return false end
            local gi = S.fn("getthreadidentity") or S.fn("get_thread_identity") or S.fn("getidentity")
            local okG, old = gi and pcall(gi) or false, nil
            local res = false
            for _, id in ipairs({8, 7, 6, 5, 4}) do if pcall(si, id) and assetTry(inst, name, want) and verified() then res = true; break end end
            if okG and type(old) == "number" then pcall(si, old) end
            return res
        end
        local COPY_PROPS = {"Name", "Size", "CFrame", "Color", "Material", "MaterialVariant", "Transparency", "Reflectance", "Anchored", "CanCollide", "CanTouch", "CanQuery", "CastShadow", "Massless", "Locked", "RootPriority", "CollisionFidelity", "RenderFidelity", "DoubleSided", "TextureID", "CustomPhysicalProperties", "CollisionGroup", "PivotOffset", "EnableFluidForces"}
        function S.copyPartProps(old, new)
            for _, pn in ipairs(COPY_PROPS) do local ok, v = pcall(getterP, old, pn); if ok then pcall(setterP, new, pn, v) end end
            pcall(function() for _, tg in ipairs(old:GetTags()) do new:AddTag(tg) end; for k, v in pairs(old:GetAttributes()) do new:SetAttribute(k, v) end end)
        end
        function S.repairAsset(ctx, inst, className, name, value, kindName)
            if not ctx.repair or not S.isAssetProp(name, kindName) then return inst end
            local want = assetUri(value); if not want or not assetLooksValid(want) then return inst end
            local st, wantKey = ctx.stats, assetKey(want)
            st.assetsChecked = (st.assetsChecked or 0) + 1
            ctx.assetSample = ctx.assetSample or {}; if #ctx.assetSample < 12 then ctx.assetSample[#ctx.assetSample + 1] = className .. "." .. name .. " = " .. string.sub(want, 1, 60) end
            local function queue(prop) ctx.assetQ = ctx.assetQ or {}; ctx.assetQ[#ctx.assetQ + 1] = {inst, className, prop, want} end
            if className == "MeshPart" and (name == "MeshId" or name == "MeshContent") then
                local okM, cu = assetRead(inst, "MeshId"); if okM and cu and assetKey(cu) == wantKey then return inst end
                st.assetsFixed = (st.assetsFixed or 0) + 1
                local oldInst = inst; inst = S.setMeshId(ctx, inst, want); if inst ~= oldInst then S.copyPartProps(oldInst, inst) end
                local okM2, cu2 = assetRead(inst, "MeshId")
                if not (okM2 and cu2 and assetKey(cu2) == wantKey) and not assetForceWrite(inst, "MeshId", want) then queue("MeshId") end
                return inst
            end
            local lastReadable
            for _, cand in ipairs(assetCandidates(name)) do
                local okR, cu = assetRead(inst, cand)
                if okR then
                    lastReadable = cand
                    if cu and assetKey(cu) == wantKey then return inst end
                    if assetForceWrite(inst, cand, want) then st.assetsFixed = (st.assetsFixed or 0) + 1; st.propsSet = st.propsSet + 1; return inst end
                end
            end
            if not lastReadable and assetForceWrite(inst, name, want) then st.assetsFixed = (st.assetsFixed or 0) + 1; return inst end
            queue(lastReadable or name); return inst
        end
        function S.phaseAssetVerify(ctx, progressFn)
            local q = ctx.assetQ; if not q then return end
            for k = 1, #q do
                local it = q[k]; local okR, cu = assetRead(it[1], it[3])
                if okR and cu and assetKey(cu) == assetKey(it[4]) then ctx.stats.assetsLate = (ctx.stats.assetsLate or 0) + 1
                elseif assetForceWrite(it[1], it[3], it[4]) then ctx.stats.assetsFixed = (ctx.stats.assetsFixed or 0) + 1
                else ctx.stats.assetsStill = (ctx.stats.assetsStill or 0) + 1; S.noteFail(ctx, it[2], it[3], "aset tidak bisa dipasang (executor menolak tulis)") end
                if k % 100 == 0 then if progressFn then progressFn(k, #q) end; S.pace(true) end
            end
            ctx.assetQ = nil
        end

        local function realizeNative(ctx, g, idx, className, inst, i, nameCol, lateCols, assetCols, an, ak, av)
            g.inst[idx] = inst; ctx.stats.created = ctx.stats.created + 1; ctx.stats.native = (ctx.stats.native or 0) + 1
            local ci, n = S.classInfo(ctx, className, inst), 0
            if nameCol then n = 1; an[1], ak[1], av[1] = nameCol.name, nameCol.kname, nameCol.get(i) end
            for k = 1, #lateCols do local c = lateCols[k]; n = n + 1; an[n], ak[n], av[n] = c.name, c.kname, c.get(i) end
            if n > 0 then inst = S.applyProps(ctx, inst, ci, an, ak, av, n, false, false) end
            if ctx.repair and #assetCols > 0 then
                for k = 1, #assetCols do
                    local c = assetCols[k]; local v = c.get(i)
                    if v ~= S.NIL and v ~= nil then local before = inst; inst = S.repairAsset(ctx, inst, className, c.name, v, c.kname); if inst ~= before then ctx.stats.meshRepaired = (ctx.stats.meshRepaired or 0) + 1 end end
                end
            elseif className == "MeshPart" and #assetCols > 0 then
                local okM, curMesh = pcall(getterP, inst, "MeshId")
                if okM and curMesh == "" then
                    for k = 1, #assetCols do
                        local c = assetCols[k]
                        if c.name == "MeshId" or c.name == "MeshContent" then
                            local v = assetUri(c.get(i))
                            if v and v ~= "" then ctx.stats.meshRepaired = (ctx.stats.meshRepaired or 0) + 1; inst = S.setMeshId(ctx, inst, v); break end
                        end
                    end
                end
            end
            g.inst[idx] = inst
            if ctx.sl then for k = 1, #assetCols do local c = assetCols[k]; S.collectAsset(ctx, className, c.name, c.get(i)) end end
            postParts(ctx, inst, ci); ctx.classCounts[className] = (ctx.classCounts[className] or 0) + 1
        end

        local function nativeBatch(ctx, model, cls, sel, nativeCols)
            local m = #sel; local columns, nameParts = {}, {}
            for j = 1, m do local sj = tostring(j); nameParts[j] = string.pack("<I4", #sj) .. sj end
            columns[1] = {name = "Name", tid = 0x01, bytes = concat(nameParts)}
            local sstrList, sstrMap = {}, {}
            local function remap(old)
                local nv = sstrMap[old]
                if nv == nil then nv = #sstrList; sstrList[#sstrList + 1] = {hash = model.sstrHash and model.sstrHash[old + 1], str = model.sstr[old + 1] or ""}; sstrMap[old] = nv end
                return nv
            end
            for _, c in ipairs(nativeCols) do local bytes = c.slicer(sel, remap); if bytes then columns[#columns + 1] = {name = c.name, tid = c.tid, bytes = bytes} end; S.pace() end
            local objs, why = S.nativeLoad(ctx, S.buildMini(cls.name, m, columns, sstrList))
            if not objs then return nil, why end
            local map, matched = {}, 0
            for _, o in ipairs(objs) do
                local k = pcall(function() return o.Name end) and tonumber(o.Name) or nil
                local cn = pcall(function() return o.ClassName end) and o.ClassName or nil
                if k and cn == cls.name and not map[k] then map[k] = o; matched = matched + 1 else pcall(o.Destroy, o) end
            end
            return matched > 0 and map or nil, matched == 0 and "hasil engine tidak cocok" or nil
        end

        local function fallbackContainer(ctx, className)
            local okr, rs = pcall(game.GetService, game, "ReplicatedStorage"); if not okr or not rs then return nil end
            local okf, ex = pcall(rs.FindFirstChild, rs, className); if okf and ex and ex.ClassName == "Folder" then return ex end
            local okn, f = pcall(Instance.new, "Folder"); if not okn or not f then return nil end
            pcall(function() f.Name = className end); pcall(f.SetAttribute, f, "RBXLImporter_Service", className)
            if not pcall(function() f.Parent = rs end) then return nil end
            ctx.fallbackServices[className] = true; return f
        end

        local function rootName(cls)
            if cls.isService then return cls.name end
            return serviceInstance(cls.name, false) and cls.name or nil
        end

        local function runBinary(ctx, model)
            local opts = ctx.opts
            local g = {parent = model.parent, kids = model.kids, roots = model.roots, inst = {}, live = {}, included = {}}
            ctx.classCounts = {}
            local serviceCounts, ignored, missing, emptySkipped = {}, {}, {}, {}
            ctx.emptySkipped = emptySkipped
            for _, r in ipairs(model.roots) do
                local cls = model.nodeClass[r]; local svcName = rootName(cls)
                local selectName, svcInst, skipRoot
                if svcName then
                    svcInst = serviceInstance(svcName, false)
                    if not svcInst and not IGNORE_SERVICES[svcName] then
                        local rk = model.kids[r]
                        if rk and #rk > 0 then
                            if opts.Services == nil or opts.Services[svcName] then svcInst = serviceInstance(svcName, true) else skipRoot = true end
                        else skipRoot = true; emptySkipped[#emptySkipped + 1] = svcName end
                    end
                    if svcInst then selectName = svcName
                    elseif IGNORE_SERVICES[svcName] then ignored[svcName] = true
                    elseif not skipRoot then
                        if opts.Services == nil or opts.Services[svcName] then svcInst = fallbackContainer(ctx, svcName) end
                        if svcInst then selectName = svcName else missing[svcName] = true end
                    end
                else selectName = "Workspace" end
                if selectName and (opts.Services == nil or opts.Services[selectName]) then
                    if svcInst then g.inst[r] = svcInst; g.live[r] = true end
                    local stack, sp, isWs, count = {r}, 1, (selectName == "Workspace"), 0
                    while sp > 0 do
                        local x = stack[sp]; stack[sp] = nil; sp = sp - 1; g.included[x] = true; count = count + 1
                        local kids = model.kids[x]
                        if kids then for _, c in ipairs(kids) do if not dropClass(opts, model.nodeClass[c].name, x == r and isWs and svcInst ~= nil) then sp = sp + 1; stack[sp] = c end end end
                        if count % 20000 == 0 then S.pace() end
                    end
                    serviceCounts[selectName] = (serviceCounts[selectName] or 0) + count - ((svcInst and 1) or 0)
                end
            end
            ctx.serviceCounts, ctx.ignoredServices, ctx.missingServices = serviceCounts, ignored, missing
            local an, ak, av = {}, {}, {}
            local totalIncluded = 0; for _ in pairs(g.included) do totalIncluded = totalIncluded + 1 end
            local made, kindNames, BATCH = 0, S.binTypeNames, opts.NativeBatch or 150
            ctx.nativeClassFail = ctx.nativeClassFail or {}; ctx.nativeAttempts, ctx.nativeSuccess = 0, 0
            for _, cls in ipairs(model.classList) do
                local refs, inc = cls.refs, {}
                for i = 0, cls.count - 1 do if g.included[refs[i + 1] + 1] then inc[#inc + 1] = i end end
                if #inc > 0 then
                    local cols, use = S.binColumns(model, cls), {}
                    for _, c in ipairs(cols) do
                        if c.get then c.kname = kindNames[c.tid]; use[#use + 1] = c
                        elseif not S.SKIP[c.name] then
                            ctx.skippedProps = ctx.skippedProps or {}
                            ctx.skippedProps[cls.name .. "." .. c.name] = c.unsupported and ("tipe 0x" .. format("%02x", c.tid) .. " tidak didukung") or ("rusak: " .. tostring(c.bad))
                        end
                    end
                    local nuse, pos = #use, 1
                    local tryNative = (opts.Native ~= false) and not ctx.nativeDead and not cls.isService and not NATIVE_SKIP_CLASS[cls.name] and not ctx.nativeClassFail[cls.name]
                    local nativeCols, lateCols, nameCol, assetCols = {}, {}, nil, {}
                    if tryNative then
                        local rule = S.assetRule and S.assetRule(cls.name)
                        for _, c in ipairs(use) do
                            if c.name == "Name" then nameCol = c
                            elseif c.tid == 0x13 or c.name == "Source" then lateCols[#lateCols + 1] = c
                            elseif not NATIVE_SKIP_PROP[c.name] then
                                local sl = c.slicer; if sl == nil then sl = S.makeSlicer(c) or false; c.slicer = sl end
                                if sl then nativeCols[#nativeCols + 1] = c; if (rule and rule[c.name]) or (ctx.repair and S.isAssetProp(c.name, c.kname)) then assetCols[#assetCols + 1] = c end
                                else lateCols[#lateCols + 1] = c end
                            end
                        end
                        if #nativeCols == 0 then tryNative = false end
                    end
                    if tryNative then
                        while pos <= #inc and tryNative do
                            local last = math.min(pos + BATCH - 1, #inc); local sel = {}
                            for p = pos, last do sel[#sel + 1] = inc[p] end
                            ctx.nativeAttempts = ctx.nativeAttempts + 1
                            local map, why = nativeBatch(ctx, model, cls, sel, nativeCols)
                            if map then
                                ctx.nativeSuccess = ctx.nativeSuccess + 1; ctx.stats.nativeBatches = (ctx.stats.nativeBatches or 0) + 1
                                for j = 1, #sel do
                                    local i, idx, inst = sel[j], refs[sel[j] + 1] + 1, map[j]
                                    if inst then realizeNative(ctx, g, idx, cls.name, inst, i, nameCol, lateCols, assetCols, an, ak, av)
                                    else
                                        ctx.stats.nativeFallback = (ctx.stats.nativeFallback or 0) + 1
                                        local n = 0; for k = 1, nuse do local c = use[k]; n = n + 1; an[n], ak[n], av[n] = c.name, c.kname, c.get(i) end
                                        realize(ctx, g, idx, cls.name, an, ak, av, n, false)
                                    end
                                    made = made + 1
                                end
                                progress("BUAT", 10 + 50 * (made / (totalIncluded > 0 and totalIncluded or 1)), cls.name); S.pace(); pos = last + 1
                            else
                                ctx.nativeClassFail[cls.name] = true; ctx.nativeWhy = why; tryNative = false
                                if ctx.nativeSuccess == 0 and (why == "writefile/getcustomasset tidak tersedia" or ctx.nativeAttempts >= 3) then ctx.nativeDead = true end
                            end
                        end
                    end
                    for p = pos, #inc do
                        local i, idx = inc[p], refs[inc[p] + 1] + 1
                        local n = 0; for k = 1, nuse do local c = use[k]; n = n + 1; an[n], ak[n], av[n] = c.name, c.kname, c.get(i) end
                        if not (g.live[idx] and g.inst[idx] ~= nil and model.parent[idx] == 0 and opts.ApplyServiceProps == false) then
                            realize(ctx, g, idx, cls.name, an, ak, av, n, false)
                        end
                        made = made + 1; if made % 8 == 0 then progress("BUAT", 10 + 50 * (made / (totalIncluded > 0 and totalIncluded or 1)), cls.name); S.pace() end
                    end
                end
                cls.refs_done = true
            end
            ctx.nativeTierName = ctx.nativeTier
            progress("PASANG", 60, ""); S.pace(true); phaseAttach(ctx, g)
            progress("REF", 90, "")
            phaseRefs(ctx, g, function(key) if key < 0 then return nil end; local idx = key + 1; return g.included[idx] and g.inst[idx] or nil end)
            return g
        end

        local XML_HEADER = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        local function runXml(ctx, data)
            local opts = ctx.opts
            local g = {parent = {}, kids = {}, roots = {}, inst = {}, live = {}, included = {}}
            ctx.classCounts = {}
            local refMap, rootSel, serviceCounts, ignored, missing = {}, {}, {}, {}, {}
            local count, ssMap, BATCH, pending = 0, nil, opts.NativeBatch or 150, {}
            ctx.nativeClassFail = ctx.nativeClassFail or {}; ctx.nativeAttempts, ctx.nativeSuccess = 0, 0
            local an, ak, av = {}, {}, {}
            local function nativeOk(class) return (opts.Native ~= false) and not ctx.nativeDead and not NATIVE_SKIP_CLASS[class] and not ctx.nativeClassFail[class] end
            local function flushPending()
                if #pending == 0 then return end
                local groups, order = {}, {}
                for _, it in ipairs(pending) do local gr = groups[it.class]; if not gr then gr = {}; groups[it.class] = gr; order[#order + 1] = it.class end; gr[#gr + 1] = it end
                pending = {}
                for _, cname in ipairs(order) do
                    local items, done = groups[cname], false
                    if nativeOk(cname) then
                        ctx.nativeAttempts = ctx.nativeAttempts + 1
                        local parts = {XML_HEADER}
                        for j, it in ipairs(items) do parts[#parts + 1] = '<Item class="' .. cname .. '" referent="RBX' .. j .. '"><Properties><string name="Name">' .. j .. '</string>' .. it.raw .. '</Properties></Item>' end
                        parts[#parts + 1] = "</roblox>"
                        local objs, why = S.nativeLoad(ctx, concat(parts), "rbxmx")
                        if objs then
                            local map, matched = {}, 0
                            for _, o in ipairs(objs) do
                                local k = pcall(function() return o.Name end) and tonumber(o.Name) or nil
                                local cn = pcall(function() return o.ClassName end) and o.ClassName or nil
                                if k and cn == cname and not map[k] then map[k] = o; matched = matched + 1 else pcall(o.Destroy, o) end
                            end
                            if matched > 0 then
                                done = true; ctx.nativeSuccess = ctx.nativeSuccess + 1; ctx.stats.nativeBatches = (ctx.stats.nativeBatches or 0) + 1
                                for j, it in ipairs(items) do
                                    local inst = map[j]
                                    if inst then
                                        g.inst[it.idx] = inst; ctx.stats.created = ctx.stats.created + 1; ctx.stats.native = (ctx.stats.native or 0) + 1
                                        local ci, n = S.classInfo(ctx, cname, inst), 0
                                        for k = 1, it.n do
                                            local nm = it.names[k]
                                            if nm == "Name" or nm == "Source" or it.kinds[k] == "Referent" then n = n + 1; an[n], ak[n], av[n] = nm, it.kinds[k], it.vals[k]
                                            else if ctx.repair then inst = S.repairAsset(ctx, inst, cname, nm, it.vals[k], it.kinds[k]) end; if ctx.sl then S.collectAsset(ctx, cname, nm, it.vals[k]) end end
                                        end
                                        g.inst[it.idx] = inst
                                        if n > 0 then g.inst[it.idx] = S.applyProps(ctx, inst, ci, an, ak, av, n, true, false) end
                                        postParts(ctx, g.inst[it.idx], ci); ctx.classCounts[cname] = (ctx.classCounts[cname] or 0) + 1
                                    else ctx.stats.nativeFallback = (ctx.stats.nativeFallback or 0) + 1; realize(ctx, g, it.idx, cname, it.names, it.kinds, it.vals, it.n, true) end
                                end
                            else why = "hasil engine tidak cocok" end
                        end
                        if not done then
                            ctx.nativeClassFail[cname] = true; ctx.nativeWhy = why
                            if ctx.nativeSuccess == 0 and (why == "writefile/getcustomasset tidak tersedia" or ctx.nativeAttempts >= 3) then ctx.nativeDead = true end
                        end
                    end
                    if not done then for _, it in ipairs(items) do realize(ctx, g, it.idx, cname, it.names, it.kinds, it.vals, it.n, true) end end
                    S.pace()
                end
            end
            local dataLen = #data
            local handlers = {
                wantRaw = nativeOk,
                sharedStrings = function(map) ssMap = map end,
                item = function(class, ref, parentIdx, pn, pk, pv, np, pos, raw, rawBad)
                    count = count + 1; local idx = count; g.parent[idx] = parentIdx
                    if parentIdx == 0 then g.roots[#g.roots + 1] = idx
                    else local k = g.kids[parentIdx]; if not k then k = {}; g.kids[parentIdx] = k end; k[#k + 1] = idx end
                    local incl, selectName
                    if parentIdx == 0 then
                        local svcInst, why = serviceInstance(class)
                        if svcInst then
                            selectName = class
                            if opts.Services == nil or opts.Services[selectName] then g.inst[idx] = svcInst; g.live[idx] = true; incl = true end
                        elseif why == "ignored" then ignored[class] = true
                        elseif why == "missing" and not SCRIPT_CLASSES[class] and class ~= "Model" and class ~= "Folder" and not pcall(Instance.new, class) then
                            local fb = (opts.Services == nil or opts.Services[class]) and fallbackContainer(ctx, class) or nil
                            if fb then selectName = class; g.inst[idx] = fb; g.live[idx] = true; incl = true else missing[class] = true end
                        else
                            selectName = "Workspace"
                            if (opts.Services == nil or opts.Services["Workspace"]) and not dropClass(opts, class, false) then incl = true end
                        end
                        rootSel[idx] = selectName
                    else
                        local isWs = (g.parent[parentIdx] == 0) and rootSel[parentIdx] == "Workspace" and g.live[parentIdx] == true
                        incl = g.included[parentIdx] and not dropClass(opts, class, isWs); rootSel[idx] = rootSel[parentIdx]
                    end
                    g.included[idx] = incl and true or false
                    if incl then
                        if ref then refMap[ref] = idx end
                        if g.live[idx] and parentIdx == 0 then
                            if opts.ApplyServiceProps ~= false then realize(ctx, g, idx, class, pn, pk, pv, np, true) end
                        elseif raw and not rawBad and nativeOk(class) then
                            local cn, ck, cv = {}, {}, {}; for i = 1, np do cn[i], ck[i], cv[i] = pn[i], pk[i], pv[i] end
                            pending[#pending + 1] = {idx = idx, class = class, raw = raw, n = np, names = cn, kinds = ck, vals = cv}
                            if #pending >= BATCH then flushPending() end
                        else realize(ctx, g, idx, class, pn, pk, pv, np, true) end
                        if rootSel[idx] then serviceCounts[rootSel[idx]] = (serviceCounts[rootSel[idx]] or 0) + ((g.live[idx] and parentIdx == 0) and 0 or 1) end
                    end
                    if count % 8 == 0 then progress("BUAT", 5 + 55 * ((pos or 0) / dataLen), class); S.pace() end
                    return idx
                end,
            }
            S.xmlWalk(data, handlers); flushPending()
            ctx.serviceCounts, ctx.ignoredServices, ctx.missingServices = serviceCounts, ignored, missing
            progress("PASANG", 60, ""); S.pace(true); phaseAttach(ctx, g)
            progress("REF", 90, ""); phaseSharedStrings(ctx, ssMap)
            phaseRefs(ctx, g, function(key) local idx = refMap[key]; return (idx and g.included[idx]) and g.inst[idx] or nil end)
            return g
        end

        local function sortedServiceList(counts)
            local list = {}; for name, c in pairs(counts or {}) do list[#list + 1] = {name = name, count = c} end
            sort(list, function(a, b) if a.count ~= b.count then return a.count > b.count end; return a.name < b.name end)
            return list
        end
        S.sortedServiceList = sortedServiceList

        function S.buildReport(res)
            local L = {}; local function add(s) L[#L + 1] = s end
            add("RBXL IMPORT REPORT"); add(string.rep("=", 44))
            add("File       : " .. tostring(res.fileName or "?"))
            add("Format     : " .. tostring(res.format or "?") .. (res.compression and (" / " .. res.compression) or ""))
            add("Status     : " .. (res.cancelled and "DIBATALKAN" or (res.ok and "SELESAI" or ("GAGAL - " .. tostring(res.err)))))
            add(format("Durasi     : %.1f detik", res.seconds or 0)); add("")
            add(format("Instance dibuat      : %d", res.created or 0))
            add(format("Digabung ke existing : %d", res.merged or 0))
            add(format("Placeholder (Folder) : %d", res.placeholders or 0))
            add(format("Terpasang ke game    : %d", res.attached or 0))
            add(format("Properti terpasang   : %d", res.propsSet or 0))
            add(format("Properti gagal       : %d", res.propsFailed or 0))
            add(format("Script / Tags / Attr : %d / %d / %d", res.scripts or 0, res.tags or 0, res.attrs or 0))
            add(format("Ref terpasang/hilang : %d / %d", res.refsSet or 0, res.refsMissing or 0))
            return concat(L, "\n")
        end

        function S.runImport(data, opts)
            opts = opts or {}
            if type(data) == "table" then local holder = data; data = holder.data; holder.data = nil end
            local t0, ctx = clock(), S.newCtx(opts)
            local result = {ok = false, fileName = opts.FileName}
            sess = {budget = opts.Budget or 0.010, cancel = opts.Cancel, yield = opts.Yield, sliceStart = clock(), stage = "BACA", pct = 0, detail = ""}
            sess.report = function() if opts.OnProgress then pcall(opts.OnProgress, sess.stage, sess.pct, sess.detail) end end
            ctx.repair = (opts.RepairAssets ~= false)
            if opts.StudioLite ~= false then ctx.sl = S.slEnv() end
            if ctx.sl then local okh, hs = pcall(S.installHooks); ctx.hooks = okh and hs or nil end
            local ok, err = pcall(function()
                progress("BACA", 0, "")
                local fmt = S.detectFormat(sub(data, 1, 600))
                if not fmt then error("Format file tidak dikenali (bukan .rbxl/.rbxlx/.rbxm/.rbxmx)", 0) end
                result.format = fmt
                if fmt == "binary" then
                    local fb, flen = buffer.fromstring(data), #data; data = nil
                    local bin = S.binOpen(fb, flen); result.compression = bin.compression
                    progress("BACA", 2, "struktur"); S.pace(true)
                    local model = S.binLoad(bin); progress("BACA", 10, ""); S.pace(true)
                    runBinary(ctx, model); result.skipped = ctx.skippedProps
                else result.compression = "XML"; runXml(ctx, data) end
                progress("SCRIPT", 93, ""); S.phaseScripts(ctx, function(i, n) progress("SCRIPT", 93 + 3 * (i / n), i .. "/" .. n) end)
                progress("ASET", 95, ""); S.phaseAssetVerify(ctx, function(i, n) progress("ASET", 95 + (i / n), i .. "/" .. n) end)
                progress("ASET", 96, ""); S.phaseAssets(ctx, function(i, n) progress("ASET", 96 + 2 * (i / n), i .. "/" .. n) end)
                progress("PULIH", 98, ""); restoreAnchors(ctx); progress("SELESAI", 100, "")
            end)
            if sess then sess.finishing = true end
            pcall(restoreAnchors, ctx)
            local st = ctx.stats
            result.ok, result.cancelled = ok, (not ok) and err == CANCEL
            if not ok and not result.cancelled then result.err = tostring(err) end
            result.seconds = clock() - t0
            result.created, result.merged, result.placeholders = st.created, st.merged, st.placeholders
            result.attached, result.propsSet, result.propsFailed = st.attached or 0, st.propsSet, st.propsFailed
            result.scripts, result.tags, result.attrs = st.scripts, st.tags, st.attrs
            result.refsSet, result.refsMissing = st.refsSet or 0, st.refsMissing or 0
            result.services = sortedServiceList(ctx.serviceCounts)
            result.report = S.buildReport(result)
            sess = nil
            return result
        end

        function S.runAnalyze(data, opts)
            opts = opts or {}
            if type(data) == "table" then local holder = data; data = holder.data; holder.data = nil end
            sess = {budget = opts.Budget or 0.010, cancel = opts.Cancel, yield = opts.Yield, sliceStart = clock(), stage = "ANALISA", pct = 0, detail = ""}
            sess.report = function() if opts.OnProgress then pcall(opts.OnProgress, "ANALISA", sess.pct, "") end end
            local info = {size = #data}
            local ok, err = pcall(function()
                local fmt = S.detectFormat(sub(data, 1, 600))
                if not fmt then error("Format file tidak dikenali", 0) end
                info.format = fmt
                if fmt == "binary" then
                    local fb, flen = buffer.fromstring(data), #data; data = nil
                    local bin = S.binOpen(fb, flen)
                    info.compression, info.version, info.instCount, info.classCount = bin.compression, bin.version, bin.instCount, bin.classCount
                    local model = S.binLoad(bin); info.total, info.meta = model.count, model.meta
                else
                    info.compression = "XML"; local sc = S.xmlScan(data); info.total, info.instCount = sc.total, sc.total
                end
            end)
            sess = nil
            if not ok then info.err = (err == CANCEL) and "dibatalkan" or tostring(err) end
            return info
        end
    end

    local M = {
        version = "1.0-standalone",
        EXT = {rbxl = true, rbxlx = true},
        EXT_MODEL = {rbxm = true, rbxmx = true},
        BLOCKED = {rbxm = true, rbxmx = true},
    }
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
    M.buildReport = S.buildReport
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
        local rf = S.X.readfile or readfile; if not rf then return nil, "readfile tidak tersedia di executor ini" end
        local ok, data = pcall(rf, path)
        return (ok and type(data) == "string") and data or nil, (not ok or type(data) ~= "string") and tostring(data) or nil
    end
    function M.setEnv(t)
        for k, v in pairs(t or {}) do if type(v) == "function" then S.X[k] = v end end
    end
    M.S = S
    return M
end)()

pcall(function()
    RBXLImporter.setEnv({
        listfiles = listfiles, isfolder = isfolder, readfile = readfile, writefile = writefile,
        sethiddenproperty = getFn("sethiddenproperty"), gethiddenproperty = getFn("gethiddenproperty"),
        hookmetamethod = getFn("hookmetamethod"), getnamecallmethod = getFn("getnamecallmethod"),
        checkcaller = getFn("checkcaller"), newcclosure = getFn("newcclosure"), hookfunction = getFn("hookfunction"),
        getrenv = getFn("getrenv"), getgenv = getFn("getgenv"),
        getcustomasset = getFn("getcustomasset") or getFn("getsynasset"), delfile = getFn("delfile"),
        setscriptable = getFn("setscriptable"), isscriptable = getFn("isscriptable"),
        setthreadidentity = getFn("setthreadidentity") or getFn("set_thread_identity") or getFn("setidentity") or getFn("setthreadcontext") or getFn("set_thread_context"),
        getthreadidentity = getFn("getthreadidentity") or getFn("get_thread_identity") or getFn("getidentity") or getFn("getthreadcontext") or getFn("get_thread_context"),
    })
end)

ENV.RBXLImporter = RBXLImporter
return RBXLImporter
