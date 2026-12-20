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
local VERSION = "v20.0"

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
--   RBXM PARSER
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
    if type(readfile) ~= "function" then return nil end
    local ok, d = pcall(readfile, p)
    return (ok and type(d) == "string") and d or nil
end

local function loadFile(fileInfo)
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then
        return false, "readfile gagal"
    end

    local sourceMap = {}
    local ok, sources = pcall(parseRBXMForSources, data)
    if ok and type(sources) == "table" then sourceMap = sources end

    if type(getcustomasset) == "function" then
        local ok1, aid = pcall(getcustomasset, fileInfo.path)
        if ok1 and aid then
            local ok2, objs = pcall(function() return game:GetObjects(aid) end)
            if ok2 and objs and #objs > 0 then
                return true, insertObjects(objs, sourceMap) .. " object(s) loaded"
            end
        end
    end

    local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
    if ok3 and o3 and #o3 > 0 then
        return true, insertObjects(o3, sourceMap) .. " object(s) loaded"
    end

    return false, "Semua metode load gagal"
end

-- ════════════════════════════════
--   RBXL ENGINE (Metode Terpisah — Lengkap)
-- ════════════════════════════════
local RBXLCore = (function()
    if type(buffer) ~= "table" or type(buffer.create) ~= "function" or type(bit32) ~= "table" then
        return nil
    end

    local floor = math.floor
    local band, rshift, lshift, rrotate = bit32.band, bit32.rshift, bit32.lshift, bit32.rrotate
    local readu8, readu16, readi16, readu32, readi32 = buffer.readu8, buffer.readu16, buffer.readi16, buffer.readu32, buffer.readi32
    local readf32, readf64, readstring = buffer.readf32, buffer.readf64, buffer.readstring
    local writeu8, bcopy, bfill, bcreate = buffer.writeu8, buffer.copy, buffer.fill, buffer.create
    local wu32 = buffer.writeu32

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

    local function lz4Decompress(src, sOff, sLen, dLen, stopAt)
        local cap = (stopAt and stopAt < dLen) and stopAt or dLen
        local dst = bcreate(cap > 0 and cap or 1)
        local sp, sEnd, dp = sOff, sOff + sLen, 0
        while sp < sEnd do
            local token = readu8(src, sp); sp = sp + 1
            local lit = rshift(token, 4)
            if lit == 15 then
                local b
                repeat b = readu8(src, sp); sp = sp + 1; lit = lit + b until b ~= 255
            end
            if lit > 0 then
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
            if off == 0 or off > dp then error("LZ4 offset invalid", 0) end
            local ml = band(token, 15)
            if ml == 15 then
                local b
                repeat b = readu8(src, sp); sp = sp + 1; ml = ml + b until b ~= 255
            end
            ml = ml + 4
            if dp + ml >= cap and cap < dLen then
                copyMatch(dst, dp, off, cap - dp)
                return dst
            end
            copyMatch(dst, dp, off, ml)
            dp = dp + ml
        end
        return dst
    end

    local function highbit(x)
        local n = 0
        while x > 1 do x = rshift(x, 1); n = n + 1 end
        return n
    end

    local LL_BASE, LL_BITS, ML_BASE, ML_BITS = {}, {}, {}, {}
    for i = 0, 15 do LL_BASE[i] = i; LL_BITS[i] = 0 end
    local lb = {16,18,20,22,24,28,32,40,48,64,128,256,512,1024,2048,4096,8192,16384,32768,65536}
    local lbits = {1,1,1,1,2,2,3,3,4,6,7,8,9,10,11,12,13,14,15,16}
    for i = 1, 20 do LL_BASE[15 + i] = lb[i]; LL_BITS[15 + i] = lbits[i] end
    for i = 0, 31 do ML_BASE[i] = i + 3; ML_BITS[i] = 0 end
    local mb = {35,37,39,41,43,47,51,59,67,83,99,131,259,515,1027,2051,4099,8195,16387,32771,65539}
    local mbits = {1,1,1,1,2,2,3,3,4,4,5,7,8,9,10,11,12,13,14,15,16}
    for i = 1, 21 do ML_BASE[31 + i] = mb[i]; ML_BITS[31 + i] = mbits[i] end

    local LL_DEFAULT = {[0]=4,3,2,2,2,2,2,2,2,2,2,2,2,1,1,1,2,2,2,2,2,2,2,2,2,3,2,1,1,1,1,1,-1,-1,-1,-1}
    local OF_DEFAULT = {[0]=1,1,1,1,1,1,2,2,2,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,-1,-1,-1,-1,-1}
    local ML_DEFAULT = {[0]=1,4,3,2,2,2,2,2,2}
    for i = 9, 45 do ML_DEFAULT[i] = 1 end
    for i = 46, 52 do ML_DEFAULT[i] = -1 end

    local function buildFSE(norm, maxSym, al)
        local size = lshift(1, al)
        local symAt, nextState, high = {}, {}, size - 1
        for s = 0, maxSym do
            local c = norm[s] or 0
            if c == -1 then symAt[high] = s; high = high - 1; nextState[s] = 1 else nextState[s] = c end
        end
        local step, mask, pos = rshift(size, 1) + rshift(size, 3) + 3, size - 1, 0
        for s = 0, maxSym do
            for _ = 1, (norm[s] or 0) do
                symAt[pos] = s
                pos = band(pos + step, mask)
                while pos > high do pos = band(pos + step, mask) end
            end
        end
        local sym, nb, base = {}, {}, {}
        for u = 0, size - 1 do
            local s = symAt[u]
            local ns = nextState[s]; nextState[s] = ns + 1
            local bits = al - highbit(ns)
            sym[u + 1], nb[u + 1], base[u + 1] = s, bits, lshift(ns, bits) - size
        end
        return {al = al, sym = sym, nb = nb, base = base}
    end

    local PREDEF = {}
    local function predefined(k)
        if PREDEF[k] then return PREDEF[k] end
        if k == "ll" then PREDEF[k] = buildFSE(LL_DEFAULT, 35, 6)
        elseif k == "of" then PREDEF[k] = buildFSE(OF_DEFAULT, 28, 5)
        else PREDEF[k] = buildFSE(ML_DEFAULT, 52, 6) end
        return PREDEF[k]
    end

    local function rleTable(sym) return {al = 0, sym = {sym}, nb = {0}, base = {0}} end

    local function fwdBits(src, pos, bitPos, n, limit)
        local p, sh = pos + rshift(bitPos, 3), band(bitPos, 7)
        local b0 = (p < limit) and readu8(src, p) or 0
        local b1 = (p + 1 < limit) and readu8(src, p + 1) or 0
        local b2 = (p + 2 < limit) and readu8(src, p + 2) or 0
        return band(rshift(b0 + b1 * 256 + b2 * 65536, sh), MASK[n])
    end

    local function readFSE(src, pos, limit, maxSym, maxAL)
        local al = fwdBits(src, pos, 0, 4, limit) + 5
        if al > maxAL then error("ZSTD FSE AL too large", 0) end
        local bitPos, remaining, threshold, nbBits = 4, lshift(1, al) + 1, lshift(1, al), al + 1
        local norm, sym, prev0 = {}, 0, false
        while remaining > 1 and sym <= maxSym do
            if prev0 then
                local rep
                repeat rep = fwdBits(src, pos, bitPos, 2, limit); bitPos = bitPos + 2; sym = sym + rep until rep ~= 3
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
            norm[sym] = count; sym = sym + 1; prev0 = (count == 0)
            while remaining < threshold do nbBits = nbBits - 1; threshold = rshift(threshold, 1) end
        end
        return buildFSE(norm, sym - 1, al), pos + rshift(bitPos + 7, 3)
    end

    local function initBack(buf, start, size)
        local last = readu8(buf, start + size - 1); local hb = 7
        while band(rshift(last, hb), 1) == 0 do hb = hb - 1 end
        return (size - 1) * 8 + hb
    end

    local function readBack(buf, start, bp, n)
        if n == 0 then return 0, bp end
        local lo = bp - n
        if lo >= 0 then
            local p, sh = start + rshift(lo, 3), band(lo, 7)
            local need = sh + n
            local v = readu8(buf, p)
            if need > 8 then v = v + readu8(buf, p + 1) * 256 end
            if need > 16 then v = v + readu8(buf, p + 2) * 65536 end
            if need > 24 then v = v + readu8(buf, p + 3) * 16777216 end
            if need <= 32 then return band(rshift(v, sh), MASK[n]), lo end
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
        local bp = initBack(buf, sStart, sSize)
        local al, sym, nbA, baseA = tab.al, tab.sym, tab.nb, tab.base
        local s1, s2
        s1, bp = readBack(buf, sStart, bp, al)
        s2, bp = readBack(buf, sStart, bp, al)
        local weights, nw, v = {}, 0
        while true do
            weights[nw] = sym[s1 + 1]; nw = nw + 1
            v, bp = readBack(buf, sStart, bp, nbA[s1 + 1]); s1 = baseA[s1 + 1] + v
            if bp < 0 then weights[nw] = sym[s2 + 1]; nw = nw + 1; break end
            weights[nw] = sym[s2 + 1]; nw = nw + 1
            v, bp = readBack(buf, sStart, bp, nbA[s2 + 1]); s2 = baseA[s2 + 1] + v
            if bp < 0 then weights[nw] = sym[s1 + 1]; nw = nw + 1; break end
        end
        return weights, nw
    end

    local function huffFromWeights(weights, nw)
        local total = 0
        for i = 0, nw - 1 do
            local w = weights[i]
            if w > 0 then total = total + lshift(1, w - 1) end
        end
        local maxBits = highbit(total) + 1
        local left = lshift(1, maxBits) - total
        weights[nw] = highbit(left) + 1
        local ns = nw + 1
        local rankCount, rankStart = {}, {}
        for w = 1, maxBits do rankCount[w] = 0 end
        for i = 0, ns - 1 do local w = weights[i]; if w > 0 then rankCount[w] = rankCount[w] + 1 end end
        local acc = 0
        for w = 1, maxBits do rankStart[w] = acc; acc = acc + rankCount[w] * lshift(1, w - 1) end
        local hsym, hnb = {}, {}
        for i = 0, ns - 1 do
            local w = weights[i]
            if w > 0 then
                local len, st, nb = lshift(1, w - 1), rankStart[w], maxBits + 1 - w
                for u = st, st + len - 1 do hsym[u + 1], hnb[u + 1] = i, nb end
                rankStart[w] = st + len
            end
        end
        return {maxBits = maxBits, sym = hsym, nb = hnb}
    end

    local function readHuffTree(buf, pos)
        local hb = readu8(buf, pos)
        if hb >= 128 then
            local nw = hb - 127; local weights = {}
            for i = 0, nw - 1 do
                local byte = readu8(buf, pos + 1 + rshift(i, 1))
                weights[i] = (band(i, 1) == 0) and rshift(byte, 4) or band(byte, 15)
            end
            return huffFromWeights(weights, nw), 1 + rshift(nw + 1, 1)
        end
        local weights, nw = decodeFSEWeights(buf, pos + 1, hb)
        return huffFromWeights(weights, nw), 1 + hb
    end

    local function decodeHuffStream(buf, start, size, huff, out, outOff, count)
        local bp, maxBits, hsym, hnb = initBack(buf, start, size), huff.maxBits, huff.sym, huff.nb
        local mask = MASK[maxBits]
        for i = 0, count - 1 do
            local lo = bp - maxBits; local v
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
            local v0, v1 = readu32(buf, pos), readu8(buf, pos + 4)
            hdr = 5; regen = band(rshift(v0, 4), 262143); comp = rshift(v0, 22) + v1 * 1024; nstreams = 4
        end
        local sStart, sSize = pos + hdr, comp
        local huff = ctx.huff
        if ltype == 2 then
            local used
            huff, used = readHuffTree(buf, sStart)
            sStart = sStart + used; sSize = comp - used; ctx.huff = huff
        end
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
        local t = ctx[kind]
        if mode == 0 then t = predefined(kind)
        elseif mode == 1 then t = rleTable(readu8(buf, pos)); pos = pos + 1
        elseif mode == 2 then t, pos = readFSE(buf, pos, limit, maxSym, maxAL) end
        ctx[kind] = t
        return t, pos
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
            local sLL, sOF, sML
            sLL, bp = readBack(buf, sStart, bp, ll.al)
            sOF, bp = readBack(buf, sStart, bp, of.al)
            sML, bp = readBack(buf, sStart, bp, ml.al)
            local rep1, rep2, rep3 = ctx.rep1, ctx.rep2, ctx.rep3
            for i = 1, nbSeq do
                local ofCode, mlCode, llCode = of.sym[sOF + 1], ml.sym[sML + 1], ll.sym[sLL + 1]
                local v, ofv
                v, bp = readBack(buf, sStart, bp, ofCode); ofv = POW2[ofCode] + v
                local mlen
                v, bp = readBack(buf, sStart, bp, ML_BITS[mlCode]); mlen = ML_BASE[mlCode] + v
                local llen
                v, bp = readBack(buf, sStart, bp, LL_BITS[llCode]); llen = LL_BASE[llCode] + v
                local off
                if ofv > 3 then
                    off = ofv - 3
                    rep3, rep2, rep1 = rep2, rep1, off
                elseif llen == 0 then
                    if ofv == 1 then off = rep2; rep3, rep2, rep1 = rep2, rep1, off
                    elseif ofv == 2 then off = rep3; rep3, rep2, rep1 = rep2, rep1, off
                    else off = rep1 - 1; rep3, rep2, rep1 = rep2, rep1, off end
                else
                    if ofv == 1 then off = rep1
                    elseif ofv == 2 then off = rep2; rep3, rep2, rep1 = rep2, rep1, off
                    else off = rep3; rep3, rep2, rep1 = rep2, rep1, off end
                end
                if llen > 0 then
                    bcopy(dst, dp, litBuf, litOff + lp, llen)
                    lp = lp + llen; dp = dp + llen
                end
                copyMatch(dst, dp, off, mlen)
                dp = dp + mlen
                if i < nbSeq then
                    v, bp = readBack(buf, sStart, bp, ll.nb[sLL + 1]); sLL = ll.base[sLL + 1] + v
                    v, bp = readBack(buf, sStart, bp, ml.nb[sML + 1]); sML = ml.base[sML + 1] + v
                    v, bp = readBack(buf, sStart, bp, of.nb[sOF + 1]); sOF = of.base[sOF + 1] + v
                end
            end
            ctx.rep1, ctx.rep2, ctx.rep3 = rep1, rep2, rep3
        end
        local rest = litLen - lp
        if rest > 0 then bcopy(dst, dp, litBuf, litOff + lp, rest); dp = dp + rest end
        return dp
    end

    local function zstdDecompress(src, sOff, sLen, dLen, stopAt)
        local buf = bcreate(sLen + 8); bcopy(buf, 0, src, sOff, sLen)
        if stopAt and stopAt + 131072 < dLen then dLen = stopAt + 131072 end
        local dst = bcreate(dLen > 0 and dLen or 1); local pos, dp = 0, 0
        while pos + 4 <= sLen and dp < dLen do
            local magic = readu32(buf, pos)
            if magic == 4247762216 then
                local fhd = readu8(buf, pos + 4); pos = pos + 5
                local fcsFlag, single, hasSum, didFlag = rshift(fhd, 6), band(rshift(fhd, 5), 1), band(rshift(fhd, 2), 1), band(fhd, 3)
                if single == 0 then pos = pos + 1 end
                if didFlag == 1 then pos = pos + 1 elseif didFlag == 2 then pos = pos + 2 elseif didFlag == 3 then pos = pos + 4 end
                if fcsFlag == 0 then if single == 1 then pos = pos + 1 end
                elseif fcsFlag == 1 then pos = pos + 2
                elseif fcsFlag == 2 then pos = pos + 4
                else pos = pos + 8 end
                local ctx = {rep1 = 1, rep2 = 4, rep3 = 8}
                while true do
                    local h = readu8(buf, pos) + readu8(buf, pos + 1) * 256 + readu8(buf, pos + 2) * 65536; pos = pos + 3
                    local last, btype, bsize = band(h, 1), band(rshift(h, 1), 3), rshift(h, 3)
                    if btype == 0 then bcopy(dst, dp, buf, pos, bsize); dp = dp + bsize; pos = pos + bsize
                    elseif btype == 1 then if bsize > 0 then bfill(dst, dp, readu8(buf, pos), bsize) end; dp = dp + bsize; pos = pos + 1
                    elseif btype == 2 then dp = decodeBlock(buf, pos, pos + bsize, dst, dp, dLen, ctx); pos = pos + bsize end
                    if last == 1 then break end
                end
                if hasSum == 1 then pos = pos + 4 end
            else break end
        end
        return dst
    end

    local function decompressChunk(src, sOff, sLen, dLen, stopAt)
        if sLen >= 4 and readu32(src, sOff) == 4247762216 then
            return zstdDecompress(src, sOff, sLen, dLen, stopAt)
        end
        return lz4Decompress(src, sOff, sLen, dLen, stopAt)
    end

    local SIG = "<roblox!\137\255\r\n\26\n"
    local F32 = bcreate(8)
    local function be32(cb, base, n, i)
        return ((readu8(cb, base + i) * 256 + readu8(cb, base + n + i)) * 256 + readu8(cb, base + 2 * n + i)) * 256 + readu8(cb, base + 3 * n + i)
    end
    local function rfloat(cb, base, n, i) wu32(F32, 0, rrotate(be32(cb, base, n, i), 1)); return readf32(F32, 0) end
    local function rint(cb, base, n, i) local v = be32(cb, base, n, i); local h = rshift(v, 1); return band(v, 1) == 1 and (-h - 1) or h end
    local function readRefs(buf, p, n) local arr, acc = {}, 0; for i = 0, n - 1 do acc = acc + rint(buf, p, n, i); arr[i + 1] = acc end; return arr end

    local G = {
        [0x01] = function(cb, p0, _, n) local offs, lens, p = {}, {}, p0; for i = 1, n do local l = readu32(cb, p); offs[i], lens[i], p = p + 4, l, p + 4 + l end; return function(i) return readstring(cb, offs[i + 1], lens[i + 1]) end end,
        [0x02] = function(cb, p0) return function(i) return readu8(cb, p0 + i) ~= 0 end end,
        [0x03] = function(cb, p0, _, n) return function(i) return rint(cb, p0, n, i) end end,
        [0x04] = function(cb, p0, _, n) return function(i) return rfloat(cb, p0, n, i) end end,
        [0x05] = function(cb, p0) return function(i) return readf64(cb, p0 + 8 * i) end end,
        [0x06] = function(cb, p0, _, n) return function(i) return UDim.new(rfloat(cb, p0, n, i), rint(cb, p0 + 4 * n, n, i)) end end,
        [0x07] = function(cb, p0, _, n) return function(i) return UDim2.new(rfloat(cb, p0, n, i), rint(cb, p0 + 8 * n, n, i), rfloat(cb, p0 + 4 * n, n, i), rint(cb, p0 + 12 * n, n, i)) end end,
        [0x0b] = function(cb, p0, _, n) return function(i) local ok, bc = pcall(BrickColor.new, be32(cb, p0, n, i)); return ok and bc or BrickColor.new(194) end end,
        [0x0c] = function(cb, p0, _, n) return function(i) return Color3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end,
        [0x0d] = function(cb, p0, _, n) return function(i) return Vector2.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i)) end end,
        [0x0e] = function(cb, p0, _, n) return function(i) return Vector3.new(rfloat(cb, p0, n, i), rfloat(cb, p0 + 4 * n, n, i), rfloat(cb, p0 + 8 * n, n, i)) end end,
        [0x10] = function(cb, p0, _, n)
            local ids, rots, p = {}, {}, p0
            for i = 1, n do local id = readu8(cb, p); p = p + 1; ids[i] = id; if id == 0 then rots[i] = p; p = p + 36 end end
            local pos = p
            return function(i)
                local x, y, z = rfloat(cb, pos, n, i), rfloat(cb, pos + 4 * n, n, i), rfloat(cb, pos + 8 * n, n, i)
                if ids[i + 1] == 0 then
                    local r = rots[i + 1]
                    return CFrame.new(x, y, z, readf32(cb, r), readf32(cb, r + 4), readf32(cb, r + 8), readf32(cb, r + 12), readf32(cb, r + 16), readf32(cb, r + 20), readf32(cb, r + 24), readf32(cb, r + 28), readf32(cb, r + 32))
                end
                return CFrame.new(x, y, z)
            end
        end,
        [0x12] = function(cb, p0, _, n) return function(i) return be32(cb, p0, n, i) end end,
        [0x13] = function(cb, p0, _, n) local arr, acc = {}, 0; for i = 0, n - 1 do acc = acc + rint(cb, p0, n, i); arr[i + 1] = acc end; return function(i) return arr[i + 1] end end,
        [0x1a] = function(cb, p0, _, n) return function(i) return Color3.fromRGB(readu8(cb, p0 + i), readu8(cb, p0 + n + i), readu8(cb, p0 + 2 * n + i)) end end,
    }

    local function importBinary(data, onProgress)
        local fb, flen = buffer.fromstring(data), #data
        if flen < 32 or readstring(fb, 0, 14) ~= SIG then return false, "Header RBXL binary tidak valid" end
        local chunks, pos = {}, 32
        while pos + 16 <= flen do
            local name = readstring(fb, pos, 4):gsub("%z.*$", "")
            local comp, unc = readu32(fb, pos + 4), readu32(fb, pos + 8)
            local dataOff = pos + 16; local dataLen = (comp == 0) and unc or comp
            if dataOff + dataLen > flen then break end
            chunks[#chunks + 1] = {name = name, comp = comp, unc = unc, off = dataOff, len = dataLen}
            pos = dataOff + dataLen
            if name == "END" then break end
        end

        local classes, classList, parent, kids, roots, nodeClass = {}, {}, {}, {}, {}, {}
        local prntChunk, propChunks = nil, {}
        for _, ch in ipairs(chunks) do
            if ch.name == "INST" then
                local b = ch.comp == 0 and fb or decompressChunk(fb, ch.off, ch.len, ch.unc)
                local o = ch.comp == 0 and ch.off or 0
                local cid = readu32(b, o); local nlen = readu32(b, o + 4); local cname = readstring(b, o + 8, nlen)
                local fmt = readu8(b, o + 8 + nlen); local count = readu32(b, o + 9 + nlen)
                local refs = readRefs(b, o + 13 + nlen, count)
                local cls = {id = cid, name = cname, isService = (fmt == 1), count = count, refs = refs}
                classes[cid] = cls; classList[#classList + 1] = cls
                for i = 1, count do nodeClass[refs[i] + 1] = cls end
            elseif ch.name == "PRNT" then prntChunk = ch
            elseif ch.name == "PROP" then propChunks[#propChunks + 1] = ch end
        end
        if prntChunk then
            local b = prntChunk.comp == 0 and fb or decompressChunk(fb, prntChunk.off, prntChunk.len, prntChunk.unc)
            local o = prntChunk.comp == 0 and prntChunk.off or 0
            local count = readu32(b, o + 1)
            local cr = readRefs(b, o + 5, count); local pr = readRefs(b, o + 5 + 4 * count, count)
            for i = 1, count do
                local c, p = cr[i] + 1, pr[i]
                if p < 0 then parent[c] = 0; roots[#roots + 1] = c
                else p = p + 1; parent[c] = p; kids[p] = kids[p] or {}; table.insert(kids[p], c) end
            end
        end

        local propsByCid = {}
        for _, ch in ipairs(propChunks) do
            local b = ch.comp == 0 and fb or decompressChunk(fb, ch.off, ch.len, ch.unc)
            local o = ch.comp == 0 and ch.off or 0
            local cid = readu32(b, o); local nlen = readu32(b, o + 4); local pname = readstring(b, o + 8, nlen); local tid = readu8(b, o + 8 + nlen)
            local cls = classes[cid]
            if cls and G[tid] then
                local ok, getter = pcall(G[tid], b, o + 9 + nlen, o + ch.unc, cls.count)
                if ok and getter then
                    propsByCid[cid] = propsByCid[cid] or {}
                    table.insert(propsByCid[cid], {name = pname, tid = tid, get = getter})
                end
            end
        end

        local instMap, attached = {}, 0
        for _, r in ipairs(roots) do
            local cls = nodeClass[r]
            if cls and cls.isService then
                local okS, svc = pcall(game.GetService, game, cls.name)
                if okS and svc then instMap[r] = svc end
            end
        end

        local totalCls = #classList
        for ci, cls in ipairs(classList) do
            local cols = propsByCid[cls.id] or {}
            for i = 0, cls.count - 1 do
                local refIdx = cls.refs[i + 1] + 1
                local inst = instMap[refIdx]
                if not inst then
                    local okI, created = pcall(Instance.new, cls.name)
                    if okI and created then inst = created; instMap[refIdx] = inst end
                end
                if inst then
                    for _, col in ipairs(cols) do
                        local val = col.get(i)
                        if col.name == "Source" and inst:IsA("LuaSourceContainer") and type(val) == "string" then
                            _G.MA_IMPORTER_SOURCES[inst] = val
                        elseif col.name ~= "Parent" then
                            pcall(function() inst[col.name] = val end)
                        end
                    end
                end
            end
            if onProgress and ci % 6 == 0 then
                onProgress(0.15 + 0.65 * (ci / math.max(1, totalCls)), "RBXL BUAT: " .. cls.name)
                task.wait()
            end
        end

        for refIdx, inst in pairs(instMap) do
            local pIdx = parent[refIdx]
            if pIdx and pIdx > 0 and instMap[pIdx] then
                pcall(function() inst.Parent = instMap[pIdx] end)
                attached += 1
            elseif (not pIdx or pIdx == 0) and not inst:IsA("Service") then
                pcall(function() inst.Parent = workspace end)
                attached += 1
            end
        end

        for _, inst in pairs(instMap) do
            if inst:IsA("LuaSourceContainer") then
                pcall(injectStudioLiteUI, inst, {})
            end
        end

        return true, attached .. " RBXL object(s) loaded"
    end

    local function importXml(data, onProgress)
        local count = 0
        for className, propsBlock in data:gmatch('<Item%s+class="([^"]+)"[^>]*>(.-)</Item>') do
            local okI, inst = pcall(Instance.new, className)
            if okI and inst then
                local name = propsBlock:match('<string%s+name="Name">([^<]*)</string>')
                if name then inst.Name = name end
                local src = propsBlock:match('<ProtectedString%s+name="Source"><!%[CDATA%[(.-)%]%]></ProtectedString>')
                    or propsBlock:match('<ProtectedString%s+name="Source">([^<]*)</ProtectedString>')
                if src and inst:IsA("LuaSourceContainer") then
                    _G.MA_IMPORTER_SOURCES[inst] = src
                    pcall(injectStudioLiteUI, inst, {})
                end
                inst.Parent = workspace
                count += 1
                if count % 25 == 0 then
                    if onProgress then onProgress(0.5, "RBXL XML: " .. count) end
                    task.wait()
                end
            end
        end
        if count == 0 then return false, "XML RBXL kosong / tidak didukung" end
        return true, count .. " RBXL XML object(s) loaded"
    end

    return {
        import = function(fileInfo, onProgress)
            local data = safeReadFile(fileInfo.path)
            if not data or #data == 0 then return false, "readfile gagal" end
            if data:sub(1, 8) == "<roblox!" then
                return importBinary(data, onProgress)
            elseif data:find("<roblox", 1, true) then
                return importXml(data, onProgress)
            end
            return false, "Format RBXL tidak dikenali"
        end
    }
end)()

local function loadRBXLFile(fileInfo, onProgress)
    if not RBXLCore then
        return false, "buffer/bit32 tidak tersedia"
    end
    return RBXLCore.import(fileInfo, onProgress)
end

-- ════════════════════════════════
--   FILE SCANNER (RBXM & RBXL terpisah)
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
    if n:match("%.rbx[lx]$") then return "RBXL" end
    return nil
end

local function looksFolder(p)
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
    "ZADataStorage/RBXM",
    "../workspace",
    ".",
    "",
}

local function scanDeep(folder, depth, results, seen, wantedType)
    if depth > 4 or seen[folder] then return end
    seen[folder] = true
    local list = safeListFiles(folder)
    if not list then return end

    for _, path in ipairs(list) do
        local name = getFileName(path)
        local ftype = getFileType(name)
        if ftype and (ftype == wantedType) and not seen[path] then
            seen[path] = true
            local raw = safeReadFile(path)
            table.insert(results, {
                name = name,
                path = path,
                ftype = ftype,
                folder = folder,
                sizeBytes = raw and #raw or 0,
            })
        elseif looksFolder(path) then
            scanDeep(path, depth + 1, results, seen, wantedType)
        end
    end
end

local function scanByType(wantedType)
    local results, seen = {}, {}
    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then
            scanDeep(p, 0, results, seen, wantedType)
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

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 360, 0, 386)
Panel.Position = UDim2.new(0.5, -180, 0.5, -193)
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
local modeSubLbl = lbl(mainCard, "RBXM METHOD (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 24)
tabBar.Position = UDim2.new(0, 12, 0, 42)
tabBar.BackgroundColor3 = C.bg2
tabBar.BorderSizePixel = 0
tabBar.ZIndex = 17
tabBar.Parent = mainCard
corner(tabBar, 6)
stroke(tabBar, C.border, 1)

local tabRBXM = mkBtn(tabBar, "RBXM", UDim2.new(0.5, -2, 1, -4), UDim2.new(0, 2, 0, 2), C.bg0, C.txt0, 9)
corner(tabRBXM, 5)
local tabRBXL = mkBtn(tabBar, "RBXL", UDim2.new(0.5, -2, 1, -4), UDim2.new(0.5, 0, 0, 2), C.bg2, C.txt2, 9)
corner(tabRBXL, 5)

local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 28)
leftSearchRow.Position = UDim2.new(0, 12, 0, 72)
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

local leftFileScroll = Instance.new("ScrollingFrame")
leftFileScroll.Size = UDim2.new(1, -24, 0, 132)
leftFileScroll.Position = UDim2.new(0, 12, 0, 106)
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

local scanBtn = mkBtn(mainCard, "SCAN", UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 0, 244), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 88)
progContainer.Position = UDim2.new(0, 12, 0, 286)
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

local activeTab = "RBXM"
local allFileCards = {}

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
    pathLbl.Text = fileInfo.path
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
            local ok, msg
            if fileInfo.ftype == "RBXL" then
                ok, msg = loadRBXLFile(fileInfo, function(pct, detail)
                    setProgress(pct, detail)
                end)
            else
                ok, msg = loadFile(fileInfo)
            end

            if ok then
                selBtn.Text = "DONE"
                selBtn.TextColor3 = C.ok
                selBtn.BackgroundColor3 = Color3.fromRGB(225, 245, 235)
                totalLoaded += 1
                statusInfo.Text = "LOADED: " .. tostring(totalLoaded)
                setProgress(1, msg)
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

local function switchTab(tabName)
    activeTab = tabName
    local isRBXM = (tabName == "RBXM")
    tabRBXM.BackgroundColor3 = isRBXM and C.bg0 or C.bg2
    tabRBXM.TextColor3 = isRBXM and C.txt0 or C.txt2
    tabRBXL.BackgroundColor3 = (not isRBXM) and C.bg0 or C.bg2
    tabRBXL.TextColor3 = (not isRBXM) and C.txt0 or C.txt2
    modeSubLbl.Text = (isRBXM and "RBXM METHOD" or "RBXL METHOD") .. " (" .. VERSION .. ")"

    for _, c in ipairs(leftFileScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    allFileCards = {}
    leftEmptyLbl.Visible = true
    leftEmptyLbl.Text = "Tekan SCAN untuk mencari file ." .. string.lower(tabName)
    setProgress(0, "READY — " .. tabName .. " MODE", 0, 0)
    progText.TextColor3 = C.txt0
end

tabRBXM.MouseButton1Click:Connect(function() switchTab("RBXM") end)
tabRBXL.MouseButton1Click:Connect(function() switchTab("RBXL") end)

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

scanBtn.MouseButton1Click:Connect(function()
    if not scanBtn.Active then return end
    scanBtn.Text = "SCANNING..."
    scanBtn.TextColor3 = C.txt1
    scanBtn.Active = false
    progText.TextColor3 = C.warn

    setProgress(0.1, "SCANNING " .. activeTab .. "...", 0, 0)

    for _, c in ipairs(leftFileScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    allFileCards = {}
    leftEmptyLbl.Visible = true
    leftEmptyLbl.Text = "Memindai folder ." .. string.lower(activeTab) .. "..."
    totalLoaded = 0
    statusInfo.Text = "LOADED: 0"

    task.spawn(function()
        setProgress(0.35, "SCANNING 35%...", 0, 0)
        task.wait(0.1)
        setProgress(0.65, "SCANNING 65%...", 0, 0)
        task.wait(0.1)

        local found = scanByType(activeTab)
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
            leftEmptyLbl.Text = "Tidak ditemukan file ." .. string.lower(activeTab)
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

togglePanel(false)
print("[IKYY Studio] RBXM + RBXL Importer " .. VERSION .. " loaded!")
-- ====by ikyy
