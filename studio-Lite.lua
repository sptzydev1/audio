-- ==== SCRIPT IMPOORT by ikyy PAKE INI (Client Workspace Clone-to-File + Cross-Game File List, Import & Delete)

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ALLOWED_PLACE_ID = 0
if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
    warn("[IKYY Importer] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
    return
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

local readfile     = getFn("readfile")
local isfile       = getFn("isfile")
local isfolder     = getFn("isfolder")
local makefolder   = getFn("makefolder")
local listfiles    = getFn("listfiles")
local writefile    = getFn("writefile")
local delfile      = getFn("delfile")
local getclipboard = getFn("getclipboard")
local setclipboard = getFn("setclipboard") or getFn("toclipboard")

local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local InsertService      = game:GetService("InsertService")
local CoreGui            = game:GetService("CoreGui")
local TweenService       = game:GetService("TweenService")
local HttpService        = game:GetService("HttpService")
local CollectionService  = game:GetService("CollectionService")
local RunService         = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")

local COPY_DIR = "IKYY_Copies"
local VERSION  = "v21.2-CLONE-FILE-DEL"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}

-- ════════════════════════════════
--   SOURCE SANITIZER & REWRITER
-- ════════════════════════════════
local HTML_ENTITIES = {
    ["&lt;"] = "<", ["&gt;"] = ">", ["&quot;"] = '"', ["&apos;"] = "'", ["&amp;"] = "&",
}

local function sanitizeSource(src)
    if type(src) ~= "string" or src == "" then return src end
    if src:find("<", 1, true) or src:find("&", 1, true) or src:find("&#", 1, true) then
        src = src:gsub("<br%s*/?>", "\n")
        src = src:gsub("<[^>]+>", "")
        src = src:gsub("&#[xX](%x+);", function(h)
            local n = tonumber(h, 16)
            return n and string.char(n) or ""
        end)
        src = src:gsub("&#(%d+);", function(d)
            local n = tonumber(d)
            return n and string.char(n) or ""
        end)
        src = src:gsub("&(%a+);", function(name)
            return HTML_ENTITIES["&" .. name .. ";"] or ("&" .. name .. ";")
        end)
    end
    src = src:gsub("\r\n", "\n"):gsub(string.char(0) .. "*$", "")
    return src
end

local function rewriteSource(src, inst, mode)
    local cleaned = sanitizeSource(src)
    if type(cleaned) ~= "string" or mode == "runtime" then return cleaned end
    local name = (typeof(inst) == "Instance") and inst.Name or "Unknown"
    local cls  = (typeof(inst) == "Instance") and inst.ClassName or "Script"
    if cleaned == "" then return string.format("-- [IKYY Rewrite] %s (%s) kosong\n", cls, name) end
    if not cleaned:find("^%-%-%s*%[IKYY Rewrite%]") then
        cleaned = string.format("-- [IKYY Rewrite] %s: %s\n%s", cls, name, cleaned)
    end
    if #cleaned > 150000 then
        cleaned = string.sub(cleaned, 1, 150000) .. "\n\n-- [IKYY Rewrite] Terpotong."
    end
    return cleaned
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
    borderGlow = Color3.fromRGB(220, 220, 228),
    btnWhite   = Color3.fromRGB(242, 242, 246),
    btnWhiteH  = Color3.fromRGB(228, 228, 235),
    txt0       = Color3.fromRGB(15,  15,  15),
    txt1       = Color3.fromRGB(25,  25,  25),
    txt2       = Color3.fromRGB(55,  55,  55),
    txt3       = Color3.fromRGB(90,  90,  90),
    ok         = Color3.fromRGB(20,  120, 70),
    warn       = Color3.fromRGB(165, 90,  10),
    danger     = Color3.fromRGB(175, 45,  45),
}

local totalLoaded = 0

-- ════════════════════════════════
--   CLIENT COPY, JSON EXPORT & CHUNKED REBUILD ENGINE
-- ════════════════════════════════
local MapJsonEngine = {}

local SKIP_CLIENT_CLASSES = {
    Camera = true,
    Terrain = true,
    Script = true,
    LocalScript = true,
    ModuleScript = true,
}

local function vec3ToTable(v) return { x = v.X, y = v.Y, z = v.Z } end

local function color3ToHex(c)
    return string.format(
        "#%02X%02X%02X",
        math.clamp(math.round(c.R * 255), 0, 255),
        math.clamp(math.round(c.G * 255), 0, 255),
        math.clamp(math.round(c.B * 255), 0, 255)
    )
end

local function cframeToTable(cf)
    local pos = cf.Position
    local rx, ry, rz = cf:ToEulerAnglesXYZ()
    return {
        pos = vec3ToTable(pos),
        rotDeg = { x = math.deg(rx), y = math.deg(ry), z = math.deg(rz) },
    }
end

local function parseColor3(value)
    if typeof(value) == "Color3" then return value end
    if type(value) == "string" then
        local hex = value:gsub("^#", "")
        if #hex == 6 then
            local r = tonumber(hex:sub(1, 2), 16)
            local g = tonumber(hex:sub(3, 4), 16)
            local b = tonumber(hex:sub(5, 6), 16)
            if r and g and b then return Color3.fromRGB(r, g, b) end
        end
    end
    return nil
end

local function parseVector3(value)
    if typeof(value) == "Vector3" then return value end
    if type(value) == "table" then
        local x, y, z = tonumber(value.x), tonumber(value.y), tonumber(value.z)
        if x and y and z then return Vector3.new(x, y, z) end
    end
    return nil
end

local function parseCFrame(value, origin)
    if typeof(value) == "CFrame" then return origin * value end
    if type(value) ~= "table" then return nil end
    local pos = parseVector3(value.pos)
    if not pos then return nil end
    local cf = CFrame.new(pos)
    local rot = value.rotDeg
    if type(rot) == "table" then
        cf = cf * CFrame.Angles(
            math.rad(tonumber(rot.x) or 0),
            math.rad(tonumber(rot.y) or 0),
            math.rad(tonumber(rot.z) or 0)
        )
    end
    return origin * cf
end

local function isPlayerCharacter(inst)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
            return true
        end
    end
    return false
end

local function safeGet(inst, prop)
    local ok, val = pcall(function() return inst[prop] end)
    return ok and val or nil
end

local function sanitizeFilePart(s)
    s = tostring(s or "Place"):gsub("[^%w%-%_ ]", "_"):gsub("%s+", "_")
    return #s > 0 and s or "Place"
end

local function getPlaceTitle()
    local title = "Place_" .. tostring(game.PlaceId)
    pcall(function()
        local info = MarketplaceService:GetProductInfoAsync(game.PlaceId)
        if info and type(info.Name) == "string" and #info.Name > 0 then
            title = info.Name
        end
    end)
    return title
end

local function collectAssets(inst, assetSet)
    local function scan(node)
        if node:IsA("MeshPart") then
            if node.MeshId ~= "" then assetSet[node.MeshId] = true end
            if node.TextureID ~= "" then assetSet[node.TextureID] = true end
        elseif node:IsA("Decal") or node:IsA("Texture") then
            if node.Texture ~= "" then assetSet[node.Texture] = true end
        elseif node:IsA("SpecialMesh") then
            if node.MeshId ~= "" then assetSet[node.MeshId] = true end
            if node.TextureId ~= "" then assetSet[node.TextureId] = true end
        elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then
            local aid = safeGet(node, "AssetId")
            if type(aid) == "string" and aid ~= "" then assetSet[aid] = true end
        elseif node:IsA("Sound") then
            if node.SoundId ~= "" then assetSet[node.SoundId] = true end
        end
        for _, ch in ipairs(node:GetChildren()) do scan(ch) end
    end
    scan(inst)
end

local function extractProps(inst)
    local props = {}
    if inst:IsA("BasePart") then
        props.cframe = cframeToTable(inst.CFrame)
        props.size = vec3ToTable(inst.Size)
        props.color = color3ToHex(inst.Color)
        props.material = inst.Material.Name
        local mv = safeGet(inst, "MaterialVariant")
        if type(mv) == "string" and mv ~= "" then props.materialVariant = mv end
        props.transparency = inst.Transparency
        props.reflectance = inst.Reflectance
        props.anchored = inst.Anchored
        props.canCollide = inst.CanCollide
        props.canTouch = safeGet(inst, "CanTouch")
        props.canQuery = safeGet(inst, "CanQuery")
        props.castShadow = inst.CastShadow
        if inst:IsA("MeshPart") then
            props.meshId = inst.MeshId
            props.textureId = inst.TextureID
        elseif inst:IsA("Part") then
            props.shape = inst.Shape.Name
        elseif inst:IsA("UnionOperation") or inst:IsA("PartOperation") then
            props.assetId = safeGet(inst, "AssetId")
        end
    elseif inst:IsA("Model") then
        local okP, pivot = pcall(function() return inst:GetPivot() end)
        if okP then props.pivot = cframeToTable(pivot) end
        local scale = safeGet(inst, "Scale")
        if type(scale) == "number" then props.scale = scale end
        if inst.PrimaryPart then props.primaryPartName = inst.PrimaryPart.Name end
    elseif inst:IsA("Light") then
        props.enabled = inst.Enabled
        props.color = color3ToHex(inst.Color)
        props.brightness = inst.Brightness
        if inst:IsA("PointLight") or inst:IsA("SpotLight") then props.range = inst.Range end
        if inst:IsA("SpotLight") then props.angle = inst.Angle end
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        props.texture = inst.Texture
        props.color3 = color3ToHex(inst.Color3)
        props.transparency = inst.Transparency
        props.face = inst.Face.Name
        if inst:IsA("Texture") then
            props.studsPerTileU = inst.StudsPerTileU
            props.studsPerTileV = inst.StudsPerTileV
        end
    elseif inst:IsA("SpecialMesh") then
        props.meshType = inst.MeshType.Name
        props.meshId = inst.MeshId
        props.textureId = inst.TextureId
        props.scale = vec3ToTable(inst.Scale)
        props.offset = vec3ToTable(inst.Offset)
    elseif inst:IsA("Attachment") then
        props.cframe = cframeToTable(inst.CFrame)
    elseif inst:IsA("Sound") then
        props.soundId = inst.SoundId
        props.volume = inst.Volume
        props.playbackSpeed = inst.PlaybackSpeed
        props.looped = inst.Looped
        props.rollOffMaxDistance = inst.RollOffMaxDistance
    elseif inst:IsA("ValueBase") then
        local val = safeGet(inst, "Value")
        if val ~= nil then
            local t = typeof(val)
            if t == "Vector3" then props.value = vec3ToTable(val)
            elseif t == "Color3" then props.value = color3ToHex(val)
            else props.value = val end
        end
    end
    return props
end

function MapJsonEngine.Export(root, opts)
    opts = opts or {}
    local maxDepth = opts.maxDepth or 50
    local maxNodes = opts.maxNodes or 25000
    local includeCharacters = opts.includeCharacters == true
    local modeTag = opts.mode or "workspace_snapshot"
    local counter = { count = 0, skipped = 0, truncated = false }
    local assetSet = {}

    local function serializeNode(inst, depth)
        if SKIP_CLIENT_CLASSES[inst.ClassName] then
            counter.skipped += 1
            return nil
        end
        if not includeCharacters and isPlayerCharacter(inst) then
            counter.skipped += 1
            return nil
        end
        if counter.count >= maxNodes then
            counter.truncated = true
            return nil
        end
        counter.count += 1
        collectAssets(inst, assetSet)

        local node = {
            name = inst.Name,
            className = inst.ClassName,
            props = extractProps(inst),
        }

        local okTags, tags = pcall(function() return inst:GetTags() end)
        if okTags and type(tags) == "table" and #tags > 0 then node.tags = tags end

        local okAttrs, attrs = pcall(function() return inst:GetAttributes() end)
        if okAttrs and type(attrs) == "table" then
            local out, hasAny = {}, false
            for k, v in pairs(attrs) do
                hasAny = true
                local t = typeof(v)
                if t == "Vector3" then out[k] = vec3ToTable(v)
                elseif t == "Color3" then out[k] = color3ToHex(v)
                else out[k] = v end
            end
            if hasAny then node.attributes = out end
        end

        if depth < maxDepth then
            local children = {}
            for _, child in ipairs(inst:GetChildren()) do
                local ser = serializeNode(child, depth + 1)
                if ser then table.insert(children, ser) end
                if counter.truncated then break end
            end
            if #children > 0 then node.children = children end
        end
        return node
    end

    local assets = {}
    for uri in pairs(assetSet) do table.insert(assets, uri) end
    table.sort(assets)

    local placeName = getPlaceTitle()
    local payload = {
        meta = {
            mode = modeTag,
            exportedAtUtc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            placeId = game.PlaceId,
            placeName = placeName,
            rootName = root.Name,
            rootClass = root.ClassName,
            nodeCount = 0,
            skippedCount = 0,
            truncated = false,
            assets = assets,
        },
        tree = serializeNode(root, 0),
    }
    payload.meta.nodeCount = counter.count
    payload.meta.skippedCount = counter.skipped
    payload.meta.truncated = counter.truncated

    local ok, jsonStr = pcall(function() return HttpService:JSONEncode(payload) end)
    if not ok then return false, tostring(jsonStr), payload end
    return true, jsonStr, payload
end

local memoryCopies = {}

local function ensureCopyDir()
    if type(makefolder) == "function" then
        local okE = false
        if type(isfolder) == "function" then
            pcall(function() okE = isfolder(COPY_DIR) end)
        end
        if not okE then pcall(makefolder, COPY_DIR) end
    end
end

function MapJsonEngine.SaveAutoCopy(jsonStr, payload, prefix)
    ensureCopyDir()
    local meta = (type(payload) == "table" and type(payload.meta) == "table") and payload.meta or {}
    local placeName = meta.placeName or getPlaceTitle()
    local tag = prefix and (sanitizeFilePart(prefix) .. "_") or ""
    local fileName = string.format("%s%s_%d_%s.json", tag, sanitizeFilePart(placeName), game.PlaceId, tostring(os.time()))
    local filePath = COPY_DIR .. "/" .. fileName

    if type(writefile) == "function" then
        local ok = pcall(writefile, filePath, jsonStr)
        if ok then
            return true, filePath, {
                fileName = fileName,
                path = filePath,
                placeName = placeName,
                placeId = game.PlaceId,
                nodeCount = meta.nodeCount or 0,
                fromMemory = false,
            }
        end
    end

    local memEntry = {
        fileName = fileName,
        path = "MEMORY://" .. fileName,
        placeName = placeName,
        placeId = game.PlaceId,
        nodeCount = meta.nodeCount or 0,
        jsonStr = jsonStr,
        fromMemory = true,
    }
    table.insert(memoryCopies, 1, memEntry)
    if setclipboard then pcall(setclipboard, jsonStr) end
    return true, memEntry.path, memEntry
end

function MapJsonEngine.ListCopyFiles()
    local out = {}
    local seen = {}

    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, COPY_DIR)
        if ok and type(files) == "table" then
            for _, p in ipairs(files) do
                local ps = tostring(p)
                if ps:lower():match("%.json$") and not seen[ps] then
                    seen[ps] = true
                    local fname = ps:match("([^/\\]+)$") or ps
                    local placeName = fname:match("^(.-)_%d+_") or fname
                    local nodeCount = "?"
                    if type(readfile) == "function" then
                        pcall(function()
                            local raw = readfile(ps)
                            local dec = HttpService:JSONDecode(raw)
                            if dec and dec.meta then
                                if type(dec.meta.placeName) == "string" and #dec.meta.placeName > 0 then
                                    placeName = dec.meta.placeName
                                end
                                if dec.meta.nodeCount ~= nil then nodeCount = tostring(dec.meta.nodeCount) end
                            end
                        end)
                    end
                    table.insert(out, {
                        path = ps,
                        fileName = fname,
                        placeName = placeName,
                        nodeCount = nodeCount,
                        fromMemory = false,
                    })
                end
            end
        end
    end

    for _, m in ipairs(memoryCopies) do
        table.insert(out, m)
    end
    return out
end

function MapJsonEngine.DeleteCopyEntry(entry)
    if not entry then return false, "Entry kosong." end
    if entry.fromMemory then
        for i, m in ipairs(memoryCopies) do
            if m == entry or m.path == entry.path then
                table.remove(memoryCopies, i)
                return true, "Hapus memori: " .. entry.fileName
            end
        end
        return false, "Entry memori tidak ditemukan."
    end
    if type(delfile) ~= "function" then
        return false, "Executor tidak mendukung delfile."
    end
    local ok, err = pcall(delfile, entry.path)
    if not ok then
        return false, tostring(err)
    end
    return true, "Terhapus: " .. entry.fileName
end

function MapJsonEngine.CloneWorkspaceToFileAsync(sourceRoot, opts)
    opts = opts or {}
    local chunkSize = math.max(1, opts.chunkSize or 120)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local includeCharacters = opts.includeCharacters == true

    local staging = Instance.new("Folder")
    staging.Name = "IKYY_CloneStaging"

    local candidates = {}
    for _, ch in ipairs(sourceRoot:GetChildren()) do
        if not SKIP_CLIENT_CLASSES[ch.ClassName] and (includeCharacters or not isPlayerCharacter(ch)) then
            table.insert(candidates, ch)
        end
    end

    local cancelled, done = false, false
    local stats = { clonedCount = 0, skippedCount = 0, chunkCount = 0, cancelled = false, savedPath = nil, entry = nil, error = nil }
    local doneEvent = Instance.new("BindableEvent")

    task.spawn(function()
        local i = 1
        while i <= #candidates and not cancelled do
            stats.chunkCount += 1
            local last = math.min(i + chunkSize - 1, #candidates)

            for k = i, last do
                if cancelled then break end
                local src = candidates[k]
                local ok, clone = pcall(function() return src:Clone() end)
                if ok and clone then
                    for _, d in ipairs(clone:GetDescendants()) do
                        if d:IsA("BasePart") then
                            d.Anchored = true
                        elseif d:IsA("Script") or d:IsA("LocalScript") then
                            pcall(function() d.Disabled = true end)
                        end
                    end
                    if clone:IsA("BasePart") then clone.Anchored = true end
                    clone.Parent = staging
                    stats.clonedCount += 1
                else
                    stats.skippedCount += 1
                end
            end

            if opts.onProgress then
                pcall(opts.onProgress, stats.clonedCount, stats.skippedCount, #candidates, stats.chunkCount)
            end

            i = last + 1
            if i <= #candidates and not cancelled then task.wait(yieldDelay) end
        end

        if cancelled then
            pcall(function() staging:Destroy() end)
            stats.cancelled = true
            done = true
            doneEvent:Fire(stats)
            return
        end

        local okExp, jsonStr, payload = MapJsonEngine.Export(staging, {
            maxDepth = 50,
            maxNodes = opts.maxNodes or 25000,
            includeCharacters = true,
            mode = "client_clone_snapshot",
        })
        pcall(function() staging:Destroy() end)

        if not okExp then
            stats.error = tostring(jsonStr)
            done = true
            doneEvent:Fire(stats)
            return
        end

        local _, savedPath, entry = MapJsonEngine.SaveAutoCopy(jsonStr, payload, "CLONE")
        stats.savedPath = savedPath
        stats.entry = entry
        stats.payload = payload
        stats.jsonStr = jsonStr
        done = true
        doneEvent:Fire(stats)
    end)

    return {
        Cancel = function() cancelled = true end,
        IsDone = function() return done end,
        Wait = function() if not done then doneEvent.Event:Wait() end; return stats end,
    }
end

function MapJsonEngine.BuildChunkedAsync(jsonString, opts)
    opts = opts or {}
    local okDec, payload = pcall(function() return HttpService:JSONDecode(jsonString) end)
    if not okDec or type(payload) ~= "table" or type(payload.tree) ~= "table" then
        return nil, "JSON tidak valid: field 'tree' wajib ada."
    end

    local parent = opts.parent or workspace
    local origin = opts.originCFrame or CFrame.identity
    local maxDepth = opts.maxDepth or 50
    local maxNodes = opts.maxNodes or 25000
    local chunkSize = math.max(1, opts.chunkSize or 200)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local yieldMode = opts.yieldMode or "task.wait"
    local anchorAll = (opts.anchorAllParts ~= false)
    local cleanupOnCancel = (opts.cleanupOnCancel == true)

    local metaCount = (type(payload.meta) == "table" and type(payload.meta.nodeCount) == "number") and payload.meta.nodeCount or maxNodes
    local totalEst = math.min(maxNodes, metaCount > 0 and metaCount or maxNodes)

    local cancelled, done = false, false
    local builtCount, skippedCount, chunkCount = 0, 0, 0
    local createdRoots = {}
    local stats = { roots = createdRoots, builtCount = 0, skippedCount = 0, totalEstimated = totalEst, chunkCount = 0, cancelled = false }
    local doneEvent = Instance.new("BindableEvent")

    local function yieldStep()
        if yieldMode == "heartbeat" then
            RunService.Heartbeat:Wait()
            if yieldDelay > 0 then task.wait(yieldDelay) end
        else
            task.wait(yieldDelay)
        end
    end

    local function createFallback(className)
        local ok, inst = pcall(Instance.new, className)
        if ok and inst then return inst end
        if className == "MeshPart" or className == "UnionOperation" or className == "WedgePart" or className == "CornerWedgePart" then
            local part = Instance.new("Part")
            part:SetAttribute("OriginalClassName", className)
            return part
        end
        return nil
    end

    local function applyProps(inst, props)
        if type(props) ~= "table" then return end
        if inst:IsA("BasePart") then
            local sz = parseVector3(props.size); if sz then inst.Size = sz end
            local col = parseColor3(props.color); if col then inst.Color = col end
            if type(props.material) == "string" then pcall(function() inst.Material = Enum.Material[props.material] end) end
            if type(props.materialVariant) == "string" and props.materialVariant ~= "" then pcall(function() inst.MaterialVariant = props.materialVariant end) end
            if type(props.transparency) == "number" then inst.Transparency = math.clamp(props.transparency, 0, 1) end
            if type(props.reflectance) == "number" then inst.Reflectance = props.reflectance end
            if type(props.canCollide) == "boolean" then inst.CanCollide = props.canCollide end
            if type(props.canTouch) == "boolean" then pcall(function() inst.CanTouch = props.canTouch end) end
            if type(props.canQuery) == "boolean" then pcall(function() inst.CanQuery = props.canQuery end) end
            if type(props.castShadow) == "boolean" then inst.CastShadow = props.castShadow end
            inst.Anchored = anchorAll and true or (props.anchored == true)
            if inst:IsA("Part") and type(props.shape) == "string" then pcall(function() inst.Shape = Enum.PartType[props.shape] end) end
            local cf = parseCFrame(props.cframe, origin); if cf then inst.CFrame = cf end
        elseif inst:IsA("Model") then
            local pv = parseCFrame(props.pivot, origin)
            if pv then pcall(function() inst:PivotTo(pv) end) end
            if type(props.scale) == "number" then pcall(function() inst:ScaleTo(props.scale) end) end
        elseif inst:IsA("Light") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            local col = parseColor3(props.color); if col then inst.Color = col end
            if type(props.brightness) == "number" then inst.Brightness = props.brightness end
            if (inst:IsA("PointLight") or inst:IsA("SpotLight")) and type(props.range) == "number" then inst.Range = props.range end
            if inst:IsA("SpotLight") and type(props.angle) == "number" then inst.Angle = props.angle end
        elseif inst:IsA("Decal") or inst:IsA("Texture") then
            if type(props.texture) == "string" then inst.Texture = props.texture end
            local col = parseColor3(props.color3); if col then inst.Color3 = col end
            if type(props.transparency) == "number" then inst.Transparency = props.transparency end
            if type(props.face) == "string" then pcall(function() inst.Face = Enum.NormalId[props.face] end) end
            if inst:IsA("Texture") then
                if type(props.studsPerTileU) == "number" then inst.StudsPerTileU = props.studsPerTileU end
                if type(props.studsPerTileV) == "number" then inst.StudsPerTileV = props.studsPerTileV end
            end
        elseif inst:IsA("SpecialMesh") then
            if type(props.meshType) == "string" then pcall(function() inst.MeshType = Enum.MeshType[props.meshType] end) end
            if type(props.meshId) == "string" then inst.MeshId = props.meshId end
            if type(props.textureId) == "string" then inst.TextureId = props.textureId end
            local sc = parseVector3(props.scale); if sc then inst.Scale = sc end
            local off = parseVector3(props.offset); if off then inst.Offset = off end
        elseif inst:IsA("Attachment") then
            local cf = parseCFrame(props.cframe, origin); if cf then inst.CFrame = cf end
        elseif inst:IsA("Sound") then
            if type(props.soundId) == "string" then inst.SoundId = props.soundId end
            if type(props.volume) == "number" then inst.Volume = props.volume end
            if type(props.playbackSpeed) == "number" then inst.PlaybackSpeed = props.playbackSpeed end
            if type(props.looped) == "boolean" then inst.Looped = props.looped end
        elseif inst:IsA("ValueBase") and props.value ~= nil then
            local v = props.value
            if type(v) == "table" and v.x then v = parseVector3(v) or v
            elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
            pcall(function() inst.Value = v end)
        end
    end

    task.spawn(function()
        local queue = { { node = payload.tree, parent = parent, depth = 0, isRoot = true } }
        local head = 1

        while head <= #queue and not cancelled do
            if builtCount >= maxNodes then skippedCount += (#queue - head + 1); break end
            chunkCount += 1
            local inChunk = 0
            local pendingParents = {}

            while head <= #queue and inChunk < chunkSize and not cancelled do
                if builtCount >= maxNodes then skippedCount += 1; head += 1; continue end
                local item = queue[head]; head += 1; inChunk += 1
                local node = item.node
                local clsName = (type(node.className) == "string") and node.className or "Folder"
                local inst = createFallback(clsName)
                if not inst then skippedCount += 1; continue end

                inst.Name = (type(node.name) == "string" and #node.name > 0) and node.name or clsName
                applyProps(inst, node.props)

                if type(node.attributes) == "table" then
                    for k, v in pairs(node.attributes) do
                        if type(v) == "table" and v.x then v = parseVector3(v) or v
                        elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
                        pcall(function() inst:SetAttribute(k, v) end)
                    end
                end
                if type(node.tags) == "table" then
                    for _, tag in ipairs(node.tags) do
                        if type(tag) == "string" then pcall(function() CollectionService:AddTag(inst, tag) end) end
                    end
                end

                table.insert(pendingParents, { inst = inst, parent = item.parent })
                builtCount += 1
                if item.isRoot then table.insert(createdRoots, inst) end

                if item.depth < maxDepth and type(node.children) == "table" then
                    for _, child in ipairs(node.children) do
                        if type(child) == "table" then
                            table.insert(queue, { node = child, parent = inst, depth = item.depth + 1, isRoot = false })
                        end
                    end
                end
            end

            for _, entry in ipairs(pendingParents) do entry.inst.Parent = entry.parent end
            if opts.onProgress then pcall(opts.onProgress, builtCount, skippedCount, totalEst, chunkCount) end
            if head <= #queue and not cancelled and builtCount < maxNodes then yieldStep() end
        end

        if cancelled and cleanupOnCancel then
            for _, r in ipairs(createdRoots) do pcall(function() r:Destroy() end) end
            table.clear(createdRoots)
        end

        stats.builtCount = builtCount
        stats.skippedCount = skippedCount
        stats.chunkCount = chunkCount
        stats.cancelled = cancelled
        done = true
        doneEvent:Fire(stats)
    end)

    return {
        Cancel = function() cancelled = true end,
        IsDone = function() return done end,
        Wait = function() if not done then doneEvent.Event:Wait() end; return stats end,
    }
end

ENV.IKYY_MapJsonEngine = MapJsonEngine

-- ════════════════════════════════
--   STUDIO LITE INTEGRATION
-- ════════════════════════════════
local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

local function triggerServerLoad(idStr)
    if not serverFuncs or not idStr or idStr == "" then return end
    local id = tostring(idStr):match("%d+")
    if id then pcall(function() serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(id)) end) end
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
    for _, child in ipairs(obj:GetChildren()) do ApplyStudioLiteProperties(child) end
end

local function LoadAssetsToSLServer(obj)
    if not obj then return end
    local function scan(node)
        pcall(function()
            if node:IsA("MeshPart") then
                triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureID)
            elseif node:IsA("Decal") or node:IsA("Texture") then
                triggerServerLoad(node.Texture)
            elseif node:IsA("SpecialMesh") then
                triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureId)
            elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then
                triggerServerLoad(node.AssetId)
            end
        end)
        for _, child in ipairs(node:GetChildren()) do scan(child) end
    end
    scan(obj)
end

-- ════════════════════════════════
--   DESTROY OLD GUI & BUILD GUI
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_Importer_Panel", "IKYY_CrossGame_GUI" }) do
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
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p; return c
end
local function stroke(p, col, th)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
    })
    grad.Rotation = 120; grad.Parent = s
    task.spawn(function()
        grad.Offset = Vector2.new(-1, 0)
        TweenService:Create(grad, TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Offset = Vector2.new(1, 0) }):Play()
    end)
    return s
end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton")
    b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10
    b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent
    corner(b, 6); stroke(b, C.border, 1)
    b.MouseEnter:Connect(function() TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = C.btnWhiteH }):Play() end)
    b.MouseLeave:Connect(function() TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = bg }):Play() end)
    return b
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 444, 0, 424)
Panel.Position = UDim2.new(0.5, -222, 0.5, -212)
Panel.BackgroundColor3 = C.bg1; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); stroke(Panel, C.border, 1.5)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -80, 0, 20); titleLbl.Position = UDim2.new(0, 12, 0, 8)
titleLbl.BackgroundTransparency = 1; titleLbl.Text = "IKYY CROSS-GAME COPY & IMPORT (" .. VERSION .. ")"
titleLbl.TextColor3 = C.txt0; titleLbl.Font = Enum.Font.GothamBold; titleLbl.TextSize = 11
titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.ZIndex = 18; titleLbl.Parent = Panel

local closeBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 24), UDim2.new(1, -36, 0, 8), C.bg2, C.txt0, 11)

-- Baris 1: SEARCH (kiri) | COPY (tengah) | IMPORT (kanan)
local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(0, 212, 0, 28); searchBox.Position = UDim2.new(0, 12, 0, 36)
searchBox.BackgroundColor3 = C.bg2; searchBox.PlaceholderText = "Search nama place / file..."
searchBox.PlaceholderColor3 = C.txt3; searchBox.Text = ""; searchBox.TextColor3 = C.txt0
searchBox.Font = Enum.Font.Gotham; searchBox.TextSize = 9; searchBox.ClearTextOnFocus = false
searchBox.ZIndex = 18; searchBox.Parent = Panel; corner(searchBox, 6); stroke(searchBox, C.border, 1)

local copyBtn   = mkBtn(Panel, "COPY",   UDim2.new(0, 98, 0, 28), UDim2.new(0, 232, 0, 36), C.btnWhite, C.txt0, 9)
local importBtn = mkBtn(Panel, "IMPORT", UDim2.new(0, 98, 0, 28), UDim2.new(1, -110, 0, 36), C.btnWhite, C.txt0, 9)

-- Baris 2: Extra util (CLONE WS -> FILE | EXPORT | LOAD FILE | PASTE | CLEAR)
local cloneBtn    = mkBtn(Panel, "CLONE WS",  UDim2.new(0, 78, 0, 24), UDim2.new(0, 12,  0, 69), C.btnWhite, C.txt0, 8)
local exportBtn   = mkBtn(Panel, "EXPORT",    UDim2.new(0, 74, 0, 24), UDim2.new(0, 95,  0, 69), C.btnWhite, C.txt0, 8)
local loadFileBtn = mkBtn(Panel, "LOAD FILE", UDim2.new(0, 80, 0, 24), UDim2.new(0, 174, 0, 69), C.btnWhite, C.txt0, 8)
local pasteBtn    = mkBtn(Panel, "PASTE",     UDim2.new(0, 66, 0, 24), UDim2.new(0, 259, 0, 69), C.btnWhite, C.txt0, 8)
local clearBtn    = mkBtn(Panel, "CLEAR",     UDim2.new(0, 97, 0, 24), UDim2.new(1, -109, 0, 69), C.bg3,      C.txt0, 8)

-- Console List File
local listHeader = Instance.new("TextLabel")
listHeader.Size = UDim2.new(1, -24, 0, 18); listHeader.Position = UDim2.new(0, 12, 0, 98)
listHeader.BackgroundTransparency = 1; listHeader.Text = "CONSOLE LIST FILE (Auto-save: " .. COPY_DIR .. ")"
listHeader.TextColor3 = C.txt2; listHeader.Font = Enum.Font.GothamBold; listHeader.TextSize = 9
listHeader.TextXAlignment = Enum.TextXAlignment.Left; listHeader.ZIndex = 18; listHeader.Parent = Panel

local listScroll = Instance.new("ScrollingFrame")
listScroll.Size = UDim2.new(1, -24, 0, 126); listScroll.Position = UDim2.new(0, 12, 0, 116)
listScroll.BackgroundColor3 = C.bg2; listScroll.BorderSizePixel = 0; listScroll.ScrollBarThickness = 4
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0); listScroll.ZIndex = 17; listScroll.Parent = Panel
corner(listScroll, 6); stroke(listScroll, C.border, 1)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4); listLayout.Parent = listScroll

-- Loop Loading Proses
local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -24, 0, 11); barBg.Position = UDim2.new(0, 12, 0, 249)
barBg.BackgroundColor3 = C.bg3; barBg.BorderSizePixel = 0; barBg.ZIndex = 17; barBg.Parent = Panel; corner(barBg, 5)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0); barFill.BackgroundColor3 = C.ok; barFill.BorderSizePixel = 0; barFill.ZIndex = 18; barFill.Parent = barBg; corner(barFill, 5)

local loopLbl = Instance.new("TextLabel")
loopLbl.Size = UDim2.new(1, -104, 0, 20); loopLbl.Position = UDim2.new(0, 12, 0, 264)
loopLbl.BackgroundTransparency = 1; loopLbl.Text = "Loop: Idle"
loopLbl.TextColor3 = C.txt1; loopLbl.Font = Enum.Font.Gotham; loopLbl.TextSize = 9
loopLbl.TextXAlignment = Enum.TextXAlignment.Left; loopLbl.ZIndex = 18; loopLbl.Parent = Panel

local cancelBtn = mkBtn(Panel, "BATAL", UDim2.new(0, 84, 0, 22), UDim2.new(1, -96, 0, 263), C.bg3, C.warn, 9)

-- Console Log
local consoleBox = Instance.new("TextBox")
consoleBox.Size = UDim2.new(1, -24, 0, 114); consoleBox.Position = UDim2.new(0, 12, 0, 292)
consoleBox.BackgroundColor3 = C.bg0; consoleBox.TextColor3 = C.txt1; consoleBox.Font = Enum.Font.Code
consoleBox.TextSize = 9; consoleBox.MultiLine = true; consoleBox.TextEditable = false
consoleBox.ClearTextOnFocus = false; consoleBox.TextXAlignment = Enum.TextXAlignment.Left
consoleBox.TextYAlignment = Enum.TextYAlignment.Top; consoleBox.Text = "[console siap]\n"
consoleBox.ZIndex = 18; consoleBox.Parent = Panel; corner(consoleBox, 6); stroke(consoleBox, C.border, 1)

local logLines = { "[console siap]" }
local function pushLog(msg)
    table.insert(logLines, tostring(msg))
    if #logLines > 30 then table.remove(logLines, 1) end
    consoleBox.Text = table.concat(logLines, "\n")
end

local busy = false
local activeJob = nil
local rawJsonBuffer = nil
local filesCache = {}
local selectedEntry = nil
local refreshList

local function finalizeFolder(folder)
    pcall(function() ApplyStudioLiteProperties(folder) end)
    pcall(function() LoadAssetsToSLServer(folder) end)
end

local function importEntry(entry)
    if busy or not entry then return end
    selectedEntry = entry
    busy = true
    barFill.Size = UDim2.new(0, 0, 1, 0)
    loopLbl.Text = "Loop: baca " .. entry.fileName

    task.spawn(function()
        local rawJson
        if entry.fromMemory then
            rawJson = entry.jsonStr
        elseif type(readfile) == "function" then
            local okR, data = pcall(readfile, entry.path)
            if not okR or type(data) ~= "string" then
                pushLog("ERR baca: " .. tostring(data))
                busy = false; return
            end
            rawJson = data
        else
            pushLog("ERR: readfile tidak tersedia.")
            busy = false; return
        end

        local outFolder = Instance.new("Folder")
        outFolder.Name = "IKYY_Imported_" .. tostring(game.PlaceId)
        outFolder.Parent = workspace

        local job, err = MapJsonEngine.BuildChunkedAsync(rawJson, {
            parent = outFolder,
            chunkSize = 200,
            yieldDelay = 0.02,
            yieldMode = "task.wait",
            anchorAllParts = true,
            cleanupOnCancel = true,
            onProgress = function(built, skipped, totalEst, chunkIdx)
                barFill.Size = UDim2.new(math.clamp(built / math.max(1, totalEst), 0, 1), 0, 1, 0)
                loopLbl.Text = string.format("Loop #%d: %d/%d (skip %d)", chunkIdx, built, totalEst, skipped)
            end,
        })
        if not job then
            outFolder:Destroy()
            pushLog("ERR import: " .. tostring(err))
            busy = false; return
        end
        activeJob = job
        local stats = job.Wait()
        activeJob = nil
        if stats.cancelled then
            pcall(function() outFolder:Destroy() end)
            barFill.Size = UDim2.new(0, 0, 1, 0)
            loopLbl.Text = "Loop: dibatalkan"
        else
            finalizeFolder(outFolder)
            totalLoaded += stats.builtCount
            barFill.Size = UDim2.new(1, 0, 1, 0)
            loopLbl.Text = string.format("Loop: selesai (%d built)", stats.builtCount)
            pushLog("Import OK: " .. entry.placeName .. " (" .. stats.builtCount .. " node)")
        end
        busy = false
    end)
end

refreshList = function()
    for _, ch in ipairs(listScroll:GetChildren()) do
        if ch:IsA("Frame") then ch:Destroy() end
    end
    filesCache = MapJsonEngine.ListCopyFiles()
    local q = string.lower(searchBox.Text or "")
    local shown = 0

    for _, entry in ipairs(filesCache) do
        local hay = string.lower(entry.placeName .. " " .. entry.fileName)
        if q == "" or hay:find(q, 1, true) then
            shown += 1
            local row = Instance.new("Frame")
            row.Size = UDim2.new(1, -8, 0, 28)
            row.BackgroundColor3 = (selectedEntry == entry) and C.btnWhiteH or C.bg3
            row.ZIndex = 18; row.Parent = listScroll; corner(row, 5)

            local selectBtn = Instance.new("TextButton")
            selectBtn.Size = UDim2.new(1, -134, 1, 0); selectBtn.Position = UDim2.new(0, 6, 0, 0)
            selectBtn.BackgroundTransparency = 1; selectBtn.AutoButtonColor = false
            selectBtn.Text = string.format("%s  (%s node)", entry.placeName, tostring(entry.nodeCount))
            selectBtn.TextColor3 = C.txt0; selectBtn.Font = Enum.Font.Gotham; selectBtn.TextSize = 9
            selectBtn.TextXAlignment = Enum.TextXAlignment.Left; selectBtn.TextTruncate = Enum.TextTruncate.AtEnd
            selectBtn.ZIndex = 19; selectBtn.Parent = row
            selectBtn.MouseButton1Click:Connect(function()
                selectedEntry = entry
                refreshList()
                pushLog("Dipilih: " .. entry.fileName)
            end)

            local rowImp = mkBtn(row, "IMPORT", UDim2.new(0, 66, 0, 20), UDim2.new(1, -128, 0.5, -10), C.btnWhite, C.txt0, 8)
            rowImp.MouseButton1Click:Connect(function()
                importEntry(entry)
            end)

            local rowDel = mkBtn(row, "HAPUS", UDim2.new(0, 54, 0, 20), UDim2.new(1, -58, 0.5, -10), C.bg2, C.danger, 8)
            rowDel.MouseButton1Click:Connect(function()
                if busy then return end
                local okDel, msg = MapJsonEngine.DeleteCopyEntry(entry)
                if selectedEntry == entry then selectedEntry = nil end
                refreshList()
                pushLog(okDel and ("OK " .. msg) or ("ERR hapus: " .. msg))
            end)
        end
    end
    listScroll.CanvasSize = UDim2.new(0, 0, 0, shown * 32 + 6)
end

copyBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true
    barFill.Size = UDim2.new(0.4, 0, 1, 0)
    loopLbl.Text = "Loop: copy Workspace..."
    task.spawn(function()
        local ok, jsonStr, payload = MapJsonEngine.Export(workspace, { maxDepth = 50, maxNodes = 25000 })
        if not ok then
            pushLog("ERR copy: " .. tostring(jsonStr))
            barFill.Size = UDim2.new(0, 0, 1, 0); loopLbl.Text = "Loop: gagal"; busy = false; return
        end
        rawJsonBuffer = jsonStr
        local _, savedPath, entry = MapJsonEngine.SaveAutoCopy(jsonStr, payload)
        selectedEntry = entry
        refreshList()
        barFill.Size = UDim2.new(1, 0, 1, 0)
        loopLbl.Text = "Loop: auto-save OK"
        pushLog("Auto-save: " .. savedPath .. " (" .. tostring(payload.meta.nodeCount) .. " node)")
        busy = false
    end)
end)

importBtn.MouseButton1Click:Connect(function()
    if busy then return end
    refreshList()
    local target = selectedEntry or filesCache[1]
    if target then
        importEntry(target)
        return
    end
    if rawJsonBuffer then
        local outFolder = Instance.new("Folder")
        outFolder.Name = "IKYY_RebuiltJSON"
        outFolder.Parent = workspace
        busy = true
        local job, err = MapJsonEngine.BuildChunkedAsync(rawJsonBuffer, {
            parent = outFolder, chunkSize = 200, yieldDelay = 0.02, anchorAllParts = true, cleanupOnCancel = true,
            onProgress = function(built, skipped, totalEst, chunkIdx)
                barFill.Size = UDim2.new(math.clamp(built / math.max(1, totalEst), 0, 1), 0, 1, 0)
                loopLbl.Text = string.format("Loop #%d: %d/%d", chunkIdx, built, totalEst)
            end,
        })
        if not job then outFolder:Destroy(); pushLog("ERR: " .. tostring(err)); busy = false; return end
        activeJob = job
        task.spawn(function()
            local stats = job.Wait(); activeJob = nil
            if not stats.cancelled then finalizeFolder(outFolder); totalLoaded += stats.builtCount end
            loopLbl.Text = stats.cancelled and "Loop: dibatalkan" or ("Loop: selesai (" .. stats.builtCount .. ")")
            busy = false
        end)
        return
    end
    pushLog("Belum ada file copy. Klik CLONE WS atau COPY dulu.")
end)

cloneBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true; barFill.Size = UDim2.new(0, 0, 1, 0); loopLbl.Text = "Loop: clone WS -> file..."
    local job = MapJsonEngine.CloneWorkspaceToFileAsync(workspace, {
        chunkSize = 120, yieldDelay = 0.02, maxNodes = 25000,
        onProgress = function(cloned, skipped, total, chunkIdx)
            barFill.Size = UDim2.new(math.clamp(cloned / math.max(1, total), 0, 1), 0, 1, 0)
            loopLbl.Text = string.format("Clone #%d: %d/%d", chunkIdx, cloned, total)
        end,
    })
    activeJob = job
    task.spawn(function()
        local stats = job.Wait(); activeJob = nil
        if stats.cancelled then
            barFill.Size = UDim2.new(0, 0, 1, 0); loopLbl.Text = "Clone dibatalkan"; pushLog("Clone dibatalkan.")
        elseif stats.error then
            barFill.Size = UDim2.new(0, 0, 1, 0); loopLbl.Text = "Clone gagal"; pushLog("ERR clone: " .. stats.error)
        else
            rawJsonBuffer = stats.jsonStr
            selectedEntry = stats.entry
            totalLoaded += stats.clonedCount
            refreshList()
            barFill.Size = UDim2.new(1, 0, 1, 0)
            loopLbl.Text = string.format("Clone->File OK (%d objek)", stats.clonedCount)
            pushLog("Clone saved: " .. tostring(stats.savedPath))
        end
        busy = false
    end)
end)

exportBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true; loopLbl.Text = "Loop: export JSON..."
    task.spawn(function()
        local ok, jsonStr, payload = MapJsonEngine.Export(workspace, { maxDepth = 50, maxNodes = 25000 })
        if ok then
            rawJsonBuffer = jsonStr
            local _, savedPath, entry = MapJsonEngine.SaveAutoCopy(jsonStr, payload, "EXP")
            selectedEntry = entry
            refreshList()
            if setclipboard then pcall(setclipboard, jsonStr) end
            pushLog("Export saved: " .. savedPath .. " (" .. #jsonStr .. " chars)")
            loopLbl.Text = "Loop: export selesai"
        else
            pushLog("ERR export: " .. tostring(jsonStr))
        end
        busy = false
    end)
end)

loadFileBtn.MouseButton1Click:Connect(function()
    if busy then return end
    if type(readfile) ~= "function" then pushLog("ERR: readfile tidak tersedia."); return end
    refreshList()
    local target = selectedEntry or filesCache[1]
    if not target then pushLog("Tidak ada file di " .. COPY_DIR); return end
    local ok, data = pcall(readfile, target.path)
    if ok and type(data) == "string" then
        rawJsonBuffer = data; selectedEntry = target; refreshList()
        pushLog("Load file OK: " .. target.fileName .. " (" .. #data .. " chars)")
        loopLbl.Text = "Buffer siap: " .. target.placeName
    else
        pushLog("ERR load file: " .. tostring(data))
    end
end)

pasteBtn.MouseButton1Click:Connect(function()
    if busy then return end
    if type(getclipboard) ~= "function" then pushLog("ERR: getclipboard tidak tersedia."); return end
    local ok, clip = pcall(getclipboard)
    if ok and type(clip) == "string" and not clip:match("^%s*$") then
        rawJsonBuffer = clip; selectedEntry = nil; refreshList()
        pushLog("Paste clipboard OK (" .. #clip .. " chars)")
        loopLbl.Text = "Buffer siap dari clipboard"
    else
        pushLog("Clipboard kosong/gagal dibaca.")
    end
end)

clearBtn.MouseButton1Click:Connect(function()
    if busy then return end
    rawJsonBuffer = nil; selectedEntry = nil; barFill.Size = UDim2.new(0, 0, 1, 0)
    refreshList()
    loopLbl.Text = "Loop: Idle"; pushLog("Buffer & pilihan di-clear.")
end)

cancelBtn.MouseButton1Click:Connect(function()
    if activeJob then activeJob.Cancel(); loopLbl.Text = "Loop: membatalkan..." end
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(refreshList)

local panelOpen = false
local function togglePanel(f)
    panelOpen = (f ~= nil) and f or (not panelOpen)
    Panel.Visible = panelOpen
    ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
    if panelOpen then refreshList() end
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
closeBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag, dragStart, startPos = true, i.Position, Panel.Position
    end
end)
Panel.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
end)

-- Studio Lite Hooks
task.spawn(function()
    local hookfn = getFn("hookfunction")
    if type(hookfn) == "function" then
        local oldGetObjects
        oldGetObjects = hookfn(game.GetObjects, function(self, url, ...)
            local assetId = tostring(url or ""):match("%d+")
            if assetId then triggerServerLoad(assetId) end
            local objects = oldGetObjects(self, url, ...)
            if type(objects) == "table" then
                for _, obj in ipairs(objects) do finalizeFolder(obj) end
                totalLoaded += #objects
            end
            return objects
        end)
        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfn(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then finalizeFolder(obj); totalLoaded += 1 end
                return obj
            end)
        end
    end
end)

togglePanel(false)
pushLog("Loaded " .. VERSION)
print("[IKYY Studio] Cross-Game Clone-to-File + JSON Panel " .. VERSION .. " loaded!")
return MapJsonEngine
-- ====by ikyy
