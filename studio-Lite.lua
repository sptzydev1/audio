-- ==== SCRIPT IMPOORT by ikyy PAKE INI (+ REPLACER, RESTORE, COLOR & LIGHTWEIGHT MESHPART)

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
    err        = Color3.fromRGB(175, 45,  45),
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
    if type(readfile) ~= "function" then return nil end
    local ok, d = pcall(readfile, p)
    return (ok and type(d) == "string") and d or nil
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
        if ok and type(sources) == "table" then sourceMap = sources end
    end

    if isRbxl then
        if type(getcustomasset) == "function" then
            local ok1, aid = pcall(getcustomasset, fileInfo.path)
            if ok1 and aid then
                local ok2, objs = pcall(function() return game:GetObjects(aid) end)
                if ok2 and objs and #objs > 0 then
                    return true, insertObjects(objs, isRbxl, sourceMap) .. " object(s) loaded from RBXL"
                end
            end
        end

        local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
        if ok3 and o3 and #o3 > 0 then
            return true, insertObjects(o3, isRbxl, sourceMap) .. " object(s) loaded from RBXL"
        end

        if InsertService then
            local assetId = fileInfo.path:match("%d+")
            if assetId then
                local ok4, obj = pcall(function() return InsertService:LoadAsset(tonumber(assetId)) end)
                if ok4 and obj then
                    return true, insertObjects({ obj }, isRbxl, sourceMap) .. " object(s) loaded from RBXL"
                end
            end
        end

        return false, "RBXL gagal dimuat di executor ini"
    end

    if type(getcustomasset) == "function" then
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
    if type(listfiles) ~= "function" then return nil end
    local ok, f = pcall(listfiles, p)
    return (ok and type(f) == "table") and f or nil
end

local function getFileName(p)
    return tostring(p):match("([^/\\]+)$") or tostring(p)
end

local function getFileType(n)
    n = tostring(n):lower()
    if n:match("%.rbxlx?$") then return "RBXL"
    elseif n:match("%.rbxmx?$") then return "RBXM" end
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
            local raw = safeReadFile(path)
            table.insert(results, {
                name = name,
                path = path,
                ftype = ftype,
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
    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then
            scanDeep(p, 0, results, seen)
        end
    end
    return results
end

-- ════════════════════════════════
--   REPLACER, RESTORE, COLOR & MESHPART LOGIC
-- ════════════════════════════════
local REP_ADORN = {
    SelectionBox = true, SelectionSphere = true, Highlight = true, Handles = true, ArcHandles = true,
    BoxHandleAdornment = true, SphereHandleAdornment = true, ConeHandleAdornment = true,
    CylinderHandleAdornment = true, LineHandleAdornment = true, ImageHandleAdornment = true,
    WireframeHandleAdornment = true,
}
local REP_EXTRA = {
    BillboardGui = true, SurfaceGui = true, ParticleEmitter = true, PointLight = true,
    SpotLight = true, SurfaceLight = true, Fire = true, Smoke = true, Sparkles = true,
    ClickDetector = true, ProximityPrompt = true,
}

local COLOR_PRESETS = {
    { name = "Putih",    hex = "#FFFFFF", col = Color3.fromRGB(255, 255, 255) },
    { name = "Abu",      hex = "#9AA0A6", col = Color3.fromRGB(154, 160, 166) },
    { name = "Hitam",    hex = "#141414", col = Color3.fromRGB(20,  20,  20)  },
    { name = "Merah",    hex = "#EF4444", col = Color3.fromRGB(239, 68,  68)  },
    { name = "Oranye",   hex = "#F97316", col = Color3.fromRGB(249, 115, 22)  },
    { name = "Kuning",   hex = "#EAB308", col = Color3.fromRGB(234, 179, 8)   },
    { name = "Emas",     hex = "#D4AF37", col = Color3.fromRGB(212, 175, 55)  },
    { name = "Hijau",    hex = "#22C55E", col = Color3.fromRGB(34,  197, 94)  },
    { name = "Mint",     hex = "#2DD4BF", col = Color3.fromRGB(45,  212, 191) },
    { name = "Cyan",     hex = "#06B6D4", col = Color3.fromRGB(6,   182, 212) },
    { name = "Biru",     hex = "#3B82F6", col = Color3.fromRGB(59,  130, 246) },
    { name = "Navy",     hex = "#1E3A8A", col = Color3.fromRGB(30,  58,  138) },
    { name = "Ungu",     hex = "#8B5CF6", col = Color3.fromRGB(139, 92,  246) },
    { name = "Pink",     hex = "#EC4899", col = Color3.fromRGB(236, 72,  153) },
    { name = "Magenta",  hex = "#D946EF", col = Color3.fromRGB(217, 70,  239) },
    { name = "Cokelat",  hex = "#92400E", col = Color3.fromRGB(146, 64,  14)  },
}

local MESH_SHAPES = {
    { label = "Block",  meshId = "", shape = Enum.PartType.Block },
    { label = "Ball",   meshId = "", shape = Enum.PartType.Ball },
    { label = "Cyl",    meshId = "", shape = Enum.PartType.Cylinder },
    { label = "Wedge",  meshId = "", shape = Enum.PartType.Wedge },
}

local function parseHexColor(str)
    str = tostring(str or ""):gsub("%s+", ""):gsub("^#", "")
    if #str == 3 then
        str = str:sub(1,1):rep(2) .. str:sub(2,2):rep(2) .. str:sub(3,3):rep(2)
    end
    if #str ~= 6 or not str:match("^[0-9a-fA-F]+$") then
        return nil
    end
    local r = tonumber(str:sub(1, 2), 16)
    local g = tonumber(str:sub(3, 4), 16)
    local b = tonumber(str:sub(5, 6), 16)
    return Color3.fromRGB(r, g, b)
end

local function parseVec3(str, fallback)
    local nums = {}
    for num in tostring(str or ""):gmatch("%-?%d+%.?%d*") do
        nums[#nums + 1] = tonumber(num)
    end
    if #nums == 1 then
        return Vector3.new(nums[1], nums[1], nums[1])
    elseif #nums >= 3 then
        return Vector3.new(nums[1], nums[2], nums[3])
    end
    return fallback
end

local function normalizeMeshId(raw)
    raw = tostring(raw or ""):match("^%s*(.-)%s*$")
    if raw == "" then return "" end
    if raw:match("^rbxassetid://%d+$") or raw:match("^rbxasset://") then
        return raw
    end
    local digits = raw:match("%d+")
    if digits then
        return "rbxassetid://" .. digits
    end
    return raw
end

local meshTemplateCache = {}
local function getLightweightMeshTemplate(meshIdText, sizeVec, colorVal, noShadow)
    local normId = normalizeMeshId(meshIdText)
    local key = table.concat({
        normId,
        string.format("%.2f,%.2f,%.2f", sizeVec.X, sizeVec.Y, sizeVec.Z),
        string.format("%.2f,%.2f,%.2f", colorVal.R, colorVal.G, colorVal.B),
        tostring(noShadow),
    }, "|")

    if meshTemplateCache[key] and meshTemplateCache[key].Parent == nil then
        return meshTemplateCache[key]
    end

    local mp = Instance.new("MeshPart")
    mp.Name = "IKYY_MeshPart"
    mp.Anchored = true
    mp.CanCollide = true
    mp.CanQuery = false
    mp.CanTouch = false
    mp.CastShadow = not noShadow
    mp.Material = Enum.Material.SmoothPlastic
    mp.Size = sizeVec
    mp.Color = colorVal

    if normId ~= "" then
        pcall(function() mp.MeshId = normId end)
        pcall(function() triggerServerLoad(normId) end)
    end

    meshTemplateCache[key] = mp
    return mp
end

local function createLightweightMeshPart(opts)
    local tmpl = getLightweightMeshTemplate(opts.meshId, opts.size, opts.color, opts.noShadow)
    pcall(function() tmpl.Archivable = true end)
    local ok, clone = pcall(function() return tmpl:Clone() end)
    local part = (ok and clone) or Instance.new("MeshPart")
    part.Name = "IKYY_MeshPart"
    part.Anchored = true
    part.CastShadow = not opts.noShadow
    part.Material = Enum.Material.SmoothPlastic
    part.Size = opts.size
    if opts.color then
        part.Color = opts.color
    end
    if opts.pivot then
        part.CFrame = opts.pivot
    end
    if opts.parent then
        part.Parent = opts.parent
    end
    ApplyStudioLiteProperties(part)
    return part
end

local function getNearPlayerPivot(sizeVec)
    local yLift = math.max(0, (sizeVec and sizeVec.Y or 3) * 0.5 - 1.5)
    local cam = workspace.CurrentCamera
    if cam then
        local look = cam.CFrame.LookVector
        local pos = cam.CFrame.Position + (look * 5.5) + Vector3.new(0, -yLift * 0.35, 0)
        return CFrame.lookAt(pos, pos + look)
    end
    local char = LocalPlayer.Character
    if char then
        local root = char:FindFirstChild("HumanoidRootPart")
            or char:FindFirstChild("Torso")
            or char:FindFirstChild("UpperTorso")
            or char:FindFirstChildWhichIsA("BasePart")
        if root then
            local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
            if flatLook.Magnitude < 0.01 then
                flatLook = Vector3.new(0, 0, -1)
            else
                flatLook = flatLook.Unit
            end
            local pos = root.Position + (flatLook * 5) + Vector3.new(0, yLift, 0)
            return CFrame.lookAt(pos, pos + flatLook)
        end
    end
    return CFrame.new(63.276, 58.491, -19.877) * CFrame.new(0, 0, -5.5)
end

local function applyColorToObject(obj, color, record)
    local function paint(inst)
        if inst:IsA("BasePart") then
            if record then
                record[#record + 1] = { inst, "Color", inst.Color }
            end
            pcall(function() inst.Color = color end)
        end
    end
    paint(obj)
    for _, d in ipairs(obj:GetDescendants()) do
        paint(d)
    end
end

local function repGetPivot(o)
    if o:IsA("BasePart") then return o.CFrame end
    local okp, pv = pcall(function() return o:GetPivot() end)
    if okp and pv then return pv end
    local part = o:FindFirstChildWhichIsA("BasePart", true)
    return part and part.CFrame or CFrame.new()
end

local function repPlaceClone(clone, targetPivot)
    if clone:IsA("Model") then
        local okm = pcall(function() clone:PivotTo(targetPivot) end)
        if not okm then
            local cp = repGetPivot(clone)
            local off = targetPivot.Position - cp.Position
            for _, v in ipairs(clone:GetDescendants()) do
                if v:IsA("BasePart") then v.CFrame = v.CFrame + off end
            end
        end
    elseif clone:IsA("BasePart") then
        clone.CFrame = targetPivot
    end
end

local function repSafeClone(o)
    pcall(function() o.Archivable = true end)
    for _, d in ipairs(o:GetDescendants()) do
        pcall(function() d.Archivable = true end)
    end
    local okc, c = pcall(function() return o:Clone() end)
    if okc and c then return c end
    return nil
end

local function repTransferEffects(oldObj, newObj)
    for _, child in ipairs(oldObj:GetDescendants()) do
        if REP_ADORN[child.ClassName] or REP_EXTRA[child.ClassName] then
            pcall(function()
                child.Archivable = true
                local clone = child:Clone()
                if clone:IsA("SelectionBox") or clone:IsA("Highlight") or REP_ADORN[clone.ClassName] then
                    clone.Adornee = newObj
                end
                clone.Parent = newObj
            end)
        end
    end
    for _, child in ipairs(workspace:GetDescendants()) do
        if REP_ADORN[child.ClassName] then
            pcall(function()
                local adornee = child.Adornee
                if adornee == oldObj then
                    child.Archivable = true
                    local clone = child:Clone()
                    clone.Adornee = newObj
                    clone.Parent = newObj
                end
            end)
        end
    end
end

local REP_HIDE_PROPS = {"Transparency", "CanCollide", "CanQuery", "CanTouch", "Enabled", "Visible"}
local REP_HIDE_VALS = {Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Enabled = false, Visible = false}
local function repHideObj(o)
    local rec = {}
    local function proc(d)
        if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") or REP_ADORN[d.ClassName] or REP_EXTRA[d.ClassName] then
            for _, p in ipairs(REP_HIDE_PROPS) do
                local okr, old = pcall(function() return d[p] end)
                if okr and old ~= nil then
                    local oks = pcall(function() d[p] = REP_HIDE_VALS[p] end)
                    if oks then rec[#rec + 1] = {d, p, old} end
                end
            end
        end
    end
    proc(o)
    for _, d in ipairs(o:GetDescendants()) do proc(d) end
    return rec
end

local function repCollectUnits(container, out)
    for _, c in ipairs(container:GetChildren()) do
        if c:IsA("Model") or c:IsA("BasePart") then
            if c.Name ~= "IKYY_Clone" and c.Name ~= "VNY_Clone" then out[#out + 1] = c end
        elseif not c:IsA("Camera") and not c:IsA("Terrain") then
            repCollectUnits(c, out)
        end
    end
end

local function repScan(root, name)
    local bestC, bestScore
    local named = {}
    for _, o in ipairs(root:GetDescendants()) do
        if o.Name:lower() == name then
            if o:IsA("Folder") or o:IsA("Model") then
                local score = #o:GetChildren() + (o:IsA("Folder") and 100000 or 0)
                if not bestC or score > bestScore then bestC, bestScore = o, score end
            end
            if (o:IsA("Model") or o:IsA("BasePart")) and o.Name ~= "IKYY_Clone" and o.Name ~= "VNY_Clone" then
                named[#named + 1] = o
            end
        end
    end
    return bestC, named
end

local function repResolve(name)
    name = name:lower()
    local c, named = repScan(workspace, name)
    if not c and #named == 0 then c, named = repScan(game, name) end
    return c, named
end

local function repOutermost(list)
    local set = {}
    for _, o in ipairs(list) do set[o] = true end
    local out = {}
    for _, o in ipairs(list) do
        local p, skip = o.Parent, false
        while p do
            if set[p] then skip = true break end
            p = p.Parent
        end
        if not skip then out[#out + 1] = o end
    end
    return out
end

local function repGetSourceItems(c, named)
    local items = {}
    if c then
        repCollectUnits(c, items)
        if c:IsA("Model") then
            local hasModel = false
            for _, v in ipairs(items) do if v:IsA("Model") then hasModel = true break end end
            if not hasModel then items = {c} end
        end
    end
    if #items == 0 then items = repOutermost(named) end
    return items
end

local function repGetTargetUnits(c, named)
    local units = {}
    if c then repCollectUnits(c, units) end
    if #units == 0 then units = repOutermost(named) end
    return units
end

local repBackup = {}
local repBusy = false
local selectedColor = Color3.fromRGB(255, 255, 255)
local recolorOn = false
local useMeshSource = false
local lightNoShadow = true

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

lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -52, 0, 16), UDim2.new(0, 12, 0, 7), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "RBXL / RBXM + REPLACER (" .. VERSION .. ")", UDim2.new(1, -168, 0, 11), UDim2.new(0, 12, 0, 22), C.txt2, 8, "Gotham", "Left")

local tabImporterBtn = mkBtn(mainCard, "IMPORTER", UDim2.new(0, 62, 0, 18), UDim2.new(0, 178, 0, 12), C.btnWhiteH, C.txt0, 8)
corner(tabImporterBtn, 5)
stroke(tabImporterBtn, C.border, 1)

local tabReplacerBtn = mkBtn(mainCard, "REPLACER", UDim2.new(0, 62, 0, 18), UDim2.new(0, 244, 0, 12), C.btnWhite, C.txt2, 8)
corner(tabReplacerBtn, 5)
stroke(tabReplacerBtn, C.border, 1)

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- ════════════════════════════════
--   PAGE 1: IMPORTER
-- ════════════════════════════════
local importerPage = Instance.new("Frame")
importerPage.Size = UDim2.new(1, 0, 1, -38)
importerPage.Position = UDim2.new(0, 0, 0, 38)
importerPage.BackgroundTransparency = 1
importerPage.ZIndex = 17
importerPage.Parent = mainCard

-- Kolom pencarian
local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 26)
leftSearchRow.Position = UDim2.new(0, 12, 0, 4)
leftSearchRow.BackgroundColor3 = C.bg2
leftSearchRow.BorderSizePixel = 0
leftSearchRow.ZIndex = 17
leftSearchRow.Parent = importerPage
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
leftFileScroll.Size = UDim2.new(1, -24, 0, 130)
leftFileScroll.Position = UDim2.new(0, 12, 0, 35)
leftFileScroll.BackgroundColor3 = C.bg2
leftFileScroll.BorderSizePixel = 0
leftFileScroll.ScrollBarThickness = 3
leftFileScroll.ScrollBarImageColor3 = C.borderHi
leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leftFileScroll.ZIndex = 17
leftFileScroll.Parent = importerPage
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
local scanBtn = mkBtn(importerPage, "SCAN", UDim2.new(1, -24, 0, 34), UDim2.new(0, 12, 0, 171), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

-- Progress & status box
local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 92)
progContainer.Position = UDim2.new(0, 12, 0, 211)
progContainer.BackgroundColor3 = C.bg2
progContainer.BorderSizePixel = 0
progContainer.ZIndex = 17
progContainer.Parent = importerPage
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
infoBar.Position = UDim2.new(0, 7, 0, 70)
infoBar.BackgroundTransparency = 1
infoBar.BorderSizePixel = 0
infoBar.ZIndex = 17
infoBar.Parent = progContainer

local filesInfo = lbl(infoBar, "FILES 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 86, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local statusInfo = lbl(infoBar, "LOADED: 0", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.txt1, 8, "Gotham", "Right")

-- ════════════════════════════════
--   PAGE 2: REPLACER, RESTORE, COLOR & MESHPART (Scrollable)
-- ════════════════════════════════
local replacerPage = Instance.new("ScrollingFrame")
replacerPage.Size = UDim2.new(1, 0, 1, -38)
replacerPage.Position = UDim2.new(0, 0, 0, 38)
replacerPage.BackgroundTransparency = 1
replacerPage.BorderSizePixel = 0
replacerPage.ScrollBarThickness = 3
replacerPage.ScrollBarImageColor3 = C.borderHi
replacerPage.CanvasSize = UDim2.new(0, 0, 0, 540)
replacerPage.Visible = false
replacerPage.ZIndex = 17
replacerPage.Parent = mainCard

local function makeRepInputRow(yPos, caption, placeholder)
    local box = Instance.new("Frame")
    box.Size = UDim2.new(1, -24, 0, 44)
    box.Position = UDim2.new(0, 12, 0, yPos)
    box.BackgroundColor3 = C.bg2
    box.BorderSizePixel = 0
    box.ZIndex = 17
    box.Parent = replacerPage
    corner(box, 7)
    stroke(box, C.border, 1.2)

    lbl(box, caption, UDim2.new(1, -14, 0, 12), UDim2.new(0, 8, 0, 3), C.txt2, 8, "GothamBold", "Left")

    local tb = Instance.new("TextBox")
    tb.Size = UDim2.new(1, -16, 0, 21)
    tb.Position = UDim2.new(0, 8, 0, 18)
    tb.BackgroundColor3 = C.bg3
    tb.BorderSizePixel = 0
    tb.PlaceholderText = placeholder
    tb.PlaceholderColor3 = C.txt3
    tb.Text = ""
    tb.TextColor3 = C.txt0
    tb.Font = Enum.Font.Gotham
    tb.TextSize = 10
    tb.TextXAlignment = Enum.TextXAlignment.Left
    tb.ClearTextOnFocus = false
    tb.ZIndex = 18
    tb.Parent = box
    corner(tb, 5)
    stroke(tb, C.border, 1)

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 7)
    pad.PaddingRight = UDim.new(0, 7)
    pad.Parent = tb
    return tb
end

local srcInputBox = makeRepInputRow(4, "SOURCE (folder / model / part)", "Nama source...")
local tgtInputBox = makeRepInputRow(53, "TARGET (folder / model / part)", "Nama target...")

-- Toggle Bawa Efek
local carryOn = true
local carryRow = Instance.new("Frame")
carryRow.Size = UDim2.new(1, -24, 0, 32)
carryRow.Position = UDim2.new(0, 12, 0, 102)
carryRow.BackgroundColor3 = C.bg2
carryRow.BorderSizePixel = 0
carryRow.ZIndex = 17
carryRow.Parent = replacerPage
corner(carryRow, 7)
stroke(carryRow, C.border, 1.2)

lbl(carryRow, "Bawa efek", UDim2.new(1, -68, 0, 12), UDim2.new(0, 9, 0, 3), C.txt0, 9, "GothamBold", "Left")
lbl(carryRow, "SelectionBox, Highlight, Light, dll ikut pindah", UDim2.new(1, -68, 0, 11), UDim2.new(0, 9, 0, 16), C.txt2, 7, "Gotham", "Left")

local carryTrack = Instance.new("TextButton")
carryTrack.Size = UDim2.new(0, 38, 0, 18)
carryTrack.Position = UDim2.new(1, -46, 0.5, -9)
carryTrack.BackgroundColor3 = C.ok
carryTrack.BorderSizePixel = 0
carryTrack.Text = ""
carryTrack.AutoButtonColor = false
carryTrack.ZIndex = 18
carryTrack.Parent = carryRow
corner(carryTrack, 9)

local carryKnob = Instance.new("Frame")
carryKnob.Size = UDim2.new(0, 12, 0, 12)
carryKnob.Position = UDim2.new(1, -15, 0.5, -6)
carryKnob.BackgroundColor3 = C.bg0
carryKnob.BorderSizePixel = 0
carryKnob.ZIndex = 19
carryKnob.Parent = carryTrack
corner(carryKnob, 6)

local function renderCarry(anim)
    local ti = TweenInfo.new(anim and 0.18 or 0, Enum.EasingStyle.Quad)
    TweenService:Create(carryTrack, ti, { BackgroundColor3 = carryOn and C.ok or C.bg4 }):Play()
    TweenService:Create(carryKnob, ti, { Position = carryOn and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6) }):Play()
end

carryTrack.MouseButton1Click:Connect(function()
    carryOn = not carryOn
    renderCarry(true)
end)
renderCarry(false)

-- Card Pilihan Warna Lengkap
local colorCard = Instance.new("Frame")
colorCard.Size = UDim2.new(1, -24, 0, 102)
colorCard.Position = UDim2.new(0, 12, 0, 139)
colorCard.BackgroundColor3 = C.bg2
colorCard.BorderSizePixel = 0
colorCard.ZIndex = 17
colorCard.Parent = replacerPage
corner(colorCard, 7)
stroke(colorCard, C.border, 1.2)

lbl(colorCard, "Ganti warna", UDim2.new(0, 90, 0, 13), UDim2.new(0, 9, 0, 5), C.txt0, 9, "GothamBold", "Left")

local colorPreview = Instance.new("Frame")
colorPreview.Size = UDim2.new(0, 16, 0, 16)
colorPreview.Position = UDim2.new(0, 78, 0, 4)
colorPreview.BackgroundColor3 = selectedColor
colorPreview.BorderSizePixel = 0
colorPreview.ZIndex = 18
colorPreview.Parent = colorCard
corner(colorPreview, 4)
stroke(colorPreview, C.borderHi, 1)

local hexInput = Instance.new("TextBox")
hexInput.Size = UDim2.new(0, 68, 0, 18)
hexInput.Position = UDim2.new(0, 100, 0, 3)
hexInput.BackgroundColor3 = C.bg3
hexInput.BorderSizePixel = 0
hexInput.Text = "#FFFFFF"
hexInput.PlaceholderText = "#RRGGBB"
hexInput.PlaceholderColor3 = C.txt3
hexInput.TextColor3 = C.txt0
hexInput.Font = Enum.Font.GothamBold
hexInput.TextSize = 8
hexInput.ClearTextOnFocus = false
hexInput.ZIndex = 18
hexInput.Parent = colorCard
corner(hexInput, 4)
stroke(hexInput, C.border, 1)

local recolorTrack = Instance.new("TextButton")
recolorTrack.Size = UDim2.new(0, 38, 0, 18)
recolorTrack.Position = UDim2.new(1, -46, 0, 3)
recolorTrack.BackgroundColor3 = C.bg4
recolorTrack.BorderSizePixel = 0
recolorTrack.Text = ""
recolorTrack.AutoButtonColor = false
recolorTrack.ZIndex = 18
recolorTrack.Parent = colorCard
corner(recolorTrack, 9)

local recolorKnob = Instance.new("Frame")
recolorKnob.Size = UDim2.new(0, 12, 0, 12)
recolorKnob.Position = UDim2.new(0, 3, 0.5, -6)
recolorKnob.BackgroundColor3 = C.bg0
recolorKnob.BorderSizePixel = 0
recolorKnob.ZIndex = 19
recolorKnob.Parent = recolorTrack
corner(recolorKnob, 6)

local function renderRecolor(anim)
    local ti = TweenInfo.new(anim and 0.18 or 0, Enum.EasingStyle.Quad)
    TweenService:Create(recolorTrack, ti, { BackgroundColor3 = recolorOn and C.ok or C.bg4 }):Play()
    TweenService:Create(recolorKnob, ti, { Position = recolorOn and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6) }):Play()
end

recolorTrack.MouseButton1Click:Connect(function()
    recolorOn = not recolorOn
    renderRecolor(true)
end)
renderRecolor(false)

local swatchGrid = Instance.new("Frame")
swatchGrid.Size = UDim2.new(1, -16, 0, 44)
swatchGrid.Position = UDim2.new(0, 8, 0, 26)
swatchGrid.BackgroundTransparency = 1
swatchGrid.ZIndex = 17
swatchGrid.Parent = colorCard

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.new(0, 34, 0, 19)
gridLayout.CellPadding = UDim2.new(0, 5, 0, 5)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = swatchGrid

local function setSelectedColor(col, hexStr)
    selectedColor = col
    colorPreview.BackgroundColor3 = col
    if hexStr then
        hexInput.Text = hexStr:upper()
    end
end

for idx, preset in ipairs(COLOR_PRESETS) do
    local sw = Instance.new("TextButton")
    sw.Name = "Swatch_" .. preset.name
    sw.LayoutOrder = idx
    sw.BackgroundColor3 = preset.col
    sw.BorderSizePixel = 0
    sw.Text = ""
    sw.AutoButtonColor = false
    sw.ZIndex = 18
    sw.Parent = swatchGrid
    corner(sw, 4)
    local st = Instance.new("UIStroke")
    st.Color = C.borderHi
    st.Thickness = 1
    st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    st.Parent = sw

    sw.MouseButton1Click:Connect(function()
        setSelectedColor(preset.col, preset.hex)
        if not recolorOn then
            recolorOn = true
            renderRecolor(true)
        end
    end)
end

hexInput.FocusLost:Connect(function()
    local parsed = parseHexColor(hexInput.Text)
    if parsed then
        local clean = hexInput.Text:gsub("%s+", ""):gsub("^#", "")
        if #clean == 3 then
            clean = clean:sub(1,1):rep(2) .. clean:sub(2,2):rep(2) .. clean:sub(3,3):rep(2)
        end
        setSelectedColor(parsed, "#" .. clean:upper())
        if not recolorOn then
            recolorOn = true
            renderRecolor(true)
        end
    else
        hexInput.Text = string.format("#%02X%02X%02X",
            math.floor(selectedColor.R * 255 + 0.5),
            math.floor(selectedColor.G * 255 + 0.5),
            math.floor(selectedColor.B * 255 + 0.5))
    end
end)

lbl(colorCard, "Pilih kotak warna atau ketik Hex (#FF00AA) untuk warna bebas.", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 78), C.txt2, 7, "Gotham", "Left")

-- Card Create MeshPart Ringan
local meshCard = Instance.new("Frame")
meshCard.Size = UDim2.new(1, -24, 0, 118)
meshCard.Position = UDim2.new(0, 12, 0, 246)
meshCard.BackgroundColor3 = C.bg2
meshCard.BorderSizePixel = 0
meshCard.ZIndex = 17
meshCard.Parent = replacerPage
corner(meshCard, 7)
stroke(meshCard, C.border, 1.2)

lbl(meshCard, "Create MeshPart (Ringan)", UDim2.new(0, 165, 0, 13), UDim2.new(0, 8, 0, 4), C.txt0, 9, "GothamBold", "Left")

local useMeshTrack = Instance.new("TextButton")
useMeshTrack.Size = UDim2.new(0, 38, 0, 17)
useMeshTrack.Position = UDim2.new(1, -46, 0, 3)
useMeshTrack.BackgroundColor3 = C.bg4
useMeshTrack.BorderSizePixel = 0
useMeshTrack.Text = ""
useMeshTrack.AutoButtonColor = false
useMeshTrack.ZIndex = 18
useMeshTrack.Parent = meshCard
corner(useMeshTrack, 9)

local useMeshKnob = Instance.new("Frame")
useMeshKnob.Size = UDim2.new(0, 11, 0, 11)
useMeshKnob.Position = UDim2.new(0, 3, 0.5, -5.5)
useMeshKnob.BackgroundColor3 = C.bg0
useMeshKnob.BorderSizePixel = 0
useMeshKnob.ZIndex = 19
useMeshKnob.Parent = useMeshTrack
corner(useMeshKnob, 6)

lbl(meshCard, "Pakai di Replace", UDim2.new(0, 74, 0, 13), UDim2.new(1, -124, 0, 5), C.txt2, 7, "GothamBold", "Right")

local function renderUseMesh(anim)
    local ti = TweenInfo.new(anim and 0.18 or 0, Enum.EasingStyle.Quad)
    TweenService:Create(useMeshTrack, ti, { BackgroundColor3 = useMeshSource and C.ok or C.bg4 }):Play()
    TweenService:Create(useMeshKnob, ti, { Position = useMeshSource and UDim2.new(1, -14, 0.5, -5.5) or UDim2.new(0, 3, 0.5, -5.5) }):Play()
end

useMeshTrack.MouseButton1Click:Connect(function()
    useMeshSource = not useMeshSource
    renderUseMesh(true)
end)
renderUseMesh(false)

local meshIdBox = Instance.new("TextBox")
meshIdBox.Size = UDim2.new(0.58, -10, 0, 20)
meshIdBox.Position = UDim2.new(0, 8, 0, 22)
meshIdBox.BackgroundColor3 = C.bg3
meshIdBox.BorderSizePixel = 0
meshIdBox.Text = ""
meshIdBox.PlaceholderText = "MeshId / AssetId (kosong = default)"
meshIdBox.PlaceholderColor3 = C.txt3
meshIdBox.TextColor3 = C.txt0
meshIdBox.Font = Enum.Font.Gotham
meshIdBox.TextSize = 8
meshIdBox.ClearTextOnFocus = false
meshIdBox.ZIndex = 18
meshIdBox.Parent = meshCard
corner(meshIdBox, 5)
stroke(meshIdBox, C.border, 1)

local meshSizeBox = Instance.new("TextBox")
meshSizeBox.Size = UDim2.new(0.42, -10, 0, 20)
meshSizeBox.Position = UDim2.new(0.58, 2, 0, 22)
meshSizeBox.BackgroundColor3 = C.bg3
meshSizeBox.BorderSizePixel = 0
meshSizeBox.Text = "3, 3, 3"
meshSizeBox.PlaceholderText = "Size X,Y,Z"
meshSizeBox.PlaceholderColor3 = C.txt3
meshSizeBox.TextColor3 = C.txt0
meshSizeBox.Font = Enum.Font.Gotham
meshSizeBox.TextSize = 8
meshSizeBox.ClearTextOnFocus = false
meshSizeBox.ZIndex = 18
meshSizeBox.Parent = meshCard
corner(meshSizeBox, 5)
stroke(meshSizeBox, C.border, 1)

for idx, mPreset in ipairs(MESH_SHAPES) do
    local b = mkBtn(meshCard, mPreset.label, UDim2.new(0.25, -7, 0, 18), UDim2.new((idx - 1) * 0.25, 8 + (idx - 1) * 1.5, 0, 46), C.bg3, C.txt0, 8)
    corner(b, 4)
    stroke(b, C.border, 1)
    addHover(b, C.bg3, C.bg4)
    b.MouseButton1Click:Connect(function()
        meshIdBox.Text = mPreset.meshId
    end)
end

local shadowBtn = mkBtn(meshCard, "No Shadow: ON", UDim2.new(0.52, -10, 0, 20), UDim2.new(0, 8, 0, 68), C.bg3, C.ok, 8)
corner(shadowBtn, 5)
stroke(shadowBtn, C.border, 1)
shadowBtn.MouseButton1Click:Connect(function()
    lightNoShadow = not lightNoShadow
    shadowBtn.Text = lightNoShadow and "No Shadow: ON" or "No Shadow: OFF"
    shadowBtn.TextColor3 = lightNoShadow and C.ok or C.txt2
end)

local spawnMeshBtn = mkBtn(meshCard, "SPAWN MESH", UDim2.new(0.48, -10, 0, 20), UDim2.new(0.52, 2, 0, 68), C.btnWhite, C.txt0, 8)
corner(spawnMeshBtn, 5)
stroke(spawnMeshBtn, C.border, 1)
shimmerBtn(spawnMeshBtn)
addHover(spawnMeshBtn, C.btnWhite, C.btnWhiteH)

lbl(meshCard, "Spawn ~5.5 stud di depan Kamera Studio Lite.", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 94), C.txt2, 7, "Gotham", "Left")

-- Statistik Replacer
local repStatRow = Instance.new("Frame")
repStatRow.Size = UDim2.new(1, -24, 0, 32)
repStatRow.Position = UDim2.new(0, 12, 0, 369)
repStatRow.BackgroundTransparency = 1
repStatRow.ZIndex = 17
repStatRow.Parent = replacerPage

local function makeRepStat(caption, xScale, xOffset)
    local c = Instance.new("Frame")
    c.Size = UDim2.new(1 / 3, -5, 1, 0)
    c.Position = UDim2.new(xScale, xOffset, 0, 0)
    c.BackgroundColor3 = C.bg2
    c.BorderSizePixel = 0
    c.ZIndex = 17
    c.Parent = repStatRow
    corner(c, 6)
    stroke(c, C.border, 1)

    lbl(c, caption, UDim2.new(1, 0, 0, 11), UDim2.new(0, 0, 0, 3), C.txt2, 7, "GothamBold", "Center")
    local v = lbl(c, "0", UDim2.new(1, 0, 0, 15), UDim2.new(0, 0, 0, 14), C.txt0, 11, "GothamBold", "Center")
    return v
end

local repVSrc  = makeRepStat("SOURCE", 0, 0)
local repVTgt  = makeRepStat("TARGET", 1 / 3, 2)
local repVDone = makeRepStat("DONE", 2 / 3, 4)

local function setRepStats(s, t, d)
    repVSrc.Text = tostring(s)
    repVTgt.Text = tostring(t)
    repVDone.Text = tostring(d)
end

-- Progress Bar Replacer
local repProgBg = Instance.new("Frame")
repProgBg.Size = UDim2.new(1, -24, 0, 9)
repProgBg.Position = UDim2.new(0, 12, 0, 406)
repProgBg.BackgroundColor3 = C.bg3
repProgBg.BorderSizePixel = 0
repProgBg.ZIndex = 17
repProgBg.Parent = replacerPage
corner(repProgBg, 5)
stroke(repProgBg, C.border, 1)

local repProgFill = Instance.new("Frame")
repProgFill.Size = UDim2.new(0, 0, 1, 0)
repProgFill.BackgroundColor3 = C.bg0
repProgFill.BorderSizePixel = 0
repProgFill.ZIndex = 18
repProgFill.Parent = repProgBg
corner(repProgFill, 4)
shimmerBtn(repProgFill)

local function setRepProgress(pct)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(
        repProgFill,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = UDim2.new(pct, 0, 1, 0) }
    ):Play()
end

-- Tombol REPLACE ALL, COLOR ONLY & RESTORE ORIGINAL
local replaceAllBtn = mkBtn(replacerPage, "REPLACE ALL", UDim2.new(0.36, -12, 0, 30), UDim2.new(0, 12, 0, 420), C.btnWhite, C.txt0, 9)
corner(replaceAllBtn, 7)
stroke(replaceAllBtn, C.border, 1.2)
shimmerBtn(replaceAllBtn)
addHover(replaceAllBtn, C.btnWhite, C.btnWhiteH)

local colorOnlyBtn = mkBtn(replacerPage, "COLOR ONLY", UDim2.new(0.31, -8, 0, 30), UDim2.new(0.36, 4, 0, 420), C.btnWhite, C.txt0, 9)
corner(colorOnlyBtn, 7)
stroke(colorOnlyBtn, C.border, 1.2)
addHover(colorOnlyBtn, C.btnWhite, C.btnWhiteH)

local restoreOrigBtn = mkBtn(replacerPage, "RESTORE", UDim2.new(0.33, -12, 0, 30), UDim2.new(0.67, 0, 0, 420), C.bg2, C.txt0, 9)
corner(restoreOrigBtn, 7)
stroke(restoreOrigBtn, C.border, 1.2)
addHover(restoreOrigBtn, C.bg2, C.bg4)

-- Status Box Replacer
local repStatusBox = Instance.new("Frame")
repStatusBox.Size = UDim2.new(1, -24, 0, 50)
repStatusBox.Position = UDim2.new(0, 12, 0, 456)
repStatusBox.BackgroundColor3 = C.bg2
repStatusBox.BorderSizePixel = 0
repStatusBox.ZIndex = 17
repStatusBox.Parent = replacerPage
corner(repStatusBox, 7)
stroke(repStatusBox, C.border, 1.2)

lbl(repStatusBox, "REPLACER STATUS", UDim2.new(1, -14, 0, 11), UDim2.new(0, 8, 0, 4), C.txt2, 8, "GothamBold", "Left")
local repStatusLbl = lbl(repStatusBox, "Siap mengganti objek, warna, atau MeshPart.", UDim2.new(1, -14, 0, 28), UDim2.new(0, 8, 0, 17), C.txt1, 9, "Gotham", "Left")
repStatusLbl.TextWrapped = true

local function setRepStatus(txt, col)
    repStatusLbl.Text = tostring(txt)
    repStatusLbl.TextColor3 = col or C.txt1
end

-- Tab Switching Logic
local function setTab(mode)
    local isRep = (mode == "REPLACER")
    importerPage.Visible = not isRep
    replacerPage.Visible = isRep

    tabImporterBtn.BackgroundColor3 = (not isRep) and C.btnWhiteH or C.btnWhite
    tabImporterBtn.TextColor3 = (not isRep) and C.txt0 or C.txt2

    tabReplacerBtn.BackgroundColor3 = isRep and C.btnWhiteH or C.btnWhite
    tabReplacerBtn.TextColor3 = isRep and C.txt0 or C.txt2
end

tabImporterBtn.MouseButton1Click:Connect(function() setTab("IMPORTER") end)
tabReplacerBtn.MouseButton1Click:Connect(function() setTab("REPLACER") end)
setTab("IMPORTER")

-- Spawn MeshPart Tunggal Ringan di Depan Kamera / Karakter
spawnMeshBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    repBusy = true
    spawnMeshBtn.Text = "SPAWNING..."

    local okRun, errRun = pcall(function()
        local sz = parseVec3(meshSizeBox.Text, Vector3.new(3, 3, 3))
        local col = recolorOn and selectedColor or Color3.fromRGB(220, 224, 232)
        local spawnPivot = getNearPlayerPivot(sz)

        local mp = createLightweightMeshPart({
            meshId = meshIdBox.Text,
            size = sz,
            color = col,
            noShadow = lightNoShadow,
            pivot = spawnPivot,
            parent = workspace,
        })

        repBackup[#repBackup + 1] = {
            Clone = mp,
        }
        setRepStats(1, 0, 1)
        setRepProgress(1)
        setRepStatus("MeshPart muncul di depan pandangan (bisa di-restore).", C.ok)
    end)

    if not okRun then
        setRepStatus("Error spawn mesh: " .. tostring(errRun):sub(1, 80), C.err)
    end
    spawnMeshBtn.Text = "SPAWN MESH"
    repBusy = false
end)

-- Replacer, Color Only & Restore Button Events
replaceAllBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    local srcName = srcInputBox.Text:match("^%s*(.-)%s*$")
    local tgtName = tgtInputBox.Text:match("^%s*(.-)%s*$")

    if tgtName == "" or (not useMeshSource and srcName == "") then
        setRepStatus("Isi TARGET (dan SOURCE atau aktifkan Pakai di Replace)!", C.err)
        return
    end
    if not useMeshSource and srcName:lower() == tgtName:lower() then
        setRepStatus("Nama source dan target tidak boleh sama!", C.err)
        return
    end

    repBusy = true
    replaceAllBtn.Text = "REPLACING..."
    setRepProgress(0)
    setRepStats(0, 0, 0)
    setRepStatus("Mencari target...", C.warn)

    task.spawn(function()
        local okRun, errRun = pcall(function()
            task.wait()
            local tgtC, tgtNamed = repResolve(tgtName)
            if not tgtC and #tgtNamed == 0 then
                setRepStatus("Target tidak ditemukan!", C.err)
                return
            end

            local items = {}
            local itemSet = {}
            if not useMeshSource then
                local srcC, srcNamed = repResolve(srcName)
                if not srcC and #srcNamed == 0 then
                    setRepStatus("Source tidak ditemukan!", C.err)
                    return
                end
                items = repGetSourceItems(srcC, srcNamed)
                if #items == 0 then
                    setRepStatus("Source kosong!", C.err)
                    return
                end
                for _, v in ipairs(items) do itemSet[v] = true end
            end

            local units = {}
            for _, o in ipairs(repGetTargetUnits(tgtC, tgtNamed)) do
                local skip, p = false, o
                while p do
                    if itemSet[p] then skip = true break end
                    p = p.Parent
                end
                if not skip then units[#units + 1] = o end
            end

            if #units == 0 then
                setRepStatus("Target kosong!", C.err)
                return
            end

            local srcCount = useMeshSource and 1 or #items
            setRepStats(srcCount, #units, 0)
            setRepStatus("Memproses " .. #units .. " target...", C.warn)
            task.wait()

            local n, fail, hiddenCount = 0, 0, 0
            local srcItem = items[1]
            local meshSize = parseVec3(meshSizeBox.Text, Vector3.new(3, 3, 3))

            for _, o in ipairs(units) do
                if o.Parent then
                    local parent = o.Parent
                    local pivot = repGetPivot(o)
                    local clone

                    if useMeshSource then
                        clone = createLightweightMeshPart({
                            meshId = meshIdBox.Text,
                            size = meshSize,
                            color = recolorOn and selectedColor or Color3.fromRGB(220, 224, 232),
                            noShadow = lightNoShadow,
                            pivot = pivot,
                            parent = nil,
                        })
                        clone.Name = "IKYY_Clone"
                    else
                        clone = repSafeClone(srcItem)
                        if clone then
                            clone.Name = "IKYY_Clone"
                            pcall(repPlaceClone, clone, pivot)
                            if recolorOn then
                                pcall(applyColorToObject, clone, selectedColor, nil)
                            end
                            if lightNoShadow then
                                for _, d in ipairs(clone:GetDescendants()) do
                                    if d:IsA("BasePart") then pcall(function() d.CastShadow = false end) end
                                end
                                if clone:IsA("BasePart") then pcall(function() clone.CastShadow = false end) end
                            end
                            ApplyStudioLiteProperties(clone)
                        end
                    end

                    if clone then
                        local okp = pcall(function() clone.Parent = parent end)

                        if okp and clone.Parent == parent then
                            if carryOn then
                                pcall(repTransferEffects, o, clone)
                            end

                            local detached = pcall(function() o.Parent = nil end) and o.Parent == nil
                            local hidden
                            if not detached then
                                hidden = repHideObj(o)
                                hiddenCount += 1
                            end

                            repBackup[#repBackup + 1] = {
                                Obj = o,
                                Parent = parent,
                                Clone = clone,
                                Hidden = hidden,
                            }
                            n += 1
                        else
                            pcall(function() clone:Destroy() end)
                            fail += 1
                        end
                    else
                        fail += 1
                    end

                    if (n + fail) % 20 == 0 then
                        setRepProgress((n + fail) / #units)
                        setRepStats(srcCount, #units, n)
                        task.wait()
                    end
                end
            end

            setRepProgress(1)
            setRepStats(srcCount, #units, n)
            local msg = "Berhasil: " .. n .. " diganti"
            if useMeshSource then msg = msg .. " (MeshPart)" end
            if recolorOn then msg = msg .. " + warna" end
            if hiddenCount > 0 then msg = msg .. " (" .. hiddenCount .. " disembunyikan)" end
            if fail > 0 then msg = msg .. " | Gagal: " .. fail end
            setRepStatus(msg, n > 0 and C.ok or C.err)
        end)

        if not okRun then
            setRepStatus("Error: " .. tostring(errRun):sub(1, 80), C.err)
        end
        replaceAllBtn.Text = "REPLACE ALL"
        repBusy = false
    end)
end)

colorOnlyBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    local tgtName = tgtInputBox.Text:match("^%s*(.-)%s*$")
    if tgtName == "" then
        setRepStatus("Isi nama TARGET dulu untuk ganti warna!", C.err)
        return
    end

    repBusy = true
    colorOnlyBtn.Text = "COLORING..."
    setRepProgress(0)
    setRepStatus("Mencari target untuk ganti warna...", C.warn)

    task.spawn(function()
        local okRun, errRun = pcall(function()
            local tgtC, tgtNamed = repResolve(tgtName)
            if not tgtC and #tgtNamed == 0 then
                setRepStatus("Target tidak ditemukan!", C.err)
                return
            end

            local units = repGetTargetUnits(tgtC, tgtNamed)
            if #units == 0 then
                setRepStatus("Target kosong!", C.err)
                return
            end

            setRepStats(0, #units, 0)
            local n = 0
            for _, o in ipairs(units) do
                local colorRec = {}
                pcall(applyColorToObject, o, selectedColor, colorRec)
                if #colorRec > 0 then
                    repBackup[#repBackup + 1] = {
                        Obj = o,
                        ColorRec = colorRec,
                    }
                    n += 1
                end
                if n % 20 == 0 then
                    setRepProgress(n / #units)
                    setRepStats(0, #units, n)
                    task.wait()
                end
            end

            setRepProgress(1)
            setRepStats(0, #units, n)
            setRepStatus("Berhasil ganti warna: " .. n .. " objek target.", n > 0 and C.ok or C.err)
        end)

        if not okRun then
            setRepStatus("Error: " .. tostring(errRun):sub(1, 80), C.err)
        end
        colorOnlyBtn.Text = "COLOR ONLY"
        repBusy = false
    end)
end)

restoreOrigBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    if #repBackup == 0 then
        setRepStatus("Belum ada objek yang di-replace/diwarna untuk di-restore.", C.err)
        return
    end

    repBusy = true
    restoreOrigBtn.Text = "RESTORING..."

    for i = #repBackup, 1, -1 do
        local d = repBackup[i]
        pcall(function() if d.Clone then d.Clone:Destroy() end end)

        if d.ColorRec then
            for _, r in ipairs(d.ColorRec) do
                pcall(function() r[1][r[2]] = r[3] end)
            end
        elseif d.Hidden then
            for _, r in ipairs(d.Hidden) do
                pcall(function() r[1][r[2]] = r[3] end)
            end
        else
            pcall(function() if d.Obj and d.Parent then d.Obj.Parent = d.Parent end end)
        end
    end

    local n = #repBackup
    repBackup = {}
    setRepProgress(0)
    setRepStats(0, 0, 0)
    setRepStatus("Dikembalikan: " .. n .. " objek asli.", C.ok)
    restoreOrigBtn.Text = "RESTORE"
    repBusy = false
end)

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
            leftEmptyLbl.Text = "Tidak ditemukan file .rbxl atau .rbxm"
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
print("[IKYY Studio] RBXM/RBXL Importer + Replacer + Color + Lightweight MeshPart " .. VERSION .. " loaded!")
-- ====by ikyy
