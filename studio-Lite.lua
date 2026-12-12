-- ==== SCRIPT IMPOORT by ikyy PAKE INI (+ TOOLBOX & VOICE CHAT)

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
local StarterPack       = game:GetService("StarterPack")
local Lighting          = game:GetService("Lighting")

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
    err        = Color3.fromRGB(175, 35,  45),
}

local totalLoaded = 0

-- ════════════════════════════════
--   HTTP HELPER
-- ════════════════════════════════
local function httpRequest(url, method, headers, body)
    method = method or "GET"
    headers = headers or {}
    headers["User-Agent"] = headers["User-Agent"] or "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"

    local reqFn = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
    if type(reqFn) == "function" then
        local ok, res = pcall(reqFn, {
            Url = url,
            Method = method,
            Headers = headers,
            Body = body,
        })
        if ok and type(res) == "table" then
            return res.Body, res.StatusCode
        end
    end

    if method == "GET" then
        local ok, res = pcall(function() return game:HttpGet(url, true) end)
        if ok and type(res) == "string" then
            return res, 200
        end
    end

    return nil, nil
end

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
--   TOOLBOX & VOICE LOGIC
-- ════════════════════════════════
local ToolboxCategories = { "Model", "Decal", "Audio" }
local ToolboxDefaults = {
    Model = "free model",
    Decal = "free decal",
    Audio = "free sound",
}

local ToolboxLoadRemote  = slFolder and slFolder:FindFirstChild("LoadAssetModelToPlayerGuiServerFunction")
local ToolboxClearRemote = slFolder and slFolder:FindFirstChild("ClearAssetModelToPlayerGuiServerFunction")

local function toolboxSpawnCFrame()
    local camera = workspace.CurrentCamera
    if not camera then return CFrame.new(0, 5, 0) end
    local pos = camera.CFrame.Position
    local look = camera.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    flat = flat.Magnitude > 0.001 and flat.Unit or Vector3.new(0, 0, -1)
    local spawn = pos + flat * 14
    return CFrame.new(spawn, spawn + flat)
end

local function toolboxSearch(category, keyword, page)
    local encoded = HttpService:UrlEncode(keyword)
    local url = "https://apis.roproxy.com/toolbox-service/v1/items/list"
        .. "?category=" .. tostring(category)
        .. "&keyword=" .. encoded
        .. "&pageNumber=" .. tostring((page or 0) + 1)
        .. "&pageSize=10"

    local body = httpRequest(url, "GET")
    if body and #body > 5 then
        local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
        if ok and type(data) == "table" and type(data.data) == "table" then
            local items = {}
            for _, entry in ipairs(data.data) do
                local asset = entry.asset or {}
                local creator = entry.creator or {}
                if asset.id then
                    table.insert(items, {
                        AssetId = asset.id,
                        Name = asset.name or "Unknown asset",
                        Creator = creator.name or "Roblox",
                        CreatorId = creator.id,
                    })
                end
            end
            if #items > 0 then return items end
        end
    end

    local ok, result
    if category == "Model" or category == "Audio" then
        ok, result = pcall(InsertService.GetFreeModels, InsertService, keyword, page or 0)
    else
        ok, result = pcall(InsertService.GetFreeDecals, InsertService, keyword, page or 0)
    end
    if not ok or type(result) ~= "table" then return nil end
    local first = result[1]
    local items = first and (first.Results or first) or result
    return type(items) == "table" and items or nil
end

local function toolboxInsert(assetId, category)
    local id = tonumber(assetId)
    if not id then return false, "ID asset tidak valid" end
    local rawId = tostring(id)

    if category == "Audio" then
        local ok, err = pcall(function()
            local sound = Instance.new("Sound")
            sound.Name = "TB_" .. rawId
            sound.SoundId = "rbxassetid://" .. rawId
            sound.Volume = 0.5
            sound.Parent = workspace
        end)
        return ok, err and tostring(err) or nil
    end

    if category == "Decal" then
        local ok, err = pcall(function()
            local decal = Instance.new("Decal")
            decal.Name = "TB_" .. rawId
            decal.Texture = "rbxassetid://" .. rawId
            decal.Parent = workspace
        end)
        return ok, err and tostring(err) or nil
    end

    if not ToolboxLoadRemote then
        local ok, objects = pcall(function()
            return game:GetObjects("rbxassetid://" .. rawId)
        end)
        if not ok or type(objects) ~= "table" or #objects == 0 then
            return false, "Remote Toolbox tidak ditemukan"
        end
        local spawn = toolboxSpawnCFrame()
        for _, object in ipairs(objects) do
            object.Parent = workspace
            pcall(function()
                if object:IsA("Model") then
                    if not object.PrimaryPart then
                        for _, descendant in ipairs(object:GetDescendants()) do
                            if descendant:IsA("BasePart") then
                                object.PrimaryPart = descendant
                                break
                            end
                        end
                    end
                    if object.PrimaryPart then object:PivotTo(spawn) end
                elseif object:IsA("BasePart") then
                    object.CFrame = spawn
                end
            end)
        end
        return true
    end

    local invoked = pcall(function() ToolboxLoadRemote:InvokeServer(id) end)
    if not invoked then return false, "Gagal meminta asset ke Studio Lite" end
    task.wait(1.2)

    local playerGui = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")
    local folder = playerGui:FindFirstChild(rawId)
    if not folder then return false, "Asset tidak dikirim oleh Studio Lite" end

    local spawn = toolboxSpawnCFrame()
    local inserted = false
    for _, object in ipairs(folder:GetChildren()) do
        local isSky = object:IsA("Sky")
        local isTool = object:IsA("Tool") or object:IsA("HopperBin")
        if not isSky and not isTool then
            for _, descendant in ipairs(object:GetDescendants()) do
                if descendant:IsA("Sky") then isSky = true break end
                if descendant:IsA("Tool") or descendant:IsA("HopperBin") then isTool = true break end
            end
        end

        if isSky then
            if object:IsA("Sky") then object.Parent = Lighting end
            inserted = true
        elseif isTool then
            local character = LocalPlayer.Character
            if object:IsA("Tool") or object:IsA("HopperBin") then
                object:Clone().Parent = StarterPack
                if character then object.Parent = character else object:Destroy() end
            else
                for _, child in ipairs(object:GetChildren()) do
                    if child:IsA("Tool") or child:IsA("HopperBin") then
                        child:Clone().Parent = StarterPack
                        if character then child.Parent = character else child:Destroy() end
                    end
                end
                object:Destroy()
            end
            inserted = true
        else
            object.Parent = workspace
            pcall(function()
                if object:IsA("Model") then
                    if not object.PrimaryPart then
                        for _, descendant in ipairs(object:GetDescendants()) do
                            if descendant:IsA("BasePart") then
                                object.PrimaryPart = descendant
                                break
                            end
                        end
                    end
                    if object.PrimaryPart then object:PivotTo(spawn) end
                elseif object:IsA("BasePart") then
                    object.CFrame = spawn
                end
            end)
            inserted = true
        end
    end

    folder:Destroy()
    if ToolboxClearRemote then pcall(function() ToolboxClearRemote:InvokeServer() end) end
    return inserted, inserted and nil or "Asset kosong"
end

local function setVoiceChatEnabled(apiKey, universeId, enabled)
    apiKey = tostring(apiKey or ""):match("^%s*(.-)%s*$")
    universeId = tostring(universeId or ""):match("^%s*(.-)%s*$")

    if apiKey == "" then return false, "API Key kosong" end
    if universeId == "" or not tonumber(universeId) then return false, "Universe ID tidak valid" end

    local endpoint = "https://apis.roblox.com/cloud/v2/universes/" .. universeId
    local payload = HttpService:JSONEncode({
        voiceChat = {
            isUniverseEnabledForVoice = enabled and true or false,
        },
    })

    local body, status = httpRequest(endpoint, "PATCH", {
        ["x-api-key"] = apiKey,
        ["Content-Type"] = "application/json",
    }, payload)

    if status and (status == 200 or status == 204) then
        return true, nil
    end

    local errMsg = "Request gagal (" .. tostring(status or "?") .. ")"
    if body and #body > 0 then
        local ok, parsed = pcall(function() return HttpService:JSONDecode(body) end)
        if ok and type(parsed) == "table" then
            if parsed.message then
                errMsg = tostring(parsed.message)
            elseif type(parsed.errors) == "table" and parsed.errors[1] and parsed.errors[1].message then
                errMsg = tostring(parsed.errors[1].message)
            end
        else
            errMsg = body:sub(1, 100)
        end
    end
    return false, errMsg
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

local function lbl(parent, txt, sz, pos, col, fs, font, xalign, wrapped)
    local l = Instance.new("TextLabel")
    l.Size = sz
    l.Position = pos
    l.BackgroundTransparency = 1
    l.Text = txt
    l.TextColor3 = col or C.txt0
    l.TextSize = fs or 10
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextWrapped = wrapped or false
    l.TextTruncate = wrapped and Enum.TextTruncate.None or Enum.TextTruncate.AtEnd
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

lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 9), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "RBXL / RBXM • TOOLBOX • VOICE (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 26), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- Tab Bar: IMPORT | TOOLBOX | VOICE
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 24)
tabBar.Position = UDim2.new(0, 12, 0, 42)
tabBar.BackgroundColor3 = C.bg2
tabBar.BorderSizePixel = 0
tabBar.ZIndex = 17
tabBar.Parent = mainCard
corner(tabBar, 6)
stroke(tabBar, C.border, 1)

local tabImportBtn  = mkBtn(tabBar, "IMPORT",  UDim2.new(1/3, -4, 1, -4), UDim2.new(0, 2, 0, 2), C.bg0, C.txt0, 8)
local tabToolboxBtn = mkBtn(tabBar, "TOOLBOX", UDim2.new(1/3, -4, 1, -4), UDim2.new(1/3, 2, 0, 2), C.bg2, C.txt2, 8)
local tabVoiceBtn   = mkBtn(tabBar, "VOICE",   UDim2.new(1/3, -4, 1, -4), UDim2.new(2/3, 2, 0, 2), C.bg2, C.txt2, 8)
corner(tabImportBtn, 5)
corner(tabToolboxBtn, 5)
corner(tabVoiceBtn, 5)

local pageSize = UDim2.new(1, -24, 1, -78)
local pagePos  = UDim2.new(0, 12, 0, 70)

-- ════════════════════════════════
--   PAGE 1: IMPORT
-- ════════════════════════════════
local importPage = Instance.new("Frame")
importPage.Size = pageSize
importPage.Position = pagePos
importPage.BackgroundTransparency = 1
importPage.ZIndex = 17
importPage.Parent = mainCard

local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, 0, 0, 28)
leftSearchRow.Position = UDim2.new(0, 0, 0, 0)
leftSearchRow.BackgroundColor3 = C.bg2
leftSearchRow.BorderSizePixel = 0
leftSearchRow.ZIndex = 17
leftSearchRow.Parent = importPage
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
leftFileScroll.Size = UDim2.new(1, 0, 0, 128)
leftFileScroll.Position = UDim2.new(0, 0, 0, 34)
leftFileScroll.BackgroundColor3 = C.bg2
leftFileScroll.BorderSizePixel = 0
leftFileScroll.ScrollBarThickness = 3
leftFileScroll.ScrollBarImageColor3 = C.borderHi
leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leftFileScroll.ZIndex = 17
leftFileScroll.Parent = importPage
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

local scanBtn = mkBtn(importPage, "SCAN", UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 0, 168), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, 0, 0, 94)
progContainer.Position = UDim2.new(0, 0, 0, 208)
progContainer.BackgroundColor3 = C.bg2
progContainer.BorderSizePixel = 0
progContainer.ZIndex = 17
progContainer.Parent = importPage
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

-- ════════════════════════════════
--   PAGE 2: TOOLBOX
-- ════════════════════════════════
local toolboxPage = Instance.new("Frame")
toolboxPage.Size = pageSize
toolboxPage.Position = pagePos
toolboxPage.BackgroundTransparency = 1
toolboxPage.Visible = false
toolboxPage.ZIndex = 17
toolboxPage.Parent = mainCard

local tbSearchRow = Instance.new("Frame")
tbSearchRow.Size = UDim2.new(1, 0, 0, 28)
tbSearchRow.Position = UDim2.new(0, 0, 0, 0)
tbSearchRow.BackgroundColor3 = C.bg2
tbSearchRow.BorderSizePixel = 0
tbSearchRow.ZIndex = 17
tbSearchRow.Parent = toolboxPage
corner(tbSearchRow, 7)
stroke(tbSearchRow, C.border, 1.2)

local tbSearchInput = Instance.new("TextBox")
tbSearchInput.Size = UDim2.new(1, -66, 1, 0)
tbSearchInput.Position = UDim2.new(0, 7, 0, 0)
tbSearchInput.BackgroundTransparency = 1
tbSearchInput.Text = ""
tbSearchInput.PlaceholderText = "Search toolbox asset..."
tbSearchInput.PlaceholderColor3 = C.txt3
tbSearchInput.TextColor3 = C.txt0
tbSearchInput.Font = Enum.Font.Gotham
tbSearchInput.TextSize = 9
tbSearchInput.TextXAlignment = Enum.TextXAlignment.Left
tbSearchInput.ClearTextOnFocus = false
tbSearchInput.ZIndex = 18
tbSearchInput.Parent = tbSearchRow

local tbSearchBtn = mkBtn(tbSearchRow, "CARI", UDim2.new(0, 52, 0, 20), UDim2.new(1, -56, 0.5, -10), C.btnWhite, C.txt0, 8)
corner(tbSearchBtn, 5)
stroke(tbSearchBtn, C.border, 1)
addHover(tbSearchBtn, C.btnWhite, C.btnWhiteH)

local tbCatRow = Instance.new("Frame")
tbCatRow.Size = UDim2.new(1, 0, 0, 22)
tbCatRow.Position = UDim2.new(0, 0, 0, 32)
tbCatRow.BackgroundTransparency = 1
tbCatRow.ZIndex = 17
tbCatRow.Parent = toolboxPage

local tbActiveCat = "Model"
local tbBusy = false
local tbPageNum = 0
local tbLastKw = ToolboxDefaults.Model
local tbHasMore = false
local tbCatBtns = {}

for i, cat in ipairs(ToolboxCategories) do
    local b = mkBtn(tbCatRow, cat, UDim2.new(1/3, -4, 1, 0), UDim2.new((i-1)/3, (i-1)*2, 0, 0), cat == "Model" and C.bg0 or C.bg2, cat == "Model" and C.txt0 or C.txt2, 8)
    corner(b, 5)
    stroke(b, C.border, 1)
    tbCatBtns[cat] = b
end

local tbStatusLbl = lbl(toolboxPage, "Pilih kategori lalu tekan CARI", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 57), C.txt2, 8, "Gotham", "Left")

local tbScroll = Instance.new("ScrollingFrame")
tbScroll.Size = UDim2.new(1, 0, 0, 198)
tbScroll.Position = UDim2.new(0, 0, 0, 72)
tbScroll.BackgroundColor3 = C.bg2
tbScroll.BorderSizePixel = 0
tbScroll.ScrollBarThickness = 3
tbScroll.ScrollBarImageColor3 = C.borderHi
tbScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
tbScroll.ZIndex = 17
tbScroll.Parent = toolboxPage
corner(tbScroll, 7)
stroke(tbScroll, C.border, 1.2)

local tbLayout = Instance.new("UIListLayout")
tbLayout.Padding = UDim.new(0, 5)
tbLayout.SortOrder = Enum.SortOrder.LayoutOrder
tbLayout.Parent = tbScroll

local tbPad = Instance.new("UIPadding")
tbPad.PaddingLeft = UDim.new(0, 6)
tbPad.PaddingRight = UDim.new(0, 6)
tbPad.PaddingTop = UDim.new(0, 6)
tbPad.PaddingBottom = UDim.new(0, 6)
tbPad.Parent = tbScroll

tbLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    tbScroll.CanvasSize = UDim2.new(0, 0, 0, tbLayout.AbsoluteContentSize.Y + 12)
end)

local tbEmptyLbl = lbl(tbScroll, "Belum ada hasil asset", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 9, "Gotham", "Center", true)

local tbMoreBtn = mkBtn(toolboxPage, "MUAT LEBIH BANYAK", UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 0, 276), C.btnWhite, C.txt0, 8)
corner(tbMoreBtn, 6)
stroke(tbMoreBtn, C.border, 1)
addHover(tbMoreBtn, C.btnWhite, C.btnWhiteH)
tbMoreBtn.Visible = false

local function clearToolboxCards()
    for _, c in ipairs(tbScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    tbEmptyLbl.Visible = true
    tbHasMore = false
    tbMoreBtn.Visible = false
end

local function buildToolboxCard(item, order)
    tbEmptyLbl.Visible = false
    local assetId = item.AssetId or item.Id or item.id
    if not assetId then return end
    local assetName = tostring(item.Name or item.name or "Unknown asset")
    local creator = item.Creator or item.CreatorName or "Roblox"
    if type(creator) == "table" then creator = creator.Name or "Roblox" end

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 38)
    row.LayoutOrder = order
    row.BackgroundColor3 = C.bg3
    row.BorderSizePixel = 0
    row.ZIndex = 18
    row.Parent = tbScroll
    corner(row, 6)
    stroke(row, C.border, 1)

    local badge = Instance.new("Frame")
    badge.Size = UDim2.new(0, 42, 0, 18)
    badge.Position = UDim2.new(0, 5, 0.5, -9)
    badge.BackgroundColor3 = C.bg0
    badge.BorderSizePixel = 0
    badge.ZIndex = 19
    badge.Parent = row
    corner(badge, 4)
    stroke(badge, C.border, 1)

    lbl(badge, tbActiveCat, UDim2.new(1, 0, 1, 0), UDim2.new(0, 0, 0, 0), C.txt0, 7, "GothamBold", "Center")

    lbl(row, assetName, UDim2.new(1, -108, 0, 14), UDim2.new(0, 52, 0, 3), C.txt0, 9, "GothamBold", "Left")
    lbl(row, tostring(creator) .. " • ID " .. tostring(assetId), UDim2.new(1, -108, 0, 11), UDim2.new(0, 52, 0, 20), C.txt2, 7, "Gotham", "Left")

    local insBtn = mkBtn(row, "INSERT", UDim2.new(0, 50, 0, 24), UDim2.new(1, -55, 0.5, -12), C.bg0, C.txt0, 8)
    corner(insBtn, 5)
    stroke(insBtn, C.border, 1)
    addHover(insBtn, C.bg0, C.bg4)

    insBtn.MouseButton1Click:Connect(function()
        if not insBtn.Active then return end
        insBtn.Active = false
        insBtn.Text = "..."
        tbStatusLbl.Text = "Memasukkan " .. assetName .. "..."
        tbStatusLbl.TextColor3 = C.warn

        task.spawn(function()
            local ok, err = toolboxInsert(assetId, tbActiveCat)
            if ok then
                insBtn.Text = "DONE"
                insBtn.TextColor3 = C.ok
                tbStatusLbl.Text = "Inserted: " .. assetName
                tbStatusLbl.TextColor3 = C.ok
            else
                insBtn.Text = "FAIL"
                insBtn.TextColor3 = C.err
                tbStatusLbl.Text = tostring(err or "Insert gagal")
                tbStatusLbl.TextColor3 = C.err
            end
            task.wait(1.5)
            insBtn.Text = "INSERT"
            insBtn.TextColor3 = C.txt0
            insBtn.Active = true
        end)
    end)
end

local function loadToolboxPage(kw, pg)
    if tbBusy then return end
    tbBusy = true
    tbStatusLbl.Text = "Mencari " .. tbActiveCat .. "..."
    tbStatusLbl.TextColor3 = C.warn
    if pg == 0 then clearToolboxCards() end

    task.spawn(function()
        local res = toolboxSearch(tbActiveCat, kw, pg)
        tbBusy = false
        if not res or #res == 0 then
            tbStatusLbl.Text = pg == 0 and ('Tidak ada hasil untuk "' .. kw .. '"') or "Batas hasil tercapai"
            tbStatusLbl.TextColor3 = C.warn
            tbHasMore = false
            tbMoreBtn.Visible = false
            return
        end
        for idx, item in ipairs(res) do
            buildToolboxCard(item, pg * 20 + idx)
        end
        tbPageNum = pg
        tbLastKw = kw
        tbHasMore = #res >= 10
        tbMoreBtn.Visible = tbHasMore
        tbMoreBtn.Text = "MUAT LEBIH BANYAK • HAL " .. tostring(pg + 2)
        tbStatusLbl.Text = '"' .. kw .. '" • ' .. tostring(#res) .. " hasil"
        tbStatusLbl.TextColor3 = C.ok
    end)
end

for cat, b in pairs(tbCatBtns) do
    b.MouseButton1Click:Connect(function()
        if tbBusy or tbActiveCat == cat then return end
        tbActiveCat = cat
        tbSearchInput.Text = ""
        for k, btn in pairs(tbCatBtns) do
            local act = (k == cat)
            btn.BackgroundColor3 = act and C.bg0 or C.bg2
            btn.TextColor3 = act and C.txt0 or C.txt2
        end
        loadToolboxPage(ToolboxDefaults[cat], 0)
    end)
end

tbSearchBtn.MouseButton1Click:Connect(function()
    local kw = tbSearchInput.Text:match("^%s*(.-)%s*$")
    loadToolboxPage((kw and kw ~= "") and kw or ToolboxDefaults[tbActiveCat], 0)
end)

tbSearchInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        local kw = tbSearchInput.Text:match("^%s*(.-)%s*$")
        loadToolboxPage((kw and kw ~= "") and kw or ToolboxDefaults[tbActiveCat], 0)
    end
end)

tbMoreBtn.MouseButton1Click:Connect(function()
    if tbHasMore and not tbBusy then
        loadToolboxPage(tbLastKw, tbPageNum + 1)
    end
end)

-- ════════════════════════════════
--   PAGE 3: VOICE CHAT
-- ════════════════════════════════
local voicePage = Instance.new("Frame")
voicePage.Size = pageSize
voicePage.Position = pagePos
voicePage.BackgroundTransparency = 1
voicePage.Visible = false
voicePage.ZIndex = 17
voicePage.Parent = mainCard

local vcInfoBox = Instance.new("Frame")
vcInfoBox.Size = UDim2.new(1, 0, 0, 56)
vcInfoBox.Position = UDim2.new(0, 0, 0, 0)
vcInfoBox.BackgroundColor3 = C.bg2
vcInfoBox.BorderSizePixel = 0
vcInfoBox.ZIndex = 17
vcInfoBox.Parent = voicePage
corner(vcInfoBox, 7)
stroke(vcInfoBox, C.border, 1.2)

lbl(vcInfoBox, "OPEN CLOUD VOICE SETTINGS", UDim2.new(1, -14, 0, 14), UDim2.new(0, 7, 0, 5), C.txt0, 9, "GothamBold", "Left")
lbl(vcInfoBox, "Scope: universe-voice-settings:write • IP: 0.0.0.0/0 • Isi Universe ID target.", UDim2.new(1, -14, 0, 28), UDim2.new(0, 7, 0, 21), C.txt2, 8, "Gotham", "Left", true)

lbl(voicePage, "API KEY", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 62), C.txt1, 8, "GothamBold", "Left")

local vcKeyRow = Instance.new("Frame")
vcKeyRow.Size = UDim2.new(1, 0, 0, 30)
vcKeyRow.Position = UDim2.new(0, 0, 0, 77)
vcKeyRow.BackgroundColor3 = C.bg2
vcKeyRow.BorderSizePixel = 0
vcKeyRow.ZIndex = 17
vcKeyRow.Parent = voicePage
corner(vcKeyRow, 7)
stroke(vcKeyRow, C.border, 1.2)

local vcKeyInput = Instance.new("TextBox")
vcKeyInput.Size = UDim2.new(1, -60, 1, 0)
vcKeyInput.Position = UDim2.new(0, 7, 0, 0)
vcKeyInput.BackgroundTransparency = 1
vcKeyInput.Text = ""
vcKeyInput.PlaceholderText = "Paste Open Cloud API Key..."
vcKeyInput.PlaceholderColor3 = C.txt3
vcKeyInput.TextColor3 = C.txt0
vcKeyInput.Font = Enum.Font.Gotham
vcKeyInput.TextSize = 9
vcKeyInput.TextXAlignment = Enum.TextXAlignment.Left
vcKeyInput.ClearTextOnFocus = false
vcKeyInput.ZIndex = 18
vcKeyInput.Parent = vcKeyRow

local vcCopyBtn = mkBtn(vcKeyRow, "COPY", UDim2.new(0, 46, 0, 22), UDim2.new(1, -50, 0.5, -11), C.bg0, C.txt0, 8)
corner(vcCopyBtn, 5)
stroke(vcCopyBtn, C.border, 1)
addHover(vcCopyBtn, C.bg0, C.bg4)

lbl(voicePage, "UNIVERSE ID", UDim2.new(1, 0, 0, 13), UDim2.new(0, 0, 0, 113), C.txt1, 8, "GothamBold", "Left")

local vcUnivRow = Instance.new("Frame")
vcUnivRow.Size = UDim2.new(1, 0, 0, 30)
vcUnivRow.Position = UDim2.new(0, 0, 0, 128)
vcUnivRow.BackgroundColor3 = C.bg2
vcUnivRow.BorderSizePixel = 0
vcUnivRow.ZIndex = 17
vcUnivRow.Parent = voicePage
corner(vcUnivRow, 7)
stroke(vcUnivRow, C.border, 1.2)

local vcUnivInput = Instance.new("TextBox")
vcUnivInput.Size = UDim2.new(1, -14, 1, 0)
vcUnivInput.Position = UDim2.new(0, 7, 0, 0)
vcUnivInput.BackgroundTransparency = 1
vcUnivInput.Text = tostring(game.GameId)
vcUnivInput.PlaceholderText = "Universe ID..."
vcUnivInput.PlaceholderColor3 = C.txt3
vcUnivInput.TextColor3 = C.txt0
vcUnivInput.Font = Enum.Font.Gotham
vcUnivInput.TextSize = 9
vcUnivInput.TextXAlignment = Enum.TextXAlignment.Left
vcUnivInput.ClearTextOnFocus = false
vcUnivInput.ZIndex = 18
vcUnivInput.Parent = vcUnivRow

local vcToggleRow = Instance.new("Frame")
vcToggleRow.Size = UDim2.new(1, 0, 0, 34)
vcToggleRow.Position = UDim2.new(0, 0, 0, 166)
vcToggleRow.BackgroundColor3 = C.bg2
vcToggleRow.BorderSizePixel = 0
vcToggleRow.ZIndex = 17
vcToggleRow.Parent = voicePage
corner(vcToggleRow, 7)
stroke(vcToggleRow, C.border, 1.2)

local vcStateLbl = lbl(vcToggleRow, "Voice Chat: OFF", UDim2.new(1, -90, 1, 0), UDim2.new(0, 8, 0, 0), C.txt2, 9, "GothamBold", "Left")
local vcToggleBtn = mkBtn(vcToggleRow, "OFF", UDim2.new(0, 68, 0, 24), UDim2.new(1, -74, 0.5, -12), C.bg0, C.txt0, 8)
corner(vcToggleBtn, 5)
stroke(vcToggleBtn, C.border, 1)
addHover(vcToggleBtn, C.bg0, C.bg4)

local vcEnabled = false
vcToggleBtn.MouseButton1Click:Connect(function()
    vcEnabled = not vcEnabled
    vcToggleBtn.Text = vcEnabled and "ON" or "OFF"
    vcToggleBtn.TextColor3 = vcEnabled and C.ok or C.txt0
    vcStateLbl.Text = vcEnabled and "Voice Chat: ON" or "Voice Chat: OFF"
    vcStateLbl.TextColor3 = vcEnabled and C.ok or C.txt2
end)

vcCopyBtn.MouseButton1Click:Connect(function()
    if vcKeyInput.Text == "" then return end
    local clipFn = setclipboard or (syn and syn.write_clipboard)
    if type(clipFn) == "function" then
        pcall(clipFn, vcKeyInput.Text)
        vcCopyBtn.Text = "COPIED"
        task.wait(1)
        vcCopyBtn.Text = "COPY"
    end
end)

local vcApplyBtn = mkBtn(voicePage, "TERAPKAN VOICE CHAT", UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 0, 208), C.btnWhite, C.txt0, 10)
corner(vcApplyBtn, 7)
stroke(vcApplyBtn, C.border, 1.2)
shimmerBtn(vcApplyBtn)
addHover(vcApplyBtn, C.btnWhite, C.btnWhiteH)

local vcStatusBox = Instance.new("Frame")
vcStatusBox.Size = UDim2.new(1, 0, 0, 52)
vcStatusBox.Position = UDim2.new(0, 0, 0, 250)
vcStatusBox.BackgroundColor3 = C.bg2
vcStatusBox.BorderSizePixel = 0
vcStatusBox.ZIndex = 17
vcStatusBox.Parent = voicePage
corner(vcStatusBox, 7)
stroke(vcStatusBox, C.border, 1.2)

local vcStatusLbl = lbl(vcStatusBox, "Siap mengirim pengaturan Voice Chat ke Open Cloud.", UDim2.new(1, -14, 1, -10), UDim2.new(0, 7, 0, 5), C.txt1, 8, "Gotham", "Left", true)

vcApplyBtn.MouseButton1Click:Connect(function()
    if not vcApplyBtn.Active then return end
    vcApplyBtn.Active = false
    vcApplyBtn.Text = "MEMPROSES..."
    vcStatusLbl.Text = "Menghubungi Roblox Open Cloud..."
    vcStatusLbl.TextColor3 = C.warn

    task.spawn(function()
        local ok, err = setVoiceChatEnabled(vcKeyInput.Text, vcUnivInput.Text, vcEnabled)
        if ok then
            vcStatusLbl.Text = "Berhasil: Voice Chat " .. (vcEnabled and "DIAKTIFKAN" or "DINONAKTIFKAN") .. " (Universe " .. tostring(vcUnivInput.Text) .. ")"
            vcStatusLbl.TextColor3 = C.ok
        else
            vcStatusLbl.Text = "Gagal: " .. tostring(err or "Terjadi kesalahan")
            vcStatusLbl.TextColor3 = C.err
        end
        vcApplyBtn.Text = "TERAPKAN VOICE CHAT"
        vcApplyBtn.Active = true
    end)
end)

-- ════════════════════════════════
--   TAB SWITCHING & PANEL CONTROLS
-- ════════════════════════════════
local activeTab = "Import"
local toolboxInitialized = false

local function setTab(tabName)
    activeTab = tabName
    importPage.Visible  = (tabName == "Import")
    toolboxPage.Visible = (tabName == "Toolbox")
    voicePage.Visible   = (tabName == "Voice")

    local map = {
        { btn = tabImportBtn,  name = "Import" },
        { btn = tabToolboxBtn, name = "Toolbox" },
        { btn = tabVoiceBtn,   name = "Voice" },
    }
    for _, item in ipairs(map) do
        local act = (item.name == tabName)
        item.btn.BackgroundColor3 = act and C.bg0 or C.bg2
        item.btn.TextColor3 = act and C.txt0 or C.txt2
    end

    if tabName == "Toolbox" and not toolboxInitialized then
        toolboxInitialized = true
        loadToolboxPage(ToolboxDefaults[tbActiveCat], 0)
    end
end

tabImportBtn.MouseButton1Click:Connect(function() setTab("Import") end)
tabToolboxBtn.MouseButton1Click:Connect(function() setTab("Toolbox") end)
tabVoiceBtn.MouseButton1Click:Connect(function() setTab("Voice") end)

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
print("[IKYY Studio] RBXM/RBXL Importer + Toolbox + Voice " .. VERSION .. " loaded!")
-- ====by ikyy
