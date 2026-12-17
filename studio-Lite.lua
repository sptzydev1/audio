-- ==== SCRIPT IMPOORT by ikyy PAKE INI (+ REPLACER, RESTORE, COLOR & MAP JSON COPY/IMPORT)

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ALLOWED_PLACE_ID = 0
if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
    warn("[IKYY Importer] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
    return
end

local Players             = game:GetService("Players")
local ReplicatedStorage   = game:GetService("ReplicatedStorage")
local HttpService         = game:GetService("HttpService")
local InsertService       = game:GetService("InsertService")
local MarketplaceService  = game:GetService("MarketplaceService")
local CollectionService   = game:GetService("CollectionService")
local CoreGui             = game:GetService("CoreGui")
local TweenService        = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v22.3"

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
        if count % 8 == 0 then task.wait() end
    end
    return count
end

local function ApplyStudioLiteProperties(obj, preserveExactCFrame)
    if not obj then return end
    local savedParts = {}
    if preserveExactCFrame then
        if obj:IsA("BasePart") then
            savedParts[obj] = obj.CFrame
        end
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") then
                savedParts[d] = d.CFrame
            end
        end
    end

    pcall(function()
        if obj:IsA("BasePart") then
            local oa, oc = obj.Anchored, obj.CanCollide
            obj.Anchored = true
            if obj:GetAttribute("SL_Anchored") == nil then obj:SetAttribute("SL_Anchored", oa) end
            if obj:GetAttribute("SL_CanCollide") == nil then obj:SetAttribute("SL_CanCollide", oc) end
        end
    end)
    for _, child in ipairs(obj:GetChildren()) do
        ApplyStudioLiteProperties(child, false)
    end

    if preserveExactCFrame then
        for part, cf in pairs(savedParts) do
            if part and part.Parent then
                pcall(function() part.CFrame = cf end)
            end
        end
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

local function safeReadFile(p)
    if type(readfile) ~= "function" then return nil end
    local ok, d = pcall(readfile, p)
    return (ok and type(d) == "string") and d or nil
end

local function safeWriteFile(p, content)
    if type(writefile) ~= "function" then
        return false, "writefile tidak tersedia di executor"
    end
    local ok, err = pcall(writefile, p, content)
    if not ok then
        return false, tostring(err)
    end
    return true, p
end

local setProgress
local setJsonStatus

local function insertObjectsWithProgress(objects, isRbxl, sourceMap, onPct)
    local count = 0
    local total = math.max(1, #objects)
    for idx, obj in ipairs(objects) do
        pcall(function()
            local target = (isRbxl and (SVC_MAP[obj.ClassName] or SVC_MAP[obj.Name])) or workspace
            if target == workspace and obj:IsA("Service") then
                target = ReplicatedStorage
            end
            if isRbxl and target ~= workspace then
                local chList = obj:GetChildren()
                for cIdx, ch in ipairs(chList) do
                    pcall(function()
                        ch.Parent = target
                        injectAllScripts(ch, sourceMap)
                        ApplyStudioLiteProperties(ch, true)
                        LoadAssetsToSLServer(ch)
                        count += 1
                    end)
                    if onPct then
                        local subPct = ((idx - 1) + (cIdx / math.max(1, #chList))) / total
                        onPct(0.35 + subPct * 0.65, count)
                    end
                    if cIdx % 4 == 0 then task.wait() end
                end
            else
                obj.Parent = target
                injectAllScripts(obj, sourceMap)
                ApplyStudioLiteProperties(obj, true)
                LoadAssetsToSLServer(obj)
                count += 1
            end
        end)
        if onPct then
            onPct(0.35 + (idx / total) * 0.65, count)
        end
        task.wait()
    end
    return count
end

local function loadFile(fileInfo)
    local isRbxl = fileInfo.ftype == "RBXL"
    local function reportPct(pct, label)
        local p = math.clamp(pct or 0, 0, 1)
        local pctInt = math.floor(p * 100)
        if setProgress then
            setProgress(p, (label or "IMPORTING") .. " " .. pctInt .. "%")
        end
    end

    reportPct(0.08, "READING " .. fileInfo.name)
    task.wait()
    local data = safeReadFile(fileInfo.path)
    if not data or #data == 0 then
        return false, "readfile gagal"
    end

    reportPct(0.22, "PARSING SCRIPTS")
    task.wait()
    local sourceMap = {}
    if not isRbxl then
        local ok, sources = pcall(parseRBXMForSources, data)
        if ok and type(sources) == "table" then sourceMap = sources end
    end

    reportPct(0.35, "BUILDING OBJECTS")
    task.wait()

    local function onInsertPct(p, loadedCount)
        reportPct(p, "INSERTING (" .. tostring(loadedCount) .. " obj)")
    end

    if isRbxl then
        if type(getcustomasset) == "function" then
            local ok1, aid = pcall(getcustomasset, fileInfo.path)
            if ok1 and aid then
                local ok2, objs = pcall(function() return game:GetObjects(aid) end)
                if ok2 and objs and #objs > 0 then
                    local n = insertObjectsWithProgress(objs, isRbxl, sourceMap, onInsertPct)
                    reportPct(1, "IMPORT DONE")
                    return true, n .. " object(s) loaded from RBXL (100%)"
                end
            end
        end

        local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
        if ok3 and o3 and #o3 > 0 then
            local n = insertObjectsWithProgress(o3, isRbxl, sourceMap, onInsertPct)
            reportPct(1, "IMPORT DONE")
            return true, n .. " object(s) loaded from RBXL (100%)"
        end

        if InsertService then
            local assetId = fileInfo.path:match("%d+")
            if assetId then
                local ok4, obj = pcall(function() return InsertService:LoadAsset(tonumber(assetId)) end)
                if ok4 and obj then
                    local n = insertObjectsWithProgress({ obj }, isRbxl, sourceMap, onInsertPct)
                    reportPct(1, "IMPORT DONE")
                    return true, n .. " object(s) loaded from RBXL (100%)"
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
                local n = insertObjectsWithProgress(objs, isRbxl, sourceMap, onInsertPct)
                reportPct(1, "IMPORT DONE")
                return true, n .. " object(s) loaded (100%)"
            end
        end
    end

    local ok3, o3 = pcall(function() return game:GetObjects("rbxasset://" .. fileInfo.path) end)
    if ok3 and o3 and #o3 > 0 then
        local n = insertObjectsWithProgress(o3, isRbxl, sourceMap, onInsertPct)
        reportPct(1, "IMPORT DONE")
        return true, n .. " object(s) loaded (100%)"
    end

    return false, "Semua metode load gagal"
end

-- ════════════════════════════════
--   FILE SCANNER (.RBXL / .RBXM / .JSON)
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
    elseif n:match("%.rbxmx?$") then return "RBXM"
    elseif n:match("%.json$") then return "JSON" end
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

local function scanDeep(folder, depth, results, seen, filterExt)
    if depth > 4 or seen[folder] then return end
    seen[folder] = true
    local list = safeListFiles(folder)
    if not list then return end

    for _, path in ipairs(list) do
        local name = getFileName(path)
        local ftype = getFileType(name)
        if ftype and not seen[path] and (not filterExt or ftype == filterExt) then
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
            scanDeep(path, depth + 1, results, seen, filterExt)
        end
    end
end

local function scanAll(filterExt)
    local results, seen = {}, {}
    for _, p in ipairs(SCAN_PATHS) do
        if safeListFiles(p) then
            scanDeep(p, 0, results, seen, filterExt)
        end
    end
    return results
end

-- ════════════════════════════════
--   REPLACER, RESTORE & COLOR LOGIC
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

-- ════════════════════════════════
--   MAP JSON (EXACT CFRAME + FULL ROBLOX STUDIO PROPS + LOOP PROGRESS)
-- ════════════════════════════════
local EXPORTABLE_CLASSES = {
    Folder = true, Model = true, Part = true, WedgePart = true, CornerWedgePart = true,
    TrussPart = true, SpawnLocation = true, Seat = true, VehicleSeat = true,
    MeshPart = true, UnionOperation = true, Decal = true, Texture = true,
    SpecialMesh = true, PointLight = true, SpotLight = true, SurfaceLight = true,
    ParticleEmitter = true, Fire = true, Smoke = true, Sparkles = true,
    Highlight = true, SelectionBox = true, Sound = true,
    ProximityPrompt = true, ClickDetector = true,
    BillboardGui = true, SurfaceGui = true,
    Script = true, LocalScript = true, ModuleScript = true,
}

local function sanitizeGameFileName(rawName)
    local clean = tostring(rawName or ""):gsub("[\\/:*?\"<>|]", "_"):gsub("%s+", "_")
    clean = clean:gsub("_+", "_"):gsub("^_+", ""):gsub("_+$", "")
    if clean == "" then
        clean = "Place_" .. tostring(game.PlaceId)
    end
    return clean .. ".json"
end

local function getGameFileName()
    local gameName = nil
    pcall(function()
        local info = MarketplaceService:GetProductInfo(game.PlaceId)
        if info and type(info.Name) == "string" and info.Name ~= "" then
            gameName = info.Name
        end
    end)
    if not gameName or gameName == "" then
        pcall(function()
            if game.Name and game.Name ~= "" and game.Name ~= "Roblox" then
                gameName = game.Name
            end
        end)
    end
    return sanitizeGameFileName(gameName)
end

local function cframeToArray(cf)
    local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
    return { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
end

local function arrayToCFrame(arr)
    if type(arr) ~= "table" or #arr < 12 then
        return CFrame.new()
    end
    return CFrame.new(
        tonumber(arr[1]) or 0, tonumber(arr[2]) or 0, tonumber(arr[3]) or 0,
        tonumber(arr[4]) or 1, tonumber(arr[5]) or 0, tonumber(arr[6]) or 0,
        tonumber(arr[7]) or 0, tonumber(arr[8]) or 1, tonumber(arr[9]) or 0,
        tonumber(arr[10]) or 0, tonumber(arr[11]) or 0, tonumber(arr[12]) or 1
    )
end

local function vec3ToArray(v)
    return { v.X, v.Y, v.Z }
end

local function arrayToVec3(arr, fallback)
    if type(arr) ~= "table" or #arr < 3 then
        return fallback or Vector3.new(1, 1, 1)
    end
    return Vector3.new(tonumber(arr[1]) or 0, tonumber(arr[2]) or 0, tonumber(arr[3]) or 0)
end

local function colorToArray(col)
    return { col.R, col.G, col.B }
end

local function arrayToColor(arr)
    if type(arr) ~= "table" or #arr < 3 then
        return Color3.new(1, 1, 1)
    end
    return Color3.new(
        math.clamp(tonumber(arr[1]) or 1, 0, 1),
        math.clamp(tonumber(arr[2]) or 1, 0, 1),
        math.clamp(tonumber(arr[3]) or 1, 0, 1)
    )
end

local function encodeAttributeValue(val)
    local t = typeof(val)
    if t == "string" or t == "number" or t == "boolean" then
        return { t = t, v = val }
    elseif t == "Color3" then
        return { t = "Color3", v = colorToArray(val) }
    elseif t == "Vector3" then
        return { t = "Vector3", v = vec3ToArray(val) }
    elseif t == "CFrame" then
        return { t = "CFrame", v = cframeToArray(val) }
    elseif t == "Vector2" then
        return { t = "Vector2", v = { val.X, val.Y } }
    end
    return nil
end

local function decodeAttributeValue(entry)
    if type(entry) ~= "table" then return nil end
    local t, v = entry.t, entry.v
    if t == "string" or t == "number" or t == "boolean" then
        return v
    elseif t == "Color3" then
        return arrayToColor(v)
    elseif t == "Vector3" then
        return arrayToVec3(v)
    elseif t == "CFrame" then
        return arrayToCFrame(v)
    elseif t == "Vector2" and type(v) == "table" then
        return Vector2.new(tonumber(v[1]) or 0, tonumber(v[2]) or 0)
    end
    return nil
end

local function captureTargetSnapshot(targetInst)
    if not targetInst or typeof(targetInst) ~= "Instance" then return nil end
    local snap = {
        className = targetInst.ClassName,
        name = targetInst.Name,
        parentName = targetInst.Parent and targetInst.Parent.Name or "Workspace",
        parentClass = targetInst.Parent and targetInst.Parent.ClassName or "Workspace",
        pivot = cframeToArray(repGetPivot(targetInst)),
    }
    pcall(function()
        if targetInst:IsA("BasePart") then
            snap.cf = cframeToArray(targetInst.CFrame)
            snap.size = vec3ToArray(targetInst.Size)
            snap.col = colorToArray(targetInst.Color)
            snap.mat = targetInst.Material.Name
            pcall(function() snap.matVar = targetInst.MaterialVariant end)
            snap.tr = targetInst.Transparency
            snap.refl = targetInst.Reflectance
            snap.anc = targetInst.Anchored
            snap.colide = targetInst.CanCollide
            pcall(function() snap.canQuery = targetInst.CanQuery end)
            pcall(function() snap.canTouch = targetInst.CanTouch end)
            pcall(function() snap.shd = targetInst.CastShadow end)
            pcall(function() snap.massless = targetInst.Massless end)
        end
    end)
    return snap
end

local function serializeInstance(inst, depth, counter, onStep)
    if not inst or not EXPORTABLE_CLASSES[inst.ClassName] then return nil end
    if inst.Name == "IKYY_Clone" or inst.Name == "VNY_Clone" then return nil end
    if (depth or 0) > 25 then return nil end

    counter.nodes = (counter.nodes or 0) + 1
    if counter.nodes > 3000 then return nil end

    if onStep then
        onStep(counter.nodes)
    end

    local node = {
        c = inst.ClassName,
        n = inst.Name,
        parentName = inst.Parent and inst.Parent.Name or nil,
        parentClass = inst.Parent and inst.Parent.ClassName or nil,
        p = {},
        attrs = {},
        tags = {},
        ch = {},
    }

    pcall(function()
        for k, v in pairs(inst:GetAttributes()) do
            local enc = encodeAttributeValue(v)
            if enc then node.attrs[k] = enc end
        end
    end)
    pcall(function()
        local tags = CollectionService:GetTags(inst)
        if #tags > 0 then node.tags = tags end
    end)

    local p = node.p

    if inst:IsA("BasePart") then
        p.size = vec3ToArray(inst.Size)
        p.cf = cframeToArray(inst.CFrame)
        p.col = colorToArray(inst.Color)
        p.mat = inst.Material.Name
        pcall(function() p.matVar = inst.MaterialVariant end)
        p.tr = inst.Transparency
        p.refl = inst.Reflectance
        p.anc = inst.Anchored
        p.colide = inst.CanCollide
        pcall(function() p.canQuery = inst.CanQuery end)
        pcall(function() p.canTouch = inst.CanTouch end)
        pcall(function() p.shd = inst.CastShadow end)
        pcall(function() p.massless = inst.Massless end)
        pcall(function() p.cGroup = inst.CollisionGroup end)
        pcall(function() p.topS = inst.TopSurface.Name end)
        pcall(function() p.botS = inst.BottomSurface.Name end)
        pcall(function() p.frontS = inst.FrontSurface.Name end)
        pcall(function() p.backS = inst.BackSurface.Name end)
        pcall(function() p.leftS = inst.LeftSurface.Name end)
        pcall(function() p.rightS = inst.RightSurface.Name end)
        pcall(function()
            local cpp = inst.CustomPhysicalProperties
            if cpp then
                p.cpp = { cpp.Density, cpp.Friction, cpp.Elasticity, cpp.FrictionWeight, cpp.ElasticityWeight }
            end
        end)

        if inst:IsA("Part") then
            p.shape = inst.Shape.Name
        elseif inst:IsA("MeshPart") then
            p.meshId = inst.MeshId
            p.texId = inst.TextureID
            pcall(function() p.dblSide = inst.DoubleSided end)
            pcall(function() p.rFid = inst.RenderFidelity.Name end)
        elseif inst:IsA("SpawnLocation") then
            p.neutral = inst.Neutral
            p.enabled = inst.Enabled
            p.duration = inst.Duration
        elseif inst:IsA("Seat") or inst:IsA("VehicleSeat") then
            p.disabled = inst.Disabled
        end
    elseif inst:IsA("Model") then
        pcall(function() p.pivot = cframeToArray(inst:GetPivot()) end)
        if inst.PrimaryPart then
            p.primaryPart = inst.PrimaryPart.Name
        end
        pcall(function() p.lod = inst.LevelOfDetail.Name end)
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        p.tex = inst.Texture
        p.tr = inst.Transparency
        p.face = inst.Face.Name
        pcall(function() p.col = colorToArray(inst.Color3) end)
        pcall(function() p.zIdx = inst.ZIndex end)
        if inst:IsA("Texture") then
            p.stu = inst.StudsPerTileU
            p.stv = inst.StudsPerTileV
            p.osu = inst.OffsetStudsU
            p.osv = inst.OffsetStudsV
        end
    elseif inst:IsA("SpecialMesh") then
        p.meshId = inst.MeshId
        p.texId = inst.TextureId
        p.scale = vec3ToArray(inst.Scale)
        p.offset = vec3ToArray(inst.Offset)
        p.mtype = inst.MeshType.Name
        p.vcol = vec3ToArray(inst.VertexColor)
    elseif inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
        p.col = colorToArray(inst.Color)
        p.bright = inst.Brightness
        p.range = inst.Range
        pcall(function() p.shd = inst.Shadows end)
        p.en = inst.Enabled
        if inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
            p.angle = inst.Angle
            p.face = inst.Face.Name
        end
    elseif inst:IsA("Highlight") then
        p.fillCol = colorToArray(inst.FillColor)
        p.outCol = colorToArray(inst.OutlineColor)
        p.fillTr = inst.FillTransparency
        p.outTr = inst.OutlineTransparency
        p.en = inst.Enabled
        pcall(function() p.depthMode = inst.DepthMode.Name end)
    elseif inst:IsA("SelectionBox") then
        p.col = colorToArray(inst.Color3)
        p.lineTh = inst.LineThickness
        p.tr = inst.Transparency
        p.surfTr = inst.SurfaceTransparency
        p.surfCol = colorToArray(inst.SurfaceColor3)
        p.vis = inst.Visible
    elseif inst:IsA("ParticleEmitter") then
        p.tex = inst.Texture
        p.rate = inst.Rate
        p.en = inst.Enabled
        p.le = inst.LightEmission
        p.lifeMin = inst.Lifetime.Min
        p.lifeMax = inst.Lifetime.Max
        p.spdMin = inst.Speed.Min
        p.spdMax = inst.Speed.Max
    elseif inst:IsA("Sound") then
        p.soundId = inst.SoundId
        p.vol = inst.Volume
        p.spd = inst.PlaybackSpeed
        p.looped = inst.Looped
        p.playing = inst.Playing
        p.rollMax = inst.RollOffMaxDistance
        p.rollMin = inst.RollOffMinDistance
    elseif inst:IsA("ProximityPrompt") then
        p.actionText = inst.ActionText
        p.objectText = inst.ObjectText
        p.hold = inst.HoldDuration
        p.dist = inst.MaxActivationDistance
        p.en = inst.Enabled
    elseif inst:IsA("ClickDetector") then
        p.dist = inst.MaxActivationDistance
        p.cursor = inst.CursorIcon
    elseif inst:IsA("LuaSourceContainer") then
        local src = _G.MA_IMPORTER_SOURCES[inst]
        if not src then
            pcall(function() src = inst.Source end)
        end
        if type(src) == "string" and #src > 0 then
            p.src = src
        end
    end

    for _, child in ipairs(inst:GetChildren()) do
        local sChild = serializeInstance(child, (depth or 0) + 1, counter, onStep)
        if sChild then
            node.ch[#node.ch + 1] = sChild
        end
    end

    return node
end

local function estimateDescendantNodes(roots, maxCap)
    local est = 0
    for _, r in ipairs(roots) do
        est += 1
        for _, d in ipairs(r:GetDescendants()) do
            if EXPORTABLE_CLASSES[d.ClassName] and d.Name ~= "IKYY_Clone" and d.Name ~= "VNY_Clone" then
                est += 1
                if est >= maxCap then return maxCap end
            end
        end
    end
    return math.max(1, est)
end

local function countPayloadNodes(node)
    if type(node) ~= "table" then return 0 end
    local n = 1
    if type(node.ch) == "table" then
        for _, ch in ipairs(node.ch) do
            n += countPayloadNodes(ch)
        end
    end
    return n
end

local function exportMapAutoByGameName(filterName, onProgress)
    local cleanFilter = tostring(filterName or ""):match("^%s*(.-)%s*$")
    local roots = {}
    local targetSnapshot = nil

    if onProgress then onProgress(0.05, "Mencari target/map... 5%") end
    task.wait()

    if cleanFilter ~= "" then
        local c, named = repResolve(cleanFilter)
        if c then
            roots = { c }
            targetSnapshot = captureTargetSnapshot(c)
        elseif #named > 0 then
            roots = repOutermost(named)
            targetSnapshot = captureTargetSnapshot(named[1])
        else
            return false, "Objek/folder '" .. cleanFilter .. "' tidak ditemukan"
        end
    else
        for _, child in ipairs(workspace:GetChildren()) do
            if not child:IsA("Camera") and not child:IsA("Terrain") and child.Name ~= "IKYY_Clone" then
                roots[#roots + 1] = child
            end
        end
        targetSnapshot = {
            className = "Folder",
            name = "Workspace",
            parentName = "Game",
            parentClass = "Workspace",
            pivot = cframeToArray(CFrame.new()),
        }
    end

    local estTotal = estimateDescendantNodes(roots, 3000)
    local counter = { nodes = 0 }
    local serializedRoots = {}

    for rIdx, r in ipairs(roots) do
        local s = serializeInstance(r, 0, counter, function(curNodes)
            if counter.nodes % 25 == 0 and onProgress then
                local ratio = math.clamp(counter.nodes / estTotal, 0, 1)
                local pct = 0.10 + ratio * 0.65
                onProgress(pct, string.format("Copying %d/%d obj... %d%%", counter.nodes, estTotal, math.floor(pct * 100)))
                task.wait()
            end
        end)
        if s then
            serializedRoots[#serializedRoots + 1] = s
        end
        if onProgress then
            local ratio = math.clamp(rIdx / math.max(1, #roots), 0, 1)
            local pct = 0.10 + ratio * 0.65
            onProgress(pct, string.format("Copying root %d/%d... %d%%", rIdx, #roots, math.floor(pct * 100)))
        end
    end

    if #serializedRoots == 0 then
        return false, "Tidak ada objek yang bisa di-copy"
    end

    if onProgress then onProgress(0.80, "Encoding JSON... 80%") end
    task.wait()

    local autoFileName = getGameFileName()
    local payload = {
        tool = "IKYY_IMPORTER",
        version = VERSION,
        placeId = game.PlaceId,
        fileName = autoFileName,
        filter = cleanFilter,
        targetMeta = targetSnapshot,
        exportedAt = os.date("%Y-%m-%d_%H-%M-%S"),
        count = counter.nodes,
        roots = serializedRoots,
    }

    local okEnc, encoded = pcall(function()
        return HttpService:JSONEncode(payload)
    end)
    if not okEnc or type(encoded) ~= "string" then
        return false, "JSONEncode gagal"
    end

    if onProgress then onProgress(0.92, "Menulis file JSON... 92%") end
    task.wait()

    local targetPath = autoFileName
    if type(listfiles) == "function" and pcall(listfiles, "workspace") then
        targetPath = "workspace/" .. autoFileName
    end

    local okWrite, writeErr = safeWriteFile(targetPath, encoded)
    if not okWrite then
        return false, writeErr
    end

    if onProgress then
        onProgress(1.0, string.format("Saved %s (%d obj) — 100%%", autoFileName, counter.nodes))
    end

    return true, string.format("Saved %s (%d obj, %.1f KB) — 100%%", autoFileName, counter.nodes, #encoded / 1024), targetPath, payload, autoFileName
end

local function applySavedTargetProps(inst, tMeta)
    if not inst or type(tMeta) ~= "table" then return end
    pcall(function()
        if inst:IsA("BasePart") then
            if tMeta.size then inst.Size = arrayToVec3(tMeta.size, inst.Size) end
            if tMeta.col then inst.Color = arrayToColor(tMeta.col) end
            if type(tMeta.mat) == "string" then
                pcall(function() inst.Material = Enum.Material[tMeta.mat] end)
            end
            if type(tMeta.matVar) == "string" and tMeta.matVar ~= "" then
                pcall(function() inst.MaterialVariant = tMeta.matVar end)
            end
            if type(tMeta.tr) == "number" then inst.Transparency = tMeta.tr end
            if type(tMeta.refl) == "number" then inst.Reflectance = tMeta.refl end
            if type(tMeta.anc) == "boolean" then inst.Anchored = tMeta.anc end
            if type(tMeta.colide) == "boolean" then inst.CanCollide = tMeta.colide end
            if type(tMeta.canQuery) == "boolean" then pcall(function() inst.CanQuery = tMeta.canQuery end) end
            if type(tMeta.canTouch) == "boolean" then pcall(function() inst.CanTouch = tMeta.canTouch end) end
            if type(tMeta.shd) == "boolean" then pcall(function() inst.CastShadow = tMeta.shd end) end
            if type(tMeta.massless) == "boolean" then pcall(function() inst.Massless = tMeta.massless end) end
            if tMeta.cf then
                inst.CFrame = arrayToCFrame(tMeta.cf)
            elseif tMeta.pivot then
                inst.CFrame = arrayToCFrame(tMeta.pivot)
            end
        elseif inst:IsA("Model") and tMeta.pivot then
            repPlaceClone(inst, arrayToCFrame(tMeta.pivot))
        end
    end)
end

local function resolveSavedParent(payload)
    local tMeta = type(payload) == "table" and payload.targetMeta or nil
    if type(tMeta) == "table" and type(tMeta.parentName) == "string" and tMeta.parentName ~= "" and tMeta.parentName ~= "Workspace" then
        local found = workspace:FindFirstChild(tMeta.parentName, true)
        if found and (found:IsA("Folder") or found:IsA("Model")) then
            return found
        end
    end
    return workspace
end

local function syncExactNodeCFrames(inst, node)
    if not inst or type(node) ~= "table" then return end
    local p = type(node.p) == "table" and node.p or nil
    if p and inst:IsA("BasePart") and type(p.cf) == "table" and #p.cf >= 12 then
        pcall(function() inst.CFrame = arrayToCFrame(p.cf) end)
    end
    if type(node.ch) == "table" then
        local children = inst:GetChildren()
        for idx, childNode in ipairs(node.ch) do
            local chInst = children[idx]
            if chInst then
                syncExactNodeCFrames(chInst, childNode)
            end
        end
    end
    if p and inst:IsA("Model") and type(p.pivot) == "table" and #p.pivot >= 12 and not p.primaryPart then
        local curPivot
        pcall(function() curPivot = inst:GetPivot() end)
        local targetPivot = arrayToCFrame(p.pivot)
        if curPivot and (curPivot.Position - targetPivot.Position).Magnitude > 0.001 then
            pcall(function() inst:PivotTo(targetPivot) end)
        end
    end
end

local function buildInstanceFromNode(node, parent, sourceMap, buildCounter)
    if type(node) ~= "table" or type(node.c) ~= "string" then return nil end

    if buildCounter then
        buildCounter.cur = (buildCounter.cur or 0) + 1
        if buildCounter.cur % 25 == 0 and buildCounter.onTick then
            buildCounter.onTick(buildCounter.cur, buildCounter.total)
            task.wait()
        end
    end

    local p = type(node.p) == "table" and node.p or {}
    local inst

    if node.c == "MeshPart" then
        inst = Instance.new("MeshPart")
        if type(p.meshId) == "string" and p.meshId ~= "" then
            pcall(function() inst.MeshId = p.meshId end)
            pcall(function() triggerServerLoad(p.meshId) end)
        end
        if type(p.texId) == "string" and p.texId ~= "" then
            pcall(function() inst.TextureID = p.texId end)
            pcall(function() triggerServerLoad(p.texId) end)
        end
    else
        local okNew, created = pcall(Instance.new, node.c)
        if not okNew or not created then return nil end
        inst = created
    end

    inst.Name = tostring(node.n or node.c)

    if inst:IsA("BasePart") then
        if p.size then inst.Size = arrayToVec3(p.size, inst.Size) end
        if p.col then inst.Color = arrayToColor(p.col) end
        if type(p.mat) == "string" then
            pcall(function() inst.Material = Enum.Material[p.mat] end)
        end
        if type(p.matVar) == "string" and p.matVar ~= "" then
            pcall(function() inst.MaterialVariant = p.matVar end)
        end
        if type(p.tr) == "number" then inst.Transparency = p.tr end
        if type(p.refl) == "number" then inst.Reflectance = p.refl end
        inst.Anchored = (p.anc == nil) and true or (p.anc == true)
        if type(p.colide) == "boolean" then inst.CanCollide = p.colide end
        if type(p.canQuery) == "boolean" then pcall(function() inst.CanQuery = p.canQuery end) end
        if type(p.canTouch) == "boolean" then pcall(function() inst.CanTouch = p.canTouch end) end
        if type(p.shd) == "boolean" then pcall(function() inst.CastShadow = p.shd end) end
        if type(p.massless) == "boolean" then pcall(function() inst.Massless = p.massless end) end
        if type(p.cGroup) == "string" and p.cGroup ~= "" then pcall(function() inst.CollisionGroup = p.cGroup end) end

        if type(p.topS) == "string" then pcall(function() inst.TopSurface = Enum.SurfaceType[p.topS] end) end
        if type(p.botS) == "string" then pcall(function() inst.BottomSurface = Enum.SurfaceType[p.botS] end) end
        if type(p.frontS) == "string" then pcall(function() inst.FrontSurface = Enum.SurfaceType[p.frontS] end) end
        if type(p.backS) == "string" then pcall(function() inst.BackSurface = Enum.SurfaceType[p.backS] end) end
        if type(p.leftS) == "string" then pcall(function() inst.LeftSurface = Enum.SurfaceType[p.leftS] end) end
        if type(p.rightS) == "string" then pcall(function() inst.RightSurface = Enum.SurfaceType[p.rightS] end) end

        if type(p.cpp) == "table" and #p.cpp >= 5 then
            pcall(function()
                inst.CustomPhysicalProperties = PhysicalProperties.new(
                    p.cpp[1], p.cpp[2], p.cpp[3], p.cpp[4], p.cpp[5]
                )
            end)
        end

        if inst:IsA("Part") and type(p.shape) == "string" then
            pcall(function() inst.Shape = Enum.PartType[p.shape] end)
        elseif inst:IsA("MeshPart") then
            if type(p.dblSide) == "boolean" then pcall(function() inst.DoubleSided = p.dblSide end) end
            if type(p.rFid) == "string" then pcall(function() inst.RenderFidelity = Enum.RenderFidelity[p.rFid] end) end
        elseif inst:IsA("SpawnLocation") then
            if type(p.neutral) == "boolean" then inst.Neutral = p.neutral end
            if type(p.enabled) == "boolean" then inst.Enabled = p.enabled end
            if type(p.duration) == "number" then inst.Duration = p.duration end
        elseif inst:IsA("Seat") or inst:IsA("VehicleSeat") then
            if type(p.disabled) == "boolean" then inst.Disabled = p.disabled end
        end

        if p.cf then inst.CFrame = arrayToCFrame(p.cf) end
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        if type(p.tex) == "string" then inst.Texture = p.tex end
        if type(p.tr) == "number" then inst.Transparency = p.tr end
        if type(p.face) == "string" then pcall(function() inst.Face = Enum.NormalId[p.face] end) end
        if p.col then pcall(function() inst.Color3 = arrayToColor(p.col) end) end
        if type(p.zIdx) == "number" then pcall(function() inst.ZIndex = p.zIdx end) end
        if inst:IsA("Texture") then
            if type(p.stu) == "number" then inst.StudsPerTileU = p.stu end
            if type(p.stv) == "number" then inst.StudsPerTileV = p.stv end
            if type(p.osu) == "number" then inst.OffsetStudsU = p.osu end
            if type(p.osv) == "number" then inst.OffsetStudsV = p.osv end
        end
    elseif inst:IsA("SpecialMesh") then
        if type(p.meshId) == "string" then inst.MeshId = p.meshId end
        if type(p.texId) == "string" then inst.TextureId = p.texId end
        if p.scale then inst.Scale = arrayToVec3(p.scale, Vector3.one) end
        if p.offset then inst.Offset = arrayToVec3(p.offset, Vector3.zero) end
        if type(p.mtype) == "string" then pcall(function() inst.MeshType = Enum.MeshType[p.mtype] end) end
        if p.vcol then inst.VertexColor = arrayToVec3(p.vcol, Vector3.one) end
    elseif inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
        if p.col then inst.Color = arrayToColor(p.col) end
        if type(p.bright) == "number" then inst.Brightness = p.bright end
        if type(p.range) == "number" then inst.Range = p.range end
        if type(p.shd) == "boolean" then pcall(function() inst.Shadows = p.shd end) end
        if type(p.en) == "boolean" then inst.Enabled = p.en end
        if inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
            if type(p.angle) == "number" then inst.Angle = p.angle end
            if type(p.face) == "string" then pcall(function() inst.Face = Enum.NormalId[p.face] end) end
        end
    elseif inst:IsA("Highlight") then
        if p.fillCol then inst.FillColor = arrayToColor(p.fillCol) end
        if p.outCol then inst.OutlineColor = arrayToColor(p.outCol) end
        if type(p.fillTr) == "number" then inst.FillTransparency = p.fillTr end
        if type(p.outTr) == "number" then inst.OutlineTransparency = p.outTr end
        if type(p.en) == "boolean" then inst.Enabled = p.en end
        if type(p.depthMode) == "string" then pcall(function() inst.DepthMode = Enum.HighlightDepthMode[p.depthMode] end) end
    elseif inst:IsA("SelectionBox") then
        if p.col then inst.Color3 = arrayToColor(p.col) end
        if type(p.lineTh) == "number" then inst.LineThickness = p.lineTh end
        if type(p.tr) == "number" then inst.Transparency = p.tr end
        if type(p.surfTr) == "number" then inst.SurfaceTransparency = p.surfTr end
        if p.surfCol then inst.SurfaceColor3 = arrayToColor(p.surfCol) end
        if type(p.vis) == "boolean" then inst.Visible = p.vis end
    elseif inst:IsA("ParticleEmitter") then
        if type(p.tex) == "string" then inst.Texture = p.tex end
        if type(p.rate) == "number" then pcall(function() inst.Rate = p.rate end) end
        if type(p.en) == "boolean" then pcall(function() inst.Enabled = p.en end) end
        if type(p.le) == "number" then pcall(function() inst.LightEmission = p.le end) end
        if type(p.lifeMin) == "number" and type(p.lifeMax) == "number" then
            pcall(function() inst.Lifetime = NumberRange.new(p.lifeMin, p.lifeMax) end)
        end
        if type(p.spdMin) == "number" and type(p.spdMax) == "number" then
            pcall(function() inst.Speed = NumberRange.new(p.spdMin, p.spdMax) end)
        end
    elseif inst:IsA("Sound") then
        if type(p.soundId) == "string" then inst.SoundId = p.soundId end
        if type(p.vol) == "number" then inst.Volume = p.vol end
        if type(p.spd) == "number" then inst.PlaybackSpeed = p.spd end
        if type(p.looped) == "boolean" then inst.Looped = p.looped end
        if type(p.rollMax) == "number" then inst.RollOffMaxDistance = p.rollMax end
        if type(p.rollMin) == "number" then inst.RollOffMinDistance = p.rollMin end
        if p.playing == true then
            pcall(function() inst:Play() end)
        end
    elseif inst:IsA("ProximityPrompt") then
        if type(p.actionText) == "string" then inst.ActionText = p.actionText end
        if type(p.objectText) == "string" then inst.ObjectText = p.objectText end
        if type(p.hold) == "number" then inst.HoldDuration = p.hold end
        if type(p.dist) == "number" then inst.MaxActivationDistance = p.dist end
        if type(p.en) == "boolean" then inst.Enabled = p.en end
    elseif inst:IsA("ClickDetector") then
        if type(p.dist) == "number" then inst.MaxActivationDistance = p.dist end
        if type(p.cursor) == "string" then inst.CursorIcon = p.cursor end
    elseif inst:IsA("LuaSourceContainer") and type(p.src) == "string" and #p.src > 0 then
        sourceMap[inst.ClassName .. ":" .. inst.Name] = p.src
        _G.MA_IMPORTER_SOURCES[inst] = p.src
    end

    if type(node.attrs) == "table" then
        for k, entry in pairs(node.attrs) do
            local val = decodeAttributeValue(entry)
            if val ~= nil then
                pcall(function() inst:SetAttribute(k, val) end)
            end
        end
    end
    if type(node.tags) == "table" then
        for _, tag in ipairs(node.tags) do
            pcall(function() CollectionService:AddTag(inst, tostring(tag)) end)
        end
    end

    if type(node.ch) == "table" then
        for _, childNode in ipairs(node.ch) do
            buildInstanceFromNode(childNode, inst, sourceMap, buildCounter)
        end
    end

    if inst:IsA("Model") then
        if type(p.primaryPart) == "string" and p.primaryPart ~= "" then
            local pp = inst:FindFirstChild(p.primaryPart, true)
            if pp and pp:IsA("BasePart") then
                pcall(function() inst.PrimaryPart = pp end)
            end
        end
        if type(p.lod) == "string" then
            pcall(function() inst.LevelOfDetail = Enum.ModelLevelOfDetail[p.lod] end)
        end
    end

    if parent then
        inst.Parent = parent
    end

    if inst:IsA("BasePart") and p.cf then
        inst.CFrame = arrayToCFrame(p.cf)
    end

    return inst
end

local function buildFromJSONPayload(payload, overridePivot, applySavedTargetMeta, onProgress)
    if type(payload) ~= "table" or type(payload.roots) ~= "table" or #payload.roots == 0 then
        return nil
    end

    local totalNodes = 0
    for _, r in ipairs(payload.roots) do
        totalNodes += countPayloadNodes(r)
    end
    totalNodes = math.max(1, totalNodes)

    local counter = {
        cur = 0,
        total = totalNodes,
        onTick = function(cur, tot)
            if onProgress then
                local ratio = math.clamp(cur / tot, 0, 1)
                local pct = 0.05 + ratio * 0.65
                onProgress(pct, string.format("Building %d/%d obj... %d%%", cur, tot, math.floor(pct * 100)))
            end
        end,
    }

    local sourceMap = {}
    local built = {}
    local tMeta = (applySavedTargetMeta ~= false) and payload.targetMeta or nil

    for rIdx, rNode in ipairs(payload.roots) do
        local inst = buildInstanceFromNode(rNode, nil, sourceMap, counter)
        if inst then
            if overridePivot then
                pcall(repPlaceClone, inst, overridePivot)
            elseif tMeta and #payload.roots == 1 then
                applySavedTargetProps(inst, tMeta)
            else
                syncExactNodeCFrames(inst, rNode)
            end

            if recolorOn then
                pcall(applyColorToObject, inst, selectedColor, nil)
            end
            if onProgress then
                local injPct = 0.70 + (rIdx / math.max(1, #payload.roots)) * 0.25
                onProgress(injPct, string.format("Injecting SL & assets... %d%%", math.floor(injPct * 100)))
            end
            injectAllScripts(inst, sourceMap)
            ApplyStudioLiteProperties(inst, not overridePivot)
            LoadAssetsToSLServer(inst)
            built[#built + 1] = inst
        end
        task.wait()
    end

    if #built == 0 then return nil end
    if #built == 1 then
        if onProgress then onProgress(1.0, "Import selesai — 100%") end
        return built[1]
    end

    local wrapModel = Instance.new("Model")
    wrapModel.Name = (tMeta and tMeta.name and tMeta.name ~= "" and tMeta.name ~= "Workspace") and tMeta.name or "IKYY_Clone"
    for idx, b in ipairs(built) do
        b.Parent = wrapModel
        if not overridePivot and payload.roots[idx] then
            syncExactNodeCFrames(b, payload.roots[idx])
        end
    end
    if overridePivot then
        pcall(repPlaceClone, wrapModel, overridePivot)
    end
    if recolorOn then
        pcall(applyColorToObject, wrapModel, selectedColor, nil)
    end
    injectAllScripts(wrapModel, sourceMap)
    ApplyStudioLiteProperties(wrapModel, not overridePivot)
    LoadAssetsToSLServer(wrapModel)
    if onProgress then onProgress(1.0, "Import selesai — 100%") end
    return wrapModel
end

local loadedJsonData = nil
local loadedJsonName = ""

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
lbl(mainCard, "RBXL / RBXM + REPLACER + JSON (" .. VERSION .. ")", UDim2.new(1, -168, 0, 11), UDim2.new(0, 12, 0, 22), C.txt2, 8, "Gotham", "Left")

local tabImporterBtn = mkBtn(mainCard, "IMPORTER", UDim2.new(0, 48, 0, 18), UDim2.new(0, 152, 0, 12), C.btnWhiteH, C.txt0, 7)
corner(tabImporterBtn, 5)
stroke(tabImporterBtn, C.border, 1)

local tabReplacerBtn = mkBtn(mainCard, "REPLACER", UDim2.new(0, 50, 0, 18), UDim2.new(0, 203, 0, 12), C.btnWhite, C.txt2, 7)
corner(tabReplacerBtn, 5)
stroke(tabReplacerBtn, C.border, 1)

local tabJsonBtn = mkBtn(mainCard, "MAP JSON", UDim2.new(0, 52, 0, 18), UDim2.new(0, 256, 0, 12), C.btnWhite, C.txt2, 7)
corner(tabJsonBtn, 5)
stroke(tabJsonBtn, C.border, 1)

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

local scanBtn = mkBtn(importerPage, "SCAN", UDim2.new(1, -24, 0, 34), UDim2.new(0, 12, 0, 171), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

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
--   PAGE 2: REPLACER, RESTORE & COLOR (Scrollable)
-- ════════════════════════════════
local replacerPage = Instance.new("ScrollingFrame")
replacerPage.Size = UDim2.new(1, 0, 1, -38)
replacerPage.Position = UDim2.new(0, 0, 0, 38)
replacerPage.BackgroundTransparency = 1
replacerPage.BorderSizePixel = 0
replacerPage.ScrollBarThickness = 3
replacerPage.ScrollBarImageColor3 = C.borderHi
replacerPage.CanvasSize = UDim2.new(0, 0, 0, 415)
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

local repStatRow = Instance.new("Frame")
repStatRow.Size = UDim2.new(1, -24, 0, 32)
repStatRow.Position = UDim2.new(0, 12, 0, 246)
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

local repProgBg = Instance.new("Frame")
repProgBg.Size = UDim2.new(1, -24, 0, 9)
repProgBg.Position = UDim2.new(0, 12, 0, 283)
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

local replaceAllBtn = mkBtn(replacerPage, "REPLACE ALL", UDim2.new(0.36, -12, 0, 30), UDim2.new(0, 12, 0, 297), C.btnWhite, C.txt0, 9)
corner(replaceAllBtn, 7)
stroke(replaceAllBtn, C.border, 1.2)
shimmerBtn(replaceAllBtn)
addHover(replaceAllBtn, C.btnWhite, C.btnWhiteH)

local colorOnlyBtn = mkBtn(replacerPage, "COLOR ONLY", UDim2.new(0.31, -8, 0, 30), UDim2.new(0.36, 4, 0, 297), C.btnWhite, C.txt0, 9)
corner(colorOnlyBtn, 7)
stroke(colorOnlyBtn, C.border, 1.2)
addHover(colorOnlyBtn, C.btnWhite, C.btnWhiteH)

local restoreOrigBtn = mkBtn(replacerPage, "RESTORE", UDim2.new(0.33, -12, 0, 30), UDim2.new(0.67, 0, 0, 297), C.bg2, C.txt0, 9)
corner(restoreOrigBtn, 7)
stroke(restoreOrigBtn, C.border, 1.2)
addHover(restoreOrigBtn, C.bg2, C.bg4)

local repStatusBox = Instance.new("Frame")
repStatusBox.Size = UDim2.new(1, -24, 0, 50)
repStatusBox.Position = UDim2.new(0, 12, 0, 333)
repStatusBox.BackgroundColor3 = C.bg2
repStatusBox.BorderSizePixel = 0
repStatusBox.ZIndex = 17
repStatusBox.Parent = replacerPage
corner(repStatusBox, 7)
stroke(repStatusBox, C.border, 1.2)

lbl(repStatusBox, "REPLACER STATUS", UDim2.new(1, -14, 0, 11), UDim2.new(0, 8, 0, 4), C.txt2, 8, "GothamBold", "Left")
local repStatusLbl = lbl(repStatusBox, "Siap mengganti objek atau warna.", UDim2.new(1, -14, 0, 28), UDim2.new(0, 8, 0, 17), C.txt1, 9, "Gotham", "Left")
repStatusLbl.TextWrapped = true

local function setRepStatus(txt, col)
    repStatusLbl.Text = tostring(txt)
    repStatusLbl.TextColor3 = col or C.txt1
end

-- ════════════════════════════════
--   PAGE 3: MAP JSON (AUTO NAMA GAME + EXACT CFRAME + LOOP PROGRESS)
-- ════════════════════════════════
local jsonPage = Instance.new("ScrollingFrame")
jsonPage.Size = UDim2.new(1, 0, 1, -38)
jsonPage.Position = UDim2.new(0, 0, 0, 38)
jsonPage.BackgroundTransparency = 1
jsonPage.BorderSizePixel = 0
jsonPage.ScrollBarThickness = 3
jsonPage.ScrollBarImageColor3 = C.borderHi
jsonPage.CanvasSize = UDim2.new(0, 0, 0, 370)
jsonPage.Visible = false
jsonPage.ZIndex = 17
jsonPage.Parent = mainCard

local copyBox = Instance.new("Frame")
copyBox.Size = UDim2.new(1, -24, 0, 72)
copyBox.Position = UDim2.new(0, 12, 0, 4)
copyBox.BackgroundColor3 = C.bg2
copyBox.BorderSizePixel = 0
copyBox.ZIndex = 17
copyBox.Parent = jsonPage
corner(copyBox, 7)
stroke(copyBox, C.border, 1.2)

lbl(copyBox, "COPY TARGET/MAP -> AUTO SAVE [NAMA GAME].JSON", UDim2.new(1, -16, 0, 12), UDim2.new(0, 8, 0, 3), C.txt0, 8, "GothamBold", "Left")

local copyFilterBox = Instance.new("TextBox")
copyFilterBox.Size = UDim2.new(1, -16, 0, 19)
copyFilterBox.Position = UDim2.new(0, 8, 0, 17)
copyFilterBox.BackgroundColor3 = C.bg3
copyFilterBox.BorderSizePixel = 0
copyFilterBox.PlaceholderText = "Target/objek yg di-copy (kosong = semua map)"
copyFilterBox.PlaceholderColor3 = C.txt3
copyFilterBox.Text = ""
copyFilterBox.TextColor3 = C.txt0
copyFilterBox.Font = Enum.Font.Gotham
copyFilterBox.TextSize = 8
copyFilterBox.ClearTextOnFocus = false
copyFilterBox.ZIndex = 18
copyFilterBox.Parent = copyBox
corner(copyFilterBox, 5)
stroke(copyFilterBox, C.border, 1)

local saveJsonBtn = mkBtn(copyBox, "COPY MAP (AUTO SAVE NAMA GAME)", UDim2.new(1, -16, 0, 23), UDim2.new(0, 8, 0, 41), C.btnWhite, C.txt0, 8)
corner(saveJsonBtn, 6)
stroke(saveJsonBtn, C.border, 1.2)
shimmerBtn(saveJsonBtn)
addHover(saveJsonBtn, C.btnWhite, C.btnWhiteH)

local jsonListScroll = Instance.new("ScrollingFrame")
jsonListScroll.Size = UDim2.new(1, -24, 0, 82)
jsonListScroll.Position = UDim2.new(0, 12, 0, 81)
jsonListScroll.BackgroundColor3 = C.bg2
jsonListScroll.BorderSizePixel = 0
jsonListScroll.ScrollBarThickness = 3
jsonListScroll.ScrollBarImageColor3 = C.borderHi
jsonListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
jsonListScroll.ZIndex = 17
jsonListScroll.Parent = jsonPage
corner(jsonListScroll, 7)
stroke(jsonListScroll, C.border, 1.2)

local jsonListLayout = Instance.new("UIListLayout")
jsonListLayout.Padding = UDim.new(0, 4)
jsonListLayout.SortOrder = Enum.SortOrder.LayoutOrder
jsonListLayout.Parent = jsonListScroll

local jsonListPad = Instance.new("UIPadding")
jsonListPad.PaddingLeft = UDim.new(0, 5)
jsonListPad.PaddingRight = UDim.new(0, 5)
jsonListPad.PaddingTop = UDim.new(0, 5)
jsonListPad.PaddingBottom = UDim.new(0, 5)
jsonListPad.Parent = jsonListScroll

jsonListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    jsonListScroll.CanvasSize = UDim2.new(0, 0, 0, jsonListLayout.AbsoluteContentSize.Y + 10)
end)

local jsonEmptyLbl = lbl(jsonListScroll, "Tekan SCAN JSON untuk memuat file .json", UDim2.new(1, -10, 1, 0), UDim2.new(0, 5, 0, 0), C.txt2, 8, "Gotham", "Center")
jsonEmptyLbl.TextWrapped = true

local scanJsonBtn = mkBtn(jsonPage, "SCAN JSON", UDim2.new(0.42, -14, 0, 24), UDim2.new(0, 12, 0, 168), C.btnWhite, C.txt0, 8)
corner(scanJsonBtn, 6)
stroke(scanJsonBtn, C.border, 1)
addHover(scanJsonBtn, C.btnWhite, C.btnWhiteH)

local jsonTargetBox = Instance.new("TextBox")
jsonTargetBox.Size = UDim2.new(0.58, -14, 0, 24)
jsonTargetBox.Position = UDim2.new(0.42, 2, 0, 168)
jsonTargetBox.BackgroundColor3 = C.bg3
jsonTargetBox.BorderSizePixel = 0
jsonTargetBox.PlaceholderText = "Target override (kosong = pakai props save)"
jsonTargetBox.PlaceholderColor3 = C.txt3
jsonTargetBox.Text = ""
jsonTargetBox.TextColor3 = C.txt0
jsonTargetBox.Font = Enum.Font.Gotham
jsonTargetBox.TextSize = 8
jsonTargetBox.ClearTextOnFocus = false
jsonTargetBox.ZIndex = 18
jsonTargetBox.Parent = jsonPage
corner(jsonTargetBox, 6)
stroke(jsonTargetBox, C.border, 1)

local importJsonBtn = mkBtn(jsonPage, "IMPORT -> INJECT SL + REPLACE", UDim2.new(0.67, -14, 0, 28), UDim2.new(0, 12, 0, 197), C.btnWhite, C.txt0, 8)
corner(importJsonBtn, 6)
stroke(importJsonBtn, C.border, 1.2)
shimmerBtn(importJsonBtn)
addHover(importJsonBtn, C.btnWhite, C.btnWhiteH)

local restoreJsonBtn = mkBtn(jsonPage, "RESTORE", UDim2.new(0.33, -12, 0, 28), UDim2.new(0.67, 0, 0, 197), C.bg2, C.txt0, 8)
corner(restoreJsonBtn, 6)
stroke(restoreJsonBtn, C.border, 1.2)
addHover(restoreJsonBtn, C.bg2, C.bg4)

local jsonStatusBox = Instance.new("Frame")
jsonStatusBox.Size = UDim2.new(1, -24, 0, 56)
jsonStatusBox.Position = UDim2.new(0, 12, 0, 230)
jsonStatusBox.BackgroundColor3 = C.bg2
jsonStatusBox.BorderSizePixel = 0
jsonStatusBox.ZIndex = 17
jsonStatusBox.Parent = jsonPage
corner(jsonStatusBox, 7)
stroke(jsonStatusBox, C.border, 1.2)

lbl(jsonStatusBox, "MAP JSON STATUS", UDim2.new(1, -14, 0, 11), UDim2.new(0, 8, 0, 4), C.txt2, 8, "GothamBold", "Left")
local jsonStatusLbl = lbl(jsonStatusBox, "Auto file: " .. getGameFileName(), UDim2.new(1, -14, 0, 34), UDim2.new(0, 8, 0, 16), C.txt1, 8, "Gotham", "Left")
jsonStatusLbl.TextWrapped = true

setJsonStatus = function(txt, col)
    jsonStatusLbl.Text = tostring(txt)
    jsonStatusLbl.TextColor3 = col or C.txt1
end

local function refreshJsonList()
    for _, c in ipairs(jsonListScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end
    jsonEmptyLbl.Visible = true
    jsonEmptyLbl.Text = "Memindai file .json..."

    local files = scanAll("JSON")
    if #files == 0 then
        jsonEmptyLbl.Visible = true
        jsonEmptyLbl.Text = "Belum ada file .json ditemukan."
        return
    end

    jsonEmptyLbl.Visible = false
    for _, f in ipairs(files) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 28)
        row.BackgroundColor3 = C.bg3
        row.BorderSizePixel = 0
        row.ZIndex = 18
        row.Parent = jsonListScroll
        corner(row, 5)
        stroke(row, C.border, 1)

        lbl(row, f.name .. string.format(" (%.1f KB)", (f.sizeBytes or 0) / 1024), UDim2.new(1, -64, 1, 0), UDim2.new(0, 6, 0, 0), C.txt0, 8, "GothamBold", "Left")

        local pickBtn = mkBtn(row, "LOAD", UDim2.new(0, 50, 0, 20), UDim2.new(1, -55, 0.5, -10), C.bg0, C.txt0, 7)
        corner(pickBtn, 4)
        stroke(pickBtn, C.border, 1)
        addHover(pickBtn, C.bg0, C.bg4)

        pickBtn.MouseButton1Click:Connect(function()
            local raw = safeReadFile(f.path)
            if not raw or raw == "" then
                setJsonStatus("Gagal membaca " .. f.name, C.err)
                return
            end
            local okDec, decoded = pcall(function()
                return HttpService:JSONDecode(raw)
            end)
            if not okDec or type(decoded) ~= "table" or type(decoded.roots) ~= "table" then
                setJsonStatus("Format JSON tidak valid: " .. f.name, C.err)
                return
            end
            loadedJsonData = decoded
            loadedJsonName = f.name
            local metaInfo = (type(decoded.targetMeta) == "table" and decoded.targetMeta.name) and (" | target: " .. decoded.targetMeta.name) or ""
            setJsonStatus("Loaded: " .. f.name .. metaInfo .. " (100%)", C.ok)
        end)
    end
end

saveJsonBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    repBusy = true
    saveJsonBtn.Text = "COPYING 0%..."
    setJsonStatus("Memulai copy map... 0%", C.warn)

    task.spawn(function()
        local ok, msg, _, payload, autoName = exportMapAutoByGameName(copyFilterBox.Text, function(pct, statusStr)
            local pctInt = math.floor(math.clamp(pct or 0, 0, 1) * 100)
            saveJsonBtn.Text = "COPYING " .. pctInt .. "%..."
            setJsonStatus(statusStr, C.warn)
        end)

        if ok then
            loadedJsonData = payload
            loadedJsonName = autoName
            setJsonStatus(msg, C.ok)
            refreshJsonList()
        else
            setJsonStatus(msg, C.err)
        end
        saveJsonBtn.Text = "COPY MAP (AUTO SAVE NAMA GAME)"
        repBusy = false
    end)
end)

scanJsonBtn.MouseButton1Click:Connect(function()
    refreshJsonList()
    setJsonStatus("Scan file .json selesai (100%).", C.txt1)
end)

importJsonBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    if not loadedJsonData then
        setJsonStatus("Pilih/LOAD file .json atau Copy Map dulu!", C.err)
        return
    end

    repBusy = true
    importJsonBtn.Text = "IMPORTING 0%..."
    setJsonStatus("Memulai import JSON... 0%", C.warn)
    local tgtName = jsonTargetBox.Text:match("^%s*(.-)%s*$")

    local function onJsonPct(pct, textStr)
        local pctInt = math.floor(math.clamp(pct or 0, 0, 1) * 100)
        importJsonBtn.Text = "IMPORTING " .. pctInt .. "%..."
        setJsonStatus(textStr, C.warn)
    end

    task.spawn(function()
        local okRun, errRun = pcall(function()
            if tgtName == "" then
                onJsonPct(0.05, "Membangun objek JSON... 5%")
                local built = buildFromJSONPayload(loadedJsonData, nil, true, onJsonPct)
                if not built then
                    setJsonStatus("Gagal membangun objek dari JSON.", C.err)
                    return
                end
                local destParent = resolveSavedParent(loadedJsonData)
                built.Parent = destParent
                if type(loadedJsonData.roots) == "table" and #loadedJsonData.roots == 1 then
                    syncExactNodeCFrames(built, loadedJsonData.roots[1])
                elseif type(loadedJsonData.roots) == "table" then
                    local children = built:GetChildren()
                    for idx, rNode in ipairs(loadedJsonData.roots) do
                        if children[idx] then
                            syncExactNodeCFrames(children[idx], rNode)
                        end
                    end
                end
                repBackup[#repBackup + 1] = {
                    Clone = built,
                }
                setJsonStatus("Import + Inject SL sukses (100% — CFrame & props sama persis).", C.ok)
            else
                local tgtC, tgtNamed = repResolve(tgtName)
                local units = repGetTargetUnits(tgtC, tgtNamed)
                if #units == 0 then
                    setJsonStatus("Target '" .. tgtName .. "' tidak ditemukan!", C.err)
                    return
                end

                local doneCount, hiddenCount = 0, 0
                local totalUnits = #units
                for idx, o in ipairs(units) do
                    if o.Parent then
                        local parent = o.Parent
                        local pivot = repGetPivot(o)
                        local built = buildFromJSONPayload(loadedJsonData, pivot, false, nil)
                        if built then
                            built.Parent = parent
                            pcall(repPlaceClone, built, pivot)
                            if carryOn then
                                pcall(repTransferEffects, o, built)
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
                                Clone = built,
                                Hidden = hidden,
                            }
                            doneCount += 1
                        end
                    end
                    local pct = idx / math.max(1, totalUnits)
                    onJsonPct(pct, string.format("Replacing %d/%d target... %d%%", idx, totalUnits, math.floor(pct * 100)))
                    if idx % 5 == 0 then task.wait() end
                end
                setJsonStatus(string.format("Inject SL + Replace %d target (%d hidden) — 100%%", doneCount, hiddenCount), C.ok)
            end
        end)

        if not okRun then
            setJsonStatus("Error import JSON: " .. tostring(errRun):sub(1, 80), C.err)
        end
        importJsonBtn.Text = "IMPORT -> INJECT SL + REPLACE"
        repBusy = false
    end)
end)

restoreJsonBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    if #repBackup == 0 then
        setJsonStatus("Tidak ada perubahan untuk di-restore.", C.err)
        return
    end
    repBusy = true
    restoreJsonBtn.Text = "RESTORING 0%..."
    task.spawn(function()
        local total = #repBackup
        for i = total, 1, -1 do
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
            local stepDone = (total - i + 1)
            if stepDone % 15 == 0 or i == 1 then
                local pctInt = math.floor((stepDone / total) * 100)
                restoreJsonBtn.Text = "RESTORING " .. pctInt .. "%..."
                setJsonStatus(string.format("Restoring %d/%d... %d%%", stepDone, total, pctInt), C.warn)
                task.wait()
            end
        end
        repBackup = {}
        setJsonStatus("Restore selesai: " .. total .. " item dikembalikan (100%).", C.ok)
        restoreJsonBtn.Text = "RESTORE"
        repBusy = false
    end)
end)

-- Tab Switching Logic (3 Tabs)
local function setTab(mode)
    local isRep  = (mode == "REPLACER")
    local isJson = (mode == "MAP_JSON")
    local isImp  = (not isRep) and (not isJson)

    importerPage.Visible = isImp
    replacerPage.Visible = isRep
    jsonPage.Visible     = isJson

    tabImporterBtn.BackgroundColor3 = isImp  and C.btnWhiteH or C.btnWhite
    tabImporterBtn.TextColor3     = isImp  and C.txt0      or C.txt2

    tabReplacerBtn.BackgroundColor3 = isRep  and C.btnWhiteH or C.btnWhite
    tabReplacerBtn.TextColor3     = isRep  and C.txt0      or C.txt2

    tabJsonBtn.BackgroundColor3     = isJson and C.btnWhiteH or C.btnWhite
    tabJsonBtn.TextColor3         = isJson and C.txt0      or C.txt2

    if isJson then
        refreshJsonList()
    end
end

tabImporterBtn.MouseButton1Click:Connect(function() setTab("IMPORTER") end)
tabReplacerBtn.MouseButton1Click:Connect(function() setTab("REPLACER") end)
tabJsonBtn.MouseButton1Click:Connect(function() setTab("MAP_JSON") end)
setTab("IMPORTER")

-- Replacer, Color Only & Restore Button Events
replaceAllBtn.MouseButton1Click:Connect(function()
    if repBusy then return end
    local srcName = srcInputBox.Text:match("^%s*(.-)%s*$")
    local tgtName = tgtInputBox.Text:match("^%s*(.-)%s*$")

    if srcName == "" or tgtName == "" then
        setRepStatus("Isi nama SOURCE dan TARGET dulu!", C.err)
        return
    end
    if srcName:lower() == tgtName:lower() then
        setRepStatus("Nama source dan target tidak boleh sama!", C.err)
        return
    end

    repBusy = true
    replaceAllBtn.Text = "REPLACING 0%"
    setRepProgress(0)
    setRepStats(0, 0, 0)
    setRepStatus("Mencari source & target... 0%", C.warn)

    task.spawn(function()
        local okRun, errRun = pcall(function()
            task.wait()
            local srcC, srcNamed = repResolve(srcName)
            local tgtC, tgtNamed = repResolve(tgtName)
            if not srcC and #srcNamed == 0 then
                setRepStatus("Source tidak ditemukan!", C.err)
                return
            end
            if not tgtC and #tgtNamed == 0 then
                setRepStatus("Target tidak ditemukan!", C.err)
                return
            end

            local items = repGetSourceItems(srcC, srcNamed)
            if #items == 0 then
                setRepStatus("Source kosong!", C.err)
                return
            end

            local itemSet = {}
            for _, v in ipairs(items) do itemSet[v] = true end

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

            setRepStats(#items, #units, 0)
            setRepStatus("Memproses " .. #units .. " target... 0%", C.warn)
            task.wait()

            local n, fail, hiddenCount = 0, 0, 0
            local srcItem = items[1]
            local totalUnits = #units

            for idx, o in ipairs(units) do
                if o.Parent then
                    local parent = o.Parent
                    local pivot = repGetPivot(o)
                    local clone = repSafeClone(srcItem)

                    if clone then
                        clone.Name = "IKYY_Clone"
                        pcall(repPlaceClone, clone, pivot)

                        if recolorOn then
                            pcall(applyColorToObject, clone, selectedColor, nil)
                        end

                        ApplyStudioLiteProperties(clone, false)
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

                    if idx % 10 == 0 or idx == totalUnits then
                        local pct = idx / totalUnits
                        local pctInt = math.floor(pct * 100)
                        setRepProgress(pct)
                        setRepStats(#items, totalUnits, n)
                        replaceAllBtn.Text = "REPLACING " .. pctInt .. "%"
                        setRepStatus(string.format("Replacing %d/%d... %d%%", idx, totalUnits, pctInt), C.warn)
                        task.wait()
                    end
                end
            end

            setRepProgress(1)
            setRepStats(#items, totalUnits, n)
            local msg = "Berhasil: " .. n .. " diganti (100%)"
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
    colorOnlyBtn.Text = "COLORING 0%"
    setRepProgress(0)
    setRepStatus("Mencari target untuk ganti warna... 0%", C.warn)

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
            local totalUnits = #units
            for idx, o in ipairs(units) do
                local colorRec = {}
                pcall(applyColorToObject, o, selectedColor, colorRec)
                if #colorRec > 0 then
                    repBackup[#repBackup + 1] = {
                        Obj = o,
                        ColorRec = colorRec,
                    }
                    n += 1
                end
                if idx % 15 == 0 or idx == totalUnits then
                    local pct = idx / totalUnits
                    local pctInt = math.floor(pct * 100)
                    setRepProgress(pct)
                    setRepStats(0, totalUnits, n)
                    colorOnlyBtn.Text = "COLORING " .. pctInt .. "%"
                    setRepStatus(string.format("Coloring %d/%d... %d%%", idx, totalUnits, pctInt), C.warn)
                    task.wait()
                end
            end

            setRepProgress(1)
            setRepStats(0, totalUnits, n)
            setRepStatus("Berhasil ganti warna: " .. n .. " objek target (100%).", n > 0 and C.ok or C.err)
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
    restoreOrigBtn.Text = "RESTORING 0%"

    task.spawn(function()
        local total = #repBackup
        for i = total, 1, -1 do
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

            local stepDone = (total - i + 1)
            if stepDone % 15 == 0 or i == 1 then
                local pct = stepDone / total
                local pctInt = math.floor(pct * 100)
                setRepProgress(1 - pct)
                restoreOrigBtn.Text = "RESTORING " .. pctInt .. "%"
                setRepStatus(string.format("Restoring %d/%d... %d%%", stepDone, total, pctInt), C.warn)
                task.wait()
            end
        end

        repBackup = {}
        setRepProgress(0)
        setRepStats(0, 0, 0)
        setRepStatus("Dikembalikan: " .. total .. " objek asli (100%).", C.ok)
        restoreOrigBtn.Text = "RESTORE"
        repBusy = false
    end)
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
        progText.TextColor3 = C.warn
        if setProgress then setProgress(0.05, "LOADING 5%") end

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

setProgress = function(pct, text, filesCount, totalBytes)
    pct = math.clamp(pct or 0, 0, 1)
    TweenService:Create(
        progBarFill,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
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

    setProgress(0.1, "SCANNING 10%...", 0, 0)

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

        setProgress(0.85, "LOADING FILES 85%...", #found, totalBytes)
        for idx, f in ipairs(found) do
            buildFileCard(f)
            if idx % 15 == 0 then
                local p = 0.85 + (idx / math.max(1, #found)) * 0.13
                setProgress(p, "LOADING FILES " .. math.floor(p * 100) .. "%...", #found, totalBytes)
                task.wait()
            end
        end

        if #found == 0 then
            leftEmptyLbl.Visible = true
            leftEmptyLbl.Text = "Tidak ditemukan file .rbxl atau .rbxm"
            setProgress(1, "NO FILES FOUND — 100%", 0, 0)
            progText.TextColor3 = C.warn
        else
            setProgress(1, "DONE — " .. #found .. " FILE(S) (100%)", #found, totalBytes)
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
                    pcall(function() ApplyStudioLiteProperties(obj, true) end)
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
                    pcall(function() ApplyStudioLiteProperties(obj, true) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                end
                return obj
            end)
        end
    end
end)

togglePanel(false)
print("[IKYY Studio] RBXM/RBXL Importer + Replacer + Color + Exact-CFrame Map JSON " .. VERSION .. " loaded!")
-- ====by ikyy
