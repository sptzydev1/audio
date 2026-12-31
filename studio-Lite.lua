-- ==== SCRIPT IMPOORT by ikyy PAKE INI (Client Workspace Copy + JSON Export/Load/Paste & Chunked Rebuild)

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
local writefile    = getFn("writefile")
local getclipboard = getFn("getclipboard")

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService     = game:GetService("InsertService")
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")
local HttpService       = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local RunService        = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v20.6-FULL-JSON"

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
    local maxNodes = opts.maxNodes or 20000
    local includeCharacters = opts.includeCharacters == true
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

    local payload = {
        meta = {
            exportedAtUtc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            placeId = game.PlaceId,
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
    if not ok then return false, tostring(jsonStr), counter end
    return true, jsonStr, counter
end

function MapJsonEngine.CloneWorkspaceChunkedAsync(sourceRoot, targetParent, opts)
    opts = opts or {}
    local chunkSize = math.max(1, opts.chunkSize or 120)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local origin = opts.originCFrame or CFrame.identity
    local includeCharacters = opts.includeCharacters == true

    local candidates = {}
    for _, ch in ipairs(sourceRoot:GetChildren()) do
        if not SKIP_CLIENT_CLASSES[ch.ClassName] and (includeCharacters or not isPlayerCharacter(ch)) then
            table.insert(candidates, ch)
        end
    end

    local cancelled, done = false, false
    local clonedCount, skippedCount, chunkCount = 0, 0, 0
    local stats = { clonedCount = 0, skippedCount = 0, chunkCount = 0, cancelled = false }
    local doneEvent = Instance.new("BindableEvent")

    task.spawn(function()
        local i = 1
        while i <= #candidates and not cancelled do
            chunkCount += 1
            local batch = {}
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
                    if clone:IsA("BasePart") then
                        clone.Anchored = true
                        clone.CFrame = origin * clone.CFrame
                    elseif clone:IsA("Model") then
                        local okP, pv = pcall(function() return clone:GetPivot() end)
                        if okP then pcall(function() clone:PivotTo(origin * pv) end) end
                    end
                    table.insert(batch, clone)
                    clonedCount += 1
                else
                    skippedCount += 1
                end
            end

            for _, clone in ipairs(batch) do
                clone.Parent = targetParent
            end

            if opts.onProgress then
                pcall(opts.onProgress, clonedCount, skippedCount, #candidates, chunkCount)
            end

            i = last + 1
            if i <= #candidates and not cancelled then
                task.wait(yieldDelay)
            end
        end

        stats.clonedCount = clonedCount
        stats.skippedCount = skippedCount
        stats.chunkCount = chunkCount
        stats.cancelled = cancelled
        done = true
        doneEvent:Fire(stats)
    end)

    return {
        Cancel = function() cancelled = true end,
        IsDone = function() return done end,
        Wait = function()
            if not done then doneEvent.Event:Wait() end
            return stats
        end,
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
    local maxNodes = opts.maxNodes or 20000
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
            if type(props.material) == "string" then
                pcall(function() inst.Material = Enum.Material[props.material] end)
            end
            if type(props.materialVariant) == "string" and props.materialVariant ~= "" then
                pcall(function() inst.MaterialVariant = props.materialVariant end)
            end
            if type(props.transparency) == "number" then inst.Transparency = math.clamp(props.transparency, 0, 1) end
            if type(props.reflectance) == "number" then inst.Reflectance = props.reflectance end
            if type(props.canCollide) == "boolean" then inst.CanCollide = props.canCollide end
            if type(props.canTouch) == "boolean" then pcall(function() inst.CanTouch = props.canTouch end) end
            if type(props.canQuery) == "boolean" then pcall(function() inst.CanQuery = props.canQuery end) end
            if type(props.castShadow) == "boolean" then inst.CastShadow = props.castShadow end
            inst.Anchored = anchorAll and true or (props.anchored == true)
            if inst:IsA("Part") and type(props.shape) == "string" then
                pcall(function() inst.Shape = Enum.PartType[props.shape] end)
            end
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
            if builtCount >= maxNodes then
                skippedCount += (#queue - head + 1)
                break
            end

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
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_Importer_Panel" }) do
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

local function stroke(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.border
    s.Thickness = th or 1.2
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = p

    local grad = Instance.new("UIGradient")
    grad.Name = "IKYYShimmer"
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
    })
    grad.Rotation = 120
    grad.Parent = s
    task.spawn(function()
        grad.Offset = Vector2.new(-1, 0)
        TweenService:Create(grad, TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Offset = Vector2.new(1, 0) }):Play()
    end)
    return s
end

local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
    local l = Instance.new("TextLabel")
    l.Size = sz; l.Position = pos; l.BackgroundTransparency = 1
    l.Text = txt; l.TextColor3 = col or C.txt0; l.TextSize = fs or 10
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = 18; l.Parent = parent
    return l
end

local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton")
    b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10
    b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent
    return b
end

local function addHover(btn, n, h)
    btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play() end)
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7); stroke(ToolbarBtn, C.border, 1.2); addHover(ToolbarBtn, C.bg0, C.bg2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 396, 0, 387)
Panel.Position = UDim2.new(0.5, -198, 0.5, -193)
Panel.BackgroundColor3 = C.bg0; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0); mainCard.BackgroundColor3 = C.bg1; mainCard.BorderSizePixel = 0; mainCard.ZIndex = 16; mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY CLIENT COPY & JSON", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "WORKSPACE COPY + EXPORT/LOAD/PASTE & CHUNK REBUILD (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6); stroke(CloseBtn, C.border, 1); addHover(CloseBtn, C.bg2, C.bg4)

local jsonTab = Instance.new("Frame")
jsonTab.Size = UDim2.new(1, 0, 1, -48); jsonTab.Position = UDim2.new(0, 0, 0, 48)
jsonTab.BackgroundTransparency = 1; jsonTab.ZIndex = 17; jsonTab.Parent = mainCard

local rootFrame = Instance.new("Frame")
rootFrame.Size = UDim2.new(1, -118, 0, 26); rootFrame.Position = UDim2.new(0, 12, 0, 0)
rootFrame.BackgroundColor3 = C.bg2; rootFrame.BorderSizePixel = 0; rootFrame.ZIndex = 17; rootFrame.Parent = jsonTab
corner(rootFrame, 7); stroke(rootFrame, C.border, 1)

local rootBox = Instance.new("TextBox")
rootBox.Size = UDim2.new(1, -12, 1, 0); rootBox.Position = UDim2.new(0, 6, 0, 0)
rootBox.BackgroundTransparency = 1; rootBox.PlaceholderText = "Target Workspace (kosong = semua)"
rootBox.PlaceholderColor3 = C.txt3; rootBox.Text = ""; rootBox.TextColor3 = C.txt0
rootBox.Font = Enum.Font.Gotham; rootBox.TextSize = 9; rootBox.TextXAlignment = Enum.TextXAlignment.Left
rootBox.ClearTextOnFocus = false; rootBox.ZIndex = 18; rootBox.Parent = rootFrame

local chunkFrame = Instance.new("Frame")
chunkFrame.Size = UDim2.new(0, 90, 0, 26); chunkFrame.Position = UDim2.new(1, -102, 0, 0)
chunkFrame.BackgroundColor3 = C.bg2; chunkFrame.BorderSizePixel = 0; chunkFrame.ZIndex = 17; chunkFrame.Parent = jsonTab
corner(chunkFrame, 7); stroke(chunkFrame, C.border, 1)

local chunkBox = Instance.new("TextBox")
chunkBox.Size = UDim2.new(1, -10, 1, 0); chunkBox.Position = UDim2.new(0, 5, 0, 0)
chunkBox.BackgroundTransparency = 1; chunkBox.Text = "150"; chunkBox.TextColor3 = C.txt0
chunkBox.Font = Enum.Font.Gotham; chunkBox.TextSize = 9; chunkBox.ClearTextOnFocus = false; chunkBox.ZIndex = 18; chunkBox.Parent = chunkFrame

local cloneBtn   = mkBtn(jsonTab, "CLONE WS",      UDim2.new(0, 86,  0, 26), UDim2.new(0, 12,  0, 32), C.btnWhite, C.txt0, 9)
local exportBtn  = mkBtn(jsonTab, "EXPORT JSON",   UDim2.new(0, 94,  0, 26), UDim2.new(0, 103, 0, 32), C.btnWhite, C.txt0, 9)
local rebuildBtn = mkBtn(jsonTab, "REBUILD CHUNK", UDim2.new(0, 104, 0, 26), UDim2.new(0, 202, 0, 32), C.btnWhite, C.txt0, 9)
local cancelBtn  = mkBtn(jsonTab, "BATAL",         UDim2.new(0, 72,  0, 26), UDim2.new(1, -84, 0, 32), C.bg3,      C.txt0, 9)
for _, b in ipairs({ cloneBtn, exportBtn, rebuildBtn, cancelBtn }) do
    corner(b, 7); stroke(b, C.border, 1)
    addHover(b, b == cancelBtn and C.bg3 or C.btnWhite, b == cancelBtn and C.bg4 or C.btnWhiteH)
end

-- Baris Util: FILE PATH + LOAD FILE + PASTE + CLEAR
local fileFrame = Instance.new("Frame")
fileFrame.Size = UDim2.new(1, -214, 0, 24); fileFrame.Position = UDim2.new(0, 12, 0, 64)
fileFrame.BackgroundColor3 = C.bg2; fileFrame.BorderSizePixel = 0; fileFrame.ZIndex = 17; fileFrame.Parent = jsonTab
corner(fileFrame, 7); stroke(fileFrame, C.border, 1)

local fileBox = Instance.new("TextBox")
fileBox.Size = UDim2.new(1, -12, 1, 0); fileBox.Position = UDim2.new(0, 6, 0, 0)
fileBox.BackgroundTransparency = 1; fileBox.PlaceholderText = "Nama file JSON (cth: IKYY_MapExport_123.json)"
fileBox.PlaceholderColor3 = C.txt3; fileBox.Text = ""; fileBox.TextColor3 = C.txt0
fileBox.Font = Enum.Font.Gotham; fileBox.TextSize = 8; fileBox.TextXAlignment = Enum.TextXAlignment.Left
fileBox.ClearTextOnFocus = false; fileBox.ZIndex = 18; fileBox.Parent = fileFrame

local loadFileBtn = mkBtn(jsonTab, "LOAD FILE", UDim2.new(0, 74, 0, 24), UDim2.new(1, -196, 0, 64), C.btnWhite, C.txt0, 8)
local pasteBtn    = mkBtn(jsonTab, "PASTE",     UDim2.new(0, 56, 0, 24), UDim2.new(1, -118, 0, 64), C.btnWhite, C.txt0, 8)
local clearBtn    = mkBtn(jsonTab, "CLEAR",     UDim2.new(0, 54, 0, 24), UDim2.new(1, -58,  0, 64), C.bg3,      C.txt0, 8)
for _, b in ipairs({ loadFileBtn, pasteBtn, clearBtn }) do
    corner(b, 7); stroke(b, C.border, 1)
    addHover(b, b == clearBtn and C.bg3 or C.btnWhite, b == clearBtn and C.bg4 or C.btnWhiteH)
end

local jsonInputFrame = Instance.new("Frame")
jsonInputFrame.Size = UDim2.new(1, -24, 0, 144); jsonInputFrame.Position = UDim2.new(0, 12, 0, 94)
jsonInputFrame.BackgroundColor3 = C.bg2; jsonInputFrame.BorderSizePixel = 0; jsonInputFrame.ZIndex = 17; jsonInputFrame.Parent = jsonTab
corner(jsonInputFrame, 7); stroke(jsonInputFrame, C.border, 1)

local jsonBox = Instance.new("TextBox")
jsonBox.Size = UDim2.new(1, -12, 1, -10); jsonBox.Position = UDim2.new(0, 6, 0, 5)
jsonBox.BackgroundTransparency = 1; jsonBox.PlaceholderText = "Hasil EXPORT JSON, LOAD FILE, atau PASTE JSON untuk REBUILD CHUNK..."
jsonBox.PlaceholderColor3 = C.txt3; jsonBox.Text = ""; jsonBox.TextColor3 = C.txt0
jsonBox.Font = Enum.Font.Code; jsonBox.TextSize = 9; jsonBox.MultiLine = true; jsonBox.TextWrapped = false
jsonBox.ClearTextOnFocus = false; jsonBox.TextXAlignment = Enum.TextXAlignment.Left; jsonBox.TextYAlignment = Enum.TextYAlignment.Top
jsonBox.ZIndex = 18; jsonBox.Parent = jsonInputFrame

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -24, 0, 10); barBg.Position = UDim2.new(0, 12, 0, 244)
barBg.BackgroundColor3 = C.bg3; barBg.BorderSizePixel = 0; barBg.ZIndex = 17; barBg.Parent = jsonTab
corner(barBg, 5)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0); barFill.BackgroundColor3 = C.ok; barFill.BorderSizePixel = 0; barFill.ZIndex = 18; barFill.Parent = barBg
corner(barFill, 5)

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 64); statusCard.Position = UDim2.new(0, 12, 0, 260)
statusCard.BackgroundColor3 = C.bg2; statusCard.BorderSizePixel = 0; statusCard.ZIndex = 17; statusCard.Parent = jsonTab
corner(statusCard, 7); stroke(statusCard, C.border, 1)

local statusLbl = lbl(statusCard, "Siap. CLONE WS untuk salin client-side, atau EXPORT/LOAD FILE/PASTE JSON.", UDim2.new(1, -14, 1, -8), UDim2.new(0, 7, 0, 4), C.txt1, 9, "Gotham", "Left")
statusLbl.TextWrapped = true; statusLbl.TextYAlignment = Enum.TextYAlignment.Top

local busy = false
local activeJob = nil
local rawJsonBuffer = nil

local function setJsonContent(str, sourceLabel)
    rawJsonBuffer = str
    if #str > 120000 then
        jsonBox.Text = string.sub(str, 1, 120000) .. "\n-- [Preview dipotong, data penuh tersimpan di buffer]"
    else
        jsonBox.Text = str
    end
    statusLbl.Text = string.format("%s dimuat (%d chars). Siap REBUILD CHUNK.", sourceLabel, #str)
end

jsonBox.FocusLost:Connect(function()
    if not jsonBox.Text:find("-- %[Preview dipotong", 1, false) then
        rawJsonBuffer = nil
    end
end)

loadFileBtn.MouseButton1Click:Connect(function()
    if busy then return end
    if type(readfile) ~= "function" then
        statusLbl.Text = "Executor tidak mendukung readfile."
        return
    end
    local path = (fileBox.Text or ""):match("^%s*(.-)%s*$")
    if path == "" then
        path = "IKYY_MapExport_" .. tostring(game.PlaceId) .. ".json"
        fileBox.Text = path
    end
    if type(isfile) == "function" then
        local okF, exists = pcall(isfile, path)
        if okF and not exists then
            statusLbl.Text = "File tidak ditemukan: " .. path
            return
        end
    end
    local ok, data = pcall(readfile, path)
    if not ok or type(data) ~= "string" or data == "" then
        statusLbl.Text = "Gagal membaca file: " .. tostring(data)
        return
    end
    setJsonContent(data, "File " .. path)
end)

pasteBtn.MouseButton1Click:Connect(function()
    if busy then return end
    if type(getclipboard) ~= "function" then
        statusLbl.Text = "Executor tidak punya getclipboard; paste manual di kotak JSON."
        return
    end
    local ok, clip = pcall(getclipboard)
    if not ok or type(clip) ~= "string" or clip:match("^%s*$") then
        statusLbl.Text = "Clipboard kosong atau gagal dibaca."
        return
    end
    setJsonContent(clip, "Clipboard")
end)

clearBtn.MouseButton1Click:Connect(function()
    if busy then return end
    rawJsonBuffer = nil
    jsonBox.Text = ""
    barFill.Size = UDim2.new(0, 0, 1, 0)
    statusLbl.Text = "Kotak JSON & buffer dibersihkan."
end)

local function resolveTargetRoot()
    local raw = (rootBox.Text or ""):match("^%s*(.-)%s*$")
    if raw == "" then return workspace end
    return workspace:FindFirstChild(raw, true) or workspace
end

cloneBtn.MouseButton1Click:Connect(function()
    if busy then return end
    local root = resolveTargetRoot()
    local outFolder = Instance.new("Folder")
    outFolder.Name = "IKYY_ClientClone"
    outFolder.Parent = workspace

    busy = true
    barFill.Size = UDim2.new(0, 0, 1, 0)
    statusLbl.Text = "Cloning " .. root:GetFullName() .. "..."

    local job = MapJsonEngine.CloneWorkspaceChunkedAsync(root, outFolder, {
        chunkSize = tonumber(chunkBox.Text) or 120,
        yieldDelay = 0.02,
        onProgress = function(cloned, skipped, total, chunkIdx)
            barFill.Size = UDim2.new(math.clamp(cloned / math.max(1, total), 0, 1), 0, 1, 0)
            statusLbl.Text = string.format("[Clone #%d] %d/%d (skip: %d)", chunkIdx, cloned, total, skipped)
        end,
    })
    activeJob = job

    task.spawn(function()
        local stats = job.Wait()
        activeJob = nil
        if stats.cancelled then
            pcall(function() outFolder:Destroy() end)
            barFill.Size = UDim2.new(0, 0, 1, 0)
            statusLbl.Text = "Clone dibatalkan."
        else
            pcall(function() ApplyStudioLiteProperties(outFolder) end)
            pcall(function() LoadAssetsToSLServer(outFolder) end)
            totalLoaded += stats.clonedCount
            barFill.Size = UDim2.new(1, 0, 1, 0)
            statusLbl.Text = string.format("Clone selesai: %d objek, %d skip (%d chunks)", stats.clonedCount, stats.skippedCount, stats.chunkCount)
        end
        busy = false
    end)
end)

exportBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true
    local root = resolveTargetRoot()
    statusLbl.Text = "Exporting JSON dari " .. root:GetFullName() .. "..."
    barFill.Size = UDim2.new(0.4, 0, 1, 0)

    task.spawn(function()
        local ok, jsonStr, counter = MapJsonEngine.Export(root, { maxDepth = 50, maxNodes = 20000 })
        if not ok then
            statusLbl.Text = "Gagal export: " .. tostring(jsonStr)
            barFill.Size = UDim2.new(0, 0, 1, 0)
            busy = false
            return
        end
        setJsonContent(jsonStr, "Export " .. root.Name)
        local setClip = getFn("setclipboard") or getFn("toclipboard")
        if setClip then pcall(setClip, jsonStr) end
        if writefile then
            local fname = "IKYY_MapExport_" .. tostring(game.PlaceId) .. ".json"
            fileBox.Text = fname
            pcall(writefile, fname, jsonStr)
        end
        barFill.Size = UDim2.new(1, 0, 1, 0)
        statusLbl.Text = string.format("Export %d node (skip %d)%s", counter.count, counter.skipped, counter.truncated and " [TRUNC]" or "")
        busy = false
    end)
end)

rebuildBtn.MouseButton1Click:Connect(function()
    if busy then return end
    local rawJson = rawJsonBuffer or jsonBox.Text or ""
    if rawJson:match("^%s*$") then
        statusLbl.Text = "Tempel, LOAD FILE, atau PASTE JSON terlebih dahulu."
        return
    end
    local outFolder = Instance.new("Folder")
    outFolder.Name = "IKYY_RebuiltJSON"
    outFolder.Parent = workspace

    busy = true
    barFill.Size = UDim2.new(0, 0, 1, 0)

    local job, err = MapJsonEngine.BuildChunkedAsync(rawJson, {
        parent = outFolder,
        chunkSize = tonumber(chunkBox.Text) or 200,
        yieldDelay = 0.02,
        yieldMode = "task.wait",
        anchorAllParts = true,
        cleanupOnCancel = true,
        onProgress = function(built, skipped, totalEst, chunkIdx)
            barFill.Size = UDim2.new(math.clamp(built / math.max(1, totalEst), 0, 1), 0, 1, 0)
            statusLbl.Text = string.format("[Rebuild #%d] %d/%d (skip: %d)", chunkIdx, built, totalEst, skipped)
        end,
    })
    if not job then
        outFolder:Destroy()
        statusLbl.Text = "Gagal rebuild: " .. tostring(err)
        busy = false
        return
    end
    activeJob = job

    task.spawn(function()
        local stats = job.Wait()
        activeJob = nil
        if stats.cancelled then
            pcall(function() outFolder:Destroy() end)
            barFill.Size = UDim2.new(0, 0, 1, 0)
            statusLbl.Text = "Rebuild dibatalkan."
        else
            pcall(function() ApplyStudioLiteProperties(outFolder) end)
            pcall(function() LoadAssetsToSLServer(outFolder) end)
            totalLoaded += stats.builtCount
            barFill.Size = UDim2.new(1, 0, 1, 0)
            statusLbl.Text = string.format("Rebuild selesai: %d built, %d skip", stats.builtCount, stats.skippedCount)
        end
        busy = false
    end)
end)

cancelBtn.MouseButton1Click:Connect(function()
    if activeJob then
        activeJob.Cancel()
        statusLbl.Text = "Membatalkan proses..."
    end
end)

-- Drag & Toggle
local panelOpen = false
local function togglePanel(f)
    panelOpen = (f ~= nil) and f or (not panelOpen)
    Panel.Visible = panelOpen
    ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
CloseBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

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
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag = false
    end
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
                for _, obj in ipairs(objects) do
                    pcall(function() ApplyStudioLiteProperties(obj) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                end
                totalLoaded += #objects
            end
            return objects
        end)
        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfn(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then
                    pcall(function() ApplyStudioLiteProperties(obj) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                    totalLoaded += 1
                end
                return obj
            end)
        end
    end
end)

togglePanel(false)
print("[IKYY Studio] Full Client Copy + JSON Panel " .. VERSION .. " loaded!")
return MapJsonEngine
-- ====by ikyy
