-- BY IKYY
local SOURCE_CODE = [==[
--[[
╔══════════════════════════════════════════════════════╗
║       VNY STUDIO  —  RBXM Importer                  ║
║       Delta Executor  |  by VNY Studio System       ║
║       v20.0 (Refactored by IKYY)                     ║
╚══════════════════════════════════════════════════════╝
]]

if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- ════════════════════════════════
--   PLACE ID GATE (0 = Semua Place)
-- ════════════════════════════════
local ALLOWED_PLACE_ID = 0

if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
    warn("[VNY Importer] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
    return
end

-- ════════════════════════════════
--   SERVICES
-- ════════════════════════════════
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService       = game:GetService("HttpService")
local InsertService     = game:GetService("InsertService")
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v20.0"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}

-- ════════════════════════════════
--   PALETTE (Pure Black & Dark Blue — VNY Style)
-- ════════════════════════════════
local C = {
    bg0        = Color3.fromRGB(5,   5,   5),
    bg1        = Color3.fromRGB(10,  10,  10),
    bg2        = Color3.fromRGB(15,  15,  15),
    bg3        = Color3.fromRGB(20,  20,  20),
    bg4        = Color3.fromRGB(28,  28,  28),
    border     = Color3.fromRGB(45,  80,  160),
    borderHi   = Color3.fromRGB(70,  120, 200),
    borderGlow = Color3.fromRGB(60,  100, 180),
    darkBlue   = Color3.fromRGB(20,  40,  95),
    darkBlueH  = Color3.fromRGB(35,  65,  140),
    txt0       = Color3.fromRGB(240, 240, 240),
    txt1       = Color3.fromRGB(180, 180, 180),
    txt2       = Color3.fromRGB(110, 110, 110),
    txt3       = Color3.fromRGB(55,  55,  55),
    hiWhite    = Color3.fromRGB(255, 255, 255),
    ok         = Color3.fromRGB(100, 200, 150),
    warn       = Color3.fromRGB(220, 180, 80),
}

-- ════════════════════════════════
--   STATE
-- ════════════════════════════════
local allFiles    = {}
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
    for i = 1, count do
        o[i] = basicTypes.Int32(s)
    end
    return o
end

function basicTypes.Int64Array(b, count)
    if count < 1 then return {} end
    local o = table.create(count)
    local s = basicTypes.InterleaveArrayWithSize(b, count, 8)
    for i = 1, count do
        o[i] = basicTypes.Int64(s)
    end
    return o
end

function basicTypes.RbxF32Array(b, count)
    if count < 1 then return {} end
    local o = table.create(count)
    local s = basicTypes.InterleaveArrayWithSize(b, count, 4)
    for i = 1, count do
        o[i] = basicTypes.Float32(s)
    end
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

        if outLen >= decLen or is.Offset + 2 > is.Length then
            break
        end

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

    rb:readNumber("<i4") -- classCount
    rb:readNumber("<i4") -- instCount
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
        if not valid[header] then
            return sources, "Invalid chunk"
        end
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
        if buf:read(1) == "\1" then
            return sources, "Contains services"
        end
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
            if string.byte(buf:read(1, false) or "\0") == 0x1E then
                buf:seek(1)
            end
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
                if child and parent then
                    table.insert(parent.Children, child)
                end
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
        realSource = "-- [VNY Importer] Source tidak ditemukan."
    end

    _G.MA_IMPORTER_SOURCES[scr] = realSource
    local UI_TEXT = realSource
    if #UI_TEXT > 150000 then
        UI_TEXT = "-- [VNY Importer] Source terlalu panjang.\n\n"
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
        if d:IsA("LuaSourceContainer") then
            table.insert(list, d)
        end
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
            local oa = obj.Anchored
            local oc = obj.CanCollide
            obj.Anchored = true
            if obj:GetAttribute("SL_Anchored") == nil then
                obj:SetAttribute("SL_Anchored", oa)
            end
            if obj:GetAttribute("SL_CanCollide") == nil then
                obj:SetAttribute("SL_CanCollide", oc)
            end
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

local SVC_MAP = {
    Workspace = workspace,
    ReplicatedStorage = ReplicatedStorage,
    ReplicatedFirst = game:GetService("ReplicatedFirst"),
    StarterGui = game:GetService("StarterGui"),
    StarterPack = game:GetService("StarterPack"),
    StarterPlayer = game:GetService("StarterPlayer"),
    Lighting = game:GetService("Lighting"),
    SoundService = game:GetService("SoundService"),
    ServerScriptService = _G.sss or ReplicatedStorage,
    ServerStorage = _G.ss or ReplicatedStorage,
    Teams = ReplicatedStorage,
    Chat = ReplicatedStorage,
}

local function insertObjects(objects, isRbxl, sourceMap)
    local count = 0
    for _, obj in ipairs(objects) do
        pcall(function()
            local target = (isRbxl and (SVC_MAP[obj.ClassName] or SVC_MAP[obj.Name])) or workspace
            if target == workspace and obj:IsA("Service") then
                target = ReplicatedStorage
            end
            if isRbxl and target ~= workspace then
                for _, ch in ipairs(obj:GetChildren()) do
                    pcall(function()
                        ch.Parent = target
                        injectAllScripts(ch, sourceMap)
                        ApplyStudioLiteProperties(ch)
                        LoadAssetsToSLServer(ch)
                        count += 1
                    end)
                    task.wait(0.01)
                end
            else
                obj.Parent = target
                injectAllScripts(obj, sourceMap)
                ApplyStudioLiteProperties(obj)
                LoadAssetsToSLServer(obj)
                count += 1
            end
        end)
    end
    return count
end

local function safeReadFile(p)
    if not readfile then return nil end
    local ok, d = pcall(readfile, p)
    return ok and d or nil
end

local function loadFile(fileInfo)
    local isRbxl = fileInfo.ftype == "RBXL"
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then
        return false, "readfile gagal"
    end

    local sourceMap = {}
    if not isRbxl then
        local ok, sources = pcall(parseRBXMForSources, data)
        if ok and type(sources) == "table" then
            sourceMap = sources
        end
    end

    if isRbxl then
        if getcustomasset then
            local ok1, aid = pcall(getcustomasset, fileInfo.path)
            if ok1 and aid then
                local ok2, objs = pcall(function() return game:GetObjects(aid) end)
                if ok2 and objs and #objs > 0 then
                    local count = insertObjects(objs, isRbxl, sourceMap)
                    return true, count .. " object(s) loaded from RBXL"
                end
            end
        end

        local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
        if ok3 and o3 and #o3 > 0 then
            local count = insertObjects(o3, isRbxl, sourceMap)
            return true, count .. " object(s) loaded from RBXL"
        end

        if InsertService then
            local assetId = fileInfo.path:match("%d+")
            if assetId then
                local ok4, obj = pcall(function() return InsertService:LoadAsset(tonumber(assetId)) end)
                if ok4 and obj then
                    local count = insertObjects({ obj }, isRbxl, sourceMap)
                    return true, count .. " object(s) loaded from RBXL"
                end
            end
        end

        return false, "RBXL gagal dimuat di executor ini"
    end

    if getcustomasset then
        local ok1, aid = pcall(getcustomasset, fileInfo.path)
        if ok1 and aid then
            local ok2, objs = pcall(function() return game:GetObjects(aid) end)
            if ok2 and objs and #objs > 0 then
                return true, insertObjects(objs, isRbxl, sourceMap) .. " object(s) loaded"
            end
        end
    end

    local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
    if ok3 and o3 and #o3 > 0 then
        return true, insertObjects(o3, isRbxl, sourceMap) .. " object(s) loaded"
    end

    return false, "Semua metode load gagal"
end

-- ════════════════════════════════
--   FILE SCANNER
-- ════════════════════════════════
local function safeListFiles(p)
    if not listfiles then return nil end
    local ok, f = pcall(listfiles, p)
    return ok and type(f) == "table" and f or nil
end

local function getFileName(p)
    return tostring(p):match("([^/\\]+)$") or tostring(p)
end

local function getFileType(n)
    n = tostring(n):lower()
    if n:match("%.rbxlx?$") then
        return "RBXL"
    elseif n:match("%.rbxmx?$") then
        return "RBXM"
    end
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
    "../workspace",
    ".",
    "",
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
            local sizeBytes = 0
            local raw = safeReadFile(path)
            if type(raw) == "string" then
                sizeBytes = #raw
            end
            table.insert(results, {
                name = name,
                path = path,
                ftype = ftype,
                folder = folder,
                sizeBytes = sizeBytes,
            })
        elseif looksFolder(path) then
            scanDeep(path, depth + 1, results, seen)
        end
    end
end

local function scanAll()
    local results, seen = {}, {}
    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then
            scanDeep(p, 0, results, seen)
        end
    end
    return results
end

-- ════════════════════════════════
--   DESTROY OLD GUI
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

-- ════════════════════════════════
--   BUILD GUI
-- ════════════════════════════════
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "VNY_Importer"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = p
    return c
end

local function glow(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.borderGlow
    s.Thickness = (th or 1) + 1.5
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Transparency = 0.6
    s.Parent = p
    return s
end

local function stroke(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.border
    s.Thickness = th or 2
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = p

    local gradient = Instance.new("UIGradient")
    gradient.Name = "VNYShimmer"
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(30,  60,  140)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(50,  90,  180)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(100, 150, 255)),
        ColorSequenceKeypoint.new(0.6, Color3.fromRGB(50,  90,  180)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(30,  60,  140)),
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
    gradient.Name = "VNYBtnShimmer"
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,    Color3.fromRGB(15, 30,  70)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(25, 50,  110)),
        ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(55, 100, 200)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(25, 50,  110)),
        ColorSequenceKeypoint.new(1,    Color3.fromRGB(15, 30,  70)),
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
    l.TextColor3 = col or C.txt1
    l.TextSize = fs or 11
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

-- ── TOOLBAR BUTTON ─────────────────────────────────
local ToolbarBtn = mkBtn(ScreenGui, "VNY", UDim2.new(0, 56, 0, 32), UDim2.new(0, 70, 0, 50), C.bg1, C.borderHi, 11)
corner(ToolbarBtn, 8)
glow(ToolbarBtn, C.borderGlow, 0.5)
stroke(ToolbarBtn, C.border, 1.5)
addHover(ToolbarBtn, C.bg1, C.bg3)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 7, 0, 7)
ActiveDot.Position = UDim2.new(1, -8, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3
ActiveDot.BorderSizePixel = 0
ActiveDot.ZIndex = 21
ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

-- ── MAIN PANEL (DUAL LAYOUT) ───────────────────────
local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 860, 0, 460)
Panel.Position = UDim2.new(0.5, -430, 0.5, -230)
Panel.BackgroundColor3 = C.bg0
Panel.BorderSizePixel = 0
Panel.Visible = false
Panel.ClipsDescendants = false
Panel.ZIndex = 15
Panel.Parent = ScreenGui
corner(Panel, 16)
glow(Panel, C.borderGlow, 1.5)
stroke(Panel, C.border, 2.5)

-- ── LEFT PANEL: FILE LIBRARY ───────────────────────
local leftPanel = Instance.new("Frame")
leftPanel.Size = UDim2.new(0, 320, 1, 0)
leftPanel.Position = UDim2.new(0, 0, 0, 0)
leftPanel.BackgroundColor3 = C.bg1
leftPanel.BorderSizePixel = 0
leftPanel.ZIndex = 16
leftPanel.Parent = Panel
corner(leftPanel, 16)

lbl(leftPanel, "FILE LIBRARY", UDim2.new(1, -16, 0, 20), UDim2.new(0, 12, 0, 12), C.txt0, 13, "GothamBold", "Left")
lbl(leftPanel, "RBXL / RBXM PROJECTS", UDim2.new(1, -16, 0, 12), UDim2.new(0, 12, 0, 33), C.txt2, 9, "Gotham", "Left")

local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 32)
leftSearchRow.Position = UDim2.new(0, 12, 0, 50)
leftSearchRow.BackgroundColor3 = C.bg2
leftSearchRow.BorderSizePixel = 0
leftSearchRow.ZIndex = 17
leftSearchRow.Parent = leftPanel
corner(leftSearchRow, 8)
stroke(leftSearchRow, C.border, 1.5)

local leftSearchInput = Instance.new("TextBox")
leftSearchInput.Size = UDim2.new(1, -16, 1, 0)
leftSearchInput.Position = UDim2.new(0, 8, 0, 0)
leftSearchInput.BackgroundTransparency = 1
leftSearchInput.Text = ""
leftSearchInput.PlaceholderText = "Search files..."
leftSearchInput.PlaceholderColor3 = C.txt3
leftSearchInput.TextColor3 = C.txt0
leftSearchInput.Font = Enum.Font.Gotham
leftSearchInput.TextSize = 11
leftSearchInput.TextXAlignment = Enum.TextXAlignment.Left
leftSearchInput.ClearTextOnFocus = false
leftSearchInput.ZIndex = 18
leftSearchInput.Parent = leftSearchRow

local leftFileScroll = Instance.new("ScrollingFrame")
leftFileScroll.Size = UDim2.new(1, -24, 1, -104)
leftFileScroll.Position = UDim2.new(0, 12, 0, 90)
leftFileScroll.BackgroundColor3 = C.bg2
leftFileScroll.BorderSizePixel = 0
leftFileScroll.ScrollBarThickness = 3
leftFileScroll.ScrollBarImageColor3 = C.border
leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leftFileScroll.ZIndex = 17
leftFileScroll.Parent = leftPanel
corner(leftFileScroll, 8)
stroke(leftFileScroll, C.border, 1.5)

local leftFileLayout = Instance.new("UIListLayout")
leftFileLayout.Padding = UDim.new(0, 6)
leftFileLayout.SortOrder = Enum.SortOrder.LayoutOrder
leftFileLayout.Parent = leftFileScroll

local leftFilePad = Instance.new("UIPadding")
leftFilePad.PaddingLeft = UDim.new(0, 8)
leftFilePad.PaddingRight = UDim.new(0, 8)
leftFilePad.PaddingTop = UDim.new(0, 8)
leftFilePad.PaddingBottom = UDim.new(0, 8)
leftFilePad.Parent = leftFileScroll

leftFileLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, leftFileLayout.AbsoluteContentSize.Y + 16)
end)

local leftEmptyLbl = Instance.new("TextLabel")
leftEmptyLbl.Size = UDim2.new(1, -16, 1, 0)
leftEmptyLbl.Position = UDim2.new(0, 8, 0, 0)
leftEmptyLbl.BackgroundTransparency = 1
leftEmptyLbl.Text = "Tekan SCAN untuk mencari file RBXL / RBXM"
leftEmptyLbl.TextColor3 = C.txt2
leftEmptyLbl.Font = Enum.Font.Gotham
leftEmptyLbl.TextSize = 11
leftEmptyLbl.TextWrapped = true
leftEmptyLbl.TextXAlignment = Enum.TextXAlignment.Center
leftEmptyLbl.TextYAlignment = Enum.TextYAlignment.Center
leftEmptyLbl.ZIndex = 18
leftEmptyLbl.Parent = leftFileScroll

-- ── RIGHT PANEL: IMPORT PROJECT ────────────────────
local rightPanel = Instance.new("Frame")
rightPanel.Size = UDim2.new(1, -320, 1, 0)
rightPanel.Position = UDim2.new(0, 320, 0, 0)
rightPanel.BackgroundColor3 = C.bg1
rightPanel.BorderSizePixel = 0
rightPanel.ZIndex = 16
rightPanel.Parent = Panel
corner(rightPanel, 16)

lbl(rightPanel, "IMPORT PROJECT", UDim2.new(1, -60, 0, 20), UDim2.new(0, 12, 0, 12), C.txt0, 13, "GothamBold", "Left")
lbl(rightPanel, "Scan & load RBXL/RBXM into session", UDim2.new(1, -60, 0, 12), UDim2.new(0, 12, 0, 33), C.txt2, 9, "Gotham", "Left")

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 136)
statusCard.Position = UDim2.new(0, 12, 0, 50)
statusCard.BackgroundColor3 = C.bg2
statusCard.BorderSizePixel = 0
statusCard.ZIndex = 17
statusCard.Parent = rightPanel
corner(statusCard, 8)
stroke(statusCard, C.borderGlow, 2)

local statusTitleLbl = lbl(statusCard, "STATUS: READY", UDim2.new(1, -16, 0, 18), UDim2.new(0, 10, 0, 10), C.hiWhite, 12, "GothamBold", "Left")
local selectedFileLbl = lbl(statusCard, "File terpilih: Belum ada", UDim2.new(1, -16, 0, 16), UDim2.new(0, 10, 0, 34), C.txt1, 10, "Gotham", "Left")
local loadedCountLbl = lbl(statusCard, "Total ter-load: 0", UDim2.new(1, -16, 0, 16), UDim2.new(0, 10, 0, 54), C.txt1, 10, "Gotham", "Left")
local slStatusLbl = lbl(statusCard, serverFuncs and "Studio Lite: Terdeteksi" or "Studio Lite: Mode Standalone", UDim2.new(1, -16, 0, 16), UDim2.new(0, 10, 0, 74), serverFuncs and C.ok or C.txt2, 10, "Gotham", "Left")

local scanBtn = mkBtn(rightPanel, "SCAN", UDim2.new(1, -24, 0, 48), UDim2.new(0, 12, 0, 196), C.darkBlue, C.txt0, 14)
corner(scanBtn, 8)
stroke(scanBtn, C.border, 2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.darkBlue, C.darkBlueH)

local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 104)
progContainer.Position = UDim2.new(0, 12, 0, 254)
progContainer.BackgroundColor3 = C.bg2
progContainer.BorderSizePixel = 0
progContainer.ZIndex = 17
progContainer.Parent = rightPanel
corner(progContainer, 8)
stroke(progContainer, C.border, 1.5)

local progText = lbl(progContainer, "READY", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 8), C.txt1, 10, "GothamBold", "Left")

local progBarBg = Instance.new("Frame")
progBarBg.Size = UDim2.new(1, -16, 0, 16)
progBarBg.Position = UDim2.new(0, 8, 0, 28)
progBarBg.BackgroundColor3 = C.bg3
progBarBg.BorderSizePixel = 0
progBarBg.ZIndex = 17
progBarBg.Parent = progContainer
corner(progBarBg, 6)
stroke(progBarBg, C.border, 1)

local progBarFill = Instance.new("Frame")
progBarFill.Size = UDim2.new(0, 0, 1, 0)
progBarFill.Position = UDim2.new(0, 0, 0, 0)
progBarFill.BackgroundColor3 = C.darkBlue
progBarFill.BorderSizePixel = 0
progBarFill.ZIndex = 18
progBarFill.Parent = progBarBg
corner(progBarFill, 5)
shimmerBtn(progBarFill)

local progPercent = lbl(progContainer, "0%", UDim2.new(1, -16, 0, 12), UDim2.new(0, 8, 0, 50), C.txt2, 9, "Gotham", "Right")

local infoBar = Instance.new("Frame")
infoBar.Size = UDim2.new(1, -16, 0, 16)
infoBar.Position = UDim2.new(0, 8, 0, 72)
infoBar.BackgroundTransparency = 1
infoBar.BorderSizePixel = 0
infoBar.ZIndex = 17
infoBar.Parent = progContainer

local filesInfo = lbl(infoBar, "FILES 0", UDim2.new(0, 90, 1, 0), UDim2.new(0, 0, 0, 0), C.txt2, 9, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 110, 1, 0), UDim2.new(0, 95, 0, 0), C.txt2, 9, "Gotham", "Left")
local statusInfo = lbl(infoBar, "0%", UDim2.new(0, 80, 1, 0), UDim2.new(1, -80, 0, 0), C.txt2, 9, "Gotham", "Right")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 32, 0, 32), UDim2.new(1, -40, 0, 8), C.bg2, C.txt1, 12)
corner(CloseBtn, 8)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, Color3.fromRGB(60, 20, 20))

-- ════════════════════════════════
--   FILE CARD BUILDER
-- ════════════════════════════════
local allFileCards = {}

local function buildFileCard(fileInfo)
    leftEmptyLbl.Visible = false

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 44)
    row.BackgroundColor3 = C.bg3
    row.BorderSizePixel = 0
    row.ZIndex = 18
    row.Parent = leftFileScroll
    corner(row, 6)
    stroke(row, C.border, 1)

    table.insert(allFileCards, { fileInfo = fileInfo, row = row })

    local badge = Instance.new("Frame")
    badge.Size = UDim2.new(0, 46, 0, 20)
    badge.Position = UDim2.new(0, 6, 0.5, -10)
    badge.BackgroundColor3 = C.bg4
    badge.BorderSizePixel = 0
    badge.ZIndex = 19
    badge.Parent = row
    corner(badge, 5)
    stroke(badge, C.border, 1)

    local badgeLbl = Instance.new("TextLabel")
    badgeLbl.Size = UDim2.new(1, 0, 1, 0)
    badgeLbl.BackgroundTransparency = 1
    badgeLbl.Text = fileInfo.ftype
    badgeLbl.TextColor3 = C.hiWhite
    badgeLbl.Font = Enum.Font.GothamBold
    badgeLbl.TextSize = 9
    badgeLbl.ZIndex = 20
    badgeLbl.Parent = badge

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -126, 0, 16)
    nameLbl.Position = UDim2.new(0, 60, 0, 4)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = fileInfo.name
    nameLbl.TextColor3 = C.txt0
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 10
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.ZIndex = 19
    nameLbl.Parent = row

    local pathLbl = Instance.new("TextLabel")
    pathLbl.Size = UDim2.new(1, -126, 0, 12)
    pathLbl.Position = UDim2.new(0, 60, 0, 23)
    pathLbl.BackgroundTransparency = 1
    pathLbl.Text = fileInfo.path
    pathLbl.TextColor3 = C.txt2
    pathLbl.Font = Enum.Font.Gotham
    pathLbl.TextSize = 8
    pathLbl.TextXAlignment = Enum.TextXAlignment.Left
    pathLbl.TextTruncate = Enum.TextTruncate.AtEnd
    pathLbl.ZIndex = 19
    pathLbl.Parent = row

    local selBtn = mkBtn(row, "SELECT", UDim2.new(0, 60, 0, 28), UDim2.new(1, -68, 0.5, -14), C.darkBlue, C.txt0, 9)
    corner(selBtn, 5)
    stroke(selBtn, C.border, 1.5)
    shimmerBtn(selBtn)
    addHover(selBtn, C.darkBlue, C.darkBlueH)

    selBtn.MouseButton1Click:Connect(function()
        if selBtn.Text == "LOADING..." then return end
        selBtn.Text = "LOADING..."
        selBtn.TextColor3 = C.txt1
        selectedFileLbl.Text = "File terpilih: " .. fileInfo.name
        statusTitleLbl.Text = "STATUS: LOADING"

        task.spawn(function()
            local ok, msg = loadFile(fileInfo)
            if ok then
                selBtn.Text = "DONE"
                selBtn.TextColor3 = C.hiWhite
                selBtn.BackgroundColor3 = Color3.fromRGB(40, 110, 75)
                totalLoaded += 1
                loadedCountLbl.Text = "Total ter-load: " .. tostring(totalLoaded)
                statusTitleLbl.Text = "STATUS: LOADED"
                progText.Text = msg
                progText.TextColor3 = C.ok
            else
                selBtn.Text = "FAIL"
                selBtn.TextColor3 = C.txt1
                selBtn.BackgroundColor3 = Color3.fromRGB(95, 35, 35)
                statusTitleLbl.Text = "STATUS: FAILED"
                progText.Text = tostring(msg)
                progText.TextColor3 = C.warn
            end

            task.wait(1.5)
            selBtn.Text = "SELECT"
            selBtn.TextColor3 = C.txt0
            selBtn.BackgroundColor3 = C.darkBlue
        end)
    end)
end

-- ════════════════════════════════
--   SEARCH FILTER
-- ════════════════════════════════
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
    if not anyVisible and #allFileCards > 0 then
        leftEmptyLbl.Text = "Tidak ada file cocok dengan pencarian"
    end
end

leftSearchInput:GetPropertyChangedSignal("Text"):Connect(function()
    filterCards(leftSearchInput.Text)
end)

-- ════════════════════════════════
--   SCAN LOGIC
-- ════════════════════════════════
local function setProgress(pct, text, filesCount, totalBytes)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(
        progBarFill,
        TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = UDim2.new(pct, 0, 1, 0) }
    ):Play()
    local pctText = math.floor(pct * 100) .. "%"
    progPercent.Text = pctText
    statusInfo.Text = pctText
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
    statusTitleLbl.Text = "STATUS: SCANNING"
    progText.TextColor3 = C.warn

    setProgress(0.15, "SCANNING...", 0, 0)

    for _, c in ipairs(leftFileScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    allFileCards = {}
    leftEmptyLbl.Visible = true
    leftEmptyLbl.Text = "Memindai file..."

    task.spawn(function()
        setProgress(0.45, "SCANNING DIRECTORIES...", 0, 0)
        task.wait(0.1)

        local found = scanAll()
        local totalBytes = 0
        for _, f in ipairs(found) do
            totalBytes += (f.sizeBytes or 0)
        end

        setProgress(0.8, "BUILDING LIBRARY...", #found, totalBytes)
        for _, f in ipairs(found) do
            buildFileCard(f)
        end
        allFiles = found

        if #found == 0 then
            leftEmptyLbl.Visible = true
            leftEmptyLbl.Text = "Tidak ditemukan file .rbxl atau .rbxm"
            setProgress(1, "NO FILES FOUND", 0, 0)
            progText.TextColor3 = C.warn
            statusTitleLbl.Text = "STATUS: EMPTY"
        else
            setProgress(1, "DONE — " .. #found .. " FILE(S)", #found, totalBytes)
            progText.TextColor3 = C.ok
            statusTitleLbl.Text = "STATUS: READY"
        end

        scanBtn.Text = "SCAN"
        scanBtn.TextColor3 = C.txt0
        scanBtn.Active = true
    end)
end)

-- ════════════════════════════════
--   TOGGLE / DRAG
-- ════════════════════════════════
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

ToolbarBtn.MouseButton1Click:Connect(function()
    togglePanel()
end)

CloseBtn.MouseButton1Click:Connect(function()
    togglePanel(false)
end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag = true
        dragStart = i.Position
        startPos = Panel.Position
    end
end)

Panel.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag = false
    end
end)

-- ════════════════════════════════
--   HOOKS
-- ════════════════════════════════
task.spawn(function()
    if hookmetamethod and getnamecallmethod and checkcaller then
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
                        workspace,
                        ReplicatedStorage,
                        _G.sss,
                        _G.ss,
                        game:GetService("StarterGui"),
                        game:GetService("StarterPlayer"),
                        LocalPlayer:FindFirstChild("PlayerGui"),
                        LocalPlayer:FindFirstChild("Backpack"),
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

    if hookfunction then
        local targetRequire = (getrenv and getrenv().require) or require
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
print("[VNY Studio] RBXM/RBXL Importer " .. VERSION .. " loaded!")
]==]

local compiled, compileErr = loadstring(SOURCE_CODE)
if not compiled then
    warn("[VNY Importer] Gagal compile script: " .. tostring(compileErr))
    return
end

local ok, runErr = pcall(compiled)
if not ok then
    warn("[VNY Importer] Gagal menjalankan script: " .. tostring(runErr))
end
