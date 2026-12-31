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
local VERSION = "v20.6-TXT-SL"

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

local SL_CLASS_META = {
    ModuleScript = { assetName = "InsertModuleScriptModuleScript", tag = "MS" },
    LocalScript  = { assetName = "InsertLocalScriptLocalScript",  tag = "LS" },
    Script       = { assetName = "InsertScriptScript",            tag = "SC" },
}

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

local function getScriptSourceText(scr)
    if not scr or not scr:IsA("LuaSourceContainer") then return "" end

    local gSources = _G.MA_IMPORTER_SOURCES
    if type(gSources) == "table" then
        if type(gSources[scr]) == "string" and #gSources[scr] > 0 then
            return gSources[scr]
        end
        local keys = { scr.Name, scr.ClassName .. scr.Name }
        local fullOk, fullPath = pcall(function() return scr:GetFullName() end)
        if fullOk and type(fullPath) == "string" then
            table.insert(keys, fullPath)
        end
        for _, k in ipairs(keys) do
            if type(gSources[k]) == "string" and #gSources[k] > 0 then
                return gSources[k]
            end
        end
    end

    local tb = scr:FindFirstChild("SL_CodeTextBox")
    if tb and type(tb.Text) == "string" and #tb.Text > 0 then
        return tb.Text
    end
    local ro = scr:FindFirstChild("SL_1ReadOnly")
    if ro and type(ro.ContentText) == "string" and #ro.ContentText > 0 then
        return ro.ContentText
    end

    for _, d in ipairs(scr:GetDescendants()) do
        if d:IsA("TextBox") and type(d.Text) == "string" and #d.Text > 20 then
            return d.Text
        elseif d:IsA("TextLabel") and type(d.ContentText) == "string" and #d.ContentText > 20 then
            return d.ContentText
        end
    end

    local ok, src = pcall(function() return scr.Source end)
    return (ok and type(src) == "string") and src or ""
end

local function injectStudioLiteUI(scr, sourceMap)
    if not scr or not scr:IsA("LuaSourceContainer") then return false end
    local path = scr.ClassName .. ":" .. scr.Name
    local realSource = sourceMap and sourceMap[path]
    if not realSource then
        realSource = getScriptSourceText(scr)
    end

    if type(realSource) == "string" and #realSource > 0 then
        local _np = string.char(0)
        realSource = realSource:gsub(_np .. "*$", "")
    else
        realSource = "-- [IKYY Importer] Source tidak ditemukan."
    end

    _G.MA_IMPORTER_SOURCES[scr] = realSource
    _G.MA_IMPORTER_SOURCES[scr.ClassName .. scr.Name] = realSource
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
        return true
    end

    if not serverFuncs then return false end
    local meta = SL_CLASS_META[scr.ClassName]
    local assetName = meta and meta.assetName
    if not assetName then return false end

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

    if not SL_CACHE[assetName] then return false end
    local injected = false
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
            injected = true
        end
    end)
    return injected
end

local function notifyStudioLiteSync(inst, sourceText)
    if not slFolder or not inst then return end
    for _, desc in ipairs(slFolder:GetDescendants()) do
        if desc:IsA("RemoteFunction") and desc.Name == "SaveScriptSourceServerFunction" then
            pcall(function()
                desc:InvokeServer(inst.ClassName .. inst.Name, sourceText)
            end)
        elseif desc:IsA("BindableEvent") and desc.Name:lower():find("refresh") then
            pcall(function() desc:Fire(inst) end)
        end
    end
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
            local target = obj:IsA("Service") and ReplicatedStorage or workspace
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

local function cleanTxtSource(raw)
    local s = tostring(raw or "")
    s = s:gsub("\r\n", "\n"):gsub("\r", "\n")
    s = s:gsub(string.char(0) .. "*$", "")
    return s
end

local function createScriptInstance(className, name)
    local ok, inst = pcall(Instance.new, className)
    if ok and inst then
        inst.Name = name
        return inst
    end
    local folder = Instance.new("Folder")
    folder.Name = name
    folder:SetAttribute("SL_ScriptType", className)
    return folder
end

local function importTxtToStudioLite(fileInfo, scriptClass)
    local meta = SL_CLASS_META[scriptClass]
    if not meta then
        return false, "Tipe script tidak valid"
    end

    local data = safeReadFile(fileInfo.path)
    if not data then
        return false, "readfile gagal"
    end

    local cleanSource = cleanTxtSource(data)
    local baseName = tostring(fileInfo.name):gsub("%.txt$", "")
    if baseName == "" then baseName = "ImportedScript" end

    local inst = createScriptInstance(scriptClass, baseName)
    inst:SetAttribute("SL_ImportedFromTxt", true)
    inst:SetAttribute("SL_SourceFile", fileInfo.name)
    inst:SetAttribute("SL_ScriptType", scriptClass)
    inst.Parent = workspace

    local sourceMap = {
        [inst.ClassName .. ":" .. inst.Name] = cleanSource,
    }
    local injected = false
    if inst:IsA("LuaSourceContainer") then
        injected = pcall(injectStudioLiteUI, inst, sourceMap)
    end
    notifyStudioLiteSync(inst, cleanSource)

    fileInfo.convertedTag = meta.tag
    return true, string.format("%s -> SL (%s)%s", baseName, scriptClass, injected and " [UI OK]" or " [CACHE]")
end

local pendingTxtCallback = nil

local function loadFile(fileInfo, onComplete)
    if fileInfo.ftype == "TXT" then
        pendingTxtCallback = function(scriptClass)
            if not scriptClass then
                if onComplete then onComplete(false, "Import TXT dibatalkan") end
                return
            end
            local ok, msg = importTxtToStudioLite(fileInfo, scriptClass)
            if onComplete then onComplete(ok, msg) end
        end
        return "PICK_TXT", nil
    end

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
--   ANIMATION PLAYER (INPUT ID)
-- ════════════════════════════════
local currentTrack = nil
local currentAnimId = ""
local loopEnabled = false

local function getAnimator()
    local char = LocalPlayer.Character
    if not char then return nil, "Character belum ada" end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not humanoid then return nil, "Humanoid tidak ditemukan" end
    local animator = humanoid:FindFirstChildOfClass("Animator")
    if not animator then
        animator = Instance.new("Animator")
        animator.Parent = humanoid
    end
    return animator, nil
end

local function normalizeAnimId(raw)
    local digits = tostring(raw or ""):match("%d+")
    if not digits then return nil end
    return "rbxassetid://" .. digits, digits
end

local function stopCurrentAnimation()
    if currentTrack then
        pcall(function()
            currentTrack:Stop(0.15)
            currentTrack:Destroy()
        end)
        currentTrack = nil
    end
end

local function playAnimationById(rawId, speedNum)
    local animId, digits = normalizeAnimId(rawId)
    if not animId then
        return false, "ID animasi tidak valid"
    end
    local animator, err = getAnimator()
    if not animator then
        return false, err
    end

    stopCurrentAnimation()

    local anim = Instance.new("Animation")
    anim.AnimationId = animId

    local ok, track = pcall(function()
        return animator:LoadAnimation(anim)
    end)
    if not ok or not track then
        return false, "Gagal LoadAnimation (cek akses ID)"
    end

    local speed = tonumber(speedNum)
    if not speed or speed <= 0 then speed = 1 end

    track.Looped = loopEnabled
    track:Play(0.15, 1, speed)
    currentTrack = track
    currentAnimId = digits
    return true, "Playing ID " .. digits .. " (x" .. tostring(speed) .. ")"
end

LocalPlayer.CharacterAdded:Connect(function()
    currentTrack = nil
end)

-- ════════════════════════════════
--   STUDIO LITE SEARCH & INJECT
-- ════════════════════════════════
local slSearchScope = "ALL" -- "ALL" | "OUT" | "IN"
local slTypeFilter  = "ALL" -- "ALL" | "Script" | "LocalScript" | "ModuleScript"

local function safeService(name)
    local ok, svc = pcall(function() return game:GetService(name) end)
    return ok and svc or nil
end

local function getSearchRoots()
    local roots = {}
    local candidates = {
        workspace,
        Players,
        safeService("Lighting"),
        safeService("ReplicatedFirst"),
        ReplicatedStorage,
        safeService("SoundService"),
        safeService("StarterGui"),
        safeService("StarterPack"),
        safeService("StarterPlayer"),
        safeService("Teams"),
        safeService("TextChatService"),
        safeService("ServerScriptService"),
        safeService("ServerStorage"),
        safeService("UIDragDetectorService"),
        CoreDest,
        LocalPlayer:FindFirstChild("PlayerGui"),
        _G.sss,
        _G.ss,
    }
    local seen = {}
    for _, r in ipairs(candidates) do
        if typeof(r) == "Instance" and not seen[r] then
            seen[r] = true
            table.insert(roots, r)
        end
    end
    return roots
end

local function isLuaScriptClass(obj)
    return obj:IsA("Script") or obj:IsA("LocalScript") or obj:IsA("ModuleScript")
end

local function matchesTypeFilter(obj)
    if slTypeFilter == "ALL" then return true end
    return obj.ClassName == slTypeFilter
end

local function getFullPath(obj)
    local parts = {}
    local cur = obj
    while cur and cur ~= game do
        table.insert(parts, 1, cur.Name)
        cur = cur.Parent
    end
    return table.concat(parts, ".")
end

local function searchStudioLiteScripts(query)
    local q = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local results = {}
    local seen = {}

    local function checkInstance(inst, isNested)
        if seen[inst] or not isLuaScriptClass(inst) or not matchesTypeFilter(inst) then
            return
        end
        if slSearchScope == "OUT" and isNested then return end
        if slSearchScope == "IN" and not isNested then return end

        local name = inst.Name
        local fullPath = getFullPath(inst)
        local src = getScriptSourceText(inst)
        local hasSL = (inst:FindFirstChild("SL_CodeTextBox") ~= nil)
            or (inst:FindFirstChild("SL_1ReadOnly") ~= nil)
            or (_G.MA_IMPORTER_SOURCES[inst] ~= nil)

        local matchedIn = false
        local matchedOut = false

        if q == "" then
            matchedOut = true
        else
            if name:lower():find(q, 1, true) or fullPath:lower():find(q, 1, true) then
                matchedOut = true
            end
            if src ~= "" and src:lower():find(q, 1, true) then
                matchedIn = true
            end
        end

        if matchedOut or matchedIn then
            seen[inst] = true
            local badge = (inst.ClassName == "LocalScript") and "LS"
                or (inst.ClassName == "ModuleScript") and "MS"
                or "SC"
            table.insert(results, {
                instance = inst,
                badge = badge,
                className = inst.ClassName,
                name = name,
                path = fullPath,
                hasSL = hasSL,
                matchTag = matchedIn and (matchedOut and "OUT+IN" or "IN") or "OUT",
            })
        end
    end

    for _, root in ipairs(getSearchRoots()) do
        for _, child in ipairs(root:GetChildren()) do
            if isLuaScriptClass(child) then
                checkInstance(child, false)
            end
            for _, desc in ipairs(child:GetDescendants()) do
                if isLuaScriptClass(desc) then
                    checkInstance(desc, true)
                end
            end
        end
    end

    return results
end

-- ════════════════════════════════
--   FILE SCANNER (RBXM + TXT/SL)
-- ════════════════════════════════
local function safeListFiles(p)
    if type(listfiles) ~= "function" then return nil end
    local ok, f = pcall(listfiles, p)
    return (ok and type(f) == "table") and f or nil
end

local function normPath(p)
    return tostring(p or ""):gsub("\\", "/")
end

local function getFileName(p)
    local np = normPath(p)
    return np:match("([^/]+)$") or np
end

local function getFileType(n)
    n = tostring(n):lower()
    if n:match("%.rbxmx?$") then return "RBXM" end
    if n:match("%.txt$") then return "TXT" end
    return nil
end

local function looksFolder(p)
    local np = normPath(p)
    if np == "" then return false end
    if safeListFiles(np) ~= nil then return true end
    return not getFileName(np):match("%.[%a%d]+$")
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
    local nf = normPath(folder)
    if depth > 4 or seen[nf:lower()] then return end
    seen[nf:lower()] = true
    local list = safeListFiles(folder)
    if not list then return end

    for _, path in ipairs(list) do
        local np = normPath(path)
        local name = getFileName(np)
        local ftype = getFileType(name)
        if ftype and not seen[np:lower()] then
            seen[np:lower()] = true
            local raw = safeReadFile(path)
            table.insert(results, {
                name = name,
                path = path,
                ftype = ftype,
                slSupport = (ftype == "TXT" and serverFuncs ~= nil),
                convertedTag = nil,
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

lbl(mainCard, "IKYY IMPORTER", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "RBXM + TXT/SL + ANIM (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- Tab bar (3 tab)
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 26)
tabBar.Position = UDim2.new(0, 12, 0, 42)
tabBar.BackgroundColor3 = C.bg2
tabBar.BorderSizePixel = 0
tabBar.ZIndex = 17
tabBar.Parent = mainCard
corner(tabBar, 7)
stroke(tabBar, C.border, 1)

local tabImportBtn = mkBtn(tabBar, "IMPORTER", UDim2.new(1/3, -3, 1, -4), UDim2.new(0, 2, 0, 2), C.bg0, C.txt0, 8.5)
corner(tabImportBtn, 5)
addHover(tabImportBtn, C.bg0, C.bg4)

local tabAnimBtn = mkBtn(tabBar, "PLAY ANIM", UDim2.new(1/3, -3, 1, -4), UDim2.new(1/3, 1.5, 0, 2), C.bg2, C.txt2, 8.5)
corner(tabAnimBtn, 5)
addHover(tabAnimBtn, C.bg2, C.bg4)

local tabSearchBtn = mkBtn(tabBar, "SEARCH SL", UDim2.new(1/3, -3, 1, -4), UDim2.new(2/3, 1, 0, 2), C.bg2, C.txt2, 8.5)
corner(tabSearchBtn, 5)
addHover(tabSearchBtn, C.bg2, C.bg4)

-- ════════════════════════════════
--   TAB 1: IMPORTER (RBXM + TXT/SL)
-- ════════════════════════════════
local importTab = Instance.new("Frame")
importTab.Size = UDim2.new(1, 0, 1, -74)
importTab.Position = UDim2.new(0, 0, 0, 74)
importTab.BackgroundTransparency = 1
importTab.ZIndex = 17
importTab.Parent = mainCard

local leftSearchRow = Instance.new("Frame")
leftSearchRow.Size = UDim2.new(1, -24, 0, 26)
leftSearchRow.Position = UDim2.new(0, 12, 0, 0)
leftSearchRow.BackgroundColor3 = C.bg2
leftSearchRow.BorderSizePixel = 0
leftSearchRow.ZIndex = 17
leftSearchRow.Parent = importTab
corner(leftSearchRow, 7)
stroke(leftSearchRow, C.border, 1.2)

local leftSearchInput = Instance.new("TextBox")
leftSearchInput.Size = UDim2.new(1, -14, 1, 0)
leftSearchInput.Position = UDim2.new(0, 7, 0, 0)
leftSearchInput.BackgroundTransparency = 1
leftSearchInput.Text = ""
leftSearchInput.PlaceholderText = "Search .rbxm / .txt files..."
leftSearchInput.PlaceholderColor3 = C.txt3
leftSearchInput.TextColor3 = C.txt0
leftSearchInput.Font = Enum.Font.Gotham
leftSearchInput.TextSize = 10
leftSearchInput.TextXAlignment = Enum.TextXAlignment.Left
leftSearchInput.ClearTextOnFocus = false
leftSearchInput.ZIndex = 18
leftSearchInput.Parent = leftSearchRow

local leftFileScroll = Instance.new("ScrollingFrame")
leftFileScroll.Size = UDim2.new(1, -24, 0, 114)
leftFileScroll.Position = UDim2.new(0, 12, 0, 32)
leftFileScroll.BackgroundColor3 = C.bg2
leftFileScroll.BorderSizePixel = 0
leftFileScroll.ScrollBarThickness = 3
leftFileScroll.ScrollBarImageColor3 = C.borderHi
leftFileScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leftFileScroll.ZIndex = 17
leftFileScroll.Parent = importTab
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
leftEmptyLbl.Text = "Tekan SCAN untuk mencari file .rbxm / .txt (SL Support)"
leftEmptyLbl.TextColor3 = C.txt2
leftEmptyLbl.Font = Enum.Font.Gotham
leftEmptyLbl.TextSize = 10
leftEmptyLbl.TextWrapped = true
leftEmptyLbl.TextXAlignment = Enum.TextXAlignment.Center
leftEmptyLbl.TextYAlignment = Enum.TextYAlignment.Center
leftEmptyLbl.ZIndex = 18
leftEmptyLbl.Parent = leftFileScroll

local scanBtn = mkBtn(importTab, "SCAN", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, 152), C.btnWhite, C.txt0, 11)
corner(scanBtn, 7)
stroke(scanBtn, C.border, 1.2)
shimmerBtn(scanBtn)
addHover(scanBtn, C.btnWhite, C.btnWhiteH)

local progContainer = Instance.new("Frame")
progContainer.Size = UDim2.new(1, -24, 0, 86)
progContainer.Position = UDim2.new(0, 12, 0, 190)
progContainer.BackgroundColor3 = C.bg2
progContainer.BorderSizePixel = 0
progContainer.ZIndex = 17
progContainer.Parent = importTab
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
infoBar.Position = UDim2.new(0, 7, 0, 67)
infoBar.BackgroundTransparency = 1
infoBar.BorderSizePixel = 0
infoBar.ZIndex = 17
infoBar.Parent = progContainer

local filesInfo = lbl(infoBar, "FILES 0", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), C.txt1, 8, "Gotham", "Left")
local mbInfo = lbl(infoBar, "MB: 0.00", UDim2.new(0, 86, 1, 0), UDim2.new(0, 76, 0, 0), C.txt1, 8, "Gotham", "Left")
local statusInfo = lbl(infoBar, "LOADED: 0", UDim2.new(0, 92, 1, 0), UDim2.new(1, -92, 0, 0), C.txt1, 8, "Gotham", "Right")

-- TXT Script Type Picker Overlay
local txtPickerOverlay = Instance.new("Frame")
txtPickerOverlay.Name = "TxtTypePicker"
txtPickerOverlay.Size = UDim2.new(1, -24, 0, 138)
txtPickerOverlay.Position = UDim2.new(0, 12, 0, 26)
txtPickerOverlay.BackgroundColor3 = C.bg0
txtPickerOverlay.BorderSizePixel = 0
txtPickerOverlay.Visible = false
txtPickerOverlay.ZIndex = 30
txtPickerOverlay.Parent = importTab
corner(txtPickerOverlay, 8)
stroke(txtPickerOverlay, C.borderHi, 1.4)

local txtPickerTitle = lbl(txtPickerOverlay, "UBAH TXT KE SCRIPT SL:", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 8), C.txt0, 9.5, "GothamBold", "Left")
txtPickerTitle.ZIndex = 31

local txtPickerFileLbl = lbl(txtPickerOverlay, "File: -", UDim2.new(1, -16, 0, 13), UDim2.new(0, 8, 0, 24), C.txt2, 8, "Gotham", "Left")
txtPickerFileLbl.ZIndex = 31

local pickModuleBtn = mkBtn(txtPickerOverlay, "ModuleScript", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 0, 42), C.btnWhite, C.txt0, 9)
corner(pickModuleBtn, 6); stroke(pickModuleBtn, C.border, 1); pickModuleBtn.ZIndex = 31
addHover(pickModuleBtn, C.btnWhite, C.btnWhiteH)

local pickLocalBtn = mkBtn(txtPickerOverlay, "LocalScript", UDim2.new(0.5, -12, 0, 24), UDim2.new(0, 8, 0, 72), C.bg2, C.txt0, 9)
corner(pickLocalBtn, 6); stroke(pickLocalBtn, C.border, 1); pickLocalBtn.ZIndex = 31
addHover(pickLocalBtn, C.bg2, C.bg4)

local pickScriptBtn = mkBtn(txtPickerOverlay, "Script", UDim2.new(0.5, -12, 0, 24), UDim2.new(0.5, 4, 0, 72), C.bg2, C.txt0, 9)
corner(pickScriptBtn, 6); stroke(pickScriptBtn, C.border, 1); pickScriptBtn.ZIndex = 31
addHover(pickScriptBtn, C.bg2, C.bg4)

local pickCancelBtn = mkBtn(txtPickerOverlay, "BATAL", UDim2.new(1, -16, 0, 22), UDim2.new(0, 8, 0, 104), C.bg3, C.txt2, 8.5)
corner(pickCancelBtn, 6); stroke(pickCancelBtn, C.border, 1); pickCancelBtn.ZIndex = 31
addHover(pickCancelBtn, C.bg3, C.bg4)

local function resolveTxtPicker(scriptClass)
    txtPickerOverlay.Visible = false
    local cb = pendingTxtCallback
    pendingTxtCallback = nil
    if cb then cb(scriptClass) end
end

pickModuleBtn.MouseButton1Click:Connect(function() resolveTxtPicker("ModuleScript") end)
pickLocalBtn.MouseButton1Click:Connect(function()  resolveTxtPicker("LocalScript")  end)
pickScriptBtn.MouseButton1Click:Connect(function() resolveTxtPicker("Script")       end)
pickCancelBtn.MouseButton1Click:Connect(function() resolveTxtPicker(nil)           end)

-- ════════════════════════════════
--   TAB 2: PLAY ANIM (INPUT ID)
-- ════════════════════════════════
local animTab = Instance.new("Frame")
animTab.Size = UDim2.new(1, 0, 1, -74)
animTab.Position = UDim2.new(0, 0, 0, 74)
animTab.BackgroundTransparency = 1
animTab.Visible = false
animTab.ZIndex = 17
animTab.Parent = mainCard

local animCard = Instance.new("Frame")
animCard.Size = UDim2.new(1, -24, 0, 184)
animCard.Position = UDim2.new(0, 12, 0, 0)
animCard.BackgroundColor3 = C.bg2
animCard.BorderSizePixel = 0
animCard.ZIndex = 17
animCard.Parent = animTab
corner(animCard, 7)
stroke(animCard, C.border, 1.2)

lbl(animCard, "ANIMATION ID", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 8), C.txt1, 9, "GothamBold", "Left")

local animIdBoxFrame = Instance.new("Frame")
animIdBoxFrame.Size = UDim2.new(1, -16, 0, 32)
animIdBoxFrame.Position = UDim2.new(0, 8, 0, 24)
animIdBoxFrame.BackgroundColor3 = C.bg0
animIdBoxFrame.BorderSizePixel = 0
animIdBoxFrame.ZIndex = 18
animIdBoxFrame.Parent = animCard
corner(animIdBoxFrame, 6)
stroke(animIdBoxFrame, C.border, 1)

local animIdInput = Instance.new("TextBox")
animIdInput.Size = UDim2.new(1, -14, 1, 0)
animIdInput.Position = UDim2.new(0, 7, 0, 0)
animIdInput.BackgroundTransparency = 1
animIdInput.Text = ""
animIdInput.PlaceholderText = "Masukkan ID (contoh: 507770239 atau rbxassetid://...)"
animIdInput.PlaceholderColor3 = C.txt3
animIdInput.TextColor3 = C.txt0
animIdInput.Font = Enum.Font.Gotham
animIdInput.TextSize = 10
animIdInput.TextXAlignment = Enum.TextXAlignment.Left
animIdInput.ClearTextOnFocus = false
animIdInput.ZIndex = 19
animIdInput.Parent = animIdBoxFrame

lbl(animCard, "SPEED", UDim2.new(0, 110, 0, 14), UDim2.new(0, 8, 0, 64), C.txt1, 9, "GothamBold", "Left")

local speedBoxFrame = Instance.new("Frame")
speedBoxFrame.Size = UDim2.new(0, 110, 0, 30)
speedBoxFrame.Position = UDim2.new(0, 8, 0, 80)
speedBoxFrame.BackgroundColor3 = C.bg0
speedBoxFrame.BorderSizePixel = 0
speedBoxFrame.ZIndex = 18
speedBoxFrame.Parent = animCard
corner(speedBoxFrame, 6)
stroke(speedBoxFrame, C.border, 1)

local speedInput = Instance.new("TextBox")
speedInput.Size = UDim2.new(1, -12, 1, 0)
speedInput.Position = UDim2.new(0, 6, 0, 0)
speedInput.BackgroundTransparency = 1
speedInput.Text = "1"
speedInput.PlaceholderText = "1.0"
speedInput.PlaceholderColor3 = C.txt3
speedInput.TextColor3 = C.txt0
speedInput.Font = Enum.Font.GothamBold
speedInput.TextSize = 10
speedInput.ClearTextOnFocus = false
speedInput.ZIndex = 19
speedInput.Parent = speedBoxFrame

local loopBtn = mkBtn(animCard, "LOOP: OFF", UDim2.new(1, -134, 0, 30), UDim2.new(0, 126, 0, 80), C.bg3, C.txt2, 9)
corner(loopBtn, 6)
stroke(loopBtn, C.border, 1)
addHover(loopBtn, C.bg3, C.bg4)

local playAnimBtn = mkBtn(animCard, "PLAY", UDim2.new(0.5, -12, 0, 34), UDim2.new(0, 8, 0, 120), C.btnWhite, C.txt0, 10)
corner(playAnimBtn, 6)
stroke(playAnimBtn, C.border, 1)
shimmerBtn(playAnimBtn)
addHover(playAnimBtn, C.btnWhite, C.btnWhiteH)

local stopAnimBtn = mkBtn(animCard, "STOP", UDim2.new(0.5, -12, 0, 34), UDim2.new(0.5, 4, 0, 120), C.bg3, C.txt0, 10)
corner(stopAnimBtn, 6)
stroke(stopAnimBtn, C.border, 1)
addHover(stopAnimBtn, C.bg3, C.bg4)

local animStatusCard = Instance.new("Frame")
animStatusCard.Size = UDim2.new(1, -24, 0, 84)
animStatusCard.Position = UDim2.new(0, 12, 0, 192)
animStatusCard.BackgroundColor3 = C.bg2
animStatusCard.BorderSizePixel = 0
animStatusCard.ZIndex = 17
animStatusCard.Parent = animTab
corner(animStatusCard, 7)
stroke(animStatusCard, C.border, 1.2)

local animStatusLbl = lbl(animStatusCard, "ANIM STATUS: IDLE", UDim2.new(1, -16, 0, 16), UDim2.new(0, 8, 0, 8), C.txt0, 9, "GothamBold", "Left")
local animLastLbl = lbl(animStatusCard, "Active ID: -", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 28), C.txt2, 8, "Gotham", "Left")
local animHintLbl = lbl(animStatusCard, "Catatan: ID harus dapat diakses karakter di game ini.", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 0, 48), C.txt3, 8, "Gotham", "Left")
animHintLbl.TextWrapped = true

-- ════════════════════════════════
--   TAB 3: SEARCH SL (OUT / IN + VIEW)
-- ════════════════════════════════
local searchTab = Instance.new("Frame")
searchTab.Size = UDim2.new(1, 0, 1, -74)
searchTab.Position = UDim2.new(0, 0, 0, 74)
searchTab.BackgroundTransparency = 1
searchTab.Visible = false
searchTab.ZIndex = 17
searchTab.Parent = mainCard

local slSearchRow = Instance.new("Frame")
slSearchRow.Size = UDim2.new(1, -90, 0, 26)
slSearchRow.Position = UDim2.new(0, 12, 0, 0)
slSearchRow.BackgroundColor3 = C.bg2
slSearchRow.BorderSizePixel = 0
slSearchRow.ZIndex = 17
slSearchRow.Parent = searchTab
corner(slSearchRow, 7)
stroke(slSearchRow, C.border, 1.2)

local slSearchInput = Instance.new("TextBox")
slSearchInput.Size = UDim2.new(1, -12, 1, 0)
slSearchInput.Position = UDim2.new(0, 6, 0, 0)
slSearchInput.BackgroundTransparency = 1
slSearchInput.Text = ""
slSearchInput.PlaceholderText = "Cari nama / path / isi script..."
slSearchInput.PlaceholderColor3 = C.txt3
slSearchInput.TextColor3 = C.txt0
slSearchInput.Font = Enum.Font.Gotham
slSearchInput.TextSize = 9.5
slSearchInput.TextXAlignment = Enum.TextXAlignment.Left
slSearchInput.ClearTextOnFocus = false
slSearchInput.ZIndex = 18
slSearchInput.Parent = slSearchRow

local slFindBtn = mkBtn(searchTab, "CARI", UDim2.new(0, 62, 0, 26), UDim2.new(1, -74, 0, 0), C.btnWhite, C.txt0, 9)
corner(slFindBtn, 7)
stroke(slFindBtn, C.border, 1.2)
addHover(slFindBtn, C.btnWhite, C.btnWhiteH)

-- Filter scope (ALL / LUAR / DALAM)
local scopeAllBtn = mkBtn(searchTab, "ALL", UDim2.new(0, 44, 0, 22), UDim2.new(0, 12, 0, 30), C.bg0, C.txt0, 8)
corner(scopeAllBtn, 5); stroke(scopeAllBtn, C.border, 1)

local scopeOutBtn = mkBtn(searchTab, "LUAR", UDim2.new(0, 48, 0, 22), UDim2.new(0, 59, 0, 30), C.bg2, C.txt2, 8)
corner(scopeOutBtn, 5); stroke(scopeOutBtn, C.border, 1)

local scopeInBtn = mkBtn(searchTab, "DALAM", UDim2.new(0, 52, 0, 22), UDim2.new(0, 110, 0, 30), C.bg2, C.txt2, 8)
corner(scopeInBtn, 5); stroke(scopeInBtn, C.border, 1)

-- Filter class (TXT / SC / LS / MS)
local typeAllBtn = mkBtn(searchTab, "TXT", UDim2.new(0, 36, 0, 22), UDim2.new(0, 168, 0, 30), C.bg0, C.txt0, 8)
corner(typeAllBtn, 5); stroke(typeAllBtn, C.border, 1)

local typeScBtn = mkBtn(searchTab, "SC", UDim2.new(0, 34, 0, 22), UDim2.new(0, 207, 0, 30), C.bg2, C.txt2, 8)
corner(typeScBtn, 5); stroke(typeScBtn, C.border, 1)

local typeLsBtn = mkBtn(searchTab, "LS", UDim2.new(0, 34, 0, 22), UDim2.new(0, 244, 0, 30), C.bg2, C.txt2, 8)
corner(typeLsBtn, 5); stroke(typeLsBtn, C.border, 1)

local typeMsBtn = mkBtn(searchTab, "MS", UDim2.new(0, 34, 0, 22), UDim2.new(0, 281, 0, 30), C.bg2, C.txt2, 8)
corner(typeMsBtn, 5); stroke(typeMsBtn, C.border, 1)

local slResultScroll = Instance.new("ScrollingFrame")
slResultScroll.Size = UDim2.new(1, -24, 0, 168)
slResultScroll.Position = UDim2.new(0, 12, 0, 57)
slResultScroll.BackgroundColor3 = C.bg2
slResultScroll.BorderSizePixel = 0
slResultScroll.ScrollBarThickness = 3
slResultScroll.ScrollBarImageColor3 = C.borderHi
slResultScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
slResultScroll.ZIndex = 17
slResultScroll.Parent = searchTab
corner(slResultScroll, 7)
stroke(slResultScroll, C.border, 1.2)

local slResultLayout = Instance.new("UIListLayout")
slResultLayout.Padding = UDim.new(0, 5)
slResultLayout.SortOrder = Enum.SortOrder.LayoutOrder
slResultLayout.Parent = slResultScroll

local slResultPad = Instance.new("UIPadding")
slResultPad.PaddingLeft = UDim.new(0, 6)
slResultPad.PaddingRight = UDim.new(0, 6)
slResultPad.PaddingTop = UDim.new(0, 6)
slResultPad.PaddingBottom = UDim.new(0, 6)
slResultPad.Parent = slResultScroll

slResultLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    slResultScroll.CanvasSize = UDim2.new(0, 0, 0, slResultLayout.AbsoluteContentSize.Y + 12)
end)

local slEmptyLbl = Instance.new("TextLabel")
slEmptyLbl.Size = UDim2.new(1, -12, 1, 0)
slEmptyLbl.Position = UDim2.new(0, 6, 0, 0)
slEmptyLbl.BackgroundTransparency = 1
slEmptyLbl.Text = "Tekan CARI untuk scan Script / LocalScript / ModuleScript (Luar & Dalam)"
slEmptyLbl.TextColor3 = C.txt2
slEmptyLbl.Font = Enum.Font.Gotham
slEmptyLbl.TextSize = 9.5
slEmptyLbl.TextWrapped = true
slEmptyLbl.ZIndex = 18
slEmptyLbl.Parent = slResultScroll

-- View / Source Inspector overlay di dalam searchTab (muncul otomatis saat INJECT diklik)
local viewOverlay = Instance.new("Frame")
viewOverlay.Name = "SLViewOverlay"
viewOverlay.Size = UDim2.new(1, -24, 0, 220)
viewOverlay.Position = UDim2.new(0, 12, 0, 57)
viewOverlay.BackgroundColor3 = C.bg0
viewOverlay.BorderSizePixel = 0
viewOverlay.Visible = false
viewOverlay.ZIndex = 25
viewOverlay.Parent = searchTab
corner(viewOverlay, 7)
stroke(viewOverlay, C.borderHi, 1.4)

local viewTitleLbl = lbl(viewOverlay, "VIEW: -", UDim2.new(1, -122, 0, 22), UDim2.new(0, 8, 0, 4), C.txt0, 9, "GothamBold", "Left")

local viewCopyBtn = mkBtn(viewOverlay, "COPY", UDim2.new(0, 48, 0, 20), UDim2.new(1, -108, 0, 5), C.bg2, C.txt0, 8)
corner(viewCopyBtn, 5); stroke(viewCopyBtn, C.border, 1); viewCopyBtn.ZIndex = 26

local viewCloseBtn = mkBtn(viewOverlay, "TUTUP", UDim2.new(0, 50, 0, 20), UDim2.new(1, -56, 0, 5), C.bg3, C.txt0, 8)
corner(viewCloseBtn, 5); stroke(viewCloseBtn, C.border, 1); viewCloseBtn.ZIndex = 26

local viewCodeScroll = Instance.new("ScrollingFrame")
viewCodeScroll.Size = UDim2.new(1, -16, 1, -34)
viewCodeScroll.Position = UDim2.new(0, 8, 0, 28)
viewCodeScroll.BackgroundColor3 = C.bg1
viewCodeScroll.BorderSizePixel = 0
viewCodeScroll.ScrollBarThickness = 3
viewCodeScroll.ScrollBarImageColor3 = C.borderHi
viewCodeScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
viewCodeScroll.ZIndex = 26
viewCodeScroll.Parent = viewOverlay
corner(viewCodeScroll, 6)
stroke(viewCodeScroll, C.border, 1)

local viewCodeBox = Instance.new("TextBox")
viewCodeBox.Size = UDim2.new(1, -12, 0, 180)
viewCodeBox.Position = UDim2.new(0, 6, 0, 4)
viewCodeBox.BackgroundTransparency = 1
viewCodeBox.TextEditable = false
viewCodeBox.ClearTextOnFocus = false
viewCodeBox.MultiLine = true
viewCodeBox.TextWrapped = true
viewCodeBox.Text = ""
viewCodeBox.TextColor3 = C.txt0
viewCodeBox.Font = Enum.Font.Code
viewCodeBox.TextSize = 8.5
viewCodeBox.TextXAlignment = Enum.TextXAlignment.Left
viewCodeBox.TextYAlignment = Enum.TextYAlignment.Top
viewCodeBox.ZIndex = 27
viewCodeBox.Parent = viewCodeScroll

local function openScriptView(entry)
    local src = getScriptSourceText(entry.instance)
    if src == "" then
        src = "-- [IKYY Importer] Source kosong atau belum ter-cache."
    end
    viewTitleLbl.Text = "VIEW [" .. entry.badge .. "]: " .. entry.name
    viewCodeBox.Text = src
    local lines = select(2, src:gsub("\n", "")) + 1
    local h = math.max(170, lines * 12 + 24)
    viewCodeBox.Size = UDim2.new(1, -12, 0, h)
    viewCodeScroll.CanvasSize = UDim2.new(0, 0, 0, h + 12)
    viewOverlay.Visible = true
end

viewCloseBtn.MouseButton1Click:Connect(function()
    viewOverlay.Visible = false
end)

viewCopyBtn.MouseButton1Click:Connect(function()
    if type(setclipboard) == "function" then
        pcall(setclipboard, viewCodeBox.Text)
        viewCopyBtn.Text = "COPIED"
        task.wait(1)
        viewCopyBtn.Text = "COPY"
    end
end)

local slFooter = Instance.new("Frame")
slFooter.Size = UDim2.new(1, -24, 0, 46)
slFooter.Position = UDim2.new(0, 12, 0, 231)
slFooter.BackgroundColor3 = C.bg2
slFooter.BorderSizePixel = 0
slFooter.ZIndex = 17
slFooter.Parent = searchTab
corner(slFooter, 7)
stroke(slFooter, C.border, 1.2)

local slStatusLbl = lbl(slFooter, "FOUND: 0 | SCOPE: ALL", UDim2.new(1, -110, 0, 16), UDim2.new(0, 8, 0, 5), C.txt0, 8.5, "GothamBold", "Left")
local slSubLbl = lbl(slFooter, "INJECT membuka VIEW otomatis", UDim2.new(1, -110, 0, 14), UDim2.new(0, 8, 0, 24), C.txt2, 8, "Gotham", "Left")

local injectAllBtn = mkBtn(slFooter, "INJECT ALL", UDim2.new(0, 92, 0, 30), UDim2.new(1, -100, 0.5, -15), C.btnWhite, C.txt0, 8.5)
corner(injectAllBtn, 6)
stroke(injectAllBtn, C.border, 1)
shimmerBtn(injectAllBtn)
addHover(injectAllBtn, C.btnWhite, C.btnWhiteH)

local lastSearchResults = {}

local function refreshScopeButtons()
    local map = {
        { scopeAllBtn, "ALL" },
        { scopeOutBtn, "OUT" },
        { scopeInBtn,  "IN"  },
    }
    for _, item in ipairs(map) do
        local active = (slSearchScope == item[2])
        item[1].BackgroundColor3 = active and C.bg0 or C.bg2
        item[1].TextColor3 = active and C.txt0 or C.txt2
    end
end

local function refreshTypeButtons()
    local map = {
        { typeAllBtn, "ALL" },
        { typeScBtn,  "Script" },
        { typeLsBtn,  "LocalScript" },
        { typeMsBtn,  "ModuleScript" },
    }
    for _, item in ipairs(map) do
        local active = (slTypeFilter == item[2])
        item[1].BackgroundColor3 = active and C.bg0 or C.bg2
        item[1].TextColor3 = active and C.txt0 or C.txt2
    end
end

local function getTypeLabel()
    if slTypeFilter == "ALL" then return "TXT" end
    if slTypeFilter == "Script" then return "SC" end
    if slTypeFilter == "LocalScript" then return "LS" end
    return "MS"
end

local function renderSearchResults()
    for _, c in ipairs(slResultScroll:GetChildren()) do
        if c:IsA("Frame") then c:Destroy() end
    end

    local items = lastSearchResults
    slStatusLbl.Text = "FOUND: " .. tostring(#items) .. " | " .. slSearchScope .. "/" .. getTypeLabel()

    if #items == 0 then
        slEmptyLbl.Visible = true
        slEmptyLbl.Text = "Tidak ada Script/LocalScript/ModuleScript cocok"
        return
    end
    slEmptyLbl.Visible = false

    for _, entry in ipairs(items) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 38)
        row.BackgroundColor3 = C.bg3
        row.BorderSizePixel = 0
        row.ZIndex = 18
        row.Parent = slResultScroll
        corner(row, 6)
        stroke(row, C.border, 1)

        local badge = Instance.new("Frame")
        badge.Size = UDim2.new(0, 32, 0, 18)
        badge.Position = UDim2.new(0, 5, 0.5, -9)
        badge.BackgroundColor3 = C.bg0
        badge.BorderSizePixel = 0
        badge.ZIndex = 19
        badge.Parent = row
        corner(badge, 4); stroke(badge, C.border, 1)

        local bLbl = Instance.new("TextLabel")
        bLbl.Size = UDim2.new(1, 0, 1, 0)
        bLbl.BackgroundTransparency = 1
        bLbl.Text = entry.badge
        bLbl.TextColor3 = C.txt0
        bLbl.Font = Enum.Font.GothamBold
        bLbl.TextSize = 8
        bLbl.ZIndex = 20
        bLbl.Parent = badge

        local nLbl = Instance.new("TextLabel")
        nLbl.Size = UDim2.new(1, -142, 0, 14)
        nLbl.Position = UDim2.new(0, 42, 0, 3)
        nLbl.BackgroundTransparency = 1
        nLbl.Text = entry.name .. " [" .. entry.matchTag .. "]"
        nLbl.TextColor3 = C.txt0
        nLbl.Font = Enum.Font.GothamBold
        nLbl.TextSize = 8.5
        nLbl.TextXAlignment = Enum.TextXAlignment.Left
        nLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nLbl.ZIndex = 19
        nLbl.Parent = row

        local pLbl = Instance.new("TextLabel")
        pLbl.Size = UDim2.new(1, -142, 0, 12)
        pLbl.Position = UDim2.new(0, 42, 0, 20)
        pLbl.BackgroundTransparency = 1
        pLbl.Text = entry.path
        pLbl.TextColor3 = C.txt2
        pLbl.Font = Enum.Font.Gotham
        pLbl.TextSize = 7
        pLbl.TextXAlignment = Enum.TextXAlignment.Left
        pLbl.TextTruncate = Enum.TextTruncate.AtEnd
        pLbl.ZIndex = 19
        pLbl.Parent = row

        local viewBtn = mkBtn(row, "VIEW", UDim2.new(0, 38, 0, 24), UDim2.new(1, -98, 0.5, -12), C.bg2, C.txt0, 7.5)
        corner(viewBtn, 5); stroke(viewBtn, C.border, 1)
        addHover(viewBtn, C.bg2, C.bg4)

        local injBtn = mkBtn(row, entry.hasSL and "RE-INJ" or "INJECT", UDim2.new(0, 52, 0, 24), UDim2.new(1, -56, 0.5, -12), C.bg0, C.txt0, 7.5)
        corner(injBtn, 5); stroke(injBtn, C.border, 1)
        addHover(injBtn, C.bg0, C.bg4)

        viewBtn.MouseButton1Click:Connect(function()
            if not entry.instance or not entry.instance.Parent then return end
            openScriptView(entry)
        end)

        injBtn.MouseButton1Click:Connect(function()
            if not entry.instance or not entry.instance.Parent then return end
            injBtn.Text = "..."
            task.spawn(function()
                local ok = pcall(injectStudioLiteUI, entry.instance, nil)
                entry.hasSL = ok or entry.hasSL
                openScriptView(entry)
                injBtn.Text = ok and "VIEWED" or "FAIL"
                injBtn.TextColor3 = ok and C.ok or C.warn
                slSubLbl.Text = (ok and "Inject + View: " or "View (gagal inject): ") .. entry.name
                task.wait(1.2)
                injBtn.Text = entry.hasSL and "RE-INJ" or "INJECT"
                injBtn.TextColor3 = C.txt0
            end)
        end)
    end
end

local function runSearchSL()
    viewOverlay.Visible = false
    lastSearchResults = searchStudioLiteScripts(slSearchInput.Text)
    renderSearchResults()
end

slFindBtn.MouseButton1Click:Connect(runSearchSL)
slSearchInput.FocusLost:Connect(function(enterPressed)
    if enterPressed then runSearchSL() end
end)

scopeAllBtn.MouseButton1Click:Connect(function() slSearchScope = "ALL"; refreshScopeButtons(); runSearchSL() end)
scopeOutBtn.MouseButton1Click:Connect(function() slSearchScope = "OUT"; refreshScopeButtons(); runSearchSL() end)
scopeInBtn.MouseButton1Click:Connect(function()  slSearchScope = "IN";  refreshScopeButtons(); runSearchSL() end)

typeAllBtn.MouseButton1Click:Connect(function() slTypeFilter = "ALL";          refreshTypeButtons(); runSearchSL() end)
typeScBtn.MouseButton1Click:Connect(function()  slTypeFilter = "Script";       refreshTypeButtons(); runSearchSL() end)
typeLsBtn.MouseButton1Click:Connect(function()  slTypeFilter = "LocalScript";  refreshTypeButtons(); runSearchSL() end)
typeMsBtn.MouseButton1Click:Connect(function()  slTypeFilter = "ModuleScript"; refreshTypeButtons(); runSearchSL() end)

injectAllBtn.MouseButton1Click:Connect(function()
    if #lastSearchResults == 0 then
        runSearchSL()
    end
    if #lastSearchResults == 0 then return end
    injectAllBtn.Text = "INJECTING..."
    task.spawn(function()
        local okCount = 0
        local lastEntry = nil
        for _, entry in ipairs(lastSearchResults) do
            if entry.instance and entry.instance.Parent then
                local ok = pcall(injectStudioLiteUI, entry.instance, nil)
                if ok then
                    entry.hasSL = true
                    okCount += 1
                    lastEntry = entry
                end
                task.wait(0.02)
            end
        end
        slSubLbl.Text = "Inject SL selesai: " .. tostring(okCount) .. "/" .. tostring(#lastSearchResults)
        renderSearchResults()
        if lastEntry then
            openScriptView(lastEntry)
        end
        injectAllBtn.Text = "INJECT ALL"
    end)
end)

local function setTab(tabName)
    importTab.Visible = (tabName == "import")
    animTab.Visible   = (tabName == "anim")
    searchTab.Visible = (tabName == "search")
    if tabName ~= "import" then
        txtPickerOverlay.Visible = false
        pendingTxtCallback = nil
    end

    tabImportBtn.BackgroundColor3 = (tabName == "import") and C.bg0 or C.bg2
    tabImportBtn.TextColor3     = (tabName == "import") and C.txt0 or C.txt2

    tabAnimBtn.BackgroundColor3   = (tabName == "anim") and C.bg0 or C.bg2
    tabAnimBtn.TextColor3       = (tabName == "anim") and C.txt0 or C.txt2

    tabSearchBtn.BackgroundColor3 = (tabName == "search") and C.bg0 or C.bg2
    tabSearchBtn.TextColor3     = (tabName == "search") and C.txt0 or C.txt2

    if tabName == "search" and #lastSearchResults == 0 then
        runSearchSL()
    end
end

tabImportBtn.MouseButton1Click:Connect(function() setTab("import") end)
tabAnimBtn.MouseButton1Click:Connect(function() setTab("anim") end)
tabSearchBtn.MouseButton1Click:Connect(function() setTab("search") end)

loopBtn.MouseButton1Click:Connect(function()
    loopEnabled = not loopEnabled
    loopBtn.Text = loopEnabled and "LOOP: ON" or "LOOP: OFF"
    loopBtn.BackgroundColor3 = loopEnabled and Color3.fromRGB(225, 245, 235) or C.bg3
    loopBtn.TextColor3 = loopEnabled and C.ok or C.txt2
    if currentTrack then
        pcall(function() currentTrack.Looped = loopEnabled end)
    end
end)

playAnimBtn.MouseButton1Click:Connect(function()
    local ok, msg = playAnimationById(animIdInput.Text, speedInput.Text)
    animStatusLbl.Text = ok and "ANIM STATUS: PLAYING" or "ANIM STATUS: ERROR"
    animStatusLbl.TextColor3 = ok and C.ok or C.warn
    animLastLbl.Text = ok and ("Active ID: " .. currentAnimId) or msg
end)

stopAnimBtn.MouseButton1Click:Connect(function()
    stopCurrentAnimation()
    animStatusLbl.Text = "ANIM STATUS: STOPPED"
    animStatusLbl.TextColor3 = C.txt1
    animLastLbl.Text = "Active ID: -"
end)

-- ════════════════════════════════
--   FILE CARDS & SCAN LOGIC
-- ════════════════════════════════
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
    badge.Size = UDim2.new(0, 44, 0, 18)
    badge.Position = UDim2.new(0, 5, 0.5, -9)
    badge.BackgroundColor3 = fileInfo.convertedTag and Color3.fromRGB(225, 245, 235) or C.bg0
    badge.BorderSizePixel = 0
    badge.ZIndex = 19
    badge.Parent = row
    corner(badge, 4)
    stroke(badge, C.border, 1)

    local badgeLbl = Instance.new("TextLabel")
    badgeLbl.Size = UDim2.new(1, 0, 1, 0)
    badgeLbl.BackgroundTransparency = 1
    badgeLbl.Text = fileInfo.convertedTag and ("SL:" .. fileInfo.convertedTag)
        or (fileInfo.ftype == "TXT" and (fileInfo.slSupport and "TXT/SL" or "TXT") or "RBXM")
    badgeLbl.TextColor3 = fileInfo.convertedTag and C.ok or C.txt0
    badgeLbl.Font = Enum.Font.GothamBold
    badgeLbl.TextSize = 7.5
    badgeLbl.ZIndex = 20
    badgeLbl.Parent = badge

    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -112, 0, 14)
    nameLbl.Position = UDim2.new(0, 54, 0, 3)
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
    pathLbl.Size = UDim2.new(1, -112, 0, 11)
    pathLbl.Position = UDim2.new(0, 54, 0, 19)
    pathLbl.BackgroundTransparency = 1
    pathLbl.Text = (fileInfo.ftype == "TXT" and "Support Insert SL · " or "") .. normPath(fileInfo.path)
    pathLbl.TextColor3 = fileInfo.ftype == "TXT" and C.ok or C.txt2
    pathLbl.Font = Enum.Font.Gotham
    pathLbl.TextSize = 7
    pathLbl.TextXAlignment = Enum.TextXAlignment.Left
    pathLbl.TextTruncate = Enum.TextTruncate.AtEnd
    pathLbl.ZIndex = 19
    pathLbl.Parent = row

    local selBtn = mkBtn(row, fileInfo.convertedTag and "IN SL" or "SELECT", UDim2.new(0, 52, 0, 24), UDim2.new(1, -57, 0.5, -12),
        fileInfo.convertedTag and Color3.fromRGB(225, 245, 235) or C.bg0,
        fileInfo.convertedTag and C.ok or C.txt0, 8)
    corner(selBtn, 5)
    stroke(selBtn, C.border, 1)
    shimmerBtn(selBtn)
    addHover(selBtn, C.bg0, C.bg4)

    selBtn.MouseButton1Click:Connect(function()
        if selBtn.Text == "LOADING..." or selBtn.Text == "PICK..." then return end
        selBtn.Text = "LOADING..."
        selBtn.TextColor3 = C.txt1
        selectedInfo.Text = "File: " .. fileInfo.name

        local function finishCard(ok, msg)
            if ok then
                selBtn.Text = fileInfo.convertedTag and "IN SL" or "DONE"
                selBtn.TextColor3 = C.ok
                selBtn.BackgroundColor3 = Color3.fromRGB(225, 245, 235)
                badge.BackgroundColor3 = Color3.fromRGB(225, 245, 235)
                if fileInfo.convertedTag then
                    badgeLbl.Text = "SL:" .. fileInfo.convertedTag
                    badgeLbl.TextColor3 = C.ok
                end
                totalLoaded += 1
                statusInfo.Text = "LOADED: " .. tostring(totalLoaded)
                progText.Text = tostring(msg)
                progText.TextColor3 = C.ok
            else
                selBtn.Text = "FAIL"
                selBtn.TextColor3 = C.warn
                selBtn.BackgroundColor3 = Color3.fromRGB(250, 238, 215)
                progText.Text = tostring(msg)
                progText.TextColor3 = C.warn
            end

            task.wait(1.5)
            if not fileInfo.convertedTag then
                selBtn.Text = "SELECT"
                selBtn.TextColor3 = C.txt0
                selBtn.BackgroundColor3 = C.bg0
            end
        end

        task.spawn(function()
            local ok, msg = loadFile(fileInfo, function(tOk, tMsg)
                finishCard(tOk, tMsg)
            end)
            if ok == "PICK_TXT" then
                selBtn.Text = "PICK..."
                txtPickerFileLbl.Text = "File: " .. fileInfo.name
                txtPickerOverlay.Visible = true
                return
            end
            finishCard(ok, msg)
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
    txtPickerOverlay.Visible = false
    pendingTxtCallback = nil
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
            leftEmptyLbl.Text = "Tidak ditemukan file .rbxm / .txt"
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
print("[IKYY Studio] RBXM + TXT/SL Importer + Play Anim + Search SL View " .. VERSION .. " loaded!")
-- ====by ikyy
